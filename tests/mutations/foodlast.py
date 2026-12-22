# Mutations for "Food and elixirs after my other buffs" (Core.lua,
# KnownOwnFamilies; GitHub issue 101). Caught by tests/scenarios/foodlast.lua.

S = "runscenarios.py"

mutate("Core.lua",
       "\t\tif db and db.profile and db.profile.ownBuffs and db.profile.ownBuffs.foodLast == true then\n",
       "\t\tif false then\n",
       "foodlast: the switch never reorders",
       expect="on, the order is", script=S)

mutate("Core.lua",
       "\t\tif db and db.profile and db.profile.ownBuffs and db.profile.ownBuffs.foodLast == true then\n",
       "\t\tif db and db.profile then\n",
       "foodlast: reordered with the switch off",
       expect="off, the order is", script=S)

mutate("Core.lua",
       "\t\t\t\tlocal into = (family.food or family.consumable) and last or first\n",
       "\t\t\t\tlocal into = family.food and last or first\n",
       "foodlast: elixirs left ahead",
       expect="on, the order is", script=S)

mutate("Core.lua",
       "\t\t\tfoodLast = false,\n",
       "\t\t\tfoodLast = true,\n",
       "foodlast: on by default",
       expect="a new profile's switch is", script=S)

mutate("Modules/MyBuffs/Options.lua",
       "\t\t\t\t\tns.db.profile.ownBuffs.foodLast = value == true\n",
       "\t\t\t\t\tns.db.profile.ownBuffs.foodLast = true\n",
       "foodlast: the switch cannot be turned off",
       expect="turning it off wrote nothing", script=S)

mutate("Modules/MyBuffs/Layout.lua",
       "\t\t\t\t\t\"who.ownFoodLast\",\n",
       "",
       "foodlast: the switch not placed",
       expect="ownFoodLast", script=S)
