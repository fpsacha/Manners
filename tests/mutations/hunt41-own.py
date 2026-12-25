# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-own.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Core.lua',
       ('\t\t\t\tand keptLeft[spell.key] == false then\n'),
       ('\t\t\t\tthen\n'),
       'hunt41-own: a loading screen makes two elixirs a clash',
       expect='hunt41-own: camelot: two elixirs back after a loading screen are no clash', script=S)

mutate('Core.lua',
       ('\t\t\tif folded then return nil end\n'),
       "",
       'hunt41-own: a folded skill window is no Fishing',
       expect="hunt41-own: vanilla: a lure is offered with the skill window's headers folded", script=S)
