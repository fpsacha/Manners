# The third pass over Pets (Modules/Pets/): every fault put back is caught by the
# scenario in tests/scenarios/third-pets.lua that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
T = "third-pets: "
PET = "Modules/Pets/HunterPet.lua"
COMPANION = "Modules/Pets/Companion.lua"

# ------------------------------------------------ the food
QUEST = T + "a quest item is never the pet's food"
mutate(PET, "\t\tif mine[item] == false or class == QUEST then\n",
       "\t\tif mine[item] == false then\n",
       "third-pets: quest meat is fed to the pet", expect=QUEST, script=S)
mutate(PET, " or wellFed[item] or ItemClass(item) == QUEST then return false end\n",
       " or wellFed[item] then return false end\n",
       "third-pets: quest meat counts as meals at a vendor", expect=QUEST, script=S)
mutate(PET, "\tlocal info = _G.C_Item and _G.C_Item.GetItemInfoInstant or _G.GetItemInfoInstant\n",
       "\tlocal info = _G.GetItemInfoInstant\n",
       "third-pets: an item's class asked of the old global alone", expect=QUEST, script=S)
RAW = T + "a reagent waits for the food that is only food"
mutate(PET, "level = level, raw = class ~= nil and class ~= 0 }\n",
       "level = level, raw = false }\n",
       "third-pets: an alchemist's eel fed before quail", expect=RAW, script=S)
mutate(PET, "\t\tif level >= floor and (not best or (best.raw and not c.raw)\n",
       "\t\tif (level >= floor or not c.raw) and (not best or (best.raw and not c.raw)\n",
       "third-pets: food too low for the pet before raw fish it can eat", expect=RAW, script=S)

# ------------------------------------------------ the game's refusals
mutate(PET, " PETTAME_NOPETAVAILABLE = \"nopet\",\n", "\n",
       "third-pets: no pet to summon is not heard",
       expect=T + "no pet to summon ends the asking", script=S)
mutate(PET, "\t\t-- one with the pet, with \"dead\" (Revive again) or with no pet at all.\n\t\tchar.beastDead = nil\n",
       "\t\t-- one with the pet, with \"dead\" (Revive again) or with no pet at all.\n",
       "third-pets: Revive asked again and again with no pet",
       expect=T + "a revive refused for want of a pet is not asked again", script=S)

# ------------------------------------------------ the moments in the list
LISTED = T + "a moment pressed or let go in the list is gone for its gap"
mutate(PET, "\t\tif moment == m then Answered() end\n", "\t\tif moment == m then moment = nil end\n",
       "third-pets: a pat pressed in the list spends no gap", expect=LISTED, script=S)
mutate(PET, "K.NOT_NOW.feed) end\n\t\t\tAnswered()\n", "K.NOT_NOW.feed) end\n\t\t\tmoment = nil\n",
       "third-pets: a pat let go in the list spends no gap", expect=LISTED, script=S)
mutate(PET, "\t\tif not moment.shownAt and (moment.kind == \"road\" or moment.kind == \"play\") then clock.quietSince = now end\n",
       "",
       "third-pets: a pat nobody saw comes back every half minute",
       expect=T + "a pat that lapsed unseen waits for a quiet stretch of its own", script=S)
COMPANIONS = T + "a companion's moment pressed or let go in the list is gone for its gap"
mutate(COMPANION, "\tif moment == m then Answered() end\n", "\tif moment == m then moment = nil end\n",
       "third-pets: a companion's pat pressed in the list spends no gap", expect=COMPANIONS, script=S)
mutate(COMPANION, "local function LetGo(fromRow)\n\tAnswered()\n", "local function LetGo(fromRow)\n\tmoment = nil\n",
       "third-pets: a companion's pat let go in the list spends no gap", expect=COMPANIONS, script=S)
mutate(COMPANION, "\t\tif OnItsOwn(moment.kind) and not moment.shownAt then clock.lapsedAt = now end\n", "",
       "third-pets: a game with no key pressed comes round every two minutes",
       expect=T + "a companion's pat or game that lapsed unseen is not asked again at once", script=S)
mutate(COMPANION, "\tif OnItsOwn(kind) and clock.lapsedAt and", "\tif clock.lapsedAt and",
       "third-pets: a game that lapsed holds back the treat for a quest",
       expect=T + "a companion's pat or game that lapsed unseen is not asked again at once", script=S)

