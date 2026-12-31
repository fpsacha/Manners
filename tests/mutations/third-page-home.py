# Home's part of the December pass over everything (21 to 23 December 2026): every
# fault put back has to be caught by the scenario it names. Most sit in
# tests/scenarios/third-page-home.lua; the others with their subject.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "third-page-home: "

SHARED, START, LAUNCHER = "Options/Shared.lua", "Options/Start.lua", "Options/Launcher.lua"
LAYOUT, CARD, CHROME = "Options/Window/Layout.lua", "Options/Window/WidgetsHomeHead.lua", "Options/Window/WindowChrome.lua"
DIAG, PAGE = "Options/Diagnostics.lua", "Options/Window/WindowPage.lua"

# ------------------------------------------------ the first run
NOTES = P + "each answer of Quick setup says what it does before it is used"
mutate(START,
       "\treturn FIRST_NOTES[FirstSlot(list)][pick] or \"\"\n",
       "\treturn \"\"\n",
       "third-page-home: an answer says nothing of what it does",
       expect=NOTES, script=S)
mutate(START,
       ":format(ns.Swap(ns.PHRASE_SETS.polite.lines[1], \"{name}\", L[\"Somebody\"]))\n",
       ":format(ns.PHRASE_SETS.polite.lines[1])\n",
       "third-page-home: the polite line shown with its token",
       expect=NOTES, script=S)
# Retired: "third-page-home: the simple view a new profile starts on leaves the notes out": the questions are cards, which the simple view keeps whole.
mutate(START,
       "\t\tns.addon:Print(L[\"Nothing changed. The same choices are on %s and %s.\"]:format(TAB.people, TAB.click))\n",
       "",
       "third-page-home: Not now says nothing at all",
       expect=P + "Skip says that nothing changed and where the choices are", script=S)
GOLD = P + "one gold thing at a time: Start using Manners while a new profile is asked, then the key, or what mends the prompt"
mutate("Options/Window/WidgetsFirst.lua",
       "\t\trow.start.primary = true\n",
       "",
       "third-page-home: Start using Manners is plain",
       expect=GOLD, script=S)
mutate(CARD,
       "\t\t\trow.golden = not row.mends\n",
       "\t\t\trow.golden = true\n",
       "third-page-home: the key and what mends the prompt are gold at once",
       expect=GOLD, script=S)
mutate(CARD,
       "row.isLit = row.entry ~= nil and row.keyed and row.cap or false\n",
       "row.isLit = row.keyed and row.cap or false\n",
       "third-page-home: the prompt is lit with nobody on it",
       expect=GOLD, script=S)
mutate(CARD,
       "\t\t\trow.action.primary = row.mends\n",
       "\t\t\trow.action.primary = true\n",
       "third-page-home: Why is it empty? in gold with nothing wrong",
       expect=GOLD, script=S)

# ------------------------------------------------ the empty card
EMPTY = P + "an empty card looks for a fault only where there is one"
mutate(SHARED,
       "\t\thint = L[\"The prompt comes up by itself when there is something to do.\"]\n",
       "",
       "third-page-home: with nobody about the card sends everybody to look for a fault",
       expect=EMPTY, script=S)
mutate(SHARED,
       "local PEOPLE = { watching = true, plates = true, passersheld = true }\n",
       "local PEOPLE = { watching = true, plates = true, passersheld = true, ownwatch = true }\n",
       "third-page-home: a hunter is told that nobody needs a buff from him",
       expect=EMPTY, script=S)
mutate(SHARED,
       "held = false, stop = kind }\n\tend\n\tlocal held",
       "held = false, stop = kind, action = \"why\" }\n\tend\n\tlocal held",
       "third-page-home: in a fight the card has a button to look for a fault",
       expect=EMPTY, script=S)
mutate(SHARED,
       "\t\thint = L[\"The prompt starts by itself once you learn your first buff.\"]\n",
       "",
       "third-page-home: a paladin with nothing learned is sent to look for a fault",
       expect=EMPTY, script=S)

