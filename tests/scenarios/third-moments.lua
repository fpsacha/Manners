-- The third pass over the combat prompt (Modules/Combat/Moments*.lua, ActionsData.lua):
-- the alert's sound, Slow Fall out of a fight, what a card says, the spells the game
-- refuses for a while after another (Forbearance, Weakened Soul, a shared cooldown),
-- and the generated list itself.
--
-- Every name starts with "third-moments:" so the mutations in
-- tests/mutations/third-moments.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local GLOBALS = { "type", "PlaySound", "IsFalling", "UnitExists", "UnitCanAssist", "UnitCanAttack", "UnitIsDeadOrGhost",
	"UnitIsUnit", "UnitInParty", "UnitInRaid", "UnitHealth", "UnitHealthMax", "UnitHealthPercent", "UnitPowerPercent",
	"UnitCastingInfo", "UnitChannelInfo", "UnitIsPlayer", "UnitGUID", "C_CurveUtil", "C_Spell", "C_UnitAuras", "C_Secrets",
	"Enum", "GetNumGlyphSockets", "GetGlyphSocketInfo", "GameTooltip" }

-- A character of `o.class` who knows `o.known` on `o.flavour`, in a world the
-- scenario sets: w.hp and w.targetHp (shares of 100), w.target ("friend", "enemy",
-- "me"; nil is none), w.group (the target is in it), w.casting, w.hideHealth,
-- w.hideAuras (an aura read answers nothing and the client calls every aura
-- secret), w.auras[unit][id], w.cd[id] (a cooldown record), w.sounds (what
-- PlaySound was handed). body(ns, w).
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
	local savedName, realType = ns.SpellNameFor, type
	local w = { hp = 100, targetHp = 100, group = true, auras = { player = {}, target = {} }, cd = {}, sounds = {} }
	-- The mock names many spells alike, which would make one row of several.
	ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
	local ok, err = pcall(function()
		local secret = Mock.SECRET
		rawset(_G, "type", function(v)
			if rawequal(v, secret) then return "number" end
			return realType(v)
		end)
		rawset(_G, "PlaySound", function(kit, channel) w.sounds[#w.sounds + 1] = { kit, channel } end)
		rawset(_G, "IsFalling", function() return w.falling == true end)
		rawset(_G, "UnitExists", function(unit) return unit == "player" or (unit == "target" and w.target ~= nil) end)
		rawset(_G, "UnitCanAssist", function(_, unit) return unit == "target" and (w.target == "friend" or w.target == "me") end)
		rawset(_G, "UnitCanAttack", function(_, unit) return unit == "target" and w.target == "enemy" end)
		rawset(_G, "UnitIsDeadOrGhost", function() return false end)
		rawset(_G, "UnitIsUnit", function(a, b)
			if a == b then return true end
			return w.target == "me" and ((a == "target" and b == "player") or (a == "player" and b == "target"))
		end)
		rawset(_G, "UnitInParty", function(unit) return unit == "target" and w.group == true end)
		rawset(_G, "UnitInRaid", function() return nil end)
		rawset(_G, "UnitHealth", function(unit)
			if w.hideHealth then return secret end
			return (unit == "target" and w.target ~= "me") and w.targetHp or w.hp
		end)
		rawset(_G, "UnitHealthMax", function() return w.hideHealth and secret or 100 end)
		rawset(_G, "UnitHealthPercent", w.hideable and function() return secret end or nil)
		rawset(_G, "UnitCastingInfo", function(unit)
			if unit == "target" and w.casting then return "Bolt", "", 0, 0, 2000, false, nil, false, 5 end
		end)
		rawset(_G, "UnitChannelInfo", function() return nil end)
		rawset(_G, "C_Spell", setmetatable({
			GetSpellCooldown = function(id) return w.cd[id] or { isActive = false, startTime = 0, duration = 0 } end,
			IsSpellUsable = function() return true, false end,
			IsSpellInRange = function() return true end,
		}, { __index = saved.C_Spell }))
		rawset(_G, "C_UnitAuras", setmetatable({
			GetUnitAuraBySpellID = function(unit, id)
				if w.hideAuras then return nil end
				local held = w.auras[unit]
				return held and held[id] and { spellId = id, auraInstanceID = id } or nil
			end,
			GetPlayerAuraBySpellID = function(id)
				if w.hideAuras then return nil end
				return w.auras.player[id] and { spellId = id, auraInstanceID = id } or nil
			end,
			GetAuraDataByIndex = function(unit, i, filter)
				local list = w.buffs and unit == "target" and filter == "HELPFUL" and w.buffs or {}
				return list[i]
			end,
		}, { __index = saved.C_UnitAuras }))
		rawset(_G, "C_Secrets", setmetatable({
			ShouldSpellAuraBeSecret = function() return w.hideAuras == true end,
		}, { __index = saved.C_Secrets }))
		w.probe = function() ns.Guard("probe combat actions", ns.ProbeCapabilities) end
		w.entry = function(key) return ns.caps.moments and ns.caps.moments.byKey[key] end
		w.slot = function(key)
			local entry = w.entry(key)
			return entry and ns.Moments:Slot(entry.row.slot)
		end
		w.on = function(...)
			for i = 1, select("#", ...) do ns.db.profile.moments[select(i, ...)] = true end
			ns.Moments:Refresh()
		end
		w.look = function(seconds) Mock.runTimers(seconds or 0.3) end
		w.pull = function()
			Mock.eventSink = ns.addon
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_DISABLED()
			Mock.inCombat = true
			Mock.frameEvent("PLAYER_REGEN_DISABLED")
			w.look()
		end
		w.release = function()
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_ENABLED()
		end
		w.event = function(...) Mock.deliver(ns.Moments:Frame(), ...) end
		w.cast = function(id)
			w.event("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-guid", id)
			w.look()
		end
		-- The client hides health from addons: the numbers are secret, and the
		-- percent call answers a secret a curve can be asked with.
		w.hide = function()
			w.hideHealth = true
			rawset(_G, "UnitHealthPercent", function() return secret end)
			rawset(_G, "C_CurveUtil", {
				CreateCurve = function() return { SetType = function() end, AddPoint = function() end } end,
				EvaluateColorValueFromBoolean = function() return secret end,
			})
			rawset(_G, "Enum", setmetatable({ LuaCurveType = { Linear = 1, Step = 2 } }, { __index = saved.Enum }))
		end
		w.probe()
		body(ns, w)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	Mock.inCombat = false
	ns.SpellNameFor = savedName
	for _, name in ipairs(GLOBALS) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function state(slot) return tostring(slot and slot.state) .. " (" .. tostring(slot and slot.why) .. ")" end

---------------------------------------------------------------------------
-- the alert's sound
---------------------------------------------------------------------------

do
	-- On Forever and retail your health is always hidden, so a health card is the
	-- game's to show from the pull on: Lua does not know whether anything is there.
	local scenario = "third-moments: a card only the game may show rings nothing at the pull"
	run(scenario, { class = "MAGE", known = { 11958 } }, function(ns, w)
		w.hide()
		ns.db.profile.moments.alertSound = true
		w.on("iceblock")
		ns.Sense.Probe(w.slot("iceblock").inner)
		w.pull()
		if w.slot("iceblock").state ~= "game" then
			fail(scenario, "a hidden health left Ice Block " .. state(w.slot("iceblock")))
		end
		if #w.sounds ~= 0 then fail(scenario, "the pull rang at full health, with nothing on the screen") end
		w.release()
	end)
end

do
	local scenario = "third-moments: a need plainly seen rings once, under a card only the game may show"
	run(scenario, { class = "MAGE", known = { 11958, 168, 7302 } }, function(ns, w)
		w.hide()
		ns.db.profile.moments.alertSound = true
		w.auras.player[7302] = true
		w.on("iceblock", "own_armor")
		ns.Sense.Probe(w.slot("iceblock").inner)
		w.pull()
		local armour = w.slot("own_armor")
		if not armour then fail(scenario, "the mage's armour has no card") return end
		if armour.state ~= "dark" or #w.sounds ~= 0 then
			fail(scenario, "with the armour on, the pull rang " .. #w.sounds .. " times: " .. state(armour))
		end
		w.hideAuras = true
		w.event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 7302 } })
		w.look()
		if armour.state ~= "lit" then fail(scenario, "the armour gone is " .. state(armour)) end
		if #w.sounds ~= 1 then fail(scenario, "the armour gone rang " .. #w.sounds .. " times, not once") end
		w.look(1)
		w.look(1)
		if #w.sounds ~= 1 then fail(scenario, "the same card rang again while it stayed lit") end
		-- Put on again and gone again: a new need, a new sound.
		w.cast(7302)
		w.event("UNIT_AURA", "player", { addedAuras = { { auraInstanceID = 9 } } })
		w.look()
		if armour.state ~= "dark" then fail(scenario, "cast again, the armour is " .. state(armour)) end
		w.event("UNIT_AURA", "player", { removedAuraInstanceIDs = { 9 } })
		w.look()
		if #w.sounds ~= 2 then fail(scenario, "the armour gone a second time rang " .. #w.sounds .. " times in all") end
		w.release()
	end)
end

do
	-- The top card going dark is no new need for the one under it.
	local scenario = "third-moments: a card already lit does not ring again when a more urgent one goes"
	run(scenario, { flavour = "vanilla", class = "WARRIOR", known = { 6552, 871 } }, function(ns, w)
		ns.db.profile.moments.alertSound = true
		w.on("combat-interrupt-pummel", "combat-self_defense-shield-wall")
		w.target, w.casting, w.hp = "enemy", true, 10
		w.pull()
		local pummel, wall = w.slot("combat-interrupt-pummel"), w.slot("combat-self_defense-shield-wall")
		if pummel.state ~= "lit" or wall.state ~= "lit" then
			fail(scenario, "not both lit: " .. state(pummel) .. ", " .. state(wall))
			return
		end
		if #w.sounds ~= 1 then fail(scenario, "two needs at one look rang " .. #w.sounds .. " times") end
		w.casting = false
		w.event("UNIT_SPELLCAST_STOP", "target")
		w.look()
		if pummel.state ~= "dark" or wall.state ~= "lit" then
			fail(scenario, "after the cast: " .. state(pummel) .. ", " .. state(wall))
		end
		if #w.sounds ~= 1 then fail(scenario, "Shield Wall, lit all along, rang as Pummel went dark") end
		w.release()
	end)
end

do
	-- The prompt's own sound plays on the Master channel (Prompt.lua): these say the
	-- same thing, and must not go silent with the game's sound effects. So does the
	-- achievements' notice (Modules/Achievements/Banner.lua).
	local scenario = "third-moments: the combat sound and its sample play on the prompt's channel"
	run(scenario, { flavour = "vanilla", class = "WARRIOR", known = { 6552 } }, function(ns, w)
		ns.db.profile.moments.alertSound = true
		w.on("combat-interrupt-pummel")
		w.target, w.casting = "enemy", true
		w.pull()
		if #w.sounds ~= 1 or w.sounds[1][2] ~= "Master" then
			fail(scenario, "the combat need played on " .. tostring(w.sounds[1] and w.sounds[1][2] or "no channel"))
		end
		w.release()
		w.sounds = {}
		ns.Moments.SampleSound()
		if #w.sounds ~= 1 or w.sounds[1][2] ~= "Master" then
			fail(scenario, "the switch's sample played on " .. tostring(w.sounds[1] and w.sounds[1][2] or "no channel"))
		end
		w.sounds = {}
		ns.Achievements.Database().banner.sound = 888
		ns.Achievements.PlayChosen()
		if #w.sounds ~= 1 or w.sounds[1][2] ~= "Master" then
			fail(scenario, "an achievement played on " .. tostring(w.sounds[1] and w.sounds[1][2] or "no channel"))
		end
	end)
end

---------------------------------------------------------------------------
-- Slow Fall
---------------------------------------------------------------------------

do
	local scenario = "third-moments: Slow Fall shows while you fall out of a fight, and takes the click"
	run(scenario, { class = "MAGE", known = { 130 } }, function(ns, w)
		w.on("slowfall")
		local slot, watch = w.slot("slowfall"), ns.Moments:Watch()
		local function fall(steps)
			for _ = 1, steps do
				Mock.advance(0.25)
				if watch:IsShown() then watch.scripts.OnUpdate(watch, 0.25) end
			end
		end
		w.event("PLAYER_STARTED_MOVING")
		w.falling = true
		fall(10)
		if slot.state ~= "lit" then fail(scenario, "two seconds into a fall the card is " .. state(slot)) end
		if slot.face:GetAlpha() ~= 1 then fail(scenario, "the card is lit and nothing of it is drawn") end
		if slot.cover:IsShown() then fail(scenario, "an invisible cover takes the clicks for the whole fall") end
		if not slot.button:IsShown() then fail(scenario, "the button is not up") end
		w.falling = false
		fall(4)
		Mock.advance(1)
		ns.Moments:Fader().scripts.OnUpdate(ns.Moments:Fader(), 1)
		if slot.state ~= "dark" or slot.button:IsShown() or slot.face:GetAlpha() ~= 0 then
			fail(scenario, "you landed and the card is still up: " .. state(slot))
		end
	end)
end

do
	-- In the row a fall comes with the stuns, and a ward with the defences it is
	-- filed under: neither behind a reminder about your armour.
	local scenario = "third-moments: a ward and Slow Fall come before the reminder of your own buff"
	run(scenario, { class = "MAGE", known = { 130, 543, 168, 7302 } }, function(ns, w)
		w.on("fireward", "own_armor", "slowfall")
		local fall, ward, armour = w.slot("slowfall"), w.slot("fireward"), w.slot("own_armor")
		if not (fall and ward and armour) then fail(scenario, "not all three learned") return end
		if not (fall.placedAt[1] < ward.placedAt[1] and ward.placedAt[1] < armour.placedAt[1]) then
			fail(scenario, ("the row reads Slow Fall at %s, the ward at %s, the armour at %s"):format(
				tostring(fall.placedAt[1]), tostring(ward.placedAt[1]), tostring(armour.placedAt[1])))
		end
	end)
end

---------------------------------------------------------------------------
-- what a card says
---------------------------------------------------------------------------

do
	local scenario = "third-moments: each of the mage's cards says what it saw"
	run(scenario, { class = "MAGE", known = { 11958, 1953, 12051, 130, 12472, 543, 6143, 2139, 759 } }, function(ns, w)
		local L = ns.L
		local want = { counterspell = L["your target is casting"], iceblock = L["your health is low"],
			coldsnap = L["your health is low"], evocation = L["your resource is low"], managem = L["your resource is low"],
			slowfall = L["you are falling"] }
		local keys = {}
		for _, entry in ipairs(ns.Moments.Rows()) do keys[#keys + 1] = entry.row.key end
		w.on(unpack(keys))
		for key, text in pairs(want) do
			local slot = w.slot(key)
			local said = slot and ns.MomentCard.Reason(slot, "lit")
			if said ~= text then fail(scenario, key .. " says " .. tostring(said)) end
		end
		local blink, ward = w.slot("blink"), w.slot("fireward")
		for kind, text in pairs({ STUN = L["you are stunned"], STUN_MECHANIC = L["you are stunned"],
			ROOT = L["you are slowed or rooted"], [false] = L["you have lost control"] }) do
			blink.lossKind = kind or nil
			local said = ns.MomentCard.Reason(blink, "lit")
			if said ~= text then fail(scenario, "Blink under " .. tostring(kind) .. " says " .. tostring(said)) end
		end
		ward.wardRoute = "cast"
		if ns.MomentCard.Reason(ward, "lit") ~= L["your target is casting"] then
			fail(scenario, "a ward for the spell being cast says " .. tostring(ns.MomentCard.Reason(ward, "lit")))
		end
		ward.wardRoute = "hit"
		if ns.MomentCard.Reason(ward, "lit") ~= L["fire or frost just hit you"] then
			fail(scenario, "a ward for the hit says " .. tostring(ns.MomentCard.Reason(ward, "lit")))
		end
	end)
end

do
	local scenario = "third-moments: the cards that strip a buff say so, whatever the class"
	for class, spec in pairs({ SHAMAN = { "purge", 370 }, PRIEST = { "dispel", 527 }, HUNTER = { "tranq", 19801 },
		WARRIOR = { "shieldslam", 23922 } }) do
		run(scenario, { class = class, known = { spec[2] } }, function(ns, w)
			w.on(spec[1])
			local slot = w.slot(spec[1])
			local said = slot and ns.MomentCard.Reason(slot, "lit")
			if said ~= ns.L["your target has a removable buff"] then fail(scenario, spec[1] .. " says " .. tostring(said)) end
		end)
	end
end

do
	-- No card that is offered falls back on the words for a need nobody named.
	local scenario = "third-moments: no card of any class says only that a need was detected"
	for _, flavour in ipairs({ "camelot", "tbc", "mists", "mainline" }) do
		run(scenario, { flavour = flavour, class = "MAGE", known = {} }, function(ns)
			for class, rows in pairs(ns.MOMENTS) do
				for _, row in ipairs(rows) do
					local slot = { row = row, needs = ns.Sense.NeedSet(row), watchName = "Pack" }
					if ns.MomentCard.Reason(slot, "lit") == ns.L["combat need detected"] then
						fail(scenario, flavour .. " " .. class .. " " .. row.key)
					end
				end
			end
		end)
	end
end

do
	local scenario = "third-moments: a lit card's tooltip says the reason on the card, not the log's words"
	run(scenario, { flavour = "vanilla", class = "WARRIOR", known = { 871 } }, function(ns, w)
		local lines = {}
		rawset(_G, "GameTooltip", setmetatable({
			SetOwner = function() end, SetSpellByID = function() end, Show = function() end, Hide = function() end,
			AddLine = function(_, text) lines[#lines + 1] = tostring(text) end,
		}, { __index = function() return function() end end }))
		w.on("combat-self_defense-shield-wall")
		w.hp = 10
		w.pull()
		local slot = w.slot("combat-self_defense-shield-wall")
		if slot.state ~= "lit" then fail(scenario, "Shield Wall is " .. state(slot)) return end
		slot.button.scripts.OnEnter(slot.button)
		local all = table.concat(lines, "\n")
		if not all:find(ns.L["your health is low"], 1, true) then fail(scenario, "the tooltip gives no reason: " .. all) end
		for _, name in ipairs({ "ready", "usable", "missingown" }) do
			if all:find(ns.Sense.WORDS[name], 1, true) then
				fail(scenario, "the tooltip lists the log's own checks: " .. all)
				break
			end
		end
		w.release()
	end)
end

---------------------------------------------------------------------------
-- waits
---------------------------------------------------------------------------

do
	-- Classic Era and Burning Crusade have no spell 61304 to read the global
	-- cooldown from: a wand's shot started a wait of a second and a half, and the
	-- card went down and up with every one.
	local scenario = "third-moments: a wand's shot takes no card down where the client has no global cooldown spell"
	for _, flavour in ipairs({ "vanilla", "tbc" }) do
		run(scenario, { flavour = flavour, class = "MAGE", known = { 2139 } }, function(ns, w)
			w.cd[61304] = {}
			w.on("counterspell")
			w.target, w.casting = "enemy", true
			w.pull()
			local slot = w.slot("counterspell")
			if slot.state ~= "lit" then fail(scenario, flavour .. ": Counterspell is " .. state(slot)) return end
			w.cd[2139] = { startTime = GetTime(), duration = 1.5, isActive = true, isOnGCD = false }
			w.event("SPELL_UPDATE_COOLDOWN")
			w.look()
			if slot.state ~= "lit" then fail(scenario, flavour .. ": a shot of the wand made it " .. state(slot)) end
			w.cd[2139] = { startTime = GetTime(), duration = 30, isActive = true, isOnGCD = false }
			w.event("SPELL_UPDATE_COOLDOWN")
			w.look()
			if slot.state ~= "dark" then fail(scenario, flavour .. ": with half a minute to wait it is " .. state(slot)) end
			w.release()
		end)
	end
end

do
	-- Retail 12.1.7.71586: Counterspell's own wait is 25 s, Blink's 20 (its charge).
	-- Its figures are hidden in a fight, so Manners' own clock is all there is while
	-- any global cooldown runs.
	local scenario = "third-moments: retail's Blink and Counterspell stay dark for the whole of their wait"
	run(scenario, { flavour = "mainline", class = "MAGE", known = { 2139, 1953 } }, function(ns, w)
		local secret = Mock.SECRET
		w.on("counterspell", "blink")
		w.pull()
		for key, spec in pairs({ counterspell = { 2139, 24.5 }, blink = { 1953, 19 } }) do
			local slot = w.slot(key)
			w.cd[spec[1]] = { startTime = secret, duration = secret, isActive = true, isOnGCD = false }
			w.cd[61304] = { startTime = secret, duration = secret, isActive = true, isOnGCD = true }
			w.event("SPELL_UPDATE_COOLDOWN")
			w.cast(spec[1])
			local at = GetTime()
			Mock.advance(spec[2] - 0.3)
			if ns.Sense.ready(slot, GetTime()) ~= "no" then
				fail(scenario, ("%s is called ready %.1f s after its cast"):format(key, GetTime() - at + 0.3))
			end
			Mock.advance(1.5)
			if ns.Sense.ready(slot, GetTime()) ~= "yes" then fail(scenario, key .. " is still held after its wait") end
		end
		w.release()
	end)
end

do
	-- Mists 5.5.4.71317: Shield Slam removes magic with its glyph alone (58375).
	local scenario = "third-moments: Mists' Shield Slam is asked for a buff only with its glyph"
	run(scenario, { flavour = "mists", class = "WARRIOR", known = { 23922 } }, function(ns, w)
		local glyph
		rawset(_G, "GetNumGlyphSockets", function() return 6 end)
		rawset(_G, "GetGlyphSocketInfo", function(i)
			if i == 2 then return true, 1, 2, glyph, 0, 1 end
			return true, 1, i, nil, nil, nil
		end)
		w.buffs = { { dispelName = "Magic", spellId = 1, auraInstanceID = 1 } }
		w.on("shieldslam")
		w.target = "enemy"
		w.pull()
		local slot = w.slot("shieldslam")
		if not slot then fail(scenario, "Shield Slam lost its switch") return end
		if slot.state ~= "dark" then fail(scenario, "with no glyph, Shield Slam for a magic buff is " .. state(slot)) end
		w.release()
		glyph = 58375
		w.pull()
		if slot.state ~= "lit" then fail(scenario, "with its glyph it is " .. state(slot)) end
		w.release()
		-- A client that says nothing of glyphs keeps the card it always had.
		rawset(_G, "GetGlyphSocketInfo", nil)
		w.pull()
		if slot.state ~= "lit" then fail(scenario, "where glyphs cannot be read it is " .. state(slot)) end
		w.release()
	end)
end
