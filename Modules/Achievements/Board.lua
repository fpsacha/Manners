-- Manners: Achievements -- the board: every achievement this character can earn
-- as a card, and what chooses which of them are shown.
--
--   * a chip for every kind, with its painted emblem and how many of it are
--     complete; what to show (All, Earned, In progress, Not started, Pinned), a
--     search box and Sort by;
--   * a card each: the icon in a shield whose metal says how far it got, the
--     name, what to do, its goals as pips (the ones reached lit), a bar to the
--     next goal with the count, what that goal is worth, the day the last one
--     was reached, its kind's emblem, the star that pins it and the spyglass that puts
--     it on screen. A hidden one not found yet is a covered shield with its hint,
--     the cloth warmer as it comes near. While the page tells of all characters, a
--     card says which of them got further;
--   * under them, how many more need something this character does not have, to
--     be shown in grey with what each would take.
--
-- What is drawn is set when the page is painted (Refresh) and placed when it is
-- laid out. The only thing that moves is the edge of a card gone to from the
-- page's header, for six tenths of a second.

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("achievements"), "Manners module API is missing")
local L = ns.L
local A = ns.Achievements
local W, Art = ns.WindowWidgets, A.Art
if not (W and W.KIND and Art) then return end
local T, KIND = W.Theme, W.KIND
local Num = Art.Num

local PAD, GAP = 12, 10
local SHIELD = 64
-- Three columns at most: past that the names get cut off.
local CARD_MIN, CARD_MAX_COLS = 330, 3
local BAR_H, PIP_H = 6, 20
local CHIP_H, CHIP_GAP, CHIP_MAX_COLS, CHIP_TEXT = 44, 6, 7, 38
local SHOW_H, FIELD_H, SEARCH_W = T.controlHead, T.controlHead, 180
local SHINE_SECONDS = 0.6

local CARD_FILL = { 0.110, 0.102, 0.086 }
local CARD_HIDDEN = { 0.098, 0.090, 0.075 }
local CARD_EDGE = T.rule
local CARD_DONE = { 0.722, 0.569, 0.247 }
local PIP_EDGE = { 0.353, 0.322, 0.267 }
local PIP_DONE = { 0.722, 0.569, 0.247 }

-- Only the board changed (a chip, the search, a pin): read and placed again.
local function Repaint(row)
	Art.Repaint()
	W.Relayout(row)
end

---------------------------------------------------------------------------
-- a card
---------------------------------------------------------------------------

-- What one that this character cannot earn would take, by its gate.
local NEEDS = {
	gift = L["Needs a buff to give others."],
	open = L["Needs a buff for anybody you meet."],
	pets = L["Needs a buff that lands on pets."],
	gifts = L["Needs two kinds of buff to give others."],
	wide = L["Needs a buff that reaches several people."],
	party = L["Needs a buff that reaches your whole group."],
	res = L["Needs a resurrection."],
	-- A module is named as the list on the window's left names it.
	cure = L["Needs a cure, and the module %s."]:format(L["In a fight"]),
	service = L["Needs a service to give, and the module %s."]:format(L["Services"]),
	kinds = L["Needs two kinds of service, and the module %s."]:format(L["Services"]),
	journey = L["Needs a portal or a summon, and the module %s."]:format(L["Services"]),
	people = L["Needs a buff or a service to give others."],
}

-- The day of a goal: its own, the last one it can have been, or nothing known.
local function DayOf(st, def, tier)
	local at, known = A.EarnedOn(st, def, tier)
	return at and Art.Dated(at) or nil, known
end

