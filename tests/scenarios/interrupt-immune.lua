-- The interrupt memory (MomentsSense.lua: Sense.immune, TargetKey,
-- InterruptTried, InterruptLanded, InterruptJudged, Sense.interruptible;
-- Moments.lua: the own-cast event, the cast stop, Release, Sense.Rejudge):
-- two interrupts that went off while the target kept casting darken the
-- interrupt card for that creature until the fight ends.
--
-- Every scenario name starts with "interrupt-immune:" so the mutations in
-- tests/mutations/interrupt-immune.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local PUMMEL = 6552
local KEY = "combat-interrupt-pummel"

local GLOBALS = { "UnitCanAttack", "UnitCastingInfo", "UnitChannelInfo", "UnitGUID", "UnitIsPlayer", "UnitName" }

-- One warrior with Pummel switched on, in a fight, and the target under the
-- scenario's control: ctx.casting, ctx.guid ("secret" withholds it), ctx.name,
-- ctx.player. ctx.cast() starts the target's cast, ctx.press() is one
-- Pummel that went off, ctx.judge() lets the 0.8 s check run.
local function run(scenario, body)
	Mock.reset()
	Mock.setFlavour("camelot")
	Mock.class = "WARRIOR"
	Mock.knownSpells = { [PUMMEL] = true }
	Mock.secureActions = true
	local ns = load(scenario)
	if not ns then return end
	drive(scenario, ns)
	local saved = {}
	for _, name in ipairs(GLOBALS) do saved[name] = rawget(_G, name) end
	local ctx = { casting = false, guid = "Creature-0-1", name = "Ogre", player = false, spell = "Dangerous Cast", flag = false }
	local ok, err = pcall(function()
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		local entry = ns.caps.moments and ns.caps.moments.byKey[KEY]
		if not entry then fail(scenario, "Pummel was not learned") return end
		ns.db.profile.moments[KEY] = true
		ns.Moments:Refresh()
		local slot = ns.Moments:Slot(entry.row.slot)
		Mock.eventSink = ns.addon
		rawset(_G, "UnitCanAttack", function() return true end)
		rawset(_G, "UnitCastingInfo", function()
			if ctx.casting then return ctx.spell, "", 0, 0, 2000, false, nil, ctx.flag, ctx.spellId end
		end)
		rawset(_G, "UnitChannelInfo", function() return nil end)
		rawset(_G, "UnitIsPlayer", function() return ctx.player end)
		rawset(_G, "UnitGUID", function(unit)
			if unit ~= "target" then return "Player-1-" .. tostring(unit) end
			if ctx.guid == "secret" then return Mock.SECRET end
			return ctx.guid
		end)
		rawset(_G, "UnitName", function(unit)
			if unit == "target" then return ctx.name end
			return "Mort"
		end)
		ctx.ns, ctx.slot = ns, slot
		ctx.state = function() return slot.state end
		ctx.settle = function() Mock.advance(0.2) Mock.runTimers(0) end
		ctx.cast = function()
			ctx.casting = true
			Mock.deliver(ns.Moments:Frame(), "UNIT_SPELLCAST_START", "target")
			ctx.settle()
		end
		ctx.stop = function(event)
			ctx.casting = false
			Mock.deliver(ns.Moments:Frame(), event or "UNIT_SPELLCAST_STOP", "target")
			ctx.settle()
		end
		ctx.press = function(unit)
			-- The handler itself: the frame only hears player and pet.
			ns.Moments.OnEvent("UNIT_SPELLCAST_SUCCEEDED", unit or "player", "cast-1", PUMMEL)
		end
		-- The 0.8 s check, then the card's own cooldown (Pummel's ten seconds,
		-- which would darken it for another reason) let by, the cast still on.
		ctx.judge = function()
			Mock.advance(0.9) Mock.runTimers(0)
			Mock.advance(11) Mock.runTimers(0)
			if ctx.casting then
				Mock.deliver(ns.Moments:Frame(), "UNIT_SPELLCAST_START", "target")
				ctx.settle()
			end
		end
		-- How often the cast on show was missed on this creature (or one of another key).
		ctx.count = function(key)
			return (ns.Sense.Misses(key or (ctx.guid ~= "secret" and ctx.guid or ctx.name), ctx.spellId, ctx.spell, GetTime()))
		end
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_DISABLED()
		Mock.inCombat = true
		Mock.frameEvent("PLAYER_REGEN_DISABLED")
		ctx.settle()
		Mock.timers = {}
		body(ns, ctx)
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
	end)
	Mock.inCombat = false
	for _, name in ipairs(GLOBALS) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

