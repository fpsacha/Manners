# Mutations for the sweep of 26 December 2026: tests/scenarios/sweep42.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Favours.lua',
       ('\t\tif plain(UnitExists(token)) then ns.nameplateUnits[token] = true end\n'),
       ('\t\tif false then ns.nameplateUnits[token] = true end\n'),
       'sweep42: plates are not read again after a loading screen',
       expect='sweep42: a plate that stood through a loading screen is still known', script=S)
