-- The settings pages and the launcher against what the queue does: a rule a
-- class is not shown and that still holds its cures and resurrections back; a
-- prompt emptied by a switch while the launcher, Home and Diagnostics say that
-- nobody needs anything; and Skip for now against a right-click.
--
-- Every scenario name starts with "hunt41-opts:".

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt = H.strangers, H.freshPrompt

local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "UnitInParty", "UnitInRaid", "C_UnitAuras", "IsResting", "IsInInstance",
	"UnitPower", "UnitPowerMax", "UnitIsDeadOrGhost", "GetCVar", "C_Spell", "GetItemCount", "UnitClass", "UnitGUID",
	"MenuUtil" }

local function filed(first, last) return Mock.surnames and (first .. " " .. last) or first end

-- One session: Gwen and Hugo in your party, Otto a passer-by. `w` is where the
-- game says you are and what stands: resting, kind (of instance), mana (of
-- 1000), poisoned and dead by unit token.
local function with(scenario, class, known, body, opts)
	opts = opts or {}
	Mock.reset()
	if opts.flavour then Mock.setFlavour(opts.flavour) end
	Mock.class, Mock.groupSize = class, 3
	local restore = strangers(opts.names or { party1 = { "Gwen", "Hale" }, party2 = { "Hugo", "Holt" },
		nameplate1 = { "Otto", "Oak" } })
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local w = { mana = 1000, poisoned = {}, dead = {}, known = {} }
	for _, id in ipairs(known) do w.known[id] = true end
	local ok, err = pcall(function()
		local function set(name, fn) rawset(_G, name, fn) end
		set("IsSpellKnown", function(id) return w.known[id] == true end)
		set("IsPlayerSpell", function(id) return w.known[id] == true end)
		set("UnitInParty", function(u) return type(u) == "string" and u:find("^party%d+$") ~= nil end)
		set("IsResting", function() return w.resting == true end)
		set("IsInInstance", function() return w.kind ~= nil, w.kind or "none" end)
		set("UnitPower", function(u) return u == "player" and w.mana or 1000 end)
		set("UnitPowerMax", function() return 1000 end)
		set("UnitIsDeadOrGhost", function(u) return w.dead[u] == true end)
		set("GetCVar", function() return "1" end)
		local base = C_UnitAuras
		set("C_UnitAuras", setmetatable({
			GetAuraDataByIndex = function(unit, index, filter)
				if filter ~= "HARMFUL" then return base.GetAuraDataByIndex(unit, index, filter) end
				if index ~= 1 or not w.poisoned[unit] then return nil end
				return { name = "Poison thing", spellId = 90000, dispelName = "Poison", expirationTime = Mock.now + 600,
					duration = 600, isHarmful = true, auraInstanceID = 9001 }
			end,
		}, { __index = base }))
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		ns.Guard("probe", ns.ProbeCapabilities)
		body(ns, w)
		pcall(ns.CloseOptions)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	restore()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function offered(ns)
	Mock.advance(4)
	local out = {}
	for _, entry in ipairs(ns.BuildQueue()) do out[entry.name] = entry end
	return out
end

local function names(out)
	local list = {}
	for name in pairs(out) do list[#list + 1] = name end
	table.sort(list)
	return #list > 0 and table.concat(list, ", ") or "nobody"
end

local function shown(ns, key)
	local option = H.findOption(ns.optionsTable, key)
	if not option then return false end
	local hidden, disabled = option.hidden, option.disabled
	if type(hidden) == "function" then hidden = hidden({ key }) end
	if type(disabled) == "function" then disabled = disabled({ key }) end
	return not hidden and not disabled
end

-- ------------------------------------------- a rule not shown, and still kept
-- A profile is shared by every character (AceDB's Default), so a mage's place
-- rule or mana floor comes with it to the shaman, whose pages leave it out. It
-- holds the shaman's cures and resurrections all the same.
local RULES = {
	{ "quietInTowns", "in a city", function(p) p.filters.quietInTowns = true end, function(w) w.resting = true end },
	{ "quietInInstances", "in a dungeon", function(p) p.filters.quietInInstances = true end, function(w) w.kind = "party" end },
	{ "battleTeam", "in a battleground", function(p) p.battle.team = false end, function(w) w.kind = "pvp" end },
	{ "manaFloor", "at a tenth of the mana", function(p) p.filters.manaFloor = 50 end, function(w) w.mana = 100 end },
}
for _, rule in ipairs(RULES) do
	local key, where, switch, go = rule[1], rule[2], rule[3], rule[4]
	local scenario = "hunt41-opts: a shaman held back by " .. key .. " is shown it"
	with(scenario, "SHAMAN", { 526, 2008, 324 }, function(ns, w)
		local p = ns.db.profile
		p.sources.cures, p.sources.res = true, true
		local gwen, hugo = filed("Gwen", "Hale"), filed("Hugo", "Holt")
		w.poisoned.party1, w.dead.party2 = true, true
		go(w)
		Mock.advance(3)
		local free = offered(ns)
		-- Elsewhere a shaman has a buff for others (Earth Shield), and his pages have it all.
		if ns.caps.hasClassBuffs then return end
		if not (free[gwen] and free[hugo]) then
			fail(scenario, "SKIPPED -- without the rule the shaman is offered " .. names(free))
			return
		end
		switch(p)
		local held = offered(ns)
		if held[gwen] or held[hugo] then return end
		if not shown(ns, key) then
			fail(scenario, ("%s the rule holds back his cure and his resurrection, and its control is on no page of his"):format(where))
		end
		if select(8, ns.LauncherState()) == "ownwatch" then
			fail(scenario, where .. " the launcher says " .. tostring((select(2, ns.LauncherState()))))
		end
	end)
end

-- A retail monk has no buff for others and raises the dead. The launcher names
-- the rule there, with a button to its control, and there is none.
do
	local scenario = "hunt41-opts: a monk told which rule holds him back can reach it"
	with(scenario, "MONK", { 115178 }, function(ns, w)
		local p = ns.db.profile
		p.sources.res, w.dead.party2, w.kind = true, true, "party"
		Mock.advance(3)
		local hugo = filed("Hugo", "Holt")
		if ns.caps.hasClassBuffs or not offered(ns)[hugo] then fail(scenario, "SKIPPED -- the monk is offered no dead") return end
		p.filters.quietInInstances = true
		if offered(ns)[hugo] then return end
		if not shown(ns, "quietInInstances") then
			fail(scenario, "the launcher says " .. tostring((select(2, ns.LauncherState()))) .. " and his pages have no such switch")
		end
	end, { flavour = "mainline" })
end

do
	local scenario = "hunt41-opts: Only in cities and inns is not greyed while it holds a passer-by's cure back"
	with(scenario, "DRUID", { 1126, 8946 }, function(ns, w)
		local p = ns.db.profile
		p.sources.cures, p.sources.curesStrangers, p.sources.strangers = true, true, false
		w.poisoned.nameplate1 = true
		local otto = filed("Otto", "Oak")
		-- The spell ids are the classic clients' and Forever's.
		if ns.Flavour.flavour == "mists" or ns.Flavour.flavour == "mainline" then return end
		if not offered(ns)[otto] then fail(scenario, "SKIPPED -- the passer-by is offered no cure") return end
		p.filters.restingOnly = true
		if not offered(ns)[otto] and not shown(ns, "restingOnly") then
			fail(scenario, "with Passers-by off the switch is greyed, and still keeps the cure from a passer-by")
		end
	end)
end

-- "Nothing" under the floor holds your own buffs too, and a hunter has no
-- floor on his pages at all.
for _, case in ipairs({ { "SHAMAN", { 324, 8232 }, "" }, { "HUNTER", { 13165 }, " (a hunter)" } }) do
	local scenario = "hunt41-opts: a floor a class is not shown does not hold its own buffs back" .. case[3]
	with(scenario, case[1], case[2], function(ns, w)
		Mock.noAuras = true
		-- Nothing on you at all: the mock's own list wears whatever is known.
		rawset(_G, "C_UnitAuras", setmetatable({ GetAuraDataByIndex = function() return nil end,
			GetPlayerAuraBySpellID = function() return nil end, GetUnitAuraBySpellID = function() return nil end },
			{ __index = C_UnitAuras }))
		ns.ScanOwnBuffs()
		Mock.advance(3)
		ns.ScanOwnBuffs()
		ns.ForgetAuraCache()
		local p = ns.db.profile
		p.sources.self, p.ownBuffs.inCities = true, true
		w.mana = 100
		local me = ns.UnitFullName("player")
		p.filters.manaFloor, p.filters.manaFloorKeeps = 50, "asked"
		if ns.caps.hasClassBuffs then return end
		if not offered(ns)[me] then fail(scenario, "SKIPPED -- his own buff is not offered") return end
		p.filters.manaFloorKeeps = "none"
		if not offered(ns)[me] and not shown(ns, "manaFloor") then
			fail(scenario, "his own buff is held by a floor on no page of his, and the launcher says "
				.. tostring((select(2, ns.LauncherState()))))
		end
	end)
end

-- ---------------------------------------------- an empty prompt, and its reason
-- What the launcher, Home and Diagnostics answer with nobody on the prompt.
local function silent(ns)
	ns.Prompt:ApplyTarget(nil)
	return select(8, ns.LauncherState()) == "watching" and #ns.OptionsPage.HoldLines() == 0
end

do
	local scenario = "hunt41-opts: every kind of person switched off is said, not read as nobody in need"
	with(scenario, "MAGE", { 1459 }, function(ns)
		local s = ns.db.profile.sources
		s.owed, s.group, s.asked, s.strangers, s.self = false, true, false, false, false
		if not offered(ns)[filed("Gwen", "Hale")] then fail(scenario, "SKIPPED -- the party is not offered") return end
		s.group = false
		if next(offered(ns)) ~= nil then fail(scenario, "SKIPPED -- somebody is still offered") return end
		if ns.OptionsPage.NoSources() and silent(ns) then
			fail(scenario, "People says the prompt will never appear; the launcher says "
				.. tostring((select(2, ns.LauncherState()))) .. " and Diagnostics " .. tostring(ns.OptionsPage.DiagState().line))
		end
	end)
end

do
	local scenario = "hunt41-opts: short buffs held back in a city are said, not read as nobody in need"
	with(scenario, "WARLOCK", { 5697 }, function(ns, w)
		local p = ns.db.profile
		p.sources.group, p.sources.self, w.resting = true, false, true
		if ns.Flavour.flavour == "mists" or ns.Flavour.flavour == "mainline" then return end
		if not offered(ns)[filed("Gwen", "Hale")] then fail(scenario, "SKIPPED -- the party is not offered") return end
		p.filters.quietShortInTowns = true
		if next(offered(ns)) ~= nil then fail(scenario, "SKIPPED -- the short buff is not held") return end
		if silent(ns) then
			fail(scenario, "Hold back short buffs in cities and inns empties the prompt, and Diagnostics says "
				.. tostring(ns.OptionsPage.DiagState().line))
		end
	end)
end

-- ---------------------------------------------------- Skip for now, both ways
do
	local scenario = "hunt41-opts: Skip for now rests a target's water as a right-click does"
	local function run(byMenu)
		local back
		with(scenario, "MAGE", { 1459, 10140, 28612 }, function(ns)
			local p = ns.db.profile
			for key in pairs(p.sources) do if type(p.sources[key]) == "boolean" then p.sources[key] = false end end
			p.sources.courtesyTarget = true
			ns.Courtesy.Sync()
			local tess = filed("Tess", "Target")
			ns.Prompt:Refresh()
			if ns.Flavour.flavour == "mists" or ns.Flavour.flavour == "mainline" then back = "elsewhere" return end
			if not offered(ns)[tess] then fail(scenario, "SKIPPED -- the target is offered no water") return end
			ns.Prompt:Refresh()
			if byMenu then
				local opened
				local function menu(text, fn)
					local d = { text = text, fn = fn, items = {} }
					local function add(t, f) local m = menu(t, f) d.items[#d.items + 1] = m return m end
					function d:CreateTitle(t) return add(t) end
					function d:CreateDivider() return add() end
					function d:CreateButton(t, f) return add(t, f) end
					function d:CreateCheckbox(t) return add(t) end
					function d:CreateRadio(t) return add(t) end
					function d:SetEnabled() end
					function d:SetTooltip() end
					return d
				end
				MenuUtil = { CreateContextMenu = function(owner, fill) opened = menu() fill(owner, opened) end }
				Mock.broker.OnClick({}, "RightButton")
				local skip
				local function find(m)
					for _, item in ipairs(m.items) do
						if item.text == "Skip for now" then skip = skip or item end
						find(item)
					end
				end
				find(opened)
				if not skip then fail(scenario, "SKIPPED -- no Skip for now in the menu") return end
				skip.fn()
			else
				H.pressButton(ns, "RightButton")
			end
			if offered(ns)[tess] then fail(scenario, "SKIPPED -- the skip did nothing") return end
			Mock.advance(60)
			back = offered(ns)[tess] ~= nil
		end, { names = { target = { "Tess", "Target" } } })
		return back
	end
	local click, menu = run(false), run(true)
	if click == false and menu == true then
		fail(scenario, "a minute after a right-click the target is left alone, and after the menu's Skip for now offered again")
	elseif click ~= false and click ~= "elsewhere" then
		fail(scenario, "SKIPPED -- a right-click does not rest the target: " .. tostring(click))
	end
end
