-- Findings of the thank and ask scopes: a paladin's answer to a request, whom an
-- ask is for, how long somebody has stood near, and what the ask-now button says.
--
-- Every scenario name starts with "hunt41-thank: ".

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt = H.strangers, H.freshPrompt

local PARTY = {
	party1 = { "Gwen", "Hale" },
	party2 = { "Bram", "Oake" },
	party3 = { "Cora", "Vell" },
	nameplate1 = { "Anna", "Aim" },
}

local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "UnitClass", "UnitInParty", "C_UnitAuras" }

local function filed(token)
	local name = PARTY[token]
	return Mock.surnames and (name[1] .. " " .. name[2]) or name[1]
end

-- One session on env.client as env.class knowing env.known (spell ids), with
-- the party above (party2 the tank unless env.roles says otherwise) and a
-- passer-by on nameplate1. env.wears is token -> { [id] = { left, source } }:
-- what each one carries, the player under "player", and the token the aura
-- names as its caster (nil for nobody). env.classes is token -> class.
local function session(scenario, env, body)
	Mock.reset()
	Mock.setFlavour(env.client)
	Mock.class = env.class
	Mock.groupSize = 4
	Mock.roles = env.roles or { party2 = "TANK" }
	env.wears = env.wears or {}
	local restoreUnits = H.strangers(PARTY)
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local known = {}
	for _, id in ipairs(env.known) do known[id] = true end
	local function isKnown(id) return known[id] == true end
	rawset(_G, "IsSpellKnown", isKnown)
	rawset(_G, "IsPlayerSpell", isKnown)
	rawset(_G, "UnitClass", function(unit)
		local class = env.classes and env.classes[unit]
		if class then return class, class end
		return saved.UnitClass(unit)
	end)
	rawset(_G, "UnitInParty", function(unit)
		return type(unit) == "string" and unit:find("^party%d") ~= nil
	end)
	local base = C_UnitAuras
	rawset(_G, "C_UnitAuras", setmetatable({
		GetUnitAuraBySpellID = function(unit, spellId)
			local worn = env.wears[unit] and env.wears[unit][spellId]
			if not worn then return nil end
			return { spellId = spellId, expirationTime = Mock.now + (worn.left or 3000), duration = worn.length,
				sourceUnit = worn.source }
		end,
	}, { __index = base }))

	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		if ns.Flavour.flavour ~= env.client then
			fail(scenario, "SKIPPED -- the mock is " .. tostring(ns.Flavour.flavour) .. ", not " .. env.client)
			return
		end
		H.freshPrompt(ns, scenario)
		local db = ns.db.profile
		db.sources.self = false
		db.sources.strangers = true
		db.sources.group = true
		db.sources.asked = true
		if env.setup then env.setup(ns) end
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.addon:Tick()
		body(ns)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	restoreUnits()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local ASK_TOUCHED = { "IsResting", "UnitAffectingCombat", "IsInInstance", "UnitIsAFK", "UnitIsDND", "UnitLevel",
	"UnitExists", "UnitInRange", "UnitIsVisible", "issecretvalue" }
local original = {}
for _, name in ipairs(ASK_TOUCHED) do original[name] = rawget(_G, name) end

local QUIET = {
	IsResting = function() return false end,
	UnitAffectingCombat = function() return false end,
	UnitInRange = function() return true, true end,
	UnitIsVisible = function() return true end,
}

local function with(scenario, globals, body)
	for name, value in pairs(QUIET) do rawset(_G, name, value) end
	for name, value in pairs(globals or {}) do rawset(_G, name, value) end
	local ok, err = pcall(body)
	for _, name in ipairs(ASK_TOUCHED) do rawset(_G, name, original[name]) end
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

local function asking(ns)
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.ask then return entry end
	end
	return nil
end


-- ------------------------------------------------- requests, a paladin's
local function say(ns, token, text)
	ns.addon.CHAT_MSG_PARTY(ns.addon, "CHAT_MSG_PARTY", text, filed(token), "Common", "", "", "", 0, 0, "", 0, 1,
		"Player-1-" .. token)
end

local function offered(ns, token)
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.name == filed(token) then return entry end
	end
	return nil
end

local function rankOf(client, class, key)
	Mock.reset()
	Mock.setFlavour(client)
	local ns = load("hunt41-thank: reading ids")
	local buff = ns and ns.FindBuff(class, key)
	return buff and buff.ranks[1]
end

-- Gwen, a warrior in the party, is offered `entry`, presses it, and wears it.
local function give(ns, scenario, wears, entry, id)
	if not H.pressAndSend(ns, entry, id) then
		fail(scenario, "SKIPPED -- the press of " .. entry.buff.key .. " cast nothing")
		return false
	end
	wears.party1 = wears.party1 or {}
	wears.party1[id] = { source = "player", left = 290, length = 300 }
	ns.ForgetAuraCache()
	Mock.advance(13)
	ns.addon:Tick()
	return true
end

