-- When a fight card lights, goes and is heard (Modules/Combat/MomentsSense.lua and Route in
-- Moments.lua): a cast nobody can stop where the flag is hidden, the sound of a more urgent
-- card, a spell a stun or a silence shuts out, and the slope of a hidden bar at its line.
--
-- Every scenario name starts with "card-timing: ".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local GLOBALS = { "UnitExists", "UnitCanAttack", "UnitIsDeadOrGhost", "UnitCastingInfo", "UnitChannelInfo", "UnitIsPlayer",
	"UnitPower", "UnitPowerMax", "UnitPowerType", "UnitHealth", "UnitHealthMax", "UnitHealthPercent", "C_Spell", "C_CurveUtil",
	"Enum", "PlaySound", "C_LossOfControl", "HasFullControl", "C_Item", "GetItemCount", "IsFalling", "C_UnitAuras" }

-- A character with the cards of `o.on` switched on and an enemy as target; the world is
-- `w`: hp, mp, casting, flag, name, id, lock.
local function run(scenario, o, body)
	Mock.reset()
	Mock.setFlavour(o.flavour or "camelot")
	Mock.class = o.class
	Mock.knownSpells = {}
	for _, id in ipairs(o.known) do Mock.knownSpells[id] = true end
	Mock.secureActions = true
	local ns = load(scenario)
	if not ns then return end
	drive(scenario, ns)
	local saved = {}
	for _, name in ipairs(GLOBALS) do saved[name] = rawget(_G, name) end
	local w = { hp = 100, mp = 100, casting = false, flag = false, name = "Bolt", sounds = 0, asked = {} }
	local ok, err = pcall(function()
		rawset(_G, "UnitExists", function(unit) return unit == "player" or unit == "target" end)
		rawset(_G, "UnitCanAttack", function() return true end)
		rawset(_G, "UnitIsDeadOrGhost", function() return false end)
		rawset(_G, "UnitIsPlayer", function(unit) return unit == "player" end)
		rawset(_G, "UnitCastingInfo", function(unit)
			if unit == "target" and w.casting then return w.name, "", 0, 0, 2000, false, nil, w.flag, w.id end
		end)
		rawset(_G, "UnitChannelInfo", function() return nil end)
		rawset(_G, "UnitHealth", function() return w.hp end)
		rawset(_G, "UnitHealthMax", function() return 100 end)
		rawset(_G, "UnitPower", function() return w.mp end)
		rawset(_G, "UnitPowerMax", function() return 100 end)
		rawset(_G, "UnitPowerType", function() return 0 end)
		rawset(_G, "PlaySound", function() w.sounds = w.sounds + 1 end)
		rawset(_G, "C_LossOfControl", { GetActiveLossOfControlDataCount = function() return 0 end })
		rawset(_G, "C_Spell", setmetatable({
			GetSpellCooldown = function() return { isActive = false, startTime = 0, duration = 0 } end,
			IsSpellUsable = function() return true, false end,
			IsSpellInRange = function() return true end,
			GetSpellLossOfControlCooldownInfo = function() return { isActive = w.lock == true } end,
		}, { __index = saved.C_Spell }))
		local named = ns.SpellNameFor
		ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		ns.SpellNameFor = named
		ns.db.profile.moments.alertSound = true
		for _, key in ipairs(o.on) do
			if not ns.Moments.Has(key) then fail(scenario, "SKIPPED -- " .. key .. " is not learned") return end
			ns.db.profile.moments[key] = true
		end
		ns.Moments:Refresh()
		w.slot = function(key) return ns.Moments:Slot(ns.caps.moments.byKey[key].row.slot) end
		for _, key in ipairs(o.on) do
			local slot = w.slot(key)
			slot.rings = 0
			slot.inner.SetAlphaFromBoolean = function(self, value, yes, no)
				if w.refuse then error("refused", 0) end
				w.asked[#w.asked + 1] = { value, yes, no }
				self:SetAlpha(1)
			end
			ns.Sense.Probe(slot.inner)
		end
		local ring = ns.MomentCard.Ring
		ns.MomentCard.Ring = function(slot) slot.rings = (slot.rings or 0) + 1 return ring(slot) end
		w.look = function(seconds) Mock.runTimers(seconds or 0.3) end
		w.event = function(...) return Mock.deliver(ns.Moments:Frame(), ...) end
		w.cast = function() w.casting = true w.event("UNIT_SPELLCAST_START", "target") end
		w.stop = function() w.casting = false w.event("UNIT_SPELLCAST_STOP", "target") end
		w.pull = function()
			Mock.eventSink = ns.addon
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_DISABLED()
			Mock.inCombat = true
			Mock.frameEvent("PLAYER_REGEN_DISABLED")
			w.look(2)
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

local PUMMEL = { class = "WARRIOR", known = { 6552 }, on = { "combat-interrupt-pummel" } }
local function pummel(flavour)
	return { flavour = flavour, class = PUMMEL.class, known = PUMMEL.known, on = PUMMEL.on }
end

for _, flavour in ipairs({ "camelot", "mainline" }) do
	local scenario = "card-timing: a hidden flag is handed to the game, which paints the interrupt away (" .. flavour .. ")"
	run(scenario, pummel(flavour), function(_, w)
		local slot = w.slot(PUMMEL.on[1])
		w.flag, w.name, w.id = Mock.secretOf("boolean"), Mock.secretOf("string"), Mock.secretOf("number")
		w.pull()
		w.cast()
		if slot.state ~= "game" then fail(scenario, "the card is " .. slot.state .. ": " .. tostring(slot.why)) return end
		local asked = w.asked[#w.asked]
		if not (asked and asked[1] == w.flag and asked[2] == 0 and asked[3] == 1) then
			fail(scenario, "the game was not asked to paint 0 for a cast nobody can stop")
		end
		if slot.cover:IsShown() then fail(scenario, "a click is swallowed") end
		w.look(2)
		if slot.rings ~= 0 then fail(scenario, "a card that may be nothing on the screen has a ring") end
		if w.sounds ~= 1 then fail(scenario, "one cast was heard " .. w.sounds .. " times") end
		-- Even where the stop was never heard: a new cast is a new need.
		w.cast()
		w.look(2)
		if w.sounds ~= 2 then fail(scenario, "the second cast was not heard once: " .. w.sounds) end
		w.stop()
		if slot.state ~= "dark" then fail(scenario, "the card outlives the cast") end
	end)
end

do
	local scenario = "card-timing: no flag, or one the game will not paint, leaves the interrupt lit"
	for _, case in ipairs({ "nil", "refused", "true" }) do
		run(scenario, pummel(), function(_, w)
			local slot = w.slot(PUMMEL.on[1])
			w.flag = case == "refused" and Mock.secretOf("boolean") or nil
			if case == "true" then w.flag = true end
			w.refuse = case == "refused"
			w.pull()
			w.cast()
			local want = case == "true" and "dark" or "lit"
			for _ = 1, 2 do
				if slot.state ~= want then fail(scenario, "flag " .. case .. ": the card is " .. slot.state .. ": " .. tostring(slot.why)) end
				w.look()
			end
			if want == "lit" and (slot.rings ~= 1 or slot.inner:GetAlpha() ~= 1) then fail(scenario, "flag " .. case .. ": it is not plainly lit") end
		end)
	end
end

do
	local scenario = "card-timing: a more urgent card is heard soon after another, a lesser one is not"
	local MAGE = { class = "MAGE", known = { 2139, 11958, 12051 }, on = { "counterspell", "iceblock", "evocation" } }
	run(scenario, MAGE, function(_, w)
		w.pull()
		w.mp = 10
		w.event("UNIT_POWER_UPDATE", "player", "MANA")
		w.look(0.2)
		if w.sounds ~= 1 then fail(scenario, "low mana was heard " .. w.sounds .. " times") end
		w.look(0.6)
		w.hp = 10
		w.event("UNIT_HEALTH", "player")
		w.look(0.2)
		if w.sounds ~= 2 then fail(scenario, "low health 0.8 s after low mana was not heard") end
		w.look(0.5)
		w.cast()
		if w.sounds ~= 3 then fail(scenario, "a cast half a second after that was not heard") end
	end)
	run(scenario, MAGE, function(_, w)
		w.pull()
		w.hp = 10
		w.event("UNIT_HEALTH", "player")
		w.look(0.2)
		w.look(0.6)
		w.mp = 10
		w.event("UNIT_POWER_UPDATE", "player", "MANA")
		w.look(0.2)
		if w.sounds ~= 1 then fail(scenario, "low health, then low mana 0.8 s later, were heard " .. w.sounds .. " times") end
	end)
end

do
	local scenario = "card-timing: a spell a stun or a silence shuts out is not asked for until it is over"
	run(scenario, { class = "MAGE", known = { 2139 }, on = { "counterspell" } }, function(ns, w)
		local slot = w.slot("counterspell")
		w.pull()
		w.cast()
		if slot.state ~= "lit" then fail(scenario, "SKIPPED -- no card for the cast: " .. tostring(slot.why)) return end
		w.lock = true
		if not w.event("LOSS_OF_CONTROL_ADDED", "player") then fail(scenario, "the loss of control is not heard with no Blink on") end
		if slot.state ~= "dark" then fail(scenario, "silenced, Counterspell is still asked for") end
		if not slot.cover:IsShown() then fail(scenario, "the dark card takes the click") end
		w.look(1)
		if slot.state ~= "dark" then fail(scenario, "Counterspell came back under the silence") end
		w.lock = false
		w.look(0.3)
		if slot.state ~= "lit" then fail(scenario, "the silence over, the cast still on, the card is " .. slot.state .. ": " .. tostring(slot.why)) end
		if ns.Sense.lockProven ~= false then fail(scenario, "Counterspell's lock proved Blink's") end
		if ns.Sense.locAt ~= nil then fail(scenario, "a loss of control is held for a Blink that is off") end
	end)
end

do
	-- A row with no cooldown to ask for was never asked about the lock.
	local scenario = "card-timing: your own buff, the Pack warning, Slow Fall and the mana gem are shut out by a stun too"
	local GEM, PACK = 5514, 13159
	for _, case in ipairs({
		{ key = "own_innerfire", class = "PRIEST", known = { 588 } },
		{ key = "packwarn", class = "HUNTER", known = { PACK, 13165 }, worn = PACK },
		{ key = "slowfall", class = "MAGE", known = { 130 }, falls = true },
		{ key = "managem", class = "MAGE", known = { 759 }, mp = 10 },
	}) do
		run(scenario, { flavour = "vanilla", class = case.class, known = case.known, on = {} }, function(ns, w)
			rawset(_G, "C_UnitAuras", { GetAuraDataByIndex = function() return nil end, GetUnitAuraBySpellID = function(_, id)
				if id == case.worn then return { spellId = id, auraInstanceID = 3, sourceUnit = "player", isFromPlayerOrPlayerPet = true } end
			end })
			rawset(_G, "C_Item", setmetatable({ GetItemCount = function(id) return id == GEM and 1 or 0 end,
				GetItemSpell = function(id) return "Gem", id == GEM and 5405 or nil end }, { __index = _G.C_Item }))
			rawset(_G, "GetItemCount", _G.C_Item.GetItemCount)
			rawset(_G, "IsFalling", function() return case.falls == true end)
			local locked = {}
			local lock = _G.C_Spell.GetSpellLossOfControlCooldownInfo
			_G.C_Spell.GetSpellLossOfControlCooldownInfo = function(id) locked[id] = true return lock(id) end
			w.mp = case.mp or 100
			ns.db.profile.moments[case.key] = true
			ns.Moments:Refresh()
			local entry = ns.caps.moments and ns.caps.moments.byKey[case.key]
			local slot = entry and ns.Moments:Slot(entry.row.slot)
			if not slot then fail(scenario, "SKIPPED -- no card for " .. case.key) return end
			w.pull()
			w.look(2)
			-- The watch of a fall asks by its own clock.
			for _ = 1, case.falls and 7 or 0 do
				Mock.advance(0.2)
				ns.Moments:Watch().scripts.OnUpdate(ns.Moments:Watch(), 0.2)
			end
			if slot.state ~= "lit" then fail(scenario, "SKIPPED -- " .. case.key .. " is " .. slot.state .. ": " .. tostring(slot.why)) return end
			w.lock = true
			if not w.event("LOSS_OF_CONTROL_ADDED", "player") then fail(scenario, case.key .. ": the loss of control is not heard") end
			if slot.state ~= "dark" or slot.why ~= "you cannot cast it now" then
				fail(scenario, case.key .. " is asked for under a stun: " .. slot.state .. ", " .. tostring(slot.why))
			end
			w.look(1)
			if slot.state ~= "dark" then fail(scenario, case.key .. " came back under the stun") end
			w.lock = false
			w.look(0.3)
			if slot.state ~= "lit" then fail(scenario, case.key .. ", the stun over, is " .. slot.state .. ": " .. tostring(slot.why)) end
			if case.key == "managem" and not locked[5405] then fail(scenario, "the lock was asked of another spell than the gem's") end
		end)
	end
end

do
	local scenario = "card-timing: a hidden bar is painted whole at its line and fades over four points"
	local function at(curve, x)
		local points = curve.points
		for i = 2, #points do
			local a, b = points[i - 1], points[i]
			if x <= b[1] then return a[2] + (b[2] - a[2]) * (x - a[1]) / math.max(b[1] - a[1], 1e-9) end
		end
		return points[#points][2]
	end
	run(scenario, { class = "MAGE", known = { 11958 }, on = { "iceblock" } }, function(ns, w)
		local slot = w.slot("iceblock")
		rawset(_G, "Enum", setmetatable({ LuaCurveType = { Linear = 1 } }, { __index = _G.Enum }))
		rawset(_G, "C_CurveUtil", { CreateCurve = function()
			local curve = { points = {} }
			function curve:SetType() end
			function curve:AddPoint(x, y)
				local last = self.points[#self.points]
				if last and x < last[1] or x > ns.Sense.scale then fail(scenario, "a point out of its place: " .. x) end
				self.points[#self.points + 1] = { x, y }
			end
			return curve
		end })
		local used
		rawset(_G, "UnitHealthPercent", function(_, _, curve) used = curve return Mock.secretOf("number") end)
		w.hp = Mock.secretOf("number")
		ns.Sense.Probe(slot.inner)
		for _, scale in ipairs({ 1, 100 }) do
			ns.Sense.scale = scale
			ns.Sense.lowhealth(slot)
			for _, case in ipairs({ { 19, 1 }, { 19.8, 1 }, { 20, 1 }, { 20.1, 0.975 }, { 21, 0.75 }, { 22, 0.5 }, { 24, 0 }, { 60, 0 }, { 100, 0 } }) do
				local got = at(used, case[1] / 100 * scale)
				if math.abs(got - case[2]) > 0.001 then
					fail(scenario, ("scale %d, %s%% health: painted %s"):format(scale, case[1], tostring(got)))
				end
			end
			-- Half faded, a card under a calm tile would be seen through it.
			slot.tiled = true
			ns.Sense.lowhealth(slot)
			slot.tiled = false
			if at(used, 0.21 * scale) ~= 0 or at(used, 0.19 * scale) ~= 1 then fail(scenario, "a card with a calm tile fades") end
			local high = ns.Sense.Curve("health", 98)
			if at(high, 0.98 * scale) ~= 1 or at(high, scale) ~= 0 then fail(scenario, "a line of 98 has no edge") end
			-- An answer the game gives plainly has the line where it was.
			rawset(_G, "UnitHealthPercent", function() return 0.9 end)
			if ns.Sense.lowhealth(slot) ~= "no" then fail(scenario, "a plain answer over the line lights the card") end
			rawset(_G, "UnitHealthPercent", function(_, _, curve) used = curve return Mock.secretOf("number") end)
		end
		ns.Sense.scale = 1
	end)
end
