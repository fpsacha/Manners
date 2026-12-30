-- What no test looked at in the combat module, 25 December 2026: the cards' needs as a
-- fight changes them (Modules/Combat/MomentsSense.lua, Moments.lua), and the buttons beside
-- the prompt (Cures, CureFight, BreakFree, MendPet, Wards, Rows).
--
-- Each scenario walks one character through many states of one fight. Every name starts
-- with "gaps41-combat:" (tests/mutations/gaps41-combat.py).

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local GLOBALS = { "IsFalling", "IsFlying", "UnitOnTaxi", "UnitExists", "UnitCanAssist", "UnitCanAttack", "UnitIsDeadOrGhost",
	"UnitIsUnit", "UnitHealth", "UnitHealthMax", "UnitHealthPercent", "UnitPower", "UnitPowerMax", "UnitPowerType",
	"UnitPowerPercent", "UnitCastingInfo", "UnitChannelInfo", "UnitIsPlayer", "UnitGUID", "UnitName", "C_CurveUtil",
	"C_Spell", "C_UnitAuras", "C_Secrets", "C_Item", "C_Container", "C_LossOfControl", "HasFullControl", "Enum",
	"GetItemCount", "GetNumGroupMembers", "IsInRaid", "IsInGroup", "GetRaidRosterInfo", "UnitIsConnected", "GetSpellCooldown",
	"GetItemCooldown", "GameTooltip", "IsSpellInRange" }

