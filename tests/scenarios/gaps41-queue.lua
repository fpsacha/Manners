-- Behaviour no test noticed the loss of (audit 41): who the walk of Queue.lua
-- lets through and in which order, what Core.lua answers for you and for a
-- blessing, the repairs of a saved profile, and the sharing of a group. Each
-- check was found by a small fault put in on purpose that every suite missed.
--
-- Every scenario checks the state next to it that works first, and says SKIPPED
-- when that one does not answer as it should.
--
-- Every scenario name starts with "gaps41-queue:" so the mutations in
-- tests/mutations/gaps41-queue.py can name the one that has to catch them.

local dir, H = ...
local fail, load = H.fail, H.load

-- Whose aura it is: ours, or another player's, as a unit token the client gives
-- for a caster it can name (AuraData.sourceUnit).
local OURS, THEIRS = "player", "nameplate9"

local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "UnitClass", "UnitPowerMax", "UnitInParty", "UnitLevel",
	"C_UnitAuras", "C_TooltipInfo", "C_Spell", "GetGuildInfo", "CraftFrame", "GetShapeshiftForm", "GetShapeshiftFormInfo",
	"IsInInstance", "UnitGUID", "GetItemCount", "C_Item" }

local NO_MANA = { WARRIOR = true, ROGUE = true, DEATHKNIGHT = true }

