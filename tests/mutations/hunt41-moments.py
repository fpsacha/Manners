# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-moments.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Modules/Combat/Moments.lua',
       ('\tif not Listed(ids, id) then return false end\n'),
       ('\tif not Listed(ids, id) then return Went(slot) end\n'),
       'hunt41-moments: another cast of yours answers for the press',
       expect="hunt41-moments: a refused press leaves your own buff's card lit when another cast of yours ends", script=S)

mutate('Modules/Combat/Moments.lua',
       ('return false end\n'
        '\tWent(slot)\n'
        '\treturn true\n'),
       ('return false end\n'
        '\treturn true\n'),
       'hunt41-moments: a press that cast is logged as nothing',
       expect='hunt41-moments: a press that casts your own buff takes its card down and is counted as gone out', script=S)

mutate('Modules/Combat/MomentsSense.lua',
       ('\t\t\tand plain(UnitIsConnected(unit)) ~= false then\n'
        '\t\t\tlocal verdict'),
       ('\t\t\tthen\n'
        '\t\t\tlocal verdict'),
       'hunt41-moments: somebody offline lights the group heal',
       expect='hunt41-moments: nobody offline lights a group heal', script=S)
