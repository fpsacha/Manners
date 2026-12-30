-- Manners: Achievements -- the record and the counting: what each character has
-- done, kept in MannersAchievementsDB, and how the events the core tells move it.
--
-- Counting is capped once per count, person and day, so holding the prompt at
-- a nameplate can never manufacture progress; the rest are sets of different
-- names or things, the best a day or a cast ever was, or something done once a
-- day. What others do for you is kept, and is no manners of yours. A cast the
-- server refuses a moment later takes back everything it counted, so a goal is
-- settled only once nothing counted can be refused any more. A goal that was
-- reached is never taken back.

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("achievements"), "Manners module API is missing")
local A = assert(ns.Achievements, "Defs.lua comes first")
local DEFS, BY_ID, THEME, BLESSINGS = A.DEFS, A.BY_ID, A.THEME, A.BLESSINGS

-- Who did what lately, by GetTime(), for what has to follow within minutes:
-- this session only, and swept as it is used.
local RECENT_SECONDS, QUICK_SECONDS = 600, 10
local PROMPT_SECONDS, FORWARD_SECONDS, WIPE_SECONDS = 30, 60, 300
local WIPE_PEOPLE, FRIEND_DAYS, AWAY_DAYS, YEAR_DAYS = 3, 3, 14, 365
-- Who buffed you, { at, passer }; whom you resurrected; whom you asked, and which
-- class where nobody was named; and who gave you what you asked for.
local recent, raised, asked, askedClass, granted = {}, {}, {}, {}, {}
-- Who is owed a buff that nothing of yours reached them with where they stood: a
-- warrior's shout and a passer-by.
local beyond = {}
-- Another Manners user heard. They are told of once a session (Share.lua).
local met = {}

-- The saved data's shape: 1 had 10/100/1000 for every achievement, 2 goals of
-- each one's own, 3 points by how hard each is, the goals' own dates and the
-- days of a person folded into two numbers.
local DATA_VERSION = 3
local DAYS_KEPT, WEEK_KEPT, LOG_KEPT = 120, 14, 150

local function Active()
	return api:ModuleActive("achievements") == true
end

function A.SwapRaised(next)
	local old = raised
	raised = type(next) == "table" and next or {}
	return old
end

---------------------------------------------------------------------------
-- days, as "20261218", on the calendar: a day is an hour short or long when
-- the clocks change, so none is ever found by counting seconds back
---------------------------------------------------------------------------

local function Day(at)
	return date("%Y%m%d", at or time())
end

-- The days from 1 January 1970 to this one, or nil for what is no day.
local function DayNumber(day)
	local y, m, d = tostring(day):match("^(%d%d%d%d)(%d%d)(%d%d)$")
	y, m, d = tonumber(y), tonumber(m), tonumber(d)
	if not y or m < 1 or m > 12 then return nil end
	-- The year counted from March, so a leap day is its last.
	if m < 3 then y, m = y - 1, m + 12 end
	return 365 * y + math.floor(y / 4) - math.floor(y / 100) + math.floor(y / 400)
		+ math.floor((153 * (m - 3) + 2) / 5) + d - 719469
end

-- The week a day is in, Monday to Sunday (1 January 1970 was a Thursday).
local function WeekNumber(day)
	return math.floor((DayNumber(day) + 3) / 7)
end

---------------------------------------------------------------------------
-- the saved record
---------------------------------------------------------------------------

local SETTINGS = {
	filter = { all = true, earned = true, progress = true, locked = true, pinned = true },
	sort = { theme = true, closest = true, recent = true, name = true, points = true },
}

-- The level-up sound 1.12 to 1.15 played (888, as Clicks.lua plays it).
local OLD_SOUND = 888

local function Database()
	if type(MannersAchievementsDB) ~= "table" then MannersAchievementsDB = {} end
	local db = MannersAchievementsDB
	db.characters = type(db.characters) == "table" and db.characters or {}
	local banner = type(db.banner) == "table" and db.banner or {}
	db.banner = banner
	-- Until data version 3 the banner was "toast", and its sound a switch.
	if db.sound == true then banner.sound = OLD_SOUND end
	db.sound = nil
	banner.sound = tonumber(banner.sound) or 0
	if banner.size ~= "large" then banner.size = "small" end
	-- Made bigger or smaller by hand in the move screen: a share of that size.
	banner.share = type(banner.share) == "number" and math.max(0.5, math.min(3, banner.share)) or 1
	banner.holdCombat = banner.holdCombat ~= false
	local notification = db.notification == "toast" and "banner" or db.notification
	if notification ~= "banner" and notification ~= "chat" then notification = "none" end
	db.notification = notification
	-- The pinned goals on screen: off until asked for, and where they are.
	db.strip = type(db.strip) == "table" and db.strip or {}
	db.strip.shown = db.strip.shown == true
	-- This week's three, on the page; and the hidden ones' first hint for good.
	db.weekly = db.weekly ~= false
	db.keepSecret = db.keepSecret == true
	if not SETTINGS.filter[db.filter] then db.filter = "all" end
	if not SETTINGS.sort[db.sort] then db.sort = "theme" end
	if db.theme ~= "all" and not THEME[db.theme] then db.theme = "all" end
	return db
end

-- "Name-Realm", with the surname where a client has them, or nil where it
-- withholds any of it. On Forever GetRealmName answers "": the name alone.
local function PlainName()
	if type(UnitName) ~= "function" or type(GetRealmName) ~= "function" then return nil end
	local name, surname = UnitName("player")
	name, surname = api:Plain(name), api:Plain(surname)
	local realm = api:Plain((GetRealmName()))
	if type(name) ~= "string" or name == "" or type(realm) ~= "string" then return nil end
	if type(surname) == "string" and surname ~= "" then name = name .. " " .. surname end
	return realm ~= "" and name .. "-" .. realm or name
end

-- What a record holds:
--   metrics       the counts the goals are read against
--   earned        [id] the goals reached; when [id] the last one's time;
--                 whenTier [id][goal] each one's, where it is known
--   log           what was reached, oldest first: { at, id, tier } or { at, rank }
--   pinned        the ids pinned on the board, the oldest pin first
--   seen          when the page was last looked at
--   hintSeen      [id] the days of good manners there had been when a hidden
--                 one's card was first drawn
--   reached       [id] the highest goal ever reached, and daysTotal, daysLast the
--                 days of good manners and the last of them: copies no older
--                 version touches, for a save one wrote over (Migrate)
--   unsettled     the time of a count no goal was looked for after yet
--   most          { points, goals }: the most there has been to earn (Standing)
--   thisWeek, weeksKept   this week's three (Weekly.lua)
--   points        what it all comes to, for the page of another character
--   capped        [day][count \0 name] credited, today's and yesterday's
--   week          [day][count] what each of the last days added; best [count]
--                 the most one day did: { n, day, was, wasDay }
--   personDays, strangerDays   [name] { n, last }: the days with them, and the
--                 last; under "res\0", "cure\0" and "thank\0" before the name
--                 in personDays the resurrections, cures and thank-yous
--   days          the last days of good manners; months every one
--   the rest      sets of names or things
local TABLES = { "metrics", "earned", "when", "whenTier", "log", "pinned", "capped", "week", "best",
	"personDays", "strangerDays", "thankDays", "days", "weeks", "months", "classes", "people", "givers",
	"liked", "gifts", "blessings", "calling", "serviceKinds", "servicePeople", "homePeople", "zones",
	"hintSeen", "thisWeek", "weeksKept", "reached", "most" }