do
	local scenario = "interrupt-immune: two interrupts that went off while the target kept casting darken the card"
	run(scenario, function(ns, ctx)
		ctx.cast()
		if ctx.state() ~= "lit" then fail(scenario, "no card for a plain cast: " .. tostring(ctx.slot.why)) return end
		ctx.press() ctx.judge()
		if ctx.state() ~= "lit" then fail(scenario, "one miss darkened the card") end
		-- The verdict is painted when the second miss is known, not at the
		-- next cast event (the card's cooldown hides it from its own reason).
		local rejudged = 0
		local realRejudge = ns.Sense.Rejudge
		ns.Sense.Rejudge = function(...) rejudged = rejudged + 1 return realRejudge(...) end
		ctx.press()
		Mock.advance(0.9) Mock.runTimers(0)
		ns.Sense.Rejudge = realRejudge
		if rejudged ~= 1 then fail(scenario, "the second miss did not repaint the card at once (" .. rejudged .. ")") end
		Mock.advance(11) Mock.runTimers(0)
		ctx.settle()
		if ctx.state() ~= "dark" then fail(scenario, "two misses left the card " .. tostring(ctx.state())) end
		-- Dark at once, not at the next cast event.
		ctx.stop()
		ctx.cast()
		if ctx.state() ~= "dark" then fail(scenario, "the next cast of the same creature lit the card again") end
	end)
end

do
	local scenario = "interrupt-immune: the next cast is not a miss on the previous one"
	run(scenario, function(ns, ctx)
		ctx.cast()
		ctx.press()
		-- Even if the previous stop never reached us.
		ctx.cast()
		ctx.judge()
		if ctx.count() ~= 0 then fail(scenario, "a different cast counted as a failed interrupt") end
	end)
end

do
	local scenario = "interrupt-immune: one interrupt that did nothing is not enough"
	run(scenario, function(ns, ctx)
		ctx.cast()
		ctx.press() ctx.judge()
		if ctx.count() ~= 1 then fail(scenario, "one miss counted " .. ctx.count()) end
		if ctx.state() ~= "lit" then fail(scenario, "one miss darkened the card: " .. tostring(ctx.slot.why)) end
		ctx.stop() ctx.cast()
		if ctx.state() ~= "lit" then fail(scenario, "the card was dark at the next cast after one miss") end
	end)
end

do
	local scenario = "interrupt-immune: an interrupt that lands clears the count"
	run(scenario, function(ns, ctx)
		ctx.cast()
		ctx.press() ctx.judge()
		if ctx.count() ~= 1 then fail(scenario, "one miss counted " .. ctx.count()) return end
		ctx.press()
		Mock.advance(0.1)
		ctx.stop("UNIT_SPELLCAST_INTERRUPTED")
		ctx.judge()
		if ctx.count() ~= 0 then fail(scenario, "a landed interrupt left the count at " .. ctx.count()) end
		ctx.cast()
		ctx.press() ctx.judge()
		if ctx.state() ~= "lit" then fail(scenario, "one miss after a landed one darkened the card") end
		if ctx.count() ~= 1 then fail(scenario, "the count after the clear was " .. ctx.count()) end
	end)
end

do
	local scenario = "interrupt-immune: a press at a target that is not casting counts nothing"
	run(scenario, function(ns, ctx)
		ctx.press() ctx.judge()
		ctx.press() ctx.judge()
		ctx.press() ctx.judge()
		if next(ns.Sense.immune) ~= nil then fail(scenario, "presses with no cast were counted") end
		-- A cast that begins after the press is no answer to it either.
		ctx.press()
		ctx.casting = true
		ctx.judge()
		if ctx.count() ~= 0 then fail(scenario, "a cast begun after the press counted " .. ctx.count()) end
		-- Nor a target whose cast ended before the check.
		ctx.stop()
		ctx.cast()
		ctx.press()
		ctx.casting = false
		ctx.judge()
		if ctx.count() ~= 0 then fail(scenario, "a cast gone at the check counted " .. ctx.count()) end
	end)
end

do
	local scenario = "interrupt-immune: a target changed before the check counts nothing"
	run(scenario, function(ns, ctx)
		ctx.cast()
		ctx.press()
		-- Another of the pack, with the same name, tabbed to meanwhile.
		ctx.guid = "Creature-0-2"
		ctx.judge()
		if ctx.count() ~= 0 or ctx.count("Creature-0-1") ~= 0 then
			fail(scenario, "a miss on one mob was charged after another was targeted")
		end
		-- Nobody targeted at all.
		ctx.guid = "Creature-0-1"
		ctx.press()
		ctx.casting = false
		ctx.judge()
		if ctx.count("Creature-0-1") ~= 0 then fail(scenario, "a target with no cast counted") end
	end)
end

do
	local scenario = "interrupt-immune: the memory is gone after the fight"
	run(scenario, function(ns, ctx)
		ctx.cast()
		ctx.press() ctx.judge()
		ctx.press() ctx.judge()
		if ctx.state() ~= "dark" then fail(scenario, "the card never went dark") return end
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
		if next(ns.Sense.immune) ~= nil then fail(scenario, "the memory outlived the fight") end
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_DISABLED()
		Mock.inCombat = true
		Mock.frameEvent("PLAYER_REGEN_DISABLED")
		ctx.settle()
		ctx.stop() ctx.cast()
		if ctx.state() ~= "lit" then fail(scenario, "the next fight began with the card dark: " .. tostring(ctx.slot.why)) end
	end)
end

do
	local scenario = "interrupt-immune: a player target is never remembered"
	run(scenario, function(ns, ctx)
		ctx.player = true
		ctx.cast()
		if ns.Sense.TargetKey() ~= nil then fail(scenario, "a player has a key: " .. tostring(ns.Sense.TargetKey())) end
		ctx.press() ctx.judge()
		ctx.press() ctx.judge()
		ctx.press() ctx.judge()
		if next(ns.Sense.immune) ~= nil then fail(scenario, "a player was remembered") end
		if ctx.state() ~= "lit" then fail(scenario, "the card went dark for a player: " .. tostring(ctx.slot.why)) end
	end)
end

do
	local scenario = "interrupt-immune: keyed by GUID where plain, by name where the GUID is withheld"
	run(scenario, function(ns, ctx)
		if ns.Sense.TargetKey() ~= "Creature-0-1" then fail(scenario, "the key was not the GUID: " .. tostring(ns.Sense.TargetKey())) end
		ctx.cast()
		ctx.press() ctx.judge()
		ctx.press() ctx.judge()
		if ctx.count("Creature-0-1") ~= 2 then fail(scenario, "the plain GUID did not hold the count") end
		if ctx.count("Ogre") ~= 0 then fail(scenario, "the name held a count where the GUID was plain") end
		-- Another of the same name is not that one.
		ctx.guid = "Creature-0-2"
		if ctx.state() == "dark" and false then return end
		ctx.stop() ctx.cast()
		if ctx.state() ~= "lit" then fail(scenario, "a second mob of the same name inherited the dark card") end
		-- The GUID withheld: the name stands in.
		ctx.guid = "secret"
		if ns.Sense.TargetKey() ~= "Ogre" then fail(scenario, "a withheld GUID did not fall back to the name: " .. tostring(ns.Sense.TargetKey())) end
		ctx.stop() ctx.cast()
		ctx.press() ctx.judge()
		ctx.press() ctx.judge()
		if ctx.count("Ogre") ~= 2 then fail(scenario, "the name did not hold the count where the GUID was withheld: " .. tostring(ctx.count("Ogre"))) end
		if ctx.state() ~= "dark" then fail(scenario, "the card stayed lit for a creature known by name") end
	end)
end

do
	local scenario = "interrupt-immune: a press of somebody else's spell, or from another unit, counts nothing"
	run(scenario, function(ns, ctx)
		ctx.cast()
		ctx.press("target") ctx.judge()
		ctx.press("party1") ctx.judge()
		if ctx.count() ~= 0 then fail(scenario, "a cast from another unit counted " .. ctx.count()) end
		ctx.press("pet") ctx.judge()
		if ctx.count() ~= 1 then fail(scenario, "your pet's interrupt did not count: " .. ctx.count()) end
		ns.Moments.OnEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-2", 12345)
		ctx.judge()
		if ctx.count() ~= 1 then fail(scenario, "a spell that is no interrupt counted") end
	end)
end

-- WoW Forever and retail withhold a creature's GUID and its name both: the memory is of
-- this target then, for as long as it stays your target.
do
	local scenario = "interrupt-immune: with the creature's name hidden too, the memory is of this target"
	run(scenario, function(ns, ctx)
		ctx.guid, ctx.name = "secret", Mock.SECRET
		ctx.cast()
		ctx.press() ctx.judge()
		if ctx.state() ~= "lit" then fail(scenario, "one miss darkened the card") end
		ctx.press() ctx.judge()
		ctx.stop() ctx.cast()
		if ctx.state() ~= "dark" then fail(scenario, "two misses left the card " .. tostring(ctx.state())) end
		-- Another target: nothing is held against it.
		ctx.stop()
		Mock.deliver(ns.Moments:Frame(), "PLAYER_TARGET_CHANGED")
		ctx.settle()
		ctx.cast()
		if ctx.state() ~= "lit" then fail(scenario, "the next target pays for the last one: " .. tostring(ctx.slot.why)) end
	end)
end

do
	-- A boss's Frostbolt that would not be stopped says nothing of its other casts.
	local scenario = "interrupt-immune: the memory is of one spell, and wears off a minute after the last miss"
	run(scenario, function(ns, ctx)
		ctx.spell, ctx.spellId = "Frostbolt", 116
		ctx.cast()
		ctx.press() ctx.judge()
		ctx.press() ctx.judge()
		if ctx.state() ~= "dark" then fail(scenario, "two misses left the card " .. ctx.state()) return end
		ctx.stop()
		ctx.spell, ctx.spellId = "Shadow Bolt", 686
		ctx.cast()
		if ctx.state() ~= "lit" then fail(scenario, "another spell of the same creature is dark: " .. tostring(ctx.slot.why)) end
		ctx.press()
		Mock.advance(0.1)
		ctx.stop("UNIT_SPELLCAST_INTERRUPTED")
		ctx.spell, ctx.spellId = "Frostbolt", 116
		if ctx.count() ~= 2 then fail(scenario, "a landed interrupt of one spell forgot the other: " .. ctx.count()) end
		Mock.advance(20)
		ctx.cast()
		if ctx.state() ~= "dark" then fail(scenario, "Frostbolt lights again within the minute") end
		-- Under one cast, with no event of the target's: the quarter-second look sees it.
		Mock.runTimers(30)
		if ctx.state() ~= "lit" then fail(scenario, "Frostbolt is dark after a minute: " .. tostring(ctx.slot.why)) end
	end)
end

do
	-- WoW Forever names no cast: the count stands for all of the creature's, so it is short.
	local scenario = "interrupt-immune: where the game names no spell the memory lasts twenty seconds"
	run(scenario, function(ns, ctx)
		ctx.spell, ctx.spellId, ctx.flag = Mock.SECRET, Mock.secretOf("number"), Mock.secretOf("boolean")
		ctx.cast()
		-- The second miss is known 0.8 s after its press: 11 s before ctx.judge is over.
		ctx.press() ctx.judge()
		ctx.press() ctx.judge()
		if ctx.state() ~= "dark" then fail(scenario, "two misses left the card " .. ctx.state()) return end
		Mock.advance(7)
		ctx.settle()
		if ctx.state() ~= "dark" then fail(scenario, "the card is back before its twenty seconds") end
		Mock.runTimers(3)
		if ctx.state() ~= "lit" then fail(scenario, "after twenty seconds the card is " .. ctx.state() .. ": " .. tostring(ctx.slot.why)) end
	end)
end
