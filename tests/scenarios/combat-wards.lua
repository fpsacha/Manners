-- Reactive Fire Ward / Frost Ward buttons belong to Manners: Combat.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive
local FIRE, FROST = 4, 16

local function pull()
	Mock.inCombat = false
	Mock.frameEvent("PLAYER_REGEN_DISABLED")
	Mock.inCombat = true
end

local function shown(ns, key)
	local look = ns.ReactiveWards and ns.ReactiveWards:Look(key)
	return look and look.visible == true and look.alpha == 1
end

do
	local scenario = "combat-wards: classic damage reveals only a known matching ward"
	Mock.reset()
	Mock.setFlavour("vanilla")
	Mock.class = "MAGE"
	Mock.knownSpells = { [10225] = true, [28609] = true }
	Mock.secureActions = true
	local original = _G.C_UnitAuras
	Mock.spellUsable = {
		[10225] = { usable = true, noMana = false },
		[28609] = { usable = true, noMana = false },
	}
	local rawSpells, originalSpells = rawget(_G, "C_Spell"), _G.C_Spell
	rawset(_G, "C_Spell", setmetatable({ IsSpellUsable = function(id)
		local answer = Mock.spellUsable[id]
		return answer and answer.usable, answer and answer.noMana
	end }, { __index = originalSpells }))
	local aura = nil
	rawset(_G, "C_UnitAuras", setmetatable({
		GetAuraDataByIndex = function(unit, index, filter)
			if unit == "player" and filter == "HELPFUL" and index == 1 and aura then
				return { spellId = aura }
			end
			return nil
		end,
	}, { __index = original }))
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		local profile = ns.db.profile
		if profile.prompt.reactiveWards ~= false then fail(scenario, "the ward button is on by default") end
		if not H.findOption(ns.optionsTable, "reactiveWards") then
			fail(scenario, "the ward switch is missing from the options")
		end
		profile.prompt.reactiveWards = true
		ns.ReactiveWards:Refresh()
		local fire = ns.ReactiveWards:Button("fire")
		local frost = ns.ReactiveWards:Button("frost")
		local promptMacro = ns.Prompt:GetButton():GetAttribute("macrotext1")
		if not (fire and frost) then fail(scenario, "the known ward buttons were not pre-made") end
		if fire:GetAttribute("macrotext1") ~= "/cast Fire Ward"
			or frost:GetAttribute("macrotext1") ~= "/cast Frost Ward" then
			fail(scenario, "the ward buttons were not pre-armed out of combat")
		end
		pull()
		Mock.frameEvent("UNIT_COMBAT", "player", "HEAL", "", 100, FIRE)
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 100, 1)
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 100, FIRE + FROST)
		if shown(ns, "fire") or shown(ns, "frost") then
			fail(scenario, "a non-concrete or ambiguous event revealed a ward")
		end
		profile.prompt.reactiveWards = false
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 100, FIRE)
		if shown(ns, "fire") or shown(ns, "frost") then
			fail(scenario, "a disabled ward option revealed a button in combat")
		end
		profile.prompt.reactiveWards = true
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "CRITICAL", 100, FIRE)
		if not shown(ns, "fire") or shown(ns, "frost") then
			fail(scenario, "fire damage did not reveal Fire Ward alone")
		end
		Mock.spellUsable[10225] = { usable = Mock.SECRET, noMana = false }
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 100, FIRE)
		if shown(ns, "fire") then fail(scenario, "a secret usability answer revealed Fire Ward") end
		Mock.spellUsable[10225] = { usable = false, noMana = true }
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 100, FIRE)
		if shown(ns, "fire") then fail(scenario, "insufficient mana revealed Fire Ward") end
		Mock.spellUsable[10225] = { usable = false, noMana = false }
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 100, FIRE)
		if shown(ns, "fire") then fail(scenario, "an unusable Fire Ward was revealed") end
		Mock.spellUsable[10225] = { usable = true, noMana = false }
		Mock.spellCooldowns = { [10225] = { startTime = GetTime(), duration = 30 } }
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 100, FIRE)
		if shown(ns, "fire") then fail(scenario, "Fire Ward's cooldown revealed its button") end
		Mock.spellCooldowns = nil
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 100, FIRE)
		if not shown(ns, "fire") then fail(scenario, "a ready Fire Ward did not reappear") end
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 75, FROST)
		if shown(ns, "fire") or not shown(ns, "frost") then
			fail(scenario, "frost damage did not replace Fire Ward with Frost Ward")
		end
		if ns.Prompt:GetButton():GetAttribute("macrotext1") ~= promptMacro then
			fail(scenario, "a ward damage event re-armed the main prompt in combat")
		end
		aura = 10225
		Mock.frameEvent("UNIT_AURA", "player", {})
		if shown(ns, "fire") or shown(ns, "frost") then
			fail(scenario, "an active ward stayed visible")
		end
		aura = nil
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 50, FIRE)
		Mock.frameEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-guid", 10225)
		if shown(ns, "fire") or shown(ns, "frost") then
			fail(scenario, "a successful ward cast did not clear the button")
		end
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 50, FIRE)
		profile.prompt.reactiveWards = false
		ns.ReactiveWards:Release()
		if shown(ns, "fire") or not ns.ReactiveWards:Look("fire").cover:IsShown() then
			fail(scenario, "turning the option off left an invisible secure ward clickable")
		end
		profile.prompt.reactiveWards = true
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
		if shown(ns, "fire") or shown(ns, "frost") then
			fail(scenario, "the fight's end did not clear the ward button")
		end
		Mock.knownSpells[28609] = nil
		ns.ReactiveWards.Learn()
		ns.ReactiveWards:Refresh()
		if frost:GetAttribute("macrotext1") ~= nil then
			fail(scenario, "an unlearned Frost Ward stayed armed")
		end
		pull()
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 100, FROST)
		if shown(ns, "frost") then fail(scenario, "an unlearned Frost Ward was revealed") end
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 100, FIRE)
		local pending = {}
		ns.pendingClick = pending
		local ok = pcall(frost:GetScript("PreClick"), frost, "LeftButton")
		if not ok or not shown(ns, "fire") or ns.pendingClick ~= pending then
			fail(scenario, "an unlearned ward key disturbed the active ward or pending press")
		end
		ns.pendingClick = nil
	end
	rawset(_G, "C_UnitAuras", original)
	rawset(_G, "C_Spell", rawSpells)
	Mock.reset()
