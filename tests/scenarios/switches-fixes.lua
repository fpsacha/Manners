-- Two switches asked for: "Don't thank anybody while I'm in a raid"
-- (prompt.thankNotInRaid, off; Favours.lua, Held) and "Say a line in chat when
-- I log in" (loginLine, on; Core.lua).
--
-- Every scenario name starts with "switches-fix:" so a mutation can name the
-- one that has to catch it.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive
local strangers, freshPrompt, primeAuras, favourFrom =
	H.strangers, H.freshPrompt, H.primeAuras, H.favourFrom

-- Three strangers on nameplates, and nobody else.
local PEOPLE = {
	nameplate1 = { "Anna", "Aim" },
	nameplate2 = { "Bo", "Brisk" },
	nameplate3 = { "Cy", "Cole" },
}

local TOUCHED = { "IsInInstance", "DoEmote", "IsInRaid", "IsInGroup" }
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

local function grouped(raid)
	rawset(_G, "IsInRaid", function() return raid end)
	rawset(_G, "IsInGroup", function() return true end)
end

do
	local scenario = "switches-fix: no thank in a raid with the raid switch on"
	with(scenario, function(ns)
		ns.db.profile.prompt.thankNotInRaid = true
		grouped(true)
		favour(ns, "nameplate1")
		Mock.runTimers(5)
		if thanked() ~= 0 then fail(scenario, "thanked " .. thanked() .. " times in a raid") end
	end)
end

do
	local scenario = "switches-fix: the raid switch leaves a party's thanks alone"
	with(scenario, function(ns)
		ns.db.profile.prompt.thankNotInRaid = true
		grouped(false)
		favour(ns, "nameplate1")
		Mock.runTimers(5)
		if thanked("nameplate1") ~= 1 then
			local log = ns.thankLog and ns.thankLog.skipped
			fail(scenario, "not thanked in a party: " .. tostring(log and log.why))
		end
	end)
end

do
	local scenario = "switches-fix: the raid switch is off in a new profile"
	with(scenario, function(ns)
		if ns.db.profile.prompt.thankNotInRaid ~= false then fail(scenario, "it is not off") end
		if ns.db.profile.loginLine ~= true then fail(scenario, "the login line is not on in a new profile") end
	end)
end

-- ------------------------------------------------ the login line
local function login(scenario, on)
	Mock.reset()
	-- Greeted on an earlier login: the first one has the greeting alone.
	Mock.sv.char = { welcomed = true }
	local ns = load(scenario)
	if not ns then return nil end
	ns.defaults.profile.loginLine = on
	Mock.printed = {}
	drive(scenario, ns)
	Mock.runTimers(3)
	local text = table.concat(Mock.printed or {}, "\n")
	Mock.reset()
	return text
end

do
	local scenario = "switches-fix: unticked, no line is said at login"
	local with_line = login(scenario, true)
	local without = login(scenario, false)
	if not (with_line and with_line:find("watching for buffs", 1, true)) then
		fail(scenario, "SKIPPED -- no login line with the switch on")
	elseif without and without:find("watching for buffs", 1, true) then
		fail(scenario, "the login line was said with the switch off: " .. without:sub(1, 200))
	end
end
