# Buffs I give and People, looked at a third time: every fault put back has to be
# caught by the scenario that names it (tests/scenarios/third-page-give.lua).
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "third-page-give: "
WHO = "Options/Who.lua"
LAYOUT = "Options/Window/Layout.lua"
ENTRY = "Options/Window/WidgetsEntry.lua"
CURES = "Modules/Combat/Options.lua"

# ------------------------------------------------ People
TABS = P + "the tab with the skip switches is called Players to skip"
mutate(LAYOUT,
       '{ "people.never", "people.skip", "people.rightClick", title = L["Players to skip"] },',
       '{ "people.never", "people.skip", "people.rightClick", title = L["After a right-click"] },',
       "third-page-give: the skip switches behind a tab called After a right-click",
       expect=TABS, script=S)
mutate(LAYOUT,
       '{ "people.never", "people.skip", "people.rightClick", title = L["Players to skip"] },',
       '{ "people.never" },\n\t\t\t\t{ "people.skip", "people.rightClick", title = L["Players to skip"] },',
       "third-page-give: the never-offer list behind a tab of its own",
       expect=TABS, script=S)
mutate(LAYOUT,
       '\t\t\t\t{ "people.never", "people.skip", "people.rightClick", title = L["Players to skip"] },\n\t\t\t\t{ "people.first" },\n',
       '\t\t\t\t{ "people.first" },\n\t\t\t\t{ "people.never", "people.skip", "people.rightClick", title = L["Players to skip"] },\n',
       "third-page-give: who comes first ahead of the never-offer list's tab",
       expect=TABS, script=S)

LIST = P + "a class with no buff for others still has the never-offer list its prompt adds to"
mutate(WHO,
       "if not HasClassBuffs() and not (still and still()) then return true end",
       "if not HasClassBuffs() then return true end",
       "third-page-give: a shaman has no never-offer list in the window",
       expect=LIST, script=S)
mutate(WHO,
       "\treturn Helps() or S().ask == true\n",
       "\treturn Helps()\n",
       "third-page-give: a rogue who asks has no never-offer list",
       expect=LIST, script=S)
mutate(WHO,
       "skipHeader = Helps, skipPvP = Helps,",
       "skipHeader = Reaches, skipPvP = Reaches,",
       "third-page-give: a rogue shown a skip rule nothing of his goes by",
       expect=LIST, script=S)

NEVER = P + "the never-offer list: no Clear while it is empty, and columns once it is long"
mutate(ENTRY,
       "\t\tif row.clear then row.clear.frame:SetShown(#names > 0) end\n",
       "",
       "third-page-give: Clear the list beside an empty list",
       expect=NEVER, script=S)
mutate(ENTRY,
       "\tif n > ONE_COLUMN then w, columns = width, math.max(1, math.floor(width / COLUMN_WIDTH)) end\n",
       "",
       "third-page-give: sixty names one under the other",
       expect=NEVER, script=S)
mutate(ENTRY,
       "3 + math.floor((i - 1) / rows) * cell,",
       "3,",
       "third-page-give: the columns of the list drawn on one another",
       expect=NEVER, script=S)
mutate("Options/Advanced.lua",
       "\t\t\t\tsoftMax = 600,\n",
       "",
       "third-page-give: a right-click's slider runs to half an hour",
       expect=P + "a right-click's length past the slider's end is shown and kept", script=S)

# ------------------------------------------------ Buffs I give
SHORT = P + "a row under a buff says neither the buff's name nor its icon again"
mutate("Options/Window/Widgets.lua",
       "\treturn short or Bind().Text(row.item, \"name\") or \"\"\n",
       "\treturn Bind().Text(row.item, \"name\") or \"\"\n",
       "third-page-give: a buff's name three times in three rows",
       expect=SHORT, script=S)

