-- Leave my form to buff (buff.leaveForm, off): asked for on Discord by a druid whose
-- press did nothing in an animal form, while the same spell pressed by hand drops the
-- form and goes out.
--
-- Every name starts with "druid-form:" for tests/mutations/druid-form.py.

local dir, H = ...
local fail, load = H.fail, H.load

local MARK = 1126

-- A druid beside Anna, in form `state.form` (0 none), who cannot cast Mark in it while
-- `state.refused`. Hands `body` the addon and the state.
local function druid(scenario, body)
	Mock.reset()
	Mock.class = "DRUID"
	local saved = {}
	for _, key in ipairs({ "GetShapeshiftForm", "IsFlying", "C_Spell", "IsSpellKnown", "IsPlayerSpell" }) do
		saved[key] = rawget(_G, key)
	end
	local state = { form = 3, refused = true, noMana = false, flying = false }
	local restore = H.strangers({ party1 = { "Anna", "Aim" } })
	local ok, err = pcall(function()
		rawset(_G, "GetShapeshiftForm", function() return state.form end)
		rawset(_G, "IsFlying", function() return state.flying end)
		rawset(_G, "IsSpellKnown", function(id) return id == MARK end)
		rawset(_G, "IsPlayerSpell", _G.IsSpellKnown)
		local base = C_Spell
		rawset(_G, "C_Spell", setmetatable({
			GetSpellName = function(id) return id == MARK and "Mark of the Wild" or base.GetSpellName(id) end,
			IsSpellUsable = function() return not (state.refused and state.form > 0) and not state.noMana, state.noMana end,
		}, { __index = base }))
		local ns = load(scenario)
		if not ns then return end
		Mock.groupSize = 2
		H.freshPrompt(ns, scenario)
		ns.db.profile.sources.strangers = false
		ns.db.profile.speech.enabled = false
		body(ns, state)
		for _, e in ipairs(ns.errors or {}) do fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err)) end
	end)
	restore()
	for key, value in pairs(saved) do rawset(_G, key, value) end
	if saved.GetShapeshiftForm == nil then rawset(_G, "GetShapeshiftForm", nil) end
	if saved.IsFlying == nil then rawset(_G, "IsFlying", nil) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function armed(ns)
	ns.Prompt:Refresh()
	return ns.Prompt:GetButton():GetAttribute("macrotext1") or ""
end
local function flat(text) return (text:gsub("\n", " / ")) end

do
	local scenario = "druid-form: a press leaves the form first, only when it must"
	druid(scenario, function(ns, state)
		local b = ns.db.profile.buff
		if b.leaveForm ~= false then fail(scenario, "the switch is not off on a new profile") end
		local plain = armed(ns)
		if not plain:find("/cast", 1, true) then fail(scenario, "SKIPPED -- nobody is offered Mark: " .. flat(plain)) return end
		if plain:find("cancelform", 1, true) then fail(scenario, "switched off, the press leaves the form") end
		H.findOption(ns.optionsTable, "leaveForm").set({ "leaveForm" }, true)
		local out = armed(ns)
		if out ~= "/cancelform\n" .. plain then fail(scenario, "in cat form the press is " .. flat(out)) end
		if #out > ns.MACRO_LIMIT then fail(scenario, "the macro is " .. #out .. " long") end
		local said = table.concat(ns.Prompt:ClickSummary(ns.Prompt:Showing()), "\n")
		if not said:find("Leaves your form first.", 1, true) then fail(scenario, "the tooltip says nothing of the form: " .. said) end
		for what, change in pairs({
			["in no form"] = { form = 0 },
			["in a form that casts it"] = { refused = false },
			["out of mana"] = { noMana = true },
			["in the air"] = { flying = true },
		}) do
			local was = {}
			for k, v in pairs(change) do was[k], state[k] = state[k], v end
			if armed(ns):find("cancelform", 1, true) then fail(scenario, what .. " the press leaves the form") end
			for k, v in pairs(was) do state[k] = v end
		end
		if not armed(ns):find("cancelform", 1, true) then fail(scenario, "SKIPPED -- back in cat form it does not leave it") end
		-- A bear keeps the form in a fight.
		ns.Prompt.armedForFight = true
		if armed(ns):find("cancelform", 1, true) then fail(scenario, "the macro armed for a fight leaves the form") end
		ns.Prompt.armedForFight = nil
	end)
end

do
	local scenario = "druid-form: the line is said with the form left, and held without"
	druid(scenario, function(ns)
		local speech = ns.db.profile.speech
		speech.enabled, speech.onlyWhenReturning, speech.channel = true, false, "SAY"
		armed(ns)
		local entry = ns.Prompt:Showing()
		entry.ranged = true
		local reach, ready = ns.ReachNow, ns.CastReady
		ns.ReachNow, ns.CastReady = function() return true end, function() return true end
		if ns.HoldLine(entry) ~= true then fail(scenario, "a press the form refuses says its line") end
		ns.db.profile.buff.leaveForm = true
		if ns.HoldLine(entry) ~= false then fail(scenario, "a press that leaves the form holds its line") end
		ns.ReachNow, ns.CastReady = reach, ready
	end)
end

do
	local scenario = "druid-form: the bar macro leaves the form too, and stays Manners' own"
	druid(scenario, function(ns, state)
		ns.db.profile.buff.leaveForm = true
		CreateMacro("Manners", "INV_Misc_QuestionMark", "/click MannersBar")
		local function body()
			armed(ns)
			Mock.runTimers(2)
			local m = Mock.macroList[GetMacroIndexByName("Manners")]
			return m and m.body or ""
		end
		local first = body()
		if not first:find("\n/cancelform\n/target", 1, true) then fail(scenario, "the bar macro reads " .. flat(first)) return end
		state.form = 0
		local after = body()
		if after:find("cancelform", 1, true) or not after:find("/cast", 1, true) then
			fail(scenario, "out of the form the bar macro reads " .. flat(after))
		end
	end)
end

do
	local scenario = "druid-form: the switch is a druid's alone"
	Mock.reset()
	Mock.class = "PRIEST"
	local ns = load(scenario)
	if ns then
		H.drive(scenario, ns)
		local option = H.findOption(ns.optionsTable, "leaveForm")
		if not option then fail(scenario, "SKIPPED -- no switch at all")
		elseif option.hidden() ~= true then fail(scenario, "a priest has the switch") end
	end
	Mock.reset()
end
