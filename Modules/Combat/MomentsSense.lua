-- Manners -- the buttons for the moment, what they can tell (Modules/Combat/Moments.lua
-- builds the buttons; Modules/Combat/MomentsData.lua says what each waits for).
--
-- Every signal is Sense[name](slot, now) and answers one of
--     "yes"            plainly true
--     "no", why        plainly false; why is a constant English string for the log
--     "game", what     hidden by the client: slot.game = { kind, rawA, rawList }
--                      holds the hidden value for the CLIENT to paint the art from
--     "blind", what    hidden, and this client has no call that takes it
-- Evaluate walks a row's needs in order and stops at the first "no", so the
-- secret route is never taken when a plain fact already says no.
--
-- THE NAMING RULE for hidden values (tests/validate.py checks it, here and in
-- Moments.lua). Every local or field that may hold a value the client hides is
-- named raw<Something>, and a raw name may only be assigned, listed in a local
-- or return, put in a table constructor, or handed on as a bare call argument:
-- never next to ==, ~=, <, >, and, or, not, if, while, a dot, an index or
-- arithmetic. That is what stops `if rawName then`, which the test client
-- cannot make throw. A stored hidden value therefore lives in a positional
-- table ({ kind, rawA }) and is read back into another raw local.
--
-- What the client lets an addon do with a hidden value (Blizzard's own UI
-- source, github.com/Gethe/wow-ui-source, branch forever): ask its type();
-- hand it to Frame:SetAlphaFromBoolean or Frame:SetAlpha, to
-- C_CurveUtil.EvaluateColorValueFromBoolean, and take UnitHealthPercent or
-- UnitPowerPercent through a curve. Nothing else: no test, no comparison.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local plain = ns.plain
local issecretvalue = _G.issecretvalue
local InCombatLockdown = _G.InCombatLockdown
local function Secret(value)
	return issecretvalue ~= nil and issecretvalue(value) == true
end

local Sense = {}
ns.Sense = Sense

-- What this client can do, asked once (Sense.Probe).
local can = {}
Sense.can = can
-- Event names the frame accepted, and those it refused (Sense.ProbeEvents).
Sense.accepted, Sense.lacking = {}, {}
-- Paint kinds tried once, and those the game refused (and what it said).
local tried, refused = {}, {}
Sense.tried, Sense.refused = tried, refused
-- Whether the game's per-spell lock flag has been seen reading "not locked"
-- during a loss of control: only then may a locked flag veto Blink.
Sense.lockProven = false
-- When control was last lost (PLAYER_CONTROL_LOST), for a client that cannot
-- say what took it. Set by Moments.lua's events.
Sense.lostAt = nil
-- When the game last reported a loss of control on you (LOSS_OF_CONTROL_ADDED), for
-- the same guess where it has not said PLAYER_CONTROL_LOST yet.
Sense.locAt = nil
-- The fight, as Moments.lua knows it: set at the pull (when the lockdown may
-- not yet answer true) and cleared at the release.
Sense.fighting = false
-- Whether you are moving, kept by the two movement events while a row wants
-- them (Modules/Combat/Moments.lua).
Sense.moving = false
-- 1, or 100 where UnitHealthPercent answers in percent.
Sense.scale = 1

local MANA = 0
local UNSURE_SECONDS = 10

local function Profile()
	return ns.db and ns.db.profile
end

function Sense.Probe(frame)
	can.bool = type(frame.SetAlphaFromBoolean) == "function"
	local utils = _G.C_CurveUtil
	can.eval = type(utils) == "table" and type(utils.EvaluateColorValueFromBoolean) == "function"
	can.curve = type(utils) == "table" and type(utils.CreateCurve) == "function"
		and type(_G.Enum) == "table" and type(Enum.LuaCurveType) == "table"
	can.health = type(_G.UnitHealthPercent) == "function"
	can.power = type(_G.UnitPowerPercent) == "function"
end

-- Each event name the module may register is tried once, under pcall (an unknown
-- name throws), so one the client lacks can never abort a pull's registrations.
function Sense.ProbeEvents(frame, names)
	wipe(Sense.accepted)
	wipe(Sense.lacking)
	for _, name in ipairs(names) do
		local ok
		if name:find("^UNIT_") then
			ok = pcall(frame.RegisterUnitEvent, frame, name, "target")
		else
			ok = pcall(frame.RegisterEvent, frame, name)
		end
		if ok then
			frame:UnregisterEvent(name)
			Sense.accepted[name] = true
		else
			Sense.lacking[#Sense.lacking + 1] = name
		end
	end
end

-- Out of a fight, once a profile or a probe: whether health percent is a
-- fraction or a percent.
function Sense.ReadScale()
	Sense.scale = 1
	if type(_G.UnitHealthPercent) ~= "function" then return end
	local ok, value = pcall(_G.UnitHealthPercent, "player", false)
	value = ok and plain(value) or nil
	if type(value) == "number" and value > 1.5 then Sense.scale = 100 end
end

---------------------------------------------------------------------------
-- curves, all Linear, so nothing depends on how a Step curve snaps. The low one is 1 up
-- to the player's line and slopes to 0 SLOPE points over it: a bar that hovers at the line
-- leaves the card a little faded, never blinking. `steep` drops at the line itself, for a
-- card with a calm tile over it, which half faded would let the lit card through.
---------------------------------------------------------------------------

local curves = {}
local SLOPE = 4

function Sense.Curve(kind, threshold, steep)
	if not can.curve then return nil end
	local key = kind .. ":" .. tostring(threshold) .. ":" .. Sense.scale .. (steep and ":steep" or "")
	local made = curves[key]
	if made ~= nil then return made or nil end
	local t = (tonumber(threshold) or 20) / 100 * Sense.scale
	local over = steep and t or math.min(Sense.scale, t + SLOPE / 100 * Sense.scale)
	local ok, curve = pcall(function()
		local c = _G.C_CurveUtil.CreateCurve()
		c:SetType(Enum.LuaCurveType.Linear)
		c:AddPoint(0, 1)
		c:AddPoint(steep and math.max(0, t - 0.001 * Sense.scale) or t, 1)
		c:AddPoint(over, 0)
		if over < Sense.scale then c:AddPoint(Sense.scale, 0) end
		return c
	end)
	curves[key] = ok and curve or false
	return ok and curve or nil
end

function Sense.HighCurve(kind, threshold)
	local key = "high:" .. kind .. ":" .. tostring(threshold) .. ":" .. Sense.scale
	local made = curves[key]
	if made ~= nil then return made or nil end
	local t = (tonumber(threshold) or 20) / 100 * Sense.scale
	local edge = 0.001 * Sense.scale
	local ok, curve = pcall(function()
		local c = _G.C_CurveUtil.CreateCurve()
		c:SetType(Enum.LuaCurveType.Linear)
		c:AddPoint(0, 0)
		c:AddPoint(math.max(0, t - edge), 0)
		c:AddPoint(t, 1)
		c:AddPoint(Sense.scale, 1)
		return c
	end)
	curves[key] = ok and curve or false
	return ok and curve or nil
end

---------------------------------------------------------------------------
-- painting from a hidden value: the client's own calls, tried once per kind
---------------------------------------------------------------------------

local function PaintCall(inner, kind, rawA, held, count)
	if kind == "not" then
		if type(rawA) ~= "boolean" then error("not a boolean", 0) end
		inner:SetAlphaFromBoolean(rawA, 0, 1)
	elseif kind == "is" then
		if type(rawA) ~= "boolean" then error("not a boolean", 0) end
		inner:SetAlphaFromBoolean(rawA, 1, 0)
	elseif kind == "num" then
		if type(rawA) ~= "number" then error("not a number", 0) end
		inner:SetAlpha(rawA)
	elseif kind == "any" then
		local acc = 0
		for i = 1, count or 0 do
			local rawSteal = held[i]
			if type(rawSteal) == "boolean" then
				acc = _G.C_CurveUtil.EvaluateColorValueFromBoolean(rawSteal, 1, acc)
			end
		end
		inner:SetAlpha(acc)
	elseif kind == "own" then
		-- Always lit: while the buff is up the game covers it (OwnTile.lua).
		inner:SetAlpha(1)
	elseif kind == "box" then
		-- Nothing of ours: the game draws the card itself while it is needed (NeedBox.lua).
		inner:SetAlpha(0)
	end
end

-- The first use of each kind in a session goes through one pcall (a call handed
-- a possibly hidden value); when it fails the kind is marked refused, one trail
-- line says which call the game refused, and the signal answers "blind" from
-- then on. After one success the calls are direct.
function Sense.Paint(inner, kind, rawA, held, count)
	if refused[kind] then return false end
	if tried[kind] then
		PaintCall(inner, kind, rawA, held, count)
		return true
	end
	local ok, err = pcall(PaintCall, inner, kind, rawA, held, count)
	tried[kind] = true
	if not ok then
		refused[kind] = tostring(err)
		ns.Trail("fight", "the game refused " .. kind .. " paint: " .. tostring(err))
		return false
	end
	return true
end

-- Whether the game can be handed a hidden value of this kind to paint.
local function CanPaint(kind)
	if refused[kind] then return false end
	if kind == "not" or kind == "is" then return can.bool == true end
	if kind == "any" then return can.eval == true end
	return true
end

---------------------------------------------------------------------------
-- the signals
---------------------------------------------------------------------------

-- In a fight (Moments.lua says so at the pull, before the lockdown answers).
function Sense.fight()
	if plain(UnitIsDeadOrGhost("player")) == true then return "no", "you are dead" end
	if Sense.fighting or InCombatLockdown() then return "yes" end
	return "no", "not in a fight"
end

-- A spell's cooldown, by the client's own figures: isActive (a plain boolean or
-- nil), start, duration. Where C_Spell has none, the older call's numbers.
local function Cool(id)
	local spellApi = _G.C_Spell
	if type(spellApi) == "table" and type(spellApi.GetSpellCooldown) == "function" then
		local rec = plain(spellApi.GetSpellCooldown(id))
		if type(rec) == "table" then
			return plain(rec.isActive), plain(rec.startTime), plain(rec.duration)
		end
		return nil, nil, nil
	end
	if type(_G.GetSpellCooldown) == "function" then
		local start, duration = _G.GetSpellCooldown(id)
		return nil, plain(start), plain(duration)
	end
	return nil, nil, nil
end

-- Whether the spell's own cooldown is running: true, false, or nil where the
-- game's figures say nothing. isOnGCD is never read here: only the cooldown
-- event's handler reads it (slot.onGCD), because the game says not to trust it
-- anywhere else.
local function Cooling(slot, id, now)
	local active, start, duration = Cool(id)
	if active == false then
		slot.readyAt = nil
		return false
	end
	if active == true then
		if slot.onGCD == false then return true end
		if slot.onGCD == true then return false end
	end
	if type(start) == "number" and type(duration) == "number" then
		if duration > 1.5 then return start + duration > now end
		return false
	end
	return nil
end
Sense.Cooling = Cooling
Sense.Cool = Cool

-- The global cooldown has a spell of its own whose cooldown record is the
-- global one's (61304): read by the same plain calls as any cooldown.
local GCD_SPELL = 61304
-- The longest the global cooldown lasts.
local GCD_MAX = 1.5

-- Whether the global cooldown is running now: true (and its plain end where the
-- game gives the figures), false, or nil where the game says nothing readable.
local function GcdRunning(now)
	local active, start, duration = Cool(GCD_SPELL)
	local stop
	if type(start) == "number" and type(duration) == "number" then stop = start + duration end
	if active == true then return true, stop end
	if stop then
		if duration > 0 and duration <= GCD_MAX and stop > now then return true, stop end
		return false
	end
	if active == false then return false end
	return nil
end

-- Whether a spell's only wait is the global cooldown: Manners' own clock for it
-- (a cast of ours, or a cooldown seen running at the pull) says a real cooldown
-- runs; else the global cooldown must be running and the spell's own wait, where
-- its figures are plain, must end with it. Where the figures are hidden the
-- global cooldown running is the answer. Where the game says nothing of the global
-- cooldown (Classic Era and Burning Crusade have no spell 61304; Clicks.lua reads
-- round it too), the spell's own plain wait is asked: no longer than one is one.
local function OnlyGcd(slot, now)
	if slot.readyAt and now < slot.readyAt then return false end
	-- slot.onGCD is not asked: a wand's shot reads false under the global cooldown
	-- alone. A real cooldown of yours is on Manners' clock above (your cast, or the pull).
	local running, gcdEnd = GcdRunning(now)
	if running == false then return false end
	local _, start, duration = Cool(slot.id)
	if type(start) == "number" and type(duration) == "number" then
		if gcdEnd then return start + duration <= gcdEnd + 0.05 end
		return duration <= GCD_MAX
	end
	return running == true
end
Sense.OnlyGcd = OnlyGcd

-- For /manners debug: whether the global cooldown can be read, and is running.
function Sense.GcdWord()
	local running = GcdRunning(_G.GetTime())
	if running == nil then return "unreadable" end
	return running and "running" or "not running"
end

-- The game's lock on one spell under a loss of control (a stun, a silence, a school shut
-- out): true, false or nil where it says nothing.
local function LockRead(id)
	local spellApi = _G.C_Spell
	if type(spellApi) ~= "table" or type(spellApi.GetSpellLossOfControlCooldownInfo) ~= "function" then return nil end
	local rec = plain(spellApi.GetSpellLossOfControlCooldownInfo(id))
	if type(rec) ~= "table" then return nil end
	return plain(rec.isActive)