-- Every goal, what it is worth and when it was reached; and the switch it waits for,
-- where that is off.
local function CardTip(card)
	local def = card.def
	if not def or card.secret then return false end
	local st = A.State()
	local tier, progress = A.TierOf(st, def), A.Value(st, def)
	GameTooltip:AddLine(def.name .. "  \194\183  " .. A.THEME[def.theme].name, 1, 1, 1)
	for i, goal in ipairs(def.goals) do
		local done = i <= tier
		local worth = A.PointsOf(def, i) - A.PointsOf(def, i - 1)
		local words = L["%s / %s, worth %d points"]:format(Num(done and goal or math.min(progress, goal)), Num(goal), worth)
		if done then
			local day, known = DayOf(st, def, i)
			if day then words = words .. ", " .. (known and L["reached %s"] or L["reached before %s"]):format(day) end
		end
		local r, g, b = 0.82, 0.78, 0.71
		if done then r, g, b = 0.94, 0.78, 0.42 end
		GameTooltip:AddDoubleLine(#def.goals > 1 and L["Goal %d"]:format(i) or L["Goal"], words, r, g, b, r, g, b)
	end
	local waits = tier < #def.goals and not card.away and A.SwitchWords(def)
	if waits then GameTooltip:AddLine(waits, 1, 1, 1, true) end
end

local function EmblemTip(b)
	local theme = A.THEME[b.theme]
	if not theme then return false end
	GameTooltip:AddLine(theme.name, 1, 1, 1)
end

local function Pip(card)
	local p = CreateFrame("Frame", nil, card)
	p.wash = W.Solid(p, "BACKGROUND", 0, { 0.937, 0.776, 0.424, 0.10 })
	p.wash:SetAllPoints(p)
	p.edges = W.Border(p, PIP_EDGE)
	p.label = W.Text(p, T.fonts.disabledSmall, T.hint)
	p.label:SetPoint("CENTER", p, "CENTER", 0, 0)
	p.label:SetJustifyH("CENTER")
	return p
end

local function Card(row)
	local card = CreateFrame("Frame", nil, row.frame)
	card:EnableMouse(true)
	card.fill = W.Solid(card, "BACKGROUND", 0, CARD_FILL)
	card.fill:SetAllPoints(card)
	card.edges = W.Border(card, CARD_EDGE)
	card.shield = Art.Shield(card, SHIELD)
	card.shield:SetPoint("TOPLEFT", card, "TOPLEFT", PAD - 2, -PAD)
	card.title = W.Wrapping(W.Text(card, T.fonts.label, T.white))
	if card.title.SetMaxLines then card.title:SetMaxLines(2) end
	card.star = Art.Star(card, 16)
	card.star:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD + 5, -PAD + 4)
	card.track = Art.Track(card, 15)
	card.track:SetPoint("RIGHT", card.star, "LEFT", -1, 0)
	card.kind = CreateFrame("Frame", nil, card)
	card.kind:SetSize(20, 20)
	card.kind:EnableMouse(true)
	card.kind.emblem = card.kind:CreateTexture(nil, "ARTWORK")
	card.kind.emblem:SetAllPoints(card.kind)
	Art.Later(card.kind, EmblemTip)
	card.desc = W.Wrapping(W.Text(card, T.fonts.normalSmall, T.inkSoft))
	card.pips = { Pip(card), Pip(card), Pip(card) }
	card.bar = Art.Bar(card)
	card.bar:SetHeight(BAR_H)
	card.count = W.Text(card, T.fonts.disabledSmall, T.inkSoft)
	card.count:SetWordWrap(false)
	card.day = W.Wrapping(W.Text(card, T.fonts.disabledSmall, T.hint))
	card.worth = W.Text(card, T.fonts.normalSmall, T.hint)
	card.worth:SetJustifyH("RIGHT")
	card.worth:SetWordWrap(false)
	Art.Later(card, CardTip)
	return card
end

