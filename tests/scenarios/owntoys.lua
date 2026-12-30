-- Toys and worn trinkets as spells of my own (issue 107): an item added to Who
-- to buff under Myself, Add a spell of my own, counts while it is a toy in the
-- toy box (PlayerHasToy; used with /use item:<id> as a bag item is) or a trinket
-- worn in slot 13 or 14 (used with /use 13 or /use 14; one in the bags would be
-- equipped, so it is never offered from there). A plain item still counts from
-- the bags alone (OwnSpells.lua, Core.lua's CustomHeld).
--
-- Every scenario name starts with "owntoys:" so the mutations in
-- tests/mutations/owntoys.py can name the one that has to catch them.

local dir, H = ...
local fail, load, strangers, freshPrompt, findOption = H.fail, H.load, H.strangers, H.freshPrompt, H.findOption

local function key(entry) return tostring(entry and entry.buff and entry.buff.key) end
local function macro(ns) return ns.Prompt:GetButton():GetAttribute("macrotext1") end
local function flat(t) return (tostring(t):gsub("\n", " / ")) end

local function mine(ns, want)
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.reason == "self" and (not want or key(entry) == want) then return entry end
	end
	return nil
end

local function has(text, part) return tostring(text):find(part, 1, true) ~= nil end

local TOUCHED = { "C_UnitAuras", "C_Spell", "IsSpellKnown", "IsPlayerSpell", "IsResting", "C_Item",
	"PlayerHasToy", "C_ToyBox", "GetInventoryItemID" }
local world

local TOY, TRINKET, BAGGED = 60010, 60020, 60030
local TOY_USE, TRINKET_USE, BAG_USE = 70010, 70020, 70030

-- A priest on Forever with the client's item, toy box and worn-gear answers
-- taken from `world`: bags (id -> count), toys (id -> owned), toyKnown (ids
-- the game calls toys at all), usable (id -> false when refused), worn (slot ->
-- id) and equip (id -> the item's equip location).
local function with(scenario, body)
	Mock.reset()
	Mock.setFlavour("camelot")
	Mock.class = "PRIEST"
	world = { bags = {}, toys = {}, toyKnown = {}, usable = {}, worn = {}, equip = {}, auras = {} }
	local names = { [TOY_USE] = "Toy Buff", [TRINKET_USE] = "Trinket Buff", [BAG_USE] = "Bag Buff" }
	local itemNames = { [TOY] = "Fun Toy", [TRINKET] = "Fine Trinket", [BAGGED] = "Plain Elixir" }
	local uses = { [TOY] = TOY_USE, [TRINKET] = TRINKET_USE, [BAGGED] = BAG_USE }
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local undo = strangers({})
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		local baseSpell, baseItem, baseAuras = C_Spell, C_Item, C_UnitAuras
		rawset(_G, "IsResting", function() return false end)
		rawset(_G, "C_Spell", setmetatable({
			GetSpellName = function(id) return names[id] or baseSpell.GetSpellName(id) end,
			GetSpellInfo = function(t)
				local id = tonumber(t)
				if not id then return nil end
				return { name = names[id] or baseSpell.GetSpellName(id), spellID = id, iconID = 135932 }
			end,
			IsSpellHarmful = function() return false end,
			IsSpellPassive = function() return false end,
			IsSpellHelpful = function() return true end,
		}, { __index = baseSpell }))
		rawset(_G, "C_Item", setmetatable({
			GetItemCount = function(id) return world.bags[id] or 0 end,
			GetItemNameByID = function(id) return itemNames[id] end,
			GetItemIconByID = function() return 134400 end,
			GetItemInfoInstant = function(id) return id, nil, nil, world.equip[id] end,
			GetItemSpell = function(id) if uses[id] then return names[uses[id]], uses[id] end end,
			-- The bag's usable test knows nothing of toys: it says yes for the toy.
			IsUsableItem = function(id) return id == TOY or world.usable[id] ~= false end,
			RequestLoadItemDataByID = function() end,
		}, { __index = baseItem or {} }))
		rawset(_G, "PlayerHasToy", function(id) return world.toys[id] == true end)
		rawset(_G, "C_ToyBox", {
			GetToyInfo = function(id) if world.toyKnown[id] then return id, "Toy", 134400 end end,
			IsToyUsable = function(id) return world.usable[id] ~= false end,
		})
		rawset(_G, "GetInventoryItemID", function(_, slot) return world.worn[slot] end)
		rawset(_G, "C_UnitAuras", setmetatable({
			GetUnitAuraBySpellID = function(unit, id)
				if unit ~= "player" or world.auras[id] == nil then return nil end
				return { spellId = id, name = names[id] or "Aura", sourceUnit = world.auras[id],
					expirationTime = Mock.now + 600, duration = 600 }
			end,
			GetAuraDataBySpellName = function() return nil end,
		}, { __index = baseAuras }))
		freshPrompt(ns, scenario)
		ns.db.profile.sources.self = true
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.ForgetScrolls()
		body(ns)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	undo()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function add(ns, text)
	findOption(ns.optionsTable, "ownSpellAdd").set({ "ownSpellAdd" }, text)
	return ns.OwnSpells.Said()
end

local function labelOf(ns)
	local rows = ns.OwnSpells.List()
	return rows[1] and ns.OwnSpells.Label(rows[1]) or "no row"
end

-- ------------------------------------------------------------------ toys

do
	local scenario = "owntoys: a toy from the toy box counts while owned and is used with /use item"
	with(scenario, function(ns)
		world.bags[TOY], world.toys[TOY], world.toyKnown[TOY] = 0, true, true
		local line = add(ns, "item:" .. TOY)
		if not has(line, "Added") then fail(scenario, "the toy was not added: " .. tostring(line)) return end
		Mock.advance(5)
		local entry = mine(ns)
		if not (entry and entry.buff and entry.buff.item == TOY) then
			fail(scenario, "an owned toy with none in the bags is not offered")
		else
			ns.Prompt:Refresh()
			if not has(macro(ns), "item:" .. TOY) then
				fail(scenario, "the press does not use the toy by its item id: " .. flat(macro(ns)))
			end
		end
		world.toys[TOY] = false
		ns.addon:TOYS_UPDATED()
		Mock.advance(5)
		if mine(ns) then fail(scenario, "still offered after the toy left the toy box") end
		if not has(labelOf(ns), "not in your toy box") then
			fail(scenario, "the list does not say the toy is not in the toy box: " .. labelOf(ns))
		end
	end)
end

do
	local scenario = "owntoys: a toy the client calls unusable is not offered"
	with(scenario, function(ns)
		world.toys[TOY], world.toyKnown[TOY] = true, true
		add(ns, "item:" .. TOY)
		Mock.advance(5)
		if not mine(ns) then fail(scenario, "a usable toy is not offered") end
		world.usable[TOY] = false
		ns.addon:TOYS_UPDATED()
		Mock.advance(5)
		if mine(ns) then fail(scenario, "a toy the client refuses is offered") end
	end)
end

-- ------------------------------------------------------------------ trinkets

do
	local scenario = "owntoys: a separate button follows the trinket to its new slot at the press"
	with(scenario, function(ns)
		world.equip[TRINKET], world.worn[13] = "INVTYPE_TRINKET", TRINKET
		add(ns, "item:" .. TRINKET)
		ns.db.profile.ownBuffs.apart = true
		Mock.advance(5)
		ns.Supplies:Refresh()
		local b = ns.Supplies:Button()
		if not b or not has(b:GetAttribute("macrotext1"), "/use 13") then return fail(scenario, "no trinket in slot 13") end
		world.worn[13], world.worn[14] = 4242, TRINKET
		ns.addon:PLAYER_EQUIPMENT_CHANGED(nil, 14, false)
		b.scripts.PreClick(b, "LeftButton", true)
		if not has(b:GetAttribute("macrotext1"), "/use 14") then fail(scenario, "used the previous slot") end
	end)
end

do
	local scenario = "owntoys: a worn trinket counts and is used with /use 13"
	with(scenario, function(ns)
		world.equip[TRINKET], world.worn[13] = "INVTYPE_TRINKET", TRINKET
		local line = add(ns, "item:" .. TRINKET)
		if not has(line, "Added") then fail(scenario, "the trinket was not added: " .. tostring(line)) return end
		Mock.advance(5)
		local entry = mine(ns)
		if not (entry and entry.buff and entry.buff.item == TRINKET) then
			fail(scenario, "a trinket worn in slot 13 is not offered")
			return
		end
		ns.Prompt:ApplyTarget(entry)
		local body = macro(ns)
		if not has(body, "/use 13") or has(body, "item:") then
			fail(scenario, "the press is not /use 13 alone: " .. flat(body))
		end
		world.worn[13], world.worn[14] = nil, TRINKET
		ns.addon:PLAYER_EQUIPMENT_CHANGED(nil, 14, false)
		Mock.advance(5)
		entry = mine(ns)
		if not entry then fail(scenario, "the trinket moved to slot 14 is not offered") return end
		ns.Prompt:ApplyTarget(entry)
		if not has(macro(ns), "/use 14") then
			fail(scenario, "the press does not follow the trinket to slot 14: " .. flat(macro(ns)))
		end
	end)
end

do
	local scenario = "owntoys: a trinket in the bags but not worn is not offered"
	with(scenario, function(ns)
		world.equip[TRINKET], world.bags[TRINKET] = "INVTYPE_TRINKET", 1
		add(ns, "item:" .. TRINKET)
		Mock.advance(5)
		if mine(ns) then fail(scenario, "a trinket in the bags (using it would equip it) is offered") end
		if not has(labelOf(ns), "not worn now") then
			fail(scenario, "the list does not say the trinket is not worn: " .. labelOf(ns))
		end
	end)
end

-- ------------------------------------------------------------------ plain items

do
	local scenario = "owntoys: a bag item still says not in your bags"
	with(scenario, function(ns)
		world.bags[BAGGED] = 1
		add(ns, "item:" .. BAGGED)
		Mock.advance(5)
		if not mine(ns) then fail(scenario, "an item in the bags is not offered") end
		world.bags[BAGGED] = 0
		ns.ForgetScrolls()
		Mock.advance(5)
		if mine(ns) then fail(scenario, "an item gone from the bags is offered") end
		if not has(labelOf(ns), "not in your bags now") then
			fail(scenario, "the list does not say the item is not in the bags: " .. labelOf(ns))
		end
	end)
end

-- ------------------------------------------------------------------ the bar macro

do
	local BAR_LINE = "/click MannersBar"
	local scenario = "owntoys: the bar macro keeps a worn trinket's /use 13 as its own"
	for _, slot in ipairs({ 13, 14 }) do
		with(scenario, function(ns)
			world.equip[TRINKET], world.worn[slot] = "INVTYPE_TRINKET", TRINKET
			local line = add(ns, "item:" .. TRINKET)
			if not has(line, "Added") then fail(scenario, "the trinket was not added: " .. tostring(line)) return end
			local body = BAR_LINE .. "\n/use " .. slot
			Mock.macroList[1] = { name = "Manners", icon = "INV_MISC_NOTE_03", body = body }
			ns.addon:UPDATE_MACROS()
			Mock.runTimers(3)
			local now = Mock.macroList[1] and Mock.macroList[1].body
			if ns.BarMacroState() ~= "ours" then
				fail(scenario, ("%s is %s and holds %s, not Manners' own"):format(flat(body),
					tostring(ns.BarMacroState()), flat(now)))
			end
		end)
	end
end

-- ------------------------------------------------------------------ the words

do
	local scenario = "owntoys: the Add box names toys and worn trinkets"
	with(scenario, function(ns)
		local note = findOption(ns.optionsTable, "ownSpellNote")
		if not (note and has(note.name, "toy or worn trinket")) then
			fail(scenario, "the note does not name toys and worn trinkets")
		end
		if not has(add(ns, "Nonesuch"), "toy box") then
			fail(scenario, "the refusal does not point at the toy box: " .. tostring(ns.OwnSpells.Said()))
		end
	end)
end