end

-- Whether that lock is plainly on the card's spell. Asked of every one but those that end
-- the loss of control, which Sense.stuck judges.
local function ShutOut(slot)
	return slot.id ~= nil and not slot.row.breaks and LockRead(slot.id) == true
end

function Sense.ready(slot, now)
	if ShutOut(slot) then return "no", "you cannot cast it now" end
	local cooling = Cooling(slot, slot.id, now)
	if cooling == true then
		-- Every action lights under the global cooldown alone: a wait of a second
		-- and a half (a wand's shot starts one) is no reason to take a needed card
		-- down and up again.
		if OnlyGcd(slot, now) then return "yes" end
		return "no", "cooling down"
	end
	if cooling == false then return "yes" end
	-- Nothing readable: Manners' own clock, begun by your own cast.
	if slot.readyAt and now < slot.readyAt then return "no", "cooling down" end
	return "yes"
end

function Sense.usable(slot)
	-- A row with no cooldown of its own to ask for: your own buffs, Slow Fall.
	if not (slot.needs and slot.needs.ready) and ShutOut(slot) then return "no", "you cannot cast it now" end
	local spellApi = _G.C_Spell
	local check = type(spellApi) == "table" and spellApi.IsSpellUsable or _G.IsUsableSpell
	if type(check) ~= "function" then return "yes" end
	local usable, noMana = check(slot.id)
	usable, noMana = plain(usable), plain(noMana)
	if usable == false then
		if noMana == true then return "no", "not enough mana" end
		return "no", "the game says it cannot be cast now"
	end
	return "yes"
end

function Sense.enemy()
	if plain(UnitExists("target")) ~= true then return "no", "no target" end
	if type(UnitCanAttack) ~= "function" or plain(UnitCanAttack("player", "target")) ~= true then return "no", "your target is not hostile" end
	if plain(UnitIsDeadOrGhost("target")) == true then return "no", "your target is dead" end
	return "yes"
end

-- A spell that does the row's work only with a glyph (row.glyph: Mists' Shield
-- Slam), by the client's own list of the ones you wear: each socket's fourth
-- answer is its glyph's spell (Blizzard_GlyphUI.lua, classic branch). Asked at
-- each look, since a glyph is changed without a word from the spell book. A
-- client that has no such list says nothing against it.
function Sense.glyphed(slot)
	local count, socket = _G.GetNumGlyphSockets, _G.GetGlyphSocketInfo
	if type(count) ~= "function" or type(socket) ~= "function" then return "yes" end
	local n = plain(count())
	if type(n) ~= "number" or n < 1 then return "yes" end
	for i = 1, n do
		local _, _, _, spell = socket(i)
		if plain(spell) == slot.row.glyph then return "yes" end
	end
	return "no", "its glyph is not on"
end

-- Your target is somebody else: a spell that cannot be cast on yourself.
function Sense.notself()
	if type(UnitIsUnit) == "function" then
		if plain(UnitIsUnit("target", "player")) == true then return "no", "your target is you" end
		return "yes"
	end
	local mine, theirs = plain(UnitGUID("player")), plain(UnitGUID("target"))
	if type(mine) ~= "string" or type(theirs) ~= "string" then return "blind", "whether your target is you" end
	if mine == theirs then return "no", "your target is you" end
	return "yes"
end

-- Your target is in your party or raid: Divine Intervention takes no other, nor do
-- Power Word: Shield and Blessing of Protection on the older clients. A spell that
-- may go on yourself does so alone too (notself stands before this for one that may
-- not), and a member's pet is of the group, except for Intervention (row.players),
-- which costs your life.
function Sense.ingroup(slot)
	if type(UnitIsUnit) == "function" and plain(UnitIsUnit("target", "player")) == true then return "yes" end
	if plain(UnitInParty("target")) == true or plain(UnitInRaid("target")) ~= nil then return "yes" end
	if slot and slot.row.players then return "no", "your target is not in your group" end
	local inParty, inRaid = _G.UnitPlayerOrPetInParty, _G.UnitPlayerOrPetInRaid
	if type(inParty) == "function" and plain(inParty("target")) == true
		or type(inRaid) == "function" and plain(inRaid("target")) == true then return "yes" end
	return "no", "your target is not in your group"
end

function Sense.friendly()
	if plain(UnitExists("target")) ~= true then return "no", "no target" end
	if type(UnitCanAssist) ~= "function" or plain(UnitCanAssist("player", "target")) ~= true then
		return "no", "your target is not friendly"
	end
	if plain(UnitIsDeadOrGhost("target")) == true then return "no", "your target is dead" end
	if plain(UnitIsConnected("target")) == false then return "no", "your target is offline" end
	return "yes"
end

-- A cast or a channel on the target. The first return that names one wins; its
-- hidden flag, spell id and name are kept in slot.castInfo for `interruptible`.
function Sense.casting(slot)
	if slot.castOn == false then return "no", "your target is not casting" end
	local rawName, _, _, _, _, _, _, rawNotInt, rawId = UnitCastingInfo("target")
	if type(rawName) == "nil" then
		rawName, _, _, _, _, _, rawNotInt, rawId = UnitChannelInfo("target")
	end
	if type(rawName) == "nil" then
		slot.castInfo = nil
		return "no", "your target is not casting"
	end
	slot.castInfo = { rawNotInt, rawId, rawName }
	return "yes"
end

-- Casts your interrupts did nothing to: a creature immune to them, or a cast the
-- game will not let be interrupted, which Forever does not say (the flag above is
-- secret there). Kept by the creature AND the spell (SpellKey), so the boss's other
-- casts light as ever: two interrupts that went off at a cast under way while it kept
-- casting, and the card stays dark for that spell for a minute after the last (for
-- twenty seconds where the game names no spell, when it stands for all of them), or
-- until the fight ends (Moments.lua, Release, wipes it). A dodge, a parry or a resist
-- counts as one, which is why it takes two. A cast you do interrupt clears its own
-- count. Players never.
Sense.immune = {}
Sense.IMMUNE_AFTER = 2
local KNOWN_SECONDS, HIDDEN_SECONDS = 60, 20

local function SpellKey(rawId, rawName)
	local id, name = plain(rawId), plain(rawName)
	if type(id) == "number" then return tostring(id), KNOWN_SECONDS end
	if type(name) == "string" and name ~= "" then return name, KNOWN_SECONDS end
	return "a cast it would not name", HIDDEN_SECONDS
end

