# Mutations for the companion pet (Buffs.lua PET, Pets.lua, Companion.lua, Core.lua's
# default, ReadOwnFamily, OwnVerdict and KnownOwnFamilies, Commands.lua, Options/Who.lua,
# Options/Shared.lua): a family on Forever, Classic Era and Burning Crusade, off by
# default, a bag pet on the prompt by Manners' own count, Forever's journal brought
# out with no press, the holds, the player's putting away, the refusals. Each is
# caught by the scenario in tests/scenarios/pets.lua that names it.

S = "runscenarios.py"

# --- the family ---

mutate("Buffs.lua",
       "\tfor _, family in ipairs({ FOOD[client] or false, REST[client] or false, PET[client] or false }) do\n",
       "\tfor _, family in ipairs({ FOOD[client] or false, REST[client] or false }) do\n",
       "pets: the family in no class's list",
       expect="pets: Forever, Classic Era and TBC give every class the family", script=S)

mutate("Buffs.lua",
       "\t\t\tjournal = client == \"camelot\" or nil, spells = spells }\n",
       "\t\t\tjournal = nil, spells = spells }\n",
       "pets: Forever without its journal",
       expect="pets: Forever, Classic Era and TBC give every class the family", script=S)

mutate("Core.lua",
       "\t\tif family.pet then defaults.profile.ownBuffs.pick[family.key] = \"off\" end\n",
       "",
       "pets: on by default",
       expect="pets: off by default", script=S)

# --- whether one is out ---

mutate("Core.lua",
       "\t\tif family.pet then\n\t\t\tif ns.ReadPet then return ns.ReadPet(family) end\n\t\t\treturn false\n\t\tend\n",
       "",
       "pets: read as an aura",
       expect="pets: its use puts it out", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\tif mine.out == spell.key then\n\t\tmine.out, mine.dismissed = nil, true\n",
       "\tif false then\n\t\tmine.out, mine.dismissed = nil, true\n",
       "pets: the same use again read as putting it out",
       expect="pets: its use puts it out, the same use again puts it away", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\t\tif unit == \"player\" then self:Cast(spellId) end\n",
       "\t\tself:Cast(spellId)\n",
       "pets: anybody's cast counted as yours",
       expect="pets: its use puts it out, the same use again puts it away", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\telseif event == \"PLAYER_DEAD\" then\n\t\tself:Gone()\n",
       "\telseif event == \"PLAYER_DEAD\" then\n",
       "pets: death leaves the pet counted out",
       expect="pets: death and a loading screen take the pet", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\t\tif reload == true then\n",
       "\t\tif false then\n",
       "pets: a reload takes the pet",
       expect="pets: death and a loading screen take the pet, a reload does not", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\tif settle then Quiet(settle) end\n",
       "",
       "pets: no settling after a loading screen",
       expect="pets: death and a loading screen take the pet", script=S)

# --- the holds ---

mutate("Modules/MyBuffs/Companion.lua",
       "\tif Yes(_G.IsMounted) then return \"mounted\" end\n",
       "",
       "pets: offered mounted",
       expect="pets: not mounted, in an instance or stealthed", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\tif Instanced() then return \"instance\" end\n",
       "",
       "pets: offered in an instance",
       expect="pets: not mounted, in an instance or stealthed", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\t\tor Yes(_G.IsStealthed) then\n",
       "\t\tthen\n",
       "pets: offered stealthed",
       expect="pets: not mounted, in an instance or stealthed", script=S)

mutate("Core.lua",
       "\t\t\tif hold then return nil, up, nil, hold, spell end\n",
       "",
       "pets: the holds ignored",
       expect="pets: not mounted, in an instance or stealthed", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\tif mine and mine.dismissed then return \"dismissed\" end\n",
       "",
       "pets: a pet put away brought back",
       expect="pets: a pet the player puts away from the journal stays away", script=S)

# --- the journal ---

