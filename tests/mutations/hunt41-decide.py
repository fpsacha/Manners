# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-decide.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Queue.lua',
       ('\t\t\t\tif not pick or ns.EXCLUSIVE_BUFFS[caps.class] or not ns.IsBlocked(full, pick.key, now) then\n'
        '\t\t\t\t\towed[full].pick = not ns.EXCLUSIVE_BUFFS[caps.class] and ns.UnpaidGap(opts, ReadAura)\n'
        '\t\t\t\tend\n'),
       "",
       'hunt41-decide: a debt never says there was nothing to give',
       expect='hunt41-decide: vanilla: your own Kings, unticked, is not replaced once their token is gone', script=S)

mutate('Core.lua',
       ('alikeIds[id] then mine = false else caster = mine end'),
       ('alikeIds[id] then mine = false caster = false else caster = mine end'),
       "hunt41-decide: a Mark of the Wild is a paladin's blessing",
       expect="hunt41-decide: mists: a druid's Mark of the Wild is no blessing from another paladin", script=S)

mutate('Core.lua',
       ('\t\t\t\t\tif caster == false and not all[i].oneTarget then return nil, true end\n'),
       "",
       "hunt41-decide: another paladin's lower rank does not count",
       expect="hunt41-decide: vanilla: another paladin's lower rank is a blessing from another paladin", script=S)

mutate('Queue.lua',
       ('then return true, nil, caster, true, nil, caster end'),
       ('then return true, nil, nil, true, nil, caster end'),
       "hunt41-decide: another paladin's lower rank hides a passer-by",
       expect="hunt41-decide: vanilla: a passer-by in another paladin's lower rank still gets the blessing they lack", script=S)

mutate('Core.lua',
       ('\t\tif remaining == nil and ns.BuffSeconds(buff) == 0 then\n'),
       ('\t\tif false then\n'),
       'hunt41-decide: a Beacon with no timer is never fresh',
       expect='hunt41-decide: mainline: a tank wearing your Beacon of Light is not offered it for a favour', script=S)

mutate('Core.lua',
       ('\t\t\t\t\t\tif held == nil and opts.whenBuffed == "always"\n'),
       ('\t\t\t\t\t\tif false\n'),
       'hunt41-decide: Always offer never gives a tank his one-target buff',
       expect='hunt41-decide: camelot: Always offer still gives the tank oathoflight', script=S)

mutate('Core.lua',
       ('\t\t\t\t\tif held == false and caster == true then\n'
        '\t\t\t\t\t\tif skipped'),
       ('\t\t\t\t\tif false then\n'
        '\t\t\t\t\t\tif skipped'),
       'hunt41-decide: Kings over your own lower rank',
       expect='hunt41-decide: vanilla: Kings first leaves your own lower rank of Might alone', script=S)
