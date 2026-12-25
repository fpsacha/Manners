# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-recent.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Options/Say.lua',
       ('THANKS_ONLY.thankNameWho = true\n'),
       "",
       'hunt41-recent: a rogue has no Say names of',
       expect='hunt41-recent: camelot: a rogue can see and reset Say names of, which their thank-yous obey', script=S)

mutate('Options/Advanced.lua',
       ('\t\t\tif path == "speech.nameWho" then return false end\n'),
       "",
       "hunt41-recent: a rogue's reset leaves Say names of",
       expect='hunt41-recent: camelot: a rogue can see and reset Say names of, which their thank-yous obey', script=S)

mutate('Core.lua',
       ('\t\t\t\t\tif held == true and mine == nil and db.buff.leaveBlessed == true and not opts.asked then return nil, true end\n'),
       "",
       'hunt41-recent: a Wisdom naming nobody is not theirs',
       expect='hunt41-recent: camelot: Skip players another paladin has blessed holds for a Wisdom naming nobody', script=S)

mutate('Speech.lua',
       ('return nil, true end\n'
        '\t\tlocal pick'),
       ('return nil end\n'
        '\t\tlocal pick'),
       'hunt41-recent: a line nobody wrote in place of yours',
       expect='hunt41-recent: your own thank-you line that needs the name is not swapped for an In character one', script=S)

mutate('Core.lua',
       ('\t\t\t\t\t\t\t\tif cast and cast ~= ns.gemCast then\n'),
       ('\t\t\t\t\t\t\t\tif cast then\n'),
       'hunt41-recent: a probe ends the wait for a lesser gem',
       expect='hunt41-recent: camelot: a probe does not end the wait after a press for a lesser mana gem', script=S)
