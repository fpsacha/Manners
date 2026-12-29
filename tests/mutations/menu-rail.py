# The options window's rail, short list, painted cards and scenes:
# tests/scenarios/menu-rail.lua. Run by tests/selftest.py with mutate() in scope.

S = "runscenarios.py"

mutate("Options/Window/WindowRail.lua",
       '\t\tif page == rail.last[b.sec.key] then id = page end\n',
       '',
       'menu-rail: a section forgets the page it was left on',
       expect='menu-rail: a press opens the section', script=S)

mutate("Options/Window/Window.lua",
       '\t\t\tUI.PaintSidebar()\n\t\t\tUI.FitSidebar(UI.HEADER)\n\t\tend\n\t\tPlaceBody(top, UI.PaintSubBar(top))\n',
       '\t\tend\n\t\tPlaceBody(top, UI.PaintSubBar(top))\n',
       'menu-rail: the list has no rows until something repaints',
       expect="menu-rail: a page's own divisions are in the list the first time", script=S)

mutate("Options/Window/WindowRail.lua",
       '\t\t\tb.icon:SetDesaturated(off)\n',
       '\t\t\tb.icon:SetDesaturated(false)\n',
       'menu-rail: a module that is off keeps its colours in the rail',
       expect='menu-rail: a module that is off is grey', script=S)

mutate("Options/Window/WindowPage.lua",
       'and not UI.ModuleOff(sec.def.lead) and not UI.ModuleWaits',
       'and not UI.ModuleWaits',
       "menu-rail: off for good, a module's page has no switch",
       expect='menu-overhaul: disabled modules keep their descriptions visible', script=S)

mutate("Options/Window/WindowPage.lua",
       '\tview.scene:SetDesaturated(off)\n',
       '\tview.scene:SetDesaturated(false)\n',
       "menu-rail: a module that is off keeps its scene's colours",
       expect='menu-rail: a module that is off is grey', script=S)

mutate("Options/Window/WindowPage.lua",
       '\t\tif UI.view.scene then UI.view.scene:Hide() end\n',
       '',
       'menu-rail: a scene stays behind Prompt look',
       expect='menu-rail: each scene is a file and a page', script=S)

mutate("Options/Window/WindowRail.lua",
       'gsub("%s*%b()", "")',
       'gsub("%%", "%%%%")',
       'menu-rail: the brackets of a choice stand in the list',
       expect='menu-rail: the list says how each page is set', script=S)

mutate("Options/Window/Layout.lua",
       'if #on == 3 then return L["Everyone near me"] end',
       'if #on >= 2 then return L["Everyone near me"] end',
       'menu-rail: the list says everyone with passers-by off',
       expect='menu-rail: the list says how each page is set', script=S)

mutate("Options/Window/WidgetsCards.lua",
       '\t\t\tcard:SetShown(shown)\n',
       '\t\t\tcard:SetShown(true)\n',
       'menu-rail: a warrior is drawn the Passers-by card',
       expect='menu-rail: a card is its switch', script=S)

mutate("Options/Window/WidgetsCards.lua",
       '\tBind().Commit(card.item, not (Bind().Value(card.item) == true))\n',
       '\tBind().Commit(card.item, true)\n',
       'menu-rail: a card only ever turns on',
       expect='menu-rail: a card is its switch', script=S)

mutate("Options/Window/WidgetsCards.lua",
       '\t\t\tcard.line:SetText(waits or state or says or "")\n',
       '\t\t\tcard.line:SetText(state or says or "")\n',
       'menu-rail: a card says nothing of the reload it waits for',
       expect="menu-rail: a module's card says when a reload waits", script=S)

mutate("Options/Window/WindowPage.lua",
       "\tif lead and not any and not lead.visible then\n",
       "\tif false then\n",
       "menu-rail: a module's page is empty for a class it has nothing for",
       expect="menu-rail: a module with nothing for the class still says what it is", script=S)
