# Mutations for the Achievements page: tests/scenarios/achievements-page.lua
# (Modules/Achievements: Achievements.lua's model and choices, Standing.lua,
# Board.lua, Records.lua and Art.lua), and the textures it draws with
# (tests/validate.py).
#
# Run by tests/selftest.py with mutate() in scenario scope. Each puts one rule
# back and names the scenario that objects.

S = "runscenarios.py"
P = "achievements-page: "
DIR = "Modules/Achievements/"
MAIN = DIR + "Achievements.lua"
RULES = DIR + "Rules.lua"
STANDING = DIR + "Standing.lua"
BOARD = DIR + "Board.lua"
RECORDS = DIR + "Records.lua"
ART = DIR + "Art.lua"

TABS = P + "four tabs, where you stand in full over the board, in short over two and not over the settings"
STAND = P + "the rank, its bar in words, the ladder and the figures"
NEXT = P + "Next up holds the pins first, three at most, then what is closest"
GOTO = P + "a goal in the header opens the board at its card and lights it once"
LATELY = P + "Earned lately dates each one, and marks what is new until the page was looked at"
CHIPS = P + "a chip for each kind with how many are complete, and Show all gets out of an empty list"
CARDS = P + "a card shows its goals as pips, what the next is worth and the day of the last"
HIDDEN = P + "a hidden moment is a covered shield with its hint, in every order and choice"
SEARCH = P + "the search box finds a card by its words, a hidden one by its hint alone"
SORT = P + "Sort by is the window's dropdown and the order is kept"
OVERLAP = P + "Not started and In progress do not overlap"
OTHERS = P + "what this class cannot earn is counted under the board, and shown when asked"
UNDO = P + "what a notification brings is drawn once there is one, and clearing can be undone once"
JOURNAL = P + "the journal has every goal and rank, newest first, a month at a time"
STATS = P + "the statistics tell all, the last seven days and the best day, by kind"
REGULARS = P + "Your regulars are the five you return to on the most days, kept on this computer"
PAINT = P + "a count paints the window only while Achievements is the page it shows"


def _p(file, old, new, label, expect):
    mutate(file, old, new, P + label, expect=expect, script=S)


# ------------------------------------------------------------------ the tabs
_p(MAIN, "\t\t\t{ \"achievements.achievementTest\", buttons = true },\n", "",
   "the example button is on no tab", TABS)
_p(MAIN, "	noAll = true,\n", "",
   "Achievements has an All tab", TABS)
_p(MAIN, '		{ "achievements.journal", title = L["Journal"] },\n', "",
   "the journal has no tab of its own", TABS)

_p(STANDING, "row.short = (Tab() or BOARD_TAB) ~= BOARD_TAB", "row.short = false",
   "where you stand takes half of every tab", TABS)
_p(MAIN, "\t\thidden = function() return A.OverSettings ~= nil and A.OverSettings() end }", "\t\t}",
   "where you stand is over the settings", TABS)

# ------------------------------------------------------------ where you stand
_p(STANDING, 'L["%s / %s points to %s"]:format(Art.Num(points), Art.Num(nextRank.at), nextRank.name)',
   'L["%s / %s points to %s"]:format(Art.Num(points), Art.Num(points), nextRank.name)',
   "the rank bar names the wrong goal", STAND)
_p(STANDING, "row.rankBar.share = points / math.max(1, nextRank.at)",
   "row.rankBar.share = (points - rank.at) / math.max(1, nextRank.at - rank.at)",
   "the rank bar is not as full as its words say", STAND)
_p(RULES, "if out.points >= step.at then out.rank = i end",
   "if out.points > step.at then out.rank = i end",
   "the ladder lags a step behind", STAND)
_p(STANDING, "step.crest:SetDesaturated(not step.reached)", "step.crest:SetDesaturated(false)",
   "the ranks to come are drawn as if reached", STAND)
_p(STANDING, "row.laddered = size >= STEP_MIN", "row.laddered = true",
   "twelve crests are cramped into a narrow page", STAND)
_p(STANDING, "\t\tlocal beyond = points - rank.at\n", "\t\tlocal beyond = 0\n",
   "past the highest rank the points go nowhere", STAND)

_p(MAIN, "\tlocal out = Pinned(st)\n", "\tlocal out = {}\n",
   "a pin does not lead Next up", NEXT)
_p(MAIN, "#pins >= PINS and pins[1] or nil", "#pins >= PINS and pins[PINS] or nil",
   "a fourth pin is thrown away", NEXT)
_p(MAIN, "if def and Open(st, def) then out[#out + 1] = def end", "if def then out[#out + 1] = def end",
   "a complete one keeps its pin", NEXT)
_p(MAIN, "return A.Listed(st, def) and not Secret(st, def) and TierOf(st, def) < #def.goals",
   "return A.Listed(st, def) and TierOf(st, def) < #def.goals",
   "Next up gives a hidden moment away", NEXT)
