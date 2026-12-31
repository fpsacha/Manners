-- Manners: Achievements -- three lists of goals, a row each with its icon: this week's three,
-- the ones nearest (what is pinned first), and the last ones earned. On the module's own page and,
-- the first and the last of them, on All extras. A row stands in the page's own rows, so a list
-- beside another is level with it (Options/Window/WindowFlow.lua).
--
-- The row is Home's (Options/Window/WidgetsHome.lua): the icon without colour until something
-- was counted for it, the name over what it asks for, a bar and the count, or the day.

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("achievements"), "Manners module API is missing")
local L = ns.L
local A = ns.Achievements
local W, Art = ns.WindowWidgets, A.Art
if not (W and W.KIND and Art) then return end
local T, KIND = W.Theme, W.KIND

local MANY = 3
local STAR = 22

local function Measures() return ns.WindowUI.Measures() end

-- What a goal of the week goes with: the icon of an achievement that counts the same.
local function WeekIcon(goal)
	for _, one in ipairs(A.WEEKLY) do
		if one.id == goal.id then
			for _, def in ipairs(A.DEFS) do
				if def.metric == (one.metric or "activeDays") and not def.hidden then return def.icon end
			end
		end
	end
	return "INV_Misc_Ribbon_01"
end

local function Line(row, i)
	local g = W.GoalLine(row.frame, function(self)
		if self.def then A.Open(self.def) elseif ns.WindowUI.page ~= "achievements" then A.Open() end
	end)
	g.star = Art.Star(g, 16)
	g.star:SetPoint("RIGHT", g, "RIGHT", 4, 0)
	g.star:Hide()
	g.rule = W.Solid(g, "BORDER", nil, T.rule)
	g.rule:SetHeight(1)
	g.rule:SetPoint("BOTTOMLEFT", g, "BOTTOMLEFT", 0, 0)
	g.rule:SetPoint("BOTTOMRIGHT", g, "BOTTOMRIGHT", 0, 0)
	-- What it waits for where its switch is off, after the window's second.
	Art.Later(g, function(self)
		local waits = self.needs and A.SwitchWords(self.needs)
		if not waits then return false end
		GameTooltip:AddLine(waits, 1, 1, 1, true)
	end)
	row.lines[i] = g
	return g
end

local function Dress(g, icon, started, name, line)
	g.icon:SetTexture(A.ICONS .. icon)
	g.icon:SetDesaturated(not started)
	g.icon:SetAlpha(started and 1 or 0.6)
	g.name:SetText(name)
	g.line:SetText(line or "")
end

-- How high each row of a list is at the least: as the one with the most to say needs.
local function Each(row, width)
	local m = Measures()
	local high = m.fold
	for i = 1, row.count do
		local g = row.lines[i]
		high = math.max(high, W.GoalNeed(g, width, m.listIcon, g.star:IsShown() and STAR or 0))
	end
	return high
end

-- How high a list with nothing in it is at the least: room for the sentence under the candle.
local NOTHING = 108

-- `Fill(row, st)` dresses the rows and answers how many there are; `empty(row)`: what stands there
-- while there is none; `note(row)`: a sentence under them, on the module's own page.
local function List(kind, Fill, empty, note)
	KIND[kind] = {
		Build = function(row)
			row.lines, row.count = {}, 0
			row.nothing = W.EmptyPlace(row.frame)
			row.note = W.Wrapping(W.Text(ns.WindowUI.view and ns.WindowUI.view.child or row.frame, T.fonts.small, T.hint))
			row.note:Hide()
			row.frame:HookScript("OnHide", function() row.note:Hide() end)
		end,
		Refresh = function(row)
			api:Guard("achievement goals", function()
				row.count = A.Active() and Fill(row, A.State()) or 0
				for i, g in ipairs(row.lines) do g:SetShown(i <= row.count) end
			end)
		end,
		Layout = function(row, width)
			local m = Measures()
			local all = row.fill or MANY * Each(row, width)
			if row.count == 0 then
				row.nothing:Lay(width, all, empty(row))
				return all
			end
			row.nothing:Hide()
			local high = all / math.max(row.count, row.least or MANY)
			for i = 1, row.count do
				local g = row.lines[i]
				local top, foot = math.floor((i - 1) * high + 0.5), math.floor(i * high + 0.5)
				W.LayGoal(g, 0, top, width, foot - top, m.listIcon, g.star:IsShown() and STAR or 0)
			end
			return all
		end,
		Cells = function(row, width)
			local m = Measures()
			local each = Each(row, width)
			local out = { { h = MANY * each, most = MANY * math.max(each, m.foldMost), spans = MANY, kind = "row" } }
			local says = note and row.count > 0 and ns.WindowUI.page == "achievements" and note(row) or nil
			row.note:SetShown(says ~= nil)
			if says then
				row.note:SetText(says)
				row.note:SetWidth(math.min(W.NOTE_W, width))
				out[2] = { h = math.ceil(W.TextHeight(row.note)) + 16, kind = "loose", place = function(x, y)
					row.note:ClearAllPoints()
					row.note:SetPoint("TOPLEFT", ns.WindowUI.view.child, "TOPLEFT", x, -(y + 12))
					row.note:Show()
				end }
			end
			return out
		end,
		Natural = function() return 420 end,
	}
end

