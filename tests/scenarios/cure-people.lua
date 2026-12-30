-- A button for each person in the party (Modules/Combat/CureFight.lua,
-- prompt.cureFightPeople): a click on the cure button casts at what is under
-- the mouse, which is the button, so each cure button also has five small
-- secure buttons, one for you and one for each of party1 to party4, each armed
-- out of combat with the cure and a unit of its own. In a fight Lua lights the
-- one of somebody who needs the cure and darkens it again when the debuff goes
-- and at the release; a cover of its own stands over each while it is dark.
--
-- The mock's aura list knows no debuffs, so the session stands its own
-- C_UnitAuras in front of it, as tests/scenarios/curefight-cover.lua does.
--
-- Every name starts with "cure-people:".

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt = H.strangers, H.freshPrompt

local COMMAND = "CLICK MannersCureFight:LeftButton"
local PARTY = { party1 = { "Gwen", "Hale" }, party2 = { "Hugo", "Holt" }, party3 = { "Ivy", "Isle" } }
local WHO = { "player", "party1", "party2", "party3", "party4" }
local MOTW, CURE_POISON, REMOVE_CURSE = 1126, 8946, 2782
local NAMES = { [1126] = "Mark of the Wild", [8946] = "Cure Poison", [2782] = "Remove Curse" }
local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "UnitInParty", "C_UnitAuras", "C_Spell", "UnitIsUnit",
	"UnitGUID", "UnitCanAssist", "UnitExists" }

