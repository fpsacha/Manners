# Mutations for Buffs I give as it was put in order, the fix buttons of an empty
# prompt, Mark this moment and the minimap menu's Move and Hide:
# tests/scenarios/menu-give.lua and tests/scenarios/minimap.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one fault back and
# names the scenario that objects.

S = "runscenarios.py"
N = "menu-give: "
LAYOUT = "Options/Window/Layout.lua"
WHO = "Options/Who.lua"
DIAG = "Options/Diagnostics.lua"
SHARED = "Options/Shared.lua"
LAUNCHER = "Options/Launcher.lua"

OPENS = N + "Buffs I give opens with who the prompt is on and says what is done about somebody who has the buff"
CLASS = N + "a blessing for each class stands open over the order it steps out of"
GROUP = N + "Group buffs turn on My party and raid in one press while it is off"
RESET = N + "Buffs I give's reset leaves whom you buff and the fight alone"
BLOCKED = N + "every buff switched off, the fix opens the switch that did it"
PASSERS = N + "passers-by left alone out here, the fix shows their rules on People"
OWNOFF = N + "your own buffs off with their module, the fix turns Manners: My Buffs on and then reloads"
OWNROW = N + "the reminders on and every own buff off, the fix opens the first of them"
MARK = N + "Diagnostics marks this moment with a press, under the key for it"
SEARCH = N + "search finds a control by a player's own words"
SERVICES = N + "the simple view of Services is its switches, the full view the rest"
LABELS = N + "labels that stood for two things say which"
MENU = "minimap: the menu moves the prompt and hides the minimap button"

mutate(LAYOUT, "\t\t\t\t{ key = \"who.now\", items = { \"who.rightNow\" } },\n",
       "\t\t\t\t{ key = \"who.now\", items = {} },\n",
       "menu-give: no Right now line over Buffs I give", expect=OPENS, script=S)

mutate("Options/When.lua", "\t\trefresh = L[\"Offer a top-up when it runs low\"],\n",
       "\t\trefresh = L[\"Skip them (default)\"],\n",
       "menu-give: a top-up reads as skipping them", expect=OPENS, script=S)

mutate(LAYOUT, "\t\t\t[\"when.whenBuffed\"] = true, [\"when.refreshUnder\"] = true,",
       "\t\t\t[\"when.refreshUnder\"] = true,",
       "menu-give: the choice left out of the simple view", expect=OPENS, script=S)

mutate(LAYOUT, "{ key = \"who.orderClass\", title = L[\"A blessing for each class\"], items = {",
       "{ key = \"who.orderClass\", title = L[\"A blessing for each class\"], fold = true, items = {",
       "menu-give: the blessing for each class shut in a fold again", expect=CLASS, script=S)

mutate(LAYOUT, "\t\t\t\t\t{ \"who.groupBuffsFix\", buttons = true },\n", "",
       "menu-give: no way from Group buffs to the switch they follow", expect=GROUP, script=S)

mutate(WHO, "hidden = function() return NoGroupBuffs() or S().group == true end,", "hidden = NoGroupBuffs,",
       "menu-give: the button that turns it on stays once it is on", expect=GROUP, script=S)

mutate("Options/Advanced.lua", "\t\t\"sources.res\", \"sources.resStrangers\",\n",
       "\t\t\"sources.strangers\", \"sources.res\", \"sources.resStrangers\",\n",
       "menu-give: Buffs I give's reset takes a switch of People", expect=RESET, script=S)

mutate(DIAG, "\t\t\t\tfirst = first or \"who.offer_\" .. tostring(buff.key)\n", "",
       "menu-give: every buff off and the fix opens the dropdown", expect=BLOCKED, script=S)

mutate(DIAG, "if not ns.BuffOff(buff, ns.db.profile.buff) then return \"who.choice\" end", "",
       "menu-give: a buff Automatic never offers sent to its switch, which is on", expect=BLOCKED, script=S)

mutate(DIAG, "\t\tlocal buff = only and not (B and B.Item(path, {})) and ns.FindBuff(ns.caps.class, only)\n",
       "\t\tlocal buff = nil\n",
       "menu-give: a class's only buff off and the fix opens a page with no switch for it",
       expect="menu-give: a class's only buff switched off, which has no switch, the fix turns it on again", script=S)

mutate(SHARED, "\telseif kind == \"passersheld\" then\n",
       "\telseif false then\n",
       "menu-give: Home's card does not say passers-by are left alone", expect=PASSERS, script=S)

mutate(SHARED, "\tif InCombatLockdown() and (kind == nil or watching) then\n\t\treturn { kind = \"empty\"",
       "\tif InCombatLockdown() and (kind == nil or watching) and kind ~= \"passersheld\" then\n\t\treturn { kind = \"empty\"",
       "menu-give: in a fight Home's card still sends to People", expect=PASSERS, script=S)

mutate(DIAG, "\t\treturn Setting(\"who.restingOnly\")\n", "\t\treturn nil\n",
       "menu-give: Diagnostics has no fix for passers-by left alone", expect=PASSERS, script=S)

