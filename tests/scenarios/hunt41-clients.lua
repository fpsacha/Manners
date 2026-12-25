-- Hunt 41, the clients, the languages and the generated data:
--
--   * a debuff that harms the raid where it is lifted is one the cures leave
--     alone (Cures.lua, DENY): Forever's Umbral Mark and Lunar Mark, the
--     Noxious Poison it shares with Classic Era, and Ionization on Mists,
--     beside the ones listed already;
--   * a flask whose own words say it only works in some places goes after every
--     other (tools/make_consumables.py, AREA_ONLY): Blade's Edge's Unstable
--     Flasks too, not Shattrath's alone; and a food the same;
--   * Mists and retail have no class trainer to send a new character to;
--   * a client without secret restrictions hides nobody's buffs, and no page
--     says it does.
--
-- Every scenario name starts with "hunt41-clients:".

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt = H.strangers, H.freshPrompt

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

local TOUCHED = { "C_Item", "UnitInParty", "IsUsableSpell", "IsUsableItem", "UnitLevel", "IsSpellKnown", "IsPlayerSpell", "IsMounted", "IsResting",
	"C_UnitAuras", "IsInInstance", "C_Container" }

-- `body` with these globals in place, and every one put back after.
local function with(scenario, flavour, class, globals, body)
	Mock.reset()
	Mock.setFlavour(flavour)
	Mock.class = class
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	for name, value in pairs(globals) do rawset(_G, name, value) end
	local undo = strangers({})
	local ok, err = pcall(function()
		local ns = load(scenario)
		if ns then
			body(ns)
			noErrors(scenario, ns)
		end
	end)
	undo()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

---------------------------------------------------------------------------
-- a flask that works in some places only
---------------------------------------------------------------------------

-- The item your own flask (or `family`) reminder offers out of these bags, out in the world.
local function flask(scenario, flavour, level, bags, body, family)
	local no = function() return false end
	with(scenario, flavour, "WARRIOR", {
		C_Item = {
			GetItemCount = function(id) return bags[id] or 0 end,
			GetItemNameByID = function(id) return "Item " .. id end,
			RequestLoadItemDataByID = function() end,
			GetItemIconByID = function(id) return 7100000 + id end,
			GetItemInfoInstant = function(id) return id, "Consumable", "", "", 7100000 + id, 0, 2 end,
			IsUsableItem = function() return true, false end,
		},
		C_Container = { GetItemCooldown = function() return 0, 0 end },
		UnitLevel = function(unit) return unit == "player" and level or 12 end,
		IsMounted = no, IsResting = no, IsSpellKnown = no, IsPlayerSpell = no,
		IsInInstance = function() return false, "none" end,
		C_UnitAuras = setmetatable({ GetUnitAuraBySpellID = function() end, GetAuraDataBySpellName = function() end },
			{ __index = C_UnitAuras }),
	}, function(ns)
		Mock.playerHeld = {}
		freshPrompt(ns, scenario)
		Mock.playerHeld = {}
		ns.db.profile.sources.self = true
		ns.db.profile.ownBuffs.inCities = true
		ns.db.profile.ownBuffs.pick[family or "flask"] = "auto"
		ns.ForgetScrolls()
		local offered
		for _, entry in ipairs(ns.BuildQueue()) do
			if entry.reason == "self" then offered = entry.buff and entry.buff.key break end
		end
		body(tostring(offered))
	end)
	Mock.playerHeld = nil
end

for _, client in ipairs({ { "tbc", 70 }, { "mists", 90 } }) do
	local flavour, level = client[1], client[2]
	-- 13510 Flask of the Titans works everywhere.
	do
		local scenario = "hunt41-clients: an Unstable Flask waits behind one that works everywhere (" .. flavour .. ")"
		flask(scenario, flavour, level, { [13510] = 1 }, function(got)
			if not got:find("13510", 1, true) then fail(scenario, "SKIPPED -- the Flask of the Titans alone is not offered: " .. got) end
		end)
		-- The near miss: Shattrath's flasks, whose words the generator knows.
		flask(scenario, flavour, level, { [32901] = 1, [13510] = 1 }, function(got)
			if not got:find("13510", 1, true) then fail(scenario, "Shattrath's flask came first: " .. got) end
		end)
		flask(scenario, flavour, level, { [32597] = 1, [13510] = 1 }, function(got)
			if not got:find("13510", 1, true) then
				fail(scenario, "out in the world, with a Flask of the Titans in the bags, offered " .. got
					.. ", which only works in Blade's Edge's plateaus and Gruul's Lair")
			end
		end)
	end
end

-- Forever's Sweetpaw Jam gives nothing but speed, "while in Hyjal"; 13934 is a food for every place.
do
	local scenario = "hunt41-clients: a food that works in one zone waits behind one that works everywhere (camelot)"
	flask(scenario, "camelot", 60, { [13934] = 1 }, function(got)
		if not got:find("13934", 1, true) then fail(scenario, "SKIPPED -- the food alone is not offered: " .. got) end
	end, "food")
	flask(scenario, "camelot", 60, { [267341] = 1, [13934] = 1 }, function(got)
		if not got:find("13934", 1, true) then fail(scenario, "offered " .. got .. ", whose speed is for Hyjal alone") end
	end, "food")
end

---------------------------------------------------------------------------
-- where a new character's first buff comes from
---------------------------------------------------------------------------

