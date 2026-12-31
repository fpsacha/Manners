-- Manners: Achievements -- where you stand, over everything else on the page: the twelve candles
-- of the ranks, as many lit as this character has, the newest with the larger flame; then the
-- rank's name, the bar to the next with its words, and a line of figures. What is next, this
-- week's three and the last ones earned stand under it as lists (Goals.lua).
--
-- With more than one character recorded, a switch at the top right tells of all of them instead:
-- each one's class, rank, points and last day, and what it all comes to.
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

local BAR_H, SWITCH_H, GAP = 5, 28, 12
local CHARACTER_H, CHARACTER_MIN, FACE = 70, 330, 46
-- The bar to the next rank, as every other bar of the window.
local RANK_FILL = { 0.745, 0.525, 0.282 }

local function Measures() return ns.WindowUI.Measures() end

---------------------------------------------------------------------------
-- building it
---------------------------------------------------------------------------

local function StepTip(step)
	local rank = step.rank
	if not rank then return false end
	GameTooltip:AddLine(rank.name, 1, 1, 1)
	GameTooltip:AddLine(step.reached and L["Reached, at %s points"]:format(Art.Num(rank.at))
		or L["At %s points"]:format(Art.Num(rank.at)), 0.82, 0.78, 0.71)
end

-- This character, or all of them.
local function Switch(row, account, words)
	local b = Art.Choice(row.frame, function()
		A.SetView("account", account)
		Art.Repaint()
		W.Relayout(row)
	end)
	b.account = account
	b.label:SetText(words)
	b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.label:SetJustifyH("CENTER")
	return b
end

-- One character: its class, its name in the class's colour, the rank, its points and the last
-- day of good manners.
local function Character(row)
	local b = CreateFrame("Frame", nil, row.frame)
	b.rule = W.Solid(b, "BORDER", nil, T.rule)
	b.rule:SetHeight(1)
	b.rule:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
	b.rule:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
	b.face = W.Face(b)
	b.face:Lay(FACE)
	b.face:SetPoint("LEFT", b, "LEFT", 3, 0)
	b.name = W.Text(b, T.fonts.label, T.ink)
	b.rank = W.Text(b, T.fonts.small, T.hint)
	b.name:SetPoint("BOTTOMLEFT", b, "LEFT", FACE + 17, 0)
	b.rank:SetPoint("TOPLEFT", b, "LEFT", FACE + 17, -1)
	b.worth = W.Text(b, T.fonts.label, T.ink)
	b.last = W.Text(b, T.fonts.small, T.hint)
	b.worth:SetPoint("BOTTOMRIGHT", b, "RIGHT", 0, 0)
	b.last:SetPoint("TOPRIGHT", b, "RIGHT", 0, -1)
	for _, fs in ipairs({ b.name, b.rank, b.worth, b.last }) do fs:SetWordWrap(false) end
	b.worth:SetJustifyH("RIGHT")
	b.last:SetJustifyH("RIGHT")
	return b
end

-- What was new has been seen once the page goes. A paint may put the row away
-- and bring it back within the frame, which is no going: what counts as new is
-- settled when the page comes (row.since) and let go a frame after it went.
local shown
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

-- When the page was last looked at, for what has come since (Goals.lua).
function A.Since()
	if shown and shown.since then return shown.since end
	local st = A.State()
	return tonumber(st.seen) or tonumber(st.migratedAt) or 0
end

