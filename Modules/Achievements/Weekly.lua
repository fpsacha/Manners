-- Manners: Achievements -- this week's three: three small goals for every
-- calendar week, Monday to Sunday, drawn by the week's number from what this
-- character has learned and switched on. All three done keeps the week, and eight weeks kept of a
-- season's thirteen or so earn its seal (the calendar's own season: Spring from
-- March, Summer from June, Autumn from September, Winter from December, a week
-- in the one its Thursday is in). A week missed costs nothing.
--
-- Rules.lua counts with the same events it counts everything with (Cap, once a
-- person a day) and tells WeekCount; what is here is the record of the week:
--   st.thisWeek   { n = the week's number, ids = the three drawn, seen =
--                 { [id] = { [who or which day] = how often } }, done = { [id] } }
--   st.weeksKept  [week's number] = true, for every one kept

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("achievements"), "Manners module API is missing")
local L = ns.L
local A = assert(ns.Achievements, "Defs.lua comes first")

-- What a week may ask: `metric` is the count it listens to, `by` what makes one
-- more of it: another "who", another "day", or either ("both"). `about` keeps the
-- three of a week apart: never two about the same thing, and only one that takes
-- a group. `gate` and `switch` are an achievement's own (Defs.lua). Small enough for
-- a few evenings, whatever the first goal of its achievement asks for.
local TEMPLATES = {
	{ id = "returns", metric = "returns", by = "who", goal = 6, gate = "gift", about = "return", theme = "gratitude",
		switch = { "owed" }, words = L["Return buffs to %d different people."] },
	{ id = "thankdays", metric = "thanks", by = "day", goal = 3, about = "thank", theme = "courtesy",
		switch = { "thank" }, words = L["Thank people on %d different days."] },
	{ id = "strangers", metric = "strangers", by = "who", goal = 5, gate = "open", about = "give", theme = "generosity",
		switch = { "strangers" }, words = L["Buff %d passers-by."] },
	-- Told by the days themselves (st.days), not by an event.
	{ id = "gooddays", goal = 3, about = "days", theme = "devotion",
		switch = A.Manners, words = L["Buff or thank somebody on %d different days."] },
	{ id = "group", metric = "groups", by = "who", goal = 5, gate = "gift", about = "group", theme = "fellowship",
		switch = { "group" }, words = L["Buff %d members of your party or raid."] },
	{ id = "answered", metric = "answered", by = "both", goal = 5, about = "answer", theme = "fellowship",
		switch = A.Answering, words = L["Answer %d buffs with a thank-you or a buff."] },
	{ id = "zones", metric = "zones", by = "who", goal = 3, gate = "gift", about = "roads", theme = "devotion",
		words = L["Give or return buffs in %d zones."] },
	{ id = "asked", metric = "asked", by = "both", goal = 2, gate = "gift", about = "asked", theme = "courtesy",
		switch = { "asked" }, words = L["Give %d buffs people asked for."] },
	{ id = "quick", metric = "quick", by = "both", goal = 2, gate = "gift", about = "return", theme = "gratitude",
		switch = { "owed" }, words = L["Return %d buffs within ten seconds of getting them."] },
	{ id = "res", metric = "res", by = "both", goal = 3, gate = "res", about = "group", theme = "fellowship",
		switch = { "res" }, words = L["Resurrect %d people."] },
	{ id = "thanks", metric = "thanks", by = "who", goal = 5, about = "thank", theme = "courtesy",
		switch = { "thank" }, words = L["Thank %d different people."] },
	{ id = "given", metric = "given", by = "who", goal = 10, gate = "gift", about = "give", theme = "generosity",
		words = L["Give buffs to %d different people."] },
	{ id = "services", metric = "services", by = "who", goal = 2, gate = "service", about = "serve", theme = "courtesy",
		switch = { "serve" }, words = L["Give a service to %d people."] },
	{ id = "returndays", metric = "returns", by = "day", goal = 3, gate = "gift", about = "return", theme = "gratitude",
		switch = { "owed" }, words = L["Return buffs on %d different days."] },
	{ id = "cures", metric = "cures", by = "both", goal = 3, gate = "cure", about = "group", theme = "fellowship",
		switch = { "cure" }, words = L["Cure %d people."] },
	{ id = "firstlight", metric = "firstlight", by = "day", goal = 2, gate = "open", about = "morning", theme = "generosity",
		switch = { "strangers" }, words = L["On %d days, give your first buff to a passer-by."] },
	{ id = "fullhouse", metric = "fullHouses", by = "day", goal = 2, gate = "party", about = "group", theme = "fellowship",
		switch = { "group", "wide" }, words = L["On %d days, buff your whole group with one cast."] },
}
local BY_ID = {}
for _, t in ipairs(TEMPLATES) do BY_ID[t.id] = t end