-- The line at a card's foot: who of your others got further, when the last goal
-- was reached, what it needs, or how warm a hidden one is.
local WARM = { L["Getting warm"], L["Nearly there"] }
local function FootOf(st, def, tier, away, other)
	if other then
		return (#def.goals > 1 and L["Goal %d by %s"]:format(other.tier, other.name) or L["Earned by %s"]:format(other.name)), T.ink
	end
	if away then return NEEDS[def.gate] or "", T.hint end
	if tier < 1 then return def.hidden and WARM[A.Warmth(st, def)] or "", T.inkSoft end
	local complete = tier >= #def.goals
	local day, known = DayOf(st, def, tier)
	if not day then return complete and L["Complete"] or "", T.green end
	if def.hidden then return (known and L["Found on %s"] or L["Found before %s"]):format(day), T.green end
	if complete then
		return (known and L["Completed on %s"] or L["Completed before %s"]):format(day), T.green
	end
	return (known and L["Goal %d on %s"] or L["Goal %d before %s"]):format(tier, day), T.hint
end

local function Dress(card, def, st, away, other)
	card.def, card.away = def, away
	local theme = A.THEME[def.theme]
	local tier, progress = A.TierOf(st, def), A.Value(st, def)
	local complete = tier >= #def.goals
	card.secret = A.Secret(st, def)
	Art.DressShield(card.shield, def, st, away)
	card.kind.theme = def.theme
	Art.Emblem(card.kind.emblem, theme)
	card.kind:SetAlpha(away and 0.55 or 1)
	card.title:SetText(card.secret and L["A hidden moment"] or def.name)
	if card.secret then A.SawHint(st, def) end
	card.desc:SetText(card.secret and A.HintOf(st, def) or def.desc)
	-- Not started: the name in secondary ink, as its icon is in grey.
	local started = tier > 0 or progress > 0
	W.TextColour(card.title, (started and not card.secret and not away) and T.white or T.inkSoft)
	W.TextColour(card.desc, away and T.hint or T.inkSoft)
	W.Colour(card.fill, card.secret and CARD_HIDDEN or CARD_FILL)
	W.BorderColour(card.edges, complete and CARD_DONE or CARD_EDGE)
	-- The goals as pips, the ones reached lit: for an achievement of several.
	local pipped = not card.secret and #def.goals > 1
	for i, pip in ipairs(card.pips) do
		local goal = pipped and def.goals[i] or nil
		pip.shown = goal ~= nil
		if goal then
			pip.reached = i <= tier
			pip.label:SetText(Num(goal))
			W.TextColour(pip.label, pip.reached and T.gold or T.hint)
			W.BorderColour(pip.edges, pip.reached and PIP_DONE or PIP_EDGE)
			pip.wash:SetShown(pip.reached)
			pip:SetSize(math.ceil(W.Measure(pip.label)) + 16, PIP_H)
		end
		pip:SetShown(pip.shown)
	end
	local nextGoal = def.goals[tier + 1]
	card.barShown = not card.secret and not away and nextGoal ~= nil
	card.bar:SetShown(card.barShown)
	card.count:SetText("")
	if card.barShown then
		card.bar.share = A.Closeness(st, def)
		W.Colour(card.bar.fill, Art.Rgb(theme.colour))
		card.count:SetText(L["%s / %s"]:format(Num(progress), Num(nextGoal)))
	end
	local foot, colour = FootOf(st, def, tier, away, other)
	card.day:SetText(foot)
	W.TextColour(card.day, colour)
	-- What the next goal brings; once complete, all that it brought.
	local got = A.PointsOf(def, tier)
	card.worth:SetText(complete and L["%d points"]:format(got) or ("+%d"):format(A.PointsOf(def, tier + 1) - got))
	W.TextColour(card.worth, complete and T.gold or T.inkSoft)
	local pinnable = not (card.secret or away or complete)
	card.star:SetShown(pinnable)
	Art.StarLook(card.star, pinnable and def or nil, pinnable and A.IsPinned(st, def))
	card.track:SetShown(pinnable)
	Art.TrackLook(card.track, pinnable and def or nil, pinnable and A.IsTracked(st, def))
end

-- Places what is in a card at a width; answers its height. The shield at the
-- left; beside it the name with its emblem and star at the right, what to do,
-- the goals with what the next is worth, the bar, and under it the count and
-- the day.
local function Fit(card, width)
	local x = PAD + SHIELD + 10
	local inner = width - x - PAD
	local right = card.star:IsShown() and 46 or 0
	card.kind:ClearAllPoints()
	card.kind:SetPoint("TOPRIGHT", card, "TOPRIGHT", -(PAD + right), -(PAD - 2))
	card.title:ClearAllPoints()
	card.title:SetPoint("TOPLEFT", card, "TOPLEFT", x, -PAD)
	card.title:SetWidth(math.max(1, inner - right - 20 - 8))
	local y = PAD + math.ceil(W.TextHeight(card.title)) + 4
	card.desc:ClearAllPoints()
	card.desc:SetPoint("TOPLEFT", card, "TOPLEFT", x, -y)
	card.desc:SetWidth(math.max(1, inner))
	y = y + math.ceil(W.TextHeight(card.desc)) + 8
	local px = x
	for _, pip in ipairs(card.pips) do
		if pip.shown then
			pip:ClearAllPoints()
			pip:SetPoint("TOPLEFT", card, "TOPLEFT", px, -y)
			px = px + pip:GetWidth() + 4
		end
	end
	local pipped = px > x
	local worthW = math.ceil(W.Measure(card.worth)) + 2
	card.worth:ClearAllPoints()
	card.worth:SetWidth(worthW)
	if pipped then
		-- What the next goal is worth stands by the goals.
		card.worth:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -(y + 4))
		y = y + PIP_H + 8
	end
	if card.barShown then
		card.bar:ClearAllPoints()
		card.bar:SetPoint("TOPLEFT", card, "TOPLEFT", x, -y)
		Art.BarWidth(card.bar, inner)
		y = y + BAR_H + 6
	end
	-- The foot: the count, then the day; with no goals above, the worth at its end.
	local footW = inner
	if not pipped then
		card.worth:SetPoint("TOPRIGHT", card, "TOPRIGHT", -PAD, -y)
		footW = footW - worthW - 8
	end
	local footX, footH = x, 0
	if card.barShown then
		local countW = math.ceil(W.Measure(card.count)) + 2
		card.count:ClearAllPoints()
		card.count:SetPoint("TOPLEFT", card, "TOPLEFT", x, -y)
		card.count:SetWidth(countW)
		footX, footW, footH = x + countW + 10, footW - countW - 10, math.ceil(W.TextHeight(card.count))
	end
	card.day:ClearAllPoints()
	card.day:SetPoint("TOPLEFT", card, "TOPLEFT", footX, -y)
	card.day:SetWidth(math.max(1, footW))
	card.day:SetJustifyH(card.barShown and pipped and "RIGHT" or "LEFT")
	footH = math.max(footH, math.ceil(W.TextHeight(card.day)), pipped and 0 or math.ceil(W.TextHeight(card.worth)))
	return math.max(y + footH + PAD, PAD * 2 + SHIELD)
