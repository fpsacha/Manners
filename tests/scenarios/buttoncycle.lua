-- Changes while combat buttons are waiting for the next cast, event or fight.
local _, H = ...
local function pull()
	Mock.inCombat = false
	Mock.frameEvent("PLAYER_REGEN_DISABLED")
	Mock.inCombat = true
end

local function cycle(name, class, body)
	local scenario = "buttoncycle: " .. name
	Mock.reset()
	Mock.setFlavour("vanilla")
	Mock.class, Mock.playerRace = class, "Scourge"
	Mock.knownSpells = class == "MAGE" and { [10225] = true, [28609] = true } or { [136] = true, [7744] = true }
	Mock.secureActions = true
	local world = { health = 20, range = true, ends = 0 }
	local old = {}
	local function replace(key, value)
		old[#old + 1] = { key, rawget(_G, key) }
		rawset(_G, key, value)
	end
	local spells = _G.C_Spell
	replace("C_Spell", setmetatable({
		IsSpellUsable = function() return true, false end,
		IsSpellInRange = function(id)
			if id == 136 then world.reads = (world.reads or 0) + 1 end
			return world.range
		end,
		GetSpellName = function(id) return id == 136 and "Mend Pet" or spells.GetSpellName(id) end,
	}, { __index = spells }))
	replace("UnitCastingInfo", function(unit)
		if unit ~= "player" or GetTime() >= world.ends then return end
		return "Frostbolt", "Frostbolt", 1, (world.ends - 4) * 1000, world.ends * 1000, false, "Cast-1", false, 116
	end)
	if class == "HUNTER" then
		local exists = _G.UnitExists
		replace("UnitExists", function(unit) return unit == "pet" or exists(unit) end)
		replace("UnitIsDead", function() return false end)
		replace("UnitHealth", function(unit) return unit == "pet" and world.health or 100 end)
		replace("UnitHealthMax", function() return 100 end)
	end
	local ok, err = pcall(function()
		local ns = H.load(scenario)
		if not ns then return end
		H.drive(scenario, ns)
		local p = ns.db.profile
		if class == "MAGE" then
			p.prompt.reactiveWards = true
			ns.ReactiveWards:Refresh()
		else
			p.beast.fightMend, p.prompt.breakFree = true, true
			ns.MendPet:Refresh()
			ns.BreakFree:Refresh()
		end
		Mock.timers = {}
		body(ns, world, function(why) H.fail(scenario, why) end, replace)
		for _, e in ipairs(ns.errors or {}) do H.fail(scenario, "guarded: " .. tostring(e.err)) end
	end)
	for _, entry in ipairs(old) do rawset(_G, entry[1], entry[2]) end
	Mock.inCombat = false
	Mock.reset()
	if not ok then H.fail(scenario, tostring(err)) end
end

cycle("a pet moving in and out of reach", "HUNTER", function(ns, world, fail)
	pull()
	local function bright() return ns.MendPet:Look().alpha == 1 end
	if not bright() then fail("a hurt pet did not light the button") end
	world.range = false
	Mock.runTimers(0.6)
	if bright() then fail("the pet ran out of reach without losing any more health") end
	Mock.frameEvent("UNIT_PET", "player")
	if bright() then fail("a pet out of range lit the button") end
	world.range = true
	Mock.runTimers(0.6)
	if not bright() then fail("the pet came back without another health event") end
	world.health = 0
	Mock.frameEvent("UNIT_PET", "player")
	if bright() then fail("a pet with zero health lit the button before the dead flag arrived") end
	world.health = 20
	Mock.frameEvent("UNIT_PET", "player")
	Mock.frameEvent("UNIT_PET", "player")
	world.reads = 0
	Mock.runTimers(0.6)
	if world.reads ~= 1 then fail("expected one range check after a burst of events, got " .. world.reads) end
	Mock.inCombat = false
	ns.MendPet:Release()
	world.reads = 0
	Mock.runTimers(0.6)
	if world.reads ~= 0 then fail("range checks continued after the fight") end
end)

cycle("leaving a combat button keeps the next tooltip", "HUNTER", function(ns, world, fail, replace)
	local owner
	replace("GameTooltip", setmetatable({
		IsOwned = function(_, who) return owner == who end,
		Hide = function() owner = nil end,
	}, { __index = GameTooltip }))
	for _, button in ipairs({ ns.BreakFree:Button(), ns.MendPet:Button() }) do
		owner = button
		button:GetScript("OnLeave")(button)
		if owner then fail("the button left its own tooltip") end
		owner = UIParent
		button:GetScript("OnLeave")(button)
		if owner ~= UIParent then fail("a late mouse exit hid another tooltip") end
	end
end)

cycle("a disarmed key leaves the prompt alone", "HUNTER", function(ns, world, fail)
	local p = ns.db.profile
	local function check(component, group, key)
		local button = component:Button()
		group[key] = false
		component:Refresh()
		if button:GetAttribute("type1") then fail(key .. " is still armed") end
		local pending = {}
		ns.pendingClick = pending
		button:GetScript("PreClick")(button, "LeftButton")
		if ns.pendingClick ~= pending then fail(key .. " stole a press while disarmed") end
		group[key] = true
		component:Refresh()
		ns.pendingClick = pending
		button:GetScript("PreClick")(button, "LeftButton")
		if ns.pendingClick == pending then fail(key .. " missed an armed press") end
	end
	ns.ExpirePendingClick = function() ns.pendingClick = nil end
	check(ns.MendPet, p.beast, "fightMend")
	check(ns.BreakFree, p.prompt, "breakFree")
end)

local function wound(world, delay, school)
	world.ends = GetTime() + delay
	Mock.frameEvent("UNIT_COMBAT", "player", "WOUND", "", 100, school)
end

cycle("a hunter dies and revives with a hurt pet", "HUNTER", function(ns, world, fail)
	pull()
	local function bright() return ns.MendPet:Look().alpha == 1 end
	if not bright() then fail("the pet never needed help") return end
	Mock.dead = true
	Mock.frameEvent("PLAYER_DEAD")
	if bright() then fail("Mend Pet stayed bright after death") end
	world.reads = 0
	Mock.runTimers(0.6)
	if bright() or world.reads > 0 then fail("a timer kept checking a dead hunter's pet") end
	Mock.frameEvent("PLAYER_ALIVE")
	if bright() then fail("the ghost was told to cast") end
	Mock.dead = false
	Mock.frameEvent("PLAYER_UNGHOST")
	if not bright() then fail("the revived hunter missed a hurt pet") end
end)

cycle("death ends a break free reminder", "HUNTER", function(ns, world, fail)
	pull()
	local function fear()
		Mock.lossOfControl = { { locType = "FEAR", spellID = 5782 } }
		Mock.frameEvent("PLAYER_CONTROL_LOST")
		Mock.frameEvent("LOSS_OF_CONTROL_ADDED", "player", 1)
	end
	fear()
	if not ns.BreakFree.State().lit then fail("a fear never lit the button") return end
	Mock.dead = true
	Mock.frameEvent("PLAYER_DEAD")
	if ns.BreakFree.State().lit then fail("the button stayed lit through death") end
	Mock.runTimers(1.1)
	if ns.BreakFree.State().afflicted then fail("the old fear came back while dead") end
	Mock.lossOfControl = {}
	Mock.dead = false
	Mock.frameEvent("PLAYER_ALIVE")
	if ns.BreakFree.State().lit then fail("a stale fear returned on revival") end
	fear()
	if not ns.BreakFree.State().lit then fail("a fresh fear was missed") end
end)

cycle("a new ward need can come due sooner", "MAGE", function(ns, world, fail)
	local wards = ns.ReactiveWards
	pull()
	wound(world, 4, 4)
	Mock.inCombat = false
	wards:Release()
	pull()
	wound(world, 0.4, 16)
	Mock.runTimers(0.6)
	if not wards:Look("frost").visible then fail("the last fight's cast held the new ward back") end
	Mock.runTimers(4)
	if wards:Look("fire").visible then fail("the first fight brought its ward back") end
end)

cycle("death drops active and pending wards", "MAGE", function(ns, world, fail)
	local wards = ns.ReactiveWards
	pull()
	wound(world, 0, 4)
	if not wards:Look("fire").visible then fail("the first fire hit was missed") return end
	Mock.dead = true
	Mock.frameEvent("PLAYER_DEAD")
	if wards:Look("fire").visible then fail("a dead mage was told to cast") end
	wound(world, 0, 16)
	if wards:Look("frost").visible then fail("a late hit revived the ward") end
	Mock.dead = false
	Mock.frameEvent("PLAYER_ALIVE")
	wound(world, 1, 4)
	Mock.dead = true
	Mock.frameEvent("PLAYER_DEAD")
	Mock.dead = false
	Mock.frameEvent("PLAYER_UNGHOST")
	Mock.runTimers(1.2)
	if wards:Look("fire").visible then fail("a pending hit survived death") end
	wound(world, 0, 16)
	if not wards:Look("frost").visible then fail("no ward for a fresh hit after revival") end
end)

cycle("a delayed callback cannot revive a spent hit", "MAGE", function(ns, world, fail)
	local wards = ns.ReactiveWards
	pull()
	wound(world, 1, 4)
	Mock.runTimers(7)
	if wards:Look("fire").visible then fail("a hit older than six seconds brought up a ward") end
	wound(world, 1, 16)
	Mock.frameEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 28609)
	Mock.runTimers(1.2)
	if wards:Look("frost").visible then fail("a ward already cast came back") end
end)