local THREE = 3
-- The weeks of a season its seal asks for.
local SEAL_WEEKS = 8

---------------------------------------------------------------------------
-- the calendar
---------------------------------------------------------------------------

-- The year and month of a day's number (A.DayNumber), the year from March so a
-- leap day is its last.
local function MonthOf(number)
	local z = number + 719468
	local era = math.floor(z / 146097)
	local doe = z - era * 146097
	local yoe = math.floor((doe - math.floor(doe / 1460) + math.floor(doe / 36524) - math.floor(doe / 146096)) / 365)
	local doy = doe - (365 * yoe + math.floor(yoe / 4) - math.floor(yoe / 100))
	return yoe + era * 400, math.floor((5 * doy + 2) / 153)
end

-- The season a week is in, as one number: four to a year, from its spring, so
-- the season after it is one more. A week's number times seven is its Thursday.
local function SeasonOf(week)
	local year, month = MonthOf(week * 7)
	return year * 4 + math.floor(month / 3)
end

local SEASONS = {
	[0] = { name = L["Spring %d"], icon = "INV_Misc_Flower_02" },
	{ name = L["Summer %d"], icon = "INV_SummerFest_FireFlower" },
	{ name = L["Autumn %d"], icon = "INV_Misc_Food_Wheat_01" },
	{ name = L["Winter %d"], icon = "INV_Ammo_Snowball" },
}

