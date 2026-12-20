-- Round 11 of the bug hunt, area "thank": the thank's echo watch and
-- ns.ThankedOutside (Favours.lua), which read the game's echoes of your own
-- emotes (GitHub issue 112, "double thanked").
--
-- Every scenario name starts with "thank11-fix:" so a mutation can name the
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
-- settled, and body(ns, me) run. `setup`, if given, changes the mock before it
-- loads. Everything put back whether it finished or threw.
local function with(scenario, body, setup)
	Mock.reset()
	if setup then setup() end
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

-- Power Word: Fortitude from `unit`, the best rank this client has.
local nextId = 11000
local function favour(ns, unit)
	nextId = nextId + 1
	return favourFrom(ns, unit, ns.FindBuff("PRIEST", "fortitude").ranks[1], nextId)
end

for _, case in ipairs({
	{ "camelot", "Anna Aim", "Anna Bell" },
	{ "camelot", "Anna Aim", "Beth Anna" },
	{ "vanilla", "Anna-Aim", "Anna-Bell" },
}) do
	local scenario = "thank11-fix: an explicit namesake does not suppress " .. case[2]
	with(scenario, function(ns, me)
		local giver, other = case[2], case[3]
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank " .. other .. ".", me)
		favour(ns, "nameplate1")
		if thanked("nameplate1") ~= 1 then fail(scenario, "the other player's thank suppressed the giver") end
		ns.WatchThankEcho(other)
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank " .. other .. ".", me)
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank " .. giver .. ".", me)
		Mock.runTimers(3.5)
		local named = 0
		for _, t in ipairs(ns.addon.db.char.trail or {}) do
			if t.kind == "thank" and (t.who == giver or t.who == other)
				and t.text:find("echoed 1 emote(s) of yours in 3 s, 1 naming them", 1, true) then named = named + 1 end
		end

		do
			local scenario = "thank11-fix: another player on a different realm is not your emote"
			with(scenario, function(ns)
				Mock.setFlavour("vanilla")
				Mock.crossRealm = true
				local name = "Anna-Aim"
				Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank " .. name .. ".", "Mort-Away", "Common",
					"", "", "", "", 0, 0, 0, "Player-1-other")
				if ns.ThankedOutside(name, GetTime()) then
					fail(scenario, "Mort-Away was counted as Mort-Home's emote")
				end
			end, function()
				Mock.setFlavour("vanilla")
				Mock.crossRealm = true
				Mock.playerName = { "Mort", "Home" }
			end)
		end
		if named ~= 2 then fail(scenario, "the two full names did not get one echo each") end
	end, function()
		Mock.setFlavour(case[1])
		Mock.crossRealm = true
	end)
end

-- ------------------------------------------------ an outside thank in a watch
do
	-- Manners thanks Anna (her watch open three seconds); Bo buffs a second
	-- later and is skipped for the ten-second gap, and something besides
	-- Manners thanks him inside Anna's watch. That thank still counts: Bo's
	-- next buff is not thanked again.
	local scenario = "thank11-fix: an outside thank inside Manners' watch still counts"
	with(scenario, function(ns, me)
		favour(ns, "nameplate1")
		if thanked("nameplate1") ~= 1 then
			fail(scenario, "SKIPPED -- Anna was not thanked")
			return
		end
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank Anna.", me)
		Mock.advance(1)
		favour(ns, "nameplate2")
		if thanked("nameplate2") ~= 0 then
			fail(scenario, "SKIPPED -- Bo was thanked inside the ten-second gap")
			return
		end
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank Bo.", me)
		Mock.runTimers(3.5)
		Mock.advance(16)
		favour(ns, "nameplate2")
		if thanked("nameplate2") ~= 0 then
			fail(scenario, "Bo, thanked outside Manners 20 s ago (during Anna's watch), was thanked again")
		end
	end)
end

-- ------------------------------------------------ a name inside another
do
	-- An emote of yours at Annabelle is no emote at Anna.
	local scenario = "thank11-fix: an emote at a longer name is no thank to the shorter one"
	with(scenario, function(ns, me)
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You wave at Annabelle.", me)
		Mock.advance(2)
		favour(ns, "nameplate1")
		if thanked("nameplate1") ~= 1 then
			local log = ns.thankLog and ns.thankLog.skipped
			fail(scenario, "Anna not thanked after an emote at Annabelle; skipped why: "
				.. tostring(log and log.why))
		end
	end)
