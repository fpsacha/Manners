local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local function state()
	local db = MannersAchievementsDB
	if type(db) ~= "table" or type(db.characters) ~= "table" then return nil end
	for _, value in pairs(db.characters) do return value end
end

do
	local scenario = "achievements-module: a late module seeds after CoreReady"
	Mock.reset()
	MannersAchievementsDB = nil
	Mock.sv.char = {
		ledger = {
			entries = {
				{ kind = "received", name = "Late Friend", class = "MAGE", spells = { 1243 },
					at = time() - 5, doneAt = time() - 4, state = "returned" },
			},
			totals = { received = 1, returned = 1, letGo = 0, group = 0, strangers = 0 },
		},
	}
	local ns = load(scenario, true)
	if not ns then return end
	drive(scenario, ns)
	local module = H.loadModule(scenario, "Modules/Achievements/Manners_Achievements.toc")
	if not module then return end
	Mock.runTimers(0)
	local st = state()
	if not st or not st.seeded or (st.metrics.returns or 0) ~= 1 then
		fail(scenario, "the late seed did not run")
	end
end

do
	local scenario = "achievements-module: the last 200 ledger rows are credited once"
	Mock.reset()
	MannersAchievementsDB = nil
	Mock.sv.char = {
		ledger = {
			entries = {},
			totals = { received = 10, returned = 10, letGo = 0, group = 0, strangers = 0 },
		},
	}
	for i = 1, 10 do
		Mock.sv.char.ledger.entries[i] = {
			kind = "received", name = "Friend " .. i, class = "MAGE", spells = { 1243 },
			at = time() - (20 - i), doneAt = time() - (10 - i), state = "returned",
		}
	end

	local ns = load(scenario)
	if not ns then return end
	drive(scenario, ns)
	Mock.runTimers(0)
	local st = state()
	if not st or not st.seeded or st.metrics.returns ~= 10 then
		local days, people = 0, 0
		for _, cap in pairs(st and st.capped or {}) do
			days = days + 1
			for _ in pairs(cap) do people = people + 1 end
		end
		fail(scenario, "the bronze seed is " .. tostring(st and st.metrics.returns)
			.. ", " .. days .. " days and " .. people .. " caps, ledger " .. #MannersAPI:RecentLedgerEntries(200))
	end
	if (st.earned.first or 0) < 1 then fail(scenario, "bronze was not earned") end
end

do
	local scenario = "achievements-module: seed rows keep their historical days"
	Mock.reset()
	MannersAchievementsDB = nil
	local today = time()
	local yesterday = today - 86400
	local before = today - 172800
	Mock.sv.char = {
		ledger = {
			entries = {
				{ kind = "received", name = "Same Friend", class = "MAGE", spells = { 1243 },
					at = before, doneAt = before + 1, state = "returned" },
				{ kind = "received", name = "Same Friend", class = "MAGE", spells = { 1243 },
					at = before + 100, doneAt = before + 101, state = "returned" },
				{ kind = "received", name = "Same Friend", class = "MAGE", spells = { 1243 },
					at = yesterday, doneAt = yesterday + 1, state = "returned" },
			},
			totals = { received = 3, returned = 3, letGo = 0, group = 0, strangers = 0 },
		},
	}
	local ns = load(scenario, true)
	if not ns then return end
	drive(scenario, ns)
	if not H.loadModule(scenario, "Modules/Achievements/Manners_Achievements.toc") then return end
	Mock.runTimers(0)
	local st = state()
	if not st or (st.metrics.returns or 0) ~= 2 then
		local days = {}
		for day in pairs(st and st.capped or {}) do days[#days + 1] = day end
		fail(scenario, "all seed rows counted as today: " .. tostring(st and st.metrics.returns)
			.. " days " .. table.concat(days, ","))
	end
	local todayKey = date("%Y%m%d", today)
	local capped = st and st.capped[todayKey]
	if capped and capped["returns\0Same Friend"] then
		fail(scenario, "a historical row capped today")
	end
end

do
	local scenario = "achievements-module: daily per-person caps stop spam"
	Mock.reset()
	MannersAchievementsDB = nil
	local ns = load(scenario)
	if not ns then return end
	drive(scenario, ns)
	local api = MannersAPI
	local at = GetTime()
	for _ = 1, 20 do
		api:Fire("Favour.Settled", "Repeat", { at = at, class = "MAGE" },
			{ reason = "gift", inGroup = true })
	end
	local st = state()
	if (st.metrics.returns or 0) ~= 1 then fail(scenario, "one person counted more than once") end
	if MannersAchievementsDB.notification ~= "none" or MannersAchievementsDB.banner.sound ~= 0 then
		fail(scenario, "notifications are not silent by default")
	end
end

do
	local scenario = "achievements-module: banner and chat stay literal notification choices, and an old toast is a banner"
	Mock.reset()
	MannersAchievementsDB = { notification = "toast", sound = true }
	local ns = load(scenario)
	if not ns then return end
	drive(scenario, ns)
	if MannersAchievementsDB.notification ~= "banner" then
		fail(scenario, "toast was read as " .. tostring(MannersAchievementsDB.notification))
	end
	if MannersAchievementsDB.banner.sound ~= 888 or MannersAchievementsDB.sound ~= nil then
		fail(scenario, "the sound chosen is now " .. tostring(MannersAchievementsDB.banner.sound))
	end
	local sound = H.findOption(ns.optionsTable, "achievementSound")
	if sound.get() ~= 888 then fail(scenario, "Sound lost the level-up sound") end
	sound.set(nil, 0)
	if sound.get() ~= 0 or MannersAchievementsDB.banner.sound ~= 0 then fail(scenario, "Sound does not go back to None") end
	local control = H.findOption(ns.optionsTable, "achievementNotification")
	control.set(nil, "chat")
	if MannersAchievementsDB.notification ~= "chat" then fail(scenario, "chat was not retained") end
	control.set(nil, true)
	if MannersAchievementsDB.notification ~= "none" then fail(scenario, "a boolean notification was retained") end
end

do
	local scenario = "achievements-module: the Achievements page holds everything, with no ledger tab"
	Mock.reset()
	MannersAchievementsDB = nil
	local ns = load(scenario)
	if not ns then return end
	drive(scenario, ns)
	if MannersAPI:LedgerTabs().achievements then fail(scenario, "Achievements still adds a tab to the ledger") end
	if _G.MannersAchievements then fail(scenario, "a separate achievements window was published") end
	if H.findOption(ns.optionsTable, "achievementOpen") then fail(scenario, "the page still sends the player to the ledger") end
	local pages = MannersAPI:OptionsPages()
	if not (pages and pages.achievements) then fail(scenario, "Achievements has no sidebar page") end
	for _, path in ipairs({ "achievementStanding", "achievementBoard", "achievementSort", "achievementStats", "achievementNotification", "achievementReset", "achievementUndo" }) do
		if ns.WindowUI.PageOf("achievements." .. path) ~= "achievements" then
			fail(scenario, path .. " is not on the Achievements page")
		end
	end
	local A = ns.Achievements
	if not (A and #A.DEFS >= 30) then fail(scenario, "fewer than thirty achievements") return end
	local points = A.Standing(A.State()).points
	if points ~= 0 then fail(scenario, "nothing earned is worth " .. points .. " points") end
	-- The board: a widget of its own, a card for every achievement it lists.
	local W = ns.WindowWidgets
	if not (W.KIND.achievementBoard and W.KIND.achievementStats and W.KIND.achievementStanding) then
		fail(scenario, "the board and the statistics have no widget") return
	end
	local board = W.Build("achievementBoard", UIParent, H.findItem and H.findItem(ns, "achievements.achievementBoard") or {})
	board:Layout(700)
	local shown = 0
	for _, card in ipairs(board.cards or {}) do if card:IsShown() then shown = shown + 1 end end
	if shown ~= #A.List() or shown < 30 then
		fail(scenario, ("the board shows %d cards for %d achievements"):format(shown, #A.List()))
	end
	if board.cols ~= 2 then fail(scenario, "a 700 wide board has " .. tostring(board.cols) .. " columns, not two") end
	board:Layout(1200)
	if board.cols ~= 3 then fail(scenario, "a wide board has " .. tostring(board.cols) .. " columns, not three") end
	board:Layout(1600)
	if board.cols ~= 3 then fail(scenario, "a very wide board has " .. tostring(board.cols) .. " columns: names get cut off past three") end
	board:Layout(320)
	if board.cols ~= 1 then fail(scenario, "a narrow board has " .. tostring(board.cols) .. " columns, not one") end
	-- One returned favour: Much Obliged is earned and Earned finds it alone.
	MannersAPI:Fire("Favour.Settled", "Kind Soul", { at = GetTime(), class = "MAGE" }, { reason = "owed" })
	Mock.runTimers(3)
	local earnedTab
	for _, b in ipairs(board.showTabs or {}) do if b.value == "earned" then earnedTab = b end end
	if not earnedTab then fail(scenario, "the board has no Earned tab") return end
	earnedTab:GetScript("OnClick")(earnedTab)
	if A.Database().filter ~= "earned" then fail(scenario, "the Earned tab did not show what was earned") end
	board:Refresh()
	board:Layout(700)
	local earned = A.List()
	local found = false
	for _, def in ipairs(earned) do
		if def.id == "first" then found = true end
		if A.TierOf(A.State(), def) < 1 then fail(scenario, "Earned lists " .. def.id .. ", not earned") end
	end
	if not found then fail(scenario, "Much Obliged was not earned by the first returned favour") end
	shown = 0
	for _, card in ipairs(board.cards) do if card:IsShown() then shown = shown + 1 end end
	if shown ~= #earned then fail(scenario, ("Earned shows %d cards for %d earned"):format(shown, #earned)) end
	local lately = W.Build("achievementLately", UIParent, { layout = {} })
	lately:Layout(700)
	if (lately.count or 0) < 1 then fail(scenario, "Earned lately shows nothing after a medal") end
	-- A card of several goals says which one it works toward, never a medal.
	A.SetView("filter", "all")
	board:Refresh()
	board:Layout(700)
	local returnsCard
	for _, card in ipairs(board.cards) do
		if card:IsShown() and card.def and card.def.id == "returns" then returnsCard = card end
	end
	if not (returnsCard and returnsCard.pips[3]:IsShown() and not returnsCard.pips[1].reached) then
		fail(scenario, "Returning the Favour does not show its three goals as pips, none reached yet")
	end
	if A.GoalOf(A.DEFS[1], 1) ~= nil or (returnsCard and A.GoalOf(returnsCard.def, 2) ~= "goal 2 of 3") then
		fail(scenario, "the goal reached is not named as a count")
	end
	A.SetView("filter", "all")
	A.SetView("theme", "courtesy")
	for _, def in ipairs(A.List()) do
		if def.theme ~= "courtesy" then fail(scenario, "Courtesy shows " .. def.id) break end
	end
	A.SetView("theme", "nonsense")
	if MannersAchievementsDB.theme ~= "all" then fail(scenario, "an unknown kind was kept") end
	A.SetView("filter", "nonsense")
	if MannersAchievementsDB.filter ~= "all" then fail(scenario, "an unknown filter was kept") end
	A.SetView("sort", "closest")
	if A.Database().sort ~= "closest" then fail(scenario, "the order was not kept") end
	A.SetView("sort", "theme")
	local stats = W.Build("achievementStats", UIParent, {})
	if stats:Layout(700) <= 0 or stats.shownStats < 15 then fail(scenario, "the statistics have no lines") end
	points = A.Standing(A.State()).points
	if points ~= 10 then fail(scenario, "one favour returned gave " .. tostring(points) .. " points") end
	H.findOption(ns.optionsTable, "achievementReset").func()
	if (A.State().earned.first or 0) ~= 0 or (A.State().metrics.returns or 0) ~= 0 then
		fail(scenario, "Clear this character's achievements kept its progress")
	end
	-- Undo puts the record back, once, until something is counted again.
	local undo = H.findOption(ns.optionsTable, "achievementUndo")
	if undo.hidden() then fail(scenario, "Undo is not offered after starting over") end
	undo.func()
	if (A.State().earned.first or 0) ~= 1 then fail(scenario, "Undo did not bring the achievements back") end
	if not undo.hidden() then fail(scenario, "Undo is still offered after it was used") end
end

do
	local scenario = "achievements-module: an old save keeps its counts and earns medals by the new goals"
	Mock.reset()
	MannersAchievementsDB = { characters = {} }
	local ns = load(scenario, true)
	if not ns then return end
	drive(scenario, ns)
	local key = (MannersAPI:Plain(UnitGUID("player")) or "local") .. ":" .. select(2, UnitClass("player"))
	MannersAchievementsDB.characters[key] = { seeded = true, metrics = { returns = 12, res = 1 },
		earned = { first = 3, hundred = 1 }, classes = { MAGE = true, PRIEST = true } }
	if not H.loadModule(scenario, "Modules/Achievements/Manners_Achievements.toc") then return end
	local st = ns.Achievements and ns.Achievements.State()
	if not st then fail(scenario, "no state") return end
	if st.version ~= 3 then fail(scenario, "the record is still version " .. tostring(st.version)) end
	if st.earned.first ~= 1 then fail(scenario, "Much Obliged reads goal " .. tostring(st.earned.first) .. " of its one") end
	if st.earned.returns ~= 1 then fail(scenario, "twelve returns did not earn bronze Returning the Favour") end
	if st.earned.res ~= 1 then fail(scenario, "a resurrection did not earn Back on Your Feet") end
	if st.metrics.classes ~= 2 then fail(scenario, "the classes were not counted again: " .. tostring(st.metrics.classes)) end
	if st.earned.hundred then fail(scenario, "a retired achievement kept its medal") end
end

do
	local scenario = "achievements-module: buffs received and services count, and receiving is no day of good manners"
	Mock.reset()
	MannersAchievementsDB = nil
	local ns = load(scenario)
	if not ns then return end
	drive(scenario, ns)
	MannersAchievementsDB.characters = {}
	local api = MannersAPI
	api:Fire("Favour.Received", { name = "Giver One" })
	api:Fire("Favour.Received", { name = "Giver Two" })
	local st = ns.Achievements.State()
	if st.metrics.givers ~= 2 or st.metrics.received ~= 2 then
		fail(scenario, "two people who buffed you read " .. tostring(st.metrics.givers))
	end
	if (st.metrics.activeDays or 0) ~= 0 then fail(scenario, "being buffed was counted as a day of good manners") end
	api:Fire("Service.Given", "water", "Thirsty One")
	api:Fire("Service.Given", "portal", "Traveller")
	if st.metrics.serviceKinds ~= 2 or (st.earned.trades or 0) ~= 1 then
		fail(scenario, "two kinds of service read " .. tostring(st.metrics.serviceKinds))
	end
	if st.metrics.people ~= 2 then
		fail(scenario, "two people served read " .. tostring(st.metrics.people) .. " different people")
	end
	if (st.metrics.activeDays or 0) ~= 1 then fail(scenario, "today was not counted as a day of good manners") end
end

---------------------------------------------------------------------------
-- the counts, on a clock of their own (tests/achievements_clock.lua)
---------------------------------------------------------------------------

local clock = dofile(dir .. "/tests/achievements_clock.lua")(H)
local DAY, epochOf, clocked, settled, owed = clock.DAY, clock.epochOf, clock.clocked, clock.settled, clock.owed
local over = clock.over

do
	local scenario = "achievements-module: what comes after an empty argument reaches the modules"
	clocked(scenario, epochOf(2026, 5, 4), {}, function(_, api)
		local count, name, debt, pending, spell
		api:RegisterCallback("Gap.Test", function(_, ...)
			count = select("#", ...)
			name, debt, pending, spell = ...
		end)
		if not api:Listening("Gap.Test") or api:Listening("Nobody.Asked") then
			fail(scenario, "whether anybody listens is told wrong")
		end
		api:Fire("Gap.Test", "Anna", nil, { inGroup = true }, nil)
		if count ~= 4 or name ~= "Anna" or debt ~= nil or type(pending) ~= "table" or spell ~= nil then
			fail(scenario, ("heard %s arguments, the press %s"):format(tostring(count), tostring(pending)))
		end
	end)
end

do
	local scenario = "achievements-module: a group member's pet counts for nothing, and a shout for everybody who heard it"
	clocked(scenario, epochOf(2026, 5, 4), {}, function(_, api, st)
		settled(api, "Wolf", nil, { reason = "nearby", inGroup = false, pet = true })
		over()
		if st.earned.goodboy then fail(scenario, "a passer-by's pet is a group member's") end
		settled(api, "Rex", nil, { reason = "group", inGroup = true, pet = true })
		over()
		for _, metric in ipairs({ "given", "people", "groups", "activeDays", "zones" }) do
			if (st.metrics[metric] or 0) ~= 0 then fail(scenario, "a buff on a pet was counted under " .. metric) end
		end
		if st.earned.goodboy ~= 1 then fail(scenario, "a buffed pet did not find Who's a Good Boy?") end
		settled(api, "Gwen", nil, { reason = "group", inGroup = true, selfCast = true, shoutMembers = { "Hugo", "Ivy" } })
		if st.metrics.groups ~= 3 or st.metrics.people ~= 3 then
			fail(scenario, "three who heard the shout read " .. tostring(st.metrics.groups))
		end
	end)
end

do
	local scenario = "achievements-module: a refused cast takes back all it counted, and nothing else"
	clocked(scenario, epochOf(2026, 5, 4), {}, function(_, api, st)
		for i = 1, 4 do
			settled(api, "Friend " .. i, owed(), { reason = "owed" })
			Mock.advance(2)
		end
		local kept = {}
		for metric, value in pairs(st.metrics) do kept[metric] = value end
		local days = st.metrics.activeDays
		local clock = settled(api, "Proud One", owed(), { reason = "owed" })
		if st.metrics.returns ~= 5 or st.metrics.differentDaily ~= 5 then
			fail(scenario, "SKIPPED -- the fifth return is not counted: " .. tostring(st.metrics.returns))
			return
		end
		api:Fire("Favour.Refused", "Somebody Else", clock)
		api:Fire("Favour.Refused", "Proud One", clock - 1)
		if st.metrics.returns ~= 5 then fail(scenario, "somebody else's refusal took this one back") end
		api:Fire("Favour.Refused", "Proud One", clock)
		for metric, value in pairs(kept) do
			if metric ~= "medals" and st.metrics[metric] ~= value then
				fail(scenario, ("%s reads %s after the refusal, not %s"):format(metric, tostring(st.metrics[metric]), tostring(value)))
			end
		end
		if st.metrics.activeDays ~= days or not st.days["20260504"] then
			fail(scenario, "the refusal took back a day something else was done on")
		end
		if st.people["Proud One"] or st.personDays["Proud One"] then fail(scenario, "they are still remembered as buffed") end
		over()
		if st.earned.day10 then fail(scenario, "five people in a day, one of them refused, is a goal reached") end
		if (st.earned.grace or 0) ~= 0 then fail(scenario, "a failed cast earned No Hard Feelings") end
		-- The cast that went after it counts as any other.
		Mock.advance(3)
		settled(api, "Proud One", owed(), { reason = "owed" })
		over()
		if st.metrics.returns ~= 5 or st.earned.day10 ~= 1 then fail(scenario, "the cast that then landed was not counted") end
	end)
end

do
	local scenario = "achievements-module: No Hard Feelings is for a passer-by buffed again who never buffed back"
	clocked(scenario, epochOf(2026, 5, 4), {}, function(_, api, st, go)
		api:Fire("Favour.Received", { name = "Kind Soul" })
		local function pass(name) settled(api, name, nil, { reason = "nearby", inGroup = false }) end
		pass("Quiet One")
		pass("Kind Soul")
		Mock.advance(60)
		pass("Quiet One")
		if (st.metrics.grace or 0) ~= 0 then fail(scenario, "earned on the same day") end
		go(epochOf(2026, 5, 6))
		pass("Kind Soul")
		if (st.metrics.grace or 0) ~= 0 then fail(scenario, "earned for somebody who buffed you") end
		pass("Quiet One")
		over()
		if st.metrics.grace ~= 1 or (st.earned.grace or 0) ~= 1 then fail(scenario, "not earned on a later day") end
	end)
end

do
	local scenario = "achievements-module: a clean day is three favours returned and none left to run out, scored once it is over"
	clocked(scenario, epochOf(2026, 5, 4), {}, function(_, api, st, go)
		local function back(n)
			for i = 1, n do settled(api, "Friend " .. i, owed(), { reason = "owed" }) end
		end
		-- 4 May: three, and two let go for a reason of their own.
		back(3)
		api:Fire("Favour.LetGo", "Covered One", "covered")
		api:Fire("Favour.LetGo", "Listed One", "never")
		if (st.metrics.cleanDays or 0) ~= 0 then fail(scenario, "the day was scored before it was over") end
		-- 5 May: three, and one that ran out.
		go(epochOf(2026, 5, 5))
		back(3)
		api:Fire("Favour.LetGo", "Missed One", nil)
		api:Fire("Favour.Received", { name = "Somebody" })
		if st.metrics.cleanDays ~= 1 then
			fail(scenario, "a day with nothing left to return reads " .. tostring(st.metrics.cleanDays))
		end
		-- 6 May: two only.
		go(epochOf(2026, 5, 6))
		back(2)
		if st.metrics.cleanDays ~= 1 then fail(scenario, "a day with a favour run out was counted") end
		go(epochOf(2026, 5, 7))
		back(1)
		if st.metrics.cleanDays ~= 1 then fail(scenario, "two returns made a clean day") end
		if st.when.week ~= epochOf(2026, 5, 4) then
			fail(scenario, "the goal is dated " .. tostring(st.when.week) .. ", not the day it was earned")
		end
	end)
end

do
	local scenario = "achievements-module: the hour counts on every buff, not only the day's first"
	clocked(scenario, epochOf(2026, 5, 4, 0, 30), {}, function(_, api, st, go)
		settled(api, "Night Friend", owed(), { reason = "owed" })
		if st.metrics.late ~= 1 then fail(scenario, "half past midnight was not counted") end
		if st.metrics.early then fail(scenario, "half past midnight was counted as early") end
		go(epochOf(2026, 5, 4, 6, 0))
		settled(api, "Dawn Friend", owed(), { reason = "owed" })
		if st.metrics.early ~= 1 then fail(scenario, "six in the morning was not counted after midnight's") end
	end)
end

do
	-- The clocks go forward an hour on 29 March 2026 at two in the morning: that
	-- day is 23 hours long, and counting back 24 from half past midnight on the
	-- 30th lands on the 28th.
	local scenario = "achievements-module: a run of days goes by the calendar when the clocks change and the year ends"
	local change = epochOf(2026, 3, 29, 1, 0)
	local shift = function(at) return at >= change and 7200 or 3600 end
	clocked(scenario, epochOf(2026, 3, 27, 23, 30), { shift = shift }, function(_, api, st, go)
		for _, at in ipairs({ epochOf(2026, 3, 27, 23, 30), epochOf(2026, 3, 28, 23, 30), epochOf(2026, 3, 29, 22, 30) }) do
			go(at)
			settled(api, "Daily Friend", owed(), { reason = "owed" })
		end
		if not (st.days["20260328"] and st.days["20260329"] and st.days["20260330"]) then
			fail(scenario, "SKIPPED -- the three days are not the three expected")
			return
		end
		if st.metrics.bestStreak ~= 3 then fail(scenario, "three days in a row read " .. tostring(st.metrics.bestStreak)) end
		for _, at in ipairs({ epochOf(2027, 12, 31), epochOf(2028, 1, 1), epochOf(2028, 2, 28), epochOf(2028, 2, 29), epochOf(2028, 3, 1) }) do
			go(at)
			settled(api, "Daily Friend", owed(), { reason = "owed" })
			if at == epochOf(2028, 1, 1) and st.metrics.streak ~= 2 then
				fail(scenario, "New Year's Day read " .. tostring(st.metrics.streak) .. " in a row")
			end
		end
		if st.metrics.streak ~= 3 then fail(scenario, "a leap day broke the run: " .. tostring(st.metrics.streak)) end
	end)
end

do
	local scenario = "achievements-module: the ledger's rows are counted oldest first, each as what it was and on its own day"
	local first = epochOf(2026, 4, 1)
	local rows = {}
	for i = 0, 4 do
		rows[#rows + 1] = { kind = "received", name = "Friend " .. i, class = "MAGE", spells = { 1243 },
			at = first + i * DAY, doneAt = first + i * DAY + 5, state = "returned", gave = 1459 }
	end
	for i = 1, 5 do
		rows[#rows + 1] = { kind = "received", name = "Crowd " .. i, class = "PRIEST", spells = { 1243 },
			at = first + 4 * DAY + i * 60, doneAt = first + 4 * DAY + i * 60 + 30, state = "returned" }
	end
	rows[#rows + 1] = { kind = "received", name = "Passive One", spells = { 1243 }, at = first + 5 * DAY, doneAt = first + 5 * DAY, state = "letgo", why = "useless" }
	rows[#rows + 1] = { kind = "given", name = "Asker", at = first + 4 * DAY + 900, to = "stranger", spell = 1459, asked = true }
	rows[#rows + 1] = { kind = "given", name = "Fallen One", at = first + 4 * DAY + 960, to = "group", spell = 2006 }
	rows[#rows + 1] = { kind = "given", name = "Party", at = first + 4 * DAY + 1000, to = "group", spell = 1459, covered = 4 }
	rows[#rows + 1] = { kind = "received", name = "Back Again", spells = { 1243 }, at = first + 4 * DAY + 1100, doneAt = first + 4 * DAY + 1100, state = "back" }
	clocked(scenario, epochOf(2026, 5, 4), { rows = rows }, function(_, api, st, go)
		local m = st.metrics
		local function want(metric, value)
			if m[metric] ~= value then fail(scenario, ("%s reads %s, not %d"):format(metric, tostring(m[metric]), value)) end
		end
		want("returns", 10)
		want("gifts", 1)
		-- You may be one of the four the row says: three at least were others, and
		-- only the one it names is known.
		want("widest", 3)
		want("twoway", 1)
		want("bestStreak", 5)
		want("activeDays", 5)
		want("differentDaily", 6)
		want("quick", 5)
		-- Ten returned to, the one who asked and the party's: not the one brought back.
		want("given", 12)
		want("people", 12)
		want("asked", 1)
		want("res", 1)
		want("rescues", 1)
		want("groups", 1)
		if (m.strangers or 0) ~= 0 then fail(scenario, "a request was counted as a passer-by buffed unasked") end
		if (m.cleanDays or 0) ~= 1 then fail(scenario, "the day six were returned reads " .. tostring(m.cleanDays) .. " clean days") end
		if st.when.first ~= first + 5 then fail(scenario, "Much Obliged is dated " .. tostring(st.when.first) .. ", not the day it was earned") end
		if st.when.streak and st.when.streak > first + 5 * DAY then fail(scenario, "the run of days is dated today") end
		local kept = 0
		for _ in pairs(st.capped) do kept = kept + 1 end
		if kept ~= 0 then fail(scenario, kept .. " days of old caps are kept in the saved file") end
		-- Counted once more today, whatever the ledger remembered.
		settled(api, "Friend 0", owed(), { reason = "owed" })
		want("returns", 11)
	end)
end

do
	local scenario = "achievements-module: an old save read again dates nothing today"
	local day = epochOf(2026, 5, 4)
	clocked(scenario, day, { before = function()
		local key = MannersAPI:Plain(UnitGUID("player")) .. ":" .. select(2, UnitClass("player"))
		MannersAchievementsDB = { characters = { [key] = { seeded = true, metrics = { returns = 12 },
			earned = { first = 1 }, when = { first = 12345 } } } }
	end }, function(ns, api, st)
		if st.earned.returns ~= 1 then fail(scenario, "SKIPPED -- twelve returns reach no goal") return end
		if st.when.first ~= 12345 then fail(scenario, "an old date was overwritten: " .. tostring(st.when.first)) end
		if st.when.returns ~= nil then fail(scenario, "a goal of no known day is dated " .. tostring(st.when.returns)) end
		local at, known = ns.Achievements.EarnedOn(st, ns.Achievements.BY_ID.returns, 1)
		if known or at ~= day then fail(scenario, "it reads as earned on a day nobody knows") end
	end)
end

do
	local scenario = "achievements-module: with no GUID to read, a character is told by its name"
	local withheld = false
	local realGuid, realRealm = UnitGUID, rawget(_G, "GetRealmName")
	local function people()
		local n = 0
		for _ in pairs(MannersAchievementsDB.characters) do n = n + 1 end
		return n
	end
	rawset(_G, "GetRealmName", function() return "Ravencrest" end)
	rawset(_G, "UnitGUID", function(unit)
		if unit == "player" and withheld then return Mock.SECRET end
		return realGuid(unit)
	end)
	clocked(scenario, epochOf(2026, 5, 4), {}, function(ns, api, st)
		local A = ns.Achievements
		settled(api, "Friend", owed(), { reason = "owed" })
		withheld = true
		if A.State() ~= st then fail(scenario, "the same character has a second record once the GUID is withheld") end
		Mock.playerName = { "Otto", "Oake" }
		local other = A.State()
		if other == st then fail(scenario, "another character shares the first one's record") end
		settled(api, "Friend", owed(), { reason = "owed" })
		if st.metrics.returns ~= 1 then fail(scenario, "another character's return was counted for the first") end
		withheld = false
		Mock.playerGUID = "Player-1-Otto"
		if A.State() ~= other then fail(scenario, "the record kept by name is lost once the GUID is read") end
		if people() ~= 2 then fail(scenario, people() .. " records for two characters") end
		Mock.playerName = nil
	end)
	rawset(_G, "UnitGUID", realGuid)
	rawset(_G, "GetRealmName", realRealm)
	Mock.playerGUID = nil
end

do
	local scenario = "achievements-module: a count repaints the page only while it is on screen, once a frame"
	Mock.reset()
	MannersAchievementsDB = nil
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		local real, painted = ns.RefreshOptionsDisplay, 0
		ns.RefreshOptionsDisplay = function(...) painted = painted + 1 return real(...) end
		ns.CloseOptions()
		settled(MannersAPI, "Friend 1", owed(), { reason = "owed" })
		Mock.runTimers(0)
		if painted ~= 0 then fail(scenario, "painted " .. painted .. " times with the window closed") end
		ns.OpenOptions("achievements", true)
		Mock.runTimers(0)
		painted = 0
		for i = 2, 6 do settled(MannersAPI, "Friend " .. i, owed(), { reason = "owed" }) end
		Mock.runTimers(0)
		if painted ~= 1 then fail(scenario, "five counts in a frame painted it " .. painted .. " times") end
		settled(MannersAPI, "Friend 7", owed(), { reason = "owed" })
		Mock.runTimers(0)
		if painted ~= 2 then fail(scenario, "the next count was not painted") end
	end
	Mock.reset()
end

do
	local scenario = "achievements-module: a hidden one sorts last by name, in any alphabet"
	Mock.reset()
	MannersAchievementsDB = nil
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		MannersAchievementsDB.characters = {}
		local A = ns.Achievements
		local real = A.DEFS[1].name
		A.DEFS[1].name = "\195\137lan de courtoisie"
		A.SetView("sort", "name")
		local list, secret = A.List(), false
		for _, def in ipairs(list) do
			if def.hidden then secret = true
			elseif secret then fail(scenario, def.name .. " comes after a hidden one") end
		end
		A.DEFS[1].name = real
		A.SetView("sort", "theme")
	end
	Mock.reset()
end

-- What a player sends with a bug report says where they stand.
do
	local scenario = "achievements-module: /manners debug says where this character stands"
	Mock.reset()
	MannersAchievementsDB = nil
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		local A = ns.Achievements
		local st = A.State()
		st.earned.first = 1
		local stand = A.Standing(st)
		Mock.printed = {}
		ns.addon:HandleSlash("debug")
		local want = ("achievements: %d of %d points, rank %d, 1 of %d goals, 1 of %d complete")
			:format(stand.points, stand.max, stand.rank, stand.allGoals, stand.listed)
		if stand.points < 1 or not table.concat(Mock.printed, "\n"):find(want, 1, true) then
			fail(scenario, "it does not say: " .. want)
		end
	end
	Mock.reset()
end

do
	local scenario = "achievements-module: it ships switched off"
	Mock.reset()
	for _, flavour in ipairs({ "", "_Camelot", "_Vanilla", "_TBC", "_Mists", "_Mainline" }) do
		local path = dir .. "/Modules/Achievements/Manners_Achievements" .. flavour .. ".toc"
		local file = io.open(path, "r")
		local text = file and file:read("*a") or ""
		if file then file:close() end
		if not text:find("## DefaultState: disabled\n", 1, true) then fail(scenario, path .. " does not say disabled") end
	end
end

-- The buff families a class has for others on this client, as the modules are
-- told them: Buffs.lua's own keys, and which are learned.
for _, case in ipairs({
	{ class = "PRIEST", want = "fortitude spirit shadow fearward" },
	{ class = "PRIEST", flavour = "mists", want = "fortitude fearward" },
	{ class = "PRIEST", flavour = "mainline", want = "fortitude" },
	{ class = "MAGE", want = "intellect" },
	{ class = "ROGUE", want = "" },
	-- Fire Shield, which Manners: Services has the imp cast, is not his own.
	{ class = "WARLOCK", want = "breath detectgroup", shield = true },
	-- And a warlock there has nothing for others at all.
	{ class = "WARLOCK", flavour = "mainline", want = "" },
}) do
	local scenario = ("achievements-module: the modules are told a class's buff families (%s%s)")
		:format(case.class, case.flavour and ", " .. case.flavour or "")
	Mock.reset()
	Mock.setFlavour(case.flavour or "camelot")
	Mock.class = case.class
	local ns = load(scenario, true)
	if ns then
		drive(scenario, ns)
		if case.shield then
			local list = ns.GetClassBuffs(case.class)
			list[#list + 1] = { key = "fireshield", ranks = {}, pet = true }
		end
		local keys, learned = MannersAPI:GiftFamilies()
		if table.concat(keys, " ") ~= case.want then fail(scenario, "told '" .. table.concat(keys, " ") .. "'") end
		for _, key in ipairs(keys) do
			if (learned[key] == true) ~= (ns.IsBuffKnown(ns.FindBuff(case.class, key)) == true) then
				fail(scenario, key .. " is told learned: " .. tostring(learned[key]))
			end
		end
		keys[1] = "changed"
		if MannersAPI:GiftFamilies()[1] == "changed" then fail(scenario, "the modules hold the core's own list") end
	end
end
Mock.reset()
