-- Combat cures across a death, a party swap and back-to-back fights.
-- Same Classic druid and group as cure-people.lua.
local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt = H.strangers, H.freshPrompt

local MOTW, CURE_POISON, REMOVE_CURSE = 1126, 8946, 2782
local NAMES = { [1126] = "Mark of the Wild", [8946] = "Cure Poison", [2782] = "Remove Curse" }
local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "UnitInParty", "C_UnitAuras", "C_Spell",
	"UnitGUID", "UnitIsDeadOrGhost", "GameTooltip" }

local function fullParty()
	return { party1 = { "Gwen", "Hale" }, party2 = { "Hugo", "Holt" }, party3 = { "Ivy", "Isle" } }
end

local function with(scenario, body)
	Mock.reset()
	Mock.setFlavour("vanilla")
	Mock.class = "DRUID"
	Mock.groupSize = 4
	Mock.held = { [MOTW] = true }
	local names = fullParty()
	local restore = strangers(names)
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local world = { debuffs = { party1 = { { kind = "Curse", left = 30 } } }, dead = {}, known = {}, names = names }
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
		rawset(_G, "UnitGUID", function(unit)
			if not world.hidden then return "G-" .. (names[unit] and names[unit][1] or unit) end
		end)
		rawset(_G, "UnitIsDeadOrGhost", function(unit) return world.dead[unit] == true end)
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

local function person(slot, n) return Mock.namedFrames["MannersCureWho" .. slot .. "_" .. n] end

