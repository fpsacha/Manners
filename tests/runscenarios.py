"""Run the scenarios: tests/scenarios.lua, then every tests/scenarios/*.lua.

With no arguments every scenario runs, spread over one process per core but
two. The rest narrows a run, which is what selftest.py does to judge one
mutation by the scenarios its check lives in rather than by the whole suite:

  --scenario NAME   only scenarios loaded under this name (repeatable)
  --file FILE       only scenarios in this file -- scenarios.lua or a file in
                    tests/scenarios/ -- (repeatable); other extras files are not
                    run at all
  --select PATH     the same from a JSON file: {"scenarios": [...], "files": [...]}
  --shard I/K       only names that hash to I of K (tracing in parallel)
  --trace PATH      write which scenario was running on each line of the
                    scenario files, and which file each name is loaded in
  --coverage PATH   write the addon's lines this run never reached, as
                    {file: [lines]} (tools/coverage.py runs the whole suite
                    this way, a scenario file at a time, and adds it up)
  --catalog PATH    record the call sites and names of admitted loads in a
                    --file run, without tracing every Lua instruction
  --jobs N          how many processes the whole suite is spread over (1: one
                    process, as it used to run)
  --flavour NAME    make NAME the client Mock.reset() starts from instead of
                    camelot (MANNERS_MOCK_FLAVOUR in the environment does the
                    same): the whole suite as Classic Era is --flavour vanilla.
                    A diagnostic: scenarios about Camelot's own scrolls,
                    surnames and secrets go red off Camelot by design.
  --baseline        with --flavour: compare the failures with the ones written
                    down in tests/baselines/<flavour>.txt and print only what
                    changed -- failures that are not in it, and entries in it
                    that pass now. Exits 1 on anything new.
  --update-baseline with --flavour: run, and write the failures down in
                    tests/baselines/<flavour>.txt as the new baseline.
  --part I/K        with --baseline or --update-baseline: only the I-th of K
                    pieces of the whole suite (0 <= I < K), so one client's
                    suite can be compared, or written down, piece by piece
                    (tools/check.py --release runs the pieces side by side).
                    The baseline is kept in sections, one per piece of work
                    (a shard of scenarios.lua, a topic file), so a part
                    compares and rewrites only its own sections.
                    --file does the same for the files named.

A scenario that is left out gets nil from load(), which every scenario reads as
"skip". A narrowed run that admits nothing at all fails, so a selection that no
longer names anything cannot pass for a green one.

Every scenario loads the whole addon afresh, and compiling its source was most
of what a scenario cost: each file is now compiled once per process and loaded
again from its bytecode (see "compiled once" below).
"""
import glob, json, sys, os, re, time
# A failure line can hold any language a locale scenario read (a CJK client's text),
# and a console on a legacy code page (cp1252 here) cannot print it: the run died
# with UnicodeEncodeError instead of saying which scenario failed.
for _stream in (sys.stdout, sys.stderr):
    if hasattr(_stream, "reconfigure"):
        _stream.reconfigure(encoding="utf-8", errors="replace")
# Lua 5.1, because that is what the game runs. On the newer default the
# suites passed a build that could not load in game: 5.1 allows a function
# 60 upvalues where 5.4 allows 255, and Prompt:Create() had 69 (beta.6).
from lupa import lua51 as lupa

ADDON_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCENARIOS = os.path.join(ADDON_DIR, "tests", "scenarios.lua")
BASELINES = os.path.join(ADDON_DIR, "tests", "baselines")

