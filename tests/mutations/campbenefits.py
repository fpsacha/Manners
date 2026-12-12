# Mutations for a campsite's Boosted Intellect, Stamina and Spirit read through
# Camp Benefits (Core.lua, UnitHasBuff's blocker loop and ns.CampBenefitsAura;
# Buffs.lua, CAMP_FEATURE). Each is caught by the scenario in
# tests/scenarios/campbenefits.lua that names it.

S = "runscenarios.py"

mutate("Core.lua",
       "\t\t\t\tcamp = ns.CampBenefitsAura(unit, feature, auraReads)\n",
       "\t\t\t\tcamp = nil\n",
       "campbenefits: Camp Benefits never read for a camping buff",
       expect="campbenefits: Camp Benefits naming the Incense Candle holds your own Arcane Intellect off with the switch on",
       script=S)

mutate("Buffs.lua",
       "[1229513] = 1307251",
       "[1229513] = 1307244",
       "campbenefits: Arcane Intellect looked up under the First Aid Kit's line",
       expect="campbenefits: Camp Benefits naming the Incense Candle holds your own Arcane Intellect off with the switch on",
       script=S)

mutate("Core.lua",
       "\t\t\t\t\tlocal wearing = camp or aura\n",
       "\t\t\t\t\tlocal wearing = aura\n",
       "campbenefits: a camp found through Camp Benefits does not hold the buff off",
       expect="campbenefits: Camp Benefits naming the Incense Candle holds Arcane Intellect off somebody else with the switch on",
       script=S)

LODE = "campbenefits: the Lodestone, Mana Well and Lute hold their buff off with the switch on, and only then"

mutate("Buffs.lua",
       "local CAMP_HELD = { might = 1230164, wisdom = 1230587, motw = 1230653 }\n",
       "local CAMP_HELD = { wisdom = 1230587, motw = 1230653 }\n",
       "campbenefits: the Lodestone not a blocker of Might",
       expect=LODE, script=S)

mutate("Core.lua",
       "\t\t\t\tif addon.db and addon.db.profile.buff.spareCamp == true\n\t\t\t\t\tand not (issecretvalue",
       "\t\t\t\tif true\n\t\t\t\t\tand not (issecretvalue",
       "campbenefits: the Lodestone held off with the switch off",
       expect=LODE, script=S)

mutate("Core.lua",
       "\t\t\tif feature and ns.CampBenefitsAura(unit, feature) then return true end\n",
       "\t\t\tif false and feature and ns.CampBenefitsAura(unit, feature) then return true end\n",
       "campbenefits: the Greater Blessing's check blind to the campsite",
       expect=LODE, script=S)

mutate("Core.lua",
       "aura = safecall(read, unit, CAMP_BENEFITS)",
       "aura = read(unit, CAMP_BENEFITS)",
       "audit December: a restricted campsite read aborts the group check",
       expect="campbenefits: a refused camp read", script="runscenarios.py")
