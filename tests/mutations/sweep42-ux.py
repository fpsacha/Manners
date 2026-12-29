# Mutations for the options window's part of the sweep of 26 December 2026:
# tests/scenarios/sweep42-ux.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its faults back.

S = "runscenarios.py"
N = "sweep42-ux: "
LAYOUT = "Options/Window/Layout.lua"

# 1. Go back to In character replaces hand-written lines unasked.
mutate("Options/Say.lua",
       "\t\t\t\tconfirm = function()\n"
       "\t\t\t\t\treturn L[\"Replace everything in the box below with this line set: %s?\"]:format(\n"
       "\t\t\t\t\t\tns.PHRASE_SETS.incharacter",
       "\t\t\t\tconfirm = function()\n"
       "\t\t\t\t\tdo return false end\n"
       "\t\t\t\t\treturn L[\"Replace everything in the box below with this line set: %s?\"]:format(\n"
       "\t\t\t\t\t\tns.PHRASE_SETS.incharacter",
       "sweep42-ux: Go back to In character replaces the lines with no question",
       expect=N + "Go back to In character asks before it replaces the lines", script=S)

mutate(LAYOUT,
       "\t\t[\"click.backToInCharacter\"] = L[\"Replace\"],\n",
       "",
       "sweep42-ux: Go back to In character's question is answered Yes",
       expect=N + "Go back to In character asks before it replaces the lines", script=S)

# 3. Home's Report a bug opens the Diagnostics page.
mutate("Options/Start.lua",
       "\t\t\t\torder = 32.6,\n\t\t\t\tfunc = function() ns.BugReport.Show() end,\n",
       "\t\t\t\torder = 32.6,\n\t\t\t\tfunc = function() ns.OpenOptions(\"diagnostics\") end,\n",
       "sweep42-ux: Home's Report a bug opens a page",
       expect=N + "Home's Report a bug opens the window, as the label does everywhere", script=S)

# 4. Settings that only print stay live while every line is hidden.
REAGENT = N + "the reagent lines grey while every Manners message is hidden, and say why"
mutate("Options/Who.lua",
       "\t\t\t\t-- Its lines are chat lines: nothing to set while every one is hidden.\n"
       "\t\t\t\tdisabled = function()\n"
       "\t\t\t\t\treturn not (S().group and ns.db.profile.groupBuffs.use) or ns.db.profile.silentChat == true\n",
       "\t\t\t\t-- Its lines are chat lines: nothing to set while every one is hidden.\n"
       "\t\t\t\tdisabled = function()\n"
       "\t\t\t\t\treturn not (S().group and ns.db.profile.groupBuffs.use)\n",
       "sweep42-ux: the reagent warning's number stays live with chat hidden",
       expect=REAGENT, script=S)

mutate("Options/Who.lua",
       "\t\t\t\torder = 22.3,\n"
       "\t\t\t\twidth = \"full\",\n"
       "\t\t\t\thidden = function() return NoGroupBuffs() or GroupUnlearned() end,\n"
       "\t\t\t\tdisabled = function()\n"
       "\t\t\t\t\treturn not (S().group and ns.db.profile.groupBuffs.use) or ns.db.profile.silentChat == true\n",
       "\t\t\t\torder = 22.3,\n"
       "\t\t\t\twidth = \"full\",\n"
       "\t\t\t\thidden = function() return NoGroupBuffs() or GroupUnlearned() end,\n"
       "\t\t\t\tdisabled = function()\n"
       "\t\t\t\t\treturn not (S().group and ns.db.profile.groupBuffs.use)\n",
       "sweep42-ux: the reminder in a city stays live with chat hidden",
       expect=REAGENT, script=S)

mutate(LAYOUT,
       "\t\t[\"who.groupBuffsRestNote\"] = function()\n"
       "\t\t\tlocal p = ns.db.profile\n",
       "\t\t[\"who.groupBuffsRestNote\"] = function()\n"
       "\t\t\tlocal p = ns.db.profile\n"
       "\t\t\tdo return nil end\n",
       "sweep42-ux: the reminder in a city greyed with no word of why",
       expect=REAGENT, script=S)

