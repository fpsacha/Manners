# The Combat module's Plain, Shift and Ctrl cure choices.

S = "runscenarios.py"
N = "curefight-mods: "

mutate("Modules/Combat/CureFight.lua",
       "\tif ctrlSpell then parts[#parts + 1] = Clause(ctrlSpell.name, \"ctrl\") end\n",
       "",
       "curefight-mods: Ctrl is left out of a cure macro",
       expect=N + "a druid's three cures go plain, Shift and Ctrl", script=S)

mutate("Modules/Combat/Cures.lua",
       "not armedRanks or armedRanks[cure.ranks]",
       "true",
       "audit December: a learned but unarmed cure hides its alternative",
       expect="alternate poison", script="runscenarios.py")

mutate("Modules/Combat/CureFight.lua",
       "first.list[2], modOf[ctrlOn] = ctrlOn, \"ctrl\"",
       "",
       "audit December: an independent Ctrl cure goes dark",
       expect="Ctrl only kind", script="runscenarios.py")

mutate("Modules/Combat/CureFight.lua",
       "spell and \"spell\" or \"none\"",
       "\"spell\"",
       "audit December: a modifier-only person button has a plain action",
       expect="modifier only", script="runscenarios.py")

mutate("Modules/Combat/CureFight.lua",
       "or none and none.ctrl and \"none\" or nil",
       "or nil",
       "audit December: a disabled modifier inherits the plain cure",
       expect="Ctrl falls through to a spell", script="runscenarios.py")

mutate("Modules/Combat/CureFight.lua",
       "local armed = first.armedMacro ~= nil",
       "local armed = true",
       "follow-up: an unarmed cure row still takes clicks",
       expect="curefight-mods: a blocked sole modifier", script="runscenarios.py")

mutate("Modules/Combat/Options.lua",
       "Page.P().cureFight == true and L[\"On\"] or L[\"Off\"])\n",
       "L[\"Off\"])\n",
       "curefight-mods: the button never says the fight's cure is on",
       expect="curefight-mods: the switch is set in one place and Who to buff points at it", script=S)

mutate("Modules.lua",
       "\tOptionsWindow = true, WindowUI = true, WindowWidgets",
       "\tOptionsWindow = true, WindowWidgets",
       "curefight-mods: the button on Buffs I give goes nowhere",
       expect="curefight-mods: the button on Buffs I give opens the switch on In a fight", script="runscenarios.py")
