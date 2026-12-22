-- What Modules/Achievements counts, for whom, and what a week asks: the faults of
-- the pass of 22 December 2026, one scenario each.
--
-- Every scenario name starts with "third-ach-rules:" so the mutations in
-- tests/mutations/third-ach-rules.py can name the one that has to catch them.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail = H.fail
local clock = dofile(dir .. "/tests/achievements_clock.lua")(H)
local DAY, epochOf, clocked, settled, owed = clock.DAY, clock.epochOf, clock.clocked, clock.settled, clock.owed
local over = clock.over

local P = "third-ach-rules: "

local function count(t)
	local n = 0
	for _ in pairs(t) do n = n + 1 end
	return n
end

-- Each count in `wants` reads as it says; nothing there is nil.
local function reads(scenario, st, wants, when)
	for metric, want in pairs(wants) do
		local got = st.metrics[metric] or 0
		if got ~= want then
			fail(scenario, ("%s%s reads %s, not %s"):format(when and when .. ": " or "", metric, tostring(got), tostring(want)))
		end
	end
end

---------------------------------------------------------------------------
-- starting up: the saved file comes back once the files have run
---------------------------------------------------------------------------

do
	local scenario = P .. "a second character's past counts, though the account has a file already"
	local at = epochOf(2026, 12, 18)
	clocked(scenario, at, {
		rows = { { kind = "received", name = "Late Friend", class = "MAGE", spells = { 1243 },
			at = at - DAY, doneAt = at - DAY + 5, state = "returned" } },
		before = function()
			MannersAchievementsDB = { notification = "chat", characters = { ["Player-1-0000000A:DRUID"] = {
				version = 3, seeded = true, class = "DRUID", who = "Older Alt", metrics = { returns = 9 } } } }
		end,
	}, function(_, _, st)
		if not st.seeded then fail(scenario, "the ledger was never read into the record that is kept") end
		reads(scenario, st, { returns = 1, people = 1, activeDays = 1, quick = 1 })
		if st.earned.first ~= 1 then fail(scenario, "the favour returned reached no goal") end
		if MannersAchievementsDB.notification ~= "chat" then fail(scenario, "the saved settings are gone") end
	end)
end

do
	-- What 1.12 to 1.16.3 left behind: an alt with counts of its own, the ledger never read.
	local scenario = P .. "a character never given its past takes what its record lacks, and nothing twice"
	local first = epochOf(2026, 12, 1)
	local function on(day, hour) return first + day * DAY + (hour or 0) * 3600 end
	local function returned(name, at)
		return { kind = "received", name = name, class = "MAGE", spells = { 1243 }, at = at, doneAt = at + 5, state = "returned" }
	end
	local function gave(name, at, spell)
		return { kind = "given", name = name, class = "MAGE", at = at, to = spell == 2006 and "group" or "stranger", spell = spell }
	end
	local rows = {
		returned("Counted One", on(6)), returned("Module Off", on(5)),
		returned("Three C", on(3, 3)), returned("Three B", on(3, 2)), returned("Three A", on(3, 1)),
		gave("Fallen One", on(2, 4), 2006), gave("Fallen One", on(2, 3), 2006),
		gave("Walter Wade", on(2, 2), 1459), gave("Walter Wade", on(2, 1), 1459),
	}
	local saved = { version = 3, seeded = false, class = "MAGE", who = "Mort", bestRank = 1, log = {},
		metrics = { returns = 4, strangers = 1, strangerDays = 1, res = 1, rescues = 1, activeDays = 3, streak = 3,
			bestStreak = 3, bestWeeks = 1, differentDaily = 4, months = 1 },
		earned = {}, when = {}, firstDay = "20261205", lastDay = "20261207", daysLast = "20261207", daysTotal = 3,
		days = { ["20261205"] = true, ["20261206"] = true, ["20261207"] = true }, months = { ["202612"] = true }, weeks = { last = 2970, run = 1 }, firstGift = "20261207",
		score = { day = "20261207", returns = 4, expired = 0, before = 0, at = on(6) },
		capped = { ["20261207"] = { ["returns\0Counted One"] = true, ["received\0Counted One"] = true,
			["given\0Counted One"] = true } },
		personDays = { ["res\0Fallen One"] = { n = 1, last = "20261207" } },
		strangerDays = { ["Walter Wade"] = { n = 1, last = "20261207" } } }
	clocked(scenario, on(6, 2), { rows = rows, saved = saved }, function(ns, api, st, go)
		local A = ns.Achievements
		-- Three returned on 4 December, one on the 6th, the three days from the 5th, and
		-- two on the 3rd that each happened twice.
		reads(scenario, st, { returns = 8, strangers = 2, strangerDays = 2, res = 2, rescues = 2,
			activeDays = 5, streak = 5, bestStreak = 5, bestWeeks = 2, cleanDays = 1 }, "at the login")
		if st.lastDay ~= "20261207" or st.daysLast ~= "20261207" or st.firstDay ~= "20261203" then
			fail(scenario, ("the days run from %s to %s"):format(tostring(st.firstDay), tostring(st.lastDay)))
		end
		if st.strangerDays["Walter Wade"].last ~= "20261207" then fail(scenario, "the last day with Walter went back") end
		if st.earned.first ~= 1 or st.when.first then
			fail(scenario, "a goal the two pasts reached together is dated " .. tostring(st.when.first))
		end
		if A.WeeksInARow(st) ~= 2 then fail(scenario, "the run of weeks reads " .. A.WeeksInARow(st)) end
		-- The day under way is judged once, when it is over.
		go(on(7))
		settled(api, "Somebody New", owed(), { reason = "owed" })
		over()
		reads(scenario, st, { cleanDays = 2, streak = 6, activeDays = 6 }, "the day after")
	end)
