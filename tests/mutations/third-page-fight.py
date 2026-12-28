# In a fight and My own buffs, the third pass (tests/scenarios/third-page-fight.lua):
# every fault put back has to be caught by the scenario that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"

# ------------------------------------------------ a link into the box
LINK = "third-page-fight: a shift-clicked item or spell goes into the box it was meant for"
mutate("Options/Window/WidgetsEntry.lua",
       "\tHideError(row)\n\trow.box:SetText(text)\n",
       "\tHideError(row)\n",
       "third-page-fight: a shift-clicked item never reaches the box",
       expect=LINK, script=S)
mutate("Options/Window/WidgetsEntry.lua",
       "\tif not row or not row.box:HasFocus() or W.Off(row)",
       "\tif not row or W.Off(row)",
       "third-page-fight: a link goes into the box after it was left",
       expect=LINK, script=S)
mutate("Options/Window/WidgetsEntry.lua",
       "\tif not (text:find(\"|Hitem:\", 1, true) or text:find(\"|Hspell:\", 1, true)) then return end\n",
       "",
       "third-page-fight: a quest's link goes into the box",
       expect=LINK, script=S)
mutate("Options/Window/WidgetsEntry.lua",
       " and split.IsShown and split:IsShown() then split:Hide() end\n",
       " and split.IsShown and split:IsShown() then return end\n",
       "third-page-fight: the split-stack box stays open over the link",
       expect=LINK, script=S)

# ------------------------------------------------ nothing picked yet
PICK = "third-page-fight: with the reminders on and none picked, the line says to pick one"
mutate("Options/Launcher.lua",
       "\t\tlocal line = ns.db.profile.sources.self == true and L[",
       "\t\tlocal line = false and L[",
       "third-page-fight: a rogue with nothing picked is told his own buffs are switched off",
       expect=PICK, script=S)
mutate("Options/Diagnostics.lua",
       "\t\townoff = { 2, \"warn\", ns.db.profile.sources.self == true and L[",
       "\t\townoff = { 2, \"warn\", false and L[",
       "third-page-fight: Diagnostics says the own buffs are switched off with their switch on",
       expect=PICK, script=S)
NOW = "third-page-fight: Right now lists the reminders that are on"
mutate("Options/Diagnostics.lua",
       ".. table.concat(ns.MyselfLines(GetTime(), true), ",
       ".. table.concat(ns.MyselfLines(GetTime()), ",
       "third-page-fight: Right now repeats every reminder that is off",
       expect=NOW, script=S)
mutate("Commands.lua",
       "\t\t\tfamilies, scrollsOff = on, false\n",
       "\t\t\tfamilies = on\n",
       "third-page-fight: Right now says the scrolls are off, as their switch does",
       expect=NOW, script=S)

# ------------------------------------------------ what the page shows
SIMPLE = "third-page-fight: the simple view shows the reminders a character could have"
mutate("Modules/MyBuffs/Layout.lua",
       " and not finer[path] then keep[path] = true end\n",
       " and not finer[path] then keep[path] = nil end\n",
       "third-page-fight: a rogue's simple view has nothing to turn on",
       expect=SIMPLE, script=S)
mutate("Modules/MyBuffs/Layout.lua",
       "\tlocal finer = { [\"who.own_leave\"] = true,",
       "\tlocal finer = {",
       "third-page-fight: the simple view lists the spells to leave out",
       expect=SIMPLE, script=S)
mutate("Modules/MyBuffs/Layout.lua",
       "keep[\"who.ownShout\"], keep[\"who.ownScrolls\"] = true, true end\n",
       "keep[\"who.ownScrolls\"] = true end\n",
       "third-page-fight: a warrior's simple view has no shout",
       expect=SIMPLE, script=S)
STONE = "third-page-fight: Firestone or Spellstone is there while making one is on"
mutate("Modules/MyBuffs/Options.lua",
       "if known.makes == family.key and ns.OwnPick(known) ~= \"off\" then return false end\n",
       "",
       "third-page-fight: a warlock makes a stone and finds no switch to put it on",
       expect=STONE, script=S)
IMBUE = "third-page-fight: Weapon imbues before the shield is a shaman's switch alone"
mutate("Modules/MyBuffs/Options.lua",
       "\t\t\t\t\tif ns.caps.class ~= \"SHAMAN\" then return true end\n",
       "",
       "third-page-fight: a mage is shown a shaman's switch",
       expect=IMBUE, script=S)
