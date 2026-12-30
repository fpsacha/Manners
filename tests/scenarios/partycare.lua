-- #163. A selected heal gets a fixed spell button per party slot.
local _, H = ...
local key = "combat-target_heal-flash-heal"
local function check(label, client, body, class, id)
	local s = "partycare: " .. label
	Mock.reset()
	Mock.setFlavour(client)
	Mock.secureActions = true
	Mock.class, Mock.knownSpells = "PRIEST", { [2061] = true, [17] = true }
	if class then Mock.class, Mock.knownSpells = class, { [id] = true } end
	Mock.groupSize = 5
	local w = { health = { party1 = 49, party2 = 50, party3 = 100, party4 = 12 }, names = {
		target = { "Enemy" }, party1 = { "Anna", "Aim" }, party2 = { "Beth", "Bow" },
		party3 = { "Cara", "Cold" }, party4 = { "Dave", "Dawn" },
	} }
	local restore = H.strangers(w.names)
	local saved = {}
	local states = {}
	local overrides = {
		C_AddOns = {
			GetAddOnEnableState = function(folder) return states[folder] or 2 end,
			EnableAddOn = function(folder) states[folder] = 2 end,
			DisableAddOn = function(folder) states[folder] = 0 end,
		},
		IsSpellInRange = function(name, unit)
			if name == w.legacy and unit == "party4" then return 0 end
			return 1
		end,
		UnitHealth = function(unit) return w.health[unit] or 100 end,
		UnitHealthMax = function() return 100 end,
		UnitCanAssist = function(_, unit) return unit ~= "target" and unit ~= w.hostile end,
		UnitIsDeadOrGhost = function(unit) return unit == w.dead end,
		UnitIsConnected = function(unit) return unit ~= w.offline end,
		IsInRaid = function() return w.raid == true end,
		C_Spell = setmetatable({ IsSpellInRange = function(_, unit) return unit ~= w.far end }, { __index = C_Spell }),
		UnitHealthPercent = function(unit, _, curve)
			if curve and unit == "party1" then w.curved = unit return Mock.secretOf("number") end
		end,
		C_CurveUtil = { CreateCurve = function() return { SetType = function() end, AddPoint = function() end } end },
		Enum = setmetatable({ LuaCurveType = { Linear = 1, Step = 2 } }, { __index = Enum }),
	}
	for name, value in pairs(overrides) do saved[name] = rawget(_G, name) rawset(_G, name, value) end
	local ok, err = pcall(function()
		local ns = H.load(s)
		if not ns then return end
		H.freshPrompt(ns, s)
		ns.OpenOptions("combat")
		ns.CloseOptions()
		local function option(name) return H.findOption(ns.optionsTable, name) end
		local spell, line = option("partyHeal"), option("partyHealth")
		assert(spell and line and not spell.hidden(), "no party heal choice for " .. Mock.class)
		local m = ns.db.profile.moments
		local function slot(n) return ns.Moments:Slot(64 + n) end
		function w.start()
			spell.set(nil, key)
			assert(slot(1) and slot(1).armed, "no button after picking a heal")
			Mock.protectedCalls = {}
			ns.addon:PLAYER_REGEN_DISABLED()
			Mock.inCombat = true
			Mock.frameEvent("PLAYER_REGEN_DISABLED")
			Mock.stateDriverFrame(0.3)
			Mock.runTimers(0.2)
		end
		function w.update(event)
			Mock.frameEvent(event or "UNIT_HEALTH", "party1")
			Mock.runTimers(0.3)
		end
		body(ns, w, slot, m, spell, line, option)
		for _, item in ipairs(Mock.protectedCalls or {}) do H.fail(s, "protected write: " .. tostring(item)) end
		for _, e in ipairs(ns.errors or {}) do H.fail(s, "guarded: " .. tostring(e.err)) end
	end)
	Mock.inCombat = false
	for name in pairs(overrides) do rawset(_G, name, saved[name]) end
	restore()
	Mock.reset()
	if not ok then H.fail(s, client .. " " .. tostring(err)) end
end

for _, sample in ipairs({
	{ "camelot", "PALADIN", 635, "holy-light" }, { "vanilla", "SHAMAN", 331, "healing-wave" },
	{ "tbc", "DRUID", 5185, "healing-touch" }, { "mainline", "MONK", 116670, "vivify" },
	{ "mainline", "EVOKER", 401382, "living-flame" },
}) do
	check("other healing classes can pick their own learned spell", sample[1], function(ns, _, slot, _, spell)
		local own = "combat-target_heal-" .. sample[4]
		assert(spell.values()[own] and not spell.values()[key], "wrong class list")
		spell.set(nil, key)
		assert(spell.get() == "off", "another class's spell accepted")
		spell.set(nil, own)
		assert(slot(1).armed and slot(1).id == sample[3], "wrong spell armed")
	end, sample[2], sample[3])
