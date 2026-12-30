-- How each achievement is counted (Modules/Achievements/Rules.lua): the events
-- the core tells, on a clock of their own, against what may and may not move
-- each count. That the core tells them from the real press, cast, chat line or
-- trade is in ask.lua, cures.lua, cure-people.lua, groupbuffs.lua, res.lua,
-- raidsplit.lua, thank11-fixes.lua and courtesy.lua, which read the same counts.
--
-- Every scenario name starts with "achievements-rules:" so the mutations in
-- tests/mutations/achievements-rules.py can name the one that has to catch them.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail = H.fail
local clock = dofile(dir .. "/tests/achievements_clock.lua")(H)
local DAY, epochOf, clocked, settled, owed = clock.DAY, clock.epochOf, clock.clocked, clock.settled, clock.owed
local over = clock.over

local P = "achievements-rules: "
local START = epochOf(2026, 5, 4)

local function as(class, flavour, env)
	env = env or {}
	env.setup = function()
		if flavour then Mock.setFlavour(flavour) end
		Mock.class = class
	end
	return env
end

-- A press on somebody in the group, on a passer-by, and one that returns a buff.
local function grouped(key, more)
	local out = { reason = "group", inGroup = true, buffKey = key }
	for field, value in pairs(more or {}) do out[field] = value end
	return out
end
local function passing(key) return { reason = "nearby", inGroup = false, buffKey = key } end
local function returning(key) return { reason = "owed", inGroup = false, buffKey = key } end

-- want(metric, value): what a count reads.
local function reader(scenario, st)
	return function(metric, value, why)
		local now = st.metrics[metric] or 0
		if now ~= value then fail(scenario, ("%s reads %s, not %s%s"):format(metric, tostring(now), value, why and ": " .. why or "")) end
	end
end

---------------------------------------------------------------------------
-- gratitude
---------------------------------------------------------------------------

do
	local scenario = P .. "twenty of the same thing in a day count once"
	clocked(scenario, START, as("PRIEST", nil, { modules = { "Combat", "Services" } }), function(_, api, st)
		local want = reader(scenario, st)
		for _ = 1, 20 do
			api:Fire("Share.Heard", "Anna")
			api:Fire("Ask.Sent", "Anna")
			api:Fire("Favour.Received", { name = "Anna", inGroup = false }, nil, nil, true)
			settled(api, "Anna", owed(), returning("fortitude"))
			settled(api, "Walter", nil, passing("fortitude"))
			settled(api, "Gwen", nil, grouped("fortitude", { sweep = "readycheck", group = { members = { "Hugo" }, size = 3 } }))
			settled(api, "Asker", nil, { reason = "asked", inGroup = false, buffKey = "spirit", askedAt = GetTime() })
			settled(api, "Dora", nil, { res = true, inGroup = true })
			api:Fire("Thanked", "Anna")
			api:Fire("Thanked.Echo", "Anna")
			api:Fire("Cure.Given", "Cy", true)
			api:Fire("Service.Given", "levitate", "Will")
			Mock.advance(1)
		end
		-- Divine Spirit is no priest's on Mists or retail, and retail's, with no
		-- Fear Ward, has the guests' pair: the one person asked and thanked.
		local _, _, about = api:GiftFamilies()
		for metric, value in pairs({ returns = 1, quick = 1, twoway = 1, received = 1, liked = 1, answered = 1, strangers = 1,
			given = 5, people = 6, groups = 2, gifts = about.spirit and 2 or 1, calling = about.fearward and 4 or 1, firstlight = 0, fullHouses = 1, readyDays = 1,
			asked = 1, promptly = 1, res = 1, cures = 1, cureDays = 1, services = 1, servicePeople = 1, thanks = 1,
			thankDays = 1, echoes = 1, please = 1, activeDays = 1, bestWeeks = 1, months = 1, kindred = 1 }) do
			want(metric, value)
		end
	end)
end

do
	local scenario = P .. "old friends, two days in a row and a fortnight away go by the days with each person"
	clocked(scenario, START, as("PRIEST"), function(_, api, st, go)
		local want = reader(scenario, st)
		local function back(name) settled(api, name, owed(), returning("fortitude")) end
		back("Anna")
		go(START + 2 * DAY)
		back("Anna")
		want("tomorrow", 0, "two days apart")
		want("oldfriends", 0)
		go(START + 3 * DAY)
		back("Anna")
		want("tomorrow", 1)
		want("oldfriends", 1)
		go(START + 4 * DAY)
		back("Anna")
		want("oldfriends", 1, "one person is one old friend")
		want("welcomeback", 0)
		go(START + 17 * DAY)
		back("Anna")
		want("welcomeback", 0, "thirteen days away")
		go(START + 31 * DAY)
		back("Anna")
		want("welcomeback", 1)
		if st.earned.oldfriends then fail(scenario, "one of the three old friends is enough") end
	end)
