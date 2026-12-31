-- This week's three and the seasons' seals (Modules/Achievements/Weekly.lua), on a
-- clock of their own: what a week asks of each class, how it is counted and taken
-- back, what keeps it, and where the page tells of it.
--
-- Every scenario name starts with "achievements-weekly:" so the mutations in
-- tests/mutations/achievements-weekly.py can name the one that has to catch them.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail = H.fail
local clock = dofile(dir .. "/tests/achievements_clock.lua")(H)
local DAY, epochOf, clocked, settled, owed = clock.DAY, clock.epochOf, clock.clocked, clock.settled, clock.owed

local P = "achievements-weekly: "

-- The three of the week the clock is in, by id.
local function ids(A, st)
	local out = {}
	for i, goal in ipairs((A.Week(st) or { goals = {} }).goals) do out[i] = goal.id end
	return out
end
local function template(A, id)
	for _, t in ipairs(A.WEEKLY) do if t.id == id then return t end end
end
-- How far one of them is, and whether it is done.
local function done(A, st, id)
	for _, goal in ipairs(A.Week(st).goals) do if goal.id == id then return goal.n, goal.done end end
end
-- The week's three put to what a scenario is about: the draw is the first one's.
local function only(A, st, ...)
	A.Week(st)
	st.thisWeek.ids, st.thisWeek.seen, st.thisWeek.done = { ... }, {}, {}
end

do
	local scenario = P .. "every week has three goals this character can do, no two about one thing, and they come round"
	-- Everything learned and switched on; and a rogue as shipped, whose every goal waits
	-- for a switch: the rest his class could do, and nothing it cannot.
	for i, class in ipairs({ "PRIEST", "ROGUE", "MAGE", "WARLOCK", "WARRIOR", "ROGUE" }) do
		clocked(scenario .. " (" .. class .. " " .. i .. ")", epochOf(2026, 6, 1), {
			setup = function() Mock.class = class clock.learnAll() end, loaded = i < 6 and clock.allOn or nil,
			modules = { "Combat", "Services" } }, function(ns, _, st, go)
			local A = ns.Achievements
			local seen, last = {}, nil
			for week = 0, 25 do
				go(epochOf(2026, 6, 1) + week * 7 * DAY)
				local three, about = ids(A, st), {}
				if #three ~= 3 then fail(scenario, class .. " has " .. #three .. " goals a week") return end
				for _, id in ipairs(three) do
					local t = template(A, id)
					if not A.CanDo(t.gate) then fail(scenario, "a " .. class .. " is asked for " .. id) end
					if about[t.about] then fail(scenario, class .. " has two goals about " .. t.about .. " in one week") end
					about[t.about], seen[id] = true, true
				end
				-- A rogue can do four of them in all: his weeks differ by what they leave out.
				local now = table.concat(three, " ")
				if now == last and class ~= "ROGUE" then fail(scenario, class .. " has the same three two weeks running") end
				last = now
			end
			for _, t in ipairs(A.WEEKLY) do
				if A.CanDo(t.gate) and not seen[t.id] then fail(scenario, class .. " is never asked for " .. t.id) end
			end
		end)
	end
end

