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
	"UnitCastingInfo", "UnitChannelInfo", "UnitIsPlayer", "UnitGUID", "UnitName", "C_CurveUtil", "C_Spell", "C_UnitAuras", "C_Secrets",
	"Enum", "GetNumGlyphSockets", "GetGlyphSocketInfo", "GameTooltip" }

-- A character of `o.class` who knows `o.known` on `o.flavour`, in a world the
-- scenario sets: w.hp and w.targetHp (shares of 100), w.target ("friend", "enemy",
-- "me"; nil is none), w.who (the friend's name; "Mage" and "Druid" are your party),
-- w.group (the target is in it), w.casting, w.hideHealth,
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
	local w = { hp = 100, targetHp = 100, group = true, who = "Mage", party = { "Mage", "Druid" }, auras = { player = {}, target = {} }, cd = {}, sounds = {} }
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
		-- Anybody's name, with the surname Forever adds; a mob's is hidden there.
		rawset(_G, "UnitName", function(unit)
			if unit == "player" or (unit == "target" and w.target == "me") then return saved.UnitName("player") end
			if unit == "target" and w.target == "enemy" then return secret, secret end
			local name = unit == "target" and w.target == "friend" and w.who
				or w.party[tonumber(tostring(unit):match("^party(%d)$"))]
			if name then return name, ns.Flavour.flavour == "camelot" and "Smith" or nil end
		end)
		rawset(_G, "UnitGUID", function(unit)
			if unit == "target" and w.target == "enemy" then return secret end
			local name = UnitName(unit)
			return name and "Player-1-" .. name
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
		-- A cast of yours, told as the game does: sent at somebody by name (`to`, else
		-- your target or yourself; false, and the game says nothing of it), then done.
		local casts = 0
		w.cast = function(id, to)
			casts = casts + 1
			local guid = "cast-" .. casts
			if to == nil then to = w.target == "friend" and w.who or (UnitName("player")) end
			if to then w.event("UNIT_SPELLCAST_SENT", "player", to, guid, id) end
			w.event("UNIT_SPELLCAST_SUCCEEDED", "player", guid, id)
			w.look()
		end
		w.aim = function(target, who)
			w.target, w.who = target, who or w.who
			w.event("PLAYER_TARGET_CHANGED")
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
		-- Past the time in which two needs have one sound.
		w.look(2)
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
		ns.Moments:Fader().scripts.OnUpdate(ns.Moments:Fader(), 1)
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

---------------------------------------------------------------------------
-- what forbids a spell for a while: Forbearance, Weakened Soul, a shared wait
---------------------------------------------------------------------------

local SHIELD, WARD = "combat-self_defense-divine-shield", "combat-target_heal-power-word-shield"
local BULWARK, BLESSING = "combat-self_defense-templar-s-bulwark", "combat-target_heal-blessing-of-protection"

do
	-- Forever 1.60.1.71542: Divine Shield, Divine Protection, Blessing of Protection and
	-- Templar's Bulwark each bring Forbearance (60 s), which forbids all four. Its aura
	-- hidden, your own cast says so.
	local scenario = "third-moments: after Divine Shield no spell Forbearance forbids lights for a minute"
	run(scenario, { class = "PALADIN", known = { 642, 1022, 1311015 } }, function(ns, w)
		-- Divine Shield's own card off: its cast counts all the same.
		w.on(BULWARK, BLESSING)
		w.hideAuras, w.hp, w.target, w.targetHp = true, 10, "friend", 100
		w.pull()
		local bulwark, blessing = w.slot(BULWARK), w.slot(BLESSING)
		if not (bulwark and blessing) then fail(scenario, "not learned") return end
		if bulwark.state ~= "lit" then fail(scenario, "before it, Templar's Bulwark is " .. state(bulwark)) end
		w.cast(642)
		w.targetHp = 10
		w.event("UNIT_HEALTH", "target")
		w.look()
		if blessing.state ~= "lit" then fail(scenario, "your own Forbearance forbids a friend's blessing: " .. state(blessing)) end
		w.target = "me"
		w.event("PLAYER_TARGET_CHANGED")
		w.look()
		if bulwark.state ~= "dark" then fail(scenario, "Templar's Bulwark, which the game refuses, is " .. state(bulwark)) end
		if blessing.state ~= "dark" then fail(scenario, "Blessing of Protection on yourself is " .. state(blessing)) end
		w.target, w.targetHp = "friend", 10
		w.event("PLAYER_TARGET_CHANGED")
		w.look()
		if blessing.state ~= "lit" then fail(scenario, "a friend with no Forbearance is refused it: " .. state(blessing)) end
		w.look(60)
		if bulwark.state ~= "lit" then fail(scenario, "a minute on, Templar's Bulwark is " .. state(bulwark)) end
		w.release()
	end)
end

do
	-- Where the aura is plain it lands a moment after the cast, and gone means gone.
	local scenario = "third-moments: a plain client is believed on Forbearance, a second after the cast"
	run(scenario, { flavour = "vanilla", class = "PALADIN", known = { 642, 1022 } }, function(ns, w)
		w.on(BLESSING)
		w.target, w.hp = "me", 10
		w.pull()
		local blessing = w.slot(BLESSING)
		w.cast(642)
		if blessing.state ~= "dark" then fail(scenario, "just after Divine Shield it is " .. state(blessing)) end
		w.auras.player[25771] = true
		w.look(20)
		if blessing.state ~= "dark" then fail(scenario, "with Forbearance on you it is " .. state(blessing)) end
		w.auras.player[25771] = nil
		w.look(1)
		if blessing.state ~= "lit" then fail(scenario, "with Forbearance plainly gone it is " .. state(blessing)) end
		w.release()
	end)
end

do
	-- Weakened Soul 6788, 15 s, where the shield itself waits four.
	local scenario = "third-moments: Power Word: Shield stays dark while Weakened Soul is on your target"
	run(scenario, { flavour = "vanilla", class = "PRIEST", known = { 10901 } }, function(ns, w)
		w.on(WARD)
		w.target, w.targetHp = "friend", 10
		w.pull()
		local slot = w.slot(WARD)
		if slot.state ~= "lit" then fail(scenario, "a dying friend's shield is " .. state(slot)) return end
		w.cast(10901)
		w.auras.target[6788] = true
		w.look(5)
		if slot.state ~= "dark" then fail(scenario, "with Weakened Soul read on the target it is " .. state(slot)) end
		w.auras.target[6788] = nil
		w.look(1)
		if slot.state ~= "lit" then fail(scenario, "read gone, it is still " .. state(slot)) end
		w.release()
	end)
	run(scenario, { class = "PRIEST", known = { 10901 } }, function(ns, w)
		w.on(WARD)
		w.hideAuras, w.target, w.targetHp = true, "friend", 10
		w.pull()
		local slot = w.slot(WARD)
		w.cast(10901)
		w.look(5)
		if slot.state ~= "dark" then fail(scenario, "hidden, five seconds after your own shield it is " .. state(slot)) end
		w.aim("friend", "Druid")
		if slot.state ~= "lit" then fail(scenario, "for another friend it is " .. state(slot)) end
		w.aim("friend", "Mage")
		if slot.state ~= "dark" then fail(scenario, "back at the one you shielded it is " .. state(slot)) end
		w.look(10)
		if slot.state ~= "lit" then fail(scenario, "Weakened Soul over, back at them it is " .. state(slot)) end
		w.release()
	end)
	run(scenario, { class = "PRIEST", known = { 10901 } }, function(ns, w)
		w.on(WARD)
		w.hideAuras, w.target, w.targetHp = true, "friend", 10
		w.pull()
		local slot = w.slot(WARD)
		w.cast(10901)
		w.look(15)
		if slot.state ~= "lit" then fail(scenario, "Weakened Soul over, it is " .. state(slot)) end
		w.release()
	end)
end

do
	-- Shielded on the way in: the aura is read at the pull, before the game hides it,
	-- though the shield itself is still waiting and its card asks nothing yet.
	local scenario = "third-moments: a Weakened Soul read at the pull is kept through the fight"
	run(scenario, { class = "PRIEST", known = { 10901 } }, function(ns, w)
		w.on(WARD)
		w.target, w.targetHp = "friend", 10
		w.auras.target[6788] = true
		local read = _G.C_UnitAuras.GetUnitAuraBySpellID
		_G.C_UnitAuras.GetUnitAuraBySpellID = function(...)
			local aura = read(...)
			if aura then aura.expirationTime = 1010 end
			return aura
		end
		Mock.now = 1000
		w.cd[10901] = { startTime = 999, duration = 4, isActive = true }
		w.pull()
		w.hideAuras, w.cd[10901] = true, nil
		local slot = w.slot(WARD)
		w.look(5)
		if slot.state ~= "dark" then fail(scenario, "five seconds in, it is " .. state(slot)) end
		w.look(6)
		if slot.state ~= "lit" then fail(scenario, "Weakened Soul over, it is " .. state(slot)) end
		w.release()
	end)
end

do
	-- Whom a spell went to is the name the game sent it with, never your target: a macro, a
	-- raid frame or "/target ... /targetlasttarget" gives it to somebody else. A cast it
	-- names nobody for counts when the card was pressed.
	local scenario = "third-moments: a cast that may have gone elsewhere forbids nothing for your target"
	run(scenario, { flavour = "mainline", class = "PALADIN", known = { 633, 1022 } }, function(ns, w)
		local hands = "combat-target_heal-lay-on-hands"
		w.on(BLESSING, hands)
		w.hideAuras, w.target, w.targetHp = true, "friend", 10
		w.pull()
		local blessing = w.slot(BLESSING)
		local function free() return ns.Sense.nolockout(blessing, GetTime()) end
		w.cast(633, "Druid")
		if free() ~= "yes" then fail(scenario, "Lay on Hands on the druid forbids Blessing of Protection for the mage") end
		w.aim("friend", "Druid")
		if free() ~= "no" then fail(scenario, "the druid, who had Lay on Hands, is offered Blessing of Protection") end
		w.aim("friend", "Mage")
		w.cast(633, "")
		w.cast(633, false)
		if free() ~= "yes" then fail(scenario, "Lay on Hands, on nobody knows whom, forbids it for your target") end
		w.slot(hands).waitUntil = GetTime() + 1
		w.cast(633, false)
		if free() ~= "no" then fail(scenario, "Lay on Hands pressed on the card leaves Blessing of Protection to be refused") end
		w.release()
	end)
end

do
	-- Forever: "/target Mage", "/cast Blessing of Protection", "/targetlasttarget", or a
	-- click on a raid frame. The mob is your target when the cast is told.
	local scenario = "third-moments: a blessing you give somebody else leaves your own Divine Shield alone"
	run(scenario, { class = "PALADIN", known = { 642, 1022 } }, function(ns, w)
		w.on(SHIELD)
		w.hideAuras, w.target, w.hp = true, "enemy", 10
		w.pull()
		local shield = w.slot(SHIELD)
		if shield.state ~= "lit" then fail(scenario, "before it, Divine Shield is " .. state(shield)) return end
		w.cast(1022, "Mage")
		if shield.state ~= "lit" then fail(scenario, "after a blessing on the mage it is " .. state(shield)) end
		w.cast(1022, "Mage Smith")
		if shield.state ~= "lit" then fail(scenario, "after one on the mage by the whole name it is " .. state(shield)) end
		w.cast(1022, "Mort Defrette")
		if shield.state ~= "dark" then fail(scenario, "after a blessing on yourself it is " .. state(shield)) end
		w.release()
	end)
end

do
	-- Shielded on the way in, and somebody else is your target as the fight begins.
	local scenario = "third-moments: a shield given before the pull is remembered for the one who got it"
	run(scenario, { class = "PRIEST", known = { 10901 } }, function(ns, w)
		w.on(WARD)
		w.hideAuras, w.target, w.targetHp = true, "friend", 10
		w.cast(10901)
		w.target, w.who = "friend", "Druid"
		w.look(5)
		w.pull()
		local slot = w.slot(WARD)
		if slot.state ~= "lit" then fail(scenario, "for the druid, who had none, it is " .. state(slot)) end
		w.aim("friend", "Mage")
		if slot.state ~= "dark" then fail(scenario, "for the mage, shielded five seconds ago, it is " .. state(slot)) end
		w.release()
	end)
end

do
	-- Mists 5.5.4.71317, 123266: "Your next Power Word: Shield both ignores and will not
	-- cause the Weakened Soul effect". Retail 12.1.7.71586, 146956: "Divine Shield may now
	-- be cast while Forbearance is active".
	local scenario = "third-moments: a talent that lets a spell through its lockout keeps the card"
	run(scenario, { flavour = "mists", class = "PRIEST", known = { 17 } }, function(ns, w)
		w.on(WARD)
		w.target, w.targetHp = "friend", 10
		w.auras.target[6788] = true
		w.pull()
		local slot = w.slot(WARD)
		if slot.state ~= "dark" then fail(scenario, "under Weakened Soul the shield is " .. state(slot)) end
		w.auras.player[123266] = true
		w.look(1)
		if slot.state ~= "lit" then fail(scenario, "with Divine Insight up it is " .. state(slot)) end
		w.release()
	end)
	for _, talent in ipairs({ false, 146956 }) do
		run(scenario, { flavour = "mainline", class = "PALADIN", known = { 642, 1022, talent or 642 } }, function(ns, w)
			local own = "combat-self_heal-divine-shield"
			w.on(own, BLESSING)
			w.hideAuras, w.target, w.hp, w.targetHp = true, "me", 10, 10
			w.pull()
			w.cast(1022)
			w.look(3)
			local shield, blessing = w.slot(own), w.slot(BLESSING)
			if (shield.state == "lit") ~= (talent ~= false) then
				fail(scenario, "under Forbearance, " .. (talent and "with" or "without") .. " the talent, Divine Shield is " .. state(shield))
			end
			if ns.Sense.nolockout(blessing, GetTime()) ~= "no" then
				fail(scenario, "Blessing of Protection, which no talent lets through, is offered under Forbearance")
			end
			w.release()
		end)
	end
end

do
	-- Where the aura is hidden its length is all there is to go by. Forever 1.60.1.71542:
	-- Sacred Duty 1224697, Divine Grace, Renewed Hope 425280; retail 12.1.7.71586: Holy
	-- Reprieve 469445, Frost Conditioning 1250315 (SpellEffect: 10, 10, 10 and 5 seconds).
	local scenario = "third-moments: a lockout your own talents and heals cut short ends when it does"
	for _, o in ipairs({ { "camelot", "PALADIN", 642, BULWARK, 1311015, 1224697, 60 },
		{ "mainline", "PALADIN", 1022, "combat-self_heal-divine-shield", 642, 469445, 30 },
		{ "mainline", "MAGE", 45438, "iceblock", 45438, 1250315, 30 } }) do
		for _, talent in ipairs({ false, o[6] }) do
			run(scenario, { flavour = o[1], class = o[2], known = { o[3], o[5], talent or o[3] } }, function(ns, w)
				w.on(o[4])
				w.hideAuras, w.target, w.hp = true, "me", 10
				w.pull()
				w.cast(o[3])
				local slot, at = w.slot(o[4]), GetTime()
				local function free() return ns.Sense.nolockout(slot, GetTime()) end
				Mock.advance(o[7] - 11)
				if free() ~= "no" then fail(scenario, ("%s is free %d s after %d"):format(o[4], GetTime() - at, o[3])) end
				Mock.advance(2)
				if (free() == "yes") ~= (talent ~= false) then
					fail(scenario, ("%s talent %d, %d s on, %s says %s"):format(talent and "with" or "without", o[6],
						GetTime() - at, o[4], free()))
				end
				w.release()
			end)
		end
	end
	run(scenario, { class = "PRIEST", known = { 10901, 1277378, 2061 } }, function(ns, w)
		w.on(WARD)
		w.hideAuras, w.target, w.targetHp = true, "friend", 10
		w.pull()
		local slot = w.slot(WARD)
		w.cast(10901)
		w.look(4)
		w.cast(1277378, "Druid")
		if slot.state ~= "dark" then fail(scenario, "Divine Grace on the druid frees the mage: " .. state(slot)) end
		w.cast(2061)
		w.look(6)
		if slot.state ~= "dark" then fail(scenario, "a Flash Heal without Renewed Hope shortens it: " .. state(slot)) end
		w.cast(1277378)
		if slot.state ~= "lit" then fail(scenario, "after Divine Grace on the same friend the shield is " .. state(slot)) end
		w.release()
	end)
	run(scenario, { class = "PRIEST", known = { 10901, 2061, 402174, 425280 } }, function(ns, w)
		w.on(WARD)
		w.hideAuras, w.target, w.targetHp = true, "friend", 10
		w.pull()
		local slot = w.slot(WARD)
		w.cast(10901)
		w.cast(2061)
		w.look(4)
		if slot.state ~= "dark" then fail(scenario, "one Flash Heal ends it at once: " .. state(slot)) end
		w.cast(402174)
		w.look(1)
		if slot.state ~= "lit" then fail(scenario, "with Renewed Hope, a Flash Heal and Penance later, it is " .. state(slot)) end
		w.release()
	end)
end

do
	-- Forever: the shocks share one six-second wait (SpellCategories.Category 19), whose
	-- figures a fight hides: a global cooldown running, Earth Shock read as ready.
	local scenario = "third-moments: a spell that shares its wait with the one just cast stays dark"
	run(scenario, { class = "SHAMAN", known = { 10414 } }, function(ns, w)
		local key, secret = "combat-interrupt-earth-shock", Mock.SECRET
		w.on(key)
		w.target, w.casting = "enemy", true
		w.pull()
		local slot = w.slot(key)
		if slot.state ~= "lit" then fail(scenario, "for a cast, Earth Shock is " .. state(slot)) return end
		w.cd[10414] = { startTime = secret, duration = secret, isActive = true, isOnGCD = false }
		w.cd[61304] = { startTime = secret, duration = secret, isActive = true, isOnGCD = true }
		w.event("SPELL_UPDATE_COOLDOWN")
		w.cast(10448)
		if slot.state ~= "dark" then fail(scenario, "just after Flame Shock it is " .. state(slot)) end
		w.cd[10414] = { isActive = false }
		w.look()
		if slot.state ~= "lit" then fail(scenario, "called ready by the game it is " .. state(slot)) end
		w.cd[10414] = { startTime = secret, duration = secret, isActive = true, isOnGCD = false }
		w.event("SPELL_UPDATE_COOLDOWN")
		w.cast(8042)
		if slot.state ~= "dark" then fail(scenario, "just after its own first rank it is " .. state(slot)) end
		w.release()
	end)
	-- A row written by hand learns its family from the generated twin.
	run(scenario, { class = "WARRIOR", known = { 23922 } }, function(ns, w)
		w.on("shieldslam")
		local slot = w.slot("shieldslam")
		if not (slot.row.with and slot.row.with[23881] == 6) then
			fail(scenario, "Shield Slam knows nothing of Bloodthirst's shared wait")
		end
	end)
end

do
	-- Shield Block lasts seven seconds on Forever and is ready again after five.
	local scenario = "third-moments: Shield Block is asked for again once it has run out"
	run(scenario, { class = "WARRIOR", known = { 2565 } }, function(ns, w)
		local key = "combat-self_defense-shield-block"
		w.on(key)
		w.hideAuras, w.hp = true, 10
		w.pull()
		local slot = w.slot(key)
		w.cast(2565)
		if slot.state ~= "dark" then fail(scenario, "just cast, it is " .. state(slot)) end
		w.look(5.5)
		if slot.state ~= "dark" then fail(scenario, "still up, it is " .. state(slot)) end
		w.look(2)
		if slot.state ~= "lit" then fail(scenario, "run out and ready, it is " .. state(slot)) end
		w.release()
	end)
end

do
	-- Power Word: Shield, Blessing of Protection and Sacrifice take your party or raid
	-- alone (SpellEffect target 57).
	local scenario = "third-moments: a shield for the group alone is dark for a stranger"
	for _, spec in ipairs({ { "camelot", "PRIEST", 10901, WARD }, { "vanilla", "PALADIN", 1022, BLESSING },
		{ "tbc", "PRIEST", 17, WARD } }) do
		run(scenario, { flavour = spec[1], class = spec[2], known = { spec[3] } }, function(ns, w)
			w.on(spec[4])
			w.target, w.targetHp, w.group = "friend", 10, false
			w.pull()
			local slot = w.slot(spec[4])
			local function say(what) fail(scenario, spec[1] .. " " .. spec[4] .. what .. state(slot)) end
			if slot.state ~= "dark" then say(" for a stranger is ") end
			w.group = true
			w.event("PLAYER_TARGET_CHANGED")
			w.look()
			if slot.state ~= "lit" then say(" for a party member is ") end
			w.group, w.target, w.hp = false, "me", 10
			w.event("PLAYER_TARGET_CHANGED")
			w.look()
			if slot.state ~= "lit" then say(" on yourself, alone, is ") end
			-- A member's pet is of the group.
			local pet = rawget(_G, "UnitPlayerOrPetInParty")
			rawset(_G, "UnitPlayerOrPetInParty", function() return true end)
			w.target = "friend"
			w.event("PLAYER_TARGET_CHANGED")
			w.look()
			rawset(_G, "UnitPlayerOrPetInParty", pet)
			if slot.state ~= "lit" then say(" for a member's pet is ") end
			w.release()
		end)
	end
end

do
	-- It costs the paladin's life.
	local scenario = "third-moments: Divine Intervention is never offered for a pet"
	run(scenario, { class = "PALADIN", known = { 6940, 19752 } }, function(ns, w)
		local pet = rawget(_G, "UnitPlayerOrPetInParty")
		w.on("sacrifice", "intervention")
		w.target, w.targetHp, w.group = "friend", 10, false
		rawset(_G, "UnitPlayerOrPetInParty", function() return true end)
		w.pull()
		local sacrifice, intervention = w.slot("sacrifice"), w.slot("intervention")
		if sacrifice.state ~= "lit" then fail(scenario, "Sacrifice for a member's pet is " .. state(sacrifice)) end
		if intervention.state ~= "dark" then fail(scenario, "Intervention for a member's pet is " .. state(intervention)) end
		w.group = true
		w.aim("friend")
		if intervention.state ~= "lit" then fail(scenario, "Intervention for a member is " .. state(intervention)) end
		rawset(_G, "UnitPlayerOrPetInParty", pet)
		w.release()
	end)
end

---------------------------------------------------------------------------
-- the generated list
---------------------------------------------------------------------------

do
	-- Forever's Prayer of Healing heals your target and their party; Classic Era's the
	-- party round you. On Forever everybody's health is hidden, and only the game can
	-- show a card for your target's.
	local scenario = "third-moments: Prayer of Healing follows its client, and its switch is kept"
	local old, new = "combat-party_heal-prayer-of-healing", "combat-target_heal-prayer-of-healing"
	run(scenario, { class = "PRIEST", known = { 596 } }, function(ns, w)
		if not w.entry(new) or w.entry(old) then fail(scenario, "Forever does not offer it for your target") return end
		w.hide()
		w.on(new)
		ns.Sense.Probe(w.slot(new).inner)
		w.target = "friend"
		w.pull()
		if w.slot(new).state ~= "game" then fail(scenario, "on Forever it is " .. state(w.slot(new))) end
		w.release()
		local m = ns.db.profile.moments
		m[new], m[old] = false, true
		m.healthBy[old], m.places, m.placesMigrated = 45, { [old] = { x = 10, y = 200 } }, true
		MannersAPI:Fire("ProfileChanged")
		if m[new] ~= true or m[old] == true then fail(scenario, "the switch turned on before is lost") end
		if m.healthBy[new] ~= 45 then fail(scenario, "its health line is lost") end
		if not (m.places and m.places[new] and m.places[new].x == 10) then fail(scenario, "its card's place is lost") end
		-- Turned off after that, it stays off.
		m[new] = false
		MannersAPI:Fire("ProfileChanged")
		if m[new] ~= false then fail(scenario, "switched off, it came on again") end
	end)
	run(scenario, { flavour = "vanilla", class = "PRIEST", known = { 596 } }, function(ns, w)
		if not w.entry(old) or w.entry(new) then fail(scenario, "Classic Era lost its party heal") end
		ns.db.profile.moments[old] = true
		MannersAPI:Fire("ProfileChanged")
		if ns.db.profile.moments[old] ~= true then fail(scenario, "Classic Era's switch was carried off") end
	end)
end

do
	-- What a player set for an action that is filed under another key now is theirs.
	local scenario = "third-moments: every action that moved takes all of its settings along"
	for _, o in ipairs({ { "camelot", "PRIEST", 596, "combat-party_heal-prayer-of-healing", "combat-target_heal-prayer-of-healing" },
		{ "mists", "PRIEST", 32546, "combat-self_heal-binding-heal", "combat-target_heal-binding-heal" },
		{ "mainline", "ROGUE", 1856, "combat-self_resource-vanish", "combat-self_defense-vanish" },
		{ "mainline", "ROGUE", 1966, "combat-self_resource-feint", "combat-self_defense-feint" } }) do
		run(scenario, { flavour = o[1], class = o[2], known = { o[3] } }, function(ns, w)
			local old, new, m = o[4], o[5], ns.db.profile.moments
			if not w.entry(new) then fail(scenario, o[1] .. " has no " .. new) return end
			m[old], m.healthBy[old], m.manaBy[old] = true, 45, 35
			m.groups = { { place = "under", keys = { "first", old, "last" }, sizes = { [old] = 40 } } }
			m.places, m.attach = { [old] = { x = 10, y = 200 } }, { [old] = "left" }
			MannersAPI:Fire("ProfileChanged")
			if m[new] ~= true or m[old] == true then fail(scenario, new .. " lost its switch") end
			if m.healthBy[new] ~= 45 then fail(scenario, new .. " lost its health line") end
			if m.manaBy[new] ~= 35 then fail(scenario, new .. " lost its mana line") end
			if m.groups[1].keys[2] ~= new or m.groups[1].sizes[new] ~= 40 then fail(scenario, new .. " lost its place in the row") end
			if not (m.places and m.places[new] and m.places[new].x == 10) then fail(scenario, new .. " lost its place") end
			if not (m.attach and m.attach[new] == "left") then fail(scenario, new .. " is no longer beside the prompt") end
		end)
	end
end

do
	-- 1.16.3 wrote the old name into its strings.
	local scenario = "third-moments: an action's old name in a settings string switches the action on"
	local function signed(body)
		local h, text = 0, "MNR1:" .. body
		for i = 1, #text do h = (h * 31 + text:byte(i)) % 16777213 end
		return ("%s:%06x"):format(text, h)
	end
	run(scenario, { flavour = "mainline", class = "ROGUE", known = { 1856 } }, function(ns, w)
		local old, new = "combat-self_resource-vanish", "combat-self_defense-vanish"
		if not w.entry(new) then fail(scenario, "SKIPPED -- no Vanish") return end
		-- As Combat starts: its actions are settings from then on.
		MannersAPI:Fire("ProfileChanged")
		if not ns.ImportSettings(signed("moments." .. old .. "=1")) then fail(scenario, "SKIPPED -- refused") return end
		if ns.db.profile.moments[new] ~= true then fail(scenario, "Vanish's switch is lost") end
		ns.ImportSettings(signed("moments." .. old .. "=0"))
		if ns.db.profile.moments[new] == true then fail(scenario, "a switch that was off came on") end
	end)
end

do
	local scenario = "third-moments: a rogue is offered Vanish on every client, for low health"
	for _, flavour in ipairs({ "camelot", "vanilla", "tbc", "mists", "mainline" }) do
		run(scenario, { flavour = flavour, class = "ROGUE", known = { 1856 } }, function(ns, w)
			local entry = w.entry("combat-self_defense-vanish")
			if not entry then fail(scenario, flavour .. " has no Vanish") return end
			if entry.id ~= 1856 then fail(scenario, flavour .. " casts " .. tostring(entry.id)) end
			for _, id in ipairs(entry.row.ranks) do
				if id == 457437 then fail(scenario, flavour .. " counts a spell no rogue learns") end
			end
			if w.entry("combat-self_resource-vanish") then fail(scenario, flavour .. " offers it for low energy") end
		end)
	end
end

do
	local scenario = "third-moments: a priest is offered Power Word: Shield on every client"
	for _, flavour in ipairs({ "camelot", "vanilla", "tbc", "mists", "mainline" }) do
		run(scenario, { flavour = flavour, class = "PRIEST", known = { 17 } }, function(ns, w)
			if not w.entry(WARD) then fail(scenario, flavour .. " has none") end
		end)
	end
end

do
	-- Forever's and Classic Era's spell books are one; the effects of a few spells are
	-- hidden in a script on one of the two.
	local scenario = "third-moments: Forever and Classic Era each keep the cards the other's data shows"
	for _, spec in ipairs({ { "vanilla", "PALADIN", 19943, "combat-target_heal-flash-of-light" },
		{ "vanilla", "DRUID", 22812, "combat-self_defense-barkskin" },
		{ "camelot", "SHAMAN", 408521, "combat-target_heal-riptide" },
		{ "camelot", "SHAMAN", 408514, "combat-target_heal-earth-shield" },
		{ "camelot", "PRIEST", 2651, "combat-self_defense-elune-s-grace" } }) do
		run(scenario, { flavour = spec[1], class = spec[2], known = { spec[3] } }, function(ns, w)
			if not w.entry(spec[4]) then fail(scenario, spec[1] .. " lost " .. spec[4]) end
		end)
	end
end

do
	-- "Your resource is low" is your own bar: mana, rage, energy. A spell that gives chi,
	-- holy power or combo points, or that spends the bar, does nothing for it.
	local scenario = "third-moments: a low bar is answered by spells that fill it, and low health by defences"
	for _, spec in ipairs({ { "mists", "MONK", 116694, "combat-self_resource-surging-mist", false },
		{ "mainline", "ROGUE", 1966, "combat-self_resource-feint", false },
		{ "mainline", "ROGUE", 1966, "combat-self_defense-feint", true },
		{ "mainline", "PALADIN", 20473, "combat-self_resource-holy-shock", false },
		{ "tbc", "PALADIN", 25780, "combat-self_defense-righteous-fury", false },
		{ "mists", "DEATHKNIGHT", 47568, "combat-self_resource-empower-rune-weapon", true },
		{ "camelot", "WARRIOR", 2687, "combat-self_resource-bloodrage", true } }) do
		run(scenario, { flavour = spec[1], class = spec[2], known = { spec[3] } }, function(ns, w)
			if (w.entry(spec[4]) ~= nil) ~= spec[5] then
				fail(scenario, ("%s %s %s"):format(spec[1], spec[5] and "lost" or "offers", spec[4]))
			end
		end)
	end
end

do
	-- A spell that lands on nobody but you needs no target line: yours was dropped and
	-- handed back at every press.
	local scenario = "third-moments: a defence of your own takes no target away"
	for _, flavour in ipairs({ "camelot", "tbc", "mists", "mainline" }) do
		run(scenario, { flavour = flavour, class = "WARRIOR", known = { 871 } }, function(ns, w)
			w.on("combat-self_defense-shield-wall")
			local macro = w.slot("combat-self_defense-shield-wall").armedMacro
			if macro ~= "/stopcasting\n/cast Spell 871" then
				fail(scenario, flavour .. ": |" .. tostring(macro) .. "|")
			end
		end)
	end
end

---------------------------------------------------------------------------
-- memory
---------------------------------------------------------------------------

do
	-- A quarter of the Combat module's memory was the spells of games the player does
	-- not have.
	local scenario = "third-moments: the game keeps its own client's lists and no other's"
	Mock.ownClientOnly = true
	local clients = { "camelot", "vanilla", "tbc", "mists", "mainline" }
	-- Which clients each list has rows for (Foods.lua, Pets.lua, BeastFoods.lua).
	local lists = { MOMENT_SETS = clients, CONSUMABLES = clients, FOODS = { "camelot", "vanilla", "tbc", "mists" },
		PETS = { "camelot", "vanilla", "tbc" }, BEAST_FOODS = { "camelot", "vanilla", "tbc" } }
	for _, flavour in ipairs(clients) do
		run(scenario, { flavour = flavour, class = "PRIEST", known = { 17 } }, function(ns, w)
			for name, has in pairs(lists) do
				for client in pairs(ns[name] or {}) do
					if client ~= flavour then fail(scenario, ("%s keeps %s of %s"):format(flavour, name, client)) end
				end
				for _, client in ipairs(has) do
					if client == flavour and type((ns[name] or {})[client]) ~= "table" then
						fail(scenario, ("%s has no %s left"):format(flavour, name))
					end
				end
			end
			if not w.entry(WARD) then fail(scenario, flavour .. " offers no Power Word: Shield") end
		end)
	end
	Mock.ownClientOnly = nil
end