end

do
	local scenario = P .. "on a client with no realms a character is kept under its name, surname and all"
	local realRealm = rawget(_G, "GetRealmName")
	rawset(_G, "GetRealmName", function() return "" end)
	clocked(scenario, epochOf(2026, 12, 18), { setup = function() Mock.playerName = { "Otto", "Oake" } end },
		function(ns, _, st)
			local A = ns.Achievements
			if st.who ~= "Otto Oake" then fail(scenario, "the record says " .. tostring(st.who)) end
			Mock.playerName, Mock.playerGUID = { "Anna", "Aim" }, "Player-1-Anna"
			A.State()
			local names = {}
			for i, one in ipairs(A.Characters()) do names[i] = tostring(one.who) end
			if table.concat(names, ", ") ~= "Anna Aim, Otto Oake" then
				fail(scenario, "All characters lists " .. table.concat(names, ", "))
			end
			-- A client that will not say it leaves the name off: another realm's namesake may stand beside it.
			rawset(_G, "GetRealmName", function() return Mock.SECRET end)
			Mock.playerName, Mock.playerGUID = { "Cy", "Cole" }, "Player-1-Cy"
			if A.State().who then fail(scenario, "with the realm withheld it is called " .. A.State().who) end
		end)
	rawset(_G, "GetRealmName", realRealm)
	Mock.playerName, Mock.playerGUID = nil, nil
end

---------------------------------------------------------------------------
-- what a week asks
---------------------------------------------------------------------------

local MONDAY = epochOf(2026, 11, 9)
local BOTH = { "Combat", "Services" }

-- The three of each of the next `weeks` weeks: body(week, templates).
local function eachWeek(A, st, go, weeks, body)
	local byId = {}
	for _, t in ipairs(A.WEEKLY) do byId[t.id] = t end
	for week = 0, weeks - 1 do
		go(MONDAY + week * 7 * DAY)
		local three = {}
		for i, goal in ipairs(A.Week(st).goals) do three[i] = byId[goal.id] end
		body(week, three)
	end
end

do
	local scenario = P .. "a week asks for nothing switched off or not learned, while there are three others"
	for _, case in ipairs({
		-- Fortitude alone; then every spell there is.
		{ "PRIEST", "level 1", { [1243] = true } }, { "PRIEST", "level 60" }, { "MAGE", "level 60" },
	}) do
		local class, level, knows = case[1], case[2], case[3]
		clocked(scenario .. " (" .. class .. " " .. level .. ")", MONDAY, { modules = BOTH, setup = function()
			Mock.class = class
			clock.learnAll()
			if knows then Mock.knownSpells = knows end
		end }, function(ns, _, st, go)
			local A = ns.Achievements
			-- What the settings as shipped, and what is not learned, leave out: thanks, asks,
			-- services and cures are off, and Resurrection comes at level 10.
			local never = { thanks = true, thankdays = true, asked = true, services = true, cures = true,
				res = knows ~= nil, fullhouse = knows ~= nil }
			eachWeek(A, st, go, 26, function(week, three)
				for _, t in ipairs(three) do
					if never[t.id] then fail(scenario, ("a %s of %s is asked for %s in week %d"):format(class, level, t.id, week)) end
				end
			end)
			-- Switched on, they come round.
			clock.allOn(ns)
			local seen = {}
			eachWeek(A, st, function(at) go(at + 26 * 7 * DAY) end, 26, function(_, three)
				for _, t in ipairs(three) do seen[t.id] = true end
			end)
			for _, id in ipairs({ "thanks", "thankdays", "asked" }) do
				if not seen[id] then fail(scenario, id .. ", switched on, is never asked of a " .. class .. " of " .. level) end
			end
			if knows and (seen.res or seen.fullhouse) then fail(scenario, "a spell not learned yet is asked for") end
		end)
	end
