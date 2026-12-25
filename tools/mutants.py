"""Break the addon a little, anywhere, and see whether a scenario notices.

    python tools/mutants.py --cover DIR --sites                     # how many places, by file and kind
    python tools/mutants.py --cover DIR --sample 40 --files Queue.lua
    python tools/mutants.py --cover DIR --sample 2000 --part 3/17 --out found.json --jobs 3
    python tools/mutants.py --show found.json [...]                 # read the answers back

tests/mutations/ holds the faults somebody thought of: each puts back a bug that
was fixed, and names the check that must catch it. This makes the ones nobody
thought of. Each is one small change on a line some scenario runs
(tools/coverage.py, whose kept answers DIR holds):

  guard   one part of a condition stops counting: `if a and b then` as `if a and
          true then`, `if a or b` as `if a or false`, a condition of one part as
          `false` (the branch never taken)
  edge    < as <=, > as >=, and back: off by one at the limit
  call    a call that stands alone on its line is left out
  field   a write to a field is left out
  bool    `return true` as `return false`, and back

A fault no scenario noticed means one of three things: a check is missing, the
code does nothing (it can go), or the change makes no difference (`a and b` where
b follows from a). Only a reader can tell which, so nothing here fails a build.

A mutant is judged by the scenario files that run its line, a few at a time and
the likeliest first: the topics of the hand-written mutations that sit nearest,
then the files that run it among the fewest lines, up to --files-most of them and
--seconds. "unnoticed" therefore means by those, and the answer says how many
there were and how many run the line in all.
"""
import argparse, glob, gzip, json, os, random, re, shutil, subprocess, sys, tempfile, time
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import coverage
import jobs

# Generated data, the lines of the pools and what only draws: a fault there is no
# decision gone wrong.
SKIP = re.compile(r"^(Looks/|Phrases\.lua|Buffs\.lua|Foods\.lua|Consumables\.lua|Pets\.lua|Talents\.lua|Locales/"
                  r"|WhatsNew\.lua|Selftest|Modules/Combat/(ActionsData|ImpairData|UninterruptibleData|MomentCardArt)\.lua"
                  r"|Modules/Pets/BeastFoods\.lua|Modules/Achievements/(Art|Banner|Board|Records|Standing|Strip|Place)\.lua"
                  r"|Prompt/(Effects|Panel|MoveBar)\.lua|Options/Window/)")
# Words for a report or a log line: leaving one out changes nothing a player does.
TALK = re.compile(r"ns\.Trail\(|ns\.Guard\(\"probe|:Print\(|:Reply\(|\bsay\(|SetText|SetTexture|SetVertexColor|SetAlpha"
                  r"|SetPoint|SetSize|SetWidth|SetHeight|ClearAllPoints|SetFont|SetShadow|SetJustify|SetTexCoord")

# A look at whether something is there at all (a client without the function, a module
# not loaded): every client the tests play has it, so a fault there always goes unseen.
THERE = re.compile(r"""^(?:not\s+)?(?:type\([\w.:\[\]]+\)\s*[~=]=\s*"\w+"|(?:ns|C_\w+|_G|[A-Z]\w+)(?:\.\w+)?)$""")

TOKEN = re.compile(r"""
    (?P<comment>--\[(?P<c>=*)\[.*?\](?P=c)\]|--[^\n]*)
  | (?P<long>\[(?P<l>=*)\[.*?\](?P=l)\])
  | (?P<string>"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*')
  | (?P<number>0[xX][0-9a-fA-F]+|\d+\.?\d*(?:[eE][+-]?\d+)?|\.\d+)
  | (?P<name>[A-Za-z_]\w*)
  | (?P<op>\.\.\.|\.\.|==|~=|<=|>=|[-+*/%^\#<>=(){}\[\];:,.])
""", re.X | re.S)


def tokens(text):
    out, line, at = [], 1, 0
    for m in TOKEN.finditer(text):
        line += text.count("\n", at, m.start())
        at = m.start()
        kind = m.lastgroup if m.lastgroup not in ("c", "l") else None
        for k in ("comment", "long", "string", "number", "name", "op"):
            if m.group(k) is not None:
                kind = k
                break
        if kind != "comment":
            out.append((kind, m.group(0), m.start(), m.end(), line))
    return out


