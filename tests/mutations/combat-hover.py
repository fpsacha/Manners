# Lifetime of a binding, a card and its tooltip can differ.
CARD = "Modules/Combat/Moments.lua"
CURE = "Modules/Combat/CureFight.lua"
S = "runscenarios.py"
HOVER = "sensesweep: a hidden card leaves neither a tooltip nor a live key"
TIP = "cleansweep: the tooltip follows a disappearing cure"
KEY = "cleansweep: unused cure bindings leave the pending press alone"

mutate(CARD, '\t\tif was ~= "dark" then OnLeave(slot) end\n', "",
       "combat-hover: a vanished card leaves its hover behind", expect=HOVER, script=S)
mutate(CARD, "\t\t\t\tOnLeave(slot)\n\t\t\t\tGlowOn(slot, false)", "\t\t\t\tGlowOn(slot, false)",
       "combat-hover: the card keeps its tooltip during a settings refresh",
       expect="sensesweep: settings can hide the card before the release event", script=S)
mutate(CARD, 'if mouse ~= "LeftButton" or not (slot.armedMacro or slot.armedSpell) then', 'if mouse ~= "LeftButton" then',
       "combat-hover: a disabled card still claims a press", expect=HOVER, script=S)
mutate(CURE, 'if mouse ~= "LeftButton" or not slot.armedMacro then', 'if mouse ~= "LeftButton" then',
       "combat-hover: a disabled cure claims a press", expect=KEY, script=S)
mutate(CURE, 'if mouse ~= "LeftButton" or not person.armed then', 'if mouse ~= "LeftButton" then',
       "combat-hover: an unused person button claims a press", expect=KEY, script=S)
mutate(CURE, "\t\tLayout.HideTip(slot.button)\n", "",
       "combat-hover: the main cure tooltip stays up after death", expect=TIP, script=S)
mutate(CURE, "\n\t\tif person.lit then Layout.HideTip(person.button) end\n", "\n",
       "combat-hover: the group cure tooltip stays up after death", expect=TIP, script=S)
mutate(CURE, "\n\t\t\tif person.lit then Layout.HideTip(person.button) end\n", "\n",
       "combat-hover: the group cure tooltip outlives the debuff", expect=TIP, script=S)
mutate("Modules/Combat/FightKey.lua", "\tif not armedSig then return end\n", "",
       "combat-hover: a suspended fight key still claims a press",
       expect="fightkey: a disarmed fight key leaves the pending press alone", script=S)
