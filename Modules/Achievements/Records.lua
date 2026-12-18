-- Manners: Achievements -- what is written down: the journal (every goal, rank,
-- week and season's seal, newest first, a month at a time) and the statistics
-- (what was counted, by kind: in all, the last seven days and the best day; the
-- people you return buffs to most; the weeks kept, a season at a time).

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("achievements"), "Manners module API is missing")
local L = ns.L
local A = ns.Achievements
local W, Art = ns.WindowWidgets, A.Art
if not (W and W.KIND and Art) then return end
local T, KIND = W.Theme, W.KIND
local Num = Art.Num

local function Place(region, parent, x, y, width)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	if width then region:SetWidth(math.max(1, width)) end
end

-- The months in the client's own words (FULLDATE_MONTH_JANUARY and on, strings
-- of all five clients: Ketho/BlizzardInterfaceResources, read 2026-12-18).
local MONTHS = { "JANUARY", "FEBRUARY", "MARCH", "APRIL", "MAY", "JUNE", "JULY", "AUGUST", "SEPTEMBER",
	"OCTOBER", "NOVEMBER", "DECEMBER" }

-- "20261218" as "December 2026", or "2026-12" where the client has no word.
local function MonthOf(day)
	local year, month = day:sub(1, 4), day:sub(5, 6)
	local word = MONTHS[tonumber(month)] and _G["FULLDATE_MONTH_" .. MONTHS[tonumber(month)]]
	return type(word) == "string" and (word .. " " .. year) or (year .. "-" .. month)
end

---------------------------------------------------------------------------
-- the journal
---------------------------------------------------------------------------

local LINE_H, MONTH_H, JOURNAL_MAX = 40, 38, 720
-- How many lines are drawn to begin with, and how many more at a time.
local PAGE = 40

local function JournalLine(row)
	local line = CreateFrame("Frame", nil, row.frame)
	line:SetHeight(LINE_H)
	line.rule = W.Solid(line, "BORDER", 0, T.line2)
	line.rule:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", 0, 0)
	line.rule:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", 0, 0)
	line.rule:SetHeight(1)
	line.day = W.Text(line, T.fonts.disabledSmall, T.hint)
	line.day:SetWordWrap(false)
	line.day:SetPoint("LEFT", line, "LEFT", 0, 0)
	line.shield = Art.Shield(line, 32)
	line.shield:SetPoint("LEFT", line, "LEFT", 78, 0)
	line.crest = line:CreateTexture(nil, "ARTWORK")
	line.crest:SetSize(34, 34)
	line.crest:SetPoint("CENTER", line.shield, "CENTER", 0, 0)
	line.name = W.Text(line, T.fonts.label, T.ink)
	line.name:SetWordWrap(false)
	line.name:SetPoint("LEFT", line, "LEFT", 122, 0)
	line.goal = W.Text(line, T.fonts.disabledSmall, T.hint)
	line.goal:SetWordWrap(false)
	line.goal:SetPoint("LEFT", line.name, "RIGHT", 10, 0)
	line.worth = W.Text(line, T.fonts.normalSmall, T.inkSoft)
	line.worth:SetWordWrap(false)
	line.worth:SetJustifyH("RIGHT")
	line.worth:SetPoint("RIGHT", line, "RIGHT", 0, 0)
	return line
end