def conditions(toks):
    """(first token, one past the last) of every condition between if/elseif/while and
    its then/do, but for one with a function written inside it."""
    for i, t in enumerate(toks):
        if t[0] == "name" and t[1] in ("if", "elseif", "while"):
            end = "do" if t[1] == "while" else "then"
            for j in range(i + 1, len(toks)):
                if toks[j][0] == "name" and toks[j][1] in ("function", "if"):
                    break
                if toks[j][0] == "name" and toks[j][1] == end:
                    if j > i + 1:
                        yield i + 1, j
                    break


def parts(toks, a, b):
    """The operands of the condition's own and/or, not those inside brackets:
    [(first, one past last, "and" | "or" | None)]."""
    ors, depth, start = [], 0, a
    for i in range(a, b):
        word = toks[i][1]
        if word in "([{" and toks[i][0] == "op":
            depth += 1
        elif word in ")]}" and toks[i][0] == "op":
            depth -= 1
        elif depth == 0 and word == "or" and toks[i][0] == "name":
            ors.append((start, i))
            start = i + 1
    ors.append((start, b))
    out = []
    for x, y in ors:
        ands, depth, start = [], 0, x
        for i in range(x, y):
            word = toks[i][1]
            if word in "([{" and toks[i][0] == "op":
                depth += 1
            elif word in ")]}" and toks[i][0] == "op":
                depth -= 1
            elif depth == 0 and word == "and" and toks[i][0] == "name":
                ands.append((start, i))
                start = i + 1
        ands.append((start, y))
        if len(ands) > 1:
            out += [(p, q, "and") for p, q in ands]
        if len(ors) > 1:
            out.append((x, y, "or"))
    return out or [(a, b, None)]


CALL = re.compile(r"^\t+[A-Za-z_][\w.]*(?::\w+)?\(.*\)$")
FIELD = re.compile(r"^\t+[A-Za-z_]\w*(?:\.\w+|\[[^\]=]+\])+ = [^=].*$")
BOOL = re.compile(r"\breturn (true|false)\b(?! *[,.]| and| or| ==)")
EDGE = {"<": "<=", "<=": "<", ">": ">=", ">=": ">"}


def balanced(line):
    toks = tokens(line)
    depth = 0
    for kind, word, *_ in toks:
        if kind == "op" and word in "([{":
            depth += 1
        elif kind == "op" and word in ")]}":
            depth -= 1
            if depth < 0:
                return False
    return depth == 0 and not any(k == "name" and w == "function" for k, w, *_ in toks)


def sites(path, text):
    """Every change this can make to one file: dicts of path, line, kind, start, end, new."""
    out = []
    toks = tokens(text)

    def add(kind, line, start, end, new):
        out.append({"path": path, "line": line, "kind": kind, "start": start, "end": end, "new": new,
                    "old": text[start:end]})
    for a, b in conditions(toks):
        for p, q, joined in parts(toks, a, b):
            neutral = "true" if joined == "and" else "false"
            was = text[toks[p][2]:toks[q - 1][3]] if q > p else "true"
            if was not in ("true", "false") and not THERE.match(was):
                add("guard", toks[p][4], toks[p][2], toks[q - 1][3], neutral)
    for i, (kind, word, start, end, line) in enumerate(toks):
        if kind == "op" and word in EDGE and i:
            add("edge", line, start, end, EDGE[word])
    offset = 0
    before = ""
    for n, line in enumerate(text.split("\n"), 1):
        code = line.rstrip()
        # Not the inside of a call or a table spread over lines.
        inside = before.rstrip().endswith((",", "(", "{", "=", " and", " or", "..", "+", "-", "not"))
        if not inside and balanced(code):
            if CALL.match(code) and not code.lstrip().startswith(("return", "if ", "local ")):
                add("call", n, offset + len(line) - len(line.lstrip("\t")), offset + len(code), "do end")
            elif FIELD.match(code) and not code.endswith((" and", " or", "..", ",")):
                add("field", n, offset + len(line) - len(line.lstrip("\t")), offset + len(code), "do end")
        for m in BOOL.finditer(code.split("--")[0]):
            add("bool", n, offset + m.start(1), offset + m.end(1), "false" if m.group(1) == "true" else "true")
        if code.strip() and not code.lstrip().startswith("--"):
            before = code.split(" -- ")[0]
        offset += len(line) + 1
    return out


