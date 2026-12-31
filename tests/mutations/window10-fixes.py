# Mutations for bug hunt round 10, the options window: the wash under the pointer. Caught by
# tests/scenarios/window10-fixes.lua.

S = "runscenarios.py"




mutate("Options/Window/Widgets.lua",
       "\t\tW.Tip(hit, row)\n\t\tW.RowWash(row, hit)\n",
       "\t\tW.RowWash(row, hit)\n\t\tW.Tip(hit, row)\n",
       "window10: the tooltip's scripts put the row's hover away",
       expect="the pointer on a switch's row lights no wash", script=S)

mutate("Options/Window/Widgets.lua",
       "\t\tW.WashLook(row)\n\t\t-- Held off",
       "\t\t-- Held off",
       "window10: a row greyed under the pointer keeps its wash",
       expect="greyed under the pointer, the row keeps its wash", script=S)
