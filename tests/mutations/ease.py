# Mutations for the convenience work: the snooze, "Not while mounted", the
# minimap menu, the help and its did-you-mean, and sharing settings as text.
# Each one is caught by the scenario in tests/scenarios/ease.lua it names.
#
# Run by selftest.py with mutate() in scope.

# ------------------------------------------------------------------ snooze

# The prompt's own reading of the snooze taken out: a snooze that hides nothing.
mutate("Prompt/Refresh.lua",
       "\tif ns.SnoozeLeft(now) then\n\t\tself:ApplyTarget(nil)\n\t\tR.button:Hide()\n",
       "\tif false then\n\t\tself:ApplyTarget(nil)\n\t\tR.button:Hide()\n",
       "a snooze that hides nothing",
       expect="ease: snooze hides the prompt and brings it back on time",
       script="runscenarios.py")

# The scan never noticing a snooze ran out, so its end is never said.
mutate("Core.lua",
       "\tns.EndSnoozeIfDue(now)\n\tns.Prompt:Refresh()\n",
       "\tns.Prompt:Refresh()\n",
       "a snooze that ends without a word",
       expect="ended without a word",
       script="runscenarios.py")

# The end of a snooze said to somebody who switched chat output off.
mutate("Commands.lua",
       "\tif addon.db.profile.verbose then addon:Print(SnoozeOverText()) end\n",
       "\taddon:Print(SnoozeOverText())\n",
       "the snooze's end said with chat output off",
       expect="announced with chat output switched off",
       script="runscenarios.py")

# The obvious way to write a snooze: take the button down straight away. In a
# fight that is a protected call the client refuses.
mutate("Commands.lua",
       "\tsnoozeUntil = GetTime() + minutes * 60\n"
       "\t-- Refresh decides for itself what it may do in a fight, and in one it\n"
       "\t-- leaves the panel exactly as the fight found it.\n"
       "\tns.Guard(\"snooze\", ns.Prompt.Refresh, ns.Prompt)\n",
       "\tsnoozeUntil = GetTime() + minutes * 60\n"
       "\tns.Prompt:GetButton():Hide()\n",
       "a snooze that hides the button in a fight",
       expect="ease: a snooze started in a fight waits for the fight to end",
       script="runscenarios.py")

# A snooze started in a fight described as though it had already taken effect.
mutate("Commands.lua",
       "\telseif InCombatLockdown() then\n\t\t-- Not \"it goes when the fight ends\"",
       "\telseif false then\n\t\t-- Not \"it goes when the fight ends\"",
       "a snooze in a fight silent about the wait",
       expect="did not say it waits for the fight",
       script="runscenarios.py")

# A keypress on the snoozed prompt told "nobody to buff".
mutate("Prompt/Press.lua",
       "\t\telseif ns.SnoozeLeft(now) then\n",
       "\t\telseif false then\n",
       "a keypress while snoozed saying nobody to buff",
       expect="did not say it is snoozed",
       script="runscenarios.py")

# The launcher's text knowing nothing about a snooze.
mutate("Options/Launcher.lua",
       "\tif ends then return L[\"%s |cffffd100snoozed %s|r\"]:format(\"Manners\", ends) end\n",
       "",
       "a launcher that never mentions the snooze",
       expect="the launcher's text does not say a snooze is running",
       script="runscenarios.py")

# The unit the help itself uses, refused.
mutate("Commands.lua",
       "\t[\"\"] = 1, m = 1, min = 1, mins = 1, minute = 1, minutes = 1,\n",
       "\t[\"\"] = 1, m = 1, min = 1, mins = 1,\n",
       "a snooze that refuses 15 minutes",
       expect="/manners snooze 15 minutes snoozed for",
       script="runscenarios.py")

mutate("Commands.lua",
       "\th = 60, hr = 60, hrs = 60, hour = 60, hours = 60,\n",
       "",
       "a snooze that refuses hours",
       expect="/manners snooze 1h snoozed for",
       script="runscenarios.py")

