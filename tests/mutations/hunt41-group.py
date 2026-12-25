# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-group.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Share.lua',
       ('then over[buff.key .. "\\0" .. tostring(where)] = now end'),
       ('then for _, w in ipairs({ "MAGE", "WARRIOR" }) do over[buff.key .. "\\0" .. w] = now end end'),
       "hunt41-group: one member's wait hands over another cast",
       expect="hunt41-group: the warriors' Greater Blessing left to another paladin", script=S)

mutate('Share.lua',
       ('\t\tif not petOwner and ns.ReachNow(opts.unit, buff) ~= false then\n'),
       ('\t\tif not petOwner then\n'),
       "hunt41-group: somebody out of reach hands over the raid's cast",
       expect='hunt41-group: one mage casts for the raid', script=S)

mutate('Share.lua',
       (' and not HeldHere()\n'),
       ('\n'),
       'hunt41-group: a share kept where nothing is offered',
       expect='hunt41-group: a dungeon shared with a user who offers there', script=S)

mutate('Share.lua',
       ('\t\t-- Looked at again: nothing else says when it is switched on.\n'
        '\t\tself.due = now + POLL\n'
        '\t\treturn\n'),
       ('\t\treturn\n'),
       'hunt41-group: switched on in a standing group says no hello',
       expect='hunt41-group: hello is said once it is switched on in a standing group', script=S)

mutate('GroupBuffs.lua',
       ('CarriesAnother(unit, key, mine) and Reached(unit) then'),
       ('CarriesAnother(unit, key, mine) then'),
       'hunt41-group: a class member far away holds the Greater Blessing',
       expect='hunt41-group: Greater Might with a warrior out of sight wearing your Kings', script=S)

mutate('Prompt/Move.lua',
       ('\tif screen and W then\n'
        '\t\tx = math.max(screen[1] + W / 2,'),
       ('\tif false then\n'
        '\t\tx = math.max(screen[1] + W / 2,'),
       'hunt41-group: a place typed off the screen moves the cards',
       expect='hunt41-group: X 5000 typed for the buff prompt moves no combat card', script=S)

mutate('Prompt/Move.lua',
       ('\t\tleft.locked = true\n'),
       "",
       'hunt41-group: a profile left in a move stays unlocked',
       expect='hunt41-group: a profile changed during a move comes back locked', script=S)
