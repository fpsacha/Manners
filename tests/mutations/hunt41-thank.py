# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-thank.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Requests.lua',
       ('\t\t\t\tif given and not given.oneTarget then\n'),
       ('\t\t\t\tif false then\n'),
       'hunt41-thank: one blessing answers for them all no more',
       expect='hunt41-thank: camelot: a paladin who answered "buff pls" is not sent to replace the blessing', script=S)

mutate('Queue.lua',
       ('\t\t\tif wished and byName then\n'),
       ('\t\t\tif false then\n'),
       "hunt41-thank: a blessing asked by name waits behind the favour's",
       expect='hunt41-thank: camelot: might asked of a paladin by name is offered to somebody owed a favour', script=S)

mutate('Ask.lua',
       ('\t\tif pointed or entry.name == Ask.lastName then\n'),
       ('\t\tif entry.name == Ask.lastName then\n'),
       'hunt41-thank: the priest you target is passed over',
       expect='hunt41-thank: the priest you target is the one asked', script=S)

mutate('Ask.lua',
       ('\t\tif member then nearNow[member] = nearSince[member] end\n'),
       "",
       "hunt41-thank: a member's late fight costs them their time",
       expect='hunt41-thank: a member beside you keeps their time through a fight that ends for them 1 s after yours', script=S)

mutate('Ask.lua',
       ('\telseif ns.SnoozeLeft() then\n'),
       ('\telseif false then\n'),
       'hunt41-thank: ask now through a snooze says nobody has it',
       expect='hunt41-thank: ask now with the prompt snoozed does not say nobody here has the buff', script=S)

mutate('Ask.lua',
       ('\telseif not Profile().prompt.locked then\n'),
       ('\telseif false then\n'),
       'hunt41-thank: ask now while unlocked says nobody has it',
       expect='hunt41-thank: ask now with the prompt unlocked does not say nobody here has the buff', script=S)

mutate('ThankPress.lua',
       ('\t\tand ns.CanThankWhisper(item.seen, ns.UnitFor(item.seen.name, item.seen.unit))\n'),
       "",
       'hunt41-thank: a thank is offered that no press can send',
       expect='hunt41-thank: Ask me before thanking offers no thank that a press cannot send', script=S)

mutate('Commands.lua',
       ('\tif ns.Ask and ns.Ask.ForgetNear then ns.Ask.ForgetNear() end\n'),
       "",
       'hunt41-thank: a snooze keeps who was near',
       expect='hunt41-thank: somebody met again after a snooze has only just arrived', script=S)