# A 24-hour time for somebody whose clock says PM.
mutate("Commands.lua",
       "\treturn ok and plain(value) == \"0\"\n",
       "\treturn false\n",
       "a snooze end on a clock not the player's",
       expect="a 12-hour clock was told",
       script="runscenarios.py")

# ------------------------------------------------------------------ mounted

mutate("Queue.lua",
       "\tif ns.HiddenWhileMounted() then return {}, true end\n",
       "",
       "Not while mounted that hides nothing",
       expect="ease: not while mounted",
       script="runscenarios.py")

mutate("Core.lua",
       "\t\t\thideMounted = false,\n",
       "\t\t\thideMounted = true,\n",
       "Not while mounted on by default",
       expect="on by default",
       script="runscenarios.py")

mutate("Core.lua",
       "\t\t\t\t\tleaves[#leaves + 1] = { key, k, kind, v }\n",
       "\t\t\t\t\tif k ~= \"hideMounted\" then leaves[#leaves + 1] = { key, k, kind, v } end\n",
       "Not while mounted left out of the repair",
       expect="survived the repair",
       script="runscenarios.py")

mutate("Queue.lua",
       "\treturn plain(safecall(IsMounted)) == true\n",
       "\treturn plain(IsMounted()) == true\n",
       "a throwing IsMounted taking the queue down",
       expect="took the queue down with it",
       script="runscenarios.py")

# ------------------------------------------------------------------ minimap

mutate("Options/Launcher.lua",
       "\tif mouseButton == \"RightButton\" and OpenLauncherMenu(owner, later) then return end\n",
       "",
       "a right-click that opens no menu",
       expect="ease: the minimap right-click opens a menu",
       script="runscenarios.py")

mutate("Options/Launcher.lua",
       "\tfor _, minutes in ipairs(MENU_SNOOZE_MINUTES) do\n",
       "\tfor _, minutes in ipairs({}) do\n",
       "a menu with no snooze in it",
       expect="the menu is missing entries",
       script="runscenarios.py")

mutate("Options/Launcher.lua",
       "\tif HasLauncherMenu() then\n",
       "\t\t\t\tif false then\n",
       "a tooltip that does not mention the menu",
       expect="the tooltip does not list what the clicks do",
       script="runscenarios.py")

# ------------------------------------------------------------------ help

# A command the dispatcher answers to, dropped from the list the help prints.
mutate("Commands.lua",
       "\t{ word = \"export\", group = \"share\", help = L[\"copy these settings as one line of text\"] },\n",
       "",
       "a real command missing from the help",
       expect="is a real command the help never",
       script="runscenarios.py")

# A group missing, so every command in it goes unprinted.
mutate("Commands.lua",
       "\t{ key = \"trouble\", title = L[\"When something is wrong\"] },\n",
       "",
       "a help group nobody prints",
       expect="ease: help lists every real command",
       script="runscenarios.py")

mutate("Commands.lua",
       "\t\tif closest then\n",
       "\t\tif false then\n",
       "no did-you-mean",
       expect="ease: did you mean",
       script="runscenarios.py")

# A guess for anything at all.
mutate("Commands.lua",
       "\tlocal allowed = #word >= 6 and 2 or 1\n",
       "\tlocal allowed = 99\n",
       "a did-you-mean that always guesses",
       expect="was answered with a guess",
       script="runscenarios.py")

# A guess at a developer tool that still says the help lists it, which the help
# does not.
mutate("Commands.lua",
       "\t\t\t\tif command.word == closest then\n",
       "\t\t\t\tif false then\n",
       "a guess at a developer tool sent to the help",
       expect="did not point at the list that has it",
       script="runscenarios.py")

# Two slips allowed in a five-letter word, which makes "reset" into "test".
mutate("Commands.lua",
       "\tlocal allowed = #word >= 6 and 2 or 1\n",
       "\tlocal allowed = #word <= 4 and 1 or 2\n",
       "a did-you-mean that guesses test for reset",
       expect="/manners reset was answered with a guess",
       script="runscenarios.py")