local function LineAt(row, i) return row.lines[i] or Line(row, i) end

List("achievementWeek", function(row, st)
	local week = A.Week(st)
	row.week = week
	for i, goal in ipairs(week and week.goals or {}) do
		local g = LineAt(row, i)
		g.def, g.needs, g.share = nil, goal.needs, goal.n / goal.goal
		Dress(g, WeekIcon(goal), goal.n > 0, goal.words, A.THEME[goal.theme].name)
		g.count:SetText(L["%d of %d"]:format(goal.n, goal.goal))
	end
	return week and #week.goals or 0
end, function() return L["Reach all three and the week counts."] end, function(row)
	local week = row.week
	local says = week.over and L["All three reached: this week counts."] or L["Reach all three and the week counts."]
	if week.kept < week.asks then return L["%d of %d weeks for the %s seal."]:format(week.kept, week.asks, week.season.name) end
	return says
end)

-- How many of this week's three are done, for its heading.
function A.WeekDone()
	local week = A.Active() and A.Week(A.State())
	if not week then return nil end
	local n = 0
	for _, goal in ipairs(week.goals) do n = n + (goal.done and 1 or 0) end
	return L["%d of %d kept"]:format(n, #week.goals)
end

List("achievementNext", function(row, st)
	local list = A.NextUp(st, MANY)
	for i, def in ipairs(list) do
		local g = LineAt(row, i)
		local value, goal, pinned = A.Value(st, def), def.goals[A.TierOf(st, def) + 1], A.IsPinned(st, def)
		g.def, g.share = def, A.Closeness(st, def)
		Dress(g, def.icon, value > 0, def.name, def.desc)
		g.count:SetText(L["%s of %s"]:format(Art.Num(value), Art.Num(goal)))
		-- Only a pinned one has its star here, to take the pin off.
		Art.StarLook(g.star, def, pinned)
		g.star:SetShown(pinned)
	end
	return #list
end, function() return L["Every achievement you can see is complete. Well done."] end)

-- The last ones earned, the newest first: more of them where the list has the page's width.
local SIX = 6
local function Earned(st)
	local out = {}
	for _, def in ipairs(A.DEFS) do
		if A.TierOf(st, def) > 0 and st.when[def.id] then out[#out + 1] = def end
	end
	table.sort(out, function(a, b)
		if st.when[a.id] ~= st.when[b.id] then return st.when[a.id] > st.when[b.id] end
		return a.order < b.order
	end)
	return out
end

List("achievementLately", function(row, st)
	local list, now = Earned(st), time()
	local n = math.min(row.item.layout.wide and SIX or MANY, #list)
	for i = 1, n do
		local g, def = LineAt(row, i), list[i]
		g.def, g.share = def, nil
		Dress(g, def.icon, true, def.name, def.desc)
		g.count:SetText(W.Ago(now - st.when[def.id]))
		-- What came since the page was last looked at.
		g.fresh = st.when[def.id] > A.Since()
		W.TextColour(g.count, g.fresh and T.gold or T.inkSoft)
	end
	return n
end, function()
	return A.CanDo("gift") and L["Nothing earned yet. Return a favour to begin."] or L["Nothing earned yet. Thank somebody for a buff to begin."]
end)

-- Over the page's whole width it stands in two halves.
do
	local kind, half = KIND.achievementLately, KIND.achievementLately.Layout
	local cells = kind.Cells
	kind.Layout = function(row, width)
		if not row.item.layout.wide or row.count == 0 or ns.WindowUI.ColumnsFor(width) < 2 then
			row.least = 1
			return half(row, width)
		end
		local m, all = Measures(), row.fill or math.ceil(row.count / 2) * Measures().fold
		row.nothing:Hide()
		local lines = math.ceil(row.count / 2)
		local w, high = math.floor((width - m.columns) / 2), all / lines
		for i = 1, row.count do
			local col, line = (i - 1) % 2, math.floor((i - 1) / 2)
			local top, foot = math.floor(line * high + 0.5), math.floor((line + 1) * high + 0.5)
			W.LayGoal(row.lines[i], col * (w + m.columns), top, w, foot - top, m.listIcon, 0)
		end
		return all
	end
	kind.Cells = function(row, width)
		if not row.item.layout.wide then return cells(row, width) end
		local m = Measures()
		local lines = row.count == 0 and 2 or ns.WindowUI.ColumnsFor(width) < 2 and row.count or math.ceil(row.count / 2)
		local least = math.max(lines * m.fold, row.count == 0 and NOTHING or 0)
		return { { h = least, most = math.max(least, lines * m.foldMost), spans = lines, kind = "row" } }
	end
end

---------------------------------------------------------------------------
-- on All extras
---------------------------------------------------------------------------

local function Here() return A.Active() and A.Ready() end

api:AddLayoutSection("extras", { key = "extras.week", title = L["This week"], shows = function() return Here() and A.Database().weekly end,
	aside = function() return A.WeekDone() end,
	items = { { "achievements.achievementStanding", again = true, widget = "achievementWeek" } } })
api:AddLayoutSection("extras", { key = "extras.lately", title = L["Lately earned"], shows = function() return Here() end,
	aside = function() return L["All goals"], function() A.Open() end end,
	items = { { "achievements.achievementStanding", again = true, widget = "achievementLately" } } })
