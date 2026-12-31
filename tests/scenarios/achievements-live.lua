-- The achievements from the real press, aura, emote and addon message, every
-- folder loaded: a passer-by buffed who buffs back, and a rogue, with nothing
-- of his own to give, who asks, is buffed and says thank you.
--
-- Every scenario name starts with "achievements-live:" so the mutations in
-- tests/mutations/achievements-live.py can name the one that has to catch them.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, primeAuras, favourFrom = H.strangers, H.freshPrompt, H.primeAuras, H.favourFrom

local clock = dofile(dir .. "/tests/achievements_clock.lua")(H)

local P = "achievements-live: "

local TOUCHED = { "IsInInstance", "DoEmote", "IsResting", "UnitAffectingCombat", "UnitInRange", "UnitIsVisible", "GetRealZoneText",
	"UnitInParty" }
local original = {}
for _, name in ipairs(TOUCHED) do original[name] = rawget(_G, name) end

-- One session as `class` outdoors and at peace, with Anna Aim, a priest, on a
-- nameplate, every favour thanked with an emote. body(ns, anna, st); `before`
-- runs on the reset mock.
local function with(scenario, class, body, before)
	Mock.reset()
	MannersAchievementsDB = nil
	Mock.class, Mock.unitClass = class, "PRIEST"
	Mock.groupSize = 0
	Mock.nameplates = { "nameplate1" }
	Mock.held, Mock.playerHeld = {}, {}
	if before then before() end
	rawset(_G, "IsInInstance", function() return false, "none" end)
	rawset(_G, "IsResting", function() return false end)
	rawset(_G, "UnitAffectingCombat", function() return false end)
	rawset(_G, "UnitInRange", function() return true, true end)
	rawset(_G, "UnitIsVisible", function() return true end)
	rawset(_G, "DoEmote", function() end)
	rawset(_G, "GetRealZoneText", function() return "Westfall" end)
	local undo = strangers({ nameplate1 = { "Anna", "Aim" } })
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		local db = ns.db.profile
		db.sources.strangers, db.sources.owed, db.prompt.thankEmote = true, true, true
		primeAuras(ns)
		if not ns.auraScan.primed then
			fail(scenario, "SKIPPED -- the baseline never settled")
			return
		end
		Mock.runTimers(0)
		MannersAchievementsDB.characters = {}
		body(ns, ns.UnitFullName("nameplate1"), ns.Achievements.State())
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	undo()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, original[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- Anna's Fortitude as this client has it: its best rank, one spell on Mists and
-- retail.
local function Fortitude(ns)
	return ns.FindBuff("PRIEST", "fortitude").ranks[1]
end

local function wants(scenario, st, counts)
	for metric, value in pairs(counts) do
		if (st.metrics[metric] or 0) ~= value then
			fail(scenario, ("%s reads %s, not %d"):format(metric, tostring(st.metrics[metric]), value))
		end
	end
end

do
	local scenario = P .. "a passer-by buffed first buffs you back, is thanked, and minds her manners too"
	with(scenario, "MAGE", function(ns, anna, st)
		local intellect = ns.FindBuff("MAGE", "intellect")
		local entry = H.inQueue(ns)[anna]
		if not (entry and entry.buff == intellect and H.pressAndSend(ns, entry, ns.BuffInfo(intellect).topRank or intellect.ranks[1])) then
			fail(scenario, "SKIPPED -- Anna was not offered and buffed")
			return
		end
		wants(scenario, st, { strangers = 1, given = 1, people = 1, firstlight = 1, gifts = 1, calling = 1, zones = 1,
			activeDays = 1, widest = 1, groups = 0, returns = 0 })
		Mock.advance(20)
		favourFrom(ns, "nameplate1", Fortitude(ns), 7201)
		wants(scenario, st, { received = 1, twoway = 1, liked = 1, answered = 1, thanks = 1, thankDays = 1, returns = 0 })
		-- Under the name this client gives her: no surname but on Forever.
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "Anna thanks you.", anna)
		wants(scenario, st, { echoes = 1, kindred = 0 })
		ns.addon:CHAT_MSG_ADDON("CHAT_MSG_ADDON", "Manners", "B1:" .. Fortitude(ns), "WHISPER", anna, "", 0, 0, "", 0)
		wants(scenario, st, { kindred = 1 })
		if st.earned.kindred ~= 1 or st.earned.kind ~= 1 or st.earned.twoway ~= 1 then
			fail(scenario, "the goals they reach are not reached")
		end
	end)