end

do
	for _, flavour in ipairs({ "camelot", "mainline" }) do
		local scenario = "combat-wards: " .. flavour .. " does not fake secret school damage"
		Mock.reset()
		Mock.setFlavour(flavour)
		Mock.class = "MAGE"
		Mock.knownSpells = { [10225] = true, [28609] = true }
		local ns = load(scenario)
		if ns then
			drive(scenario, ns)
			ns.db.profile.prompt.reactiveWards = true
			ns.ReactiveWards:Refresh()
			if ns.ReactiveWards:Button("fire") or ns.ReactiveWards:Button("frost") then
				fail(scenario, "a secret-restricted client made ward buttons")
			end
			local control = H.findOption(ns.optionsTable, "reactiveWards")
			if not control or control.hidden() ~= true then
				fail(scenario, "the unsupported client's options offered reactive wards")
			end
		end
		Mock.reset()
	end
end

do
	local scenario = "combat-wards: disabled Combat and reload leave no armed ward button"
	Mock.reset()
	Mock.setFlavour("tbc")
	Mock.class = "MAGE"
	Mock.knownSpells = { [27128] = true, [32796] = true }
	Mock.spellUsable = {
		[27128] = { usable = true, noMana = false },
		[32796] = { usable = true, noMana = false },
	}
	local rawSpells, originalSpells = rawget(_G, "C_Spell"), _G.C_Spell
	rawset(_G, "C_Spell", setmetatable({ IsSpellUsable = function(id)
		local answer = Mock.spellUsable[id]
		return answer and answer.usable, answer and answer.noMana
	end }, { __index = originalSpells }))
	local ns = load(scenario, true)
	if ns then
		drive(scenario, ns)
		if ns.ReactiveWards then fail(scenario, "the core made reactive wards without Combat") end
		local module = H.loadModule(scenario, "Modules/Combat/Manners_Combat.toc")
		if module then
			ns.db.profile.prompt.reactiveWards = true
			ns.ReactiveWards:Refresh()
			pull()
			Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 100, FIRE)
			if not shown(ns, "fire") then fail(scenario, "TBC did not reveal Fire Ward") end
			Mock.inCombat = false
			local realAddOns = rawget(_G, "C_AddOns")
			local states = { Manners_Combat = 2 }
			rawset(_G, "C_AddOns", {
				GetAddOnEnableState = function(folder) return states[folder] or 0 end,
				DisableAddOn = function(folder) states[folder] = 0 end,
				EnableAddOn = function(folder) states[folder] = 2 end,
			})
			MannersAPI:SetModuleEnabled("combat", false)
			if shown(ns, "fire") or ns.ReactiveWards:Button("fire"):GetAttribute("macrotext1") then
				fail(scenario, "suspending Combat left a ward visible or armed")
			end
			local events = ns.ReactiveWards.frame
				and (ns.ReactiveWards.frame._events or ns.ReactiveWards.frame.events)
			if events and next(events) then
				fail(scenario, "suspending Combat left ward events registered")
			end
			rawset(_G, "C_AddOns", realAddOns)
		end
	end
	rawset(_G, "C_Spell", rawSpells)
	Mock.reset()
