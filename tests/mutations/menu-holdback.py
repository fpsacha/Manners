# Mutations for When I hold back, Words and emotes and My own buffs as their
# place rules were shared out: tests/scenarios/menu-holdback.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one fault back and
# names the scenario that objects.

S = "runscenarios.py"
N = "menu-holdback: "
LAYOUT = "Options/Window/Layout.lua"

PAGE = N + "When I hold back is four cards read in one go, the battleground switch beside the dungeon one"
POINTED = N + "the target and focus switch is there while a rule it widens holds back"
FIGHT = N + "the fight's link says whether the prompt is hidden there and opens its switch"
GROUPED = N + "Thank people while grouped reads and writes the two old switches"
ROGUE = N + "a rogue has asking and the thanks, and nothing of Buffs I give or People"
SEARCH = N + "search finds the battleground switches by a player's own words"
OWN = N + "where my own reminders appear is on My own buffs, what widens consumables under their switch"

# The battleground's switch goes with the dungeon one it is not.
mutate(LAYOUT,
       "\t\t\t\t\t\"when.battleTeam\",\n",
       "\t\t\t\t\t{ \"when.battleTeam\", indent = true },\n",
       "menu-holdback: the battleground switch indented under the dungeon one",
       expect=PAGE, script=S)

mutate(LAYOUT,
       "\t\t\t\t{ key = \"quiet.now\", items = { \"when.rightNowPlaces\" } },\n",
       "\t\t\t\t{ key = \"quiet.now\", items = {} },\n",
       "menu-holdback: no Right now line over the page",
       expect=PAGE, script=S)

# The target and focus switch with nothing to widen, or gone with a rule on.
mutate("Options/Who.lua",
       "\t\t\t\t\treturn F().quietInTowns ~= true and F().quietInInstances ~= true\n"
       "\t\t\t\t\t\tand ns.db.profile.battle.team ~= false\n",
       "\t\t\t\t\treturn false\n",
       "menu-holdback: the target and focus switch drawn with nothing held back",
       expect=POINTED, script=S)

mutate("Options/Who.lua",
       "\t\t\t\t\t\tand ns.db.profile.battle.team ~= false\n",
       "",
       "menu-holdback: the target and focus switch gone with the team not offered",
       expect=POINTED, script=S)

mutate(LAYOUT,
       "\t\t[\"who.quietTargets\"] = \"who.quietInTowns\",\n",
       "",
       "menu-holdback: search loses the target and focus switch",
       expect=POINTED, script=S)

# The fight's link.
mutate("Options/When.lua",
       ":format(P().hideInFight == true and L[\"On\"] or L[\"Off\"])",
       ":format(L[\"Off\"])",
       "menu-holdback: the fight's link always says Off",
       expect=FIGHT, script=S)

mutate("Options/When.lua",
       "func = function() ns.WindowUI.Choose({ path = \"appearance.hideInFight\" }) end,\n",
       "func = function() ns.WindowUI.ShowPage(\"combat\") end,\n",
       "menu-holdback: the fight's link opens the page and not the switch",
       expect=FIGHT, script=S)

# One choice over two settings.
mutate("Options/Say.lua",
       "\t\t\t\t\tif P().thankNotInGroup == true then return \"group\" end\n",
       "",
       "menu-holdback: no thanks in a group reads as Always",
       expect=GROUPED, script=S)

mutate("Options/Say.lua",
       "\t\t\t\t\tP().thankNotInGroup = v == \"group\"\n",
       "\t\t\t\t\tif v == \"group\" then P().thankNotInGroup = true end\n",
       "menu-holdback: no way back from no thanks in a group",
       expect=GROUPED, script=S)

mutate("Options/Say.lua",
       "\t\t\t\twidth = \"full\",\n\t\t\t\tdisabled = thanksOff,\n"
       "\t\t\t\tget = function() return ns.db.profile.battle.thank == true end,\n",
       "\t\t\t\twidth = \"full\",\n"
       "\t\t\t\tget = function() return ns.db.profile.battle.thank == true end,\n",
       "menu-holdback: the battleground's thanks live with nobody thanked",
       expect=GROUPED, script=S)

mutate(LAYOUT,
       "\t\t\t.. \" \" .. L[\"Don't thank anybody while I'm in a party or a raid\"],\n",
       "\t\t,\n",
       "menu-holdback: the old switch's words find nothing",
       expect=GROUPED, script=S)

# A class with no prompt.
mutate("Options/Who.lua",
       "\tAskAlone(who.args, noPrompt)\n",
       "",
       "menu-holdback: a rogue shown the rest of Buffs I give",
       expect=ROGUE, script=S)

mutate("Options/Who.lua",
       "\t\tif (not key:find(\"^ask\") or key == \"asked\") and not key:find(\"^beastCompanion\") and not key:find(\"^ownSpell\")\n"
       "\t\t\tand not key:find(\"^courtesy\") and key ~= \"servicesAsked\" and key ~= \"servicesNone\" then\n",
       "\t\tif key then\n",
       "menu-holdback: asking hidden from a rogue",
       expect=ROGUE, script=S)

mutate("Options/Say.lua",
       "THANKS_ONLY.battleThank = true\n",
       "",
       "menu-holdback: the battleground's thanks hidden from a rogue",
       expect=ROGUE, script=S)

mutate(LAYOUT,
       "\t\t\t\t\t{ \"who.askNow\", buttons = true },\n",
       "\t\t\t\t\t{ \"who.askNow\", indent = true },\n",
       "menu-holdback: the one-minute ask indented under the switch it does not need",
       expect=ROGUE, script=S)

# The reminders' places.
mutate("Modules/MyBuffs/Layout.lua",
       "\t\t\t\t\t{ \"when.battleItems\", indent = true },\n",
       "\t\t\t\t\t\"when.battleItems\",\n",
       "menu-holdback: the battleground's consumables drawn with consumables held nowhere",
       expect=OWN, script=S)

mutate("Modules/MyBuffs/Options.lua",
       ":format(\"|cffffd100\" .. L[\"Remind me of my own buffs in cities and inns\"] .. \"|r\"),\n",
       ":format(\"|cffffd100\" .. L[\"Myself\"] .. \"|r\"),\n",
       "menu-holdback: the note on adding a spell names another switch than the cities' own",
       expect=OWN, script=S)

# The words players type for the battleground switches.
for path, old in (
    ("when.battleTeam", "\t\t[\"when.battleTeam\"] = L[\"dungeon instance raid bg battleground arena pvp\"],\n"),
    ("who.quietInInstances", "\t\t\t.. \" \" .. L[\"dungeon instance raid bg battleground arena pvp\"],\n"),
    ("when.battleSpeak", "\t\t[\"when.battleSpeak\"] = L[\"say whisper party raid yell emote talk speak\"],\n"),
):
    mutate(LAYOUT, old, "\t\t,\n" if old.startswith("\t\t\t") else "",
           "menu-holdback: search has no words for " + path,
           expect=SEARCH, script=S)
