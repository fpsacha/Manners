-- Manners -- the fight cards: a row of actions, each in its own place, each lit only while
-- the fight has made it needed.
-- What each waits for is data (Modules/Combat/MomentsData.lua); what is true of the
-- situation is read by Modules/Combat/MomentsSense.lua; how a card looks is
-- Modules/Combat/MomentsCard.lua and where it stands Modules/Combat/Groups.lua. This file is
-- the buttons.
--
-- ONE CARD = ONE SECURE BUTTON, WITH EVERYTHING SEEN ON PLAIN FRAMES OVER IT
--
--   button   an internal MannersMoment<slot>, a SecureActionButtonTemplate with the macro,
--            shown and hidden by one state driver ("[combat] fight; peace"),
--            never written in a fight. It has NO region of its own and its own
--            alpha is never changed. Groups.lua sizes it to the card and sets its point.
--   face     a plain frame over it, alpha 0 at rest. Lua fades it in (0.1 s) and out
--            (0.2 s): the plain gate, never handed a hidden value.
--   inner    on face. THE GAME paints its alpha from a hidden value
--            (SetAlphaFromBoolean, a curve evaluated by UnitHealthPercent): where
--            the client hides a value from Lua in a fight the button still lights
--            from it. The whole card is regions of inner, so what shows is face x inner,
--            and a card the game lights looks like any other.
--   peek     on face, under inner: the icon, faint, while the pointer rests on a card
--            only the game can judge. A click there casts whether or not it is lit, so
--            nothing is ever cast that was not shown.
--   mark     on face above inner, Lua's own: the ring round a card just lit.
--   box      an enemy's buff to strip, or an ailment on you, where the client hides them: the
--            game draws the whole card itself while there is one (NeedBox.lua)
--   tile     your own buff's card on a client that hides your auras: over all of it, the
--            game's own tile while the buff is up (OwnTile.lua). Such a card is lit all
--            fight long, the one thing that may be seen in a fight without a need.
--   cover    an unprotected, mouse-enabled frame over the button. While the
--            button is dark it swallows the click, so a click casts only while
--            the button is lit. A frame that is not protected can be shown and
--            hidden in a fight. Where only the game knows whether the button is
--            lit (a hidden health or mana) the cover is down and one click casts,
--            as on a lit one: the owner found the two clicks this once took (the
--            first only opened it) read as a button that does nothing.
--
-- Every action has a place of its own for the whole fight, its spot in one of the player's
-- groups. The client refuses to raise a protected button over another in a fight
-- (SetFrameLevel, patch 11.1.7): where the player lets two overlap, the more urgent is on
-- top from the pull on (Groups.lua, Levels) and has the click there, dark or lit. A secure action, point, size, level or mouse setting never changes in a fight.
--
-- The buff prompt's binding keeps its own job. The cards are clicked, and no learned
-- action adds a binding to Key Bindings.
--
-- WHAT LUA MAY DO IN A FIGHT: paint regions and the alpha of the unprotected
-- children, show and hide the cover. Never Show, Hide, SetPoint, SetSize,
-- EnableMouse or SetAttribute on a button under the lockdown (Refresh and the
-- pull, before it, write those). Hidden values follow the raw naming rule at the
-- top of Modules/Combat/MomentsSense.lua.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local L = ns.L
local Prompt = ns.Prompt
local PromptMove = assert(ns.PromptMove, "the core's move tools load first")
local Layout = assert(ns.CombatLayout, "Layout.lua loads first")
local Sense = ns.Sense
local Card = ns.MomentCard
local plain, caps = ns.plain, ns.caps
local InCombatLockdown = _G.InCombatLockdown
local GetTime = _G.GetTime

local Moments = {}
ns.Moments = Moments

local MAX = 64
Moments.MAX = MAX
local STATE = "mannersmoments"
local DRIVER = "[combat] fight; peace"
-- Coming, going, and what is still lit as the fight ends.
local FADE_IN, FADE_OUT, FADE_END = 0.1, 0.2, 0.3
-- A press: white this long; its word back after this, if the card is still needed.
local PRESS_WHITE, PRESS_WORD = 0.12, 0.6
-- Two cards lit this close together have one ring between them, and this long one sound.
local RING_APART, SOUND_APART = 0.3, 1.5
-- But a more urgent card than the last that sounded, or a new cast, is heard this soon.
local URGENT_APART = 0.4
local FLUSH = 0.1
local RECHECK = 0.25
local PRESS_WINDOW = 1
local SILENT_SECONDS = 1.2
local TRAIL_GAP = 2
local TRAIL_MAX = 12
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

-- The keys whose signals are built: a row not listed here is skipped by Learn,
-- so it has no button, no switch and no binding name of a spell (a class's new
-- row stays out of sight until its signals are written).
local BUILT = { counterspell = true, iceblock = true, blink = true, evocation = true, managem = true,
	slowfall = true, coldsnap = true, spellsteal = true, fireward = true, frostward = true,
	purge = true, dispel = true, tranq = true, shieldslam = true }
for key in pairs(ns.MOMENT_DEFAULTS) do BUILT[key] = true end

local TARGET_CAST = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_START",
	"UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_FAILED",
	"UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "UNIT_SPELLCAST_EMPOWER_START",
	"UNIT_SPELLCAST_EMPOWER_STOP" }
local CAST_START = { UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_CHANNEL_START = true, UNIT_SPELLCAST_EMPOWER_START = true }
local CAST_STOP = { UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_CHANNEL_STOP = true, UNIT_SPELLCAST_EMPOWER_STOP = true,
	UNIT_SPELLCAST_INTERRUPTED = true }
-- Every name the module may register, probed once.
local ALL_EVENTS = { "PLAYER_TARGET_CHANGED", "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER",
	"LOSS_OF_CONTROL_ADDED", "LOSS_OF_CONTROL_UPDATE", "SPELL_UPDATE_COOLDOWN", "PLAYER_CONTROL_LOST",
	"PLAYER_CONTROL_GAINED", "UNIT_SPELLCAST_SUCCEEDED", "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING",
	"UNIT_SPELLCAST_SENT", "BAG_UPDATE_DELAYED", "UNIT_COMBAT", "UNIT_AURA", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
	"PLAYER_LEVEL_UP", "GROUP_ROSTER_UPDATE", "UNIT_CONNECTION" }
for _, name in ipairs(TARGET_CAST) do ALL_EVENTS[#ALL_EVENTS + 1] = name end

-- Made slots by number, the ones armed now, and what the last Refresh settled.
local slots, byId = {}, {}
local header, ev, fader
local Priority
local rangAt, soundAt, soundRank
-- The layer the move is drawn on, over every window (the drag frame is on TOOLTIP, over
-- this).
local MOVE_STRATA = "FULLSCREEN_DIALOG"
-- The sound a newly lit card plays, when its switch is on.
local ALERT_SOUND = 888
-- The channel of the prompt's own sound (Prompt/Prompt.lua): heard with the game's
-- sound effects turned down or off.
local ALERT_CHANNEL = "Master"
local dirtyRefresh, settledEnabled, settledCaps, settledOn = true, nil, nil, {}
local lastLearned
-- What Wanted compares: the prompt's shape (Panel.lua's styleSerial), which the row keeps
-- clear of.
local placedSerial
-- The profile's cards the actions were last gone through for, and whether something still
-- waits for that, or for the buff prompt to stand where this profile has it.
local settledFor, waiting
-- The cards shown out of a fight with nothing armed: to be moved (`moving`), or tried.
local previewing, moving = false, false
local fightEvents, peaceEvents = {}, {}
local controlOn, ownCastOn, moveOn, fallOn = false, false, false, false
-- Clocks kept for a spell no armed button of its own holds (Ice Block for Cold
-- Snap when its switch is off), the watch of a fall, and whether you move.
local shadows = {}
local watch, watchWait, watchHold = nil, 0, 0
local WATCH_STEP, WATCH_HOLD = 0.2, 3
local flushDue, recheckDue, peaceDue = false, false, false
local told = false
local lastFight = {}
-- What each card did since the login, by its key: how often it was lit and pressed, whether
-- the game judged it, the reasons it was dark for, and whether it was in a fight (Told).
local seen = {}

local function Profile() return ns.db and ns.db.profile end
local function Active()
	return ns.ModuleActive and ns.ModuleActive("combat") == true
end

local function NewTally()
	return { lit = 0, game = 0, pressedLit = 0, pressedGame = 0, pressedDark = 0, out = 0, silent = 0,
		cover = 0, opened = 0, leak = 0 }
end

---------------------------------------------------------------------------
-- what this character can offer: the probe's half, wrapped round
-- ns.ProbeCapabilities at the end of the file
---------------------------------------------------------------------------

-- A row of items (a mana gem): learned when a gem of the set is in the bags or a
-- spell that conjures one is known, and named by the client for the best gem
-- the character carries, else the best it can conjure. Setup path: the counts
-- here may use the older helpers; a count the client will not give is none.
local function LearnItem(row)
	local pick, byBags
	for i, item in ipairs(row.items) do
		local count = ns.ReagentCount and ns.ReagentCount(item)
		if type(count) == "number" and count > 0 then
			pick, byBags = i, true
			break
		end
	end
	if not pick then
		for i, make in ipairs(row.makes or {}) do
			if ns.SpellKnown(make) then
				pick = i
				break
			end
		end
	end
	if not pick then return nil end
	local item, make = row.items[pick], row.makes and row.makes[pick]
	local name = ns.ReagentName and ns.ReagentName(item)
	if (type(name) ~= "string" or name == "") and make and ns.SpellKnown(make) then name = ns.SpellNameFor(make) end
	if type(name) ~= "string" or name == "" then return nil end
	local icon = (C_Item and ns.safecall(C_Item.GetItemIconByID, item)) or ns.safecall(_G.GetItemIcon, item)
	if not icon and make then
		icon = ns.safecall(C_Spell and C_Spell.GetSpellTexture, make) or ns.safecall(_G.GetSpellTexture, make)
	end
	return { row = row, id = nil, name = name, icon = icon or FALLBACK_ICON, byBags = byBags }
end

-- Whether two learned lists name the same rows, spells, names and icons: a probe
-- that learned nothing new must not make the next scan refresh the buttons (a
-- refresh hides every button that is not lit).
local function SameList(a, b)
	if a.n ~= b.n then return false end
	for i, x in ipairs(a.list) do
		local y = b.list[i]
		if not y or x.row ~= y.row or x.id ~= y.id or x.name ~= y.name or x.icon ~= y.icon or x.byBags ~= y.byBags
			or x.pets ~= y.pets then
			return false
		end
	end
	return true
end

-- Whether one spell book holds the spell, yours or your pet's, asked of that one alone.
local function InBook(id, name, number)
	local book = _G.C_SpellBook
	if type(book) ~= "table" then return false end
	local bank = _G.Enum and _G.Enum.SpellBookSpellBank and _G.Enum.SpellBookSpellBank[name] or number
	return ns.safecall(book.IsSpellKnown, id, bank) == true or ns.safecall(book.IsSpellInSpellBook, id, bank, false) == true
end

-- Whether you, or your pet, can cast the spell; and whether it is the pet's.
local function ActiveSpell(id)
	local known = ns.SpellKnown(id) == true
	local pets = not InBook(id, "Player", 0) and InBook(id, "Pet", 1)
	if not (known or pets) then pets = ns.safecall(_G.IsSpellKnown, id, true) == true end
	if not (known or pets) then return false end
	local passive = _G.C_Spell and _G.C_Spell.IsSpellPassive
	if type(passive) ~= "function" then passive = _G.IsPassiveSpell end
	if type(passive) == "function" and ns.safecall(passive, id) == true then return false end
	return true, pets
end

