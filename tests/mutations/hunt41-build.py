# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-build.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Core.lua',
       ('\treturn any and not UnpaidGap(opts, has)\n'),
       ('\treturn any\n'),
       'hunt41-build: a favour lost to a buff only out of mana',
       expect='hunt41-build: a favour waits while the ', script=S)

mutate('Queue.lua',
       ('\t\t\t\tif not pick or ns.EXCLUSIVE_BUFFS[caps.class] or not ns.IsBlocked(full, pick.key, now) then\n'
        '\t\t\t\t\towed[full].pick = false\n'
        '\t\t\t\tend\n'),
       "",
       'hunt41-build: a debt never says there was nothing to give',
       expect='hunt41-decide: vanilla: your own Kings, unticked, is not replaced once their token is gone', script=S)

mutate('Queue.lua',
       ('\t\t\t\t\tif entry.pick ~= nil then\n'),
       ('\t\t\t\t\tif false then\n'),
       'hunt41-build: the fallback names the first buff, worn or not',
       expect="hunt41-build: the cursor leaving a favour's giver keeps the buff they lack", script=S)

mutate('GroupBuffs.lua',
       ('\tif fight and FlaggedAmong('),
       ('\tif false and FlaggedAmong('),
       'hunt41-build: a group cast over a member in a fight',
       expect='hunt41-build: no group cast over a member in a fight with Skip players in a fight on', script=S)

mutate('Modules/Services/Courtesy.lua',
       ('\t\t\t\t\t\tif ns.PvPHoldsBack(ns.PvPFlag(unit)) then\n'),
       ('\t\t\t\t\t\tif false then\n'),
       'hunt41-build: a courtesy on somebody flagged',
       expect='hunt41-build: no Water Walking for an asker flagged for PvP', script=S)

mutate('Modules/Services/Courtesy.lua',
       ('\t\t\t\t\t\telseif db.filters.skipFighting == true and not st.pointed\n'),
       ('\t\t\t\t\t\telseif false and not st.pointed\n'),
       'hunt41-build: a courtesy on somebody in a fight',
       expect='hunt41-build: no Water Walking for an asker in a fight', script=S)

mutate('Queue.lua',
       ('\t\t\t\tunpaid[1] = buff\n'),
       "",
       'hunt41-build: a pinned shout with no rage is forgotten',
       expect='hunt41-build: a pinned Battle Shout is reminded alone without rage', script=S)

mutate('Queue.lua',
       ('return ns.AskInto(own and { own } or {}, true) end\n'
        '\t\tif own then return { own }, true end'),
       ('return ns.AskInto(own and { own } or {}, true) end\n'
        '\t\tif own then return { own }, {} end'),
       'hunt41-build: the cursor holds somebody the scan turned down',
       expect='hunt41-build: out of mana for others, the cursor does not hold them over your own buff', script=S)
