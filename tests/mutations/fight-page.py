# The Fight page (Modules/Combat/FightPage.lua, TryIt.lua and Options.lua;
# tests/scenarios/fight-page.lua): every fault put back has to be caught by the scenario
# that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "fight-page: "
DRAWN = "Modules/Combat/FightPage.lua"
OPTIONS = "Modules/Combat/Options.lua"
ROW = "Modules/Combat/Groups.lua"
TRY = "Modules/Combat/TryIt.lua"
PAGE = "Options/Window/WindowPage.lua"

WHOLE = P + "the cards take the whole width under a head of their own"
SWITCH = P + "the module turned off, its own switch and reload take the place of the cards"
mutate("Modules/Combat/Options.lua",
       "\t\t\tns.db.profile.moments.cardsOff = value ~= true\n",
       "",
       P + "a switch of the page does nothing",
       expect=P + "the switch at the top turns off the cards and nothing else", script=S)

TILE = P + "a tile is its action's switch, its box the health it waits for"
mutate(DRAWN,
       "\tW.Apply(tile, not (Bind().Value(tile.item) == true))\n",
       "",
       P + "a click on a tile does nothing",
       expect=TILE, script=S)
mutate(OPTIONS,
       "\t\t\t\tm[field][row.key] = tonumber(value)\n",
       "\t\t\t\tm.health = tonumber(value)\n",
       P + "one action's limit is every action's",
       expect=TILE, script=S)
mutate(DRAWN,
       "\treturn out, later, never\n",
       "\ttable.sort(out, function(a, b) return Bind().Value(a.item) and not Bind().Value(b.item) end)\n\treturn out, later, never\n",
       P + "a tile moves as it is switched",
       expect=TILE, script=S)
mutate(DRAWN,
       "\tscreen:SetScript(\"OnClick\", CloseOver)\n",
       "",
       P + "the panel of a limit cannot be closed beside it",
       expect=TILE, script=S)

DRAG = P + "the cards of a group are dragged into another order"
mutate("Modules/Combat/FightStage.lua",
       "\tGroups.Reorder(st.keys)\n",
       "",
       P + "a card dropped goes back",
       expect=DRAG, script=S)
mutate(ROW,
       "\t\t\t\tif mine[key] then\n",
       "\t\t\t\tif true then\n",
       P + "a drag forgets the cards this character does not know",
       expect=DRAG, script=S)
mutate("Modules/Combat/FightStage.lua",
       "\tif not Orders(b) then return end\n\tGameTooltip:Hide()\n",
       "\tGameTooltip:Hide()\n",
       P + "a card is picked up in a fight",
       expect=DRAG, script=S)
ARROWS = P + "without a drag, a card clicked is moved by the two arrows"
mutate(OPTIONS,
       "\t\t\t\tchosen = keys[at]\n",
       "",
       P + "the second step moves another card",
       expect=ARROWS, script=S)
mutate("Modules/Combat/FightStage.lua",
       "\t\tif st.picked then st.pick(b.key) end\n",
       "",
       P + "the arrows move the first card, whichever was clicked",
       expect=ARROWS, script=S)

SCREEN = P + "the small screen follows the places, the size and the move, and Move and Try it do what they say"
mutate(DRAWN,
       "function() if not W.Off(row.place) then W.Apply(row.place, key) end end",
       "function() end",
       P + "a usual place cannot be chosen",
       expect=SCREEN, script=S)
mutate("Modules/Combat/FightStage.lua",
       "local gx, gy = st.w / 2 + p.x * st.share,",
       "local gx, gy = st.w / 2 + (p.place and p.x or 0) * st.share,",
       P + "a row that was moved is not on the small screen",
       expect=SCREEN, script=S)

SHOW = P + "Try it shows the cards calm, one, three and pressed"
mutate(TRY,
       "\tif back then ns.CloseOptions() end\n",
       "",
       P + "the window stays over the cards tried",
       expect=SHOW, script=S)
mutate(TRY,
       "\t\tif over then return over() end\n\t\treturn Try.Stop()\n",
       "\t\treturn\n",
       P + "Try it never ends",
       expect=SHOW, script=S)
mutate(TRY,
       "table.insert(_G.UISpecialFrames, \"MannersTryCards\")",
       "local _ = nil",
       P + "Escape does not end Try it",
       expect=SHOW, script=S)
