-- Manners -- options window: what stands on Home under its cloth (WidgetsHomeHead.lua has what is
-- on it). Kindness, lately, read off the favour ledger; What is on, four switches of other pages
-- with how each stands; and at the foot the twelve candles of your rank with the two goals
-- nearest, or, without Achievements, the next thing worth a look. The ledger is read when it
-- changed and not again.

local _, ns = ...
local L = ns.L
local W = ns.WindowWidgets
local T, KIND = W.Theme, W.KIND

local Home = ns.WindowHome

local function Bind() return ns.WindowBind end
local function UI() return ns.WindowUI end

---------------------------------------------------------------------------
-- a link in a heading
---------------------------------------------------------------------------

KIND.headlink = {
	Build = function(row)
		row.bare = true
		row.link = UI().Words(row.frame, W.Trim(W.Name(row)), T.gold, function() W.Run(row) end)
	end,
	Refresh = function(row)
		row.link:Say(W.Trim(W.Name(row)))
		row.link:SetEnabled(not row.off)
	end,
	Layout = function(row)
		local h = row.fill or 34
		row.link:ClearAllPoints()
		row.link:SetPoint("RIGHT", row.frame, "TOPRIGHT", 2, -(h / 2 + 1))
		return h
	end,
	Natural = function(row) return row.link:GetWidth() end,
}

---------------------------------------------------------------------------
-- kindness, lately
---------------------------------------------------------------------------

local STATE = { owed = L["Waiting"], returned = L["Returned"], letgo = L["Let go"], back = L["Buffed you back"] }
-- As many as the page ever shows.
local MOST = 8

-- What this character would give back.
local function MineIcon()
	local buff = ns.ResolveBuff(true)
	local info = buff and ns.BuffInfo(buff)
	return info and ns.plain(info.icon) or nil
end

-- "In all: 260 received, 212 returned.": the ledger's own counts, one of 0 left out; nil with none.
function Home.Totals(totals)
	local parts = {}
	for _, one in ipairs({ { "received", L["%d received"] }, { "returned", L["%d returned"] },
		{ "group", L["%d to your group"] }, { "strangers", L["%d to passers-by"] } }) do
		local n = totals[one[1]] or 0
		if n > 0 then parts[#parts + 1] = one[2]:format(n) end
	end
	return #parts > 0 and L["In all: %s."]:format(table.concat(parts, ", ")) or nil
end

local function KindLine(f)
	local r = CreateFrame("Frame", nil, f)
	r.warm = r:CreateTexture(nil, "BACKGROUND")
	r.warm:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
	r.warm:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
	W.Gradient(r.warm, "HORIZONTAL", { T.gold[1], T.gold[2], T.gold[3], 0.13 }, { T.gold[1], T.gold[2], T.gold[3], 0 })
	r.rule = W.Solid(r, "BORDER", nil, T.rule)
	r.rule:SetHeight(1)
	r.rule:SetPoint("BOTTOMLEFT", r, "BOTTOMLEFT", 0, 0)
	r.rule:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 0, 0)
	r.face = W.Face(r)
	r.name = W.Text(r, T.fonts.label, T.ink)
	r.name:SetWordWrap(false)
	r.line = W.Wrapping(W.Text(r, T.fonts.small, T.hint))
	r.icons = {}
	for i = 1, 2 do
		r.icons[i] = r:CreateTexture(nil, "ARTWORK")
		W.Framed(r.icons[i])
	end
	r.arrow = W.Glyph(r, "arrow", 24)
	r.state = W.Wrapping(W.Text(r, T.fonts.small, T.inkSoft))
	r.state:SetJustifyH("RIGHT")
	return r
end

local function IconAt(icon, file, dim)
	icon:SetShown(file ~= nil)
	if not file then return end
	icon:SetTexture(file)
	icon:SetDesaturated(dim == true)
	icon:SetVertexColor(dim and 0.62 or 1, dim and 0.62 or 1, dim and 0.62 or 1, dim and 0.70 or 1)
end

