-- A place or a roster can change before a cached scan or a thank is due.
local _, H = ...

local function check(name, body)
	local scenario = "zonecycle: " .. name
	local instance, party, raid, emote = IsInInstance, UnitInParty, UnitInRaid, DoEmote
	Mock.reset()
	Mock.class, Mock.groupSize = "MAGE", 2
	Mock.playerHeld = { [1459] = true }
	local world = { kind = "none", grouped = true, emotes = 0 }
	local names = { party1 = { "Anna", "Aim" }, nameplate1 = { "Anna", "Aim" } }
	local restore = H.strangers(names)
	rawset(_G, "IsInInstance", function()
		if world.hidden then return true, Mock.SECRET end
		return world.kind ~= "none", world.kind
	end)
	rawset(_G, "UnitInParty", function(unit)
		return unit == "party1" or (world.grouped and unit == "nameplate1")
	end)
	rawset(_G, "UnitInRaid", function(unit)
		if world.raid and unit == "nameplate1" then return 4 end
	end)
	rawset(_G, "DoEmote", function() world.emotes = world.emotes + 1 end)
	local ok, err = pcall(function()
		local ns = H.load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		local db = ns.db.profile
		db.sources.strangers, db.sources.group = false, true
		db.battle.speak, db.battle.team, db.battle.items = false, false, true
		db.speech.enabled, db.speech.channel = true, "SAY"
		body(ns, world, names, function(reason) H.fail(scenario, reason) end)
		for _, e in ipairs(ns.errors or {}) do H.fail(scenario, e.where .. " -> " .. tostring(e.err)) end
	end)
	restore()
	rawset(_G, "IsInInstance", instance)
	rawset(_G, "UnitInParty", party)
	rawset(_G, "UnitInRaid", raid)
	rawset(_G, "DoEmote", emote)
	Mock.reset()
	if not ok then H.fail(scenario, "threw: " .. tostring(err)) end
end

local function offered(ns)
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.name == H.full("Anna Aim") then return true end
	end
	return false
end

check("a fast arrival applies the new speech and team rules immediately", function(ns, world, _, fail)
	assert(offered(ns) and ns.ChannelOpen(), "no offer before entering")
	Mock.advance(0.2)
	world.kind = "pvp"
	Mock.frameEvent("PLAYER_ENTERING_WORLD", false, false)
	if ns.ChannelOpen() then fail("the previous zone let a line through") end
	if offered(ns) then fail("the previous zone offered the team") end
	if not ns.Battle.ItemsThere() then fail("consumables stayed hidden") end
	Mock.advance(3)
	assert(not ns.ChannelOpen() and not offered(ns), "the battleground never settled")
	world.kind = "none"
	Mock.frameEvent("ZONE_CHANGED_NEW_AREA")
	if not ns.ChannelOpen() or not offered(ns) then fail("the battleground kept the party quiet outside") end
	if ns.Battle.ItemsThere() then fail("consumables followed the team out") end
end)

check("an unreadable arrival does not hide a match on the next scan", function(ns, world, _, fail)
	world.kind, world.hidden = "arena", true
	Mock.advance(3)
	assert(ns.Battle.State() == nil, "guessed the kind before it was available")
	world.hidden = nil
	Mock.advance(0.4)
	if ns.ChannelOpen() or offered(ns) then fail("the first readable scan still used the missing answer") end
end)

check("the new arena has its own Preparation reading", function(ns, world, _, fail)
	world.kind = "pvp"
	Mock.advance(3)
	assert(ns.Battle.State() == "open", "not in an open match")
	Mock.playerHeld[ns.Battle.PREPARATION[ns.Flavour.flavour][1]] = true
	world.kind = "arena"
	Mock.frameEvent("PLAYER_ENTERING_WORLD", false, false)
	if ns.Battle.State() ~= "prep" then fail("the open gates followed us to another match") end
end)

check("a delayed thank needs a current teammate", function(ns, world, names, fail)
	world.kind = "pvp"
	Mock.advance(3)
	local p = ns.db.profile.prompt
	p.thankEmote, p.thankDelay, p.thankAsk = true, true, false
	Mock.nameplates, ns.nameplateUnits.nameplate1 = { "nameplate1" }, true
	H.primeAuras(ns)
	H.favourFrom(ns, "nameplate1", ns.FindBuff("PRIEST", "fortitude").ranks[1], 4001)
	assert(ns.thankLog.waiting, "no thank scheduled")
	world.grouped, names.party1, Mock.groupSize = false, nil, 0
	Mock.frameEvent("GROUP_ROSTER_UPDATE")
	Mock.runTimers(4)
	if world.emotes ~= 0 then fail("the former teammate was thanked") end
	local seen = { name = H.full("Anna Aim"), unit = "party1", inGroup = true }
	names.party1, Mock.groupSize = { "Beth", "Beside" }, 2
	if ns.Battle.Thanks(seen) == true then fail("the replacement's party slot stood in for the giver") end
	world.raid = true
	if ns.Battle.Thanks(seen) ~= true then fail("a teammate in another subgroup was refused") end
end)