end

---------------------------------------------------------------------------
-- what chooses the cards
---------------------------------------------------------------------------

local SHOW_WORDS = { all = L["All"], earned = L["Earned"], progress = L["In progress"],
	locked = L["Not started"], pinned = L["Pinned"] }
local SHOW_ORDER = { "all", "earned", "progress", "locked", "pinned" }

local function ChoiceClick(b)
	A.SetView(b.field, b.value)
	Repaint(b.row)
end

-- A kind's chip: the emblem at the left, the name over how many are complete.
local function Chip(row, value)
	local b = Art.Choice(row.frame, ChoiceClick)
	b.row, b.field, b.value = row, "theme", value
	b.emblem = b:CreateTexture(nil, "ARTWORK")
	b.emblem:SetSize(28, 28)
	b.emblem:SetPoint("LEFT", b, "LEFT", 5, 0)
	b.label:SetPoint("TOPLEFT", b, "TOPLEFT", CHIP_TEXT, -7)
	b.count = W.Text(b, T.fonts.disabledSmall, T.hint)
	b.count:SetWordWrap(false)
	b.count:SetPoint("TOPLEFT", b, "TOPLEFT", CHIP_TEXT, -23)
	return b
end

local function Typed(box, userInput)
	box.placeholder:SetShown((box:GetText() or "") == "" and not box:HasFocus())
	if not userInput then return end
	A.SetView("search", box:GetText() or "")
	Repaint(box.row)
