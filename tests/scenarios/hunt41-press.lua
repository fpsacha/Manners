-- Hunt 41, the press: where a press on the prompt does one thing and the
-- words, or the hand-back, are another's.
--
--   * a moment with a hunter's pet hands back a target the player did not have
--   * "press again to buff them" for a resurrection, an ask, a cure, a service
--   * shift-right-click on the group's resurrection lists one unnamed member
--
-- Every scenario name starts with "hunt41-press: ".

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, pressButton = H.strangers, H.freshPrompt, H.pressButton

local function flat(text) return (tostring(text):gsub("\n", " / ")) end
local function said() return table.concat(Mock.printed or {}, "\n") end

-- Runs `body(ns)` with `globals` in place, each put back whatever happens.
local function session(scenario, setup, globals, body)
	Mock.reset()
	local restore = setup()
	local saved = {}
	for name in pairs(globals) do saved[name] = rawget(_G, name) end
	local ok, err = pcall(function()
		for name, make in pairs(globals) do rawset(_G, name, make(_G[name])) end
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		Mock.printed = {}
		body(ns)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	for name in pairs(globals) do rawset(_G, name, saved[name]) end
	if restore then restore() end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function always(value) return function() return function() return value end end end

-- ------------------------------------------------- 1: a moment with the pet
-- The target the player ends with, for a macro run line by line. A /target
-- that changes the target makes the one before it the last target; one at who
-- is targeted already changes nothing (mockmacros.lua, retarget). From no
-- target the last one stays whoever it was: that is what Prompt/Macro.lua says
-- of the game (HandBack, NoTarget), and is not in Blizzard's Lua to be read.
-- The mock's retarget forgets it there, so only the case with the pet targeted
-- stands without that word.
local function targetAfter(macro, now, last)
	local function to(who)
		if who ~= now then now, last = who, now or last end
	end
	for line in (macro .. "\n"):gmatch("([^\n]*)\n") do
		if line == "/target pet" then to("Humar")
		elseif line == "/targetlasttarget" then to(last)
		elseif line == "/cleartarget" then to(nil) end
	end
	return now
end

do
	local scenario = "hunt41-press: a moment with the pet leaves your target as it was"
	local target
	local function pet(answer)
		return function(was)
			return function(unit, ...)
				if unit == "pet" then return answer end
				return was(unit, ...)
			end
		end
	end
	local globals = {
		UnitExists = pet(true), UnitIsDead = always(false), UnitHealth = always(100), UnitHealthMax = always(100),
		UnitCreatureFamily = pet("Wolf"), GetPetHappiness = always(3), UnitAffectingCombat = always(false),
		IsMounted = always(false), UnitIsFeignDeath = always(false), UnitChannelInfo = always(nil),
		GetUnitSpeed = always(0), UnitIsAFK = always(false), IsResting = always(false),
		IsInInstance = function() return function() return false, "none" end end, UnitOnTaxi = always(false),
		IsEncounterInProgress = always(false),
		UnitName = function(was)
			return function(unit)
				if unit == "pet" then return "Humar" end
				if unit == "target" then return target end
				return was(unit)
			end
		end,
		-- Nil for a token with no unit, as the client answers.
		UnitGUID = function(was)
			return function(unit)
				if unit == "target" then
					if target == nil then return nil end
					return target == "Humar" and "Pet-0-1-1-1-1-1" or "Creature-0-1-1-1-2-1"
				end
				if unit == "pet" then return "Pet-0-1-1-1-1-1" end
				return was(unit)
			end
		end,
		UnitIsUnit = function(was)
			return function(a, b)
				if (a == "pet" and b == "target") or (a == "target" and b == "pet") then return target == "Humar" end
				return was(a, b)
			end
		end,
	}
	-- "mob" is the near miss: a target to hand back, which works.
	for _, case in ipairs({ { "a mob targeted", "Grub" }, { "nothing targeted" }, { "the pet targeted", "Humar" } }) do
		target = case[2]
		session(scenario, function()
			Mock.class = "HUNTER"
			Mock.knownSpells = { [883] = true, [982] = true, [136] = true, [6991] = true }
		end, globals, function(ns)
			Mock.frameEvent("PLAYER_REGEN_DISABLED")
			Mock.advance(50)
			Mock.frameEvent("PLAYER_REGEN_ENABLED")
			Mock.advance(4)
			ns.Prompt:InvalidateMacro()
			ns.Prompt:Refresh()
			local current = ns.Prompt.state.current
			if not (current and current.bond) then
				fail(scenario, "SKIPPED -- no moment on the prompt with " .. case[1])
				return
			end
			local words = table.concat(ns.Prompt:ClickSummary(current), " / ")
			local ran = pressButton(ns)
			if not (ran and ran:find("/target pet", 1, true)) then
				fail(scenario, "SKIPPED -- the press ran " .. flat(ran))
				return
			end
			local after = targetAfter(ran, case[2], "Old mob")
			if after ~= case[2] then
				fail(scenario, ("with %s the press leaves %s targeted; the tooltip: %s; the macro: %s")
					:format(case[1], tostring(after), words, flat(ran)))
			end
		end)
	end
end

-- ------------------------------------------------------- a priest's party
local NAMES = { [2006] = "Resurrection", [83968] = "Mass Resurrection" }
local function party(scenario, flavour, body)
	local dead, known, shift = {}, { [2006] = true, [83968] = true }, { down = false }
	session(scenario, function()
		Mock.setFlavour(flavour)
		Mock.class = "PRIEST"
		Mock.groupSize = 4
		return strangers({ party1 = { "Anna", "Aim" }, party2 = { "Bert", "Beside" }, party3 = { "Cara", "Close" } })
	end, {
		UnitIsDeadOrGhost = function() return function(unit) return dead[unit] == true end end,
		UnitIsGhost = always(false), UnitHasIncomingResurrection = always(false), UnitIsFeignDeath = always(false),
		UnitAffectingCombat = always(false), UnitIsVisible = always(true),
		UnitInParty = function()
			return function(unit) return type(unit) == "string" and unit:find("^party%d") ~= nil end
		end,
		IsSpellKnown = function() return function(id) return known[id] == true end end,
		IsPlayerSpell = function() return function(id) return known[id] == true end end,
		IsShiftKeyDown = function() return function() return shift.down end end,
		C_Spell = function(was)
			return setmetatable({
				GetSpellName = function(id) return NAMES[id] or was.GetSpellName(id) end,
				IsSpellUsable = function() return true, false end,
			}, { __index = was })
		end,
	}, function(ns)
		for _, id in ipairs(ns.FindBuff("PRIEST", "fortitude").ranks) do known[id] = true end
		ns.db.profile.sources.strangers, ns.db.profile.sources.self = false, false
		ns.Guard("probe", ns.ProbeCapabilities)
		body(ns, dead, shift)
	end)
end

-- ------------------------------------------------- 2: "the prompt has moved on"
do
	local scenario = "hunt41-press: moved on to somebody dead does not say press again to buff them"
	-- Bert alive and wanting the buff is the near miss: there the words are right.
	for _, dies in ipairs({ false, true }) do
		party(scenario, "camelot", function(ns, dead)
			Mock.advance(4)
			ns.addon:Tick()
			local first = pressButton(ns)
			ns.addon:UI_ERROR_MESSAGE(nil, 0, "Out of range.")
			Mock.advance(0.3)
			local flash = tostring(ns.Prompt:PanelName())
			if not (first and flash:find("Anna", 1, true) and ns.Prompt.state.outcomeKind == "failed") then
				fail(scenario, "SKIPPED -- no red flash about Anna: " .. flash .. ", " .. flat(first))
				return
			end
			dead.party2 = dies or nil
			Mock.printed = {}
			if pressButton(ns) then
				fail(scenario, "SKIPPED -- the press under the flash cast something")
				return
			end
			local words = said()
			Mock.advance(0.3)
			local ran = tostring(pressButton(ns))
			if not (words:find("Bert", 1, true) and ran:find("Bert", 1, true)
				and (ran:find("/cast Resurrection", 1, true) ~= nil) == dies) then
				fail(scenario, ("SKIPPED -- dead %s: said |%s|, then ran %s"):format(tostring(dies), words, flat(ran)))
				return
			end
			local buff = words:find("press again to buff them", 1, true) ~= nil
			if buff == dies then
				fail(scenario, ("Bert dead: %s; the press says |%s| and the next one runs %s")
					:format(tostring(dies), words, flat(ran)))
			end
		end)
	end
end

do
	local scenario = "hunt41-press: moved on to an ask does not say press again to buff them"
	session(scenario, function()
		-- A warrior who wears nothing beside a priest, as tests/scenarios/ask.lua.
		Mock.class, Mock.unitClass, Mock.playerHeld = "WARRIOR", "PRIEST", {}
		return strangers({ nameplate1 = { "Bert", "Beside" } })
	end, { IsResting = always(false), UnitAffectingCombat = always(false), UnitIsVisible = always(true),
		UnitInRange = function() return function() return true, true end end }, function(ns)
		ns.db.profile.sources.ask = true
		ns.Ask.ARRIVE_SECONDS = 0
		local top = ns.BuildQueue()[1]
		if not (top and top.ask) then fail(scenario, "SKIPPED -- nobody is asked") return end
		ns.addon:Tick()
		-- What Clicks.lua shows for a press that landed on somebody else.
		ns.Prompt:ShowOutcome("cast", "Anna Aim")
		Mock.advance(0.3)
		Mock.printed = {}
		local under = pressButton(ns)
		local words = said()
		Mock.advance(0.3)
		local ran = tostring(pressButton(ns))
		if under or not words:find("Bert", 1, true) or ran:find("/cast", 1, true) or not ran:find("Bert", 1, true) then
			fail(scenario, ("SKIPPED -- ran %s, said |%s|, then ran %s"):format(flat(under), words, flat(ran)))
		elseif words:find("buff them", 1, true) then
			fail(scenario, ("the press says |%s| and the next one runs %s"):format(words, flat(ran)))
		end
	end)
end

-- ------------------------------------------- 3: never, on the group's dead
do
	local scenario = "hunt41-press: never on the group's resurrection names who is listed"
	-- One dead is the near miss: the panel names them, so "them" is plain.
	-- Mists, where a priest has a cast for all the group's dead (Resurrect.lua).
	for _, both in ipairs({ false, true }) do
		party(scenario, "mists", function(ns, dead, shift)
			dead.party1, dead.party2 = true, both or nil
			Mock.advance(4)
			ns.addon:Tick()
			local current = ns.Prompt.state.current
			if not (current and current.res and (current.resNames ~= nil) == both) then
				fail(scenario, "SKIPPED -- the resurrection is not on the prompt")
				return
			end
			local button = ns.Prompt:GetButton()
			shift.down = true
			Mock.tooltip = {}
			button.scripts.OnEnter(button)
			local tip = table.concat(Mock.tooltip or {}, " / ")
			if not tip:find("Right-click to skip", 1, true) then
				fail(scenario, "SKIPPED -- the full tooltip is not up: " .. tip)
				return
			end
			Mock.printed = {}
			pressButton(ns, "RightButton")
			shift.down = false
			local listed = ns.NeverList()
			-- Either nobody is listed, or the tooltip said who would be.
			if not both and #listed ~= 1 then
				fail(scenario, "SKIPPED -- one dead member was not listed")
			elseif #listed > 0 and not tip:find("Anna", 1, true) then
				fail(scenario, ("listed %d, said |%s|, and the tooltip names nobody: %s")
					:format(#listed, said(), tip))
			end
		end)
	end
end