names = files = shard = trace_path = catalog_path = coverage_path = baseline = part = None
args = sys.argv[1:]
while args:
    flag = args.pop(0)
    if flag in ("--baseline", "--update-baseline"):
        baseline = flag[2:]
        continue
    value = args.pop(0) if args else None
    if value is None:
        sys.exit("runscenarios.py: %s needs a value" % flag)
    if flag == "--scenario":
        names = (names or set()) | {value}
    elif flag == "--file":
        files = (files or set()) | {value if value.endswith(".lua") else value + ".lua"}
    elif flag == "--select":
        chosen = json.load(open(value, encoding="utf-8"))
        if chosen.get("scenarios") is not None:
            names = (names or set()) | set(chosen["scenarios"])
        if chosen.get("files") is not None:
            files = (files or set()) | set(chosen["files"])
    elif flag == "--shard":
        i, k = value.split("/")
        shard = (int(i), int(k))
    elif flag == "--trace":
        trace_path = value
    elif flag == "--catalog":
        catalog_path = value
    elif flag == "--coverage":
        coverage_path = value
    elif flag == "--part":
        i, k = value.split("/")
        part = (int(i), int(k))
        if not 0 <= part[0] < part[1]:
            sys.exit("runscenarios.py: --part I/K needs 0 <= I < K")
    elif flag == "--jobs":
        os.environ["MANNERS_SCENARIO_JOBS"] = value
    elif flag == "--flavour":
        os.environ["MANNERS_MOCK_FLAVOUR"] = value
    else:
        sys.exit("runscenarios.py: unknown argument %s" % flag)

FLAVOUR = os.environ.get("MANNERS_MOCK_FLAVOUR") or "camelot"
# A name spelt wrong beside a right one ran the right one alone and came back green.
_absent = sorted(f for f in files or () if f != "scenarios.lua"
                 and not os.path.exists(os.path.join(ADDON_DIR, "tests", "scenarios", f)))
if _absent:
    sys.exit("runscenarios.py: no such scenario file: " + ", ".join(_absent))
if catalog_path and (not files or trace_path or baseline):
    sys.exit("runscenarios.py: --catalog requires --file and cannot be combined with --trace or a baseline")
if coverage_path and (trace_path or catalog_path or baseline):
    sys.exit("runscenarios.py: --coverage goes with no --trace, --catalog or baseline: one hook at a time")
if baseline and (names is not None or shard is not None or trace_path or (files is not None and part)):
    # A narrowed run would read every baseline entry it did not run as fixed.
    sys.exit("runscenarios.py: --%s compares whole pieces of the suite, so it takes no"
             " --scenario, --shard or --trace (--part and --file each name pieces)" % baseline)
if part and not baseline:
    sys.exit("runscenarios.py: --part goes with --baseline or --update-baseline")


# ------------------------------------------------------------ the baselines
# Off Camelot the suite is red by design (see --flavour), and a list of a few
# hundred failures is unreadable as a diff. A baseline is that list written
# down once, so a run as Classic Era can say what is new since. Each failure
# line is normalised first, so the same failure reads the same between runs
# and between machines: no table or function addresses, no paths, no line
# numbers inside an error (an edit above the line moves them), no timings,
# and not the addon's own version, which the bug report and /manners debug
# print and every release changes.
with open(os.path.join(ADDON_DIR, "Manners.toc"), encoding="utf-8") as toc:
    _VERSION = re.search(r"^## Version:\s*(\S+)", toc.read(), re.M)
# Digits and dots on neither side; a colour code ("|cffffffff1.7.3|r") is fine.
if _VERSION:
    # Right after a colour code ("|cffffd100" ends in a digit) counts as a start.
    _VERSION = re.compile(r"(?:(?<=\|c[0-9A-Fa-f]{8})|(?<![\d.]))" + re.escape(_VERSION.group(1)) + r"(?![\d.])")
_ADDRESS = re.compile(r"\b(table|function|thread|userdata|cdata): (?:0x)?[0-9A-Fa-f]{6,}")
# A path to a .lua file, kept to its name: Lua shortens a long one in an error
# message to "...<its last 57 characters>", which cut where it likes.
_PATH = re.compile(r"[^\s'\"()\[\]]*[\\/]([^\\/\s'\"()\[\]]+\.lua)\b")
_LINE_NO = re.compile(r"(\.lua\"?\]?):\d+\b")
_TIMING = re.compile(r"\b\d+(?:\.\d+)?\s?(ms|s|seconds?)\b")
_CLIENT_BUILD = re.compile(r"(\bbuild=)\d+(?:\.\d+)+")
_CLIENT_REPORT_BUILD = re.compile(r"(\bclient \d+\.\d+\.\d+)\s+\(\d+\)")
_HARNESS = ("SCENARIO HARNESS ERROR", "LOADFILE")