end

local function ClearSearch(row)
	A.SetView("search", "")
	row.search:SetText("")
	Repaint(row)
end

local function SearchBox(row)
	local box = CreateFrame("EditBox", nil, row.frame)
	box.row = row
	box:EnableMouse(true)
	box:SetAutoFocus(false)
	W.SetFont(box, T.fonts.small)
	W.TextColour(box, T.ink)
	box:SetTextInsets(26, 7, 0, 0)
	box:SetMaxLetters(60)
	box.look = W.Field(box)
	box.glass = box:CreateTexture(nil, "ARTWORK")
	box.glass:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
	box.glass:SetSize(13, 13)
	box.glass:SetPoint("LEFT", box, "LEFT", 8, -1)
	W.Colour(box.glass, T.hint)
	box.placeholder = W.Text(box, T.fonts.small, T.hint)
	box.placeholder:SetWordWrap(false)
	box.placeholder:SetPoint("LEFT", box, "LEFT", 26, 0)
	box.placeholder:SetText(L["Search achievements"])
	box:SetScript("OnTextChanged", function(self, userInput) api:Guard("achievement search", Typed, self, userInput) end)
	box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
		api:Guard("achievement search", ClearSearch, self.row)
	end)
	local function focused(self)
		self.placeholder:SetShown((self:GetText() or "") == "" and not self:HasFocus())
		W.FieldLook(self.look, self:HasFocus() and "focus" or nil)
	end
	box:SetScript("OnEditFocusGained", focused)
	box:SetScript("OnEditFocusLost", focused)
	return box
end

-- Out of an empty board: the words cleared when it is they that find nothing,
-- else every kind and every state shown.
local function ShowAll(row)
	if A.session.search ~= "" then return ClearSearch(row) end
	A.SetView("filter", "all")
	A.SetView("theme", "all")
	Repaint(row)
end

