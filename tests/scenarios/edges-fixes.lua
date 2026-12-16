-- The edge hunt of 2026-12-16: one scenario per finding that stood, red until
-- its fix lands. Every name starts with "edges-fix:".

local dir, H = ...
local fail, load = H.fail, H.load
local freshPrompt = H.freshPrompt

local BINDING = "CLICK MannersPrompt:LeftButton"

local function castsSince(n)
	local out = {}
	for i = n + 1, #Mock.castLog do
		local e = Mock.castLog[i]
		if e.spell and not e.refused then out[#out + 1] = e end
	end
	return out
end

-- ------------------------------------------------------------------ 1
-- A warrior's shout on the prompt at the pull: every press of the fight casts
-- it (it drops after two minutes and the fight goes on), not the first alone.
for _, flavour in ipairs({ "camelot", "vanilla", "mists" }) do
	local scenario = "edges-fix: a shout on the prompt at the pull is cast by every press of the fight (" .. flavour .. ")"
	Mock.reset()
	Mock.setFlavour(flavour)
	Mock.class = "WARRIOR"
	local saved = {}
	for _, name in ipairs({ "IsSpellKnown", "IsPlayerSpell", "UnitAffectingCombat" }) do saved[name] = rawget(_G, name) end
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		local shout = ns.FindBuff("WARRIOR", "battleshout")
		local known = {}
		for _, id in ipairs(shout.ranks) do known[id] = true end
		rawset(_G, "IsSpellKnown", function(id) return known[id] == true end)
		rawset(_G, "IsPlayerSpell", _G.IsSpellKnown)
		Mock.groupSize = 0
		Mock.playerHeld = {}
		freshPrompt(ns, scenario)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		Mock.timers = {}
		Mock.secureActions = true
		Mock.eventSink = ns.addon
		ns.db.profile.sources.strangers = false
		ns.db.profile.sources.group = false
		ns.db.profile.sources.owed = false
		ns.db.profile.ownBuffs.shoutAlone = true
		H.primeAuras(ns)
		Mock.advance(5)
		ns.Prompt:Refresh()
		local before = ns.Prompt:Showing()
		if not (before and before.buff and before.buff.key == "battleshout") then
			fail(scenario, "SKIPPED -- the shout was not on the prompt before the fight")
			return
		end
		-- The pull as the client orders it.
		rawset(_G, "UnitAffectingCombat", function(unit) return unit == "player" end)
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_DISABLED()
		Mock.inCombat = true
		Mock.frameEvent("PLAYER_REGEN_DISABLED")
		Mock.runTimers(0)
		local button = ns.Prompt:GetButton()
		local armed = button:GetAttribute("macrotext1")
		if not (type(armed) == "string" and armed ~= "") then
			fail(scenario, "SKIPPED -- the shout was not armed for the fight")
			return
		end
		local at = #Mock.castLog
		for i = 1, 3 do
			Mock.advance(130)
			Mock.pressBinding(BINDING)
			local casts = castsSince(at)
			if #casts ~= i then
				fail(scenario, ("press %d of the fight cast nothing (%d casts so far; the button's macro is %s, the panel says %s)"):format(
					i, #casts, tostring(button:GetAttribute("macrotext1")), tostring(ns.Prompt.regions.subText:GetText())))
				break
			end
		end
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
		Mock.frameEvent("PLAYER_REGEN_ENABLED")
		Mock.runTimers(0)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	Mock.inCombat = false
	Mock.playerHeld = nil
	for _, name in ipairs({ "IsSpellKnown", "IsPlayerSpell", "UnitAffectingCombat" }) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- ------------------------------------------------------------------ 3
-- Edit Mode unlocked the prompt on one profile; the profile is switched while
-- Edit Mode is open; Edit Mode closing must still lock the profile it
-- unlocked, or that profile stays unlocked with nothing left to lock it.
do
	local scenario = "edges-fix: Edit Mode closing locks the profile it unlocked, after a profile switch inside it"
	Mock.reset()
	Mock.class = "MAGE"
	local realRegistry, realEdit = rawget(_G, "EventRegistry"), rawget(_G, "C_EditMode")
	local held = {}
	local registry = {
		RegisterCallback = function(_, event, fn, owner)
			held[event] = held[event] or {}
			table.insert(held[event], { fn, owner })
		end,
		TriggerEvent = function(_, event, ...)
			for _, entry in ipairs(held[event] or {}) do entry[1](entry[2], ...) end
		end,
	}
	_G.EventRegistry, _G.C_EditMode = registry, {}
	local ok, err = true, nil
	local ns = load(scenario)
	if ns then
		ok, err = pcall(function()
			freshPrompt(ns, scenario)
			local home = (Mock.sv and Mock.sv.profileName) or "Default"
			if ns.db.profile.prompt.locked ~= true or ns.db.profile.prompt.moveInEditMode ~= true then
				fail(scenario, "SKIPPED -- the prompt does not start locked with Move it in Edit Mode on")
				return
			end
			registry:TriggerEvent("EditMode.Enter")
			if ns.db.profile.prompt.locked ~= false then
				fail(scenario, "SKIPPED -- Edit Mode did not unlock the prompt")
				return
			end
			ns.db:SetProfile("Edges Other")
			if ns.db.profile.prompt.locked ~= true then
				fail(scenario, "SKIPPED -- the profile switched to is not locked")
				return
			end
			registry:TriggerEvent("EditMode.Exit")
			ns.db:SetProfile(home)
			if ns.db.profile.prompt.locked ~= true then
				fail(scenario, "back on the profile Edit Mode unlocked, the prompt is still unlocked with no Edit Mode open")
			end
			for _, e in ipairs(ns.errors or {}) do
				fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
			end
		end)
	end
	_G.EventRegistry, _G.C_EditMode = realRegistry, realEdit
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- ------------------------------------------------------------------ 4
-- /manners debug in a battleground says "the game hides your team's buffs
-- here ... nobody of your team is offered" only where the client hides them:
-- C_Secrets is there on the older clients too, and nothing is hidden.
for _, flavour in ipairs({ "vanilla", "tbc", "mists" }) do
	local scenario = "edges-fix: a battleground's lines do not say the game hides the team's buffs where it hides nothing (" .. flavour .. ")"
	local TOUCHED = { "IsInInstance", "IsSpellKnown", "IsPlayerSpell", "UnitIsDeadOrGhost", "UnitIsFeignDeath" }
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	Mock.reset()
	Mock.setFlavour(flavour)
	Mock.class = "MAGE"
	Mock.groupSize = 5
	Mock.playerHeld = {}
	rawset(_G, "IsInInstance", function() return true, "pvp" end)
	rawset(_G, "IsSpellKnown", function(id) return id == 1459 end)
	rawset(_G, "IsPlayerSpell", function(id) return id == 1459 end)
	rawset(_G, "UnitIsDeadOrGhost", function() return false end)
	rawset(_G, "UnitIsFeignDeath", function() return false end)
	local undo = H.strangers({ party1 = { "Anna", "Aim" }, party2 = { "Bert", "Beside" },
		party3 = { "Cara", "Close" }, party4 = { "Dora", "Deep" } })
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		ns.db.profile.sources.strangers = false
		ns.db.profile.filters.verifiedOnly = true
		Mock.advance(120)
		if ns.caps.secretRestrictions == true then
			fail(scenario, "SKIPPED -- this client is taken to enforce secrets")
			return
		end
		local team = 0
		for _, entry in ipairs(ns.BuildQueue()) do
			if entry.inGroup then team = team + 1 end
		end
		local lines = table.concat(ns.Battle.Lines(), "\n")
		if lines == "" then
			fail(scenario, "SKIPPED -- no battleground lines: not taken to be in one")
			return
		end
		if lines:find("hides your team's buffs", 1, true) then
			fail(scenario, ("the lines say nobody of your team is offered because the game hides their buffs, on a client that hides nothing, with %d of the team in the queue: %s"):format(team, lines))
		end
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	undo()
	Mock.playerHeld = nil
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- ------------------------------------------------------------------ 5
-- On the clients with a combat log, a buff cast again over one you still wear
-- is a line of SPELL_AURA_REFRESH, not SPELL_AURA_APPLIED: the caster is owed
-- for it as for the first, by the GUID the line carries.
for _, flavour in ipairs({ "vanilla", "tbc", "mists" }) do
	for _, subevent in ipairs({ "SPELL_AURA_APPLIED", "SPELL_AURA_REFRESH" }) do
		local scenario = ("edges-fix: a buff cast again over one you wear is read off the combat log (%s, %s)"):format(flavour, subevent)
		Mock.reset()
		Mock.setFlavour(flavour)
		Mock.class = "MAGE"
		local ok, err = pcall(function()
			Mock.guids = { ["Player-1-PETRA"] = { class = "PRIEST", name = "Petra", realm = "" } }
			local ns = load(scenario)
			if not ns then return end
			H.drive(scenario, ns)
			ns.Guard("probe", ns.ProbeCapabilities)
			ns.Prompt:ExitTest()
			if not ns.logScan.armed then
				fail(scenario, "SKIPPED -- the combat log is not armed on this client")
				return
			end
			Mock.advance(60)
			wipe(ns.owed)
			local fort = ns.FindBuff("PRIEST", "fortitude")
			local e = Mock.cleu or {}
			Mock.cleu = { subevent = subevent, sourceGUID = "Player-1-PETRA", sourceName = "Petra",
				destGUID = UnitGUID("player"), destName = (UnitName("player")),
				spellId = fort.ranks[1], spellName = "Power Word: Fortitude", auraType = "BUFF" }
			ns.addon:COMBAT_LOG_EVENT_UNFILTERED()
			if not ns.owed["Petra"] then
				fail(scenario, "Petra's Fortitude landed as " .. subevent .. " and the log filed nobody (noted "
					.. tostring(ns.logScan.noted) .. ")")
			end
			-- The same line again inside the claim window (an aura that renews
			-- itself): one landing filed, not one a line.
			local noted = ns.logScan.noted
			Mock.advance(1)
			ns.addon:COMBAT_LOG_EVENT_UNFILTERED()
			if ns.logScan.noted ~= noted then
				fail(scenario, "the same " .. subevent .. " a second later was filed a second time")
			end
			for _, er in ipairs(ns.errors or {}) do
				fail(scenario, "guarded: " .. tostring(er.where) .. " -> " .. tostring(er.err))
			end
		end)
		Mock.reset()
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end
end
