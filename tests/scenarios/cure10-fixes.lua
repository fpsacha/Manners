-- Cure fixes (bug hunt round 10, area cure): the person buttons of the cure
-- in a fight (Modules/Combat/CureFight.lua, prompt.cureFightPeople) -- what the
-- slot's line tells the player to click, and where the row of buttons stands.
--
-- The session is tests/scenarios/cure-people.lua's: a druid on Classic Era
-- with Remove Curse plain and Cure Poison on Shift, one cure button, no key;
-- the mock's aura list knows no debuffs, so it stands its own C_UnitAuras.
--
-- Every scenario name starts with "cure10-fix:".

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt = H.strangers, H.freshPrompt

local MOTW, CURE_POISON, REMOVE_CURSE = 1126, 8946, 2782
local NAMES = { [1126] = "Mark of the Wild", [8946] = "Cure Poison", [2782] = "Remove Curse" }
local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "UnitInParty", "C_UnitAuras", "C_Spell", "UnitIsUnit",
	"UnitGUID", "UnitCanAssist", "UnitExists" }

local function fullParty()
	return { party1 = { "Gwen", "Hale" }, party2 = { "Hugo", "Holt" }, party3 = { "Ivy", "Isle" } }
end

-- One session. env.party: the names there are (cure-people's three by
-- default); env.size: the head count; env.setup(ns) runs before the probe.
local function with(scenario, env, body)
	Mock.reset()
	Mock.setFlavour("vanilla")
	Mock.class = "DRUID"
	Mock.groupSize = env.size or 4
	Mock.held = { [MOTW] = true }
	local names = env.party or fullParty()
	local restore = strangers(names)
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local world = { debuffs = {}, known = {}, names = names }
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
		ns.db.profile.prompt.cureFightEach = false
		if env.setup then env.setup(ns) end
		ns.Guard("probe", ns.ProbeCapabilities)
		Mock.bindings = Mock.bindings or {}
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

local function settle(seconds) Mock.runTimers(seconds or 0.11) end
local function drain()
	for _ = 1, 6 do settle() end
end

local function landed(unit, kind)
	Mock.frameEvent("UNIT_AURA", unit, { addedAuras = { { isHarmful = true, dispelName = kind or "Curse" } } })
	settle()
	drain()
end

local function person(slot, n) return Mock.namedFrames["MannersCureWho" .. slot .. "_" .. n] end

-- 1. Somebody who joins mid-fight is read and can be the one picked, but the
-- header shows only the buttons of the party there was at the pull: their
-- button is not on the screen, so the line must not send the player to it.
do
	local s = "cure10-fix: somebody who joined mid-fight has no button shown, so the line says target them"
	with(s, { party = { party1 = { "Gwen", "Hale" } }, size = 2 }, function(ns, world)
		pull(ns)
		drain()
		local header = ns.CureFight:Header()
		if header:GetAttribute("manners-party") ~= 2 then
			fail(s, "premise: the header counts " .. tostring(header:GetAttribute("manners-party")) .. ", wanted 2")
		end
		-- Hugo joins as party2 in the fight and takes a curse.
		world.names.party2 = { "Hugo", "Holt" }
		Mock.groupSize = 3
		Mock.frameEvent("GROUP_ROSTER_UPDATE")
		drain()
		world.debuffs.party2 = { { kind = "Curse", left = 30 } }
		landed("party2")
		local look = ns.CureFight:Look(1)
		if not (look.name:GetText() or ""):find("Hugo", 1, true) then
			fail(s, "premise: Hugo is not the one picked: " .. tostring(look.name:GetText()))
			return
		end
		if person(1, 3):IsShown() then fail(s, "premise: Hugo's button is on the screen") end
		local line = look.key:GetText() or ""
		if line ~= "Cursed -- target Hugo and click" then
			fail(s, "the line sends the player to a button that is not on the screen: '" .. line .. "'")
		end
	end)
end