-- One session on env.client as env.class at env.level, everybody else in
-- env.units (token -> { first, surname, class =, role = }), wearing
-- env.wears[token][spell id] = { src =, left =, dur = } (left 0 for no timer:
-- AuraData.expirationTime and duration are 0 then). env.keys: the buffs known.
local function session(scenario, env, body)
	Mock.reset()
	Mock.setFlavour(env.client)
	Mock.class = env.class
	env.level = env.level or 60
	env.wears = {}
	local names, party = {}, 0
	Mock.roles = {}
	for token, unit in pairs(env.units) do
		names[token] = { unit[1], unit[2] }
		Mock.roles[token] = unit.role
		if token:find("^party") then party = party + 1 end
	end
	Mock.groupSize = party > 0 and party + 1 or 0
	-- env.raid: the subgroup of each raider, the first of them you.
	if env.raid then Mock.raid = { size = #env.raid, player = 1, subgroups = env.raid } end
	local restoreUnits = H.strangers(names)
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local known = {}
	local function isKnown(id) return known[id] == true end
	rawset(_G, "IsSpellKnown", isKnown)
	rawset(_G, "IsPlayerSpell", isKnown)
	rawset(_G, "UnitClass", function(unit)
		local who = env.units[unit]
		if who then return who.class, who.class end
		return saved.UnitClass(unit)
	end)
	rawset(_G, "UnitPowerMax", function(unit, power)
		local who = env.units[unit]
		if who then return NO_MANA[who.class] and 0 or 1000 end
		return saved.UnitPowerMax(unit, power)
	end)
	rawset(_G, "UnitLevel", function(unit)
		return env.units[unit] and env.units[unit].level or env.level
	end)
	rawset(_G, "UnitInParty", function(unit)
		if unit == "player" then return party > 0 end
		return type(unit) == "string" and unit:find("^party%d") ~= nil
	end)
	local base = C_UnitAuras
	rawset(_G, "C_UnitAuras", setmetatable({
		GetUnitAuraBySpellID = function(unit, spellId)
			local worn = env.wears[unit] and env.wears[unit][spellId]
			if not worn then
				-- You wear nothing either, whatever the mock would say of you.
				if env.units[unit] or unit == "player" then return nil end
				return base.GetUnitAuraBySpellID(unit, spellId)
			end
			if worn == "secret" then return Mock.secretOf("table") end
			local left = worn.left or 1500
			return { spellId = spellId, auraInstanceID = 77, sourceUnit = worn.src,
				expirationTime = left > 0 and Mock.now + left or 0,
				duration = left > 0 and (worn.dur or 1800) or 0 }
		end,
		-- env.debuffs[token]: the kind of the one harmful aura on them.
		GetAuraDataByIndex = function(unit, index, filter)
			local kind = filter == "HARMFUL" and env.debuffs and env.debuffs[unit]
			if filter ~= "HARMFUL" then return base.GetAuraDataByIndex(unit, index, filter) end
			if not kind or index > 1 then return nil end
			return { name = kind .. " thing", spellId = 90000, dispelName = kind, isHarmful = true,
				expirationTime = Mock.now + 60, duration = 60, auraInstanceID = 9001 }
		end,
	}, { __index = base }))
	if env.globals then env.globals(saved) end

	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		for _, key in ipairs(env.keys) do
			local buff = ns.FindBuff(env.class, key)
			if not buff then fail(scenario, "SKIPPED -- no " .. key .. " for a " .. env.class) return end
			for _, id in ipairs(buff.ranks) do
				if (ns.RankLevel(id) or 1) <= env.level then known[id] = true end
			end
		end
		for _, id in ipairs(env.spells or {}) do known[id] = true end
		H.freshPrompt(ns, scenario)
		local db = ns.db.profile
		db.sources.self = false
		db.sources.group = true
		db.sources.strangers = true
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.addon:Tick()
		body(ns, db)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	restoreUnits()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function filed(env, token)
	local unit = env.units[token]
	return Mock.surnames and (unit[1] .. " " .. unit[2]) or unit[1]
end

-- What a scan offers the person behind a token: the buff's key, or "nothing".
local function offered(ns, env, token)
	Mock.advance(4)
	for _, entry in ipairs((ns.BuildQueue())) do
		if entry.name == filed(env, token) then return entry.buff and entry.buff.key or "?", entry.reason end
	end
	return "nothing"
end

-- The whole queue by name, and as a list.
local function queue(ns, seconds)
	Mock.advance(seconds or 4)
	local list, byName = ns.BuildQueue(), {}
	for _, entry in ipairs(list) do byName[entry.name] = entry end
	return byName, list
end

local function names(list)
	local out = {}
	for _, entry in ipairs(list) do out[#out + 1] = entry.name end
	return table.concat(out, ", ")
end

-- ------------------------------------------------ who the walk lets through
do
	local scenario = "gaps41-queue: a switch for one kind of person leaves the others alone"
	local env = { client = "camelot", class = "MAGE", keys = { "intellect" }, units = {
		nameplate1 = { "Anna", "Aim", class = "MAGE" },
		nameplate2 = { "Omar", "Owed", class = "PRIEST" },
		party1 = { "Gwen", "Hale", class = "PRIEST" },
		party2 = { "Olga", "Owe", class = "PRIEST" },
	} }
	session(scenario, env, function(ns, db)
		local anna, omar, gwen, olga = filed(env, "nameplate1"), filed(env, "nameplate2"), filed(env, "party1"), filed(env, "party2")
		H.owe(ns, omar)
		H.owe(ns, olga)
		local all, list = queue(ns)
		if not (all[anna] and all[omar] and all[gwen] and all[olga]) then
			fail(scenario, "SKIPPED -- not everybody is offered to begin with: " .. names(list))
			return
		end
		-- My group off: the group alone goes, and not the member you owe.
		db.sources.group = false
		all, list = queue(ns)
		if all[gwen] then fail(scenario, "My group off, and a member is offered") end
		if not all[anna] then fail(scenario, "My group off took a passer-by out: " .. names(list)) end
		if not all[omar] then fail(scenario, "My group off took a stranger you owe out: " .. names(list)) end
		if not all[olga] then fail(scenario, "My group off took a member you owe out: " .. names(list)) end
		db.sources.group = true
		-- How near a passer-by must be: nobody else is measured by it.
		local near = ns.NearEnough
		ns.NearEnough = function() return false end
		all, list = queue(ns)
		ns.NearEnough = near
		if all[anna] then fail(scenario, "SKIPPED -- a passer-by too far off is offered") end
		if not (all[gwen] and all[omar]) then
			fail(scenario, "the distance for passers-by held back the group or a favour owed: " .. names(list))
		end
	end)
end

-- "Prefer my target": only while they miss the buff. One it is merely running
-- out on waits behind whoever has none.
do
	local scenario = "gaps41-queue: a target whose buff only runs low keeps its place"
	local env = { client = "camelot", class = "MAGE", keys = { "intellect" }, units = {
		target = { "Tess", "Target", class = "PRIEST" },
		party1 = { "Gwen", "Hale", class = "PRIEST" },
	} }
	session(scenario, env, function(ns, db)
		db.priority.target = true
		db.filters.whenBuffed = "refresh"
		local tess, gwen = filed(env, "target"), filed(env, "party1")
		local all, list = queue(ns)
		if not (list[1] and list[1].name == tess and all[gwen]) then
			fail(scenario, "SKIPPED -- a target with no buff does not come first: " .. names(list))
			return
		end
		env.wears.target = {}
		for _, id in ipairs(ns.FindBuff("MAGE", "intellect").ranks) do env.wears.target[id] = { src = OURS, left = 10 } end
		ns.ForgetUnitAuras(ns.plain(UnitGUID("target")))
		all, list = queue(ns)
		if not (all[tess] and all[tess].remaining) then
			fail(scenario, "SKIPPED -- a target running low is not offered a top-up: " .. names(list))
		elseif all[tess].reason == "target" or list[1].name ~= gwen then
			fail(scenario, "a target who still wears it passed a party member with none: " .. names(list))
		end
	end)
end

-- ------------------------------------------------ a cure stands on its own switch
for _, case in ipairs({
	{ label = "only the passers-by I target", set = function(db) db.filters.passersPicked = true end },
	{ label = "nothing else to give", keys = {} },
	{ label = "buffs that reach only the group", client = "vanilla", class = "PALADIN", keys = { "salvation" },
		spell = 4987, kind = "Magic" },
}) do
	local scenario = "gaps41-queue: a cure for a passer-by is offered (" .. case.label .. ")"
	local env = { client = case.client or "camelot", class = case.class or "MAGE", keys = case.keys or { "intellect" },
		spells = { case.spell or 475 }, debuffs = {}, units = {
		nameplate1 = { "Anna", "Aim", class = "MAGE" },
	} }
	session(scenario, env, function(ns, db)
		db.sources.cures, db.sources.curesStrangers = true, true
		if case.set then case.set(db) end
		ns.Guard("probe", ns.ProbeCapabilities)
		local anna = filed(env, "nameplate1")
		local all = queue(ns)
		if all[anna] then fail(scenario, "SKIPPED -- she is offered something with nothing to cure") return end
		env.debuffs.nameplate1 = case.kind or "Curse"
		ns.ForgetUnitAuras(ns.plain(UnitGUID("nameplate1")))
		all = queue(ns)
		if not (all[anna] and all[anna].cure) then fail(scenario, "the cure is not offered") end
	end)
end

-- ------------------------------------------------ people remembered, people owed
do
	local scenario = "gaps41-queue: Might and a mage who has walked on"
	local env = { client = "camelot", class = "PALADIN", keys = { "might" }, units = {
		nameplate1 = { "Anna", "Aim", class = "MAGE" },
		nameplate2 = { "Wulf", "War", class = "WARRIOR" },
	} }
	session(scenario, env, function(ns, db)
		db.buff.skipCasters = false
		db.filters.relevantOnly = false
		local anna, wulf = filed(env, "nameplate1"), filed(env, "nameplate2")
		local all, list = queue(ns)
		if not (all[anna] and all[wulf]) then
			fail(scenario, "SKIPPED -- the two are not offered Might while in sight: " .. names(list))
			return
		end
		local kept = {}
		local function gone()
			for token in pairs(env.units) do
				kept[token] = kept[token] or Mock.unitNames[token]
				Mock.unitNames[token] = nil
				ns.addon:NAME_PLATE_UNIT_REMOVED("NAME_PLATE_UNIT_REMOVED", token)
			end
		end
		gone()
		all, list = queue(ns, 1)
		if not all[wulf] then
			fail(scenario, "SKIPPED -- nobody is remembered: " .. names(list))
		elseif not all[anna] then
			fail(scenario, "with the switch off, a mage remembered lost her Might: " .. names(list))
		end
		-- Owed, and nowhere in sight: the switch holds for her there too.
		wipe(ns.passersBy)
		H.owe(ns, anna)
		H.owe(ns, wulf)
		ns.owed[anna].class, ns.owed[wulf].class = "MAGE", "WARRIOR"
		all, list = queue(ns, 1)
		if not (all[anna] and all[wulf]) then
			fail(scenario, "SKIPPED -- a favour owed out of sight is not offered: " .. names(list))
			return
		end
		db.buff.skipCasters = true
		all, list = queue(ns, 1)
		if not all[wulf] then fail(scenario, "a warrior owed lost his Might: " .. names(list)) end
		if all[anna] then fail(scenario, "Might is offered to a mage out of sight with the switch on") end
	end)
end

-- "buff pls" names no buff: the offer keeps to your own rules.
do
	local scenario = "gaps41-queue: a buff held to my group, and a stranger who asks for any"
	local env = { client = "camelot", class = "MAGE", keys = { "intellect" }, units = {
		nameplate1 = { "Anna", "Aim", class = "MAGE" }, party1 = { "Gwen", "Hale", class = "PRIEST" },
	} }
	session(scenario, env, function(ns, db)
		local anna, gwen = filed(env, "nameplate1"), filed(env, "party1")
		local asked = ns.AskedFor
		local byName = false
		ns.AskedFor = function(unit, full, now, candidates, askOnly)
			if full == anna then return candidates, byName end
			return asked(unit, full, now, candidates, askOnly)
		end
		local all = queue(ns)
		if not (all[anna] and all[anna].reason == "asked") then
			fail(scenario, "SKIPPED -- she did not ask") ns.AskedFor = asked return
		end
		db.buff.groupHeld = { intellect = true }
		all = queue(ns)
		if not all[gwen] then fail(scenario, "SKIPPED -- the group is not offered it") end
		if all[anna] then fail(scenario, "held to the group, and offered to a stranger who named no buff") end
		byName = true
		all = queue(ns)
		if not all[anna] then fail(scenario, "asked for by name it is not offered") end
		ns.AskedFor = asked
	end)
end

-- ------------------------------------------------ the classic Craft window
do
	local scenario = "gaps41-queue: the prompt hides while the classic Craft window is open"
	local env = { client = "vanilla", class = "MAGE", keys = { "intellect" }, units = {
		nameplate1 = { "Anna", "Aim", class = "MAGE" },
	} }
	session(scenario, env, function(ns, db)
		db.filters.hideCrafting = true
		local open = false
		rawset(_G, "CraftFrame", { IsShown = function() return open end })
		if offered(ns, env, "nameplate1") == "nothing" then
			fail(scenario, "nothing is offered with the Craft window closed")
		end
		open = true
		if offered(ns, env, "nameplate1") ~= "nothing" then fail(scenario, "somebody is offered over the open Craft window") end
	end)
end

-- ------------------------------------------------ a paladin's walk
do
	local scenario = "gaps41-queue: a paladin's blessing on somebody, and what comes after it"
	local env = { client = "camelot", class = "PALADIN", keys = { "might", "kings", "wisdom" }, units = {
		nameplate1 = { "Wulf", "War", class = "WARRIOR" },
	} }
	session(scenario, env, function(ns, db)
		db.buff.leaveBlessed = false
		db.buff.kingsFirst = false
		db.filters.relevantOnly = false
		local function worn(keys)
			env.wears.nameplate1 = {}
			for key, w in pairs(keys) do
				local best = 0
				for _, id in ipairs(ns.FindBuff("PALADIN", key).ranks) do
					local level = ns.RankLevel(id) or 1
					if level <= 60 and level > best then best = level env.wears.nameplate1.id = id end
				end
				env.wears.nameplate1[env.wears.nameplate1.id] = w
				env.wears.nameplate1.id = nil
			end
			ns.ForgetUnitAuras(ns.plain(UnitGUID("nameplate1")))
		end
		-- Yours, and running out.
		worn({ might = { src = OURS, left = 10 } })
		db.filters.whenBuffed = "refresh"
		local got = offered(ns, env, "nameplate1")
		if got ~= "might" then fail(scenario, "SKIPPED -- Refresh offers no top-up of your Might: " .. got) end
		db.filters.whenBuffed = "skip"
		got = offered(ns, env, "nameplate1")
		if got ~= "nothing" then fail(scenario, "told to skip who is buffed, and offered " .. got .. " over your Might") end
		-- Every one of them from other paladins, and you owe him: the first of the order.
		local first
		worn({})
		first = offered(ns, env, "nameplate1")
		db.filters.repayCovered = true
		H.owe(ns, filed(env, "nameplate1"))
		worn({ might = { src = THEIRS }, kings = { src = THEIRS }, wisdom = { src = THEIRS } })
		got = offered(ns, env, "nameplate1")
		if got == "nothing" then fail(scenario, "SKIPPED -- owed, he is offered nothing over other paladins' blessings")
		elseif got ~= first then fail(scenario, "over other paladins' blessings " .. got .. " is offered, not " .. first) end
		wipe(ns.owed)
		-- The one a press has just gone to is not offered again, nor the next in its place.
		worn({})
		ns.MarkSkipped(filed(env, "nameplate1"), first, 60)
		got = offered(ns, env, "nameplate1")
		if got ~= "nothing" then fail(scenario, first .. " was just skipped, and " .. got .. " is offered in its place") end
	end)
end

-- ------------------------------------------------ your own buffs
do
	local scenario = "gaps41-queue: your Inner Fire, by the time left, in Shadowform and after a loading screen"
	local env = { client = "vanilla", class = "PRIEST", keys = { "fortitude" }, units = {} }
	session(scenario, env, function(ns, db)
		local family = ns.FindOwnFamily("innerfire")
		local id = family and family.spells[1].ranks[#family.spells[1].ranks]
		if not id then fail(scenario, "SKIPPED -- a priest has no Inner Fire") return end
		local known, player = IsSpellKnown, IsPlayerSpell
		rawset(_G, "IsSpellKnown", function(s) return s == id or known(s) end)
		rawset(_G, "IsPlayerSpell", IsSpellKnown)
		db.sources.self = true
		db.ownBuffs.inCities = true
		db.buff.skip.fortitude = true
		ns.Guard("probe", ns.ProbeCapabilities)
		local function mine(left)
			env.wears.player = left and { [id] = { src = OURS, left = left, dur = 600 } } or {}
			ns.ForgetUnitAuras(ns.plain(UnitGUID("player")))
			ns.ownAurasChanged = true
			Mock.advance(4)
			for _, entry in ipairs((ns.BuildQueue())) do
				if entry.reason == "self" then return entry.buff.key end
			end
			return "nothing"
		end
		if mine() ~= "innerfire" then fail(scenario, "SKIPPED -- a missing Inner Fire is not offered: " .. mine()) return end
		if mine(500) ~= "nothing" then fail(scenario, "Inner Fire is offered with 500 seconds left") end
		db.filters.whenBuffed = "refresh"
		if mine(8) ~= "innerfire" then fail(scenario, "SKIPPED -- Refresh offers no top-up of Inner Fire: " .. mine(8)) end
		db.filters.whenBuffed, db.filters.selfTopUp = "skip", false
		if mine(8) ~= "nothing" then fail(scenario, "told not to refresh, Inner Fire is offered with 8 seconds left") end
		-- A form holds back the family of forms, and nothing else.
		local forms, info = GetNumShapeshiftForms, GetShapeshiftFormInfo
		rawset(_G, "GetNumShapeshiftForms", function() return 1 end)
		rawset(_G, "GetShapeshiftFormInfo", function() return 1, true, true, 15473 end)
		if mine() ~= "innerfire" then fail(scenario, "in Shadowform a missing Inner Fire is not offered") end
		rawset(_G, "GetNumShapeshiftForms", forms)
		rawset(_G, "GetShapeshiftFormInfo", info)
		-- The first moments after a loading screen the auras are not there yet.
		env.wears.player = {}
		Mock.advance(4)
		ns.enteredAt = GetTime()
		for _, entry in ipairs((ns.BuildQueue())) do
			if entry.reason == "self" then fail(scenario, "offered as the loading screen ends, with no aura read yet") end
		end
		if mine() ~= "innerfire" then fail(scenario, "not offered again four seconds after the loading screen") end
		rawset(_G, "IsSpellKnown", known)
		rawset(_G, "IsPlayerSpell", player)
	end)
end

-- Two elixirs to keep up, each with its own time: the one that ends first counts,
-- whichever of the two is read first. And one the client hides says nothing.
do
	local scenario = "gaps41-queue: of two elixirs kept up, the one that ends first says when"
	local env = { client = "camelot", class = "WARRIOR", keys = {}, units = {} }
	session(scenario, env, function(ns, db)
		local family = ns.FindOwnFamily("elixir")
		local a, b = family and family.spells[1], family and family.spells[2]
		if not b then fail(scenario, "SKIPPED -- no two elixirs on Forever") return end
		rawset(_G, "C_Item", {
			GetItemCount = function(id) return (id == a.item or id == b.item) and 5 or 0 end,
			GetItemNameByID = function(id) return "Item " .. id end,
			RequestLoadItemDataByID = function() end,
			GetItemIconByID = function(id) return 7100000 + id end,
			GetItemInfoInstant = function(id) return id, "Consumable", "", "", 7100000 + id, 0, 2 end,
		})
		db.ownBuffs.pick.elixir = "auto"
		db.ownBuffs.elixirKeep = { [a.key] = true, [b.key] = true }
		ns.ForgetScrolls()
		ns.addon:BAG_UPDATE_DELAYED()
		ns.Guard("probe", ns.ProbeCapabilities)
		local function verdict(first, second)
			env.wears.player = {}
			local function on(spell, left)
				if left then env.wears.player[spell.auras and spell.auras[1] or spell.ranks[1]] =
					left == "secret" and left or { src = OURS, left = left, dur = 3600 } end
			end
			on(a, first)
			on(b, second)
			ns.ForgetUnitAuras(ns.plain(UnitGUID("player")))
			ns.ownAurasChanged = true
			Mock.advance(4)
			local spell, has, left, why = ns.OwnVerdict(family, { name = "Mort", now = GetTime(), whenBuffed = "refresh", refreshUnder = 5 })
			return spell and spell.key or "nothing", has, left, why
		end
		if verdict(3000, 3000) ~= "nothing" then fail(scenario, "SKIPPED -- both on for long, and one is offered") return end
		if verdict(nil, 3000) ~= a.key then fail(scenario, "SKIPPED -- the first one gone is not offered: " .. verdict(nil, 3000)) return end
		for _, case in ipairs({ { 200, 3000 }, { 3000, 200 } }) do
			local _, has, left = verdict(case[1], case[2])
			if has ~= true or type(left) ~= "number" or left > 200 then
				fail(scenario, ("on for %d and %d seconds more, and the reminder counts %s"):format(case[1], case[2], tostring(left)))
			end
		end
		local got, _, _, why = verdict("secret", nil)
		if got ~= "nothing" then fail(scenario, "with one the client hides, " .. got .. " is offered (" .. tostring(why) .. ")") end
	end)
end

-- ------------------------------------------------ in a battleground
do
	local scenario = "gaps41-queue: a battleground, my own buffs first and the consumables button on"
	local env = { client = "camelot", class = "MAGE", keys = { "intellect" }, units = {
		party1 = { "Gwen", "Hale", class = "PRIEST" },
	} }
	session(scenario, env, function(ns, db)
		db.sources.self = true
		db.ownBuffs.inCities = true
		db.priority.self = true
		local food, first, second
		for _, family in ipairs(ns.GetOwnFamilies("MAGE") or {}) do
			if family.food then food = food or family
			elseif not ns.Battle.Extra(family) and not family.tracking then
				if not first then first = family elseif not second then second = family end
			end
		end
		if not (food and first and second) then fail(scenario, "SKIPPED -- not the families of a mage") return end
		local answers = {}
		ns.KnownOwnFamilies = function() return { food, first, second } end
		ns.OwnVerdict = function(family)
			local a = answers[family]
			if not a then return nil, true, nil, "up" end
			return family.spells[1], a.has, a.remaining, nil, nil, nil, 1800, 180, 1
		end
		rawset(_G, "IsInInstance", function() return true, "pvp" end)
		env.wears.player = {}
		for _, id in ipairs(ns.FindBuff("MAGE", "intellect").ranks) do env.wears.player[id] = { src = OURS } end
		local function mine()
			Mock.advance(4)
			for _, entry in ipairs((ns.BuildQueue())) do if entry.reason == "self" then return entry end end
		end
		answers[food] = { has = false }
		local me = mine()
		if not (me and me.buff == food.spells[1]) then fail(scenario, "SKIPPED -- food is not offered there") return end
		if me.priority ~= ns.Battle.EXTRAS then
			fail(scenario, "Myself first puts food ahead of the team, at " .. tostring(me.priority))
		end
		-- Two running low: the first of the order.
		answers[first], answers[second] = { has = true, remaining = 30 }, { has = true, remaining = 30 }
		me = mine()
		if not (me and me.buff == first.spells[1]) then fail(scenario, "of two running low the second is offered") end
		-- What the consumables button carries stays off the prompt.
		answers[first], answers[second] = nil, nil
		local apart = ns.ItemsApart
		ns.ItemsApart = function() return true end
		me = mine()
		ns.ItemsApart = apart
		if not ns.ItemFamily(food) then fail(scenario, "SKIPPED -- food is no family of items")
		elseif me then fail(scenario, "food is on the consumables button and on the prompt") end
		-- The lines that say what a battleground leaves out name only what is off.
		db.prompt.thankEmote, db.ownBuffs.itemsInDungeons = true, true
		for _, case in ipairs({ { key = "thank", words = "nobody is thanked" }, { key = "items", words = "consumables wait" } }) do
			for _, on in ipairs({ false, true }) do
				db.battle[case.key] = on
				local said = table.concat(ns.Battle.Lines(), "\n"):find(case.words, 1, true) ~= nil
				if said == on then
					fail(scenario, ("%s %s, and the report says %s"):format(case.key, on and "on" or "off",
						said and "it is held back" or "nothing"))
				end
			end
		end
	end)
end

-- ------------------------------------------------ a saved profile put right
do
	local scenario = "gaps41-queue: a value the settings do not know goes back to its default"
	local env = { client = "camelot", class = "PALADIN", keys = { "might" }, units = {} }
	session(scenario, env, function(ns, db)
		local default = ns.defaults.profile
		local cases = {
			{ "prompt", "format" }, { "prompt", "keycap" }, { "prompt", "fightButtons" },
			{ "sources", "courtesyAmount" }, { "speech", "mixedShare" }, { "ownBuffs", "petChoice" },
		}
		for _, c in ipairs(cases) do
			local want = default[c[1]][c[2]]
			db[c[1]][c[2]] = "nonsense {"
			if c[2] == "format" then db[c[1]][c[2]] = "   " end
			ns.ClampSettings()
			if db[c[1]][c[2]] ~= want then
				fail(scenario, ("%s.%s stays %s"):format(c[1], c[2], tostring(db[c[1]][c[2]])))
			end
		end
		db.menuView = "nonsense"
		ns.ClampSettings()
		if db.menuView ~= "full" then fail(scenario, "menuView stays " .. tostring(db.menuView)) end
		db.ownBuffs.petChoice = "pet:Mechanical Squirrel"
		ns.ClampSettings()
		if db.ownBuffs.petChoice ~= "pet:Mechanical Squirrel" then fail(scenario, "a pet picked by name was let go") end
		-- Too low, as too high.
		db.timing.scanInterval = -5
		ns.ClampSettings()
		if not (db.timing.scanInterval > 0) then fail(scenario, "a scan every " .. tostring(db.timing.scanInterval) .. " seconds is kept") end
		-- Half a position is none, whichever half is lost.
		for _, axis in ipairs({ "x", "y" }) do
			db.prompt.point, db.prompt.relPoint, db.prompt.x, db.prompt.y = "TOP", "TOP", 40, -40
			db.prompt[axis] = 0 / 0
			ns.ClampSettings()
			if db.prompt.x ~= default.prompt.x or db.prompt.y ~= default.prompt.y or db.prompt.point ~= default.prompt.point then
				fail(scenario, "with " .. axis .. " lost, the prompt stays at " .. tostring(db.prompt.x) .. ", " .. tostring(db.prompt.y))
			end
		end
	end)
end

do
	local scenario = "gaps41-queue: a prompt moved off one of the places is on none of them"
	local env = { client = "camelot", class = "MAGE", keys = { "intellect" }, units = {} }
	session(scenario, env, function(ns, db)
		local p = db.prompt
		for _, preset in ipairs(ns.POSITION_PRESETS) do
			ns.ApplyPositionPreset(preset.key)
			if ns.CurrentPositionPreset() ~= preset.key then fail(scenario, "SKIPPED -- " .. preset.key .. " is not known as itself") end
			for field, value in pairs({ x = preset.x + 30, y = preset.y + 30, relPoint = "LEFT", point = "LEFT" }) do
				local was = p[field]
				p[field] = value
				if ns.CurrentPositionPreset() then
					fail(scenario, "with another " .. field .. " it is still said to be at: " .. preset.name)
				end
				p[field] = was
			end
		end
	end)
end

-- ------------------------------------------------ two warrior shouts
do
	local scenario = "gaps41-queue: only Battle Shout waits for a fight in a dungeon"
	local env = { client = "tbc", class = "WARRIOR", level = 70, keys = { "battleshout", "commandingshout" }, units = {
		party1 = { "Gwen", "Hale", class = "WARRIOR" },
	} }
	session(scenario, env, function(ns, db)
		db.filters.relevantOnly = false
		local function what(skip)
			db.buff.skip = { [skip] = true }
			return (offered(ns, env, "party1"))
		end
		if what("commandingshout") ~= "battleshout" or what("battleshout") ~= "commandingshout" then
			fail(scenario, "SKIPPED -- the two shouts are not offered each: " .. what("commandingshout") .. ", " .. what("battleshout"))
			return
		end
		db.buff.shoutCombatInstances = true
		if what("commandingshout") ~= "nothing" then fail(scenario, "SKIPPED -- Battle Shout does not wait") end
		if what("battleshout") ~= "commandingshout" then fail(scenario, "Commanding Shout waits for a fight too") end
	end)
end

-- ------------------------------------------------ sharing the group
local function hello(ns, env, token, keys, class)
	ns.addon:CHAT_MSG_ADDON("CHAT_MSG_ADDON", "Manners", ns.Share.Text({ class = class or env.class, on = true, groups = 255,
		guid = ns.plain(UnitGUID(token)), keys = keys }), env.raid and "RAID" or "PARTY", filed(env, token), "", 0, 0, "", 0)
end

-- What this character says to the group: an answer the client leaves out is a
-- yes, and is not said again; a refusal is.
do
	local scenario = "gaps41-queue: a hello the client answers with nothing is said once"
	local env = { client = "camelot", class = "MAGE", keys = { "intellect" }, units = {
		party1 = { "Gwen", "Hale", class = "PRIEST" }, party2 = { "Bert", "Beside", class = "MAGE" },
	} }
	local chat = rawget(_G, "C_ChatInfo")
	local sent, answer = 0, nil
	rawset(_G, "C_ChatInfo", {
		SendAddonMessage = function(_, text) if text:find("^" .. "[%w]+;") then sent = sent + 1 end return answer end,
		RegisterAddonMessagePrefix = function() return 0 end,
		InChatMessagingLockdown = function() return false end,
	})
	session(scenario, env, function(ns)
		local function said(what)
			answer, sent = what, 0
			ns.Share.greeted, ns.Share.said, ns.Share.due, ns.Share.newcomer = false, nil, 0, false
			for _ = 1, 40 do Mock.advance(4) ns.Share:Tick(GetTime()) if ns.Share.greeted == false then ns.Share.due = 0 end end
			return sent
		end
		local refused = said(3)
		if refused < 2 then fail(scenario, "SKIPPED -- a refused hello is not said again: " .. refused) end
		local plainly = said(nil)
		if plainly ~= 1 then fail(scenario, "answered with nothing, the hello was said " .. plainly .. " times") end
		-- Somebody of another class says the same word for a buff of theirs.
		hello(ns, env, "party1", { intellect = "single" }, "PRIEST")
		local all = queue(ns)
		local lines = table.concat(ns.ShareLines(), " / ")
		if lines ~= "" then fail(scenario, "the group is shared with a priest: " .. lines) end
		if not (all[filed(env, "party1")] and all[filed(env, "party2")]) then
			fail(scenario, "a member is left to a priest who gives no Intellect")
		end
	end)
	rawset(_G, "C_ChatInfo", chat)
end

do
	local scenario = "gaps41-queue: in a raid the report names the groups that are yours, and only those"
	local env = { client = "vanilla", class = "MAGE", keys = { "intellect" }, raid = { 1, 1, 2, 2, 3, 3 }, units = {
		raid2 = { "Gwen", "Hale", class = "PRIEST" }, raid3 = { "Bert", "Beside", class = "MAGE" },
		raid4 = { "Cora", "Vell", class = "PRIEST" }, raid5 = { "Dain", "Moor", class = "PRIEST" },
		raid6 = { "Edda", "Pike", class = "PRIEST" },
	} }
	session(scenario, env, function(ns)
		hello(ns, env, "raid3", { intellect = "single" })
		queue(ns)
		local lines = table.concat(ns.ShareLines(), " / ")
		local mine = lines:match("groups ([%d, ]+)")
		if not mine then fail(scenario, "SKIPPED -- no share of raid groups in the report: " .. lines) return end
		local n = select(2, mine:gsub("%d", ""))
		if n < 1 or n > 2 then fail(scenario, "of three groups between two mages yours are " .. mine) end
	end)
end

-- ------------------------------------------------ who a group cast is aimed at
do
	local scenario = "gaps41-queue: a group cast is aimed at somebody known to be in reach"
	local env = { client = "camelot", class = "MAGE", keys = { "intellect" }, spells = { 23028 }, units = {
		party1 = { "Anna", "Aim", class = "PRIEST" }, party2 = { "Bert", "Beside", class = "PRIEST" },
		party3 = { "Cora", "Vell", class = "PRIEST" }, party4 = { "Zoe", "Zeal", class = "PRIEST" },
	} }
	local count = rawget(_G, "GetItemCount")
	session(scenario, env, function(ns, db)
		rawset(_G, "GetItemCount", function() return 20 end)
		db.groupBuffs.use = true
		db.filters.requireInRange = false
		ns.Guard("probe", ns.ProbeCapabilities)
		local function aimed()
			for _, entry in ipairs((select(2, queue(ns)))) do if entry.groupCast then return entry end end
		end
		local cast = aimed()
		if not (cast and cast.name == filed(env, "party1")) then
			fail(scenario, "SKIPPED -- no group cast aimed at the first by name: " .. tostring(cast and cast.name))
			return
		end
		-- The client says nothing of the others.
		local spells, old = C_Spell, rawget(_G, "IsSpellInRange")
		local function reach(_, unit) if unit == "party4" then return true end return nil end
		rawset(_G, "C_Spell", setmetatable({ IsSpellInRange = reach }, { __index = spells }))
		rawset(_G, "IsSpellInRange", nil)
		cast = aimed()
		rawset(_G, "C_Spell", spells)
		rawset(_G, "IsSpellInRange", old)
		if not cast then fail(scenario, "SKIPPED -- no group cast with three of them unmeasured")
		elseif cast.name ~= filed(env, "party4") then
			fail(scenario, "it is aimed at " .. cast.name .. ", whom nobody measured")
		end
	end)
	rawset(_G, "GetItemCount", count)
end

-- A free group cast: Forever's client says the spell can be cast with none of
-- the reagent in the bags.
do
	local scenario = "gaps41-queue: a group cast the client asks no reagent for is offered with none in the bags"
	local env = { client = "camelot", class = "MAGE", keys = { "intellect" }, spells = { 23028 }, units = {
		party1 = { "Anna", "Aim", class = "PRIEST" }, party2 = { "Bert", "Beside", class = "PRIEST" },
		party3 = { "Cora", "Vell", class = "PRIEST" }, party4 = { "Zoe", "Zeal", class = "PRIEST" },
	} }
	session(scenario, env, function(ns, db)
		rawset(_G, "GetItemCount", function() return 0 end)
		db.groupBuffs.use = true
		ns.Guard("probe", ns.ProbeCapabilities)
		local spells, usable = C_Spell, true
		rawset(_G, "C_Spell", setmetatable({ IsSpellUsable = function(id)
			if id == 23028 then return usable, false end
			return true, false
		end }, { __index = spells }))
		local function cast()
			for _, entry in ipairs((select(2, queue(ns)))) do if entry.groupCast then return true end end
			return false
		end
		local free = cast()
		usable = false
		if cast() then fail(scenario, "SKIPPED -- offered while the client says it cannot be cast") end
		if not free then fail(scenario, "the client asks no reagent, and no group cast is offered") end
		rawset(_G, "C_Spell", spells)
	end)
end

-- Kings cannot land on somebody ten levels below its first rank.
do
	local scenario = "gaps41-queue: Kings is not offered to somebody too low for it"
	local env = { client = "vanilla", class = "PALADIN", keys = { "kings" }, units = {
		nameplate1 = { "Anna", "Aim", class = "WARRIOR", level = 60 },
	} }
	session(scenario, env, function(ns)
		local low = ns.FindBuff("PALADIN", "kings").lowLevel
		if type(low) ~= "number" then fail(scenario, "SKIPPED -- Kings has no lowest level") return end
		for _, case in ipairs({ { 60, "kings" }, { low - 10, "kings" }, { low - 11, "nothing" } }) do
			env.units.nameplate1.level = case[1]
			local got = offered(ns, env, "nameplate1")
			if got ~= case[2] then fail(scenario, ("at level %d: %s"):format(case[1], got)) end
		end
	end)
end

-- Dampen Magic only while alone, by its own switch.
do
	local scenario = "gaps41-queue: Dampen Magic in a group follows its switch"
	local env = { client = "vanilla", class = "MAGE", keys = {}, spells = { 604 }, units = {
		party1 = { "Gwen", "Hale", class = "PRIEST" },
	} }
	session(scenario, env, function(ns, db)
		local spell = ns.FindOwnSpell("dampenmagic")
		if not spell then fail(scenario, "SKIPPED -- no Dampen Magic") return end
		db.ownBuffs.pick[spell.family.key] = "dampenmagic"
		db.ownBuffs.dampenFoe = false
		local function verdict()
			Mock.advance(4)
			return (ns.OwnVerdict(spell.family, { name = "Mort", now = GetTime(), whenBuffed = "skip" })) == spell
		end
		db.ownBuffs.dampenAlone = true
		if verdict() then fail(scenario, "held to when you are alone, and offered in a group") end
		db.ownBuffs.dampenAlone = false
		if not verdict() then fail(scenario, "the switch is off, and it still waits until you are alone") end
	end)
end

-- A prompt an old version left under the bottom edge is moved, and that is said.
do
	local scenario = "gaps41-queue: a prompt carried back to the middle is told about once, and /mnr answers"
	Mock.reset()
	Mock.sv = {}
	Mock.class = "MAGE"
	local ns = H.savedProfile(scenario, function(profile)
		local p = profile.prompt
		p.point, p.relPoint, p.x, p.y, p.anchorCarried = "BOTTOM", "BOTTOM", 0, -140, nil
	end) and load(scenario)
	if ns then
		local heard = {}
		ns.addon.RegisterChatCommand = function(_, name, handler) heard[name] = handler end
		local said = H.firstLogin(ns, true) or ""
		local n = select(2, said:gsub("moved onto its new anchor", ""))
		if ns.db.profile.prompt.point ~= "CENTER" then fail(scenario, "SKIPPED -- the prompt was not carried back")
		elseif n ~= 1 then fail(scenario, "moved, and said " .. n .. " times") end
		-- The short command is the long one.
		if not heard.manners then fail(scenario, "SKIPPED -- /manners is not registered")
		elseif heard.mnr ~= heard.manners then fail(scenario, "/mnr does not do what /manners does") end
	end
	Mock.reset()
end
