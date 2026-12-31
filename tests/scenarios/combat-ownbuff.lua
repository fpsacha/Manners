-- Your own self-buffs as a combat card (GitHub issue 86): a priest's Inner Fire,
-- off until switched on, lit in a fight only once the buff is found gone. Three
-- routes (Sense.owngone): a plain read by id, a record kept out of a fight
-- (instance, clock, the removed list), and the own recast.
--
-- Every scenario name starts with "combat-ownbuff:" so the mutations in
-- tests/mutations/combat-ownbuff.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local FIRE = 588
local KEY = "own_innerfire"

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

-- One priest knowing Inner Fire, the card switched on, the player's auras and
-- the game's word on secrecy under the scenario's control. `secrecy` is nil
-- (the mock's: every rank NeverSecret), "withheld" (a level that is not) or
-- "hidden" (withheld, and the game also calls the aura secret from the start).
-- body(ns, ctx): ctx.worn (spell id -> aura), ctx.hidden (what
-- ShouldSpellAuraBeSecret says), ctx.slot, ctx.state().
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

do
	local scenario = "combat-ownbuff: off by default, and only for a class that has the buff"
	Mock.reset()
	Mock.class = "PRIEST"
	Mock.knownSpells = { [FIRE] = true }
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		if ns.db.profile.moments[KEY] == true or (ns.MOMENT_DEFAULTS[KEY] ~= false and Mock.flavour ~= "mainline") then
			fail(scenario, "Inner Fire's card is on by default")
		end
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		-- Retail's set has no such card, and nothing here is learned there.
		if Mock.flavour ~= "mainline" then
			if not ns.Moments.Has(KEY) then fail(scenario, "the card is not learned") end
			if ns.Moments:Button(ns.caps.moments.byKey[KEY].row.slot) then fail(scenario, "a button was made while it is off") end
		end
		for _, row in ipairs(ns.MOMENTS.WARRIOR or {}) do
			-- Only the shout's own card (Battle Shout, a group buff), no family's.
			if row.category == "self_buff" and not row.key:find("shout$") then
				fail(scenario, "a warrior has a self-buff card")
			end
		end
	end
	Mock.reset()
end

do
	local scenario = "combat-ownbuff: Classic Era reads the buff plainly, lit when gone and dark while up"
	run(scenario, "vanilla", nil, function(ns, ctx)
		ctx.worn[FIRE] = fire(7, Mock.now + 600)
		pull(ns)
		if ctx.state() ~= "dark" then fail(scenario, "lit with Inner Fire up: " .. tostring(ctx.slot.why)) end
		ctx.worn[FIRE] = nil
		ctx.unit({})
		settle()
		if ctx.state() ~= "lit" then fail(scenario, "dark with Inner Fire gone: " .. tostring(ctx.slot.why)) end
		ctx.worn[FIRE] = fire(8, Mock.now + 600)
		ctx.unit({})
		settle()
		if ctx.state() ~= "dark" then fail(scenario, "still lit after Inner Fire was put back") end
		release(ns)
	end)
end

do
	local scenario = "combat-ownbuff: a rank the game withholds, with nothing recorded, stays dark"
	run(scenario, "camelot", "hidden", function(ns, ctx)
		pull(ns)
		if ctx.state() ~= "dark" then fail(scenario, "lit on a read nobody could make") end
		release(ns)
	end)
end

do
	local scenario = "combat-ownbuff: a buff plainly missing at the pull lights the card"
	run(scenario, "camelot", "withheld", function(ns, ctx)
		pull(ns)
		if ctx.state() ~= "lit" then fail(scenario, "dark with the buff plainly missing at the pull: " .. tostring(ctx.slot.why)) end
		release(ns)
	end)
end

do
	local scenario = "combat-ownbuff: a replacement has its own expiry"
	run(scenario, "camelot", "withheld", function(ns, ctx)
		ctx.worn[FIRE] = fire(7, Mock.now + 3)
		ns.Moments:Refresh()
		pull(ns)
		ctx.hidden = true
		ctx.unit({ removedAuraInstanceIDs = { 7 }, addedAuras = { fire(8, Mock.now + 30) } })
		Mock.runTimers(4)
		if ctx.state() ~= "dark" then fail(scenario, "the replaced buff's expiry lit the card") end
		Mock.runTimers(27)
		if ctx.state() ~= "lit" then fail(scenario, "the new expiry never woke the card") end
		release(ns)
	end)
end

do
	local scenario = "combat-ownbuff: the clock reaching the buff's end lights the card"
	run(scenario, "camelot", "withheld", function(ns, ctx)
		ctx.worn[FIRE] = fire(7, Mock.now + 30)
		ns.Moments:Refresh()
		pull(ns)
		if ctx.state() ~= "dark" then fail(scenario, "lit with 30 seconds left: " .. tostring(ctx.slot.why)) end
		ctx.hidden = true
		Mock.runTimers(31)
		if ctx.state() ~= "lit" then fail(scenario, "dark after the buff's time ran out: " .. tostring(ctx.slot.why)) end
		release(ns)
	end)
end

do
	local scenario = "combat-ownbuff: a removed list holding the kept instance lights the card"
	run(scenario, "camelot", "withheld", function(ns, ctx)
		ctx.worn[FIRE] = fire(7, Mock.now + 600)
		ns.Moments:Refresh()
		pull(ns)
		ctx.hidden = true
		if ctx.state() ~= "dark" then fail(scenario, "lit with the buff recorded up") end
		ctx.unit({ removedAuraInstanceIDs = { 7 } })
		settle()
		if ctx.state() ~= "lit" then fail(scenario, "dark after the removed list named the instance: " .. tostring(ctx.slot.why)) end
		release(ns)
	end)
end

do
	local scenario = "combat-ownbuff: a removed list the game withholds is never read as a removal"
	run(scenario, "camelot", "withheld", function(ns, ctx)
		ctx.worn[FIRE] = fire(7, Mock.now + 600)
		ns.Moments:Refresh()
		pull(ns)
		ctx.hidden = true
		ctx.unit({ removedAuraInstanceIDs = Mock.SECRET })
		settle()
		if ctx.state() ~= "dark" then fail(scenario, "a secret removed list lit the card") end
		ctx.unit(Mock.SECRET)
		settle()
		if ctx.state() ~= "dark" then fail(scenario, "a secret update lit the card") end
		release(ns)
	end)
end

do
	local scenario = "combat-ownbuff: somebody else's removed instance leaves the card dark"
	run(scenario, "camelot", "withheld", function(ns, ctx)
		ctx.worn[FIRE] = fire(7, Mock.now + 600)
		ns.Moments:Refresh()
		pull(ns)
		ctx.hidden = true
		ctx.unit({ removedAuraInstanceIDs = { 99, 100 } })
		settle()
		if ctx.state() ~= "dark" then fail(scenario, "another aura's removal lit the card") end
		release(ns)
	end)
end

do
	local scenario = "combat-ownbuff: a recast by its plain id goes dark and the new instance is adopted"
	run(scenario, "camelot", "withheld", function(ns, ctx)
		pull(ns)
		if ctx.state() ~= "lit" then fail(scenario, "not lit with the buff missing at the pull") return end
		ctx.worn[FIRE] = nil
		ctx.hidden = true
		-- The record has no length yet: a recast alone cannot say when it ends, so it is dark, not lit.
		ctx.slot.own.duration = 600
		Mock.deliver(ns.Moments:Frame(), "UNIT_SPELLCAST_SUCCEEDED", "player", "cast", FIRE)
		settle()
		if ctx.state() ~= "dark" then fail(scenario, "still lit after Inner Fire was cast again: " .. tostring(ctx.slot.why)) end
		ctx.unit({ addedAuras = { { spellId = FIRE, auraInstanceID = 8 } } })
		ctx.unit({ removedAuraInstanceIDs = { 8 } })
		settle()
		if ctx.state() ~= "lit" then fail(scenario, "the adopted instance's removal did not light it: " .. tostring(ctx.slot.why)) end
		release(ns)
	end)
end

do
	local scenario = "combat-ownbuff: a rank the game calls NeverSecret is read plainly on Forever"
	run(scenario, "camelot", nil, function(ns, ctx)
		local found
		for _, line in ipairs(ns.MomentLines()) do
			if line:find("own buff route: never secret", 1, true) then found = true end
		end
		if not found then fail(scenario, "the debug lines do not name the plain route") end
		ctx.worn[FIRE] = fire(7, Mock.now + 600)
		pull(ns)
		if ctx.state() ~= "dark" then fail(scenario, "lit with the buff up") end
		ctx.worn[FIRE] = nil
		ctx.unit({})
		settle()
		if ctx.state() ~= "lit" then fail(scenario, "dark with the buff plainly gone") end
		release(ns)
	end)
end

do
	local scenario = "combat-ownbuff: a nil read while the game may be hiding the aura stays dark"
	run(scenario, "camelot", nil, function(ns, ctx)
		ctx.hidden = true
		pull(ns)
		if ctx.state() ~= "dark" then fail(scenario, "an empty read the game may be hiding lit the card") end
		release(ns)
	end)
end

do
	local scenario = "combat-ownbuff: the card's switch is placed in its own section of the Combat page"
	Mock.reset()
	Mock.class = "PRIEST"
	Mock.knownSpells = { [FIRE] = true }
	local ns = Mock.flavour ~= "mainline" and load(scenario) -- no such card in retail's set
	if ns then
		drive(scenario, ns)
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		local option = H.findOption(ns.optionsTable, "momentOwn_innerfire")
		if not option then
			fail(scenario, "no switch for Inner Fire's card")
		elseif ns.WindowUI.PageOf("appearance.momentOwn_innerfire") ~= "combat" then
			fail(scenario, "the switch is not on the Combat page")
		end
		local count = 0
		for _, section in ipairs(ns.WindowLayout.pages.combat.sections) do
			for _, path in ipairs(section.items[#section.items] and type(section.items[#section.items]) == "table" and section.items[#section.items].ids or {}) do
				if path == "appearance.momentOwn_innerfire" then
					count = count + 1
					if section.key ~= "combat.tiles" then fail(scenario, "placed in " .. tostring(section.key)) end
				end
			end
		end
		if count ~= 1 then fail(scenario, "the switch is placed " .. count .. " times") end
	end
	Mock.reset()
end

-- Cast again while it is up, the buff keeps its instance: the game says so with
-- an update, before or after the cast. Its loss later is seen all the same.
do
	local scenario = "combat-ownbuff: a refresh in the fight keeps the instance, so its loss still lights the card"
	for _, order in ipairs({ "cast first", "update first" }) do
		run(scenario, "camelot", "withheld", function(ns, ctx)
			ctx.worn[FIRE] = fire(7, Mock.now + 600)
			ns.Moments:Refresh()
			pull(ns)
			ctx.hidden = true
			local function cast() Mock.deliver(ns.Moments:Frame(), "UNIT_SPELLCAST_SUCCEEDED", "player", "cast", FIRE) end
			local function update() ctx.unit({ updatedAuraInstanceIDs = { 3, 7 } }) end
			if order == "cast first" then cast() update() else update() cast() end
			settle()
			if ctx.state() ~= "dark" then fail(scenario, order .. ": lit with the buff just refreshed") end
			Mock.advance(20)
			ctx.unit({ removedAuraInstanceIDs = { 7 } })
			settle()
			if ctx.state() ~= "lit" then fail(scenario, order .. ": dark after it was taken off: " .. tostring(ctx.slot.why)) end
			release(ns)
		end)
	end
end

-- A recast that replaces the aura: the old instance leaves and a new one comes,
-- its spell withheld. That is no loss, whichever event comes first.
do
	local scenario = "combat-ownbuff: a recast that replaces the aura is no loss"
	run(scenario, "camelot", "withheld", function(ns, ctx)
		ctx.worn[FIRE] = fire(7, Mock.now + 600)
		ns.Moments:Refresh()
		pull(ns)
		ctx.hidden = true
		-- A charge spent the moment before, which the game reports as an update too.
		ctx.unit({ updatedAuraInstanceIDs = { 7 } })
		Mock.deliver(ns.Moments:Frame(), "UNIT_SPELLCAST_SUCCEEDED", "player", "cast", FIRE)
		ctx.unit({ removedAuraInstanceIDs = { 7 }, addedAuras = { { spellId = Mock.SECRET, auraInstanceID = 9 } } })
		settle()
		if ctx.state() ~= "dark" then fail(scenario, "lit with the buff just cast again: " .. tostring(ctx.slot.why)) end
		Mock.advance(20)
		ctx.unit({ removedAuraInstanceIDs = { 9 } })
		settle()
		if ctx.state() ~= "lit" then fail(scenario, "dark after the new one was taken off: " .. tostring(ctx.slot.why)) end
		release(ns)
	end)
end