-- 2. One cure button, the poison is the Shift cure: a plain click on the
-- person's button casts the plain cure (Remove Curse), so the line and the
-- button's tooltip must say the modifier.
do
	local s = "cure10-fix: the person line says shift-click when the cure they need is the Shift one"
	with(s, {}, function(ns, world)
		pull(ns)
		drain()
		world.debuffs.party1 = { { kind = "Poison", left = 30 } }
		landed("party1", "Poison")
		local b = person(1, 2)
		if b:GetAlpha() ~= 1 then fail(s, "premise: Gwen's button is not lit") return end
		local line = ns.CureFight:Look(1).key:GetText() or ""
		if not (line:lower():find("shift", 1, true) and line:find("Gwen", 1, true)) then
			fail(s, "the line leaves out Shift: '" .. line .. "'")
		end
		-- What the line says, done: a plain click on Gwen's button.
		Mock.castLog = {}
		Mock.clickAt(b)
		local cast = Mock.castLog[1]
		if line == "Poisoned -- click Gwen's button" and cast and cast.spell ~= "Cure Poison" then
			fail(s, "a plain click as the line says casts " .. tostring(cast.spell) .. " at a poison")
		end
		-- The tooltip says the same.
		local tip = _G.GameTooltip
		if tip and b:GetScript("OnEnter") then
			local lines = {}
			local add = tip.AddLine
			tip.AddLine = function(self, text, ...)
				lines[#lines + 1] = tostring(text)
				if add then return add(self, text, ...) end
			end
			b:GetScript("OnEnter")(b)
			tip.AddLine = add
			local all = table.concat(lines, " / ")
			if not all:lower():find("shift", 1, true) then fail(s, "the tooltip leaves out Shift: '" .. all .. "'") end
		end
	end)
end

-- 3. The cure button attached under the buff prompt: the row of person
-- buttons above it, each with a cover that takes the mouse while dark, must
-- not stand over the prompt itself.
do
	local s = "cure10-fix: attached under the prompt, the person buttons do not stand over it"
	with(s, {
		setup = function(ns)
			ns.db.profile.prompt.iconSize = 30
			ns.CombatLayout.AttachSet("@cure", "under")
		end,
	}, function(ns)
		ns.CureFight.Replace()
		local cure = ns.CureFight:Button()
		local anchor = ns.PromptMove.Anchor()
		local pb = ns.Prompt.regions.button
		local pw, ph = pb:GetWidth(), pb:GetHeight()
		if not (cure and pw and ph and pw > 0 and ph > 0) then fail(s, "premise: no cure button or prompt size") return end
		-- The prompt's box, from the spot it is centred on.
		local P = { -pw / 2, -ph / 2, pw / 2, ph / 2 }
		local cp = cure.points[#cure.points]
		if not (cp and cp[2] == anchor and cp[1] == "CENTER" and cp[3] == "CENTER") then
			fail(s, "premise: the cure button is not placed from the prompt's spot: " .. tostring(cp and cp[1]))
			return
		end
		local cw, chh = cure._width or 0, cure._height or 0
		local cx, cy = cp[4] or 0, cp[5] or 0
		local C = { cx - cw / 2, cy - chh / 2, cx + cw / 2, cy + chh / 2 }
		if C[4] > P[2] then fail(s, "premise: the cure button is not under the prompt") return end
		for _, each in ipairs({ true, false }) do
			ns.db.profile.prompt.cureFightEach = each
			ns.CureFight:Refresh()
			local b = person(1, 1)
			local anchor = b.points[#b.points][2]
			if anchor ~= ns.CureFight:Button(each and 2 or 1) then fail(s, "the row did not follow the last active cure") end
		end
		local function rectOf(b)
			local pt = b.points[#b.points]
			if not (pt and pt[2] == cure) then return nil end
			local w, h = b._width or 0, b._height or 0
			local rx = pt[3]:find("LEFT", 1, true) and C[1] or pt[3]:find("RIGHT", 1, true) and C[3] or (C[1] + C[3]) / 2
			local ry = pt[3]:find("TOP", 1, true) and C[4] or pt[3]:find("BOTTOM", 1, true) and C[2] or (C[2] + C[4]) / 2
			rx, ry = rx + (pt[4] or 0), ry + (pt[5] or 0)
			local left = pt[1]:find("LEFT", 1, true) and rx or pt[1]:find("RIGHT", 1, true) and rx - w or rx - w / 2
			local bottom = pt[1]:find("BOTTOM", 1, true) and ry or pt[1]:find("TOP", 1, true) and ry - h or ry - h / 2
			return { left, bottom, left + w, bottom + h }
		end
		for n = 1, 5 do
			local b = person(1, n)
			local r = b and rectOf(b)
			if r and r[1] < P[3] and r[3] > P[1] and r[2] < P[4] and r[4] > P[2] then
				fail(s, ("person button %d (%.0f,%.0f to %.0f,%.0f) stands over the prompt (%.0f,%.0f to %.0f,%.0f)")
					:format(n, r[1], r[2], r[3], r[4], P[1], P[2], P[3], P[4]))
				return
			end
		end
	end)
end
