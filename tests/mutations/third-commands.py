# The third pass of 21 to 23 December over the slash commands, the greeting, the
# settings strings, the profiles and the module host (Commands.lua, AutoProfile.lua,
# Modules.lua): each fault put back has to be caught by the scenario in
# tests/scenarios/third-commands.lua that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"

# ------------------------------------------------------------------ profiles
A = "AutoProfile.lua"
mutate(A, "\tif count == 1 then return L[\"1 character (%s)\"]:format(others[1]) end\n",
       "",
       "third-commands: one character counted as '1 characters'",
       expect="third-commands: a profile one other character is on", script=S)
mutate(A, "\tif name == DEFAULT then\n\t\treturn L[\"Delete %s? These characters start",
       "\tif false then\n\t\treturn L[\"Delete %s? These characters start",
       "third-commands: deleting Default promises its characters go to Default",
       expect="third-commands: deleting Default says", script=S)
mutate(A, "\tlocal start = P.StartProfile() == old\n",
       "\tlocal start = Global() and Global().newCharacters == old\n",
       "third-commands: a rename of Default leaves new characters on an empty one",
       expect="third-commands: Default renamed is still", script=S)
mutate(A, "global.newCharacters = name ~= DEFAULT and name or nil end\n",
       "global.newCharacters = name end\n",
       "third-commands: the undo of that rename keeps Default as a name",
       expect="third-commands: Default renamed is still", script=S)
REGIONAL = "third-commands: on a client of regional names a first login"
mutate(A, "\tif plain((ns.safecall(_G.RegionalUniqueNamesEnabled))) == true then\n",
       "\tif false then\n",
       "third-commands: a character of WoW Forever keyed by its realm",
       expect=REGIONAL, script=S)
mutate(A, "\tif dead and type(sv.profileKeys) == \"table\" then\n",
       "\tif false then\n",
       "third-commands: the characters that never were stay on the Profiles page",
       expect=REGIONAL, script=S)
mutate(A, "\t\t\t\tand not (type(sv.char) == \"table\" and sv.char[char] ~= nil) then\n",
       "\t\t\t\tthen\n",
       "third-commands: a character's record goes though it has settings of its own",
       expect=REGIONAL, script=S)

# ----------------------------------------------------------- the module host
mutate(A, "\tdb:ResetProfile()\n\tns.KeepMigrated(before)\n",
       "\tdb:ResetProfile()\n",
       "third-commands: a reset forgets whose modules were settled",
       expect="third-commands: a profile reset or copied into", script=S)
mutate(A, "\tdb:CopyProfile(name, true)\n\tns.KeepMigrated(before)\n",
       "\tdb:CopyProfile(name, true)\n",
       "third-commands: a copy into a profile forgets whose modules were settled",
       expect="third-commands: a profile reset or copied into", script=S)
mutate("Modules.lua", "\t\tfor character, done in pairs(type(before[marker]) == \"table\" and before[marker] or {}) do\n",
       "\t\tfor character, done in pairs({ [\"Beth - Mockrealm\"] = true }) do\n",
       "third-commands: a reset settles the modules of one who was never carried over",
       expect="third-commands: a reset or a copy settles nothing", script=S)

# ------------------------------------------------------- the slash commands
C = "Commands.lua"
SAID = "third-commands: on and off after quiet, verbose, restore and clicks"
mutate(C, "\tif word == \"on\" then return true end\n\tif word == \"off\" then return false end\n",
       "",
       "third-commands: 'quiet off' switches it on",
       expect=SAID, script=S)
for field, now in (("filters.restoreTarget", "db.filters.restoreTarget"), ("debugClicks", "db.debugClicks"),
                   ("verbose", "db.verbose"), ("silentChat", "db.silentChat")):
    mutate(C, "\t\tdb.%s = Wanted(rest, %s)\n" % (field, now),
           "\t\tdb.%s = not %s\n" % (field, now),
           "third-commands: the word after the command for %s is not read" % field,
           expect=SAID, script=S)
mutate(C, "\t\t\tPrintHolds(self, db, GetTime())\n",
       "\t\t\tif not db.enabled then\n"
       "\t\t\t\tself:Print(\"|cffff8080\" .. L[\"switched OFF on this profile -- nothing is recorded or offered; /manners on\"] .. \"|r\")\n"
       "\t\t\tend\n",
       "third-commands: a hunter's /manners debug says nothing of a snooze",
       expect="third-commands: /manners debug says what holds the prompt", script=S)
ECHO = "third-commands: /manners debug says of the last thank what the game showed"
mutate(C, "\t\telseif echo and echo.done and not echo.hidden and echo.echoes == 0 then\n",
       "\t\telseif false then\n",
       "third-commands: a thank the game showed nothing of reads as unknown",
       expect=ECHO, script=S)
mutate(C, "\t\tif echo and echo.named > 0 then\n",
       "\t\tif echo and echo.echoes > 0 then\n",
       "third-commands: a /wave of yours reads as the thank",
       expect=ECHO, script=S)
mutate(C, "\t\telseif echo and echo.done and not echo.hidden and echo.echoes == 0 then\n",
       "\t\telseif echo and echo.done and not echo.hidden then\n",
       "third-commands: a /wave of yours reads as nothing at all",
       expect=ECHO, script=S)
mutate("Favours.lua", "\t\t\tfor i = 1, #open do open[i].hidden = true end\n",
       "",
       "third-commands: chat kept from addons reads as a thank that never went",
       expect=ECHO, script=S)
