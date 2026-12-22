# Mutations for bug hunt round 10, the options window: a panel's last switch
# and its hairline, the On or Off word's room. Caught by
# tests/scenarios/window10-fixes.lua.

S = "runscenarios.py"

mutate("Options/Window/Widgets.lua",
       "\t\trow.rule:SetShown(not row.compact and row.divides ~= false)\n",
       "\t\trow.rule:SetShown(not row.compact)\n",
       "window10: a click brings the last switch's hairline back",
       expect="after a click the last switch of the dungeons card draws its hairline", script=S)

mutate("Options/Window/WindowPage.lua",
       "\t\t\te.row.divides = lines[e.y + e.h] == true\n",
       "\t\t\te.row.divides = lines[e.y + e.h] == true or e.row.offNote ~= nil\n",
       "window10: a note once made keeps the hairline",
       expect="with no note under it the panel's last switch now draws its hairline", script=S)

mutate("Options/Window/Widgets.lua",
       "\treturn math.max(SW_WORD, math.ceil(row.wordW) + 8)\n",
       "\treturn SW_WORD\n",
       "window10: a long word given no room",
       expect="the word Desactivado starts at", script=S)

mutate("Options/Window/Widgets.lua",
       "\t\tW.Tip(hit, row)\n\t\tW.RowWash(row, hit)\n",
       "\t\tW.RowWash(row, hit)\n\t\tW.Tip(hit, row)\n",
       "window10: the tooltip's scripts put the row's hover away",
       expect="the pointer on a switch's row lights no wash", script=S)

mutate("Options/Window/Widgets.lua",
       "\t\tW.WashLook(row)\n\t\tW.SwitchLook(",
       "\t\tW.SwitchLook(",
       "window10: a row greyed under the pointer keeps its wash",
       expect="greyed under the pointer, the row keeps its wash", script=S)
