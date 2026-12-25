-- Hunt 41: the combat cards and the cure in a fight, about what a press is taken for.
--
-- A press of a card is settled by your next own cast, and the press may have cast
-- nothing: the spell was refused, and the cast that goes out within the second is one
-- begun before it. A card of your own buff, and the Pack warning, must then stay as
-- they were; a cure queued behind the cast you were in must still be counted. And a
-- group heal is for somebody the cast can reach: nobody who is offline.
--
-- Called by scenarios.lua with the addon directory and its helpers. Every name starts
-- with "hunt41-moments:".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive
local strangers, freshPrompt = H.strangers, H.freshPrompt

local OTHER = 585 -- any spell of yours that is no rank of the card's own

-- ------------------------------------------------------------------ your own buff's card
do
	local FIRE, KEY = 588, "own_innerfire"
	local function settle()
		Mock.advance(0.2)
		Mock.runTimers(0)
	end

	local function pull(ns)
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_DISABLED()
		Mock.inCombat = true
		Mock.frameEvent("PLAYER_REGEN_DISABLED")
		settle()
	end

	local function release(ns)
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
	end

	local function run(scenario, flavour, secrecy, body)
		Mock.reset()
		Mock.setFlavour(flavour)
		Mock.class = "PRIEST"
		Mock.knownSpells = { [FIRE] = true }
		Mock.secureActions = true
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		local ctx = { worn = {}, hidden = secrecy == "hidden" }
		local savedAuras, savedSecrets = rawget(_G, "C_UnitAuras"), rawget(_G, "C_Secrets")
		local ok, err = pcall(function()
			rawset(_G, "C_UnitAuras", setmetatable({
				GetUnitAuraBySpellID = function(unit, id)
					if unit ~= "player" then return nil end
					return ctx.worn[id]
				end,
			}, { __index = savedAuras }))
			rawset(_G, "C_Secrets", {
				ShouldAurasBeSecret = function() return false end,
				ShouldSpellAuraBeSecret = function() return ctx.hidden end,
				GetSpellAuraSecrecy = function() return secrecy and 1 or 0 end,
				HasSecretRestrictions = function() return false end,
			})
			ns.Guard("probe combat actions", ns.ProbeCapabilities)
			local entry = ns.caps.moments and ns.caps.moments.byKey[KEY]
			if not entry then fail(scenario, "a priest who knows Inner Fire is not offered its card") return end
			ns.db.profile.moments[KEY] = true
			ns.Moments:Refresh()
			ctx.entry = entry
			ctx.slot = ns.Moments:Slot(entry.row.slot)
			ctx.state = function() return ctx.slot.state end
			ctx.unit = function(info) return Mock.deliver(ns.Moments:Frame(), "UNIT_AURA", "player", info) end
			body(ns, ctx)
		end)
		Mock.inCombat = false
		rawset(_G, "C_UnitAuras", savedAuras)
		rawset(_G, "C_Secrets", savedSecrets)
		Mock.reset()
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end

	local function fire(instance, ends)
		return { spellId = FIRE, auraInstanceID = instance, expirationTime = ends, duration = 600 }
	end

	-- The secure button's own script, as a click that reached it runs it.
	local function press(ctx)
		local button = ctx.slot.button
		button.scripts.PreClick(button, "LeftButton", true)
	end
	local function cast(ns, id) Mock.deliver(ns.Moments:Frame(), "UNIT_SPELLCAST_SUCCEEDED", "player", "cast", id) end

	do
		local scenario = "hunt41-moments: a refused press leaves your own buff's card lit when another cast of yours ends"
		run(scenario, "camelot", "withheld", function(ns, ctx)
			pull(ns)
			if ctx.state() ~= "lit" then fail(scenario, "SKIPPED -- not lit with the buff missing at the pull") return end
			ctx.hidden = true
			ctx.slot.own.duration = 600
			press(ctx)
			cast(ns, OTHER)
			settle()
			if ctx.state() ~= "lit" then
				fail(scenario, "Inner Fire is still missing and its card went out: " .. tostring(ctx.slot.why))
			end
			release(ns)
		end)
	end

	do
		local scenario = "hunt41-moments: a press that casts your own buff takes its card down and is counted as gone out"
		run(scenario, "camelot", "withheld", function(ns, ctx)
			pull(ns)
			if ctx.state() ~= "lit" then fail(scenario, "SKIPPED -- not lit with the buff missing at the pull") return end
			ctx.hidden = true
			ctx.slot.own.duration = 600
			press(ctx)
			cast(ns, FIRE)
			settle()
			if ctx.state() ~= "dark" then fail(scenario, "Inner Fire was cast and its card is still lit") end
			Mock.advance(2)
			Mock.runTimers(0)
			local tally = ctx.slot.tally
			if tally.out ~= 1 or tally.silent ~= 0 then
				fail(scenario, ("the press went out and the fight's count says out %d, nothing went out %d"):format(tally.out, tally.silent))
			end
			release(ns)
		end)
	end
end