end

do
	local scenario = P .. "being buffed counts once it is answered, by a thank-you or a buff"
	clocked(scenario, START, as("PRIEST"), function(_, api, st)
		local want = reader(scenario, st)
		for i = 1, 3 do api:Fire("Favour.Received", { name = "Giver " .. i }) end
		want("liked", 0)
		want("answered", 0)
		api:Fire("Thanked", "Giver 1")
		settled(api, "Giver 2", owed(), returning("fortitude"))
		api:Fire("Thanked", "Somebody Else")
		want("liked", 2)
		want("answered", 2)
		want("received", 3)
	end)
end

---------------------------------------------------------------------------
-- generosity
---------------------------------------------------------------------------

do
	local scenario = P .. "the first buff of the day counts when it is a passer-by's, unasked"
	clocked(scenario, START, as("PRIEST"), function(_, api, st, go)
		local want = reader(scenario, st)
		settled(api, "Walter", nil, passing("fortitude"))
		want("firstlight", 1)
		go(START + DAY)
		settled(api, "Gwen", nil, grouped("fortitude"))
		settled(api, "Walter", nil, passing("fortitude"))
		want("firstlight", 1, "a party member was first")
		go(START + 2 * DAY)
		settled(api, "Asker", nil, { reason = "asked", inGroup = false, buffKey = "fortitude" })
		want("firstlight", 1, "it was asked for")
		go(START + 3 * DAY)
		local at = settled(api, "Wren", nil, passing("fortitude"))
		want("firstlight", 2)
		api:Fire("Favour.Refused", "Wren", at)
		want("firstlight", 1, "the cast was refused")
		settled(api, "Wren", nil, passing("fortitude"))
		want("firstlight", 2, "the cast that then landed was the first")
	end)
end

do
	local scenario = P .. "a passer-by's buff passed on to another within a minute"
	clocked(scenario, START, as("PRIEST"), function(_, api, st)
		local want = reader(scenario, st)
		api:Fire("Favour.Received", { name = "Gwen", inGroup = true })
		settled(api, "Walter", nil, passing("fortitude"))
		want("forward", 0, "a party member buffed you")
		api:Fire("Favour.Received", { name = "Wren", inGroup = false })
		settled(api, "Wren", nil, passing("fortitude"))
		want("forward", 0, "the same passer-by")
		Mock.advance(61)
		settled(api, "Will", nil, passing("fortitude"))
		want("forward", 0, "a minute later")
		api:Fire("Favour.Received", { name = "Wanda", inGroup = false })
		Mock.advance(30)
		settled(api, "Wolf", nil, passing("fortitude"))
		want("forward", 1)
	end)
end

do
	-- Varied Gifts and Every Blessing are told by the buff's family: a
	-- blessing and its greater version are one.
	local scenario = P .. "a paladin's blessings are told by their kind, and three blessed at once are Greater Still"
	clocked(scenario, START, as("PALADIN", "vanilla"), function(_, api, st)
		local want = reader(scenario, st)
		settled(api, "Gwen", nil, grouped("might"), 19740)
		settled(api, "Hugo", nil, grouped("might", { group = { class = "WARRIOR", members = { "Ivy" }, size = 2 } }), 25782)
		settled(api, "Ivy", nil, grouped("fireshield"))
		want("blessings", 1)
		want("gifts", 1)
		want("callingHidden", 0, "two of a class")
		want("fullHouses", 0, "a class is no party")
		settled(api, "Cora", nil, grouped("wisdom", { group = { class = "MAGE", members = { "Dora" }, size = 3 } }), 25894)
		want("blessings", 2)
		want("callingHidden", 1)
		want("fullHouses", 0, "three of a class are no party")
		over()
		if st.earned.call_paladin ~= 1 or st.earned.gifts then fail(scenario, "the blessings count for the wrong card") end
	end)
end

---------------------------------------------------------------------------
-- fellowship
---------------------------------------------------------------------------

