-- Whether a fight card's need is really there (Modules/Combat/MomentsSense.lua): a defence
-- already on you, a Slow Fall that went to a friend, a stun the game is slow to say, a
-- pet's own spell, a ward with nobody targeted, a friend out of reach or already covered,
-- your own limit for Life Tap, and Cold Snap while Ice Block still holds.
--
-- Every scenario name starts with "card-needs: ".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local GLOBALS = { "UnitExists", "UnitCanAttack", "UnitCanAssist", "UnitIsDeadOrGhost", "UnitIsConnected", "UnitIsUnit", "UnitGUID",
	"UnitName", "UnitInRange", "UnitCastingInfo", "UnitChannelInfo", "UnitPower", "UnitPowerMax", "UnitPowerType", "UnitHealth",
	"UnitHealthMax", "UnitHealthPercent", "UnitPowerPercent", "C_Spell", "C_SpellBook", "C_CurveUtil", "C_UnitAuras", "C_Secrets",
	"Enum", "C_LossOfControl", "HasFullControl", "IsFalling", "GetNumGroupMembers", "IsInRaid", "PlaySound" }

local function CurveAt(curve, x)
	local points = curve.points
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		if x <= b[1] then return a[2] + (b[2] - a[2]) * (x - a[1]) / math.max(b[1] - a[1], 1e-9) end
	end
	return points[#points][2]
end

-- A character of `o.class` who knows `o.known`, with the cards of `o.on` switched on. The
-- world is `w`: hp, mp, target (a unit's name in w.people, or "foe"), people[token] =
-- { hp, near }, worn[token] = { [spell] = true }, cd[spell] = { start, length }, casting,
-- falling, loss, full, lock. o.hidden: health, mana and auras are kept from the addon.
-- o.box: the client has the game's aura display. o.book(id, bank): the spell books.
local function run(scenario, o, body)
	Mock.reset()
	Mock.setFlavour(o.flavour or "camelot")
	Mock.class = o.class
	Mock.knownSpells = {}
	if not o.book then for _, id in ipairs(o.known) do Mock.knownSpells[id] = true end end
	Mock.secureActions = true
	Mock.auraContainer = o.box or nil
	local ns = load(scenario)
	if not ns then return end
	drive(scenario, ns)
	local saved = {}
	for _, name in ipairs(GLOBALS) do saved[name] = rawget(_G, name) end
	local number = Mock.secretOf("number")
	local w = { hp = 100, mp = 100, people = {}, worn = {}, cd = {}, loss = {}, walks = 0 }
	local ok, err = pcall(function()
		local function person(unit) return w.people[unit == "target" and w.target or unit] end
		rawset(_G, "UnitExists", function(unit) return unit == "player" or unit == "target" and w.target ~= nil or person(unit) ~= nil end)
		rawset(_G, "UnitCanAttack", function(_, unit) return unit == "target" and w.target == "foe" end)
		rawset(_G, "UnitCanAssist", function(_, unit) return person(unit) ~= nil end)
		rawset(_G, "UnitIsDeadOrGhost", function(unit) return unit == "target" and w.slain == true end)
		rawset(_G, "UnitIsConnected", function() return true end)
		rawset(_G, "UnitIsUnit", function(a, b) return a == b end)
		rawset(_G, "UnitGUID", function(unit)
			if unit == "target" then unit = w.target or "nobody" end
			return "Player-1-" .. unit
		end)
		rawset(_G, "UnitName", function(unit)
			if unit == "player" then return "Me" end
			return person(unit) and person(unit).name or nil
		end)
		rawset(_G, "UnitInRange", function(unit)
			w.walks = w.walks + 1
			return not (person(unit) and person(unit).far), true
		end)
		rawset(_G, "UnitCastingInfo", function(unit)
			if unit == "target" and w.casting then return "Bolt", "", 0, 0, 2000, false, "cast", false, 133 end
		end)
		rawset(_G, "UnitChannelInfo", function() return nil end)
		rawset(_G, "UnitHealth", function(unit)
			if o.hidden then return number end
			return person(unit) and person(unit).hp or w.hp
		end)
		rawset(_G, "UnitHealthMax", function() return o.hidden and number or 100 end)
		rawset(_G, "UnitPower", function() return o.hidden and number or w.mp end)
		rawset(_G, "UnitPowerMax", function() return o.hidden and number or 100 end)
		rawset(_G, "UnitPowerType", function() return 0 end)
		rawset(_G, "UnitHealthPercent", nil)
		rawset(_G, "UnitPowerPercent", nil)
		if o.hidden then
			rawset(_G, "Enum", setmetatable({ LuaCurveType = { Linear = 1 } }, { __index = saved.Enum }))
			rawset(_G, "C_CurveUtil", { CreateCurve = function()
				local curve = { points = {} }
				function curve:SetType() end
				function curve:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
				return curve
			end })
			rawset(_G, "UnitHealthPercent", function(_, _, curve)
				if not curve then return w.hp / 100 end
				w.answer = CurveAt(curve, w.hp / 100)
				return number
			end)
		end
		rawset(_G, "IsFalling", function() return w.falling == true end)
		rawset(_G, "GetNumGroupMembers", function() return w.group or 0 end)
		rawset(_G, "IsInRaid", function() return false end)
		rawset(_G, "PlaySound", function() end)
		rawset(_G, "C_LossOfControl", {
			GetActiveLossOfControlDataCount = function() return #w.loss end,
			GetActiveLossOfControlData = function(i) return w.loss[i] and { locType = w.loss[i] } or nil end,
		})
		rawset(_G, "HasFullControl", function() return w.full ~= false end)
		rawset(_G, "C_Spell", setmetatable({
			GetSpellCooldown = function(id)
				local at = w.cd[id]
				local on = at ~= nil and at[1] + at[2] > Mock.now
				return { isActive = on, startTime = on and at[1] or 0, duration = on and at[2] or 0 }
			end,
			IsSpellUsable = function() return true, false end,
			IsSpellInRange = function() return true end,
			GetSpellLossOfControlCooldownInfo = function() return w.lock ~= nil and { isActive = w.lock } or nil end,
		}, { __index = saved.C_Spell }))
		if o.book then
			rawset(_G, "C_SpellBook", { IsSpellKnown = o.book, IsSpellInSpellBook = o.book })
		end
		rawset(_G, "C_UnitAuras", setmetatable({
			GetUnitAuraBySpellID = function(unit, id)
				w.reads = (w.reads or 0) + 1
				if o.hidden then return nil end
				local on = w.worn[unit == "target" and w.target or unit]
				return on and on[id] and { spellId = id } or nil
			end,
			GetPlayerAuraBySpellID = function() return nil end,
		}, { __index = saved.C_UnitAuras }))
		rawset(_G, "C_Secrets", setmetatable({
			ShouldSpellAuraBeSecret = function() return o.hidden == true end,
			GetSpellAuraSecrecy = function() return 1 end,
			HasSecretRestrictions = function() return o.hidden == true end,
		}, { __index = saved.C_Secrets }))
		local named = ns.SpellNameFor
		ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		ns.SpellNameFor = named
		for _, key in ipairs(o.on) do
			if not ns.Moments.Has(key) then fail(scenario, "SKIPPED -- " .. key .. " is not learned") return end
			ns.db.profile.moments[key] = true
		end
		ns.Moments:Refresh()
		w.slot = function(key) return ns.Moments:Slot(ns.caps.moments.byKey[key].row.slot) end
		for _, key in ipairs(o.on) do
			local inner = w.slot(key).inner
			local set = inner.SetAlpha
			-- A hidden number painted: what the game would make of it.
			inner.SetAlpha = function(self, alpha) return set(self, issecretvalue(alpha) and w.answer or alpha) end
		end
		w.look = function(seconds) Mock.runTimers(seconds or 0.3) end
		w.event = function(...) return Mock.deliver(ns.Moments:Frame(), ...) end
		w.cast = function(id, name, seconds)
			w.serial = (w.serial or 0) + 1
			if seconds then w.cd[id] = { Mock.now, seconds } end
			if name then w.event("UNIT_SPELLCAST_SENT", "player", name, "cast" .. w.serial, id) end
			w.event("UNIT_SPELLCAST_SUCCEEDED", "player", "cast" .. w.serial, id)
		end
		w.pull = function()
			Mock.eventSink = ns.addon
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_DISABLED()
			Mock.inCombat = true
			-- The state driver's own work.
			for _, key in ipairs(o.on) do w.slot(key).button._shown = true end
			if Mock.auraBoxes then Mock.auraSweep() end
			Mock.frameEvent("PLAYER_REGEN_DISABLED")
			w.look()
		end
		w.is = function(key, want, when)
			local slot = w.slot(key)
			if slot.state ~= want then
				fail(scenario, ("%s: %s is %s (%s), not %s"):format(when, key, slot.state, tostring(slot.why), want))
			end
		end
		body(ns, w)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	Mock.inCombat = false
	for _, name in ipairs(GLOBALS) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

---------------------------------------------------------------------------
-- a defence already on you
---------------------------------------------------------------------------

local SHIELD = "combat-self_defense-mana-shield"
do
	local scenario = "card-needs: Mana Shield up is the game's calm tile, and broken the bare card"
	run(scenario, { class = "MAGE", known = { 1463 }, on = { SHIELD }, hidden = true, box = true }, function(ns, w)
		local slot = w.slot(SHIELD)
		if not (slot.tiled and slot.tile and slot.tile.holder:GetParent() == slot.inner) then
			fail(scenario, "no tile of the game's on the painted part of the card") return
		end
		local function wear(id)
			Mock.hiddenBuffs = { player = id and { { spellId = id } } or {} }
			Mock.auraEvent("player")
		end
		local function seen()
			if slot.face:GetAlpha() == 0 or slot.inner:GetAlpha() == 0 then return "nothing" end
			if slot.inner:GetAlpha() < 1 or slot.face:GetAlpha() < 1 then return "half a card" end
			return Mock.auraShows(slot.tile.box) and "calm" or "lit"
		end
		local function sees(want, when)
			w.look()
			if seen() ~= want then fail(scenario, ("%s: %s, not %s (%s)"):format(when, seen(), want, tostring(slot.why))) end
		end
		w.pull()
		sees("nothing", "healthy, no shield")
		for _, id in ipairs(slot.row.ranks) do
			wear(id)
			w.hp = 100
			sees("nothing", "healthy, shield " .. id .. " up")
			w.hp = 10
			sees("calm", "low, shield " .. id .. " up")
		end
		wear(nil)
		sees("lit", "low, the shield broken")
		-- Half faded, a lit card would be seen through the tile.
		w.hp = 21
		sees("nothing", "a point over the line")
		w.hp = 10
		w.reads = 0
		w.cast(1463)
		w.look(0.5)
		if seen() ~= "nothing" then fail(scenario, "half a second after the cast the card asks for it again") end
		w.look(0.8)
		if seen() ~= "lit" then fail(scenario, "1.3 s after a cast that took nothing the card is " .. seen() .. ": " .. tostring(slot.why)) end
		if w.reads > 0 then fail(scenario, "auras the client hides are read " .. w.reads .. " times") end
		if slot.ring:IsShown() then fail(scenario, "a ring round what may not be there") end
	end)
	-- Refused, or a defence never still up when it is ready again: the clock, as before.
	run(scenario, { class = "MAGE", known = { 1463 }, on = { SHIELD }, hidden = true }, function(ns, w)
		local slot = w.slot(SHIELD)
		if slot.tiled or slot.tile then fail(scenario, "a tile was made of nothing") end
		if not table.concat(ns.MomentLines(), "\n"):find("held for a while after your own cast", 1, true) then
			fail(scenario, "the check-up does not say the display was refused")
		end
		w.hp = 10
		w.pull()
		w.cast(1463)
		w.look(20)
		w.is(SHIELD, "dark", "refused, 20 s after a cast")
		w.look(11)
		w.is(SHIELD, "game", "refused, 31 s after a cast")
	end)
	local WALL = "combat-self_defense-shield-wall"
	run(scenario, { class = "WARRIOR", known = { 871 }, on = { WALL }, hidden = true, box = true }, function(_, w)
		if w.slot(WALL).tiled then fail(scenario, "Shield Wall, long over when it is ready again, has a tile") end
	end)
	-- Read plainly, there is nothing for the game to show.
	run(scenario, { flavour = "vanilla", class = "MAGE", known = { 1463 }, on = { SHIELD }, box = true }, function(_, w)
		if w.slot(SHIELD).tiled then fail(scenario, "Classic Era has a tile") end
		w.hp, w.worn.player = 10, { [1463] = true }
		w.pull()
		w.is(SHIELD, "dark", "Classic Era, the shield up")
		w.worn.player = nil
		w.event("UNIT_AURA", "player", {})
		w.look()
		w.is(SHIELD, "lit", "Classic Era, the shield broken")
	end)
end

---------------------------------------------------------------------------
-- Slow Fall
---------------------------------------------------------------------------

do
	local scenario = "card-needs: Slow Fall given to a friend leaves your own Falling card alone"
	for _, flavour in ipairs({ "vanilla", "camelot" }) do
		run(scenario, { flavour = flavour, class = "MAGE", known = { 130 }, on = { "slowfall" }, hidden = flavour == "camelot" }, function(ns, w)
			local watch = ns.Moments:Watch()
			local function fall(seconds)
				w.falling = true
				w.event("PLAYER_STARTED_MOVING")
				for _ = 1, seconds * 5 do
					Mock.advance(0.2)
					if watch:IsShown() then watch.scripts.OnUpdate(watch, 0.2) end
				end
			end
			local function land()
				w.falling = false
				Mock.advance(0.2)
				watch.scripts.OnUpdate(watch, 0.2)
			end
			w.people.party1 = { name = "Anna", hp = 100 }
			w.target = "party1"
			w.cast(130, "Anna")
			fall(1.4)
			w.is("slowfall", "lit", flavour .. ", cast on Anna, then a fall")
			land()
			-- Sent with no name: whoever is targeted.
			w.cast(130)
			fall(1.4)
			w.is("slowfall", "lit", flavour .. ", cast on the friend targeted, unnamed")
			land()
			w.cast(130, "Me")
			fall(5)
			w.is("slowfall", "dark", flavour .. ", cast on yourself")
			fall(26)
			w.is("slowfall", "lit", flavour .. ", half a minute on")
			land()
			w.target = nil
			w.cast(130)
			fall(2)
			w.is("slowfall", "dark", flavour .. ", cast with nobody targeted")
			land()
			Mock.advance(31)
			if flavour == "vanilla" then
				w.worn.player = { [130] = true }
				fall(2)
				w.is("slowfall", "dark", "a friend's Slow Fall on you")
			end
		end)
	end
end

---------------------------------------------------------------------------
-- Blink
---------------------------------------------------------------------------

do
	local scenario = "card-needs: Blink looks again while the game has not said what took your control"
	local function stunned(body)
		run(scenario, { class = "MAGE", known = { 1953 }, on = { "blink" } }, function(ns, w)
			w.pull()
			w.look(1)
			local looks, read = 0, ns.BreakFree.ReadLoss
			ns.BreakFree.ReadLoss = function(...) looks = looks + 1 return read(...) end
			w.looks = function(seconds) looks = 0 w.look(seconds) return looks end
			body(w)
			ns.BreakFree.ReadLoss = read
		end)
	end
	for _, kinds in ipairs({ { Mock.secretOf("string") }, {} }) do
		stunned(function(w)
			local how = #kinds > 0 and "a hidden kind" or "no kind yet"
			w.loss, w.lock = kinds, false
			w.event("LOSS_OF_CONTROL_ADDED", "player")
			w.is("blink", "dark", how .. ", control still read as yours")
			w.look(0.3)
			w.full = false
			w.look(0.3)
			w.is("blink", "lit", how .. ", control gone 0.3 s after the event")
			w.full = true
			w.loss = {}
			w.event("PLAYER_CONTROL_GAINED")
			w.is("blink", "dark", how .. ", control back")
			w.look(0.5)
			if w.looks(2) > 0 then fail(scenario, how .. ": control is back and the look goes on") end
		end)
		stunned(function(w)
			w.loss, w.lock = kinds, false
			w.event("LOSS_OF_CONTROL_ADDED", "player")
			w.look(#kinds > 0 and 9 or 0.9)
			w.is("blink", "dark", "in control all along")
			w.look(2)
			if w.looks(2) > 0 then fail(scenario, "in control all along, and the look never ends") end
		end)
	end
	stunned(function(w)
		if w.looks(2) > 0 then fail(scenario, "nothing on you, and Blink is looked at again and again") end
	end)
end

---------------------------------------------------------------------------
-- Spell Lock
---------------------------------------------------------------------------

do
	local scenario = "card-needs: the pet's Spell Lock leaves your own cast alone"
	local LOCK = "combat-interrupt-spell-lock"
	for _, case in ipairs({ { "tbc", 19647, 1, false }, { "camelot", 19647, 1, false }, { "mists", 132409, 0, true } }) do
		local flavour, spell, bank, stops = unpack(case)
		run(scenario, { flavour = flavour, class = "WARLOCK", known = {}, on = { LOCK },
			book = function(id, asked) return id == spell and asked == bank end }, function(_, w)
			local macro = tostring(w.slot(LOCK).armedMacro)
			if (macro:find("/stopcasting", 1, true) ~= nil) ~= stops or not macro:find("/cast Spell " .. spell, 1, true) then
				fail(scenario, flavour .. ": |" .. macro .. "|")
			end
		end)
	end
	-- The older call may answer for a pet's spell too: its own book is asked all the same.
	run(scenario, { flavour = "tbc", class = "WARLOCK", known = {}, on = { LOCK }, book = function(id, asked)
		if asked == 1 then Mock.knownSpells[19647] = true end
		return id == 19647 and asked == 1
	end }, function(ns, w)
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		ns.Moments:Refresh()
		if tostring(w.slot(LOCK).armedMacro):find("/stopcasting", 1, true) then fail(scenario, "known to both calls, it stops your cast") end
	end)
	run(scenario, { class = "MAGE", known = { 2139 }, on = { "counterspell" } }, function(_, w)
		if not tostring(w.slot("counterspell").armedMacro):find("/stopcasting", 1, true) then fail(scenario, "Counterspell waits for your cast") end
	end)
end

---------------------------------------------------------------------------
-- the mage's wards
---------------------------------------------------------------------------

do
	local scenario = "card-needs: a ward lights for the hit whoever is targeted, and a friend's cast lights none"
	for _, flavour in ipairs({ "vanilla", "tbc", "camelot" }) do
		run(scenario, { flavour = flavour, class = "MAGE", known = { 543, 6143 }, on = { "fireward" } }, function(_, w)
			w.pull()
			w.event("UNIT_COMBAT", "player", "WOUND", "", flavour == "camelot" and Mock.secretOf("number") or 100, 4)
			w.look()
			w.is("fireward", "lit", "a fire hit with nobody targeted")
			w.target = "foe"
			w.event("PLAYER_TARGET_CHANGED")
			w.slain = true
			w.look(5)
			w.is("fireward", "lit", "five seconds on, the target dead")
			w.look(6)
			w.is("fireward", "dark", "eleven seconds on")
			w.casting = true
			w.look()
			w.event("UNIT_SPELLCAST_START", "target")
			w.is("fireward", "dark", "a dead target's cast")
			w.slain = false
			w.people.party1 = { name = "Anna", hp = 100 }
			w.target = "party1"
			w.event("PLAYER_TARGET_CHANGED")
			w.event("UNIT_SPELLCAST_START", "target")
			w.is("fireward", "dark", "a friend's cast, an old hit")
			w.target = "foe"
			if not w.event("PLAYER_TARGET_CHANGED") then fail(scenario, "a new target is not heard") end
			w.is("fireward", "lit", "an enemy already casting, an old hit")
		end)
	end
end

---------------------------------------------------------------------------
-- a friend out of reach, or covered already
---------------------------------------------------------------------------

do
	local scenario = "card-needs: a group heal is not asked for by somebody out of reach, until they walk in"
	local HEAL = "combat-party_heal-prayer-of-healing"
	run(scenario, { flavour = "vanilla", class = "PRIEST", known = { 596 }, on = { HEAL } }, function(ns, w)
		w.group = 3
		w.people.party1 = { name = "Anna", hp = 100, far = true }
		w.people.party2 = { name = "Bo", hp = 100 }
		w.pull()
		w.look(1)
		local function looks()
			local count, own = 0, ns.Sense.partylowhealth
			ns.Sense.partylowhealth = function(...) count = count + 1 return own(...) end
			w.look(2)
			ns.Sense.partylowhealth = own
			return count
		end
		if looks() > 0 then fail(scenario, "nobody is low, and the group is walked again and again") end
		if w.walks > 0 then fail(scenario, "somebody well is measured") end
		w.people.party1.hp = 10
		w.event("UNIT_HEALTH", "party1")
		w.look()
		w.is(HEAL, "dark", "Anna low, out of reach")
		w.people.party1.far = nil
		w.look(0.3)
		w.is(HEAL, "lit", "Anna walked in")
		w.people.party1.far, w.people.party2.hp = true, 10
		w.look()
		w.is(HEAL, "lit", "Bo low and near, Anna low and far")
		w.people.party1.hp, w.people.party2.hp = 100, 100
		w.look()
		-- You are never out of your own reach, whatever the game answers.
		w.hp, w.people.player = 10, { hp = 10, far = true }
		w.event("UNIT_HEALTH", "player")
		w.look()
		w.is(HEAL, "lit", "you are low yourself")
	end)
end

do
	local scenario = "card-needs: Earth Shield is not asked for by somebody who has it"
	local EARTH = "combat-target_heal-earth-shield"
	local function shaman(flavour, body)
		run(scenario, { flavour = flavour, class = "SHAMAN", known = { 408514 }, on = { EARTH }, hidden = flavour == "camelot" }, function(_, w)
			w.people.party1, w.people.party2 = { name = "Anna", hp = 10 }, { name = "Bo", hp = 10 }
			w.hp, w.target = 10, "party1"
			w.pull()
			body(w)
		end)
	end
	shaman("vanilla", function(w)
		w.is(EARTH, "lit", "Anna low, with none")
		w.worn.party1 = { [408514] = true }
		if not w.event("UNIT_AURA", "target", {}) then fail(scenario, "your target's auras are not heard") end
		w.look()
		w.is(EARTH, "dark", "Anna has it")
		w.worn.party1 = nil
		w.event("UNIT_AURA", "target", {})
		w.look()
		w.is(EARTH, "lit", "hers is used up")
		w.cast(408514, "Anna")
		w.look(0.2)
		w.is(EARTH, "dark", "just cast, not landed yet")
		w.look(1.2)
		w.is(EARTH, "lit", "it never landed")
	end)
	shaman("camelot", function(w)
		w.is(EARTH, "game", "Anna, her health and auras hidden")
		w.cast(408514, "Anna")
		w.look()
		w.is(EARTH, "dark", "just cast on Anna")
		w.target = "party2"
		w.event("PLAYER_TARGET_CHANGED")
		w.is(EARTH, "game", "Bo has none of yours")
		w.target = "party1"
		w.event("PLAYER_TARGET_CHANGED")
		w.look(20)
		w.is(EARTH, "dark", "Anna, twenty seconds after your cast")
		w.look(11)
		w.is(EARTH, "game", "Anna, half a minute after")
	end)
end

---------------------------------------------------------------------------
-- Life Tap and Cold Snap
---------------------------------------------------------------------------

do
	local scenario = "card-needs: Life Tap keeps to its own health limit, with a little slack while lit"
	local TAP = "combat-self_resource-life-tap"
	run(scenario, { flavour = "mists", class = "WARLOCK", known = { 1454 }, on = { TAP } }, function(ns, w)
		ns.db.profile.moments.healthBy = { [TAP] = 60 }
		w.mp, w.hp = 10, 30
		w.pull()
		for _, case in ipairs({ { 30, "dark" }, { 59, "dark" }, { 65, "lit" }, { 58, "lit" }, { 56, "dark" }, { 58, "dark" }, { 60, "lit" } }) do
			w.hp = case[1]
			w.event("UNIT_HEALTH", "player")
			w.look()
			w.is(TAP, case[2], "its limit at 60, health at " .. case[1] .. "%")
		end
	end)
end

do
	local scenario = "card-needs: Cold Snap waits for the Ice Block you are in to end"
	for _, on in ipairs({ { "iceblock", "coldsnap" }, { "coldsnap" } }) do
		for _, hidden in ipairs({ false, true }) do
			local how = (#on > 1 and "both cards" or "Cold Snap alone") .. (hidden and ", auras hidden: " or ": ")
			run(scenario, { class = "MAGE", known = { 11958, 12472 }, on = on, hidden = hidden }, function(_, w)
				local up = hidden and "game" or "lit"
				w.hp = 10
				w.pull()
				w.is("coldsnap", "dark", how .. "Ice Block ready")
				w.worn.player = { [11958] = true }
				w.cast(11958, "Me", 300)
				w.look()
				w.is("coldsnap", "dark", how .. "in the block")
				w.look(9)
				w.is("coldsnap", "dark", how .. "nine seconds in")
				w.worn.player = nil
				w.look(0.8)
				w.look(0.3)
				w.is("coldsnap", up, how .. "the block over")
			end)
		end
	end
	-- Read plainly, a block left early is over there and then.
	run(scenario, { flavour = "vanilla", class = "MAGE", known = { 11958, 12472 }, on = { "coldsnap" } }, function(_, w)
		w.hp, w.worn.player = 10, { [11958] = true }
		w.pull()
		w.cast(11958, "Me", 300)
		w.look(3)
		w.is("coldsnap", "dark", "three seconds in")
		w.worn.player = nil
		w.look(0.3)
		w.is("coldsnap", "lit", "clicked off after three seconds")
	end)
end
