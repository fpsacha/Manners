"""Focused regression checks for the release gates."""
import contextlib
import glob
import io
import os
from pathlib import Path
import re
import runpy
import subprocess
import sys
import tempfile
from types import SimpleNamespace
import zipfile

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import install_package
import release
import make_combat_actions
from lupa.lua51 import LuaRuntime

LAYOUT = ("Manners", {"Manners/Modules/X": "Manners_X"}, ["Libs/Test"], [])
FIXTURES = ROOT / "tests" / "fixtures" / "release-gates"


def scenario_parent(worker_output, worker_code):
    old_argv = sys.argv
    old_run = subprocess.run
    old_glob = glob.glob
    old_jobs = os.environ.get("MANNERS_SCENARIO_JOBS")
    output = io.StringIO()
    sys.argv = ["tests/runscenarios.py", "--baseline", "--jobs", "2"]
    os.environ["MANNERS_SCENARIO_JOBS"] = "2"
    subprocess.run = lambda *args, **kwargs: SimpleNamespace(
        stdout=worker_output, stderr="", returncode=worker_code)
    glob.glob = lambda pattern: []
    try:
        with contextlib.redirect_stdout(output), contextlib.redirect_stderr(output):
            try:
                runpy.run_path(str(ROOT / "tests" / "runscenarios.py"),
                               run_name="__main__")
            except SystemExit as error:
                status = error.code
    finally:
        sys.argv = old_argv
        subprocess.run = old_run
        glob.glob = old_glob
        if old_jobs is None:
            os.environ.pop("MANNERS_SCENARIO_JOBS", None)
        else:
            os.environ["MANNERS_SCENARIO_JOBS"] = old_jobs
    return status, output.getvalue()


def rejected(package, fragment):
    try:
        install_package.validate_tree(FIXTURES / package, LAYOUT, True)
    except install_package.InstallError as error:
        return fragment in str(error)
    return False


def archive_verdicts():
    """What --check-zip says of a whole archive and of each way one has gone wrong:
    {case: the complaint, or None where it was let through}."""
    whole = {
        "Manners/Manners.toc": "## Interface: 16001\nembeds.xml\nLocales\\deDE.lua [AllowLoadTextLocale deDE]\nMain.lua\n",
        "Manners/embeds.xml": '<Ui><Script file="Libs\\Test\\Test.lua"/></Ui>',
        "Manners/Main.lua": "return 1\n",
        "Manners/Locales/deDE.lua": "return 1\n",
        "Manners/Libs/Test/Test.lua": "return 1\n",
        "Manners_X/Manners_X.toc": "## Interface: 16001\n",
    }
    without = lambda name: {path: text for path, text in whole.items() if path != name}
    pinned = "externals:\n  Libs/Test:\n    url: https://example.invalid/test\n    tag: v1\n"
    cases = {
        "whole": (whole, pinned, 10 ** 6),
        "a translation is missing": (without("Manners/Locales/deDE.lua"), pinned, 10 ** 6),
        "a library is missing": (without("Manners/Libs/Test/Test.lua"), pinned, 10 ** 6),
        "a stray picture": (dict(whole, **{"Manners/art-urgent.jpg": "x"}), pinned, 10 ** 6),
        "a seventh folder": (dict(whole, **{"tools/x.lua": "x"}), pinned, 10 ** 6),
        "too large": (whole, pinned, 10),
        "a library with no version": (whole, pinned.replace("    tag: v1\n", ""), 10 ** 6),
        "a library at its latest": (whole, pinned.replace("v1", "latest"), 10 ** 6),
    }
    out, old_layout = {}, install_package.package_layout
    install_package.package_layout = lambda root: LAYOUT
    try:
        with tempfile.TemporaryDirectory(prefix="manners-gates-") as temporary:
            root = Path(temporary)
            for case, (tree, pkgmeta, budget) in cases.items():
                (root / ".pkgmeta").write_text(pkgmeta, encoding="utf-8")
                archive = root / "Manners-v9.zip"
                with zipfile.ZipFile(archive, "w") as zipped:
                    for path, text in tree.items():
                        zipped.writestr(path, text)
                try:
                    install_package.check_zip(archive, root, budget)
                    out[case] = None
                except install_package.InstallError as error:
                    out[case] = str(error)
    finally:
        install_package.package_layout = old_layout
    return out