local function FillKind(r, e, now)
	local given = e.kind == "given"
	local got, gave = not given and (e.spells[1] or 0) or nil, given and e.spell or e.gave
	local owed = e.state == "owed"
	-- The same kindness as at the last paint, and returned since.
	local back = r.owed == true and not owed and r.entry ~= nil and r.entry.name == e.name and r.entry.at == e.at and gave ~= nil
	r.owed, r.entry = owed, e
	r.warm:SetShown(owed)
	r.face:Show_(e)
	W.SetName(r.name, e.name)
	local cr, cg, cb = W.ClassInk(e.class)
	r.name:SetTextColor(cr, cg, cb, 1)
	r.what = ns.Ledger.SpellName(given and gave or got) or L["a buff"]
	r.ago = ns.Ledger.Ago(now - e.at)
	IconAt(r.icons[1], got and ns.Ledger.SpellIcon(got ~= 0 and got or nil))
	local mine = gave and ns.Ledger.SpellIcon(gave) or owed and MineIcon() or nil
	IconAt(r.icons[2], mine, owed)
	-- Its icon takes its colour.
	if back and mine then W.FadeIn(r.icons[2], 0.3, 0.35) end
	r.arrow:SetShown(got ~= nil and mine ~= nil)
	W.Colour(r.arrow, owed and T.barThumb or T.gold)
	r.state:SetText(given and L["Your gift"] or STATE[e.state] or "")
	W.TextColour(r.state, owed and T.gold or T.inkSoft)
end

local function LayKind(r, k, width, high, says)
	r:SetSize(width, high)
	r.warm:SetWidth(width * 0.75)
	r.face:Lay(k.face)
	r.face:ClearAllPoints()
	r.face:SetPoint("LEFT", r, "LEFT", 3, 0)
	local x = k.face + 17
	r.name:SetWidth(k.words - 12)
	r.line:SetWidth(k.words - 12)
	-- How long ago, where there is room for it beside what it was.
	r.line:SetText(says and r.what .. ", " .. r.ago or r.what)
	if says and W.Measure(r.line) > k.words - 12 then r.line:SetText(r.what) end
	local words = math.ceil(W.TextHeight(r.name)) + W.UNDER + math.ceil(W.TextHeight(r.line))
	r.name:ClearAllPoints()
	r.name:SetPoint("TOPLEFT", r, "TOPLEFT", x, -math.floor((high - words) / 2))
	r.line:ClearAllPoints()
	r.line:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -W.UNDER)
	x = x + k.words
	for i, icon in ipairs(r.icons) do
		icon:SetSize(k.icon, k.icon)
		icon:ClearAllPoints()
		icon:SetPoint("LEFT", r, "LEFT", x + (i - 1) * (k.icon + k.arrow), 0)
	end
	r.arrow:ClearAllPoints()
	r.arrow:SetPoint("CENTER", r, "LEFT", x + k.icon + k.arrow / 2, 0)
	x = x + 2 * k.icon + k.arrow + 10
	r.state:SetWidth(math.max(40, width - x))
	r.state:ClearAllPoints()
	r.state:SetPoint("RIGHT", r, "RIGHT", 0, 0)
end

-- How many rows the page has room for: what the measures say, and more in a tall window whose
-- foot has nothing else.
local function KindCount(m)
	if m.kind.says and Home.Foot() ~= "rank" then return m.kind.count + 2 end
	return m.kind.count
end