end

do
	local scenario = P .. "every goal a class can do comes up within half a year"
	for _, case in ipairs({ { "camelot", "PALADIN" }, { "vanilla", "PALADIN" }, { "mainline", "PALADIN" },
		{ "camelot", "DRUID" }, { "vanilla", "DRUID" }, { "tbc", "DRUID" }, { "mists", "WARLOCK" }, { "mainline", "MONK" } }) do
		local client, class = case[1], case[2]
		clocked(scenario .. " (" .. client .. " " .. class .. ")", MONDAY, { modules = BOTH, loaded = clock.allOn,
			setup = function()
				Mock.setFlavour(client)
				Mock.class = class
				clock.learnAll()
			end }, function(ns, _, st, go)
			local A = ns.Achievements
			local seen, weeks = {}, {}
			eachWeek(A, st, go, 26, function(_, three)
				local ids = {}
				for i, t in ipairs(three) do seen[t.id], ids[i] = true, t.id end
				table.sort(ids)
				weeks[table.concat(ids, " ")] = true
			end)
			local learned, able = A.Learned(), 0
			for _, t in ipairs(A.WEEKLY) do
				if A.CanDoNow(t, learned) then
					able = able + 1
					if not seen[t.id] then fail(scenario, ("a %s on %s is never asked for %s"):format(class, client, t.id)) end
				end
			end
			if able > 5 and count(weeks) < 6 then
				fail(scenario, ("a %s on %s has %d different weeks out of %d goals"):format(class, client, count(weeks), able))
			end
		end)
	end
end

do
	-- What a rogue can do is thank people, and that ships off.
	local scenario = P .. "a goal that waits for a switch says which, on its card and in the week"
	local tip = {}
	local function told(frame)
		for i = #tip, 1, -1 do tip[i] = nil end
		frame:GetScript("OnEnter")(frame)
		Mock.runTimers(1)
		frame:GetScript("OnLeave")(frame)
		return table.concat(tip, "\n")
	end
	local realTip = GameTooltip
	clocked(scenario, MONDAY, { modules = BOTH, setup = function() Mock.class = "ROGUE" end }, function(ns, _, st)
		local A, W = ns.Achievements, ns.WindowWidgets
		rawset(_G, "GameTooltip", setmetatable({
			AddLine = function(_, text) tip[#tip + 1] = text end,
			AddDoubleLine = function(_, left, right) tip[#tip + 1] = left .. " " .. right end,
		}, { __index = realTip }))
		local thank = ("Turn on %s, in %s."):format("/thank people who buff me", ns.TabName("click.thankEmote"))
		local ask = ("Turn on %s, in %s."):format("Ask people for a buff I'm missing", ns.TabName("who.ask"))
		local board = W.Build("achievementBoard", UIParent, {})
		board:Layout(700)
		local function card(id)
			for _, one in ipairs(board.cards) do if one:IsShown() and one.def.id == id then return one end end
		end
		for id, line in pairs({ thanks = thank, liked = thank, daily = thank, please = ask, call_guest = ask }) do
			local words = card(id) and told(card(id)) or "no card"
			if not words:find(line, 1, true) then fail(scenario, id .. "'s card says: " .. words) end
		end
		if told(card("echo")):find("Ask people", 1, true) then fail(scenario, "A Kind Word Back waits for asking") end
		local standing = W.Build("achievementStanding", UIParent, {})
		standing:Layout(700)
		if not standing.recentNone:GetText():find("Thank somebody", 1, true) then
			fail(scenario, "a rogue is told: " .. tostring(standing.recentNone:GetText()))
		end
		st.thisWeek.ids = { "thanks", "gooddays", "answered" }
		standing:Refresh()
		for i, one in ipairs(standing.week) do
			if told(one) ~= thank then fail(scenario, "goal " .. i .. " of the week says: " .. told(one)) end
		end
		ns.db.profile.prompt.thankEmote = true
		standing:Refresh()
		if told(standing.week[1]) ~= "" then fail(scenario, "switched on, the week still says: " .. told(standing.week[1])) end
		if told(card("thanks")):find("Turn on", 1, true) then fail(scenario, "switched on, the card still says so") end
		if not told(card("please")):find(ask, 1, true) then fail(scenario, "Please and Thank You no longer waits for asking") end
	end)
	rawset(_G, "GameTooltip", realTip)
end
