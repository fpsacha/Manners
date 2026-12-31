"""Focused regression checks for the release gates."""
import contextlib
import glob
import io
import datetime
import os
from pathlib import Path
import re
import runpy
import shutil
import subprocess
import sys
import tempfile
import time
from types import SimpleNamespace
import zipfile

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
sys.path.insert(0, str(ROOT / "tests"))
import clean_pieces
import housekeeping
import install_package
import jobs
import make_whatsnew
import project_rules
import read_report
import release
import make_combat_actions
import unused_lua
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


def a_dropped_watch_is_not_a_red_run():
    """gh run watch leaves with an error for a lost connection as for a red run."""
    old = release.run, release.say, release.subprocess, release.time

    class Watch:
        def __init__(self, *args, **kwargs):
            pass

        def wait(self, timeout=None):
            return 1

    def ended(answers, step=0):
        left, clock = iter(answers), [0]

        def run(args, **kwargs):
            if "status,conclusion" not in args:
                return SimpleNamespace(returncode=0, stdout='{"jobs":[]}', stderr="")
            said = next(left)
            if said is None:
                return SimpleNamespace(returncode=1, stdout="", stderr="no network")
            return SimpleNamespace(returncode=0, stdout='{"status":"%s","conclusion":"%s"}' % said, stderr="")

        def now():
            clock[0] += step
            return clock[0]

        release.run = run
        release.time = SimpleNamespace(time=now, sleep=lambda seconds: None)
        return release.watch(7, "release")

    release.say = lambda text="": None
    release.subprocess = SimpleNamespace(Popen=Watch, STDOUT=-2, TimeoutExpired=TimeoutError)
    try:
        going = ("in_progress", "")
        return (ended([going, ("completed", "success")]) is True
                and ended([going, ("completed", "failure")]) is False
                and ended([("completed", "failure")]) is False
                and ended([None] * 9, 2000) is None)
    finally:
        release.run, release.say, release.subprocess, release.time = old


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


def rule_breaks():
    """What project_rules.py says of a small tree that breaks each of its rules once."""
    with tempfile.TemporaryDirectory(prefix="manners-rules-") as folder:
        def write(path, text):
            full = os.path.join(folder, path)
            os.makedirs(os.path.dirname(full), exist_ok=True)
            with open(full, "w", encoding="utf-8") as f:
                f.write(text)
        looks = ", ".join('"%s"' % key for key in ("warchief", "gearworks", "a", "b", "c", "d", "e", "f"))
        write(".github/workflows/a.yml", "      - uses: a/pinned@v7.0.1\n        uses: b/commit@%s # v2\n"
              "      - uses: c/branch@master\n" % ("0" * 40))
        write("tests/scenarios.lua", "")
        write("tests/scenarios/a.lua", "local LISTED = { %s }\n-- some looks: these wear a sheet.\nlocal SAID = { %s }\n"
              % (looks, looks))
        write("Core.lua", "-- See Prompt/Gone.lua and Prompt/Here.lua.\n")
        write("Prompt/Here.lua", "")
        write("Modules/Combat/ActionsData.lua", 'Row { key = "a-made-card" }\n')
        write("Modules/Combat/MomentsData.lua", 'Row { key = "blink" }\nns.MOMENT_STARTERS = {\n'
              '	MAGE = { "blink", "a-made-card", "no-card" },\n}\n')
        for flavour, most in project_rules.CEILING.items():
            write("tests/baselines/%s.txt" % flavour,
                  "# a header\n" + "a failure\n" * (most + (flavour == "tbc")))
        return project_rules.problems(folder)


def night(*runs):
    """What housekeeping says of a workflow whose runs were these, the newest first,
    one a day and the newest an hour old."""
    now = datetime.datetime(2026, 12, 20, 12, tzinfo=datetime.timezone.utc)
    made = [{"databaseId": 100 + i, "status": "completed" if how != "running" else "in_progress",
             "conclusion": "" if how == "running" else how,
             "createdAt": (now - datetime.timedelta(days=i, hours=1)).isoformat().replace("+00:00", "Z")}
            for i, how in enumerate(runs) if how]
    return housekeeping.night_words("nightly.yml", made, now) or ""


