# Mutations for where the combat cards and the fight buttons are put:
# tests/scenarios/card-places.lua.
#
# Run by tests/selftest.py with mutate() in scope.

S = "runscenarios.py"
CARDS = "card-places: no card covers another, the buff prompt or the screen's edge, wherever the prompt is"
WARDS = "card-places: the wards cover neither the cure, nor break free, nor the prompt, wherever those are"

mutate("Modules/Combat/Moments.lua",
       "\t\t\t\tif cx then x, y, ox, oy, ok = cx, cy, cx - ax, cy - ay, true end\n",
       "",
       "card-places: a row with no room on its side goes off the screen",
       expect=CARDS, script=S)
mutate("Modules/Combat/Moments.lua",
       "\t\tif math.abs(x - t[1]) < W / 2 + t[3] and math.abs(y - t[2]) < H / 2 + t[4] then return false, \"another card\" end\n",
       "",
       "card-places: a card is put on another",
       expect=CARDS, script=S)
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