-- One session: a druid in a party of four on Classic Era; env.key binds a key.
local function with(scenario, env, body)
	Mock.reset()
	Mock.setFlavour("vanilla")
	Mock.class = "DRUID"
	Mock.groupSize = 4
	Mock.held = { [MOTW] = true }
	local restore = strangers(PARTY)
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local world = { debuffs = {}, known = {} }
	for _, id in ipairs({ MOTW, CURE_POISON, REMOVE_CURSE }) do world.known[id] = true end
	local ok, err = pcall(function()
		rawset(_G, "IsSpellKnown", function(id) return world.known[id] == true end)
		rawset(_G, "IsPlayerSpell", function(id) return world.known[id] == true end)
		rawset(_G, "UnitInParty", function(unit) return type(unit) == "string" and unit:find("^party%d+$") ~= nil end)
		local baseAuras, baseSpell = C_UnitAuras, C_Spell
		rawset(_G, "C_UnitAuras", setmetatable({
			GetAuraDataByIndex = function(unit, index, filter)
				if filter ~= "HARMFUL" then return baseAuras.GetAuraDataByIndex(unit, index, filter) end
				local d = world.debuffs[unit] and world.debuffs[unit][index]
				if not d then return nil end
				return { name = "Bad thing", spellId = 90000, dispelName = d.kind, expirationTime = Mock.now + d.left,
					duration = 60, canActivePlayerDispel = true, isHarmful = true, auraInstanceID = 9000 + index }
			end,
		}, { __index = baseAuras }))
		rawset(_G, "C_Spell", setmetatable({
			GetSpellName = function(id) return NAMES[id] or baseSpell.GetSpellName(id) end,
			IsSpellUsable = function() return true, false end,
		}, { __index = baseSpell }))
		local realIsUnit, realCanAssist = saved.UnitIsUnit or UnitIsUnit, saved.UnitCanAssist or UnitCanAssist
		rawset(_G, "UnitIsUnit", function(a, b) return realIsUnit(a, b) end)
		rawset(_G, "UnitGUID", function(unit) return "G-" .. tostring(unit) end)
		rawset(_G, "UnitCanAssist", function(a, b) return realCanAssist(a, b) end)
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		Mock.timers = {}
		Mock.secureActions = true
		Mock.eventSink = ns.addon
		ns.KeyNudge = nil
		ns.db.profile.verbose = true
		ns.db.profile.prompt.cureFight = true
		-- One button, Shift for the second cure: the poison is the first button's.
		ns.db.profile.prompt.cureFightEach = false
		if env.setup then env.setup(ns) end
		ns.Guard("probe", ns.ProbeCapabilities)
		Mock.bindings = Mock.bindings or {}
		if env.key then Mock.bindings[env.key] = COMMAND end
		ns.addon:Tick()
		Mock.runTimers(0)
		body(ns, world)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	Mock.inCombat = false
	Mock.modifiers = {}
	restore()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function pull(ns)
	Mock.inCombat = false
	ns.addon:PLAYER_REGEN_DISABLED()
	Mock.inCombat = true
	Mock.frameEvent("PLAYER_REGEN_DISABLED")
	Mock.runTimers(0)
end

local function release(ns)
	Mock.inCombat = false
	ns.addon:PLAYER_REGEN_ENABLED()
	Mock.frameEvent("PLAYER_REGEN_ENABLED")
	Mock.runTimers(0)
end

local function settle(seconds) Mock.runTimers(seconds or 0.11) end

local function drain()
	for _ = 1, 6 do settle() end
end

local function landed(unit, kind)
	Mock.frameEvent("UNIT_AURA", unit, { addedAuras = { { isHarmful = true, dispelName = kind or "Curse" } } })
	settle()
	drain()
end

local function cleared(unit)
	Mock.frameEvent("UNIT_AURA", unit, {})
	settle()
	drain()
end

-- The person button of a slot, and its cover (the one frame child it has).
local function person(slot, n) return Mock.namedFrames["MannersCureWho" .. slot .. "_" .. n] end
local function coverOf(button)
	for _, kid in ipairs(button._kids or {}) do
		if kid._frameType == "Frame" then return kid end
	end
end

-- The words a person's button shows, its name and its modifier.
local function words(b)
	local out = {}
	for _, kid in ipairs(b._kids or {}) do
		if kid._frameType == "FontString" and kid.GetText and (kid:GetText() or "") ~= "" then out[#out + 1] = kid:GetText() end
	end
	return table.concat(out, "|")
end

-- Which of the five are lit (alpha 1, cover down), as a string of 0 and 1; a
-- button lit with its cover up, or dark with its cover down, is a fault.
local function row(s, slot)
	local out = {}
	for n = 1, 5 do
		local b = person(slot or 1, n)
		if not b then return nil end
		local lit, cover = b:GetAlpha() == 1, coverOf(b)
		if not cover then fail(s, "button " .. n .. " has no cover") return nil end
		if lit == cover:IsShown() then
			fail(s, ("button %d: alpha %s with its cover %s"):format(n, tostring(b:GetAlpha()), cover:IsShown() and "up" or "down"))
		end
		out[n] = lit and "1" or "0"
	end
	return table.concat(out)
end

local function lineHas(ns, text)
	for _, line in ipairs(ns.CureFightLines()) do
		if line:find(text, 1, true) then return true end
	end
	return false
end

do
	local s = "cure-people: the five buttons are armed out of a fight with their own unit"
	with(s, {}, function(ns)
		for n = 1, 5 do
			local b = person(1, n)
			if not b then fail(s, "no button " .. n) return end
			if b:GetAttribute("type1") ~= "spell" then fail(s, n .. ": type1 " .. tostring(b:GetAttribute("type1"))) end
			if b:GetAttribute("spell") ~= "Remove Curse" then fail(s, n .. ": spell " .. tostring(b:GetAttribute("spell"))) end
			if b:GetAttribute("unit") ~= WHO[n] then fail(s, n .. ": unit " .. tostring(b:GetAttribute("unit"))) end
			if b:GetAttribute("macrotext1") ~= nil then fail(s, n .. ": a macro on a person's button") end
			if b:GetAttribute("type2") ~= "none" then fail(s, n .. ": the right button is not none") end
			if b:IsShown() then fail(s, n .. ": shown out of a fight") end
			if b:GetAlpha() ~= 0 then fail(s, n .. ": not at alpha 0") end
			local cover = coverOf(b)
			if cover and cover:IsShown() then fail(s, n .. ": a cover out of a fight") end
		end
		if not lineHas(ns, "a button for each person: on; 5 armed") then
			fail(s, "the debug line: " .. table.concat(ns.CureFightLines(), " / "))
		end
		if person(2, 1) then fail(s, "a second slot's buttons with one cure button") end
	end)
end

do
	local s = "cure-people: in a fight the button of the one who needs the cure lights, the rest stay dark"
	with(s, {}, function(ns, world)
		pull(ns)
		drain()
		if row(s) ~= "00000" then fail(s, "lit at the pull: " .. tostring(row(s))) end
		if not person(1, 3):IsShown() then fail(s, "the header did not show the buttons at the pull") end
		world.debuffs.party2 = { { kind = "Curse", left = 30 } }
		landed("party2")
		if row(s) ~= "00100" then fail(s, "party2 carries a curse, row " .. tostring(row(s))) end
		local b = person(1, 3)
		local shown = words(b)
		if not shown:find("Hugo", 1, true) then fail(s, "the button does not show the name: '" .. shown .. "'") end
		if words(person(1, 2)) ~= "" then fail(s, "a dark button shows words: '" .. words(person(1, 2)) .. "'") end
		local look = ns.CureFight:Look(1)
		if not ((tostring(look.says or ""):match("^([^\n]*)") or "") or ""):find("Hugo", 1, true) then fail(s, "the slot's own line lost the name") end
	end)
end

do
	local s = "cure-people: two people needing it light two buttons, and each goes dark when its debuff goes"
	with(s, {}, function(ns, world)
		pull(ns)
		drain()
		world.debuffs.party1 = { { kind = "Curse", left = 30 } }
		world.debuffs.party3 = { { kind = "Curse", left = 30 } }
		landed("party1")
		landed("party3")
		if row(s) ~= "01010" then fail(s, "two cursed, row " .. tostring(row(s))) end
		world.debuffs.party1 = nil
		cleared("party1")
		if row(s) ~= "00010" then fail(s, "party1 cured, row " .. tostring(row(s))) end
		-- Still lit when the fight ends: dark and uncovered after it.
		release(ns)
		for n = 1, 5 do
			local b = person(1, n)
			if b:GetAlpha() ~= 0 then fail(s, n .. ": alpha " .. tostring(b:GetAlpha()) .. " after the fight") end
			if coverOf(b):IsShown() then fail(s, n .. ": a cover after the fight") end
		end
	end)
end

do
	local s = "cure-people: a click on a lit person's button casts the cure at that person"
	with(s, {}, function(ns, world)
		pull(ns)
		drain()
		world.debuffs.party2 = { { kind = "Curse", left = 30 } }
		landed("party2")
		local b = person(1, 3)
		if Mock.clickAt(b) ~= b then fail(s, "the click did not reach the lit button") end
		local cast = (Mock.castLog or {})[1]
		if not (cast and cast.spell == "Remove Curse" and cast.onto == "party2") then
			fail(s, "the cast: " .. tostring(cast and cast.spell) .. " onto " .. tostring(cast and cast.onto))
		end
		-- A dark one swallows the click.
		local dark = person(1, 2)
		if Mock.clickAt(dark) == dark then fail(s, "a click on a dark person's button reached it") end
		if #Mock.castLog ~= 1 then fail(s, "a dark button cast") end
	end)
end

do
	local s = "cure-people: with the setting off no button is armed or lit"
	with(s, {}, function(ns, world)
		ns.db.profile.prompt.cureFightPeople = false
		ns.CureFight:Refresh()
		for n = 1, 5 do
			local b = person(1, n)
			if b:GetAttribute("type1") ~= nil or b:GetAttribute("unit") ~= nil then fail(s, n .. ": still armed") end
		end
		pull(ns)
		drain()
		world.debuffs.party2 = { { kind = "Curse", left = 30 } }
		landed("party2")
		if row(s) ~= "00000" then fail(s, "lit with the setting off: " .. tostring(row(s))) end
		for n = 1, 5 do
			if person(1, n):IsShown() then fail(s, n .. ": shown with the setting off") end
		end
		if not lineHas(ns, "a button for each person: off; 0 armed") then
			fail(s, "the debug line: " .. table.concat(ns.CureFightLines(), " / "))
		end
		local line = (tostring(ns.CureFight:Look(1).says or ""):match("\n(.*)$") or "") or ""
		if line ~= "Cursed -- target Hugo and click" then fail(s, "the line with the setting off: " .. line) end
	end)
end

do
	local s = "cure-people: the line says click the person's button with no key, and keeps the key line with one"
	with(s, {}, function(ns, world)
		pull(ns)
		drain()
		world.debuffs.party2 = { { kind = "Curse", left = 30 } }
		landed("party2")
		local line = (tostring(ns.CureFight:Look(1).says or ""):match("\n(.*)$") or "") or ""
		if line ~= "Cursed -- click Hugo's button" then fail(s, "no key: " .. line) end
	end)
	with(s, { key = "F" }, function(ns, world)
		pull(ns)
		drain()
		world.debuffs.party2 = { { kind = "Curse", left = 30 } }
		landed("party2")
		local line = (tostring(ns.CureFight:Look(1).says or ""):match("\n(.*)$") or "") or ""
		if line ~= "Cursed -- point at Hugo and press F" then fail(s, "a key bound: " .. line) end
	end)
end

do
	local s = "cure-people: the Shift cure of the first button is mirrored on its people's buttons"
	with(s, {}, function(ns, world)
		for n = 1, 5 do
			local b = person(1, n)
			if b:GetAttribute("shift-type1") ~= "spell" or b:GetAttribute("shift-spell1") ~= "Cure Poison" then
				fail(s, n .. ": shift " .. tostring(b:GetAttribute("shift-type1")) .. " " .. tostring(b:GetAttribute("shift-spell1")))
			end
		end
		-- A poison is the Shift cure: its person's button is lit and says Shift.
		pull(ns)
		drain()
		world.debuffs.party1 = { { kind = "Poison", left = 30 } }
		landed("party1", "Poison")
		if row(s) ~= "01000" then fail(s, "party1 poisoned, row " .. tostring(row(s))) end
		if not words(person(1, 2)):find("Shift", 1, true) then fail(s, "no Shift on the button: '" .. words(person(1, 2)) .. "'") end
		Mock.modifiers = { shift = true }
		local b = person(1, 2)
		Mock.clickAt(b)
		Mock.modifiers = {}
		local cast = (Mock.castLog or {})[1]
		if not (cast and cast.spell == "Cure Poison" and cast.onto == "party1") then
			fail(s, "a Shift click: " .. tostring(cast and cast.spell) .. " onto " .. tostring(cast and cast.onto))
		end
	end)
end

do
	local s = "cure-people: nothing protected is called through a fight"
	with(s, {}, function(ns, world)
		for n = 1, 5 do Mock.protect(person(1, n)) end
		pull(ns)
		Mock.protectedCalls = {}
		drain()
		world.debuffs.party2 = { { kind = "Curse", left = 30 } }
		landed("party2")
		world.debuffs.party2 = nil
		cleared("party2")
		if #Mock.protectedCalls > 0 then
			fail(s, "a protected call under the lockdown: " .. tostring(Mock.protectedCalls[1].method or Mock.protectedCalls[1]))
		end
	end)
end

do
	local s = "cure-people: a second cure button has a row of its own for its own cure"
	with(s, { setup = function(ns) ns.db.profile.prompt.cureFightEach = true end }, function(ns, world)
		for n = 1, 5 do
			local b = person(2, n)
			if not b then fail(s, "no second-slot button " .. n) return end
			if b:GetAttribute("spell") ~= "Cure Poison" or b:GetAttribute("unit") ~= WHO[n] then
				fail(s, n .. ": " .. tostring(b:GetAttribute("spell")) .. " at " .. tostring(b:GetAttribute("unit")))
			end
			if b:GetAttribute("shift-type1") ~= nil then fail(s, n .. ": a Shift clause on the second slot") end
		end
		pull(ns)
		drain()
		world.debuffs.party1 = { { kind = "Poison", left = 30 } }
		world.debuffs.party2 = { { kind = "Curse", left = 30 } }
		landed("party1", "Poison")
		landed("party2", "Curse")
		if row(s, 1) ~= "00100" then fail(s, "first slot (the curse): " .. tostring(row(s, 1))) end
		if row(s, 2) ~= "01000" then fail(s, "second slot (the poison): " .. tostring(row(s, 2))) end
		if not person(2, 2):IsShown() then fail(s, "the second row is not shown in the fight") end
	end)
end

do
	local s = "cure-people: somebody out of reach has a dark button until they come back"
	with(s, {}, function(ns, world)
		world.debuffs.party2 = { { kind = "Curse", left = 60 } }
		Mock.rangeByUnit = { party2 = false }
		pull(ns)
		drain()
		if row(s) ~= "00000" then fail(s, "lit for somebody out of reach: " .. tostring(row(s))) end
		Mock.rangeByUnit = nil
		Mock.runTimers(0.6)
		drain()
		if row(s) ~= "00100" then fail(s, "not lit once they came back into reach: " .. tostring(row(s))) end
	end)
	Mock.rangeByUnit = nil
end

-- Only you and the party there is at the pull get a button on the screen: an
-- unseen button nobody could need would only stand in the way of a click.
do
	local scenario = "cure-people: only the party there is gets buttons, none alone"
	with(scenario, {}, function(ns)
		pull(ns)
		local header = ns.CureFight:Header()
		if header:GetAttribute("manners-party") ~= 4 then
			fail(scenario, "the header counts " .. tostring(header:GetAttribute("manners-party")) .. " people, wanted 4 (you and three)")
		end
		for n = 1, 5 do
			local b = person(1, n)
			if not b then
				fail(scenario, "no button " .. n)
			elseif b:IsShown() ~= (n <= 4) then
				fail(scenario, "button " .. n .. " shown: " .. tostring(b:IsShown()))
			end
		end
		release(ns)
		Mock.groupSize = 0
		local exists = UnitExists
		rawset(_G, "UnitExists", function(unit)
			if type(unit) == "string" and unit:find("^party%d$") then return false end
			return exists(unit)
		end)
		-- The pull's event comes before the lockdown, as on the client.
		ns.addon:PLAYER_REGEN_DISABLED()
		Mock.frameEvent("PLAYER_REGEN_DISABLED")
		Mock.inCombat = true
		Mock.runTimers(0)
		if header:GetAttribute("manners-party") ~= 0 then
			fail(scenario, "alone, the header counts " .. tostring(header:GetAttribute("manners-party")))
		end
		for n = 1, 5 do
			local b = person(1, n)
			if b and b:IsShown() then fail(scenario, "alone, button " .. n .. " is on the screen") end
		end
		release(ns)
	end)
end

-- The achievements hear of a cure in a fight once its cast has gone out: the
-- person whose button it was, or your target for the cure button itself; never
-- yourself, and never for another spell.
do
	local s = "cure-people: a cure in a fight is counted once it has gone out, for whoever it reached"
	MannersAchievementsDB = nil
	with(s, {}, function(ns, world)
		local heard = {}
		MannersAPI:RegisterCallback("Cure.Given", function(_, name, inGroup)
			heard[#heard + 1] = tostring(name) .. "/" .. tostring(inGroup)
		end)
		local function said() return table.concat(heard, ", ") end
		local function went(id) Mock.deliver(ns.CureFight.frame, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", id) end
		pull(ns)
		drain()
		world.debuffs.party2 = { { kind = "Curse", left = 30 } }
		landed("party2")
		Mock.clickAt(person(1, 3))
		if said() ~= "" then fail(s, "counted before the cast went out: " .. said()) end
		went(REMOVE_CURSE)
		if said() ~= "Hugo/true" then fail(s, "Hugo's cure reads: " .. said()) end
		-- Another spell of yours going out after the click is no cure.
		Mock.advance(3)
		Mock.clickAt(person(1, 3))
		went(MOTW)
		went(REMOVE_CURSE)
		if #heard ~= 1 then fail(s, "another spell was counted as the cure: " .. said()) end
		-- Your own button.
		world.debuffs.player = { { kind = "Curse", left = 30 } }
		landed("player")
		Mock.advance(3)
		Mock.clickAt(person(1, 1))
		went(REMOVE_CURSE)
		if #heard ~= 1 then fail(s, "a cure on yourself was counted: " .. said()) end
		-- The cure button itself, at your target.
		Mock.unitNames.target = { "Zoe", "Zest" }
		world.debuffs.target = { { kind = "Curse", left = 30 } }
		Mock.frameEvent("PLAYER_TARGET_CHANGED")
		drain()
		Mock.advance(3)
		local button = Mock.namedFrames.MannersCureFight
		button.scripts.PreClick(button, "LeftButton", true)
		went(REMOVE_CURSE)
		if heard[2] ~= "Zoe/false" then fail(s, "the cure at your target reads: " .. said()) end
		release(ns)
	end)
end