mutate(DIAG, "\t\tif api:ModuleState(\"mybuffs\") == \"enabling\" then\n", "\t\tif false then\n",
       "menu-give: the module turned on and nothing offers the reload", expect=OWNOFF, script=S)

mutate(DIAG, "\t\tif api:ModuleState(\"mybuffs\") == \"enabling\" then\n", "\t\tif true then\n",
       "menu-give: the module off is offered a reload that changes nothing", expect=OWNOFF, script=S)

mutate(DIAG, "\t\tS.line = ns.PlainText(FixLine(kind, line))\n", "\t\tS.line = ns.PlainText(line)\n",
       "menu-give: Diagnostics still says off while the reload waits", expect=OWNOFF, script=S)

mutate(DIAG, "\tif ns.db.profile.sources.self ~= true then return \"who.self\" end\n", "\tdo return \"who.self\" end\n",
       "menu-give: every own buff off and the fix opens the switch that is on", expect=OWNROW, script=S)

mutate(DIAG, "\t\t\t\treturn ns.OwnPick(family) == \"off\" and path or \"who.own_leave\"\n", "\t\t\t\treturn path\n",
       "menu-give: every aspect left out and the fix opens their dropdown", expect=OWNROW, script=S)

mutate(DIAG, "\t\tif not api:CanToggleModule(\"mybuffs\") then return nil end\n", "",
       "menu-give: in a fight a Turn on that does nothing", expect=OWNOFF, script=S)

mutate(SHARED, "\telseif kind == \"blocked\" or kind == \"nosources\" or kind == \"shortheld\" or kind == \"teamhidden\" then\n\t\taction, hint = \"fix\", nil\n",
       "\telseif kind == \"blocked\" or kind == \"nosources\" or kind == \"shortheld\" or kind == \"teamhidden\" then\n\t\taction, hint = \"fix\", L[\"Your settings are kept.\"]\n",
       "menu-give: every buff off and Home's card says the settings are kept", expect=BLOCKED, script=S)

mutate("Modules/Services/Options.lua", "\tsection.simpleOpen = section.fold\n", "",
       "menu-give: the simple view shuts each service in a fold", expect=SERVICES, script=S)

mutate("Options/Window/WindowPage.lua", "\treturn sec.def.simpleOpen == true and ns.MenuView() == \"simple\"\n",
       "\treturn sec.def.simpleOpen == true\n",
       "menu-give: the full view draws every service open", expect=SERVICES, script=S)

mutate("Options/Window/WidgetsDiag.lua", "\t\trow.markNow:SetShown(keyed and row.parts.markNow ~= nil)\n",
       "\t\trow.markNow:Hide()\n",
       "menu-give: no Mark this moment button in Diagnostics", expect=MARK, script=S)

mutate(LAYOUT, "\t\t[\"who.ask\"] = L[\"ask beg request missing\"],\n", "",
       "menu-give: begging finds nothing", expect=SEARCH, script=S)

mutate(LAYOUT, "\t\t[\"who.groupBuffsUse\"] = L[\"reagent gift prayer brilliance\"],\n", "",
       "menu-give: a group spell's name does not find Use group buffs", expect=SEARCH, script=S)

mutate("Modules/Services/Options.lua",
       "\tfor _, path in ipairs({ \"who.servicesAsked\", \"who.servicesNone\", \"who.courtesyWater\", \"who.courtesyFood\",\n",
       "\tns.WindowLayout.simple.pages.services = true\n"
       "\tfor _, path in ipairs({ \"who.servicesAsked\", \"who.servicesNone\", \"who.courtesyWater\", \"who.courtesyFood\",\n",
       "menu-give: the simple view draws Services whole", expect=SERVICES, script=S)

mutate("Modules/Pets/Options.lua", "name = L[\"How often moments come with my companion\"],",
       "name = L[\"How often moments come with my pet\"],",
       "menu-give: a companion's moments read as the pet's", expect=LABELS, script=S)

mutate("Modules/Combat/Options.lua", "\t\t\t{ \"combat.rota\", title = L[\"The buff prompt\"] },\n",
       "\t\t\t{ \"combat.rota\", title = L[\"In a fight\"] },\n",
       "menu-give: a tab named as its page", expect=LABELS, script=S)

mutate(LAUNCHER, "ActOutOfCombat(moving.func))", "Act(moving.func))",
       "menu-give: the menu's Move does not say it waits for the fight's end", expect=MENU, script=S)

mutate(LAUNCHER, "\t\tHeldForFight(move)\n", "",
       "menu-give: the menu's Move is not greyed in a fight", expect=MENU, script=S)

mutate(LAUNCHER, "\tif HasMinimapButton() and not ns.db.profile.minimap.hide then\n", "\tif HasMinimapButton() then\n",
       "menu-give: the menu offers to hide a button that is hidden", expect=MENU, script=S)

mutate(LAUNCHER, "\t\t\tns.addon:Reply(L[\"the minimap button is hidden.", "\t\t\tns.addon:Print(L[\"the minimap button is hidden.",
       "menu-give: with the chat silenced nothing says where the button went", expect=MENU, script=S)
