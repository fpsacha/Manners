# The options window's delayed tooltips and sub-menus (Options/Window/Widgets.lua,
# WindowPage.lua, Window.lua, Modules/Pets/Options.lua): the second of hover,
# nothing said twice, a sub-menu that counts, opens and waits for its switch.
# Each fault put back is caught by the scenario in
# tests/scenarios/menu-tooltips.lua that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "menu-tooltips: "
WIDGETS = "Options/Window/Widgets.lua"
PAGE = "Options/Window/WindowPage.lua"
PETS = "Modules/Pets/Options.lua"

# 1: the second of hover.
mutate(WIDGETS, "W.TIP_DELAY = 1\n", "W.TIP_DELAY = 0\n",
       "menu-tooltips: the tooltip comes at once",
       expect=P + "the tooltip comes after a second of hover", script=S)

mutate(WIDGETS, "\tW.HideTip()\n\tGameTooltip:Hide()\nend\n", "\tGameTooltip:Hide()\nend\n",
       "menu-tooltips: a pointer that left still gets its tooltip",
       expect=P + "the tooltip comes after a second of hover", script=S)

# 2: it adds, and never says the label again.
mutate(WIDGETS, "\t\tif n ~= \"\" and not (label ~= \"\" and (n == label or (#n <= #label and label:find(n, 1, true)))) then\n",
       "\t\tif n ~= \"\" then\n",
       "menu-tooltips: the tooltip says the label again",
       expect=P + "the tooltip says what the label leaves out", script=S)

# 3: nor what the page shows.
mutate(WIDGETS, " or W.Trim(raw) == \"\" or shown[Norm(raw)] then return nil end\n",
       " or W.Trim(raw) == \"\" then return nil end\n",
       "menu-tooltips: the tooltip says what the page already shows",
       expect=P + "the tooltip stays silent on what the page shows", script=S)

# 4: When and What.
mutate(WIDGETS, "paras[#paras + 1] = Hex(T.hint) .. label_of[key] .. \"|r \" .. text end\n",
       "paras[#paras + 1] = text end\n",
       "menu-tooltips: a moment's tooltip has no When or What",
       expect=P + "a moment's tooltip says when and what", script=S)

mutate(PETS, "\t\tAddBeastTips(coreLayout)\n", "",
       "menu-tooltips: the pet moments' tips are not ported",
       expect=P + "a moment's tooltip says when and what", script=S)

# 5: the sub-menu counts, opens, and is opened by a search.
mutate(WIDGETS, "\t\t\tif Bind().Value(item) == true then on = on + 1 end\n",
       "\t\t\ton = on + 1\n",
       "menu-tooltips: the sub-menu counts every switch as on",
       expect=P + "a sub-menu counts its switches and opens", script=S)

mutate(PAGE, "\tif sub and not UI.State().open[ns.WindowWidgets.SubKey(sub)] then return false end\n", "",
       "menu-tooltips: the switches of a shut sub-menu are drawn",
       expect=P + "a sub-menu counts its switches and opens", script=S)

mutate(PAGE, "\tif w.e.layout.submenu then UI.State().open[ns.WindowWidgets.SubKey(w.e.layout.submenu)] = true end\n", "",
       "menu-tooltips: finding a switch does not open its sub-menu",
       expect=P + "a sub-menu counts its switches and opens", script=S)

# 6: what waits for a switch.
mutate(PAGE, "\tif not (e.parent or needs) or e.subs then return nil end\n",
       "\tif not (e.parent or needs) or e.subs or e.layout.submenu then return nil end\n",
       "menu-tooltips: an open sub-menu's switches are left behind when it goes",
       expect=P + "an open sub-menu goes with the switch it is under", script=S)

mutate(WIDGETS, "\t\t\tb:SetEnabled(live)\n", "\t\t\tb:SetEnabled(true)\n",
       "menu-tooltips: All on works under a master that is off",
       expect=P + "what waits for a switch is greyed with the reason beside it", script=S)

mutate(WIDGETS, "\t\trow.wait:SetShown(open and not live)\n", "\t\trow.wait:SetShown(false)\n",
       "menu-tooltips: an open sub-menu says nothing of why it is greyed",
       expect=P + "what waits for a switch is greyed with the reason beside it", script=S)

mutate("Options/Window/Layout.lua",
       "\t\t[\"who.beastBond\"] = function() return L[\"Turn on %s first\"]:format(NameOf(\"who.beastAll\")) end,\n", "",
       "menu-tooltips: Bond with my pet is greyed with no reason",
       expect=P + "what waits for a switch is greyed with the reason beside it", script=S)