_p(STANDING, "\t\t\tb.star:SetShown(pinned)\n", "\t\t\tb.star:SetShown(true)\n",
   "everything in Next up looks pinned", NEXT)

_p(BOARD, '\t\tA.SetView("search", "")\n\t\tA.SetView("theme", "all")\n\t\tA.SetView("filter", "all")\n\tend\n\tlocal place',
   "\tend\n\tlocal place", "a goal in the header opens a board without its card", GOTO)
_p(BOARD, "\tUI.ScrollTo(place.y + card.top - 30)\n", "", "the page stays where it was, off the card", GOTO)
_p(BOARD, "\tif card.shineLeft <= 0 then\n", "\tif false then\n", "the card's edge stays lit", GOTO)

_p(STANDING, "if not row.since or row.frame:IsVisible() then return end", "if not row.since then return end",
   "a repaint takes the mark off what is new", LATELY)
_p(STANDING, "if A.Active() then A.State().seen = time() end", "", "what is new stays new for good", LATELY)

# ------------------------------------------------------------------ the board
_p(BOARD, "if A.TierOf(st, def) >= #def.goals then\n				done[def.theme]",
   "if A.TierOf(st, def) > #def.goals then\n				done[def.theme]",
   "a chip never counts a complete achievement", CHIPS)
_p(BOARD, '\tA.SetView("filter", "all")\n\tA.SetView("theme", "all")\n\tRepaint(row)', '\tRepaint(row)',
   "Show all does not show all", CHIPS)

_p(BOARD, '("+%d"):format(A.PointsOf(def, tier + 1) - got)', '("+%d"):format(A.PointsOf(def, #def.goals))',
   "a card never says what the next goal is worth", CARDS)
_p(BOARD, 'return (known and L["Goal %d on %s"] or L["Goal %d before %s"]):format(tier, day), T.hint',
   'return L["Goal %d on %s"]:format(tier, day), T.hint',
   "a goal of no known day is dated on one", CARDS)
_p(ART, "s.metal = tier > 0 and METALS[#def.goals - tier]", "s.metal = tier > 0 and METALS[3 - tier]",
   "a single goal reached is bronze", CARDS)
_p(MAIN, "return math.max(0, math.min(1, Value(st, def) / math.max(1, goal)))",
   "return math.max(0, math.min(1, (Value(st, def) - (def.goals[TierOf(st, def)] or 0)) / math.max(1, goal)))",
   "a card's bar is not as full as its count", CARDS)

_p(MAIN, "return def.hidden == true and TierOf(st, def) == 0", "return false",
   "a hidden moment gives itself away", HIDDEN)
_p(BOARD, "card.desc:SetText(card.secret and A.HintOf(st, def) or def.desc)", "card.desc:SetText(def.desc)",
   "a hidden moment says what to do for it", HIDDEN)
_p(ART, '\t\ts.metal = "Veiled"\n\t\ts.icon:Hide()\n', '\t\ts.metal = "Veiled"\n',
   "a hidden moment's icon is drawn over its cloth", HIDDEN)
_p(MAIN, "return not Secret(st, def) and TierOf(st, def) < #def.goals and Value(st, def) > 0",
   "return TierOf(st, def) < #def.goals and Value(st, def) > 0",
   "In progress says a hidden moment is near", HIDDEN)
_p(MAIN, "if ha ~= hb then return hb end", "if ha ~= hb and sort == 'name' then return hb end",
   "Closest says how near a hidden moment is", HIDDEN)

_p(MAIN, 'if Secret(st, def) then return L["A hidden moment"] .. "\\n" .. HintOf(st, def) .. "\\n" .. kind end', "",
   "a search finds a hidden moment by its name", SEARCH)
_p(MAIN, 'return Plain(SearchText(st, def)):find(Plain(session.search), 1, true) ~= nil',
   'return SearchText(st, def):find(session.search, 1, true) ~= nil',
   "a search minds its capitals", SEARCH)
_p(BOARD, 'if A.session.search ~= "" then return ClearSearch(row) end', "",
   "Clear search leaves the words", SEARCH)
_p(MAIN, 'layout.keywords["achievements.achievementSearch"] = SearchWords', "local _ = SearchWords",
   "Find a setting knows no achievement", SEARCH)

_p(MAIN, "set = function(_, value) SetView(\"sort\", value) end,", "set = function() end,",
   "Sort by changes nothing", SORT)
_p(MAIN, "if pa ~= pb then return pa > pb end", "", "Most points left sorts by kind", SORT)

_p(MAIN, "return TierOf(st, def) == 0 and (Value(st, def) == 0 or Secret(st, def))", "return TierOf(st, def) == 0",
   "Not started includes what is in progress", OVERLAP)

