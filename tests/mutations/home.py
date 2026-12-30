# Mutations for Home, "Your prompt": tests/scenarios/home.lua.
#
# Run by tests/selftest.py with mutate() in scenario scope. Each puts one rule
# back and names the scenario that objects.

S = "runscenarios.py"
P = "home: "

ACTIONS = P + "pet care and thank you keep their names on the prompt and in the waiting line"
mutate("Options/Shared.lua", "local label = ACTION[showing.reason]", "local label = nil",
       "statuspass: Right now calls pet care and thanks a passer-by", expect=ACTIONS, script=S)
mutate("Options/Shared.lua", "ACTION[entry.reason] or WAITING[entry.reason]", "WAITING[entry.reason]",
       "statuspass: Next calls pet care and thanks passers-by", expect=ACTIONS, script=S)

PAGE = P + "the page is titled Your prompt, with the folds under the card and nothing in the header but the switch and Snooze"
CARD = P + "the card names who the prompt is on, their spell and why, and what waits behind"
EMPTY = P + "with nobody on the prompt the card says why and has the one button that helps"
STRIP = P + "the strip leaves the reason to the card on Home and says it on other pages"
FIGHT = P + "in a fight the strip says why Move is greyed, and the combat pages say why theirs is"

# Retired: "home: Home is titled Home over Home": every page is there for every character now (every-page.py).

mutate("Options/Window/WindowPage.lua",
       "\t\tif sec.visible and sec.def.openOnce then\n",
       "\t\tif false then\n",
       "home: Quick setup never opens by itself",
       expect=PAGE, script=S)

mutate("Options/Window/WidgetsHome.lua",
       "\t\t\tW.SetName(row.why, s.kind == \"entry\" and L[\"This is on your screen now.\"] or s.why or \"\")\n",
       "\t\t\trow.why:SetText(\"\")\n",
       "home: the card does not say why",
       expect=CARD, script=S)

mutate("Options/Shared.lua",
       "\t\tif entry.name ~= state.entry.name and not (state",
       "\t\tif not (state",
       "home: the line under the card counts the person on the prompt too",
       expect=CARD, script=S)

mutate("Options/Start.lua",
       "return ns.Prompt:InTest() and L[\"Hide the sample\"] or L[\"Show a sample\"]",
       "return L[\"Show a sample\"]",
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
       "home: Show a sample and Move do not keep to the right",
       expect="hunt30-move: Home's buttons sit in a row at the right, Show a sample left of Move", script=S)