do
	local scenario = P .. "one cast's width, and a whole group of three or more once a day"
	clocked(scenario, START, as("MAGE"), function(ns, api, st, go)
		local want = reader(scenario, st)
		local me = ns.UnitFullName and ns.UnitFullName("player") or table.concat({ UnitName("player") }, " ")
		local function cast(members, size)
			return settled(api, "Gwen", nil, grouped("intellect", { group = { members = members, size = size } }))
		end
		cast({}, 2)
		want("fullHouses", 0, "a party of two")
		cast({ "Hugo", me }, 3)
		want("widest", 2, "you are not one of them")
		want("fullHouses", 1)
		want("callingHidden", 0, "a party of three")
		cast({ "Hugo", "Ivy", "Cora" }, 5)
		want("widest", 4)
		want("fullHouses", 1)
		want("callingHidden", 1)
		want("calling", 4)
		go(START + DAY)
		local at = settled(api, "Raider 0", nil, grouped("intellect", { group = { members = { "Raider 1", "Raider 2", "Raider 3",
			"Raider 4", "Raider 5" }, size = 10 } }))
		want("fullHouses", 2)
		want("widest", 6)
		api:Fire("Favour.Refused", "Raider 0", at)
		want("fullHouses", 1)
		want("widest", 4, "the widest cast was refused")
		want("calling", 4)
	end)
end

do
	-- Where any buff lands on the whole group (Mists, retail) the group itself
	-- says whether everybody in it was reached.
	local scenario = P .. "a buff that lands on the whole party is a full house when everybody was reached"
	local real = GetNumGroupMembers
	clocked(scenario, START, as("MAGE", "mists"), function(_, api, st)
		local want = reader(scenario, st)
		rawset(_G, "GetNumGroupMembers", function() return 5 end)
		settled(api, "Gwen", nil, grouped("intellect", { wideMembers = { "Hugo", "Ivy" } }))
		want("fullHouses", 0, "one of the party was not reached")
		settled(api, "Gwen", nil, grouped("intellect", { wideMembers = { "Hugo", "Ivy", "Cora" } }))
		want("fullHouses", 1)
		want("callingHidden", 1)
	end)
	rawset(_G, "GetNumGroupMembers", real)
end

do
	local scenario = P .. "three brought back within five minutes, and one who then buffs you"
	clocked(scenario, START, as("PRIEST"), function(_, api, st)
		local want = reader(scenario, st)
		local function raise(name) settled(api, name, nil, { res = true, inGroup = true }) end
		raise("Anna")
		Mock.advance(200)
		raise("Anna")
		raise("Bo")
		Mock.advance(200)
		api:Fire("Favour.Received", { name = "Cy" })
		want("secondwind", 0, "Cy was not dead")
		raise("Cy")
		want("wipes", 1, "Anna a second time, Bo and Cy")
		Mock.advance(400)
		raise("Dee")
		want("wipes", 1)
		api:Fire("Favour.Received", { name = "Bo" })
		want("secondwind", 1)
	end)
	clocked(scenario, START, as("PRIEST"), function(_, api, st)
		local want = reader(scenario, st)
		for _, name in ipairs({ "Anna", "Bo", "Cy" }) do
			settled(api, name, nil, { res = true, inGroup = true })
			Mock.advance(160)
		end

		want("wipes", 0, "the three took longer than five minutes")
		Mock.advance(601)
		api:Fire("Favour.Received", { name = "Anna" })
		want("secondwind", 0, "more than ten minutes after")
	end)
end

do
	local scenario = P .. "starting over clears the session's wipe history"
	clocked(scenario, START, as("PRIEST"), function(ns, api)
		local function raise(name) settled(api, name, nil, { res = true, inGroup = true }) end
		raise("Anna")
		Mock.advance(10)
		raise("Bo")
		local reset = H.findOption(ns.optionsTable, "achievementReset")
		reset.func()
		Mock.advance(10)
		raise("Cy")
		local wipes = ns.Achievements.State().metrics.wipes or 0
		if wipes ~= 0 then fail(scenario, "the reset record still inherited " .. wipes .. " wipes") end
	end)
end

do
	local scenario = P .. "starting over twice still undoes the first reset"
	clocked(scenario, START, as("PRIEST"), function(ns, api)
		local function raise(name) settled(api, name, nil, { res = true, inGroup = true }) end
		raise("Anna")
		Mock.advance(10)
		raise("Bo")
		local reset = H.findOption(ns.optionsTable, "achievementReset")
		local undo = H.findOption(ns.optionsTable, "achievementUndo")
		reset.func()
		reset.func()
		undo.func()
		Mock.advance(10)
		raise("Cy")
		local wipes = ns.Achievements.State().metrics.wipes or 0
		if wipes ~= 1 then
			fail(scenario, "Undo after two resets restored " .. wipes .. " wipes, not 1")
		end
	end)