do
	local scenario = P .. "a person counts once a week, a day once, and all three done keep the week"
	clocked(scenario, epochOf(2026, 6, 1), { setup = function() Mock.class = "PRIEST" end }, function(ns, api, st, go)
		local A = ns.Achievements
		A.Database().notification = "chat"
		local printed = {}
		ns.addon.Print = function(_, line) printed[#printed + 1] = line end
		only(A, st, "returns", "thankdays", "asked")
		for d = 0, 1 do
			go(epochOf(2026, 6, 1 + d))
			for i = 1, 3 do settled(api, "Friend " .. i, owed(), { reason = "owed" }) end
			api:Fire("Thanked", "Giver", GetTime())
			api:Fire("Thanked", "Other Giver", GetTime())
		end
		if done(A, st, "returns") ~= 3 then fail(scenario, "three people over two days count as " .. done(A, st, "returns")) end
		if done(A, st, "thankdays") ~= 2 then fail(scenario, "two days of thanks count as " .. done(A, st, "thankdays")) end
		-- A refused cast takes its own back, and nobody else's.
		local at = settled(api, "Friend 4", owed(), { reason = "owed" })
		if done(A, st, "returns") ~= 4 then fail(scenario, "a fourth is " .. done(A, st, "returns")) end
		api:Fire("Favour.Refused", "Friend 4", at)
		if done(A, st, "returns") ~= 3 then fail(scenario, "a refused cast still counts: " .. done(A, st, "returns")) end
		for i = 4, 6 do settled(api, "Friend " .. i, owed(), { reason = "owed" }) end
		settled(api, "Asker 1", nil, { reason = "asked", buffKey = "fortitude" })
		settled(api, "Asker 2", nil, { reason = "asked", buffKey = "fortitude" })
		if not (select(2, done(A, st, "returns")) and select(2, done(A, st, "asked"))) then
			fail(scenario, "six people and two requests are not done")
		end
		local week = st.thisWeek.n
		if st.weeksKept[week] then fail(scenario, "two of three keep the week") end
		Mock.runTimers(0)
		for i = #printed, 1, -1 do printed[i] = nil end
		go(epochOf(2026, 6, 3))
		api:Fire("Thanked", "Giver", GetTime())
		Mock.runTimers(0)
		if not st.weeksKept[week] then fail(scenario, "all three done do not keep the week") end
		local told = table.concat(printed, "\n")
		if not told:find("This week's three are done: 1 of 8 weeks for Summer 2026.", 1, true) then fail(scenario, "it is told as: " .. told) end
		-- What is counted after it keeps nothing again.
		api:Fire("Thanked", "Third Giver", GetTime())
		local written = 0
		for _, entry in ipairs(st.log) do if entry.week == week then written = written + 1 end end
		if written ~= 1 then fail(scenario, "the journal has the week " .. written .. " times") end
		if st.thisWeek.seen.returns then fail(scenario, "names are kept longer than they are needed") end
		-- The next week starts clean, and the one before stays kept.
		go(epochOf(2026, 6, 8))
		if A.Week(st).over or st.thisWeek.n ~= week + 1 or not st.weeksKept[week] then fail(scenario, "Monday does not begin a new week") end
		for _, goal in ipairs(A.Week(st).goals) do if goal.n ~= 0 then fail(scenario, goal.id .. " starts at " .. goal.n) end end
		-- Switched off, nothing is counted and nothing is told.
		only(A, st, "returns", "thanks", "asked")
		H.findOption(ns.optionsTable, "achievementWeekly").set(nil, false)
		settled(api, "Friend 1", owed(), { reason = "owed" })
		if next(st.thisWeek.seen) or A.Week(st) then fail(scenario, "switched off, the week goes on counting") end
	end)
end

do
	-- The last one of a week, seconds before Monday: the server has until after
	-- midnight to refuse it.
	local scenario = P .. "a week finished just before it ends is kept once its last cast is settled"
	clocked(scenario, epochOf(2026, 6, 7, 23, 59) + 59, { setup = function() Mock.class = "PRIEST" end }, function(ns, api, st)
		local A = ns.Achievements
		for pass = 1, 4 do
			local refused, readEarly = pass % 2 == 1, pass > 2
			only(A, st, "asked", "thankdays", "returns")
			st.thisWeek.done = { thankdays = true, returns = true }
			st.thisWeek.seen = { asked = { ["20260606\0Asker"] = 1 } }
			local week = st.thisWeek.n
			local at = settled(api, "Asker 2", nil, { reason = "asked", buffKey = "fortitude" })
			if st.weeksKept[week] then fail(scenario, "kept before the server has answered") end
			Mock.advance(1.25)
			if readEarly then A.Week(st) end
			if st.weeksKept[week] then fail(scenario, "opening the page on Monday granted Sunday too early") end
			if refused then api:Fire("Favour.Refused", "Asker 2", at) end
			Mock.runTimers(1.75)
			if A.Week(st).over or st.thisWeek.n ~= week + 1 then fail(scenario, "Monday does not begin a new week") end
			if (st.weeksKept[week] == true) == refused then fail(scenario, refused and "a refused cast keeps the week" or "the week is lost at midnight") end
			Mock.advance(7 * DAY - 3)
		end
	end)
end

do
	local scenario = P .. "days of good manners and zones are told by what was done, not by how often"
	local zone = "Westfall"
	local real = rawget(_G, "GetRealZoneText")
	rawset(_G, "GetRealZoneText", function() return zone end)
	clocked(scenario, epochOf(2026, 6, 1), { setup = function() Mock.class = "PRIEST" end }, function(ns, api, st, go)
		local A = ns.Achievements
		only(A, st, "gooddays", "zones", "firstlight")
		settled(api, "Friend 1", owed(), { reason = "owed" })
		settled(api, "Friend 2", owed(), { reason = "owed" })
		if done(A, st, "gooddays") ~= 1 or done(A, st, "zones") ~= 1 then
			fail(scenario, ("two favours are %d days and %d zones"):format(done(A, st, "gooddays"), done(A, st, "zones")))
		end
		-- The first of a day refused, what came after it keeps the day and the zone.
		go(epochOf(2026, 6, 2))
		zone = "Duskwood"
		local at = settled(api, "Friend 3", owed(), { reason = "owed" })
		settled(api, "Friend 4", owed(), { reason = "owed" })
		api:Fire("Favour.Refused", "Friend 3", at)
		if done(A, st, "gooddays") ~= 2 or done(A, st, "zones") ~= 2 then
			fail(scenario, ("with one refused they are %d days and %d zones"):format(done(A, st, "gooddays"), done(A, st, "zones")))
		end
		-- The week before this one's days are not this one's.
		go(epochOf(2026, 6, 8))
		only(A, st, "gooddays", "zones", "firstlight")
		if done(A, st, "gooddays") ~= 0 then fail(scenario, "last week's days count for this one") end
	end)
	rawset(_G, "GetRealZoneText", real)
end

do
	local scenario = P .. "a goal a module took away is drawn again, and the ones that stand stay as they are"
	-- A mage who switched Services off and reloaded: it is in the week's record and not loaded.
	clocked(scenario, epochOf(2026, 6, 1), { setup = function() Mock.class = "MAGE" end }, function(ns, api, st)
		local A = ns.Achievements
		only(A, st, "services", "thankdays", "returns")
		api:Fire("Thanked", "Giver", GetTime())
		local three = ids(A, st)
		if #three ~= 3 or three[1] ~= "thankdays" or three[2] ~= "returns" or three[3] == "services" then
			fail(scenario, "without Services the three are " .. table.concat(three, " "))
		end
		if done(A, st, "thankdays") ~= 1 then fail(scenario, "what was done of the others is gone") end
	end)
end

do
	local scenario = P .. "the seasons are the calendar's, and follow one another with no week in two or in none"
	clocked(scenario, epochOf(2026, 12, 16), { setup = function() Mock.class = "PRIEST" end }, function(ns, _, st)
		local A = ns.Achievements
		local names, last = { [0] = "Spring", "Summer", "Autumn", "Winter" }, nil
		for season = 2026 * 4, 2032 * 4 + 3 do
			local one = A.Season(season)
			if one.name ~= names[season % 4] .. " " .. math.floor(season / 4) then fail(scenario, "a season is called " .. one.name) end
			if #one.weeks < 12 or #one.weeks > 14 then fail(scenario, one.name .. " has " .. #one.weeks .. " weeks") end
			if last and one.weeks[1] ~= last + 1 then fail(scenario, one.name .. " does not follow the one before it") end
			last = one.weeks[#one.weeks]
		end
		-- The week of Thursday 5 March 2026 is the spring's first; 1 December is a Tuesday.
		if A.Season(2026 * 4).weeks[1] ~= A.WeekNumber("20260305") then fail(scenario, "Spring 2026 starts in another week") end
		if A.Season(2026 * 4 + 3).weeks[1] ~= A.WeekNumber("20261201") then fail(scenario, "Winter 2026 starts in another week") end
		local now = A.Seasons(st)[1]
		if now.name ~= "Winter 2026" or now.kept ~= 0 or now.sealed then fail(scenario, "16 December 2026 is in " .. now.name) end
	end)
end

do
	local scenario = P .. "eight weeks kept of a season earn its seal, and the page tells of it"
	clocked(scenario, epochOf(2026, 12, 16), { setup = function() Mock.class = "PRIEST" end }, function(ns, api, st, go)
		local A = ns.Achievements
		local now, n, this = A.Seasons(st)[1], 0, A.WeekNumber(A.Day())
		-- Seven kept, with the others of the season missed; the eighth is done now.
		for _, week in ipairs(now.weeks) do
			if week ~= this and n < 7 then st.weeksKept[week], n = true, n + 1 end
		end
		if A.Seasons(st)[1].sealed then fail(scenario, "seven weeks earn the seal") end
		only(A, st, "thankdays", "returns", "asked")
		st.thisWeek.done = { returns = true, asked = true }
		for d = 16, 18 do
			go(epochOf(2026, 12, d))
			api:Fire("Thanked", "Giver", GetTime())
		end
		local season = A.Seasons(st)[1]
		if not (season.sealed and season.kept == 8) then fail(scenario, "eight weeks read " .. season.kept .. " and no seal") return end
		if st.log[#st.log].seal ~= now.season then fail(scenario, "the journal does not have the seal") return end
		ns.OpenOptions("achievements", true)
		local UI = ns.WindowUI
		local weekSec
		for _, sec in ipairs(UI.Model("achievements").sections) do if sec.key == "achievements.week" then weekSec = sec end end
		local week = weekSec.entries[1].row
		if weekSec.beside.label:GetText() ~= "3 of 3 kept" then fail(scenario, "the heading says " .. tostring(weekSec.beside.label:GetText())) end
		if week.note:GetText() ~= "All three reached: this week counts." then
			fail(scenario, "the week kept reads " .. tostring(week.note:GetText()))
		end
		if week.lines[1].count:GetText() ~= "3 of 3" then fail(scenario, "three days of thanks read " .. tostring(week.lines[1].count:GetText())) end
		UI.ShowPart("achievements", "achievements.journal")
		local journal = UI.RowFor("achievements.achievementJournal")
		local function name(i) return tostring(journal.lines[i].name:GetText()) end
		if name(1) ~= "Winter 2026" or name(2) ~= "This week's three" then fail(scenario, "the journal's last lines are " .. name(1) .. ", " .. name(2)) end
		UI.ShowPart("achievements", "achievements.stats")
		local stats = UI.RowFor("achievements.achievementStats")
		local line, kept = stats.seasons[1], 0
		for _, cell in ipairs(line.cells) do if cell.fill:IsShown() then kept = kept + 1 end end
		if stats.seasonCount ~= 1 or kept ~= 8 or line.count:GetText() ~= "8 of " .. #now.weeks then
			fail(scenario, "the statistics show " .. kept .. " weeks kept and say " .. tostring(line.count:GetText()))
		end
		-- With Weekly goals off none of it is drawn, and nothing is lost.
		H.findOption(ns.optionsTable, "achievementWeekly").set(nil, false)
		Mock.runTimers(0)
		if weekSec.visible or week.frame:IsShown() or week.note:IsShown() or stats.seasonsHead:IsShown() then
			fail(scenario, "switched off, the week stays on the page")
		end
		if not st.weeksKept[this] then fail(scenario, "switched off, the weeks kept are gone") end
	end)
end
