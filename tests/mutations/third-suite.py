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