mutate(TRY,
       "\tframe:SetScript(\"OnEvent\", function()\n\t\tback = false\n",
       "\tframe:SetScript(\"OnEvent\", function()\n",
       P + "the window opens over the start of a fight",
       expect=SHOW, script=S)

mutate(DRAWN,
       "\t\t\t\tns.Guard(\"options card frame\", W.Apply, part, self.key)\n",
       "",
       P + "a frame clicked is not worn",
       expect=P + "the frames are chosen by their pictures", script=S)
mutate(DRAWN,
       "\t\tfor _, entry in ipairs(later) do Show(entry, true) end\n",
       "",
       P + "nothing says what is still to be learned",
       expect=P + "what is still to be learned stands after the others", script=S)
FITS = P + "sixteen tiles stand on the page without scrolling"
mutate(DRAWN,
       "local lines = math.max(1, math.ceil(#row.shown / cols))\n\t\tlocal high",
       "local lines = math.max(1, #row.shown)\n\t\tlocal high",
       P + "the tiles stand in one column, and leave the page",
       expect='fight-page: the cards to pick stand in columns, level with each other, and what comes next right under them', script=S)
mutate("Options/Window/WindowSearch.lua",
       "row.Flash(row, ref.path) end",
       "row.Flash(row) end",
       P + "a search lights the whole page up",
       expect=P + "the search lands on the tile it found", script=S)
mutate(DRAWN,
       "\t\t\tif settings then settings.news = nil end\n",
       "",
       P + "the news of the row is said every time",
       expect=P + "the news of the one row is said on the first visit alone", script=S)
RESET = P + "seven cards are not a changed size, and the reset puts back the order with the switches"
mutate(PAGE,
       "function()\n\t\tfor _, g in ipairs(Profile().moments.groups or {}) do\n",
       "function()\n\t\tif true then return true end\n\t\tfor _, g in ipairs(Profile().moments.groups or {}) do\n",
       P + "What I changed lists a size nobody chose",
       expect=RESET, script=S)
mutate("Options/Advanced.lua",
       "\t\tdefault, into, name = default[inner], into[inner], own\n",
       "",
       P + "the reset leaves everything about the row",
       expect=RESET, script=S)

# ------------------------------------------------ the switch over the page
SWITCHED = P + "the switch at the top turns off the cards and nothing else"
MOMENTS = "Modules/Combat/Moments.lua"
SENSE = "Modules/Combat/MomentsCard.lua"
mutate(MOMENTS,
       " and db.enabled == true and switches.cardsOff ~= true\n",
       " and db.enabled == true\n",
       P + "off, the cards go on lighting",
       expect=SWITCHED, script=S)
mutate(MOMENTS,
       "if (Active() and db.enabled == true and not off) ~= ",
       "if (Active() and db.enabled == true) ~= ",
       P + "off, every scan reads the cards again",
       expect=SWITCHED, script=S)
mutate(OPTIONS,
       "if InCombatLockdown() or CardsOff() then return true end",
       "if InCombatLockdown() then return true end",
       P + "off, Try it has cards to show",
       expect=SWITCHED, script=S)

# ------------------------------------------------ the tiles
WHEN = P + "every tile says when its card lights"
mutate(MOMENTS,
       "local HIDDEN = { partylowhealth",
       "local HIDDEN = { schoolhit = true, partylowhealth",
       P + "a ward is grey where a hit's school is plain",
       expect=WHEN, script=S)
mutate(MOMENTS,
       "\tif caps.secretRestrictions ~= true then return true end\n\tfor _, need",
       "\tfor _, need",
       P + "Dispel Magic is grey where every buff is read",
       expect=WHEN, script=S)
mutate(SENSE,
       "return ns.caps.secretRestrictions == true and L[\"Stunned\"] or L[\"Stunned or rooted\"]",
       "return L[\"Stunned or rooted\"]",
       P + "Blink promises a root where none is told",
       expect=WHEN, script=S)
mutate(OPTIONS,
       "\t\t\tif ns.Moments.CanLight(row) then\n\t\t\t\tn = n + 1\n",
       "\t\t\tif true then\n\t\t\t\tn = n + 1\n",
       P + "a card that can never light is counted",
       expect=WHEN, script=S)

