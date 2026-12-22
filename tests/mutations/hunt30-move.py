# Moving the prompt (tests/scenarios/hunt30-move.lua): each fault put back has
# to be caught by the scenario that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"

HEADER = "hunt30-move: Home's Move the prompt button unlocks, and is replaced by Lock it while unlocked"
SCREEN = "hunt30-move: unlocking leaves the prompt on screen to drag, a preview out of its way"
FIGHT = "hunt30-move: Move the prompt is refused in a fight, and says why"
WORDS = "hunt30-move: Move the prompt says what /manners unlock says"
LOOK = "hunt30-move: Move stands over Look's tabs, once, and the places lead Size and place"
MODEL = "hunt30-move: the model has the control as an ordinary button, for a class with a prompt"
NOPROMPT = "hunt30-move: a class with no prompt has no Move the prompt button"
SLASH = "hunt30-move: /manners move unlocks the prompt as /manners unlock does"
LINES = "hunt30-move: the unlocked prompt says what happens next"
TIP = "hunt30-move: the unlocked prompt's tooltip keeps the warning while there is something to drag"
ROW = "hunt30-move: Home's buttons sit in a row at the right, Show the prompt left of Move"

# ------------------------------------------------ the control
# The label stuck on its first word, so Lock it never shows.
mutate("Options/Shared.lua",
       "\t\tname = L[\"Move\"],\n\t\tdesc = function()\n",
       "\t\tname = L[\"Lock it\"],\n\t\tdesc = function()\n",
       "hunt30-move: Home's button does not read Move",
       expect=HEADER, script=S)

# Unlocking by writing the setting, which says nothing in chat: not what
# /manners unlock says, and nothing to tell a switched-off addon's owner why
# there is no prompt.
mutate("Prompt/Move.lua",
       "\tif ns.addon and ns.addon.HandleSlash then ns.addon:HandleSlash(\"unlock\") end\n",
       "\tdb.prompt.locked = false\n\tPrompt:ApplyStyle()\n",
       "hunt30-move: the button unlocks without saying what /manners unlock says",
       expect=WORDS + " (on)", script=S)

# And locking the same way.
mutate("Prompt/Move.lua",
       "\tlocal page = returnPage\n\treturnPage = nil\n",
       "\tlocal page = nil\n\treturnPage = nil\n",
       "hunt30-move: Done does not bring the window back",
       expect=HEADER, script=S)

# The window left over a prompt that is behind it.
mutate("Prompt/Move.lua",
       "\tif open and ns.CloseOptions and db.enabled then ns.Guard(\"options close\", ns.CloseOptions) end\n",
       "",
       "hunt30-move: the window stays over the prompt it was asked to move",
       expect=HEADER, script=S)

# The window shut with the addon off, taking the switch with it.
mutate("Options/Shared.lua",
       "\t\tdisabled = function() return InCombatLockdown() end,\n",
       "\t\tdisabled = function() return false end,\n",
       "hunt30-move: Move live in a fight",
       expect=FIGHT, script=S)

# Greyed out in a fight while unlocked too, where locking is the way to get a
# prompt that casts.
mutate("Options/Shared.lua",
       "\t\t\tif InCombatLockdown() then\n\t\t\t\ttext = text .. \"\\n\\n\"",
       "\t\t\tif false then\n\t\t\t\ttext = text .. \"\\n\\n\"",
       "hunt30-move: the tooltip does not say why in a fight",
       expect=FIGHT,
       script=S)

# Offered to a class with nothing for the prompt to show.
mutate("Options/Shared.lua",
       "\t\thidden = function() return not HasPrompt() or (also ~= nil and not also()) end,\n\t\tdisabled = function() return InCombatLockdown() end,\n",
       "\t\thidden = function() return false end,\n\t\tdisabled = function() return InCombatLockdown() end,\n",
       "hunt30-move: Move offered to a class with no prompt",
       expect=NOPROMPT, script=S)

# ------------------------------------------------ the model
mutate("Options/Start.lua",
       "\t\t\tmoveToggle = Page.MoveControl(32, function() return P().locked == true end),\n",
       "",
       "hunt30-move: no general.moveToggle in the model",
       expect=HEADER,
       script=S)

mutate("Options/Look.lua",
       "\t\t\tmove = Page.MoveControl(1),\n",
       "",
       "hunt30-move: no appearance.move in the model",
       expect=LOOK,
       script=S)

# ------------------------------------------------ Home
mutate("Options/Window/Layout.lua",
       "\t\t\t\t\t{ \"general.moveToggle\", buttons = true, right = true },\n",
       "",
       "hunt30-move: Home does not place the button",
       expect=HEADER,
       script=S)

# Pressable in a fight as far as the window knows.
mutate("Options/Window/Widgets.lua",
       "\t\trow.button:SetEnabled(not row.off)\n",
       "\t\trow.button:SetEnabled(true)\n",
       "hunt30-move: Home's button never greys out",
       expect=FIGHT,
       script=S)

# Shown for a class with no prompt.
mutate("Options/Shared.lua",
       "\t\thidden = function() return not HasPrompt() or (also ~= nil and not also()) end,\n",
       "\t\thidden = function() return also ~= nil and not also() end,\n",
       "hunt30-move: Home's button shown to a class with no prompt",
       expect=NOPROMPT,
       script=S)

# Placed over the preview button.
mutate("Options/Window/WindowPage.lua",
       "\t\t\tedge = edge - w\n\t\t\tfar[e] = edge\n",
       "\t\t\tfar[e] = edge\n",
       "hunt30-move: Home's buttons overlap",
       expect=ROW,
       script=S)

