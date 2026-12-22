# The third pass of 21 to 23 December over the slash commands, the greeting, the
# settings strings, the profiles and the module host (Commands.lua, AutoProfile.lua,
# Modules.lua): each fault put back has to be caught by the scenario in
# tests/scenarios/third-commands.lua that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"

# ------------------------------------------------------------------ profiles
A = "AutoProfile.lua"
mutate(A, "\tif count == 1 then return L[\"1 character: %s\"]:format(others[1]) end\n",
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
mutate(A, "\t\tif event == \"OnProfileReset\" or event == \"OnProfileCopied\" then ns.KeepMigrated(",
       "\t\tif event == \"OnProfileCopied\" then ns.KeepMigrated(",
       "third-commands: a reset forgets whose modules were settled",
       expect="third-commands: a profile reset or copied into", script=S)
mutate(A, "\t\tif event == \"OnProfileReset\" or event == \"OnProfileCopied\" then ns.KeepMigrated(",
       "\t\tif event == \"OnProfileReset\" then ns.KeepMigrated(",
       "third-commands: a copy into a profile forgets whose modules were settled",
       expect="third-commands: a profile reset or copied into", script=S)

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
mutate(C, "\t\telseif echo and echo.done and not echo.hidden then\n",
       "\t\telseif false then\n",
       "third-commands: a thank the game showed nothing of reads as unknown",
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