KIND.kindness = {
	Build = function(row)
		row.lines = {}
		row.nothing = W.EmptyPlace(row.frame)
		row.totals = W.Wrapping(W.Text(UI().view.child, T.fonts.small, T.inkSoft))
		row.totals:Hide()
		row.frame:SetScript("OnHide", function() row.totals:Hide() end)
	end,
	Refresh = function(row)
		local ledger = ns.Ledger
		if not ledger then row.list = {} return end
		-- Read again only once something in it changed: it holds ten thousand rows.
		local stamp = ledger.Stamp()
		if row.stamp ~= stamp or row.store ~= ns.db.char.ledger then
			local returned = row.sum and row.sum.returned
			row.list, row.sum = ledger.RecentForModules(MOST), ledger.Summary().totals
			row.stamp, row.store = stamp, ns.db.char.ledger
			if returned and row.sum.returned > returned then UI().HeroBow() end
		end
		local now = time()
		for i, e in ipairs(row.list) do
			row.lines[i] = row.lines[i] or KindLine(row.frame)
			FillKind(row.lines[i], e, now)
		end
		row.count = math.min(#row.list, KindCount(UI().Measures()))
	end,
	Layout = function(row, width)
		local m = UI().Measures()
		local k, n = m.kind, row.count or 0
		for i, r in ipairs(row.lines) do r:SetShown(i <= n) end
		if n == 0 then
			local high = row.fill or 3 * k.row
			row.nothing:Lay(width, high, L["The next person who buffs you is written here."])
			return high
		end
		row.nothing:Hide()
		local high = (row.fill or n * k.row) / n
		for i = 1, n do
			local r = row.lines[i]
			local top, foot = math.floor((i - 1) * high + 0.5), math.floor(i * high + 0.5)
			r:ClearAllPoints()
			r:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -top)
			LayKind(r, k, width, foot - top, k.says)
		end
		return n * high
	end,
	-- In the page's rows (WindowFlow.lua): the list over as many of them as it has lines, or, where
	-- it shows fewer and higher ones, over as many as stand `beside` it; then the ledger's counts.
	Cells = function(row, width, beside)
		local m = UI().Measures()
		local k, n = m.kind, row.count or 0
		local spans = n > 0 and k.says and n or math.max(1, beside)
		local least = math.max(1, n == 0 and 3 or n) * k.row
		local out = { { h = least, most = spans * m.foldMost, spans = spans, kind = "row", width = width } }
		local says = k.says and row.sum and Home.Totals(row.sum) or nil
		row.totals:SetShown(says ~= nil)
		if says then
			row.totals:SetText(says)
			row.totals:SetWidth(width)
			out[2] = { h = math.ceil(W.TextHeight(row.totals)) + 16, kind = "loose", place = function(x, y)
				row.totals:ClearAllPoints()
				row.totals:SetPoint("TOPLEFT", UI().view.child, "TOPLEFT", x, -(y + 12))
				row.totals:Show()
			end }
		end
		return out
	end,
	Natural = function() return 480 end,
}

---------------------------------------------------------------------------
-- what is on
---------------------------------------------------------------------------

local function Thanks()
	local item = Bind().Item("click.thankEmoteToken")
	local value = item and Bind().Value(item)
	for _, choice in ipairs(item and Bind().Values(item) or {}) do
		if choice[1] == value then return choice[2] end
	end
end

