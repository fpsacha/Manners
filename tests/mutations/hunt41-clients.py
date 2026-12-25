# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-clients.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Modules/Combat/Cures.lua',
       ('[1271352] = true, '),
       "",
       'hunt41-clients: Umbral Mark offered its cure',
       expect='hunt41-clients: Umbral Mark is left alone, as others that go off when lifted are (camelot)', script=S)

mutate('Options/When.lua',
       ('return ns.caps.secretRestrictions == false or F().whenBuffed'),
       ('return F().whenBuffed'),
       'hunt41-clients: Classic Era told the game hides buffs',
       expect='hunt41-clients: only a client that hides buffs is said to (vanilla)', script=S)

mutate('Commands.lua',
       ('\t\t\tlocal trained = not ns.LEVEL_TAUGHT\n'),
       ('\t\t\tlocal trained = true\n'),
       'hunt41-clients: a Mists mage sent to a trainer',
       expect='hunt41-clients: a new mage is sent to a trainer only where one teaches the buff (mists)', script=S)