SAMPLE = P + "the sample is the character's own spell, never a mage's icon with no name"
mutate("Prompt/Refresh.lua",
       "\t\t\t\tif ns.OwnSpellKnown(spell) then return spell, \"self\" end\n",
       "",
       "third-page-home: a hunter's preview is Arcane Intellect's icon over nothing",
       expect=SAMPLE, script=S)
mutate("Prompt/Refresh.lua",
       "\tif first then return first, \"owed\" end\n",
       "",
       "third-page-home: before anything is learned the preview is not the class's own",
       expect=SAMPLE, script=S)
mutate("Prompt/Refresh.lua",
       "\tif bagged then return bagged, \"self\" end\n",
       "\tif bagged then return nil, \"owed\" end\n",
       "third-page-home: a rogue's preview is Arcane Intellect's icon over nothing",
       expect=SAMPLE, script=S)
mutate("Prompt/Refresh.lua",
       "ns.AskLive() then return ns.Ask.Sample(), \"ask\" end\n",
       "ns.AskLive() then return ns.FindBuff(\"PRIEST\", \"fortitude\"), \"ask\" end\n",
       "third-page-home: another class's buff shown by its key, with no icon of its own",
       expect=SAMPLE, script=S)
mutate("Prompt/Refresh.lua",
       "\t\task = reason == \"ask\" or nil,\n",
       "",
       "third-page-home: the preview has a rogue giving a priest's buff",
       expect=SAMPLE, script=S)
# Start here asks Who to buff's answer (Page.PlatesWanted).
mutate("Options/Who.lua",
       "\tif ns.caps.anyKnown ~= true and not (ns.AskLive and ns.AskLive()) then return true end\n",
       "",
       "third-page-home: a hunter is told in red to turn the nameplates on",
       expect=P + "a class with nothing for passers-by is not told to turn the nameplates on", script=S)
mutate("Options/Who.lua",
       "\tif ns.caps.anyKnown ~= true and not (ns.AskLive and ns.AskLive()) then return true end\n",
       "\tif ns.caps.anyKnown ~= true then return true end\n",
       "third-page-home: a hunter who asks passers-by is not told that he sees none",
       expect=P + "a class with nothing for passers-by is not told to turn the nameplates on", script=S)
KEYED = P + "the words of the prompt stop where the key begins, and the look's own key is not drawn under it"
mutate("Options/Window/WidgetsStage.lua",
       "\tif tail or choice == \"hide\" or",
       "\tif choice == \"hide\" or",
       "third-page-home: the look's key is drawn under Home's",
       expect=KEYED, script=S)
mutate("Options/Window/WidgetsStage.lua",
       "\t\t\tif tail then line.r = math.min(line.r, ((d and g.keyX + g.keyW / 2 or w) - tail) / w) end\n",
       "",
       "third-page-home: the name runs under the key",
       expect=KEYED, script=S)
mutate(SHARED,
       "\tif #runs == 0 then return nil end\n",
       "\tif #runs == 0 then return L[\"Next: %s\"]:format(\"\") end\n",
       "third-page-home: a line under the card with nobody to name",
       expect=P + "who comes after is there only while somebody waits behind the one on it", script=S)
ROGUE = P + "a class with no prompt yet is greeted as anybody, and told why there is none"
# Retired: "third-page-home: a rogue reads Your prompt over a page with no prompt": every page is there for every character now (every-page.py).
mutate(SHARED,
       "\tif state.kind == \"empty\" then return state.reason end\n",
       "\tif state.kind == \"empty\" then return \"\" end\n",
       "third-page-home: an empty prompt does not say why",
       expect=ROGUE, script=S)
mutate("Options/Window/WidgetsHomeHead.lua",
       "if #out < most and entry.name ~= now.name and not (now.covers and now.covers[entry.name]) then",
       "if #out < most and entry.name ~= now.name then",
       "third-page-home: whoever the same press lands on is said to come after it",
       expect=P + "who comes after is there only while somebody waits behind the one on it", script=S)

# ------------------------------------------------ what holds your own buffs, or the team's
OFF = P + "reminders switched off by somebody who has picks of his own are named where the prompt is empty"
mutate(LAUNCHER,
       "\telseif profile.sources.self ~= true and OwnPicked(profile) then\n",
       "\telseif false then\n",
       "third-page-home: your own reminders off, and nothing says so",
       expect=OFF, script=S)