end

-- A controller or a key (asked for on CurseForge, 8 December 2026: "I can't bind
-- any of the combat clickables to my action bar"): each ward has a line in Key
-- Bindings, Manners: Combat, which clicks the button the ward is armed on.
do
	local scenario = "combat-wards: each ward has a key binding that clicks its armed button"
	Mock.reset()
	Mock.setFlavour("vanilla")
	Mock.class = "MAGE"
	Mock.knownSpells = { [10225] = true, [28609] = true }
	Mock.secureActions = true
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		local f = io.open(dir .. "/Modules/Combat/Bindings.xml", "r")
		local xml = f and f:read("*a") or ""
		if f then f:close() end
		ns.db.profile.prompt.reactiveWards = true
		ns.ReactiveWards:Refresh()
		for _, case in ipairs({ { key = "fire", name = "MannersFireWard", label = "Fire Ward in a fight" },
			{ key = "frost", name = "MannersFrostWard", label = "Frost Ward in a fight" } }) do
			local command = "CLICK " .. case.name .. ":LeftButton"
			if not xml:find('name="' .. command .. '"', 1, true) then fail(scenario, "Bindings.xml has no " .. command) end
			if _G["BINDING_NAME_" .. command] ~= case.label then
				fail(scenario, case.key .. ": the binding is named " .. tostring(_G["BINDING_NAME_" .. command]))
			end
			local button = ns.ReactiveWards:Button(case.key)
			local named = Mock.namedFrames and Mock.namedFrames[case.name]
			if not button or named ~= button then
				fail(scenario, case.key .. ": the binding's " .. case.name .. " is not the ward's button")
			end
		end
		for _, e in ipairs(ns.errors or {}) do fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err)) end
	end
	Mock.reset()
end

do
	local scenario = "combat-wards: the two wards stand side by side among the fight cards, on no other"
	Mock.reset()
	Mock.setFlavour("vanilla")
	Mock.class = "MAGE"
	Mock.playerRace = "Scourge"
	Mock.knownSpells = { [7744] = true, [10225] = true, [28609] = true, [475] = true }
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		local p = ns.db.profile.prompt
		p.breakFree, p.cureFight, p.reactiveWards = true, true, true
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.BreakFree:Refresh()
		ns.CureFight:Refresh()
		ns.ReactiveWards:Refresh()
		local at = ns.Moments.Groups.at
		local fire, frost = at["@fireward"], at["@frostward"]
		if not (fire and frost and at["@cure"] and at["@breakfree"]) then fail(scenario, "one of them has no place") return end
		if frost.x - fire.x ~= fire.cell + 8 or frost.y ~= fire.y then fail(scenario, "Frost Ward does not stand beside Fire Ward") end
		for a, one in pairs(at) do
			for b, two in pairs(at) do
				if a < b and math.abs(one.x - two.x) < one.cell and math.abs(one.y - two.y) < one.cell then fail(scenario, a .. " is on " .. b) end
			end
		end
		-- The wards switched off, the others close up.
		p.reactiveWards = false
		ns.ReactiveWards:Refresh()
		if at["@fireward"] or at["@breakfree"].x + at["@cure"].x ~= 0 then fail(scenario, "the row keeps a place for a ward switched off") end
	end
	Mock.reset()
end

