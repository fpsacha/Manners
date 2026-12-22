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