-- The entries that still say something, newest first.
local function Entries(st)
	local out = {}
	local ranks = A.Ladder(0)
	for i = #st.log, 1, -1 do
		local entry = st.log[i]
		local at = tonumber(entry.at)
		if at and (type(entry.week) == "number" or type(entry.seal) == "number") then
			out[#out + 1] = { at = at, week = entry.week, seal = entry.seal and A.Season(entry.seal) or nil }
		elseif at and ranks[entry.rank] then
			out[#out + 1] = { at = at, rank = entry.rank, name = ranks[entry.rank].name }
		elseif at and A.BY_ID[entry.id] then
			out[#out + 1] = { at = at, def = A.BY_ID[entry.id], tier = tonumber(entry.tier) or 1 }
		end
	end
	return out
end

local function DressLine(line, entry, st)
	local def = entry.def
	line.shield:SetShown(def ~= nil or entry.seal ~= nil)
	line.crest:SetShown(not (def or entry.seal))
	line.day:SetText(Art.Dated(entry.at))
	line.worth:SetText("")
	if def then
		Art.DressShield(line.shield, def, st, false, math.min(entry.tier, #def.goals))
		line.name:SetText(def.name)
		line.goal:SetText(A.GoalOf(def, entry.tier) or "")
		line.worth:SetText(("+%d"):format(A.PointsOf(def, entry.tier) - A.PointsOf(def, entry.tier - 1)))
	elseif entry.seal then
		entry.seal.sealed = true
		Art.DressSeal(line.shield, entry.seal)
		line.name:SetText(entry.seal.name)
		line.goal:SetText(L["season seal"])
	elseif entry.week then
		Art.Put(line.crest, Art.EmblemFile("devotion"))
		line.name:SetText(L["This week's three"])
		line.goal:SetText(L["week kept"])
	else
		Art.Put(line.crest, Art.Crest(entry.rank))
		line.name:SetText(entry.name)
		line.goal:SetText(L["new rank"])
	end
	W.TextColour(line.name, (def or entry.week) and T.ink or T.gold)
end

KIND.achievementJournal = {
	Build = function(row)
		row.lines, row.months, row.limit = {}, {}, PAGE
		row.none = W.Wrapping(W.Text(row.frame, T.fonts.label, T.inkSoft))
		row.none:SetText(L["Your first goal reached will be written here."])
		row.older = W.Button(row.frame, L["Show older"], function()
			row.limit = row.limit + PAGE
			Art.Repaint()
			W.Relayout(row)
		end)
	end,
	Refresh = function(row)
		api:Guard("achievement journal", function()
			local st = A.State()
			local entries = Entries(st)
			row.count, row.order = math.min(#entries, row.limit), {}
			local months, last = 0, nil
			for i = 1, row.count do
				local line = row.lines[i] or JournalLine(row)
				row.lines[i] = line
				DressLine(line, entries[i], st)
				local day = A.Day(entries[i].at)
				if day:sub(1, 6) ~= last then
					last, months = day:sub(1, 6), months + 1
					row.months[months] = row.months[months] or W.Text(row.frame, T.fonts.label, T.ink)
					row.months[months]:SetText(MonthOf(day))
					row.order[#row.order + 1] = { month = row.months[months] }
				end
				row.order[#row.order + 1] = { line = line }
			end
			for i = row.count + 1, #row.lines do row.lines[i]:Hide() end
			for i = months + 1, #row.months do row.months[i]:Hide() end
			row.none:SetShown(row.count == 0)
			row.older:SetShown(#entries > row.count)
			if row.drawn and row.drawn ~= #row.order and row.width then W.Relayout(row) end
			row.drawn = #row.order
		end)
	end,
	Layout = function(row, width)
		if row.count == 0 then
			Place(row.none, row.frame, 0, 12, width)
			return 12 + math.ceil(W.TextHeight(row.none))
		end
		local span, y = math.min(width, JOURNAL_MAX), 0
		for _, part in ipairs(row.order) do
			if part.month then
				Place(part.month, row.frame, 0, y + 14)
				part.month:Show()
				y = y + MONTH_H
			else
				Place(part.line, row.frame, 0, y, span)
				part.line:Show()
				y = y + LINE_H
			end
		end
		if row.older:IsShown() then
			Place(row.older, row.frame, 0, y + 12)
			y = y + 12 + 30
		end
		return y
	end,
	Natural = function() return 420 end,
}

---------------------------------------------------------------------------
-- the statistics
---------------------------------------------------------------------------

local STAT_H, HEAD_H, FIGURE_W = 30, 40, 62
local BLOCK_GAP, STATS_MAX, TWO_COLUMNS = 34, 1180, 760
local REGULARS = 5

local FIGURES = { { key = "all", words = L["In all"] }, { key = "week", words = L["7 days"] },
	{ key = "best", words = L["Best day"] } }

local function Rule(line)
	line.rule = W.Solid(line, "BORDER", 0, T.line2)
	line.rule:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", 0, 0)
	line.rule:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", 0, 0)
	line.rule:SetHeight(1)
end

-- A row of the ledger: words at the left, figures in columns at the right.
local function StatLine(parent, font, colour)
	local line = CreateFrame("Frame", nil, parent)
	Rule(line)
	line.label = W.Wrapping(W.Text(line, T.fonts.small, T.inkSoft))
	for _, figure in ipairs(FIGURES) do
		local fs = W.Text(line, font or T.fonts.small, colour or T.ink)
		fs:SetJustifyH("RIGHT")
		fs:SetWordWrap(false)
		line[figure.key] = fs
	end
	return line
end

-- One kind's ledger: its emblem and name with the heads of the columns, and
-- a line for every count of it this character can have.
local function Block(row, theme)
	local block = { theme = theme, lines = {} }
	block.head = StatLine(row.frame, T.fonts.disabledSmall, T.hint)
	block.emblem = block.head:CreateTexture(nil, "ARTWORK")
	block.emblem:SetSize(24, 24)
	block.emblem:SetPoint("BOTTOMLEFT", block.head, "BOTTOMLEFT", 0, 4)
	W.SetFont(block.head.label, T.fonts.label)
	for _, figure in ipairs(FIGURES) do block.head[figure.key]:SetText(figure.words) end
	return block
end

-- A season's weeks in a row, a square each: filled where the week was kept,
-- outlined while it is this one or still to come; then how many, and its seal.
local CELL, CELL_GAP, SEASON_H, SEASONS_SHOWN = 11, 3, 36, 4
local FUTURE = { 0.286, 0.263, 0.216 }

local function SeasonLine(row)
	local line = CreateFrame("Frame", nil, row.frame)
	Rule(line)
	line.shield = Art.Shield(line, 26)
	line.shield:SetPoint("LEFT", line, "LEFT", 0, 1)
	line.name = W.Text(line, T.fonts.small, T.inkSoft)
	line.name:SetWordWrap(false)
	line.name:SetPoint("LEFT", line, "LEFT", 34, 1)
	line.count = W.Text(line, T.fonts.small, T.ink)
	line.count:SetWordWrap(false)
	line.count:SetJustifyH("RIGHT")
	line.count:SetPoint("RIGHT", line, "RIGHT", 0, 1)
	line.cells = {}
	return line
end

local function DressSeason(line, season)
	Art.DressSeal(line.shield, season)
	line.name:SetText(season.name)
	line.count:SetText(L["%d of %d"]:format(season.kept, #season.weeks))
	W.TextColour(line.count, season.sealed and T.gold or T.ink)
	line.weeks = #season.weeks
	for i, week in ipairs(season.weeks) do
		local cell = line.cells[i]
		if not cell then
			cell = CreateFrame("Frame", nil, line)
			cell:SetSize(CELL, CELL)
			cell.fill = W.Solid(cell, "ARTWORK", 0, T.gold)
			cell.fill:SetAllPoints(cell)
			cell.edges = W.Border(cell, FUTURE)
			line.cells[i] = cell
		end
		cell.kept = season.keptWeeks[week] == true
		cell.fill:SetShown(cell.kept)
		-- This week's square is the one with the light edge.
		W.BorderColour(cell.edges, week == season.now and T.edgeHi or cell.kept and T.gold or FUTURE)
		cell:Show()
	end
	for i = #season.weeks + 1, #line.cells do line.cells[i]:Hide() end
end

local function RefreshSeasons(row, st)
	local seasons = A.Database().weekly and A.Seasons(st) or {}
	row.seasonCount = math.min(SEASONS_SHOWN, #seasons)
	for i = 1, row.seasonCount do
		local line = row.seasons[i] or SeasonLine(row)
		row.seasons[i] = line
		DressSeason(line, seasons[i])
	end
	for i = row.seasonCount + 1, #row.seasons do row.seasons[i]:Hide() end
	row.seasonsHead:SetShown(row.seasonCount > 0)
	row.seasonsNote:SetShown(row.seasonCount > 0)
end

-- The weeks kept at `x`, `y`, `w` wide; answers the y under them.
local function LayoutSeasons(row, x, y, w)
	local f = row.frame
	Place(row.seasonsHead, f, x, y + 16, w)
	y = y + HEAD_H
	for i = 1, row.seasonCount do
		local line = row.seasons[i]
		Place(line, f, x, y, w)
		line:SetHeight(SEASON_H)
		local countW = math.ceil(W.Measure(line.count)) + 2
		line.count:SetWidth(countW)
		local strip = line.weeks * (CELL + CELL_GAP) - CELL_GAP
		-- The squares go where the words leave room, else the name and the count stay.
		local fits = 34 + W.Measure(line.name) + 12 + strip + 12 + countW <= w
		for n, cell in ipairs(line.cells) do
			cell:SetShown(fits and n <= line.weeks)
			cell:ClearAllPoints()
			cell:SetPoint("RIGHT", line, "RIGHT", -(countW + 12 + strip - CELL - (n - 1) * (CELL + CELL_GAP)), 1)
		end
		line:Show()
		y = y + SEASON_H
	end
	Place(row.seasonsNote, f, x, y + 8, w)
	return y + 8 + math.ceil(W.TextHeight(row.seasonsNote))
end

local function RefreshStats(row)
	local st = A.State()
	A.Arrange()
	local week = A.ThisWeek(st)
	row.shownStats = 0
	for _, block in ipairs(row.blocks) do
		Art.Emblem(block.emblem, block.theme)
		block.head.label:SetText(block.theme.name)
		W.TextColour(block.head.label, Art.Rgb(block.theme.colour))
		block.count = 0
		local daily = false
		for _, stat in ipairs(A.STATS) do
			local metric, words, theme, needs = stat[1], stat[2], stat[3], stat[4]
			local value = st.metrics[metric] or 0
			-- What this character can never do is left out, unless it was done once.
			if theme == block.theme.id and (value > 0 or needs == nil or A.BY_ID[needs].applies) then
				block.count = block.count + 1
				local line = block.lines[block.count] or StatLine(row.frame)
				block.lines[block.count] = line
				line.metric = metric
				line.label:SetText(words)
				-- A set or a best ever has no day to tell it by.
				local best = type(st.best[metric]) == "table" and st.best[metric].n or nil
				daily = daily or best ~= nil
				line.all:SetText(Num(value))
				line.week:SetText(best and Num(week[metric] or 0) or "")
				line.best:SetText(best and Num(best) or "")
			end
		end
		for i = block.count + 1, #block.lines do block.lines[i]:Hide() end
		-- No heads over columns that stand empty.
		block.head.week:SetShown(daily)
		block.head.best:SetShown(daily)
		row.shownStats = row.shownStats + block.count
	end
	row.regulars = A.Regulars(st, REGULARS)
	for i, one in ipairs(row.regulars) do
		local line = row.people[i] or StatLine(row.frame)
		row.people[i] = line
		line.label:SetText(one.name)
		line.all:SetText(Num(one.n))
		line.week:SetText("")
		line.best:SetText(one.last and one.last:gsub("^(%d%d%d%d)(%d%d)(%d%d)$", "%1-%2-%3") or "")
	end
	for i = #row.regulars + 1, #row.people do row.people[i]:Hide() end
	RefreshSeasons(row, st)
end

-- A line at its place: the figures' columns from the right, the words in what is left.
local function PlaceLine(line, f, x, y, width, height, labelX, wide)
	Place(line, f, x, y, width)
	line:SetHeight(height)
	local right = 0
	for i = #FIGURES, 1, -1 do
		local fs = line[FIGURES[i].key]
		local w = wide and i == #FIGURES and wide or FIGURE_W
		fs:ClearAllPoints()
		fs:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", -right, 8)
		fs:SetWidth(w)
		right = right + w
	end
	line.label:ClearAllPoints()
	line.label:SetPoint("BOTTOMLEFT", line, "BOTTOMLEFT", labelX or 0, 8)
	line.label:SetWidth(math.max(1, width - right - (labelX or 0) - 6))
	line:Show()
end

local function StatHeight(line, width)
	line.label:SetWidth(math.max(1, width - #FIGURES * FIGURE_W - 6))
	return math.max(STAT_H, math.ceil(W.TextHeight(line.label)) + 14)
end

KIND.achievementStats = {
	Build = function(row)
		row.blocks, row.people = {}, {}
		for _, theme in ipairs(A.THEMES) do
			for _, stat in ipairs(A.STATS) do
				if stat[3] == theme.id then
					row.blocks[#row.blocks + 1] = Block(row, theme)
					break
				end
			end
		end
		row.regularsHead = StatLine(row.frame, T.fonts.disabledSmall, T.hint)
		W.SetFont(row.regularsHead.label, T.fonts.label)
		W.TextColour(row.regularsHead.label, T.ink)
		row.regularsHead.label:SetText(L["Your regulars"])
		row.regularsHead.all:SetText(L["Days"])
		row.regularsHead.best:SetText(L["Last time"])
		row.regularsNote = W.Wrapping(W.Text(row.frame, T.fonts.normalSmall, T.hint))
		row.seasons = {}
		row.seasonsHead = W.Text(row.frame, T.fonts.label, T.ink)
		row.seasonsHead:SetText(L["Weeks kept"])
		row.seasonsNote = W.Wrapping(W.Text(row.frame, T.fonts.normalSmall, T.hint))
		row.seasonsNote:SetText(L["A week is kept when all three of its goals are done. %d of a season's weeks earn its seal, and a missed one costs nothing."]:format(A.SEAL_WEEKS))
		row.note = W.Wrapping(W.Text(row.frame, T.fonts.small, T.hint))
		row.note:SetText(L["Counted for this character and class. A person counts once a day, so standing at a nameplate never adds up."])
	end,
	Refresh = function(row) api:Guard("achievement statistics", RefreshStats, row) end,
	Layout = function(row, width)
		local f = row.frame
		local span = math.min(width, STATS_MAX)
		local cols = span >= TWO_COLUMNS and 2 or 1
		local w = math.floor((span - (cols - 1) * BLOCK_GAP) / cols)
		row.cols = cols
		local at = { 0, 0 }
		-- Each block where there is less above it, so the two sides end level.
		local function column() return cols == 2 and at[2] < at[1] and 2 or 1 end
		for _, block in ipairs(row.blocks) do
			local c = column()
			local x, y = (c - 1) * (w + BLOCK_GAP), at[c]
			PlaceLine(block.head, f, x, y, w, HEAD_H, 32)
			y = y + HEAD_H
			for i = 1, block.count do
				local line = block.lines[i]
				local h = StatHeight(line, w)
				PlaceLine(line, f, x, y, w, h)
				y = y + h
			end
			at[c] = y + 18
		end
		-- The regulars: a name, the days, the last of them.
		local c = column()
		local x, y = (c - 1) * (w + BLOCK_GAP), at[c]
		local wide = 92
		PlaceLine(row.regularsHead, f, x, y, w, HEAD_H, 0, wide)
		y = y + HEAD_H
		for i = 1, #row.regulars do
			PlaceLine(row.people[i], f, x, y, w, STAT_H, 0, wide)
			y = y + STAT_H
		end
		row.regularsNote:SetText(#row.regulars == 0
			and L["The people you return buffs to on two days or more. Kept on this computer, never shared."]
			or L["Kept on this computer, never shared."])
		Place(row.regularsNote, f, x, y + 8, w)
		at[c] = y + 8 + math.ceil(W.TextHeight(row.regularsNote)) + 18
		if row.seasonCount > 0 then
			c = column()
			at[c] = LayoutSeasons(row, (c - 1) * (w + BLOCK_GAP), at[c], w) + 18
		end
		y = math.max(at[1], at[2])
		Place(row.note, f, 0, y, math.min(width, 640))
		return y + math.ceil(W.TextHeight(row.note))
	end,
	Natural = function() return 420 end,
}
