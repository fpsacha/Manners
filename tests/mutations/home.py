# Mutations for Home, "On your prompt": tests/scenarios/home.lua.
#
# Run by tests/selftest.py with mutate() in scenario scope. Each puts one rule
# back and names the scenario that objects.

S = "runscenarios.py"
P = "home: "

PAGE = P + "the page is titled On your prompt, with the folds under the card and nothing in the header but the switch and Snooze"
CARD = P + "the card names who the prompt is on, their spell and why, and what waits behind"
EMPTY = P + "with nobody on the prompt the card says why and has the one button that helps"
STRIP = P + "the strip leaves the reason to the card on Home and says it on other pages"
FIGHT = P + "in a fight the strip says why Move is greyed, and the combat pages say why theirs is"

mutate("Options/Window/Layout.lua",
       "return ns.OptionsPage.HasPrompt() and L[\"On your prompt\"] or L[\"Home\"]\n",
       "return L[\"Home\"]\n",
       "home: Home is titled Home over Home",
       expect=PAGE, script=S)

mutate("Options/Window/WindowPage.lua",
       "\t\tif sec.visible and sec.def.openOnce then\n",
       "\t\tif false then\n",
       "home: Quick setup never opens by itself",
       expect=PAGE, script=S)

mutate("Options/Window/WidgetsHome.lua",
       "\t\t\trow.why:SetText(s.why or \"\")\n",
       "\t\t\trow.why:SetText(\"\")\n",
       "home: the card does not say why",
       expect=CARD, script=S)

mutate("Options/Shared.lua",
       "kind = \"entry\", entry = showing, who = who, spell = spell, icon = IconOf(showing),",
       "kind = \"entry\", entry = showing, who = who, spell = spell, icon = nil,",
       "home: the card has no icon",
       expect=CARD, script=S)

mutate("Options/Shared.lua",
       "\t\tif entry.name ~= state.entry.name then\n\t\t\tlocal label = WAITING",
       "\t\tif true then\n\t\t\tlocal label = WAITING",
       "home: the line under the card counts the person on the prompt too",
       expect=CARD, script=S)

mutate("Options/Start.lua",
       "return ns.Prompt:InTest() and L[\"Hide preview\"] or L[\"Show the prompt\"]",
       "return L[\"Show the prompt\"]",
       "home: the preview button never says hide",
       expect=CARD, script=S)

mutate("Options/Shared.lua",
       "\t\taction, hint = \"resume\", L[\"Your settings are kept.\"]\n",
       "\t\taction, hint = \"why\", L[\"Your settings are kept.\"]\n",
       "home: a snoozed card offers no way to stop the snooze",
       expect=EMPTY, script=S)

mutate("Options/Shared.lua",
       "\t\taction, hint = \"lock\", nil\n",
       "\t\taction, hint = \"why\", nil\n",
       "home: an unlocked card offers no Lock it",
       expect=EMPTY, script=S)

mutate("Options/Start.lua",
       "Page.MoveControl(32, function() return P().locked == true end)",
       "Page.MoveControl(32)",
       "home: Move stays beside the card's Lock it",
       expect=EMPTY, script=S)

mutate("Options/Window/WindowChrome.lua",
       "\tif HomeSaysIt() then return nil end\n",
       "",
       "home: the strip repeats the card's reason",
       expect=STRIP, script=S)

mutate("Options/Window/Layout.lua",
       "\t\tcombat = { general = \"advanced.advCombatNotice\", ",
       "\t\tcombat = { ",
       "home: nothing says why Move is greyed in a fight",
       expect=FIGHT, script=S)

mutate("Options/Window/Layout.lua",
       "\t\t\tif InCombatLockdown() then return L[\"Available after the fight.\"] end\n",
       "",
       "home: the combat cards' Move has no reason in a fight",
       expect=FIGHT, script=S)

mutate("Options/Window/WindowPage.lua",
       "\t\t\tfar[e] = edge\n",
       "",
       "home: Show the prompt and Move do not keep to the right",
       expect="hunt30-move: Home's buttons sit in a row at the right, Show the prompt left of Move", script=S)