def coverage_index(folder):
    """{addon file: {line: [pieces that run it]}} from tools/coverage.py's kept answers."""
    got = coverage.merge(folder)
    every, out = {}, {}
    for piece, left in got.items():
        for key, missing in left.items():
            path, first = key.rsplit(":", 1)
            if path not in every:
                every[path] = coverage.executable(path) if os.path.exists(os.path.join(ROOT, path)) else {}
            hit = every[path].get(int(first), set()) - set(missing)
            lines = out.setdefault(path, {})
            for line in hit:
                lines.setdefault(line, set()).add(piece)
    return out


def topics_near():
    """{addon file: [(line, scenario file)]}: where the hand-written mutations sit, by
    tests/selftest.py's own list."""
    import anchors_for
    out = {}
    try:
        found = anchors_for.load() if hasattr(anchors_for, "load") else None
    except Exception:
        found = None
    if not found:
        text = {}
        for py in glob.glob(os.path.join(ROOT, "tests", "mutations", "*.py")):
            stem = os.path.splitext(os.path.basename(py))[0] + ".lua"
            if not os.path.exists(os.path.join(ROOT, "tests", "scenarios", stem)):
                continue
            made = []
            scope = {"mutate": lambda path, old, new, label, **_: made.append((path, old)), "__file__": py}
            try:
                exec(compile(open(py, encoding="utf-8").read(), py, "exec"), scope)
            except Exception:
                continue
            for path, old in made:
                if not path.endswith(".lua"):
                    continue
                if path not in text:
                    full = os.path.join(ROOT, path)
                    text[path] = open(full, encoding="utf-8").read() if os.path.exists(full) else ""
                at = text[path].find(old)
                if at >= 0:
                    out.setdefault(path, []).append((text[path].count("\n", 0, at) + 1, stem))
    return out


def order(site, pieces, near, sizes):
    """The pieces that run this line, the likeliest to notice first."""
    close = {}
    for line, stem in near.get(site["path"], ()):
        d = abs(line - site["line"])
        if d < close.get(stem, 10 ** 9):
            close[stem] = d

    def rank(piece):
        d = close.get(piece)
        if d is not None and d <= 150:
            return (0, d)
        return (1, sizes.get(piece, 10 ** 7) + (10 ** 6 if piece.startswith("scenarios.lua") else 0))
    return sorted(pieces, key=rank)