# Two letters swapped counted as two slips, so "tset" finds nothing.
mutate("Commands.lua",
       "\t\t\t\tbest = math.min(best, rows[i - 2][j - 2] + 1)\n",
       "\t\t\t\tbest = best\n",
       "a did-you-mean blind to swapped letters",
       expect="/manners tset did not suggest",
       script="runscenarios.py")

# A command suggested to itself: the guess a missing branch hides behind.
mutate("Commands.lua",
       "\tfor _, candidate in ipairs(words) do\n\t\tif candidate == word then return nil end\n\tend\n",
       "",
       "a command suggested to itself",
       expect="a real command, would be answered with a guess",
       script="runscenarios.py")

# An advertised command with no branch. The walk in the main file finds it by
# the full help it falls through to, which a guess of itself used to replace.
mutate("Commands.lua",
       "\telseif input == \"forms\" then\n",
       "\telseif false then\n",
       "an advertised command with no branch",
       expect="every advertised command exists",
       script="runscenarios.py")

# ------------------------------------------------------------------ sharing

# The separators left unescaped, so a line of text with ; or = in it breaks the
# string it is written into.
mutate("Commands.lua",
       "\treturn (s:gsub(\"[^%w_%.%-!%?'%(%){}/ ]\", function(c)\n",
       "\treturn (s:gsub(\"[^%w_%.%-!%?'%(%){}/ ;=]\", function(c)\n",
       "an export that does not escape its separators",
       expect="ease: export and import round-trip",
       script="runscenarios.py")

# Everything the string does not name left as it was, so an import is a merge
# and its undo leaves the imported settings behind.
mutate("Commands.lua",
       "\t\tif value == nil then value = CopyValue(field.default) end\n",
       "\t\tif value == nil then value = holder[field.key] end\n",
       "an import that does not reset what it leaves out",
       expect="did not put the old settings back",
       script="runscenarios.py")

mutate("Commands.lua",
       "\t\t\telseif not own and SHARE_KEEP_MINE[field.name] then\n",
       "\t\t\telseif false then\n",
       "an import that switches speech on",
       expect="switched on speaking to other players",
       script="runscenarios.py")

# The switch kept and everything behind it handed over: the player who says
# "thanks" in /say starts yelling a stranger's words.
mutate("Commands.lua",
       "\t\telseif not own and speaking and SHARE_SPEECH[field.name] then\n",
       "\t\telseif false then\n",
       "an import that rewrites a speaker's words",
       expect="changed what a player who speaks says",
       script="runscenarios.py")

mutate("Commands.lua",
       "\t[\"prompt.locked\"] = true,\n",
       "",
       "an import that unlocks the prompt",
       expect="unlocked this one",
       script="runscenarios.py")

mutate("Commands.lua",
       "\t[\"prompt.x\"] = true,\n",
       "",
       "an import that moves the prompt",
       expect="the import moved the prompt",
       script="runscenarios.py")

# The undo run as an import, the way it first was: it keeps the settings it
# replaced as a new undo, so a second undo puts the import back.
mutate("Commands.lua",
       "\t\tlocal undo = lastImportUndo\n"
       "\t\tlastImportUndo = nil\n"
       "\t\tApplySettings(profile, undo, true)\n",
       "\t\tlocal undo, now = lastImportUndo, { values = {} }\n"
       "\t\tfor _, field in ipairs(ShareFields()) do\n"
       "\t\t\tlocal holder = Holder(profile, field.path)\n"
       "\t\t\tif holder then now.values[field.name] = CopyValue(holder[field.key]) end\n"
       "\t\tend\n"
       "\t\tApplySettings(profile, undo, true)\n"
       "\t\tlastImportUndo, undoProfile = now, profile\n",
       "an undo that can be run twice",
       expect="a second /manners import undo",
       script="runscenarios.py")

# The undo landing on the wrong profile. It outlives a switch on purpose, so
# the player who comes back can still use it; what stops it is UndoImport
# asking whether this is the profile it was made on.
mutate("Commands.lua",
       "\tif profile ~= undoProfile then\n",
       "\tif false then\n",
       "an undo that follows a profile switch",
       expect="an undo made on one profile rewrote another",
       script="runscenarios.py")