end

do
	local scenario = P .. "a real press moves the week, the pinned goals and the banner"
	with(scenario, "MAGE", function(ns, anna, st)
		local A = ns.Achievements
		local db = A.Database()
		db.notification = "banner"
		A.TogglePin(A.BY_ID.strangers)
		A.ShowStrip(true)
		A.Week(st)
		st.thisWeek.ids, st.thisWeek.seen = { "strangers", "given", "gooddays" }, {}
		local intellect = ns.FindBuff("MAGE", "intellect")
		local entry = H.inQueue(ns)[anna]
		if not (entry and entry.buff == intellect and H.pressAndSend(ns, entry, ns.BuffInfo(intellect).topRank or intellect.ranks[1])) then
			fail(scenario, "SKIPPED -- Anna was not offered and buffed")
			return
		end
		Mock.runTimers(3)
		for i, goal in ipairs(A.Week(st).goals) do
			if goal.n ~= 1 then fail(scenario, ("goal %d of the week, %s, reads %d"):format(i, goal.id, goal.n)) end
		end
		local line = A.StripPlace.frame().lines[1]
		if not (line and line:IsVisible() and line.count:GetText() == "1 of 25") then
			fail(scenario, "the pinned goal reads " .. tostring(line and line.count:GetText()))
		end
		local banner = A.BannerPlace.frame()
		if not banner:IsShown() or banner.title:GetText() ~= A.BY_ID.kind.name then
			fail(scenario, "the banner says " .. tostring(banner.title:GetText()))
		end
	end)
end

do
	-- Two minutes later nothing was given back to Anna: for a warrior's shout, which
	-- reaches the party alone, she was never there; in the party she was.
	local scenario = P .. "a passer-by a shout never reaches spoils no clean day, and a party member does"
	for _, together in ipairs({ false, true }) do
		with(scenario, "WARRIOR", function(ns, anna, st)
			if together then Mock.groupSize = 2 end
			rawset(_G, "UnitInParty", function(unit) return together and unit == "nameplate1" end)
			for i = 1, 3 do
				MannersAPI:Fire("Favour.Settled", "Friend " .. i, { at = GetTime(), class = "MAGE" }, { reason = "owed", inGroup = true })
			end
			favourFrom(ns, "nameplate1", Fortitude(ns), 7401)
			if not ns.owed[anna] then fail(scenario, "SKIPPED -- Anna is owed nothing") end
			-- The debt's own time, and past it.
			Mock.advance(200)
			ns.addon:Tick()
			if ns.owed[anna] then fail(scenario, "SKIPPED -- Anna is still owed") end
			local expired = st.score and st.score.expired
			if expired ~= (together and 1 or 0) then
				fail(scenario, (together and "in the party" or "passing by") .. ", what ran out reads " .. tostring(expired))
			end
		end, clock.learnAll)
	end
end

-- And with People who buff me off, which owes nobody and thanks them all the same.
for _, owed in ipairs({ true, false }) do
	local scenario = P .. "a rogue asks, is buffed and says thank you" .. (owed and "" or ", with nothing to be owed")
	with(scenario, "ROGUE", function(ns, anna, st)
		ns.db.profile.sources.owed = owed
		ns.db.profile.sources.ask = true
		ns.Ask.ARRIVE_SECONDS = 0
		ns.Prompt:InvalidateMacro()
		ns.addon:Tick()
		local now = ns.Prompt.state.current
		if not (now and now.ask and now.name == anna) then
			fail(scenario, "SKIPPED -- the prompt does not ask Anna")
			return
		end
		H.pressButton(ns)
		Mock.advance(20)
		wants(scenario, st, { please = 0, received = 0 })
		favourFrom(ns, "nameplate1", Fortitude(ns), 7301)
		wants(scenario, st, { received = 1, givers = 1, thanks = 1, liked = 1, answered = 1, please = 1, calling = 1,
			activeDays = 1, given = 0 })
		if st.earned.please ~= 1 then fail(scenario, "Please and Thank You is not reached") end
	end)
end
