-- Hunt 41, your own buffs, each scenario red on the tree it was found on:
--
--   1. A loading screen hands your auras over a moment late: the list is empty,
--      then whole. Two elixirs to keep up read as both gone and both back within
--      two seconds, and were remembered for good as two that do not stack
--      (Core.lua, ScanKept), so the second was never asked for again.
--   2. With a header of the skill window folded, the client leaves its lines out
--      of GetSkillLineInfo; Fishing not in what is left read as a skill of 0, and
--      a lure you can use was held back (Core.lua, SkillLineFishing).
--
-- Every scenario name starts with "hunt41-own: ".

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt = H.strangers, H.freshPrompt

local world
local TOUCHED = { "C_Item", "C_UnitAuras", "UnitLevel", "IsMounted", "IsSpellKnown", "IsPlayerSpell", "IsResting",
	"IsInInstance", "GetInventoryItemID", "GetProfessions", "GetProfessionInfo", "GetNumSkillLines",
	"GetSkillLineInfo" }
local POLE = 900020

local function install()
	rawset(_G, "C_Item", {
		GetItemCount = function(id) return world.bags[id] or 0 end,
		GetItemNameByID = function(id) return "Item " .. id end,
		RequestLoadItemDataByID = function() end,
		GetItemIconByID = function(id) return 7100000 + id end,
		GetItemInfoInstant = function(id)
			if id == POLE then return id, "Weapon", "", "INVTYPE_2HWEAPON", 1, 2, 20 end
			return id, "Consumable", "", "", 7100000 + id, 0, 2
		end,
	})
	rawset(_G, "UnitLevel", function(unit) return unit == "player" and world.level or 12 end)
	rawset(_G, "IsMounted", function() return false end)
	rawset(_G, "IsResting", function() return false end)
	rawset(_G, "IsSpellKnown", function() return false end)
	rawset(_G, "IsPlayerSpell", function() return false end)
	rawset(_G, "IsInInstance", function() return false, "none" end)
	rawset(_G, "GetInventoryItemID", function(unit, slot) return unit == "player" and world.hands[slot] or nil end)
	rawset(_G, "C_UnitAuras", nil)
	local base = C_UnitAuras
	rawset(_G, "C_UnitAuras", setmetatable({
		GetUnitAuraBySpellID = function(unit, id)
			local expires = unit == "player" and world.auras[id] or nil
			if not expires then return nil end
			return { spellId = id, name = "Aura " .. id, expirationTime = expires, duration = 3600,
				sourceUnit = "player" }
		end,
		GetAuraDataBySpellName = function() return nil end,
	}, { __index = base }))
end

local function with(scenario, opts, body)
	Mock.reset()
	Mock.setFlavour(opts.flavour)
	Mock.class = "WARRIOR"
	world = { bags = {}, auras = {}, hands = opts.hands or {}, level = 60 }
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local undo = strangers({})
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		install()
		Mock.playerHeld = {}
		freshPrompt(ns, scenario)
		Mock.playerHeld = {}
		ns.db.profile.sources.self = true
		ns.db.profile.ownBuffs.inCities = true
		ns.db.profile.ownBuffs.pick[opts.on] = "auto"
		ns.ForgetScrolls()
		body(ns, ns.CONSUMABLES and ns.CONSUMABLES[opts.flavour])
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	undo()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	Mock.playerHeld = nil
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function verdict(ns, key)
	local family = ns.FindOwnFamily(key)
	local spell, _, _, why = ns.OwnVerdict(family, { name = ns.UnitFullName("player"), now = GetTime(),
		whenBuffed = "skip", refreshUnder = 300 })
	return spell and spell.key or "none", why
end

-- ------------------------------------------------------------ 1: the loading screen