mutate("Core.lua",
       "\tif not offset(p.x) or not offset(p.y) then\n",
       "\tif false then\n",
       "an offset no screen has, kept",
       expect="an offset of 1e300 survived the repair",
       script="runscenarios.py")

mutate("Commands.lua",
       "\tif Checksum(\"MNR\" .. version .. \":\" .. body) ~= sum:lower() then\n",
       "\tif false then\n",
       "an import that ignores the checksum",
       expect="ease: malformed and hostile import strings are rejected",
       script="runscenarios.py")

mutate("Commands.lua",
       "\t\t\t\tif value == nil then return nil, ns.SHARE_ERRORS.badValue:format(name) end\n",
       "",
       "an import that takes a value of the wrong type",
       expect="ease: malformed and hostile import strings are rejected",
       script="runscenarios.py")

# Any name at all taken for a setting. The apply loop walks the known list and
# so still writes none of them -- that is the second guard, and the scenario
# checks the profile too -- but the player is no longer told that a newer
# version's settings were left out.
mutate("Commands.lua",
       "\t\t\tlocal field = byName[name]\n",
       "\t\t\tlocal field = byName[name] or { name = name, kind = \"string\", path = {}, key = name }\n",
       "an import that takes unknown names for settings",
       expect="unknown settings were skipped without a word",
       script="runscenarios.py")

# The repair skipped, so a value no slider can reach is kept.
mutate("Commands.lua",
       "\t\t-- undo, which each caller then sets as it needs.\n"
       "\t\taddon:RefreshConfig()\n",
       "\t\t-- undo, which each caller then sets as it needs.\n",
       "an import that is never repaired",
       expect="outside what the page allows survived",
       script="runscenarios.py")

mutate("Options/Register.lua",
       "\tif which == \"export\" then Page.shareOpen = true end\n",
       "",
       "/manners export with the box shut",
       expect="left the box with the settings in it shut",
       script="runscenarios.py")

# The game cannot copy, so a button that says it does is a promise broken.
mutate("Options/Profiles.lua",
       "or L[\"Show my settings as text\"]\n",
       "or L[\"Copy my settings\"]\n",
       "a button that says it copies",
       expect="copies nothing",
       script="runscenarios.py")

# /manners dev advertised by the help with no branch behind it.
mutate("Commands.lua",
       "\telseif input == \"dev\" then\n",
       "\telseif input == \"developer\" then\n",
       "the dev command falling through to the help",
       expect="/manners dev fell through to the help",
       script="runscenarios.py")

# /manners dev answering with nothing listed under its heading.
mutate("Commands.lua",
       "\t\tfor _, command in ipairs(ns.DEV_COMMANDS) do\n\t\t\tself:Print(",
       "\t\tfor _, command in ipairs({}) do\n\t\t\tself:Print(",
       "the dev command listing no tools",
       expect="is a developer tool /manners dev never mentions",
       script="runscenarios.py")

# A developer tool's word left out of the guesses, so a slip gets the whole
# help, which does not list it.
mutate("Commands.lua",
       "\tfor _, command in ipairs(ns.DEV_COMMANDS) do words[#words + 1] = command.word end\n",
       "",
       "no did-you-mean for a developer tool",
       expect="did not suggest /manners clicks",
       script="runscenarios.py")

mutate("Commands.lua",
       "[\"speech.lineEvery\"] = true,",
       "",
       "audit December: a pasted string resets the speaking interval",
       expect="ease: imports cannot make", script="runscenarios.py")

mutate("Commands.lua",
       "not own and thanks and field.name == \"battle.thank\"",
       "false",
       "audit December: a pasted string enables battleground thanks",
       expect="ease: imports cannot make", script="runscenarios.py")

mutate("Commands.lua",
       "not own and emotes and SHARE_EMOTES[field.name]",
       "false",
       "audit December: a pasted string changes active emotes",
       expect="ease: imports cannot make", script="runscenarios.py")
