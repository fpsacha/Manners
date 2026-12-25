# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-life.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Core.lua',
       ('\t{ "moments", "cardSize", 75, 200 },\n'),
       "",
       'hunt41-life: a card size no slider has',
       expect="hunt41-life: the combat prompt's sliders are held to their ends", script=S)

mutate('Core.lua',
       ('\t\ts.point, s.relPoint, s.x, s.y = d.point, d.relPoint, d.x, d.y\n'),
       "",
       'hunt41-life: the consumables button lost off the screen',
       expect="hunt41-life: the consumables button's place is put right as the prompt's is", script=S)

mutate('Core.lua',
       ('\tp.iconSize = math.min(p.iconSize, ns.IconCeiling(p))\n'),
       "",
       'hunt41-life: a repaired icon hangs over the prompt',
       expect='hunt41-life: an icon size put back to its default fits the prompt', script=S)
