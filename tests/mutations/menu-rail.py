# The options window's rail, short list, picture cards:
# tests/scenarios/menu-rail.lua. Run by tests/selftest.py with mutate() in scope.

S = "runscenarios.py"

SERVICES = "menu-rail: Services counts independent offers even with chat off and remembers what is waiting"
mutate("Options/Window/Layout.lua", "local on = other + (ns.db.profile.sources.asked and requests or 0)",
       "local on = ns.db.profile.sources.asked and (other + requests) or 0",
       "statuspass: My target waits for chat", expect=SERVICES, script=S)
mutate("Options/Window/Layout.lua", 'requests > 0 and L["Waiting for the switch at the top"] or L["Nothing picked yet"]',
       'L["Nothing picked yet"]',
       "statuspass: requests off forgets saved picks", expect=SERVICES, script=S)
mutate("Modules/Services/Options.lua", "if Courtesy.FireShieldOn and Courtesy.FireShieldOn() then other = other + 1 end", "",
       "statuspass: Extras leaves out Fire Shield", expect=SERVICES, script=S)
mutate("Modules/Services/Options.lua", "if Courtesy.Has(setting) and Courtesy.ServiceOn(service) then requests",
       "if Courtesy.ServiceOn(service) then requests",
       "statuspass: a shared profile counts another class's services", expect=SERVICES, script=S)

mutate("Options/Window/WindowRail.lua",
       '\t\tif page == rail.last[b.sec.key] then id = page end\n',
       '',
       'menu-rail: a section forgets the page it was left on',
       expect='menu-rail: a press opens the section', script=S)


mutate("Options/Window/WindowRail.lua",
       '\tb.icon:SetDesaturated(off)\n',
       '\tb.icon:SetDesaturated(false)\n',
       'menu-rail: a module that is off keeps its colours in the rail',
       expect='menu-rail: a module that is off is grey', script=S)

mutate("Options/Window/WindowPage.lua",
       'and not UI.ModuleOff(sec.def.lead) and not UI.ModuleWaits',
       'and not UI.ModuleWaits',
       "menu-rail: off for good, a module's page has no switch",
       expect='menu-overhaul: disabled modules keep their descriptions visible', script=S)


mutate("Options/Window/WindowRail.lua",
       'gsub("%s*%b()", "")',
       'gsub("%%", "%%%%")',
       'menu-rail: the brackets of a choice stand in the list',
       expect='menu-rail: the live words say how a section is set, and follow a change', script=S)

mutate("Options/Window/Layout.lua",
       'if #on == 3 then return L["All near me"]',
       'if #on >= 2 then return L["All near me"]',
       'menu-rail: the list says everyone with passers-by off',
       expect='menu-rail: the live words say how a section is set, and follow a change', script=S)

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
       '\tif lead and not any and not lead.visible and not alone then\n',
       '\tif false then\n',
       "menu-rail: a module's page is empty for a class it has nothing for",
       expect="menu-rail: a module with nothing for the class still says what it is", script=S)
