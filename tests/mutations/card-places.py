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

# A card with a size of its own (the move's wheel): looked for with its own size, not the cell's.
mutate("Modules/Combat/Moments.lua",
       "\t\t\t\tlocal cx, cy = Nearest(ax, ay, w, h, W, H, hw, hh, screen, taken, n)\n",
       "\t\t\t\tlocal cx, cy = Nearest(ax, ay, W, H, W, H, hw, hh, screen, taken, n)\n",
       "card-places: a place is looked for with the biggest card's size",
       expect=MIXED, script=S)
mutate("Modules/Combat/Moments.lua",
       "local NEAR_STEP = 8\n",
       "local NEAR_STEP = 4000\n",
       "card-places: a place is looked for on the edges and the anchor's lines alone",
       expect=MIXED, script=S)
mutate("Modules/Combat/Moments.lua",
       "\t\t\t\tx, y = OnScreen(x, y, w, h, screen)\n",
       "",
       "card-places: with no clear place a card goes off the screen",
       expect=FULL, script=S)
mutate("Modules/Combat/Moments.lua",
       "\t\tif not still then return again, per, count end\n",
       "",
       "card-places: a big card left without room is not placed first",
       expect=BIGLAST, script=S)
