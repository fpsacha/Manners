# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-press.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Modules/Pets/HunterPet.lua',
       ('\treturn pet ~= nil and plain(guid("target")) == pet\n'),
       ('\treturn false\n'),
       'hunt41-press: a moment switches you off your own pet',
       expect='hunt41-press: a moment with the pet leaves your target as it was', script=S)

mutate('Modules/Pets/HunterPet.lua',
       ('ns.Prompt.lib.HandBack() end'),
       ('BACK end'),
       'hunt41-press: a moment brings back a target you had cleared',
       expect='hunt41-press: a moment with the pet leaves your target as it was', script=S)

mutate('Prompt/Paint.lua',
       ('\tif top.ask or top.res or'),
       ('\tif top.ask or'),
       'hunt41-press: moved on to the dead says buff them',
       expect='hunt41-press: moved on to somebody dead does not say press again to buff them', script=S)

mutate('Prompt/Paint.lua',
       ('\tif top.ask or top.res or'),
       ('\tif top.res or'),
       'hunt41-press: moved on to an ask says buff them',
       expect='hunt41-press: moved on to an ask does not say press again to buff them', script=S)

mutate('Prompt/Button.lua',
       ('elseif group or S.current.resNames then'),
       ('elseif group then'),
       "hunt41-press: never on the group's resurrection names nobody",
       expect="hunt41-press: never on the group's resurrection names who is listed", script=S)