end

do
	-- Two thanks open at once, Anna's and Annabelle's: each echo is its own
	-- person's, and nobody reads as thanked twice.
	local scenario = "thank11-fix: an echo for Annabelle is not counted on Anna's thank"
	with(scenario, function(ns, me)
		Mock.printed = {}
		ns.WatchThankEcho("Anna-Realm")
		ns.WatchThankEcho("Annabelle-Realm")
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank Anna.", me)
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank Annabelle.", me)
		Mock.runTimers(3.5)
		local text = table.concat(Mock.printed, "\n")
		if text:find("was thanked twice", 1, true) then
			fail(scenario, "one thank each, and: " .. text)
		end
		local lines = {}
		for _, t in ipairs(ns.addon.db.char.trail or {}) do
			if t.kind == "thank" and t.who == "Annabelle-Realm" then lines[#lines + 1] = t.text end
		end
		if not table.concat(lines, " / "):find("echoed 1 emote(s) of yours in 3 s, 1 naming them", 1, true) then
			fail(scenario, "Annabelle's echo was not hers: " .. table.concat(lines, " / "))
		end
	end)
end

-- --------------------------------------------- somebody thanks you back
do
	-- You thank Anna; a passer-by thanks you, Anna waves, and then Anna thanks
	-- you back. Only the last is a word back, counted once, and an answer two
	-- minutes late is none.
	local scenario = "thank11-fix: a thank-you answered with a thank is told to the modules once"
	with(scenario, function(ns)
		local heard = {}
		MannersAPI:RegisterCallback("Thanked.Echo", function(_, name) heard[#heard + 1] = tostring(name) end)
		favour(ns, "nameplate1")
		if thanked("nameplate1") ~= 1 then
			fail(scenario, "SKIPPED -- Anna was not thanked")
			return
		end
		-- As this client names them: a surname on Forever alone.
		local anna, bo, cy = ns.UnitFullName("nameplate1"), ns.UnitFullName("nameplate2"), ns.UnitFullName("nameplate3")
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "Cy thanks you.", cy)
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "Anna waves at you.", anna)
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "Anna thanks Cy.", anna)
		if #heard ~= 0 then fail(scenario, "told without a word back: " .. table.concat(heard, ", ")) end
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "Anna dankt Euch.", "Anna")
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "Anna thanks you.", anna)
		if table.concat(heard, ", ") ~= anna then
			fail(scenario, "Anna's thank back was told as: " .. table.concat(heard, ", "))
		end
		Mock.advance(400)
		favour(ns, "nameplate2")
		if thanked("nameplate2") ~= 1 then
			fail(scenario, "SKIPPED -- Bo was not thanked")
			return
		end
		Mock.advance(121)
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "Bo thanks you.", bo)
		if #heard ~= 1 then fail(scenario, "an answer two minutes late was told") end
	end)
end

-- Where a second name is a realm, somebody from another one is filed with it,
-- and the emote may name her with it or without: hers either way, and nobody
-- else's.
for _, sender in ipairs({ "Anna-Aim", "Anna" }) do
	local scenario = "thank11-fix: a thank back from another realm is theirs, sent as " .. sender
	with(scenario, function(ns)
		local heard = {}
		MannersAPI:RegisterCallback("Thanked.Echo", function(_, name) heard[#heard + 1] = tostring(name) end)
		favour(ns, "nameplate1")
		if thanked("nameplate1") ~= 1 then
			fail(scenario, "SKIPPED -- Anna was not thanked")
			return
		end
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "Annabelle thanks you.", "Annabelle-Aim")
		if #heard ~= 0 then fail(scenario, "Annabelle's was taken for hers") end
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "Anna thanks you.", sender)
		if table.concat(heard, ", ") ~= "Anna-Aim" then
			fail(scenario, "told as: " .. table.concat(heard, ", "))
		end
	end, function()
		Mock.setFlavour("vanilla")
		Mock.crossRealm = true
	end)
end