local function Fresh()
	local st = { class = A.Class(), seeded = false, version = DATA_VERSION, bestRank = 1 }
	for _, name in ipairs(TABLES) do st[name] = {} end
	return st
end

local function Copy(t)
	local out = {}
	for key, value in pairs(t) do out[key] = type(value) == "table" and Copy(value) or value end
	return out
end

local function Count(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

local function Value(st, def)
	return st.metrics[def.metric] or 0
end

-- This character's record: by the GUID, else (where the client withholds it)
-- by the plain name, else by the class alone, which every character of a class
-- would share. The record remembers the name it is kept for, so a session that
-- reads no GUID finds the one kept under it, and the other way round.
local function CharacterKey()
	local guid = type(UnitGUID) == "function" and api:Plain(UnitGUID("player")) or nil
	local class, name = A.Class(), PlainName()
	local id = type(guid) == "string" and guid or name
	local key = (id or "local") .. ":" .. class
	local characters = Database().characters
	if characters[key] or not name then return key, name end
	if type(guid) == "string" then
		local named = name .. ":" .. class
		return characters[named] and named or key, name
	end
	for other, st in pairs(characters) do
		if type(st) == "table" and st.who == name and (st.class or class) == class then return other, name end
	end
	return key, name
end

local Migrate

local function State()
	local db = Database()
	local key, name = CharacterKey()
	local st = db.characters[key]
	if type(st) ~= "table" then
		-- Characters that shared the class's one record keep what it earned: a
		-- copy each, since nobody can tell whose a count was.
		local shared = key ~= "local:" .. A.Class() and db.characters["local:" .. A.Class()]
		st = type(shared) == "table" and Copy(shared) or Fresh()
		db.characters[key] = st
	end
	if name then st.who = name end
	for _, field in ipairs(TABLES) do
		if type(st[field]) ~= "table" then st[field] = {} end
	end
	if st.version ~= DATA_VERSION then Migrate(st) end
	A.Hold(tonumber(st.most.goals) or 0)
	return st
end

---------------------------------------------------------------------------
-- where you stand
---------------------------------------------------------------------------

-- Everything the page's header says: the points and all there are to earn, the
-- ladder and the step stood on (never one below the best it ever was), the
-- goals and achievements reached, and the hidden ones found. The ladder stands
-- on the most there has been to earn: a module switched off makes no rank
-- cheaper. But never so high that all there is now would not reach the last.
local function Standing(st)
	local out = { points = 0, goals = 0, allGoals = 0, done = 0, listed = 0, found = 0, hidden = 0 }
	for _, def in ipairs(DEFS) do
		if A.Listed(st, def) then
			local tier = A.TierOf(st, def)
			out.points = out.points + A.PointsOf(def, tier)
			out.goals, out.allGoals = out.goals + tier, out.allGoals + #def.goals
			out.listed = out.listed + 1
			if tier >= #def.goals then out.done = out.done + 1 end
			if def.hidden then
				out.hidden = out.hidden + 1
				if tier > 0 then out.found = out.found + 1 end
			end
		end
	end
	out.max = A.Reachable(st)
	out.ladder = A.Ladder(math.max(out.max, math.min(tonumber(st.most.points) or 0, A.HighestLadder(out.max))))
	out.rank = 1
	for i, step in ipairs(out.ladder) do
		if out.points >= step.at then out.rank = i end
	end
	out.rank = math.max(out.rank, math.min(tonumber(st.bestRank) or 1, #out.ladder))
	return out
end

-- What the last seven days added to each count: { [count] = how many }.
local WEEK_DAYS = 7
local function ThisWeek(st)
	local today, out = DayNumber(Day()), {}
	for day, added in pairs(st.week) do
		local n = DayNumber(day)
		if n and today - n >= 0 and today - n < WEEK_DAYS and type(added) == "table" then
			for metric, amount in pairs(added) do out[metric] = (out[metric] or 0) + amount end
		end
	end
	return out
end

-- The run of weeks as it stands: none once a whole week went by without any.
local function WeeksInARow(st)
	local last = tonumber(st.weeks.last)
	if not last or WeekNumber(Day()) - last > 1 then return 0 end
	return tonumber(st.weeks.run) or 0
end

-- The people you returned a buff to on the most days, { name, n, last }, as
-- many as `most`: two days at least, or they are nobody's regular.
local function Regulars(st, most)
	local out = {}
	for name, kept in pairs(st.personDays) do
		if not name:find("%z") and type(kept) == "table" and (tonumber(kept.n) or 0) >= 2 then
			out[#out + 1] = { name = name, n = kept.n, last = kept.last }
		end
	end
	table.sort(out, function(a, b)
		if a.n ~= b.n then return a.n > b.n end
		if a.last ~= b.last then return (a.last or "") > (b.last or "") end
		return a.name < b.name
	end)
	for i = #out, most + 1, -1 do out[i] = nil end
	return out
end

local function Log(st, entry)
	local log = st.log
	log[#log + 1] = entry
	while #log > LOG_KEPT do table.remove(log, 1) end
end

-- The modules load one after another: until they all have, what this character
-- can earn is not all known, and nothing that stands on the sum of it (Well
-- Mannered, the ranks) is settled.
local ready = false

-- When a goal was reached, and whether that is its own time: the goal after
-- it, or the day the goals changed, for one whose time was never kept.
local function EarnedOn(st, def, tier)
	local times = type(st.whenTier[def.id]) == "table" and st.whenTier[def.id] or {}
	if times[tier] then return times[tier], true end
	for i = tier + 1, #def.goals do
		if times[i] then return times[i], false end
	end
	return st.migratedAt, false
end

local function Reach(st, def, tier, at)
	local before = tonumber(st.earned[def.id]) or 0
	st.earned[def.id] = tier
	st.reached[def.id] = math.max(tonumber(st.reached[def.id]) or 0, tier)
	if not at then return end
	st.when[def.id] = at
	local times = type(st.whenTier[def.id]) == "table" and st.whenTier[def.id] or {}
	st.whenTier[def.id] = times
	for i = before + 1, tier do
		times[i] = at
		Log(st, { at = at, id = def.id, tier = i })
	end
end

-- The goals of one achievement its count now reaches.
local function Meet(st, def, announce, at)
	local progress, tier = Value(st, def), 0
	for i, goal in ipairs(def.goals) do
		if progress >= goal then tier = i end
	end
	local before = A.TierOf(st, def)
	if tier <= before then return end
	Reach(st, def, tier, at)
	if announce and A.Announce then A.Announce(def, tier, before) end
end

-- Every goal the counts now reach. `at` is when it happened, for what the
-- ledger remembers; a goal found met with no time known (an old save read
-- again) is given none, and is never dated today. A goal reached is never
-- taken back. `old` is such a save: its counts stand for themselves, whatever
-- is loaded to earn more of them with.
local function Recheck(st, announce, at, old)
	A.Arrange()
	local now = at or announce and time() or nil
	-- Twice: a goal reached on the first pass counts toward Well Mannered.
	for _ = 1, 2 do
		local goals, newest = 0, nil
		for _, def in ipairs(DEFS) do
			if def.metric ~= "medals" then
				goals = goals + A.TierOf(st, def)
				local when = tonumber(st.when[def.id])
				if when and (not newest or when > newest) then newest = when end
			end
		end
		st.metrics.medals = goals
		for _, def in ipairs(DEFS) do
			local mine = def.applies or old == true and def.calling == nil and def.arrange == nil
			if mine and (ready or def.metric ~= "medals") then
				-- Well Mannered is reached with the goal that made it up.
				Meet(st, def, announce, now or def.metric == "medals" and newest or nil)
			end
		end
	end
	if not ready then return end
	st.most.points = math.max(tonumber(st.most.points) or 0, A.Reachable(st))
	st.most.goals = math.max(tonumber(st.most.goals) or 0, A.Arrange().tiers)
	local stand = Standing(st)
	st.points = stand.points
	if stand.rank > (tonumber(st.bestRank) or 1) then
		st.bestRank = stand.rank
		if now then Log(st, { at = now, rank = stand.rank }) end
		if announce and A.AnnounceRank then A.AnnounceRank(stand.rank) end
	end
	if announce then A.WeekCheck(st) end
end

---------------------------------------------------------------------------
-- saved data of an older version
---------------------------------------------------------------------------

-- What version 2's goals were worth, for the rank its points had: 10, 25 and
-- 50, a single goal 15, a hidden one 25, and one of two goals the last two.
local OLD_WORTH = { first = { 15 }, kind = { 15 }, trades = { 25, 50 }, threedays = { 25 }, guardian = { 25 },
	grace = { 25 }, early = { 25 }, late = { 25 } }
-- Its six ranks, and the step each of them is now.
local OLD_RANKS = { { 0, 1 }, { 50, 2 }, { 150, 5 }, { 350, 7 }, { 700, 10 }, { 1200, 11 } }

local function OldRank(earned)
	local points, rank = 0, 1
	for id, tier in pairs(earned) do
		for i = 1, BY_ID[id] and tonumber(tier) or 0 do
			points = points + ((OLD_WORTH[id] or { 10, 25, 50 })[i] or 0)
		end
	end
	for _, old in ipairs(OLD_RANKS) do
		if points >= old[1] then rank = old[2] end
	end
	return rank
end

local function IsDay(key)
	return type(key) == "string" and #key == 8 and DayNumber(key) ~= nil
end

-- A set of days as two numbers: how many, and the last. One folded before and
-- written again by an older version holds both.
local function Folded(days)
	local n, last = tonumber(days.n) or 0, IsDay(days.last) and days.last or nil
	for day in pairs(days) do
		if IsDay(day) then
			n = n + 1
			if not last or day > last then last = day end
		end
	end
	return { n = n, last = last }
end

-- The days of good manners: those kept, or for version 1, which kept none, the
-- days something was credited on.
local function OldDays(st)
	local days = {}
	for day in pairs(st.days) do
		if IsDay(day) then days[#days + 1] = day end
	end
	if #days == 0 then
		for day, caps in pairs(st.capped) do
			if IsDay(day) and type(caps) == "table" and next(caps) ~= nil then
				days[#days + 1] = day
				st.days[day] = true
			end
		end
	end
	table.sort(days)
	return days
end

-- Every character there is a record of, for the page's All characters: this one
-- first, then the most points first. Only read: a record of an older version is
-- brought up to date by its own character, at its own login. The one the characters
-- of a class shared (State) is nobody's own once one of them has copied it.
local function Characters()
	local db, mine, out, own = Database(), State(), {}, {}
	for key in pairs(db.characters) do
		if not key:find("^local:") then own[key:match("[^:]+$") or ""] = true end
	end
	for key, st in pairs(db.characters) do
		local copied = st ~= mine and key:find("^local:") and own[key:match("[^:]+$")]
		if type(st) == "table" and type(st.earned) == "table" and not copied then
			local current, stand = st.version == DATA_VERSION, st == mine and Standing(st) or nil
			local points = stand and stand.points or tonumber(st.points)
			if not points then
				points = 0
				for id, tier in pairs(st.earned) do
					if BY_ID[id] then points = points + A.PointsOf(BY_ID[id], tonumber(tier) or 0) end
				end
			end
			out[#out + 1] = { st = st, mine = st == mine, who = type(st.who) == "string" and st.who or nil,
				class = type(st.class) == "string" and st.class or "?", points = points,
				rank = stand and stand.rank or math.max(tonumber(st.bestRank) or 1, current and 1 or OldRank(st.earned)),
				last = IsDay(st.lastDay) and st.lastDay or nil }
		end
	end
	table.sort(out, function(a, b)
		if a.mine ~= b.mine then return a.mine end
		if a.points ~= b.points then return a.points > b.points end
		return (a.who or a.class) < (b.who or b.class)
	end)
	return out
end

Migrate = function(st)
	local m, was = st.metrics, tonumber(st.version) or 1
	local function atLeast(metric, value)
		if value > 0 then m[metric] = math.max(tonumber(m[metric]) or 0, value) end
	end
	-- The days first, while every one of them is there: the runs of days and
	-- weeks and the months are counted again from them.
	local days = OldDays(st)
	local run, best, weekRun, weekBest = 0, 0, 0, 0
	for i, day in ipairs(days) do
		local before = days[i - 1]
		run = before and DayNumber(day) - DayNumber(before) == 1 and run + 1 or 1
		best = math.max(best, run)
		local weeks = before and WeekNumber(day) - WeekNumber(before) or nil
		if weeks ~= 0 then weekRun = weeks == 1 and weekRun + 1 or 1 end
		weekBest = math.max(weekBest, weekRun)
		st.months[day:sub(1, 6)] = true
	end
	if #days > 0 then
		st.firstDay = st.firstDay or days[1]
		if not st.lastDay or days[#days] > st.lastDay then
			st.lastDay, m.streak = days[#days], math.max(run, tonumber(m.streak) or 0)
			st.weeks = { last = WeekNumber(st.lastDay), run = math.max(weekRun, tonumber(st.weeks.run) or 0) }
		end
	end
	atLeast("activeDays", #days)
	-- An older version counts the days kept, which are the last ones alone, and
	-- drops every goal (below): what it never touches says how many there were.
	local since = 0
	for _, day in ipairs(days) do
		if st.daysLast and day > st.daysLast then since = since + 1 end
	end
	atLeast("activeDays", (tonumber(st.daysTotal) or 0) + since)
	st.daysTotal, st.daysLast = m.activeDays, st.lastDay
	atLeast("bestStreak", best)
	atLeast("bestWeeks", weekBest)
	atLeast("months", Count(st.months))
	-- The days with each person.
	for _, field in ipairs({ "personDays", "strangerDays" }) do
		for name, kept in pairs(st[field]) do
			st[field][name] = type(kept) == "table" and Folded(kept) or nil
		end
	end
	local friends = 0
	for name, kept in pairs(st.personDays) do
		if not name:find("%z") and kept.n >= FRIEND_DAYS then friends = friends + 1 end
	end
	atLeast("oldfriends", friends)
	st.thankDays = Folded(st.thankDays)
	atLeast("thankDays", st.thankDays.n)
	-- A trade told as that alone is the kind its class trades.
	local kinds = st.serviceKinds
	if kinds.trade then
		kinds.trade = nil
		kinds[(st.class or A.Class()) == "WARLOCK" and "healthstone" or "water"] = true
	end
	for _, field in ipairs({ "classes", "people", "givers", "servicePeople", "serviceKinds" }) do
		atLeast(field, Count(st[field]))
	end
	-- Buffs are told by their family now, and a failed cast counts for nothing.
	st.spells, st.dirtyDays, m.spells, m.refused = nil, nil, nil, nil
	-- The goals: none is lost. A retired achievement's go with it.
	if was == 2 then st.bestRank = math.max(tonumber(st.bestRank) or 1, OldRank(st.earned)) end
	local kept, dated = {}, {}
	for id, def in pairs(BY_ID) do
		local tier = math.max(tonumber(st.earned[id]) or 0, tonumber(st.reached[id]) or 0)
		for goal in pairs(type(st.whenTier[id]) == "table" and st.whenTier[id] or {}) do tier = math.max(tier, goal) end
		if tier > 0 then kept[id] = math.min(tier, def.arrange and 3 or #def.goals) end
	end
	st.earned, st.reached = kept, Copy(kept)
	for id, when in pairs(st.when) do
		if not kept[id] then
			st.when[id] = nil
		else
			local times = type(st.whenTier[id]) == "table" and st.whenTier[id] or {}
			st.whenTier[id] = times
			if not times[kept[id]] then times[kept[id]] = when end
		end
	end
	-- The journal of what is known of them, unless it is there already.
	if #st.log == 0 then
		for id, times in pairs(st.whenTier) do
			for tier, when in pairs(times) do dated[#dated + 1] = { at = when, id = id, tier = tier } end
		end
		table.sort(dated, function(a, b)
			if a.at ~= b.at then return a.at < b.at end
			if a.id ~= b.id then return a.id < b.id end
			return a.tier < b.tier
		end)
		for _, entry in ipairs(dated) do Log(st, entry) end
	end
	st.migratedAt = time()
	st.version = DATA_VERSION
	Recheck(st, false, nil, true)
end

---------------------------------------------------------------------------
-- counting
--
-- Every change an event makes goes through the writers below, which keep how
-- to take it back in `journal` while one is open. A cast the server refuses a
-- moment after it was sent (Favour.Refused) undoes exactly what its event
-- counted, as the ledger takes back its row, the last change first. No goal is
-- looked for until that moment is over (Settle).
---------------------------------------------------------------------------

local journal
local function Undo(fn)
	if journal then journal[#journal + 1] = fn end
end

local function Capped(st, day)
	st.capped[day] = type(st.capped[day]) == "table" and st.capped[day] or {}
	return st.capped[day]
end

-- What others do for you is counted, and is no day of good manners of yours.
local PASSIVE = { received = true, twoway = true, echoes = true }

-- Whether anything of yours was credited on a day.
local function Shown(st, day)
	for key in pairs(Capped(st, day)) do
		if not PASSIVE[key:match("^(%Z+)")] then return true end
	end
	return false
end

-- The most one thing ever was: the widest cast.
local function Raise(st, metric, value)
	local before = st.metrics[metric]
	if value <= (before or 0) then return end
	st.metrics[metric] = value
	Undo(function()
		if st.metrics[metric] == value then st.metrics[metric] = before end
	end)
end

-- Something that happened, once ever.
local function Happened(st, metric)
	Raise(st, metric, 1)
end

-- The runs of days and of weeks that end with this one, counted back over the
-- days kept: for a computer whose clock was wrong a while, and is right again.
local function Runs(st, day)
	local days, weeks = {}, {}
	for kept in pairs(st.days) do
		local n = DayNumber(kept)
		if n then days[n], weeks[WeekNumber(kept)] = true, true end
	end
	local run, weekRun = 1, 1
	while days[DayNumber(day) - run] do run = run + 1 end
	while weeks[WeekNumber(day) - weekRun] do weekRun = weekRun + 1 end
	return run, weekRun
end

-- Good manners shown at `at`, by something this character did: the hour, then
-- the day, the month, the runs of days and of weeks, and a year since the first.
local function Showed(st, at)
	local m, hour, day = st.metrics, tonumber(date("%H", at or time())) or 12, Day(at)
	if hour >= 5 and hour < 8 then Happened(st, "early") end
	if hour < 4 then Happened(st, "late") end
	local last = st.lastDay
	local gap = last and DayNumber(day) - DayNumber(last) or nil
	-- A day already counted, or the one before it, in another time zone.
	if gap == 0 or gap == -1 then return end
	-- Further back than that, or a day there was already: the clock was wrong in
	-- between. It is this day again, and no day is counted twice.
	local counted = st.days[day] == true
	local astray = counted or gap ~= nil and gap < 0
	local week, month = WeekNumber(day), day:sub(1, 6)
	local before = { streak = m.streak, bestStreak = m.bestStreak, bestWeeks = m.bestWeeks,
		months = m.months, anniversary = m.anniversary, activeDays = m.activeDays }
	local weeks, first, newMonth = st.weeks, st.firstDay, not st.months[month]
	Undo(function()
		-- It stays a day of good manners when something else was done on it.
		if st.lastDay ~= day or Shown(st, day) then return end
		st.lastDay, st.firstDay, st.weeks, st.days[day] = last, first, weeks, counted or nil
		st.daysTotal, st.daysLast = before.activeDays, last
		if newMonth then st.months[month] = nil end
		for _, metric in ipairs({ "streak", "bestStreak", "bestWeeks", "months", "anniversary", "activeDays" }) do
			m[metric] = before[metric]
		end
	end)
	st.lastDay, st.firstDay, st.days[day] = day, first and first < day and first or day, true
	if not counted then m.activeDays = (m.activeDays or 0) + 1 end
	st.daysTotal, st.daysLast = m.activeDays, day
	if astray then
		local run, weekRun = Runs(st, day)
		m.streak, st.weeks = run, { last = week, run = weekRun }
	else
		m.streak = gap == 1 and (m.streak or 0) + 1 or 1
		if weeks.last ~= week then
			st.weeks = { last = week, run = weeks.last == week - 1 and (weeks.run or 0) + 1 or 1 }
		end
	end
	m.bestStreak = math.max(m.bestStreak or 0, m.streak)
	m.bestWeeks = math.max(m.bestWeeks or 0, st.weeks.run)
	if newMonth then
		st.months[month] = true
		m.months = (m.months or 0) + 1
	end
	if DayNumber(day) - DayNumber(st.firstDay) >= YEAR_DAYS then m.anniversary = 1 end
end

-- What a day added to a count, and the most any day did.
local function Tally(st, metric, day, amount)
	local added = type(st.week[day]) == "table" and st.week[day] or {}
	st.week[day] = added
	local n = math.max(0, (added[metric] or 0) + amount)
	added[metric] = n
	local best = st.best[metric]
	if type(best) ~= "table" then
		st.best[metric] = { n = n, day = day }
	elseif best.day == day then
		if n >= (best.was or 0) then best.n = n
		else st.best[metric] = { n = best.was, day = best.wasDay } end
	elseif n > (best.n or 0) then
		st.best[metric] = { n = n, day = day, was = best.n, wasDay = best.day }
	end
end

-- At most one credit for a count/person/day. This is the anti-spam wall:
-- holding a prompt at a nameplate can never manufacture progress. `at` is the
-- wall clock of a row the ledger remembers, nil for now.
local function Cap(st, metric, name, amount, at)
	local day = Day(at)
	local caps, key = Capped(st, day), metric .. "\0" .. name
	if caps[key] then return false end
	-- The day first: a refusal takes the changes back last to first, and the
	-- day goes only once nothing else done on it is left.
	if not PASSIVE[metric] then Showed(st, at) end
	caps[key] = true
	st.metrics[metric] = (st.metrics[metric] or 0) + amount
	Tally(st, metric, day, amount)
	Undo(function()
		Capped(st, day)[key] = nil
		st.metrics[metric] = math.max(0, (st.metrics[metric] or 0) - amount)
		Tally(st, metric, day, -amount)
	end)
	-- What the ledger remembers is no part of this week's three.
	if ready and not at then A.WeekCount(st, metric, name) end
	return true
end

local function Credit(st, metric, name, amount, at)
	if type(name) ~= "string" or name == "" then return false end
	return Cap(st, metric, name, amount or 1, at)
end

-- Something counted by the day, not by the person: one at most each day.
local function OnceADay(st, metric, at)
	return Cap(st, metric, "", 1, at)
end

-- A name or a thing into one of the sets, with the set's size as a count.
local function Collect(st, field, name, metric)
	local set = st[field]
	if type(name) ~= "string" or name == "" or set[name] then return end
	set[name] = true
	st.metrics[metric] = (st.metrics[metric] or 0) + 1
	Undo(function()
		set[name] = nil
		st.metrics[metric] = math.max(0, (st.metrics[metric] or 0) - 1)
	end)
end

-- The word before the name in personDays ("res", "cure", "thank"), or "".
local function Kind(key)
	return key:match("^(%l+)%z") or ""
end

-- A day with this person: answers how many there are now, and the last one
-- before it (the same day when it was counted already). `metric` is the most
-- days with any one person.
local function DayWith(st, field, name, day, metric)
	local store, old = st[field], st[field][name]
	if type(old) ~= "table" then old = nil end
	if old and old.last == day then return old.n, day end
	local n = (old and tonumber(old.n) or 0) + 1
	-- Before the record is ready it is the ledger that is counted, whose rows may be
	-- older than the last day with them (Seed).
	store[name] = { n = n, last = not ready and old and old.last and old.last > day and old.last or day }
	local before = st.metrics[metric]
	local raised = n > (before or 0)
	if raised then st.metrics[metric] = n end
	Undo(function()
		store[name] = old
		if not raised then return end
		local most = before or 0
		for key, kept in pairs(store) do
			if Kind(key) == Kind(name) then most = math.max(most, kept.n) end
		end
		st.metrics[metric] = most
	end)
	return n, old and old.last
end

-- The ledger of a day: what was returned and what ran out. It is scored once
-- the day is over, at whatever is counted next or at the next login, since a
-- favour can still be let go an hour after everybody was answered: three
-- favours returned, and none left to run out. `before` is the most people
-- returned to on any day before it. `at` is for what the ledger remembers, which
-- is told to nobody. Answers whether the day before made a clean one.
local CLEAN_RETURNS = 3
-- While the ledger is read (Seed): how many the record itself saw returned on each
-- day, by its caps. The rows add the rest of the day, and with enough of its own
-- the record judges it, or has.
local own = {}
local function ScoreDay(st, at)
	local day, score, clean = Day(at), st.score, false
	if type(score) ~= "table" then score = nil end
	if score and score.day ~= day then
		if (score.returns or 0) >= CLEAN_RETURNS and (score.expired or 0) == 0
			and not (at and (own[score.day] or 0) >= CLEAN_RETURNS) then
			st.metrics.cleanDays, clean = (st.metrics.cleanDays or 0) + 1, true
			-- On that day, whenever it is found out; a rank it brings comes with
			-- the next Recheck.
			Meet(st, BY_ID.week, at == nil, score.at)
		end
		score = nil
	end
	if not score then
		score = { day = day, returns = at and own[day] or 0, expired = 0, before = st.metrics.differentDaily or 0 }
		st.score = score
	end
	score.at = at or time()
	return score, clean
end

-- Somebody else with Manners, heard this session, and a buff between you lately:
-- the days whose caps are kept, or one past midnight would miss it.
local function Kindred(st, name)
	if not met[name] then return end
	for _, caps in pairs(st.capped) do
		if caps["received\0" .. name] or caps["returns\0" .. name] then Happened(st, "kindred") end
	end
end

-- A buff of somebody's answered, by a thank-you or by one of yours.
local function Answered(st, name, at)
	if not st.givers[name] then return end
	Collect(st, "liked", name, "liked")
	Credit(st, "answered", name, 1, at)
end

-- A favour given back to `name`.
local function Returned(st, name, class, quick, at)
	local score = ScoreDay(st, at)
	if not Credit(st, "returns", name, 1, at) then return end
	local day = Day(at)
	score.returns = score.returns + 1
	st.metrics.differentDaily = math.max(score.before or 0, score.returns)
	Undo(function()
		score.returns = math.max(0, score.returns - 1)
		if st.score == score then st.metrics.differentDaily = math.max(score.before or 0, score.returns) end
	end)
	local n, last = DayWith(st, "personDays", name, day, "returnDays")
	if last ~= day and n == FRIEND_DAYS then
		st.metrics.oldfriends = (st.metrics.oldfriends or 0) + 1
		Undo(function() st.metrics.oldfriends = st.metrics.oldfriends - 1 end)
	end
	local gap = last and DayNumber(day) - DayNumber(last) or 0
	if gap == 1 then Happened(st, "tomorrow") end
	if gap >= AWAY_DAYS then Happened(st, "welcomeback") end
	if type(class) == "string" then Collect(st, "classes", class, "classes") end
	if quick then Credit(st, "quick", name, 1, at) end
	Answered(st, name, at)
end

-- The buff whose different people a class's own card counts, and the one its
-- hidden card is for. The rest are told by the cast itself (OwnCast).
local CALLING_BUFF = { priest = "fortitude", mage = "intellect", druid = "motw", warlock = "breath" }
local CALLING_HIDDEN = { priest = "fearward", druid = "thorns", warlock = "detectgroup" }

-- A buff that reached `name`, whatever it was for; `key` is its family.
local function Gave(st, name, key, at)
	Collect(st, "people", name, "people")
	Credit(st, "given", name, 1, at)
	if key == nil then return end
	local has = A.Arrange()
	if has.about[key] then Collect(st, "gifts", key, "gifts") end
	if BLESSINGS[key] then Collect(st, "blessings", key, "blessings") end
	if CALLING_BUFF[has.calling] == key then Collect(st, "calling", name, "calling") end
	if CALLING_HIDDEN[has.calling] == key then Happened(st, "callingHidden") end
end

-- The first buff of the day, and whether it was a passer-by's.
local function FirstGift(st, stranger, at)
	local day, before = Day(at), st.firstGift
	if before == day then return end
	st.firstGift = day
	Undo(function()
		if st.firstGift == day then st.firstGift = before end
	end)
	if stranger then OnceADay(st, "firstlight", at) end
end

-- A passer-by buffed unasked. One buffed before, on another day, who has never
-- given anything back, is No Hard Feelings.
local function Stranger(st, name, at)
	if Credit(st, "strangers", name, 1, at) then
		local days = DayWith(st, "strangerDays", name, Day(at), "strangerDays")
		if days > 1 and not st.givers[name] then Credit(st, "grace", name, 1, at) end
	end
	if at then return end
	local now = GetTime()
	for other, heard in pairs(recent) do
		if other ~= name and heard.passer and now - heard.at <= FORWARD_SECONDS then Happened(st, "forward") end
	end
end

local function Rescued(st, name, at)
	if Credit(st, "res", name, 1, at) then DayWith(st, "personDays", "res\0" .. name, Day(at), "rescues") end
	if at then return end
	local now, people = GetTime(), 0
	raised[name] = now
	for _, when in pairs(raised) do
		if now - when <= WIPE_SECONDS then people = people + 1 end
	end
	if people >= WIPE_PEOPLE then OnceADay(st, "wipes") end
end

-- The events a refusal can still take back, each with the clock it came at,
-- which is the clock the refusal names (Clicks.lua, RememberSettled). Session
-- only, and for half a minute, as the ledger keeps its own.
local UNDO_SECONDS = 30
local undoable = {}

-- A count moved: the window is painted again only while the Achievements page
-- is what it shows (A.OnScreen, Standing.lua), and the pinned goals only while
-- they are on screen (Strip.lua), once however many counts move in the same frame.
local version, repaintDue = 0, false
local function Bump()
	version = version + 1
	if repaintDue or not Active() then return end
	local page = A.OnScreen and A.OnScreen() and ns.RefreshOptionsDisplay
	if not (page or A.PaintStrip and Database().strip.shown) then return end
	repaintDue = true
	C_Timer.After(0, function()
		repaintDue = false
		if not Active() then return end
		if page then api:Guard("achievements repaint", ns.RefreshOptionsDisplay) end
		if A.PaintStrip then api:Guard("pinned goals", A.PaintStrip) end
	end)
end

-- The goals are looked for once nothing counted can be refused any more: the
-- core waits two seconds for the server's answer (Clicks.lua, SETTLE_SECONDS),
-- so not while a cast younger than this is among the counts. Presses that follow
-- on one another are settled together, after the last. One timer at a time.
local REFUSAL_SECONDS = 2.5
local settling = false
local function Settle(st)
	local now, wait = GetTime(), 0
	for _, one in ipairs(undoable) do wait = math.max(wait, one.clock + REFUSAL_SECONDS - now) end
	if wait < 0.01 then
		local at = tonumber(st.unsettled)
		st.unsettled = nil
		return Recheck(st, true, at)
	end
	if settling then return end
	settling = true
	C_Timer.After(wait, function()
		settling = false
		if not Active() then return end
		api:Guard("achievements settle", function() Settle(State()) end)
		Bump()
	end)
end

local function Journaled(name, body)
	local now = GetTime()
	for i = #undoable, 1, -1 do
		if now - undoable[i].clock > UNDO_SECONDS then table.remove(undoable, i) end
	end
	local st, mine = State(), {}
	journal = mine
	api:Guard("achievements count", body, st)
	journal = nil
	undoable[#undoable + 1] = { name = name, clock = now, journal = mine }
	st.unsettled = time()
	Settle(st)
	Bump()
end

-- What is not a cast of yours: nothing can refuse it.
local function Counted(body)
	local st = State()
	ScoreDay(st)
	body(st)
	st.unsettled = time()
	Settle(st)
	Bump()
end

local function Mine(name)
	return type(ns.IsPlayerName) == "function" and ns.IsPlayerName(name) == true
end

local function Named(name)
	return type(name) == "string" and name ~= ""
end

-- Forgets who did what too long ago.
local function Sweep(list, now)
	for name, at in pairs(list) do
		if now - (type(at) == "table" and at.at or at) > RECENT_SECONDS then list[name] = nil end
	end
end

-- Whether `name` is in one of those lists still.
local function Lately(list, name, now)
	return list[name] ~= nil and now - list[name] <= RECENT_SECONDS
end

---------------------------------------------------------------------------
-- what the core tells
---------------------------------------------------------------------------

local function OnReceived(_, seen, _, _, back, unreached)
	if not Active() or type(seen) ~= "table" or not Named(seen.name) then return end
	local now, name = GetTime(), seen.name
	Sweep(recent, now)
	Sweep(raised, now)
	recent[name] = { at = now, passer = api:Plain(seen.inGroup) == false }
	beyond[name] = unreached == true or nil
	-- The one you asked, or the first of the class that heard you.
	local class = api:Plain(seen.class) or ""
	local request = asked[name]
	if not request or now - request.at > RECENT_SECONDS then request = askedClass[class] end
	if request and now - request.at <= RECENT_SECONDS then
		granted[name] = now
		-- The target and the class point to one request. An answer through
		-- either route spends it, even if the target's class was withheld.
		if asked[request.name] == request then asked[request.name] = nil end
		if request.class and askedClass[request.class] == request then askedClass[request.class] = nil end
	end
	Counted(function(st)
		Collect(st, "givers", name, "givers")
		Credit(st, "received", name)
		if back then Credit(st, "twoway", name) end
		if Lately(raised, name, now) then Happened(st, "secondwind") end
		Kindred(st, name)
	end)
end

-- Everybody else one cast reached: the group version's members, a shout's
-- hearers, or the rest of the group where any buff lands on all of it. Never
-- you, whom it covers too, nor a pet.
local function Others(pending)
	local group = type(pending.group) == "table" and pending.group or nil
	local names = group and group.members or pending.shoutMembers or pending.wideMembers
	local out, pets = {}, type(pending.widePets) == "table" and pending.widePets or {}
	for _, name in ipairs(type(names) == "table" and names or {}) do
		if Named(name) and not Mine(name) and not pets[name] then out[#out + 1] = name end
	end
	return out, group
end

-- What the cast itself was, beyond whom it reached: how many, a whole group,
-- and the class's own cards that are about it.
local function OwnCast(st, pending, group, reached)
	Raise(st, "widest", reached)
	local key, calling = pending.buffKey, A.Arrange().calling
	-- How many people the cast was for, you among them: the party, raid or
	-- class of a group version (the core counts it), or the group itself where
	-- any buff lands on all of it and everybody else it is any use to was reached.
	local size = group and tonumber(group.size) or 0
	if not group and type(pending.wideMembers) == "table" then
		local n = type(GetNumGroupMembers) == "function" and api:Plain(GetNumGroupMembers()) or 0
		if reached >= math.max(1, tonumber(pending.wideWants) or n - 1) then size = n end
	end
	if size >= 3 and not (group and group.class) then OnceADay(st, "fullHouses") end
	if calling == "mage" and key == "intellect" and size >= 5 then Happened(st, "callingHidden") end
	if calling == "paladin" and BLESSINGS[key] and math.max(size, reached) >= 3 then Happened(st, "callingHidden") end
	if calling == "warrior" and key == "battleshout" and pending.inGroup == true then
		OnceADay(st, "calling")
		if reached >= 4 then Happened(st, "callingHidden") end
	end
end

local function OnSettled(_, name, debt, pending)
	if not Active() or not Named(name) then return end
	pending = type(pending) == "table" and pending or {}
	-- A pet is nobody's favour and no gift to anybody; a group member's finds the
	-- moment of its own, a passer-by's (Queue.lua, stray) does not.
	if pending.pet == true then
		if pending.inGroup == true then Journaled(name, function(st) Happened(st, "goodboy") end) end
		return
	end
	Journaled(name, function(st)
		ScoreDay(st)
		local now, others, group = GetTime(), Others(pending)
		if pending.res then
			Sweep(raised, now)
			Rescued(st, name)
			for _, other in ipairs(others) do Rescued(st, other) end
			return
		end
		local key, inGroup = pending.buffKey, pending.inGroup == true
		local unasked = not debt and pending.reason ~= "asked" and not inGroup
		FirstGift(st, unasked)
		Gave(st, name, key)
		if inGroup then Credit(st, "groups", name) end
		for _, other in ipairs(others) do
			Gave(st, other, key)
			Credit(st, "groups", other)
		end
		OwnCast(st, pending, group, #others + 1)
		if inGroup and pending.sweep == "readycheck" then OnceADay(st, "readyDays") end
		local zone = type(GetRealZoneText) == "function" and api:Plain(GetRealZoneText()) or nil
		Collect(st, "zones", zone, "zones")
		if Named(zone) then A.WeekCount(st, "zones", zone) end
		if debt then
			local heard = recent[name]
			Returned(st, name, type(debt) == "table" and debt.class or nil,
				heard ~= nil and now - heard.at <= QUICK_SECONDS)
			Kindred(st, name)
		elseif pending.reason == "asked" then
			-- Whoever the cast was aimed at asked; the rest of a group cast did
			-- only where the core says everybody it covered did.
			Credit(st, "asked", name)
			if group and group.asked == true then
				for _, other in ipairs(others) do Credit(st, "asked", other) end
			end
			local since = tonumber(pending.askedAt)
			if since and now - since <= PROMPT_SECONDS then Credit(st, "promptly", name) end
		elseif unasked then
			Stranger(st, name)
		end
	end)
end

-- Only a favour whose time ran out is left unanswered: one let go because they
-- already wear your buff, or because you put them on the list, owes nothing, and
-- one you had nothing to reach them with was never yours to answer.
local function OnLetGo(_, name, why)
	if not Active() or why ~= nil then return end
	if Named(name) and beyond[name] then
		beyond[name] = nil
		return
	end
	local st = State()
	local score, clean = ScoreDay(st)
	score.expired = score.expired + 1
	if clean then Settle(st) end
end

local function OnRefused(_, name, clock)
	if not Active() then return end
	for i = #undoable, 1, -1 do
		local one = undoable[i]
		if one.name == name and one.clock == clock then
			table.remove(undoable, i)
			for at = #one.journal, 1, -1 do one.journal[at]() end
			Bump()
			return
		end
	end
end

local function OnCure(_, name)
	if not Active() or not Named(name) then return end
	Journaled(name, function(st)
		Credit(st, "cures", name)
		DayWith(st, "personDays", "cure\0" .. name, Day(), "cureDays")
	end)
end

local function OnThanked(_, name)
	if not Active() or not Named(name) then return end
	local now, guest = GetTime(), A.Arrange().calling == "guest"
	local wanted = Lately(granted, name, now)
	Counted(function(st)
		local day = Day()
		if st.thankDays.last ~= day then
			st.thankDays = { n = (tonumber(st.thankDays.n) or 0) + 1, last = day }
			st.metrics.thankDays = (st.metrics.thankDays or 0) + 1
		end
		Credit(st, "thanks", name)
		Answered(st, name)
		if wanted then
			granted[name] = nil
			Credit(st, "please", name)
			if guest then Collect(st, "calling", name, "calling") end
		end
		if guest and DayWith(st, "personDays", "thank\0" .. name, day, "guestDays") >= 3 then
			Happened(st, "callingHidden")
		end
	end)
end

local function OnEcho(_, name)
	if not Active() then return end
	Counted(function(st) Credit(st, "echoes", name) end)
end

-- A polite ask went out: it counts for nothing until the buff came and was
-- thanked for. `class` is told where the line was said aloud and named nobody:
-- everybody of it near heard it.
local function OnAsked(_, name, class)
	if not Active() or not Named(name) then return end
	local now = GetTime()
	Sweep(asked, now)
	Sweep(granted, now)
	local request = { at = now, name = name, class = class }
	if class then askedClass[class] = request end
	asked[name] = request
end

local function OnHeard(_, name)
	if not Active() or not Named(name) then return end
	met[name] = true
	Counted(function(st) Kindred(st, name) end)
end

local function OnService(_, kind, name)
	if not Active() then return end
	Counted(function(st)
		Collect(st, "serviceKinds", kind, "serviceKinds")
		Collect(st, "servicePeople", name, "servicePeople")
		Collect(st, "people", name, "people")
		if kind == "portal" or kind == "summon" then Collect(st, "homePeople", name, "homePeople") end
		Credit(st, "services", type(name) == "string" and name or kind)
	end)
end

---------------------------------------------------------------------------
-- starting up
---------------------------------------------------------------------------

-- One row of the favour ledger, counted on the day it happened, as the event
-- it was would have been.
local function SeedRow(st, row)
	local name, at = row.name, row.doneAt or row.at
	if not Named(name) then return end
	if row.kind == "received" then
		Collect(st, "givers", name, "givers")
		Credit(st, "received", name, 1, row.at)
		if row.state == "returned" then
			FirstGift(st, false, at)
			Gave(st, name, row.key, at)
			Returned(st, name, row.class, type(row.doneAt) == "number" and type(row.at) == "number"
				and row.doneAt - row.at <= QUICK_SECONDS, at)
		elseif row.state == "letgo" and row.why == "expired" and A.CanDo("open") then
			-- With nothing for a passer-by, a warrior's row does not say whether the
			-- shout could reach them (`beyond`): it is held against nobody.
			local score = ScoreDay(st, at)
			score.expired = score.expired + 1
		elseif row.state == "back" then
			-- Buffed back by somebody buffed first.
			Credit(st, "twoway", name, 1, row.at)
		end
	elseif row.kind == "given" and row.res then
		Rescued(st, name, at)
	elseif row.kind == "given" then
		local unasked = not row.asked and row.to ~= "group"
		FirstGift(st, unasked, at)
		Gave(st, name, row.key, at)
		-- How many a group cast covered, perhaps you among them: whom else, the
		-- row does not say, so the one it names counts, and one fewer it reached.
		if row.to == "group" then
			Credit(st, "groups", name, 1, at)
			Raise(st, "widest", math.max(1, (tonumber(row.covered) or 1) - 1))
		end
		if row.asked then Credit(st, "asked", name, 1, at) end
		if unasked then Stranger(st, name, at) end
	end
end

-- What only answers for lately: the caps of today, and of yesterday for a
-- session that runs past midnight; a fortnight of what each day added; four
-- months of days, whose totals stay.
local function Prune(st)
	local today = DayNumber(Day())
	if not today then return end
	for field, kept in pairs({ capped = 2, week = WEEK_KEPT, days = DAYS_KEPT }) do
		for day in pairs(st[field]) do
			local n = DayNumber(day)
			if not n or today - n >= kept then st[field][day] = nil end
		end
	end
	st.bestDay = nil
end

-- What the ledger remembers, counted into a record that never read it. Until
-- 1.16.3 no character but the account's first did, so such a record may have
-- counts of its own: the caps of all its days are there still, and what it has
-- already is not counted again. Its last day, the runs that end with it and that
-- day's score stay as they stand, and are set aside while the rows are counted, or
-- the day before it would be taken for another time zone's (Showed).
local function Seed(st)
	local last, gift, score = st.lastDay, st.firstGift, st.score
	local streak, weeks = st.metrics.streak or 0, st.weeks.run or 0
	if last then st.score, st.lastDay = nil, nil end
	own = {}
	for day in pairs(st.capped) do
		for key in pairs(Capped(st, day)) do
			if key:match("^(%Z+)") == "returns" then own[day] = (own[day] or 0) + 1 end
		end
	end
	-- Oldest first, or a run of days is never longer than the one day each
	-- row finds nothing before.
	local rows = {}
	for i, row in ipairs(api:RecentLedgerEntries(200)) do
		rows[i] = { row = row, at = tonumber(row.doneAt or row.at) or 0, order = -i }
	end
	table.sort(rows, function(a, b)
		if a.at ~= b.at then return a.at < b.at end
		return a.order < b.order
	end)
	for _, one in ipairs(rows) do
		SeedRow(st, one.row)
		-- A goal the row and the record's own counts reach together is dated by
		-- neither, and told to nobody.
		if last then st.unsettled = nil
		else Recheck(st, false, one.row.doneAt or one.row.at) end
	end
	ScoreDay(st, time())
	st.seeded = true
	if not last then return end
	if type(score) == "table" then
		-- The day under way has what the ledger adds to it, and no older day's count goes
		-- back for it.
		local whole = score.day == st.score.day and st.score or score
		score.returns = math.max(score.returns or 0, whole.returns or 0)
		score.expired = math.max(score.expired or 0, whole.expired or 0)
		score.before = math.max(score.before or 0, st.metrics.differentDaily or 0)
	end
	st.lastDay, st.daysLast, st.firstGift, st.score = last, last, gift, score
	local run, weekRun = Runs(st, last)
	st.metrics.streak, st.weeks = math.max(streak, run), { last = WeekNumber(last), run = math.max(weeks, weekRun) }
	st.metrics.bestStreak = math.max(st.metrics.bestStreak or 0, run)
	st.metrics.bestWeeks = math.max(st.metrics.bestWeeks or 0, weekRun)
	-- A clean day found out just now goes where it belongs: the journal is oldest first.
	local log = st.log
	for i = 2, #log do
		for j = i, 2, -1 do
			if log[j].at >= log[j - 1].at then break end
			log[j], log[j - 1] = log[j - 1], log[j]
		end
	end
end

local function Past()
	local st = State()
	if not st.seeded then Seed(st) end
	-- What was counted just before a reload is told with its own time (Start).
	if not st.unsettled then Recheck(st, false) end
	Prune(st)
end

-- The last day played is scored, and what it brings is told as it would be at the
-- day's first count.
local function Start()
	local st = State()
	local at = tonumber(st.unsettled)
	st.unsettled = nil
	Recheck(st, at ~= nil, at)
	if select(2, ScoreDay(st)) then Recheck(st, true) end
end

local initialized = false
local function Initialize()
	if initialized then return end
	initialized = true
	-- On the first frame. The client puts MannersAchievementsDB back only once this
	-- folder's files have run, over whatever they made of it: nothing read or counted
	-- before that is kept. The other modules are loaded by then too: what this
	-- character can earn is known, and how to tell it.
	C_Timer.After(0, function()
		if not Active() then return end
		api:Guard("achievements past", Past)
		ready = true
		A.Forget()
		api:Guard("achievements ready", Start)
		Bump()
	end)
end

-- A module came or went, and what it alone makes possible with it.
local function OnModule(_, id)
	if id == "achievements" then return end
	A.Forget()
	Bump()
end

api:RegisterCallback("CoreReady", Initialize)
-- Optional addons usually load after Manners has initialized: no CoreReady comes
-- then, and `initialized` makes a later one harmless.
if api:GetDB() then Initialize() end
api:RegisterCallback("Favour.Received", OnReceived, A)
api:RegisterCallback("Favour.Settled", OnSettled, A)
api:RegisterCallback("Favour.LetGo", OnLetGo, A)
api:RegisterCallback("Favour.Refused", OnRefused, A)
api:RegisterCallback("Thanked", OnThanked, A)
api:RegisterCallback("Thanked.Echo", OnEcho, A)
api:RegisterCallback("Ask.Sent", OnAsked, A)
api:RegisterCallback("Share.Heard", OnHeard, A)
api:RegisterCallback("Service.Given", OnService, A)
api:RegisterCallback("Cure.Given", OnCure, A)
api:RegisterCallback("ModuleStateChanged", OnModule, A)
api:RegisterCallback("ModuleLoaded", OnModule, A)

A.SETTINGS = SETTINGS
A.DayNumber, A.WeekNumber, A.Undo, A.Log, A.Characters = DayNumber, WeekNumber, Undo, Log, Characters
A.Active, A.Day, A.Database, A.State, A.CharacterKey, A.Fresh = Active, Day, Database, State, CharacterKey, Fresh
A.Copy = Copy
A.Value, A.Standing, A.EarnedOn, A.Bump = Value, Standing, EarnedOn, Bump
A.ThisWeek, A.WeeksInARow, A.Regulars = ThisWeek, WeeksInARow, Regulars
function A.Version() return version end
function A.Ready() return ready end