-- How often your interrupts did nothing to this creature's cast lately; and the name
-- the count is kept under.
function Sense.Misses(key, rawId, rawName, now)
	local spell, keep = SpellKey(rawId, rawName)
	local memo = key .. ": " .. spell
	local kept = Sense.immune[memo]
	if kept and now - kept.at >= keep then
		Sense.immune[memo] = nil
		kept = nil
	end
	return kept and kept.count or 0, memo
end

-- The creature's GUID where the client gives it plainly: one mob of a pack,
-- never the others of its name. Its name only where the GUID is withheld.
function Sense.TargetKey()
	if plain(UnitIsPlayer("target")) ~= false then return nil end
	local guid = plain(UnitGUID("target"))
	if type(guid) == "string" and guid ~= "" then return guid end
	local name = plain(UnitName("target"))
	if type(name) == "string" and name ~= "" then return name end
	-- Both withheld (WoW Forever and retail, for whatever is no player nor yours): this
	-- target, for as long as it stays your target.
	return "this target " .. Sense.targets
end
-- How many targets you have had: Moments.lua counts each PLAYER_TARGET_CHANGED.
Sense.targets = 0

-- A cast may already have been replaced when the timer runs, even if we
-- missed its stop and the next start. Keep only the details the client gives
-- plainly. With all details hidden we still have the events and the kind.
local function CurrentCast()
	local rawName, _, _, rawStart, _, _, _, _, rawId = UnitCastingInfo("target")
	local channel = type(rawName) == "nil"
	if channel then
		rawName, _, _, rawStart, _, _, _, rawId = UnitChannelInfo("target")
	end
	if type(rawName) == "nil" then return nil end
	return channel, plain(rawStart), plain(rawId), plain(rawName)
end

-- UNIT_SPELLCAST_SUCCEEDED of one of your interrupts, in a fight, at a target
-- that was casting: looked at again in a moment.
function Sense.InterruptTried(now)
	local key = Sense.TargetKey()
	if not key then return end
	-- Only at a cast under way: one begun after the press is no answer.
	local channel, start, id, name = CurrentCast()
	if channel == nil then return end
	-- The GUID too, where it is plain: two of a pack share a name, and a miss on
	-- one must not be charged to another tabbed to meanwhile.
	local try = { key = key, at = now, guid = plain(UnitGUID("target")),
		channel = channel, start = start, id = id, name = name }
	Sense.try = try
	local timer = _G.C_Timer
	if type(timer) ~= "table" or type(timer.After) ~= "function" then return end
	timer.After(0.8, function() ns.Guard("moments immune", Sense.InterruptJudged, try) end)
end

-- The target's cast was interrupted: whatever you tried worked.
function Sense.InterruptLanded(now)
	local try = Sense.try
	if try and now - try.at < 1.5 then
		try.landed = true
		local _, memo = Sense.Misses(try.key, try.id, try.name, now)
		Sense.immune[memo] = nil
	end
end

function Sense.InterruptJudged(try)
	if Sense.try ~= try then return end
	Sense.try = nil
	if try.landed or Sense.TargetKey() ~= try.key then return end
	local guid = plain(UnitGUID("target"))
	if type(try.guid) == "string" and type(guid) == "string" and guid ~= try.guid then return end
	local channel, start, id, name = CurrentCast()
	if channel ~= try.channel then return end
	if start and try.start and start ~= try.start then return end
	if id and try.id and id ~= try.id then return end
	if name and try.name and name ~= try.name then return end
	local now = _G.GetTime()
	local misses, memo = Sense.Misses(try.key, try.id, try.name, now)
	Sense.immune[memo] = { count = misses + 1, at = now }
	if misses + 1 == Sense.IMMUNE_AFTER and type(ns.Trail) == "function" then
		ns.Trail("moments", "interrupts do nothing to " .. memo .. ": the interrupt card stays dark for it")
		-- Dark now, not at the next cast event.
		if type(Sense.Rejudge) == "function" then Sense.Rejudge("interruptible") end
	end
end

-- Whether the client's own spell data (UninterruptibleData.lua: no silence
-- prevention, so no interrupt stops it) knows this cast: by its spell id where
-- the client gives it plainly, else by its English name. A plain id the table
-- lacks is an answer too: the name is not asked.
local function DataUninterruptible(info)
	local rawId, rawName = info[2], info[3]
	if type(rawId) == "number" and not Secret(rawId) then
		return (ns.UNINTERRUPTIBLE or {})[plain(rawId)] == true, "id"
	end
	local byName = ns.UNINTERRUPTIBLE_NAMES
	if byName and type(rawName) == "string" and not Secret(rawName) then
		return byName[plain(rawName)] == true, "name"
	end
	return false, nil
end

-- Whether the cast can be stopped. Where the flag is hidden (WoW Forever, retail) it is
-- handed to the game, which paints the card away for a cast nobody can interrupt. The
-- cast itself is known, so where the game says nothing, or will not paint, the card is lit.
function Sense.interruptible(slot, now)
	local info = slot.castInfo
	local rawNotInt, rawId, rawName
	if info then rawNotInt, rawId, rawName = info[1], info[2], info[3] end
	local key = Sense.TargetKey()
	if key and next(Sense.immune) ~= nil and Sense.Misses(key, rawId, rawName, now or _G.GetTime()) >= Sense.IMMUNE_AFTER then
		return "no", "your interrupts did nothing to it"
	end
	if slot.flip == true then return "yes" end
	if slot.flip == false then return "no", "it cannot be interrupted" end
	if info and (Secret(rawNotInt) or type(rawNotInt) == "nil") then
		local no, route = DataUninterruptible(info)
		Sense.interruptRoute = route or "hidden"
		if no then return "no", "it cannot be interrupted" end
	end
	local shape = type(rawNotInt)
	if Secret(rawNotInt) then
		if shape == "boolean" and CanPaint("not") then
			slot.game = { "not", rawNotInt }
			return "game", "whether it can be interrupted"
		end
		return "yes"
	end
	if shape == "nil" then return "yes" end
	if shape ~= "boolean" then return "blind", "whether it can be interrupted" end
	if plain(rawNotInt) == true then return "no", "it cannot be interrupted" end
	return "yes"
end

function Sense.inrange(slot)
	local spellApi = _G.C_Spell
	local check = type(spellApi) == "table" and spellApi.IsSpellInRange
	local range
	if type(check) == "function" then range = plain(check(slot.id, "target")) end
	if range == nil and slot.name and type(_G.IsSpellInRange) == "function" then
		range = plain(_G.IsSpellInRange(slot.name, "target"))
	end
	if range == false or range == 0 then return "no", "out of range" end
	return "yes"
end