_p(MAIN, 'elseif not def.calling and db.filter == "all" then', 'elseif db.filter == "all" then',
   "every other class's own two are told as out of reach", OTHERS)
_p(BOARD, "\tif away then return NEEDS[def.gate] or \"\", T.hint end\n", "\tif away then return \"\", T.hint end\n",
   "one out of reach does not say what it needs", OTHERS)
_p(BOARD, "if A.session.others then", "if false then", "Show them shows nothing", OTHERS)

NONE = P + "a kind this character can earn nothing of has no chip, and the board shows them all instead"
_p(BOARD, "b.wanted = (total[b.value] or 0) > 0 or A.session.others", "b.wanted = true",
   "a rogue has chips that lead nowhere", NONE)
_p(MAIN, "if def.theme == kind and A.Listed(st, def) then return kind end", "if def.theme == kind then return kind end",
   "a rogue's board is empty for a kind a mage chose", NONE)
_p(MAIN, 'if kind == "all" or session.others then return kind end', 'if kind == "all" then return kind end',
   "Show them does not show the kind chosen", NONE)

FIRST = P + "the first screen of the board has a whole row of cards"
_p(MAIN, "	noHead = true,\n", "", "the page's title pushes the cards off the first screen", FIRST)
_p(STANDING, "local GOAL_H, GOAL_GAP, GOAL_SHIELD = 36, 4, 28", "local GOAL_H, GOAL_GAP, GOAL_SHIELD = 56, 8, 36",
   "where you stand pushes the cards off the first screen", FIRST)

# --------------------------------------------------------------- the settings
_p(MAIN, 'if metric ~= "medals" and value ~= 0 then return false end', "",
   "Undo is offered over new progress", UNDO)
_p(MAIN, 'if metric ~= "medals" and value ~= 0 then return false end', "return false",
   "a hello that counted nothing takes Undo away", UNDO)
_p(MAIN, "\t\thidden = Quiet,\n\t\tfunc = function() A.ShowExample() end,", "\t\tfunc = function() A.ShowExample() end,",
   "Show an example is there with nothing to show", UNDO)
_p(MAIN, "\t\thidden = NoBanner,\n\t\tget = function() return Database().banner.size end,", "\t\thidden = Quiet,\n\t\tget = function() return Database().banner.size end,",
   "a line in chat has a banner's size", UNDO)
_p(MAIN, 'layout.parents["achievements.achievement" .. key] = "achievements.achievementNotification"', "local _ = key",
   "a search for the sound finds nothing while there is no notification", UNDO)

# ------------------------------------------------- the journal, the statistics
_p(RECORDS, "for i = #st.log, 1, -1 do", "for i = 1, #st.log do", "the journal starts with the oldest", JOURNAL)
_p(RECORDS, "Art.DressShield(line.shield, def, st, false, math.min(entry.tier, #def.goals))",
   "Art.DressShield(line.shield, def, st)", "an old goal wears today's metal", JOURNAL)
_p(RECORDS, "if day:sub(1, 6) ~= last then", "if last == nil then", "every month is under the first", JOURNAL)
_p(RECORDS, "row.limit = row.limit + PAGE", "local _ = PAGE", "Show older shows nothing older", JOURNAL)
_p(RECORDS, "elseif at and ranks[entry.rank] then", "elseif false then", "a rank reached is not written down", JOURNAL)

_p(RULES, "if n and today - n >= 0 and today - n < WEEK_DAYS and type(added)", "if n and type(added)",
   "the last seven days are fourteen", STATS)
_p(RECORDS, "(value > 0 or needs == nil or A.BY_ID[needs].applies)", "true",
   "a mage is told of resurrections", STATS)
_p(RECORDS, "local cols = span >= TWO_COLUMNS and 2 or 1", "local cols = 1",
   "the ledger keeps one column however wide", STATS)

_p(RULES, 'if not name:find("%z") and type(kept)', "if type(kept)",
   "a resurrection's own count is a regular", REGULARS)
_p(RULES, "(tonumber(kept.n) or 0) >= 2", "(tonumber(kept.n) or 0) >= 1", "one day makes a regular", REGULARS)

_p(STANDING, "return shown ~= nil and shown.frame:IsVisible() == true", "return shown ~= nil",
   "a count paints every page of the window", PAINT)

# ---------------------------------------------------------------- the textures
mutate(ART, '"ShieldSilver", "ShieldBronze" }', '"ShieldSteel", "ShieldBronze" }',
       P + "a shield names a texture that does not ship",
       expect="names ShieldSteel", script="validate.py")
mutate("tools/make_achievement_textures.py", '"Rank11", "Rank12",', '"Rank11",',
       P + "a texture ships that nothing makes",
       expect="Rank12.tga, which tools/make_achievement_textures.py does not make", script="validate.py")
