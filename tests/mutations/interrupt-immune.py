# The interrupt memory: two interrupts that did nothing darken the card for that creature.
S = "runscenarios.py"
P = "interrupt-immune: "
TWO = P + "two interrupts that went off while the target kept casting darken the card"
ONE = P + "one interrupt that did nothing is not enough"
LAND = P + "an interrupt that lands clears the count"
IDLE = P + "a press at a target that is not casting counts nothing"
SWAP = P + "a target changed before the check counts nothing"
GONE = P + "the memory is gone after the fight"
PLAYER = P + "a player target is never remembered"
KEYED = P + "keyed by GUID where plain, by name where the GUID is withheld"
WHO = P + "a press of somebody else's spell, or from another unit, counts nothing"

mutate("Modules/Combat/MomentsSense.lua",
       "Sense.IMMUNE_AFTER = 2",
       "Sense.IMMUNE_AFTER = 1",
       "interrupt-immune: one miss is enough",
       expect=ONE, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "Sense.IMMUNE_AFTER = 2",
       "Sense.IMMUNE_AFTER = 3",
       "interrupt-immune: three misses needed",
       expect=TWO, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\t\tSense.immune[try.key] = nil\n",
       "",
       "interrupt-immune: a landed interrupt keeps the count",
       expect=LAND, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\tif type(casting) == \"nil\" then return end\n\t-- The GUID too",
       "\t-- The GUID too",
       "interrupt-immune: a press at no cast is tried",
       expect=IDLE, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\tif type(casting) == \"nil\" then return end\n\tSense.immune[try.key]",
       "\tSense.immune[try.key]",
       "interrupt-immune: a cast gone at the check still counts",
       expect=IDLE, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "if try.landed or Sense.TargetKey() ~= try.key then return end\n\tlocal guid = plain(UnitGUID(\"target\"))\n\tif type(try.guid) == \"string\" and type(guid) == \"string\" and guid ~= try.guid then return end\n",
       "if try.landed then return end\n",
       "interrupt-immune: a miss counts for whoever is targeted at the check",
       expect=SWAP, script=S)
mutate("Modules/Combat/Moments.lua",
       "\twipe(Sense.immune)\n",
       "",
       "interrupt-immune: the memory outlives the fight",
       expect=GONE, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "if plain(UnitIsPlayer(\"target\")) ~= false then return nil end",
       "",
       "interrupt-immune: a player is remembered",
       expect=PLAYER, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\tif type(guid) == \"string\" and guid ~= \"\" then return guid end\n",
       "",
       "interrupt-immune: keyed by name only",
       expect=KEYED, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\tlocal name = plain(UnitName(\"target\"))\n\tif type(name) ~= \"string\" or name == \"\" then return nil end\n\treturn name",
       "\treturn nil",
       "interrupt-immune: no name fallback",
       expect=KEYED, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\t\tif type(Sense.Rejudge) == \"function\" then Sense.Rejudge(\"interruptible\") end\n",
       "",
       "interrupt-immune: the card stays lit until the next event",
       expect=TWO, script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\t\treturn \"no\", \"your interrupts did nothing to it\"\n",
       "\t\t-- no verdict\n",
       "interrupt-immune: the memory never darkens",
       expect=TWO, script=S)
mutate("Modules/Combat/Moments.lua",
       "(plain(unit) == \"player\" or plain(unit) == \"pet\") and Sense.fighting",
       "Sense.fighting",
       "interrupt-immune: any unit's cast counts",
       expect=WHO, script=S)
mutate("Modules/Combat/Moments.lua",
       "if event == \"UNIT_SPELLCAST_INTERRUPTED\" then Sense.InterruptLanded(GetTime()) end",
       "",
       "interrupt-immune: the interrupted event is not heard",
       expect=LAND, script=S)

mutate("Modules/Combat/Moments.lua",
       "if CAST_START[event] then\n\t\tSense.try = nil",
       "if CAST_START[event] then",
       "audit December: new casts keep a past interrupt attempt",
       expect="interrupt-immune: the next cast", script="runscenarios.py")
