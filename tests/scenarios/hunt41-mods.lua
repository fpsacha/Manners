-- Water and food are two things on Classic Era, Forever and Burning Crusade: what was
-- conjured of one says nothing of the other (Modules/Services/Courtesy.lua). And
-- somebody raised who stood up is over with their rest, whatever token the press
-- found them by (Resurrect.lua).
--
-- Every scenario name starts with "hunt41-mods:".

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, pressButton = H.strangers, H.freshPrompt, H.pressButton

local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "C_Spell", "GetItemCount", "C_Container",
	"ClickTradeButton", "GetTradePlayerItemLink", "GetCursorInfo", "CursorHasItem", "ClearCursor",
	"AcceptTrade", "UnitGUID", "UnitLevel", "UnitClass", "UnitPowerMax", "UnitCanAssist", "UnitIsPlayer",
	"UnitInParty", "IsUsableSpell", "MAX_TRADABLE_ITEMS", "IsResting", "TradeFrame" }
local original = {}
for _, name in ipairs(TOUCHED) do original[name] = rawget(_G, name) end

local function with(scenario, globals, body)
	for name, value in pairs(globals or {}) do rawset(_G, name, value) end
	local ok, err = pcall(body)
	for _, name in ipairs(TOUCHED) do rawset(_G, name, original[name]) end
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

local function entryFor(ns, name)
	local short = type(name) == "string" and name:match("^(%S+)") or name
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.name == name or entry.name == short then return entry end
	end
	return nil
end

local function hear(ns, event, text, sender, guid)
	ns.addon[event](ns.addon, event, text, sender, "Common", "", "", "", 0, 0, "", 0, 1, guid)
end

local function flat(text)
	return (tostring(text):gsub("\n", " / "))
end

-- The names the client gives the spells these scenarios use.
local SPELLS = {
	[1459] = "Arcane Intellect",
	[5504] = "Conjure Water", [5505] = "Conjure Water", [5506] = "Conjure Water", [6127] = "Conjure Water",
	[10138] = "Conjure Water", [10139] = "Conjure Water", [10140] = "Conjure Water",
	[587] = "Conjure Food", [597] = "Conjure Food", [990] = "Conjure Food", [6129] = "Conjure Food",
	[10144] = "Conjure Food", [10145] = "Conjure Food", [28612] = "Conjure Food",
	[42955] = "Conjure Refreshment", [190336] = "Conjure Refreshment",
}
local RANKS = { [5504] = "Rank 1", [5505] = "Rank 2", [5506] = "Rank 3", [6127] = "Rank 4",
	[10138] = "Rank 5", [10139] = "Rank 6", [10140] = "Rank 7",
	[587] = "Rank 1", [597] = "Rank 2", [990] = "Rank 3", [6129] = "Rank 4", [10144] = "Rank 5",
	[10145] = "Rank 6", [28612] = "Rank 7" }
local MAGE = { 1459, 5504, 5505, 5506, 6127, 10138, 10139, 10140, 587, 597, 990, 6129, 10144, 10145, 28612 }

-- Era water and food, best of each (Courtesy.lua).
local WATER_TOP, WATER_25, WATER_5 = 8079, 3772, 2288
local FOOD_TOP, FOOD_5 = 22895, 1113

