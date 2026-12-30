-- The mock held to what the game really does (22 December 2026), and the faults that
-- showed in the addon once it was: the mana floor where the game hides your mana, and
-- the dead under your focus where the game compares no such pair.
--
-- Every scenario name starts with "third-mock:" so the mutations in
-- tests/mutations/third-mock.py can name the one that has to catch them.

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, findOption = H.strangers, H.freshPrompt, H.findOption

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- Runs body(ns) with `globals` in place for its length, on `flavour`.
local function with(scenario, flavour, globals, names, body)
	Mock.reset()
	Mock.setFlavour(flavour)
	Mock.groupSize = 2
	local undo, saved = strangers(names), {}
	for name in pairs(globals) do saved[#saved + 1] = { name, rawget(_G, name) } end
	local ok, err = pcall(function()
		for name, value in pairs(globals) do rawset(_G, name, value) end
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		body(ns)
		noErrors(scenario, ns)
	end)
	undo()
	for _, pair in ipairs(saved) do rawset(_G, pair[1], pair[2]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

---------------------------------------------------------------------------
-- the mana floor where the game hides your mana
---------------------------------------------------------------------------

-- Two ranks of Arcane Intellect and Arcane Brilliance, at made-up costs out of the
-- mock's thousand: one under a floor of 40, one far under it and one far over it.
local RANK1, RANK3, GROUP = 1459, 1461, 23028
local ERA = { [RANK1] = 60, [RANK3] = 350, [GROUP] = 900 }
-- Retail has the one rank.
local RETAIL = { [RANK1] = 350 }

-- body(ns, purse, offered): `purse.mana` is what you have, which only the spells tell;
-- `purse.mute` the spells the game calls unusable without a word of mana (a form, a
-- reagent); offered() whether Anna of the party is.
local function hidden(scenario, flavour, body)
	local purse = { mana = 1000, mute = {} }
	local spells, COSTS = C_Spell, flavour == "mainline" and RETAIL or ERA
	with(scenario, flavour, {
		UnitInParty = function(unit) return unit == "party1" end,
		C_Spell = setmetatable({
			GetSpellPowerCost = function(id)
				local cost = COSTS[id]
				return cost and { { type = 0, name = "MANA", cost = cost } } or nil
			end,
			IsSpellUsable = function(id)
				if purse.mute[id] or purse.mute.all then return false, false end
				local cost = COSTS[id] or 0
				return purse.mana >= cost, purse.mana < cost
			end,
		}, { __index = spells }),
	}, { party1 = { "Anna", "Aim" } }, function(ns)
		Mock.knownSpells = { [RANK3] = true, [GROUP] = true }
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.db.profile.sources.self = false
		ns.db.profile.filters.manaFloorKeeps = "none"
		body(ns, purse, function()
			Mock.advance(3)
			for _, entry in ipairs(ns.BuildQueue()) do
				if entry.name == H.full("Anna Aim") then return true end
			end
			return false
		end)
	end)
end

local function text(control)
	local value = control and control.name
	return tostring(type(value) == "function" and value() or value)
end

for _, flavour in ipairs({ "camelot", "mainline" }) do
	local scenario = "third-mock: " .. flavour .. ": the mana floor holds back where the game hides your mana"
	hidden(scenario, flavour, function(ns, purse, offered)
		if ns.plain(UnitPower("player", 0)) ~= nil then fail(scenario, "SKIPPED -- the mock shows your mana") return end
		if not offered() then fail(scenario, "SKIPPED -- Anna is not offered to begin with") return end
		ns.db.profile.filters.manaFloor = 40
		if not offered() then fail(scenario, "held back with a full bar") end
		-- Under the dearest buff's cost and well over the floor.
		purse.mana = 800
		if not offered() then fail(scenario, "held back at 80% with the floor at 40") end
		-- Rank 3 can no longer be paid for; rank 1 can.
		purse.mana = 340
		if offered() then fail(scenario, "offered at 34% with the floor at 40") end
		local _, resume = ns.SavingMana()
		if resume ~= 35 then fail(scenario, "says it comes back at " .. tostring(resume) .. "%, not at 35%") end
		purse.mana = 360
		if not offered() then fail(scenario, "still held back once the mana is there") end
	end)
end

do
	local scenario = "third-mock: lowering the floor below a spell cost releases the group"
	hidden(scenario, "camelot", function(ns, purse)
		local f = ns.db.profile.filters
		f.manaFloor, purse.mana = 40, 340
		if not ns.SavingMana() then return fail(scenario, "did not start saving at 34 percent") end
		f.manaFloor = 30
		if ns.ManaFloorByCost(30) >= 30 then return fail(scenario, "the new floor still includes the dear rank") end
		if ns.SavingMana() then fail(scenario, "still using the previous cost after lowering the floor") end
	end)
end

do
	local scenario = "third-mock: the floor stays as it was while no spell can tell your mana"
	hidden(scenario, "camelot", function(ns, purse, offered)
		ns.db.profile.filters.manaFloor = 40
		purse.mana = 100
		if offered() then fail(scenario, "SKIPPED -- offered at a tenth of your mana") return end
		purse.mute.all = true
		if ns.SavingMana() == nil then fail(scenario, "a form that casts nothing let the floor go") end
		-- And once your mana is back, a spell that will not say is passed over for the next.
		purse.mute = { [RANK3] = true }
		purse.mana = 1000
		if ns.SavingMana() ~= nil then fail(scenario, "a spell with no reagent held everybody back for good") end
	end)
end

do
	local scenario = "third-mock: the line under the slider says where the floor really stops"
	hidden(scenario, "camelot", function(ns, purse, offered)
		local f = ns.db.profile.filters
		local note = findOption(ns.optionsTable, "manaNote")
		local keeps = findOption(ns.optionsTable, "manaFloorKeeps")
		f.manaFloor = 40
		if not text(note):find("below about 35%", 1, true) then fail(scenario, "at 40 it says " .. text(note)) end
		if keeps.disabled() then fail(scenario, "who is still offered is greyed though the floor holds") end
		f.manaFloor = 5
		if not text(note):find("holds nothing back", 1, true) then fail(scenario, "at 5 it says " .. text(note)) end
		if not keeps.disabled() then fail(scenario, "who is still offered is live though the floor holds nothing") end
		purse.mana = 10
		if ns.SavingMana() ~= nil then fail(scenario, "it holds back all the same") end
		-- A dear one with no reagent tells nothing: the next one down is where it stops.
		f.manaFloor, purse.mana = 40, 1000
		Mock.knownSpells = { [RANK1] = true, [RANK3] = true, [GROUP] = true }
		ns.Guard("probe", ns.ProbeCapabilities)
		purse.mute = { [RANK3] = true }
		if not text(note):find("below about 6%", 1, true) then fail(scenario, "with no reagent it says " .. text(note)) end
		purse.mana = 100
		if ns.SavingMana() ~= nil then fail(scenario, "with no reagent it holds back at 10%") end
		purse.mana = 50
		if ns.SavingMana() == nil then fail(scenario, "with no reagent it holds nothing back at 5%") end
		-- In a form nothing answers: the floor is still said, by the dearest.
		purse.mute = { all = true }
		if not text(note):find("below about 35%", 1, true) then fail(scenario, "in a form it says " .. text(note)) end
	end)
	-- Where your mana is shown, the words are the old ones.
	with(scenario, "vanilla", {}, { party1 = { "Anna", "Aim" } }, function(ns)
		ns.db.profile.filters.manaFloor = 40
		local said = text(findOption(ns.optionsTable, "manaNote"))
		if not said:find("come back at 45%", 1, true) then fail(scenario, "on Classic Era it says " .. said) end
	end)
end

---------------------------------------------------------------------------
-- a fight that hides what you wear
---------------------------------------------------------------------------

for _, flavour in ipairs({ "camelot", "mainline" }) do
	local scenario = "third-mock: " .. flavour .. ": a /reload in a fight does not make favours of what you wear"
	with(scenario, flavour, {}, { nameplate1 = { "Anna", "Aim" } }, function(ns)
		wipe(ns.owed)
		Mock.inCombat = true
		ns.addon:PLAYER_REGEN_DISABLED()
		ns.addon:PLAYER_ENTERING_WORLD(nil, false, true)
		for _ = 1, 40 do Mock.runTimers(0.1) end
		if pcall(C_UnitAuras.GetAuraDataByIndex, "player", 1) then fail(scenario, "SKIPPED -- the fight hides nothing") end
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
		ns.addon:UNIT_AURA(nil, "player")
		for _ = 1, 40 do Mock.runTimers(0.1) end
		if next(ns.owed) then fail(scenario, tostring(next(ns.owed)) .. " is owed for a buff worn since before") end
	end)
end

---------------------------------------------------------------------------
-- two units the game does not compare
---------------------------------------------------------------------------

do
	local scenario = "third-mock: your dead focus is still offered a resurrection where nothing else is"
	local spells, dead = C_Spell, UnitIsDeadOrGhost
	with(scenario, "camelot", {
		UnitInParty = function(unit) return unit == "party1" end,
		IsInInstance = function() return true, "party" end,
		UnitIsDeadOrGhost = function(unit) if unit == "player" then return dead(unit) end return unit == "focus" end,
		C_Spell = setmetatable({
			GetSpellName = function(id) return id == 2006 and "Resurrection" or spells.GetSpellName(id) end,
			IsSpellUsable = function() return true, false end,
		}, { __index = spells }),
	}, { focus = { "Dora", "Deep" } }, function(ns)
		Mock.class = "PRIEST"
		Mock.knownSpells = { [2006] = true }
		ns.Guard("probe", ns.ProbeCapabilities)
		local db = ns.db.profile
		db.sources.res, db.sources.resStrangers, db.filters.quietInInstances = true, true, true
		Mock.advance(4)
		local found
		for _, entry in ipairs(ns.BuildQueue()) do
			if entry.res and entry.name == H.full("Dora Deep") then found = true end
		end
		if not found then fail(scenario, "she is not offered") end
	end)
end

---------------------------------------------------------------------------
-- chat the game holds back
---------------------------------------------------------------------------

for _, flavour in ipairs({ "camelot", "vanilla" }) do
	local modern = flavour == "camelot"
	local scenario = "third-mock: " .. flavour .. ": the switches for asking in chat say where chat is hidden"
	with(scenario, flavour, {}, { party1 = { "Anna", "Aim" } }, function(ns)
		for _, key in ipairs({ "asked", "courtesyWaterScope" }) do
			local control = findOption(ns.optionsTable, key)
			local desc = control and control.desc
			desc = tostring(type(desc) == "function" and desc() or desc)
			if (desc:find("the game hides chat", 1, true) ~= nil) ~= modern then
				fail(scenario, key .. " says " .. desc)
			end
		end
	end)
end

do
	local scenario = "third-mock: a request in a dungeon that hides chat is not heard, and nothing throws"
	with(scenario, "camelot", { UnitInParty = function(unit) return unit == "party1" end },
		{ party1 = { "Anna", "Aim" } }, function(ns)
		local db = ns.db.profile
		db.sources.asked, db.sources.group, db.sources.self, db.sources.strangers = true, false, false, false
		local function say()
			ns.addon.CHAT_MSG_PARTY(ns.addon, "CHAT_MSG_PARTY", Mock.chatLine("int pls", H.full("Anna Aim"), "Player-1-party1"))
			Mock.advance(3)
			return #ns.BuildQueue()
		end
		Mock.chatHidden = true
		ns.addon:READY_CHECK("READY_CHECK", Mock.SECRET, Mock.SECRET)
		ns.addon:READY_CHECK_FINISHED()
		if say() ~= 0 then fail(scenario, "a line nobody could read was taken for a request") end
		Mock.chatHidden = nil
		if say() ~= 1 then fail(scenario, "SKIPPED -- the same line out in the open is no request") end
	end)
end

---------------------------------------------------------------------------
-- what a fight may not touch
---------------------------------------------------------------------------

do
	-- Nobody names a frame here: every secure one is protected, and a call the client
	-- refuses is a failure of whatever scenario it is made in (tests/scenarios.lua, run.refused).
	local scenario = "third-mock: the names in the list are painted in a fight without touching their buttons"
	with(scenario, "camelot", {}, { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Bert", "Beside" } }, function(ns)
		ns.db.profile.prompt.showQueue = true
		for _ = 1, 3 do ns.addon:Tick() Mock.advance(1) end
		local rows = ns.Prompt:Regions().rowButtons
		if not (rows and rows[1] and rows[1]:IsShown() and Mock.isProtected(rows[1])) then
			fail(scenario, "SKIPPED -- no name's button is up and protected")
		end
		-- With the pull unheard, which would have taken the names off before the lockdown.
		Mock.inCombat = true
		H.owe(ns, "Bert Beside")
		for _ = 1, 3 do
			ns.addon:Tick()
			ns.Prompt:Refresh()
			Mock.advance(1)
		end
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
	end)
end

---------------------------------------------------------------------------
-- the mock's own word
---------------------------------------------------------------------------

do
	local scenario = "third-mock: a hidden value is of its kind, and looking at it is an error"
	local ns = load(scenario)
	if ns then
		for _, kind in ipairs({ "string", "number", "table" }) do
			local v = Mock.secretOf(kind)
			if type(v) ~= kind or not issecretvalue(v) or ns.plain(v) ~= nil then fail(scenario, "a hidden " .. kind .. " gives itself away") end
			for what, look in pairs({ index = function() return v.x end, order = function() return v < v end,
				sum = function() return v + 1 end, length = function() return #v end, call = function() return v() end }) do
				if pcall(look) then fail(scenario, what .. " of a hidden " .. kind .. " passes") end
			end
		end
		if issecretvalue("string") or issecretvalue(nil) or issecretvalue(5) then fail(scenario, "a plain value reads as hidden") end
	end
end

do
	local scenario = "third-mock: a frame has what its kind has on the client under test"
	local ns = load(scenario)
	if ns then
		local frame, button = CreateFrame("Frame", nil, UIParent), CreateFrame("Button", nil, UIParent)
		if frame.SetChecked or frame.SetEnabled or frame:CreateFontString().SetFrameLevel then
			fail(scenario, "a frame has another kind's methods")
		end
		if not (button.SetEnabled and frame.SetFrameLevel and frame:CreateTexture().SetTexCoord) then
			fail(scenario, "a frame lacks its own kind's methods")
		end
		if pcall(frame.SetScript, frame, "OnClick", function() end) then fail(scenario, "a plain frame took a click script") end
		if not pcall(button.SetScript, button, "OnClick", function() end) then fail(scenario, "a button refused one") end
		if pcall(frame.RegisterEvent, frame, "MANNERS_NO_SUCH_EVENT") then fail(scenario, "an unknown event was accepted") end
		Mock.setFlavour("vanilla")
		if pcall(frame.RegisterEvent, frame, "FOG_OF_WAR_UPDATED") then
			fail(scenario, "Classic Era accepted an event it does not send")
		end
	end
	Mock.reset()
end