cycle("a spellbook change takes effect at the next pull", "MAGE", function(ns, world, fail)
	local wards = ns.ReactiveWards
	local frost = wards:Button("frost")
	pull()
	Mock.knownSpells[28609] = nil
	Mock.frameEvent("SPELLS_CHANGED")
	if not frost:GetAttribute("type1") then fail("the button changed in lockdown") end
	Mock.inCombat = false
	wards:Release()
	if frost:GetAttribute("type1") then fail("a lost spell stayed armed") end
	pull()
	Mock.knownSpells[28609] = true
	Mock.frameEvent("SPELLS_CHANGED")
	Mock.inCombat = false
	wards:Release()
	if not frost:GetAttribute("type1") then fail("the new spell was not armed") end
end)

cycle("a disappearing ward closes only its tooltip", "MAGE", function(ns, world, fail, replace)
	local button = ns.ReactiveWards:Button("fire")
	local owner
	replace("GameTooltip", setmetatable({
		SetOwner = function(_, who) owner = who end,
		IsOwned = function(_, who) return owner == who end,
		Hide = function() owner = nil end,
	}, { __index = GameTooltip }))
	pull()
	wound(world, 0, 4)
	button:GetScript("OnEnter")(button)
	if owner ~= button then fail("the ward has no tooltip") end
	Mock.frameEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", 10225)
	if owner == button then fail("the tooltip stayed over an empty spot") end
	owner = UIParent
	button:GetScript("OnLeave")(button)
	if owner ~= UIParent then fail("a late mouse exit hid somebody else's tooltip") end
end)
