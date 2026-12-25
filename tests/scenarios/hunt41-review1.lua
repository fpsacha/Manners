-- Review of the first wave of hunt 41: two places the fixes left out. A favour
-- whose missing buff is only out of mana, once its giver is out of sight; and a
-- paladin's own blessing at a lower rank, with that blessing switched off or
-- not payable just now.
--
-- Every scenario name starts with "hunt41-review1:".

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

-- 1. The giver was read lacking a buff you had not the mana for, and is out of
-- sight when it comes back: the favour is still owed, so it is still offered.
for _, case in ipairs({ { "Divine Spirit", SPIRIT, FORT }, { "Fortitude", FORT, SPIRIT } }) do
	local scenario = "hunt41-review1: a favour whose " .. case[1]
		.. " was only out of mana is offered once it is back, the giver out of sight"
	with(scenario, "PRIEST", { FORT, SPIRIT }, function(ns, w, db)
		if noSpirit(ns) then return end
		db.sources.self = false
		local anna = w.full("Anna")
		local function run(short)
			wipe(ns.owed)
			wipe(ns.passersBy)
			w.people.nameplate1 = { name = "Anna", class = "MAGE", auras = { [case[3]] = GetTime() + 1200 } }
			w.owe("Anna", "MAGE")
			w.unpaid[case[2]] = short or nil
			w.scan()
			w.people.nameplate1 = nil
			w.unpaid[case[2]] = nil
			local offered = w.scan()
			return offered, ns.owed[anna] ~= nil
		end
		-- The near miss: the same, with the mana there all along.
		local want = run(false)
		if want == "" then return fail(scenario, "SKIPPED -- with the mana all along nothing is offered") end
		local got, owed = run(true)
		if not owed then return fail(scenario, "SKIPPED -- the favour was let go") end
		if got ~= want then
			fail(scenario, ("still owed, and offered '%s' where '%s' was with the mana all along"):format(got, want))
		end
	end)
end

-- 2. Your own Wisdom on somebody, a rank under your best: any other blessing
-- takes it off, whether Wisdom is ticked, unticked or not payable just now.
for _, how in ipairs({ "unticked", "out of mana" }) do
	local scenario = "hunt41-review1: your own lower rank of Wisdom is not replaced with Wisdom " .. how
	with(scenario, "PALADIN", {}, function(ns, w, db)
		local wisdom = ns.FindBuff("PALADIN", "wisdom")
		if not wisdom or #wisdom.ranks < 2 then return end
		for _, buff in ipairs(ns.GetClassBuffs("PALADIN")) do
			for _, id in ipairs(buff.ranks) do w.known[id] = true end
		end
		ns.ProbeCapabilities()
		db.sources.self = false
		local best, low = wisdom.ranks[1], wisdom.ranks[1]
		for _, id in ipairs(wisdom.ranks) do
			local at = ns.RankLevel(id) or 0
			if at > (ns.RankLevel(best) or 0) then best = id end
			if at < (ns.RankLevel(low) or 0) then low = id end
		end
		if best == low then return end
		local worn
		C_UnitAuras.GetUnitAuraBySpellID = function(unit, id)
			if unit == "party1" and id == worn then
				return { spellId = id, expirationTime = GetTime() + 250, duration = 300, auraInstanceID = 5, sourceUnit = "player" }
			end
		end
		w.group = 2
		w.people.party1 = { name = "Gwen", class = "PRIEST" }
		worn = low
		local ticked = w.scan()
		if how == "unticked" then db.buff.skip.wisdom = true
		else for _, id in ipairs(wisdom.ranks) do w.unpaid[id] = true end end
		-- The near misses: your best rank, and nothing worn.
		worn = best
		local covered = w.scan()
		worn = nil
		local bare = w.scan()
		if not ticked:find("wisdom", 1, true) or covered ~= "" or bare == "" then
			return fail(scenario, ("SKIPPED -- ticked '%s', best rank '%s', bare '%s'"):format(ticked, covered, bare))
		end
		worn = low
		local got = w.scan()
		if got ~= "" then
			fail(scenario, "Gwen wears your own Wisdom and is offered " .. got .. ", which takes it off; expected nothing")
		end
	end)
end