def release_workflow_opens_the_zip():
    """release.yml builds the archive without uploading, opens it, and only then
    publishes; and the packager is a commit each time, never a branch."""
    text = (ROOT / ".github" / "workflows" / "release.yml").read_text(encoding="utf-8")
    trial, opened, published = (text.find(part) for part in (
        "args: -d -r ", "install_package.py --check-zip", "- name: " + release.PACKAGE_STEP))
    used = re.findall(r"uses: BigWigsMods/packager@(\S+)", text)
    return -1 < trial < opened < published and len(used) == 2 \
        and all(re.fullmatch(r"[0-9a-f]{40}", version) for version in used)


def release_without_package_step():
    old_run = release.run
    old_find_run = release.find_run
    old_watch = release.watch
    output = io.StringIO()
    # The tag reads back as the checked commit, or the release stops there; the
    # log of the release's run is empty, so no step of it is named.
    sha = "a" * 40
    release.run = lambda args, **kwargs: SimpleNamespace(
        stdout=sha if args[:2] == ["git", "rev-parse"] else "", stderr="", returncode=0)
    release.find_run = lambda *args: (123, "https://example.invalid/run/123")
    release.watch = lambda *args: True
    old_say = release.say
    release.say = lambda text="": output.write(text + "\n")
    try:
        status = release.tag_and_release(
            "9.9.9", "v9.9.9", "Manners 9.9.9", sha, 8, lambda number: None)
    finally:
        release.run = old_run
        release.find_run = old_find_run
        release.watch = old_watch
        release.say = old_say
    return status, output.getvalue()


def tag_targets_checked_commit():
    sha = "a" * 40
    calls = []
    old_run, old_find, old_watch = release.run, release.find_run, release.watch

    def run(args, **kwargs):
        calls.append(args)
        stdout = sha if args[:3] == ["git", "rev-parse", "v9.9.9^{commit}"] else ""
        return SimpleNamespace(stdout=stdout, stderr="", returncode=0)

    release.run = run
    release.find_run = lambda *args: (None, "not needed")
    release.watch = lambda *args: True
    try:
        release.tag_and_release("9.9.9", "v9.9.9", "Manners 9.9.9", sha, 8, lambda number: None)
    finally:
        release.run, release.find_run, release.watch = old_run, old_find, old_watch
    tags = [args for args in calls if args[:3] == ["git", "tag", "-a"]]
    return len(tags) == 1 and tags[0][-1] == sha and ["git", "rev-parse", "v9.9.9^{commit}"] in calls


def missing_combat_tables_are_refused():
    old_client, old_index, old_owners = (
        make_combat_actions.Client, make_combat_actions.index_rows, make_combat_actions.owners)
    fake = SimpleNamespace(names={}, missing=["SpellName"])
    make_combat_actions.Client = lambda *args: fake
    make_combat_actions.index_rows = lambda *args: {}
    make_combat_actions.owners = lambda *args: {}
    try:
        try:
            make_combat_actions.action_rows("vanilla", "/unused")
        except RuntimeError:
            return True
        return False
    finally:
        make_combat_actions.Client, make_combat_actions.index_rows, make_combat_actions.owners = (
            old_client, old_index, old_owners)


