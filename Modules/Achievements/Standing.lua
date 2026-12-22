-- Manners: Achievements -- where you stand. Over the board, in full:
--
--   * your rank's painted crest with its name, the bar to the next rank with
--     its words in it, the crests of all twelve ranks (the ones to come in
--     grey), and a line of figures;
--   * Next up: what is pinned, then what is closest to its next goal, each a
--     click away from its card on the board;
--   * This week: three small goals, how near the season's seal is, and the seals
--     earned at the end of the line;
--   * Earned lately: the last six, with the day each was earned and a dot on
--     what came since the page was last looked at.
--
-- With more than one character recorded, a switch at the top right tells of all of
-- them instead: each one's crest, points and last day, and what it all comes to.
--
-- Over the journal and the statistics, which tell of this character alone, only the
-- crest with the rank and its bar; over the settings nothing. All of it is as low as
-- it can be, so that the first cards stand on the first screen.
--
-- Nothing here runs on a timer but the second a tooltip waits: what is drawn is
-- set when the page is painted (Refresh) and placed when it is laid out.

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("achievements"), "Manners module API is missing")
local L = ns.L
local A = ns.Achievements
local W, Art = ns.WindowWidgets, A.Art
if not (W and W.KIND and Art) then return end
local T, KIND = W.Theme, W.KIND

local NEXT, RECENT = 3, 6
-- Narrower than this, Next up goes under the rank.
local SIDE_BY_SIDE, GUTTER = 640, 32
local CREST, CREST_SMALL, CREST_SHORT = 92, 76, 64
local BAR_H = 20
-- A crest on the ladder: as large as its step, between these; with less room
-- than the smaller the ladder is left out, and the step is told in words.
local STEP_MAX, STEP_MIN = 30, 20
local GOAL_H, GOAL_GAP, GOAL_SHIELD = 36, 4, 28
local LATELY, LATELY_CELL = 30, 106
local SEAL = 26
-- How wide the bar gets where it stands alone.
local SHORT_BAR = 460
local SWITCH_H = 26
local WEEK_GAP, WEEK_MIN = 10, 190
local CHARACTER_H, CHARACTER_MIN = 58, 330

local CARD_FILL = { 0.110, 0.102, 0.086 }
local CARD_HOVER = { 1, 1, 1, 0.04 }
-- The bar to the next rank: a gold deep enough for white words over it.
local RANK_FILL = { 0.576, 0.435, 0.157 }
local RANK_EDGE = { 0.365, 0.329, 0.267 }

---------------------------------------------------------------------------
-- tooltips
---------------------------------------------------------------------------

local function StepTip(step)
	local rank = step.rank
	if not rank then return false end
	GameTooltip:AddLine(rank.name, 1, 1, 1)
	GameTooltip:AddLine(step.reached and L["Reached, at %s points"]:format(Art.Num(rank.at))
		or L["At %s points"]:format(Art.Num(rank.at)), 0.82, 0.78, 0.71)
end

local function LatelyTip(b)
	local def = b.def
	if not def then return false end
	GameTooltip:AddLine(def.name, 1, 1, 1)
	GameTooltip:AddLine(def.desc, 0.82, 0.78, 0.71, true)
	if b.fresh:IsShown() then GameTooltip:AddLine(L["New since you last looked"], 0.94, 0.78, 0.42) end
end

local function GoalTip(b)
	if not b.def then return false end
	GameTooltip:AddLine(b.def.desc, 1, 1, 1, true)
end

local function ToCard(b)
	if b.def and A.GoTo then A.GoTo(b.def) end
end

-- What this week's goal waits for, where its switch is off; the words are on the page.
local function WeekTip(b)
	local waits = b.needs and A.SwitchWords(b.needs)
	if not waits then return false end
	GameTooltip:AddLine(waits, 1, 1, 1, true)
end