# ------------------------------------------------ the pictures
FOLLOW = P + "the picture follows the size at every step"
mutate("Modules/Combat/FightStage.lua",
       "\tb:SetSize(at.cell, at.cell)\n",
       "\tb:SetSize(40, 40)\n",
       P + "the row is drawn at one size",
       expect=FOLLOW, script=S)
mutate("Modules/Combat/FightStage.lua",
       "\t\t\twhole = whole and g.r - g.l",
       "\t\t\twhole = true or g.r - g.l",
       P + "a row too big for the panel runs out of it",
       expect=FOLLOW, script=S)

# ------------------------------------------------ the offer, and the order until the player's
OFFER = P + "somebody with no card on is offered a few"
mutate(OPTIONS,
       "\t\t\tstarted = on and keys or nil\n",
       "",
       P + "what was started cannot be taken back",
       expect=OFFER, script=S)
mutate(DRAWN,
       "\t\t\tMoments.KeepStart()\n",
       "",
       P + "the way back stays after the page was left",
       expect=OFFER, script=S)
mutate(MOMENTS,
       "\treturn #out > 1 and out or {}\n",
       "\treturn #out > 1 and out or { ns.MOMENT_STARTERS[caps.class][1] }\n",
       P + "somebody with nothing learned is offered cards",
       expect=OFFER, script=S)
URGENT = P + "the most urgent card stands first until the player has put them in an order"
mutate(ROW,
       "or not g.place or Groups.Look().ordered then return end",
       "or not g.place then return end",
       P + "the player's own order is sorted away",
       expect=URGENT, script=S)
mutate(ROW,
       "\t\t\tg.keys[k] = sorted[n].row.key\n",
       "",
       P + "the cards stand as they were clicked",
       expect=URGENT, script=S)

# ------------------------------------------------ what a card did
TOLD = P + "a tile says how often its card was lit"
mutate(MOMENTS,
       "\t\tslot.seen.lit = slot.seen.lit + 1\n",
       "",
       P + "a lit card is not counted",
       expect=TOLD, script=S)
mutate(MOMENTS,
       "slot.seen.why[why or \"\"] = true end\n",
       "slot.seen.why = { [why or \"\"] = true } end\n",
       P + "only the last reason is remembered",
       expect=TOLD, script=S)
mutate(MOMENTS,
       "\tif not (s and s.fought) then return nil end\n",
       "\tif not s then return nil end\n",
       P + "a card says it was not lit before any fight",
       expect=TOLD, script=S)
mutate(MOMENTS,
       "\t\tslot.seen.game = true\n",
       "",
       P + "a card the game decides gives a number",
       expect=TOLD, script=S)

# ------------------------------------------------ its place, one limit for all, the buttons
OWN = P + "the player's own place is kept while a usual one is chosen"
mutate(ROW,
       "\t\tif g.x then g.own = { x = g.x, y = g.y, upright = g.upright } end\n",
       "\t\tg.own = g.x and { x = g.x, y = g.y, upright = g.upright } or nil\n",
       P + "a second usual place forgets the player's own",
       expect=OWN, script=S)
ALIKE = P + "one press gives a limit to every card that waits for the same thing"
mutate(DRAWN,
       "if theirs and mine.same and theirs.same == mine.same then",
       "if theirs then",
       P + "one limit is given to cards that wait for something else",
       expect=ALIKE, script=S)

# ------------------------------------------------ groups
ROUND = P + "groups are drawn where they stand"
mutate(OPTIONS,
       "\t\tif one then return ns.Guard(what, change, one) end\n",
       "",
       P + "a size for one group is every group's",
       expect=ROUND, script=S)
mutate(OPTIONS,
       "\t\tfor i = 1, #Groups.List() do ns.Guard(what, change, i) end\n",
       "\t\tns.Guard(what, change, 1)\n",
       P + "with none chosen only the first group is set",
       expect=P + "with none of the groups chosen their sizes go up and down together", script=S)
mutate("Modules/Combat/FightStage.lua",
       "local gx, gy = st.w / 2 + p.x * st.share,",
       "local gx, gy = st.w / 2,",
       P + "every group is drawn in the middle",
       expect=ROUND, script=S)
mutate(ROW,
       "learned[key] or waits or card and card.applies()) then",
       "learned[key] or waits) then",
       P + "the cure is missing from the page's row",
       expect=P + "the cure and the others that are no action stand on the small screen", script=S)
