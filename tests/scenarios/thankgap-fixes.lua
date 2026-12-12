-- GitHub issue 124 (Discord, Dr Kief): a second buffer right behind the first
-- is held back by the ten-second gap between thanks; that thank now waits its
-- turn (Favours.lua, ThankFavour) instead of being dropped.
--
-- Every scenario name starts with "thankgap-fix:" so a mutation can name the
-- one that has to catch it.

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, primeAuras, favourFrom =
	H.strangers, H.freshPrompt, H.primeAuras, H.favourFrom

-- Three strangers on nameplates, and nobody else.
local PEOPLE = {
	nameplate1 = { "Anna", "Aim" },
	nameplate2 = { "Bo", "Brisk" },
	nameplate3 = { "Cy", "Cole" },
}

local TOUCHED = { "IsInInstance", "DoEmote" }
local original = {}
for _, name in ipairs(TOUCHED) do original[name] = rawget(_G, name) end

-- Every emote made, as { emote, target }.
local emotes = {}
local function record(emote, target) emotes[#emotes + 1] = { emote, target } end
local function outdoors() return false, "none" end

local function thanked(target)
	local n = 0
	for _, e in ipairs(emotes) do
		if target == nil or e[2] == target then n = n + 1 end
	end
	return n
end

local function guarded(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- The addon up outdoors with the thank on, the baseline of your own buffs
-- settled, and body(ns, me) run. Everything put back whether it finished or threw.
local function with(scenario, body)
	Mock.reset()
	Mock.nameplates = { "nameplate1", "nameplate2", "nameplate3" }
	emotes = {}
	rawset(_G, "IsInInstance", outdoors)
	rawset(_G, "DoEmote", record)
	local undo = strangers(PEOPLE)
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		ns.db.profile.prompt.thankEmote = true
		primeAuras(ns)
		if not ns.auraScan.primed then
			fail(scenario, "SKIPPED -- the baseline never settled")
			return
		end
		body(ns, UnitName("player"))
		guarded(scenario, ns)
	end)
	undo()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, original[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local nextId = 11000
local function favour(ns, unit)
	nextId = nextId + 1
	return favourFrom(ns, unit, 10938, nextId)
end

-- ------------------------------------------------ the second buffer
do
	local scenario = "thankgap-fix: turning Manners off cancels the retry"
	with(scenario, function(ns)
		favour(ns, "nameplate1")
		Mock.advance(1)
		favour(ns, "nameplate2")
		ns.db.profile.enabled = false
		Mock.runTimers(15)
		if thanked("nameplate2") ~= 0 then fail(scenario, "sent a thank while disabled") end
	end)
end

do
	local scenario = "thankgap-fix: a second buffer inside the gap is thanked once the gap is over"
	with(scenario, function(ns, me)
		favour(ns, "nameplate1")
		if thanked("nameplate1") ~= 1 then fail(scenario, "SKIPPED -- Anna was not thanked") return end
		Mock.advance(1)
		favour(ns, "nameplate2")
		if thanked("nameplate2") ~= 0 then fail(scenario, "SKIPPED -- Bo was thanked inside the gap") return end
		Mock.runTimers(15)
		if thanked("nameplate2") ~= 1 then
			fail(scenario, "Bo was thanked " .. thanked("nameplate2") .. " times after the gap, not once")
		end
		if thanked("nameplate1") ~= 1 then fail(scenario, "Anna was thanked again") end
	end)
end

do
	-- Anna is thanked; Bo is held by the gap and asked again at 10.5 s; Cy is
	-- thanked at 10.2 s, so the gap shuts Bo out a second time. That is the one
	-- retry: Bo is not asked a third time, forever, behind every thank that follows.
	local scenario = "thankgap-fix: a thank held by the gap is asked again once, not over and over"
	with(scenario, function(ns, me)
		favour(ns, "nameplate1")
		Mock.advance(1)
		favour(ns, "nameplate2")
		Mock.runTimers(9.2)
		favour(ns, "nameplate3")
		if thanked("nameplate3") ~= 1 then fail(scenario, "SKIPPED -- Cy was not thanked at 10.2 s") return end
		Mock.runTimers(0.4)
		Mock.runTimers(40)
		if thanked("nameplate2") ~= 0 then fail(scenario, "Bo was asked again after the retry, and thanked " .. thanked("nameplate2") .. " times") end
	end)
end

do
	local scenario = "thankgap-fix: a thank held by the gap is not made after the thank switch went off"
	with(scenario, function(ns, me)
		favour(ns, "nameplate1")
		Mock.advance(1)
		favour(ns, "nameplate2")
		ns.db.profile.prompt.thankEmote = false
		Mock.runTimers(15)
		if thanked("nameplate2") ~= 0 then fail(scenario, "Bo was thanked with the switch off") end
	end)
end
