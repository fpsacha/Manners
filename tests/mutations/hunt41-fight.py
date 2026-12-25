# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-fight.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Prompt/Rows.lua',
       ('\t\t\telseif i < last or i <= keep then\n'),
       ('\t\t\telseif i < last then\n'),
       'hunt41-fight: the list above loses its last line',
       expect='hunt41-fight: list above, the cursor on line 2 keeps its person when line 3 leaves', script=S)

mutate('Prompt/Rows.lua',
       ('\twhile last > keep and'),
       ('\twhile last > 0 and'),
       'hunt41-fight: the list above is trimmed under the cursor',
       expect='hunt41-fight: list above, the cursor on line 2 keeps its person when line 3 leaves', script=S)