end

check("empty party slots leave the world clickable for the fight", "camelot", function(ns, w, slot)
	w.names.party2, w.names.party3, w.names.party4 = nil, nil, nil
	w.start()
	assert(slot(1).mouseOn and not slot(1).cover:IsShown(), "occupied card cannot be clicked")
	for i = 2, 4 do
		assert(not slot(i).mouseOn and not slot(i).cover:IsShown(), "empty slot swallows clicks")
	end
	w.names.party4 = { "New" }
	w.update("GROUP_ROSTER_UPDATE")
	assert(slot(4).state == "dark", "unclickable late joiner lit up")
end)

check("raid fights leave no party buttons over the world", "camelot", function(_, w, slot)
	w.raid = true
	w.start()
	for i = 1, 4 do
		assert(slot(i).state == "dark" and not slot(i).mouseOn and not slot(i).cover:IsShown(), "raid kept a party button")
	end
end)

check("the party follows the click through switch", "camelot", function(_, w, slot, m)
	m.clickThrough = true
	w.start()
	assert(slot(1).state == "lit" and not slot(1).mouseOn, "click through lost")
	assert(not slot(2).cover:IsShown(), "dark cover still up")
end)

for _, client in ipairs({ "camelot", "vanilla", "tbc", "mists", "mainline" }) do
	check("only a chosen heal lights for each injured party member", client, function(ns, w, slot, m, spell, line)
		assert(spell.get() == "off" and line.get() == 50 and line.hidden(), "not off by default")
		assert(not slot(1) or not slot(1).armed, "armed by default")
		assert(spell.values()[key] and not spell.values()["combat-target_heal-power-word-shield"], "wrong spells")
		w.start()
		assert(not line.hidden() and not m[key], "target switch changed")
		for i = 1, 4 do
			local r = slot(i)
			local b = r.button
			assert(b:IsShown(), "secure driver skipped slot " .. i)
			assert(b:GetAttribute("unit") == "party" .. i and b:GetAttribute("type1") == "spell", "wrong unit " .. i)
			assert(b:GetAttribute("spell") == ns.caps.moments.byKey[key].name, "wrong heal")
			assert(not b:GetAttribute("macrotext1") and b:GetAttribute("type2") == "none", "unsafe action")
			local low = i == 1 or i == 4
			assert((r.state == "lit") == low and r.cover:IsShown() ~= low, "party" .. i .. ": " .. tostring(r.why))
		end
		assert(slot(1).card.lines.reason:GetText() == H.full("Anna Aim"), "no name on the card")
		assert(slot(4).keyText:GetText() == "4", "no slot number with icon-only cards")
		w.health.party1, w.health.party2 = 100, 11
		w.update()
		assert(slot(1).state == "dark" and slot(2).state == "lit", "healing or damage missed")
		w.names.party2 = { "Eva", "Elm" }
		Mock.frameEvent("GROUP_ROSTER_UPDATE")
		assert(slot(2).cover:IsShown() and slot(2).state == "dark", "old name clickable before the next check")
		Mock.runTimers(0.3)
		assert(slot(2).card.lines.reason:GetText() == H.full("Eva Elm"), "old name on new recipient")
	end)
end

check("each card checks its own eligibility even with an enemy target", "camelot", function(ns, w, slot, m, spell, line)
	spell.set(nil, key)
	line.set(nil, 35)
	w.start()
	assert(slot(1).state == "dark" and slot(4).state == "lit", "the separate threshold was ignored")
	for _, field in ipairs({ "dead", "offline", "hostile", "far", "raid" }) do
		w[field] = field == "raid" and true or "party4"
		w.update("UNIT_CONNECTION")
		assert(slot(4).state == "dark", field .. " still lit")
		w[field] = nil
		w.update()
		assert(slot(4).state == "lit", field .. " never lit again")
	end
	w.legacy = slot(4).name
	C_Spell.IsSpellInRange = false
	w.update()
	assert(slot(4).state == "dark", "legacy range check used the wrong spell or unit")
	w.legacy = nil
	w.update()
	assert(slot(4).state == "lit", "legacy range recovery missed")
	w.names.party4 = nil
	w.update("GROUP_ROSTER_UPDATE")
	assert(slot(4).state == "dark", "empty slot kept a heal")
end)

