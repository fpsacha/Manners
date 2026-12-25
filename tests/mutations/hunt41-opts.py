# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-opts.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Options/Who.lua',
       ('\tquietInTowns = ns.HelpsOthers, quietInTownsWhere'),
       ('\tquietInTownsWhere'),
       'hunt41-opts: a shaman is not shown the city rule',
       expect='hunt41-opts: a shaman held back by quietInTowns is shown it', script=S)

mutate('Options/When.lua',
       ('\t\t\t\thidden = function() return not (HasClassBuffs() or ns.HelpsOthers()) end,\n'
        '\t\t\t\tget = function() return ns.db.profile.battle.team ~= true end,'),
       ('\t\t\t\thidden = function() return not HasClassBuffs() end,\n'
        '\t\t\t\tget = function() return ns.db.profile.battle.team ~= true end,'),
       'hunt41-opts: a shaman is not shown the battleground rule',
       expect='hunt41-opts: a shaman held back by battleTeam is shown it', script=S)

mutate('Queue.lua',
       ('\tif caps.hasClassBuffs ~= true and not ns.HelpsOthers() then\n'),
       ('\tif false then\n'),
       'hunt41-opts: a floor on no page holds your own buffs',
       expect='hunt41-opts: a floor a class is not shown does not hold its own buffs back (a hunter)', script=S)

mutate('Options/Who.lua',
       ('return not (S().strangers or S().curesStrangers) or Page.TownsQuiet()'),
       ('return not S().strangers or Page.TownsQuiet()'),
       'hunt41-opts: Only in cities greyed while it acts',
       expect="hunt41-opts: Only in cities and inns is not greyed while it holds a passer-by's cure back", script=S)

mutate('Options/Launcher.lua',
       ('\tif HasClassBuffs() and Page.NoSources() and'),
       ('\tif false and'),
       'hunt41-opts: everybody switched off reads as nobody in need',
       expect='hunt41-opts: every kind of person switched off is said, not read as nobody in need', script=S)

mutate('Options/Launcher.lua',
       ('\tlocal short = ShortHeldLine()\n'),
       ('\tlocal short = nil\n'),
       'hunt41-opts: short buffs held read as nobody in need',
       expect='hunt41-opts: short buffs held back in a city are said, not read as nobody in need', script=S)

mutate('Options/Launcher.lua',
       ('\tif ns.Courtesy and ns.Courtesy.Skipped then ns.Courtesy.Skipped(entry.name) end\n'),
       "",
       "hunt41-opts: the menu's skip forgets a target's water",
       expect="hunt41-opts: Skip for now rests a target's water as a right-click does", script=S)