# The tooltip left out of the button.
mutate("Options/Window/Widgets.lua",
       "\t\tW.Tip(b, row)\n\t\trow.button = b\n",
       "\t\trow.button = b\n",
       "hunt30-move: Home's button has no tooltip",
       expect=FIGHT,
       script=S)

# ------------------------------------------------ Look
# The button drawn a second time, under the one always in view.
mutate("Options/Window/Layout.lua",
       "\t\t\t\t\t\"appearance.posPreset\",\n\t\t\t\t\t{ \"appearance.screenMap\", widget = \"placemap\" },\n",
       "\t\t\t\t\t\"appearance.posPreset\",\n\t\t\t\t\t\"appearance.move\",\n\t\t\t\t\t{ \"appearance.screenMap\", widget = \"placemap\" },\n",
       "hunt30-move: Size and place draws the button again",
       expect=LOOK,
       script=S)

# The one over the tabs opens nothing.
mutate("Options/Window/WidgetsStage.lua",
       "\ts.move = Chip(s, function() Press(\"appearance.move\") end)\n",
       "\ts.move = Chip(s, function() end)\n",
       "hunt30-move: the button over Look's tabs does nothing",
       expect=LOOK,
       script=S)

# Lock position drawn nowhere and not said to be.
mutate("Options/Window/Layout.lua",
       "\t\t[\"appearance.locked\"] = true,\n",
       "",
       "hunt30-move: Lock position placed nowhere",
       expect=LOOK,
       script=S)

# A button of the page higher than the others.
mutate("Options/Window/Widgets.lua",
       "\t\tlocal b = W.Button(row.frame, \"\", ExecuteClicked)\n",
       "\t\tlocal b = W.Button(row.frame, \"\", ExecuteClicked)\n\t\tb.height = 40\n",
       "hunt30-move: the page's button is higher than the others",
       expect=LOOK,
       script=S)

# The control beside a dropdown, no longer levelled with its field.
mutate("Options/Window/WindowPage.lua",
       "\t\tif ma > mb then db = math.floor(ma - mb + 0.5) else da = math.floor(mb - ma + 0.5) end\n",
       "",
       "hunt30-move: a button beside a dropdown not levelled",
       expect="window: a switch or a swatch beside a dropdown sits level with the dropdown",
       script=S)

# ------------------------------------------------ /manners move
mutate("Commands.lua",
       "\telseif input == \"unlock\" or input == \"move\" then\n",
       "\telseif input == \"unlock\" then\n",
       "hunt30-move: /manners move is not a word",
       expect=SLASH,
       script=S)

mutate("Commands.lua",
       "\t{ word = \"move\", group = \"setup\",\n\t\thelp = L[\"move things on screen: drag the prompt, the combat cards and the buttons, then Save and close\"] },\n",
       "",
       "hunt30-move: /manners move not in the help",
       expect=SLASH, script=S)

# An open window's button left saying Move the prompt.
mutate("Commands.lua",
       "\t\tif ns.Prompt:InTest() then ns.Prompt:ExitTest(nil, true) end\n",
       "",
       "hunt30-move: a preview left over an unlocked prompt",
       expect=SCREEN,
       script=S)

# ...and ended with a line that says so as well.
mutate("Commands.lua",
       "\t\tif ns.Prompt:InTest() then ns.Prompt:ExitTest(nil, true) end\n",
       "\t\tif ns.Prompt:InTest() then ns.Prompt:ExitTest() end\n",
       "hunt30-move: ending the preview for a move announces it",
       expect=SCREEN,
       script=S)

mutate("Prompt/Refresh.lua",
       "\tif not quiet then ns.addon:Print(line or L[\"preview off.\"]) end\n",
       "\tns.addon:Print(line or L[\"preview off.\"])\n",
       "hunt30-move: a quiet ending of the preview is not quiet",
       expect=SCREEN,
       script=S)

# Opening Look starts a preview over the unlocked prompt.
mutate("Options/Window/Window.lua",
       "\tif not ns.db.profile.prompt.locked then return end\n",
       "",
       "hunt30-move: Look starts a preview over an unlocked prompt",
       expect=SCREEN,
       script=S)

# ------------------------------------------------ the prompt
# The second line the red warning it was.
mutate("Prompt/Refresh.lua",
       "\t\t\tif R.subText:IsShown() then SetLine(R.subText, self:LocksLine()) end\n",
       "\t\t\tif R.subText:IsShown() then SetLine(R.subText, \"|cffff8080\" .. L[\"not buffing while unlocked\"] .. \"|r\") end\n",
       "hunt30-move: the unlocked prompt's second line is the red warning",
       expect=LINES + " (luxe)", script=S)

# No tooltip over the unlocked prompt.
mutate("Prompt/Button.lua",
       "\t\tif DragPanelUp() then\n\t\t\tDragTooltip(self)\n\t\t\treturn\n\t\tend\n",
       "",
       "hunt30-move: no tooltip over the unlocked prompt",
       expect=TIP,
       script=S)

# ...taken down again at the next check, which finds nobody on the button.
mutate("Prompt/Button.lua",
       "\t\tif DragPanelUp() then return end\n",
       "",
       "hunt30-move: the drag tooltip goes at the next check",
       expect=TIP,
       script=S)

# ...up while the addon is off, with no prompt on screen to drag.
mutate("Prompt/Button.lua",
       "\t\treturn db.enabled and not db.prompt.locked and not S.testMode",
       "\t\treturn not db.prompt.locked and not S.testMode",
       "hunt30-move: the drag tooltip up while the addon is off",
       expect=TIP,
       script=S)
