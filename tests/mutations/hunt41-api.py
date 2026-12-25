# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-api.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Modules/Pets/HunterPet.lua',
       ('\t\tif PLAYER_UNIT[event] and plain(unit) ~= "player" then return end\n'),
       ('\t\tif PLAYER_UNIT[event] and unit ~= "player" then return end\n'),
       "hunt41-api: a hunter compares somebody else's hidden cast",
       expect="hunt41-api: camelot: a hunter near somebody else's UNIT_SPELLCAST_SUCCEEDED", script=S)