ICON = "third-page-fight: the reminders' words start at one place, behind an icon each"
mutate("Options/Window/WidgetsChoice.lua",
       "\t\trow.textX = W.ShowIcon(row)\n",
       "\t\trow.textX = 0\n",
       "third-page-fight: a dropdown's words start left of a switch's",
       expect=ICON, script=S)
mutate("Modules/MyBuffs/Options.lua",
       "\t\t\t\t\tlocal _, spell = ns.OwnPick(family)\n\t\t\t\t\tspell = spell or ns.OwnAutoPick(family) or family.spells[1]\n",
       "\t\t\t\t\tlocal spell = ns.OwnAutoPick(family) or family.spells[1]\n",
       "third-page-fight: a reminder kept to one spell wears another's icon",
       expect=ICON, script=S)
mutate("Modules/MyBuffs/Options.lua",
       "\t\t\t\timage = NoIcon,\n\t\t\t\thidden = function() return Moot(\"dampenmagic\", \"magicmod\") end,\n",
       "\t\t\t\thidden = function() return Moot(\"dampenmagic\", \"magicmod\") end,\n",
       "third-page-fight: a switch under a reminder wears the reminder's icon again",
       expect=ICON, script=S)
FOUND = "third-page-fight: the switches under a reminder that is off are found by search"
mutate("Modules/MyBuffs/Layout.lua",
       "\t\tparents[\"who.\" .. name] = \"who.own_\" .. of[1]\n",
       "",
       "third-page-fight: search does not find Dampen Magic's switches while it is off",
       expect=FOUND, script=S)
mutate("Modules/MyBuffs/Layout.lua",
       "\t\t\treturn family ~= nil and ns.OwnPick(family) == \"off\" and ns.OwnSpellKnown(spell)\n",
       "\t\t\treturn true\n",
       "third-page-fight: search promises a switch its reminder would not show",
       expect=FOUND, script=S)
mutate("Options/Window/WidgetsEntry.lua",
       "UnitText(unit, v, ends and v % 1 == 0 and 1 or step) end\n",
       "UnitText(unit, v, step) end\n",
       "third-page-fight: a slider that ends at 10.0 min",
       expect="third-page-fight: the ends of a slider say whole numbers whole", script=S)

# ------------------------------------------------ In a fight
CHOOSE = "third-page-fight: the simple view of In a fight has a switch for each action"
mutate("Modules/Combat/Options.lua",
       "\t\tif simple and type(simple.items) == \"table\" then simple.items[path] = true end\n",
       "",
       "third-page-fight: the simple view of In a fight turns on every action or none",
       expect=CHOOSE, script=S)
mutate("Modules/Combat/Options.lua",
       "\t\t\tif ns.db.profile.moments[row.key] == true and ReadsShared(row, line) then return true end\n",
       "\t\t\tif ReadsShared(row, line) then return true end\n",
       "third-page-fight: the health line is there with nothing on to read it",
       expect=CHOOSE, script=S)
TAP = "third-page-fight: Life Tap alone on shows the health line it waits on, and says it"
mutate("Modules/Combat/Options.lua",
       "partylowhealth = true, healthabove = true },\n",
       "partylowhealth = true },\n",
       "third-page-fight: Life Tap waits on a health line that is not on the page",
       expect=TAP, script=S)
mutate("Modules/Combat/Options.lua",
       "\t\tif reads.healthabove then\n",
       "\t\tif false then\n",
       "third-page-fight: Life Tap's tooltip does not say its health",
       expect=TAP, script=S)
OLD = "third-page-fight: search finds the actions by their old boxes, and the shared lines with nothing on"
mutate("Modules/Combat/Options.lua",
       "\tracial = L[\"Racial abilities\"],\n",
       "",
       "third-page-fight: Racial abilities, as What's new calls them, finds nothing",
       expect=OLD, script=S)
mutate("Modules/Combat/Options.lua",
       "\tself_defense = L[\"Defensive actions\"], enemy_self_heal",
       "\tenemy_self_heal",
       "third-page-fight: Defensive actions does not find a defensive spell",
       expect=OLD, script=S)
