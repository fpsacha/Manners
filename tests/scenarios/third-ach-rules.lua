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

-- A favour returned, as the ledger keeps it.
local function returned(name, at)
	return { kind = "received", name = name, class = "MAGE", spells = { 1243 }, at = at, doneAt = at + 5, state = "returned" }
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
	local function gave(name, at, spell)
		return { kind = "given", name = name, class = "MAGE", at = at, to = spell == 2006 and "group" or "stranger", spell = spell }
	end
	local rows = {
		returned("Counted One", on(6)), returned("Module Off", on(5)),
		returned("Three C", on(3, 3)), returned("Three B", on(3, 2)), returned("Three A", on(3, 1)),
		gave("Fallen One", on(2, 4), 2006), gave("Fallen One", on(2, 3), 2006),
		gave("Walter Wade", on(2, 2), 1459), gave("Walter Wade", on(2, 1), 1459),
	}
	local saved = { version = 3, seeded = false, class = "MAGE", who = "Mort", bestRank = 1,
		log = { { at = on(4), id = "thanks", tier = 1 }, { at = on(5), id = "notes", tier = 1 } },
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
		-- The clean day found out is the oldest line, though it was written last.
		if #st.log ~= 3 or st.log[1].id ~= "week" or st.log[2].id ~= "thanks" or st.log[3].id ~= "notes" then
			fail(scenario, "the journal starts with " .. tostring(st.log[1] and st.log[1].id) .. ", of " .. #st.log)
		end
		if A.WeeksInARow(st) ~= 2 then fail(scenario, "the run of weeks reads " .. A.WeeksInARow(st)) end
		-- The day under way is judged once, when it is over.
		go(on(7))
		settled(api, "Somebody New", owed(), { reason = "owed" })
		over()
		reads(scenario, st, { cleanDays = 2, streak = 6, activeDays = 6 }, "the day after")
	end)
end

-- A record of 20 December alone, begun that day and never given its past: `who` is
-- everybody whose favour it saw returned, `clean` whether it has judged the day.
local TWENTIETH = epochOf(2026, 12, 20)
local function ranOut(name, at)
	return { kind = "received", name = name, class = "MAGE", spells = { 1243 }, at = at, doneAt = at + 120, state = "letgo", why = "expired" }
end
local function begun(who, clean)
	local day, caps, people = "20261220", {}, {}
	for _, name in ipairs(who) do
		people[name] = true
		for _, metric in ipairs({ "received", "returns", "given", "quick", "answered" }) do caps[metric .. "\0" .. name] = true end
	end
	return { version = 3, seeded = false, class = "MAGE", who = "Mort", bestRank = 1, log = {}, earned = {}, when = {},
		metrics = { returns = #who, received = #who, given = #who, quick = #who, answered = #who, people = #who,
			differentDaily = #who, activeDays = 1, streak = 1, bestStreak = 1, bestWeeks = 1, months = 1,
			cleanDays = clean and 1 or nil },
		people = people, givers = people, liked = people, classes = { MAGE = true },
		firstDay = day, lastDay = day, daysLast = day, daysTotal = 1, days = { [day] = true },
		months = { ["202612"] = true }, weeks = { last = 2972, run = 1 }, firstGift = day,
		score = { day = clean and "20261222" or day, returns = clean and 0 or #who, expired = 0, before = 0, at = TWENTIETH },
		capped = { [day] = caps } }
end

do
	local scenario = P .. "the day just before a record's last one is a day of its own"
	clocked(scenario, TWENTIETH + 3600, {
		rows = { returned("Live", TWENTIETH), returned("Yester", TWENTIETH - DAY) }, saved = begun({ "Live" }),
	}, function(_, _, st)
		reads(scenario, st, { returns = 2, activeDays = 2, streak = 2, bestStreak = 2 })
		if st.firstDay ~= "20261219" or st.lastDay ~= "20261220" or not st.days["20261219"] then
			fail(scenario, ("the days run from %s to %s"):format(tostring(st.firstDay), tostring(st.lastDay)))
		end
	end)
end

do
	-- Switched on in the middle of a day: the record saw one half of it, the ledger both.
	local scenario = P .. "the day the module was switched on is one day, whole, however it is found out"
	local function noon(names, from)
		local rows = {}
		for i, name in ipairs(names) do rows[i] = returned(name, TWENTIETH + from - i * 100) end
		return rows
	end
	local BEFORE = noon({ "Ann", "Ben", "Cal" }, -7200)
	for _, case in ipairs({
		{ "judged by the record already", { "Dee", "Eli", "Fay" }, true, clean = 1, most = 6 },
		{ "not judged yet", { "Dee", "Eli", "Fay" }, false, clean = 1, most = 6 },
		-- Neither half would do alone, by the record's count.
		{ "clean by the ledger's half", { "Dee" }, false, clean = 1, most = 4 },
		{ "clean by both halves together", { "Dee", "Eli" }, false, drop = 1, clean = 1, most = 4 },
		{ "one run out before it", { "Dee" }, false, expired = true, clean = 0, most = 4 },
	}) do
		local who, rows = case[2], {}
		for i, row in ipairs(noon(who, 7200)) do rows[i] = row end
		for i = 1, #BEFORE - (case.drop or 0) do rows[#rows + 1] = BEFORE[i] end
		if case.expired then rows[#rows + 1] = ranOut("Gus", TWENTIETH - 9000) end
		clocked(scenario .. " (" .. case[1] .. ")", TWENTIETH + 2 * DAY, { rows = rows, saved = begun(who, case[3]) },
			function(_, _, st)
				reads(scenario, st, { returns = case.most, differentDaily = case.most, cleanDays = case.clean, activeDays = 1 }, case[1])
			end)
	end
end

do
	-- The day under way: what the ledger adds to it is part of it, and an older day with
	-- more people is still the best there was.
	local scenario = P .. "the day under way at the login keeps both its halves, and the best day stays the best"
	for _, spoilt in ipairs({ false, true }) do
		local on = spoilt and ", with one run out" or ""
		local rows = { returned("Dee", TWENTIETH), returned("Ann", TWENTIETH - 7200), returned("Ben", TWENTIETH - 7300) }
		if spoilt then rows[#rows + 1] = ranOut("Gus", TWENTIETH - 9000) end
		for i, name in ipairs({ "Hal", "Ida", "Jon", "Kit", "Lee" }) do rows[#rows + 1] = returned(name, TWENTIETH - 2 * DAY - i * 10) end
		clocked(scenario .. on, TWENTIETH + 3600, { rows = rows, saved = begun({ "Dee" }) }, function(_, api, st, go)
			reads(scenario, st, { returns = 8, differentDaily = 5, cleanDays = 1 }, "at the login" .. on)
			settled(api, "Mia", owed(), { reason = "owed" })
			over()
			reads(scenario, st, { returns = 9, differentDaily = 5, cleanDays = 1 }, "one more that day" .. on)
			go(TWENTIETH + DAY)
			settled(api, "Ned", owed(), { reason = "owed" })
			over()
			reads(scenario, st, { returns = 10, differentDaily = 5, cleanDays = spoilt and 1 or 2 }, "the day after" .. on)
		end)
	end
end

do
	-- The ledger does not say whom a shout could have reached.
	local scenario = P .. "a favour run out before a warrior's past was read spoils no clean day"
	for _, case in ipairs({ { "WARRIOR", 1 }, { "PRIEST", 0 } }) do
		clocked(scenario .. " (" .. case[1] .. ")", TWENTIETH + DAY, { setup = function() Mock.class = case[1] end, rows = {
			ranOut("Passer By", TWENTIETH), returned("Ann", TWENTIETH - 60), returned("Ben", TWENTIETH - 70), returned("Cal", TWENTIETH - 80),
		} }, function(_, _, st)
			reads(scenario, st, { returns = 3, cleanDays = case[2] }, "a " .. case[1])
		end)
	end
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
-- asking aloud
---------------------------------------------------------------------------

do
	local scenario = P .. "asked aloud of a whole class, the first of it who answers is the one to thank"
	clocked(scenario, epochOf(2026, 12, 18), { setup = function() Mock.class = "ROGUE" end }, function(_, api, st)
		local function answered(name, class)
			api:Fire("Favour.Received", { name = name, class = class })
			api:Fire("Thanked", name)
		end
		api:Fire("Ask.Sent", "Anna", "MAGE")
		answered("Bess", "PRIEST")
		reads(scenario, st, { please = 0, calling = 0 }, "a priest nobody asked")
		answered("Bo", "MAGE")
		reads(scenario, st, { please = 1, calling = 1 }, "another mage than the one it was aimed at")
		answered("Cy", "MAGE")
		reads(scenario, st, { please = 1 }, "a mage who came by once it was answered")
		answered("Anna", "MAGE")
		reads(scenario, st, { please = 1, calling = 1 }, "the original mage after another answered")
		-- A whisper is for one alone.
		api:Fire("Ask.Sent", "Dee")
		answered("Eve", "MAGE")
		reads(scenario, st, { please = 1 }, "a whisper to somebody else")
		api:Fire("Ask.Sent", "Fay", "MAGE")
		Mock.advance(601)
		answered("Gus", "MAGE")
		reads(scenario, st, { please = 1 }, "ten minutes later")
		api:Fire("Ask.Sent", "Hope", "MAGE")
		answered("Hope", nil)
		answered("Ian", "MAGE")
		reads(scenario, st, { please = 2, calling = 2 }, "the original mage with the class withheld, then another")
		-- Separate requests to two priests can both be answered.
		api:Fire("Ask.Sent", "Jane", "PRIEST")
		api:Fire("Ask.Sent", "Kay", "PRIEST")
		answered("Jane", "PRIEST")
		answered("Kay", "PRIEST")
		reads(scenario, st, { please = 4, calling = 4 }, "two people asked and two answers")
	end)
end

---------------------------------------------------------------------------
-- a buff that lands on the whole party (Mists, retail)
---------------------------------------------------------------------------

-- A mage in a party of five on `client`, or of `others` by token, everybody missing
-- Intellect. body(ns, st, cast) after the drive.
local FIVE = { party1 = { "Bert", "" }, party2 = { "Carl", "" }, party3 = { "Dora", "" }, party4 = { "Eve", "" } }
local function party(scenario, client, warrior, body, others)
	Mock.reset()
	MannersAchievementsDB = nil
	Mock.setFlavour(client)
	Mock.class, Mock.groupSize, Mock.playerHeld = "MAGE", others and 3 or 5, {}
	Mock.petMana = { partypet1 = true }
	local saved = { UnitClass = UnitClass, UnitPowerMax = UnitPowerMax, UnitInParty = UnitInParty }
	UnitClass = function(unit)
		if unit == warrior then return "Warrior", "WARRIOR" end
		return saved.UnitClass(unit)
	end
	UnitPowerMax = function(unit, power) return unit == warrior and 0 or saved.UnitPowerMax(unit, power) end
	UnitInParty = function(unit) return type(unit) == "string" and unit:find("^party%d") ~= nil end
	local restore = H.strangers(others or FIVE)
	local ok, err = pcall(function()
		local ns = H.load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		MannersAchievementsDB.characters = {}
		ns.db.profile.priority.self = true
		-- Past the aura cache's three seconds.
		local function offer()
			Mock.advance(4)
			ns.addon:Tick()
			ns.Prompt:Refresh()
		end
		body(ns, ns.Achievements.State(), function(guid)
			offer()
			H.pressButton(ns)
			local pending = ns.pendingClick
			ns.addon:UNIT_SPELLCAST_SENT("UNIT_SPELLCAST_SENT", "player", pending and pending.name, guid, 1459)
			return pending or {}
		end)
		for _, e in ipairs(ns.errors or {}) do fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err)) end
	end)
	restore()
	for name, fn in pairs(saved) do rawset(_G, name, fn) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

for _, client in ipairs({ "mists", "mainline" }) do
	local scenario = P .. "a press on yourself that buffs the whole party is one buff given to all of them (" .. client .. ")"
	party(scenario, client, nil, function(ns, st, cast)
		local pending = cast("Cast-1")
		if not (pending.onSelf and #(pending.wideMembers or {}) == 4) then
			fail(scenario, "SKIPPED -- the press was not yours over the four: " .. tostring(pending.name)) return
		end
		reads(scenario, st, { given = 4, people = 4, groups = 4, widest = 4, fullHouses = 1, callingHidden = 1, activeDays = 1 })
		local rows = MannersAPI:RecentLedgerEntries(200)
		if #rows ~= 1 or rows[1].kind ~= "given" or rows[1].to ~= "group" or rows[1].name == ns.UnitFullName("player") then
			fail(scenario, #rows .. " rows in the ledger for one buff given, the first to " .. tostring(rows[1] and rows[1].name))
		end
		ns.addon:UNIT_SPELLCAST_FAILED(nil, "player", "Cast-1", 1459)
		reads(scenario, st, { given = 0, people = 0, groups = 0, widest = 0, fullHouses = 0, callingHidden = 0, activeDays = 0 }, "refused")
		if #MannersAPI:RecentLedgerEntries(200) ~= 0 then fail(scenario, "the refused cast stays in the ledger") end
		-- One of them had buffed you: that one is returned, and the rest given.
		H.owe(ns, "Bert")
		Mock.advance(30)
		if not cast("Cast-2").onSelf then fail(scenario, "SKIPPED -- the second press was not yours") return end
		reads(scenario, st, { returns = 1, given = 4, widest = 4, fullHouses = 1 }, "with Bert owed")
		rows = MannersAPI:RecentLedgerEntries(200)
		local given = {}
		for _, row in ipairs(rows) do if row.kind == "given" then given[#given + 1] = row.name end end
		if #given ~= 1 or given[1] == "Bert" then fail(scenario, "given to: " .. table.concat(given, ", ")) end
	end)
end

do
	-- My group's pets too: Bert's imp wants Intellect as much as Bert does.
	local scenario = P .. "a pet the same cast reaches is nobody buffed"
	local THREE = { party1 = { "Bert", "" }, party2 = { "Carl", "" }, partypet1 = { "Zip" } }
	local function wide(pending) return table.concat(pending.wideMembers or {}, " ") end
	for _, client in ipairs({ "mists", "mainline" }) do
		local on = " (" .. client .. ")"
		party(scenario .. on, client, nil, function(ns, st, cast)
			ns.db.profile.sources.pets = true
			local never, bert, carl = ns.db.profile.never, ns.UnitFullName("party1"), ns.UnitFullName("party2")
			never[bert], never[carl] = true, true
			local pending = cast("Cast-1")
			if not pending.onSelf or wide(pending) ~= "Zip" then
				fail(scenario, "SKIPPED -- the first press reaches " .. wide(pending) .. on) return
			end
			reads(scenario, st, { given = 0, people = 0, groups = 0, widest = 0, activeDays = 0 }, "you and the imp" .. on)
			local rows = MannersAPI:RecentLedgerEntries(200)
			if #rows ~= 0 then fail(scenario, "the ledger says you buffed " .. tostring(rows[1].name) .. on) end
			never[bert] = nil
			Mock.advance(30)
			cast("Cast-2")
			reads(scenario, st, { given = 1, people = 1, groups = 1, widest = 1, fullHouses = 0 }, "Bert too, without Carl" .. on)
			never[carl] = nil
			Mock.advance(30)
			pending = cast("Cast-3")
			if not wide(pending):find("Zip", 1, true) then fail(scenario, "SKIPPED -- the third press leaves the imp out" .. on) end
			reads(scenario, st, { people = 2, widest = 2, fullHouses = 1 }, "both of them" .. on)
			rows = MannersAPI:RecentLedgerEntries(200)
			if #rows ~= 2 then fail(scenario, #rows .. " rows in the ledger for two buffs given" .. on) end
			for _, row in ipairs(rows) do
				if row.name == "Zip" then fail(scenario, "the imp has a row in the ledger" .. on) end
			end
		end, THREE)
		party(scenario .. ", cast on one of them" .. on, client, nil, function(ns, st, cast)
			ns.db.profile.sources.pets, ns.db.profile.sources.self = true, false
			ns.db.profile.never[ns.UnitFullName("party2")] = true
			local pending = cast("Cast-1")
			if pending.onSelf or pending.pet or wide(pending) ~= "Zip" then
				fail(scenario, "SKIPPED -- the press on Bert reaches " .. wide(pending) .. on) return
			end
			reads(scenario, st, { given = 1, people = 1, widest = 1, fullHouses = 0 }, "on Bert" .. on)
		end, THREE)
	end
end

do
	local scenario = P .. "nobody is left out of a full house for having no mana"
	party(scenario, "mainline", "party4", function(ns, st, cast)
		-- Dora is on the list of people never offered anything: she counts as left out.
		ns.db.profile.never[ns.UnitFullName("party3")] = true
		local pending = cast("Cast-1")
		if not pending.onSelf or #(pending.wideMembers or {}) ~= 2 then
			fail(scenario, "SKIPPED -- the cast is told as reaching " .. #(pending.wideMembers or {}) .. " others") return
		end
		reads(scenario, st, { widest = 2, fullHouses = 0, callingHidden = 0 }, "without Dora")
		ns.db.profile.never[ns.UnitFullName("party3")] = nil
		Mock.advance(30)
		cast("Cast-2")
		reads(scenario, st, { widest = 3, fullHouses = 1, callingHidden = 1 }, "all but the warrior")
	end)
	-- And cast on one of them, not on yourself.
	party(scenario .. ", cast on one of them", "mainline", "party4", function(ns, st, cast)
		ns.db.profile.sources.self = false
		local pending = cast("Cast-1")
		if pending.onSelf or #(pending.wideMembers or {}) ~= 2 then
			fail(scenario, "SKIPPED -- the press was on " .. tostring(pending.name)) return
		end
		reads(scenario, st, { widest = 3, fullHouses = 1, callingHidden = 1 }, "on one of them")
	end)
end

---------------------------------------------------------------------------
-- what there is to earn
---------------------------------------------------------------------------

do
	-- Classic Era alone keeps Fear Ward for dwarves.
	local scenario = P .. "a priest who can never learn Fear Ward is not asked for it"
	for _, case in ipairs({ { "vanilla", "Human", false }, { "vanilla", "Scourge", false }, { "vanilla", "Dwarf", true },
		{ "camelot", "Human", true }, { "tbc", "Troll", true },
		-- Whoever has it all the same is asked for it: a season may teach it to anybody.
		{ "vanilla", "Troll", true, { [6346] = true } } }) do
		local client, race, can, knows = case[1], case[2], case[3], case[4]
		clocked(scenario, epochOf(2026, 12, 18), { setup = function()
			Mock.setFlavour(client)
			Mock.class, Mock.playerRace, Mock.knownSpells = "PRIEST", race, knows
		end }, function(ns, _, st)
			local A = ns.Achievements
			A.Arrange()
			local who = race .. " on " .. client
			if A.Listed(st, A.BY_ID.call_priest_h) ~= can then
				fail(scenario, "Fearless Friend is " .. (can and "not there" or "there") .. " for a " .. who)
			end
			if not A.Listed(st, A.BY_ID.call_priest) then fail(scenario, "Steadfast is gone for a " .. who) end
			-- Fortitude, Shadow Protection and Fear Ward; Forever's Divine Spirit too.
			local all = client == "camelot" and 4 or client == "tbc" and #A.BY_ID.gifts.goals + 1 or can and 3 or 2
			if A.BY_ID.gifts.goals[#A.BY_ID.gifts.goals] ~= all then
				fail(scenario, ("Varied Gifts asks a %s for %d kinds, not %d"):format(who, A.BY_ID.gifts.goals[#A.BY_ID.gifts.goals], all))
			end
		end)
	end
end

do
	-- Of the classes that buff others, those whose favour this class is ever owed.
	local scenario = P .. "All Walks of Life asks for no more classes than can be buffed back"
	for _, client in ipairs({ "camelot", "vanilla", "tbc", "mists", "mainline" }) do
		for _, class in ipairs({ "MAGE", "PRIEST", "DRUID", "WARLOCK" }) do
			clocked(scenario .. " (" .. client .. " " .. class .. ")", epochOf(2026, 12, 18), { setup = function()
				Mock.setFlavour(client)
				Mock.class = class
				clock.learnAll()
			end }, function(ns)
				local A = ns.Achievements
				A.Arrange()
				local def, back = A.BY_ID.classes, 0
				if not def.applies then return end
				local givers = { SHAMAN = true }
				for giver in pairs(ns.BUFFS) do givers[giver] = true end
				local breath = ns.FindBuff("WARLOCK", "breath")
				for giver in pairs(givers) do
					-- A shaman's Water Breathing (131), read as a warlock's Unending Breath.
					local far = giver == "SHAMAN" and breath ~= nil and table.concat(breath.group or {}, " "):find("131", 1, true) ~= nil
					for _, buff in ipairs(ns.GetClassBuffs(giver) or {}) do
						far = far or not (buff.oneTarget or buff.membersOnly)
					end
					if far and ns.CouldOffer(ns.MANA_CLASSES[giver] == true, true, true, nil, giver) then back = back + 1 end
				end
				-- Classic Era's paladin and shaman are on two sides.
				if client == "vanilla" then back = back - 1 end
				local last = def.goals[#def.goals]
				if last > back then
					fail(scenario, ("a %s on %s is asked for %d classes, and %d can be answered"):format(class, client, last, back))
				end
				if class ~= "MAGE" and last ~= A.GIVING_CLASSES[client] then
					fail(scenario, ("a %s on %s is asked for %d classes"):format(class, client, last))
				end
			end)
		end
	end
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
		local lately = W.Build("achievementLately", UIParent, { layout = {} })
		lately:Layout(500)
		if not lately.nothing.says:GetText():find("Thank somebody", 1, true) then
			fail(scenario, "a rogue is told: " .. tostring(lately.nothing.says:GetText()))
		end
		st.thisWeek.ids = { "thanks", "gooddays", "answered" }
		local week = W.Build("achievementWeek", UIParent, { layout = {} })
		for i, one in ipairs(week.lines) do
			if told(one) ~= thank then fail(scenario, "goal " .. i .. " of the week says: " .. told(one)) end
		end
		ns.db.profile.prompt.thankEmote = true
		week:Refresh()
		if told(week.lines[1]) ~= "" then fail(scenario, "switched on, the week still says: " .. told(week.lines[1])) end
		if told(card("thanks")):find("Turn on", 1, true) then fail(scenario, "switched on, the card still says so") end
		if not told(card("please")):find(ask, 1, true) then fail(scenario, "Please and Thank You no longer waits for asking") end
	end)
	rawset(_G, "GameTooltip", realTip)
end

do
	-- Answer people who ask me in chat stands on two pages; a shaman of WoW Forever, with no
	-- buff for others, has the one on Services, where each service's own switch is too.
	local scenario = P .. "a goal that waits for a service sends you to the page of the services"
	local line = ("Turn on %s, in %s."):format("Answer people who ask me in chat", "Services")
	for _, class in ipairs({ "SHAMAN", "MAGE", "WARLOCK" }) do
		clocked(scenario .. " (" .. class .. ")", MONDAY, { modules = BOTH, setup = function()
			Mock.class = class
			clock.learnAll()
		end }, function(ns, _, st)
			local A = ns.Achievements
			local waits = { A.BY_ID.courtesy, A.BY_ID.host }
			for _, t in ipairs(A.WEEKLY) do if t.id == "services" then waits[3] = t end end
			if #waits ~= 3 or not A.Listed(st, waits[1]) then fail(scenario, "SKIPPED -- a " .. class .. " has no services") return end
			for _, one in ipairs(waits) do
				if A.SwitchWords(one) ~= line then
					fail(scenario, ("a %s is told of %s: %s"):format(class, one.id, tostring(A.SwitchWords(one))))
				end
			end
			ns.db.profile.sources.asked = true
			if A.SwitchWords(waits[1]) then fail(scenario, "switched on, a " .. class .. " is told: " .. A.SwitchWords(waits[1])) end
		end)
	end
end