local function BuildStanding(row)
	local f = row.frame
	row.candles = {}
	for i = 1, #A.Ladder(0) do
		local step = CreateFrame("Frame", nil, f)
		step:EnableMouse(true)
		step.candle = W.Candle(step)
		Art.Later(step, StepTip)
		row.candles[i] = step
	end
	row.rank = W.Text(f, T.fonts.large, T.heading)
	row.over = W.Text(f, T.fonts.small, T.inkSoft)
	row.over:SetWordWrap(false)
	-- The window's thin bar, its words at its end.
	row.rankBar = Art.Bar(f, RANK_FILL)
	W.Colour(row.rankBar.track, W.TRACK)
	row.rankText = W.Text(row.rankBar, T.fonts.small, T.inkSoft)
	row.rankText:SetJustifyH("RIGHT")
	row.rankText:SetWordWrap(false)
	row.rankText:SetPoint("LEFT", row.rankBar, "RIGHT", 14, 0)
	row.facts = W.Wrapping(W.Text(f, T.fonts.small, T.hint))
	row.characters = {}
	row.switches = { Switch(row, false, L["This character"]), Switch(row, true, L["All characters"]) }
	f:SetScript("OnShow", function() api:Guard("achievements seen", Came, row) end)
	f:SetScript("OnHide", function() api:Guard("achievements seen", Went, row) end)
	shown = row
end

-- Whether the page is what the window shows.
function A.OnScreen()
	return shown ~= nil and shown.frame:IsVisible() == true
