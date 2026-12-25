"""Which of the addon's lines no scenario ever runs.

    python tools/coverage.py                         # the whole suite, then the report
    python tools/coverage.py --file ask.lua --file asked.lua --only Ask.lua
    python tools/coverage.py --part 3/20 --out DIR   # one share of the pieces, kept in DIR
    python tools/coverage.py --merge DIR             # add up what --out kept, and report
    python tools/coverage.py --merge DIR --lines Queue.lua     # that file's lines, with their text
    python tools/coverage.py --merge DIR --who Queue.lua:4084  # the pieces that run a line
    python tools/coverage.py --merge DIR --json OUT.json

A line that runs is not a line that is checked: tests/selftest.py says whether a
fault on it is caught. A line that never runs is checked by nothing at all, and
that is what this lists: somewhere to look for a missing scenario, or for code
nothing reaches any more.

The suite runs a piece at a time (a share of scenarios.lua, or one topic file),
each with `runscenarios.py --coverage`, about seven times slower than without:
some three hours of one core for the whole of it, so .github/workflows/coverage.yml
does it in parts (gh workflow run coverage.yml --ref <branch>). `--jobs N` as
everywhere (tools/jobs.py). `--flavour NAME` runs it as another client.

What counts as a line is what Lua 5.1's own compiler says holds an instruction,
so a comment, a blank or the inside of a long table's row is none.
"""
import argparse, glob, gzip, json, os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import jobs
import lua51_limits

SHARDS = 8


def pieces(files=None):
    """[(name, runscenarios arguments)], the biggest first so that a part gets a
    like share of the big files and of the small."""
    extras = sorted(glob.glob(os.path.join(ROOT, "tests", "scenarios", "*.lua")),
                    key=lambda p: (-os.path.getsize(p), os.path.basename(p)))
    out = [("scenarios.lua %d/%d" % (i, SHARDS),
            ["--file", "scenarios.lua", "--shard", "%d/%d" % (i, SHARDS)]) for i in range(SHARDS)]
    out += [(os.path.basename(p), ["--file", os.path.basename(p)]) for p in extras]
    if files:
        out = [(n, a) for n, a in out if n.split(" ")[0] in files]
        if not out:
            sys.exit("coverage.py: no such scenario file: " + ", ".join(sorted(files)))
    return out


def addon_files():
    """Every Lua file the game loads: the source toc's and the modules'."""
    out = []
    for toc in [os.path.join(ROOT, "Manners.toc")] + sorted(
            glob.glob(os.path.join(ROOT, "Modules", "*", "Manners_*.toc"))):
        base = os.path.basename(toc)[:-4]
        folder = os.path.relpath(os.path.dirname(toc), ROOT).replace("\\", "/")
        if folder != "." and base != "Manners_" + os.path.basename(folder):
            continue
        for line in open(toc, encoding="utf-8"):
            name = line.strip().replace("\\", "/")
            if name.endswith(".lua") and not name.startswith("#"):
                path = name if folder == "." else folder + "/" + name
                if not path.startswith("Libs/") and os.path.exists(os.path.join(ROOT, path)):
                    out.append(path)
    return out


def executable(path):
    """{prototype's first line: its lines} for one file."""
    out = {}
    for f in lua51_limits.functions(os.path.join(ROOT, path)):
        out.setdefault(f.line, set()).update(f.lines)
    return out


def run(todo, workers, flavour, keep):
    """Run the pieces; {piece: {"Queue.lua:120": [lines left]}}."""
    env = dict(os.environ, MANNERS_SCENARIO_JOBS="1", PYTHONIOENCODING="utf-8")
    out, red = {}, []
    with tempfile.TemporaryDirectory(prefix="manners-coverage-") as folder:
        def one(piece):
            name, args = piece
            path = os.path.join(folder, name.replace("/", "-").replace(" ", "_") + ".json")
            extra = ["--flavour", flavour] if flavour else []
            done = subprocess.run([sys.executable, os.path.join(ROOT, "tests", "runscenarios.py"),
                                   "--coverage", path, "--jobs", "1"] + args + extra, env=env,
                                  capture_output=True, text=True, encoding="utf-8", errors="replace")
            if done.returncode and not flavour:
                red.append(name)
            if not os.path.exists(path):
                sys.stderr.write("coverage.py: %s kept nothing:\n%s\n" % (name, (done.stdout + done.stderr)[-600:]))
                return name, None
            return name, json.load(open(path, encoding="utf-8"))
        with ThreadPoolExecutor(max_workers=workers) as pool:
            for n, (name, left) in enumerate(pool.map(one, todo), 1):
                if left is not None:
                    out[name] = left
                    if keep:
                        os.makedirs(keep, exist_ok=True)
                        with gzip.open(os.path.join(keep, name.replace("/", "-").replace(" ", "_") + ".json.gz"),
                                       "wt", encoding="utf-8") as f:
                            json.dump({"piece": name, "left": left}, f)
                sys.stderr.write("\r%d of %d pieces" % (n, len(todo)))
        sys.stderr.write("\n")
    if red:
        print("red with the hook on (a time limit, or a scenario that is red anyway): " + ", ".join(sorted(red)))
    return out


