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