for _, client in ipairs({ "camelot", "vanilla", "tbc", "mists" }) do
	local MIGHT, KINGS = rankOf(client, "PALADIN", "might"), rankOf(client, "PALADIN", "kings")
	local ID = { might = MIGHT, kings = KINGS }
	for _, text in ipairs({ "buff pls", "kings or might pls" }) do
		local scenario = ("hunt41-thank: %s: a paladin who answered \"%s\" is not sent to replace the blessing"):format(client, text)
		local wears = {}
		session(scenario, { client = client, class = "PALADIN", known = { MIGHT, KINGS }, wears = wears,
			classes = { party1 = "WARRIOR", party2 = "WARRIOR", party3 = "ROGUE", nameplate1 = "ROGUE" } }, function(ns)
			say(ns, "party1", text)
			local first = offered(ns, "party1")
			if not first or first.reason ~= "asked" then fail(scenario, "SKIPPED -- the request was not offered") return end
			local gave = first.buff.key
			if not give(ns, scenario, wears, first, ID[gave]) then return end
			local second = offered(ns, "party1")
			if second then
				fail(scenario, ("wearing your %s, they are offered %s as %s, which replaces it"):format(gave,
					second.buff.key, tostring(second.reason)))
			end
			-- The near miss: asked for by name now, the other one is offered.
			local other = gave == "kings" and "might" or "kings"
			say(ns, "party1", other .. " pls")
			second = offered(ns, "party1")
			if not (second and second.buff.key == other) then
				fail(scenario, "SKIPPED -- asked for by name afterwards, " .. other .. " is not offered")
			end
		end)
	end

	for _, owed in ipairs({ false, true }) do
		local scenario = ("hunt41-thank: %s: might asked of a paladin by name is offered%s"):format(client,
			owed and " to somebody owed a favour" or "")
		session(scenario, { client = client, class = "PALADIN", known = { MIGHT, KINGS },
			classes = { party1 = "WARRIOR", party2 = "WARRIOR", party3 = "ROGUE", nameplate1 = "ROGUE" },
			setup = function(ns) ns.db.profile.buff.kingsFirst = true end }, function(ns)
			if owed then H.owe(ns, filed("party1")) end
			local before = offered(ns, "party1")
			if not before or before.buff.key ~= "kings" then fail(scenario, "SKIPPED -- Kings is not what they get unasked") return end
			say(ns, "party1", "might pls")
			local entry = offered(ns, "party1")
			if not entry or entry.buff.key ~= "might" then
				fail(scenario, "they asked for might and are offered " .. tostring(entry and entry.buff.key))
			elseif owed and entry.reason ~= "owed" then
				fail(scenario, "the favour is offered as " .. tostring(entry.reason))
			end
		end)
	end
end

do
	-- The near miss: buffs that stack are all given to "buff pls".
	local FORT, SPIRIT = rankOf("vanilla", "PRIEST", "fortitude"), rankOf("vanilla", "PRIEST", "spirit")
	local scenario = "hunt41-thank: a priest who answered \"buff pls\" goes on to the second buff"
	local wears = {}
	session(scenario, { client = "vanilla", class = "PRIEST", known = { FORT, SPIRIT }, wears = wears,
		classes = { party1 = "MAGE", party2 = "WARRIOR", party3 = "ROGUE", nameplate1 = "ROGUE" } }, function(ns)
		say(ns, "party1", "buff pls")
		local first = offered(ns, "party1")
		if not first then fail(scenario, "SKIPPED -- the request was not offered") return end
		if not give(ns, scenario, wears, first, first.buff.key == "spirit" and SPIRIT or FORT) then return end
		local second = offered(ns, "party1")
		if not second or second.reason ~= "asked" then fail(scenario, "the second buff is not offered") end
	end)
end

-- ---------------------------------------------------------------- asks out
local function ready(scenario, units)
	Mock.reset()
	Mock.class = "WARRIOR"
	Mock.unitClass = "PRIEST"
	Mock.playerHeld = {}
	local restore = strangers(units or { nameplate1 = { "Anna", "Aim" } })
	local ns = load(scenario)
	freshPrompt(ns, scenario)
	ns.db.profile.sources.ask = true
	return ns, restore
end

for _, already in ipairs({ false, true }) do
	local scenario = "hunt41-thank: the priest you target is the one asked"
		.. (already and ", with another already on the prompt" or "")
	with(scenario, {}, function()
		local ns, restore = ready(scenario)
		ns.Ask.ARRIVE_SECONDS = 0
		if already then
			local entry = asking(ns)
			if not (entry and entry.name == "Anna Aim") then fail(scenario, "SKIPPED -- Anna is not asked to begin with") end
		else
			-- The near miss: Anna near, but nobody settled on yet.
			ns.Ask.ARRIVE_SECONDS = 30
		end
		local undo = strangers({ nameplate1 = { "Anna", "Aim" }, target = { "Bram", "Bold" } })
		Mock.advance(3)
		local entry = asking(ns)
		if not (entry and entry.name == "Bram Bold") then
			fail(scenario, "you target Bram, and the prompt asks " .. tostring(entry and entry.name))
		end
		undo()
		noErrors(scenario, ns)
		restore()
	end)