check("a party heal and a target heal keep their own presses", "camelot", function(ns, w, slot, m, spell)
	m[key] = true
	w.start()
	local target = ns.Moments:Slot(ns.caps.moments.byKey[key].row.slot)
	assert(target.button:GetAttribute("macrotext1") and not target.button:GetAttribute("unit"), "lost the target macro")
	spell.set(nil, "off")
	assert(m.partyHeal == key, "changed the spell under lockdown")
	local first = slot(1)
	first.button.scripts.PreClick(first.button, "LeftButton")
	assert(Mock.deliver(ns.Moments:Frame(), "UNIT_SPELLCAST_SUCCEEDED", "player", "cast1", 2061), "not listening for heals")
	assert(first.tally.out == 1 and slot(4).tally.out == 0 and target.tally.out == 0, "wrong card got credit")
	target.button.scripts.PreClick(target.button, "LeftButton")
	assert(Mock.deliver(ns.Moments:Frame(), "UNIT_SPELLCAST_SUCCEEDED", "player", "cast2", 2061))
	assert(first.tally.out == 1 and target.tally.out == 1, "lost the target spell index")
	Mock.inCombat = false
	ns.addon:PLAYER_REGEN_ENABLED()
	Mock.stateDriverFrame(0.3)
	assert(not first.button:IsShown() and first.state == "dark", "still shown out of combat")
end)

check("a private heal choice stays out of imports and comes off with the module", "camelot", function(ns, w, slot, m, spell)
	spell.set(nil, key)
	local export = ns.ExportSettings()
	spell.set(nil, "off")
	assert(ns.ImportSettings(export) and spell.get() == "off", "a paste armed a party spell")
	spell.set(nil, key)
	assert(ns.ImportSettings(export) and spell.get() == key, "a paste cleared the party spell")
	MannersAPI:SetModuleEnabled("combat", false)
	assert(not MannersAPI:ModuleActive("combat"), "combat still on")
	assert(not slot(1).button:GetAttribute("spell") and not slot(1).armed, "the module left a heal armed")
	MannersAPI:SetModuleEnabled("combat", true)
	assert(slot(1).button:GetAttribute("spell") and slot(1).armed, "the heal was lost on resume")
end)

check("one slow heal answers one press even after a second click", "camelot", function(ns, w, slot)
	ns.CastMs = function(id) return id == 2061 and 2000 or 0 end
	w.start()
	local frame = ns.Moments:Frame()
	local first, other = slot(1), slot(4)
	first.button.scripts.PreClick(first.button, "LeftButton")
	assert(Mock.deliver(frame, "UNIT_SPELLCAST_SENT", "player", "Anna", "heal1", 2061))
	Mock.runTimers(1.7)
	other.button.scripts.PreClick(other.button, "LeftButton")
	Mock.runTimers(0.3)
	assert(Mock.deliver(frame, "UNIT_SPELLCAST_SUCCEEDED", "player", "heal1", 2061))
	assert(first.tally.out == 1 and first.tally.silent == 0 and other.tally.out == 0, "one cast credited to the wrong card")
end)

check("turn all off forgets an unlearned party heal", "camelot", function(ns, _, slot, m, spell, _, option)
	spell.set(nil, key)
	local mine = ns.caps.moments.byKey
	local known = mine[key]
	mine[key] = nil
	ns.Moments:Refresh()
	local off = option("combatActionAllOff")
	assert(not off.disabled() and not off.hidden(), "no way to switch off a saved spell")
	off.func()
	mine[key] = known
	ns.Moments:Refresh()
	assert(m.partyHeal == "off" and not slot(1).armed, "a forgotten spell reactivated")
end)

check("hidden health goes through the game curve for the correct party slot", "camelot", function(_, w, slot)
	w.health.party1 = Mock.secretOf("number")
	w.start()
	assert(w.curved == "party1" and slot(1).state == "game", "no game-painted health check")
	assert(slot(2).state == "dark", "another party member lit")
end)

check("turn all off clears party spells and the preview cannot cast", "camelot", function(ns, _, slot, m, spell, _, option)
	spell.set(nil, key)
	assert(ns.WindowUI.PageOf("appearance.partyHeal") == "combat", "wrong page")
	assert(slot(1).button:GetAttribute("spell"), "spell never armed")
	ns.Moments.Preview()
	assert(not slot(1).button:GetAttribute("spell"), "preview could heal")
	ns.Moments.EndPreview()
	assert(slot(1).button:GetAttribute("spell"), "end of preview did not rearm")
	local off = option("combatActionAllOff")
	assert(not off.hidden() and not off.disabled(), "no Turn all off")
	off.func()
	assert(m.partyHeal == "off" and not slot(1).armed and not slot(1).button:GetAttribute("spell"), "still armed")
end)
