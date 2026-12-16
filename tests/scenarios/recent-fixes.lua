-- Reds from the hunt of 2026-12-16 over the recent work: the lowest rank for
-- passers-by (Prompt/Macro.lua, ns.CastName; Core.lua, UnitHasBuff) and my own
-- thank-you lines (Speech.lua, ns.OwnThankLine).
--
-- Every scenario name starts with "recent-fix:".

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, pressButton = H.strangers, H.freshPrompt, H.pressButton

local ANNA = "Anna Aim"
local FORT = "Power Word: Fortitude"
local FORT_RANKS = { [1243] = 1, [1244] = 2, [1245] = 3, [2791] = 4, [10937] = 5, [10938] = 6 }

-- A level-60 priest on Forever knowing every Fortitude rank, Passers-by on,
-- "Give passers-by the lowest rank" on, and Anna (level 60) under the cursor.
local function passer(scenario, body)
	Mock.reset()
	-- Forever's Fortitude ranks and two-part names: the fixture is Forever's on every run.
	Mock.setFlavour("camelot")
	Mock.class = "PRIEST"
	local saved = {}
	local KEYS = { "UnitLevel", "IsSpellKnown", "IsPlayerSpell", "C_Spell" }
	for _, key in ipairs(KEYS) do saved[key] = rawget(_G, key) end
	local names = {}
	local restoreUnits = strangers(names)
	local ok, err = pcall(function()
		rawset(_G, "IsSpellKnown", function(id) return FORT_RANKS[id] ~= nil end)
		rawset(_G, "IsPlayerSpell", _G.IsSpellKnown)
		rawset(_G, "UnitLevel", function() return 60 end)
		local base = C_Spell
		rawset(_G, "C_Spell", setmetatable({
			GetSpellName = function(id)
				if FORT_RANKS[id] then return FORT end
				return base.GetSpellName(id)
			end,
			GetSpellSubtext = function(id) return FORT_RANKS[id] and ("Rank " .. FORT_RANKS[id]) or "" end,
			RequestLoadSpellData = function() end,
		}, { __index = base }))
		local ns = load(scenario)
		if not ns then return end
		Mock.groupSize = 0
		freshPrompt(ns, scenario)
		Mock.runTimers(0)
		ns.Prompt:ExitTest()
		ns.db.profile.sources.strangers = true
		ns.db.profile.filters.lowRankPassers = true
		names.mouseover = { "Anna", "Aim" }
		body(ns, names)
	end)
	restoreUnits()
	for _, key in ipairs(KEYS) do rawset(_G, key, saved[key]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- What the prompt casts at Anna after `wait` seconds, nil when she is not on it.
local function castLine(ns, wait)
	Mock.advance(wait or 5)
	ns.addon:Tick()
	ns.Prompt:Refresh()
	local showing = ns.Prompt.Showing and ns.Prompt:Showing()
	if not (showing and showing.name == ANNA) then return nil end
	local text = ns.Prompt:GetButton():GetAttribute("macrotext1") or ""
	local cast = text:match("/cast ([^\n]*)")
	return cast and (cast:gsub("^%[help%] ", ""))
end

do
	local scenario = "recent-fix: a passer-by given the lowest rank is not offered it again"
	passer(scenario, function(ns)
		ns.addon:Tick()
		local first = castLine(ns)
		if first ~= FORT .. "(Rank 1)" then
			fail(scenario, "SKIPPED -- the passer-by was not offered rank 1: " .. tostring(first))
			return
		end
		pressButton(ns)
		ns.addon:UNIT_SPELLCAST_SENT(nil, "player", ANNA, "Cast-recent-1", 1243)
		ns.addon:UNIT_SPELLCAST_SUCCEEDED(nil, "player", "Cast-recent-1", 1243)
		Mock.held = { [1243] = true }
		ns.ForgetAuraCache()
		for _, wait in ipairs({ 10, 20, 30, 60, 180, 300 }) do
			local again = castLine(ns, wait)
			if again then
				fail(scenario, ("wearing the rank 1 just cast, she is offered %q again (%ds step)"):format(again, wait))
				return
			end
		end
	end)
end

do
	local scenario = "recent-fix: a passer-by wearing a middle rank is not cast the lowest under it"
	passer(scenario, function(ns)
		Mock.held = { [1245] = true }
		ns.ForgetAuraCache()
		ns.addon:Tick()
		local line = castLine(ns)
		if line == FORT .. "(Rank 1)" then
			fail(scenario, "wearing rank 3, she is cast " .. line .. ", which the game refuses under a stronger one")
		end
	end)
end

-- My own thank-you lines.
local function speech(scenario, body)
	Mock.reset()
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		body(ns)
	end)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

do
	local scenario = "recent-fix: my own thank-you line says the first name only when that switch is on"
	speech(scenario, function(ns)
		ns.db.profile.speech.thankOwn = "Thank you, {name}!"
		local whole = ns.OwnThankLine({ name = "Petra Stonewell", key = 10938 })
		if whole ~= "Thank you, Petra Stonewell!" then
			fail(scenario, "SKIPPED -- with the switch off the line read " .. tostring(whole))
			return
		end
		ns.db.profile.speech.firstNameOnly = true
		local line = ns.OwnThankLine({ name = "Petra Stonewell", key = 10938 })
		if line ~= "Thank you, Petra!" then fail(scenario, "the line read " .. tostring(line)) end
	end)
end

do
	local scenario = "recent-fix: my own thank-you line is never cut inside a character"
	speech(scenario, function(ns)
		-- "a" and 140 Cyrillic letters, two bytes each: 281 bytes.
		ns.db.profile.speech.thankOwn = "a" .. ("\208\176"):rep(140)
		local line = ns.OwnThankLine({ name = "Anna", key = 10938 })
		if line == nil then return end
		if #line > 250 then fail(scenario, "the line is " .. #line .. " bytes") end
		-- Whole characters only: walk it lead byte by lead byte.
		local i = 1
		while i <= #line do
			local b = line:byte(i)
			local len = b < 128 and 1 or b >= 240 and 4 or b >= 224 and 3 or b >= 192 and 2 or 0
			if len == 0 or i + len - 1 > #line then
				fail(scenario, ("the line of %d bytes ends in half a character (byte %d at %d)"):format(#line, b, i))
				return
			end
			i = i + len
		end
	end)
end