# ------------------------------------------------ the voice
VOICE = T + "a companion's line goes by its own switch, not by a hunter's"
mutate(COMPANION, "\tif lines[n + 1] and beast and beast.companionWords ~= false and Beast.VoiceOpen() then\n",
       "\tif lines[n + 1] and beast and beast.companionWords ~= false and beast.all ~= false and Beast.VoiceOpen() then\n",
       "third-pets: a hunter's switch silences a mage's companion", expect=VOICE, script=S)
mutate(COMPANION, "beast.companionWords ~= false and Beast.VoiceOpen() then out[2]",
       "beast.companionWords ~= false and beast.all ~= false and Beast.VoiceOpen() then out[2]",
       "third-pets: a hunter's switch takes the companion's line off the tooltip", expect=VOICE, script=S)

# ------------------------------------------------ names
LATE = T + "a pet whose name comes a moment late is met all the same"
mutate(PET, "\t\t\tlocal come = st.met == nil\n", "\t\t\tlocal come = not wasOut\n",
       "third-pets: a name a moment late loses the welcome", expect=LATE, script=S)
mutate(PET, "\t\t\tst.met = name\n", "",
       "third-pets: a pet out all along comes at every read", expect=LATE, script=S)
CALLED = T + "a pet called after the login is greeted once its name is known"
mutate(PET, "\tif not (st.out and st.name) or clock.greeted then return end\n",
       "\tif not st.out or clock.greeted then return end\n",
       "third-pets: the good morning spent on a pet with no name yet", expect=CALLED, script=S)
GREETS = "\t\t\tif since and since >= K.HELLO_AFTER and since < K.HELLO_WINDOW then Greet(now) end\n"
mutate(PET, GREETS, "",
       "third-pets: no hello for a pet called after the login", expect=CALLED, script=S)
mutate(PET, GREETS, "\t\t\tif since and since < K.HELLO_WINDOW then Greet(now) end\n",
       "third-pets: a hello while the world still comes up", expect=CALLED, script=S)
mutate(PET, GREETS, "\t\t\tif since and since >= K.HELLO_AFTER then Greet(now) end\n",
       "third-pets: a hello for the login whenever the pet comes out", expect=CALLED, script=S)
RENAMED = T + "a companion renamed while it is out goes by its new name"
mutate(COMPANION, "\tnamed.guid = nil\n\tlocal name = Out()\n", "\tlocal name = Out()\n",
       "third-pets: a companion's old name for as long as it is out", expect=RENAMED, script=S)
mutate(COMPANION, "\t\tif not named.name then named.guid = nil end\n", "",
       "third-pets: a journal with no name yet is never asked again", expect=RENAMED, script=S)

# ------------------------------------------------ loading screens
mutate(PET, "\t\tclock.quietSince = clock.quietSince or now\n", "",
       "third-pets: no quiet road after a reload",
       expect=T + "a quiet road counts from a reload too", script=S)
mutate(PET, "\t\tclock.quietSince = clock.quietSince or now\n", "\t\tclock.quietSince = now\n",
       "third-pets: every portal starts the quiet road again",
       expect=T + "a quiet road counts from a reload too", script=S)
HOME = T + "home by a loading screen brings the cuddle"
mutate(COMPANION, "\t\tRested(Ask(\"IsResting\") == true, now)\n\t\tif first == true and OutGuid() then\n",
       "\t\tclock.resting = Ask(\"IsResting\") == true\n\t\tif not clock.resting then Rested(false, now) end\n"
       "\t\tif first == true and OutGuid() then\n",
       "third-pets: a portal home brings no cuddle", expect=HOME, script=S)
mutate(COMPANION, "\t\tif first == true or second == true then clock.resting = nil end\n", "",
       "third-pets: a login at an inn is a homecoming", expect=HOME, script=S)

# ------------------------------------------------ the night
NIGHT = T + "a night at the inn, with the switches as they ship"
mutate("Queue.lua", "\tns.TellModules(\"Logout\")\n", "",
       "third-pets: the logout is not told to the modules", expect=NIGHT, script=S)
mutate(PET, "\t\t\t\tand time() - night.at >= K.NIGHT and night.name or nil\n",
       "\t\t\t\tand night.name or nil\n",
       "third-pets: ten minutes offline are a night at the inn", expect=NIGHT, script=S)
mutate(PET, "\tif not (ns.ModuleActive(\"pets\") and IsHunter()) then return end\n\tlocal char = Char()\n\tif char and st.out",
       "\tlocal char = Char()\n\tif char and st.out",
       "third-pets: a night kept with Pets off", expect=NIGHT, script=S)

