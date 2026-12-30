# Things that can change between a pet's action and the next offer.
PET = "Modules/Pets/HunterPet.lua"
JOURNAL = "Modules/Pets/Companion.lua"
S = "runscenarios.py"

mutate(PET, "local was = st.out\n\t\tfood.at = nil\n", "local was = st.out\n",
       "petcycle: a change of diet keeps the old cache",
       expect="kept the previous pet's food", script=S)
mutate(PET, 'if event == "UNIT_LEVEL" then\n\t\tfood.at = nil\n', 'if event == "UNIT_LEVEL" then\n',
       "petcycle: a level keeps the old cache",
       expect="kept food after the pet outgrew it", script=S)
mutate(PET, "local key = tostring(press.family)", "local key = tostring(st.family)",
       "petcycle: a refusal is filed under the family out now",
       expect="the cat inherited the wolf's refusal", script=S)
mutate(PET, "tooLow[press.item] = press.level", 'tooLow[press.item] = Ask(_G.UnitLevel, "pet") or 0',
       "petcycle: a refusal is filed at the new level",
       expect="refused food at the new level", script=S)
mutate(PET, "\tdead = dead or st.health == 0\n", "",
       "petcycle: a pet at zero health is alive",
       expect="the pet at zero health was offered a mend", script=S)
mutate(PET, 'Trigger("praise", now, fought)', 'Trigger("praise", now, { name = false, family = false, guid = false })',
       "petcycle: a moment belongs to the pet at the first offer",
       expect="praised the replacement pet for somebody else's fight", script=S)
mutate(PET, "\t\t\tif moment and not SamePet(moment) then moment = nil end\n", "",
       "petcycle: an old high priority moment blocks the new pet",
       expect="an old gesture blocked a welcome", script=S)
mutate(PET, 'if st.out and SamePet(pet) then Saved(GetTime(), pet, true)', 'if true then Saved(GetTime(), Identity(), true)',
       "petcycle: a health retry thanks the next pet",
       expect="thanked a pet that missed the fight", script=S)
mutate(PET, 'if fought and st.out and SamePet(fought) then', 'if fought and st.out and fought.name == st.name then',
       "petcycle: a namesake shares the fight",
       expect="shared the fight with a namesake", script=S)
mutate(PET, "if who.guid and who.guid ~= guid then return false end", "",
       "petcycle: the name overrides a different id",
       expect="a namesake kept the waiting praise", script=S)
mutate(PET, "if st.out and SamePet(pet) then Saved(GetTime(), pet, true)",
       "if st.out and pet.name == st.name then Saved(GetTime(), Identity(), true)",
       "petcycle: a namesake gets thanks on a second read",
       expect="thanked the namesake on a retry", script=S)
mutate(PET, "if who.family and st.family and who.family ~= st.family then return false end", "",
       "petcycle: a hidden id loses the family too",
       expect="the cat got a wolf's praise", script=S)
mutate(PET, "if type(guid) == \"string\" and guid ~= \"\" then\n\t\tif who.guid",
       "if not guid then return false end\n\tif type(guid) == \"string\" and guid ~= \"\" then\n\t\tif who.guid",
       "petcycle: a hidden id loses the pet's praise",
       expect="lost praise for the same pet", script=S)
mutate(JOURNAL, " or named.guid ~= moment.guid then", " then",
       "petcycle: an identical name carries a treat over",
       expect="the other Panda Cub got the treat", script=S)
mutate(JOURNAL, "if was and OutGuid() == was and clock.pullAt", "if was and clock.pullAt",
       "petcycle: praise goes to whoever is out",
       expect="praised a different companion of the same name", script=S)
mutate(JOURNAL, " or named.guid ~= m.guid then", " then",
       "petcycle: a key trusts the name alone",
       expect="a key sent the old companion's emote", script=S)
mutate(JOURNAL, 'if clock.resting then ns.Guard("companion home"', 'if true then ns.Guard("companion home"',
       "petcycle: an inn passed through still brings a cuddle",
       expect="a cuddle for an inn already left", script=S)