local function heard(ns)
	local names = {}
	MannersAPI:RegisterCallback("Cure.Given", function(_, name) names[#names + 1] = name end)
	local function sent() Mock.deliver(ns.CureFight.frame, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", REMOVE_CURSE) end
	return names, sent
end

do
	local s = "cleansweep: unused cure bindings leave the pending press alone"
	with(s, function(ns)
		local function check(button, label, armed)
			local pending = {}
			ns.pendingClick = pending
			button:GetScript("PreClick")(button, "LeftButton")
			if (ns.pendingClick == nil) ~= armed then fail(s, label .. " changed the wrong press") end
		end
		ns.ExpirePendingClick = function() ns.pendingClick = nil end
		local p = ns.db.profile.prompt
		p.cureFightEach = true
		ns.CureFight:Refresh()
		local first, second, who = ns.CureFight:Button(), ns.CureFight:Button(2), person(1, 2)
		if not (first and second and who) then fail(s, "missing buttons") return end
		check(first, "first", true)
		check(second, "second", true)
		check(who, "group", true)
		p.cureFightEach = false
		ns.CureFight:Refresh()
		check(second, "spare second key", false)
		p.cureFight = false
		ns.CureFight:Refresh()
		check(first, "disabled cure", false)
		check(who, "disabled group", false)
	end)
end

do
	local s = "cleansweep: the tooltip follows a disappearing cure"
	with(s, function(ns, world)
		local owner
		rawset(_G, "GameTooltip", setmetatable({
			SetOwner = function(_, button) owner = button end,
			IsOwned = function(_, button) return owner == button end,
			Hide = function() owner = nil end,
		}, { __index = GameTooltip }))
		pull(ns)
		drain()
		local first, who = ns.CureFight:Button(), person(1, 2)
		local function hover(button)
			button:GetScript("OnEnter")(button)
			if owner ~= button then fail(s, "no tooltip to start with") end
		end
		hover(who)
		world.debuffs.party1 = nil
		Mock.frameEvent("UNIT_AURA", "party1")
		drain()
		if owner == who then fail(s, "the person's tooltip outlasted the debuff") end
		world.debuffs.party1 = { { kind = "Curse", left = 30 } }
		Mock.frameEvent("UNIT_AURA", "party1")
		drain()
		hover(first)
		world.dead.player = true
		Mock.frameEvent("PLAYER_DEAD")
		if owner == first then fail(s, "the cure's tooltip outlasted the button") end
		owner = UIParent
		first:GetScript("OnLeave")(first)
		if owner ~= UIParent then fail(s, "a late mouse exit closed another tooltip") end
		world.dead.player = nil
		Mock.frameEvent("PLAYER_ALIVE")
		drain()
		hover(who)
		Mock.frameEvent("PLAYER_DEAD")
		if owner == who then fail(s, "the person's tooltip outlasted death") end
	end)
end

do
	local s = "cleansweep: no credit from a press in the last fight"
	with(s, function(ns)
		local names, sent = heard(ns)
		pull(ns)
		drain()
		Mock.clickAt(person(1, 2))
		sent()
		if names[1] ~= "Gwen" then fail(s, "premise: Gwen was not cured") end
		Mock.advance(3)
		Mock.clickAt(person(1, 2))
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
		Mock.frameEvent("PLAYER_REGEN_ENABLED")
		Mock.runTimers(0)
		pull(ns)
		settle()
		sent()
		if #names ~= 1 then fail(s, "the second fight inherited the first fight's press") end
	end)
end

for _, hidden in ipairs({ false, true }) do
	local s = hidden and "cleansweep: a withheld GUID still requires the same name"
		or "cleansweep: a party replacement does not inherit a curse"
	with(s, function(ns, world)
		local names, sent = heard(ns)
		world.hidden = hidden
		pull(ns)
		drain()
		world.names.party1 = { "Anna", "Aster" }
		world.debuffs.party1 = nil
		Mock.frameEvent("GROUP_ROSTER_UPDATE")
		-- In the gap before the aura flush, Gwen's old button now targets Anna.
		Mock.clickAt(person(1, 2))
		sent()
		if #names ~= 0 then fail(s, "given credit for curing the newcomer") end
		world.debuffs.party1 = { { kind = "Curse", left = 30 } }
		Mock.frameEvent("UNIT_AURA", "party1")
		drain()
		Mock.clickAt(person(1, 2))
		sent()
		if names[#names] ~= "Anna" then fail(s, "the new curse was missed") end
	end)
end

do
	local s = "cleansweep: an expired curse gives no credit between reads"
	with(s, function(ns)
		local names, sent = heard(ns)
		pull(ns)
		drain()
		Mock.advance(31)
		Mock.clickAt(person(1, 2))
		sent()
		if #names ~= 0 then fail(s, "counted a cure after the curse expired") end
	end)
end

do
	local s = "cleansweep: a party member revived during combat gets a fresh read"
	with(s, function(ns, world)
		world.dead.party1 = true
		pull(ns)
		drain()
		if person(1, 2):GetAlpha() ~= 0 then fail(s, "premise: already showing while dead") end
		world.dead.party1 = nil
		Mock.frameEvent("UNIT_FLAGS", "party1")
		drain()
		if person(1, 2):GetAlpha() == 0 then fail(s, "no cure after revival") end
	end)
end

do
	local s = "cleansweep: a ghost at the pull must come back to life before cures resume"
	with(s, function(ns, world)
		world.dead.player = true
		pull(ns)
		drain()
		if ns.CureFight:Look(1).alpha ~= 0 then fail(s, "lit on a dead pull") end
		Mock.frameEvent("PLAYER_ALIVE")
		drain()
		if ns.CureFight:Look(1).alpha ~= 0 then fail(s, "lit as a ghost") end
		world.dead.player = nil
		Mock.frameEvent("PLAYER_UNGHOST")
		drain()
		if ns.CureFight:Look(1).alpha == 0 then fail(s, "missing after revival") end
	end)
end

do
	local s = "cleansweep: death hides all cures until a fresh read on revival"
	with(s, function(ns, world)
		pull(ns)
		drain()
		if ns.CureFight:Look(1).alpha == 0 then fail(s, "premise: no cure before death") end
		world.dead.player = true
		Mock.frameEvent("PLAYER_DEAD")
		Mock.frameEvent("UNIT_AURA", "party1")
		drain()
		if ns.CureFight:Look(1).alpha ~= 0 or person(1, 2):GetAlpha() ~= 0 then fail(s, "still lit while dead") end
		world.debuffs.party1 = nil
		world.debuffs.party2 = { { kind = "Curse", left = 30 } }
		world.dead.player = nil
		Mock.frameEvent("PLAYER_ALIVE")
		drain()
		if person(1, 2):GetAlpha() ~= 0 or person(1, 3):GetAlpha() == 0 then fail(s, "stale cures on revival") end
	end)
end