mutate("Core.lua", "\tself.db.RegisterCallback(self, \"OnDatabaseShutdown\", \"SaveAtLogout\")\n",
       "\tself.db.RegisterCallback(self, \"OnDatabaseShutdown\", \"SaveDebts\")\n",
       "third-pets: the logout saves the favours and tells nobody", expect=NIGHT, script=S)
SETTING = T + "a setting that keeps or forgets the favours is no logout"
mutate("Queue.lua", "\tns.Guard(\"SaveDebts\", SaveDebts)\nend\n",
       "\tns.Guard(\"SaveDebts\", SaveDebts)\n\tns.TellModules(\"Logout\")\nend\n",
       "third-pets: a setting changed at an inn is a night there", expect=SETTING, script=S)
mutate("Queue.lua", "\tself:SaveDebts()\n\tns.TellModules(", "\tns.TellModules(",
       "third-pets: the logout forgets the favours", expect=SETTING, script=S)

# ------------------------------------------------ an encounter
mutate(PET, "\treturn Ask(encounter and encounter.IsEncounterInProgress or _G.IsEncounterInProgress) == true\n",
       "\treturn Ask(_G.IsEncounterInProgress) == true\n",
       "third-pets: an encounter asked of the old global alone",
       expect=T + "no moment in an encounter, by the call the client has", script=S)

# ------------------------------------------------ the page
OPTIONS = "Modules/Pets/Options.lua"
JOURNAL = T + "no companion page on a client with no journal, whatever calls it has"
mutate(OPTIONS, "\treturn not (ns.Beast.Companion.HasJournal and type(journal) == \"table\"\n",
       "\treturn not (type(journal) == \"table\"\n",
       "third-pets: a companion's page on Classic Era", expect=JOURNAL, script=S)
mutate(COMPANION, "beast.companion == true\n\t\tand Companion.HasJournal\n", "beast.companion == true\n",
       "third-pets: moments watched for with no journal", expect=JOURNAL, script=S)
mutate(OPTIONS, "\telseif ns.Beast and not ns.Beast.IsHunter() then\n", "\telseif false then\n",
       "third-pets: a mage's page speaks of his pet on Classic Era", expect=JOURNAL, script=S)
mutate("Options/Start.lua", "\treturn companion and companion.journal\n", "\treturn true\n",
       "third-pets: the module promises a companion's moments on Classic Era", expect=JOURNAL, script=S)
mutate(OPTIONS, "\t\t{ \"who.beastCompanionMode\", indent = true },\n",
       "\t\t\"who.beastCompanionMode\",\n",
       "third-pets: a companion's choice greyed under a switch that is off",
       expect=T + "the companion's choices are drawn once its switch is on", script=S)
CARD = T + "a hunter's moments are one card, open, under their switch"
mutate(OPTIONS, "icon = SECTION_ICONS[\"pet.moments\"], items = MomentItems() }",
       "icon = SECTION_ICONS[\"pet.moments\"], fold = true, items = MomentItems() }",
       "third-pets: a hunter's moments shut in a fold", expect=CARD, script=S)
mutate(OPTIONS, "\t\torder = 15.9851, hidden = function() return NotHunter() or BondOff() end, disabled = BondOff,\n",
       "\t\torder = 15.9851, hidden = NotHunter, disabled = BondOff,\n",
       "third-pets: how often moments come drawn greyed with everything off",
       expect=CARD, script=S)
CARE = T + "pet care greyed by my own reminders names their switch"
LAYOUT = "Options/Window/Layout.lua"
mutate(LAYOUT, "\t\t[\"who.beastCall\"] = function()\n", "\t\t[\"who.beastCalled\"] = function()\n",
       "third-pets: pet care greyed with no reason", expect=CARE, script=S)
mutate(LAYOUT, "\t\t\tif ns.db.profile.beast.all == false then return nil end\n", "",
       "third-pets: pet care names the wrong switch with everything off", expect=CARE, script=S)
mutate(LAYOUT, "\t\t\treturn L[\"Turn on %s first\"]:format(page and (\"%s (%s)\"):format(NameOf(\"who.self\"), page)\n",
       "\t\t\treturn L[\"Turn on %s first\"]:format(true and (\"%s (%s)\"):format(NameOf(\"who.self\"), \"\")\n",
       "third-pets: pet care names a switch of a module that is off", expect=CARE, script=S)