def issues(**one):
    """What housekeeping says of one open issue, a player's unless it says otherwise."""
    made = {"number": 7, "title": "Bug", "updatedAt": "2026-12-01T00:00:00Z", "labels": [],
            "author": {"login": "somebody"}, "comments": []}
    made.update(one)
    made["labels"] = [{"name": name} for name in made["labels"]]
    made["comments"] = [{"author": {"login": name}} for name in made["comments"]]
    return " | ".join(housekeeping.issue_words([made], datetime.datetime(2026, 12, 20, tzinfo=datetime.timezone.utc)))


def new_version(notes):
    """(the changelog's top after tests/setversion.py 9.9.9 in a copy of what it writes,
    whether release.py then reads the change as the version's alone, and the same once a
    line of code has changed too)."""
    with tempfile.TemporaryDirectory(prefix="manners-setversion-", ignore_cleanup_errors=True) as folder:
        here = Path(folder)
        for name in ["CHANGELOG.md", "WhatsNew.lua", "Prompt/Prompt.lua", "tests/setversion.py", "tools/maketocs.py",
                     "tools/make_whatsnew.py"] + [str(p.relative_to(ROOT)) for p in ROOT.glob("*.toc")] \
                + [str(p.relative_to(ROOT)) for p in ROOT.glob("Modules/*/*.toc")]:
            (here / name).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(ROOT / name, here / name)
        log = here / "CHANGELOG.md"
        old = release.toc_version()
        log.write_text("# Changelog\n\n## Unreleased\n\n" + notes + "\n## %s\n\n*1 December 2026*\n\n"
                       "### Highlights\n- **Before:** this.\n" % old, encoding="utf-8", newline="\n")
        # -B: a __pycache__ left in the copy would be a change of its own in its commits.
        made = subprocess.run([sys.executable, "-B", str(here / "tools" / "make_whatsnew.py")], capture_output=True, text=True)

        def git(*args):
            return subprocess.run(["git", "-c", "user.name=a", "-c", "user.email=a", "-c", "commit.gpgsign=false",
                                   "-c", "core.autocrlf=false", *args], cwd=folder, capture_output=True, text=True).stdout.strip()

        def commit():
            git("add", "-A")
            git("commit", "-q", "-m", "x")
            return git("rev-parse", "HEAD")

        git("init", "-q")
        base = commit()
        done = subprocess.run([sys.executable, "-B", str(here / "tests" / "setversion.py"), "9.9.9"],
                              capture_output=True, text=True)
        if made.returncode or done.returncode:
            return made.stderr + done.stdout + done.stderr, None, None
        top = log.read_text(encoding="utf-8").partition("## " + old)[0]
        sha = commit()
        real = release.run
        release.run = lambda args, **kwargs: subprocess.run(args, cwd=folder, capture_output=True, text=True,
                                                            encoding="utf-8")
        try:
            alone = release.version_only(base, sha, old, "9.9.9")
            with open(here / "Prompt" / "Prompt.lua", "a", encoding="utf-8", newline="\n") as f:
                f.write("local more = true\n")
            more = release.version_only(base, commit(), old, "9.9.9")
        finally:
            release.run = real
        return top, alone, more


def off_every_branch():
    """What housekeeping says of a worktree on no branch: with a commit of its own, and
    with none."""
    with tempfile.TemporaryDirectory(prefix="manners-worktree-") as folder:
        def git(*args):
            subprocess.run(["git", "-c", "user.name=a", "-c", "user.email=a@example.invalid", *args],
                           cwd=folder, capture_output=True, check=True)
        git("init", "-q")
        git("commit", "-q", "--allow-empty", "-m", "one")
        git("checkout", "-q", "--detach")
        bare = housekeeping.detached(folder)
        git("commit", "-q", "--allow-empty", "-m", "two")
        return housekeeping.detached(folder), bare


