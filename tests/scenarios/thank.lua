-- "Thank them with an emote": a favour answered with
-- C_ChatInfo.PerformEmote at the giver -- DoEmote where the client
-- has only that -- whether or not the prompt could return it, and every reason
-- it is not: off, a fight, an instance, chat held back, a token that no longer
-- holds them, the two throttles, an emote call that is missing or throws, and
-- one the game answers was restricted. A class with nothing to give, and
-- People who buff me off, are tests/scenarios/thank-everyone.lua's.
--
-- Every scenario name starts with "thank:" so the mutations in
-- tests/mutations/thank.py can name the one that has to catch them.

local dir, H = ...
local fail, load = H.fail, H.load
local full = H.full
local strangers, freshPrompt, primeAuras, favourFrom =
	H.strangers, H.freshPrompt, H.primeAuras, H.favourFrom

-- Power Word: Fortitude: one spell without ranks on Mists and retail.
local function fortitude()
	return (Mock.flavour == "mists" or Mock.flavour == "mainline") and 21562 or 10938
end

-- Three strangers on nameplates, and nobody else.
local PEOPLE = {
	nameplate1 = { "Anna", "Aim" },
	nameplate2 = { "Bo", "Brisk" },
	nameplate3 = { "Cy", "Cole" },
}

-- Globals the scenarios replace, put back after each: Mock.reset owns none of
-- them, and several are read through the mock's own fallback when absent.
local TOUCHED = { "IsInInstance", "DoEmote", "C_ChatInfo", "C_InstanceEncounter",
	"IsEncounterInProgress", "C_RestrictedActions", "Enum", "UnitGUID", "UnitName",
	"UnitPowerMax", "IsSpellKnown", "IsPlayerSpell", "issecretvalue" }
local original = {}
for _, name in ipairs(TOUCHED) do original[name] = rawget(_G, name) end

-- Every emote made, as { emote, target }.
local emotes = {}
local function record(emote, target) emotes[#emotes + 1] = { emote, target } end

-- Outdoors and able to emote, unless the scenario says otherwise.
local function outdoors() return false, "none" end

local function said() return table.concat(Mock.printed, "\n") end

local function guarded(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- One scenario: `globals` in place over the outdoor defaults, the addon up with
-- the emote on (unless opts.off), the baseline of your own buffs settled, and
-- body(ns) run. Everything put back whether it finished or threw.
local function with(scenario, opts, body)
	Mock.reset()
	Mock.nameplates = { "nameplate1", "nameplate2", "nameplate3" }
	if opts.flavour then Mock.setFlavour(opts.flavour) end
	if opts.class then Mock.class = opts.class end
	if opts.groupSize then Mock.groupSize = opts.groupSize end
	if opts.unitClass then Mock.unitClass = opts.unitClass end
	emotes = {}
	rawset(_G, "IsInInstance", outdoors)
	rawset(_G, "DoEmote", record)
	for name, value in pairs(opts.globals or {}) do
		if value == false then rawset(_G, name, nil) else rawset(_G, name, value) end
	end
	local undo = strangers(opts.people or PEOPLE)
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		if opts.before then opts.before(ns) end
		freshPrompt(ns, scenario)
		if not opts.off then ns.db.profile.prompt.thankEmote = true end
		primeAuras(ns)
		if not ns.auraScan.primed then
			fail(scenario, "SKIPPED -- the baseline never settled")
			return
		end
		body(ns)
		guarded(scenario, ns)
	end)
	undo()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, original[name]) end
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- A buff landing from `unit`, under an instance id never used before, so each
-- is a favour of its own. Hands back what was said about it. In a fight,
-- favourFrom makes the walk the event left for the tick (ns.FlushOwnScan).
local nextId = 6000
local function favour(ns, unit, spell)
	nextId = nextId + 1
	return favourFrom(ns, unit, spell or fortitude(), nextId)
end

-- The favour from `unit` was noticed at all, or the scenario proves nothing.
-- The "buffed you" line, or the favour filed: inside a raid the line is not
-- said (Favours.lua, QuietHere), and the filing is what it would report.
local function noticed(scenario, ns, unit, text)
	local name = ns.UnitFullName(unit)
	local said = name and text:find(name, 1, true) and text:find("buffed you", 1, true)
	if not (said or (name and ns.owed[name])) then
		fail(scenario, "SKIPPED -- the favour from " .. unit .. " was not noticed: " .. text)
		return false
	end
	return true
end

local function thanked(target)
	local n = 0
	for _, e in ipairs(emotes) do
		if target == nil or e[2] == target then n = n + 1 end
	end
	return n
end