HINTS = N + "a hunter's chat hints grey while every Manners message is hidden, and say why"
mutate("Modules/Pets/Options.lua",
       "\tlocal function ChatHidden() return ns.db.profile.silentChat == true end\n",
       "\tlocal function ChatHidden() return false end\n",
       "sweep42-ux: a hunter's chat hints stay live with chat hidden",
       expect=HINTS, script=S)

mutate("Modules/Pets/Options.lua",
       "\t\t\t\tif db.silentChat ~= true or db.beast.all == false then return nil end\n",
       "\t\t\t\tdo return nil end\n",
       "sweep42-ux: a hunter's chat hints greyed with no word of why",
       expect=HINTS, script=S)

# 9. Clear every class's blessing wipes them unasked.
mutate("Options/Who.lua",
       "\t\t\t\tconfirm = true,\n\t\t\t\tconfirmText = L[\"Clear the blessing picked for every class?\"],\n",
       "\t\t\t\tconfirm = false,\n\t\t\t\tconfirmText = L[\"Clear the blessing picked for every class?\"],\n",
       "sweep42-ux: Clear every class's blessing asks nothing",
       expect=N + "Clear every class's blessing asks first", script=S)

# 12. The chat lines indented under the switch that hides them.
mutate(LAYOUT,
       "\t\t\t\t\t\"general.silentChat\",\n"
       "\t\t\t\t\t\"general.verbose\",\n"
       "\t\t\t\t\t\"general.loginLine\",\n"
       "\t\t\t\t\t-- The line that says how to set a key, while there is none.\n"
       "\t\t\t\t\t\"general.keyReminder\",\n"
       "\t\t\t\t\t-- And which chat window they go to (chat.frame).\n"
       "\t\t\t\t\t\"general.chatFrame\",\n",
       "\t\t\t\t\t\"general.silentChat\",\n"
       "\t\t\t\t\t{ \"general.verbose\", indent = true },\n"
       "\t\t\t\t\t{ \"general.loginLine\", indent = true },\n"
       "\t\t\t\t\t{ \"general.keyReminder\", indent = true },\n"
       "\t\t\t\t\t{ \"general.chatFrame\", indent = true },\n",
       "sweep42-ux: the chat lines drawn as parts of the switch that hides them",
       expect=N + "the chat lines stand on their own, under the switch that hides them all", script=S)

# 13. A module's switch found by no word for what it does.
mutate(LAYOUT,
       "\t\t\twords[key] = (words[key] and (words[key] .. \" \") or \"\") .. MODULE_WORDS[name]\n",
       "",
       "sweep42-ux: what a module does finds no switch",
       expect=N + "what a module does finds its switch", script=S)

# 21. The cards' gallery speaks of the prompt.
mutate("Options/Window/WidgetsTheme.lua",
       "\tif row.item and type(trials) == \"table\" and trials[row.item.path] ~= nil then\n"
       "\t\treturn L[\"Point at a look to try it on the cards; click to keep it.\"]\n",
       "\tif false then\n"
       "\t\treturn L[\"Point at a look to try it on the cards; click to keep it.\"]\n",
       "sweep42-ux: the cards' gallery says its looks go on the prompt",
       expect=N + "the cards' gallery says its looks go on the cards", script=S)

mutate('Options/Window/Layout.lua',
       ('\t\t\tif p.silentChat ~= true or not (p.sources.group and p.groupBuffs.use) then return nil end\n'),
       ('\t\t\tif p.silentChat ~= true then return nil end\n'),
       'sweep42-ux: the reagent lines blame the hidden chat with the group buffs off',
       expect='sweep42-ux: the reagent lines grey while every Manners message is hidden, and say why', script=S)