def swept():
    """The folders left of five in a temporary folder, after a sweep of one name."""
    old_temp = tempfile.tempdir
    with tempfile.TemporaryDirectory(prefix="manners-sweep-") as folder:
        tempfile.tempdir = folder
        try:
            for name, days in (("manners-selftest-old", 2), ("manners-selftest-new", 0), ("manners-selftest-trace", 9),
                               ("manners-other-old", 9)):
                path = os.path.join(folder, name)
                os.mkdir(path)
                os.utime(path, (time.time() - days * 86400,) * 2)
            jobs.sweep("manners-selftest-")
            return sorted(os.listdir(folder))
        finally:
            tempfile.tempdir = old_temp


def scratch_of_a_run():
    """What a scenario run leaves in the temporary folder it was given."""
    with tempfile.TemporaryDirectory(prefix="manners-leaves-") as folder:
        env = dict(os.environ, TEMP=folder, TMP=folder, TMPDIR=folder, MANNERS_SCENARIO_JOBS="1")
        done = subprocess.run([sys.executable, str(ROOT / "tests" / "runscenarios.py"), "--file", "glow-light.lua"],
                              capture_output=True, text=True, encoding="utf-8", errors="replace", env=env)
        return done.returncode, os.listdir(folder)


def kept_pieces():
    with tempfile.TemporaryDirectory(prefix="manners-clean-") as folder:
        path = os.path.join(folder, "trace", "clean.json")
        none = clean_pieces.kept(path, "a tree")
        clean_pieces.keep(path, "a tree", {"thank.lua": 2.5})
        return none, clean_pieces.kept(path, "a tree"), clean_pieces.kept(path, "another tree")


def stale_unused_name():
    """unused_lua.py's status and words with a name on its list that no file has."""
    known, argv, output = unused_lua.known_unused, sys.argv, io.StringIO()
    names = known() | {"Core.lua:local:neverThere"}
    unused_lua.known_unused = lambda: names
    sys.argv = ["unused_lua.py"]
    try:
        with contextlib.redirect_stdout(output):
            return unused_lua.main(), output.getvalue()
    finally:
        unused_lua.known_unused, sys.argv = known, argv


failures = []

broken = rule_breaks()
for said, fault in (("a.yml:3: c/branch@master is not pinned", "an action that follows a branch was accepted"),
                    ("a.lua:1: a list of looks by hand", "a list of looks that leaves some out was accepted"),
                    ("Core.lua:1: names Prompt/Gone.lua", "a comment naming a file that is not there was accepted"),
                    ("tbc.txt: %d failures" % (project_rules.CEILING["tbc"] + 1), "a baseline that grew was accepted"),
                    ("offers no-card to begin with", "a first card that no client has was accepted")):
    if not any(said in line for line in broken):
        failures.append(fault)
if len(broken) > 5:
    failures.append("the project rules object to what keeps them: " + " | ".join(broken))
for line in project_rules.problems():
    failures.append("a project rule is broken: " + line)

if "red since 2026-12-18 (3 runs): gh run view 100 --log-failed" not in night("failure", "failure", "timed_out", "success"):
    failures.append("a workflow red for three nights was not told: " + night("failure", "failure", "timed_out", "success"))
if "red since 2026-12-19 (1 run)" not in night("cancelled", "failure", "success"):
    failures.append("a cancelled run hid the red one before it: " + night("cancelled", "failure", "success"))
if "last green on 2026-12-17" not in night("running", None, "cancelled", "success"):
    failures.append("a workflow with nothing green for days was not told")
if night("success", "failure") or night("running", "success", "failure"):
    failures.append("a workflow green last night was called red")

if "no answer yet" not in issues(labels=["bug"]) or "no answer yet" not in issues(labels=["bug", "player"]):
    failures.append("an issue nobody has answered was passed over")
if "no player label" not in issues(labels=["bug"], comments=["fpsacha"]):
    failures.append("an answered issue with no player label was passed over")
if "waiting 19 days" not in issues(labels=["player", "waiting"], comments=["fpsacha"]):
    failures.append("a player's silence of weeks was passed over")
if issues(labels=["player"], comments=["fpsacha"]) or issues(author={"login": "fpsacha"}):
    failures.append("an answered issue, or one the owner opened, was called open work")