mutate("Core.lua",
       "\t\t\tif journal then return nil, up, nil, \"journal\" end\n",
       "",
       "pets: the journal never asked",
       expect="pets: Forever brings a pet out of the journal itself", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\tif choice == \"last\" and mine and Summonable(mine.guid) then return mine.guid end\n",
       "",
       "pets: the pet out last forgotten",
       expect="pets: Forever brings a pet out of the journal itself", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\tif choice == \"random\" then return \"random\" end\n",
       "",
       "pets: any pet read as a favourite",
       expect="pets: Which pet brings out a favourite, or any pet", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\tif InCombatLockdown() then return end\n",
       "",
       "pets: summoned in a fight",
       expect="pets: the journal is not touched with the switch off, in a fight", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\treturn family ~= nil and family.journal == true and ns.OwnPick(family) ~= \"off\"\n",
       "\treturn family ~= nil and family.journal == true\n",
       "pets: the journal asked with the switch off",
       expect="pets: the journal is not touched with the switch off", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\tif mine and JournalOut() == false and (asked.guid == nil or asked.guid == mine.guid) then\n",
       "\tif mine then\n",
       "pets: another pet chosen read as put away",
       expect="pets: a summon of another pet is no putting away", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\tsession.asked = { guid = guid, at = GetTime(), standing = guid ~= nil and guid == session.standing }\n",
       "",
       "pets: the player's putting away unheard",
       expect="pets: a pet the player puts away from the journal stays away", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\t\t\tif session.failures >= GIVE_UP and not session.refused then\n",
       "\t\t\tif false then\n",
       "pets: a refusing journal asked for ever",
       expect="pets: a journal that brings nothing out three times", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\t\tif (who == \"Manners\" or who == \"Manners_MyBuffs\") and type(what) == \"string\"\n",
       "\t\tif type(what) == \"string\"\n",
       "pets: another addon's refusal taken for Manners'",
       expect="pets: the game naming Manners for a pet call stops the journal", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\tif last and last.family == family and last.item and InBags(last) then return false end\n",
       "",
       "pets: the journal over a bag pet used last",
       expect="pets: on Forever a bag pet used last is offered before the journal", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\t\tlocal out = JournalOut()\n\t\tif out then\n\t\t\tsession.failures = 0\n",
       "\t\tlocal out = false\n\t\tif out then\n\t\t\tsession.failures = 0\n",
       "pets: a summon that worked counted as refused",
       expect="pets: summons that work never add up to a refusal", script=S)

# --- what the page and the debug lines say ---

mutate("Modules/MyBuffs/Options.lua",
       "\t\t\t\t\tif family.pet then return pick() == \"off\" and not Page.BaggedHeld(family) end\n",
       "\t\t\t\t\tif family.pet then return true end\n",
       "pets: the switch never shown",
       expect="pets: off by default, the bags unread, and a switch shown", script=S)

mutate("Options/Shared.lua",
       "\tif family.journal and ns.PetJournalOwned and ns.PetJournalOwned() then return true end\n",
       "",
       "pets: the journal's pets not counted for the switch",
       expect="pets: Forever shows the switch for a pet in the journal", script=S)

mutate("Core.lua",
       "\toneOf(profile.ownBuffs, \"petChoice\", { last = true, favourite = true, random = true }, \"last\")\n",
       "",
       "pets: a nonsense Which pet kept",
       expect="pets: Forever shows the switch for a pet in the journal, and Which pet", script=S)

mutate("Commands.lua",
       "\t\telseif why == \"up\" and family.pet then\n",
       "\t\telseif false then\n",
       "pets: a pet out said as the label up",
       expect="pets: its use puts it out", script=S)

mutate("Commands.lua",
       "\t\telseif why == \"dismissed\" then\n",
       "\t\telseif false then\n",
       "pets: putting away unsaid",
       expect="pets: its use puts it out, the same use again puts it away", script=S)

mutate("Commands.lua",
       "\t\telseif why == \"instance\" then\n",
       "\t\telseif false then\n",
       "pets: the instance unsaid",
       expect="pets: not mounted, in an instance or stealthed", script=S)

mutate("Commands.lua",
       "\t\telseif why == \"refused\" then\n",
       "\t\telseif false then\n",
       "pets: the refusal unsaid",
       expect="pets: a journal that brings nothing out three times", script=S)

# --- Which pet, by name ---

BYNAME = "pets: Which pet lists the journal's pets by name"

mutate("Core.lua",
       "\t\tif not (type(choice) == \"string\" and choice:match(\"^pet:.+$\")) then\n",
       "\t\tif true then\n",
       "pets: a pet picked by name thrown out as a damaged setting",
       expect=BYNAME, script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\t\tif Summonable(picked) then return picked, \"picked\" end\n",
       "",
       "pets: the pet picked by name never the one brought out",
       expect=BYNAME, script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\t\tif Summonable(picked) then return picked, \"picked\" end\n\t\tchoice = \"last\"\n",
       "\t\tif Summonable(picked) then return picked, \"picked\" end\n",
       "pets: a pet picked and gone not read as the one out last",
       expect="with the pet picked gone", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\t\tif type(guid) == \"string\" and guid ~= \"\" and Summonable(guid) then\n",
       "\t\tif type(guid) == \"string\" and guid ~= \"\" then\n",
       "pets: a pet that cannot be brought out listed",
       expect="a pet that cannot be brought out is listed", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\t\t\tlocal shown = type(custom) == \"string\" and custom ~= \"\" and custom or name\n",
       "\t\t\tlocal shown = name\n",
       "pets: a pet the player named listed under its kind's name",
       expect="a pet the player named reads", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\t\tif n > 1 then pet.label = (\"%s (%d)\"):format(pet.name, n) end\n",
       "",
       "pets: two pets of a name not told apart",
       expect="two of a name read", script=S)

mutate("Modules/MyBuffs/Companion.lua",
       "\tif type(ids) ~= \"table\" then return out end\n",
       "",
       "pets: an answer that is no list of pets walked as one",
       expect=BYNAME, script=S)

mutate("Modules/MyBuffs/Options.lua",
       "\t\t\t\t\t\treturn \"last\"\n\t\t\t\t\tend\n\t\t\t\t\treturn choice\n",
       "\t\t\t\t\t\treturn choice\n\t\t\t\t\tend\n\t\t\t\t\treturn choice\n",
       "pets: a pet no longer in the journal left as the page's blank choice",
       expect="a pet no longer in the journal reads", script=S)

mutate("Core.lua",
       "if ns.ReadPet then return ns.ReadPet(family) end",
       "if ns.ReadPet then return ns.ReadPet(family) or false end",
       "audit December: a withheld journal means no pet",
       expect="pets: hidden journal answers", script="runscenarios.py")

mutate("Modules/MyBuffs/Companion.lua",
       "elseif out == false then\n\t\t\tsession.failures",
       "else\n\t\t\tsession.failures",
       "audit December: a withheld journal counts as a failed summon",
       expect="pets: hidden journal answers", script="runscenarios.py")

mutate("Modules/MyBuffs/Companion.lua",
       "(who == \"Manners\" or who == \"Manners_MyBuffs\")",
       "who == \"Manners\"",
       "follow-up: a refused journal call is retried by the module",
       expect="pets: a blocked My Buffs summon", script="runscenarios.py")

mutate("Modules/MyBuffs/Companion.lua",
       "(what:find(\"SummonRandomPet\", 1, true) or what:find(\"SummonPetByGUID\", 1, true))",
       "what:find(\"Pet\", 1, true)",
       "follow-up: an unrelated action stops journal calls",
       expect="pets: a blocked My Buffs summon", script="runscenarios.py")

# Which of several: the one used last, by the item in the bags.
mutate("Core.lua",
       "\t\tlocal spell = ns.FindOwnSpell(pet or type(memory) == \"table\" and memory[family.key] or nil)\n",
       "\t\tlocal spell = ns.FindOwnSpell(type(memory) == \"table\" and memory[family.key] or nil)\n",
       "pets: the first of the list, not the one you had out",
       expect="pets: of several in the bags the one you had out is offered again", script=S)
mutate("Modules/MyBuffs/Companion.lua",
       "bySpell[spell.ranks[1]] = spell end\n",
       "bySpell[spell.ranks[1]] = family.spells[1] end\n",
       "pets: an egg used is remembered as the first of the list",
       expect="pets: an egg used last is offered again, and the journal summons nothing over it", script=S)