local function BuildBoard(row)
	row.chips = { Chip(row, "all") }
	for _, theme in ipairs(A.THEMES) do row.chips[#row.chips + 1] = Chip(row, theme.id) end
	row.showTabs = {}
	for _, v in ipairs(SHOW_ORDER) do
		local b = Art.Choice(row.frame, ChoiceClick)
		b.row, b.field, b.value = row, "filter", v
		b.label:SetPoint("CENTER", b, "CENTER", 0, 1)
		b.label:SetJustifyH("CENTER")
		b.label:SetText(SHOW_WORDS[v])
		row.showTabs[#row.showTabs + 1] = b
	end
	row.search = SearchBox(row)
	row.sortCaption = W.Text(row.frame, T.fonts.normalSmall, T.inkSoft)
	row.sortCaption:SetText(L["Sort by"])
	row.sortCaption:SetWordWrap(false)
	-- Sort by is the window's own dropdown, built whole from its definition.
	local ids = (row.item.layout or {}).ids
	local path = ids and ids[2]
	local item = path and ns.WindowBind and ns.WindowBind.Item(path, {}, row.ctx) or nil
	if item then
		row.sortPart = W.Build("select", row.frame, item)
		row.sortPart.parentRow = row
		row.sortPart.label:Hide()
	end
	row.none = W.Wrapping(W.Text(row.frame, T.fonts.label, T.inkSoft))
	row.showAll = W.Button(row.frame, L["Show all"], function() ShowAll(row) end)
	row.others = W.Wrapping(W.Text(row.frame, T.fonts.normalSmall, T.hint))
	row.othersButton = W.Button(row.frame, L["Show them"], function()
		A.SetView("others", not A.session.others)
		Repaint(row)
	end)
	row.cards = {}
end

local function RefreshChips(row, st)
	-- Every kind there is something of, with how many of it are complete.
	local total, done = {}, {}
	for _, def in ipairs(A.DEFS) do
		if A.Listed(st, def) then
			total[def.theme] = (total[def.theme] or 0) + 1
			total.all = (total.all or 0) + 1
			if A.TierOf(st, def) >= #def.goals then
				done[def.theme] = (done[def.theme] or 0) + 1
				done.all = (done.all or 0) + 1
			end
		end
	end
	local chosen = A.KindShown(st)
	row.chipNeed = 0
	for _, b in ipairs(row.chips) do
		local theme = A.THEME[b.value]
		b.wanted = (total[b.value] or 0) > 0 or A.session.others
		Art.ChoiceLook(b, chosen == b.value)
		b.label:SetText(theme and theme.name or L["All"])
		b.count:SetText(L["%d of %d"]:format(done[b.value] or 0, total[b.value] or 0))
		if theme then
			Art.Emblem(b.emblem, theme)
		else
			-- All of them: the crest of the rank they add up to.
			Art.Put(b.emblem, Art.Crest(A.Standing(st).rank))
		end
		if b.wanted then
			row.chipNeed = math.max(row.chipNeed, CHIP_TEXT + math.ceil(math.max(W.Measure(b.label), W.Measure(b.count))) + 6)
		end
	end
end

-- Why the board is empty, and the button out of it.
local function EmptyWords()
	if A.session.search ~= "" then
		return L["Nothing matches \"%s\"."]:format(A.session.search), L["Clear search"]
	elseif A.Database().filter == "pinned" and #A.Pinned(A.State()) == 0 then
		return L["Nothing is pinned. The star on a card pins it to Next up, three at most."], L["Show all"]
	end
	return L["Nothing matches. Choose another kind or show all."], L["Show all"]
end

-- While the page tells of all characters: for each achievement, which of the others
-- is furthest past where this one is, { name, tier }.
local function Others(st)
	local out = {}
	if not A.session.account then return out end
	for _, one in ipairs(A.Characters()) do
		for id, tier in pairs(one.mine and {} or one.st.earned) do
			local def = A.BY_ID[id]
			tier = def and math.min(tonumber(tier) or 0, #def.goals) or 0
			if tier > 0 and tier > (out[id] and out[id].tier or A.TierOf(st, def)) then
				out[id] = { name = one.who or A.ClassName(one.class), tier = tier }
			end
		end
	end
	return out
end

local function RefreshBoard(row)
	local st, db = A.State(), A.Database()
	RefreshChips(row, st)
	for _, b in ipairs(row.showTabs) do
		Art.ChoiceLook(b, db.filter == b.value)
		b:SetSize(math.ceil(W.Measure(b.label)) + 22, SHOW_H)
	end
	if row.sortPart then row.sortPart:Refresh() end
	if not row.search:HasFocus() and row.search:GetText() ~= A.session.search then row.search:SetText(A.session.search) end
	row.search.placeholder:SetShown((row.search:GetText() or "") == "" and not row.search:HasFocus())
	-- The cards, then the ones out of reach while they are asked for.
	local list, others = A.List()
	local further = Others(st)
	row.listed = #list
	row.byId = {}
	local n = 0
	local function add(def, away)
		n = n + 1
		local card = row.cards[n] or Card(row)
		row.cards[n] = card
		Dress(card, def, st, away, further[def.id])
		row.byId[def.id] = card
	end
	for _, def in ipairs(list) do add(def, false) end
	if A.session.others then
		for _, def in ipairs(others) do add(def, true) end
	end
	for i = n + 1, #row.cards do row.cards[i]:Hide() end
	row.shown, row.othersCount = n, #others
	row.others:SetText(#others == 1 and L["1 more needs something this character does not have."]
		or L["%d more need something this character does not have."]:format(#others))
	W.ButtonLabel(row.othersButton, A.session.others and L["Hide them"] or L["Show them"])
	local words, way = EmptyWords()
	row.none:SetText(words)
	W.ButtonLabel(row.showAll, way)
	local key = table.concat({ A.Version(), db.theme, db.filter, db.sort, A.session.search, tostring(A.session.others),
		tostring(A.session.account) }, ":")
	if row.drawn and row.drawn ~= key and row.width then W.Relayout(row) end
	row.drawn = key
end

---------------------------------------------------------------------------
-- where it all goes
---------------------------------------------------------------------------

-- The chips in even columns, as many as fit; answers the y under them.
local function LayoutChips(row, width)
	local chips = {}
	for _, b in ipairs(row.chips) do
		b:SetShown(b.wanted)
		if b.wanted then chips[#chips + 1] = b end
	end
	local count = #chips
	local cols = math.max(1, math.min(CHIP_MAX_COLS, count,
		math.floor((width + CHIP_GAP) / (row.chipNeed + CHIP_GAP))))
	-- Not six and one left over: two even lines.
	if cols < count and cols > math.ceil(count / 2) then cols = math.ceil(count / 2) end
	local w = math.min(200, math.floor((width - (cols - 1) * CHIP_GAP) / cols))
	for i, b in ipairs(chips) do
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", row.frame, "TOPLEFT", (i - 1) % cols * (w + CHIP_GAP),
			-(math.floor((i - 1) / cols) * (CHIP_H + CHIP_GAP)))
		b:SetSize(w, CHIP_H)
		b.label:SetWidth(math.max(1, w - CHIP_TEXT - 4))
	end
	return math.ceil(count / cols) * (CHIP_H + CHIP_GAP) - CHIP_GAP
end

-- What to show at the left, the search and Sort by at the right where all fit,
-- else on a line of their own; answers the y under them.
local function LayoutTools(row, y, width)
	local f = row.frame
	local x = 0
	for _, b in ipairs(row.showTabs) do
		if x > 0 and x + b:GetWidth() > width then x, y = 0, y + SHOW_H + 4 end
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
		b:Show()
		x = x + b:GetWidth() + 4
	end
	local fieldW = row.sortPart and math.max(150, math.min(220, row.sortPart.fieldNeed or 0)) or 0
	local capW = row.sortPart and math.ceil(W.Measure(row.sortCaption)) + 8 or 0
	local searchW = math.max(SEARCH_W, math.ceil(W.Measure(row.search.placeholder)) + 40)
	local sortW = capW + fieldW
	local sx = width - searchW - 12 - sortW
	if sx < x + 12 then y, sx = y + SHOW_H + 8, 0 end
	-- Too narrow for both: the search across, Sort by under it.
	local stacked = searchW + 12 + sortW > width
	row.search:ClearAllPoints()
	row.search:SetPoint("TOPLEFT", f, "TOPLEFT", sx, -y)
	row.search:SetSize(stacked and width or searchW, FIELD_H)
	row.sortCaption:SetShown(row.sortPart ~= nil)
	if row.sortPart then
		if stacked then y, sx = y + FIELD_H + 8, -(searchW + 12) end
		row.sortCaption:ClearAllPoints()
		row.sortCaption:SetPoint("LEFT", f, "TOPLEFT", sx + searchW + 12, -(y + FIELD_H / 2))
		local pf = row.sortPart.frame
		pf:ClearAllPoints()
		pf:SetPoint("TOPLEFT", f, "TOPLEFT", sx + searchW + 12 + capW, -y)
		pf:SetSize(fieldW, FIELD_H)
		row.sortPart.field:ClearAllPoints()
		row.sortPart.field:SetAllPoints(pf)
		pf:Show()
	end
	return y + FIELD_H
end

-- Cards `from` to `to`, a row at a time, each row as tall as its tallest card;
-- answers the y under them.
local function LayoutCards(row, from, to, y, cols, cardW)
	local i = from
	while i <= to do
		local last = math.min(i + cols - 1, to)
		local tallest = 0
		for n = i, last do tallest = math.max(tallest, Fit(row.cards[n], cardW)) end
		for n = i, last do
			local card = row.cards[n]
			card.top = y
			card:ClearAllPoints()
			card:SetPoint("TOPLEFT", row.frame, "TOPLEFT", (n - i) * (cardW + GAP), -y)
			card:SetSize(cardW, tallest)
			card:Show()
		end
		y = y + tallest + GAP
		i = last + 1
	end
	return y
end

local function LayoutBoard(row, width)
	local f = row.frame
	local y = LayoutChips(row, width) + 10
	y = LayoutTools(row, y, width) + 12
	local cols = math.max(1, math.min(CARD_MAX_COLS, math.floor((width + GAP) / (CARD_MIN + GAP))))
	local cardW = math.floor((width - (cols - 1) * GAP) / cols)
	row.cols = cols
	-- Not over the cards of others that do match.
	local empty = row.listed == 0 and not (A.session.others and row.othersCount > 0)
	row.none:SetShown(empty)
	row.showAll:SetShown(empty)
	if empty then
		row.none:ClearAllPoints()
		row.none:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(y + 6))
		row.none:SetWidth(width)
		y = y + 6 + math.ceil(W.TextHeight(row.none)) + 10
		row.showAll:ClearAllPoints()
		row.showAll:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
		y = y + T.control + 16
	else
		y = LayoutCards(row, 1, row.listed, y, cols, cardW)
	end
	local more = row.othersCount > 0
	row.others:SetShown(more)
	row.othersButton:SetShown(more)
	if more then
		local buttonW = row.othersButton:GetWidth()
		local room = math.min(width - buttonW - 12, math.ceil(W.Measure(row.others)) + 2)
		row.others:ClearAllPoints()
		row.others:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(y + 12))
		row.others:SetWidth(math.max(1, room))
		row.othersButton:ClearAllPoints()
		row.othersButton:SetPoint("TOPLEFT", f, "TOPLEFT", room + 12, -(y + 6))
		y = y + math.max(T.control, math.ceil(W.TextHeight(row.others)) + 6) + 6 + GAP
		y = LayoutCards(row, row.listed + 1, row.shown, y, cols, cardW)
	end
	return y - GAP
end

KIND.achievementBoard = {
	Build = BuildBoard,
	Refresh = function(row) api:Guard("achievement board", RefreshBoard, row) end,
	Layout = LayoutBoard,
	Natural = function() return 420 end,
}

---------------------------------------------------------------------------
-- from the header to a card
---------------------------------------------------------------------------

local function ShineStep(card, elapsed)
	card.shineLeft = card.shineLeft - (tonumber(elapsed) or 0)
	if card.shineLeft <= 0 then
		card:SetScript("OnUpdate", nil)
		for _, edge in ipairs(card.shine) do edge:Hide() end
		return
	end
	for _, edge in ipairs(card.shine) do edge:SetAlpha(card.shineLeft / SHINE_SECONDS) end
end

-- The card's edge lit once, and gone in six tenths of a second: here it is.
local function Shine(card)
	if not card.shine then
		card.shine = W.Border(card, T.gold, "OVERLAY")
		card.shine[1]:SetHeight(2)
		card.shine[2]:SetHeight(2)
		card.shine[3]:SetWidth(2)
		card.shine[4]:SetWidth(2)
	end
	for _, edge in ipairs(card.shine) do
		edge:SetAlpha(1)
		edge:Show()
	end
	card.shineLeft = SHINE_SECONDS
	card:SetScript("OnUpdate", function(self, elapsed) api:Guard("achievement shine", ShineStep, self, elapsed) end)
end

local BOARD = "achievements.achievementBoard"

-- The board opened at this achievement's card. Whatever the choices leave out
-- is let go first when the card is not among what they show.
function A.GoTo(def)
	local UI = ns.WindowUI
	if not UI then return end
	local there = false
	for _, one in ipairs((A.List())) do there = there or one == def end
	if not there then
		A.SetView("search", "")
		A.SetView("theme", "all")
		A.SetView("filter", "all")
	end
	local place = UI.Reveal(BOARD)
	local row = place and place.row
	if row and row.search then
		-- A click elsewhere leaves the keyboard in the box, and a paint never writes in
		-- a box that has it.
		row.search:ClearFocus()
		if row.search:GetText() ~= A.session.search then row.search:SetText(A.session.search) end
	end
	local card = row and row.byId and row.byId[def.id]
	if not card then return end
	UI.ScrollTo(place.y + card.top - 30)
	Shine(card)
end
