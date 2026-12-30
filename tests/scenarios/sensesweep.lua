-- With one card armed there is no other card's timer or event to wake it.
-- Keep the same friendly, wounded target through each change.
local dir, H = ...
local fail = H.fail

local function run(scenario, body, partyHeal)
	Mock.reset()
	Mock.setFlavour(partyHeal and "vanilla" or "camelot")
	Mock.class = partyHeal and "PRIEST" or "PALADIN"
	Mock.knownSpells = { [partyHeal and 596 or 6940] = true }
	Mock.secureActions = true
	local ns = H.load(scenario)
	if not ns then return end
	H.drive(scenario, ns)
	local saved, ctx = {}, { grouped = true, online = true }
	local function set(key, fn)
		saved[key] = { rawget(_G, key) }
		rawset(_G, key, fn)
	end
	local ok, err = pcall(function()
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		local key = partyHeal and "combat-party_heal-prayer-of-healing" or "sacrifice"
		local hurt = partyHeal and "party1" or "target"
		set("UnitExists", function() return true end)
		set("UnitHealth", function(unit) return unit == hurt and 10 or 100 end)
		set("UnitHealthMax", function() return 100 end)
		set("GetNumGroupMembers", function() return ctx.grouped and 2 or 0 end)
		set("UnitInParty", function() return ctx.grouped end)
		set("UnitInRaid", function() return nil end)
		set("UnitIsConnected", function(unit) return unit ~= hurt or ctx.online end)
		ns.db.profile.moments[key] = true
		ns.Moments:Refresh()
		local slot = ns.Moments:Slot(ns.caps.moments.byKey[key].row.slot)
		ctx.slot = slot
		local frame = ns.Moments:Frame()
		Mock.eventSink = ns.addon
		ns.addon:PLAYER_REGEN_DISABLED()
		Mock.inCombat = true
		Mock.frameEvent("PLAYER_REGEN_DISABLED")
		ctx.expect = function(want, event, ...)
			if event then Mock.deliver(frame, event, ...) end
			Mock.advance(0.2)
			Mock.runTimers(0)
			if slot.state ~= want then
				fail(scenario, (event or "pull") .. " left the card " .. tostring(slot.state) .. " (" .. tostring(slot.why) .. ")")
			end
			-- Drain the last lit recheck so it cannot conceal a missing wake-up.
			if want == "dark" then Mock.runTimers(0.4) end
		end
		ctx.expect("lit")
		body(ctx, ns, set)
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
	end)
	Mock.inCombat = false
	for key, value in pairs(saved) do rawset(_G, key, value[1]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

run("sensesweep: a group spell follows the same target out of the group and back", function(ctx)
	ctx.grouped = false
	ctx.expect("dark", "GROUP_ROSTER_UPDATE")
	ctx.grouped = true
	ctx.expect("lit", "GROUP_ROSTER_UPDATE")
end)

local function reconnect(ctx)
	ctx.online = false
	ctx.expect("dark", "UNIT_CONNECTION", "party1", false)
	ctx.online = true
	ctx.expect("lit", "UNIT_CONNECTION", "party1", true)
end

run("sensesweep: a friendly target goes offline and reconnects", reconnect)
run("sensesweep: a party heal wakes when a wounded member reconnects", reconnect, true)

run("sensesweep: a hidden card leaves neither a tooltip nor a live key", function(ctx, ns, set)
	local owner
	local button = ctx.slot.button
	set("GameTooltip", setmetatable({
		SetOwner = function(_, who) owner = who end,
		IsOwned = function(_, who) return owner == who end,
		Hide = function() owner = nil end,
	}, { __index = GameTooltip }))
	local s = "sensesweep: a hidden card leaves neither a tooltip nor a live key"
	local function hover()
		button:GetScript("OnEnter")(button)
		if owner ~= button then fail(s, "no card tooltip") end
	end
	hover()
	owner = UIParent
	button:GetScript("OnLeave")(button)
	if owner ~= UIParent then fail(s, "hiding another button's tooltip") end
	hover()
	ctx.online = false
	ctx.expect("dark", "UNIT_CONNECTION", "target")
	if owner == button or ctx.slot.peek:IsShown() then fail(s, "the hover outlasted the card") end
	ctx.online = true
	ctx.expect("lit", "UNIT_CONNECTION", "target")
	hover()
	Mock.inCombat = false
	ns.addon:PLAYER_REGEN_ENABLED()
	if owner == button then fail(s, "the tooltip outlasted the fight") end
	ns.db.profile.moments.sacrifice = false
	ns.Moments:Refresh()
	if button:GetAttribute("type1") then fail(s, "still armed") return end
	ns.ExpirePendingClick = function() ns.pendingClick = nil end
	ns.pendingClick = {}
	button:GetScript("PreClick")(button, "LeftButton")
	if not ns.pendingClick then fail(s, "disabled card stole the next press") end
end)

run("sensesweep: settings can hide the card before the release event", function(ctx, ns, set)
	local s = "sensesweep: settings can hide the card before the release event"
	local owner
	local button = ctx.slot.button
	set("GameTooltip", setmetatable({
		SetOwner = function(_, who) owner = who end,
		IsOwned = function(_, who) return owner == who end,
		Hide = function() owner = nil end,
	}, { __index = GameTooltip }))
	button:GetScript("OnEnter")(button)
	if owner ~= button then fail(s, "missing tooltip before the switch") return end
	-- Refresh can run as soon as lockdown lifts. Let it retire the card
	-- without the normal release first darkening it through Apply.
	Mock.inCombat = false
	ns.db.profile.moments.sacrifice = false
	ns.Moments:Refresh()
	if owner == button or ctx.slot.peek:IsShown() then fail(s, "the tooltip outlasted the switch") end
end)

run("sensesweep: the caster dies and returns during the fight", function(ctx)
	Mock.dead = true
	ctx.expect("dark", "PLAYER_DEAD")
	Mock.dead = false
	ctx.expect("lit", "PLAYER_ALIVE")
	Mock.dead = true
	ctx.expect("dark", "PLAYER_DEAD")
	Mock.dead = false
	ctx.expect("lit", "PLAYER_UNGHOST")
end)

do
	-- A new cast can already be visible to the delayed check before its event.
	local scenario = "sensesweep: the interrupt check sees a replacement cast before its event"
	run(scenario, function(ctx, ns, set)
		local name, start, id, channel = "Heal", 100, 1, false
		set("UnitIsPlayer", function() return false end)
		set("UnitGUID", function() return "Creature-1" end)
		set("UnitCastingInfo", function()
			if not channel then return name, "", 0, start, 3000, false, nil, false, id end
		end)
		set("UnitChannelInfo", function()
			if channel then return name, "", 0, start, 3000, false, false, id end
		end)
		local function check(change, expected)
			local tried = { id, name }
			ns.Sense.InterruptTried(GetTime())
			change()
			Mock.runTimers(0.9)
			local misses = ns.Sense.Misses("Creature-1", tried[1], tried[2], GetTime())
			if misses ~= expected then fail(scenario, "recorded " .. misses .. " misses, wanted " .. expected) end
			wipe(ns.Sense.immune)
		end
		check(function() start = 300 end, 0)
		check(function() id = 2 end, 0)
		check(function() channel = true end, 0)
		check(function() start = 500 end, 0)
		start, id = Mock.SECRET, Mock.SECRET
		check(function() name = "Bolt" end, 0)
		name, start, id = Mock.SECRET, Mock.SECRET, Mock.SECRET
		check(function() end, 1)
	end)
end
