# Mutations for the Achievements page, its notice and the pinned goals on screen:
# tests/scenarios/third-ach-page.lua, where each fault of the pass of 22 December
# 2026 has its scenario.
#
# Run by tests/selftest.py with mutate() in scenario scope. Each puts one fault
# back and names the scenario that objects.

DIR = "Modules/Achievements/"
MAIN, RULES, BANNER = DIR + "Achievements.lua", DIR + "Rules.lua", DIR + "Banner.lua"
BOARD, STANDING = DIR + "Board.lua", DIR + "Standing.lua"
ART, PLACE, STRIP = DIR + "Art.lua", DIR + "Place.lua", DIR + "Strip.lua"
T = "third-ach-page: "


def _t(file, old, new, label, expect):
    mutate(file, old, new, T + label, expect=T + expect, script="runscenarios.py")


# ------------------------------------------------ the board
_t(BOARD, "one.who or A.ClassName(one.class)", "one.who or one.class", "a card shouts WARRIOR",
   "a card names another character of no known name by its class in words")
_PINNED = "Pinned says nothing is pinned only where nothing is"
_t(BOARD, 'filter == "pinned" and #A.Pinned(A.State()) == 0 then', 'filter == "pinned" then',
   "a pin of another kind is told as none", _PINNED)
_OTHERS = "nothing matches is not said over the cards of others that match"
_t(BOARD, "row.listed == 0 and not (A.session.others and row.othersCount > 0)", "row.listed == 0",
   "nothing matches stands over what does", _OTHERS)
_t(BOARD, "not (A.session.others and row.othersCount > 0)", "not A.session.others",
   "an empty board says nothing once the others were asked for", _OTHERS)
_GOTO = "a goal gone to empties the search box with the search, and gives the keyboard back"
_t(BOARD, "\t\trow.search:ClearFocus()\n\t\tif row.search:GetText()", "\t\tif row.search:GetText()",
   "a goal clicked leaves the keyboard in the search", _GOTO)
_t(BOARD, "\t\tif row.search:GetText() ~= A.session.search then row.search:SetText(A.session.search) end\n\tend\n",
   "\t\trow.search:SetText(\"\")\n\tend\n", "a search that finds the card is wiped from its box", _GOTO)
_t("Core.lua", "\tns.Guard(\"keyboard at fight start\", ns.LetGoOfKeyboard)\n", "",
   "a fight's keys go on into Search achievements",
   "a fight that starts gives back the keyboard from Search achievements")
_t(ART, "\t\ttipId = tipId + 1\n\t\tGameTooltip:Hide()\n\tend) end", "\t\ttipId = tipId + 1\n\tend) end",
   "the star says to pin what it just pinned", "a press on the star puts away the words that say what it did")

# ------------------------------------------------ the pins
_AWAY = "a pin whose module is off is kept while others are pinned, and comes back with it"
_t(MAIN, "and (IsPinned(st, one) or not Open(st, one)) then", "and IsPinned(st, one) then",
   "a pin out of reach is lost to another's click", _AWAY)
_t(MAIN, "and (IsPinned(st, one) or not Open(st, one)) then", "then",
   "a pin let go of waits behind the three", _AWAY)
_t(MAIN, "\twhile #out > PINS do table.remove(out, 1) end\n", "", "a module that comes back makes a fourth line", _AWAY)
_t(MAIN, "and one ~= oldest and TierOf(st, one) < #one.goals\n", "and one ~= oldest\n",
   "a complete one is kept among the pins", _AWAY)
_GROW = "the pinned goals grow downward from where they were put"
_t(STRIP, "\thangs = true,\n", "", "the pinned goals grow from their middle", _GROW)
_t(PLACE, "Round(y + p.frame():GetHeight() / 2)", "Round(y)", "the pinned goals drop by half their height at a move", _GROW)
_NOTE = "the pinned goals switched on with nothing pinned say so under the switch"
_t(MAIN, "return not Database().strip.shown or #Pinned(State()) > 0 end", "return true end",
   "the switch shows nothing and says nothing", _NOTE)
_t(MAIN, "return not Database().strip.shown or #Pinned(State()) > 0 end", "return #Pinned(State()) > 0 end",
   "the note stands under a switch that is off", _NOTE)
_t(MAIN, "return not Database().strip.shown or #Pinned(State()) > 0 end", "return not Database().strip.shown end",
   "nothing is pinned, it says with a goal pinned", _NOTE)
_t(STRIP, '\tif emptied then api:Guard("achievements repaint", ns.RefreshOptionsDisplay) end\n', "",
   "the last pin goes and the page in view does not say so",
   "the last pin gone while the switch is in view says so under it at once")

# ------------------------------------------------ the notice
_t(MAIN, '\t\tUI.ShowSub("achievements", "achievements.board")\n', "", "a new rank opens the settings",
   "a click on a notice of no one goal opens the page at where you stand")
_SEVERAL = "one cast that reaches several goals tells what all of them are worth"
_t(BANNER, "A.PointsOf(def, from or tier - 1)", "A.PointsOf(def, tier - 1)", "two goals at once tell the points of one", _SEVERAL)
_t(RULES, "A.Announce(def, tier, before) end", "A.Announce(def, tier) end", "the notice is not told where the count stood", _SEVERAL)

# ------------------------------------------------ where you stand
_SHARED = "a record shared by a class is no character of its own once one has copied it"
_t(RULES, "\t\tif type(st) == \"table\" and type(st.earned) == \"table\" and not copied then\n",
   "\t\tif type(st) == \"table\" and type(st.earned) == \"table\" then\n", "a copied record is a second character", _SHARED)
_t(RULES, 'key:find("^local:") and own[key:match("[^:]+$")]', 'key:find("^local:")',
   "a record nobody copied is left out", _SHARED)
_t(RULES, 'local copied = st ~= mine and key:find("^local:")', 'local copied = key:find("^local:")',
   "a character with no name known is not among its own", _SHARED)
_BAR = "the rank bar writes its thousands as the rest of the page does"
_t(STANDING, "format(Art.Num(points), Art.Num(nextRank.at), nextRank.name)", "format(points, nextRank.at, nextRank.name)",
   "1190 / 2450 points", _BAR)
_t(STANDING, "format(Art.Num(points), Art.Num(beyond))", "format(points, beyond)", "3500 points, 1200 past", _BAR)
_t(STANDING, 'L["%s points, the highest rank"]:format(Art.Num(points))', 'L["%s points, the highest rank"]:format(points)',
   "2300 points, the highest rank", _BAR)
_t(STANDING, "\t\tfor _, b in ipairs(row.seals) do b:Hide() end\n\t\treturn\n", "\t\treturn\n",
   "a seal floats over Earned lately", "the season seals go with the weekly goals, straight from the settings")
