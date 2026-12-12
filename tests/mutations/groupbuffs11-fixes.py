# Mutations for bug hunt round 11's group-buff fixes: a bounced Blessing
# covering only the class its Greater Blessing reaches (Queue.lua,
# SpreadBounce) and a party- or raid-wide group version held back over a
# campsite's Boosted buff (GroupBuffs.lua, CampSafe, reading Core.lua's
# UnitHasBuff source "camp"). Each is caught by the scenario in
# tests/scenarios/groupbuffs11-fixes.lua that it names.

S = "runscenarios.py"

mutate("Queue.lua",
       "\t\t\t\tand (not class or plain(select(2, UnitClass(unit))) == class)\n",
       "",
       "groupbuffs11-fix: a bounced Blessing covers every class",
       expect="groupbuffs11-fix: a Might bounced on a warrior covers the warriors alone", script=S)

mutate("GroupBuffs.lua",
       "\telseif not CampSafe(bucket.where, bucket.buff, inRaid, memo) then\n\t\treturn nil\n",
       "",
       "groupbuffs11-fix: a group version ignores a campsite it lands on",
       expect="groupbuffs11-fix: Gift of the Wild is held back over an Enchanted Lute", script=S)

mutate("GroupBuffs.lua",
       'if current then return source == "camp" and Reached(unit) end',
       "if current then return false end",
       "groupbuffs11-fix: no member by a campsite holds a group version back",
       expect="groupbuffs11-fix: Arcane Brilliance is held back over an Incense Candle", script=S)

mutate("Core.lua",
       "\t\t\t\t\t\tcamped = spare and ns.CAMP_FEATURE[id] ~= nil\n",
       "",
       "groupbuffs11-fix: a weighed campsite buff is not marked as the reading's source",
       expect="groupbuffs11-fix: Arcane Brilliance is held back over an Incense Candle", script=S)

mutate("Core.lua",
       "\t\t\t\t\tcamped = true\n",
       "",
       "groupbuffs11-fix: a campsite buff with no worth is not marked as the reading's source",
       expect="groupbuffs11-fix: Gift of the Wild is held back over an Enchanted Lute", script=S)

mutate("GroupBuffs.lua",
       "campRead.camp = plain(read(unit, ns.CAMP_BENEFITS))",
       "campRead.camp = nil",
       "audit December: a skipped member loses a campsite benefit",
       expect="groupbuffs11-fix: a skipped member", script="runscenarios.py")
