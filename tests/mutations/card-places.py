# Mutations for where the combat cards and the fight buttons are put:
# tests/scenarios/card-places.lua.
#
# Run by tests/selftest.py with mutate() in scope.

S = "runscenarios.py"
CARDS = "card-places: no card covers another, the buff prompt or the screen's edge, wherever the prompt is"
MIXED = "card-places: cards of mixed sizes cover nothing and stay on the screen, wherever the prompt is"
FULL = "card-places: with no clear place left a card is still on the screen"
BIGLAST = "card-places: a card of twice the size after small ones finds a clear place"
WARDS = "card-places: the wards cover neither the cure, nor break free, nor the prompt, wherever those are"

mutate("Modules/Combat/Layout.lua",
       "\tif cure and RightClear(profile, cx, cy, 2) and not (bf and Over(cx + step, cy, bx, by, 1)) then return cure end\n",
       "\tif cure and RightClear(profile, cx, cy, 2) then return cure end\n",
       "card-places: the wards go under break free",
       expect=WARDS, script=S)
mutate("Modules/Combat/Layout.lua",
       "\tif bf and RightClear(profile, bx, by, 2) and not",
       "\tif bf and not",
       "card-places: the wards go over the buff prompt",
       expect=WARDS, script=S)

# A card with a size of its own (the move's wheel): looked for with its own size, not the cell's.