-- The switches in the order they are worth a place: { its icon, its name here, what it says
-- while on (a page's own live word), what it would do while off }. A module that this client has
-- no folder for, or with nothing for this class, leaves its place to the next.
local SWITCHES = {
	{ path = "general.modulesMyBuffs", page = "self", name = L["My own buffs"], off = L["Be reminded when one of yours runs out."] },
	{ path = "click.thankEmote", icon = "Interface\\Icons\\INV_Letter_15", name = L["Thank-yous"], on = Thanks, off = L["A /thank for whoever buffs you."] },
	{ path = "general.modulesCombat", page = "combat", name = L["Fight cards"], off = L["A card lights up when you need it."] },
	{ path = "general.modulesServices", page = "services", name = L["Services"], off = L["Water, portals, summons."] },
	{ path = "general.modulesAchievements", page = "achievements", name = L["Achievements"], off = L["Small goals for good manners."] },
	{ path = "general.modulesPets", page = "pet", name = L["My companion"], off = L["Moments with your companion."] },
}
for _, one in ipairs(SWITCHES) do SWITCHES[one.path] = one end
local SHOWN = 4

local function Here(one)
	local item = Bind().Item(one.path)
	if not item or Bind().Hidden(item) then return false end
	local module = one.page and (UI().Layout().modules or {})[one.page]
	if module and ns.ModuleMissing(module.id) then return false end
	local useless = one.page and UI().Layout().useless[one.page]
	return not (useless and useless())
end

-- Whether this one is among the four Home shows.
function Home.OnShown(path)
	local n = 0
	for _, one in ipairs(SWITCHES) do
		if Here(one) then
			n = n + 1
			if one.path == path then return n <= SHOWN end
		end
	end
	return false
end

KIND.ison = {
	Build = function(row)
		local one = SWITCHES[row.item.path]
		local hit = CreateFrame("Button", nil, row.frame)
		hit:RegisterForClicks("LeftButtonUp")
		hit:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, 0)
		row.hit, row.one = hit, one
		row.icon = hit:CreateTexture(nil, "ARTWORK")
		row.icon:SetTexture(one.icon or UI().Layout().pages[one.page].icon)
		row.icon:SetPoint("LEFT", hit, "LEFT", 0, 0)
		W.Framed(row.icon)
		row.label = W.Wrapping(W.Text(hit, T.fonts.label, T.ink))
		row.label:SetText(one.name)
		row.sub = W.Wrapping(W.Text(hit, T.fonts.small, T.hint))
		row.box = W.Switch(hit)
		row.box:SetPoint("RIGHT", hit, "RIGHT", 0, 0)
		row.rule = W.Solid(row.frame, "BORDER", nil, T.rule)
		row.rule:SetHeight(1)
		row.rule:SetPoint("BOTTOMLEFT", row.frame, "BOTTOMLEFT", 0, 0)
		row.rule:SetPoint("BOTTOMRIGHT", row.frame, "BOTTOMRIGHT", 0, 0)
		hit:SetScript("OnClick", function()
			ns.Guard("options switch", function()
				if W.Off(row) then return end
				W.Apply(row, Bind().Value(row.item) ~= true)
				UI().Refresh()
			end)
		end)
		W.Tip(hit, row)
		W.RowWash(row, hit)
	end,
	Refresh = function(row)
		local one = row.one
		local on = Bind().Value(row.item) == true
		local waits = one.page and UI().ModuleWaits(one.page)
		local says = waits and L["Reload UI to finish."] or on and (one.page and UI().PageState(one.page) or one.on and one.on()) or not on and one.off
		-- Greyed for the length of a fight, it says so.
		row.says = row.off and W.OffNote(row) or says or L["On"]
		W.TextColour(row.label, row.off and T.dim or T.ink)
		W.SwitchLook(row.box, on, row.off)
		row.icon:SetDesaturated(not on)
		row.icon:SetAlpha(on and 1 or 0.55)
		row.hit:SetEnabled(not row.off)
		W.WashLook(row)
	end,
	Layout = function(row, width)
		local m = UI().Measures()
		local size = m.foldIcon
		local x, room = size + 12, width - size - 12 - W.SWITCH_W - 14
		row.icon:SetSize(size, size)
		row.label:SetWidth(room)
		row.sub:SetWidth(room)
		row.sub:SetText(row.says)
		local words = math.ceil(W.TextHeight(row.label)) + W.UNDER + math.ceil(W.TextHeight(row.sub))
		local h = math.max(row.fill or m.fold, words + 8)
		local top = math.floor((h - words) / 2)
		row.label:ClearAllPoints()
		row.label:SetPoint("TOPLEFT", row.hit, "TOPLEFT", x, -top)
		row.sub:ClearAllPoints()
		row.sub:SetPoint("TOPLEFT", row.label, "BOTTOMLEFT", 0, -W.UNDER)
		row.hit:SetSize(width, h)
		row.lined, row.markY, row.controlW, row.controlY = true, h / 2, W.SWITCH_W, h / 2
		return h
	end,
	Natural = function() return 300 end,
	Grown = function() return UI().Measures().foldMost end,
}

---------------------------------------------------------------------------
-- at the foot: your rank, or the next thing worth a look
---------------------------------------------------------------------------

local function Prompt() return ns.db.profile.prompt end

local function CardsOn()
	local on, later = ns.OptionsPage.CardsOn()
	return on + later
end

-- Whether one of your own is reminded of; a warrior's shout for himself is its own switch.
local function Reminded()
	local p = ns.db.profile
	return ns.OffersSelf() or p.sources.self == true and p.ownBuffs.shoutAlone == true and ns.HasShout() == true
end

local function Prof() return ns.db.profile end

local function Fights() return ns.ModuleActive("combat") == true end

local function Serves()
	local none = ns.WindowUI.Item("who.servicesNone")
	return none ~= nil and ns.WindowUI.Hidden(none) and ns.ModuleActive("services")
end

local STEPS = {
	-- (The key is on the cloth over it, where it is the one gold thing.)
	{ name = L["Pick a look"], line = L["Thirty-one of them, some made for your class."],
		done = function() return ns.db.global ~= nil and ns.db.global.setupLook == true or Prompt().style ~= ns.defaults.profile.prompt.style end,
		go = function() ns.WindowUI.ShowPage("appearance") end, button = L["See the looks"] },
	{ name = L["Say thank you"], line = L["A /thank for whoever buffs you, or a line of your own."],
		done = function()
			return ns.db.profile.prompt.thankEmote == true or ns.db.profile.prompt.thankWhisper == true
				or ns.OptionsPage.HasClassBuffs() and Prof().speech.enabled == true
		end,
		go = function() ns.WindowUI.ShowPage("click") end, button = L["See the words"] },
	{ name = L["Your own buffs"], line = function()
			return Reminded() and L["Reminders are on: food, oils and flasks can join them."] or L["Be reminded when one of yours runs out."]
		end, shown = function()
			local mine = ns.WindowUI.Item("who.self")
			return mine ~= nil and not ns.WindowUI.Hidden(mine)
		end, done = Reminded,
		go = function() ns.WindowUI.ShowPage("self") end, button = L["See the reminders"] },
	{ name = L["In a fight"], line = function()
			local on = CardsOn()
			return on > 0 and L["Cards on: %d"]:format(on) or L["Pick the spells whose card lights up when you need them."]
		end, shown = Fights, done = function() return CardsOn() > 0 end, go = function() ns.WindowUI.ShowPage("combat") end, button = L["Pick cards"] },
	{ name = L["For people who ask"], line = L["What your class can make or cast for somebody who asks in chat."],
		shown = Serves, done = function()
			return ns.db.profile.sources.asked == true and ns.Courtesy and ns.Courtesy.PickedServices
				and ns.Courtesy.PickedServices() > 0
		end,
		go = function() ns.WindowUI.ShowPage("services") end, button = L["See the services"] },
}

local function NextStep()
	for _, step in ipairs(STEPS) do
		if (not step.shown or step.shown() == true) and not step.done() then return step end
	end
end

local function Ranked()
	local A = ns.Achievements
	return ns.ModuleActive("achievements") == true and A ~= nil and A.Ready ~= nil and A.Ready() == true and A or nil
end

-- What stands there: "rank", "step", or nothing. The next step goes for good at a press, and is
-- not shown to somebody who put the old list of them away (setupSeen with no nextSteps).
function Home.Foot()
	if UI().FirstHome() then return nil end
	if Ranked() then return "rank" end
	local store = ns.db and ns.db.global
	if type(store) ~= "table" or store.nextSteps == false or store.nextSteps == nil and store.setupSeen == true then return nil end
	return NextStep() and "step" or nil
end

-- Read once a paint, for the heading, its count and the candles: where the character stands.
local standing
local function Standing()
	local A = Ranked()
	if not A then return nil end
	local st = A.State()
	standing = A.Standing(st)
	return standing, A, st
end

function Home.FootTitle()
	local s = Standing()
	return s and s.ladder[s.rank].name or L["Next steps"]
end

function Home.FootCount()
	if not Ranked() then return nil end
	local s = standing or Standing()
	return L["%d of %d candles"]:format(s.rank, #s.ladder)
end

-- An empty bar still shows how far it goes.
W.TRACK = { 0.925, 0.741, 0.471, 0.20 }

-- A row of a list of goals, which Manners: Achievements draws too (Modules/Achievements/Goals.lua).
function W.GoalLine(parent, press)
	local g = CreateFrame("Button", nil, parent)
	g:RegisterForClicks("LeftButtonUp")
	W.Solid(g, "HIGHLIGHT", nil, T.rowHover):SetAllPoints(g)
	g.icon = g:CreateTexture(nil, "ARTWORK")
	g.icon:SetPoint("LEFT", g, "LEFT", 0, 0)
	W.Framed(g.icon)
	g.name = W.Text(g, T.fonts.label, T.ink)
	g.line = W.Text(g, T.fonts.small, T.hint)
	for _, fs in ipairs({ g.name, g.line }) do W.Wrapping(fs) end
	g.track, g.bar = W.Solid(g, "BORDER", 1, W.TRACK), W.Solid(g, "ARTWORK", 1)
	W.Gradient(g.bar, "VERTICAL", { 0.659, 0.439, 0.227 }, { 0.816, 0.604, 0.345 })
	g.count = W.Text(g, T.fonts.small, T.inkSoft)
	g.count:SetJustifyH("RIGHT")
	g.count:SetWordWrap(false)
	g:SetScript("OnClick", function(self) ns.Guard("options goal", press, self) end)
	return g
end

-- How long ago, in the ledger's words.
function W.Ago(seconds) return ns.Ledger.Ago(seconds) end

local GOAL_BAR, GOAL_SHORT = 134, 60
-- In a row `width` wide, its icon `size`: how long its bar is, how wide its number, and the room of
-- its words. In a low window the words come first: a short bar, and none while nothing was counted.
local function GoalRoom(g, width, size, right)
	local number = math.max(52, math.ceil(W.Measure(g.count)))
	local most = UI().Measures().kind.says and GOAL_BAR or g.share == 0 and 0 or GOAL_SHORT
	local bar = g.share and math.max(0, math.min(most, math.floor(width * 0.28), width - size - number - right - 200)) or 0
	return bar, number, width - size - 13 - number - right - 14 - (bar > 0 and bar + 14 or 0)
end

-- How high such a row has to be for its words, with air over and under them.
function W.GoalNeed(g, width, size, right)
	local _, _, room = GoalRoom(g, width, size, right or 0)
	g.name:SetWidth(room)
	g.line:SetWidth(room)
	return math.ceil(W.TextHeight(g.name)) + W.UNDER + math.ceil(W.TextHeight(g.line)) + 16
end

-- `icon`: how large its icon is; `right`: room kept at its right end. One with no `share` has no
-- bar, and its count is a day.
function W.LayGoal(g, x, y, width, h, icon, right)
	local size = icon or h >= 70 and 45 or 40
	right = right or 0
	g:ClearAllPoints()
	g:SetPoint("TOPLEFT", g:GetParent(), "TOPLEFT", x, -y)
	g:SetSize(width, h)
	g.icon:SetSize(size, size)
	local bar, number, room = GoalRoom(g, width, size, right)
	g.count:SetWidth(number + 1)
	g.count:ClearAllPoints()
	g.count:SetPoint("RIGHT", g, "RIGHT", -right, 0)
	number = number + right
	for _, t in ipairs({ g.track, g.bar }) do
		t:SetHeight(5)
		t:ClearAllPoints()
		t:SetPoint("LEFT", g, "RIGHT", -(number + 14 + bar), 0)
	end
	g.track:SetWidth(math.max(1, bar))
	g.bar:SetWidth(math.max(1, bar * (g.share or 0)))
	g.track:SetShown(bar > 0)
	g.bar:SetShown(bar > 0 and g.share > 0)
	g.name:SetWidth(room)
	g.line:SetWidth(room)
	local words = math.ceil(W.TextHeight(g.name)) + W.UNDER + math.ceil(W.TextHeight(g.line))
	-- What it asks for goes where the two would not fit one over the other.
	g.line:SetShown(words <= h - 6)
	if words > h - 6 then words = math.ceil(W.TextHeight(g.name)) end
	g.name:ClearAllPoints()
	g.name:SetPoint("TOPLEFT", g, "TOPLEFT", size + 13, -math.floor((h - words) / 2))
	g.line:ClearAllPoints()
	g.line:SetPoint("TOPLEFT", g.name, "BOTTOMLEFT", 0, -W.UNDER)
end

local CANDLES = 12

KIND.rank = {
	Build = function(row)
		row.candles, row.goals = {}, {}
		for i = 1, CANDLES do row.candles[i] = W.Candle(row.frame) end
		for i = 1, 2 do row.goals[i] = W.GoalLine(row.frame, function(self) ns.Achievements.Open(self.def) end) end
		row.rule = W.Solid(row.frame, "BORDER", nil, T.rule)
		row.rule:SetHeight(1)
		row.name = W.Text(row.frame, T.fonts.label, T.ink)
		row.line = W.Wrapping(W.Text(row.frame, T.fonts.small, T.hint))
		row.go = W.Button(row.frame, "", function() if row.step then row.step.go() end end)
		row.away = UI().Words(row.frame, L["Hide this"], T.gold, function()
			ns.db.global.nextSteps = false
			UI().Refresh()
		end)
	end,
	Refresh = function(row)
		row.foot = Home.Foot()
		local s, A, st = Standing()
		row.step = row.foot == "step" and NextStep() or nil
		row.lit = s and s.rank or 0
		local near = s and A.NextUp(st, 2) or {}
		for i, g in ipairs(row.goals) do
			local def = near[i]
			g.def = def
			g:SetShown(def ~= nil)
			if def then
				local goal, value = def.goals[A.TierOf(st, def) + 1] or def.goals[#def.goals], A.Value(st, def)
				g.icon:SetTexture(A.ICONS .. def.icon)
				g.name:SetText(def.name)
				g.line:SetText(def.desc)
				g.share = math.max(0, math.min(1, value / math.max(1, goal)))
				g.count:SetText(L["%d of %d"]:format(math.min(value, goal), goal))
			end
		end
		row.rule:SetShown(s ~= nil and near[1] ~= nil)
		for _, part in ipairs({ row.name, row.line, row.go, row.away }) do part:SetShown(row.step ~= nil) end
		if row.step then
			row.name:SetText(row.step.name)
			row.line:SetText(type(row.step.line) == "function" and row.step.line() or row.step.line)
			W.ButtonLabel(row.go, row.step.button)
		end
	end,
	Layout = function(row, width)
		local m = UI().Measures()
		local ranked = row.foot == "rank"
		for _, c in ipairs(row.candles) do c:SetShown(ranked) end
		if row.step then
			local right = row.go:GetWidth()
			row.go:ClearAllPoints()
			row.go:SetPoint("TOPRIGHT", row.frame, "TOPRIGHT", 0, -8)
			row.away:ClearAllPoints()
			row.away:SetPoint("RIGHT", row.go, "LEFT", -18, 0)
			local room = width - right - 18 - row.away:GetWidth() - 24
			row.name:ClearAllPoints()
			row.name:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -4)
			row.line:SetWidth(math.min(W.NOTE_W, room))
			row.line:ClearAllPoints()
			row.line:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -1)
			return math.max(T.button + 16, 5 + math.ceil(W.TextHeight(row.name)) + math.ceil(W.TextHeight(row.line)) + 6)
		end
		if not ranked then return 1 end
		local goals = row.goals[1].def and m.goal or 0
		local high = m.candles
		if row.fill then high = math.max(high, row.fill - goals) end
		local step, wax = width / CANDLES, m.candles > 100 and 16 or 11
		for i, c in ipairs(row.candles) do
			c:Lay(math.floor(step * (i - 0.5) + 0.5), high - 9, wax, math.floor(m.candles * (0.30 + (i - 1) * 0.026)), i <= row.lit, i == row.lit)
			c:Breathe(i == row.lit)
		end
		row.rule:ClearAllPoints()
		row.rule:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -high)
		row.rule:SetPoint("TOPRIGHT", row.frame, "TOPRIGHT", 0, -high)
		local half = math.floor((width - m.columns) / 2)
		for i, g in ipairs(row.goals) do
			if g.def then W.LayGoal(g, (i - 1) * (half + m.columns), high + 1, half, goals - 1) end
		end
		return high + goals
	end,
	Most = function(row)
		local m = UI().Measures()
		return row.foot == "rank" and m.candles * 1.25 + m.goal or nil
	end,
	Natural = function() return 480 end,
}