end

do
	local scenario = P .. "the same person cured, resurrected or thanked on three days, each on its own"
	clocked(scenario, START, as("PRIEST", nil, { modules = { "Combat" } }), function(_, api, st, go)
		local want = reader(scenario, st)
		for i = 0, 2 do
			go(START + i * 2 * DAY)
			api:Fire("Cure.Given", "Anna", true)
			if i < 2 then settled(api, "Anna", nil, { res = true, inGroup = true }) end
			settled(api, "Anna", owed(), returning("fortitude"))
		end
		want("cureDays", 3)
		want("rescues", 2)
		want("returnDays", 3)
		want("oldfriends", 1)
		over()
		if st.earned.healround ~= 1 or st.earned.guardian then fail(scenario, "the days of one count for the other") end
		go(START + 9 * DAY)
		api:Fire("Cure.Given", "Anna", true)
		api:Fire("Favour.Refused", "Anna", GetTime())
		want("cureDays", 3, "the fourth cure was refused")
		want("cures", 3)
	end)
end

do
	local scenario = P .. "a ready check counts once a day for the group, and not for a passer-by or the revived"
	clocked(scenario, START, as("PRIEST"), function(_, api, st, go)
		local want = reader(scenario, st)
		settled(api, "Gwen", nil, grouped("fortitude", { sweep = "revived" }))
		settled(api, "Walter", nil, { reason = "nearby", inGroup = false, sweep = "readycheck", buffKey = "fortitude" })
		want("readyDays", 0)
		settled(api, "Gwen", nil, grouped("spirit", { sweep = "readycheck" }))
		settled(api, "Hugo", nil, grouped("spirit", { sweep = "readycheck" }))
		want("readyDays", 1)
		go(START + DAY)
		settled(api, "Gwen", nil, grouped("spirit", { sweep = "readycheck" }))
		want("readyDays", 2)
	end)
end

---------------------------------------------------------------------------
-- courtesy
---------------------------------------------------------------------------

do
	local scenario = P .. "a request answered within thirty seconds"
	clocked(scenario, START, as("PRIEST"), function(_, api, st)
		local want = reader(scenario, st)
		local function answer(name, ago)
			settled(api, name, nil, { reason = "asked", inGroup = false, buffKey = "fortitude", askedAt = GetTime() - ago })
		end
		answer("Slow", 31)
		want("promptly", 0)
		answer("Quick", 30)
		want("promptly", 1)
		want("asked", 2)
		want("strangers", 0)
	end)
end

do
	local scenario = P .. "asked politely, given within ten minutes and thanked"
	clocked(scenario, START, as("ROGUE"), function(_, api, st)
		local want = reader(scenario, st)
		api:Fire("Ask.Sent", "Anna")
		api:Fire("Thanked", "Anna")
		want("please", 0, "nothing was given")
		api:Fire("Favour.Received", { name = "Bo" })
		api:Fire("Thanked", "Bo")
		want("please", 0, "Bo was not asked")
		api:Fire("Favour.Received", { name = "Anna" })
		api:Fire("Thanked", "Anna")
		want("please", 1)
		-- The guests' own two: different people asked, and one thanked on three days.
		want("calling", 1)
		api:Fire("Ask.Sent", "Cy")
		Mock.advance(601)
		api:Fire("Favour.Received", { name = "Cy" })
		api:Fire("Thanked", "Cy")
		want("please", 1, "the buff came after ten minutes")
		api:Fire("Ask.Sent", "Dee")
		api:Fire("Favour.Received", { name = "Dee" })
		Mock.advance(601)
		api:Fire("Thanked", "Dee")
		want("please", 1, "the thanks came after ten minutes")
	end)
	clocked(scenario, START, as("ROGUE"), function(_, api, st, go)
		for i = 0, 2 do
			go(START + i * DAY)
			if st.earned.call_guest_h then fail(scenario, "Quiet Thanks after " .. i .. " days") end
			api:Fire("Thanked", "Anna")
			api:Fire("Thanked", "Other " .. i)
		end
		if st.earned.call_guest_h ~= 1 then fail(scenario, "Anna thanked on three days is no Quiet Thanks") end
	end)
end