-- ------------------------------------------------------------------ the Pack warning
do
	local PACK, HAWK, KEY = 13159, 13165, "packwarn"
	local function settle()
		Mock.advance(0.2)
		Mock.runTimers(0)
	end

	local function pull(ns)
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_DISABLED()
		Mock.inCombat = true
		Mock.frameEvent("PLAYER_REGEN_DISABLED")
		settle()
	end

	local function release(ns)
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
	end

	local function run(scenario, flavour, secrecy, body, known, prep)
		Mock.reset()
		Mock.setFlavour(flavour)
		Mock.class = "HUNTER"
		Mock.knownSpells = { [PACK] = true, [HAWK] = true }
		for id in pairs(known or {}) do Mock.knownSpells[id] = true end
		Mock.secureActions = true
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		if prep then prep(ns) end
		local ctx = { worn = {}, hidden = secrecy == "hidden" }
		local savedAuras, savedSecrets = rawget(_G, "C_UnitAuras"), rawget(_G, "C_Secrets")
		local savedSound = rawget(_G, "PlaySound")
		ctx.sounds = 0
		local ok, err = pcall(function()
			rawset(_G, "C_UnitAuras", setmetatable({
				GetUnitAuraBySpellID = function(unit, id)
					if unit ~= "player" then return nil end
					return ctx.worn[id]
				end,
			}, { __index = savedAuras }))
			rawset(_G, "C_Secrets", {
				ShouldAurasBeSecret = function() return false end,
				ShouldSpellAuraBeSecret = function() return ctx.hidden end,
				GetSpellAuraSecrecy = function() return secrecy and 1 or 0 end,
				HasSecretRestrictions = function() return false end,
			})
			rawset(_G, "PlaySound", function() ctx.sounds = ctx.sounds + 1 end)
			ns.Guard("probe combat actions", ns.ProbeCapabilities)
			local entry = ns.caps.moments and ns.caps.moments.byKey[KEY]
			if not entry then fail(scenario, "a hunter who knows the Pack is not offered its warning") return end
			ns.db.profile.moments[KEY] = true
			ns.Moments:Refresh()
			ctx.entry = entry
			ctx.slot = ns.Moments:Slot(entry.row.slot)
			ctx.state = function() return ctx.slot.state end
			ctx.unit = function(info) return Mock.deliver(ns.Moments:Frame(), "UNIT_AURA", "player", info) end
			ctx.cast = function(id)
				return Mock.deliver(ns.Moments:Frame(), "UNIT_SPELLCAST_SUCCEEDED", "player", "cast", id)
			end
			body(ns, ctx)
		end)
		Mock.inCombat = false
		rawset(_G, "C_UnitAuras", savedAuras)
		rawset(_G, "C_Secrets", savedSecrets)
		rawset(_G, "PlaySound", savedSound)
		Mock.reset()
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end

	local function pack(instance, ends, source)
		return { spellId = PACK, auraInstanceID = instance, expirationTime = ends, duration = 600,
			sourceUnit = source }
	end

	local scenario = "hunt41-moments: a refused press leaves the Pack warning up while the Pack is on"
	run(scenario, "camelot", "withheld", function(ns, ctx)
		ctx.worn[PACK] = { spellId = PACK, auraInstanceID = 7, duration = 0, expirationTime = 0, sourceUnit = "player" }
		pull(ns)
		if ctx.state() ~= "lit" then fail(scenario, "SKIPPED -- not lit with the Pack on: " .. tostring(ctx.slot.why)) return end
		ctx.hidden = true
		local button = ctx.slot.button
		button.scripts.PreClick(button, "LeftButton", true)
		ctx.cast(OTHER)
		settle()
		if ctx.state() ~= "lit" then fail(scenario, "the Pack is still on and its warning went out: " .. tostring(ctx.slot.why)) end
		-- The near miss: the Hawk going out does take it down.
		button.scripts.PreClick(button, "LeftButton", true)
		ctx.cast(HAWK)
		settle()
		if ctx.state() ~= "dark" then fail(scenario, "the Hawk replaced the Pack and the warning is still up") end
		release(ns)
	end)
end

-- ------------------------------------------------------------------ a group heal
do
	local scenario = "hunt41-moments: nobody offline lights a group heal"
	Mock.reset()
	Mock.setFlavour("vanilla")
	Mock.class = "PRIEST"
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		local saved, names = {}, { "UnitExists", "UnitIsDeadOrGhost", "UnitIsConnected", "UnitHealth", "UnitHealthMax",
			"GetNumGroupMembers", "IsInRaid", "UnitGUID" }
		for _, name in ipairs(names) do saved[name] = rawget(_G, name) end
		local ok, err = pcall(function()
			local online = true
			rawset(_G, "UnitExists", function() return true end)
			rawset(_G, "UnitIsDeadOrGhost", function() return false end)
			rawset(_G, "UnitIsConnected", function(unit) return unit ~= "party1" or online end)
			rawset(_G, "UnitHealth", function(unit) return unit == "party1" and 5 or 100 end)
			rawset(_G, "UnitHealthMax", function() return 100 end)
			rawset(_G, "GetNumGroupMembers", function() return 3 end)
			rawset(_G, "IsInRaid", function() return false end)
			rawset(_G, "UnitGUID", function(unit) return "Player-" .. unit end)
			local slot = { row = { partyOnly = true } }
			if ns.Sense.partylowhealth(slot) ~= "yes" then fail(scenario, "somebody online at 5% does not light it") end
			online = false
			if ns.Sense.partylowhealth(slot) ~= "no" then
				fail(scenario, "somebody who lost the connection at 5% keeps it lit")
			end
		end)
		for _, name in ipairs(names) do rawset(_G, name, saved[name]) end
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end
	Mock.reset()
end

-- ------------------------------------------------------------------ a cure queued behind a cast