mutate("Modules/Combat/MomentsData.lua",
       "\"counterspell\", \"iceblock\",",
       "\"counterspel\", \"iceblock\",",
       P + "a card is offered that no client has",
       expect="which is no fight card of any client", script="validate.py")

TOGETHER = P + "with none of the groups chosen their sizes go up and down together, and what differs is not evened out"
mutate(OPTIONS, "if Groups.Count() > 1 and not Groups.Chosen() then return ns.Guard(\"combat row size\", Groups.Spread, value) end\n", "\n",
       P + "one size evens out every group", expect=TOGETHER, script=S)
mutate(ROW, "local done = Scaled(pulled, size / pulled.low)\n", "pulled = { base = Groups.Copy(), low = low, high = high }\n\tlocal done = Scaled(pulled, size / low)\n", P + "a size pulled out and back has evened them out", expect=TOGETHER, script=S)
mutate(OPTIONS, "disabled = function() return InCombatLockdown() or Differ(GapOf) end", "disabled = function() return InCombatLockdown() end",
       P + "one gap evens out every group", expect=TOGETHER, script=S)
mutate(OPTIONS, "return n > 0 and Groups.Lines(n)[1] or Groups.ONE_LINE\n", "return Groups.Lines(n)[1]\n",
       P + "with no card on a line holds none", expect=TOGETHER, script=S)
mutate(DRAWN, 'row.size.box:SetText(low .. "-" .. high) end\n', "end\n", P + "nothing says the sizes differ", expect=TOGETHER, script=S)
BACK = P + "One row and Tidy up can be taken back until the page is left"
mutate(OPTIONS, "if change() then kept = before end end)", "change() end)", P + "One row on the page cannot be taken back", expect=BACK, script=S)
mutate(DRAWN, "\t\t\tMoments.KeepPlaces()\n", "", P + "it is offered for ever", expect=BACK, script=S)

# ------------------------------------------------ the small screen
STAGE = "Modules/Combat/FightStage.lua"
SIZES = P + "the picture follows the size at every step"
CLEAR = P + "groups are drawn where they stand"
for _file, _old, _new, _what, _expect in (
    (STAGE, "high = st.high, least = LEAST, spread = 120,", "high = st.high, least = st.high,",
     "a word with no room is left out of the picture", SIZES),
    (DRAWN, "\t\tst.worded = look ~= nil and look.words == true\n", "\t\tst.worded = true\n",
     "the picture has words with the switch beside it off", SIZES),
    (STAGE, "if i < j and not Apart(a, b, 4) and RealApart(Groups.placed[i], Groups.placed[j]) then clear = false end", "",
     "two groups lie over each other on the small screen", CLEAR),
    (STAGE, "\tout.y = math.max(EDGE - out.t, math.min(st.h - EDGE - out.b, gy))\n", "\tout.y = gy\n",
     "a group at the edge is cut by the picture", P + "groups at the edge slide in"),
    (STAGE, "\t\tif on then g.line:Tint(T.white, g.i == chosen and 0.95 or 0.4) end\n\t\tst.groups[i] = g\n",
     "\t\tg.line:SetShown(true)\n\t\tst.groups[i] = g\n", "the line is round every group", CLEAR),
    (STAGE, "\tif Groups.Count() > 1 and Groups.Chosen() ~= b.group then\n\t\tst.picked = nil\n", "\tif false then\n\t\tst.picked = nil\n",
     "a click on a card does not choose its group", CLEAR),
    (STAGE, "b.glow:SetShown((on or key == st.first) and not st.resting)", "b.glow:SetShown(key == st.first and not st.resting)",
     "the pointer on Try it lights nothing", SCREEN),
    ("Options/Window/Widgets.lua", "\tif (not row.parentRow or row.ruled) and not W.Off(row) then\n", "\tif not row.parentRow and not W.Off(row) then\n",
     "a changed setting beside the small screen has no ribbon", P + "the frames are chosen by their pictures"),
    ("Modules/Combat/Options.lua", "layout.modules.combat.part = true", "layout.modules.combat.part = nil",
     "Fight has two switches over it", P + "the small screen leads the page"),
):
    mutate(_file, _old, _new, P + _what, expect=_expect, script=S)
