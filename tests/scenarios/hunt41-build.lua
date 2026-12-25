-- The scan (Queue.lua, BuildQueue) against six states nobody had driven: a
-- favour let go over a buff only unpayable for the moment, a favour offered
-- from memory with a buff just read on them, a group cast over somebody in a
-- fight, a courtesy for somebody flagged, a pinned shout without rage, and the
-- cursor's hold when nothing for others can be paid.
--
-- Every scenario name starts with "hunt41-build:".

local dir, H = ...
local fail = H.fail

local GLOBALS = { "UnitExists", "UnitIsPlayer", "UnitClass", "UnitGUID", "UnitName", "UnitIsDeadOrGhost",
	"UnitCanAssist", "UnitIsConnected", "UnitIsPVP", "UnitIsPVPFreeForAll", "UnitLevel", "UnitPowerMax",
	"UnitPower", "UnitInParty", "UnitInRaid", "UnitInSubgroup", "GetNumGroupMembers", "IsInRaid", "IsSpellKnown",
	"IsPlayerSpell", "IsUsableSpell", "UnitIsUnit", "IsResting", "UnitAffectingCombat", "C_UnitAuras", "C_Spell",
	"IsInInstance", "UnitIsVisible", "CheckInteractDistance", "IsPVPTimerRunning", "GetItemCount" }
-- What the client calls the spells below; the mock calls every spell the same.
local NAMES = { [10938] = "Power Word: Fortitude", [27841] = "Divine Spirit", [10952] = "Inner Fire",
	[21564] = "Prayer of Fortitude", [21562] = "Power Word: Fortitude", [588] = "Inner Fire",
	[25389] = "Power Word: Fortitude", [25431] = "Inner Fire", [546] = "Water Walking" }
local MANA = { MAGE = true, PRIEST = true, SHAMAN = true }

