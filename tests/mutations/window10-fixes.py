# Mutations for bug hunt round 10, the options window: a panel's last switch
# and its hairline, the On or Off word's room. Caught by
# tests/scenarios/window10-fixes.lua.

S = "runscenarios.py"

mutate("Options/Window/Widgets.lua",
       "\t\trow.rule:SetShown(not row.compact and not row.lastInPanel)\n",
       "\t\trow.rule:SetShown(not row.compact)\n",
       "window10: a click brings the last switch's hairline back",
       expect="after a click the last switch of the dungeons card draws its hairline", script=S)

mutate("Options/Window/WindowPage.lua",
       "\t\tlocal note = last.row.offNote\n\t\tlast.row.lastInPanel = not (note and note:IsShown())\n",
       "\t\tlocal note = last.row.offNote\n\t\tlast.row.lastInPanel = not note\n",
       "window10: a note once made keeps the hairline",
       expect="with no note under it the panel's last switch now draws its hairline", script=S)

mutate("Options/Window/Widgets.lua",
       "\treturn math.max(SW_WORD, math.ceil(row.wordW) + 8)\n",
       "\treturn SW_WORD\n",
       "window10: a long word given no room",
       expect="the word Desactivado starts at", script=S)

mutate("Options/Window/Widgets.lua",
       "\t\tW.Tip(hit, row)\n\t\thit:HookScript(\"OnEnter\", function()\n\t\t\trow.hot = true\n\t\t\trow.wash:SetShown(not row.off and not row.compact)\n\t\tend)\n\t\thit:HookScript(\"OnLeave\", function()\n\t\t\trow.hot = false\n\t\t\trow.wash:Hide()\n\t\tend)\n",
       "\t\thit:HookScript(\"OnEnter\", function()\n\t\t\trow.hot = true\n\t\t\trow.wash:SetShown(not row.off and not row.compact)\n\t\tend)\n\t\thit:HookScript(\"OnLeave\", function()\n\t\t\trow.hot = false\n\t\t\trow.wash:Hide()\n\t\tend)\n\t\tW.Tip(hit, row)\n",
       "window10: the tooltip's scripts put the row's hover away",
       expect="the pointer on a switch's row lights no wash", script=S)

mutate("Options/Window/Widgets.lua",
       "\t\trow.wash:SetShown(row.hot == true and not row.off and not row.compact)\n",
       "",
       "window10: a row greyed under the pointer keeps its wash",
       expect="greyed under the pointer, the row keeps its wash", script=S)
