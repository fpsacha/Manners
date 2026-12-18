-- What MannersAchievementsDB holds (Modules/Achievements/Rules.lua): the saves
-- of versions 1 and 2 read by version 3, with every goal, count and date kept,
-- what is pruned at a login, and the settings beside the characters.
--
-- Every scenario name starts with "achievements-saved:" so the mutations in
-- tests/mutations/achievements-saved.py can name the one that has to catch them.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail = H.fail
local clock = dofile(dir .. "/tests/achievements_clock.lua")(H)
local DAY, epochOf, clocked, settled, owed = clock.DAY, clock.epochOf, clock.clocked, clock.settled, clock.owed
local over = clock.over

local P = "achievements-saved: "

local function set(...)
	local out = {}
	for i = 1, select("#", ...) do out[(select(i, ...))] = true end
	return out
end
-- `n` names into a set.
local function crowd(n, word)
	local out = {}
	for i = 1, n do out[(word or "Friend") .. " " .. i] = true end
	return out
end
local function count(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end
local function copy(t)
	local out = {}
	for key, value in pairs(t) do out[key] = type(value) == "table" and copy(value) or value end
	return out
end

-- A priest's save as 1.15 wrote it, after some weeks: the days from 1 to 24
-- April but the 10th, the caps of every one of them still there, and goals
-- reached under version 2's numbers.
local function version2()
	local days, capped = {}, {}
	for d = 1, 24 do
		if d ~= 10 then
			local day = ("202604%02d"):format(d)
			days[day] = true
			capped[day] = { ["returns\0Anna Aim"] = true, ["given\0Anna Aim"] = true, ["received\0Anna Aim"] = true }
		end
	end
	return {
		class = "PRIEST", seeded = true, version = 2,
		metrics = { returns = 320, quick = 30, received = 410, givers = 60, given = 900, people = 140, strangers = 260,
			groups = 260, res = 12, rescues = 3, asked = 30, thanks = 90, thankDays = 20, activeDays = 23, streak = 14,
			bestStreak = 14, cleanDays = 8, differentDaily = 11, returnDays = 4, strangerDays = 3, classes = 5,
			spells = 3, services = 30, servicePeople = 26, serviceKinds = 2, refused = 1, early = 1, medals = 33 },
		earned = { first = 1, returns = 2, swift = 2, day10 = 2, regular = 1, classes = 2, week = 2, kind = 1,
			strangers = 2, given = 1, people = 2, gifts = 1, threedays = 1, raid = 2, res = 1, guardian = 1,
			liked = 2, company = 2, asked = 2, courtesy = 2, trades = 1, thanks = 2, notes = 2, host = 2, grace = 1,
			daily = 1, streak = 2, early = 1, medals = 2 },
		when = { first = epochOf(2026, 4, 1), returns = epochOf(2026, 4, 12), swift = epochOf(2026, 4, 13),
			day10 = epochOf(2026, 4, 14), regular = epochOf(2026, 4, 4), classes = epochOf(2026, 4, 15),
			kind = epochOf(2026, 4, 1), strangers = epochOf(2026, 4, 20), grace = epochOf(2026, 4, 5),
			liked = epochOf(2026, 4, 18), company = epochOf(2026, 4, 19), streak = epochOf(2026, 4, 17),
			early = epochOf(2026, 4, 2), medals = epochOf(2026, 4, 21) },
		days = days, capped = capped, dirtyDays = set("20260403", "20260409"),
		personDays = { ["Anna Aim"] = set("20260401", "20260402", "20260403", "20260404"),
			["Bo Brisk"] = set("20260405", "20260407", "20260409"), ["Cy Cole"] = set("20260411"),
			["res\0Dead Dora"] = set("20260405", "20260406", "20260408") },
		strangerDays = { ["Walter Wade"] = set("20260401", "20260404", "20260424") },
		thankDays = set("20260401", "20260402", "20260423"),
		classes = set("MAGE", "DRUID", "WARLOCK", "WARRIOR", "PALADIN"),
		people = crowd(140), givers = crowd(60), servicePeople = crowd(26),
		serviceKinds = set("trade", "levitate"), spells = set("Power Word: Fortitude", "Divine Spirit", "Fear Ward"),
	}
end

-- And what version 1 wrote: 10, 100 and 1000 for every achievement, no dates.
local function version1()
	local capped = {}
	for _, day in ipairs({ "20251124", "20251125", "20251126", "20251201" }) do
		capped[day] = { ["returns\0Anna Aim"] = true, ["strangers\0Walter Wade"] = true }
	end
	return {
		class = "PRIEST", seeded = true, dirtyDays = set("20251125"),
		metrics = { returns = 130, quick = 12, strangers = 1100, groups = 40, res = 11, rescues = 2, asked = 14,
			services = 30, thanks = 25, cleanDays = 10, differentDaily = 10, returnDays = 4, strangerDays = 4 },
		earned = { first = 2, hundred = 2, swift = 1, week = 1, strangers = 3, day10 = 1, raid = 1, res = 1,
			asked = 1, courtesy = 1, thanks = 1 },
		capped = capped, classes = set("MAGE", "DRUID", "WARRIOR"),
		personDays = { ["Anna Aim"] = set("20251124", "20251125", "20251126", "20251201") },
		strangerDays = { ["Walter Wade"] = set("20251124", "20251125", "20251126", "20251201") },
	}
end

local function priest() Mock.class = "PRIEST" end

-- The counts an older version kept that are kept still, by their own names.
local KEPT = { "returns", "quick", "received", "givers", "given", "people", "strangers", "groups", "res", "rescues",
	"asked", "thanks", "thankDays", "activeDays", "streak", "bestStreak", "cleanDays", "differentDaily",
	"returnDays", "strangerDays", "classes", "services", "servicePeople", "serviceKinds", "early" }

-- Nothing of `old` is gone from `st`: no goal, no count and no date.
local function nothingLost(scenario, A, st, old)
	for id, tier in pairs(old.earned) do
		local def = A.BY_ID[id]
		if def then
			local most = def.arrange and 3 or #def.goals
			local kept = st.earned[id] or 0
			if kept < math.min(tier, most) then
				fail(scenario, ("%s was at goal %d and reads %s"):format(id, tier, tostring(kept)))
			end
			if A.TierOf(st, def) < 1 then fail(scenario, id .. " reads as not earned") end
			if not A.Listed(st, def) then fail(scenario, id .. " is off the board") end
		elseif st.earned[id] then
			fail(scenario, id .. ", retired, is kept")
		end
	end
	for _, metric in ipairs(KEPT) do
		local was = old.metrics[metric]
		if was and (st.metrics[metric] or 0) < was then
			fail(scenario, ("%s read %d and reads %s"):format(metric, was, tostring(st.metrics[metric])))
		end
	end
	for id, when in pairs(old.when or {}) do
		if st.when[id] ~= when then fail(scenario, id .. "'s date reads " .. tostring(st.when[id])) end
		local at, known = A.EarnedOn(st, A.BY_ID[id], math.min(old.earned[id], #A.BY_ID[id].goals))
		if at ~= when or not known then fail(scenario, id .. "'s goal is dated " .. tostring(at)) end
	end
end

do
	local scenario = P .. "a version 2 save keeps every goal, count and date"
	local old = version2()
	clocked(scenario, epochOf(2026, 4, 25), { setup = priest, saved = copy(old) }, function(ns, api, st)
		local A = ns.Achievements
		nothingLost(scenario, A, st, old)
		if st.version ~= 3 then fail(scenario, "it is still version " .. tostring(st.version)) end
		local m = st.metrics
		-- Goals that ask for less now are reached, and not dated: nobody knows when.
		if st.earned.returns ~= 3 or A.EarnedOn(st, A.BY_ID.returns, 3) ~= epochOf(2026, 4, 25)
			or select(2, A.EarnedOn(st, A.BY_ID.returns, 3)) then
			fail(scenario, "320 returns reached goal " .. tostring(st.earned.returns) .. ", or are dated")
		end
		if A.EarnedOn(st, A.BY_ID.returns, 1) ~= epochOf(2026, 4, 12) then fail(scenario, "an earlier goal is dated after a later one") end
		if st.earned.sevendays ~= 1 or not st.migratedAt then fail(scenario, "a run of fourteen days is no Seven Days of Grace") end
		-- The days, folded: the runs, the weeks, the month, the people.
		if m.bestWeeks ~= 4 or m.months ~= 1 or m.activeDays ~= 23 then
			fail(scenario, ("%s weeks, %s months, %s days"):format(tostring(m.bestWeeks), tostring(m.months), tostring(m.activeDays)))
		end
		if st.firstDay ~= "20260401" or st.lastDay ~= "20260424" then fail(scenario, "the first day reads " .. tostring(st.firstDay)) end
		local anna = st.personDays["Anna Aim"]
		if anna.n ~= 4 or anna.last ~= "20260404" then fail(scenario, "Anna's four days read " .. tostring(anna.n)) end
		if st.personDays["res\0Dead Dora"].n ~= 3 then fail(scenario, "the resurrections are not folded") end
		if m.oldfriends ~= 2 then fail(scenario, "two old friends read " .. tostring(m.oldfriends)) end
		if st.thankDays.n ~= 3 or st.thankDays.last ~= "20260423" then fail(scenario, "the days of thanks are not folded") end
		if st.serviceKinds.trade then fail(scenario, "a trade is still a kind of its own") end
		if st.spells or st.dirtyDays or m.spells or m.refused then fail(scenario, "what nothing reads is kept") end
		-- It was worth 800 points, Pillar of Good Manners: the tenth rank of twelve now.
		local stand = A.Standing(st)
		if stand.ladder[stand.rank].name ~= ns.L["Pillar of Good Manners"] then
			fail(scenario, "Pillar of Good Manners is now " .. stand.ladder[stand.rank].name)
		end
		-- The journal, oldest first, with what is dated alone.
		if #st.log ~= count(old.when) then fail(scenario, #st.log .. " lines for " .. count(old.when) .. " dates") end
		for i = 2, #st.log do
			if st.log[i].at < st.log[i - 1].at then fail(scenario, "the journal is out of order") break end
		end
		-- The next day goes on from there.
		local returns, streak = m.returns, m.streak
		settled(api, "Anna Aim", owed(), { reason = "owed" })
		if m.returns ~= returns + 1 or st.personDays["Anna Aim"].n ~= 5 then fail(scenario, "a fifth day with Anna was not counted") end
		if m.streak ~= streak + 1 then fail(scenario, "the run of days started over: " .. tostring(m.streak)) end
		over()
		if st.earned.welcomeback ~= 1 then fail(scenario, "three weeks away is no Long Time No See") end
	end)
end

do
	local scenario = P .. "a version 1 save keeps every goal and count, and finds the days it was used on"
	local old = version1()
	clocked(scenario, epochOf(2026, 4, 25), { setup = priest, saved = copy(old) }, function(ns, _, st)
		nothingLost(scenario, ns.Achievements, st, old)
		if st.metrics.classes ~= 3 then fail(scenario, "three classes read " .. tostring(st.metrics.classes)) end
		if st.metrics.activeDays ~= 4 or st.metrics.bestStreak ~= 3 then
			fail(scenario, ("four days, three in a row, read %s and %s"):format(tostring(st.metrics.activeDays), tostring(st.metrics.bestStreak)))
		end
		if st.earned.returns ~= 2 or st.earned.strangers ~= 3 or st.earned.courtesy ~= 2 then
			fail(scenario, "the counts did not reach the goals they meet")
		end
		for id in pairs(st.when) do fail(scenario, id .. " was given a date: " .. tostring(st.when[id])) end
		if #st.log ~= 0 then fail(scenario, "the journal holds what has no date") end
	end)
end

do
	-- 1.15 run again after this version: it drops the goals, reads them again
	-- off the counts, and adds days to the folded ones its own way.
	local scenario = P .. "a save an older version wrote over is read again with nothing lost"
	local old = version2()
	local kept
	clocked(scenario, epochOf(2026, 4, 25), { setup = priest, saved = old }, function(_, _, st) kept = copy(st) end)
	if not kept then return end
	local dates = copy(kept.whenTier)
	local had = copy(kept.earned)
	kept.version, kept.earned, kept.when = 2, { first = 1, returns = 2 }, { first = epochOf(2026, 4, 26), returns = epochOf(2026, 4, 26) }
	kept.personDays["Anna Aim"]["20260426"] = true
	kept.thankDays["20260426"] = true
	-- It keeps no count of days but the ones in the list: of two hundred, the last
	-- hundred and twenty are there, and the one it was played on.
	local last = epochOf(2026, 4, 24)
	kept.daysTotal, kept.days = 200, { ["20260426"] = true }
	for i = 0, 119 do kept.days[os.date("!%Y%m%d", last - i * DAY)] = true end
	kept.metrics.activeDays = 121
	clocked(scenario, epochOf(2026, 4, 27), { setup = priest, saved = copy(kept) }, function(ns, _, st)
		local A = ns.Achievements
		if st.personDays["Anna Aim"].n ~= 5 or st.personDays["Anna Aim"].last ~= "20260426" then
			fail(scenario, "Anna's days read " .. tostring(st.personDays["Anna Aim"].n))
		end
		if st.thankDays.n ~= 4 then fail(scenario, "the days of thanks read " .. tostring(st.thankDays.n)) end
		if st.metrics.returns ~= 320 or A.TierOf(st, A.BY_ID.returns) ~= 3 then fail(scenario, "the returns are lost") end
		for id, tier in pairs(had) do
			if (st.earned[id] or 0) < tier then fail(scenario, ("%s was at goal %d and reads %s"):format(id, tier, tostring(st.earned[id]))) end
		end
		if st.metrics.activeDays ~= 201 then fail(scenario, "two hundred days and one more read " .. tostring(st.metrics.activeDays)) end
		settled(MannersAPI, "Anna Aim", owed(), { reason = "owed" })
		if st.metrics.activeDays ~= 202 or st.daysTotal ~= 202 then fail(scenario, "the next day reads " .. tostring(st.metrics.activeDays)) end
		for id, times in pairs(dates) do
			for tier, at in pairs(times) do
				if not (st.whenTier[id] and st.whenTier[id][tier] == at) then fail(scenario, id .. "'s date is lost") end
			end
		end
		if #st.log < count(version2().when) then fail(scenario, "the journal is lost") end
	end)
end

do
	-- Switched off and the interface reloaded, Combat and Services take a fair part
	-- of what there is to earn with them.
	local scenario = P .. "a module switched off makes no rank and no goal of Well Mannered cheaper"
	local ladder, medals, kept
	for _, class in ipairs({ "PRIEST", "MAGE" }) do
		local function as() Mock.class = class end
		clocked(scenario, epochOf(2026, 5, 4), { setup = as, modules = { "Combat", "Services" } }, function(ns, _, st)
			local A = ns.Achievements
			ladder, medals, kept = A.Standing(st).ladder, copy(A.BY_ID.medals.goals), copy(st)
		end)
		if not kept then return end
		clocked(scenario, epochOf(2026, 5, 5), { setup = as, saved = copy(kept) }, function(ns, _, st)
			local A = ns.Achievements
			local now = A.Standing(st)
			-- A mage's list is so much shorter that nobody could reach the last rank
			-- of the longer one: his stands where all there is now would.
			if class == "PRIEST" then
				for i, step in ipairs(now.ladder) do
					if step.at ~= ladder[i].at then fail(scenario, ("rank %d asks for %d points, and %d with the modules on"):format(i, step.at, ladder[i].at)) end
				end
				for i, goal in ipairs(A.BY_ID.medals.goals) do
					if goal ~= medals[i] then fail(scenario, ("Well Mannered asks for %d goals, and %d with the modules on"):format(goal, medals[i])) end
				end
			elseif now.ladder[12].at <= 0.9 * now.max + 5 or now.ladder[12].at > now.max then
				fail(scenario, ("a mage's last rank asks for %d of %d points"):format(now.ladder[12].at, now.max))
			end
			-- Started over, what there is to earn is the same character's.
			H.findOption(ns.optionsTable, "achievementReset").func()
			if A.Standing(A.State()).ladder[12].at ~= now.ladder[12].at then fail(scenario, "starting over makes the last rank cheaper") end
		end)
		-- One who never had them is measured by what there is.
		clocked(scenario, epochOf(2026, 5, 5), { setup = as }, function(ns, _, st)
			local now = ns.Achievements.Standing(st)
			if math.abs(now.ladder[12].at - 0.9 * now.max) > 2.5 then fail(scenario, "without the modules the last rank asks for " .. now.ladder[12].at .. " of " .. now.max) end
		end)
	end
end

do
	local scenario = P .. "a login forgets the days that answer for nothing, and keeps their totals"
	local at = epochOf(2026, 12, 18)
	clocked(scenario, at, { before = function()
		local key = MannersAPI:Plain(UnitGUID("player")) .. ":" .. select(2, UnitClass("player"))
		local st = { version = 3, seeded = true, class = "MAGE", bestRank = 1, capped = {}, week = {}, days = {}, log = {},
			metrics = { activeDays = 200 }, lastDay = "20261218", firstDay = "20260601" }
		for i = 0, 199 do
			local day = date("%Y%m%d", at - i * DAY)
			st.capped[day], st.week[day], st.days[day] = { ["given\0Anna"] = true }, { given = 1 }, true
		end
		for i = 1, 200 do st.log[i] = { at = at - (200 - i) * DAY, id = "returns", tier = 1 } end
		MannersAchievementsDB = { characters = { [key] = st } }
	end }, function(_, api, st)
		if count(st.capped) ~= 2 or not st.capped["20261217"] then fail(scenario, count(st.capped) .. " days of caps, not today's and yesterday's") end
		if count(st.week) ~= 14 or count(st.days) ~= 120 then
			fail(scenario, ("%d days of what each added and %d days, not 14 and 120"):format(count(st.week), count(st.days)))
		end
		if st.metrics.activeDays ~= 200 then fail(scenario, "the total went with the days") end
		api:Fire("Thanked", "Anna Aim")
		if #st.log > 150 then fail(scenario, "the journal holds " .. #st.log .. " lines") end
		if st.log[#st.log].id ~= "thanks" then fail(scenario, "the newest line is " .. tostring(st.log[#st.log].id)) end
	end)
end