-- A spell book, bags of stacks (`bags`: a list of { item, count }, one slot
-- each, in bag 0), a cursor and a trade window. `levels` token -> level,
-- `classes` token -> class, `power` token -> its mana. `targetId` names who
-- the target and the trade's other side are (the GUID is "Player-1-" and it).
local function world(opts)
	local w = { bags = opts.bags or {}, trade = {}, picked = {}, levels = opts.levels or {},
		classes = opts.classes or {}, power = opts.power or {}, targetId = "target", cleared = false, clicks = 0 }
	local known = {}
	for _, id in ipairs(opts.known or MAGE) do known[id] = true end
	local knows = function(id) return known[id] == true end
	local base = _G.C_Spell
	local spell = setmetatable({
		GetSpellName = function(id) return SPELLS[id] end,
		GetSpellSubtext = function(id) return RANKS[id] end,
		IsSpellUsable = function() return true end,
	}, { __index = base })
	w.globals = {
		IsSpellKnown = knows, IsPlayerSpell = knows, C_Spell = spell,
		GetItemCount = function(item)
			local total = 0
			for _, stack in ipairs(w.bags) do
				if stack[1] == item then total = total + stack[2] end
			end
			return total
		end,
		C_Container = {
			GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end,
			GetContainerItemID = function(bag, slot) return bag == 0 and w.bags[slot] and w.bags[slot][1] or nil end,
			GetContainerItemInfo = function() return { isLocked = false } end,
			PickupContainerItem = function(bag, slot)
				if bag == 0 and w.bags[slot] then
					w.cursor = w.bags[slot][1]
					w.picked[#w.picked + 1] = w.cursor
				end
			end,
		},
		GetCursorInfo = function() if w.cursor then return "item", w.cursor end end,
		CursorHasItem = function() return w.cursor ~= nil end,
		ClearCursor = function() w.cleared = true; w.cursor = nil end,
		ClickTradeButton = function(index)
			w.clicks = w.clicks + 1
			w.trade[index] = w.cursor
			w.cursor = nil
		end,
		GetTradePlayerItemLink = function(index) return w.trade[index] and "link" or nil end,
		AcceptTrade = function() w.accepted = true end,
		UnitGUID = function(unit)
			if unit == "NPC" then return "Player-1-" .. (w.partner or w.targetId) end
			if unit == "target" then return "Player-1-" .. w.targetId end
			return "Player-1-" .. tostring(unit)
		end,
		UnitLevel = function(unit)
			if unit == "player" then return 60 end
			if w.secretLevel then return Mock.SECRET end
			if unit == "NPC" then unit = "target" end
			return w.levels[unit] or 60
		end,
		UnitClass = function(unit)
			if unit == "player" then return "Mage", Mock.class end
			if w.secretClass then return "Priest", Mock.SECRET end
			local class = w.classes[unit] or "PRIEST"
			return class:sub(1, 1) .. class:sub(2):lower(), class
		end,
		UnitPowerMax = function(unit)
			if w.secretPower then return Mock.SECRET end
			local power = w.power[unit]
			if power ~= nil then return power end
			return 1000
		end,
		UnitCanAssist = function() return w.assist ~= false end,
		UnitIsPlayer = function() return w.npc ~= true end,
		MAX_TRADABLE_ITEMS = 6,
	}
	return w
end

-- A loaded addon with the prompt settled, the target switch on and nobody
-- offered anything unasked.
local function ready(ns, scenario, switches)
	freshPrompt(ns, scenario)
	local db = ns.db.profile
	db.sources.strangers = false
	db.sources.group = false
	db.sources.self = false
	db.sources.asked = false
	for _, key in ipairs(switches or { "courtesyTarget" }) do
		db.sources[key] = true
		if key == "courtesyRefresh" then db.sources.asked = true end
	end
end

-- One scenario: the world, the target Tess Target on its token, the body.
local function scene(scenario, opts, body)
	Mock.reset()
	Mock.setFlavour("camelot")
	if opts.class then Mock.class = opts.class end
	local names = { target = opts.target or { "Tess", "Target" } }
	for token, name in pairs(opts.names or {}) do names[token] = name end
	local restoreUnits = strangers(names)
	local w = world(opts)
	with(scenario, w.globals, function()
		local ns = load(scenario)
		if not ns then return end
		ready(ns, scenario, opts.switches)
		body(ns, w, names)
		noErrors(scenario, ns)
	end)
	restoreUnits()
	Mock.reset()
end

-- The trade window opens with the target on the other side.
local function openTrade(ns, w, names, name)
	names.NPC = name or names.target
	w.open = true
	ns.Courtesy.OnEvent(nil, "TRADE_SHOW")
end

local function tradeText(w)
	local out = {}
	for i = 1, 7 do out[#out + 1] = tostring(w.trade[i]) end
	return table.concat(out, ",")
end

local TESS = "Tess Target"

-- Water conjured for somebody says nothing of food: a mage of level 60 carries food
-- of their own, which somebody of level 30 cannot eat.
local function served(scenario, opts, begin, partner)
	scene(scenario, opts, function(ns, w, names)
		w.bags = { { 8076, 20 } }
		begin(ns)
		local name = partner == "target" and TESS or "Anna Aim"
		local casts = {}
		for _ = 1, 4 do
			local entry = entryFor(ns, name)
			local plan = entry and entry.courtesy
			if not plan or plan.stage ~= "conjure" then break end
			ns.Prompt:Refresh()
			pressButton(ns)
			casts[#casts + 1] = plan.spell
			ns.Courtesy.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "cast-" .. #casts, plan.spell)
			w.bags[#w.bags + 1] = { plan.item, 20 }
			Mock.advance(5)
			-- As the prompt goes: a trade between the two conjures for whoever asked.
			entry = entryFor(ns, name)
			if entry and entry.courtesy and entry.courtesy.stage == "trade" then
				ns.Prompt:Refresh()
				pressButton(ns)
				w.partner = partner
				openTrade(ns, w, names, names[partner])
				Mock.advance(9)
			end
		end
		local entry = entryFor(ns, name)
		if entry and entry.courtesy and entry.courtesy.stage == "trade" then
			ns.Prompt:Refresh()
			pressButton(ns)
			w.partner = partner
			openTrade(ns, w, names, names[partner])
		end
		local water, food = false, false
		for i = 1, 6 do
			if w.trade[i] == 3772 then water = true end
			if w.trade[i] == 1487 then food = true end
		end
		if casts[1] ~= 6127 or not water then
			fail(scenario, "SKIPPED -- the water of level 25 was not conjured and traded")
			return
		end
		if casts[2] ~= 6129 or not food then
			fail(scenario, ("water was conjured for them and the food was not (casts %s; in the trade %s)")
				:format(table.concat(casts, ", "), tradeText(w)))
		end
	end)
end

local P = "hunt41-mods: "
served(P .. "water conjured for whoever asked does not stand for the food they asked for too",
	{ switches = { "courtesyRefresh" }, names = { nameplate1 = { "Anna", "Aim" } }, levels = { nameplate1 = 30, target = 30 } },
	function(ns) hear(ns, "CHAT_MSG_SAY", "water and food pls", "Anna Aim", "Player-1-nameplate1") end, "nameplate1")
served(P .. "water conjured for your target does not stand for their food", { levels = { target = 30 } },
	function() end, "target")

-- The same mark on a warlock: a healthstone made for them said the Soulstone was made.
SPELLS[6201], SPELLS[693] = "Create Healthstone (Minor)", "Create Soulstone (Minor)"
do
	local scenario = P .. "a healthstone made for somebody does not stand for the Soulstone they asked for too"
	scene(scenario, { class = "WARLOCK", known = { 687, 6201, 693 }, names = { nameplate1 = { "Anna", "Aim" } },
		switches = { "asked", "courtesyHealthstones", "courtesySoulstone" } }, function(ns, w, names)
		w.bags = { { 6265, 5 } }
		hear(ns, "CHAT_MSG_SAY", "healthstone and soulstone pls", "Anna Aim", "Player-1-nameplate1")
		local entry = entryFor(ns, "Anna Aim")
		if not (entry and entry.courtesy and entry.courtesy.spell == 6201) then
			fail(scenario, "SKIPPED -- the healthstone is not offered first")
			return
		end
		ns.Prompt:Refresh()
		pressButton(ns)
		ns.Courtesy.OnEvent(nil, "UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 6201)
		w.bags[2] = { 5512, 1 }
		Mock.advance(5)
		ns.Prompt:Refresh()
		pressButton(ns)
		w.partner = "nameplate1"
		openTrade(ns, w, names, names.nameplate1)
		if w.trade[1] ~= 5512 then
			fail(scenario, "SKIPPED -- the healthstone did not go in the trade: " .. tradeText(w))
			return
		end
		Mock.advance(9)
		entry = entryFor(ns, "Anna Aim")
		local plan = entry and entry.courtesy
		if not (plan and plan.stage == "conjure" and plan.spell == 693) then
			local lines = {}
			ns.Courtesy.Lines(lines)
			fail(scenario, "no Soulstone is offered to be made: " .. tostring(lines[2]))
		end
	end)
end

-- ------------------------------------------------------------ resurrections
do
-- Three others in a party of four.
local PARTY = {
	party1 = { "Anna", "Aim" },
	party2 = { "Bert", "Beside" },
	party3 = { "Cara", "Close" },
}

-- The mock names every spell it has not heard of "Arcane Intellect": these are
-- the resurrections the scenarios learn, by the names their clients give them.
local NAMES = {
	[2006] = "Resurrection", [2010] = "Resurrection", [20770] = "Resurrection",
	[437138] = "Revive", [1237948] = "Revive", [115178] = "Resuscitate",
	[83968] = "Mass Resurrection",
}

local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "UnitIsDeadOrGhost", "UnitIsGhost",
	"UnitHasIncomingResurrection", "UnitIsFeignDeath", "UnitAffectingCombat", "UnitIsVisible",
	"UnitInParty", "C_Spell" }

-- The name somebody is filed under: with a surname on Forever.
local function filed(pair)
	return Mock.surnames and pair[2] and (pair[1] .. " " .. pair[2]) or pair[1]
end

local function flat(text)
	return (tostring(text):gsub("\n", " / "))
end

-- One session: a priest on Forever in a party of four, who knows two ranks of
-- Resurrection and every rank of Fortitude, unless `env` says otherwise.
--   env.flavour  the client (Forever)
--   env.class    the player's class (PRIEST)
--   env.known    spell ids known, or a function of ns that lists them
--   env.names    the units that exist, by token (PARTY)
-- body(ns, world): `world` is who is dead (`dead`), released (`ghost`), being
-- resurrected (`incoming`), feigning (`feign`) or out of sight (`hidden`), by
-- token; whether you are in a fight the lockdown has not caught up with
-- (`combat`); and whether the game says you cannot pay (`noMana`). `asked`
-- counts UnitIsDeadOrGhost by token.
local function with(scenario, env, body)
	Mock.reset()
	if env.flavour then Mock.setFlavour(env.flavour) end
	Mock.class = env.class or "PRIEST"
	Mock.groupSize = 4
	local restore = strangers(env.names or PARTY)
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local world = { dead = {}, ghost = {}, incoming = {}, feign = {}, hidden = {}, asked = {} }
	local ok, err = pcall(function()
		local realDead, realSpell = UnitIsDeadOrGhost, C_Spell
		rawset(_G, "UnitIsDeadOrGhost", function(unit)
			world.asked[unit] = (world.asked[unit] or 0) + 1
			if unit == "player" then return realDead(unit) end
			return world.dead[unit] == true or world.ghost[unit] == true
		end)
		rawset(_G, "UnitIsGhost", function(unit) return world.ghost[unit] == true end)
		rawset(_G, "UnitHasIncomingResurrection", function(unit) return world.incoming[unit] == true end)
		rawset(_G, "UnitIsFeignDeath", function(unit) return world.feign[unit] == true end)
		rawset(_G, "UnitAffectingCombat", function() return world.combat == true end)
		rawset(_G, "UnitIsVisible", function(unit) return world.hidden[unit] ~= true end)
		-- The mock answers "in your party" for every token while you are in one.
		rawset(_G, "UnitInParty", function(unit)
			return type(unit) == "string" and unit:find("^party%d") ~= nil
		end)
		rawset(_G, "C_Spell", setmetatable({
			GetSpellName = function(id) return NAMES[id] or realSpell.GetSpellName(id) end,
			IsSpellUsable = function(id)
				if world.noMana and NAMES[id] then return false, true end
				return true, false
			end,
		}, { __index = realSpell }))
		local ns = load(scenario)
		if not ns then return end
		local ids = env.known
		if type(ids) == "function" then ids = ids(ns) end
		if not ids then
			ids = { 2006, 2010 }
			for _, id in ipairs(ns.FindBuff("PRIEST", "fortitude").ranks) do ids[#ids + 1] = id end
		end
		local known = {}
		for _, id in ipairs(ids) do known[id] = true end
		rawset(_G, "IsSpellKnown", function(id) return known[id] == true end)
		rawset(_G, "IsPlayerSpell", function(id) return known[id] == true end)
		freshPrompt(ns, scenario)
		local sources = ns.db.profile.sources
		sources.strangers, sources.self = false, false
		ns.Guard("probe", ns.ProbeCapabilities)
		wipe(world.asked)
		body(ns, world)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	restore()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- The queue a few seconds on (past any two-second rest), as a list.
local function queue(ns, seconds)
	Mock.advance(seconds or 4)
	return ns.BuildQueue()
end

local function cast(ns, event, ...) ns.Resurrect.OnEvent(event, "player", ...) end
local function resFor(ns, name)
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.res and entry.name == name then return entry end
	end
	return nil
end
for _, spot in ipairs({ "party1", "target", "mouseover" }) do
	local scenario = P .. "somebody raised through " .. spot .. " who stood up and died again is offered again"
	local names = { party1 = { "Anna", "Aim" }, party2 = { "Bert", "Beside" } }
	names[spot] = { "Anna", "Aim" }
	with(scenario, { flavour = "camelot", names = names }, function(ns, world)
		rawset(_G, "UnitInParty", function(unit) return names[unit] ~= nil end)
		world.dead.party1, world.dead[spot] = true, true
		Mock.advance(4)
		ns.addon:Tick()
		local entry = resFor(ns, "Anna Aim")
		if not entry or entry.unit ~= spot then
			fail(scenario, "SKIPPED -- she is offered through " .. tostring(entry and entry.unit))
			return
		end
		pressButton(ns)
		-- The target is handed back, or the cursor moves on.
		if spot ~= "party1" then names[spot] = nil end
		Mock.advance(0.5)
		cast(ns, "UNIT_SPELLCAST_SENT", "Anna Aim", "cast-1", 2010)
		Mock.advance(10)
		cast(ns, "UNIT_SPELLCAST_SUCCEEDED", "cast-1", 2010)
		Mock.advance(3)
		if resFor(ns, "Anna Aim") then fail(scenario, "offered again while the question is hers to answer") end
		world.dead.party1, world.dead[spot] = nil, nil
		ns.addon:Tick()
		Mock.advance(3)
		ns.addon:Tick()
		world.dead.party1 = true
		Mock.advance(10)
		if not resFor(ns, "Anna Aim") then
			fail(scenario, "she stood up, died again, and still rests from the first resurrection")
		end
	end)
end
end