def merge(folder):
    out = {}
    for path in glob.glob(os.path.join(folder, "**", "*.json.gz"), recursive=True):
        with gzip.open(path, "rt", encoding="utf-8") as f:
            kept = json.load(f)
        out[kept["piece"]] = kept["left"]
    if not out:
        sys.exit("coverage.py: nothing kept in " + folder)
    return out


def ranges(lines):
    out, start, last = [], None, None
    for n in sorted(lines):
        if last is not None and n == last + 1:
            last = n
            continue
        if start is not None:
            out.append((start, last))
        start = last = n
    if start is not None:
        out.append((start, last))
    return out


def says(pairs):
    return " ".join(str(a) if a == b else "%d-%d" % (a, b) for a, b in pairs)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--file", action="append", help="only this scenario file (repeatable)")
    ap.add_argument("--only", action="append", help="report on this addon file alone (repeatable)")
    ap.add_argument("--part", help="I/K: the I-th of K shares of the pieces (from 1)")
    ap.add_argument("--out", help="keep each piece's answer in this folder")
    ap.add_argument("--merge", help="no run: add up what --out kept here")
    ap.add_argument("--lines", action="append", help="print this addon file's lines that never ran (repeatable)")
    ap.add_argument("--who", help="FILE:LINE: the pieces that run it")
    ap.add_argument("--json", help="write the whole answer here")
    ap.add_argument("--flavour", help="as this client")
    ap.add_argument("--jobs", type=int, default=0)
    args = ap.parse_args()

    if args.merge:
        got = merge(args.merge)
    else:
        todo = pieces(set(args.file) if args.file else None)
        if args.part:
            i, k = (int(n) for n in args.part.split("/"))
            if not 1 <= i <= k:
                ap.error("--part I/K needs 1 <= I <= K")
            todo = [p for n, p in enumerate(todo) if n % k == i - 1]
        got = run(todo, args.jobs or jobs.default_jobs(), args.flavour, args.out)
        if args.part:
            return 0

    files = addon_files()
    every = {path: executable(path) for path in files}
    ran = {path: set() for path in files}
    who = {}
    want = None
    if args.who:
        name, line = args.who.rsplit(":", 1)
        want = (name, int(line))
    for piece, left in got.items():
        for key, missing in left.items():
            path, first = key.rsplit(":", 1)
            protos = every.get(path)
            if protos is None or int(first) not in protos:
                continue
            hit = protos[int(first)] - set(missing)
            ran[path] |= hit
            if want and path == want[0] and want[1] in hit:
                who[piece] = True
    if want:
        print("%s: %s" % (args.who, ", ".join(sorted(who)) or "no scenario runs it"))
        return 0

    answer, total, reached = {}, 0, 0
    for path in files:
        lines = set().union(*every[path].values()) if every[path] else set()
        never = lines - ran[path]
        whole = sorted(first for first, own in every[path].items() if first and own and not own & ran[path])
        answer[path] = {"lines": len(lines), "never": sorted(never), "functions": whole}
        total += len(lines)
        reached += len(lines) - len(never)
    if args.json:
        json.dump(answer, open(args.json, "w", encoding="utf-8"))
    shown = [p for p in files if not args.only or p in args.only]
    if args.lines:
        for path in args.lines:
            text = open(os.path.join(ROOT, path), encoding="utf-8").read().split("\n")
            print("== %s: %d of %d lines never run" % (path, len(answer[path]["never"]), answer[path]["lines"]))
            for a, b in ranges(answer[path]["never"]):
                for n in range(a, b + 1):
                    print("%6d  %s" % (n, text[n - 1].replace("\t", "  ")[:150]))
        return 0
    for path in sorted(shown, key=lambda p: -len(answer[p]["never"])):
        a = answer[path]
        if a["never"]:
            print("%5.1f%%  %-44s %4d never run: %s" % (100.0 * (a["lines"] - len(a["never"])) / a["lines"], path,
                                                       len(a["never"]), says(ranges(a["never"]))[:400]))
    print("%d piece(s): %d of %d lines run (%.1f%%), %d function(s) never called" % (
        len(got), reached, total, 100.0 * reached / total, sum(len(a["functions"]) for a in answer.values())))
    return 0


if __name__ == "__main__":
    sys.exit(main())
