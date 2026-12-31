# Mutations for the In a fight page: tests/scenarios/menupass-fight.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one rule back and
# names the scenario that objects.

S = "runscenarios.py"

mutate("Options/Window/Layout.lua",
       "combat = \"appearance.fightCombatNotice\", ",
       "",
       "menupass-fight: strip.combat has no line for In a fight",
       expect="menupass-fight: in combat the page says", script=S)

mutate("Modules/Combat/Options.lua",
       "\"prompt.hideInFight\", \"prompt.fightRota\", \"prompt.breakFree\", \"beast.fightMend\", \"prompt.cureFight\",",
       "\"prompt.hideInFight\", \"prompt.fightRota\", \"beast.fightMend\", \"prompt.cureFight\",",
       "menupass-fight: RESET.fight loses prompt.breakFree",
       expect="menupass-fight: In a fight's reset", script=S)

mutate("Options/Window/Layout.lua",
       "\t\t\t\t\t\"appearance.noSound\",\n",
       "\t\t\t\t\t\"appearance.noSound\",\n\t\t\t\t\t\"appearance.breakFree\",\n",
       "menupass-fight: the Will of the Forsaken switch is on Look's attention section too",
       expect="menupass-fight: everything about a fight", script=S)

mutate('Options/Window/WindowRail.lua',
       'local worded = pitch >= PITCH_LEAST',
       'local worded = true',
       'menupass-fight: the live words stay in a rail too low for them',
       expect='menupass-fight: a rail with too little room gives up its live words, then scrolls', script=S)

mutate("Options/Look.lua",
       "\t\t\t\thidden = function() return not InCombatLockdown() or not (ns.WindowUI and ns.WindowUI.Shown and ns.WindowUI.Shown()) end,\n",
       "\t\t\t\thidden = function() return not InCombatLockdown() end,\n",
       "menupass-fight: the dialog shows the fight's combat line twice",
       expect="menupass-fight: the dialog shows the combat line once", script=S)

mutate("Options/Say.lua",
       "\t\t\t\thidden = function() return not InCombatLockdown() or not (ns.WindowUI and ns.WindowUI.Shown and ns.WindowUI.Shown()) end,\n",
       "\t\t\t\thidden = function() return not InCombatLockdown() end,\n",
       "menupass-fight: the dialog shows Quiet times' combat line twice",
       expect="menupass-fight: the dialog shows the combat line once", script=S)

mutate("Core.lua",
       "\tif item and UI.Hidden(item) then return end\n",
       "",
       "menupass-fight: a tooltip points at a control that is not shown",
       expect="menupass-fight: a tooltip points only at a control that is shown", script=S)

# Retired: "menupass-fight: Look is shut to a Forsaken character with no prompt": every page is there for every character now (every-page.py).