RULE = P + "a buff's own rule goes with it when it is off or not learned"
mutate(WHO,
       "\t\t\t\t\treturn not OneBuff() and not RuleAtWork(\"manaOnly\")\n",
       "\t\t\t\t\treturn false\n",
       "third-page-give: Only to players with mana lit under a blessing that is off",
       expect=RULE, script=S)
mutate(WHO,
       "\t\tif pin then return pin[flag] ~= nil and pin[flag] ~= false end\n",
       "",
       "third-page-give: a blessing's rule shown with another one pinned",
       expect=RULE, script=S)
mutate(LAYOUT,
       "\tns.WindowLayout.parents[path] = \"who.offer_\" .. tostring(buff.key)\n",
       "",
       "third-page-give: a rule not found while its blessing is off",
       expect=RULE, script=S)
mutate(LAYOUT,
       "\tns.WindowLayout.parentsIf[path] = function() return ns.IsBuffKnown(buff) == true end\n",
       "",
       "third-page-give: a rule found behind a switch that is greyed",
       expect=RULE, script=S)
mutate(WHO,
       "\t\t\t\t\treturn not OneBuff() and not RuleAtWork(\"manaOnly\")\n",
       "\t\t\t\t\treturn true\n",
       "third-page-give: a mage without her one switch",
       expect=SHORT, script=S)

ONE = P + "one buff learned is said as one buff"
mutate(WHO,
       "\tif #castable == 1 then\n",
       "\tif #castable == 1 and #(ns.GetClassBuffs(ns.caps.class) or {}) == 1 then\n",
       "third-page-give: the first of Blessing of Might",
       expect=ONE, script=S)
mutate(WHO,
       "\t\tif #blessings == 1 then\n",
       "\t\tif false then\n",
       "third-page-give: one blessing beside Beacon of Light said as several",
       expect=ONE, script=S)

NOTE = P + "the note under the switches leaves the order to the Buff order card"
mutate(WHO,
       "\tlocal listed = ns.MenuView() ~= \"simple\"\n",
       "\tlocal listed = false\n",
       "third-page-give: the order said in words over the list",
       expect=NOTE, script=S)
mutate(WHO,
       "\tlocal listed = ns.MenuView() ~= \"simple\"\n",
       "\tlocal listed = true\n",
       "third-page-give: the simple view says no order at all",
       expect=NOTE, script=S)

mutate(WHO,
       "\tif not (ns.OptionsWindow and ns.OptionsWindow:IsShown()) then\n\t\ttext = \"|cffffd100\"",
       "\tif true then\n\t\ttext = \"|cffffd100\"",
       "third-page-give: a card's title said again on its first line",
       expect=P + "A blessing for each class is not said twice, one line apart", script=S)

SHOUT = P + "a warrior's reminders stand under Battle Shout and go with it"
mutate(LAYOUT,
       "items[#items + 1] = { \"who.shoutMelee\", indent = true }",
       "items[#items + 1] = \"who.shoutMelee\"",
       "third-page-give: a shout's rule stays greyed with the shout off",
       expect=SHOUT, script=S)
mutate(LAYOUT,
       "\t\t\tif ns.db.profile.buff.shoutCombatInstances ~= true then return nil end\n",
       "\t\t\tdo return nil end\n",
       "third-page-give: Take my shout off the prompt greyed without a word",
       expect=SHOUT, script=S)

CURE = P + "what is about every cure stands under none of them, and only while there is one"
mutate(CURES,
       "\t\"who.cureSeconds\", \"who.curesFirst\",\n",
       "\t\"who.curesFirst\", { \"who.cureSeconds\", indent = true },\n",
       "third-page-give: a cure's time left hung under Cures before everything else",
       expect=CURE, script=S)
mutate(CURES,
       "\tlocal function NothingCured() return NoCures() or CuresOff() end\n",
       "\tlocal function NothingCured() return NoCures() end\n",
       "third-page-give: a cure's settings greyed with nobody cured",
       expect=CURE, script=S)
mutate(LAYOUT,
       "\t\t[\"who.curesFirst\"] = \"who.cures\",\n",
       "",
       "third-page-give: a cure's setting not found with nobody cured",
       expect=CURE, script=S)

