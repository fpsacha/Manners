# Hunt 3 of the day's work, the options window (Options/Window/WindowSearch.lua,
# WindowPage.lua, Layout.lua, Widgets.lua, WindowChrome.lua): search says "turn
# on" only a switch that is off and would show the control, no fine-print
# caption over What's new, what Show spell icon governs goes with it, and a
# greyed button runs its tooltip. Each fault is caught by the
# scenario in tests/scenarios/hunt3-menu-milestones.lua that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "hunt3-menu-milestones: "

# 1: search asks neither whether the switch is off...
mutate("Options/Window/WindowSearch.lua",
       "\tif Ask(ns.WindowBind.Value, parent) == true then return nil end\n",
       "",
       "hunt3-menu-milestones: search says to turn on a switch that is on",
       expect=P + "search does not say to turn on a switch that is on", script=S)

# ...nor whether it would show the control to this class.
mutate("Options/Window/WindowSearch.lua",
       "\tif type(reach) == \"function\" and not Ask(reach) then return nil end\n",
       "",
       "hunt3-menu-milestones: search offers another class's courtesy behind a switch",
       expect=P + "search offers a courtesy only to the class that has it", script=S)

mutate("Modules/Services/Options.lua",
       "hidden = function() return not Courtesy.Has(key) end",
       "hidden = function() return false end",
       "hunt3-menu-milestones: the portals are anybody's to search for",
       expect=P + "search offers a courtesy only to the class that has it", script=S)

# 2: the caption over any fold again.
mutate("Options/Window/WindowPage.lua",
       'not captioned and not m.page.noCaption and not folds[1].def.plain and m.finer or nil\n',
       'not captioned and m.finer or nil\n',
       "hunt3-menu-milestones: the fine-print caption over What's new",
       expect="hunt3-menu-milestones: no fine-print heading over What's new on Help", script=S)

mutate("Options/Window/Layout.lua",
       "title = L[\"Release notes and support\"], fold = true, plain = true,\n",
       "title = L[\"Release notes and support\"], fold = true,\n",
       "hunt3-menu-milestones: What's new is fine print",
       expect=P + "no fine-print heading over What's new on Help", script=S)

# 7: a row further out between the switch and what it governs.
mutate("Options/Window/Layout.lua",
       "\t\t\t\t\t{ \"appearance.iconSizeCapped\", indent = true },\n",
       "\t\t\t\t\t\"appearance.iconSizeCapped\",\n",
       "hunt3-menu-milestones: a note stands between Show spell icon and its sub-options",
       expect=P + "with Show spell icon off, its sub-options are not drawn", script=S)

mutate("Options/Window/Layout.lua",
       "\t\t\t\t\t{ \"appearance.gryphons\", indent = true },\n",
       "\t\t\t\t\t\"appearance.gryphons\",\n",
       "hunt3-menu-milestones: the gryphons stand apart from Earlier art, which alone draws them",
       expect=P + "with Show spell icon off, its sub-options are not drawn", script=S)

# 8: a disabled button is told nothing.
mutate("Options/Window/Widgets.lua",
       "\tframe.row, frame.hover = row, hover\n\tW.TipsWhileOff(frame)\n",
       "\tframe.row, frame.hover = row, hover\n",
       "hunt3-menu-milestones: a greyed switch runs no tooltip",
       expect=P + "a greyed button still runs its tooltip", script=S)

mutate("Options/Window/Widgets.lua",
       "\t\tW.Tip(b, row)\n\t\trow.button = b\n",
       "\t\trow.button = b\n",
       "hunt3-menu-milestones: Move the prompt runs no tooltip in a fight",
       expect=P + "a greyed button still runs its tooltip", script=S)