end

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
	row.over:SetText(L["Rank %d of %d"]:format(at, #stand.ladder))
	row.rank:SetText(rank.name)
	if nextRank then
		-- As full as its words say: a share of the points the next rank asks for.
		row.rankBar.share = points / math.max(1, nextRank.at)
		row.rankText:SetText(L["%s of %s points to %s"]:format(Art.Num(points), Art.Num(nextRank.at), nextRank.name))
	else
		row.rankBar.share = 1
		local beyond = points - rank.at
		row.rankText:SetText(beyond > 0 and L["%s points, %s past the highest rank"]:format(Art.Num(points), Art.Num(beyond))
			or L["%s points, the highest rank"]:format(Art.Num(points)))
	end
	for i, step in ipairs(row.candles) do step.rank, step.reached, step.newest = stand.ladder[i], i <= at, i == at end
	row.figures = Figures(st, stand)
	row.points, row.rankAt = points, at
end

-- The class in the client's own words, for a character whose name it withheld.
local function ClassName(class)
	local names = _G.LOCALIZED_CLASS_NAMES_MALE
	return type(names) == "table" and type(names[class]) == "string" and names[class] or class
end
A.ClassName = ClassName

-- Everybody on this account, and what they come to together.
local function RefreshCharacters(row, everybody)
	local ladder, points, people, helped = A.Ladder(0), 0, 0, {}
	for i, one in ipairs(everybody) do
		local b = row.characters[i] or Character(row)
		row.characters[i] = b
		b.face:Show_({ class = one.class })
		W.SetName(b.name, one.who or one.mine and L["This character"] or ClassName(one.class))
		local r, g, blue = W.ClassInk(one.class)
		b.name:SetTextColor(r, g, blue, 1)
		b.rank:SetText(ladder[math.min(one.rank, #ladder)].name)
		b.worth:SetText(L["%s points"]:format(Art.Num(one.points)))
		b.last:SetText(one.last and L["Last on %s"]:format((one.last:gsub("^(%d%d%d%d)(%d%d)(%d%d)$", "%1-%2-%3"))) or "")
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
	row.many = #everybody > 1
	row.account = row.many and A.session.account
	for _, b in ipairs(row.switches) do Art.ChoiceLook(b, b.account == row.account) end
	row.characterCount = row.account and #everybody or 0
	Came(row)
	if row.account then return RefreshCharacters(row, everybody) end
	RefreshRank(row, st, A.Standing(st))
end

---------------------------------------------------------------------------
-- where it goes
---------------------------------------------------------------------------

local function Place(region, f, x, y, width)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
	if width then region:SetWidth(math.max(1, width)) end
end

-- The two choices, their right end at the page's; answers their width.
local function LayoutSwitch(row, width)
	local x = width
	for i = #row.switches, 1, -1 do
		local b = row.switches[i]
		b:SetShown(row.many)
		b:SetSize(math.ceil(W.Measure(b.label)) + 24, SWITCH_H)
		x = x - b:GetWidth()
		Place(b, row.frame, x, 0)
		x = x - 4
	end
	return row.many and width - x or 0
end

local function LayoutCharacters(row, y, width)
	local m = Measures()
	local cols = width >= CHARACTER_MIN * 2 + m.columns and 2 or 1
	local w = math.floor((width - (cols - 1) * m.columns) / cols)
	for i, b in ipairs(row.characters) do
		b:SetShown(i <= row.characterCount)
		if i <= row.characterCount then
			Place(b, row.frame, (i - 1) % cols * (w + m.columns), y + math.floor((i - 1) / cols) * CHARACTER_H, w)
			b:SetHeight(CHARACTER_H)
			local pointsW, lastW = math.ceil(W.Measure(b.worth)) + 2, math.ceil(W.Measure(b.last)) + 2
			b.worth:SetWidth(pointsW)
			b.last:SetWidth(lastW)
			b.name:SetWidth(math.max(1, w - FACE - 17 - pointsW - 14))
			b.rank:SetWidth(math.max(1, w - FACE - 17 - lastW - 14))
		end
	end
	return y + math.ceil(row.characterCount / cols) * CHARACTER_H
end

-- The candles over the whole width, and under them the rank with its bar and its figures.
local function LayoutRank(row, width, top)
	local f, m = row.frame, Measures()
	local tall = math.floor(m.candles * 1.25)
	local step, wax = width / #row.candles, m.candles > 100 and 18 or 12
	for i, s in ipairs(row.candles) do
		local x = math.floor(step * (i - 1))
		Place(s, f, x, top, math.floor(step))
		s:SetHeight(tall)
		s.candle:Lay(math.floor(step / 2), tall - 4, wax, math.floor(tall * (0.32 + (i - 1) * 0.026)), s.reached, s.newest)
		if s.candle.Breathe then s.candle:Breathe(s.newest) end
	end
	local y = top + tall + GAP
	local nameW = math.ceil(W.Measure(row.rank)) + 2
	row.rank:SetWidth(nameW)
	Place(row.rank, f, 0, y)
	row.over:ClearAllPoints()
	row.over:SetPoint("LEFT", row.rank, "RIGHT", 12, -2)
	local said = math.ceil(W.Measure(row.rankText)) + 2
	local barW = math.min(260, width - nameW - 12 - math.ceil(W.Measure(row.over)) - 24 - said - 14)
	-- On a line of its own where a language needs one.
	if barW < 90 then
		y = y + 30
		barW = math.max(20, math.min(260, width - said - 14))
		Place(row.rankBar, f, 0, y + 9)
	else
		Place(row.rankBar, f, width - said - 14 - barW, y + 11)
	end
	row.rankBar:SetHeight(BAR_H)
	Art.BarWidth(row.rankBar, barW)
	y = y + 32
	PlaceFigures(row.facts, row.figures, width)
	Place(row.facts, f, 0, y, width)
	return y + math.ceil(W.TextHeight(row.facts))
end

local function LayoutStanding(row, width)
	local switchW = LayoutSwitch(row, width)
	local own = not row.account
	for _, region in ipairs({ row.rank, row.over, row.rankBar }) do region:SetShown(own) end
	for _, s in ipairs(row.candles) do s:SetShown(own) end
	for _, b in ipairs(row.characters) do b:Hide() end
	if own then return LayoutRank(row, width, row.many and SWITCH_H or 0) end
	PlaceFigures(row.facts, row.figures, width - switchW - 12)
	Place(row.facts, row.frame, 0, 5, width - switchW - 12)
	return LayoutCharacters(row, math.max(SWITCH_H, 5 + math.ceil(W.TextHeight(row.facts))) + 8, width)
end

KIND.achievementStanding = {
	Build = BuildStanding,
	Refresh = function(row) api:Guard("achievement standing", RefreshStanding, row) end,
	Layout = LayoutStanding,
	Natural = function() return 420 end,
}
