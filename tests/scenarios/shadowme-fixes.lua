-- Shadow Protection held to yourself (Buffs.lua, meChoice; Who to buff, Offer
-- to: Only me; asked for on Discord): with it, nobody else is offered the buff,
-- the party and passers-by included; by default everybody is.
--
-- Every scenario name starts with "shadowme-fix:" so a mutation can name the
-- one that has to catch it.

local dir, H = ...
local fail, load = H.fail, H.load

local PARTY = { party1 = { "Gwen", "Hale" }, party2 = { "Bram", "Oake" } }
local STRANGER = { "Anna", "Aim" }
local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "UnitInParty", "UnitClass" }

local function filed(pair)
	return Mock.surnames and (pair[1] .. " " .. pair[2]) or pair[1]
end

local function session(scenario, setup, body)
	Mock.reset()
	Mock.class = "PRIEST"
	Mock.groupSize = 3
	local names = { nameplate1 = STRANGER }
	for token, pair in pairs(PARTY) do names[token] = pair end
	local restore = H.strangers(names)
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		local shadow = ns.FindBuff("PRIEST", "shadow")
		if not shadow then return end
		local known = {}
		for _, id in ipairs(shadow.ranks) do known[id] = true end
		rawset(_G, "IsSpellKnown", function(id) return known[id] == true end)
		rawset(_G, "IsPlayerSpell", function(id) return known[id] == true end)
		rawset(_G, "UnitClass", function(unit)
			if unit == "player" then return saved.UnitClass(unit) end
			return "Mage", "MAGE", 8
		end)
		rawset(_G, "UnitInParty", function(unit)
			return type(unit) == "string" and unit:find("^party%d") ~= nil
		end)
		H.freshPrompt(ns, scenario)
		local db = ns.db.profile
		db.sources.strangers, db.sources.group, db.sources.asked, db.sources.self = true, true, true, false
		db.buff.optIn.shadow = true
		if setup then setup(ns) end
		ns.Guard("probe", ns.ProbeCapabilities)
		body(ns)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	restore()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function offers(ns)
	Mock.advance(4)
	local out = {}
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.reason ~= "self" then out[entry.name] = entry.buff and entry.buff.key end
	end
	return out
end

do
	local scenario = "shadowme-fix: with nothing chosen, the party is offered Shadow Protection"
	session(scenario, nil, function(ns)
		local out = offers(ns)
		if out[filed(PARTY.party1)] ~= "shadow" then
			fail(scenario, "SKIPPED -- the party was offered " .. tostring(out[filed(PARTY.party1)]) .. ", not Shadow Protection")
		end
	end)
end

do
	local scenario = "shadowme-fix: held to me, nobody else is offered Shadow Protection"
	session(scenario, function(ns) ns.db.profile.buff.meOnly = { shadow = true } end, function(ns)
		local out = offers(ns)
		for _, pair in ipairs({ PARTY.party1, PARTY.party2, STRANGER }) do
			if out[filed(pair)] then
				fail(scenario, filed(pair) .. " was offered " .. tostring(out[filed(pair)]))
			end
		end
	end)
end

do
	local scenario = "shadowme-fix: the choice is on Who to buff for Shadow Protection"
	session(scenario, nil, function(ns)
		local option = H.findOption(ns.optionsTable, "me_shadow")
		if not option then fail(scenario, "no Offer to for Shadow Protection") return end
		option.set({ "me_shadow" }, "me")
		if not ns.db.profile.buff.meOnly.shadow then fail(scenario, "Only me wrote nothing") end
		if option.get({ "me_shadow" }) ~= "me" then fail(scenario, "it reads " .. tostring(option.get({ "me_shadow" }))) end
		option.set({ "me_shadow" }, "all")
		if ns.db.profile.buff.meOnly.shadow ~= nil then fail(scenario, "Everyone left a key behind") end
	end)
end