-- ------------------------------------------------------------------ on / off
do
	local scenario = "thank: off by default, and off makes no emote"
	with(scenario, { off = true }, function(ns)
		if ns.db.profile.prompt.thankEmote ~= false then
			fail(scenario, "the emote is not off in a new profile: "
				.. tostring(ns.db.profile.prompt.thankEmote))
		end
		if noticed(scenario, ns, "nameplate1", favour(ns, "nameplate1")) and #emotes > 0 then
			fail(scenario, "an emote was made with the setting off")
		end
		Mock.printed = {}
		ns.addon:HandleSlash("debug")
		if not said():find("thank with an emote: |cffff0000off", 1, true) then
			fail(scenario, "/manners debug does not say the emote is off: " .. said())
		end
	end)
end

do
	local scenario = "thank: a favour is thanked at the token it came from"
	with(scenario, {}, function(ns)
		local text = favour(ns, "nameplate2")
		if not noticed(scenario, ns, "nameplate2", text) then return end
		if #emotes ~= 1 then
			fail(scenario, ("%d emotes for one favour"):format(#emotes))
			return
		end
		if emotes[1][1] ~= "THANK" then
			fail(scenario, "the emote made was " .. tostring(emotes[1][1]))
		end
		if emotes[1][2] ~= "nameplate2" then
			fail(scenario, "the emote went to " .. tostring(emotes[1][2])
				.. ", not the token the buff came from")
		end
		local bo = ns.UnitFullName("nameplate2")
		local log = ns.thankLog and ns.thankLog.thanked
		if not (log and log.name == bo) then
			fail(scenario, "the thank was not written down for /manners debug")
		end
		Mock.advance(7)
		Mock.printed = {}
		ns.addon:HandleSlash("debug")
		if not said():find("thank with an emote: |cff00ff00on", 1, true) then
			fail(scenario, "/manners debug does not say the emote is on: " .. said())
		end
		if not said():find("last thanked: |cffffffff" .. bo
			.. "|r, 7s ago (the game has not said whether it went out)", 1, true) then
			fail(scenario, "/manners debug does not name the last thank: " .. said())
		end
	end)
end

-- ------------------------------------------------------------------ combat
-- In a fight it would be noise, and the favour is not saved up for later.
do
	local scenario = "thank: not in a fight, and not afterwards either"
	-- Classic Era: a client that hides what you wear in a fight shows it only once the fight is over (third-favours.lua).
	with(scenario, { flavour = "vanilla" }, function(ns)
		Mock.inCombat = true
		local text = favour(ns, "nameplate1")
		if not noticed(scenario, ns, "nameplate1", text) then return end
		if #emotes > 0 then fail(scenario, "an emote was made in a fight") end
		local log = ns.thankLog and ns.thankLog.skipped
		if not (log and log.why == "in a fight") then
			fail(scenario, "the skip was not written down with its reason")
		end
		Mock.inCombat = false
		Mock.advance(3)
		ns.addon:PLAYER_REGEN_ENABLED()
		ns.addon:UNIT_AURA(nil, "player")
		ns.addon:Tick()
		if #emotes > 0 then fail(scenario, "the favour from the fight was thanked after it") end
		-- Nor did the skip hold anybody back: the next favour is thanked.
		favour(ns, "nameplate2")
		if thanked("nameplate2") ~= 1 then
			fail(scenario, "a favour after the fight was not thanked")
		end
		Mock.printed = {}
		ns.addon:HandleSlash("debug")
		if not said():find("last not thanked: |cffffffff" .. ns.UnitFullName("nameplate1")
			.. "|r, 3s ago (in a fight)", 1, true) then
			fail(scenario, "/manners debug does not name the last skip: " .. said())
		end
	end)
end

-- ------------------------------------------------------------------ instances
-- Chat from addon code is held back in an encounter, and which instances do it
-- when is not known, so none of them; nor anywhere the client will not say.
for _, case in ipairs({
	{ label = "a dungeon", fn = function() return true, "party" end },
	{ label = "a raid", fn = function() return true, "raid" end },
	{ label = "a battleground", fn = function() return true, "pvp" end },
	{ label = "no IsInInstance", fn = false },
	{ label = "IsInInstance throws", fn = function() error("no") end },
	{ label = "IsInInstance a secret", fn = function() return Mock.SECRET, "party" end },
	{ label = "outdoors", fn = outdoors, thanks = true },
}) do
	local scenario = "thank: not in an instance (" .. case.label .. ")"
	with(scenario, { globals = { IsInInstance = case.fn } }, function(ns)
		if not noticed(scenario, ns, "nameplate1", favour(ns, "nameplate1")) then return end
		if case.thanks and #emotes ~= 1 then
			fail(scenario, "a favour outdoors was not thanked")
		elseif not case.thanks and #emotes > 0 then
			fail(scenario, "an emote was made in " .. case.label)
		end
	end)
end

-- ------------------------------------------------------------------ chat held
-- The checks other addons on this client make before they chat, and an
-- encounter outdoors.
local CHAT_TYPE = 7
local function restriction(state)
	return {
		C_RestrictedActions = { GetAddOnRestrictionState = function(kind)
			return kind == CHAT_TYPE and state or 0
		end },
		Enum = {
			PowerType = { Mana = 0 },
			SecrecyLevel = { NeverSecret = 0 },
			AddOnRestrictionState = { Inactive = 0, Active = 1, Activating = 2 },
			AddOnRestrictionType = { Map = 1, Combat = 2, Chat = CHAT_TYPE },
		},
	}
end
for _, case in ipairs({
	{ label = "messaging lockdown", globals = {
		C_ChatInfo = { InChatMessagingLockdown = function() return true end } } },
	{ label = "lockdown unreadable", globals = {
		C_ChatInfo = { InChatMessagingLockdown = function() error("no") end } } },
	{ label = "no lockdown", thanks = true, globals = {
		C_ChatInfo = { InChatMessagingLockdown = function() return false end } } },
	{ label = "a chat API without the lockdown", thanks = true, globals = {
		C_ChatInfo = {} } },
	{ label = "an encounter", globals = {
		C_InstanceEncounter = { IsEncounterInProgress = function() return true end } } },
	{ label = "an encounter, old API", globals = {
		IsEncounterInProgress = function() return true end } },
	{ label = "no encounter", thanks = true, globals = {
		C_InstanceEncounter = { IsEncounterInProgress = function() return false end },
		IsEncounterInProgress = function() return false end } },
	{ label = "chat restriction active", globals = restriction(1) },
	{ label = "chat restriction activating", globals = restriction(2) },
	{ label = "chat restriction inactive", thanks = true, globals = restriction(0) },
	-- Another restriction active says nothing about chat, and a client that
	-- has no Chat kind, or no way to ask, is not held on its account.
	{ label = "no Chat restriction kind", thanks = true, globals = {
		C_RestrictedActions = { GetAddOnRestrictionState = function() return 1 end } } },
	{ label = "no restriction state call", thanks = true, globals = {
		C_RestrictedActions = {}, Enum = restriction(1).Enum } },
}) do
	local scenario = "thank: not while chat is held back (" .. case.label .. ")"
	with(scenario, { globals = case.globals }, function(ns)
		if not noticed(scenario, ns, "nameplate1", favour(ns, "nameplate1")) then return end
		if case.thanks and #emotes ~= 1 then
			fail(scenario, "a favour was not thanked with nothing holding chat back")
		elseif not case.thanks and #emotes > 0 then
			fail(scenario, "an emote was made with " .. case.label)
		end
	end)
end

-- ------------------------------------------------------------------ the token
-- The favour is filed against whoever held the token when the buff was read;
-- by the time it is filed the token may mean somebody else, or nobody. A
-- refused first reading defers the filing to the next scan, which is where the
-- token is changed.
for _, case in ipairs({
	{ label = "still theirs", thanks = true },
	{ label = "handed to somebody else", change = function()
		Mock.unitNames.nameplate1 = { "Dee", "Dunn" }
	end },
	{ label = "gone", change = function() Mock.unitNames.nameplate1 = nil end },
	{ label = "existence a secret", change = function()
		local real = UnitExists
		UnitExists = function(unit)
			if unit == "nameplate1" then return Mock.SECRET end
			return real(unit)
		end
	end },
	{ label = "name a secret", change = function()
		local real = UnitName
		rawset(_G, "UnitName", function(unit)
			if unit == "nameplate1" then return Mock.SECRET, Mock.SECRET end
			return real(unit)
		end)
	end },
	{ label = "somebody else by the same name", change = function()
		local real = UnitGUID
		rawset(_G, "UnitGUID", function(unit)
			if unit == "nameplate1" then return "Player-9-somebodyelse" end
			return real(unit)
		end)
	end },
}) do
	local scenario = "thank: only at a token that still holds them (" .. case.label .. ")"
	with(scenario, { people = {
		nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Bo", "Brisk" },
	} }, function(ns)
		local anna = ns.UnitFullName("nameplate1")
		Mock.printed = {}
		Mock.auraHidden = { [1] = true }
		Mock.extraAura, Mock.extraAuraSpell, Mock.extraAuraSource = 6900, fortitude(), "nameplate1"
		ns.addon:UNIT_AURA(nil, "player")
		if ns.auraScan.doubt == nil or ns.owed[anna] then
			fail(scenario, "SKIPPED -- the first reading was believed")
			return
		end
		if case.change then case.change() end
		Mock.auraHidden = nil
		Mock.advance(0.5)
		ns.addon:UNIT_AURA(nil, "player")
		if not ns.owed[anna] then
			fail(scenario, "SKIPPED -- the deferred favour was not filed: " .. said())
			return
		end
		if case.thanks then
			if thanked("nameplate1") ~= 1 then
				fail(scenario, "a token still holding them was not thanked")
			end
		elseif #emotes > 0 then
			fail(scenario, "an emote went to a token " .. case.label)
		end
	end)
	-- UnitExists is the strangers() stand-in, which its undo puts back.
end

-- ------------------------------------------------------------------ throttles
do
	local scenario = "thank: once per person in five minutes"
	with(scenario, {}, function(ns)
		favour(ns, "nameplate1")
		if thanked("nameplate1") ~= 1 then
			fail(scenario, "SKIPPED -- the first favour was not thanked")
			return
		end
		-- Bo in between, well clear of the gap: thanking him must not forget Anna.
		Mock.advance(20)
		favour(ns, "nameplate2")
		if thanked("nameplate2") ~= 1 then
			fail(scenario, "somebody else's favour twenty seconds later was not thanked")
		end
		Mock.advance(40)
		local text = favour(ns, "nameplate1")
		if not noticed(scenario, ns, "nameplate1", text) then return end
		if thanked("nameplate1") ~= 1 then
			fail(scenario, "the same person was thanked twice in a minute")
		end
		local log = ns.thankLog and ns.thankLog.skipped
		if not (log and log.why == "you thanked them not long ago") then
			fail(scenario, "the per-person skip was not written down")
		end
		Mock.advance(250)
		favour(ns, "nameplate1")
		if thanked("nameplate1") ~= 2 then
			fail(scenario, "the same person was not thanked again after five minutes")
		end
	end)
end

do
	local scenario = "thank: one emote in ten seconds for anybody"
	with(scenario, {}, function(ns)
		favour(ns, "nameplate1")
		Mock.advance(3)
		local text = favour(ns, "nameplate2")
		if not noticed(scenario, ns, "nameplate2", text) then return end
		if thanked("nameplate1") ~= 1 then
			fail(scenario, "SKIPPED -- the first favour was not thanked")
			return
		end
		if thanked("nameplate2") ~= 0 then
			fail(scenario, "two people were thanked three seconds apart")
		end
		local log = ns.thankLog and ns.thankLog.skipped
		if not (log and log.why == "thanked somebody a moment ago") then
			fail(scenario, "the gap's skip was not written down")
		end
		Mock.advance(8)
		favour(ns, "nameplate3")
		if thanked("nameplate3") ~= 1 then
			fail(scenario, "a favour eleven seconds after the last thank was not thanked")
		end
		-- The one passed over was never thanked, so the next of his is.
		Mock.advance(15)
		favour(ns, "nameplate2")
		if thanked("nameplate2") ~= 1 then
			fail(scenario, "a favour passed over by the gap held that person back")
		end
	end)
end

-- ------------------------------------------------------------------ not on the prompt
-- The /thank answers being buffed, not the debt: a favour nothing you cast
-- could return, and one only your own party can be reached with, are thanked
-- like any other. Neither used to be, while the thank rode on the debt.
do
	local scenario = "thank: a favour nothing you cast is any use for is thanked all the same"
	with(scenario, {
		unitClass = "WARRIOR",
		globals = { UnitPowerMax = function(unit, ...)
			if unit ~= "player" then return 0 end
			return original.UnitPowerMax(unit, ...)
		end },
	}, function(ns)
		-- A Fortitude from a warrior with no mana: a shout would do, but a shout
		-- is never thanked (below).
		local text = favour(ns, "nameplate1", fortitude())
		if not text:find("nothing you cast is any use", 1, true) then
			fail(scenario, "SKIPPED -- the favour was not the useless kind: " .. text)
		elseif thanked("nameplate1") ~= 1 then
			fail(scenario, "a favour nothing you cast could return was not thanked")
		end
	end)
end

-- A warrior's shout reaches the party only: a stranger's favour is kept, not
-- offered, and thanked all the same at the nameplate; a party member's is
-- thanked at the party token. The mock counts everybody as in your party once
-- you have one, so the stranger is met alone.
for _, case in ipairs({
	{ label = "a stranger", unit = "nameplate1", groupSize = 0 },
	{ label = "a party member", unit = "party1", groupSize = 3, onPrompt = true },
}) do
	local scenario = "thank: a shout's favour is thanked from anybody (" .. case.label .. ")"
	local shoutKnown = function(ns)
		local known = {}
		for _, id in ipairs(ns.FindBuff("WARRIOR", "battleshout").ranks) do known[id] = true end
		rawset(_G, "IsSpellKnown", function(id) return known[id] == true end)
		rawset(_G, "IsPlayerSpell", function(id) return known[id] == true end)
	end
	with(scenario, {
		class = "WARRIOR", groupSize = case.groupSize,
		people = { nameplate1 = { "Anna", "Aim" }, party1 = { "Grom", "Hale" } },
		before = shoutKnown,
	}, function(ns)
		local text = favour(ns, case.unit)
		if not noticed(scenario, ns, case.unit, text) then return end
		if case.onPrompt then
			if not text:find("on the prompt", 1, true) then
				fail(scenario, "SKIPPED -- the party member's favour is not on the prompt: " .. text)
			elseif thanked("party1") ~= 1 then
				fail(scenario, "a party member's favour was not thanked at their party token")
			end
		else
			if text:find("on the prompt", 1, true) then
				fail(scenario, "SKIPPED -- the stranger's favour is on the prompt: " .. text)
			elseif thanked("nameplate1") ~= 1 then
				fail(scenario, "a favour the shout cannot return was not thanked at their nameplate")
			end
		end
	end)
end

-- ------------------------------------------------------------------ the emote call
-- DoEmote is a deprecation shim that may not be loaded, and either call may
-- throw: skipped without a word, and a call that never went holds nobody back.
for _, case in ipairs({
	{ label = "missing", fn = false },
	{ label = "throws", fn = function() error("DoEmote refused") end },
}) do
	local scenario = "thank: DoEmote " .. case.label .. " is skipped silently"
	with(scenario, { globals = { DoEmote = case.fn } }, function(ns)
		local text = favour(ns, "nameplate1")
		if not noticed(scenario, ns, "nameplate1", text) then return end
		if text:find("DoEmote", 1, true) or text:find("thank", 1, true) then
			fail(scenario, "something was said about the emote: " .. text)
		end
		local log = ns.thankLog and ns.thankLog.skipped
		if not (log and log.why == "the game would not do it") then
			fail(scenario, "the refusal was not written down for /manners debug")
		end
		if ns.thankLog.thanked then
			fail(scenario, "an emote that never went was recorded as made")
		end
		-- The game takes it again: the next favour, even at once, is thanked.
		rawset(_G, "DoEmote", record)
		Mock.advance(1)
		favour(ns, "nameplate1")
		if thanked("nameplate1") ~= 1 then
			fail(scenario, "an emote that never went held the next one back")
		end
	end)
end

local function emoteTarget(unit)
	if Mock.surnames then return table.concat(PEOPLE[unit], " ") end
	return unit
end

-- C_ChatInfo.PerformEmote is the live call and is taken over DoEmote whenever
-- the client has it: alone (the shim not loaded), or with DoEmote beside it.
for _, case in ipairs({
	{ label = "without DoEmote", doEmote = false },
	{ label = "beside DoEmote", doEmote = true },
}) do
	local scenario = "thank: PerformEmote is the call made (" .. case.label .. ")"
	local shim = {}
	with(scenario, { globals = {
		C_ChatInfo = { PerformEmote = record },
		DoEmote = case.doEmote and function(...) shim[#shim + 1] = { ... } end or false,
	} }, function(ns)
		if not noticed(scenario, ns, "nameplate1", favour(ns, "nameplate1")) then return end
		if #shim > 0 then fail(scenario, "DoEmote was called with PerformEmote there") end
		if #emotes ~= 1 or emotes[1][1] ~= "THANK" or emotes[1][2] ~= emoteTarget("nameplate1") then
			fail(scenario, ("PerformEmote made %d emotes, not THANK at the giver"):format(#emotes))
		end
		if not (ns.thankLog.thanked and ns.thankLog.thanked.name == ns.UnitFullName("nameplate1")) then
			fail(scenario, "the thank through PerformEmote was not written down")
		end
	end)
end

-- Issue 153: two priest buffs a second apart, no echo from the game.
do
	local scenario = "thank: a Forever nameplate gets one addressed emote even without an echo"
	with(scenario, { class = "DRUID", before = function() Mock.knownSpells = { [9885] = true } end,
		globals = { C_ChatInfo = { PerformEmote = function(token, target)
		record(token, target)
		return false
	end } } }, function(ns)
		if not Mock.surnames then return end
		ns.db.profile.prompt.thankEmoteToken = "CURTSEY"
		if not noticed(scenario, ns, "nameplate1", favour(ns, "nameplate1")) then return end
		Mock.advance(1)
		favour(ns, "nameplate1", 27841)
		Mock.runTimers(4)
		if #emotes ~= 1 or emotes[1][1] ~= "CURTSEY" or emotes[1][2] ~= full("Anna Aim") then
			fail(scenario, "expected one curtsey to the full name, got " .. tostring(emotes[1] and emotes[1][2]))
		end
		for _, t in ipairs(ns.addon.db.char.trail or {}) do
			if t.text:find("tried /curtsey; the game echoed 0", 1, true) then return end
		end
		fail(scenario, "the trail did not identify the emote tried without an echo")
	end)
end

do
	local scenario = "thank: a withheld surname never sends a bare or untargeted emote"
	with(scenario, { people = { nameplate1 = { "Anna", Mock.SECRET } },
		globals = { C_ChatInfo = { PerformEmote = record } } }, function(ns)
		if not Mock.surnames then return end
		if not noticed(scenario, ns, "nameplate1", favour(ns, "nameplate1")) then return end
		if #emotes ~= 0 or not ns.thankLog.skipped then
			fail(scenario, "a secret surname did not hold back the emote")
		end
	end)
end

-- What the game answers, read the way Blizzard's chat box reads it: true is a
-- restricted emote that did not go, and is not written down as a thank; the
-- limits hold anyway, in case that reading is backwards. Anything else went,
-- and the answer is shown in /manners debug so the reading can be settled.
do
	local scenario = "thank: an emote the game says was restricted is not a thank"
	local answer = true
	local function perform(emote, target)
		record(emote, target)
		return answer
	end
	with(scenario, { globals = { C_ChatInfo = { PerformEmote = perform } } }, function(ns)
		local text = favour(ns, "nameplate1")
		if not noticed(scenario, ns, "nameplate1", text) then return end
		if #emotes ~= 1 then
			fail(scenario, "SKIPPED -- the emote was never tried")
			return
		end
		if text:find("thank", 1, true) or text:find("restricted", 1, true) then
			fail(scenario, "something was said about the emote: " .. text)
		end
		if ns.thankLog.thanked then
			fail(scenario, "an emote the game said was restricted was recorded as made")
		end
		local log = ns.thankLog.skipped
		if not (log and log.why == "the game did not allow it") then
			fail(scenario, "the restricted answer was not written down for /manners debug")
		end
		Mock.advance(3)
		favour(ns, "nameplate2")
		if thanked(emoteTarget("nameplate2")) ~= 0 then
			fail(scenario, "a restricted answer did not hold the gap, which read backwards emotes at every favour")
		end
		answer = false
		Mock.advance(11)
		favour(ns, "nameplate3")
		if thanked(emoteTarget("nameplate3")) ~= 1 then
			fail(scenario, "SKIPPED -- the favour after the gap was not tried")
			return
		end
		Mock.advance(2)
		Mock.printed = {}
		ns.addon:HandleSlash("debug")
		if not said():find("last thanked: |cffffffff" .. ns.UnitFullName("nameplate3")
			.. "|r, 2s ago (the game has not said whether it went out)", 1, true) then
			fail(scenario, "/manners debug does not show the last thank: " .. said())
		end
	end)
end

-- A secret answer is no answer, so not true: counted as went. The client
-- throws at comparing one, so it is asked about first.
do
	local scenario = "thank: a secret answer is read safely"
	local asked
	local hidden = issecretvalue
	with(scenario, { globals = {
		C_ChatInfo = { PerformEmote = function(emote, target)
			record(emote, target)
			asked = false
			return Mock.SECRET
		end },
		issecretvalue = function(v)
			if v == Mock.SECRET then asked = true end
			return hidden(v)
		end,
	} }, function(ns)
		if not noticed(scenario, ns, "nameplate1", favour(ns, "nameplate1")) then return end
		if not ns.thankLog.thanked then fail(scenario, "a secret answer read as an emote that did not go") end
		if not asked then fail(scenario, "a secret answer was not read through plain") end
	end)
end

-- ------------------------------------------------------------------ the setting
do
	local scenario = "thank: the setting on the What I say tab, and repaired"
	with(scenario, { off = true }, function(ns)
		local control = H.findOption(ns.optionsTable, "thankEmote")
		if not control then
			fail(scenario, "no Thank them with an emote on the page")
			return
		end
		-- With the other ways of answering a favour: the lines you say.
		local speech = ns.optionsTable.args.click
		if control.type ~= "toggle" or not (speech and speech.args.thankEmote == control) then
			fail(scenario, "the toggle is not on the What I say tab, beside the lines")
		end
		control.set({ "thankEmote" }, true)
		if ns.db.profile.prompt.thankEmote ~= true or control.get({ "thankEmote" }) ~= true then
			fail(scenario, "the toggle does not switch the setting on")
		end
		control.set({ "thankEmote" }, false)
		if ns.db.profile.prompt.thankEmote ~= false then
			fail(scenario, "the toggle does not switch the setting off")
		end
		-- Live whatever People who buff me says: the /thank has the favour
		-- noticed on its own (Favours.lua, NoteFavour).
		ns.db.profile.sources.owed = false
		if control.disabled == true
			or (type(control.disabled) == "function" and control.disabled()) then
			fail(scenario, "the toggle is greyed out with People who buffed me off")
		end
		ns.db.profile.sources.owed = true
		ns.db.profile.prompt.thankEmote = "yes"
		ns.ClampSettings()
		if ns.db.profile.prompt.thankEmote ~= false then
			fail(scenario, "a setting that is not a yes or no was kept: "
				.. tostring(ns.db.profile.prompt.thankEmote))
		end
	end)
end

-- ------------------------------------------------------------------ the emote is chosen (1.11.3)
-- A player asked to answer a favour with /cheer rather than /thank: one of a short
-- list of friendly emotes (ns.THANK_EMOTES), /thank until another is picked.
do
	local scenario = "thank: the emote is the one the player chose"
	with(scenario, {}, function(ns)
		ns.db.profile.prompt.thankEmoteToken = "CHEER"
		local text = favour(ns, "nameplate2")
		if not noticed(scenario, ns, "nameplate2", text) then return end
		if #emotes ~= 1 or emotes[1][1] ~= "CHEER" then
			fail(scenario, "the emote made was " .. tostring(emotes[1] and emotes[1][1]) .. ", not CHEER")
		elseif emotes[1][2] ~= "nameplate2" then
			fail(scenario, "the chosen emote went to " .. tostring(emotes[1][2]) .. ", not the token the buff came from")
		end
	end)
end

-- /moo (1.11.39): the same path, the same aim.
do
	local scenario = "thank: a thank-you can be a /moo"
	with(scenario, {}, function(ns)
		ns.db.profile.prompt.thankEmoteToken = "MOO"
		local text = favour(ns, "nameplate2")
		if not noticed(scenario, ns, "nameplate2", text) then return end
		if #emotes ~= 1 or emotes[1][1] ~= "MOO" or emotes[1][2] ~= "nameplate2" then
			fail(scenario, "the emote made was " .. tostring(emotes[1] and emotes[1][1])
				.. " at " .. tostring(emotes[1] and emotes[1][2]) .. ", not MOO at the caster")
		end
	end)
end

-- Others ticked to pick from (1.11.20): the thank-you made is the one drawn.
do
	local scenario = "thank: a thank-you makes the emote drawn from the ones ticked"
	with(scenario, {}, function(ns)
		ns.db.profile.prompt.thankEmoteToken = "CHEER"
		ns.db.profile.prompt.thankEmoteMore = { BOW = true }
		local real = math.random
		math.random = function(n) return n end
		local ok, text = pcall(favour, ns, "nameplate2")
		math.random = real
		if not ok then fail(scenario, text) return end
		if not noticed(scenario, ns, "nameplate2", text) then return end
		if #emotes ~= 1 or emotes[1][1] ~= "BOW" then
			fail(scenario, "the emote made was " .. tostring(emotes[1] and emotes[1][1]) .. ", not the BOW drawn")
		end
	end)
end

do
	local scenario = "thank: an emote the list does not hold is the thanks"
	with(scenario, {}, function(ns)
		-- Not repaired yet, as a pasted string and the next scan can be: the call
		-- still names a token the game takes, never the junk.
		ns.db.profile.prompt.thankEmoteToken = "DANCE"
		local text = favour(ns, "nameplate3")
		if not noticed(scenario, ns, "nameplate3", text) then return end
		if #emotes ~= 1 or emotes[1][1] ~= "THANK" then
			fail(scenario, "with a token the list lacks the emote made was " .. tostring(emotes[1] and emotes[1][1]))
		end
		ns.ClampSettings()
		if ns.db.profile.prompt.thankEmoteToken ~= "THANK" then
			fail(scenario, "the repair left " .. tostring(ns.db.profile.prompt.thankEmoteToken))
		end
		ns.db.profile.prompt.thankEmoteToken = 5
		ns.ClampSettings()
		if ns.db.profile.prompt.thankEmoteToken ~= "THANK" then
			fail(scenario, "a number was kept as the emote: " .. tostring(ns.db.profile.prompt.thankEmoteToken))
		end
	end)
end

do
	local scenario = "thank: What I say offers the emotes and writes the choice"
	with(scenario, {}, function(ns)
		if ns.db.profile.prompt.thankEmoteToken ~= "THANK" then
			fail(scenario, "a new profile's emote is " .. tostring(ns.db.profile.prompt.thankEmoteToken))
		end
		local control = H.findOption(ns.optionsTable, "thankEmoteToken")
		if not control then
			fail(scenario, "What I say has no emote choice")
			return
		end
		local values = control.values()
		if values.THANK ~= "/thank" or values.CHEER ~= "/cheer" then
			fail(scenario, "the choices read /thank as " .. tostring(values.THANK) .. " and /cheer as " .. tostring(values.CHEER))
		end
		local order = control.sorting()
		if order[1] ~= "THANK" then fail(scenario, "the list does not open on /thank: " .. tostring(order[1])) end
		control.set({ "thankEmoteToken" }, "BOW")
		if ns.db.profile.prompt.thankEmoteToken ~= "BOW" or control.get() ~= "BOW" then
			fail(scenario, "picking /bow wrote " .. tostring(ns.db.profile.prompt.thankEmoteToken))
		end
		ns.db.profile.prompt.thankEmote = false
		if not (type(control.disabled) == "function" and control.disabled()) then
			fail(scenario, "the emote choice stays live with the /thank switch off")
		end
	end)
end

-- ------------------------------------------------------------------ a shout (1.11.9)
-- A warrior's Battle Shout lands on the whole party at every pull: a player saw
-- a /thank at the warrior each time. A shout is still a favour, and never a thank.
do
	local scenario = "thank: a warrior's Battle Shout is never thanked"
	with(scenario, {}, function(ns)
		local shout = ns.FindBuff("WARRIOR", "battleshout")
		if not shout then
			fail(scenario, "SKIPPED -- no Battle Shout on this client")
			return
		end
		local text = favour(ns, "nameplate2", shout.ranks[1])
		if not noticed(scenario, ns, "nameplate2", text) then return end
		if thanked() ~= 0 then fail(scenario, "a Battle Shout was answered with " .. thanked() .. " emote(s)") end
		Mock.advance(30)
		if noticed(scenario, ns, "nameplate1", favour(ns, "nameplate1")) and thanked() ~= 1 then
			fail(scenario, "a Fortitude after it was not thanked: " .. thanked() .. " emote(s)")
		end
	end)
end

-- ------------------------------------------------------------------ the echo
-- GitHub issue 112, "double thanked": the game's echoes of your own emotes
-- in the three seconds after a thank are counted into the trail, so a report
-- shows whether one favour brought one emote or two.
do
	local scenario = "thank: the game's echoes of the thank are counted into the trail"
	with(scenario, {}, function(ns)
		local text = favour(ns, "nameplate2")
		if not noticed(scenario, ns, "nameplate2", text) then return end
		if #emotes ~= 1 then
			fail(scenario, ("SKIPPED -- %d emotes for one favour"):format(#emotes))
			return
		end
		local bo = ns.UnitFullName("nameplate2")
		local short = bo:match("^[^%- ]+")
		local me = ns.UnitFullName("player")
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "Somebody Else thanks " .. short .. ".", "Somebody Else")
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank " .. short .. ".", me)
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank " .. short .. ".", me)
		Mock.runTimers(3.5)
		local lines = {}
		for _, t in ipairs(ns.addon.db.char.trail or {}) do lines[#lines + 1] = t.text end
		local trail = table.concat(lines, " / ")
		if not trail:find("echoed 2 emote(s) of yours in 3 s, 2 naming them", 1, true) then
			fail(scenario, "two echoes of your own, one stranger's, and the trail reads: " .. trail)
		end
		Mock.printed = {}
		ns.addon:HandleSlash("debug")
		if not said():find("last thanked: |cffffffff" .. bo, 1, true)
			or not said():find("(it showed in the game's chat)", 1, true) then
			fail(scenario, "/manners debug does not show what the game wrote in chat: " .. said())
		end
	end)
end

-- GitHub issue 112: two thanks for one buff, the second sent by something else
-- the player runs. An emote of your own naming them in the last minute, which
-- Manners did not make, and Manners' thank is skipped; one that comes after
-- Manners' own is said once a session, naming the switch.
do
	local scenario = "thank: somebody you thanked yourself a moment ago is not thanked again"
	with(scenario, {}, function(ns)
		local me = UnitName("player")
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank Anna.", me)
		Mock.advance(2)
		local text = favour(ns, "nameplate1")
		if not noticed(scenario, ns, "nameplate1", text) then return end
		if thanked("nameplate1") ~= 0 then fail(scenario, "Anna, thanked by you two seconds ago, was thanked again") end
		local log = ns.thankLog and ns.thankLog.skipped
		if not (log and log.why == "you sent them an emote yourself a moment ago") then
			fail(scenario, "the skip was not written down: " .. tostring(log and log.why))
		end
		-- Somebody else is thanked as ever.
		Mock.advance(20)
		favour(ns, "nameplate2")
		if thanked("nameplate2") ~= 1 then fail(scenario, "Bo, thanked by nobody, was not thanked") end
		-- A minute on, your own emote no longer counts.
		Mock.advance(60)
		favour(ns, "nameplate1")
		if thanked("nameplate1") ~= 1 then fail(scenario, "Anna, a minute after your own emote, was not thanked") end
	end)
end

do
	local scenario = "thank: a second thank right after Manners' own is said once a session"
	with(scenario, {}, function(ns)
		local me = UnitName("player")
		favour(ns, "nameplate1")
		if thanked("nameplate1") ~= 1 then
			fail(scenario, "SKIPPED -- the favour was not thanked")
			return
		end
		Mock.printed = {}
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank Anna.", me)
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank Anna.", me)
		Mock.runTimers(3.5)
		local first = said()
		if not first:find("was thanked twice", 1, true) or not first:find("/thank people who buff me", 1, true) then
			fail(scenario, "two thanks for Anna and nothing said: " .. first)
		end
		-- By the name the window has for the page, not one typed into the line.
		local page = ns.TabName("click.thankEmote")
		if not first:find(page, 1, true) or first:find("What I say", 1, true) then
			fail(scenario, "the line does not send you to " .. tostring(page) .. ": " .. first)
		end
		Mock.advance(20)
		favour(ns, "nameplate2")
		Mock.printed = {}
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank Bo.", me)
		Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", "You thank Bo.", me)
		Mock.runTimers(3.5)
		if said():find("was thanked twice", 1, true) then fail(scenario, "said a second time in one session") end
		-- One echo is one thank: nothing said.
	end)
end