def failure_lines(lines):
    """The failure lines of a run's output: indented ones, and a harness error.
    A failure message that runs over several lines counts each indented one,
    whichever process printed it."""
    return [l for l in lines if (l.startswith("  ") and l.strip()) or l.startswith(_HARNESS)]


def normalise(line):
    line = _PATH.sub(r"\1", line.strip())
    line = _ADDRESS.sub(r"\1: ADDR", line)
    line = _LINE_NO.sub(r"\1:N", line)
    line = _CLIENT_BUILD.sub(r"\1CLIENT_BUILD", line)
    line = _CLIENT_REPORT_BUILD.sub(r"\1 (CLIENT_BUILD)", line)
    if _VERSION:
        line = _VERSION.sub("VERSION", line)
    return _TIMING.sub(r"T \1", line)


# A baseline file is a header of "#" lines, then one section per piece of
# work the run is made of, "## <piece>" (baseline_tasks below: a shard of
# scenarios.lua, or one topic file), each holding that piece's failures,
# normalised and sorted. A failure is known only in the section of the piece
# that printed it, so a red that moves to another file reads as new. Lines
# above the first "##" (the flat list the file used to be) count as known in
# every piece until the file is next written whole.
def read_baseline(path):
    flat, sections, current = [], {}, None
    if not os.path.exists(path):
        return False, flat, sections
    for raw in open(path, encoding="utf-8"):
        line = raw.rstrip("\n")
        if line.startswith("## "):
            current = line[3:].strip()
            sections.setdefault(current, [])
        elif line.strip() and not line.startswith("#"):
            (sections[current] if current is not None else flat).append(normalise(line))
    return True, flat, sections


def write_baseline(path, sections):
    os.makedirs(BASELINES, exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="") as f:
        f.write("# The scenarios that fail when the whole suite runs as %s, normalised,\n"
                "# one section per piece of the run (a shard of scenarios.lua, a topic file).\n"
                "# Written by: python tests/runscenarios.py --flavour %s --update-baseline [--part I/K]\n"
                "# Read by:    python tests/runscenarios.py --flavour %s --baseline [--part I/K]\n"
                "#             and tools/check.py --release, which fails on a line not in here\n"
                % (FLAVOUR, FLAVOUR, FLAVOUR))
        for key in sorted(sections, key=task_order):
            if not sections[key]:
                continue
            f.write("## %s\n" % key)
            for line in sections[key]:
                f.write(line + "\n")