GROUP = P + "Group buffs is one switch and one line until a group version is learned"
mutate(WHO,
       "\t\t\tif info and info.groupRank then return false end\n\t\tend\n\t\treturn true\n",
       "\t\t\tif info and info.groupRank then return false end\n\t\tend\n\t\treturn false\n",
       "third-page-give: sliders over a group spell not learned",
       expect=GROUP, script=S)
mutate(WHO,
       "\t\t\tif info and info.groupRank then return false end\n",
       "",
       "third-page-give: the group sliders never come",
       expect=GROUP, script=S)

LEARNED = P + "a group version learned is not called unlearned with its buff off"
mutate(WHO,
       "\t\tfor _, buff in ipairs(ns.GetClassBuffs(ns.caps.class) or {}) do\n\t\t\tlocal info = ns.IsBuffKnown(buff) and ns.BuffInfo(buff)\n",
       "\t\tfor _, buff in ipairs(ns.CastableBuffs()) do\n\t\t\tlocal info = ns.BuffInfo(buff)\n",
       "third-page-give: a group spell switched off called not learned",
       expect=LEARNED, script=S)
mutate(WHO,
       "\t\t\tif not GroupUnlearned() then return \"\" end\n",
       "",
       "third-page-give: the line says not learned with every Prayer known",
       expect=LEARNED, script=S)
mutate(WHO,
       "\t\t\t\t\t\tor ReagentText() == \"\"\n",
       "",
       "third-page-give: an empty row where no reagent is counted",
       expect=LEARNED, script=S)

NAMED = P + "a chat line names a row as the window shows it"
mutate(WHO,
       "\t\tif #ManaOnlyNames() == 1 and not OneBuff() then return L[\"Only to players with mana\"] end\n",
       "",
       "third-page-give: a chat line names the mana switch by words the page does not show",
       expect=NAMED, script=S)
mutate(WHO,
       "\t\tif #ManaOnlyNames() == 1 and not OneBuff() then return L[\"Only to players with mana\"] end\n",
       "\t\tdo return L[\"Only to players with mana\"] end\n",
       "third-page-give: a chat line names a mage's switch without its spell",
       expect=NAMED, script=S)
mutate("Ledger.lua",
       'LETGO_HELD = L["\\"Offer it to\\" keeps your buffs from them"],',
       'LETGO_HELD = L["\\"Offer to\\" keeps your buffs from them"],',
       "third-page-give: the ledger names a row the page does not have",
       expect=NAMED, script=S)

GREY = P + "a greyed row is all one colour, with one bracket after the name"
mutate("Options/Window/Widgets.lua",
       "row.label:SetText(row.off and W.Dimmed(name) or name)",
       "row.label:SetText(name)",
       "third-page-give: a greyed row's bracket brighter than its name",
       expect=GREY, script=S)
mutate("Options/Window/WidgetsOrder.lua",
       "line.text:SetText(usable and label or W.Dimmed(tostring(label)))",
       "line.text:SetText(label)",
       "third-page-give: the order's brackets brighter than the names",
       expect=GREY, script=S)
mutate(WHO,
       "local own = buff.pet and buff.forTank and BuffLabel(buff) or ns.BuffName(buff)",
       "local own = BuffLabel(buff)",
       "third-page-give: two brackets after a spell not learned",
       expect=GREY, script=S)

mutate(WHO,
       "\tif S().asked ~= true then return \"\" end\n\treturn \"\\n\\n\"",
       "\treturn \"\\n\\n\"",
       "third-page-give: asking in chat spoken of with nobody listened to",
       expect=P + "Offer it to speaks of asking in chat only while chat is read", script=S)
mutate(WHO,
       "\tif S().self == true then return line end\n",
       "",
       "third-page-give: Offer it to names a switch that is on already",
       expect="menu-review-fixes: no Only me or Tanks and me with My Buffs off", script=S)