for _, case in ipairs({ { "mists", false }, { "mainline", false }, { "vanilla", true }, { "tbc", true }, { "camelot", true } }) do
	local flavour, trainer = case[1], case[2]
	local scenario = "hunt41-clients: a new mage is sent to a trainer only where one teaches the buff (" .. flavour .. ")"
	local no = function() return false end
	with(scenario, flavour, "MAGE", { IsSpellKnown = no, IsPlayerSpell = no }, function(ns)
		freshPrompt(ns, scenario)
		ns.ProbeCapabilities()
		if not ns.FirstBuffToLearn() then return fail(scenario, "SKIPPED -- nothing is left to learn") end
		ns.db.char.welcomed, ns.db.char.welcomeWaits = nil, nil
		Mock.printed = {}
		ns.Welcome()
		local said = table.concat(Mock.printed, " / ")
		local note = ns.optionsTable.args.who.args.autoNote.name
		if type(note) == "function" then note = note() end
		if not said:find("once you learn", 1, true) then fail(scenario, "SKIPPED -- no waiting line: " .. said) end
		if (said:find("trainer", 1, true) ~= nil) ~= trainer then fail(scenario, "the greeting says: " .. said) end
		if (tostring(note):find("trainer", 1, true) ~= nil) ~= trainer then fail(scenario, "Who to buff says: " .. tostring(note)) end
	end)
end

---------------------------------------------------------------------------
-- what goes off where it is lifted
---------------------------------------------------------------------------

-- Each by the client's own words (Spell.AuraDescription_lang), its kind from
-- SpellCategories.DispelType; `spell` is the class's cure for that kind, and
-- `listed` one of the same kind Cures.lua leaves alone already, or nil.
local LEFT = {
	-- "Upon removal, an Umbral Void forms ... Any player that touches the Void is instantly killed."
	{ "Umbral Mark", "camelot", "PRIEST", 988, 1271352, "Magic", 427717 },
	-- "Upon removal, a collapsing star forms."
	{ "Lunar Mark", "camelot", "PRIEST", 988, 1271351, "Magic", 427717 },
	-- "Leaves behind a pool of noxious poison when removed."
	{ "Noxious Poison", "camelot", "DRUID", 8946, 1233901, "Poison", 16468 },
	{ "Noxious Poison", "vanilla", "DRUID", 8946, 1233901, "Poison", 16468 },
	-- "Upon removal, inflicts ... Nature damage to players within ... yards."
	{ "Ionization", "mists", "PRIEST", 527, 138732, "Magic", 138609 },
}

for _, case in ipairs(LEFT) do
	local name, flavour, class, spell, id, kind, listed = unpack(case)
	local scenario = ("hunt41-clients: %s is left alone, as others that go off when lifted are (%s)"):format(name, flavour)
	local knows = function(which) return which == spell end
	local worn
	local base = C_UnitAuras
	with(scenario, flavour, class, {
		IsSpellKnown = knows, IsPlayerSpell = knows,
		UnitInParty = function(unit) return type(unit) == "string" and unit:find("^party%d+$") ~= nil end,
		C_UnitAuras = setmetatable({ GetAuraDataByIndex = function(unit, index, filter)
			if filter ~= "HARMFUL" then return base.GetAuraDataByIndex(unit, index, filter) end
			if unit ~= "party1" or index ~= 1 then return nil end
			return { name = "Aura " .. worn, spellId = worn, dispelName = kind, expirationTime = Mock.now + 60,
				duration = 60, isHarmful = true, auraInstanceID = 9001 }
		end }, { __index = base }),
	}, function(ns)
		Mock.groupSize = 2
		local undo = strangers({ party1 = { "Gwen", "Hale" } })
		freshPrompt(ns, scenario)
		local sources = ns.db.profile.sources
		sources.group, sources.strangers, sources.self, sources.cures = true, false, false, true
		ns.ProbeCapabilities()
		local function offered(which)
			worn = which
			Mock.advance(4)
			for _, entry in ipairs(ns.BuildQueue()) do
				if entry.cure == kind then return true end
			end
			return false
		end
		if not offered(90000) then fail(scenario, "SKIPPED -- a plain debuff of the kind is offered no cure") end
		if offered(listed) then fail(scenario, "SKIPPED -- " .. listed .. " is on the list and was offered") end
		if offered(id) then fail(scenario, ("%s (%d) was offered its cure"):format(name, id)) end
		undo()
	end)
end

---------------------------------------------------------------------------
-- a client that hides nothing
---------------------------------------------------------------------------

-- Blizzard's own words for C_Secrets.HasSecretRestrictions: "If false, all APIs that are tagged as potentially
-- returning secrets will never do so" (SecretPredicateAPIDocumentation.lua).
for _, case in ipairs({ { "vanilla", false }, { "tbc", false }, { "mists", false }, { "camelot", true }, { "mainline", true } }) do
	local flavour, hides = case[1], case[2]
	local scenario = "hunt41-clients: only a client that hides buffs is said to (" .. flavour .. ")"
	with(scenario, flavour, "MAGE", {}, function(ns)
		freshPrompt(ns, scenario)
		ns.ProbeCapabilities()
		if (ns.caps.secretRestrictions == true) ~= hides then
			return fail(scenario, "SKIPPED -- the client says of its restrictions " .. tostring(ns.caps.secretRestrictions))
		end
		local function text(value) if type(value) == "function" then value = value() end return tostring(value) end
		local facts = text(ns.optionsTable.args.diagnostics.args.facts.name):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
		local answer = facts:match("The game hides some buffs%s+(%a+)")
		if answer ~= (hides and "yes" or "no") then fail(scenario, "Diagnostics: the game hides some buffs " .. tostring(answer)) end
		local def = ns.optionsTable.args.when.args.verifiedOnly
		if (def.hidden() ~= true) ~= hides then
			fail(scenario, "When I hold back shows: " .. text(def.name) .. ": " .. text(def.desc))
		end
	end)
end