do
	-- Heard once a session, however long it runs: the buff may come after midnight.
	local scenario = P .. "somebody else with Manners heard this session, and a buff between you"
	for _, case in ipairs({ "heard first", "buffed first", "you buffed", "the day after", "heard the day after", "never heard" }) do
		clocked(scenario, START, as("PRIEST"), function(_, api, st, go)
			local function buffed() api:Fire("Favour.Received", { name = "Anna" }) end
			if case == "buffed first" or case == "heard the day after" then buffed() end
			if case == "heard the day after" then go(START + DAY) end
			if case == "you buffed" then settled(api, "Anna", owed(), returning("fortitude")) end
			api:Fire("Share.Heard", case == "never heard" and "Somebody Else" or "Anna")
			if case == "the day after" then go(START + DAY) end
			if case ~= "buffed first" and case ~= "you buffed" and case ~= "heard the day after" then
				if st.earned.kindred then fail(scenario, "hearing them alone is enough") end
				buffed()
			end
			over()
			if (st.earned.kindred == 1) ~= (case ~= "never heard") then
				fail(scenario, case .. ": Kindred Spirit reads " .. tostring(st.earned.kindred))
			end
		end)
	end
end

do
	local scenario = P .. "a portal and a summon are a way home, food is not"
	clocked(scenario, START, as("MAGE", nil, { modules = { "Services" } }), function(_, api, st)
		local want = reader(scenario, st)
		api:Fire("Service.Given", "water", "Anna")
		api:Fire("Service.Given", "portal", "Bo")
		api:Fire("Service.Given", "summon", "Cy")
		api:Fire("Service.Given", "portal", "Bo")
		want("homePeople", 2)
		want("servicePeople", 3)
	end)
end

---------------------------------------------------------------------------
-- devotion
---------------------------------------------------------------------------

do
	-- 4 May 2026 is a Monday.
	local scenario = P .. "weeks in a row go by the calendar, months are counted once, and a year after the first day"
	clocked(scenario, START, as("PRIEST"), function(_, api, st, go)
		local want = reader(scenario, st)
		local function manners(at)
			go(at)
			return settled(api, "Anna", owed(), returning("fortitude"))
		end
		manners(START)
		manners(START + 6 * DAY)
		want("bestWeeks", 1, "a Monday and its Sunday")
		manners(START + 13 * DAY)
		manners(START + 14 * DAY)
		want("bestWeeks", 3)
		manners(START + 35 * DAY)
		want("bestWeeks", 3, "a week was left out")
		if st.weeks.run ~= 1 then fail(scenario, "the run of weeks goes on over a gap: " .. st.weeks.run) end
		want("months", 2)
		manners(epochOf(2027, 5, 3))
		want("anniversary", 0, "364 days")
		local at = manners(epochOf(2027, 5, 4))
		want("anniversary", 1)
		-- The refusal takes the day back with its week, month and year.
		local days = st.metrics.activeDays
		api:Fire("Favour.Refused", "Anna", at)
		want("activeDays", days - 1)
		want("anniversary", 0)
		if st.lastDay ~= "20270503" then fail(scenario, "the last day reads " .. tostring(st.lastDay)) end
		over()
		if st.earned.anniversary then fail(scenario, "a refused cast is a year of good manners") end
	end)
end

do
	local scenario = P .. "zones are counted by name, and one the client withholds is none"
	local real = rawget(_G, "GetRealZoneText")
	local zone = "Elwynn Forest"
	rawset(_G, "GetRealZoneText", function() return zone end)
	-- A name withheld is text all the same, and only the client's own question tells.
	local secret = rawget(_G, "issecretvalue")
	rawset(_G, "issecretvalue", function(value) return value == "Withheld" or secret(value) end)
	clocked(scenario, START, as("PRIEST"), function(_, api, st)
		local want = reader(scenario, st)
		settled(api, "Anna", owed(), returning("fortitude"))
		settled(api, "Bo", nil, passing("fortitude"))
		want("zones", 1)
		zone = "Withheld"
		settled(api, "Cy", nil, passing("fortitude"))
		zone = ""
		settled(api, "Dee", nil, passing("fortitude"))
		want("zones", 1)
		zone = "Westfall"
		settled(api, "Eve", nil, passing("fortitude"))
		want("zones", 2)
	end)
	rawset(_G, "GetRealZoneText", real)
	rawset(_G, "issecretvalue", secret)
end