-- What a curve of the client's answers at x: straight lines between its points.
local function CurveAt(curve, x)
	local points = curve.points
	if x <= points[1][1] then return points[1][2] end
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		if x <= b[1] then
			if b[1] == a[1] then return b[2] end
			return a[2] + (b[2] - a[2]) * (x - a[1]) / (b[1] - a[1])
		end
	end
	return points[#points][2]
end

-- A character of `o.class` who knows `o.known` on `o.flavour`. The world is `w`: hp, mp
-- (shares of 100), target ("enemy", "friend", nil), dead (units), casting (a spell id, or
-- true for a cast whose id the client keeps), cd[id] and itemCd[id] ({ start, length }),
-- hideCd (their figures hidden; w.tells, w.onGcd), bags[id], usable, range, buffs (the target's), loss (the
-- kinds of loss of control), lock, full. With w.hide() health and mana are hidden, and
-- w.shown(slot) is what the game then paints: the last hidden answer handed to the card.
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
	local savedName, savedReagent = ns.SpellNameFor, ns.ReagentName
	local number, flag = Mock.secretOf("number"), Mock.secretOf("boolean")
	local w = { hp = 100, mp = 100, mpMax = 100, cd = {}, itemCd = {}, bags = {}, dead = {}, loss = {}, usable = true,
		range = true, power = 0, units = {}, percent = 1, saved = saved }
	ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
	ns.ReagentName = function(id) return "Item " .. tostring(id) end
	local function figures(at)
		local running = at ~= nil and at[1] + at[2] > Mock.now
		-- w.tells: the figures hidden and the plain "it is running" left, as on Forever.
		if w.hideCd then
			local tells = nil
			if w.tells then tells = running end
			return { isActive = tells, isOnGCD = w.onGcd, startTime = number, duration = number }
		end
		return { isActive = running, startTime = running and at[1] or 0, duration = running and at[2] or 0 }
	end
	local ok, err = pcall(function()
		rawset(_G, "IsFalling", function() return w.falling end)
		rawset(_G, "IsFlying", function() return w.flying == true end)
		rawset(_G, "UnitOnTaxi", function() return w.taxi == true end)
		rawset(_G, "UnitExists", function(unit)
			return unit == "player" or (unit == "target" and w.target ~= nil) or w.units[unit] ~= nil
		end)
		rawset(_G, "UnitCanAssist", function(_, unit) return unit == "target" and w.target == "friend" end)
		rawset(_G, "UnitCanAttack", function(_, unit) return unit == "target" and w.target == "enemy" end)
		rawset(_G, "UnitIsDeadOrGhost", function(unit) return w.dead[unit] == true end)
		rawset(_G, "UnitIsConnected", function(unit) return not (w.units[unit] and w.units[unit].away) end)
		rawset(_G, "UnitIsUnit", function(a, b) return a == b or (w.units[a] and w.units[a].me and b == "player") or false end)
		rawset(_G, "UnitIsPlayer", function(unit) return unit == "player" or w.units[unit] ~= nil end)
		rawset(_G, "UnitHealth", function(unit)
			if w.hidden then return number end
			return w.units[unit] and w.units[unit].hp or w.hp
		end)
		rawset(_G, "UnitHealthMax", function() return w.hidden and number or 100 end)
		rawset(_G, "UnitPower", function() return w.hidden and number or w.mp end)
		rawset(_G, "UnitPowerMax", function() return w.hidden and number or w.mpMax end)
		rawset(_G, "UnitPowerType", function() return w.power end)
		rawset(_G, "UnitHealthPercent", nil)
		rawset(_G, "UnitPowerPercent", nil)
		rawset(_G, "UnitCastingInfo", function(unit)
			if unit ~= "target" or not w.casting or w.channel then return nil end
			return "Bolt", "", 0, 0, 2000, false, "cast", w.notInt == true, w.casting ~= true and w.casting or nil
		end)
		rawset(_G, "UnitChannelInfo", function(unit)
			if unit ~= "target" or not (w.casting and w.channel) then return nil end
			return "Drain", "", 0, 0, 2000, false, w.notInt == true, w.casting ~= true and w.casting or nil
		end)
		rawset(_G, "C_Spell", setmetatable({
			GetSpellCooldown = function(id) return figures(w.cd[id]) end,
			GetItemCooldown = function(id) return figures(w.itemCd[id]) end,
			IsSpellUsable = function() return w.usable, w.noMana == true end,
			IsSpellInRange = function() return w.range end,
			GetSpellLossOfControlCooldownInfo = function() return w.lock ~= nil and { isActive = w.lock } or nil end,
		}, { __index = saved.C_Spell }))
		rawset(_G, "C_Item", setmetatable({
			GetItemCount = function(id) return w.bags[id] or 0 end,
		}, { __index = saved.C_Item }))
		rawset(_G, "GetItemCount", function(id) return w.bags[id] or 0 end)
		rawset(_G, "C_LossOfControl", {
			GetActiveLossOfControlDataCount = function() return #w.loss end,
			GetActiveLossOfControlData = function(i) return w.loss[i] and { locType = w.loss[i] } or nil end,
		})
		rawset(_G, "HasFullControl", function() return w.full ~= false end)
		rawset(_G, "C_UnitAuras", setmetatable({
			GetAuraDataByIndex = function(unit, i, filter)
				if unit ~= "target" or filter ~= "HELPFUL" or not w.buffs then return nil end
				return w.buffs[i]
			end,
			GetUnitAuraInstanceIDs = function(unit, filter)
				if unit ~= "target" or not w.buffs then return {} end
				if filter ~= "HELPFUL" then
					w.asked = (w.asked or 0) + 1
					if w.removable == "refused" then error("unknown filter", 0) end
					return w.removable or {}
				end
				local ids = {}
				for i = 1, #w.buffs do ids[i] = i end
				return ids
			end,
			GetAuraDataByAuraInstanceID = function(_, id) return w.buffs and w.buffs[id] or nil end,
			GetUnitAuraBySpellID = function() return nil end,
			GetPlayerAuraBySpellID = function() return nil end,
		}, { __index = saved.C_UnitAuras }))
		-- The client keeps health and mana from addons, and answers its percent calls through
		-- a curve with a hidden number.
		w.hide = function()
			w.hidden = true
			rawset(_G, "Enum", setmetatable({ LuaCurveType = { Linear = 1, Step = 2 } }, { __index = saved.Enum }))
			rawset(_G, "C_CurveUtil", {
				CreateCurve = function()
					local curve = { points = {} }
					function curve:SetType() end
					function curve:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
					return curve
				end,
				-- The flags of the target's buffs, in the order they are asked of.
				EvaluateColorValueFromBoolean = function(_, yes, no)
					w.flag = (w.flag or 0) + 1
					local said = w.flags and w.flags[w.flag]
					w.answer = said and yes or no
					return w.answer
				end,
			})
			local function through(share)
				return function(_, a, b, c)
					local curve = type(a) == "table" and a or type(b) == "table" and b or c
					if not curve then return share() / 100 * w.percent end
					w.answer = CurveAt(curve, share() / 100 * w.percent)
					return number
				end
			end
			rawset(_G, "UnitHealthPercent", through(function() return w.hp end))
			rawset(_G, "UnitPowerPercent", through(function() return w.mp end))
		end
		if o.hidden then w.hide() end
		if o.percent then w.percent = o.percent end
		w.probe = function() ns.Guard("probe combat actions", ns.ProbeCapabilities) end
		w.entry = function(key) return ns.caps.moments and ns.caps.moments.byKey[key] end
		w.slot = function(key)
			local entry = w.entry(key)
			return entry and ns.Moments:Slot(entry.row.slot)
		end
		w.on = function(...)
			for i = 1, select("#", ...) do
				local key = select(i, ...)
				if not w.entry(key) then fail(scenario, "SKIPPED -- " .. key .. " is not learned") end
				ns.db.profile.moments[key] = true
			end
			-- As a row no player has touched stands, not in the order these were switched on.
			ns.db.profile.moments.groups = { { place = "under", keys = {} } }
			ns.Moments:Refresh()
		end
		w.look = function(seconds) w.flag = nil Mock.runTimers(seconds or 0.3) end
		w.shown = function(slot)
			local set = slot.inner.SetAlpha
			local got
			slot.inner.SetAlpha = function(self, alpha)
				got = issecretvalue(alpha) and w.answer or alpha
				return set(self, 1)
			end
			w.look()
			slot.inner.SetAlpha = set
			return got
		end
		w.pull = function()
			Mock.eventSink = ns.addon
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_DISABLED()
			Mock.inCombat = true
			w.flag = nil
			Mock.frameEvent("PLAYER_REGEN_DISABLED")
			w.look()
		end
		w.release = function()
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_ENABLED()
		end
		-- Whether a card is off the screen once its fade has run.
		w.gone = function(slot)
			Mock.advance(0.5)
			local fader = ns.Moments:Fader()
			fader:GetScript("OnUpdate")(fader, 0.5)
			return slot.face:GetAlpha() == 0 and not slot.button:IsShown()
		end
		w.event = function(...)
			w.flag = nil
			local heard = Mock.deliver(ns.Moments:Frame(), ...)
			w.look()
			return heard
		end
		w.cast = function(id, seconds)
			if seconds then w.cd[id] = { Mock.now, seconds } end
			w.event("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", id)
		end
		w.press = function(slot, mouse) slot.button.scripts.PreClick(slot.button, mouse or "LeftButton", true) end
		-- What the card of `key` is now, and must be.
		w.is = function(key, want, when)
			local slot = w.slot(key)
			if not slot or slot.state ~= want then
				fail(scenario, ("%s: %s is %s (%s), not %s"):format(when, key, tostring(slot and slot.state),
					tostring(slot and slot.why), want))
			end
		end
		w.probe()
		body(ns, w)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	Mock.inCombat = false
	ns.SpellNameFor, ns.ReagentName = savedName, savedReagent
	for _, name in ipairs(GLOBALS) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

---------------------------------------------------------------------------
-- the mana gem
---------------------------------------------------------------------------

do
	local scenario = "gaps41-combat: a mana gem lights on low mana with one in the bags and off its wait"
	run(scenario, { flavour = "vanilla", class = "MAGE", known = { 10054, 10053 } }, function(ns, w)
		w.on("managem")
		local slot = w.slot("managem")
		if slot.armedMacro ~= "/stopcasting\n/use item:8008\n/use item:8007" then
			fail(scenario, "with no gem yet the button uses |" .. tostring(slot.armedMacro) .. "|, not the two it can make")
		end
		w.mp = 10
		w.pull()
		w.is("managem", "dark", "no gem")
		w.bags[8007] = 1
		w.event("BAG_UPDATE_DELAYED")
		w.is("managem", "lit", "a gem made in the fight")
		w.itemCd[8007] = { Mock.now, 120 }
		w.event("SPELL_UPDATE_COOLDOWN")
		w.is("managem", "dark", "its wait running")
		w.bags[8008] = 1
		w.event("BAG_UPDATE_DELAYED")
		w.is("managem", "lit", "a second kind that is ready")
		w.bags[8008], w.itemCd[8007] = nil, nil
		w.event("BAG_UPDATE_DELAYED")
		w.mp = 60
		w.event("UNIT_POWER_UPDATE", "player", "MANA")
		w.is("managem", "dark", "mana at 60%")
		w.mp = 10
		w.event("UNIT_POWER_UPDATE", "player", "MANA")
		w.is("managem", "lit", "mana low again")
		-- The client hides the item's figures: Manners counts the wait from the press.
		w.hideCd = true
		w.press(slot)
		w.cast(10057)
		w.is("managem", "dark", "just used, the wait hidden")
		w.look(100)
		w.is("managem", "dark", "100 s on")
		w.look(25)
		w.event("UNIT_POWER_UPDATE", "player", "MANA")
		w.is("managem", "lit", "two minutes on")
		w.hideCd = false
		w.release()
		-- The next pull lists what the bags hold.
		w.pull()
		if slot.armedMacro ~= "/stopcasting\n/use item:8007" then
			fail(scenario, "with a Citrine alone the button uses |" .. tostring(slot.armedMacro) .. "|")
		end
		w.release()
	end)
end

---------------------------------------------------------------------------
-- Ice Block and Cold Snap
---------------------------------------------------------------------------

do
	local scenario = "gaps41-combat: Cold Snap waits for Ice Block to be spent, and brings its card back"
	for _, hidden in ipairs({ false, true }) do
		run(scenario, { flavour = "vanilla", class = "MAGE", known = { 11958, 12472 } }, function(ns, w)
			local how = hidden and "the waits hidden: " or "the waits plain: "
			w.on("iceblock", "coldsnap")
			w.pull()
			w.is("iceblock", "dark", how .. "at full health")
			w.hideCd = hidden
			w.hp = 10
			w.event("UNIT_HEALTH", "player")
			w.is("iceblock", "lit", how .. "at 10%")
			w.is("coldsnap", "dark", how .. "at 10% with Ice Block ready")
			w.cast(11958, 300)
			w.is("iceblock", "dark", how .. "Ice Block spent")
			-- Not while you stand in it: ten seconds, or the client's own word (card-needs.lua).
			w.look(1)
			w.is("coldsnap", "lit", how .. "Ice Block spent")
			w.hp = 80
			w.event("UNIT_HEALTH", "player")
			w.is("coldsnap", "dark", how .. "healed")
			w.hp = 10
			w.cd[11958] = nil
			w.cast(12472, 600)
			w.is("iceblock", "lit", how .. "after Cold Snap")
			w.is("coldsnap", "dark", how .. "after Cold Snap")
			w.release()
		end)
	end
end

do
	-- Ice Block's own switch off: Cold Snap still knows when it is spent.
	local scenario = "gaps41-combat: Cold Snap knows Ice Block's wait with Ice Block's card off"
	run(scenario, { flavour = "vanilla", class = "MAGE", known = { 11958, 12472 } }, function(ns, w)
		w.on("coldsnap")
		-- Spent before the pull, and hidden in the fight.
		w.cd[11958] = { Mock.now - 100, 300 }
		w.hp = 10
		w.pull()
		w.is("coldsnap", "lit", "Ice Block spent before the pull")
		w.hideCd = true
		w.event("SPELL_UPDATE_COOLDOWN")
		w.is("coldsnap", "lit", "its wait hidden")
		w.look(201)
		w.is("coldsnap", "dark", "Ice Block back")
		w.cast(11958)
		w.look(1)
		w.is("coldsnap", "lit", "Ice Block cast in the fight")
		-- The global cooldown alone is no reason to spend ten minutes.
		w.release()
		w.hideCd, w.cd[11958] = false, { Mock.now, 1.5 }
		w.cd[61304] = { Mock.now, 1.5 }
		ns.Moments:Shadow("iceblock").readyAt = nil
		Mock.inCombat = true
		w.pull()
		w.is("coldsnap", "dark", "Ice Block under the global cooldown alone")
		-- A wand's shot: running, the figures hidden, and not called the global cooldown.
		w.hideCd, w.tells, w.onGcd = true, true, false
		w.cd[11958], w.cd[61304] = { Mock.now, 1.5 }, { Mock.now, 1.5 }
		w.event("SPELL_UPDATE_COOLDOWN")
		w.is("coldsnap", "dark", "Ice Block held by a wand's shot")
		w.cd[11958], w.cd[61304] = { Mock.now, 300 }, nil
		w.event("SPELL_UPDATE_COOLDOWN")
		w.is("coldsnap", "lit", "Ice Block running with no global cooldown")
		w.release()
	end)
end

---------------------------------------------------------------------------
-- the wards of the mage
---------------------------------------------------------------------------

do
	local scenario = "gaps41-combat: a mage's ward goes by the kind that hit last, for ten seconds or while the enemy casts"
	run(scenario, { flavour = "vanilla", class = "MAGE", known = { 543, 6143 } }, function(ns, w)
		w.on("fireward", "frostward")
		w.target = "enemy"
		w.pull()
		w.is("fireward", "dark", "nothing hit yet")
		w.casting = true
		w.event("UNIT_SPELLCAST_START", "target")
		w.is("fireward", "dark", "a cast and nothing hit yet")
		w.casting = nil
		w.event("UNIT_SPELLCAST_STOP", "target")
		w.event("UNIT_COMBAT", "player", "HEAL", "", 50, 4)
		w.event("UNIT_COMBAT", "player", "WOUND", "", 50, 1)
		w.is("fireward", "dark", "a heal and a blow")
		w.event("UNIT_COMBAT", "player", "WOUND", "", 50, 4)
		w.is("fireward", "lit", "fire hit you")
		w.is("frostward", "dark", "fire hit you")
		w.look(3)
		w.event("UNIT_COMBAT", "player", "WOUND", "", 50, 16)
		w.is("frostward", "lit", "frost hit you after")
		w.is("fireward", "dark", "frost hit you after")
		w.look(11)
		w.is("frostward", "dark", "eleven seconds on")
		w.casting = true
		w.event("UNIT_SPELLCAST_START", "target")
		w.is("frostward", "lit", "the enemy casts, frost hit last")
		w.is("fireward", "dark", "the enemy casts, frost hit last")
		-- One ward's cast starts the other's wait too.
		w.event("UNIT_COMBAT", "player", "WOUND", "", 50, 20)
		w.hideCd = true
		w.cast(6143)
		w.is("frostward", "dark", "Frost Ward just cast")
		w.is("fireward", "dark", "Frost Ward just cast")
		w.look(31)
		w.event("UNIT_COMBAT", "player", "WOUND", "", 50, 4)
		w.is("fireward", "lit", "thirty seconds later")
		w.release()
		w.pull()
		w.is("fireward", "dark", "the next fight, still casting")
		w.release()
	end)
end

---------------------------------------------------------------------------
-- the target, its casts and its buffs
---------------------------------------------------------------------------

do
	local scenario = "gaps41-combat: the target card checks legacy range and waits for a slow cast"
	run(scenario, { flavour = "vanilla", class = "PRIEST", known = { 2061 } }, function(ns, w)
		local key = "combat-target_heal-flash-heal"
		w.target, w.units.target = "friend", { hp = 10 }
		w.units.party1 = { hp = 5 }
		w.on(key)
		local slot = w.slot(key)
		if not slot then return end
		rawset(_G, "IsSpellInRange", function(name, unit)
			if name == slot.name and unit == "target" then return 0 end
			return 1
		end)
		w.range = nil
		w.pull()
		w.is(key, "dark", "legacy range reports zero")
		w.range = true
		w.event("UNIT_HEALTH", "target")
		w.is(key, "lit", "modern range takes precedence")
		local before = ns.CastMs
		ns.CastMs = function(id) return id == 2061 and 2000 or 0 end
		w.press(slot)
		ns.CastMs = before
		w.look(2)
		w.cast(2061)
		w.look(1.5)
		if slot.tally.out ~= 1 or slot.tally.silent ~= 0 then fail(scenario, "a slow cast was counted as a miss") end
		w.units.target.hp = 100
		w.event("UNIT_HEALTH", "target")
		w.is(key, "dark", "only a non-target party member is injured")
		w.release()
	end)
end

do
	local scenario = "gaps41-combat: Counterspell follows the enemy's cast, its flag, its range and your mana"
	run(scenario, { flavour = "tbc", class = "MAGE", known = { 2139 } }, function(ns, w)
		w.on("counterspell")
		w.target = "enemy"
		w.pull()
		local slot = w.slot("counterspell")
		w.is("counterspell", "dark", "no cast")
		w.casting = 133
		w.event("UNIT_SPELLCAST_START", "target")
		w.is("counterspell", "lit", "a cast")
		w.event("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "target")
		w.is("counterspell", "dark", "told it cannot be interrupted")
		w.event("UNIT_SPELLCAST_INTERRUPTIBLE", "target")
		w.is("counterspell", "lit", "told it can")
		w.event("SPELL_UPDATE_COOLDOWN")
		w.range = false
		w.look()
		w.is("counterspell", "dark", "out of range")
		-- Walking in, going unlocked and gaining the mana have no event of their own.
		w.range = true
		w.look(0.6)
		w.is("counterspell", "lit", "walked into range")
		w.usable, w.noMana = false, true
		w.look(0.6)
		w.is("counterspell", "dark", "no mana")
		w.usable, w.noMana = true, false
		w.look(0.6)
		w.is("counterspell", "lit", "mana for it")
		w.casting = nil
		Mock.deliver(ns.Moments:Frame(), "UNIT_SPELLCAST_STOP", "target")
		w.is("counterspell", "dark", "the cast over, at once")
		w.look()
		w.casting, w.channel = 689, true
		w.event("UNIT_SPELLCAST_CHANNEL_START", "target")
		w.is("counterspell", "lit", "a channel")
		w.notInt = true
		w.event("UNIT_SPELLCAST_CHANNEL_START", "target")
		w.is("counterspell", "dark", "a channel that cannot be interrupted")
		w.notInt = false
		w.event("UNIT_SPELLCAST_CHANNEL_START", "target")
		for _, case in ipairs({ { "friend", {} }, { "enemy", { target = true } }, { nil, {} } }) do
			w.target, w.dead = case[1], case[2]
			w.event("PLAYER_TARGET_CHANGED")
			w.is("counterspell", "dark", "a target that is " .. tostring(case[1]) .. (case[2].target and ", dead" or ""))
		end
		w.target, w.dead = "enemy", {}
		w.event("PLAYER_TARGET_CHANGED")
		w.is("counterspell", "lit", "an enemy casting as you target it")
		if slot.cover:IsShown() then fail(scenario, "a lit card's cover takes the click") end
		w.release()
		if slot.state ~= "dark" or not w.gone(slot) then fail(scenario, "the card is still up after the fight") end
	end)
end

do
	local scenario = "gaps41-combat: Spellsteal lights for a buff that can be stolen and no other"
	run(scenario, { flavour = "tbc", class = "MAGE", known = { 30449 } }, function(ns, w)
		w.on("spellsteal")
		w.target = "enemy"
		w.pull()
		w.is("spellsteal", "dark", "no buffs")
		w.buffs = { { name = "Battle Shout", isStealable = false } }
		w.event("UNIT_AURA", "target")
		w.is("spellsteal", "dark", "a shout")
		w.buffs[2] = { name = "Power Word: Shield", isStealable = true }
		w.event("UNIT_AURA", "target")
		w.is("spellsteal", "lit", "a shield behind it")
		w.buffs[2] = nil
		w.event("UNIT_AURA", "target")
		w.is("spellsteal", "dark", "the shield gone")
		w.release()
	end)
	-- Retail keeps the flag: the game is handed it, and paints the card itself.
	run(scenario, { flavour = "mainline", class = "MAGE", known = { 30449 }, hidden = true }, function(ns, w)
		local flag = Mock.secretOf("boolean")
		w.on("spellsteal")
		w.target = "enemy"
		w.buffs = { { isStealable = flag }, { isStealable = flag } }
		w.flags = { false, false }
		w.pull()
		w.is("spellsteal", "game", "two buffs, the flags hidden")
		local slot = w.slot("spellsteal")
		if w.shown(slot) ~= 0 then fail(scenario, "nothing to steal and the game paints " .. tostring(w.answer)) end
		w.flags = { true, false }
		if w.shown(slot) ~= 1 then fail(scenario, "the first of two can be stolen and the game paints " .. tostring(w.answer)) end
		if slot.cover:IsShown() then fail(scenario, "the card the game shows takes no click") end
		w.buffs = {}
		w.event("UNIT_AURA", "target")
		w.is("spellsteal", "dark", "no buffs, the flags hidden")
		w.release()
	end)
end

do
	-- The kinds hidden too: the game's own list of what your group can remove decides.
	local scenario = "gaps41-combat: with the kinds hidden an enrage is removed on the game's word, alone but not in a group"
	run(scenario, { flavour = "mainline", class = "DRUID", known = { 2908 }, hidden = true }, function(ns, w)
		local key
		for _, entry in ipairs(ns.Moments.Rows()) do
			if entry.row.category == "enemy_dispel" and entry.row.purge ~= true then key = entry.row.key end
		end
		if not key then fail(scenario, "SKIPPED -- no Soothe") return end
		w.on(key)
		w.target = "enemy"
		w.buffs = { { dispelName = Mock.secretOf("string"), isStealable = Mock.secretOf("boolean") } }
		w.removable = {}
		w.pull()
		w.is(key, "dark", "the game's list is empty")
		local alone = true
		rawset(_G, "IsInGroup", function() return not alone end)
		w.removable = { 1 }
		w.event("UNIT_AURA", "target")
		w.is(key, "lit", "the game lists one and you are alone")
		alone = false
		w.event("UNIT_AURA", "target")
		w.is(key, "dark", "in a group it may be another's to remove")
		w.buffs = { { dispelName = "Enrage" } }
		w.event("UNIT_AURA", "target")
		w.is(key, "lit", "an enrage named plainly")
		w.buffs = { { dispelName = "Magic" } }
		w.event("UNIT_AURA", "target")
		w.is(key, "dark", "magic named plainly")
		w.release()
	end)
	-- A game that does not know the filter is asked once in the session.
	run(scenario, { flavour = "mainline", class = "DRUID", known = { 2908 }, hidden = true }, function(ns, w)
		local key
		for _, entry in ipairs(ns.Moments.Rows()) do
			if entry.row.category == "enemy_dispel" and entry.row.purge ~= true then key = entry.row.key end
		end
		if not key then return end
		w.on(key)
		w.target, w.removable = "enemy", "refused"
		w.buffs = { { dispelName = Mock.secretOf("string") } }
		w.pull()
		w.event("UNIT_AURA", "target")
		w.is(key, "dark", "the game refuses the list")
		if w.asked ~= 1 then fail(scenario, "a filter the game refused was asked " .. tostring(w.asked) .. " times") end
		w.release()
	end)
end

---------------------------------------------------------------------------
-- health and mana the client hides
---------------------------------------------------------------------------

do
	local scenario = "gaps41-combat: with health and mana hidden the game paints a card at its line and not over it"
	for _, percent in ipairs({ 1, 100 }) do
		run(scenario, { class = "MAGE", known = { 11958, 12051 }, hidden = true, percent = percent }, function(ns, w)
			ns.db.profile.moments.health, ns.db.profile.moments.mana = 30, 20
			w.on("iceblock", "evocation")
			w.pull()
			local ice, evo = w.slot("iceblock"), w.slot("evocation")
			w.is("iceblock", "game", "health hidden")
			w.is("evocation", "game", "mana hidden")
			for _, case in ipairs({ { 100, 0 }, { 35, 0 }, { 34, 0 }, { 32, 0.5 }, { 30, 1 }, { 29, 1 }, { 5, 1 } }) do
				w.hp = case[1]
				local got = w.shown(ice)
				if type(got) ~= "number" or math.abs(got - case[2]) > 0.001 then
					fail(scenario, ("at %d%% health of a line of 30 the game paints %s (its scale to %d)"):format(case[1], tostring(got), percent))
				end
			end
			w.hp = 100
			for _, case in ipairs({ { 25, 0 }, { 15, 1 } }) do
				w.mp = case[1]
				local got = w.shown(evo)
				if got ~= case[2] then
					fail(scenario, ("at %d%% mana of a line of 20 the game paints %s"):format(case[1], tostring(got)))
				end
			end
			w.release()
			-- A line of the action's own.
			ns.db.profile.moments.healthBy = { iceblock = 50 }
			w.hp = 45
			w.pull()
			if w.shown(ice) ~= 1 then fail(scenario, "at 45% with a line of its own at 50 the game paints nothing") end
			w.release()
			if not w.gone(ice) or ice.state ~= "dark" then fail(scenario, "a card left to the game is up after the fight") end
		end)
	end
end

do
	local scenario = "gaps41-combat: a paint the game refuses leaves the card dark, its cover up, and is not tried again"
	run(scenario, { class = "MAGE", known = { 11958 }, hidden = true }, function(ns, w)
		w.on("iceblock")
		local slot = w.slot("iceblock")
		local set, tries = slot.inner.SetAlpha, 0
		slot.inner.SetAlpha = function(self, alpha)
			if issecretvalue(alpha) then tries = tries + 1 error("refused", 0) end
			return set(self, alpha)
		end
		w.hp = 10
		w.pull()
		w.is("iceblock", "dark", "the game refused")
		w.event("UNIT_HEALTH", "player")
		w.is("iceblock", "dark", "a second look")
		if tries ~= 1 then fail(scenario, "the refused call was made " .. tries .. " times") end
		if not slot.cover:IsShown() then fail(scenario, "a card that shows nothing takes the click") end
		w.release()
		slot.inner.SetAlpha = set
	end)
end

do
	local scenario = "gaps41-combat: a bar you do not have is not low, and Life Tap is not asked for in danger"
	run(scenario, { flavour = "mists", class = "WARLOCK", known = { 1454 } }, function(ns, w)
		local key = "combat-self_resource-life-tap"
		w.on(key)
		w.mp = 10
		w.pull()
		w.is(key, "lit", "low mana, full health")
		for _, case in ipairs({ { 16, "dark" }, { 19, "dark" }, { 20, "lit" }, { 5, "dark" } }) do
			w.hp = case[1]
			w.event("UNIT_POWER_UPDATE", "player", "MANA")
			w.is(key, case[2], "low mana, health at " .. case[1] .. "%")
		end
		w.hp, w.mp, w.mpMax = 100, 0, 0
		w.event("UNIT_MAXPOWER", "player")
		w.is(key, "dark", "no such bar")
		w.release()
	end)
end

do
	local scenario = "gaps41-combat: in a raid Prayer of Healing is lit by your own five alone"
	run(scenario, { flavour = "vanilla", class = "PRIEST", known = { 596 } }, function(ns, w)
		local key = "combat-party_heal-prayer-of-healing"
		w.on(key)
		local groups = { 1, 1, 2, 2, 1, 2 }
		for i = 1, 6 do w.units["raid" .. i] = { hp = 100, me = i == 3 } end
		rawset(_G, "IsInRaid", function() return true end)
		rawset(_G, "GetNumGroupMembers", function() return 6 end)
		rawset(_G, "GetRaidRosterInfo", function(i) return "R" .. i, 0, groups[i] end)
		rawset(_G, "UnitGUID", function(unit) return "Player-" .. unit end)
		w.pull()
		w.is(key, "dark", "everybody well")
		local function hurt(n, hp)
			w.units["raid" .. n].hp = hp
			w.event("UNIT_HEALTH", "raid" .. n)
		end
		hurt(1, 5)
		w.is(key, "dark", "somebody of another five is low")
		hurt(6, 5)
		w.is(key, "lit", "the last of the raid, of your five, is low")
		w.dead.raid6 = true
		w.event("UNIT_HEALTH", "raid6")
		w.is(key, "dark", "and dies")
		-- Moved into your five in the fight.
		groups[1] = 2
		w.event("GROUP_ROSTER_UPDATE")
		w.is(key, "lit", "the low one moved into your five")
		w.release()
	end)
end

---------------------------------------------------------------------------
-- Blink
---------------------------------------------------------------------------

do
	local scenario = "gaps41-combat: Blink lights on a stun or a root it can be cast under, named or not"
	run(scenario, { class = "MAGE", known = { 1953 } }, function(ns, w)
		local hiddenKind = Mock.secretOf("string")
		w.on("blink")
		w.pull()
		w.is("blink", "dark", "nothing on you")
		-- kinds, the game's lock on Blink, in control, what the card is
		for _, case in ipairs({
			{ { "STUN" }, false, false, "lit" }, { { "ROOT" }, nil, true, "lit" }, { { "STUN_MECHANIC" }, false, false, "lit" },
			{ { "SNARE" }, false, true, "dark" }, { { "SNARE", "ROOT" }, false, true, "lit" },
			{ { "STUN" }, true, false, "dark" }, { { "FEAR" }, true, false, "dark" },
			{ { hiddenKind }, false, false, "lit" }, { { hiddenKind }, true, false, "dark" },
			{ { hiddenKind }, nil, false, "dark" }, { { hiddenKind }, false, true, "dark" }, { {}, nil, true, "dark" },
		}) do
			w.loss, w.lock, w.full = case[1], case[2], case[3]
			w.event("LOSS_OF_CONTROL_UPDATE", "player")
			w.is("blink", case[4], ("%s, lock %s, in control %s"):format(tostring(case[1][1]) .. "," .. tostring(case[1][2]),
				tostring(case[2]), tostring(case[3])))
		end
		-- Somebody else's stun says nothing of you.
		w.loss, w.lock, w.full = { "STUN" }, false, false
		w.event("LOSS_OF_CONTROL_ADDED", "party1")
		w.release()
	end)
	-- The client has no such list: the control events ask the question, for ten seconds.
	run(scenario, { class = "MAGE", known = { 1953 } }, function(ns, w)
		rawset(_G, "C_LossOfControl", { GetActiveLossOfControlDataCount = function() return Mock.secretOf("number") end,
			GetActiveLossOfControlData = function() end })
		w.on("blink")
		w.pull()
		w.lock, w.full = false, false
		w.event("PLAYER_CONTROL_LOST")
		w.is("blink", "lit", "control lost, the count hidden")
		w.event("PLAYER_CONTROL_GAINED")
		w.is("blink", "dark", "control back")
		w.event("PLAYER_CONTROL_LOST")
		w.is("blink", "lit", "control lost again")
		w.look(11)
		w.is("blink", "dark", "eleven seconds later with no word")
		w.release()
	end)
end

---------------------------------------------------------------------------
-- Slow Fall
---------------------------------------------------------------------------

do
	local scenario = "gaps41-combat: Slow Fall is for a fall of your own, a second long, and not twice"
	run(scenario, { flavour = "vanilla", class = "MAGE", known = { 130 } }, function(ns, w)
		w.on("slowfall")
		-- Nobody on the buff prompt, which a card out of a fight gives way to.
		ns.Prompt.Showing = function() return nil end
		local slot, watch = w.slot("slowfall"), ns.Moments:Watch()
		local function fall(seconds)
			for _ = 1, seconds * 4 do
				Mock.advance(0.25)
				if watch:IsShown() then watch.scripts.OnUpdate(watch, 0.25) end
			end
		end
		if watch:IsShown() then fail(scenario, "the watch runs while you stand") end
		w.event("PLAYER_STARTED_MOVING")
		w.falling = true
		fall(0.5)
		w.is("slowfall", "dark", "half a second")
		fall(1)
		w.is("slowfall", "lit", "a second and a half")
		for _, field in ipairs({ "flying", "taxi" }) do
			w[field] = true
			fall(0.5)
			w.is("slowfall", "dark", field)
			w[field] = false
			fall(0.5)
			w.is("slowfall", "lit", "no longer " .. field)
		end
		w.dead.player = true
		fall(0.5)
		w.is("slowfall", "dark", "dead")
		w.dead.player = nil
		fall(0.5)
		w.cast(130)
		fall(5)
		w.is("slowfall", "dark", "cast, and still falling")
		fall(26)
		w.is("slowfall", "lit", "it ran out in the air")
		-- A fight that ends in the air leaves the card until you land.
		w.pull()
		fall(1)
		w.is("slowfall", "lit", "falling in a fight")
		w.release()
		w.gone(slot)
		if slot.state ~= "lit" or slot.face:GetAlpha() ~= 1 or not slot.button:IsShown() then fail(scenario, "the fight ended in the air and the card went") end
		w.falling = false
		w.event("PLAYER_STOPPED_MOVING")
		fall(0.5)
		if slot.state ~= "dark" or slot.button:IsShown() then fail(scenario, "landed, and the card is up") end
		fall(4)
		if watch:IsShown() then fail(scenario, "landed four seconds ago and the watch still runs") end
		-- The game will not say whether you fall: dark, never a guess.
		w.event("PLAYER_STARTED_MOVING")
		w.falling = true
		fall(2)
		w.falling = Mock.secretOf("boolean")
		fall(1)
		w.is("slowfall", "dark", "the answer hidden")
	end)
end

---------------------------------------------------------------------------
-- a card's clicks, tooltip and place
---------------------------------------------------------------------------

-- The mouse leaving a button, as the client tells it.
local function leave(button)
	if button.scripts.OnLeave then button.scripts.OnLeave(button) end
end

-- What the game's tooltip was told while `body` ran.
local function tooltip(body)
	local tip = { said = {}, up = false }
	function tip:SetOwner(frame) self.owner = frame end
	function tip:IsOwned(frame) return self.owner == frame end
	function tip:SetSpellByID(id) self.said[#self.said + 1] = "spell " .. id end
	function tip:SetItemByID(id) self.said[#self.said + 1] = "item " .. id end
	function tip:AddLine(text) self.said[#self.said + 1] = tostring(text) end
	function tip:Show() self.up = true end
	function tip:Hide() self.up, self.owner = false, nil end
	local saved = rawget(_G, "GameTooltip")
	rawset(_G, "GameTooltip", setmetatable(tip, { __index = saved }))
	local ok, err = pcall(body, tip)
	rawset(_G, "GameTooltip", saved)
	if not ok then error(err, 0) end
end

do
	local scenario = "gaps41-combat: a card's presses are told apart, and a dark one's tooltip says nothing"
	run(scenario, { flavour = "vanilla", class = "MAGE", known = { 11958, 10053 } }, function(ns, w)
		w.on("iceblock", "managem")
		w.bags[8007] = 1
		w.pull()
		local ice, gem = w.slot("iceblock"), w.slot("managem")
		tooltip(function(tip)
			if not ice.cover:IsShown() then fail(scenario, "a dark card has no cover, and an unseen button takes the click") end
			ice.cover.scripts.OnMouseDown(ice.cover, "RightButton")
			ice.cover.scripts.OnMouseDown(ice.cover, "LeftButton")
			ice.button.scripts.OnEnter(ice.button)
			if tip.up then fail(scenario, "a card out of sight has a tooltip") end
			w.hp, w.mp = 10, 10
			w.event("UNIT_HEALTH", "player")
			w.is("iceblock", "lit", "low health")
			w.is("managem", "lit", "low mana")
			ice.button.scripts.OnEnter(ice.button)
			if not tip.up or tip.said[1] ~= "spell 11958" then fail(scenario, "Ice Block's tooltip opens with " .. tostring(tip.said[1])) end
			if ice.peek:IsShown() then fail(scenario, "a card Lua knows is lit has the faint icon under it") end
			leave(ice.button)
			if tip.up then fail(scenario, "the mouse left and the tooltip stays") end
			tip.said = {}
			gem.button.scripts.OnEnter(gem.button)
			if tip.said[1] ~= "item 8007" then fail(scenario, "the gem's tooltip opens with " .. tostring(tip.said[1])) end
			leave(gem.button)
		end)
		local let
		local expire = ns.ExpirePendingClick
		ns.ExpirePendingClick = function(_, why) let = why end
		ns.pendingClick = {}
		w.press(ice, "RightButton")
		if let then fail(scenario, "a right press lets the prompt's own press go") end
		w.press(ice)
		if not (let and let:find("11958", 1, true)) then fail(scenario, "the prompt's own press was not let go: " .. tostring(let)) end
		ns.pendingClick, ns.ExpirePendingClick = nil, expire
		w.look(1.5)
		w.press(ice)
		w.cast(11958, 300)
		w.look(1.5)
		local words = tostring(ns.Moments.FightWords())
		if not words:find("iceblock lit 1, game 0, pressed 2, out 1, cover 1", 1, true) then
			fail(scenario, "two presses, one cast and one click swallowed read: " .. words)
		end
		if ice.tally.silent ~= 1 then fail(scenario, "presses that cast nothing are counted " .. tostring(ice.tally.silent)) end
		w.release()
		local debug
		for _, line in ipairs(ns.MomentLines()) do if line:find("moment iceblock:", 1, true) then debug = line end end
		if not (debug and debug:find("last fight lit 1, game 0, pressed 2, out 1, silent 1", 1, true)) then
			fail(scenario, "the debug line reads " .. tostring(debug))
		end
	end)
end

do
	-- Cards that join together stand the most urgent first, those lit by one word side by side.
	local scenario = "gaps41-combat: cards that join together stand by urgency, those with one word side by side"
	run(scenario, { flavour = "mainline", class = "MONK", known = { 116705, 115078, 322101, 122278, 116849, 115399 } }, function(ns, w)
		local order = { "combat-interrupt-spear-hand-strike", "combat-self_heal-expel-harm", "combat-self_defense-dampen-harm",
			"combat-target_heal-life-cocoon", "combat-enemy_dispel-paralysis", "combat-self_resource-black-ox-brew" }
		w.on(unpack(order))
		for i = 2, #order do
			local a, b = w.slot(order[i - 1]), w.slot(order[i])
			if a and b and not (a.placedAt[1] < b.placedAt[1] or a.placedAt[2] < b.placedAt[2]) then
				fail(scenario, order[i] .. " stands before " .. order[i - 1])
			end
		end
	end)
	run(scenario, { flavour = "vanilla", class = "PRIEST", known = { 596, 588, 2651 } }, function(ns, w)
		local order = { "combat-party_heal-prayer-of-healing", "combat-self_defense-elune-s-grace", "own_innerfire" }
		w.on(unpack(order))
		for i = 2, #order do
			local a, b = w.slot(order[i - 1]), w.slot(order[i])
			if a and b and not (a.placedAt[1] < b.placedAt[1] or a.placedAt[2] < b.placedAt[2]) then
				fail(scenario, order[i] .. " stands before " .. order[i - 1])
			end
		end
	end)
end

do
	local scenario = "gaps41-combat: each action's switch says what lights it"
	local cases = {
		{ "vanilla", "MAGE", { 2139, 11958, 12472, 12051, 10053, 130, 543, 1953 }, {
			counterspell = "casting something you can stop", iceblock = "your health is low", coldsnap = "a spell it brings back",
			evocation = "low on mana.", managem = "have a mana gem", slowfall = "falling for a second", fireward = "fire or frost hits you",
			blink = "stunned or rooted" } },
		{ "vanilla", "WARRIOR", { 23922, 871, 2687, 6552 }, {
			["combat-interrupt-pummel"] = "casting something you can stop", shieldslam = "a buff this can remove",
			["combat-self_defense-shield-wall"] = "not on you already", ["combat-self_resource-bloodrage"] = "mana, rage or energy" } },
		{ "mainline", "DEMONHUNTER", { 278326, 228477, 187827 }, {
			["combat-enemy_dispel-consume-magic"] = "a buff this can remove",
			["combat-enemy_self_heal-soul-cleave"] = "your health is low.", ["combat-self_heal-metamorphosis"] = "your health is low." } },
	}
	for _, case in ipairs(cases) do
		run(scenario, { flavour = case[1], class = case[2], known = case[3] }, function(ns, w)
			for key, words in pairs(case[4]) do
				local option = H.findOption(ns.optionsTable, "moment" .. key:sub(1, 1):upper() .. key:sub(2):gsub("[^%w]", "_"))
				local desc = option and option.desc
				if type(desc) == "function" then desc = desc() end
				if not w.entry(key) then
					fail(scenario, "SKIPPED -- " .. key .. " is not learned")
				elseif not (type(desc) == "string" and desc:find(words, 1, true)) then
					fail(scenario, key .. " says: " .. tostring(desc))
				end
			end
		end)
	end
end

---------------------------------------------------------------------------
-- the ward button beside the prompt
---------------------------------------------------------------------------

do
	local scenario = "gaps41-combat: the ward button stays for another spell of yours, and goes with the ward or a press"
	run(scenario, { flavour = "vanilla", class = "MAGE", known = { 543 } }, function(ns, w)
		ns.db.profile.prompt.reactiveWards = true
		ns.ReactiveWards:Refresh()
		local frame = ns.ReactiveWards.frame
		local function up(key) local look = ns.ReactiveWards:Look(key) return look and look.visible == true end
		local function hit(school, unit) Mock.deliver(frame, "UNIT_COMBAT", unit or "player", "WOUND", "", 60, school) end
		w.pull()
		if not ns.ReactiveWards:Look("fire").cover:IsShown() then fail(scenario, "an unseen ward button takes the click") end
		hit(4, "party1")
		if up("fire") then fail(scenario, "fire on somebody else brings your ward up") end
		hit(4)
		if not up("fire") then fail(scenario, "SKIPPED -- fire hit you and no ward came up") return end
		Mock.deliver(frame, "UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 133)
		if not up("fire") then fail(scenario, "a Fireball of yours puts the ward button away") end
		tooltip(function(tip)
			local button = ns.ReactiveWards:Button("fire")
			button.scripts.OnEnter(button)
			if not tip.up or tip.said[1] ~= "spell 543" then fail(scenario, "its tooltip opens with " .. tostring(tip.said[1])) end
			leave(button)
			if tip.up then fail(scenario, "its tooltip stays") end
			Mock.deliver(frame, "UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 543)
			if up("fire") then fail(scenario, "the ward is cast and its button still up") end
			button.scripts.OnEnter(button)
			if tip.up then fail(scenario, "a ward button out of sight has a tooltip") end
		end)
		hit(4)
		local let
		local expire = ns.ExpirePendingClick
		ns.ExpirePendingClick = function(_, why) let = why end
		ns.pendingClick = {}
		w.press({ button = ns.ReactiveWards:Button("fire") })
		if not let then fail(scenario, "pressing the ward does not let the prompt's own press go") end
		if up("fire") then fail(scenario, "pressed, and the ward button is still up") end
		ns.pendingClick, ns.ExpirePendingClick = nil, expire
		w.release()
		hit(4)
		if up("fire") then fail(scenario, "the ward button comes up out of a fight") end
		-- A ward trained meanwhile is armed for the next fight.
		Mock.knownSpells[6143] = true
		Mock.deliver(frame, "SPELLS_CHANGED")
		w.pull()
		hit(16)
		if not up("frost") then fail(scenario, "a Frost Ward just learned does not come up") end
		w.release()
	end)
end

---------------------------------------------------------------------------
-- Will of the Forsaken
---------------------------------------------------------------------------

do
	local scenario = "gaps41-combat: the break-free button fades both ways, waits out its spell and lets its tooltip go"
	for _, old in ipairs({ false, true }) do
		Mock.playerRace = nil
		run(scenario, { flavour = "vanilla", class = "MAGE", known = { 7744 } }, function(ns, w)
			Mock.playerRace = "Scourge"
			ns.db.profile.prompt.breakFree = true
			ns.Guard("probe", ns.ProbeCapabilities)
			if old then
				-- A client with the older cooldown call alone.
				C_Spell.GetSpellCooldown = false
				rawset(_G, "GetSpellCooldown", function(id)
					local at = w.cd[id]
					return at and at[1] or 0, at and at[2] or 0
				end)
			end
			ns.BreakFree:Refresh()
			local button, look = ns.BreakFree:Button(), nil
			if not button then fail(scenario, "SKIPPED -- no button for a Forsaken") return end
			local function goal() look = ns.BreakFree:Look() return look.alpha end
			local function feared(on)
				w.loss = on and { "FEAR" } or {}
				Mock.deliver(ns.BreakFree.frame, on and "LOSS_OF_CONTROL_ADDED" or "LOSS_OF_CONTROL_UPDATE", "player", 1)
				w.look()
			end
			w.pull()
			if goal() ~= 0 then fail(scenario, "up with nothing on you") end
			-- Under the global cooldown alone it is ready.
			w.cd[7744] = { Mock.now, 1.5 }
			feared(true)
			if goal() ~= 1 then fail(scenario, "feared, and it is not up") return end
			tooltip(function(tip)
				button.scripts.OnEnter(button)
				if not tip.up or tip.said[1] ~= "spell 7744" then fail(scenario, "its tooltip opens with " .. tostring(tip.said[1])) end
				leave(button)
				if tip.up then fail(scenario, "the mouse left and its tooltip stays") end
			end)
			feared(false)
			if goal() ~= 0 then fail(scenario, "the fear over, and it is still up") end
			-- Feared by an update alone, with its own wait running.
			w.cd[7744] = { Mock.now, 120 }
			feared(true)
			if goal() >= 1 then fail(scenario, "feared with two minutes to wait, and it is lit as if it could be cast") end
			if goal() <= 0 then fail(scenario, "feared with two minutes to wait, and nothing says so") end
			feared(false)
			w.cd[7744] = nil
			w.loss = { "FEAR" }
			Mock.deliver(ns.BreakFree.frame, "LOSS_OF_CONTROL_UPDATE", "player")
			w.look()
			if goal() ~= 1 then fail(scenario, "a fear told by an update alone does not bring it up") end
			w.release()
		end)
		Mock.playerRace = nil
	end
end

---------------------------------------------------------------------------
-- Mend Pet
---------------------------------------------------------------------------

do
	local scenario = "gaps41-combat: Mend Pet is for a pet that is there, alive and under half its health"
	run(scenario, { flavour = "vanilla", class = "HUNTER", known = { 136 } }, function(ns, w)
		local pet = { hp = 100 }
		w.units.pet = pet
		local dead = false
		local savedDead = rawget(_G, "UnitIsDead")
		rawset(_G, "UnitIsDead", function(unit) return unit == "pet" and dead end)
		local ok, err = pcall(function()
			ns.db.profile.beast.all, ns.db.profile.beast.fightMend = true, true
			ns.MendPet:Refresh()
			local button = ns.MendPet:Button()
			if not button then fail(scenario, "SKIPPED -- no Mend Pet button") return end
			local function goal(hp)
				pet.hp = hp
				Mock.deliver(ns.MendPet.frame, "UNIT_HEALTH", "pet")
				w.look()
				return ns.MendPet:Look().alpha
			end
			w.pull()
			if goal(90) ~= 0 then fail(scenario, "up for a healthy pet") end
			if goal(50) ~= 0 then fail(scenario, "up at half") end
			if goal(49) ~= 1 then fail(scenario, "not up under half") end
			tooltip(function(tip)
				button.scripts.OnEnter(button)
				if not tip.up or tip.said[1] ~= "spell 136" then fail(scenario, "its tooltip opens with " .. tostring(tip.said[1])) end
				leave(button)
				if tip.up then fail(scenario, "its tooltip stays") end
			end)
			dead = true
			if goal(0) ~= 0 then fail(scenario, "up for a dead pet") end
			dead = false
			if goal(20) ~= 1 then fail(scenario, "not up for a pet raised with a fifth of its health") end
			w.units.pet = nil
			Mock.deliver(ns.MendPet.frame, "UNIT_PET", "player")
			w.look()
			if ns.MendPet:Look().alpha ~= 0 then fail(scenario, "up with no pet") end
			w.release()
		end)
		rawset(_G, "UnitIsDead", savedDead)
		if not ok then error(err, 0) end
	end)
end

---------------------------------------------------------------------------
-- the list under the prompt, and a cure for a passer-by
---------------------------------------------------------------------------

do
	local scenario = "gaps41-combat: the name under the cursor keeps its line as the list grows and shrinks, over the prompt or under it"
	run(scenario, { flavour = "vanilla", class = "MAGE", known = { 1459 } }, function(ns)
		local Prompt = ns.Prompt
		H.freshPrompt(ns, scenario)
		local p = ns.db.profile.prompt
		p.showQueue, p.queueRows, p.clickRows = true, 4, true
		Prompt:ApplyStyle()
		local R, S = Prompt.regions, Prompt.state
		local slots, above = R.rowSlots, S.queueAbove
		if not (slots and #slots >= 3) then fail(scenario, "SKIPPED -- no lines to click") return end
		local function rows(names)
			local out = {}
			for name in names:gmatch("%a") do out[#out + 1] = { text = name, entry = { name = name, buff = { key = "x" } } } end
			return out
		end
		local function read(out)
			local got = {}
			for i = 1, #out do got[i] = out[i].entry and out[i].entry.name or "_" end
			return table.concat(got)
		end
		-- over the prompt, what was listed, the line under the cursor, what is listed now, what is shown
		for _, case in ipairs({
			{ false, "AB", 1, "BCA", "ABC" }, { false, "ABC", 3, "CA", "A_C" }, { false, "ABC", 2, "ACD", "A_C" },
			{ false, "ABC", 1, "BC", "_BC" }, { true, "AB", 1, "BCA", "BAC" }, { true, "ABC", 3, "AB", "AB_" },
		}) do
			S.queueAbove = case[1]
			for _, row in ipairs(slots) do row.hovered, row.held, row.heldListed, row.name = nil, nil, nil, nil end
			Prompt:PaintRows(rows(case[2]))
			local row = slots[case[3]]
			row.hovered, row.name = true, case[2]:sub(case[3], case[3])
			local got = read(Prompt:HoldRows(rows(case[4])))
			if got ~= case[5] then
				fail(scenario, ("%s, line %d of %s, then %s: %s is shown, not %s"):format(case[1] and "over the prompt" or "under it",
					case[3], case[2], case[4], got, case[5]))
			end
		end
		for _, row in ipairs(slots) do row.hovered, row.held, row.heldListed = nil, nil, nil end
		S.queueAbove = above
		Prompt:PaintRows(nil)
	end)
end

-- Harmful auras by unit, as the client lists them; w.debuffs[unit] = { { kind, seconds, id }, ... }.
local function debuffs(w)
	w.debuffs = {}
	local real = C_UnitAuras
	rawset(_G, "C_UnitAuras", setmetatable({
		GetUnitAuraInstanceIDs = false,
		GetAuraDataByIndex = function(unit, i, filter)
			if filter ~= "HARMFUL" then return real.GetAuraDataByIndex(unit, i, filter) end
			local d = w.debuffs[unit] and w.debuffs[unit][i]
			return d and { name = d[1] == Mock.SECRET and d[1] or (d[1] .. " thing"), dispelName = d[1], spellId = d[3] or 90000,
				expirationTime = Mock.now + d[2], duration = 60, isHarmful = true, auraInstanceID = i }
		end,
	}, { __index = real }))
end

do
	local scenario = "gaps41-combat: in a fight the cure picks the debuff with the longest left, of a kind its button takes"
	run(scenario, { flavour = "vanilla", class = "DRUID", known = { 8946, 2782 } }, function(ns, w)
		debuffs(w)
		for _, case in ipairs({
			{ { { "Poison", 10 }, { "Curse", 30 } }, nil, "Curse" }, { { { "Curse", 10 }, { "Poison", 30 } }, nil, "Poison" },
			{ { { "Poison", 30 }, { "Curse", 10 } }, { Curse = true }, "Curse" }, { { { "Poison", 30 } }, { Curse = true }, nil },
			{ { { "Magic", 30 } }, nil, nil }, { { { "Curse", 1 } }, nil, nil },
			{ { { "Curse", 30 }, { Mock.SECRET, 30 } }, nil, nil },
		}) do
			w.debuffs.player = case[1]
			local kind = ns.CureFightRead("player", Mock.now, case[2])
			local got = type(kind) == "table" and kind.cure or kind
			if got ~= case[3] then
				fail(scenario, ("%s then %s, kinds %s: %s, not %s"):format(tostring(case[1][1][1]), tostring(case[1][2] and case[1][2][1]),
					case[2] and "Curse" or "all", tostring(got), tostring(case[3])))
			end
		end
	end)
end

do
	local scenario = "gaps41-combat: a cursed focus out of the group brings the cure up, and somebody who left the group does not"
	run(scenario, { flavour = "tbc", class = "DRUID", known = { 8946, 2782 } }, function(ns, w)
		debuffs(w)
		local size = 1
		rawset(_G, "GetNumGroupMembers", function() return size end)
		rawset(_G, "IsInRaid", function() return false end)
		rawset(_G, "UnitCanAssist", function() return true end)
		rawset(_G, "UnitGUID", function(unit) return "G-" .. unit end)
		rawset(_G, "UnitName", function(unit) return ({ player = "Mort", focus = "Fay", party1 = "Gwen" })[unit] end)
		ns.db.profile.prompt.cureFight = true
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.CureFight:Refresh()
		local frame = ns.CureFight.frame
		local function says()
			w.look()
			local out = {}
			for index = 1, 2 do
				local look = ns.CureFight:Look(index)
				if look and look.alpha == 1 then out[#out + 1] = tostring((tostring(look.says or ""):match("^([^\n]*)") or "")) end
			end
			return table.concat(out, " ")
		end
		w.pull()
		if says() ~= "" then fail(scenario, "up with nobody cursed: " .. says()) end
		w.units.focus, w.debuffs.focus = { hp = 100 }, { { "Curse", 60 } }
		Mock.deliver(frame, "PLAYER_FOCUS_CHANGED")
		if not says():find("Fay", 1, true) then fail(scenario, "your focus is cursed and the button says: " .. says()) end
		w.units.focus, w.debuffs.focus = nil, nil
		Mock.deliver(frame, "PLAYER_FOCUS_CHANGED")
		if says() ~= "" then fail(scenario, "the focus is cleared and the button says: " .. says()) end
		-- Somebody cursed joins, then leaves while still cursed.
		size, w.units.party1, w.debuffs.party1 = 2, { hp = 100 }, { { "Curse", 60 } }
		Mock.deliver(frame, "GROUP_ROSTER_UPDATE")
		if not says():find("Gwen", 1, true) then fail(scenario, "somebody cursed joined and the button says: " .. says()) end
		size = 1
		Mock.deliver(frame, "GROUP_ROSTER_UPDATE")
		if says() ~= "" then fail(scenario, "they left the group and the button says: " .. says()) end
		-- The tooltip goes with the mouse.
		w.debuffs.player = { { "Curse", 60 } }
		Mock.deliver(frame, "UNIT_AURA", "player")
		says()
		tooltip(function(tip)
			local up
			for index = 1, 2 do
				local look, button = ns.CureFight:Look(index), ns.CureFight:Button(index)
				if look and look.alpha == 1 then up = button end
			end
			if not up then fail(scenario, "SKIPPED -- your own curse brings no button up") return end
			up.scripts.OnEnter(up)
			if not tip.up or tip.said[1] ~= "spell 2782" then fail(scenario, "its tooltip opens with " .. tostring(tip.said[1])) end
			leave(up)
			if tip.up then fail(scenario, "its tooltip stays") end
		end)
		w.release()
	end)
end

do
	-- WoW Forever keeps the unit of an aura event in a fight: everybody watched is read.
	local scenario = "gaps41-combat: a debuff told of with the person hidden still brings the cure up"
	run(scenario, { flavour = "camelot", class = "DRUID", known = { 8946, 2782 } }, function(ns, w)
		debuffs(w)
		ns.db.profile.prompt.cureFight = true
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.CureFight:Refresh()
		local frame = ns.CureFight.frame
		w.pull()
		w.look()
		local function up()
			for index = 1, 2 do
				local look = ns.CureFight:Look(index)
				if look and look.alpha == 1 then return true end
			end
			return false
		end
		if up() then fail(scenario, "SKIPPED -- up with nothing on you") end
		w.debuffs.player = { { "Curse", 60 } }
		frame.scripts.OnEvent(frame, "UNIT_AURA", Mock.secretOf("string"), Mock.secretOf("table"))
		w.look()
		if not up() then fail(scenario, "you are cursed, the event hides on whom, and nothing comes up") end
		w.release()
	end)
end

do
	local scenario = "gaps41-combat: a passer-by remembered for a cure is let go when told never, and waits while the cure cools"
	run(scenario, { flavour = "vanilla", class = "DRUID", known = { 1126, 8946, 2782 } }, function(ns, w)
		local names = { mouseover = { "Nell", "Nash" } }
		local touched = { "UnitGUID", "UnitExists", "UnitIsPlayer", "UnitCanAssist", "UnitIsUnit", "UnitName", "UnitIsDeadOrGhost", "UnitIsConnected" }
		for _, name in ipairs(touched) do rawset(_G, name, w.saved[name]) end
		local restore = H.strangers(names)
		local ok, err = pcall(function()
			debuffs(w)
			H.freshPrompt(ns, scenario)
			local sources = ns.db.profile.sources
			sources.group, sources.strangers, sources.self, sources.cures, sources.curesStrangers = true, false, false, true, true
			ns.Guard("probe", ns.ProbeCapabilities)
			local function offered()
				for _, entry in ipairs(ns.BuildQueue()) do if entry.name == "Nell" and entry.cure then return true end end
				return false
			end
			local function pass()
				names.mouseover, w.debuffs.mouseover = { "Nell", "Nash" }, { { "Curse", 300 } }
				Mock.advance(4)
				ns.BuildQueue()
				names.mouseover, w.debuffs.mouseover = nil, nil
				Mock.advance(1)
			end
			pass()
			if not offered() then fail(scenario, "SKIPPED -- the passer-by is not remembered") return end
			w.cd[2782] = { Mock.now, 1.4 + 5 }
			if offered() then fail(scenario, "offered with the cure cooling down") end
			w.cd[2782] = nil
			if not offered() then fail(scenario, "the cure is back and they were forgotten") end
			ns.NeverOffer("Nell")
			if offered() then fail(scenario, "told never, and still offered") end
		end)
		restore()
		if not ok then error(err, 0) end
	end)
end

---------------------------------------------------------------------------
-- the prompt's key in a fight
---------------------------------------------------------------------------

do
	local scenario = "gaps41-combat: the fight key casts on you unless told your target, and a key you bound with Shift keeps the plain pick"
	run(scenario, { flavour = "camelot", class = "PRIEST", known = { 17, 139 } }, function(ns, w)
		C_Spell.IsSpellHelpful = function() return true end
		local p = ns.db.profile.prompt
		p.fightKeyPicks = { PRIEST = { plain = "shield", shift = "renew" } }
		ns.Guard("probe", ns.ProbeCapabilities)
		for _, case in ipairs({ { nil, "me" }, { "me", "me" }, { "target", "target" }, { "mouse", "target" } }) do
			p.fightKeyWho = { PRIEST = { plain = case[1] } }
			local got = ns.FightKey.WhoValue("plain")
			if got ~= case[2] then fail(scenario, tostring(case[1]) .. " picked, it is cast at " .. tostring(got)) end
		end
		p.fightKeyWho = nil
		Mock.bindings = { F = "CLICK MannersPrompt:LeftButton", ["SHIFT-F"] = "CLICK MannersPrompt:LeftButton" }
		w.pull()
		local over = Mock.overrides or {}
		local function button(key) return over[key] and tostring(over[key].command):match(":(.+)$") end
		if not over.F then fail(scenario, "SKIPPED -- the fight key did not take F") return end
		local plain, shift = button("F"), button("SHIFT-F")
		local fight = ns.FightKey:Button()
		if fight:GetAttribute("*spell1") ~= "Spell 17" or fight:GetAttribute("*unit1") ~= "player" then
			fail(scenario, "F casts " .. tostring(fight:GetAttribute("*spell1")) .. " at " .. tostring(fight:GetAttribute("*unit1")))
		end
		if not shift or fight:GetAttribute("*spell-" .. shift) ~= "Spell 17" then
			fail(scenario, ("Shift-F, bound to the prompt as F (%s) is, casts %s (%s)"):format(tostring(plain),
				tostring(shift and fight:GetAttribute("*spell-" .. shift)), tostring(shift)))
		end
		w.release()
	end)
end

do
	-- UNIT_SPELLCAST_INTERRUPTIBLE judged the card and asked for no second look (Moments.lua, OnEvent).
	local scenario = "gaps41-combat: a cast that becomes interruptible while you walk into range lights the interrupt"
	run(scenario, { flavour = "tbc", class = "MAGE", known = { 2139 } }, function(ns, w)
		w.on("counterspell")
		w.target, w.casting = "enemy", 133
		w.pull()
		w.is("counterspell", "lit", "a cast")
		w.event("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "target")
		w.is("counterspell", "dark", "not to be interrupted")
		w.look(1)
		w.range = false
		w.event("UNIT_SPELLCAST_INTERRUPTIBLE", "target")
		w.is("counterspell", "dark", "interruptible, out of range")
		w.range = true
		w.look(1)
		w.is("counterspell", "lit", "in range a second later")
		w.event("UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "target")
		w.look(1)
		w.event("UNIT_SPELLCAST_INTERRUPTIBLE", "target")
		w.is("counterspell", "lit", "interruptible in range")
		w.range = false
		w.look(1)
		w.is("counterspell", "dark", "out of range a second later")
		w.release()
	end)
end

do
	-- `healthabove` registered no health event (Moments.lua, RegisterFight).
	local scenario = "gaps41-combat: healed, Life Tap comes back without waiting for your mana to move"
	run(scenario, { flavour = "mists", class = "WARLOCK", known = { 1454 } }, function(ns, w)
		local key = "combat-self_resource-life-tap"
		w.on(key)
		w.mp, w.hp = 10, 5
		w.pull()
		w.is(key, "dark", "health at 5%")
		w.look(1)
		w.hp = 100
		local heard = w.event("UNIT_HEALTH", "player")
		w.look(1)
		w.is(key, "lit", "healed (the health event heard: " .. tostring(heard) .. ")")
		w.release()
	end)
end