mutate(LAUNCHER,
       " and pick ~= \"off\" and pick ~= shipped[family.key] then return true end\n",
       " and pick ~= \"off\" then return true end\n",
       "third-page-home: switched off on purpose, and Home nags about it",
       expect=OFF, script=S)
mutate(LAUNCHER,
       "\tif own then tooltip:AddLine(own, 1, 0.82, 0, true) end\n",
       "",
       "third-page-home: the tooltip keeps quiet about your own reminders",
       expect=OFF, script=S)
CITY = "resting-hint: an empty prompt in a city says that your own buffs wait, for as long as they do"
mutate(LAUNCHER,
       "\tif ns.OwnWaitsInTown(GetTime()) then\n",
       "\tif false then\n",
       "third-page-home: in a city nothing says that your own buffs wait",
       expect=CITY, script=S)
mutate(LAUNCHER,
       "\tif watching then out[#out + 1] = (Page.OwnWaitLine()) end\n",
       "",
       "third-page-home: Diagnostics lists nothing that holds your own buffs",
       expect=CITY, script=S)
mutate(DIAG,
       "\t\treturn Setting(\"who.ownCities\")\n",
       "\t\treturn Setting(\"who.self\")\n",
       "third-page-home: the card's button goes past the switch for cities",
       expect=CITY, script=S)
TEAM = "issue115: the launcher and Home's card name the switch that holds the team back"
mutate(LAUNCHER,
       "\tif team then return true, team, 1, 0.82, 0, true, nil, \"teamhidden\" end\n",
       "",
       "third-page-home: a match hides the team's buffs and the window says all is well",
       expect=TEAM, script=S)
mutate("Battle.lua",
       " and db.sources.group == true and f.verifiedOnly == true",
       " and f.verifiedOnly == true",
       "third-page-home: the switch for hidden buffs named where the group is off",
       expect=TEAM, script=S)
mutate(DIAG,
       "\t\treturn Setting(\"when.verifiedOnly\")\n",
       "\t\treturn nil\n",
       "third-page-home: no press goes to the switch for hidden buffs",
       expect=TEAM, script=S)
SPLIT = "raidsplit: an empty prompt says how many are left to whom"
mutate(LAUNCHER,
       "\tif shared then return true, shared, 0.4, 0.9, 0.4, true, nil, \"shared\" end\n",
       "",
       "third-page-home: eleven people unbuffed, left to another priest, and nobody needs a buff",
       expect=SPLIT, script=S)
mutate("Share.lua",
       "or not at or InCombatLockdown() or GetTime() - at > LAPSE then return 0 end\n",
       "or not at or InCombatLockdown() then return 0 end\n",
       "third-page-home: people are left to him half a minute after the last scan",
       expect=SPLIT, script=S)
NUMBER = "raidsplit: the one an empty prompt names is given his own number, not everybody's"
mutate("Share.lua",
       "\treturn most and by[most] or 0, most\nend",
       "\tlocal all = 0\n\tfor _, n in pairs(by) do all = all + n end\n\treturn all, most\nend",
       "third-page-home: one Manners user is credited with everybody's share",
       expect=NUMBER, script=S)
mutate("Share.lua",
       "(his == by[most] and whose.name < most)",
       "(his == by[most] and whose.name > most)",
       "third-page-home: of two with as many the last by name is said",
       expect=NUMBER, script=S)
mutate(LAUNCHER,
       "\tif kind == \"placeheld\" or kind == \"shortheld\" or kind == \"teamhidden\" then\n",
       "\tif kind == \"placeheld\" then\n",
       "third-page-home: in a match Diagnostics keeps quiet about the mana being saved",
       expect=TEAM, script=S)
mutate("Options/BugReport.lua",
       "kind == \"shared\" and \"shared: your group's buffs are left to another Manners user\"\n\t\t\tor tostring(kind)",
       "tostring(kind)",
       "third-page-home: a report names whom the group is shared with",
       expect=SPLIT, script=S)