-- A season's words, its icon (in the files of all five clients:
-- ManifestInterfaceData, wago.tools, 2026-12-18) and the weeks it has.
local function Season(season)
	local is = SEASONS[season % 4]
	local out = { season = season, name = is.name:format(math.floor(season / 4)), icon = A.ICONS .. is.icon, weeks = {} }
	-- About where it starts: three months are never more than fourteen weeks.
	local year = math.floor(season / 4)
	local week = math.floor(((year - 1970) * 365.25 + 59 + (season % 4) * 91.3) / 7) - 2
	while SeasonOf(week) < season do week = week + 1 end
	while SeasonOf(week) == season do
		out.weeks[#out.weeks + 1] = week
		week = week + 1
	end
	return out
end

local function WeekNow()
	return A.WeekNumber(A.Day())
end

---------------------------------------------------------------------------
-- the three
---------------------------------------------------------------------------

-- The three of a week: the list gone round from a place the week's number says,
-- so every week starts three further on. First from what this character has learned
-- and switched on; only where that is too little for three, from the rest its class
-- could do. Two about one thing only where there is nothing else.
local function Draw(week, keep)
	local able, other, learned = {}, {}, A.Learned()
	local ids, taken, about = {}, {}, {}
	for _, t in ipairs(TEMPLATES) do
		if A.CanDo(t.gate) then
			local list = A.CanDoNow(t, learned) and able or other
			list[#list + 1] = t
		end
	end
	for _, id in ipairs(keep or {}) do
		ids[#ids + 1] = id
		taken[id], about[BY_ID[id].about] = true, true
	end
	for _, list in ipairs({ able, other }) do
		-- A list that threes go into evenly would start at the same few places for
		-- ever: one further each time it has gone round.
		local start = week * THREE
		if #list % THREE == 0 then start = start + math.floor(start / math.max(1, #list)) end
		for pass = 1, 2 do
			for i = 0, #list - 1 do
				local t = list[(start + i) % #list + 1]
				if #ids < THREE and not taken[t.id] and (pass == 2 or not about[t.about]) then
					ids[#ids + 1] = t.id
					taken[t.id], about[t.about] = true, true
				end
			end
		end
	end
	return ids
end

-- How much of one of the three is done.
local function Done(st, now, t)
	if now.done[t.id] then return t.goal end
	local n = 0
	if t.metric then
		for _ in pairs(now.seen[t.id] or {}) do n = n + 1 end
	else
		for day in pairs(st.days) do
			if A.DayNumber(day) and A.WeekNumber(day) == now.n then n = n + 1 end
		end
	end
	return math.min(n, t.goal)
end

-- How many of a season's weeks were kept.
local function Kept(st, weeks)
	local n = 0
	for _, week in ipairs(weeks) do
		if st.weeksKept[week] then n = n + 1 end
	end
	return n
end

-- A week's record judged: the ones just done stay so, and all three keep it.
local function Judge(st, now)
	if st.weeksKept[now.n] then return end
	local all = true
	for _, id in ipairs(now.ids) do
		local t = BY_ID[id]
		if not now.done[id] then
			if t and Done(st, now, t) >= t.goal then
				-- Nobody's name is kept for longer than it takes.
				now.done[id], now.seen[id] = true, nil
			else
				all = false
			end
		end
	end
	if not all or #now.ids < THREE then return end
	st.weeksKept[now.n] = true
	local at, season = time(), Season(SeasonOf(now.n))
	A.Log(st, { at = at, week = now.n })
	if A.AnnounceWeek then A.AnnounceWeek(Kept(st, season.weeks), season) end
	if Kept(st, season.weeks) == SEAL_WEEKS then
		A.Log(st, { at = at, seal = season.season })
		if A.AnnounceSeal then A.AnnounceSeal(season) end
	end
end

local function CompleteRecord(now)
	return type(now) == "table" and type(now.n) == "number" and type(now.ids) == "table"
		and type(now.seen) == "table" and type(now.done) == "table"
end

-- This week's record, begun when the week is new; nil until every module is
-- loaded, since what this character can do is not known before. One of the three
-- that a module switched off took away is drawn again.
local function ThisWeek(st)
	if not A.Ready() then return nil end
	local n, now = WeekNow(), st.thisWeek
	if now.n ~= n or type(now.ids) ~= "table" then
		-- The page may open on Monday while Sunday's final cast can still
		-- be refused. Keep the same record the undo functions point to.
		if CompleteRecord(now) then
			if st.unsettled then st.pendingWeek = now else Judge(st, now) end
		end
		now = { n = n, ids = Draw(n), seen = {}, done = {} }
		st.thisWeek = now
	end
	now.seen, now.done = type(now.seen) == "table" and now.seen or {}, type(now.done) == "table" and now.done or {}
	local keep = {}
	for _, id in ipairs(now.ids) do
		if BY_ID[id] and (now.done[id] or A.CanDo(BY_ID[id].gate)) then keep[#keep + 1] = id end
	end
	if #keep < #now.ids then now.ids = Draw(n, keep) end
	return now
end

local function Wanted()
	return A.Database().weekly
end

-- One more of `metric`, as Rules.lua counted it just now. A refusal takes it
-- back with the rest, before any of the three is judged done (WeekCheck).
function A.WeekCount(st, metric, who)
	if not Wanted() then return end
	local now = ThisWeek(st)
	for _, id in ipairs(now and now.ids or {}) do
		local t = BY_ID[id]
		if t.metric == metric and not now.done[id] then
			local day = A.Day()
			local key = t.by == "who" and who or t.by == "day" and day or day .. "\0" .. who
			local seen = now.seen[id] or {}
			now.seen[id] = seen
			seen[key] = (seen[key] or 0) + 1
			A.Undo(function()
				seen[key] = (seen[key] or 0) > 1 and seen[key] - 1 or nil
			end)
		end
	end
end

-- Once the counts are settled (Rules.lua, Settle).
function A.WeekCheck(st)
	if not Wanted() then return end
	if CompleteRecord(st.pendingWeek) then Judge(st, st.pendingWeek) end
	st.pendingWeek = nil
	local now = ThisWeek(st)
	if now then Judge(st, now) end
end

---------------------------------------------------------------------------
-- reading it
---------------------------------------------------------------------------

-- What the page draws: { goals = { { id, theme, words, n, goal, done, needs } }, season,
-- kept, asks, over } for this week; nil while the weekly goals are off. `needs` is
-- what a goal still to do may wait for a switch by (A.SwitchWords).
function A.Week(st)
	local now = Wanted() and ThisWeek(st) or nil
	if not now then return nil end
	local season = Season(SeasonOf(now.n))
	local out = { goals = {}, season = season, kept = Kept(st, season.weeks), asks = SEAL_WEEKS,
		over = st.weeksKept[now.n] == true }
	for i, id in ipairs(now.ids) do
		local t = BY_ID[id]
		local n = Done(st, now, t)
		out.goals[i] = { id = id, theme = t.theme, words = t.words:format(t.goal), n = n, goal = t.goal,
			done = n >= t.goal, needs = n < t.goal and t or nil }
	end
	return out
end

-- The seasons with a week kept, the newest first, this one among them: { season,
-- name, icon, weeks, kept, keptWeeks, sealed, now = this week's number }.
function A.Seasons(st)
	local out, seen = {}, {}
	local now = WeekNow()
	local function add(season)
		if seen[season] then return end
		seen[season] = true
		local one = Season(season)
		one.kept, one.keptWeeks, one.now = Kept(st, one.weeks), st.weeksKept, now
		one.sealed = one.kept >= SEAL_WEEKS
		out[#out + 1] = one
	end
	add(SeasonOf(now))
	for week in pairs(st.weeksKept) do
		if type(week) == "number" then add(SeasonOf(week)) end
	end
	table.sort(out, function(a, b) return a.season > b.season end)
	return out
end

A.Season, A.SEAL_WEEKS, A.WEEKLY = Season, SEAL_WEEKS, TEMPLATES