mutate("Modules/Combat/Options.lua",
       "if ReadsShared(row, \"health\") and not Needs(\"health\") then",
       "if false then",
       "third-page-fight: Health below finds nothing until an action is on",
       expect=OLD, script=S)
mutate("Modules/Combat/Options.lua",
       "if ReadsShared(row, \"health\") and not Needs(\"health\") then",
       "if ReadsShared(row, \"health\") then",
       "third-page-fight: Health below lists every action over the line itself",
       expect=OLD, script=S)
mutate("Modules/Combat/Options.lua",
       "if ReadsShared(row, \"resource\") and not Needs(\"resource\") then",
       "if false then",
       "third-page-fight: Resource below finds nothing until an action is on",
       expect=OLD, script=S)
mutate("Modules/Combat/Options.lua",
       "\t\t\tlayout.keywords[\"appearance.combatActionResource\"] = L[\"Resource below\"]\n",
       "",
       "third-page-fight: Resource below does not find the line renamed",
       expect=OLD, script=S)
KEY = "third-page-fight: In a fight says where its key is set, and goes there"
mutate("Modules/Combat/Options.lua",
       "\t\t\t\"appearance.combatActionKeyNote\",\n\t\t\t\"appearance.combatActionKeyOpen\",\n",
       "\t\t\t\"appearance.combatActionKeyOpen\",\n",
       "third-page-fight: nothing beside the actions says what the key does",
       expect=KEY, script=S)
mutate("Modules/Combat/Options.lua",
       "\t\t\tif not spell then return L[\"Choose a spell for my key\"] end\n",
       "\t\t\tif true then return L[\"Choose a spell for my key\"] end\n",
       "third-page-fight: the button never says what the key casts",
       expect=KEY, script=S)
mutate("Modules/Combat/Options.lua",
       "or #Learned() == 0 or not key or key.hidden() == true\n",
       "or #Learned() == 0 or not key\n",
       "third-page-fight: a rogue with no prompt is sent to its key",
       expect=KEY, script=S)
TIPS = "third-page-fight: an action's tooltip is written for a player"
mutate("Modules/Combat/Options.lua",
       "\tif ns.caps.family ~= \"modern\" then return text end\n",
       "",
       "third-page-fight: a client that hides nothing is told a card stays dark",
       expect=TIPS, script=S)
mutate("Modules/Combat/Options.lua",
       "\t\treturn Hides(L[\"For enemies: lights up when your enemy target has a buff this can remove.\"])\n",
       "\t\treturn L[\"For enemies: lights up when your enemy target has a buff this can remove.\"]\n",
       "third-page-fight: a shaman on Forever waits for a Purge that never lights",
       expect=TIPS, script=S)
mutate("Modules/Combat/Options.lua",
       "\t\tif reads.lowmana then return L[\"Lights up when you are low on mana.\"] end\n",
       "",
       "third-page-fight: Evocation says it lights on rage and energy",
       expect=TIPS, script=S)
mutate("Modules/Combat/Options.lua",
       "\tif key == \"slowfall\" then\n",
       "\tif false then\n",
       "third-page-fight: Slow Fall's tooltip does not say falling",
       expect=TIPS, script=S)
mutate("Modules/Combat/Options.lua",
       "{ kind = \"count\", zero = L[\"As many as fit\"] }",
       "{ kind = \"count\" }",
       "third-page-fight: Cards per line reads 0",
       expect="third-page-fight: Cards per line at 0 says what 0 is", script=S)

CURE = "third-page-fight: a card that strips an enemy's buff says so, with the way to the cure for friends"
mutate("Modules/Combat/Options.lua",
       "\t\t\t\tsection.items[#section.items + 1] = \"appearance.combatActionCureOpen\"\n",
       "",
       "third-page-fight: no way from the strip card to the cure button",
       expect=CURE, script=S)
mutate("Modules/Combat/Options.lua",
       "\t\tif Off() or not cure or not ns.CureLearned() then return true end\n",
       "\t\tif Off() or not cure then return true end\n",
       "third-page-fight: a hunter is sent to a cure it has not",
       expect=CURE, script=S)
mutate("Modules/Combat/Options.lua",
       "\t\t\tif ActionGroup(row) == \"enemy_dispel\" then return false end\n",
       "\t\t\tif row then return false end\n",
       "third-page-fight: a druid with no strip card is told about one",
       expect=CURE, script=S)