# ------------------------------------------------ the modules, the strip
mutate(LAYOUT,
       "\t\t\t\t\t\"general.modulesPendingNote\",\n",
       "",
       "third-page-home: Reload now alone, with no word of what for",
       expect=P + "the reload Home asks for names the modules it is for", script=S)
STRIP = P + "the strip's words are the window's, and only a fault has a colour"
mutate(CHROME,
       "\t\t\ts.line1:SetText((line:gsub(\"|cffffd100\", \"|cfff4eadb\")))\n",
       "\t\t\ts.line1:SetText(line)\n",
       "third-page-home: the strip's named button in the tooltip's yellow",
       expect=STRIP, script=S)
mutate(CHROME,
       "\t\t\tlocal ink = g <= 0.5 and C.red or C.nav\n",
       "\t\t\tlocal ink = C.nav\n",
       "third-page-home: switched off looks like any other word",
       expect=STRIP, script=S)
mutate("Options/Advanced.lua",
       "\t\t\t\t\tif ns.OptionsFallback() then\n",
       "\t\t\t\t\tif true then\n",
       "third-page-home: the strip names a switch of another page",
       expect="window: Home's combat line says why it is greyed, and speaks of nothing on another page", script=S)

# ------------------------------------------------ the minimap button
FIGHT = P + "in a fight the tooltip goes by the prompt's round, not by the queue"
mutate(LAUNCHER,
       "\tif not (at and of > 1) then return list, showing,",
       "\tif true then return list, showing,",
       "third-page-home: with a round to go the tooltip says the prompt is held",
       expect=FIGHT, script=S)
mutate(LAUNCHER,
       "\tif watching and InCombatLockdown() and not ns.Prompt:Showing() then\n",
       "\tif false then\n",
       "third-page-home: with the round over the tooltip watches for people",
       expect=FIGHT, script=S)
mutate("Commands.lua",
       "\tif minutes > 60 and minutes % 60 == 0 then return L[\"%d hours\"]:format(minutes / 60) end\n",
       "",
       "third-page-home: a snooze for 240 minutes",
       expect=P + "a snooze of an hour or more is counted in hours when it comes out even", script=S)
mutate("Commands.lua",
       "\tif minutes > 60 and minutes % 60 == 0 then",
       "\tif minutes > 60 then",
       "third-page-home: ninety minutes read as an hour and a bit",
       expect=P + "a snooze of an hour or more is counted in hours when it comes out even", script=S)
mutate(LAUNCHER,
       "\t\tlocal ledger = root:CreateButton(L[\"Favour ledger\"])\n",
       "\t\tlocal ledger = root\n",
       "third-page-home: the ledger's two entries back on the menu's first level",
       expect="minimap: the menu has every entry and each one works", script=S)

# ------------------------------------------------ the key bindings, What's new, the folds
mutate(START,
       "Settings.KEYBINDINGS_CATEGORY_ID, \"Manners\") then\n",
       "Settings.KEYBINDINGS_CATEGORY_ID) then\n",
       "third-page-home: Open key bindings lands on the top of the whole list",
       expect="setup: the macro and the key bindings window", script=S)
ONCE = P + "the release notes are put together once, and again when they change"
mutate(START,
       "\tif built and builtFrom == ns.WhatsNew and builtAs == ns.BUILD then return built end\n",
       "",
       "third-page-home: every note put together thirty times a repaint",
       expect=ONCE, script=S)
mutate(START,
       "\tif built and builtFrom == ns.WhatsNew and builtAs == ns.BUILD then return built end\n",
       "\tif built then return built end\n",
       "third-page-home: the first notes kept whatever comes",
       expect=ONCE, script=S)
mutate('Options/Window/WindowFlow.lua',
       '\tif short and W.Measure(b.summary) > room then b.summary:SetText(short) end\n',
       '',
       "third-page-home: a fold's long words run over its title",
       expect=P + "a fold's own words give way to its short ones where they take over half of it", script=S)
mutate(PAGE,
       '\t\tm.leavesOut = LeavesOut(m)\n',
       '\t\tm.leavesOut = true\n',
       "third-page-home: a page with every setting drawn says it has more",
       expect="says it has more settings, and has none", script=S)