do
	local scenario = P .. "Well Mannered waits for every module, and is dated with the goal that made it up"
	clocked(scenario, START, as("ROGUE", nil, { before = function()
		local key = MannersAPI:Plain(UnitGUID("player")) .. ":" .. select(2, UnitClass("player"))
		MannersAchievementsDB = { characters = { [key] = { version = 3, seeded = true, class = "ROGUE", bestRank = 1,
			metrics = {}, earned = { thanks = 3, notes = 3, echo = 3, please = 1 },
			when = { thanks = epochOf(2026, 5, 1), notes = epochOf(2026, 5, 2) } } } }
	end }), function(ns, _, st)
		local A = ns.Achievements
		if A.TierOf(st, A.BY_ID.medals) < 1 then fail(scenario, "ten goals are not enough for a rogue's first") end
		if st.when.medals ~= epochOf(2026, 5, 2) then fail(scenario, "it is dated " .. tostring(st.when.medals)) end
		if st.bestRank < 2 then fail(scenario, "the rank is not kept") end
	end)
	-- While they load, nothing that stands on what there is to earn is settled.
	Mock.reset()
	MannersAchievementsDB = nil
	Mock.class = "ROGUE"
	local ns = H.load(scenario, true)
	if ns then
		H.drive(scenario, ns)
		H.loadModule(scenario, "Modules/Achievements/Manners_Achievements.toc")
		local st = ns.Achievements.State()
		for _, id in ipairs({ "thanks", "notes", "echo", "please", "liked" }) do st.earned[id] = 3 end
		MannersAPI:Fire("Thanked", "Anna")
		if st.earned.medals or st.bestRank ~= 1 then fail(scenario, "settled before the other modules loaded") end
		Mock.runTimers(0)
		if not st.earned.medals or st.bestRank < 2 then fail(scenario, "not settled once they had") end
	end
	Mock.reset()
end

---------------------------------------------------------------------------
-- what is kept beside the counts, and the module put to sleep
---------------------------------------------------------------------------

do
	local scenario = P .. "what each day added, its best, and the journal of what was reached"
	clocked(scenario, START, as("PRIEST"), function(_, api, st, go)
		for i = 1, 4 do settled(api, "Monday " .. i, owed(), returning("fortitude")) end
		go(START + DAY)
		for i = 1, 5 do settled(api, "Tuesday " .. i, owed(), returning("fortitude")) end
		local at = GetTime()
		if st.week["20260504"].returns ~= 4 or st.week["20260505"].returns ~= 5 then fail(scenario, "the days' own counts are wrong") end
		if st.best.returns.n ~= 5 or st.best.returns.day ~= "20260505" then fail(scenario, "the best day is not Tuesday") end
		api:Fire("Favour.Refused", "Tuesday 5", at)
		api:Fire("Favour.Refused", "Tuesday 4", at)
		if st.best.returns.n ~= 4 or st.best.returns.day ~= "20260504" then
			fail(scenario, ("the best day reads %s on %s"):format(tostring(st.best.returns.n), tostring(st.best.returns.day)))
		end
		-- Enough for the second rank: a passer-by, a request, a resurrection.
		settled(api, "Walter", nil, passing("spirit"))
		settled(api, "Asker", nil, { reason = "asked", inGroup = false, buffKey = "spirit", askedAt = GetTime() })
		settled(api, "Dora", nil, { res = true, inGroup = true })
		api:Fire("Thanked", "Anna")
		api:Fire("Thanked.Echo", "Anna")
		over()
		local first, rank = st.log[1], false
		if not (first and first.id and first.at == START and first.tier == 1) then fail(scenario, "the journal does not begin with the first goal") end
		for _, entry in ipairs(st.log) do rank = rank or entry.rank == 2 end
		if not rank then fail(scenario, "the second rank is not in the journal") end
	end)
end

