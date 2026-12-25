# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-review2.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Share.lua',
       ('\town.name, own.unit, own.now = me.name, "player", now\n'),
       ('\town.name, own.now = me.name, now\n'),
       'hunt41-review2: your own buff left to another throws in a raid',
       expect='hunt41-review2: mists: your own buff left to another user in a raid comes back to you', script=S)

mutate('Requests.lua',
       ('\t\t\t\tlocal answers = request.keys == ASK.ANY or'),
       ('\t\t\t\tlocal answers = true or'),
       'hunt41-review2: Kings pressed answers a request for Might',
       expect='hunt41-review2: camelot: Kings pressed over', script=S)

mutate('Queue.lua',
       ('\t\t\t\t\tlocal wished = ns.EXCLUSIVE_BUFFS[caps.class] and ns.NamedUnseen(full, candidates, now)\n'),
       ('\t\t\t\t\tlocal wished = nil\n'),
       'hunt41-review2: Might asked for unseen gets Kings',
       expect='hunt41-review2: camelot: ', script=S)

mutate('Share.lua',
       ('\t\t\t\tand not (short and (ns.BuffSeconds(buff) or 0) > 0 and ns.BuffSeconds(buff) <= short) then\n'),
       ('\t\t\t\tthen\n'),
       'hunt41-review2: a share kept for short buffs held back',
       expect='hunt41-review2: an inn shared with a user who ', script=S)

mutate('Options/Window/WidgetsEntry.lua',
       ('\trow.given = box:GetText()\n'
        'end\n'
        '\n'
        'local function Arrow('),
       ('end\n'
        '\n'
        'local function Arrow('),
       'hunt41-review2: the number a box began with is dropped',
       expect='hunt41-review2: a number typed after the arrow key is kept, the one the box began with too', script=S)

mutate('Options/Launcher.lua',
       ('\t\tif OtherWork() then\n'
        '\t\t\tshort = '),
       ('\t\tif false then\n'
        '\t\t\tshort = '),
       'hunt41-review2: nothing offered is said over a cure',
       expect='hunt41-review2: with short buffs held back in an inn, nobody is told that nothing is offered over a cure that is', script=S)