for _, client in ipairs({ "camelot", "vanilla" }) do
	-- Your auras from here on, as the client says they changed, and one scan.
	local function wear(ns, auras)
		world.auras = auras
		ns.addon:UNIT_AURA("UNIT_AURA", "player")
		ns.addon:Tick()
	end
	local function pair(ns, data)
		local a, b = data.elixir[1], data.elixir[2]
		local A, B = "elixir" .. a[1], "elixir" .. b[1]
		ns.db.profile.ownBuffs.elixirKeep[A] = true
		ns.db.profile.ownBuffs.elixirKeep[B] = true
		world.bags = { [a[1]] = 1, [b[1]] = 1 }
		ns.addon:BAG_UPDATE_DELAYED()
		return a[3], b[3], A, B
	end
	local function clash(ns, A, B)
		local kept = ns.db.char.elixirClash
		return type(kept) == "table" and (kept[A] ~= nil or kept[B] ~= nil)
	end

	local scenario = "hunt41-own: " .. client .. ": two elixirs back after a loading screen are no clash"
	with(scenario, { flavour = client, on = "elixir" }, function(ns, data)
		local a, b, A, B = pair(ns, data)
		local ends = GetTime() + 3000
		wear(ns, { [a] = ends, [b] = ends })
		if verdict(ns, "elixir") ~= "none" or clash(ns, A, B) then
			fail(scenario, "SKIPPED -- both on, and offered " .. verdict(ns, "elixir"))
			return
		end
		Mock.advance(30)
		ns.addon:PLAYER_LEAVING_WORLD()
		world.auras = {}
		ns.addon:PLAYER_ENTERING_WORLD("PLAYER_ENTERING_WORLD", false, false)
		wear(ns, {})
		Mock.advance(0.8)
		wear(ns, { [a] = ends, [b] = ends })
		if clash(ns, A, B) then
			fail(scenario, "a loading screen made the two elixirs on you a pair that does not stack")
		end
		Mock.advance(60)
		wear(ns, { [a] = ends })
		local offered = verdict(ns, "elixir")
		if offered ~= B then
			fail(scenario, "the second elixir gone, and " .. offered .. " was offered, not " .. B)
		end
	end)

	-- The near miss: one that really takes the other off is still a pair,
	-- whichever of the two changes is read first.
	for _, order in ipairs({ "at once", "off first", "on first" }) do
		local real = "hunt41-own: " .. client .. ": an elixir that takes the other off is a clash, " .. order
		with(real, { flavour = client, on = "elixir" }, function(ns, data)
			local a, b, A, B = pair(ns, data)
			local ends = GetTime() + 3000
			wear(ns, { [a] = ends })
			Mock.advance(30)
			if order == "off first" then wear(ns, {}) end
			if order == "on first" then wear(ns, { [a] = ends, [b] = ends }) end
			Mock.advance(0.4)
			wear(ns, { [b] = ends })
			if not clash(ns, A, B) then fail(real, "the pair was not noted") end
		end)
	end
end

-- ------------------------------------------------------------ 2: the folded skills

local FISHING = 7620
-- The skill window's lines as the client hands them over: a folded header
-- (third return, isExpanded) stays and its lines are gone
-- (Blizzard_UIPanels_Game/Classic/SkillFrame.lua).
local function skills(ns, list)
	rawset(_G, "GetProfessions", function() return 1, nil, nil, nil end)
	rawset(_G, "GetProfessionInfo", function() return "Mining", 1, 200, 300 end)
	rawset(_G, "GetNumSkillLines", function() return #list end)
	rawset(_G, "GetSkillLineInfo", function(i)
		local row = list[i]
		if row then return row[1], row[2], row[3], row[4] end
	end)
end

for _, client in ipairs({ "vanilla", "tbc" }) do
	local scenario = "hunt41-own: " .. client .. ": a lure is offered with the skill window's headers folded"
	with(scenario, { flavour = client, on = "lure", hands = { [16] = POLE } }, function(ns)
		local family, lure = ns.FindOwnFamily("lure"), nil
		for _, spell in ipairs(family and family.spells or {}) do
			if spell.fishing and spell.fishing >= 50 and spell.fishing <= 150 then lure = spell break end
		end
		if not lure then fail(scenario, "SKIPPED -- no lure asks for Fishing on " .. client) return end
		world.bags = { [lure.item] = 1 }
		ns.addon:BAG_UPDATE_DELAYED()
		local name = ns.SpellNameFor(FISHING)
		-- Unfolded: your skill decides, and a list without it is no Fishing.
		skills(ns, { { "Secondary Skills", true, true, 0 }, { name, false, false, 200 } })
		if verdict(ns, "lure") ~= lure.key then
			fail(scenario, "at Fishing 200 the pole was offered " .. verdict(ns, "lure"))
		end
		skills(ns, { { "Secondary Skills", true, true, 0 }, { "Cooking", false, false, 200 } })
		if verdict(ns, "lure") ~= "none" then fail(scenario, "with no Fishing at all the lure was offered") end
		-- Folded: nothing says you have none.
		skills(ns, { { "Weapon Skills", true, true, 0 }, { "Swords", false, false, 300 },
			{ "Secondary Skills", true, false, 0 } })
		local offered, why = verdict(ns, "lure")
		if offered ~= lure.key then
			fail(scenario, "Fishing 200 under a folded header, and nothing was offered: " .. tostring(why))
		end
	end)
end
