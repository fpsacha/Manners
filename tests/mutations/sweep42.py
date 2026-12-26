# Mutations for the sweep of 26 December 2026: tests/scenarios/sweep42.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Favours.lua',
       ('\t\t\tif ok and plate ~= nil and plain(UnitExists(token)) then ns.nameplateUnits[token] = true end\n'),
       ('\t\t\tif false then ns.nameplateUnits[token] = true end\n'),
       'sweep42: plates are not read again after a loading screen',
       expect='sweep42: a plate that stood through a loading screen is still known', script=S)

mutate('Commands.lua',
       ('\t\tif not grouped and not db.sources.strangers then\n'),
       ('\t\tif false then\n'),
       'sweep42: debug is silent about passers-by switched off',
       expect='sweep42: debug names passers-by switched off as what holds a target back', script=S)

mutate('Commands.lua',
       ('\t\tif not grouped and not db.sources.strangers then\n'),
       ('\t\tif not db.sources.strangers then\n'),
       'sweep42: debug calls a group member a passer-by',
       expect='sweep42: debug does not call a group member a passer-by', script=S)

mutate('Commands.lua',
       ('\tif f.skipPvP == true and (plain(UnitIsPVP(unit)) == true or plain(UnitIsPVPFreeForAll(unit)) == true) then\n'),
       ('\tif f.skipPvP == true then\n'),
       'sweep42: debug blames the PvP rule for anybody',
       expect='sweep42: debug names the PvP rule only for somebody flagged', script=S)

mutate('Commands.lua',
       ('\telseif place and (not pointed or f.quietTargets == true) then\n'),
       ('\telseif place then\n'),
       'sweep42: debug calls a target held by the city rule',
       expect='sweep42: debug says a target is exempt from the city rule unless it is held too', script=S)

mutate('Favours.lua',
       ('\t\t\tif ok and plate ~= nil and plain(UnitExists(token)) then ns.nameplateUnits[token] = true end\n'),
       ('\t\t\tif ok and plain(UnitExists(token)) then ns.nameplateUnits[token] = true end\n'),
       'sweep42: a token with no plate is listed after a loading screen',
       expect='sweep42: a plate that stood through a loading screen is still known', script=S)

mutate('Commands.lua',
       ('\tif not favour then\n\t\tif ns.IsNeverOffered(full)'),
       ('\tif true then\n\t\tif ns.IsNeverOffered(full)'),
       'sweep42: debug blames the passers-by switch for somebody owed a favour',
       expect='sweep42: debug does not blame the passers-by switch for somebody owed a favour', script=S)

mutate('Commands.lua',
       ('\tif not grouped and not pointed and not favour and ns.NearEnough(unit, true) == false then\n'),
       ('\tif not grouped and not favour and ns.NearEnough(unit, true) == false then\n'),
       'sweep42: debug calls a target too far for a passer-by',
       expect='sweep42: debug never calls a target too far for a passer-by', script=S)