end

for _, late in ipairs({ 0, 1 }) do
	local scenario = ("hunt41-thank: a member beside you keeps their time through a fight that ends for them %d s after yours"):format(late)
	with(scenario, {}, function()
		Mock.reset()
		Mock.groupSize = 2
		local ns, restore = ready(scenario, { party1 = { "Anna", "Aim" } })
		Mock.groupSize = 2
		local function scan(seconds)
			local entry
			for _ = 1, seconds do
				Mock.advance(1)
				entry = asking(ns)
			end
			return entry
		end
		if scan(25) then fail(scenario, "SKIPPED -- asked before the half minute") end
		rawset(_G, "UnitAffectingCombat", function() return true end)
		scan(20)
		rawset(_G, "UnitAffectingCombat", function(unit) return unit ~= "player" end)
		if late > 0 then scan(late) end
		rawset(_G, "UnitAffectingCombat", function() return false end)
		if not scan(6) then fail(scenario, "beside you for 50 s, she is not asked 6 s after the fight") end
		restore()
		noErrors(scenario, ns)
	end)
end

do
	local scenario = "hunt41-thank: somebody met again after a snooze has only just arrived"
	with(scenario, {}, function()
		local ns, restore = ready(scenario)
		ns.Prompt:Refresh()
		Mock.advance(5)
		ns.Prompt:Refresh()
		ns.StartSnooze(20)
		for _ = 1, 19 do Mock.advance(60) ns.addon:Tick() end
		ns.StopSnooze(true)
		if asking(ns) then fail(scenario, "seen for 5 s, then again 19 minutes later, she is asked at once") end
		-- The near miss: staying from here on, she is asked.
		local found
		for _ = 1, 32 do Mock.advance(1) found = asking(ns) end
		if not found then fail(scenario, "SKIPPED -- she is never asked") end
		restore()
		noErrors(scenario, ns)
	end)
end

for _, state in ipairs({ "ready", "snoozed", "off", "unlocked" }) do
	local scenario = "hunt41-thank: ask now with the prompt " .. state .. " does not say nobody here has the buff"
	with(scenario, {}, function()
		local ns, restore = ready(scenario)
		if state == "snoozed" then ns.StartSnooze(30)
		elseif state == "off" then ns.db.profile.enabled = false
		elseif state == "unlocked" then ns.db.profile.prompt.locked = false end
		Mock.printed = {}
		ns.Ask.Now()
		local said = table.concat(Mock.printed, "\n")
		if state == "ready" and not said:find("Anna Aim", 1, true) then fail(scenario, "SKIPPED -- she is not found: " .. said) end
		if said:find("Nobody in your group or beside you", 1, true) then
			fail(scenario, "a priest who could give Fortitude stands beside you: " .. said)
		end
		restore()
	end)
end

-- ------------------------------------------- your own thank-you lines
for _, who in ipairs({ "all", "none" }) do
	local scenario = "hunt41-thank: Ask me before thanking offers no thank that a press cannot send, names said to " .. who
	Mock.reset()
	Mock.class = "ROGUE"
	Mock.nameplates = { "nameplate1" }
	local undo = strangers({ nameplate1 = { "Anna", "Aim" } })
	local real, chat, inside = rawget(_G, "SendChatMessage"), rawget(_G, "C_ChatInfo"), rawget(_G, "IsInInstance")
	local sent = {}
	rawset(_G, "C_ChatInfo", nil)
	rawset(_G, "IsInInstance", function() return false, "none" end)
	rawset(_G, "SendChatMessage", function(text) sent[#sent + 1] = text end)
	local ok, err = pcall(function()
		local ns = load(scenario)
		ns.KeyNudge = nil
		freshPrompt(ns, scenario)
		H.extrasOn(ns)
		local db = ns.db.profile
		db.prompt.thankEmote, db.prompt.thankWhisper, db.prompt.thankAsk = false, true, true
		db.speech.thankOwn, db.speech.nameWho = "Thank you {name} for that", who
		H.primeAuras(ns)
		H.favourFrom(ns, "nameplate1", 10938, 9901)
		ns.Prompt:Refresh()
		local entry = ns.Prompt.state.current
		if who == "all" then
			if not (entry and entry.thank) then fail(scenario, "SKIPPED -- no thank is offered") return end
			H.pressButton(ns)
			if #sent ~= 1 then fail(scenario, "SKIPPED -- the press whispered nothing") end
		elseif entry and entry.thank then
			Mock.printed = {}
			H.pressButton(ns)
			if #sent == 0 then
				fail(scenario, "the prompt offered to thank Anna, and the press sent nothing: " .. table.concat(Mock.printed, " / "))
			end
		end
		noErrors(scenario, ns)
	end)
	rawset(_G, "SendChatMessage", real)
	rawset(_G, "C_ChatInfo", chat)
	rawset(_G, "IsInInstance", inside)
	undo()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end