-- The game's word for a hit on you is "WOUND" (Blizzard_FrameXML's
-- CombatFeedback.lua on Classic Era and Burning Crusade), never "DAMAGE".
do
	local scenario = "combat-wards: a ward learned after the options were opened is armed as the switch goes on"
	Mock.reset()
	Mock.setFlavour("vanilla")
	Mock.class = "MAGE"
	Mock.knownSpells = { [10225] = true }
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		ns.db.profile.prompt.reactiveWards = false
		if not ns.ReactiveWards.Knows() then fail(scenario, "SKIPPED -- Fire Ward is not known") end
		Mock.knownSpells[28609] = true
		Mock.frameEvent("SPELLS_CHANGED")
		ns.db.profile.prompt.reactiveWards = true
		ns.ReactiveWards:Refresh()
		for key, want in pairs({ fire = "/cast Fire Ward", frost = "/cast Frost Ward" }) do
			local button = ns.ReactiveWards:Button(key)
			local macro = button and button:GetAttribute("macrotext1")
			if macro ~= want then fail(scenario, key .. " holds " .. tostring(macro) .. ", not " .. want) end
		end
	end
	Mock.reset()
end

-- [second pass, 2]
-- A mage is nearly always casting or in the global cooldown when a hit lands: the ward
-- comes up as soon as a press could go out, and not for a cooldown.
do
	local scenario = "combat-wards: a hit during your own cast brings the ward up as the cast ends"
	Mock.reset()
	Mock.setFlavour("vanilla")
	Mock.class = "MAGE"
	Mock.knownSpells = { [10225] = true, [28609] = true }
	local realCast, realSpells, spells = rawget(_G, "UnitCastingInfo"), rawget(_G, "C_Spell"), _G.C_Spell
	rawset(_G, "C_Spell", setmetatable({ IsSpellUsable = function() return true, false end }, { __index = spells }))
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		ns.db.profile.prompt.reactiveWards = true
		ns.ReactiveWards:Refresh()
		Mock.timers = {}
		pull()
		local ends = GetTime() + 2
		rawset(_G, "UnitCastingInfo", function(unit)
			if unit ~= "player" or GetTime() >= ends then return nil end
			return "Frostbolt", "Frostbolt", 1, (ends - 2.5) * 1000, ends * 1000, false, "Cast-1", false, 116
		end)
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 100, FIRE)
		if shown(ns, "fire") then fail(scenario, "it is up while a press could not go out") end
		Mock.runTimers(1)
		if shown(ns, "fire") then fail(scenario, "it came up in the middle of the cast") end
		Mock.runTimers(1.2)
		if not shown(ns, "fire") then fail(scenario, "the cast over, the hit is forgotten") end
		-- Up already, another hit of the same school in the next cast leaves it up.
		ends = GetTime() + 2
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 100, FIRE)
		if not shown(ns, "fire") then fail(scenario, "a second hit in a cast took it down") end
		-- Nor cast after cast: the ward is as ready as it was.
		for _, step in ipairs({ 2, 3, 3, 3 }) do
			Mock.advance(step)
			ends = GetTime() + 3
			Mock.runTimers(0.1)
		end
		if not shown(ns, "fire") then fail(scenario, "cast after cast took a ready ward down") end
		-- The ward itself cooling down is no wait of this kind.
		Mock.frameEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-guid", 10225)
		Mock.runTimers(3)
		ends = 0
		Mock.spellCooldowns = { [10225] = { startTime = GetTime(), duration = 30 } }
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 100, FIRE)
		Mock.runTimers(31)
		if shown(ns, "fire") then fail(scenario, "a hit half a minute old brought it up after the cooldown") end
		Mock.spellCooldowns = nil
		-- One hit, then cast after cast: it is not remembered past its six seconds.
		ends = GetTime() + 2.5
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 100, FIRE)
		for _ = 1, 4 do
			Mock.advance(2.5)
			ends = GetTime() + 2.5
			Mock.runTimers(0.1)
		end
		ends = 0
		Mock.runTimers(3)
		if shown(ns, "fire") then fail(scenario, "a hit from many casts ago brought it up") end
		-- The fight over meanwhile: nothing comes up.
		ends = GetTime() + 2
		Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 100, FIRE)
		Mock.inCombat = false
		ns.ReactiveWards:Release()
		Mock.runTimers(3)
		if shown(ns, "fire") then fail(scenario, "it came up after the fight") end
		for _, e in ipairs(ns.errors or {}) do fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err)) end
	end
	rawset(_G, "UnitCastingInfo", realCast)
	rawset(_G, "C_Spell", realSpells)
	Mock.inCombat = false
	Mock.reset()
end