mutate("Favours.lua", "\t\t\t\tmine.done = true\n",
       "",
       "third-commands: the thank's echo is never settled",
       expect=ECHO, script=S)
mutate(C, "args = \" [add||remove <name or id>]\"",
       "args = \" [add|remove <name or id>]\"",
       "third-commands: the help loses a letter to a colour's end",
       expect="third-commands: the help writes every |", script=S)

# -------------------------------------------------------- settings strings
SERVICES = "third-commands: a settings string carries what was chosen on Services"
mutate(C, "\t\tfor _, service in ipairs(SERVICES) do\n",
       "\t\tfor _, service in ipairs({}) do\n",
       "third-commands: a settings string leaves the Services page out",
       expect=SERVICES, script=S)
mutate(C, "\t\t\tadd(\"scopes\", \"set\", nil, \"none\")\n",
       "\t\t\tadd(\"scopes\", \"set\")\n",
       "third-commands: nobody may ask travels as everybody may",
       expect=SERVICES, script=S)
mutate(C, "\t\t\tif service == \"portal\" then add(\"destinations\", \"offids\") end\n",
       "",
       "third-commands: the portals switched off do not travel",
       expect=SERVICES, script=S)
mutate(C, "\t\t\tif field.choices and not field.choices[text or \"\"] then return nil end\n",
       "",
       "third-commands: a service is given a choice there is not",
       expect=SERVICES, script=S)
mutate(C, "\t\t\t\tif type(services[service]) == \"table\" and next(services[service]) == nil then services[service] = nil end\n",
       "",
       "third-commands: a paste makes a table for every service",
       expect=SERVICES, script=S)
mutate(C, "\t\t\tif next(services) == nil then profile.services = nil end\n",
       "",
       "third-commands: the undo of a string leaves a table of no services",
       expect=SERVICES, script=S)
OLDER = "third-commands: a string from an older release"
mutate(C, ", [\"prompt.fightKeySpells\"] = true,\n",
       ",\n",
       "third-commands: the fight key's spells of eight releases are a newer version's",
       expect=OLDER, script=S)
mutate(C, "\t\t\t\telseif SHARE_RETIRED[name] then\n",
       "\t\t\t\telseif false then\n",
       "third-commands: a retired setting is called a newer version's",
       expect=OLDER, script=S)
mutate(C, "ipairs(raw == \"0\" and { \"dampenFoe\", \"amplifyFoe\", \"barrierFoe\" } or {}) do\n",
       "ipairs({}) do\n",
       "third-commands: an older string's enemy switch is lost",
       expect=OLDER, script=S)

# ------------------------------------------------------------- the greeting
NEW = "third-commands: a new character with an armor of his own"
mutate(C, "\tlocal learn = not force and ns.FirstBuffToLearn()\n",
       "\tlocal learn = not force and not ns.CanCastAnything() and ns.FirstBuffToLearn()\n",
       "third-commands: a new mage is promised passers-by he cannot buff",
       expect=NEW, script=S)
mutate(C, "\t\t\taddon:Print((ns.OwnBuffsLive()\n",
       "\t\t\taddon:Print((false\n",
       "third-commands: a new mage is told nothing starts before the trainer",
       expect=NEW, script=S)
mutate("Core.lua", "\t\telseif ns.FirstBuffToLearn() then\n",
       "\t\telseif false then\n",
       "third-commands: every login says a new character has nothing",
       expect=NEW, script=S)
mutate(C, "\tlocal owed = store.welcomeWaits == true\n",
       "\tlocal owed = false\n",
       "third-commands: a new install's first character is never told what the prompt is",
       expect=NEW, script=S)
mutate(C, "\t\t\tstore.welcomeWaits = addon.db.profile.firstRun == \"pending\" or \"short\"\n",
       "\t\t\tstore.welcomeWaits = true\n",
       "third-commands: another character who waited hears the whole tour",
       expect="third-commands: another character who waited for the trainer", script=S)
mutate(C, "(not first or level < at) then first, at = buff, level end\n",
       "not first then first, at = buff, level end\n",
       "third-commands: a new paladin is told to wait for the later blessing",
       expect="third-commands: a new character is told of the buff he learns first", script=S)
READY = "third-commands: another character on settings already made"
mutate(C, "\tlocal settled = not (force or owed) and profile.firstRun ~= \"pending\"\n",
       "\tlocal settled = false\n",
       "third-commands: every new character hears the whole tour",
       expect=READY, script=S)
mutate(C, "\tlocal settled = not (force or owed) and profile.firstRun ~= \"pending\"\n",
       "\tlocal settled = profile.firstRun ~= \"pending\"\n",
       "third-commands: /manners welcome explains nothing on settings already made",
       expect=READY, script=S)
mutate(C, "\t\tif who.owed and who.group then\n\t\t\taddon:Print(who.strangers\n",
       "\t\tif true then\n\t\t\taddon:Print(true\n",
       "third-commands: strangers promised with only people who buff you on",
       expect=READY, script=S)
mutate(C, "\t\t\taddon:Print(who.owed and not who.strangers\n",
       "\t\t\taddon:Print(true\n",
       "third-commands: favours promised with People who buff me off",
       expect=READY, script=S)
mutate(C, "ns.OwnItemsHeld()) and ns.OwnBuffsLive()\n",
       "ns.OwnItemsHeld())\n",
       "third-commands: a hunter with his own buffs off is shown a prompt that never comes",
       expect="own: nothing for others, and the launcher and the login say the prompt is yours", script=S)