-- The ranks an own-buff row casts: the spell picked in My own buffs for its
-- family, else every rank of the family (the best you know).
local function OwnCastRanks(row)
	local list = ns.OWN_BUFFS and ns.OWN_BUFFS[caps.class]
	for _, family in ipairs(list or {}) do
		if family.key == row.own then
			local pick, spell = ns.OwnPick(family)
			if spell and pick ~= "off" and type(spell.ranks) == "table" then return spell.ranks end
		end
	end
	return row.ranks
end

-- The ranks the Pack warning's click casts: the aspect picked in My own buffs when
-- it is one of the fighting aspects, then the row's own list (Falcon, Iron Hawk,
-- Hawk, Monkey). A pick of Cheetah, Pack or Viper falls back to the list.
local function SwitchRanks(row)
	local list = ns.OWN_BUFFS and ns.OWN_BUFFS[caps.class]
	for _, family in ipairs(list or {}) do
		if family.key == "aspect" then
			local _, spell = ns.OwnPick(family)
			if spell and type(spell.ranks) == "table" then
				for _, key in ipairs(row.switchKeys or {}) do
					if spell.key == key then
						local out = {}
						for _, id in ipairs(spell.ranks) do out[#out + 1] = id end
						for _, id in ipairs(row.ranks) do out[#out + 1] = id end
						return out
					end
				end
			end
		end
	end
	return row.ranks
end

-- Whether the player knows a rank the row watches.
local function WatchKnown(row)
	for _, id in ipairs(row.watch) do
		if ActiveSpell(id) then return true end
	end
	return false
end

-- A name from the client, never typed. Rows whose first known rank has a name.
function Moments.Learn()
	-- The probe wipes caps first, so the last list is kept here.
	local before = lastLearned
	lastLearned = nil
	caps.moments = nil
	local set = ns.MOMENTS[caps.class]
	if not set then
		if before then dirtyRefresh = true end
		return
	end
	local out = { list = {}, byKey = {}, byName = {}, n = 0 }
	-- A racial row (Racials.lua) is for its own race alone: the race's file name,
	-- as the break-free button reads it (BreakFree.lua, PlayerRace).
	local unitRace = _G.UnitRace
	local race = type(unitRace) == "function" and plain(select(2, unitRace("player"))) or nil
	for _, row in ipairs(set) do
		if BUILT[row.key] and row.items and not out.byKey[row.key] then
			local entry = LearnItem(row)
			if entry then
				out.list[#out.list + 1] = entry
				out.byKey[row.key] = entry
				out.n = out.n + 1
			end
		elseif BUILT[row.key] and row.ranks and not out.byKey[row.key]
			and (row.race == nil or row.race == race)
			and (not row.watch or WatchKnown(row)) then
			local casts = row.ranks
			if row.packWarn then casts = SwitchRanks(row) elseif row.own then casts = OwnCastRanks(row) end
			for _, rank in ipairs(casts) do
				local known, pets = ActiveSpell(rank)
				if known then
					local name = ns.SpellNameFor(rank)
					if type(name) == "string" and name ~= "" then
						local icon = ns.safecall(C_Spell and C_Spell.GetSpellTexture, rank)
							or ns.safecall(_G.GetSpellTexture, rank) or FALLBACK_ICON
						local entry = { row = row, id = rank, name = name, icon = icon, pets = pets }
						-- An own-buff row may share a spell with a generated row: its own button.
						if out.byName[name] and not row.own and not row.watch then break end
						out.list[#out.list + 1] = entry
						out.byKey[row.key] = entry
						if not row.own and not row.watch then out.byName[name] = entry end
						out.n = out.n + 1
						break
					end
				end
			end
		end
	end
	if out.n > 0 and before and SameList(before, out) then
		caps.moments, lastLearned = before, before
		return
	end
	if out.n > 0 then caps.moments, lastLearned = out, out end
	if out.n > 0 or before then dirtyRefresh = true end
end

-- Whether this character has a moment row learned (the options page asks).
function Moments.Has(key)
	local mine = caps.moments
	return mine ~= nil and mine.byKey[key] ~= nil
end

-- Whether a row is this character's to learn still: a spell its class is taught (`later`,
-- ActionsData.lua: true, or the mask of the races that are) and it does not know. A rune's,
-- an item's, a warning and your own buffs wait for what they are about, and a race has its
-- own from the first day. Two rows of one
-- spell, on yourself and on a friend, are on the page once: the first.
function Moments.Later(key)
	if Moments.Has(key) then return false end
	local unitRace = _G.UnitRace
	local id = type(unitRace) == "function" and plain(select(3, unitRace("player"))) or nil
	local mine, seen = caps.moments, {}
	for _, row in ipairs(ns.MOMENTS[caps.class] or {}) do
		local ours = BUILT[row.key] and row.ranks and not (row.own or row.watch or row.packWarn)
			and row.race == nil and (row.category == nil or row.later ~= nil)
		if ours and type(row.later) == "number" then
			ours = type(id) == "number" and math.floor(row.later / 2 ^ (id - 1)) % 2 == 1
		end
		local name = ours and Moments.NameOf(row.key)
		if name then
			if row.key == key then return not seen[name] and not (mine and mine.byName[name]) end
			seen[name] = true
		end
	end
	return false
end

-- The switch of a spell still to be learned, for every row of it: which of the two is learned
-- is not known yet.
function Moments.SetLater(key, on)
	local name = Moments.NameOf(key)
	for _, row in ipairs(ns.MOMENTS[caps.class] or {}) do
		if row.key == key or name and row.later ~= nil and Moments.NameOf(row.key) == name then
			ns.db.profile.moments[row.key] = on == true
		end
	end
end

-- The name the client gives a row's spell, for the options page: the learned
-- one, or the client's name for the row's first rank (Ice Block, for the switch
-- of Cold Snap, which brings it back, whether or not Ice Block is known).
-- The icon of a row's spell, for the options page, as NameOf finds its name.
function Moments.IconOf(key)
	local mine = caps.moments
	local entry = mine and mine.byKey[key]
	-- A warning is named for the spell it watches, its card keeps the click's icon.
	for _, row in ipairs(ns.MOMENTS[caps.class] or {}) do
		if row.key == key and row.watch then
			return ns.safecall(_G.C_Spell and _G.C_Spell.GetSpellTexture, row.watch[1])
		end
	end
	if entry and entry.icon then return entry.icon end
	for _, row in ipairs(ns.MOMENTS[caps.class] or {}) do
		if row.key == key and row.ranks then
			return ns.safecall(_G.C_Spell and _G.C_Spell.GetSpellTexture, (row.watch or row.ranks)[1])
		end
	end
	return nil
end

function Moments.NameOf(key)
	local mine = caps.moments
	local entry = mine and mine.byKey[key]
	if entry and not entry.row.watch then return entry.name end
	for _, row in ipairs(ns.MOMENTS[caps.class] or {}) do
		if row.key == key and row.ranks then
			local name = ns.SpellNameFor((row.watch or row.ranks)[1])
			if type(name) == "string" and name ~= "" then return name end
		end
	end
	return nil
end

-- A card's picture, name and word for the options page, whatever kind of card it is.
function Moments.FaceOf(key)
	local card = Layout.Card(key)
	if card then
		local icon, name, word = card.face()
		return plain(icon) or FALLBACK_ICON, plain(name) or word, word
	end
	for _, row in ipairs(ns.MOMENTS[caps.class] or {}) do
		if row.key == key then
			local name = Moments.NameOf(key)
			return plain(Moments.IconOf(key)) or FALLBACK_ICON, name, ns.OwnTile.Would(row) and plain(name) or Card.WordOf(row), row
		end
	end
	return FALLBACK_ICON, nil, ""
end

-- The name of the reagent a row's spell asks for, where the client has it loaded.
function Moments.ReagentName(key)
	for _, row in ipairs(ns.MOMENTS[caps.class] or {}) do
		if row.key == key and row.reagent then return ns.ReagentName and ns.ReagentName(row.reagent) end
	end
	return nil
end

-- Internal slots have no public binding. The one prompt is selected by context.
function Moments.Command(key)
	return nil
end

-- Whether a card can light on this client at all: false where what it waits for is hidden
-- from Lua in a fight and the game has no way to draw it either. A hit's school is not: of UNIT_COMBAT
-- only the amount is a SecretValue (UnitDocumentation.lua, forever and live branches, read 2026-12-30).
local HIDDEN = { partylowhealth = true, impaired = true, selfimpaired = true }
local BOXED = { removable = true, stealable = true, selfcleanse = true }
function Moments.CanLight(row)
	if caps.secretRestrictions ~= true then return true end
	for _, need in ipairs(row.needs or {}) do
		if HIDDEN[need] or BOXED[need] and not ns.NeedBox.Would(row) then return false end
	end
	return true
end

-- The first cards offered to somebody with none on: the class's own list (MomentsData.lua),
-- of what is learned and can light here. Under two there is no offer.
local STARTERS = 4
function Moments.Starters()
	local out, mine = {}, caps.moments
	for _, key in ipairs(ns.MOMENT_STARTERS[caps.class] or {}) do
		local entry = mine and mine.byKey[key]
		if entry and #out < STARTERS and Moments.CanLight(entry.row) then out[#out + 1] = key end
	end
	return #out > 1 and out or {}
end

-- Why a card stayed dark, the most telling first, in the player's words; what is left out
-- (no target, not in a fight) is no answer to "why did it never light".
local function Reasons()
	local cast, locked = L["your target's cast could not be interrupted"], L["something kept you from casting it"]
	return {
		{ "it cannot be interrupted", cast }, { "your interrupts did nothing to it", cast },
		{ "out of range", L["out of range"] }, { "whoever is low is out of reach", L["out of range"] },
		{ "cooling down", L["cooling down"] }, { "not enough mana", L["not enough mana"] },
		{ "the game says it cannot be cast now", locked }, { "you cannot cast it now", locked },
		{ "the game locks it under this loss of control", locked },
		{ "Forbearance", locked }, { "Weakened Soul", locked }, { "Hypothermia", locked },
	}
end
-- One line of what a card did since the login, for the options page; nil before a fight.
function Moments.Told(key)
	local s = seen[key]
	if not (s and s.fought) then return nil end
	if s.game then return L["The game decides this one, so Manners cannot count it."] end
	if s.lit > 0 then return L["Since you logged in: lit %d, pressed %d."]:format(s.lit, s.pressed) end
	for _, each in ipairs(Reasons()) do
		if s.why[each[1]] then return L["Not lit since you logged in: %s."]:format(each[2]) end
	end
	return L["Not lit since you logged in: it was not needed."]
end

function Moments.Rows()
	local mine = caps.moments
	return mine and mine.list or {}
end

---------------------------------------------------------------------------
-- the trail
---------------------------------------------------------------------------

local function Trail(slot, text, always)
	local now = GetTime()
	if not always then
		if slot.trailAt and now - slot.trailAt < TRAIL_GAP then return end
		if (slot.trailCount or 0) >= TRAIL_MAX then return end
		slot.trailAt = now
		slot.trailCount = (slot.trailCount or 0) + 1
	end
	ns.Trail("fight", ("moment %s: %s"):format(slot.row.key, text))
end

-- What a lit button saw, in words, for the trail.
local function Why(slot)
	local parts = {}
	for _, name in ipairs(slot.row.needs) do
		if name ~= "fight" then parts[#parts + 1] = Sense.WORDS[name] or name end
	end
	return table.concat(parts, ", ")
end

---------------------------------------------------------------------------
-- the cover and what is painted
---------------------------------------------------------------------------

-- Whether the cover is up: while the button is dark. A card lit, or lit by the game,
-- takes one click.
local function CoverWanted(slot)
	return slot.mouseOn == true and slot.state == "dark"
end
Moments.CoverWanted = CoverWanted

local function FadeTo(slot, to, seconds)
	local from = slot.face:GetAlpha()
	slot.fadeTo = to
	if from == to then
		slot.fading = false
		return
	end
	slot.fadeFrom, slot.fadeAt, slot.fadeFor, slot.fading = from, GetTime(), seconds, true
	fader:Show()
end

local function Still(slot, alpha)
	slot.face:SetAlpha(alpha)
	slot.fading, slot.fadeTo = false, alpha
end

local function FadeTick()
	local now, any = GetTime(), false
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.fading then
			local t = (now - slot.fadeAt) / slot.fadeFor
			if t >= 1 then
				Still(slot, slot.fadeTo)
				-- The last of a card that was lit as the fight ended.
				if slot.leaving then
					slot.leaving = false
					slot.cover:Hide()
					if not InCombatLockdown() then slot.button:Hide() end
				end
			else
				slot.face:SetAlpha(slot.fadeFrom + (slot.fadeTo - slot.fadeFrom) * t)
				any = true
			end
		end
	end
	if not any then fader:Hide() end
end

-- A card arriving, as a lit one stands whatever a press had made of it.
local function Appear(slot)
	if slot.fadeTo == 1 then return end
	Card.Rest(slot)
	-- Half faded, the game's tile would let the lit card under it through.
	if slot.tiled then return Still(slot, 1) end
	FadeTo(slot, 1, FADE_IN)
end

local function Vanish(slot)
	if slot.tiled then return Still(slot, 0) end
	if slot.fadeTo ~= 0 then FadeTo(slot, 0, FADE_OUT) end
end

-- Where only the game knows whether your target's cast can be stopped, the cast itself is
-- still seen: such a card sounds, though what is on the screen is the game's to say.
local function Heard(slot)
	return slot.state == "lit" or slot.state == "game" and slot.needs.interruptible == true
end

local function OnLeave(slot)
	slot.peek:Hide()
	if slot.tipShown then
		slot.tipShown = false
		Layout.HideTip(slot.button)
	end
end

-- Applies a verdict to the art and the cover only: regions and unprotected
-- frames, allowed in a fight. To dark the cover goes first and no client call is
-- made; to game the client's paint comes first and the state only after it
-- returned, so a throw leaves the previous, consistent state. A card at rest
-- (slot.resting) is dark with the game's calm tile left standing over nothing.
local function Apply(slot, state)
	local was = slot.state
	if state == "dark" then
		if was ~= "dark" then OnLeave(slot) end
		slot.state = "dark"
		slot.cover:SetShown(CoverWanted(slot))
		ns.NeedBox.Show(slot, false)
		if slot.resting then
			slot.inner:SetAlpha(0)
			return Still(slot, 1)
		end
		Vanish(slot)
		return
	end
	if state == "lit" then
		slot.inner:SetAlpha(1)
		ns.NeedBox.Show(slot, false)
		slot.state = "lit"
		slot.peek:Hide()
		Appear(slot)
		slot.cover:SetShown(CoverWanted(slot))
		return
	end
	local game = slot.game
	if not game then return Apply(slot, "dark") end
	local kind, rawA, rawList, count = game[1], game[2], game[3], game[4]
	if not Sense.Paint(slot.inner, kind, rawA, rawList, count) then
		slot.why = "the game refused the paint for " .. kind
		return Apply(slot, "dark")
	end
	ns.NeedBox.Show(slot, kind == "box")
	if was == "lit" then OnLeave(slot) end
	slot.state = "game"
	Appear(slot)
	slot.cover:SetShown(CoverWanted(slot))
	-- The pointer may have been resting there all along.
	if was ~= "game" and slot.mouseOn and slot.button:IsMouseOver() then slot.peek:Show() end
end

-- Shows the cards that are needed, each where it sits, and raises the cover of every
-- other: art and unprotected frames, allowed in a fight. `selected` is the most urgent
-- card shown, for the check-up. The ring and the sound are for a card that has just gone
-- plainly lit, each once while it stays so (`rang`), or once a cast: one only the game may
-- show (hidden health, from the pull on) may be nothing on the screen, and the card
-- left when a more urgent one goes is no new need. An interrupt the game judges sounds
-- with no ring (Heard).
local function Route()
	if previewing then return end
	local best, ring, sound
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.button then
			local shown = slot.armed == true and slot.state ~= "dark" and (slot.row.peace == true or Sense.fighting)
			slot.cover:SetShown(CoverWanted(slot) or slot.leaving == true)
			if shown then
				if not best or Priority(slot) < Priority(best) then best = slot end
				if slot.rang ~= true and Heard(slot) then
					if slot.state == "lit" and (not ring or Priority(slot) < Priority(ring)) then ring = slot end
					if not sound or Priority(slot) < Priority(sound) then sound = slot end
				end
				Card.Write(slot)
				Appear(slot)
			elseif not slot.resting then
				Vanish(slot)
			end
			slot.rang = shown and Heard(slot)
		end
	end
	Moments.selected = best
	if not sound then return end
	local now = GetTime()
	if ring and (not rangAt or now - rangAt > RING_APART) then
		rangAt = now
		Card.Ring(ring)
	end
	local m, rank = Profile() and Profile().moments, Priority(sound)
	local apart = (sound.newCast or soundRank and rank < soundRank) and URGENT_APART or SOUND_APART
	sound.newCast = nil
	if Sense.fighting and type(_G.PlaySound) == "function" and type(m) == "table"
		and (m.alertSound == true or sound.row.alert == "strong") and (not soundAt or now - soundAt >= apart) then
		soundAt, soundRank = now, rank
		ns.Guard("combat alert sound", _G.PlaySound, ALERT_SOUND, ALERT_CHANNEL)
	end
end
Moments.Route = Route

-- A click a dark card swallowed.
local function CoverDown(slot, mouse)
	-- Only the left button counts: a right or middle press is the player's camera
	-- or a click on the world.
	if mouse ~= "LeftButton" then return end
	slot.tally.cover = slot.tally.cover + 1
	Trail(slot, "the cover took a click (dark: " .. tostring(slot.why or "no need") .. ")")
end

---------------------------------------------------------------------------
-- judging a slot
---------------------------------------------------------------------------

-- A button that works out of a fight too is on the screen out of one only while
-- it is lit: the driver leaves it alone at peace. Never under the lockdown.
local function PeaceShow(slot, state)
	local button = slot.button
	if state == "dark" then
		if button:IsShown() then button:Hide() end
	elseif not button:IsShown() then
		button:Show()
	end
end

-- Whether a dark slot is waiting on something that changes with no event: a
-- cooldown ending, a mob walking into range, a spell the game will call castable
-- in a moment, an aura that forbids the spell or covers you running out unseen.
local PENDING = { ["cooling down"] = true, ["out of range"] = true, ["not enough mana"] = true,
	["the game says it cannot be cast now"] = true, ["you cast it a moment ago"] = true,
	["you cannot cast it now"] = true, ["your interrupts did nothing to it"] = true,
	["Forbearance"] = true, ["Weakened Soul"] = true, ["Hypothermia"] = true,
	["a loss of control not read yet"] = true, ["whoever is low is out of reach"] = true,
	["you cast it on them a moment ago"] = true, ["what it brings back is still on you"] = true }

local function Judge(slot, now)
	-- The preview shows every card lit with nothing armed: a verdict would take it down.
	if previewing then return end
	local state, why, note = Sense.Evaluate(slot, now)
	-- A button the pull left with no macro (no gem to use or conjure, a macro over
	-- the limit, no name to target you by) is shown for the fight but casts
	-- nothing: its card never lights, or a click on it would do nothing.
	if state ~= "dark" and slot.armedMacro == nil then
		state, why, note = "dark", "no macro on it", nil
	end
	local was = slot.state
	if state == "dark" and why ~= slot.why and slot.seen then slot.seen.why[why or ""] = true end
	slot.why, slot.note = why, note
	local resting = state == "dark" and ns.OwnTile.Rests(slot, now)
	if state == "game" or state ~= was or resting ~= (slot.resting == true) then
		slot.resting = resting
		Apply(slot, state)
		-- The game's first refusal of a paint: judged again without it.
		if state == "game" and slot.state == "dark" then
			local again, reason, over = Sense.Evaluate(slot, now)
			if again == "lit" then
				slot.why, slot.note, note = reason, over, over
				Apply(slot, again)
			end
		end
		state = slot.state
		if state ~= was and slot.row.peace == true and not InCombatLockdown() then PeaceShow(slot, state) end
	end
	-- An urgent card held dark for a reason that passes by itself: one line for the
	-- episode, so a check-up says what it waited on (the global cooldown, a cooldown
	-- the game gave no flag for, a spell the game would not call castable).
	if slot.row.fast and state == "dark" and PENDING[why] and Sense.fighting then
		if slot.heldWhy ~= why then
			slot.heldWhy = why
			-- Not under the trail's gap of two seconds, which a held row that lights a
			-- moment later would hand to this line and take from its own lit line: one
			-- line a reason, and a count of its own.
			if (slot.heldCount or 0) < TRAIL_MAX then
				slot.heldCount = (slot.heldCount or 0) + 1
				Trail(slot, ("held dark: %s; global cooldown %s; onGCD %s"):format(tostring(why), Sense.GcdWord(),
					tostring(slot.onGCD)), true)
			end
		end
	else
		slot.heldWhy = nil
	end
	-- The words of a card that is lit or left to the game, written at every look: they
	-- stay true to the facts under them (Blink's kind of loss of control and a ward's
	-- route are read again each time, so a root that becomes a stun is said so), and
	-- only the text of a font string is written, when the words have changed
	-- (Card.Write), which a fight allows.
	if state ~= "dark" then Card.Write(slot) end
	if state == was then return end
	if state == "lit" then
		slot.tally.lit = slot.tally.lit + 1
		slot.seen.lit = slot.seen.lit + 1
		Trail(slot, "lit (" .. Why(slot) .. (note and ("; passed over: " .. note) or "")
			.. (slot.lockFlag ~= nil and ("; the game's lock flag for it: " .. tostring(slot.lockFlag)) or "") .. ")")
	elseif state == "game" then
		slot.tally.game = slot.tally.game + 1
		slot.seen.game = true
		Trail(slot, "left to the game (" .. tostring(why) .. "; the rest: " .. Why(slot) .. ")")
	end
end


local function Flush()
	flushDue = false
	if not Sense.fighting then return end
	local now, pending = GetTime(), false
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed then
			if slot.reread then slot.castOn, slot.reread = nil, false end
			Judge(slot, now)
			if slot.state ~= "dark" or PENDING[slot.why] then pending = true end
		end
	end
	Route()
	if pending and not recheckDue then
		local timer = _G.C_Timer
		if type(timer) == "table" and type(timer.After) == "function" then
			recheckDue = true
			timer.After(RECHECK, function()
				recheckDue = false
				ns.Guard("moments", Flush)
			end)
		end
	end
end

local function Schedule()
	if flushDue then return end
	local timer = _G.C_Timer
	if type(timer) ~= "table" or type(timer.After) ~= "function" then return end
	flushDue = true
	timer.After(FLUSH, function() ns.Guard("moments", Flush) end)
end

-- Read again and painted at once, for the events that begin a moment.
local function JudgeAll(only)
	local now = GetTime()
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed and (only == nil or slot.needs[only]) then Judge(slot, now) end
	end
	Route()
end

-- For MomentsSense.lua: a verdict it learned outside an event (the interrupt
-- memory) painted at once.
Sense.Rejudge = JudgeAll

-- Dark at once, with no read: the cast ended.
local function Darken(only, why)
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed and slot.needs[only] then
			slot.why = why
			if slot.state ~= "dark" then Apply(slot, "dark") end
		end
	end
	Route()
end

-- An own buff kept by its clock: one timer, to look again as the clock runs out.
local function WakeOwn(slot, now)
	local own = slot.own
	local ends = own and slot.ownRoute == "watch" and own.endsAt
	if not ends or ends <= now then return end
	local timer = _G.C_Timer
	if type(timer) ~= "table" or type(timer.After) ~= "function" then return end
	if own.wakeFor == ends then return end
	own.wakeFor = ends
	timer.After(ends - now + 0.05, function()
		if own.wakeFor == ends then own.wakeFor = nil end
		if Sense.fighting then ns.Guard("moments", Flush) end
	end)
end

---------------------------------------------------------------------------
-- the button
---------------------------------------------------------------------------

-- A press, by its key or a left click. The press the prompt filed is not this
-- one's, so it is let go. A click that reached the button while the cover stood
-- over it (and no key can have pressed it) is a leak: counted, told, never
-- hidden.
local function PreClick(slot, mouse)
	if mouse ~= "LeftButton" or not slot.armedMacro then return end
	local now = GetTime()
	local pending = ns.pendingClick
	if pending and ns.ExpirePendingClick then
		ns.ExpirePendingClick(pending, L["you cast %s instead"]:format(slot.name))
	end
	-- A target heal can finish after the usual press window.
	local castTime = slot.row.category == "target_heal" and slot.id and ns.CastMs(slot.id) / 1000 or 0
	slot.waitUntil = now + PRESS_WINDOW + castTime
	slot.went = false
	local tally, state = slot.tally, slot.state
	if slot.keyLabel == nil and slot.cover:IsShown() then
		tally.leak = tally.leak + 1
		-- Counted for this session: a leak long ago is not this session's fault.
		slot.leakTotal = (slot.leakTotal or 0) + 1
		Trail(slot, "the cover let a click through", true)
	end
	if state == "lit" then
		tally.pressedLit = tally.pressedLit + 1
		Trail(slot, "pressed: lit", true)
	elseif state == "game" then
		tally.pressedGame = tally.pressedGame + 1
		Trail(slot, "pressed: left to the game: " .. tostring(slot.why), true)
	else
		tally.pressedDark = tally.pressedDark + 1
		Trail(slot, "pressed: dark: " .. tostring(slot.why or "no need"), true)
	end
	if state ~= "dark" then
		slot.seen.pressed = slot.seen.pressed + 1
		slot.pressSerial = (slot.pressSerial or 0) + 1
		local serial = slot.pressSerial
		local timer = _G.C_Timer
		if type(timer) == "table" and type(timer.After) == "function" then
			-- Seen at once, on a card only the game lights too: the flash is on inner.
			Card.Press(slot)
			timer.After(PRESS_WHITE, function() Card.Pressed(slot) end)
			timer.After(PRESS_WORD, function()
				if slot.pressSerial == serial then Card.Rest(slot) end
			end)
			timer.After(SILENT_SECONDS + castTime, function()
				if slot.pressSerial == serial and not slot.went then
					tally.silent = tally.silent + 1
					Trail(slot, "pressed lit, nothing went out", true)
				end
			end)
		end
	end
end

local function OnEnter(slot, self)
	if slot.state == "dark" then return end
	-- Lit or not, only the game knows: what a click casts, under the card.
	if slot.state == "game" then slot.peek:Show() end
	local tip = _G.GameTooltip
	if not tip then return end
	tip:SetOwner(self, "ANCHOR_TOP")
	local held
	for _, item in ipairs(slot.row.items or {}) do
		if slot.count and (slot.count[item] or 0) > 0 then
			held = item
			break
		end
	end
	if slot.id and type(tip.SetSpellByID) == "function" then
		tip:SetSpellByID(slot.id)
	elseif held and type(tip.SetItemByID) == "function" then
		tip:SetItemByID(held)
	else
		tip:AddLine(tostring(slot.name), 1, 1, 1)
	end
	-- The card's own reason, in the player's language (Why is the log's English).
	tip:AddLine(slot.tiled and slot.row.own and slot.state == "game" and Card.CALM or Card.Reason(slot), 0.75, 0.75, 0.75, true)
	tip:AddLine(L["Click the card to cast it."], 0.75, 0.75, 0.75, true)
	local key = slot.row.key
	ns.AddSettingsLine(tip, "appearance.moment" .. key:sub(1, 1):upper() .. key:sub(2))
	slot.tipShown = true
	tip:Show()
end

-- Runs in the restricted environment: every armed button shown for the fight,
-- hidden after, except a button that keeps its own show out of a fight.
local SNIPPET = [=[
	for i = 1, 64 do
		local b = self:GetFrameRef("m" .. i)
		if b then
			local on = self:GetAttribute("manners-on-" .. i)
			if newstate == "fight" then
				if on then b:Show(true) else b:Hide(true) end
			elseif not (on and self:GetAttribute("manners-keep-" .. i)) then
				b:Hide(true)
			end
		end
	end
]=]

-- The button's level in the client's stack with every frame of its own over it, as Create
-- made them. Out of a fight only (Groups.lua, Levels).
function Moments.SetLevel(slot, level)
	if slot.button:GetFrameLevel() == level then return end
	slot.button:SetFrameLevel(level)
	slot.face:SetFrameLevel(level + 1)
	slot.inner:SetFrameLevel(level + 3)
	slot.mark:SetFrameLevel(level + 4)
	if slot.tile then slot.tile.holder:SetFrameLevel(level + 5) end
	if slot.box then slot.box.wrap:SetFrameLevel(level + 5) end
	slot.cover:SetFrameLevel(level + 10)
end

local function Create(n)
	if slots[n] or InCombatLockdown() then return slots[n] end
	local slot = { n = n, state = "dark", tally = NewTally(), needs = {} }
	local button = CreateFrame("Button", "MannersMoment" .. n, UIParent, "SecureActionButtonTemplate")
	button:SetFrameStrata("MEDIUM")
	button:SetClampedToScreen(false)
	button:RegisterForClicks("AnyDown")
	-- Only the left button casts; the others go through the button (and its cover)
	-- to the world, so the camera turns under an invisible one. Out of combat here.
	if type(button.SetPassThroughButtons) == "function" then
		button:SetPassThroughButtons("RightButton", "MiddleButton", "Button4", "Button5")
	end
	-- A key press is a down click (Prompt/Panel.lua explains).
	button:SetAttribute("pressAndHoldAction", true)
	button:EnableMouse(false)
	if type(button.SetHitRectInsets) == "function" then button:SetHitRectInsets(0, 0, 0, 0) end
	for i = 2, 31 do
		if i <= 5 then button:SetAttribute("type" .. i, "none") end
		button:SetAttribute("*type" .. i, "none")
	end
	local level = button:GetFrameLevel()
	local face = CreateFrame("Frame", nil, button)
	face:SetAllPoints(button)
	face:SetFrameLevel(level + 1)
	face:SetAlpha(0)
	local inner = CreateFrame("Frame", nil, face)
	inner:SetAllPoints(face)
	inner:SetFrameLevel(level + 3)
	inner:SetAlpha(1)
	-- A frame of Lua's own above inner, which the game may paint away.
	local mark = CreateFrame("Frame", nil, face)
	mark:SetAllPoints(face)
	mark:SetFrameLevel(level + 4)
	local cover = CreateFrame("Frame", nil, button)
	cover:SetAllPoints(button)
	cover:SetFrameLevel(level + 10)
	cover:EnableMouse(true)
	cover:SetScript("OnMouseDown", function(_, mouse) ns.Guard("moments", CoverDown, slot, mouse) end)
	-- The other buttons reach the world (the camera turns under the invisible
	-- cover); written here, out of combat, on an unprotected frame.
	if type(cover.SetPassThroughButtons) == "function" then
		cover:SetPassThroughButtons("RightButton", "MiddleButton", "Button4", "Button5")
	end
	cover:Hide()
	button:SetScript("PreClick", function(_, mouse) ns.Guard("moments", PreClick, slot, mouse) end)
	button:SetScript("OnEnter", function(self) OnEnter(slot, self) end)
	button:SetScript("OnLeave", function() OnLeave(slot) end)
	button:Hide()
	slot.button, slot.face, slot.inner, slot.mark, slot.cover = button, face, inner, mark, cover
	-- The card's regions (the edge, the icon, the word, the ring) are on
	-- these frames, made out of a fight here.
	Card.Build(slot)
	slots[n] = slot
	if not fader then
		fader = CreateFrame("Frame")
		fader:Hide()
		fader:SetScript("OnUpdate", FadeTick)
		Sense.Probe(inner)
	end
	if not header and type(_G.RegisterStateDriver) == "function" then
		local ok, made = pcall(CreateFrame, "Frame", nil, UIParent, "SecureHandlerStateTemplate")
		if ok and type(made) == "table" and type(made.SetFrameRef) == "function" then
			made:SetAttribute("_onstate-" .. STATE, SNIPPET)
			_G.RegisterStateDriver(made, STATE, DRIVER)
			header = made
		end
	end
	if not ev then
		ev = CreateFrame("Frame")
		Moments.frame = ev
		ev:SetScript("OnEvent", function(_, event, unit, ...)
			-- The busiest ones of a fight come first, outside the guard's closure.
			ns.Guard("moments", Moments.OnEvent, event, unit, ...)
		end)
		Sense.ProbeEvents(ev, ALL_EVENTS)
		ev:RegisterEvent("PLAYER_REGEN_DISABLED")
		ev:RegisterEvent("UPDATE_BINDINGS")
	end
	return slot
end

---------------------------------------------------------------------------
-- the macro, keys, mouse and place: out of combat only
---------------------------------------------------------------------------

-- A gem row: one /use line for each kind in the bags, best first; with none in
-- the bags, a line for every gem the mage can conjure, so a gem made in the
-- fight still serves. Slow Fall lands on you: [@player] where the client parses
-- a unit in a conditional, else the one self-cast shape known to work on Forever
-- (Prompt/Macro.lua, STRATEGIES.self: you targeted by name, the cast, your target
-- handed back). No bare cast, which a client with auto self-cast off answers by
-- asking for a target, and no /cleartarget, which would drop a friend for good.
local function MacroFor(slot)
	local row = slot.row
	if row.items then
		local lines, counts = {}, slot.count or {}
		for _, id in ipairs(row.items) do
			if (counts[id] or 0) > 0 then lines[#lines + 1] = "/use item:" .. id end
		end
		if #lines == 0 then
			for i, id in ipairs(row.items) do
				local make = row.makes and row.makes[i]
				if make and ns.SpellKnown(make) then lines[#lines + 1] = "/use item:" .. id end
			end
		end
		if #lines == 0 then return nil end
		-- A cast under way refuses an item's use: the press stops it first, as a spell's does.
		return (row.stop and "/stopcasting\n" or "") .. table.concat(lines, "\n")
	end
	-- Never before a spell with a cast time of its own (a heal): a second press while
	-- the card is still lit would cut short the very cast the first began. Nor before the
	-- pet's own spell (Spell Lock), which waits for no cast of yours.
	local stop = row.stop and not (slot.entry and slot.entry.pets) and (slot.id == nil or ns.CastMs(slot.id) == 0) and "/stopcasting\n" or ""
	if row.self then
		if caps.conditionalTargeting then
			slot.shape = "[@player]"
			return stop .. "/cast [@player] " .. slot.name
		end
		local line = Prompt.SelfTargetLine and Prompt.SelfTargetLine()
		if not line then
			slot.shape = "no name for you"
			return nil
		end
		slot.shape = "target yourself by name, cast, hand the target back"
		return stop .. line .. "\n/cast " .. slot.name .. "\n/targetlasttarget"
	end
	return stop .. "/cast " .. slot.name
end

local function Disarm(slot)
	local button = slot.button
	if slot.armedMacro ~= nil or button:GetAttribute("macrotext1") ~= nil then
		button:SetAttribute("type1", nil)
		button:SetAttribute("macrotext1", nil)
		button:SetAttribute("type", nil)
		button:SetAttribute("macrotext", nil)
	end
	slot.armedMacro = nil
end

local function Arm(slot)
	if InCombatLockdown() then return end
	local macro = MacroFor(slot)
	if macro == nil then
		Disarm(slot)
		slot.tooLong = false
		return
	end
	if #macro > ns.MACRO_LIMIT then
		Disarm(slot)
		slot.tooLong = true
		return
	end
	slot.tooLong = false
	local button = slot.button
	if macro == slot.armedMacro and button:GetAttribute("macrotext1") == macro then return end
	button:SetAttribute("type1", "macro")
	button:SetAttribute("macrotext1", macro)
	button:SetAttribute("type", "macro")
	button:SetAttribute("macrotext", macro)
	slot.armedMacro = macro
end

local function ReadKey(slot)
	slot.keyLabel = nil
end

-- A button takes a click only when no key is bound (then a click is the only way
-- to cast it): with a key, clicks reach the world and no cover is used. The
-- client refuses EnableMouse on a protected frame under the lockdown.
local function SetMouse(slot, fight)
	if InCombatLockdown() then return end
	-- Click casts off (moments.clickThrough): a card is a light to read,
	-- never a button, so nothing of it catches a click meant for the world. The
	-- client allows no change to that in a fight: a card cannot take clicks
	-- while lit and none while dark.
	local m = Profile() and Profile().moments
	local on = slot.keyLabel == nil and not (fight and type(m) == "table" and m.clickThrough == true)
	slot.button:EnableMouse(on)
	slot.mouseOn = on
end

local Place

Priority = function(slot)
	local row, needs = slot.row, slot.needs or {}
	-- A row that names its own place among the others (MomentsData.lua: Blessing
	-- of Sacrifice after the heals, Divine Intervention last of them).
	if row and type(row.order) == "number" then return row.order end
	local category = row and row.category
	if category == "self_warning" then return 0 end
	if category == "interrupt" or needs.casting or needs.interruptible then return 1 end
	if needs.stuck or needs.impaired or needs.selfimpaired or row and row.key == "blink" then return 2 end
	if needs.falling then return 2 end
	if category == "self_heal" or category == "party_heal" or category == "target_heal" then return 3 end
	-- A ward (`school`) is a defence, as the options file it.
	if category == "enemy_self_heal" or category == "self_defense" or needs.lowhealth or needs.selfcleanse
		or row and row.school then return 4 end
	if category == "enemy_dispel" or needs.removable or needs.stealable then return 5 end
	if category == "self_resource" or needs.lowmana or needs.lowpower or needs.itemready then return 6 end
	if category == "self_buff" then return 7 end
	return 50
end
Moments.Priority = Priority

-- The armed slots.
local function Armed()
	local out = {}
	for n = 1, MAX do
		if slots[n] and slots[n].armed then out[#out + 1] = slots[n] end
	end
	return out
end

-- Every card that is on at its place in its group, the cure and the others that are no
-- action of the page with them. An older profile is carried over first. Out of a fight only.
Place = function()
	local db = Profile()
	if InCombatLockdown() then return end
	if not (db and Active() and type(db.moments) == "table") then
		waiting = nil
		return
	end
	Moments.Groups.Migrate(db.moments)
	-- The cure and the others ask for this before the actions were gone through, at a login and
	-- on another profile: a card new to the groups would join one that looks empty.
	local early = settledFor ~= db.moments
	Moments.Groups.Place(Armed(), early)
	waiting = early or db.moments.row.version ~= 2
	if moving then Moments.Move.Show() end
end
Moments.Place = Place

-- Everything moved back: one row at its usual place and size.
function Moments:ResetPosition()
	return Moments.Groups.Reset()
end

-- Where a cooldown already running before the pull is known from: plain start
-- and length say it, and Manners' own clock keeps it where the fight hides them.
local function Seed(slot, now)
	if not slot.id then return end
	local _, start, duration = Sense.Cool(slot.id)
	if type(start) == "number" and type(duration) == "number" and duration > 1.5 then
		local left = start + duration - now
		if left > 0 then slot.readyAt = now + left end
	end
end

-- The fall watch: no event says you are falling on any client, so a plain frame
-- asks IsFalling every 0.2 s, and only while it can matter: you move (the two
-- movement events), you are in a fight (a knock-back), you are falling, or for
-- three seconds after the last of those. Standing still out of a fight it is
-- hidden and costs nothing.
local function JudgeKeep(now)
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed and slot.needs.falling then Judge(slot, now) end
	end
	Route()
end

local function WatchRead()
	local now = GetTime()
	local falling = Sense.ReadFall(now)
	if falling or Sense.moving or Sense.fighting then watchHold = now + WATCH_HOLD end
	JudgeKeep(now)
	if not (falling or Sense.moving or Sense.fighting or now < watchHold) then watch:Hide() end
end

local function WatchShow(now)
	if not watch or not fallOn then return end
	watchHold = now + WATCH_HOLD
	watchWait = WATCH_STEP
	watch:Show()
end

-- One event of the out-of-a-fight set, registered or dropped.
local function PeaceSet(name, want, unit)
	if want then
		if not peaceEvents[name] and Sense.accepted[name] then
			if unit then ev:RegisterUnitEvent(name, unit) else ev:RegisterEvent(name) end
			peaceEvents[name] = true
		end
	elseif peaceEvents[name] then
		ev:UnregisterEvent(name)
		peaceEvents[name] = nil
	end
end

local function SetRegistered(on)
	if ev == nil then return end
	-- Own casts, the control events and the movement events, kept while an armed
	-- row needs them.
	local wantOwn = false
	local wantControl = false
	local wantMove = false
	local wantOwnAura = false
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed then
			wantOwn = true
			if slot.needs.stuck then wantControl = true end
			if slot.needs.falling then wantMove = true end
			-- An own buff kept by its record is read again when your auras change.
			if (slot.needs.owngone or slot.needs.packup) and slot.ownRoute == "watch" then wantOwnAura = true end
		end
	end
	if wantMove then
		if not watch then
			watch = CreateFrame("Frame")
			watch:Hide()
			watch:SetScript("OnUpdate", function(_, elapsed)
				watchWait = watchWait + elapsed
				if watchWait < WATCH_STEP then return end
				watchWait = 0
				ns.Guard("moments", WatchRead)
			end)
		end
		fallOn = true
	elseif fallOn then
		fallOn = false
		Sense.fallSince, Sense.fallSecret = nil, false
		if watch then watch:Hide() end
	end
	if wantMove then
		if not moveOn then
			for _, name in ipairs({ "PLAYER_STARTED_MOVING", "PLAYER_STOPPED_MOVING" }) do
				if Sense.accepted[name] then ev:RegisterEvent(name) end
			end
			moveOn = true
			-- Moving already as the events begin to be heard.
			local speed = type(_G.GetUnitSpeed) == "function" and plain(_G.GetUnitSpeed("player")) or nil
			Sense.moving = type(speed) == "number" and speed > 0
		end
	elseif moveOn then
		ev:UnregisterEvent("PLAYER_STARTED_MOVING")
		ev:UnregisterEvent("PLAYER_STOPPED_MOVING")
		moveOn, Sense.moving = false, false
	end
	if wantOwn and not ownCastOn and Sense.accepted.UNIT_SPELLCAST_SUCCEEDED then
		ev:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player", "pet")
		if Sense.accepted.UNIT_SPELLCAST_SENT then ev:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player") end
		ownCastOn = true
	elseif ownCastOn and not wantOwn then
		ev:UnregisterEvent("UNIT_SPELLCAST_SUCCEEDED")
		ev:UnregisterEvent("UNIT_SPELLCAST_SENT")
		ownCastOn = false
	end
	if wantControl and not controlOn then
		for _, name in ipairs({ "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED" }) do
			if Sense.accepted[name] then ev:RegisterEvent(name) end
		end
		controlOn = true
	elseif controlOn and not wantControl then
		ev:UnregisterEvent("PLAYER_CONTROL_LOST")
		ev:UnregisterEvent("PLAYER_CONTROL_GAINED")
		controlOn = false
		Sense.lostAt, Sense.locAt = nil, nil
	end
	-- The out-of-a-fight set: never in a fight (the pull drops it).
	local peace = not Sense.fighting
	PeaceSet("UNIT_AURA", wantOwnAura and peace, "player")
end

-- The out-of-a-fight pass, coalesced like the fight's flush: an own buff kept by its
-- record is read again. Never in a fight, never under the lockdown.
local function PeaceFlush()
	peaceDue = false
	if Sense.fighting or InCombatLockdown() or previewing then return end
	local now = GetTime()
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed and slot.ownDirty then
			slot.ownDirty = false
			Sense.OwnWatch(slot, now)
		end
	end
	Route()
end

local function SchedulePeace()
	if peaceDue then return end
	local timer = _G.C_Timer
	if type(timer) ~= "table" or type(timer.After) ~= "function" then return end
	peaceDue = true
	timer.After(FLUSH, function() ns.Guard("moments", PeaceFlush) end)
end

local function ClosePreview()
	if not previewing then return end
	local wasMoving = moving
	previewing, moving = false, false
	if wasMoving then Moments.Move.Close() end
	for n = 1, MAX do
		local slot = slots[n]
		if slot then
			Card.Rest(slot)
			if not InCombatLockdown() then slot.button:SetFrameStrata("MEDIUM") end
		end
	end
end

-- From a scan (Core.lua's TickBody) when Wanted says something changed, and as
-- a fight ends (Release). Out of combat only.
function Moments:Refresh(keepLit)
	if InCombatLockdown() then return end
	local db = Profile()
	if not db then return end
	-- A refresh re-arms every macro and darkens every card: it ends a preview.
	ClosePreview()
	local mine = caps.moments
	local switches = type(db.moments) == "table" and db.moments or {}
	local wanted = {}
	local on = Active() and db.enabled == true and switches.cardsOff ~= true
	if mine and on then
		for _, entry in ipairs(mine.list) do
			if switches[entry.row.key] == true then
				wanted[entry.row.slot] = entry
				if not slots[entry.row.slot] then Create(entry.row.slot) end
			end
		end
	end
	wipe(byId)
	Sense.LearnLocks(next(wanted) ~= nil and ns.MOMENTS[caps.class] or {})
	wipe(settledOn)
	if mine then
		for _, entry in ipairs(mine.list) do settledOn[entry.row.key] = switches[entry.row.key] == true end
	end
	local now = GetTime()
	for n = 1, MAX do
		local slot = slots[n]
		if slot then
			local entry = wanted[n]
			if entry and slot.button then
				slot.row, slot.id, slot.name, slot.entry = entry.row, entry.id, entry.name, entry
				slot.needs = Sense.NeedSet(entry.row)
				slot.armed = true
				seen[entry.row.key] = seen[entry.row.key] or { lit = 0, pressed = 0, why = {} }
				slot.seen = seen[entry.row.key]
				Card.SetIcon(slot, entry.icon)
				-- An own-buff row shares its spell with no clock: its casts are OwnCast's own loop.
				-- A cheaper rank, cast from a bar or a macro, is a cast of the row all the same.
				if entry.id and not entry.row.own and not entry.row.watch then
					for _, id in ipairs(entry.row.ranks or {}) do byId[id] = byId[id] or slot end
					byId[entry.id] = slot
				end
				if entry.row.own or entry.row.watch then
					Sense.OwnArm(slot, now)
				end
				ns.OwnTile.Attach(slot)
				ns.NeedBox.Attach(slot)
				if entry.row.watch and not InCombatLockdown() then slot.watchName = ns.SpellNameFor(entry.row.watch[1]) end
				ReadKey(slot)
				SetMouse(slot)
				if entry.row.items then Sense.CountItems(slot) end
				Arm(slot)
				Seed(slot, now)
				if header then
					header:SetFrameRef("m" .. n, slot.button)
					header:SetAttribute("manners-on-" .. n, true)
					header:SetAttribute("manners-keep-" .. n, entry.row.peace == true)
				end
			else
				slot.armed = false
				Disarm(slot)
				if header then
					header:SetAttribute("manners-on-" .. n, false)
				end
				if slot.button:IsShown() then slot.button:Hide() end
			end
		end
	end
	local any = false
	for n = 1, MAX do
		if slots[n] and slots[n].armed then any = true end
	end
	-- The spell a row brings back (Cold Snap's Ice Block): its own button's clock
	-- where that button is armed, else a clock kept just for it.
	local kept = {}
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed then
			slot.partner = nil
			local key = slot.row.partner
			if key then
				local holder
				for m = 1, MAX do
					if slots[m] and slots[m].armed and slots[m].row.key == key then holder = slots[m] end
				end
				local entry = mine and mine.byKey[key]
				if not holder and entry and entry.id then
					holder = shadows[key]
					if not holder or holder.id ~= entry.id then holder = { row = entry.row, id = entry.id, shadow = true } end
					kept[key] = holder
					byId[entry.id] = holder
					Seed(holder, now)
				end
				slot.partner = holder
			end
		end
	end
	wipe(shadows)
	for key, holder in pairs(kept) do shadows[key] = holder end
	settledFor = db.moments
	Place()
	if any then Sense.ReadScale() end
	-- What Wanted compares against, kept even with nothing armed so an idle scan
	-- sees no change.
	placedSerial = Prompt.state and Prompt.state.styleSerial
	if header and header:GetAttribute("state-" .. STATE) ~= "peace" then
		header:SetAttribute("state-" .. STATE, "peace")
	end
	for n = 1, MAX do
		local slot = slots[n]
		if slot then
			-- A button for a fall that a fight ended in the middle of stays up, lit.
			local stays = keepLit and slot.armed and slot.row.peace == true and slot.state == "lit"
			if not stays then
				ns.NeedBox.Show(slot, false)
				slot.resting = false
				slot.state, slot.why = "dark", (slot.row and slot.row.peace == true) and "no need yet" or "not in a fight"
				Still(slot, 0)
				slot.leaving = false
				slot.cover:Hide()
				OnLeave(slot)
				-- The driver hides what it showed for a fight but leaves a keep button to
				-- Lua: every armed button that is not lit goes down here.
				if slot.armed and slot.button:IsShown() then slot.button:Hide() end
			end
		end
	end
	SetRegistered()
	Route()
	settledEnabled, settledCaps, dirtyRefresh = on, mine, false
end

-- Whether a scan has anything to do here. With nothing learned and nothing ever
-- made: one field read and no question to the client. Once made, plain fields
-- are compared and the lockdown is asked only when one changed.
function Moments:Wanted()
	local mine = caps.moments
	if (mine == nil or mine.n == 0) and next(slots) == nil and not waiting then return false end
	local db = Profile()
	if not db then return false end
	local changed = dirtyRefresh or waiting
	if not changed then
		local off = type(db.moments) == "table" and db.moments.cardsOff == true
		if (Active() and db.enabled == true and not off) ~= (settledEnabled == true) or mine ~= settledCaps then
			changed = true
		else
			local m = db.moments
			-- The prompt's shape (a drag, a look, the scale, the list: all end in
			-- ApplyStyle, which moves the serial): the row is put clear of it again.
			local serial = Prompt.state and Prompt.state.styleSerial
			if serial ~= placedSerial then
				-- A refresh would end a move, and every nudge of the prompt in one moves the
				-- serial too: the row alone is settled again.
				if not previewing then
					changed = true
				elseif not InCombatLockdown() then
					placedSerial = serial
					ns.Guard("combat row", Place)
				end
			elseif mine and type(m) == "table" then
				for _, entry in ipairs(mine.list) do
					if (m[entry.row.key] == true) ~= (settledOn[entry.row.key] == true) then
						changed = true
						break
					end
				end
			end
		end
	end
	return changed and not InCombatLockdown()
end

-- The next scan goes through the cards again (CureNeed.lua, LastWord).
function Moments.LookAgain() dirtyRefresh = true end

function Moments:Resume()
	dirtyRefresh = true
	if ev then
		ev:RegisterEvent("PLAYER_REGEN_DISABLED")
		ev:RegisterEvent("UPDATE_BINDINGS")
	end
	SetRegistered()
	return self:Refresh()
end

---------------------------------------------------------------------------
-- the cards shown out of a fight, with nothing armed
---------------------------------------------------------------------------

-- Whether there is any card to show or to move (the launcher and the options ask).
function Moments.AnyArmed() return Armed()[1] ~= nil or Moments.Groups.Any() end

function Moments.Previewing() return previewing == true end

-- Whether what is shown is the move (Move on screen).
function Moments.Moving() return previewing == true and moving == true end

-- How each card stands while shown: `lit` a set of slots lit, `calm` the others at rest
-- where they are, or out of sight. Only while a preview is up.
function Moments.Pose(lit, calm)
	if not previewing or InCombatLockdown() then return end
	for _, slot in ipairs(Armed()) do
		local on = lit[slot] == true
		Card.Write(slot)
		if on then Card.Rest(slot) else Card.Calm(slot) end
		slot.inner:SetAlpha(1)
		Still(slot, (on or calm) and 1 or 0)
		slot.button:SetFrameStrata(moving and MOVE_STRATA or "MEDIUM")
		slot.button:SetShown(on or calm == true)
	end
end

local function EndPreview()
	if not previewing then return end
	ClosePreview()
	-- Every macro armed again, every card dark and out of sight.
	Moments:Refresh()
	if ns.RefreshOptionsDisplay then ns.Guard("options repaint", ns.RefreshOptionsDisplay) end
end
Moments.EndPreview = EndPreview

-- Every card at rest in its place, so the player sees where each will be; `move`: lit, in the
-- move screen (Placement.lua). It stays until EndPreview, or a fight. Nothing casts from it: every macro is
-- taken off the buttons and every cover is up, whatever the mouse says. Out of a fight
-- only; a fight that begins ends it before the lockdown (Take).
function Moments.Preview(move)
	if InCombatLockdown() or Sense.fighting then return false end
	ClosePreview()
	if Moments:Wanted() then Moments:Refresh() end
	local cards = Armed()
	if not Moments.AnyArmed() then return false end
	previewing, moving = true, move == true
	for _, slot in ipairs(cards) do
		Disarm(slot)
		slot.leaving = false
		slot.cover:Show()
		ns.OwnTile.Show(slot, false)
	end
	Place()
	if not moving then Moments.Pose({}, true) end
	if ns.RefreshOptionsDisplay then ns.Guard("options repaint", ns.RefreshOptionsDisplay) end
	return true
end

-- The options window's one button: the move mode, or its end.
function Moments.ToggleMove()
	if Moments.Moving() then
		PromptMove.Finish()
		return false
	end
	return PromptMove.Begin()
end

-- The sound a card plays, once, so the switch is heard as it is set.
function Moments.SampleSound()
	if type(_G.PlaySound) == "function" then
		ns.Guard("combat alert sound", _G.PlaySound, ALERT_SOUND, ALERT_CHANNEL)
	end
end

---------------------------------------------------------------------------
-- the fight: events registered at the pull, dropped at the release
---------------------------------------------------------------------------

local function Register(name, unit)
	if not Sense.accepted[name] or fightEvents[name] then return end
	if unit then ev:RegisterUnitEvent(name, unit) else ev:RegisterEvent(name) end
	fightEvents[name] = true
end

local function RegisterFight()
	Register("PLAYER_DEAD")
	Register("PLAYER_ALIVE")
	Register("PLAYER_UNGHOST")
	local health, groupHealth = false, false
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed then
			health = health or slot.needs.lowhealth or slot.needs.friendlowhealth or slot.needs.healthabove
			groupHealth = groupHealth or slot.needs.partylowhealth
		end
	end
	local auraPlayer, auraTarget = false, false
	if groupHealth then
		Register("UNIT_HEALTH")
		Register("UNIT_MAXHEALTH")
		Register("GROUP_ROSTER_UPDATE")
		Register("UNIT_CONNECTION")
	elseif health then
		Register("UNIT_HEALTH")
		Register("UNIT_MAXHEALTH")
	end
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed then
			local needs = slot.needs
			if needs.casting or needs.interruptible then
				for _, name in ipairs(TARGET_CAST) do Register(name, "target") end
			end
			if needs.casting or needs.enemy or needs.inrange or needs.stealable or needs.removable or needs.schoolhit then
				Register("PLAYER_TARGET_CHANGED")
			end
			if needs.lowmana or needs.lowpower then
				Register("UNIT_POWER_UPDATE", "player")
				Register("UNIT_MAXPOWER", "player")
			end
			if needs.missingown or needs.owngone or needs.packup or needs.selfcleanse or needs.selfimpaired then
				auraPlayer = true
			end
			-- A spell shut out by a stun or a silence goes dark as it begins (Sense.ready).
			if needs.ready or needs.usable or needs.itemready or needs.packup or needs.stuck and type(_G.C_LossOfControl) == "table" then
				Register("LOSS_OF_CONTROL_ADDED")
				Register("LOSS_OF_CONTROL_UPDATE")
			end
			if needs.ready or needs.itemready then Register("SPELL_UPDATE_COOLDOWN") end
			if needs.itemready then Register("BAG_UPDATE_DELAYED") end
			if needs.schoolhit then Register("UNIT_COMBAT", "player") end
			-- A ward lights on the target's cast too, once the fight has shown its school (Sense.schoolhit).
			if needs.schoolhit then
				for _, name in ipairs(TARGET_CAST) do Register(name, "target") end
			end
			if needs.stealable or needs.removable or needs.impaired or needs.missingon then auraTarget = true end
			-- A target can join, leave or reconnect without a change of target.
			if needs.ingroup then Register("GROUP_ROSTER_UPDATE") end
			if needs.friendly then
				Register("PLAYER_TARGET_CHANGED")
				Register("UNIT_CONNECTION")
			end
		end
	end
	-- One registration of the one event: a second call for another unit is no promise to add to the first.
	if Sense.accepted.UNIT_AURA and not fightEvents.UNIT_AURA and (auraPlayer or auraTarget) then
		if auraPlayer and auraTarget then ev:RegisterUnitEvent("UNIT_AURA", "player", "target")
		elseif auraPlayer then ev:RegisterUnitEvent("UNIT_AURA", "player")
		else ev:RegisterUnitEvent("UNIT_AURA", "target") end
		fightEvents.UNIT_AURA = true
	end
end

-- The pull as the addon's own handler gets it (Core.lua), while the lockdown is
-- not yet on: what a secure button may only be given out of a fight. Keys and
-- the mouse as bound now, and the gems counted once, the macro of the gem button
-- listing the kinds in the bags at this moment; a flush never counts.
function Moments:Take()
	if InCombatLockdown() then return end
	-- A fight starting in the middle of a preview: every macro is armed again and every
	-- card dark before the lockdown, which would leave them as the preview left them.
	-- A move has ended already, and said so (Prompt/Move.lua, FightStarted).
	if previewing or waiting then Moments:Refresh() end
	-- Once more clear of whatever moved since, and whole on the screen.
	Place()
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed then
			ReadKey(slot)
			SetMouse(slot, true)
			-- What forbids the spell for a while (Forbearance) is read while it may be.
			Sense.TakeLock(slot, GetTime())
			if slot.row.items then
				Sense.CountItems(slot)
				Arm(slot)
			end
			-- An own buff kept by its record is read one last time, before the lockdown.
			if slot.ownRoute == "watch" then Sense.OwnWatch(slot, GetTime()) end
		end
	end
end

-- The pull, as the frame gets it: keys, mouse, clocks, the fight's events, every
-- armed button dark with its cover up, and ONE look at the situation at once, so
-- a stun, a cast or a low bar that began before the pull is seen without waiting
-- for an event.
local function Pull()
	local now = GetTime()
	local any = false
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed then
			any = true
			slot.seen.fought = true
			ReadKey(slot)
			SetMouse(slot, true)
			slot.tally = NewTally()
			slot.trailAt, slot.trailCount, slot.heldCount = nil, 0, 0
			slot.onGCD, slot.flip, slot.castOn, slot.castInfo = nil, nil, nil, nil
			slot.state, slot.why, slot.heldWhy = "dark", nil, nil
			slot.rang, slot.leaving, slot.resting, slot.newCast = nil, false, false, nil
			Still(slot, 0)
			Seed(slot, now)
			slot.cover:SetShown(slot.mouseOn == true)
		end
	end
	if not any then return end
	for _, holder in pairs(shadows) do
		holder.onGCD = nil
		Seed(holder, now)
	end
	wipe(Sense.lastHit)
	Sense.fighting = true
	-- The out-of-a-fight events are dropped for the fight.
	for name in pairs(peaceEvents) do ev:UnregisterEvent(name) end
	wipe(peaceEvents)
	RegisterFight()
	if moveOn then WatchShow(now) end
	JudgeAll()
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed and slot.ownRoute == "watch" then WakeOwn(slot, now) end
	end
	Schedule()
end

-- PLAYER_REGEN_ENABLED, out of the lockdown: the fight's events dropped, every
-- cover down, and the buttons armed again.
function Moments:Release()
	if next(slots) == nil then return end
	-- Interrupts that did nothing count for one fight only (Sense.immune).
	wipe(Sense.immune)
	Sense.try = nil
	Sense.fighting = false
	Sense.locAt = nil
	local keepLit = false
	for name in pairs(fightEvents) do
		if ev then ev:UnregisterEvent(name) end
		fightEvents[name] = nil
	end
	wipe(lastFight)
	local left = {}
	for n = 1, MAX do
		local slot = slots[n]
		if slot then
			lastFight[n] = { key = slot.row and slot.row.key, tally = slot.tally, why = slot.why, state = slot.state, armed = slot.armed }
			slot.cover:Hide()
			if slot.armed and slot.row.peace == true and slot.state == "lit" then
				-- A fight ending mid-fall: the button stays up until a read says you landed.
				keepLit = true
			else
				if slot.armed and slot.state ~= "dark" and not (slot.tiled or slot.boxed) then left[#left + 1] = slot end
				if slot.state ~= "dark" then Apply(slot, "dark") end
			end
		end
	end
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed and slot.tally.leak > 0 and not told then
			told = true
			ns.Trail("fight", "a click reached an out-of-sight combat action")
		end
	end
	dirtyRefresh = true
	self:Refresh(keepLit)
	-- What was still lit goes softly: shown a moment longer, its cover taking the click.
	for _, slot in ipairs(left) do
		if slot.armed and not InCombatLockdown() then
			slot.leaving = true
			slot.button:Show()
			slot.cover:Show()
			Still(slot, 1)
			FadeTo(slot, 0, FADE_END)
		end
	end
	if watch and moveOn then WatchShow(GetTime()) end
end

-- Your own cast went out: Manners' own clock for it, the clocks it starts or
-- clears in the other rows, and the answer to a press.
-- What a cast of one row does to another's clock: a ward starts its twin's, Cold
-- Snap clears the clocks of the spells it brings back.
local function Cross(slot, other)
	if slot.row.shares == other.row.key then other.readyAt = slot.readyAt end
	for _, key in ipairs(slot.row.resets or {}) do
		if other.row.key == key then other.readyAt = nil end
	end
end

local function Listed(ids, id)
	for _, each in ipairs(ids) do
		if each == id then return true end
	end
	return false
end

local function Went(slot)
	if slot.waitUntil and GetTime() <= slot.waitUntil then
		slot.waitUntil = nil
		slot.went = true
		slot.tally.out = slot.tally.out + 1
		Trail(slot, "went out", true)
		return true
	end
	return false
end

-- Whether a cast of yours is one of these spells; a press is settled by it. A cast the
-- game will not name is the press's own; a named one that is another spell is a cast
-- begun before a press the game refused, and says nothing of the card.
local function Answers(slot, ids, id)
	if id == nil then return Went(slot) end
	if not Listed(ids, id) then return false end
	Went(slot)
	return true
end

-- Your own cast of an own-buff family, or a press the game saw go out: the
-- clock begins again and "gone" is cleared (Sense.OwnRecast).
local function OwnRecast(id, now)
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed and slot.ownIds and slot.row.packWarn then
			if id ~= nil and Listed(slot.ownIds, id) then
				Sense.OwnRecast(slot, now)
				if Sense.fighting then
					WakeOwn(slot, now)
					Schedule()
				end
			elseif Answers(slot, slot.row.others, id) then
				Sense.OwnDropped(slot)
				if Sense.fighting then Schedule() end
			end
		elseif slot and slot.armed and slot.ownIds then
			if Answers(slot, slot.ownIds, id) then
				Sense.OwnRecast(slot, now)
				if Sense.fighting then
					WakeOwn(slot, now)
					Schedule()
				end
			end
		end
	end
end

local function OwnCast(spellId, cast)
	local id = plain(spellId)
	local now = GetTime()
	OwnRecast(type(id) == "number" and id or nil, now)
	if type(id) ~= "number" then return end
	local slot = byId[id]
	cast = plain(cast)
	local pressed = slot ~= nil and slot.waitUntil ~= nil and now <= slot.waitUntil
	Sense.LockCast(id, cast, now, pressed)
	-- A spell sharing its wait with others (`with`: the shocks) starts theirs.
	for n = 1, MAX do
		local other = slots[n]
		local wait = other and other.armed and other ~= slot and other.row.with and other.row.with[id]
		if wait then other.readyAt = now + wait end
	end
	if slot then
		local _, start, duration = Sense.Cool(id)
		local left = (type(start) == "number" and type(duration) == "number" and duration > 1.5) and (start + duration - now) or nil
		slot.readyAt = now + ((left and left > 1.5) and left or (slot.row.cooldown or 0))
		-- One given to a friend is not on you (Slow Fall).
		if not slot.row.self or Sense.CastOnYou(cast, pressed) then slot.castAt = now end
		if slot.needs and slot.needs.missingon then
			local whom = Sense.WentTo(cast, pressed)
			slot.laidOn, slot.laidAt = whom == true and plain(UnitGUID("player")) or whom, now
		end
		for n = 1, MAX do
			local other = slots[n]
			if other and other.armed and other ~= slot then Cross(slot, other) end
		end
		for _, holder in pairs(shadows) do
			if holder ~= slot then Cross(slot, holder) end
		end
		if not slot.shadow then Went(slot) end
	end
	-- A gem's use casts a spell of its own: any own cast inside the press window
	-- answers a press of the gem, and its own clock begins.
	for n = 1, MAX do
		local gem = slots[n]
		if gem and gem.armed and gem.row.items and gem ~= slot and Went(gem) then
			gem.readyAt = now + (gem.row.cooldown or 0)
		end
	end
	if Sense.fighting then Schedule() end
	if slot and slot.row.peace == true then
		Judge(slot, now)
		Route()
	end
end

function Moments.OnEvent(event, unit, a, b, c, d)
	if event == "PLAYER_REGEN_DISABLED" then return Pull() end
	if event == "UPDATE_BINDINGS" then
		if not InCombatLockdown() then dirtyRefresh = true end
		return
	end
	if event == "UNIT_SPELLCAST_SUCCEEDED" then
		-- One of your interrupts went off: did the target stop? (Sense.immune)
		local id = plain(b)
		local tried = type(id) == "number" and byId[id]
		if tried and tried.needs and (plain(unit) == "player" or plain(unit) == "pet") and Sense.fighting and tried.needs.interruptible then
			Sense.InterruptTried(GetTime())
		end
		return OwnCast(b, a)
	end
	if event == "UNIT_SPELLCAST_SENT" then return Sense.LockSent(plain(a), plain(b), plain(c)) end
	if event == "PLAYER_STARTED_MOVING" then
		Sense.moving = true
		return WatchShow(GetTime())
	elseif event == "PLAYER_STOPPED_MOVING" then
		Sense.moving = false
		watchHold = GetTime() + WATCH_HOLD
		return
	end
	if event == "PLAYER_CONTROL_LOST" then
		Sense.lostAt = GetTime()
		JudgeAll("stuck")
		return Schedule()
	elseif event == "PLAYER_CONTROL_GAINED" then
		Sense.lostAt, Sense.locAt = nil, nil
		JudgeAll("stuck")
		return Schedule()
	end
	if not Sense.fighting then
		-- Out of a fight: your own auras, a nudge to the flush.
		if event == "UNIT_AURA" then
			for n = 1, MAX do
				local slot = slots[n]
				if slot and slot.armed and (slot.needs.owngone or slot.needs.packup) then slot.ownDirty = true end
			end
			return SchedulePeace()
		end
		return
	end
	if event == "UNIT_AURA" then
		if plain(unit) == "player" then
			local now = GetTime()
			for n = 1, MAX do
				local slot = slots[n]
				if slot and slot.armed and (slot.needs.owngone or slot.needs.packup) then
					Sense.OwnAura(slot, a, now)
					WakeOwn(slot, now)
				end
			end
		end
		return Schedule()
	end
	if event == "PLAYER_DEAD" or event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
		JudgeAll()
		return Schedule()
	end
	if event == "GROUP_ROSTER_UPDATE" or event == "UNIT_CONNECTION" then return Schedule() end
	if event == "UNIT_COMBAT" then
		-- UNIT_COMBAT: unit, action, flag, amount, school.
		Sense.Hit(a, d, GetTime())
		return Schedule()
	end
	if event == "BAG_UPDATE_DELAYED" then
		-- The gems, counted on the bag event and never per flush.
		for n = 1, MAX do
			local slot = slots[n]
			if slot and slot.armed and slot.row.items then Sense.CountItems(slot) end
		end
		return Schedule()
	end
	if event == "LOSS_OF_CONTROL_ADDED" or event == "LOSS_OF_CONTROL_UPDATE" then
		-- Only your own: the client may tell of another unit's loss of control.
		local who = plain(unit)
		if type(who) == "string" and who ~= "player" then return end
		-- A fresh report of a loss of control the game would not name starts the guess at
		-- once (the control events may come late or not at all), as the break-free button's
		-- does; and the read is repeated, not left to the next event.
		-- Only while a card that asks is on (controlOn): nothing else would clear it.
		if event == "LOSS_OF_CONTROL_ADDED" and controlOn then Sense.locAt = GetTime() end
		-- Every card: the ones whose spell it shuts out go dark now.
		JudgeAll()
		return Schedule()
	end
	if event == "PLAYER_TARGET_CHANGED" then
		Sense.targets = Sense.targets + 1
		Sense.try = nil
		for n = 1, MAX do
			local slot = slots[n]
			if slot and slot.armed then
				slot.castOn, slot.flip = nil, nil
				-- The game's box does not follow a token to somebody new: down, and up again
				-- as its card is judged.
				ns.NeedBox.Show(slot, false)
			end
		end
		JudgeAll()
		-- A caster out of range or a spell cooling down is waited on by the flush.
		return Schedule()
	end
	if event == "SPELL_UPDATE_COOLDOWN" then
		-- The only place isOnGCD is read: the game says not to trust it anywhere else.
		local api = _G.C_Spell
		if type(api) == "table" and type(api.GetSpellCooldown) == "function" then
			for n = 1, MAX do
				local slot = slots[n]
				if slot and slot.armed and slot.id then
					local rec = plain(api.GetSpellCooldown(slot.id))
					-- (not `and ... or nil`: a plain false is the answer that matters)
					local flag
					if type(rec) == "table" then flag = plain(rec.isOnGCD) end
					slot.onGCD = flag
				end
			end
			-- The spell a row brings back keeps its flag too, though it has no button.
			for _, holder in pairs(shadows) do
				local rec = plain(api.GetSpellCooldown(holder.id))
				local flag
				if type(rec) == "table" then flag = plain(rec.isOnGCD) end
				holder.onGCD = flag
			end
		end
		return Schedule()
	end
	if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER" then
		return Schedule()
	end
	-- The target's cast events: the handler running for "target" is itself the
	-- plain signal; the payload is never read. The token is hidden with the rest of it on
	-- WoW Forever and retail, and comparing it there is a Lua error: nil is your target,
	-- the one unit these are registered for.
	local whose = plain(unit)
	if whose ~= nil and whose ~= "target" then return end
	if CAST_START[event] then
		Sense.try = nil
		for n = 1, MAX do
			local slot = slots[n]
			if slot and slot.armed then
				slot.castOn, slot.flip = nil, nil
				if slot.needs.casting then slot.rang, slot.newCast = nil, true end
			end
		end
		-- The interrupts first: a ward lit by the same cast is not the one to be heard.
		JudgeAll("casting")
		JudgeAll("schoolhit")
		return Schedule()
	elseif CAST_STOP[event] then
		if event == "UNIT_SPELLCAST_INTERRUPTED" then Sense.InterruptLanded(GetTime()) end
		Sense.try = nil
		for n = 1, MAX do
			local slot = slots[n]
			if slot and slot.armed and slot.needs.casting then slot.castOn, slot.flip, slot.reread = false, nil, true end
		end
		Darken("casting", "your target is not casting")
		return Schedule()
	elseif event == "UNIT_SPELLCAST_INTERRUPTIBLE" or event == "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" then
		for n = 1, MAX do
			local slot = slots[n]
			if slot and slot.armed then slot.flip = event == "UNIT_SPELLCAST_INTERRUPTIBLE" end
		end
		-- And looked at again: whoever walks into range, or out, is told by no event.
		JudgeAll("interruptible")
		return Schedule()
	elseif event == "UNIT_SPELLCAST_FAILED" then
		return JudgeAll("casting")
	end
end

---------------------------------------------------------------------------
-- for the fight summary, the mark, /manners debug and the self-test
---------------------------------------------------------------------------

local function TallyWords(slot, tally)
	if tally.lit + tally.game + tally.pressedLit + tally.pressedGame + tally.pressedDark + tally.cover == 0 then
		return ("%s dark (%s)"):format(slot.row.key, tostring(slot.why or "no need"))
	end
	return ("%s lit %d, game %d, pressed %d, out %d, cover %d"):format(slot.row.key, tally.lit, tally.game,
		tally.pressedLit + tally.pressedGame + tally.pressedDark, tally.out, tally.cover)
end

-- The second line of a fight's summary: what each button saw. Nothing armed,
-- nothing to say.
function Moments.FightWords()
	local armed = Armed()
	if #armed == 0 then return nil end
	local parts = {}
	for _, slot in ipairs(armed) do parts[#parts + 1] = TallyWords(slot, slot.tally) end
	return table.concat(parts, "; ")
end

-- One line each, for Mark this moment: the verdict now, and what is on the screen.
function Moments.MarkWords()
	local armed = Armed()
	if #armed == 0 then return { "moments: none armed" } end
	local out = {}
	for _, slot in ipairs(armed) do
		local verdict = slot.state == "lit" and "lit" or (slot.state == "game" and ("left to the game: " .. tostring(slot.why)))
			or ("dark: " .. tostring(slot.why or "no need"))
		out[#out + 1] = ("moment %s %s, shown %s, cover %s, key %s%s%s"):format(slot.row.key, verdict,
			slot.button:IsShown() and "yes" or "no", slot.cover:IsShown() and "up" or "down", tostring(slot.keyLabel or "none"),
			slot.state ~= "dark" and (", says: " .. tostring(slot.wordText)) or "",
			slot.heldWhy and (", held dark: " .. slot.heldWhy) or "")
	end
	return out
end

local function Yes(v) return v and "yes" or "no" end

function ns.MomentLines()
	local out = {}
	local rows = ns.MOMENTS[caps.class]
	if not rows then return out end
	local mine = caps.moments
	local can = Sense.can
	local db = Profile()
	local m = db and db.moments or {}
	local leaks = 0
	for n = 1, MAX do
		if slots[n] then leaks = leaks + (slots[n].leakTotal or 0) end
	end
	local refused = {}
	for kind, why in pairs(Sense.refused) do refused[#refused + 1] = kind .. " (" .. tostring(why) .. ")" end
	table.sort(refused)
	out[1] = ("moments: class %s, %d rows here, %d learned; the game's calls: alpha from a boolean %s, evaluate %s, curves %s, health percent %s, power percent %s; percent scale %s; refused calls: %s; events this client lacks: %s; lock flag proven: %s; the cover let a click through: %s")
		:format(tostring(caps.class), #rows, mine and mine.n or 0, Yes(can.bool), Yes(can.eval), Yes(can.curve),
			Yes(can.health), Yes(can.power), tostring(Sense.scale), #refused > 0 and table.concat(refused, ", ") or "none",
			#Sense.lacking > 0 and table.concat(Sense.lacking, ", ") or "none", Yes(Sense.lockProven),
			leaks > 0 and (leaks .. " times this session (or a macro of yours clicked it)") or "not this session")
	out[1] = out[1] .. ("; %s; global cooldown: %s"):format(Moments.Groups.Words(), Sense.GcdWord())
	local known = 0
	for _ in pairs(ns.UNINTERRUPTIBLE or {}) do known = known + 1 end
	out[#out + 1] = ("moments: uninterruptible casts known: %d by spell id, %s by name; last cast read by %s")
		:format(known, ns.UNINTERRUPTIBLE_NAMES and "yes" or "no", tostring(Sense.interruptRoute or "none yet"))
	for _, row in ipairs(rows) do
		local entry = mine and mine.byKey[row.key]
		local slot = slots[row.slot]
		local tally = slot and slot.tally or NewTally()
		if not BUILT[row.key] then
			out[#out + 1] = ("moment %s: not built yet"):format(row.key)
		elseif not entry then
			out[#out + 1] = ("moment %s: not learned"):format(row.key)
		else
			local armed = slot and slot.armed and slot.armedMacro
			-- Pasted into public issues: the self-cast line holds the character's name.
			if armed then armed = tostring(armed):gsub("^/target [^\n]*", "/target <you>") end
			local what = entry.id and "spell" or "items"
			local ident = tostring(entry.id or table.concat(row.items or {}, "/"))
			local shape = slot and slot.armed and slot.shape and (" [" .. slot.shape .. "]") or ""
			out[#out + 1] = ("moment %s: %s %s %s, learned yes, switch %s, %s, key %s, slot %d, %s, now %s; last fight lit %d, game %d, pressed %d, out %d, silent %d"):format(
				row.key, what, ident, tostring(entry.name),
				m[row.key] == true and "on" or "off",
				armed and ("armed (" .. tostring(armed):gsub("\n", " | ") .. ")" .. shape) or (slot and slot.tooLong and "macro too long, not armed" or "not armed"),
				tostring(slot and slot.keyLabel or (type(GetBindingKey) == "function" and (GetBindingKey("CLICK MannersMoment" .. row.slot .. ":LeftButton")) or "none")),
				row.slot, "one click",
				slot and (slot.state == "dark" and ("dark: " .. tostring(slot.why or "no need")) or slot.state) or "dark",
				tally.lit, tally.game, tally.pressedLit + tally.pressedGame + tally.pressedDark, tally.out, tally.silent)
		end
	end
	-- One line for each armed own-buff row: the route it reads by, and each rank's secrecy.
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed and slot.ownIds then
			out[#out + 1] = ("moment %s: %s"):format(slot.row.key, Sense.OwnWords(slot))
		end
		local shown = slot and slot.armed and (ns.NeedBox.Words(slot) or not slot.ownIds and ns.OwnTile.Words(slot))
		if shown then out[#out + 1] = ("moment %s: %s"):format(slot.row.key, shown) end
	end
	return out
end

-- For the self-test (Selftest.lua, group fight): one { warn, text } per row of
-- this client's set, and the counts the page's lines hang on. A fact about the
-- client is a PASS; a switched-on button that was never made, a header that is
-- not at peace, a macro that did not fit or a cover that let a click through is
-- a WARN. `idle` marks a row there is nothing to say of: the self-test counts those.
function Moments.SelfRows()
	local out = {}
	local rows = ns.MOMENTS[caps.class]
	if not rows then return out end
	local mine = caps.moments
	local db = Profile()
	local m = db and db.moments or {}
	for _, row in ipairs(rows) do
		local entry = mine and mine.byKey[row.key]
		local slot = slots[row.slot]
		local text, warn, idle
		if not BUILT[row.key] then
			text, idle = "not built yet", true
		elseif not entry then
			text, idle = "not learned", true
		elseif not (Active() and db and db.enabled == true and m[row.key] == true) then
			text, idle = "switched off", true
		elseif not (slot and slot.button) then
			text, warn = "switched on, but the button was never made", true
		elseif slot.tooLong then
			text, warn = "the armed macro does not fit in 255 characters", true
		elseif not slot.armedMacro then
			text, warn = "the button has no macro armed", true
		else
			local state = header and header:GetAttribute("state-" .. STATE)
			local key = slot.keyLabel and ("key " .. slot.keyLabel) or "no key: a click on it casts while it is lit"
			if state ~= "peace" and not (state == "fight" and Sense.fighting) then
				text, warn = ("button made, but its header says %s, not peace"):format(tostring(state)), true
			else
				text = ("button made, header %s, %s"):format(tostring(state), key)
			end
			if slot.ownIds then text = text .. "; " .. Sense.OwnWords(slot) end
			-- This session's, on the row that leaked: a leak long ago says nothing of now.
			local leaks = slot.leakTotal or 0
			if leaks > 0 then
				text = text .. ("; the cover let a click through %d times this session (or a macro of yours clicked it)"):format(leaks)
				warn = true
			end
		end
		out[#out + 1] = { warn = warn, idle = idle, text = row.key .. ": " .. text, key = row.key, command = Moments.Command(row.key),
			armed = slot and slot.armed and entry ~= nil and BUILT[row.key] }
	end
	return out
end

function Moments:Button(n) return slots[n] and slots[n].button end
-- The fall watch, and the clock kept for a spell with no button of its own.
function Moments:Watch() return watch end
function Moments:Shadow(key) return shadows[key] end
-- What a button shows: its art and where it is fading to (face is the plain
-- gate, inner the layer the game paints).
function Moments:Look(n)
	local slot = slots[n]
	if not slot then return nil end
	return { icon = slot.card.icon, card = slot.card, word = slot.word, wash = slot.wash, peek = slot.peek, ring = slot.ring,
		face = slot.face, inner = slot.inner, mark = slot.mark, alpha = slot.fadeTo, fader = fader }
end
function Moments:Slot(n) return slots[n] end
function Moments:Header() return header end
function Moments:Frame() return ev end
function Moments:Fader() return fader end

-- The probe, and what it learns of a mage's moments, before anything asks.
do
	local probe = ns.ProbeCapabilities
	function ns.ProbeCapabilities(...)
		local result = probe(...)
		Moments.Learn()
		return result
	end
end
