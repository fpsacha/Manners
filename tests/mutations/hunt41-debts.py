# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-debts.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Queue.lua',
       ('\t\t\tand (sentAt == nil or lastErrorAt >= sentAt) then why'),
       ('\t\t\tthen why'),
       'hunt41-debts: an old error line explains the next refusal',
       expect="hunt41-debts: one person's refusal is not explained by the error line of the last", script=S)

mutate('Queue.lua',
       ('\t\t\tsilentQuiet = spoke == false and quietWas or nil }'),
       ('\t\t\tsilentQuiet = nil }'),
       'hunt41-debts: a silent press mutes the next line',
       expect='hunt41-debts: a silent press refused for range leaves the next its line, reason first or last', script=S)

mutate('Queue.lua',
       ('\tlocal other = not SameName(listed, who)\n'),
       ('\tlocal other = false\n'),
       "hunt41-debts: never on a namesake lets go the other's favour",
       expect="hunt41-debts: never on Anna-Aim lets go her favour, not the other Anna's (vanilla)", script=S)

mutate('Queue.lua',
       ('\t\tif typed and never[already] == NEVER_FILED then never[already] = true end\n'),
       "",
       'hunt41-debts: a typed name does not widen a filed one',
       expect='hunt41-debts: a typed name covers the namesake though the prompt filed that spelling', script=S)

mutate('Queue.lua',
       ('\t\t\tHoldOff(name, what, now + THIS_BUFF_SECONDS)\n'),
       ('\t\t\tif not late.members then HoldOff(name, what, now + THIS_BUFF_SECONDS) end\n'),
       'hunt41-debts: a held group version is not on the list',
       expect='hunt41-debts: a group version the game refused can be offered again from Home', script=S)

mutate('Queue.lua',
       ('if not OneOf(message, AGAIN) and (OneOf(message, OWN_STATE) or not AboutTheCaster(message)) then'),
       ('if not OneOf(message, AGAIN) then'),
       'hunt41-debts: a cooldown lifts the ten minutes',
       expect='hunt41-debts: a cooldown said after the second refusal does not lift the hold', script=S)
