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

PAGE = P + "the greeting, the prompt on the cloth, and under it the ledger, what is on and the next goal"
CARD = P + "the card names who the prompt is on, their spell and why, and what waits behind"
EMPTY = P + "with nobody on the prompt the card says why and has the one button that helps"
STRIP = P + "the strip leaves the reason to the card on Home and says it on other pages"
FIGHT = P + "in a fight the strip says why Move is greyed, and the combat pages say why theirs is"

# Retired: "home: Home is titled Home over Home": every page is there for every character now (every-page.py).

mutate("Options/Shared.lua",
       "if hour and hour >= 5 and hour < 12 then",
       "if hour and hour > 5 and hour < 12 then",
       "home: five in the morning is evening still",
       expect=PAGE, script=S)

mutate("Options/Shared.lua",
       "\treturn name and L[\"Good evening, %s.\"]:format(name) or L[\"Good evening.\"]\n",
       "\treturn L[\"Good evening, %s.\"]:format(tostring(name))\n",
       "home: a client that keeps the name to itself is greeted as nil",
       expect=PAGE, script=S)

mutate("Options/Window/WindowPage.lua",
       "\tif sec.visible and sec.def.shows and not sec.def.shows() then sec.visible = false end\n",
       "",
       "home: the first questions share the page with everything else",
       expect=PAGE, script=S)

mutate("Options/Shared.lua",
       "\tif state.kind == \"preview\" then return state.why end\n",
       "\tif state.kind == \"preview\" then return \"\" end\n",
       "home: a sample does not say that it is one",
       expect=CARD, script=S)

mutate("Options/Shared.lua",
       "\t\tif key then return L[\"%s was kind to you. Press %s",
       "\t\tif false then return L[\"%s was kind to you. Press %s",
       "home: with a key set the line asks for one",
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