def generated_rows_keep_distinct_heal_variants():
    row = lambda key, category, rank: {
        "key": key, "category": category, "ranks": [rank], "needs": {},
    }
    data = {flavour: {} for flavour in make_combat_actions.FLAVOURS}
    data["tbc"]["PRIEST"] = [
        row("combat-self_heal-flash-heal", "self_heal", 43431),
        row("combat-target_heal-flash-heal", "target_heal", 2061),
        row("combat-self_defense-barkskin", "self_defense", 22812),
        row("combat-target_heal-barkskin", "target_heal", 428713),
    ]
    lua = LuaRuntime()
    lua.globals().GENERATED_SOURCE = make_combat_actions.render(data)
    try:
        lua.execute(r"""
local context = {
	MOMENT_SETS = { camelot = {}, vanilla = {}, tbc = {}, mists = {}, mainline = {} },
	MOMENT_DEFAULTS = {}, MOMENT_KEYS = {},
}
MannersAPI = { ModuleContext = function() return context end }
assert(loadstring(GENERATED_SOURCE))()
local rows = context.MOMENT_SETS.tbc.PRIEST or {}
local flash, barkskin = 0, 0
for _, row in ipairs(rows) do
	if row.key:find("flash%-heal") then flash = flash + 1 end
	if row.key:find("barkskin") then barkskin = barkskin + 1 end
end
assert(flash == 2, "Flash Heal variants were collapsed: " .. flash)
assert(barkskin == 1, "Barkskin was duplicated: " .. barkskin)
""")
        return True
    except Exception:
        return False


failures = []

status, output = scenario_parent("", -9)
if status == 0 or "ended with signal 9" not in output:
    failures.append("a killed baseline worker was classified as passing")

status, output = scenario_parent(
    "  release-gates: expected scenario red\nfailures: 1\n", 1)
if status == 0 or "release-gates: expected scenario red" not in output:
    failures.append("an ordinary scenario failure stopped being red")

if not rejected("dead-toc", "Missing.lua"):
    failures.append("a dead packaged TOC reference was accepted")
if not rejected("malformed-toc", "unsafe TOC file"):
    failures.append("a malformed packaged TOC reference was accepted")
if not rejected("malformed-xml", "malformed XML"):
    failures.append("malformed packaged XML was accepted")
if not rejected("dead-library", "Libs\\Test\\Missing.lua"):
    failures.append("a dead packaged library reference was accepted")

verdicts = archive_verdicts()
if verdicts.pop("whole") is not None:
    failures.append("a whole release archive was refused")
for case, fragment in (
        ("a translation is missing", "missing TOC file"), ("a library is missing", "missing libraries"),
        ("a stray picture", "art-urgent.jpg"), ("a seventh folder", "unexpected archive root"),
        ("too large", "ZIP_BUDGET"), ("a library with no version", "no tag or commit"),
        ("a library at its latest", "no tag or commit")):
    if fragment not in (verdicts[case] or ""):
        failures.append("a release archive was let through: %s (%s)" % (case, verdicts[case]))
for library in install_package.unpinned_libraries(ROOT):
    failures.append("%s has no tag and no commit in .pkgmeta: the next release takes whatever it is that day" % library)
if not release_workflow_opens_the_zip():
    failures.append("release.yml publishes a zip nobody opened, or runs the packager from a branch")

status, output = release_without_package_step()
if status == 0 or "Released " in output:
    failures.append("release success was claimed without Package and publish")
elif "without the '%s' step" % release.PACKAGE_STEP not in output:
    failures.append("the release stopped before its missing step was looked for: " + output)
if not tag_targets_checked_commit():
    failures.append("the release tag did not target and verify the checked commit")
if "release-gates.py" not in (ROOT / "tests" / "selftest.py").read_text(encoding="utf-8"):
    failures.append("selftest has no clean baseline for release-gates.py")
if not missing_combat_tables_are_refused():
    failures.append("missing combat tables generated a partial action catalog")
if not generated_rows_keep_distinct_heal_variants():
    failures.append("generated combat rows collapsed distinct heal or duplicate defense variants")

if failures:
    for failure in failures:
        print("  release-gates: " + failure)
    raise SystemExit(1)
print("release-gates: all 21 focused checks passed")
print("RESULT: all checks passed")