def compare_with_baseline(per_task, whole):
    """Print what changed against the flavour's baseline; the exit status.
    per_task: {piece: [output lines]} for the pieces this run ran; whole: True
    when that is every piece."""
    path = os.path.join(BASELINES, FLAVOUR + ".txt")
    rel = os.path.relpath(path, ADDON_DIR).replace("\\", "/")
    now = {key: sorted({normalise(l) for l in failure_lines(lines)}) for key, lines in per_task.items()}
    exists, flat, sections = read_baseline(path)
    which = "" if whole else " (%s: %d pieces)" % ("part %d/%d" % part if part else ", ".join(sorted(files)),
                                                   len(per_task))
    if baseline == "update-baseline":
        if not whole and flat:
            # A flat list cannot be split by piece: it is written whole once.
            print("runscenarios.py: %s is still a flat list; write it whole once"
                  " (--update-baseline with no --part)" % rel)
            return 1
        if whole:
            sections = {}
        sections.update(now)
        write_baseline(path, sections)
        print("baseline %s%s: %d failures written to %s"
              % (FLAVOUR, which, sum(len(v) for v in now.values()), rel))
        return 0
    if not exists:
        if FLAVOUR == "camelot":
            print("(no %s: on Camelot the whole suite is green, so every failure is new)" % rel)
        else:
            print("(no %s yet: every failure is new; --update-baseline writes it)" % rel)
    flat_known = set(flat)
    new, fixed, known_count, failing = [], [], 0, 0
    for key in sorted(now, key=task_order):
        mine = set(sections.get(key, ()))
        known = mine | flat_known
        known_count += len(mine)
        failing += len(now[key])
        new += [(key, l) for l in now[key] if l not in known]
        fixed += [(key, l) for l in sorted(mine) if l not in set(now[key])]
    if whole:
        # A section for a piece that no longer exists: its file is gone.
        for key in sorted(set(sections) - set(now), key=task_order):
            known_count += len(sections[key])
            fixed += [(key, l) for l in sections[key]]
        known_count += len(flat)
    print("=== scenarios as %s, against %s%s ===" % (FLAVOUR, rel, which))
    if new:
        print("not in the baseline:")
        for key, line in new:
            print("  [%s] %s" % (key, line))
    if fixed:
        print("in the baseline, passing now (--update-baseline takes them out):")
        for key, line in fixed:
            print("  [%s] %s" % (key, line))
    print("baseline %s%s: %d failing, %d written down, %d new, %d passing now"
          % (FLAVOUR, which, failing, known_count, len(new), len(fixed)))
    return 1 if new else 0


# The whole suite runs in worker processes. Give each worker several bundles
# to pull from a common queue. A worker that finishes the main file early
# can then take a share of the hundreds of topic files too.
# The output and the exit status are the same shape as one process's, since
# CI and selftest.py read them. selftest.py runs many suites at once and sets
# MANNERS_SCENARIO_JOBS=1 for them, so it never fans out twice. Two cores are
# left free by default, so the machine stays usable during a run.
#
# A baseline is always taken in the same pieces, whatever --jobs says: off
# Camelot a scenario can throw past every guard (SCENARIO HARNESS ERROR), which
# ends its process there, and what that takes down with it depends on what
# shares the process. So scenarios.lua in BASELINE_SHARDS shards and every
# other file on its own, which also keeps one throw from hiding a whole file.
BASELINE_SHARDS = 8


def baseline_tasks():
    """The pieces a baseline run is made of, in a fixed order: [(piece, args)],
    the shards of scenarios.lua, then the topic files biggest first, so a run
    does not end waiting on one started last."""
    extras = glob.glob(os.path.join(ADDON_DIR, "tests", "scenarios", "*.lua"))
    tasks = [("scenarios.lua %d/%d" % (i, BASELINE_SHARDS),
              ["--file", "scenarios.lua", "--shard", "%d/%d" % (i, BASELINE_SHARDS)])
             for i in range(BASELINE_SHARDS)]
    tasks += [(os.path.basename(p), ["--file", os.path.basename(p)])
              for p in sorted(extras, key=lambda p: (-os.path.getsize(p), os.path.basename(p)))]
    return tasks


def task_order(key):
    """Sections in a file sorted the same way whatever wrote them."""
    return (0, key) if key.startswith("scenarios.lua ") else (1, key)


# The default is tools/jobs.py's: the cores less two, no more than the free
# memory allows, no more than MANNERS_JOBS.
sys.path.insert(0, os.path.join(ADDON_DIR, "tools"))
import jobs
sys.path.pop(0)

