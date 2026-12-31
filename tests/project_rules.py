"""What the repository holds itself to, read from its text alone, in a second.

    python tests/project_rules.py

Run by tests/validate.py (every check, CI) and by tests/release-gates.py, which the
mutations of these rules are judged by. problems() is one line a fault:

- every action a workflow uses names a version or a commit, never a branch;
- a scenario file that lists the looks by hand has them all (H.looks() does), or
  says on the line above why not: "-- some looks: ...";
- a comment in the shipped Lua that names a file names one that exists;
- the failures written down for the other clients (tests/baselines) only shrink;
- every fight card offered to begin with is a card of some client.
"""
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# The lines each baseline may hold: what it held when the number was set (670, 689,
# 1036 and 1128) and a little room. Lower a number when its file shrinks. A new
# scenario that is red off WoW Forever for its two-part names alone is written
# with H.full (tests/scenarios.lua) instead of being written down.
CEILING = {"vanilla": 750, "tbc": 770, "mists": 1130, "mainline": 1220}

PINNED = re.compile(r"(?:v?\d+(?:\.\d+)*|[0-9a-f]{40})$")
# A list this long that names two of the class looks is a list of every look.
MANY_LOOKS = 8


def read(root, path):
    with open(os.path.join(root, path), encoding="utf-8-sig") as f:
        return f.read()


def under(root, pattern):
    return sorted(os.path.relpath(p, root).replace(os.sep, "/")
                  for p in glob.glob(os.path.join(root, pattern), recursive=True))


def unpinned(root):
    for path in under(root, ".github/workflows/*.yml"):
        for n, line in enumerate(read(root, path).splitlines(), 1):
            m = re.match(r"\s*(?:-\s*)?uses:\s*([^\s#]+)", line)
            if m and not m.group(1).startswith("./") and not PINNED.match(m.group(1).rpartition("@")[2]):
                yield "%s:%d: %s is not pinned to a version or a commit" % (path, n, m.group(1))


def short_look_lists(root):
    for path in ["tests/scenarios.lua"] + under(root, "tests/scenarios/*.lua"):
        text = read(root, path)
        for m in re.finditer(r"\{[^{}]*\}", text):
            keys = re.findall(r'"(\w+)"', m.group(0))
            if len(keys) < MANY_LOOKS or not {"warchief", "gearworks"} <= set(keys) or "outline" in keys:
                continue
            start = text.rfind("\n", 0, m.start())
            above = text[text.rfind("\n", 0, max(start, 0)) + 1:max(start, 0)]
            if "some looks:" not in above:
                yield ("%s:%d: a list of looks by hand that leaves some out: use H.looks(), or say why above it"
                       " (\"-- some looks: ...\")" % (path, text.count("\n", 0, m.start()) + 1))


def dead_paths(root):
    for path in under(root, "*.lua") + [p for d in ("Looks", "Modules", "Options", "Prompt")
                                        for p in under(root, d + "/**/*.lua")]:
        for n, line in enumerate(read(root, path).splitlines(), 1):
            at = line.find("--")
            for name in re.findall(r"\b(?:Looks|Modules|Options|Prompt)/[\w/]+\.lua\b", line[at:]) if at >= 0 else ():
                if not os.path.exists(os.path.join(root, name)):
                    yield "%s:%d: names %s, which does not exist" % (path, n, name)


def grown_baselines(root):
    for flavour, most in sorted(CEILING.items()):
        path = "tests/baselines/%s.txt" % flavour
        held = sum(1 for line in read(root, path).splitlines() if line.strip() and not line.startswith("#"))
        if held > most:
            yield ("%s: %d failures written down, %d at most: write the new scenario so that it passes there too"
                   % (path, held, most))


def unknown_starters(root):
    path = "Modules/Combat/MomentsData.lua"
    text = read(root, path)
    keys = set(re.findall(r'"([\w\-]+)"', text[:text.find("ns.MOMENT_STARTERS = {")] + read(root, "Modules/Combat/ActionsData.lua")))
    for key in re.findall(r'"([\w\-]+)"', text[text.find("ns.MOMENT_STARTERS = {"):]):
        if key not in keys:
            yield "%s: offers %s to begin with, which is no fight card of any client" % (path, key)


def problems(root=ROOT):
    return [line for rule in (unpinned, short_look_lists, dead_paths, grown_baselines, unknown_starters) for line in rule(root)]


if __name__ == "__main__":
    found = problems()
    for line in found:
        print("  " + line)
    print("project rules: %s" % ("%d fault(s)" % len(found) if found else "all kept"))
    sys.exit(1 if found else 0)