class Tree:
    """A copy of the addon a mutant is written into, one a worker."""

    def __init__(self, folder):
        self.root = os.path.join(folder, "tree-%d-%d" % (os.getpid(), id(self)))
        shutil.copytree(ROOT, self.root, ignore=shutil.ignore_patterns(".git", "art", ".claude", "coverage", "*.zip"))

    def judge(self, site, ordered, most, seconds, env):
        path = os.path.join(self.root, site["path"])
        with open(path, encoding="utf-8", newline="") as f:
            clean = f.read()
        text = clean[:site["start"]] + site["new"] + clean[site["end"]:]
        try:
            with open(path, "w", encoding="utf-8", newline="") as f:
                f.write(text)
            began, tried, size = time.time(), 0, 3
            while tried < min(most, len(ordered)) and time.time() - began < seconds:
                batch = ordered[tried:tried + size]
                shards = [p for p in batch if p.startswith("scenarios.lua")]
                files = [p for p in batch if not p.startswith("scenarios.lua")]
                runs = [["--file", "scenarios.lua", "--shard", p.split(" ")[1]] for p in shards]
                if files:
                    runs.insert(0, [a for p in files for a in ("--file", p)])
                for args in runs:
                    try:
                        done = subprocess.run([sys.executable, os.path.join(self.root, "tests", "runscenarios.py"),
                                               "--jobs", "1"] + args, env=env, capture_output=True, text=True,
                                              encoding="utf-8", errors="replace", timeout=max(60, seconds))
                    except subprocess.TimeoutExpired:
                        return "noticed", "it never ended", tried + len(batch)
                    if done.returncode:
                        lines = [l.strip() for l in done.stdout.split("\n") if l.startswith("  ") or "ERROR" in l]
                        return "noticed", (lines or [done.stderr.strip()[-200:]])[0][:200], tried + len(batch)
                tried += len(batch)
                size = 6
            return "unnoticed", "", tried
        finally:
            with open(path, "w", encoding="utf-8", newline="") as f:
                f.write(clean)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--cover", help="the folder tools/coverage.py --out kept")
    ap.add_argument("--files", action="append", help="only this addon file (repeatable)")
    ap.add_argument("--lines", help="A-B: only these lines of it")
    ap.add_argument("--sites", action="store_true", help="count the places and stop")
    ap.add_argument("--sample", type=int, default=100)
    ap.add_argument("--seed", type=int, default=41)
    ap.add_argument("--part", help="I/K: a share of the sample (from 1)")
    ap.add_argument("--files-most", type=int, default=24, help="scenario files a mutant is shown at most")
    ap.add_argument("--seconds", type=int, default=150, help="and for how long")
    ap.add_argument("--out", help="write the answers here")
    ap.add_argument("--show", nargs="+", help="print kept answers and stop")
    ap.add_argument("--jobs", type=int, default=0)
    args = ap.parse_args()

    if args.show:
        rows = [r for p in args.show for r in json.load(open(p, encoding="utf-8"))]
        lost = [r for r in rows if r["verdict"] == "unnoticed"]
        for r in sorted(lost, key=lambda r: (r["path"], r["line"])):
            print("%s:%d %-5s %r -> %s  (%d of %d files)" % (r["path"], r["line"], r["kind"], r["old"][:110], r["new"],
                                                             r["tried"], r["runs"]))
        print("%d mutants, %d unnoticed" % (len(rows), len(lost)))
        return 0

    if not args.cover:
        ap.error("--cover DIR is needed (tools/coverage.py --out DIR)")
    index = coverage_index(args.cover)
    all_sites = []
    for path in coverage.addon_files():
        if SKIP.match(path) and not (args.files and path in args.files):
            continue
        if args.files and path not in args.files:
            continue
        with open(os.path.join(ROOT, path), encoding="utf-8", newline="") as f:
            text = f.read()
        rows = text.split("\n")
        lines = index.get(path, {})
        for s in sites(path, text):
            if s["line"] in lines and not TALK.search(rows[s["line"] - 1]):
                if args.lines:
                    a, b = (int(n) for n in args.lines.split("-"))
                    if not a <= s["line"] <= b:
                        continue
                all_sites.append(s)
    if args.sites:
        count = {}
        for s in all_sites:
            count.setdefault(s["path"], {}).setdefault(s["kind"], 0)
            count[s["path"]][s["kind"]] += 1
        for path in sorted(count, key=lambda p: -sum(count[p].values())):
            print("%5d  %-44s %s" % (sum(count[path].values()), path, count[path]))
        print("%d places" % len(all_sites))
        return 0
    pick = random.Random(args.seed)
    pick.shuffle(all_sites)
    chosen = all_sites[:args.sample]
    if args.part:
        i, k = (int(n) for n in args.part.split("/"))
        chosen = [s for n, s in enumerate(chosen) if n % k == i - 1]
    near = topics_near()
    sizes = {os.path.basename(p): os.path.getsize(p) for p in glob.glob(os.path.join(ROOT, "tests", "scenarios", "*.lua"))}
    env = dict(os.environ, MANNERS_SCENARIO_JOBS="1", PYTHONIOENCODING="utf-8")
    workers = args.jobs or jobs.default_jobs()
    answers = []
    with tempfile.TemporaryDirectory(prefix="manners-mutants-") as folder:
        free = [Tree(folder) for _ in range(workers)]

        def one(site):
            tree = free.pop()
            try:
                pieces = index[site["path"]][site["line"]]
                ordered = order(site, pieces, near, sizes)
                verdict, by, tried = tree.judge(site, ordered, args.files_most, args.seconds, env)
                return dict(site, verdict=verdict, by=by, tried=tried, runs=len(pieces))
            finally:
                free.append(tree)
        with ThreadPoolExecutor(max_workers=workers) as pool:
            for n, a in enumerate(pool.map(one, chosen), 1):
                answers.append(a)
                if a["verdict"] == "unnoticed" or n % 20 == 0:
                    print("%d/%d %s:%d %s %r -> %s: %s" % (n, len(chosen), a["path"], a["line"], a["kind"], a["old"][:80],
                                                          a["new"], a["verdict"]), flush=True)
                if args.out:
                    json.dump(answers, open(args.out, "w", encoding="utf-8"))
    lost = sum(a["verdict"] == "unnoticed" for a in answers)
    print("%d mutants: %d noticed, %d unnoticed" % (len(answers), len(answers) - lost, lost))
    return 0


if __name__ == "__main__":
    sys.exit(main())