-- The share of mana, rage or energy an action lights at: its own (moments.manaBy, by the
-- row's key), else the row's own start (Read Leyline: half), else the one for them all.
function Sense.ManaLine(row)
	local db = Profile()
	local by = db and db.moments and db.moments.manaBy
	local own = type(by) == "table" and tonumber(by[row.key]) or nil
	if own and own > 0 and own < 100 then return own end
	return row.manaLine or db and db.moments and tonumber(db.moments.mana) or 20
end

-- And the share of health.
function Sense.HealthLine(row)
	local db = Profile()
	local by = db and db.moments and db.moments.healthBy
	local own = type(by) == "table" and tonumber(by[row.key]) or nil
	if own and own > 0 and own < 100 then return own end
	return db and db.moments and tonumber(db.moments.health) or 20
end

-- A lit card goes out only this far over its line, or a bar that hovers at it would flicker.
local HYSTERESIS = 3

-- Your health or mana under the share the settings say. Plain numbers decide;
-- where the game hides them, the game's own percent call evaluated through a
-- curve paints the art ("num": the value is already 1 when the moment is on).
local function LowAt(slot, unit, which)
	local threshold = which == "health" and Sense.HealthLine(slot.row) or Sense.ManaLine(slot.row)
	local power = 0
	if which == "power" and type(UnitPowerType) == "function" then
		local raw = plain(UnitPowerType(unit))
		if type(raw) == "number" then power = raw end
	end
	local cur, max
	if which == "health" then
		cur, max = UnitHealth(unit), UnitHealthMax(unit)
	elseif which == "power" then
		cur, max = UnitPower(unit, power), UnitPowerMax(unit, power)
	else
		cur, max = UnitPower(unit, MANA), UnitPowerMax(unit, MANA)
	end
	cur, max = plain(cur), plain(max)
	-- A bar of zero is no low bar (a monk outside the healing spec has no mana).
	if type(max) == "number" and max == 0 then return "no", "you have no mana" end
	if type(cur) == "number" and type(max) == "number" and max > 0 then
		if cur / max * 100 < threshold + (slot.state == "lit" and HYSTERESIS or 0) then return "yes" end
		return "no", which == "health" and "your health is not low" or "your mana is not low"
	end
	local percent = which == "health" and can.health or can.power
	local curve = percent and Sense.Curve(which, threshold, slot.tiled == true)
	if not curve then return "blind", "your " .. which end
	local rawPct
	if which == "health" then
		rawPct = _G.UnitHealthPercent(unit, false, curve)
	else
		rawPct = _G.UnitPowerPercent(unit, which == "power" and power or MANA, false, curve)
	end
	if type(rawPct) == "nil" then return "blind", "your " .. which end
	if Secret(rawPct) then
		slot.game = { "num", rawPct }
		return "game", "your " .. which .. " is hidden"
	end
	local value = plain(rawPct)
	if type(value) ~= "number" then return "blind", "your " .. which end
	-- The curve is 1 at the line and under it, and slopes away over it.
	if value >= 0.999 then return "yes" end
	return "no", which == "health" and "your health is not low" or "your mana is not low"
end
function Sense.lowhealth(slot) return LowAt(slot, "player", "health") end
function Sense.lowmana(slot) return LowAt(slot, "player", "mana") end
function Sense.lowpower(slot) return LowAt(slot, "player", "power") end
function Sense.friendlowhealth(slot) return LowAt(slot, "target", "health") end

function Sense.healthabove(slot)
	local cur, max = plain(UnitHealth("player")), plain(UnitHealthMax("player"))
	local threshold = Sense.HealthLine(slot.row)
	if type(cur) == "number" and type(max) == "number" and max > 0 then
		local line = threshold - (slot.state == "lit" and HYSTERESIS or 0)
		return cur / max * 100 >= line and "yes" or "no", "your health is too low"
	end
	local curve = can.health and Sense.HighCurve("health", threshold)
	if not curve or type(_G.UnitHealthPercent) ~= "function" then return "blind", "your health" end
	local raw = _G.UnitHealthPercent("player", false, curve)
	if Secret(raw) then
		slot.game = { "num", raw }
		return "game", "your health is hidden"
	end
	local value = plain(raw)
	if type(value) ~= "number" then return "blind", "your health" end
	return value >= 0.5 and "yes" or "no", "your health is too low"
end

local GROUP_UNITS = { "player", "party1", "party2", "party3", "party4" }
for i = 1, 40 do GROUP_UNITS[#GROUP_UNITS + 1] = "raid" .. i end

-- Your own subgroup in the raid, or nil.
local function OwnGroup(count)
	if type(_G.GetRaidRosterInfo) ~= "function" then return nil end
	for i = 1, count do
		if plain(_G.UnitIsUnit("raid" .. i, "player")) == true then
			local _, _, subgroup = _G.GetRaidRosterInfo(i)
			subgroup = plain(subgroup)
			return type(subgroup) == "number" and subgroup or nil
		end
	end
end

-- Somebody of your group plainly measured out of a heal's reach. Never asked of you.
local function FarOff(unit)
	local reach = _G.UnitInRange
	if type(reach) ~= "function" or unit == "player" or plain(_G.UnitIsUnit(unit, "player")) == true then return false end
	local near, checked = reach(unit)
	return plain(near) == false and plain(checked) == true
end

-- Somebody low who is out of reach is passed over; with nobody else low the reason is
-- one that passes by itself (Moments.lua, PENDING), so whoever walks in is seen.
function Sense.partylowhealth(slot)
	local count = (type(GetNumGroupMembers) == "function" and plain(GetNumGroupMembers())) or 0
	local raid = type(IsInRaid) == "function" and plain(IsInRaid()) == true
	local own = raid and slot.row.partyOnly == true and OwnGroup(math.min(count, 40)) or nil
	-- The raid's tokens name you too. Your five are the party's own where the raid's list
	-- would not say which five is yours.
	local first, last = 0, count > 0 and math.min(count, 5) or 1
	if raid then
		if slot.row.partyOnly == true and not own then last = 5 else first, last = 5, math.min(count, 40) end
	end
	local hidden, far = false, false
	for i = 1, last do
		local unit, mine = GROUP_UNITS[first + i], true
		if own then
			local _, _, subgroup = _G.GetRaidRosterInfo(i)
			mine = plain(subgroup) == own
		end
		if mine and plain(UnitExists(unit)) == true and plain(UnitIsDeadOrGhost(unit)) ~= true
			and plain(UnitIsConnected(unit)) ~= false then
			local verdict = LowAt(slot, unit, "health")
			if verdict == "yes" then
				if not FarOff(unit) then return "yes" end
				far = true
			elseif verdict == "game" then
				hidden, slot.game = true, nil
			end
		end
	end
	if hidden then return "blind", "the group's health values" end
	if far then return "no", "whoever is low is out of reach" end
	return "no", "nobody in your group is low on health"
end

local function WornWalk(unit, ids)
	local read = _G.C_UnitAuras.GetUnitAuraBySpellID
	for i = 1, #ids do
		local aura = read(unit, ids[i])
		if Secret(aura) then return nil end
		if type(aura) == "table" then return true end
	end
	return false
end

-- Whether a unit wears one of these auras: true plainly; nil where the client would not
-- say; false where it answered with nothing, which is also how it answers of an aura it
-- hides (SecretPredicatesDocumentation.lua, RequiresNonSecretAura). One pcall a walk, a
-- restricted aura read.
local function Worn(unit, ids)
	local auras = _G.C_UnitAuras
	if type(auras) ~= "table" or type(auras.GetUnitAuraBySpellID) ~= "function" then return nil end
	local ok, worn = ns.safecallok(WornWalk, unit, ids or {})
	if ok then return worn end
	return nil
end

-- The protection is not on you already. Where the client hides it the game shows it, with
-- a calm tile over the card (OwnTile.lua, row.tile), and only the moment the aura takes to
-- land is waited for. With no tile, right after your own cast it is taken to be on you, or
-- a card with no cooldown to go dark by (Mana Shield) stayed lit and every press paid for
-- the same shield again: for as long as it lasts, where that is shorter (row.lasts: Shield
-- Block's seven seconds).
function Sense.missingown(slot)
	local since = slot.castAt and GetTime() - slot.castAt
	if slot.tiled and Sense.MaybeHidden(slot.id) then
		if since and since < Sense.TILE_SECONDS then return "no", "you cast it a moment ago" end
		slot.game = { "own" }
		return "game", "whether the protection is on you"
	end
	local worn = Worn("player", slot.row.ranks)
	if worn == nil then return "blind", "your auras" end
	if worn then return "no", "the protection is already on you" end
	if since and since < (slot.row.lasts or Sense.HELD_SECONDS) and Sense.MaybeHidden(slot.id) then
		return "no", "you cast it a moment ago"
	end
	return "yes"
end
Sense.TILE_SECONDS = 1
Sense.HELD_SECONDS = 30

---------------------------------------------------------------------------
-- your own buff, gone (the "My own buffs" cards)
--
-- Three routes, chosen per row when it is armed (Sense.OwnArm):
--   plain  the worn rank is read by id each look. Every client that never
--          withholds auras; on Forever and retail only a family whose every rank
--          the client calls NeverSecret. One pcall round the read (a restricted
--          aura read). A table is "up"; nothing, where no rank may be hidden, is
--          "gone"; anything else is blind (dark).
--   watch  a rank the client withholds in a fight. Out of a fight (the peace
--          UNIT_AURA, and the pull before the lockdown) the aura is read and its
--          instance and end time kept as slot.own. In the fight it is gone when
--          the pull's read was plainly empty, when a player UNIT_AURA's removed
--          list (never a secret one) names the kept instance, or when the clock
--          reaches the end time. Otherwise the game shows it, where it will (OwnTile.lua:
--          the lit card under a tile of the game's own, which goes with the buff); where
--          it will not, the record alone answers, and with no record it is blind.
--   recast your own cast of a rank, or one the game will not name just after a
--          press (Moments.lua, Answers), starts
--          the clock again and clears "gone" (Sense.OwnRecast). The game says what
--          became of the instance, just before the cast or just after: an update
--          keeps it, a removal with a new one replaces it.
---------------------------------------------------------------------------

local FOUND = {}
-- How far apart your own cast and the game's word on its aura may come, seconds.
local RECAST_WINDOW = 1

local function Withholds()
	local flavour = ns.Flavour
	return flavour ~= nil and flavour.family == "modern"
end

-- Whether a rank's aura may be hidden just now: only a plain false says no.
local function MaybeHidden(id)
	local secrets = _G.C_Secrets
	local ask = type(secrets) == "table" and secrets.ShouldSpellAuraBeSecret or nil
	if type(ask) ~= "function" then return Withholds() end
	return plain(ask(id)) ~= false
end
Sense.MaybeHidden = MaybeHidden

-- Under one pcall: "up" (FOUND holds the aura's facts), "gone" or "blind".
-- `first` is the rank last seen worn, read ahead of the rest.
-- `mine`: only an aura of yours counts (Aspect of the Pack another hunter put on you
-- is blind, as is a source the game hides).
local function ReadOwn(ids, first, found, mine)
	local auras = _G.C_UnitAuras
	local read = type(auras) == "table" and auras.GetUnitAuraBySpellID or nil
	if type(read) ~= "function" then return "blind" end
	found.id, found.instance, found.endsAt, found.duration = nil, nil, nil, nil
	for i = 0, #ids do
		local id
		if i == 0 then id = first else id = ids[i] end
		if id and (i == 0 or id ~= first) then
			local aura = read("player", id)
			if Secret(aura) then return "blind" end
			if type(aura) == "table" then
				if mine then
					local src = plain(aura.sourceUnit)
					if not (type(src) == "string" and _G.UnitIsUnit(src, "player") == true) then return "blind" end
				end
				found.id = id
				found.instance = plain(aura.auraInstanceID)
				local ends = plain(aura.expirationTime)
				if type(ends) == "number" and ends > 0 then found.endsAt = ends end
				local length = plain(aura.duration)
				if type(length) == "number" and length > 0 then found.duration = length end
				return "up"
			end
		end
	end
	for i = 1, #ids do
		if MaybeHidden(ids[i]) then return "blind" end
	end
	return "gone"
end

-- The game's word on how secret each rank's aura is, and whether none ever is.
function Sense.OwnLevels(ids)
	local secrets = _G.C_Secrets
	local ask = type(secrets) == "table" and secrets.GetSpellAuraSecrecy or nil
	local enum = _G.Enum
	local never = type(enum) == "table" and type(enum.SecrecyLevel) == "table" and enum.SecrecyLevel.NeverSecret or nil
	local levels, plainAll = {}, true
	for i, id in ipairs(ids) do
		local level
		if type(ask) == "function" then level = ns.safecall(ask, id) end
		levels[i] = level == nil and "?" or level
		if Withholds() and (never == nil or level ~= never) then plainAll = false end
	end
	return levels, plainAll
end

-- Armed out of a fight: the ids the row watches (every rank of its family), the
-- route, and each rank's secrecy level for /manners debug.
function Sense.OwnArm(slot, now)
	local ids = slot.row.watch or slot.row.ranks or {}
	slot.ownIds = ids
	local plainAll
	slot.ownSecrecy, plainAll = Sense.OwnLevels(ids)
	slot.ownRoute = plainAll and "plain" or "watch"
	if not slot.own or slot.ownRow ~= slot.row then slot.own = {} end
	slot.ownRow = slot.row
	if slot.ownRoute == "watch" and not InCombatLockdown() then Sense.OwnWatch(slot, now) end
end

-- A read of the buff for the record: out of a fight and at the pull, before the
-- lockdown. A refused or hidden read leaves the record as it was.
function Sense.OwnWatch(slot, now)
	local own = slot.own
	if not own or slot.ownRoute ~= "watch" then return end
	local ok, status = ns.safecallok(ReadOwn, slot.ownIds, own.worn, FOUND, slot.row.mine)
	if not ok then return end
	if status == "up" then
		own.worn = FOUND.id
		own.instance, own.endsAt = FOUND.instance, FOUND.endsAt
		own.duration = FOUND.duration or own.duration
		own.gone = false
	elseif status == "gone" then
		own.instance, own.endsAt, own.gone = nil, nil, true
	end
end

local function Listed(ids, id)
	for _, each in ipairs(ids) do
		if each == id then return true end
	end
	return false
end

-- One player UNIT_AURA in a fight: the kept instance in a plain removed list
-- is the buff gone; a secret list is never read; the one aura added just after
-- a recast is the new instance.
function Sense.OwnAura(slot, info, now)
	local own = slot.own
	if not own or slot.ownRoute ~= "watch" then return end
	info = plain(info)
	if type(info) ~= "table" then return end
	local added = plain(info.addedAuras)
	local removed = plain(info.removedAuraInstanceIDs)
	local updated = plain(info.updatedAuraInstanceIDs)
	if type(updated) == "table" and (own.instance or own.recast) then
		for i = 1, #updated do
			local id = plain(updated[i])
			if id ~= nil and id == own.instance then
				own.freshAt, own.kept = now, nil
			elseif id ~= nil and id == own.recast and own.adoptUntil and now <= own.adoptUntil then
				-- Cast again while it was up: the same instance, refreshed.
				own.instance, own.recast, own.adoptUntil = id, nil, nil
			end
		end
	end
	if own.instance and type(removed) == "table" then
		for i = 1, #removed do
			if plain(removed[i]) == own.instance then
				-- Another rank put on in the same breath is the buff replaced, not gone.
				local swapped = false
				if type(added) == "table" then
					for j = 1, #added do
						local aura = plain(added[j])
						if type(aura) == "table" then
							local spell = plain(aura.spellId)
							local src = plain(aura.sourceUnit)
							if spell ~= nil and Listed(slot.ownIds, spell) and (not slot.row.mine
								or (type(src) == "string" and plain(_G.UnitIsUnit(src, "player")) == true)) then
								swapped = true
								own.instance = plain(aura.auraInstanceID)
								local ends, length = plain(aura.expirationTime), plain(aura.duration)
								own.endsAt = type(ends) == "number" and ends > 0 and ends or nil
								own.duration = type(length) == "number" and length > 0 and length or nil
								own.worn, own.gone, own.adoptUntil = spell, false, nil
								own.freshAt = now
							end
						end
					end
				end
				if not swapped and own.kept and now - own.kept <= RECAST_WINDOW then
					-- Just cast again: replaced, and the new one is still to be named.
					own.instance, own.adoptUntil, own.kept = nil, own.kept + RECAST_WINDOW, nil
				elseif not swapped then
					own.instance, own.endsAt, own.gone = nil, nil, true
				end
				break
			end
		end
	end
	if own.adoptUntil then
		if now > own.adoptUntil then
			own.adoptUntil = nil
		elseif type(added) == "table" and #added == 1 then
			local aura = plain(added[1])
			if type(aura) == "table" then
				local instance = plain(aura.auraInstanceID)
				local spell = plain(aura.spellId)
				if type(instance) == "number" and (spell == nil or Listed(slot.ownIds, spell)) then
					own.instance, own.adoptUntil = instance, nil
				end
			end
		end
	end
end

-- Your own cast of this family went out (or a press of the card did, unnamed): it is up
-- for as long as it was last seen to last.
function Sense.OwnRecast(slot, now)
	local own = slot.own
	if not own then return end
	own.gone, own.kept = false, nil
	own.endsAt = own.duration and (now + own.duration) or nil
	-- The game spoke of it just before the cast: the instance on record is taken
	-- for the one this cast left (`kept`: since when), until a removal says it
	-- was replaced.
	if own.instance and own.freshAt and now - own.freshAt <= RECAST_WINDOW then
		own.kept = now
		return
	end
	own.recast, own.instance = own.instance, nil
	own.adoptUntil = now + RECAST_WINDOW
end

function Sense.owngone(slot, now)
	local own = slot.own
	if not (own and slot.ownIds) then return "blind", "your own buff's record" end
	if slot.ownRoute == "plain" then
		local ok, status = ns.safecallok(ReadOwn, slot.ownIds, own.worn, FOUND, slot.row.mine)
		if not ok or status == "blind" then return "blind", "your auras" end
		if status == "up" then
			own.worn = FOUND.id
			return "no", "your own buff is up"
		end
		return "yes"
	end
	if own.gone then return "yes" end
	if own.endsAt and now >= own.endsAt then return "yes" end
	-- What the record knows of no removal is the game's to show.
	if slot.tiled then
		slot.game = { "own" }
		return "game", "your own buff"
	end
	if own.instance or own.endsAt then return "no", "your own buff is up (by its record)" end
	return "blind", "no record of your own buff"
end

-- A cast or a press took the Pack down: gone, whatever the record said.
function Sense.OwnDropped(slot)
	local own = slot.own
	if not own then return end
	own.gone, own.instance, own.endsAt, own.adoptUntil = true, nil, nil, nil
	own.recast, own.kept, own.freshAt = nil, nil, nil
end

-- The Pack warning: lit while the player's OWN Aspect of the Pack is on.
function Sense.packup(slot, now)
	local own = slot.own
	if not (own and slot.ownIds) then return "blind", "your aspect's record" end
	if ShutOut(slot) then return "no", "you cannot cast it now" end
	if slot.ownRoute == "plain" then
		local ok, status = ns.safecallok(ReadOwn, slot.ownIds, own.worn, FOUND, true)
		if not ok or status == "blind" then return "blind", "your auras" end
		if status == "up" then
			own.worn = FOUND.id
			return "yes"
		end
		return "no", "your Aspect of the Pack is off"
	end
	if own.gone == false then return "yes" end
	if own.gone == true then return "no", "your Aspect of the Pack is off (by its record)" end
	return "blind", "no record of your aspect"
end

-- For /manners debug: the route and each rank's secrecy level.
function Sense.OwnWords(slot)
	local own = slot.own or {}
	local route
	if slot.ownRoute == "plain" then
		route = "never secret"
	elseif own.instance then
		route = "by the removal list"
	elseif own.endsAt then
		route = "by its clock only"
	else
		route = "blind"
	end
	local shown = ns.OwnTile.Words(slot)
	if shown then route = route .. "; " .. shown end
	local levels = {}
	for i, id in ipairs(slot.ownIds or {}) do
		levels[#levels + 1] = id .. "=" .. tostring(slot.ownSecrecy and slot.ownSecrecy[i] or "?")
	end
	return ("own buff route: %s; rank secrecy: %s"):format(route, table.concat(levels, " "))
end

-- The game's per-spell lock flag, read only while a loss of control is on you:
-- true, false or nil. Seen false once, it is proven to tell cases apart.
local function LockFlag(slot)
	local flag = LockRead(slot.id)
	if flag == false then Sense.lockProven = true end
	return flag
end

-- A stun or a root: the loss of control the client reports, the kind plain
-- where it will say. Where the game withholds the kind (Forever, in a fight),
-- only what the game itself says of it lights Blink: you have lost control of
-- your character (HasFullControl plainly false) and the game leaves Blink free
-- under it (its loss-of-control lock for the spell, a field it never hides,
-- plainly off). That is a stun: a fear, a sheep or a silence lock Blink, and a
-- root, a disarm or a school lockout leave you in control, so they stay dark
-- (a root lights only where the game names it). Anything less is "blind", and
-- Blink's row is dark on a blind need: a card the player clicks must cast and
-- free them (the owner's Blink lit at the pull with nothing on him, 29 November).
-- Where the client has no loss-of-control API, the control events start the
-- same question, ended by PLAYER_CONTROL_GAINED or ten seconds.
-- The event may come before the game's own word on it: for a second after it, control
-- that still reads as yours ends nothing, and one the game has not explained is read
-- again (NOT_READ, in Moments.lua's PENDING) until the same ten seconds are over.
local NOT_READ, LAG_SECONDS = "a loss of control not read yet", 1
function Sense.stuck(slot, now)
	local breakFree = ns.BreakFree
	local read = breakFree and breakFree.ReadLoss
	if not read then return "blind", "a loss of control" end
	local hit, kind, how, count = read(slot.row)
	slot.lossHow, slot.lockFlag = how, nil
	-- The kind the game named plainly, for the card's reason line ("you are stunned").
	slot.lossKind = (type(kind) == "string" and kind ~= "?") and kind or nil
	if hit then
		slot.lockFlag = LockFlag(slot)
		-- A stun the game says Blink cannot be cast under: a click would do nothing.
		if slot.lockFlag == true then return "no", "the game locks it under this loss of control" end
		return "yes"
	end
	if how == "plain" then
		slot.lockFlag = LockFlag(slot)
		return "no", "not a stun or a root"
	end
	local reported = how == "secret" and type(count) == "number" and count > 0
	-- Control lost (PLAYER_CONTROL_LOST), or a loss of control reported by the game
	-- that it would not name (LOSS_OF_CONTROL_ADDED, Sense.locAt): either starts the guess.
	local lostAt = Sense.lostAt or Sense.locAt
	local full
	if type(_G.HasFullControl) == "function" then full = plain(_G.HasFullControl()) end
	if not reported then
		-- The count itself is hidden, or the client has no such API: only a control
		-- lost event says control is gone.
		if not lostAt then return "no", "you have control" end
		if now - lostAt > (full == true and LAG_SECONDS or UNSURE_SECONDS) then
			Sense.lostAt, Sense.locAt = nil, nil
			return "no", "you have control"
		end
		if full == true then return "no", NOT_READ end
	end
	local flag = LockFlag(slot)
	slot.lockFlag = flag
	if flag == true then return "no", "the game locks it under this loss of control" end
	if flag == false and full == false then return "yes" end
	if lostAt and now - lostAt <= UNSURE_SECONDS then return "no", NOT_READ end
	return "blind", "a loss of control the game would not name"
end

-- An aura that forbids a spell for a while after it, or after another of its family
-- (row.lockout): Hypothermia and Forbearance on you, Forbearance and Weakened Soul
-- on your target (lock.on). Read plainly where the client gives it; where it may
-- hide it, a nil is never read as absent on its own: kept from the last plain read
-- and from your own casts (LockCast, from Moments.lua's OwnCast), by the person.
local LOCK_NAMES = { [25771] = "Forbearance", [6788] = "Weakened Soul", [41425] = "Hypothermia" }
-- Aura -> { mine = until when it is on you, on = { [GUID] = until when on somebody
-- else }, cast = when a cast of yours last brought it }.
Sense.locks = {}
-- The aura lands a moment after the cast that brings it.
local LOCK_LANDS = 1
-- Spell id -> what a cast of it does to one, for every rank of the class's rows,
-- switched on or not (Divine Shield forbids Blessing of Protection): { lock }, or
-- { lock, ease } for a heal that takes seconds off it (lock.eased).
local lockCasts = {}
-- The other spells whose cast says something only of the one it went to: a row of yours
-- that a friend may be given too (row.self), and a shield left on a friend (missingon).
local heard = {}
-- Who the game says such a cast was sent at, by cast. Wiped past 30 entries.
local sentTo, sentCount = {}, 0

function Sense.LearnLocks(rows)
	wipe(lockCasts)
	wipe(heard)
	for _, row in ipairs(rows) do
		if row.self or Sense.NeedSet(row).missingon then
			for _, id in ipairs(row.ranks or {}) do heard[id] = true end
		end
		local lock = row.lockout
		if lock then
			for _, id in ipairs(row.ranks or {}) do lockCasts[id] = { lock = lock } end
			for _, ease in ipairs(lock.eased or {}) do
				for _, id in ipairs(ease.ranks) do lockCasts[id] = { lock = lock, ease = ease } end
			end
		end
	end
end

-- UNIT_SPELLCAST_SENT, whose name is plain for your own casts on every client (only
-- those of units neither you nor your pet are hidden: SecretPredicatesDocumentation.lua,
-- SecretWhenUnitSpellCastRestricted).
function Sense.LockSent(name, cast, id)
	if id == nil or cast == nil or not (lockCasts[id] or heard[id]) then return end
	if sentCount >= 30 then sentTo, sentCount = {}, 0 end
	sentTo[cast], sentCount = name, sentCount + 1
end

-- Whether a helpful spell cast now lands on you: you are the target, or nobody
-- it could go to is.
local function OnYou()
	if type(UnitCanAssist) ~= "function" or plain(UnitCanAssist("player", "target")) ~= true then return true end
	return type(UnitIsUnit) == "function" and plain(UnitIsUnit("target", "player")) == true
end

-- Who a cast went to, by the name it was sent with (a first name alone, or the whole
-- one: Clicks.lua takes either): true for you, else the GUID of your target or of one
-- of your group. Never your target for its own sake: a macro or a raid frame casts at
-- others. Where the game named nobody, a press of the card (`pressed`) says so.
local function CastWentTo(name, pressed)
	if name == nil or name == "" then
		return pressed and (OnYou() or plain(UnitGUID("target"))) or nil
	end
	for i = 0, #GROUP_UNITS do
		local unit = GROUP_UNITS[i] or "target"
		if plain(UnitName(unit)) == name or ns.UnitFullName(unit) == name then
			local guid = plain(UnitGUID(unit))
			return guid ~= nil and (guid == plain(UnitGUID("player")) or guid)
		end
	end
end

Sense.WentTo = function(cast, pressed) return CastWentTo(cast and sentTo[cast], pressed) end

-- Whether a cast of a spell a friend may be given too landed on you: by the name it was
-- sent with, or, where the game named nobody, by a press of the card or who is targeted.
function Sense.CastOnYou(cast, pressed)
	local name = cast and sentTo[cast]
	if name == nil or name == "" then return pressed or OnYou() end
	return name == plain(UnitName("player")) or name == ns.UnitFullName("player")
end

local function KeepLock(aura, whom, ends, now)
	local at = Sense.locks[aura] or { on = {} }
	Sense.locks[aura] = at
	if whom == true then
		at.mine = ends
		return
	end
	for guid, over in pairs(at.on) do
		if over <= now then at.on[guid] = nil end
	end
	at.on[whom] = ends
end

-- Your own cast of a spell that brings a lockout, or takes time off one.
function Sense.LockCast(id, cast, now, pressed)
	local does = lockCasts[id]
	if not does then return end
	local lock, ease, whom = does.lock, does.ease, true
	if lock.on == "target" then whom = CastWentTo(cast and sentTo[cast], pressed) end
	if not whom then return end
	local at = Sense.locks[lock.aura]
	if ease then
		local ends = at and (whom == true and at.mine or at.on[whom])
		if ends and (ease.known == nil or ns.SpellKnown(ease.known)) then
			KeepLock(lock.aura, whom, ends - ease.seconds, now)
		end
		return
	end
	local ends = now + lock.seconds
	for talent, seconds in pairs(lock.shorter or {}) do
		if ns.SpellKnown(talent) then ends = ends - seconds end
	end
	KeepLock(lock.aura, whom, ends, now)
	Sense.locks[lock.aura].cast = now
end

-- The pull: whether a talent lets the spell through is asked, and what forbids it
-- read, while both may be.
function Sense.TakeLock(slot, now)
	local lock = slot.row.lockout
	if not lock then return end
	slot.unbound = lock.free ~= nil and ns.SpellKnown(lock.free)
	Sense.nolockout(slot, now)
end

function Sense.nolockout(slot, now)
	local lock = slot.row.lockout
	if not lock or slot.unbound then return "yes" end
	local auras = _G.C_UnitAuras
	local mine = type(auras) == "table" and auras.GetPlayerAuraBySpellID or nil
	if type(mine) ~= "function" then mine = nil end
	-- An aura on you that lets the next one through (Mists' Divine Insight).
	if lock.buff and mine and type(plain(mine(lock.buff))) == "table" then return "yes" end
	local why = LOCK_NAMES[lock.aura] or "a lockout"
	local whom = lock.on ~= "target" or OnYou() or plain(UnitGUID("target"))
	local aura
	if whom == true then
		if mine then aura = plain(mine(lock.aura)) end
	elseif type(auras) == "table" and type(auras.GetUnitAuraBySpellID) == "function" then
		local ok, found = ns.safecallok(auras.GetUnitAuraBySpellID, "target", lock.aura)
		if ok then aura = plain(found) end
	end
	if type(aura) == "table" then
		local ends = plain(aura.expirationTime)
		if whom and type(ends) == "number" and ends > now then KeepLock(lock.aura, whom, ends, now) end
		return "no", why
	end
	local at = Sense.locks[lock.aura]
	local ends = at and whom and (whom == true and at.mine or at.on[whom])
	-- A client that hides nothing says when it is gone: you died, or it never landed.
	if ends and now < ends and (Sense.MaybeHidden(lock.aura) or now - (at.cast or 0) < LOCK_LANDS) then
		return "no", why
	end
	return "yes"
end

-- A shield or a beacon that stays (Earth Shield) is not on your friendly target already.
-- Where the client hides their auras, for a while after your own cast on that same person.
function Sense.missingon(slot, now)
	if Worn("target", slot.row.ranks) then return "no", "it is on them already" end
	local since = slot.laidOn and now - slot.laidAt
	if since and since < Sense.HELD_SECONDS and slot.laidOn == plain(UnitGUID("target"))
		and (Sense.MaybeHidden(slot.id) or since < LOCK_LANDS) then
		return "no", "you cast it on them a moment ago"
	end
	return "yes"
end

---------------------------------------------------------------------------
-- the gem: bags counted at the pull and on the fight's bag events, never per flush
---------------------------------------------------------------------------

-- How many of each of the row's items the bags hold, by a direct call after a
-- type() check (no pcall, no safecall: this runs in a fight on a bag event); a
-- count the client will not give counts as none.
function Sense.CountItems(slot)
	local counts = slot.count or {}
	slot.count = counts
	local api = _G.C_Item
	local call = type(api) == "table" and type(api.GetItemCount) == "function" and api.GetItemCount or _G.GetItemCount
	-- And the spell each one's use casts, once: what a stun shuts out.
	local use = type(api) == "table" and type(api.GetItemSpell) == "function" and api.GetItemSpell or _G.GetItemSpell
	local uses = slot.uses or {}
	slot.uses = uses
	for _, id in ipairs(slot.row.items or {}) do
		local n
		if type(call) == "function" then n = plain(call(id)) end
		counts[id] = type(n) == "number" and n or 0
		if counts[id] > 0 and uses[id] == nil and type(use) == "function" then
			local spell = plain(select(2, use(id)))
			uses[id] = type(spell) == "number" and spell or nil
		end
	end
	return counts
end

-- An item's cooldown by the client's own figures: true running, false over or
-- never begun, nil where the figures say nothing (hidden in a fight).
local function ItemCooling(id, now)
	local active, start, duration
	local spellApi = _G.C_Spell
	if type(spellApi) == "table" and type(spellApi.GetItemCooldown) == "function" then
		local rec = plain(spellApi.GetItemCooldown(id))
		if type(rec) == "table" then
			active, start, duration = plain(rec.isActive), plain(rec.startTime), plain(rec.duration)
		end
	end
	if active == nil and start == nil then
		local container, itemApi = _G.C_Container, _G.C_Item
		local call = type(container) == "table" and container.GetItemCooldown
			or type(itemApi) == "table" and itemApi.GetItemCooldown or _G.GetItemCooldown
		if type(call) == "function" then
			local a, b = call(id)
			start, duration = plain(a), plain(b)
		end
	end
	if active == true then return true end
	if active == false then return false end
	if type(start) == "number" and type(duration) == "number" then
		if duration > 1.5 and start + duration > now then return true end
		return false
	end
	return nil
end

-- A gem of a kind this client names is in the bags and off its cooldown.
function Sense.itemready(slot, now)
	local counts = slot.count
	local anyCount, plainReady, unknown, shut = false, false, false, false
	for _, id in ipairs(slot.row.items or {}) do
		if counts and (counts[id] or 0) > 0 then
			anyCount = true
			local cooling, spell = ItemCooling(id, now), slot.uses and slot.uses[id]
			if spell and LockRead(spell) == true then shut = true
			elseif cooling == false then plainReady = true
			elseif cooling == nil then unknown = true end
		end
	end
	if not anyCount then return "no", "no gem in your bags" end
	if plainReady then return "yes" end
	if unknown then
		-- Nothing readable: Manners' own clock, begun by your own use of it.
		if slot.readyAt and now < slot.readyAt then return "no", "the gem is cooling down" end
		return "yes"
	end
	return "no", shut and "you cannot cast it now" or "the gem is cooling down"
end

---------------------------------------------------------------------------
-- falling: no event says so on any client, so a watch asks IsFalling (Moments.lua)
---------------------------------------------------------------------------

local FALL_SECONDS = 1.0
-- Since when the watch has read "falling" without a break, and whether the
-- game hid the answer at the last read.
Sense.fallSince, Sense.fallSecret = nil, false

-- One read of IsFalling, for the watch: keeps fallSince and fallSecret. Answers
-- whether you are falling plainly.
function Sense.ReadFall(now)
	if type(_G.IsFalling) ~= "function" then
		Sense.fallSince, Sense.fallSecret = nil, false
		return false
	end
	local rawFall = _G.IsFalling()
	if Secret(rawFall) then
		Sense.fallSince, Sense.fallSecret = nil, true
		return false
	end
	Sense.fallSecret = false
	if plain(rawFall) == true then
		if not Sense.fallSince then Sense.fallSince = now end
		return true
	end
	Sense.fallSince = nil
	return false
end

function Sense.falling(slot, now)
	if Sense.fallSecret then return "no", "the game would not say whether you fall" end
	local since = Sense.fallSince
	if not since or now - since < FALL_SECONDS then return "no", "you are not falling" end
	if type(_G.IsFlying) == "function" and plain(_G.IsFlying()) == true then return "no", "you are flying" end
	if type(_G.UnitOnTaxi) == "function" and plain(_G.UnitOnTaxi("player")) == true then return "no", "you are on a taxi" end
	if plain(UnitIsDeadOrGhost("player")) == true then return "no", "you are dead" end
	if slot.castAt and now - slot.castAt < (slot.row.seconds or 0) then return "no", "it is on you" end
	-- Somebody else's, where the client says so: hidden, it reads as none.
	if Worn("player", slot.row.ranks) then return "no", "it is on you" end
	return "yes"
end

---------------------------------------------------------------------------
-- the wards: what the target casts, and what has just hit you, by school
---------------------------------------------------------------------------

local HIT_SECONDS = 10
-- The schools a ward answers (Fire 4, Frost 16), when each last hit you.
Sense.lastHit = {}
local WARD_SCHOOLS = { 4, 16 }

-- Whether a school mask holds a school (the schools are powers of two).
local function HasSchool(mask, bit) return mask % (bit * 2) >= bit end

-- UNIT_COMBAT on you: a wound of a school the game states plainly. A hidden
-- mask is ignored.
function Sense.Hit(action, rawMask, now)
	if plain(action) ~= "WOUND" then return end
	local mask = plain(rawMask)
	if type(mask) ~= "number" or mask <= 0 then return end
	for _, bit in ipairs(WARD_SCHOOLS) do
		if HasSchool(mask, bit) then Sense.lastHit[bit] = now end
	end
end

-- Whether your target is an enemy casting or channelling now. Of what school, no client
-- says in a way an addon can read, so a cast only backs the guess below.
local function EnemyCasting(slot)
	if slot.castOn == false or Sense.enemy() ~= "yes" then return false end
	local rawName = UnitCastingInfo("target")
	if type(rawName) ~= "nil" then return true end
	rawName = UnitChannelInfo("target")
	return type(rawName) ~= "nil"
end

-- Damage of the row's school hit you in the last ten seconds, and no other
-- ward school hit more recently, whoever is targeted. Or your target is an enemy casting now and, this fight, the last ward school to hit you was this one: the guess the owner asked for while the enemy casts.
-- Nothing hit yet: dark. The third answer says which branch said yes: a hit
-- within HIT_SECONDS (true), or the guess alone (false).
local function ByHit(slot, now)
	local school = slot.row.school
	local at = school and Sense.lastHit[school]
	if not at then return "no", "nothing of that kind has hit you" end
	local recent = now - at <= HIT_SECONDS
	for other, when in pairs(Sense.lastHit) do
		if other ~= school and when > at and (not recent or now - when <= HIT_SECONDS) then
			return "no", "another kind hit you more recently"
		end
	end
	if recent then return "yes", nil, true end
	if EnemyCasting(slot) then return "yes", nil, false end
	return "no", "your target is not casting and nothing of that kind hit you lately"
end

-- A ward lights by what hit you (ByHit).
function Sense.schoolhit(slot, now)
	if not slot.row.school then return "no", "nothing of that kind has hit you" end
	local verdict, why, recent = ByHit(slot, now)
	-- For the card's reason line: "just hit you" only for a hit within the last
	-- HIT_SECONDS; a ward lit on the guess is lit by the target's cast.
	slot.wardRoute = (verdict == "yes" and recent == true) and "hit" or "cast"
	return verdict, why
end

---------------------------------------------------------------------------
-- Spellsteal, the spells that strip a buff, and Cold Snap
---------------------------------------------------------------------------

local STEAL_MAX = 8
-- The game's own filter: the buffs somebody in your group could remove,
-- enrages on an enemy included (Blizzard's AuraUtil.AuraFilters, forever branch).
local DISPELLABLE = "HELPFUL|RAID_PLAYER_DISPELLABLE"
local listTried, listRefused = false, nil
Sense.listRefused = nil

-- A readable record's kind (its dispelName: "Magic", or "" or "Enrage" for an
-- enrage) against the kinds the row's spell removes: "fits", "plain" (readable,
-- and not one of them, or none) or "hidden"; nil for a row that names no kinds.
local function KindOf(rec, kinds)
	if not kinds then return nil end
	local rawKind = rec.dispelName
	if Secret(rawKind) then return "hidden" end
	local kind = plain(rawKind)
	if type(kind) == "string" and kinds[kind] then return "fits" end
	return "plain"
end

-- The game's list of the target's buffs somebody in your group could remove: a
-- plain table of ids, or nil. Its first call goes through one pcall (a client that
-- does not know the filter throws); refused, it is never asked again this session.
local function DispellableList(listed)
	if listRefused then return nil end
	if listTried then return listed("target", DISPELLABLE) end
	local ok, ids = pcall(listed, "target", DISPELLABLE)
	listTried = true
	if not ok then
		listRefused = tostring(ids)
		Sense.listRefused = listRefused
		ns.Trail("fight", "the game refused the dispellable filter: " .. listRefused)
		return nil
	end
	return ids
end

-- Where the kinds came back hidden: the game's own filter decides. An empty list
-- says nothing of the target's can be removed by anybody. A list with something
-- in it says you can remove it only while you are on your own (in a group it may
-- be a buff only somebody else removes): "yes" then, nil otherwise.
local function ByFilter(listed)
	local ids = DispellableList(listed)
	if type(ids) ~= "table" or Secret(ids) then return nil end
	if #ids == 0 then return "no" end
	if type(_G.IsInGroup) == "function" and plain(_G.IsInGroup()) == false then return "yes" end
	return nil
end

-- A buff on a hostile target that the row's spell takes away. `kinds` is the
-- set of aura kinds the spell removes (nil: none counted); `purge` counts the
-- game's isStealable flag, which marks a buff you can steal or purge (Blizzard's
-- target frame reads it as canStealOrPurge). Plain where the auras are readable;
-- where they are withheld, the plain list of buff ids is walked and each record's
-- hidden flag is handed to the game, ORed ("any"); where only the kinds are
-- hidden, the game's own filter of what can be removed decides (ByFilter).
local function BuffWalk(slot, kinds, purge, words)
	local auras = _G.C_UnitAuras
	if type(auras) ~= "table" then return "blind", "your target's buffs" end
	local byIndex = auras.GetAuraDataByIndex
	local withheld = false
	if type(byIndex) == "function" then
		for i = 1, 40 do
			local rec = byIndex("target", i, "HELPFUL")
			if type(rec) ~= "table" then
				if Secret(rec) then withheld = true end
				break
			end
			if Secret(rec) then
				withheld = true
				break
			end
			local kind = KindOf(rec, kinds)
			if kind == "fits" then return "yes" end
			if kind == "hidden" then
				withheld = true
				break
			end
			if purge then
				local rawFlag = rec.isStealable
				if Secret(rawFlag) then
					withheld = true
					break
				end
				if plain(rawFlag) == true then return "yes" end
			end
		end
	end
	local listed = auras.GetUnitAuraInstanceIDs
	if type(listed) ~= "function" then
		if withheld then return "blind", "your target's buffs" end
		return "no", words.none
	end
	local ids = listed("target", "HELPFUL")
	if type(ids) ~= "table" or Secret(ids) then return "blind", "your target's buffs" end
	if #ids == 0 then return "no", "your target has no buffs" end
	local byId = auras.GetAuraDataByAuraInstanceID
	if type(byId) ~= "function" then return "blind", "your target's buffs" end
	local held, count, sawPlain, sawHidden = {}, 0, false, false
	for i = 1, math.min(#ids, STEAL_MAX) do
		local rec = byId("target", ids[i])
		if type(rec) == "table" and not Secret(rec) then
			local kind = KindOf(rec, kinds)
			if kind == "fits" then return "yes" end
			if kind == "plain" then sawPlain = true end
			if kind == "hidden" then sawHidden = true end
			local rawSteal
			if purge then rawSteal = rec.isStealable end
			if type(rawSteal) == "boolean" then
				if Secret(rawSteal) then
					count = count + 1
					held[count] = rawSteal
				else
					sawPlain = true
					if plain(rawSteal) == true then return "yes" end
				end
			end
		elseif kinds then
			sawHidden = true
		end
	end
	if kinds and (sawHidden or not sawPlain) then
		local verdict = ByFilter(listed)
		if verdict == "yes" then return "yes" end
		if verdict == "no" then return "no", words.none end
	end
	if count > 0 then
		if CanPaint("any") then
			slot.game = { "any", nil, held, count }
			return "game", words.game
		end
		return "blind", words.game
	end
	if sawPlain and not sawHidden then return "no", words.none end
	return "blind", "your target's buffs"
end

local STEAL_WORDS = { none = "nothing to steal", game = "whether a buff of your target can be stolen" }
local REMOVE_WORDS = { none = "nothing you can remove", game = "whether a buff of your target can be removed" }

-- WoW Forever 1.60.1 in a fight: an addon's read of the target's auras does not
-- come back withheld, it throws ("Auras cannot be accessed when secret while
-- tainted", GitHub issue 85: a priest's Dispel Magic card, every repaint of every
-- fight). One pcall per walk, a restricted aura read: a refusal is "blind", said
-- once in the trail, never an error.
local refusalSaid = false
local function Refused(err, what)
	if not refusalSaid then
		refusalSaid = true
		ns.Trail("fight", "the game refused to read " .. what .. ": " .. tostring(err))
	end
	return "blind", what
end

local function GuardedWalk(slot, kinds, purge, words)
	local ok, verdict, why = pcall(BuffWalk, slot, kinds, purge, words)
	if not ok then return Refused(verdict, "your target's buffs") end
	return verdict, why
end

-- What no read tells is left to the game, where it made a box that shows it (NeedBox.lua).
local function OrBox(slot, verdict, why)
	if verdict ~= "blind" or not slot.boxed then return verdict, why end
	slot.game = { "box" }
	return "game", why
end

-- A buff on the target the game marks as stealable (Spellsteal).
function Sense.stealable(slot)
	return OrBox(slot, GuardedWalk(slot, nil, true, STEAL_WORDS))
end

-- A buff on the target the row's spell removes (Purge, an offensive Dispel Magic,
-- Shield Slam, Tranquilizing Shot): by the kinds of the row (row.kinds) and, for a
-- spell that removes magic, the game's own flag (row.purge).
function Sense.removable(slot)
	local row = slot.row
	return OrBox(slot, GuardedWalk(slot, row.kinds, row.purge == true, REMOVE_WORDS))
end

-- A debuff on the friendly target that slows or roots it (#71): its spell id in
-- ImpairData.lua's list. A record the game withholds leaves it blind; a read
-- the game refuses outright too (GuardedWalk). `unit` is the target, or you
-- for Escape Artist (selfimpaired); `what` names whose debuffs were hidden.
local function ImpairWalk(unit, what)
	local auras = _G.C_UnitAuras
	local byIndex = type(auras) == "table" and auras.GetAuraDataByIndex or nil
	if type(byIndex) ~= "function" then return "blind", what end
	local list = ns.IMPAIRING or {}
	for i = 1, 40 do
		local rec = byIndex(unit, i, "HARMFUL")
		if type(rec) ~= "table" then
			if Secret(rec) then return "blind", what end
			break
		end
		if Secret(rec) or Secret(rec.spellId) then return "blind", what end
		local id = plain(rec.spellId)
		if id and list[id] then return "yes" end
	end
	if unit == "player" then return "no", "you are not slowed or rooted" end
	return "no", "your target is not slowed or rooted"
end

function Sense.impaired()
	local ok, verdict, why = pcall(ImpairWalk, "target", "your target's debuffs")
	if not ok then return Refused(verdict, "your target's debuffs") end
	return verdict, why
end

-- Escape Artist: a debuff on you that slows or roots you, the same list read on
-- your own debuffs. Withheld or refused (Forever and retail in a fight): blind,
-- so the card stays dark rather than guess.
function Sense.selfimpaired()
	local ok, verdict, why = pcall(ImpairWalk, "player", "your debuffs")
	if not ok then return Refused(verdict, "your debuffs") end
	return verdict, why
end

-- Stoneform: a debuff on you of a kind the row's spell takes off (row.kinds, the
-- aura's dispelName: Poison, Disease, and Bleed where the client names it a
-- kind), with more than two seconds left, the cure button's rule (Cures.lua,
-- FIGHT_SECONDS). A plain match anywhere lights it; otherwise a record or field
-- the game withholds leaves it blind, never a guess. One protected walk, as the
-- other aura reads here (a refused read is Refused's).
local CLEANSE_SECONDS = 2
local function CleanseWalk(kinds, now)
	local auras = _G.C_UnitAuras
	local byIndex = type(auras) == "table" and auras.GetAuraDataByIndex or nil
	if type(byIndex) ~= "function" then return "blind", "your debuffs" end
	local withheld = false
	for i = 1, 40 do
		local rec = byIndex("player", i, "HARMFUL")
		if type(rec) ~= "table" then
			if Secret(rec) then withheld = true end
			break
		end
		if Secret(rec) or Secret(rec.dispelName) or Secret(rec.expirationTime) then
			withheld = true
		else
			local kind, expires = plain(rec.dispelName), plain(rec.expirationTime)
			if type(kind) == "string" and kinds[kind] and type(expires) == "number"
				and expires - now > CLEANSE_SECONDS then
				return "yes"
			end
		end
	end
	if withheld then return "blind", "your debuffs" end
	return "no", "no poison, disease or bleed on you"
end

function Sense.selfcleanse(slot, now)
	local ok, verdict, why = pcall(CleanseWalk, slot.row.kinds or {}, now)
	if not ok then verdict, why = Refused(verdict, "your debuffs") end
	return OrBox(slot, verdict, why)
end

-- Cold Snap brings back the partner spell: lit only while that one is plainly on
-- cooldown, by the game's own figures or Manners' own clock for it. A partner
-- that is ready, or whose cooldown the fight hides and no clock of ours knows,
-- keeps it dark. So does one still on you (Ice Block: row.lasts seconds from your cast,
-- or the aura itself where it is read): you are safe, and could not cast it.
function Sense.partnercooling(slot, now)
	local partner = slot.partner
	if not partner then return "no", "the spell it brings back is not known" end
	local cooling = Cooling(partner, partner.id, now)
	-- A partner held only by the global cooldown (an Ice Block that was just cast, or
	-- any other spell's global cooldown) is ready, or Cold Snap would light for nothing.
	if cooling == true and OnlyGcd(partner, now) then return "no", "the spell it brings back is ready" end
	if cooling == false then return "no", "the spell it brings back is ready" end
	if cooling == nil and not (partner.readyAt and now < partner.readyAt) then
		return "no", "the spell it brings back is ready, or its cooldown is hidden"
	end
	local lasts = partner.row.lasts
	if lasts then
		local since = partner.castAt and now - partner.castAt or lasts
		if Worn("player", partner.row.ranks) or since < lasts and (Sense.MaybeHidden(partner.id) or since < LOCK_LANDS) then
			return "no", "what it brings back is still on you"
		end
	end
	return "yes"
end

---------------------------------------------------------------------------
-- evaluating a row
---------------------------------------------------------------------------

-- The words for what a lit button saw, for the trail and the tooltip.
Sense.WORDS = {
	fight = "in a fight", ready = "ready", glyphed = "its glyph is on", usable = "castable", enemy = "a hostile target",
	friendly = "a friendly target",
	casting = "your target is casting", interruptible = "it can be interrupted", inrange = "in range",
	lowhealth = "your health is low", lowmana = "your mana is low", stuck = "you are stunned or rooted",
	lowpower = "your resource is low", friendlowhealth = "your friendly target is low on health", notself = "your target is somebody else", ingroup = "your target is in your group",
	partylowhealth = "someone in your group is low on health", missingown = "the protection is not on you",
	missingon = "it is not on them",
	nolockout = "nothing on it that forbids the spell", itemready = "a gem in your bags, ready", falling = "you have been falling for a second",
	partnercooling = "the spell it brings back is cooling down", stealable = "a buff you can steal",
	removable = "a buff you can remove", impaired = "your friendly target is slowed or rooted",
	schoolhit = "your target casts that kind, or that kind of damage just hit you", owngone = "your own buff is gone",
	packup = "your Aspect of the Pack is on",
	selfcleanse = "a poison, disease or bleed is on you", selfimpaired = "you are slowed or rooted",
}

-- "lit", "game" or "dark" and, for dark, why; the third answer names what was
-- passed over where a hidden value had no route. slot.failed is the need that said no.
function Sense.Evaluate(slot, now)
	local row = slot.row
	local needs = row.needs
	slot.game, slot.failed = nil, nil
	local game, gameWhat, passed
	for i = 1, #needs do
		local name = needs[i]
		local signal = Sense[name]
		if type(signal) ~= "function" then return "dark", "no signal " .. name end
		local verdict, why = signal(slot, now)
		if verdict == "no" then
			slot.game, slot.failed = nil, name
			return "dark", why
		elseif verdict == "blind" then
			if row.blind ~= "weak" then
				slot.game = nil
				return "dark", "hidden, and nothing on this client takes it: " .. tostring(why)
			end
			passed = passed and (passed .. ", " .. tostring(why)) or tostring(why)
		elseif verdict == "game" then
			if game == nil then
				game, gameWhat = slot.game, why
			end
		end
		slot.game = nil
	end
	if game then
		slot.game = game
		return "game", gameWhat, passed
	end
	return "lit", nil, passed
end

-- The signals a row's needs cover, as a set (for the events Pull registers).
function Sense.NeedSet(row)
	local set = {}
	for _, name in ipairs(row.needs) do set[name] = true end
	return set
end
