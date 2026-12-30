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
mutate(PET, "moment = { kind = kind, at = now, name = st.name }", "moment = { kind = kind, at = now }",
       "petcycle: a moment belongs to the pet at the first offer",
       expect="praised the replacement pet for somebody else's fight", script=S)
mutate(PET, "\t\t\tif moment and moment.name and moment.name ~= name then moment = nil end\n", "",
       "petcycle: an old high priority moment blocks the new pet",
       expect="an old gesture blocked a welcome", script=S)
mutate(PET, 'if st.out and st.name == pet then ns.Guard("pet saved"', 'if true then ns.Guard("pet saved"',
       "petcycle: a health retry thanks the next pet",
       expect="thanked a pet that missed the fight", script=S)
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