JOBS = int(os.environ.get("MANNERS_SCENARIO_JOBS") or 0) or jobs.default_jobs()
if (JOBS > 1 or baseline) and names is None and (files is None or baseline) and shard is None \
        and trace_path is None and coverage_path is None:
    import subprocess
    from concurrent.futures import ThreadPoolExecutor
    here = os.path.abspath(__file__)
    extras = sorted(glob.glob(os.path.join(ADDON_DIR, "tests", "scenarios", "*.lua")))
    keys = None
    if baseline:
        pieces = baseline_tasks()
        # A part takes every K-th piece: the pieces go biggest first, so each
        # part gets a like share of the big files and of the small.
        if part:
            pieces = [t for n, t in enumerate(pieces) if n % part[1] == part[0]]
        if files is not None:
            pieces = [t for t in pieces if t[0].split(" ")[0] in files]
            if not pieces:
                sys.exit("runscenarios.py: no such scenario file: " + ", ".join(sorted(files)))
        keys = [key for key, _ in pieces]
        tasks = [a for _, a in pieces]
    else:
        shards = max(1, JOBS // 6)
        tasks = [["--file", "scenarios.lua", "--shard", "%d/%d" % (i, shards)] for i in range(shards)]
        # This small file generates hundreds of cases in nested loops.
        # Start it early, by itself, so it never holds up another bundle.
        picker = os.path.join(ADDON_DIR, "tests", "scenarios", "hunt38-picker.lua")
        if picker in extras:
            extras.remove(picker)
            tasks.append(["--file", os.path.basename(picker)])
        bins = [[] for _ in range(min(len(extras), JOBS * 4))]
        sizes = [0] * len(bins)
        for path in sorted(extras, key=os.path.getsize, reverse=True):
            k = sizes.index(min(sizes))
            bins[k] += ["--file", os.path.basename(path)]
            sizes[k] += os.path.getsize(path)
        tasks += [b for b in bins if b]
    env = dict(os.environ, MANNERS_SCENARIO_JOBS="1", PYTHONIOENCODING="utf-8")

    def work(args):
        r = subprocess.run([sys.executable, here] + args, capture_output=True, text=True,
                           encoding="utf-8", errors="replace", env=env)
        return r.stdout + r.stderr, r.returncode

    with ThreadPoolExecutor(max_workers=JOBS) as pool:
        results = list(pool.map(work, tasks))
    lines, failures, broken = [], 0, False
    per_task = {}
    for n, (text, code) in enumerate(results):
        mine = per_task.setdefault(keys[n], []) if keys else None
        saw_result = False
        for line in text.splitlines():
            if line.startswith("failures:"):
                saw_result = True
                failures += int(line.split(":", 1)[1] or 0)
            elif line in ("=== scenarios ===", "all scenarios clean") or line.startswith("narrowed:") \
                    or line == "  (narrowed run): no scenario matched the selection" or not line.strip():
                continue
            else:
                lines.append(line)
                if mine is not None:
                    mine.append(line)
                if line.startswith(_HARNESS) or "Traceback" in line:
                    broken = True
        if not saw_result or code not in (0, 1):
            label = keys[n] if keys else " ".join(tasks[n])
            detail = "signal %d" % -code if code < 0 else "exit code %d" % code
            line = "SCENARIO HARNESS ERROR: worker %s ended with %s and no result" % (label, detail)
            lines.append(line)
            if mine is not None:
                mine.append(line)
            broken = True
    if baseline:
        sys.exit(compare_with_baseline(per_task, part is None and files is None))
    print("=== scenarios ===")
    for line in lines:
        print(line)
    if failures == 0 and not broken:
        print("all scenarios clean")
    print("failures: %d" % failures)
    sys.exit(1 if failures or broken else 0)

# The scenarios that run a generator make a folder each in the temporary folder
# and can only empty it (os.remove takes no folder on Windows): 7,000 of them lay
# there in December 2026. This process gets a folder of its own, so they all go
# with it; the ones a killed run left are swept by the next.
import atexit, shutil, tempfile
jobs.sweep("manners-run-")
_scratch = tempfile.mkdtemp(prefix="manners-run-")
atexit.register(shutil.rmtree, _scratch, ignore_errors=True)
os.environ["TEMP"] = os.environ["TMP"] = os.environ["TMPDIR"] = _scratch

L = lupa.LuaRuntime(unpack_returned_tuples=True)
# This process's own name for scratch folders: a scenario that runs a generator
# named its folder by the second alone, and two runs of one tree started in the
# same second (a piece and a trace shard, two clients) wrote over each other.
L.globals().MANNERS_RUN_ID = str(os.getpid())
out = []
L.globals().print = lambda *a: out.append(" ".join(str(x) for x in a))
# Read by tests/mockapi.lua's Mock.reset(); the workers above inherit it
# through the environment.
if os.environ.get("MANNERS_MOCK_FLAVOUR"):
    L.globals().MOCK_DEFAULT_FLAVOUR = os.environ["MANNERS_MOCK_FLAVOUR"]

# The manifest loader in scenarios.lua keeps compiled addon chunks. A test
# that calls loadfile directly still gets a fresh function each time. Keep
# the first chunk and only serialize it on a second request for that file.
#
# Nothing in the suites writes a file it then loads, and a mutation is a run
# of its own; were a file to change during a run anyway, the bytecode kept
# would be stale, so that is checked at the end (by its modification time)
# and fails the run rather than passing on the old text.
_run_started = time.time()
compiled = L.eval(r"""function()
	local compile, dump, undump = loadfile, string.dump, loadstring
	local kept = {}
	loadfile = function(path)
		local saved = path and kept[path]
		if saved then
			if type(saved) == "function" then
				saved = dump(saved)
				kept[path] = saved
			end
			return undump(saved, "@" .. path)
		end
		local chunk, err = compile(path)
		if chunk and path then kept[path] = chunk end
		return chunk, err
	end
	return kept
end""")()

run = L.eval("function(path, dir, extras) "
             "local f, err = loadfile(path) "
             "if not f then return 'LOADFILE: ' .. tostring(err) end "
             "local ok, e = pcall(f, dir, extras) "
             "if not ok then return 'SCENARIO HARNESS ERROR: ' .. tostring(e) end "
             "return nil end")

# The admission test lives in Lua so a load() costs no trip into Python. It
# counts what it lets through, for the "admitted nothing" failure below.
narrowed = names is not None or files is not None or shard is not None
admitted = L.eval("{ count = 0 }")
if narrowed:
    L.globals().SCENARIO_RUN = L.eval("{}")
    L.globals().SCENARIO_RUN.admit = L.eval("""function(names, files, shardI, shardK, admitted)
		local function hash(s)
			local h = 0
			for i = 1, #s do h = (h * 31 + s:byte(i)) % 1000003 end
			return h
		end
		return function(name, file)
			if files and not files[file] then return false end
			if names and not names[name] then return false end
			if shardK and hash(name) % shardK ~= shardI then return false end
			admitted.count = admitted.count + 1
			return true
		end
	end""")(L.table_from({n: True for n in names}) if names is not None else None,
            L.table_from({f: True for f in files}) if files is not None else None,
            shard[0] if shard else None, shard[1] if shard else None, admitted)

# Capture the lines of the helpers and their callers only at load time.
# The suggestions these produce are verified separately on an unmodified
# tree before the mutation is tried. The regular trace stays independent.
catalog = None
if catalog_path:
    catalog = L.eval(r"""function(run)
        local sites, admit = {}, run.admit
        run.admit = function(name, file)
            if not admit(name, file) then return false end
            sites[file] = sites[file] or {}
            local lines = sites[file][name] or {}
            sites[file][name] = lines
            local depth = 2
            while true do
                local frame = debug.getinfo(depth, "Sl")
                if not frame then break end
                if frame.currentline > 0 and frame.source:match("[/\\]([^/\\]+)$") == file then
                    lines[frame.currentline] = true
                end
                depth = depth + 1
            end
            return true
        end
        return sites
    end""")(L.globals().SCENARIO_RUN)

# The trace: notes, for every line of a scenario file that runs, which
# scenario was the last one loaded. selftest.py reads it to find the scenarios
# a check's text sits in.
#
# It used to be a line hook asking debug.getinfo(2, "S") on every line, the
# addon's included: a call, a table and a source name built for each, which
# made a run eight times slower. Only lines of the scenario files are wanted,
# so the line hook is now on only while one of their functions is running. A
# call/return hook switches it: on a call, the function called decides; on a
# return, the one returned to does. Each function is looked up once (getinfo
# "f", then "S" the first time it is seen) and remembered, so the addon's own
# lines cost nothing and its calls a lookup. The same lines and the same names
# come out -- tests/README.md says how that was checked.
#
# Two details keep it exact. In a tail call Lua 5.1 keeps no frame for the
# caller, so a return can land on a "(tail call)" level with no function;
# that return changes nothing, and the "tail return" events that follow it --
# the last of which sees the real caller -- decide instead. And a C function
# (pcall, string.gsub, sort) runs no lines: calling one or returning into one
# leaves the hook as it was, and its own return decides on the way out. That
# includes pcall catching an error, which unwinds the frames between without
# a return event of their own -- pcall itself still returns.
trace = None
if trace_path:
    trace = L.eval(r"""function(run)
		local hits, names, base = {}, {}, {}
		local current = "(before any scenario)"
		local getinfo, sethook = debug.getinfo, debug.sethook
		run.loaded = function(name, file)
			current = name
			local where = names[name]
			if not where then where = {} names[name] = where end
			where[file] = true
		end
		-- The line table of the scenario file running now, nil outside them.
		local lines, hook = nil, nil
		-- What each function is: 0 for a C function, false for one outside the
		-- scenario files, else its file's line table.
		local kind = setmetatable({}, { __mode = "k" })
		hook = function(event, line)
			if event == "line" then
				local seen = lines[line]
				if not seen then seen = {} lines[line] = seen end
				seen[current] = true
				return
			end
			local info
			if event == "call" then
				info = getinfo(2, "f")
			elseif event == "return" or event == "tail return" then
				info = getinfo(3, "f")
			else
				return
			end
			local fn = info and info.func
			if not fn then return end
			local k = kind[fn]
			if k == nil then
				local s = getinfo(fn, "S")
				if s.what == "C" then
					k = 0
				else
					local b = base[s.source]
					if b == nil then
						b = s.source:match("[/\\]tests[/\\]scenarios[/\\]([^/\\]+%.lua)$")
							or (s.source:match("[/\\]tests[/\\]scenarios%.lua$") and "scenarios.lua") or false
						base[s.source] = b
					end
					k = false
					if b then
						k = hits[b]
						if not k then k = {} hits[b] = k end
					end
				end
				kind[fn] = k
			end
			if k == 0 then return end
			if k then
				if not lines then sethook(hook, "crl") end
				lines = k
			elseif lines then
				lines = nil
				sethook(hook, "cr")
			end
		end
		sethook(hook, "cr")
		return { hits = hits, names = names }
	end""")
    if L.globals().SCENARIO_RUN is None:
        L.globals().SCENARIO_RUN = L.eval("{}")
    trace = trace(L.globals().SCENARIO_RUN)

# The coverage: which of the addon's lines this run reached. A line hook on
# every line costs too much for the whole suite, so a function is watched only
# until each of its lines has run once: `left` is what one prototype (a file and
# the line it starts on) has not run yet, counted down, and at nothing left its
# calls cost a lookup and its lines nothing. The call and return hook decides
# whose lines are watched, as the trace's does above (and for its reasons).
coverage = None
if coverage_path:
    coverage = L.eval(r"""function(root)
		local getinfo, sethook = debug.getinfo, debug.sethook
		local protos, kind = {}, setmetatable({}, { __mode = "k" })
		root = root:gsub("\\", "/"):lower()
		local now, hook = nil, nil
		local function Kind(fn)
			local s = getinfo(fn, "S")
			if s.what == "C" then return 0 end
			local path = s.source:gsub("^@", ""):gsub("\\", "/")
			if path:sub(1, #root):lower() ~= root then return false end
			path = path:sub(#root + 1):gsub("^/", "")
			if path:find("^tests/") or path:find("^tools/") or path:find("^Libs/") then return false end
			local key = path .. ":" .. s.linedefined
			local proto = protos[key]
			if not proto then
				proto = { path = path, first = s.linedefined, left = {}, n = 0 }
				for line in pairs(getinfo(fn, "L").activelines or {}) do
					proto.left[line] = true
					proto.n = proto.n + 1
				end
				protos[key] = proto
			end
			return proto
		end
		hook = function(event, line)
			if event == "line" then
				if now.left[line] then
					now.left[line] = nil
					now.n = now.n - 1
					if now.n == 0 then
						now = nil
						sethook(hook, "cr")
					end
				end
				return
			end
			local info
			if event == "call" then
				info = getinfo(2, "f")
			elseif event == "return" or event == "tail return" then
				info = getinfo(3, "f")
			else
				return
			end
			local fn = info and info.func
			if not fn then return end
			local k = kind[fn]
			if k == nil then
				k = Kind(fn)
				kind[fn] = k
			end
			if k == 0 then return end
			if k and k.n > 0 then
				if not now then sethook(hook, "crl") end
				now = k
			elseif now then
				now = nil
				sethook(hook, "cr")
			end
		end
		sethook(hook, "cr")
		return protos
	end""")(ADDON_DIR.rstrip("/\\"))

# Scenarios kept in files of their own, one per topic, so that two pieces of
# work adding scenarios do not both append to the end of scenarios.lua. They
# run after the main file, in name order, with its helpers handed to them.
EXTRAS = sorted(glob.glob(os.path.join(ADDON_DIR, "tests", "scenarios", "*.lua")))
if files is not None:
    EXTRAS = [p for p in EXTRAS if os.path.basename(p) in files]
err = run(SCENARIOS, ADDON_DIR, L.table_from(EXTRAS))

if catalog is not None:
    with open(catalog_path, "w", encoding="utf-8") as output:
        json.dump({f: {name: sorted(lines.keys()) for name, lines in items.items()}
                   for f, items in catalog.items()}, output)

if trace is not None:
    L.execute("debug.sethook()")
    as_lists = lambda t: {k: sorted(v.keys()) for k, v in t.items()}
    hits = {"%s:%d" % (f, n): sorted(seen.keys())
            for f, t in trace.hits.items() for n, seen in t.items()}
    json.dump({"lines": hits, "names": as_lists(trace.names)},
              open(trace_path, "w", encoding="utf-8"))

if coverage is not None:
    L.execute("debug.sethook()")
    # The lines each prototype that ran has left, and which prototypes ran at
    # all: one that never did is not here, and tools/coverage.py knows it from
    # the file's own bytecode.
    json.dump({key: sorted(proto.left.keys()) for key, proto in coverage.items()},
              open(coverage_path, "w", encoding="utf-8"))

# The bytecode kept above stands for the file as it was when first loaded.
stale = sorted(p for p in compiled.keys()
               if os.path.exists(p) and os.path.getmtime(p) >= _run_started)
if stale and not err:
    err = ("SCENARIO HARNESS ERROR: changed during the run, so its compiled copy"
           " was stale: " + ", ".join(os.path.relpath(p, ADDON_DIR) for p in stale))

for line in out:
    print(line)
if err:
    print(err)
    sys.exit(1)

failed = any(l.startswith("failures:") and l != "failures: 0" for l in out)
if narrowed:
    print("narrowed: %d scenario loads admitted" % admitted.count)
    if admitted.count == 0 and not failed:
        # Printed as a failure line would be, so selftest.py shows it as what
        # fired instead of reading the silence as a clean run.
        print("  (narrowed run): no scenario matched the selection")
        sys.exit(1)
sys.exit(1 if failed else 0)