do
	-- The server's answer comes up to two seconds after a cast went out, and some
	-- people are refused at every press.
	local scenario = P .. "a cast the server refuses earns no goal, no rank and no week"
	clocked(scenario, epochOf(2026, 5, 4, 6, 0), as("PRIEST"), function(ns, api, st)
		local A = ns.Achievements
		local want = reader(scenario, st)
		local real, told = A.Ladder, {}
		A.Ladder = function(max)
			local steps = real(max)
			steps[2].at = 5
			return steps
		end
		A.Database().notification = "chat"
		-- What the addon says of itself at a login is no word of this.
		ns.addon.Print = function(_, line)
			if line:find("earned:", 1, true) or line:find("reached:", 1, true) or line:find("New rank", 1, true)
				or line:find("This week's three", 1, true) then told[#told + 1] = line end
		end
		A.Week(st)
		st.thisWeek.ids, st.thisWeek.seen, st.thisWeek.done = { "returns", "thanks", "strangers" }, {}, { returns = true, thanks = true }
		st.thisWeek.seen.strangers = { ["Met 1"] = 1, ["Met 2"] = 1, ["Met 3"] = 1, ["Met 4"] = 1 }
		-- Fear Ward on a passer-by a minute after another buffed you: five moments
		-- in one press, the fifth passer-by of the week, and the second rank.
		api:Fire("Favour.Received", { name = "Wren", inGroup = false })
		local at = settled(api, "Walter", nil, passing("fearward"))
		want("strangers", 1)
		want("early", 1)
		want("forward", 1)
		Mock.runTimers(1)
		-- What nothing can refuse comes in between, and settles nothing of it.
		api:Fire("Favour.Received", { name = "Wanda", inGroup = false })
		if next(st.earned) then fail(scenario, "a goal is reached while the server may still refuse: " .. tostring((next(st.earned)))) end
		Mock.runTimers(0.8)
		api:Fire("Favour.Refused", "Walter", at)
		over()
		for id in pairs(st.earned) do fail(scenario, "the refused cast earned " .. id) end
		want("early", 0)
		if st.bestRank ~= 1 or #st.log > 0 or #told > 0 then fail(scenario, ("the refused cast left rank %s, %d lines in the journal and said: %s"):format(tostring(st.bestRank), #st.log, table.concat(told, "; "))) end
		if next(st.weeksKept) or st.thisWeek.done.strangers then fail(scenario, "the refused cast kept the week") end
		-- One that landed is settled with its own time, the one refused after it
		-- is none of it, and a press right behind another holds both back.
		local began = time()
		settled(api, "Will", nil, passing("fearward"))
		Mock.runTimers(1.5)
		at = settled(api, "Walter", nil, passing("fearward"))
		Mock.runTimers(1.5)
		if st.earned.kind then fail(scenario, "settled with another cast still in the air") end
		api:Fire("Favour.Refused", "Walter", at)
		over()
		want("strangers", 1)
		-- Fear Ward's own goal is a priest's where he has the spell (not retail's, and on
		-- Classic Era a dwarf's alone).
		local _, _, about = api:GiftFamilies()
		local ward = about.fearward and not about.fearward.otherRace
		if st.earned.kind ~= 1 or st.earned.call_priest_h ~= (ward and 1 or nil) or st.earned.early ~= 1 then fail(scenario, "the cast that landed earned nothing") end
		if not st.when.kind or st.when.kind < began or st.when.kind > began + 2 then
			fail(scenario, "dated " .. tostring(st.when.kind) .. ", not when it was cast, " .. began)
		end
		if st.bestRank < 2 or not next(st.weeksKept) or #told == 0 then fail(scenario, "the cast that landed left no rank, no week or no word") end
		A.Ladder = real
	end)
end

do
	local scenario = P .. "what was counted just before a reload is settled at the next login, with its own time"
	local at, kept = epochOf(2026, 5, 4), nil
	clocked(scenario, at, as("PRIEST"), function(_, api, st)
		settled(api, "Walter", nil, passing("fortitude"))
		kept = st
	end)
	if not kept then return end
	if kept.earned.kind then fail(scenario, "SKIPPED -- it was settled before the reload") end
	clocked(scenario, at + 60, as("PRIEST", nil, { saved = kept }), function(_, _, st)
		if st.earned.kind ~= 1 or st.when.kind ~= at then
			fail(scenario, "A Kind Stranger reads " .. tostring(st.earned.kind) .. ", dated " .. tostring(st.when.kind))
		end
		if st.unsettled then fail(scenario, "it goes on waiting") end
	end)
end

do
	local scenario = P .. "a clock that was wrong for an evening stops no count, and no day counts twice"
	clocked(scenario, START, as("PRIEST"), function(ns, api, st, go)
		local want = reader(scenario, st)
		local function manners(name) settled(api, name or "Anna", owed(), returning("fortitude")) over() end
		for d = 0, 2 do
			go(START + d * DAY)
			manners()
		end
		want("streak", 3)
		-- The evening of the third day, two years on; then the clock is put right.
		Mock.epoch = epochOf(2028, 5, 10)
		manners("Bo")
		want("activeDays", 4)
		Mock.epoch = START + 2 * DAY + 3600
		manners("Cy")
		want("activeDays", 4, "the day there was already counts twice")
		want("streak", 3, "the run of days is lost")
		if st.lastDay ~= "20260506" then fail(scenario, "it goes on from " .. tostring(st.lastDay)) end
		go(START + 3 * DAY)
		manners()
		want("activeDays", 5, "the next day is not counted")
		want("streak", 4)
		if st.weeks.run ~= 1 or st.weeks.last ~= ns.Achievements.WeekNumber("20260507") then fail(scenario, "the weeks go on from another") end
	end)
	-- A day back is another time zone: the day is let pass, and no run starts over.
	clocked(scenario, START + DAY, as("PRIEST"), function(_, api, st)
		local want = reader(scenario, st)
		settled(api, "Anna", owed(), returning("fortitude"))
		Mock.epoch = START
		settled(api, "Bo", owed(), returning("fortitude"))
		want("activeDays", 1, "yesterday, after today")
		if st.lastDay ~= "20260505" then fail(scenario, "the last day reads " .. tostring(st.lastDay)) end
	end)
end

do
	local scenario = P .. "a clean day and the rank it brings are told, at the next count or the next login"
	local ledger = "A Clean Ledger, goal 1 of 3 reached: Return three or more favours in a day and let none run out."
	local function told(lines, what)
		local goals, ranks = 0, 0
		for _, line in ipairs(lines) do
			if line == ledger then goals = goals + 1 end
			if line:find("New rank: ", 1, true) then ranks = ranks + 1 end
		end
		if goals ~= 1 then fail(scenario, what .. ": A Clean Ledger is told " .. goals .. " times") end
		if ranks ~= 1 then fail(scenario, what .. ": " .. ranks .. " ranks are told") end
	end
	local kept, real
	-- A ladder whose second step is the day's own ten points away.
	local function steps(A, st)
		real = A.Ladder
		A.Ladder = function(max)
			local ladder = real(max)
			ladder[2].at = A.PointsOf(A.BY_ID.week, 1) + st
			return ladder
		end
	end
	clocked(scenario, START, as("PRIEST"), function(ns, api, st, go)
		local A, lines = ns.Achievements, {}
		ns.addon.Print = function(_, line) lines[#lines + 1] = line end
		for i = 1, 4 do settled(api, "Friend " .. i, owed(), returning("fortitude")) end
		over()
		kept = A.Copy(st)
		A.Database().notification = "chat"
		steps(A, A.Standing(st).points)
		go(START + DAY)
		api:Fire("Favour.Received", { name = "Giver" })
		Mock.runTimers(0)
		told(lines, "at the next count")
		if st.when.week ~= START then fail(scenario, "it is dated " .. tostring(st.when.week)) end
		A.Ladder = real
	end)
	if not kept then return end
	clocked(scenario, START + DAY, as("PRIEST", nil, { before = function(ns)
		local key = MannersAPI:Plain(UnitGUID("player")) .. ":" .. select(2, UnitClass("player"))
		MannersAchievementsDB = { notification = "chat", characters = { [key] = kept } }
		ns.lines = {}
		ns.addon.Print = function(_, line) ns.lines[#ns.lines + 1] = line end
	end, loaded = function(ns) steps(ns.Achievements, ns.Achievements.Standing(kept).points) end }), function(ns, _, st)
		told(ns.lines, "at the next login")
		if st.when.week ~= START then fail(scenario, "at the login it is dated " .. tostring(st.when.week)) end
		ns.Achievements.Ladder = real
	end)
end

do
	local scenario = P .. "nothing is counted once the module is switched off"
	local chat, state = rawget(_G, "C_AddOns"), 2
	rawset(_G, "C_AddOns", setmetatable({ GetAddOnEnableState = function() return state end,
		DisableAddOn = function() state = 0 end }, { __index = chat }))
	clocked(scenario, START, as("PRIEST"), function(_, api, st)
		api:SetModuleEnabled("achievements", false)
		if api:ModuleActive("achievements") then fail(scenario, "SKIPPED -- the module is still on") return end
		api:Fire("Favour.Received", { name = "Anna" })
		settled(api, "Anna", owed(), returning("fortitude"))
		for _, event in ipairs({ "Thanked", "Thanked.Echo", "Ask.Sent", "Share.Heard", "Cure.Given" }) do api:Fire(event, "Anna") end
		api:Fire("Service.Given", "portal", "Anna")
		for metric, value in pairs(st.metrics) do
			if value ~= 0 then fail(scenario, metric .. " moved to " .. value) end
		end
	end)
	rawset(_G, "C_AddOns", chat)
end
