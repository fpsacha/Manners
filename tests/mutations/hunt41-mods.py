# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-mods.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Modules/Services/Courtesy.lua',
       ('\tif st.conjured and st.conjured[key] then\n'),
       ('\tif st.conjured then\n'),
       'hunt41-mods: water stands for the food',
       expect='hunt41-mods: water conjured for whoever asked does not stand for the food they asked for too', script=S)

mutate('Modules/Services/Courtesy.lua',
       ('\t\tif st.conjured and st.conjured[key] then return nil, "unusable" end\n'),
       ('\t\tif st.conjured then return nil, "unusable" end\n'),
       'hunt41-mods: a healthstone stands for the Soulstone',
       expect='hunt41-mods: a healthstone made for somebody does not stand for the Soulstone they asked for too', script=S)

mutate('Resurrect.lua',
       ('\t\t\tlocal held = ns.UnitFor(name, unit)\n'),
       ('\t\t\tlocal held = ns.UnitFullName(unit) == name and unit or nil\n'),
       'hunt41-mods: the token pressed is the only one read',
       expect='hunt41-mods: somebody raised through target who stood up and died again is offered again', script=S)