today = datetime.date.today()
today = "*%d %s %d*" % (today.day, make_whatsnew.MONTHS[today.month - 1], today.year)
notes = "### Highlights\n- **A thing:** it works.\n"
top, alone, more = new_version(notes)
if "## 9.9.9\n\n%s\n\n### Highlights" % today not in top:
    failures.append("setversion.py left a release with no day under its heading: " + top)
if not alone:
    failures.append("release.py waits for CI again on a commit that only sets the version")
if more:
    failures.append("release.py took a changed line of code for the version alone")
top = new_version("*2 December 2026*\n\n" + notes)[0]
if "*2 December 2026*" not in top or top.count("2026*") != 1:
    failures.append("setversion.py wrote a second day over the one in the notes: " + top)
many = "## Unreleased\n\n### Fixes\n" + "- **A thing:** it works.\n" * 21
if not make_whatsnew.too_long(many + "\n## 1.0.0\n") or make_whatsnew.too_long(many.replace("- ", "", 1) + "## 1.0.0\n"):
    failures.append("release notes of more than twenty entries were let through")
whole = "## 1.0.0\n\n### Highlights\n- One.\n\n### Every fix: thanks\n" + "- Two.\n" * 30
if make_whatsnew.too_long(whole.replace("1.0.0", "Unreleased")):
    failures.append("the whole list of fixes counts as the notes the game shows")
if [s[0] for s in make_whatsnew.releases(whole)[0]["sections"]] != ["Highlights"]:
    failures.append("the whole list of fixes is shown in the game")

own, bare = off_every_branch()
if "holds 1 commit(s) nothing else has" not in own or "holds nothing of its own" not in bare:
    failures.append("a worktree on no branch with commits of its own was passed over: %s | %s" % (own, bare))

import audit_api
import audit_apis
for tool in (audit_api, audit_apis):
    if "Modules/Combat/CureFight.lua" not in tool.addon_files():
        failures.append("%s.py does not read the modules" % tool.__name__)
with contextlib.redirect_stdout(io.StringIO()):
    hunted = runpy.run_path(str(ROOT / "tests" / "bughunt.py"))["FILES"]
if "Modules/Combat/CureFight.lua" not in hunted:
    failures.append("bughunt.py does not read the modules")

nightly = (ROOT / ".github" / "workflows" / "nightly.yml").read_text(encoding="utf-8")
client, _, check = nightly.partition("\n  client-data:\n")[2].partition("\n  release-check:\n")
if "clients_watch.py" not in client or "check.py --release" not in check or "clients_watch.py" in check \
        or "\n    needs:" in client + check:
    failures.append("a new game build stops the nightly check of the addon")

if swept() != ["manners-other-old", "manners-selftest-new", "manners-selftest-trace"]:
    failures.append("the sweep left a killed run's folder, or took one that is not its own: %s" % swept())
status, left = scratch_of_a_run()
if status or left:
    failures.append("a scenario run left its folders behind: exit %s, %s" % (status, left))

if kept_pieces() != ({}, {"thank.lua": 2.5}, {}):
    failures.append("the green pieces of one tree were taken for another's: %s" % (kept_pieces(),))

status, output = stale_unused_name()
if status == 0 or "Core.lua:local:neverThere" not in output:
    failures.append("unused_lua.py kept a known name that is gone")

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
if not a_dropped_watch_is_not_a_red_run():
    failures.append("a dropped watch of the release build was read as a red run")
if not tag_targets_checked_commit():
    failures.append("the release tag did not target and verify the checked commit")
if "release-gates.py" not in (ROOT / "tests" / "selftest.py").read_text(encoding="utf-8"):
    failures.append("selftest has no clean baseline for release-gates.py")
if not missing_combat_tables_are_refused():
    failures.append("missing combat tables generated a partial action catalog")
if not generated_rows_keep_distinct_heal_variants():
    failures.append("generated combat rows collapsed distinct heal or duplicate defense variants")

report = read_report.read(Path(read_report.SAMPLE).read_text(encoding="utf-8"))[0]
if not any(" MARK held back: " in line for line in report["why"]):
    failures.append("read_report.py leaves out what held the prompt back when a player marked the moment")

if failures:
    for failure in failures:
        print("  release-gates: " + failure)
    raise SystemExit(1)
print("release-gates: every focused check passed")
print("RESULT: all checks passed")