-- A small world of distinct people. `w.people[token]` is who stands behind a
-- token; `w.unpaid[id]` a spell the game says you have not the mana (or rage)
-- for: C_Spell.IsSpellUsable answers isUsable, insufficientPower
-- (Blizzard_APIDocumentationGenerated/SpellDocumentation.lua), so false, true.
local function with(scenario, class, known, body)
	Mock.reset()
	Mock.class = class
	Mock.noAuras = true
	local saved = {}
	for _, name in ipairs(GLOBALS) do saved[name] = rawget(_G, name) end
	local w = { people = {}, unpaid = {}, known = {}, me = { auras = {} }, group = 0, bags = {} }
	for _, id in ipairs(known) do w.known[id] = true end
	local function set(name, fn) rawset(_G, name, fn) end
	local function who(u) return u == "player" and w.me or w.people[u] end
	set("UnitExists", function(u) return u == "player" or w.people[u] ~= nil end)
	set("UnitIsPlayer", function(u) return who(u) ~= nil end)
	set("UnitClass", function(u)
		local c = u == "player" and class or w.people[u] and w.people[u].class
		return c, c
	end)
	set("UnitGUID", function(u) return u == "player" and "Player-1-ME" or w.people[u] and "Player-1-" .. w.people[u].name end)
	set("UnitName", function(u)
		if u == "player" then return "Mort", Mock.surnames and "Defrette" or nil end
		if w.people[u] then return w.people[u].name, Mock.surnames and "Zed" or nil end
	end)
	set("UnitIsDeadOrGhost", function() return false end)
	set("UnitCanAssist", function() return true end)
	set("UnitIsConnected", function() return true end)
	set("UnitIsPVP", function(u) return who(u) ~= nil and who(u).pvp == true end)
	set("UnitIsPVPFreeForAll", function() return false end)
	set("IsPVPTimerRunning", function() return false end)
	set("UnitLevel", function() return 60 end)
	local function bar(u) return MANA[u == "player" and class or w.people[u] and w.people[u].class] == true end
	set("UnitPowerMax", function(u) return bar(u) and 5000 or 0 end)
	set("UnitPower", function(u) return bar(u) and 700 or 0 end)
	local function grouped(u) return u == "player" and w.group > 0 or tostring(u):find("^party") ~= nil end
	set("UnitInParty", grouped)
	set("UnitInSubgroup", grouped)
	set("UnitInRaid", function() return nil end)
	set("GetNumGroupMembers", function() return w.group end)
	set("IsInRaid", function() return false end)
	set("IsSpellKnown", function(id) return w.known[id] == true end)
	set("IsPlayerSpell", function(id) return w.known[id] == true end)
	set("GetItemCount", function(id) return w.bags[id] or 0 end)
	local function usable(id)
		if w.unpaid[id] then return false, true end
		return true, false
	end
	set("IsUsableSpell", usable)
	set("C_Spell", setmetatable({ IsSpellUsable = usable, IsSpellInRange = function() return true end,
		GetSpellName = function(id) return NAMES[id] or saved.C_Spell.GetSpellName(id) end },
		{ __index = saved.C_Spell }))
	set("UnitIsUnit", function(a, b) return a == b or who(a) ~= nil and who(a) == who(b) end)
	set("IsResting", function() return false end)
	set("UnitAffectingCombat", function(u) return who(u) ~= nil and who(u).fights == true end)
	set("IsInInstance", function() return false, "none" end)
	set("UnitIsVisible", function() return true end)
	set("CheckInteractDistance", function() return true end)
	-- An aura is { spellId = left }, cast by nobody the client names.
	local function aura(id, till)
		return { spellId = id, name = "aura" .. id, expirationTime = till, duration = 1800, auraInstanceID = id }
	end
	set("C_UnitAuras", setmetatable({
		GetUnitAuraBySpellID = function(u, id)
			local p = who(u)
			local till = p and p.auras and p.auras[id]
			return till and aura(id, till) or nil
		end,
		GetAuraDataByIndex = function(u, i, filter)
			local p, ids = who(u), {}
			if filter == "HARMFUL" or not (p and p.auras) then return nil end
			for id in pairs(p.auras) do ids[#ids + 1] = id end
			table.sort(ids)
			return ids[i] and aura(ids[i], p.auras[ids[i]]) or nil
		end,
	}, { __index = saved.C_UnitAuras }))
	local ok, err = pcall(function()
		local ns = H.load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		Mock.advance(60)
		wipe(ns.owed)
		wipe(ns.tried)
		wipe(ns.refusals)
		wipe(ns.passersBy)
		ns.pendingClick = nil
		for u in pairs(ns.nameplateUnits) do ns.nameplateUnits[u] = nil end
		ns.ForgetAuraCache()
		ns.ProbeCapabilities()
		Mock.printed = {}
		function w.full(name) return Mock.surnames and name .. " Zed" or name end
		function w.owe(name, cls)
			ns.owed[w.full(name)] = { expires = GetTime() + 200, at = GetTime(), class = cls,
				guid = "Player-1-" .. name, said = true }
		end
		-- Every entry of one scan as "name:buff", a group cast marked, in order.
		function w.scan(wait)
			Mock.advance(wait or 4)
			for u in pairs(ns.nameplateUnits) do ns.nameplateUnits[u] = nil end
			for u in pairs(w.people) do if u:find("^nameplate") then ns.nameplateUnits[u] = true end end
			local out, by = {}, {}
			for _, e in ipairs((ns.BuildQueue(true))) do
				out[#out + 1] = e.name .. ":" .. tostring(e.buff and e.buff.key) .. (e.groupCast and "(group)" or "")
				by[e.name] = e
			end
			return table.concat(out, ", "), by
		end
		function w.tick(seconds)
			for _ = 1, math.floor(seconds / 0.4 + 0.5) do
				Mock.runTimers(0.4)
				ns.addon:Tick()
			end
		end
		function w.macro()
			local button = ns.Prompt:GetButton()
			return button:IsShown() and tostring(button:GetAttribute("macrotext1")):gsub("\n", " / ") or "(hidden)"
		end
		body(ns, w, ns.db.profile)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	for _, name in ipairs(GLOBALS) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local FORT, SPIRIT, PRAYER, CANDLE = 10938, 27841, 21564, 17029
-- Mists and retail have no Divine Spirit: nothing to ask there.
local function noSpirit(ns) return ns.FindBuff("PRIEST", "spirit") == nil end
-- The first rank this client has of Fortitude and, nil where there is none, of
-- Inner Fire, learned.
local function learn(ns, w)
	local fort, inner = ns.FindBuff("PRIEST", "fortitude").ranks[1], nil
	for _, family in ipairs(ns.OWN_BUFFS.PRIEST or {}) do
		if family.key == "innerfire" then inner = family.spells[1].ranks[1] end
	end
	w.known[fort] = true
	if inner then w.known[inner] = true end
	ns.ProbeCapabilities()
	return fort, inner
end
-- What Water Walking takes on Classic Era and Burning Crusade (Courtesy.lua).
local FISH_OIL = 17058

-- 1. A buff the giver lacks and you cannot pay for this moment is something to
-- return: the debt waits for the mana (Favours.lua, CoveredAlready, says so).
for _, case in ipairs({ { "Divine Spirit", SPIRIT, FORT }, { "Fortitude", FORT, SPIRIT } }) do
	local scenario = "hunt41-build: a favour waits while the " .. case[1] .. " they lack is only out of mana"
	with(scenario, "PRIEST", { FORT, SPIRIT }, function(ns, w)
		if noSpirit(ns) then return end
		local anna = w.full("Anna")
		w.people.nameplate1 = { name = "Anna", class = "MAGE", auras = { [case[3]] = GetTime() + 1200 } }
		w.owe("Anna", "MAGE")
		-- The near miss: with the mana for both she is offered the one she lacks.
		local _, by = w.scan()
		if not (by[anna] and by[anna].reason == "owed" and ns.owed[anna]) then
			return fail(scenario, "SKIPPED -- with the mana she is not offered the favour")
		end
		w.unpaid[case[2]] = true
		w.scan()
		if not ns.owed[anna] then
			fail(scenario, "the favour is gone though she lacks it: " .. table.concat(Mock.printed, " | "))
		end
		w.unpaid[case[2]] = nil
		_, by = w.scan()
		if not (by[anna] and by[anna].reason == "owed") then
			fail(scenario, "with the mana back she is offered as " .. tostring(by[anna] and by[anna].reason) .. ", not as owed")
		end
	end)
end

-- 2. The buff a favour is offered with when the cursor leaves its giver is the
-- one just read missing, as for a passer-by nobody owes.
do
	local scenario = "hunt41-build: the cursor leaving a favour's giver keeps the buff they lack"
	with(scenario, "PRIEST", { FORT, SPIRIT }, function(ns, w, db)
		if noSpirit(ns) then return end
		db.sources.strangers = true
		db.sources.self = false
		local function hover(owed)
			w.people.mouseover = { name = "Anna", class = "MAGE", auras = { [FORT] = GetTime() + 1200 } }
			if owed then w.owe("Anna", "MAGE") end
			w.tick(0.8)
			local on = w.macro()
			w.people.mouseover = nil
			w.tick(1.2)
			return on, w.macro()
		end
		-- The near miss: the same person, not owed.
		local on, off = hover(false)
		if not (on:find("Divine Spirit", 1, true) and off:find("Divine Spirit", 1, true)) then
			return fail(scenario, "SKIPPED -- a passer-by is not kept on Divine Spirit: " .. on .. " then " .. off)
		end
		wipe(ns.passersBy)
		w.tick(12)
		on, off = hover(true)
		if not on:find("Divine Spirit", 1, true) then
			return fail(scenario, "SKIPPED -- under the cursor the favour is not Divine Spirit: " .. on)
		end
		if not off:find("Divine Spirit", 1, true) then
			fail(scenario, "she was just read wearing Fortitude, and the press is now: " .. off)
		end
	end)
end

-- 3. With Skip players in a fight on, no cast that lands on a member who is in
-- one, as for a member flagged for PvP.
do
	local scenario = "hunt41-build: no group cast over a member in a fight with Skip players in a fight on"
	with(scenario, "PRIEST", {}, function(ns, w, db)
		-- On Mists and retail every single cast lands on the whole party.
		local wide = ns.WIDE_CASTS == true
		if not wide then w.known[PRAYER] = true end
		learn(ns, w)
		db.sources.self = false
		db.sources.group = true
		db.filters.skipFighting = true
		w.group = 5
		w.bags[CANDLE] = 5
		for i, name in ipairs({ "Anna", "Bert", "Cora", "Dave" }) do
			w.people["party" .. i] = { name = name, class = "WARRIOR", auras = {} }
		end
		local calm = w.scan()
		w.people.party4.pvp = true
		local flagged = w.scan()
		w.people.party4.pvp = nil
		if calm == "" or not wide and not calm:find("(group)", 1, true)
			or flagged:find("(group)", 1, true) or (flagged == "") ~= wide then
			return fail(scenario, "SKIPPED -- at peace: " .. calm .. "; Dave flagged: " .. flagged)
		end
		w.people.party4.fights = true
		local fights = w.scan()
		if fights ~= flagged then
			fail(scenario, "Dave is in a fight and the prompt offers '" .. fights
				.. "'; with Dave flagged for PvP it is '" .. flagged .. "'")
		end
	end)
end

-- 4. A courtesy is a cast on them like any other: not on somebody flagged, nor
-- on somebody in a fight with that switch on.
for _, case in ipairs({ { "flagged for PvP", "pvp" }, { "in a fight", "fights" } }) do
	local scenario = "hunt41-build: no Water Walking for an asker " .. case[1]
	with(scenario, "SHAMAN", { 546 }, function(ns, w, db)
		db.sources.asked = true
		db.sources.courtesyWaterWalking = true
		w.bags[FISH_OIL] = 5
		db.filters.skipFighting = true
		local anna = w.full("Anna")
		w.people.nameplate1 = { name = "Anna", class = "WARRIOR", auras = {} }
		w.scan()
		ns.addon:CHAT_MSG_WHISPER("CHAT_MSG_WHISPER", "water walking pls", anna, "Common", "", "", "", 0, 0, "", 0, 1,
			"Player-1-Anna")
		-- The near miss: neither flagged nor fighting, she is offered it.
		local text, by = w.scan()
		if not (by[anna] and by[anna].courtesy) then
			return fail(scenario, "SKIPPED -- an asker at peace is not offered it: " .. text)
		end
		w.people.nameplate1[case[2]] = true
		text, by = w.scan()
		if by[anna] then
			ns.Prompt:Refresh()
			fail(scenario, "she is offered " .. text .. "; the press runs " .. w.macro())
		end
	end)
end

-- 5. A pinned shout is reminded without rage as the one Automatic picks is.
do
	local scenario = "hunt41-build: a pinned Battle Shout is reminded alone without rage"
	with(scenario, "WARRIOR", {}, function(ns, w, db)
		local shout = ns.FindBuff("WARRIOR", "battleshout")
		for _, id in ipairs(shout.ranks) do w.known[id] = true end
		ns.ProbeCapabilities()
		db.ownBuffs.shoutAlone = true
		local function look(choice, noRage)
			db.buff.choice = choice
			for _, id in ipairs(shout.ranks) do w.unpaid[id] = noRage or nil end
			return (w.scan())
		end
		local auto, pinned = look("auto", true), look("battleshout", false)
		if not (auto:find("battleshout", 1, true) and pinned:find("battleshout", 1, true)) then
			return fail(scenario, "SKIPPED -- Automatic without rage: '" .. auto .. "'; pinned with rage: '" .. pinned .. "'")
		end
		local got = look("battleshout", true)
		if not got:find("battleshout", 1, true) then
			fail(scenario, "pinned and without rage the queue holds '" .. got .. "'; Automatic holds '" .. auto .. "'")
		end
	end)
end

-- 6. With nothing for others you can pay for, the scan has dropped everybody
-- for your own state, an own buff due or not: the cursor holds nobody.
do
	local scenario = "hunt41-build: out of mana for others, the cursor does not hold them over your own buff"
	with(scenario, "PRIEST", {}, function(ns, w, db)
		local fort, inner = learn(ns, w)
		if not inner then return end
		db.sources.self = true
		local function run(own)
			w.unpaid[fort] = nil
			w.me.auras = { [fort] = GetTime() + 1700, [inner] = not own and GetTime() + 1700 or nil }
			w.people.target = { name = "Anna", class = "MAGE", auras = {} }
			ns.ForgetAuraCache()
			w.tick(6)
			local before = w.macro()
			local button = ns.Prompt:GetButton()
			button.scripts.OnEnter(button)
			w.unpaid[fort] = true
			w.tick(5)
			local after = w.macro()
			button.scripts.OnLeave(button)
			w.tick(12)
			return before, after, w.macro()
		end
		-- The near miss: no own buff due, and the prompt lets go of her.
		local before, after = run(false)
		if not before:find("Fortitude", 1, true) or after:find("Fortitude", 1, true) then
			return fail(scenario, "SKIPPED -- with no own buff due: " .. before .. " then " .. after)
		end
		local later
		before, after, later = run(true)
		if not (before:find("Fortitude", 1, true) and later:find("Inner Fire", 1, true)) then
			return fail(scenario, "SKIPPED -- with Inner Fire due: " .. before .. ", later " .. later)
		end
		if after:find("Fortitude", 1, true) then
			fail(scenario, "five seconds after the mana went the press still runs " .. after)
		end
	end)
end