local function SealTip(b)
	local season = b.season
	if not season then return false end
	GameTooltip:AddLine(season.name, 1, 1, 1)
	GameTooltip:AddLine(L["%d of %d weeks counted"]:format(season.kept, #season.weeks), 0.82, 0.78, 0.71)
end

---------------------------------------------------------------------------
-- building it
---------------------------------------------------------------------------

-- This character, or all of them.
local function Switch(row, account, words)
	local b = Art.Choice(row.frame, function()
		A.SetView("account", account)
		Art.Repaint()
		W.Relayout(row)
	end)
	b.account = account
	b.label:SetText(words)
	b.label:SetPoint("CENTER", b, "CENTER", 0, 1)
	b.label:SetJustifyH("CENTER")
	return b
end

-- One of this week's three: its kind's emblem, what to do, a bar and the count.
local function WeekGoal(f)
	local b = CreateFrame("Frame", nil, f)
	b:EnableMouse(true)
	Art.Later(b, WeekTip)
	b.emblem = b:CreateTexture(nil, "ARTWORK")
	b.emblem:SetSize(30, 30)
	b.emblem:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -2)
	b.words = W.Wrapping(W.Text(b, T.fonts.normalSmall, T.ink))
	if b.words.SetMaxLines then b.words:SetMaxLines(2) end
	b.count = W.Text(b, T.fonts.disabledSmall, T.inkSoft)
	b.count:SetWordWrap(false)
	b.count:SetJustifyH("RIGHT")
	b.bar = Art.Bar(b)
	b.bar:SetHeight(4)
	return b
end

local function SeasonSeal(row)
	local b = CreateFrame("Frame", nil, row.frame)
	b:SetSize(SEAL, SEAL)
	b:EnableMouse(true)
	b.shield = Art.Shield(b, SEAL)
	b.shield:SetPoint("CENTER", b, "CENTER", 0, 0)
	Art.Later(b, SealTip)
	return b
end

-- One character: the crest of its rank, its name in its class's colour, the rank,
-- its points and the last day of good manners.
local function Character(row)
	local b = CreateFrame("Frame", nil, row.frame)
	b:SetHeight(CHARACTER_H)
	b.fill = W.Solid(b, "BACKGROUND", 0, CARD_FILL)
	b.fill:SetAllPoints(b)
	b.edges = W.Border(b, T.rule)
	b.crest = b:CreateTexture(nil, "ARTWORK")
	b.crest:SetSize(46, 46)
	b.crest:SetPoint("LEFT", b, "LEFT", 8, 0)
	b.name = W.Text(b, T.fonts.label, T.ink)
	b.name:SetWordWrap(false)
	b.name:SetPoint("TOPLEFT", b, "TOPLEFT", 64, -11)
	b.rank = W.Text(b, T.fonts.normalSmall, T.inkSoft)
	b.rank:SetWordWrap(false)
	b.rank:SetPoint("TOPLEFT", b, "TOPLEFT", 64, -32)
	b.worth = W.Text(b, T.fonts.label, T.ink)
	b.worth:SetWordWrap(false)
	b.worth:SetJustifyH("RIGHT")
	b.worth:SetPoint("TOPRIGHT", b, "TOPRIGHT", -12, -11)
	b.last = W.Text(b, T.fonts.disabledSmall, T.hint)
	b.last:SetWordWrap(false)
	b.last:SetJustifyH("RIGHT")
	b.last:SetPoint("TOPRIGHT", b, "TOPRIGHT", -12, -32)
	return b
end

local function Step(f)
	local step = CreateFrame("Frame", nil, f)
	step:EnableMouse(true)
	step.crest = step:CreateTexture(nil, "ARTWORK")
	step.crest:SetAllPoints(step)
	-- Under the rank held now.
	step.mark = W.Solid(step, "ARTWORK", 0, T.gold)
	step.mark:SetPoint("TOPLEFT", step, "BOTTOMLEFT", 2, -3)
	step.mark:SetPoint("TOPRIGHT", step, "BOTTOMRIGHT", -2, -3)
	step.mark:SetHeight(2)
	Art.Later(step, StepTip)
	return step
end

-- One of Next up: a flat card that opens the board at its achievement.
local function Goal(f)
	local b = Art.Hit(f, ToCard)
	b:SetHeight(GOAL_H)
	b.fill = W.Solid(b, "BACKGROUND", 0, CARD_FILL)
	b.fill:SetAllPoints(b)
	b.edges = W.Border(b, T.rule)
	W.Solid(b, "HIGHLIGHT", nil, CARD_HOVER):SetAllPoints(b)
	b.shield = Art.Shield(b, GOAL_SHIELD)
	b.shield:SetPoint("LEFT", b, "LEFT", 6, 0)
	b.name = W.Text(b, T.fonts.normalSmall, T.ink)
	b.name:SetWordWrap(false)
	b.count = W.Text(b, T.fonts.disabledSmall, T.inkSoft)
	b.count:SetWordWrap(false)
	b.count:SetJustifyH("RIGHT")
	b.star = Art.Star(b, 14)
	b.star:SetPoint("TOPRIGHT", b, "TOPRIGHT", -3, -3)
	b.bar = Art.Bar(b)
	b.bar:SetHeight(4)
	Art.Later(b, GoalTip)
	return b
end

local function Lately(f)
	local b = Art.Hit(f, ToCard)
	b:SetSize(LATELY_CELL - 6, LATELY)
	W.Solid(b, "HIGHLIGHT", nil, CARD_HOVER):SetAllPoints(b)
	b.shield = Art.Shield(b, LATELY)
	b.shield:SetPoint("LEFT", b, "LEFT", 0, 0)
	b.day = W.Text(b, T.fonts.disabledSmall, T.hint)
	b.day:SetWordWrap(false)
	b.day:SetPoint("LEFT", b.shield, "RIGHT", 4, 0)
	b.fresh = Art.Dot(b.shield, 11, T.gold)
	b.fresh:SetPoint("TOPRIGHT", b.shield, "TOPRIGHT", 1, 1)
	Art.Later(b, LatelyTip)
	return b
end

-- What was new has been seen once the page goes. A paint may put the row away
-- and bring it back within the frame, which is no going: what counts as new is
-- settled when the page comes (row.since) and let go a frame after it went.
local function Came(row)
	if row.since or not A.Active() then return end
	local st = A.State()
	-- Never looked at: whatever an older version had earned is no news.
	row.since = tonumber(st.seen) or tonumber(st.migratedAt) or 0
end

local function Gone(row)
	if not row.since or row.frame:IsVisible() then return end
	row.since = nil
	-- The page opens on this character.
	A.SetView("account", false)
	if A.Active() then A.State().seen = time() end
end

local function Went(row)
	C_Timer.After(0, function() api:Guard("achievements seen", Gone, row) end)
end

local shown
local function BuildStanding(row)
	local f = row.frame
	row.crest = f:CreateTexture(nil, "ARTWORK")
	row.over = W.Text(f, T.fonts.normalSmall, T.hint)
	row.over:SetWordWrap(false)
	row.rank = W.Wrapping(Art.Size(W.Text(f, T.fonts.large, T.ink), T.titleSize))
	row.rankBar = Art.Bar(f, RANK_FILL)
	row.rankBar.edge = W.Border(row.rankBar, RANK_EDGE)
	row.rankText = W.Text(row.rankBar, T.fonts.normalSmall, T.white)
	row.rankText:SetJustifyH("CENTER")
	row.rankText:SetWordWrap(false)
	row.ladder = {}
	for i = 1, #A.Ladder(0) do row.ladder[i] = Step(f) end
	row.facts = W.Wrapping(W.Text(f, T.fonts.normalSmall, T.inkSoft))
	row.nextTitle = W.Text(f, T.fonts.label, T.ink)
	row.nextTitle:SetText(L["Next up"])
	row.nextNone = W.Wrapping(W.Text(f, T.fonts.small, T.hint))
	row.nextNone:SetText(L["Every achievement you can see is complete. Well done."])
	row.next = {}
	for i = 1, NEXT do row.next[i] = Goal(f) end
	row.rule = W.Solid(f, "BORDER", 0, T.line2)
	row.rule:SetHeight(1)
	row.weekTitle = W.Text(f, T.fonts.label, T.ink)
	row.weekTitle:SetText(L["This week"])
	row.weekNote = W.Wrapping(W.Text(f, T.fonts.disabledSmall, T.hint))
	row.week = {}
	for i = 1, 3 do row.week[i] = WeekGoal(f) end
	row.weekRule = W.Solid(f, "BORDER", 0, T.line2)
	row.weekRule:SetHeight(1)
	row.seals, row.characters = {}, {}
	row.sealWords = W.Text(f, T.fonts.disabledSmall, T.hint)
	row.sealWords:SetWordWrap(false)
	row.switches = { Switch(row, false, L["This character"]), Switch(row, true, L["All characters"]) }
	row.recentTitle = W.Text(f, T.fonts.label, T.ink)
	row.recentTitle:SetText(L["Earned lately"])
	row.recentNone = W.Wrapping(W.Text(f, T.fonts.small, T.hint))
	row.recent = {}
	for i = 1, RECENT do row.recent[i] = Lately(f) end
	f:SetScript("OnShow", function() api:Guard("achievements seen", Came, row) end)
	f:SetScript("OnHide", function() api:Guard("achievements seen", Went, row) end)
	shown = row
end

-- Whether the page is what the window shows: where you stand is over every tab
-- that tells of a count.
function A.OnScreen()
	return shown ~= nil and shown.frame:IsVisible() == true
end

-- The tab in view, by the key of its first section, or nil before there is one. As
-- chosen, where the page was not painted yet.
local BOARD_TAB, SETTINGS_TAB = "achievements.board", "achievements.notifications"
local function Tab()
	local UI = ns.WindowUI
	if not (UI and UI.SubInView) then return nil end
	local sub = UI.SubInView("achievements")
	return sub and sub.key or type(UI.subOf) == "table" and UI.subOf.achievements or nil
end

function A.OverSettings() return Tab() == SETTINGS_TAB end

---------------------------------------------------------------------------
-- what it says
---------------------------------------------------------------------------

local function Figures(st, stand)
	local facts = { L["%d of %d goals reached"]:format(stand.goals, stand.allGoals),
		L["%d of %d complete"]:format(stand.done, stand.listed),
		L["%d of %d hidden found"]:format(stand.found, stand.hidden) }
	local weeks = A.WeeksInARow(st)
	if weeks > 1 then facts[#facts + 1] = L["%d weeks in a row"]:format(weeks) end
	return facts
end

-- The figures on as many lines as they need, none broken inside.
local function PlaceFigures(fs, figures, width)
	local text, line = "", ""
	for i, figure in ipairs(figures) do
		local longer = i == 1 and figure or line .. "  \194\183  " .. figure
		fs:SetText(longer)
		if i > 1 and W.Measure(fs) > width then
			text, line = text .. line .. "\n", figure
		else
			line = longer
		end
	end
	fs:SetText(text .. line)
end

local function RefreshRank(row, st, stand)
	local points, at = stand.points, stand.rank
	local rank, nextRank = stand.ladder[at], stand.ladder[at + 1]
	Art.Put(row.crest, Art.Crest(at))
	row.over:SetText(L["Your standing"] .. "  \194\183  " .. L["Rank %d of %d"]:format(at, #stand.ladder))
	row.rank:SetText(rank.name)
	if nextRank then
		-- As full as its words say: a share of the points the next rank asks for.
		row.rankBar.share = points / math.max(1, nextRank.at)
		row.rankText:SetText(L["%s / %s points to %s"]:format(Art.Num(points), Art.Num(nextRank.at), nextRank.name))
	else
		row.rankBar.share = 1
		local beyond = points - rank.at
		row.rankText:SetText(beyond > 0 and L["%s points, %s past the highest rank"]:format(Art.Num(points), Art.Num(beyond))
			or L["%s points, the highest rank"]:format(Art.Num(points)))
	end
	for i, step in ipairs(row.ladder) do
		step.rank, step.reached = stand.ladder[i], i <= at
		Art.Put(step.crest, Art.Crest(i))
		step.crest:SetDesaturated(not step.reached)
		step.crest:SetAlpha(step.reached and 1 or 0.32)
		step.mark:SetShown(i == at)
	end
	row.figures = Figures(st, stand)
	row.points, row.rankAt = points, at
end

local function RefreshNext(row, st)
	local list = A.NextUp(st, NEXT)
	row.nextCount = #list
	for i, b in ipairs(row.next) do
		local def = list[i]
		b.def = def
		if def then
			local pinned = A.IsPinned(st, def)
			Art.DressShield(b.shield, def, st)
			b.name:SetText(def.name)
			b.count:SetText(L["%s / %s"]:format(Art.Num(A.Value(st, def)), Art.Num(def.goals[A.TierOf(st, def) + 1])))
			b.bar.share = A.Closeness(st, def)
			W.Colour(b.bar.fill, Art.Rgb(A.THEME[def.theme].colour))
			-- Only a pinned one has its star here, to take the pin off.
			Art.StarLook(b.star, def, pinned)
			b.star:SetShown(pinned)
		end
	end
end

local function RefreshLately(row, st)
	local earned = {}
	for _, def in ipairs(A.DEFS) do
		if A.TierOf(st, def) > 0 and st.when[def.id] then earned[#earned + 1] = def end
	end
	table.sort(earned, function(a, b)
		if st.when[a.id] ~= st.when[b.id] then return st.when[a.id] > st.when[b.id] end
		return a.order < b.order
	end)
	row.recentCount = math.min(RECENT, #earned)
	row.recentNone:SetText(A.CanDo("gift") and L["Nothing earned yet. Return a favour to begin."]
		or L["Nothing earned yet. Thank somebody for a buff to begin."])
	for i, b in ipairs(row.recent) do
		local def = earned[i]
		b.def = def
		if def then
			Art.DressShield(b.shield, def, st)
			b.day:SetText(Art.Dated(st.when[def.id]))
			b.fresh:SetShown(st.when[def.id] > (row.since or 0))
		end
	end
end

local function RefreshWeek(row, st)
	local week = A.Week(st)
	row.weekCount = week and #week.goals or 0
	row.sealCount = 0
	row.sealWords:Hide()
	if not week then
		-- No layout of the week comes after this to put them away.
		for _, b in ipairs(row.seals) do b:Hide() end
		return
	end
	for i, b in ipairs(row.week) do
		local goal = week.goals[i]
		if goal then
			local theme = A.THEME[goal.theme]
			Art.Emblem(b.emblem, theme)
			b.words:SetText(goal.words)
			b.needs = goal.needs
			b.count:SetText(L["%s / %s"]:format(Art.Num(goal.n), Art.Num(goal.goal)))
			W.TextColour(b.count, goal.done and T.green or T.inkSoft)
			b.bar.share = goal.n / goal.goal
			W.Colour(b.bar.fill, Art.Rgb(theme.colour))
		end
	end
	local note = week.over and L["All three reached: this week counts."] or L["Reach all three and the week counts."]
	if week.kept < week.asks then
		note = note .. " " .. L["%d of %d weeks for the %s seal."]:format(week.kept, week.asks, week.season.name)
	end
	row.weekNote:SetText(note)
	for _, season in ipairs(A.Seasons(st)) do
		if season.sealed then
			row.sealCount = row.sealCount + 1
			local b = row.seals[row.sealCount] or SeasonSeal(row)
			row.seals[row.sealCount] = b
			b.season = season
			Art.DressSeal(b.shield, season)
		end
	end
end

-- The class in the client's own words, for a character whose name it withheld.
local function ClassName(class)
	local names = _G.LOCALIZED_CLASS_NAMES_MALE
	return type(names) == "table" and type(names[class]) == "string" and names[class] or class
end
A.ClassName = ClassName

local function ClassColour(class)
	local colours = _G.RAID_CLASS_COLORS
	local c = type(colours) == "table" and colours[class]
	if type(c) == "table" and type(c.r) == "number" then return { c.r, c.g, c.b } end
	return T.ink
end

-- Everybody on this account, and what they come to together.
local function RefreshCharacters(row, everybody)
	local ladder, points, people, helped = A.Ladder(0), 0, 0, {}
	for i, one in ipairs(everybody) do
		local b = row.characters[i] or Character(row)
		row.characters[i] = b
		Art.Put(b.crest, Art.Crest(math.min(one.rank, #ladder)))
		b.name:SetText(one.who or one.mine and L["This character"] or ClassName(one.class))
		W.TextColour(b.name, ClassColour(one.class))
		b.rank:SetText(ladder[math.min(one.rank, #ladder)].name)
		b.worth:SetText(L["%s points"]:format(Art.Num(one.points)))
		b.last:SetText(one.last and L["Last on %s"]:format((one.last:gsub("^(%d%d%d%d)(%d%d)(%d%d)$", "%1-%2-%3"))) or "")
		W.BorderColour(b.edges, one.mine and T.edgeHi or T.rule)
		points = points + one.points
		for name in pairs(type(one.st.people) == "table" and one.st.people or {}) do
			if not helped[name] then helped[name], people = true, people + 1 end
		end
	end
	row.figures = { L["%s points together"]:format(Art.Num(points)), L["%s different people helped"]:format(Art.Num(people)) }
end

local function RefreshStanding(row)
	local st = A.State()
	local everybody = A.Characters()
	row.short = (Tab() or BOARD_TAB) ~= BOARD_TAB
	row.many = #everybody > 1 and not row.short
	row.account = row.many and A.session.account
	for _, b in ipairs(row.switches) do Art.ChoiceLook(b, b.account == row.account) end
	row.characterCount = row.account and #everybody or 0
	Came(row)
	if row.account then return RefreshCharacters(row, everybody) end
	RefreshRank(row, st, A.Standing(st))
	if row.short then return end
	RefreshNext(row, st)
	RefreshWeek(row, st)
	RefreshLately(row, st)
end

---------------------------------------------------------------------------
-- where it goes
---------------------------------------------------------------------------

local function Place(region, f, x, y, width)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
	if width then region:SetWidth(math.max(1, width)) end
end

-- The crest with the rank and the bar beside it, from `top` down; answers where the
-- words start and where they end.
local function LayoutCrest(row, crest, width, top)
	local f = row.frame
	row.crest:SetSize(crest, crest)
	Place(row.crest, f, 0, top)
	local x = crest + 16
	local room = width - x
	local y = top
	Place(row.over, f, x, y, room)
	y = y + math.ceil(W.TextHeight(row.over)) + 1
	Place(row.rank, f, x, y, room)
	y = y + math.ceil(W.TextHeight(row.rank)) + 5
	Place(row.rankBar, f, x, y)
	row.rankBar:SetHeight(BAR_H)
	Art.BarWidth(row.rankBar, room)
	row.rankText:ClearAllPoints()
	row.rankText:SetPoint("CENTER", row.rankBar, "CENTER", 0, 0)
	row.rankText:SetWidth(math.max(1, room - 8))
	return x, y + BAR_H
end

-- The crest, the rank, the bar, the figures under it, and the ladder under them
-- all, from `top` down. Answers where it ends.
local function LayoutRank(row, width, top)
	local f = row.frame
	local crest = width < 380 and CREST_SMALL or CREST
	local x, y = LayoutCrest(row, crest, width, top)
	local room = width - x
	y = y + 6
	PlaceFigures(row.facts, row.figures, room)
	Place(row.facts, f, x, y, room)
	y = math.max(top + crest, y + math.ceil(W.TextHeight(row.facts))) + 8
	local cell = math.floor(width / #row.ladder)
	local size = math.min(STEP_MAX, cell - 3)
	row.laddered = size >= STEP_MIN
	for i, step in ipairs(row.ladder) do
		step:SetShown(row.laddered)
		step:SetSize(size, size)
		Place(step, f, (i - 1) * cell + math.floor((cell - size) / 2), y)
	end
	if row.laddered then y = y + size + 5 end
	return y
end

local function LayoutNext(row, x, y, width)
	local f = row.frame
	Place(row.nextTitle, f, x, y)
	y = y + math.ceil(W.TextHeight(row.nextTitle)) + 6
	-- Clear of the switch beside the words.
	if row.many and x > 0 then y = math.max(y, SWITCH_H + 5) end
	row.nextNone:SetShown(row.nextCount == 0)
	if row.nextCount == 0 then
		Place(row.nextNone, f, x, y, width)
		y = y + math.ceil(W.TextHeight(row.nextNone)) + GOAL_GAP
	end
	for i, b in ipairs(row.next) do
		b:SetShown(i <= row.nextCount)
		if i <= row.nextCount then
			Place(b, f, x, y, width)
			local left = 6 + GOAL_SHIELD + 8
			local right = b.star:IsShown() and 27 or 10
			local countW = math.ceil(W.Measure(b.count)) + 2
			b.count:ClearAllPoints()
			b.count:SetPoint("TOPRIGHT", b, "TOPRIGHT", -right, -7)
			b.count:SetWidth(countW)
			b.name:ClearAllPoints()
			b.name:SetPoint("TOPLEFT", b, "TOPLEFT", left, -7)
			b.name:SetWidth(math.max(1, width - left - right - countW - 8))
			b.bar:ClearAllPoints()
			b.bar:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", left, 7)
			Art.BarWidth(b.bar, width - left - 10)
			y = y + GOAL_H + GOAL_GAP
		end
	end
	return y - GOAL_GAP
end

-- A line of words with what all three are for and, at its end, the seasons' seals,
-- the newest first, as many as there is room for; under it the three side by side
-- where they fit, else under each other.
local function LayoutWeek(row, y, width)
	local f = row.frame
	local x = math.ceil(W.Measure(row.weekTitle)) + 16
	local noteW = math.ceil(W.Measure(row.weekNote)) + 2
	local titleH = math.ceil(W.TextHeight(row.weekTitle))
	local seals = math.min(row.sealCount, math.max(1, math.floor((width - x) / 2 / (SEAL + 4))))
	local sealsW = seals * (SEAL + 4)
	for i, b in ipairs(row.seals) do
		b:SetShown(i <= seals)
		if i <= seals then Place(b, f, width - sealsW + 4 + (i - 1) * (SEAL + 4), y) end
	end
	local high = math.max(titleH, seals > 0 and SEAL or 0)
	Place(row.weekTitle, f, 0, y + math.floor((high - titleH) / 2))
	-- What they are, where the note leaves room to say it.
	row.sealWords:SetText(seals > 1 and L["Season seals"] or L["Season seal"])
	local wordsW = math.ceil(W.Measure(row.sealWords)) + 2
	row.sealWords:SetShown(seals > 0 and x + noteW + 24 + wordsW + sealsW <= width)
	Place(row.sealWords, f, width - sealsW - wordsW - 2, y + math.floor((high - W.TextHeight(row.sealWords)) / 2) + 1, wordsW)
	if x + noteW + sealsW + 12 <= width then
		Place(row.weekNote, f, x, y + math.floor((high - W.TextHeight(row.weekNote)) / 2) + 1, noteW)
		y = y + high + 8
	else
		y = y + high + 4
		Place(row.weekNote, f, 0, y, width)
		y = y + math.ceil(W.TextHeight(row.weekNote)) + 8
	end
	local cols = math.max(1, math.min(row.weekCount, math.floor((width + WEEK_GAP) / (WEEK_MIN + WEEK_GAP))))
	local w = math.floor((width - (cols - 1) * 24) / cols)
	-- As tall as the longest words among them need.
	local tall = 0
	for i = 1, row.weekCount do
		row.week[i].words:SetWidth(math.max(1, w - 38))
		tall = math.max(tall, math.ceil(W.TextHeight(row.week[i].words)))
	end
	high = math.max(32, tall + 16)
	for i = 1, row.weekCount do
		local b = row.week[i]
		Place(b, f, (i - 1) % cols * (w + 24), y + math.floor((i - 1) / cols) * (high + WEEK_GAP), w)
		b:SetHeight(high)
		local countW = math.ceil(W.Measure(b.count)) + 2
		b.words:ClearAllPoints()
		b.words:SetPoint("TOPLEFT", b, "TOPLEFT", 38, 0)
		b.bar:ClearAllPoints()
		b.bar:SetPoint("TOPLEFT", b, "TOPLEFT", 38, -(tall + 9))
		Art.BarWidth(b.bar, w - 38 - countW - 8)
		b.count:ClearAllPoints()
		b.count:SetPoint("TOPRIGHT", b, "TOPRIGHT", 0, -(tall + 4))
		b.count:SetWidth(countW)
	end
	return y + math.ceil(row.weekCount / cols) * (high + WEEK_GAP) - WEEK_GAP
end

-- The two choices, their right end at the page's; answers their width.
local function LayoutSwitch(row, width)
	local x = width
	for i = #row.switches, 1, -1 do
		local b = row.switches[i]
		b:SetShown(row.many)
		b:SetSize(math.ceil(W.Measure(b.label)) + 22, SWITCH_H)
		x = x - b:GetWidth()
		Place(b, row.frame, x, 0)
		x = x - 4
	end
	return row.many and width - x or 0
end

local function LayoutCharacters(row, y, width)
	local cols = width >= CHARACTER_MIN * 2 + WEEK_GAP and 2 or 1
	local w = math.floor((width - (cols - 1) * WEEK_GAP) / cols)
	for i, b in ipairs(row.characters) do
		b:SetShown(i <= row.characterCount)
		if i <= row.characterCount then
			Place(b, row.frame, (i - 1) % cols * (w + WEEK_GAP), y + math.floor((i - 1) / cols) * (CHARACTER_H + 8), w)
			local pointsW, lastW = math.ceil(W.Measure(b.worth)) + 2, math.ceil(W.Measure(b.last)) + 2
			b.worth:SetWidth(pointsW)
			b.last:SetWidth(lastW)
			b.name:SetWidth(math.max(1, w - 64 - pointsW - 22))
			b.rank:SetWidth(math.max(1, w - 64 - lastW - 22))
		end
	end
	return y + math.ceil(row.characterCount / cols) * (CHARACTER_H + 8) - 8
end

-- Everything that tells of this character alone, shown or put away as one; what
-- its own layout shows or hides stands after this. `rank`: the crest, the rank and
-- its bar, which stand alone over the journal and the statistics.
local function ShowOwn(row, on, rank)
	for _, region in ipairs({ row.crest, row.rank, row.rankBar }) do region:SetShown(rank) end
	row.facts:SetShown(not row.short)
	for _, region in ipairs({ row.rule, row.nextTitle, row.recentTitle }) do region:SetShown(on) end
	for _, region in ipairs({ row.weekTitle, row.weekNote, row.weekRule, row.week[1], row.week[2], row.week[3] }) do
		region:SetShown(on and row.weekCount > 0)
	end
	if on then return end
	for _, list in ipairs({ row.ladder, row.next, row.recent, row.seals }) do
		for _, b in ipairs(list) do b:Hide() end
	end
	row.nextNone:Hide()
	row.recentNone:Hide()
	row.sealWords:Hide()
end

local function LayoutAccount(row, width)
	local f = row.frame
	row.over:SetText(L["Your characters"])
	local y = row.switchW + 150 > width and SWITCH_H + 8 or 5
	Place(row.over, f, 0, y, width - row.switchW - 12)
	y = math.max(SWITCH_H, y + math.ceil(W.TextHeight(row.over))) + 6
	PlaceFigures(row.facts, row.figures, width)
	Place(row.facts, f, 0, y, width)
	y = y + math.ceil(W.TextHeight(row.facts)) + 12
	return LayoutCharacters(row, y, width) + 8
end

local function LayoutLately(row, y, width)
	local f = row.frame
	local count = row.recentCount
	Place(row.recentTitle, f, 0, y + (count > 0 and math.floor((LATELY - W.TextHeight(row.recentTitle)) / 2) or 0))
	local titleW = math.ceil(W.Measure(row.recentTitle)) + 20
	row.recentNone:SetShown(count == 0)
	for i, b in ipairs(row.recent) do b:SetShown(i <= count) end
	if count == 0 then
		local beside = titleW + W.Measure(row.recentNone) <= width
		local x = beside and titleW or 0
		if not beside then y = y + math.ceil(W.TextHeight(row.recentTitle)) + 6 end
		Place(row.recentNone, f, x, y + (beside and 1 or 0), width - x)
		return y + math.ceil(W.TextHeight(row.recentNone)) + 1
	end
	local x = titleW
	local cols = math.floor((width - x) / LATELY_CELL)
	if cols < math.min(3, count) then
		x, y = 0, y + LATELY
		cols = math.max(1, math.floor(width / LATELY_CELL))
	end
	for i = 1, count do
		Place(row.recent[i], f, x + (i - 1) % cols * LATELY_CELL, y + math.floor((i - 1) / cols) * (LATELY + 8))
	end
	return y + math.ceil(count / cols) * (LATELY + 8) - 8
end

local function LayoutStanding(row, width)
	row.switchW = LayoutSwitch(row, width)
	ShowOwn(row, not (row.account or row.short), not row.account)
	for _, b in ipairs(row.characters) do b:Hide() end
	if row.short then
		local _, y = LayoutCrest(row, CREST_SHORT, math.min(width, CREST_SHORT + 16 + SHORT_BAR), 0)
		return math.max(CREST_SHORT, y) + 4
	end
	if row.account then return LayoutAccount(row, width) end
	local beside = width >= SIDE_BY_SIDE
	local leftW = beside and math.floor((width - GUTTER) * 0.55) or width
	-- The switch stands over Next up, or over everything where that is under the rank.
	local down = row.many and SWITCH_H + 10 or 0
	local y = LayoutRank(row, leftW, beside and 0 or down)
	if beside then
		local nextW = math.min(560, width - leftW - GUTTER)
		local room = math.ceil(W.Measure(row.nextTitle)) + 12 + row.switchW <= nextW
		y = math.max(y, LayoutNext(row, leftW + GUTTER, row.many and (room and 6 or down) or 0, nextW))
	else
		y = LayoutNext(row, 0, y + 14, width)
	end
	y = y + 10
	if row.weekCount > 0 then
		Place(row.weekRule, row.frame, 0, y, width)
		y = LayoutWeek(row, y + 9, width) + 9
	end
	Place(row.rule, row.frame, 0, y, width)
	return LayoutLately(row, y + 8, width)
end

KIND.achievementStanding = {
	Build = BuildStanding,
	Refresh = function(row) api:Guard("achievement standing", RefreshStanding, row) end,
	Layout = LayoutStanding,
	Natural = function() return 420 end,
}
