-- Round 10 of the bug hunt, area "thankpet": the thank's echo watch
-- (Favours.lua, ns.WatchThankEcho) and the companion's (Modules/Pets/
-- Companion.lua, Echo), both reading the game's echoes of your own emotes.
--
-- Every scenario name starts with "thankpet10-fix:" so a mutation can name the
-- one that has to catch it.

local dir, H = ...
local fail, load, pressButton = H.fail, H.load, H.pressButton

-- The thank-echo lines of the trail, as "who: text".
local function thankTrail(ns)
	local out = {}
	for _, t in ipairs(ns.addon.db.char.trail or {}) do
		if t.kind == "thank" and t.text:find("echoed", 1, true) then
			out[#out + 1] = tostring(t.who) .. ": " .. t.text
		end
	end
	return out
end

local function joined(lines) return table.concat(lines, " / ") end

-- ------------------------------------------------------------ the thank echo
do
	-- Two presses of Ask me before thanking, inside one round trip: two thanks,
	-- and each echo belongs to the thank it names.
	local scenario = "thankpet10-fix: two thanks close together each count their own echo"
	Mock.reset()
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		H.drive(scenario, ns)
		local me = UnitName("player")
		ns.WatchThankEcho("Anna")
		ns.WatchThankEcho("Bob")
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank Anna.", me)
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank Bob.", me)
		Mock.runTimers(3.5)
		local lines = thankTrail(ns)
		local anna, bob
		for _, l in ipairs(lines) do
			if l:find("^Anna: ") then anna = l end
			if l:find("^Bob: ") then bob = l end
		end
		if not (anna and anna:find("echoed 1 emote(s) of yours in 3 s, 1 naming them", 1, true)) then
			fail(scenario, "Anna's thank was not echoed once: " .. joined(lines))
		end
		if not (bob and bob:find("echoed 1 emote(s) of yours in 3 s, 1 naming them", 1, true)) then
			fail(scenario, "Bob's thank reads as more or less than one echo: " .. joined(lines))
		end
	end)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

do
	-- A stranger whose name begins with yours is not you.
	local scenario = "thankpet10-fix: a stranger whose name begins with yours is no echo of your thank"
	Mock.reset()
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		H.drive(scenario, ns)
		local me = UnitName("player")
		local other = me .. "imer"
		ns.WatchThankEcho("Bob")
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", other .. " waves.", other)
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank Bob.", me)
		Mock.runTimers(3.5)
		local lines = thankTrail(ns)
		if not joined(lines):find("echoed 1 emote(s) of yours in 3 s, 1 naming them", 1, true) then
			fail(scenario, "one thank went, and " .. other .. "'s wave counted too: " .. joined(lines))
		end
	end)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- ------------------------------------------------------------ the companion
local original = rawget(_G, "C_PetJournal")
local function install()
	rawset(_G, "C_PetJournal", {
		GetSummonedPetGUID = function() return "BattlePet-0-0001" end,
		GetPetInfoByPetID = function(guid)
			if guid ~= "BattlePet-0-0001" then return nil end
			return 1, nil, 1, 0, 0, 0, false, "Panda Cub", 132599
		end,
		GetNumPets = function() return 1, 1 end,
	})
end

local function companionEntry(ns)
	for _, e in ipairs(ns.BuildQueue() or {}) do
		if type(e) == "table" and e.name == "?pet:companion" then return e end
	end
	return nil
end

local function fight(seconds)
	Mock.frameEvent("PLAYER_REGEN_DISABLED")
	Mock.advance(seconds)
	Mock.frameEvent("PLAYER_REGEN_ENABLED")
	Mock.advance(4)
end

local random = math.random
local function withCompanion(scenario, fn)
	Mock.reset()
	-- A client with a pet journal, whatever client the run is for.
	Mock.setFlavour("camelot")
	Mock.class = "ROGUE"
	install()
	math.random = function(n) if n then return 1 end return 0.5 end
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		H.drive(scenario, ns)
		H.findOption(ns.optionsTable, "beastCompanion").set(nil, true)
		fight(50)
		if not companionEntry(ns) then fail(scenario, "SKIPPED -- no moment after a long fight") return end
		ns.Prompt:InvalidateMacro()
		ns.Prompt:Refresh()
		local macro = ns.Prompt:GetButton():GetAttribute("macrotext1")
		if not tostring(macro):find("^/targetexact Panda Cub\n") then
			fail(scenario, "SKIPPED -- the first press is not by the exact name: |" .. tostring(macro) .. "|")
			return
		end
		pressButton(ns)
		fn(ns, UnitName("player"))
	end)
	math.random = random
	rawset(_G, "C_PetJournal", original)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

do
	local scenario = "thankpet10-fix: a stranger whose name begins with yours is no echo of the companion emote"
	withCompanion(scenario, function(ns, me)
		local other = me .. "imer"
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", other .. " dances.", other)
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You praise Panda Cub.", me)
		if ns.Beast.Companion.aim.loose then
			fail(scenario, other .. "'s dance was read as your emote at nobody: the session went to /target")
		end
	end)
end

do
	local scenario = "thankpet10-fix: your own thank to somebody else is no echo of the companion emote"
	withCompanion(scenario, function(ns, me)
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank Anna.", me)
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You praise Panda Cub.", me)
		if ns.Beast.Companion.aim.loose then
			fail(scenario, "the thank to Anna was read as the companion emote at nobody: the session went to /target")
		end
	end)
end
