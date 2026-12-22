# The third pass over the suites, the tools and the workflows (tests/, tools/,
# .github/workflows): each fault put back has to be caught by the check that names it.
# What is about the project rather than the addon is judged by tests/release-gates.py.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
G = "release-gates.py"

# ------------------------------------------------ the looks
mutate("tests/scenarios.lua",
       "\t\t\tif not look.native then rest[#rest + 1] = key end\n",
       "\t\t\tif not look.native and look.category ~= \"minimal\" then rest[#rest + 1] = key end\n",
       "third-suite: the list of every look leaves some out",
       expect="third-suite: every look the picker offers is on the list the checks share",
       script=S)

# ------------------------------------------------ the combat prompt in a report
mutate("Options/BugReport.lua",
       "\tfor _, line in ipairs(ns.Moments and ns.Moments.MarkWords() or {}) do ns.Trail(\"MARK\", line) end\n",
       "",
       "third-suite: a mark leaves the combat prompt out",
       expect="third-suite: a mark says of each combat button whether it is lit", script=S)
mutate("Core.lua",
       "\tif words then ns.Trail(\"fight\", \"fight summary, combat prompt: \" .. words) end\n",
       "",
       "third-suite: a fight's summary leaves the combat prompt out",
       expect="third-suite: a fight's end says what each combat button saw", script=S)
mutate("Selftest.lua",
       "\t\tif row.idle then\n",
       "\t\tif true then\n",
       "third-suite: the self-test lists no combat button",
       expect="third-suite: the self-test goes over the combat prompt's buttons", script=S)

# ------------------------------------------------ the project's own rules (tests/project_rules.py)
mutate("tests/project_rules.py",
       'PINNED = re.compile(r"(?:v?\\d+(?:\\.\\d+)*|[0-9a-f]{40})$")\n',
       'PINNED = re.compile(r"\\w")\n',
       "third-suite: an action may follow a branch",
       expect="release-gates: an action that follows a branch was accepted", script=G)
mutate(".github/workflows/release.yml",
       "BigWigsMods/packager@01e8631a69c69d7654c788d152630d5fed9e3812 # v2.7.0",
       "BigWigsMods/packager@master",
       "third-suite: the packager follows its main branch",
       expect="BigWigsMods/packager@master is not pinned", script=G)
mutate("tests/project_rules.py",
       "            if \"some looks:\" not in above:\n",
       "            if False:\n",
       "third-suite: a list of looks by hand may leave some out",
       expect="release-gates: a list of looks that leaves some out was accepted", script=G)
mutate("tests/project_rules.py",
       "                if not os.path.exists(os.path.join(root, name)):\n",
       "                if False:\n",
       "third-suite: a comment may name a file that is gone",
       expect="release-gates: a comment naming a file that is not there was accepted", script=G)
mutate("tests/project_rules.py",
       "        if held > most:\n",
       "        if False:\n",
       "third-suite: a baseline may grow",
       expect="release-gates: a baseline that grew was accepted", script=G)

# ------------------------------------------------ the nights, the scratch and the worktrees
mutate("tools/housekeeping.py",
       "        red.append(r)\n",
       "        pass\n",
       "third-suite: a red night tells nobody",
       expect="release-gates: a workflow red for three nights was not told", script=G)
mutate("tools/housekeeping.py",
       " and r.get(\"conclusion\") != \"cancelled\"),\n",
       "),\n",
       "third-suite: a cancelled night counts as a verdict",
       expect="release-gates: a cancelled run hid the red one before it", script=G)
mutate("tools/housekeeping.py",
       "    if (now - when(green)).days >= NIGHT_DAYS:\n",
       "    if False:\n",
       "third-suite: nights that stopped finishing are not told",
       expect="release-gates: a workflow with nothing green for days was not told", script=G)
mutate("tools/housekeeping.py",
       "    if own and int(own) > 0:\n",
       "    if False:\n",
       "third-suite: a worktree's commits on no branch are passed over",
       expect="release-gates: a worktree on no branch with commits of its own was passed over", script=G)
mutate("tools/jobs.py",
       "                if os.path.isdir(path) and time.time() - os.path.getmtime(path) > hours * 3600:\n",
       "                if False:\n",
       "third-suite: a killed run's folder stays",
       expect="release-gates: the sweep left a killed run's folder", script=G)
mutate("tests/runscenarios.py",
       "atexit.register(shutil.rmtree, _scratch, ignore_errors=True)\n",
       "",
       "third-suite: the scenarios' folders stay behind",
       expect="release-gates: a scenario run left its folders behind", script=G)
mutate("tests/clean_pieces.py",
       "        if held[\"tree\"] != tree:\n",
       "        if False:\n",
       "third-suite: a part believes the green pieces of another tree",
       expect="release-gates: the green pieces of one tree were taken for another's", script=G)
mutate(".github/workflows/nightly.yml",
       "  release-check:\n    runs-on",
       "  release-check:\n    needs: client-data\n    runs-on",
       "third-suite: the nightly check waits for the client tables",
       expect="release-gates: a new game build stops the nightly check of the addon", script=G)

# ------------------------------------------------ the audits read the modules
mutate("tools/lint.py",
       "    sources = [maketocs.SOURCE] + [source for source, _ in maketocs.MODULES]\n",
       "    sources = [maketocs.SOURCE]\n",
       "third-suite: the audits read the core alone",
       expect="release-gates: audit_api.py does not read the modules", script=G)

# ------------------------------------------------ what a scan does in Lua alone
mutate("Core.lua",
       "\t\tif family.bagged and not auto then\n",
       "\t\tif false then\n",
       "third-suite: every scan walks the hundreds of things a bag may hold",
       expect="calls of the addon's own functions per scan, over the budget", script=S)

# ------------------------------------------------ the people off WoW Forever
mutate("tests/scenarios.lua",
       "\treturn Mock.surnames and name or (name:match(\"^%S+\"))\n",
       "\treturn name\n",
       "third-suite: a scenario's people keep two names on every client",
       expect="third-suite: a person has one name off WoW Forever", script=S)
