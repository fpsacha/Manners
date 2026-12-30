-- Manners -- one combat prompt. It uses the normal Manners prompt's place and
-- changes to the most urgent action the fight has made relevant.
-- What each waits for is data (Modules/Combat/MomentsData.lua); what is true of the
-- situation is read by Modules/Combat/MomentsSense.lua; this file is the buttons.
--
-- ONE PROMPT = MANY SECURE ACTION SLOTS, ONLY ONE ROUTED TO THE TOP
--
-- A lit action is the prompt in the player's own look: the look's picture,
-- the spell's icon, its name and the reason ("you are stunned") written over it, in
-- the look's own fonts and colours (Modules/Combat/MomentsCard.lua, Modules/Combat/MomentCardArt.lua).
-- A look keeps its regions on the one secure prompt, so the card is the look's
-- picture, not a live second copy of it; its motion is a pulse of that picture.
--
--   button   an internal MannersMoment<slot>, a SecureActionButtonTemplate with the macro,
--            shown and hidden by one state driver ("[combat] fight; peace"),
--            never written in a fight. It has NO region of its own and its own
--            alpha is never changed. Place sizes it to the card and sets its point.
--   face     a plain frame over it, alpha 0 at rest. Lua fades it (0.2 s), or sets
--            it at once for a fast row: the plain gate, never handed a hidden value.
--   inner    on face. THE GAME paints its alpha from a hidden value
--            (SetAlphaFromBoolean, a curve evaluated by UnitHealthPercent): where
--            the client hides a value from Lua in a fight the button still lights
--            from it. The card, the flare, the hover and the key are regions of
--            inner, so what shows is face x inner.
--   mark     on face above inner, Lua's own: the PREVIEW tag, which the game never
--            paints away.
--   cover    an unprotected, mouse-enabled frame over the button. While the
--            button is dark it swallows the click, so a click casts only while
--            the button is lit. A frame that is not protected can be shown and
--            hidden in a fight. Where only the game knows whether the button is
--            lit (a hidden health or mana) the cover is down and one click casts,
--            as on a lit one: the owner found the two clicks this once took (the
--            first only opened it) read as a button that does nothing.
--
-- Every action has a place of its own, in a row from the anchor (just above the
-- normal prompt by default), the most urgent first. A card shows only while it
-- is needed, where it sits. Nothing is stacked: the client refuses to raise a
-- protected button over another in a fight (SetFrameLevel, patch 11.1.7), so a
-- shared spot only ever clicks what was on top at the pull. A secure action,
-- point, size, level or mouse setting never changes in a fight.
--
-- The normal prompt binding retains its normal buffing job. The combat prompt is
-- deliberately clicked, and no learned action adds a binding to Key Bindings.
--
-- WHAT LUA MAY DO IN A FIGHT: paint regions and the alpha of the unprotected
-- children, show and hide the cover. Never Show, Hide, SetPoint, SetSize,
-- EnableMouse or SetAttribute on a button under the lockdown (Refresh and the
-- pull, before it, write those). Hidden values follow the raw naming rule at the
-- top of Modules/Combat/MomentsSense.lua.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local L = ns.L
local Prompt = ns.Prompt
local Mover = assert(ns.Mover, "the core's move tools load first")
local PromptMove = assert(ns.PromptMove, "the core's move tools load first")
local Layout = assert(ns.CombatLayout, "Layout.lua loads first")
local R = Prompt.regions
local Sense = ns.Sense
local Card = ns.MomentCard
local plain, caps = ns.plain, ns.caps
local InCombatLockdown = _G.InCombatLockdown
local GetTime = _G.GetTime

local Moments = {}
ns.Moments = Moments

-- Slots 1-64 belong to the class list. The four extra slots have permanent
-- party unit tokens, independent of the action on the player's target.
local MAX = 68
Moments.MAX = MAX
local STATE = "mannersmoments"
local DRIVER = "[combat] fight; peace"
local FADE = 0.2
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
local header, ev, fader, anchor
local Priority, SELECTED_LEVEL = nil, 500
-- The layer the preview is drawn on: over the options window it is opened from
-- (the drag frame is on TOOLTIP, over this).
local PREVIEW_STRATA = "FULLSCREEN_DIALOG"
-- The sound a newly lit combat prompt plays, when its switch is on.
local ALERT_SOUND = 888
-- The channel of the prompt's own sound (Prompt/Prompt.lua): heard with the game's
-- sound effects turned down or off.
local ALERT_CHANNEL = "Master"
local dirtyRefresh, settledEnabled, settledCaps, settledOn = true, nil, nil, {}
local lastLearned
-- What Wanted compares: the prompt's shape (Panel.lua's styleSerial) and the card size.
local placedSerial, placedSize
local previewing, previewSerial = false, 0
-- The preview is the move (the settings put away for it, the bar over the
-- prompt), not a look being tried. The options window comes back when the move mode
-- ends (Prompt/Move.lua), not from here.
local moving = false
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
		if not y or x.row ~= y.row or x.id ~= y.id or x.name ~= y.name or x.icon ~= y.icon or x.byBags ~= y.byBags then
			return false
		end
	end
	return true
end

local function ActiveSpell(id)
	local known = ns.SpellKnown(id) == true
	if not known then
		local book = _G.C_SpellBook
		local pet = _G.Enum and _G.Enum.SpellBookSpellBank and _G.Enum.SpellBookSpellBank.Pet or 1
		known = type(book) == "table" and
			(ns.safecall(book.IsSpellKnown, id, pet) == true
				or ns.safecall(book.IsSpellInSpellBook, id, pet, false) == true)
		if not known then known = ns.safecall(_G.IsSpellKnown, id, true) == true end
	end
	if not known then return false end
	local passive = _G.C_Spell and _G.C_Spell.IsSpellPassive
	if type(passive) ~= "function" then passive = _G.IsPassiveSpell end
	if type(passive) == "function" and ns.safecall(passive, id) == true then return false end
	return true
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
				if ActiveSpell(rank) then
					local name = ns.SpellNameFor(rank)
					if type(name) == "string" and name ~= "" then
						local icon = ns.safecall(C_Spell and C_Spell.GetSpellTexture, rank)
							or ns.safecall(_G.GetSpellTexture, rank) or FALLBACK_ICON
						local entry = { row = row, id = rank, name = name, icon = icon }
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

-- Only repeatable direct heals from the character's learned action list.
-- The wider target_heal category includes shields, sacrifices and cooldowns.
local directHeal = {
	["flash-heal"] = true, heal = true, ["lesser-heal"] = true, ["greater-heal"] = true,
	["flash-of-light"] = true, ["holy-light"] = true, ["divine-light"] = true,
	["healing-touch"] = true, regrowth = true, nourish = true,
	["healing-wave"] = true, ["lesser-healing-wave"] = true, ["greater-healing-wave"] = true,
	["healing-surge"] = true, ["surging-mist"] = true, vivify = true, ["living-flame"] = true,
}
function Moments.PartySpell(key)
	local mine = caps.moments
	local entry = mine and mine.byKey[key]
	local row = entry and entry.row
	if row and row.category == "target_heal" and row.cooldown == 0
		and directHeal[row.key:match("^combat%-target_heal%-(.+)$")] then return entry end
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

-- Whether the cover is up: while the button is dark, or while another card has the
-- top (a card left under it, or under the buff prompt, must not catch a click
-- round the edge). The card on top, lit or lit by the game, takes one click.
local function CoverWanted(slot)
	if not slot.mouseOn then return false end
	return slot.state == "dark" or slot.routed ~= true
end
Moments.CoverWanted = CoverWanted

-- The icon of a button, on the layer the game paints and on the dim one Lua owns.
local function SetIcon(slot, texture)
	Card.SetIcon(slot, texture)
end

local function FadeTo(slot, to)
	local from = slot.face:GetAlpha()
	if from == to then
		slot.fading, slot.fadeTo = false, to
		return
	end
	slot.fadeFrom, slot.fadeTo, slot.fadeAt, slot.fading = from, to, GetTime(), true
	fader:Show()
end

local function FadeTick()
	local now, any = GetTime(), false
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.fading then
			local t = (now - slot.fadeAt) / FADE
			if t >= 1 then
				slot.face:SetAlpha(slot.fadeTo)
				slot.fading = false
			else
				slot.face:SetAlpha(slot.fadeFrom + (slot.fadeTo - slot.fadeFrom) * t)
				any = true
			end
		end
	end
	if not any then fader:Hide() end
end

-- A card arriving: the fast rows (Blink, Counterspell, Ice Block, Cold Snap) are on
-- the screen in the same frame, the others fade in over a fifth of a second.
local function Appear(slot)
	if slot.row.fast then
		slot.face:SetAlpha(1)
		slot.fading, slot.fadeTo = false, 1
	else
		FadeTo(slot, 1)
	end
end

local function GlowOn(slot, on)
	Card.Pulse(slot, on)
end

local function OnLeave(slot)
	slot.hover:Hide()
	if slot.tipShown then
		slot.tipShown = false
		Layout.HideTip(slot.button)
	end
end

-- Applies a verdict to the art and the cover only: regions and unprotected
-- frames, allowed in a fight. To dark the cover goes first and no client call is
-- made; to game the client's paint comes first and the state only after it
-- returned, so a throw leaves the previous, consistent state.
local function Apply(slot, state)
	local now = GetTime()
	local was = slot.state
	if state == "dark" then
		if was ~= "dark" then OnLeave(slot) end
		slot.state = "dark"
		slot.cover:SetShown(CoverWanted(slot, now))
		GlowOn(slot, false)
		if was == "game" then
			-- Lua does not know whether anything was visible: nothing may linger.
			slot.face:SetAlpha(0)
			slot.fading, slot.fadeTo = false, 0
		elseif was == "lit" then
			FadeTo(slot, 0)
		end
		return
	end
	if state == "lit" then
		slot.inner:SetAlpha(1)
		slot.state = "lit"
		Appear(slot)
		GlowOn(slot, true)
		slot.cover:SetShown(CoverWanted(slot, now))
		return
	end
	local game = slot.game
	if not game then return Apply(slot, "dark") end
	local kind, rawA, rawList, count = game[1], game[2], game[3], game[4]
	if not Sense.Paint(slot.inner, kind, rawA, rawList, count) then
		slot.why = "the game refused the paint for " .. kind
		return Apply(slot, "dark")
	end
	if was == "lit" then OnLeave(slot) end
	slot.state = "game"
	Appear(slot)
	GlowOn(slot, true)
	slot.cover:SetShown(CoverWanted(slot, now))
end

-- Whether a card and the buff prompt share any of the screen. A rect not on the
-- screen yet counts as shared: the combat prompt sits on Manners by default.
local function Edges(frame)
	local l, r, t, b = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
	local scale = frame:GetEffectiveScale()
	if type(l) ~= "number" or type(r) ~= "number" or type(t) ~= "number" or type(b) ~= "number"
		or type(scale) ~= "number" or r <= l or t <= b then return nil end
	return l * scale, r * scale, t * scale, b * scale
end

local function OverPrompt(slot)
	if not R.button then return false end
	local al, ar, at, ab = Edges(slot.button)
	local bl, br, bt, bb = Edges(R.button)
	if not (al and bl) then return true end
	return al < br and bl < ar and ab < bt and bb < at
end
Moments.OverPrompt = OverPrompt

-- The buff prompt keeps its place while it offers somebody a buff, over a card
-- only the game can see (Lua cannot tell whether it shows, and an invisible card
-- on top would take the click meant for the buff). A card Lua knows is needed in a fight still takes the top.
local function GivesWay(slot, busy)
	if not busy then return false end
	if Sense.fighting and slot.state ~= "game" then return false end
	return OverPrompt(slot)
end
Moments.GivesWay = GivesWay

-- Every action has its own place (Place): a protected button cannot be raised
-- over another in a fight (SetFrameLevel is restricted since patch 11.1.7), so
-- the needed one is never brought to the top of a shared spot. Route only shows
-- the cards that are needed, each where it sits, and raises the cover of every
-- other: art and unprotected frames, allowed in a fight. `selected` is the most
-- urgent card shown, for the check-up. The sound is for a card that has just gone
-- plainly lit, each once while it stays so (`rang`): one only the game may show
-- (hidden health, from the pull on) may be nothing on the screen, and the card
-- left when a more urgent one goes is no new need.
local function Route()
	if previewing then return end
	local best, ring
	local busy = Prompt ~= nil and type(Prompt.Showing) == "function" and Prompt:Showing() ~= nil
	local yielded = false
	local show = {}
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed and slot.state ~= "dark"
			and (slot.row.peace == true or Sense.fighting) then
			if GivesWay(slot, busy) then
				yielded = true
			else
				show[slot] = true
				if not best or Priority(slot) < Priority(best)
					or (Priority(slot) == Priority(best) and slot.n < best.n) then
					best = slot
				end
				if slot.state == "lit" and slot.rang ~= true and (not ring or Priority(slot) < Priority(ring)) then
					ring = slot
				end
			end
		end
	end
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.button then
			local shown = show[slot] == true
			slot.routed = shown
			slot.cover:SetShown(CoverWanted(slot))
			slot.rang = shown and slot.state == "lit"
			if shown then
				slot.face:SetAlpha(1)
				slot.fading = false
				Card.ShowReason(slot, slot.state)
				GlowOn(slot, true)
			else
				slot.face:SetAlpha(0)
				slot.fading = false
				GlowOn(slot, false)
			end
		end
	end
	Moments.selected, Moments.yielded = best, yielded
	local m = Profile() and Profile().moments
	if ring and Sense.fighting and type(_G.PlaySound) == "function" and type(m) == "table"
		and (m.alertSound == true or ring.row.alert == "strong") then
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
	if slot.state == "dark" then
		Trail(slot, "the cover took a click (dark: " .. tostring(slot.why or "no need") .. ")")
	else
		Trail(slot, "the cover took a click (another card or the buff prompt has the top)")
	end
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
	["Forbearance"] = true, ["Weakened Soul"] = true, ["Hypothermia"] = true }

local function Judge(slot, now)
	-- The preview shows every card lit with nothing armed: a verdict would take it down.
	if previewing then return end
	local state, why, note = Sense.Evaluate(slot, now)
	-- A button the pull left with no macro (no gem to use or conjure, a macro over
	-- the limit, no name to target you by) is shown for the fight but casts
	-- nothing: its card never lights, or a click on it would do nothing.
	if state ~= "dark" and slot.armedMacro == nil and not slot.armedSpell then
		state, why, note = "dark", "no macro on it", nil
	end
	local was = slot.state
	slot.why, slot.note = why, note
	if state == "game" or state ~= was then
		Apply(slot, state)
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
	-- (ShowReason), which a fight allows.
	if state ~= "dark" then Card.ShowReason(slot, state) end
	if state == was then return end
	if state == "lit" then
		slot.tally.lit = slot.tally.lit + 1
		Trail(slot, "lit (" .. Why(slot) .. (note and ("; passed over: " .. note) or "")
			.. (slot.lockFlag ~= nil and ("; the game's lock flag for it: " .. tostring(slot.lockFlag)) or "") .. ")")
	elseif state == "game" then
		slot.tally.game = slot.tally.game + 1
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
local recentHeal
local function PreClick(slot, mouse)
	if mouse ~= "LeftButton" or not (slot.armedMacro or slot.armedSpell) then return end
	local now = GetTime()
	local pending = ns.pendingClick
	if pending and ns.ExpirePendingClick then
		ns.ExpirePendingClick(pending, L["you cast %s instead"]:format(slot.name))
	end
	local castTime = 0
	if slot.row.category == "target_heal" and slot.id then
		castTime = ns.CastMs(slot.id) / 1000
		recentHeal, slot.healCast = slot, nil
	end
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
		slot.pressSerial = (slot.pressSerial or 0) + 1
		local serial = slot.pressSerial
		local timer = _G.C_Timer
		if type(timer) == "table" and type(timer.After) == "function" then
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
	-- Not over a frame that is turning (Clockwork, lit): the copy would stand still on it.
	if not (slot.spin and slot.spin:IsPlaying()) then slot.hover:Show() end
	if slot.state ~= "lit" then return end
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
	tip:AddLine(Card.Reason(slot, "lit"), 0.75, 0.75, 0.75, true)
	tip:AddLine(L["Click the card to cast it."], 0.75, 0.75, 0.75, true)
	local key = slot.row.key
	ns.AddSettingsLine(tip, slot.row.partyUnit and "appearance.partyHeal" or "appearance.moment" .. key:sub(1, 1):upper() .. key:sub(2))
	slot.tipShown = true
	tip:Show()
end

-- Runs in the restricted environment: every armed button shown for the fight,
-- hidden after, except a button that keeps its own show out of a fight.
local SNIPPET = [=[
	for i = 1, 68 do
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
	-- On a frame of Lua's own above inner, not on inner, which the game may paint away.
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
	-- The buff prompt coming and going out of a fight decides whether a card gives
	-- way to it (Route); a hook on its scripts, so the prompt's code is untouched.
	if not Moments.promptHooked and R.button and type(R.button.HookScript) == "function" then
		Moments.promptHooked = true
		local function Again() ns.Guard("combat prompt beside the buff prompt", Route) end
		R.button:HookScript("OnShow", Again)
		R.button:HookScript("OnHide", Again)
	end
	-- The card's regions (the picture, the icon, the lines, the flare, the ring) are on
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
	-- the card is still lit would cut short the very cast the first began.
	local stop = row.stop and (slot.id == nil or ns.CastMs(slot.id) == 0) and "/stopcasting\n" or ""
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
	if slot.armedSpell then
		button:SetAttribute("type1", nil)
		button:SetAttribute("unit", nil)
		button:SetAttribute("spell", nil)
		slot.armedSpell = nil
	end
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
	if slot.row.partyUnit then
		-- A direct spell, like a party cure. No target change or macro.
		slot.button:SetAttribute("unit", slot.row.partyUnit)
		slot.button:SetAttribute("spell", slot.name)
		slot.button:SetAttribute("type1", "spell")
		slot.armedSpell, slot.tooLong = true, false
		return
	end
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
	slot.keyText:SetText(slot.row and slot.row.partyIndex and tostring(slot.row.partyIndex) or "")
end

-- A button takes a click only when no key is bound (then a click is the only way
-- to cast it): with a key, clicks reach the world and no cover is used. The
-- client refuses EnableMouse on a protected frame under the lockdown.
local function SetMouse(slot, fight)
	if InCombatLockdown() then return end
	-- Let clicks through (moments.clickThrough, off): a card is a light to read,
	-- never a button, so nothing of it catches a click meant for the world. The
	-- client allows no change to that in a fight: a card cannot take clicks
	-- while lit and none while dark.
	local m = Profile() and Profile().moments
	local on = slot.keyLabel == nil and not (fight and type(m) == "table" and m.clickThrough == true)
	-- An empty seat has no button to click this fight. Reserve no mouse
	-- space for it. A member filling it can be armed at the next pull.
	local unit = slot.row.partyUnit
	slot.partyAbsent = fight and unit and (plain(UnitExists(unit)) ~= true
		or type(IsInRaid) == "function" and plain(IsInRaid()) ~= false)
	if slot.partyAbsent then on = false end
	slot.button:EnableMouse(on)
	slot.mouseOn = on
end

local Place, JustClear, Hitter
local ROW_GAP = 6

-- A slot's button and the frames on it, at `level`: out of a fight only.
local function Levels(slot, level)
	if InCombatLockdown() then return end
	if slot.button:GetFrameLevel() == level and slot.routeLevel == level then return end
	slot.button:SetFrameLevel(level)
	slot.face:SetFrameLevel(level + 1)
	slot.inner:SetFrameLevel(level + 3)
	slot.mark:SetFrameLevel(level + 4)
	slot.cover:SetFrameLevel(level + 10)
	slot.routeLevel = level
end

-- Where the combat prompt sits by default: just above the buff prompt, so the
-- two never share a spot (each takes its own clicks).
-- By the prompt's height as drawn (Around: a scale of its own counts), or the row's
-- own place would be one that Fit refuses for sitting on the prompt.
local function DefaultY(h)
	local _, half = Moments.Around()
	return math.floor((half or 22) + h / 2 + ROW_GAP + 0.5)
end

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

-- The space between two cards of the row, the player's.
local function Gap()
	local db = Profile()
	local gap = db and type(db.moments) == "table" and tonumber(db.moments.gap) or ROW_GAP
	return math.max(0, math.min(60, math.floor(gap + 0.5)))
end

-- A card's own size beside the others' (moments.sizes, by its key; the move mode's wheel
-- and slider): 1 is the size the options give them all.
local SIZE_MIN, SIZE_MAX = 0.5, 2
Moments.SIZE_MIN, Moments.SIZE_MAX = SIZE_MIN, SIZE_MAX
-- The smallest a card is drawn: under it a bar's width stopped at 120 while its height went
-- on down, squeezing the picture. So the size itself stops there, the shape kept.
local MIN_W, MIN_H = 120, 24

-- The look the cards wear for their shape: one under the pointer in the gallery counts.
local function Wears()
	local db = Profile()
	return Moments.tried or (type(db) == "table" and type(db.moments) == "table" and db.moments.look or nil)
end

-- The smallest size (of the prompt's own, 1) a card keeps its shape at: an icon look is
-- measured from its height alone.
local function Least(p)
	local least = MIN_H / math.max(1, tonumber(p.height) or 44)
	if not Card.IsSquare(Wears()) then least = math.max(least, MIN_W / math.max(1, tonumber(p.width) or 220)) end
	return least
end

-- The smallest size of its own a card can have: 50%, or where it stops shrinking (the
-- options' size counted), in the wheel's steps of 5%. Never over 100%.
function Moments.SizeFloor()
	local db = Profile()
	local p = db and db.prompt
	if type(p) ~= "table" then return SIZE_MIN end
	local percent = type(db.moments) == "table" and tonumber(db.moments.cardSize) or 150
	local all = percent / 100 * (tonumber(p.scale) or 1)
	if all <= 0 then return SIZE_MIN end
	local floor = math.ceil(Least(p) / all * 20 - 0.0001) / 20
	return math.max(SIZE_MIN, math.min(1, floor))
end

function Moments.SizeOf(key)
	local db = Profile()
	local sizes = db and type(db.moments) == "table" and db.moments.sizes
	local own = type(sizes) == "table" and tonumber(sizes[key]) or 1
	return math.max(Moments.SizeFloor(), math.min(SIZE_MAX, own))
end

-- A card is the normal prompt's size at 100%, each in its own place (Place). `key`: that
-- card's, with its own size counted.
function Moments.CardSize(p, key)
	local db = Profile()
	local percent = db and type(db.moments) == "table" and tonumber(db.moments.cardSize) or 150
	if key ~= nil then percent = percent * Moments.SizeOf(key) end
	local scale = tonumber(p.scale) or 1
	-- Never under the smallest, and both sides stop together: the shape is the prompt's.
	local all = math.max(Least(p), percent / 100 * scale)
	local w = math.max(MIN_W, math.floor((tonumber(p.width) or 220) * all + 0.5))
	local h = math.max(MIN_H, math.floor((tonumber(p.height) or 44) * all + 0.5))
	-- An icon look's card is measured from that height (Card.Shape: the frame, and the words
	-- beside it). A look tried in the gallery counts: one under the pointer is shown square.
	local wears = Wears()
	if Card.IsSquare(wears) then
		local iw, ih = Card.IconSize(wears, h)
		return iw, ih, scale
	end
	return w, h, scale
end

-- The buff prompt's centre in UIParent's units, the cards' own: a prompt with a
-- scale of its own answers GetCenter in its scaled units, so a place worked out
-- from it unconverted would land away from where it was dropped.
local function PromptCentre()
	local b = R.button
	if not b then return nil end
	local x, y = b:GetCenter()
	if type(x) ~= "number" or type(y) ~= "number" then return nil end
	local k, s, us = 1, b:GetEffectiveScale(), UIParent:GetEffectiveScale()
	if type(s) == "number" and type(us) == "number" and s > 0 and us > 0 then k = s / us end
	return x * k, y * k
end
Moments.PromptCentre = PromptCentre

local function Round(v) return math.floor(v + 0.5) end

-- The buff prompt was moved by dx, dy (right and up): the cards keep their places on
-- the screen, so every place kept from its centre gives that much back, and the row's
-- start, never moved, becomes a place of its own. Out of a fight only.
function Moments.Pin(dx, dy)
	local db = Profile()
	local m = db and db.moments
	if InCombatLockdown() or type(m) ~= "table" then return end
	local _, H = Moments.CardSize(db.prompt)
	-- A row attached to the buff prompt moves with it (its start is read from the side).
	if not Layout.AttachGet("@row") then
		m.promptX = Round((tonumber(m.promptX) or 0) - dx)
		-- A row never moved starts where Place last put it: above the prompt by the row's
		-- cell, which is the biggest card's height, not the options' size alone.
		local at = Moments.rowAt
		m.promptY = Round((tonumber(m.promptY) or at and tonumber(at[2]) or DefaultY(H)) - dy)
	end
	for _, at in pairs(type(m.places) == "table" and m.places or {}) do
		if type(at) == "table" and tonumber(at.x) and tonumber(at.y) then
			at.x, at.y = at.x - dx, at.y - dy
		end
	end
	Place(db.prompt)
end

-- Where the row starts (its drag frame), from the buff prompt's centre, in whole
-- points: a drop, a nudge or a typed place. Out of a fight only.
function Moments.SaveRowAt(x, y)
	local db = Profile()
	if InCombatLockdown() or not (db and type(db.moments) == "table") then return false end
	if type(x) ~= "number" or type(y) ~= "number" then return false end
	db.moments.promptX, db.moments.promptY = Round(x), Round(y)
	Place(db.prompt)
	return true
end

-- The row's drag frame (In a row, All in one spot); Modules/Combat/Placement.lua
-- makes it a mover.
local function Anchor()
	if anchor then return anchor end
	anchor = CreateFrame("Frame", "MannersCombatPromptAnchor", UIParent)
	anchor:SetClampedToScreen(true)
	anchor:SetMovable(true)
	anchor:SetFrameStrata("TOOLTIP")
	anchor:EnableMouse(false)
	if Moments.Move then Moments.Move.Dress(anchor, nil) end
	return anchor
end

-- A card dragged keeps a place of its own (moments.places[key], from the buff prompt's
-- centre, in whole points); the others stay in the row. While the cards are moved each
-- wears a handle of its own; the card follows it, and the place is kept on the drop, a
-- nudge or a typed place. Out of a fight only.
function Moments.SaveCardAt(slot, x, y)
	local db = Profile()
	if InCombatLockdown() or not (db and type(db.moments) == "table" and slot and slot.row) then return false end
	if type(x) ~= "number" or type(y) ~= "number" then return false end
	db.moments.places = type(db.moments.places) == "table" and db.moments.places or {}
	-- Dropped on another card or on the buff prompt: put just clear of it, and that
	-- is the place kept, said once. A level cannot change in a fight, so a card under
	-- another could never be clicked there; the pull never moves a placed card.
	local onto
	x, y, onto = JustClear(slot, x, y)
	-- Whole points, unless rounding would tip it onto a card placed in fractions before.
	local rx, ry = Round(x), Round(y)
	if (Hitter(slot))(rx, ry) == nil then x, y = rx, ry end
	db.moments.places[slot.row.key] = { x = x, y = y }
	if onto then
		local text = L["Moved just clear of %s: a card under another can't be clicked in a fight."]:format(onto)
		ns.Trail("fight", "moment " .. slot.row.key .. ": " .. text)
		if ns.addon and ns.addon.Print then ns.addon:Print(text) end
	end
	Place(db.prompt)
	return true, onto
end

-- The row back on its default place, just above the buff prompt.
function Moments.ForgetRow()
	local db = Profile()
	if InCombatLockdown() or not (db and type(db.moments) == "table") then return false end
	db.moments.promptX, db.moments.promptY = nil, nil
	Layout.AttachSet("@row", nil)
	Place(db.prompt)
	return true
end

-- One card back in the row, its own place forgotten. Out of a fight only.
function Moments.ForgetCard(slot)
	local db = Profile()
	if InCombatLockdown() or not (db and type(db.moments) == "table" and slot and slot.row) then return false end
	if type(db.moments.places) == "table" then
		db.moments.places[slot.row.key] = nil
		if next(db.moments.places) == nil then db.moments.places = nil end
	end
	Layout.AttachSet(slot.row.key, nil)
	Place(db.prompt)
	return true
end

local function Handle(slot)
	if slot.handle then return slot.handle end
	local h = CreateFrame("Frame", nil, UIParent)
	h:SetClampedToScreen(true)
	h:SetMovable(true)
	h:SetFrameStrata("TOOLTIP")
	h:Hide()
	slot.handle = h
	if Moments.Move then Moments.Move.Dress(h, slot) end
	return h
end
Moments.Handle = Handle

local function CombatStyle(p)
	local db = Profile()
	-- A look under the pointer in the options' gallery, for as long as it is there.
	local tried = Moments.tried
	if Card.IsSquare(tried) then return tried end
	if tried and ns.Looks and ns.Looks.Allowed()[tried] then return tried end
	local look = db and db.moments and db.moments.look
	if Card.IsSquare(look) then return look end
	if look ~= nil and look ~= "same" and ns.Looks and ns.Looks.Allowed()[look] then return look end
	return p.style or "glass"
end
Moments.CombatStyle = CombatStyle

-- Where the cards go, worked out before any is placed, in the cards' own units
-- with the buff prompt's centre at 0, 0. A level cannot change in a fight, so a
-- card that shares any of the screen with another card or with the buff prompt
-- leaves a click dead for the whole fight (a lit card under a dark one's cover,
-- a lit card under a buff prompt that shows). So no card overlaps another or the
-- buff prompt: a card dragged ("each where I drag it") onto one, or a row that
-- would grow over the buff prompt, takes the row's next free place instead; and
-- a row too long for the screen goes on in another line, away from the buff
-- prompt, rather than off the edge where nobody can click it. Out of a fight
-- only, like every move (Place).

-- The buff prompt's half width and height, and the screen round it (left, right,
-- bottom, top), in the cards' units; the screen nil where the client cannot say.
local function Around()
	local b = R.button
	if not b then return nil end
	local k = 1
	local s, us = b:GetEffectiveScale(), UIParent:GetEffectiveScale()
	if type(s) == "number" and type(us) == "number" and s > 0 and us > 0 then k = s / us end
	local w, h = b:GetWidth(), b:GetHeight()
	if type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then return nil end
	local cx, cy = b:GetCenter()
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	if type(cx) ~= "number" or type(cy) ~= "number" or type(sw) ~= "number" or type(sh) ~= "number"
		or sw <= 0 or sh <= 0 then
		return w * k / 2, h * k / 2, nil
	end
	return w * k / 2, h * k / 2, { -cx * k, sw - cx * k, -cy * k, sh - cy * k }
end

Moments.Around = Around

local function OffScreen(x, y, W, H, screen)
	return screen ~= nil and (x - W / 2 < screen[1] or x + W / 2 > screen[2] or y - H / 2 < screen[3]
		or y + H / 2 > screen[4])
end

-- Whether a card centred at x, y is clear of the buff prompt, of the cards
-- already placed and of the screen's edge; else what it would sit on.
local function Clear(x, y, W, H, hw, hh, screen, taken)
	if hw and math.abs(x) < hw + W / 2 and math.abs(y) < hh + H / 2 then return false, "the buff prompt" end
	for _, t in ipairs(taken) do
		if math.abs(x - t[1]) < W / 2 + t[3] and math.abs(y - t[2]) < H / 2 + t[4] then return false, "another card" end
	end
	if OffScreen(x, y, W, H, screen) then return false, "the edge of the screen" end
	return true
end

-- The clear spot nearest to ax, ay for a card of its own size w, h, or nil. Looked for
-- every few points over the whole screen, and flush against each of its edges: a card
-- bigger or smaller than the row's cell fits where a grid of whole cells finds nothing.
-- Where the client cannot say the screen, round the anchor as far as n cells (W, H).
local NEAR_STEP = 8
local function Nearest(ax, ay, w, h, W, H, hw, hh, screen, taken, n)
	local bestX, bestY, bestD
	local function Try(x, y)
		local d = (x - ax) * (x - ax) + (y - ay) * (y - ay)
		if (not bestD or d < bestD) and Clear(x, y, w, h, hw, hh, screen, taken) then bestX, bestY, bestD = x, y, d end
	end
	local gap = Gap()
	local x1, x2, y1, y2 = ax - n * (W + gap), ax + n * (W + gap), ay - 2 * n * (H + gap), ay + 2 * n * (H + gap)
	if screen then
		x1, x2, y1, y2 = screen[1] + w / 2, screen[2] - w / 2, screen[3] + h / 2, screen[4] - h / 2
		if x1 > x2 or y1 > y2 then return nil end
	end
	local i1, i2 = math.ceil((x1 - ax) / NEAR_STEP), math.floor((x2 - ax) / NEAR_STEP)
	local j1, j2 = math.ceil((y1 - ay) / NEAR_STEP), math.floor((y2 - ay) / NEAR_STEP)
	-- Outward from the anchor, column by column and up and down each: once a clear
	-- spot is found nothing farther is tried, so the whole screen is walked only
	-- when it holds none (a 4K screen is some 116,000 spots a card).
	local i0, j0 = math.max(i1, math.min(i2, 0)), math.max(j1, math.min(j2, 0))
	local function Column(i)
		local x = ax + i * NEAR_STEP
		local dx = (x - ax) * (x - ax)
		for k = 0, math.max(j2 - j0, j0 - j1) do
			local up, down = j0 + k, j0 - k
			local least = math.huge
			if up <= j2 then least = math.abs(up) end
			if down >= j1 then least = math.min(least, math.abs(down)) end
			if bestD and dx + (least * NEAR_STEP) * (least * NEAR_STEP) >= bestD then break end
			if up <= j2 then Try(x, ay + up * NEAR_STEP) end
			if k > 0 and down >= j1 then Try(x, ay + down * NEAR_STEP) end
		end
		if screen then
			Try(x, y1)
			Try(x, y2)
		end
	end
	for k = 0, math.max(i2 - i0, i0 - i1) do
		local right, left = i0 + k, i0 - k
		local least = math.huge
		if right <= i2 then least = math.abs(right) end
		if left >= i1 then least = math.min(least, math.abs(left)) end
		if bestD and (least * NEAR_STEP) * (least * NEAR_STEP) >= bestD then break end
		if right <= i2 then Column(right) end
		if k > 0 and left >= i1 then Column(left) end
	end
	if screen then
		for j = j1, j2 do
			Try(x1, ay + j * NEAR_STEP)
			Try(x2, ay + j * NEAR_STEP)
		end
		Try(x1, y1) Try(x1, y2) Try(x2, y1) Try(x2, y2)
	end
	return bestX, bestY
end

-- x, y brought onto the screen for a card w by h: the spot on it nearest to x, y.
local function OnScreen(x, y, w, h, screen)
	if not screen then return x, y end
	if screen[2] - screen[1] >= w then x = math.max(screen[1] + w / 2, math.min(screen[2] - w / 2, x)) end
	if screen[4] - screen[3] >= h then y = math.max(screen[3] + h / 2, math.min(screen[4] - h / 2, y)) end
	return x, y
end

-- Every card's place: { own = true, x, y } for a dragged card kept where it was
-- dropped, else { ox, oy } from the anchor at ax, ay; `moved` names what its
-- own place, or its row spot, would have sat on. Also how many go on a line. W and H are
-- the row's cell, as big as the biggest card in it; `sizes` each card's own. The last
-- answer is the first card no clear place was left for, or nil.
local function FitOnce(order, free, places, ax, ay, dx, dy, W, H, cap, sizes)
	local hw, hh, screen = Around()
	local n = #order
	local perLine = n
	if screen and (dx ~= 0 or dy ~= 0) then
		perLine = 0
		for k = 0, n - 1 do
			if OffScreen(ax + k * dx, ay + k * dy, W, H, screen) then break end
			perLine = k + 1
		end
		perLine = math.max(1, perLine)
	end
	-- Cards per line, the player's grid: never more than the screen holds.
	if (dx ~= 0 or dy ~= 0) and type(cap) == "number" and cap >= 1 then perLine = math.min(perLine, math.floor(cap)) end
	-- The next line, away from the buff prompt; the other side once those run out.
	local gap = Gap()
	local lx, ly = 0, (ay >= 0 and 1 or -1) * (H + gap)
	if dy ~= 0 then lx, ly = (ax >= 0 and 1 or -1) * (W + gap), 0 end
	local function spot(k)
		local line, col = math.floor(k / perLine), k % perLine
		local m = line <= n and line or (n - line)
		local ox, oy = col * dx + m * lx, col * dy + m * ly
		return ax + ox, ay + oy, ox, oy
	end
	local fits, taken, nextK, limit = {}, {}, 0, math.max(1, perLine) * (2 * n + 1)
	local crowded
	-- A card the player dragged keeps the place they chose, always (the owner: "I
	-- should be able to place each card where I decide"): a drop onto another card
	-- or the buff prompt is put just clear of it when it lands (SaveCard), never
	-- moved later. Placed first, so the cards never dragged go round them.
	if free then
		for _, slot in ipairs(order) do
			local own = places[slot.row.key]
			local x, y = own and tonumber(own.x), own and tonumber(own.y)
			if x and y then
				fits[slot] = { own = true, x = x, y = y }
				taken[#taken + 1] = { x, y, sizes[slot][1] / 2, sizes[slot][2] / 2 }
			end
		end
	end
	for _, slot in ipairs(order) do
		local fit = fits[slot] or {}
		if not fit.own then
			local w, h = sizes[slot][1], sizes[slot][2]
			local x, y, ox, oy = spot(nextK)
			local ok, what = Clear(x, y, w, h, hw, hh, screen, taken)
			local k = nextK
			if not ok then
				fit.moved = fit.moved or what
				for j = nextK + 1, limit - 1 do
					local jx, jy, jox, joy = spot(j)
					if Clear(jx, jy, w, h, hw, hh, screen, taken) then
						x, y, ox, oy, k, ok = jx, jy, jox, joy, j, true
						break
					end
				end
			end
			-- No line of the row has room (one growing up from a prompt at the top of the
			-- screen): the nearest clear spot any way from the anchor.
			if not ok then
				local cx, cy = Nearest(ax, ay, w, h, W, H, hw, hh, screen, taken, n)
				if cx then x, y, ox, oy, ok = cx, cy, cx - ax, cy - ay, true end
			end
			-- Nowhere clear at all: the row's own spot, brought onto the screen (a card off
			-- it can be neither seen nor clicked).
			if not ok then
				x, y, ox, oy = spot(nextK)
				k = nextK
				x, y = OnScreen(x, y, w, h, screen)
				ox, oy = x - ax, y - ay
				crowded = crowded or slot
			end
			fit.ox, fit.oy = ox, oy
			fits[slot] = fit
			taken[#taken + 1] = { x, y, w / 2, h / 2 }
			nextK = k + 1
		end
	end
	return fits, math.min(perLine, math.max(1, n)), math.ceil(n / math.max(1, perLine)), crowded
end

-- The row in its order; where a card is left with no clear place (one of twice the size
-- after small ones that took the room), once more with that card placed first. The row
-- keeps its order where that finds no more room.
local function Fit(order, ...)
	local fits, perLine, lines, crowded = FitOnce(order, ...)
	if crowded and #order > 1 and order[1] ~= crowded then
		local first = { crowded }
		for _, slot in ipairs(order) do
			if slot ~= crowded then first[#first + 1] = slot end
		end
		local again, per, count, still = FitOnce(first, ...)
		if not still then return again, per, count end
	end
	return fits, perLine, lines
end

-- Where a card dropped at x, y (from the buff prompt's centre) goes: there, when
-- it shares nothing; else the nearest place just clear of what it landed on, a
-- few pixels off, on the screen and clear of everything else. Also the name of
-- what it was dropped on. Out of a fight, on the drop (SaveCard).
local DROP_GAP = 4
-- What a card centred at cx, cy would sit on: the name of the buff prompt or of
-- another card, false off the screen, nil where it shares nothing. Also the card's
-- size and the boxes it keeps clear of. Built once for a drag (Placement.lua).
Hitter = function(slot)
	local size = slot.placedSize
	local W, H = size and size[1], size and size[2]
	if not (W and H) then W, H = Moments.CardSize(Profile().prompt, slot.row.key) end
	local hw, hh, screen = Around()
	local others = {}
	for n = 1, MAX do
		local other = slots[n]
		if other and other ~= slot and other.armed and other.placedAt then
			local its = other.placedSize or { W, H }
			others[#others + 1] = { other.placedAt[1], other.placedAt[2], tostring(other.name or other.row.key),
				its[1] / 2, its[2] / 2 }
		end
	end
	local function Hit(cx, cy)
		if hw and math.abs(cx) < hw + W / 2 and math.abs(cy) < hh + H / 2 then return L["the buff prompt"] end
		for _, o in ipairs(others) do
			if math.abs(cx - o[1]) < W / 2 + o[4] and math.abs(cy - o[2]) < H / 2 + o[5] then return o[3] end
		end
		if OffScreen(cx, cy, W, H, screen) then return false end
		return nil
	end
	return Hit, W, H, hw, hh, others
end
Moments.Hitter = Hitter

JustClear = function(slot, x, y)
	local Hit, W, H, hw, hh, others = Hitter(slot)
	local onto = Hit(x, y)
	if onto == nil then return x, y, nil end
	local best, bestD
	local function Try(cx, cy)
		if Hit(cx, cy) == nil then
			local d = (cx - x) * (cx - x) + (cy - y) * (cy - y)
			if not bestD or d < bestD then best, bestD = { cx, cy }, d end
		end
	end
	-- Pushed out past each side of everything it could sit beside, nearest first.
	local boxes = {}
	if hw then boxes[1] = { 0, 0, hw, hh } end
	for _, o in ipairs(others) do boxes[#boxes + 1] = { o[1], o[2], o[4], o[5] } end
	for _, box in ipairs(boxes) do
		local gx, gy = box[3] + W / 2 + DROP_GAP, box[4] + H / 2 + DROP_GAP
		Try(box[1] - gx, y)
		Try(box[1] + gx, y)
		Try(x, box[2] - gy)
		Try(x, box[2] + gy)
	end
	-- Hemmed in on every side: the nearest clear spot, ring by ring.
	for r = 1, 60 do
		if best then break end
		local s = r * 8
		for i = -r, r do
			Try(x + i * 8, y + s)
			Try(x + i * 8, y - s)
			Try(x + s, y + i * 8)
			Try(x - s, y + i * 8)
		end
	end
	if not best then return x, y, nil end
	return best[1], best[2], onto or nil
end

-- One card's own size (1: the others'), kept and applied. A card with a place of its own
-- grows round its middle, and is put just clear of what it then would cover; the row makes
-- room by itself. Out of a fight only.
function Moments.SaveCardSize(slot, factor)
	local db = Profile()
	factor = tonumber(factor)
	if InCombatLockdown() or not (factor and db and type(db.moments) == "table" and slot and slot.row) then return false end
	local m, key = db.moments, slot.row.key
	-- Not under where the card stops shrinking: the size kept is the size seen.
	factor = math.max(Moments.SizeFloor(), math.min(SIZE_MAX, math.floor(factor * 20 + 0.5) / 20))
	m.sizes = type(m.sizes) == "table" and m.sizes or {}
	m.sizes[key] = factor ~= 1 and factor or nil
	if next(m.sizes) == nil then m.sizes = nil end
	local own = type(m.places) == "table" and m.places[key]
	if type(own) == "table" and tonumber(own.x) and tonumber(own.y) then
		slot.placedSize = { Moments.CardSize(db.prompt, key) }
		-- Pushed aside as it grew, and not moved since: it goes from where it was, so made
		-- small again it is back.
		local from, ox, oy = slot.grewFrom, own.x, own.y
		if from and from.px == own.x and from.py == own.y then ox, oy = from.x, from.y end
		local x, y = JustClear(slot, ox, oy)
		m.places[key] = { x = Round(x), y = Round(y) }
		slot.grewFrom = { x = ox, y = oy, px = Round(x), py = Round(y) }
	end
	Place(db.prompt)
	-- Attached to the buff prompt it cannot give way itself: a card dragged beside it does.
	if Layout.AttachGet(key) and type(m.places) == "table" then
		local moved
		for n = 1, MAX do
			local other = slots[n]
			local at = other and other ~= slot and other.armed and other.placedAt and not Layout.AttachGet(other.row.key)
				and m.places[other.row.key]
			if at and (Hitter(other))(other.placedAt[1], other.placedAt[2]) then
				local x, y = JustClear(other, other.placedAt[1], other.placedAt[2])
				m.places[other.row.key] = { x = Round(x), y = Round(y) }
				other.placedAt, moved = { x, y }, true
			end
		end
		if moved then Place(db.prompt) end
	end
	return true
end

-- A card attached to a side of the buff prompt, at x, y, against the attached cards placed
-- before it (`held`: x, y, half width, half height): two on adjoining sides (right and
-- above) share a corner of the screen once a card is wider or taller than the prompt, and
-- a level cannot change in a fight. The later one slides along its side, the shortest way
-- that leaves it clear and on the screen; it stays against the prompt.
local function AttachClear(x, y, w, h, side, held, screen)
	local function Hits(cx, cy)
		for _, t in ipairs(held) do
			if math.abs(cx - t[1]) < w / 2 + t[3] and math.abs(cy - t[2]) < h / 2 + t[4] then return true end
		end
		return false
	end
	if not Hits(x, y) then return x, y end
	local level = side == "above" or side == "under"
	local bestX, bestY, bestD, bestOn
	for _, t in ipairs(held) do
		for sign = -1, 1, 2 do
			local cx, cy = x, y
			if level then
				cx = t[1] + sign * (t[3] + w / 2 + DROP_GAP)
				cx = sign < 0 and math.floor(cx) or math.ceil(cx)
			else
				cy = t[2] + sign * (t[4] + h / 2 + DROP_GAP)
				cy = sign < 0 and math.floor(cy) or math.ceil(cy)
			end
			if not Hits(cx, cy) then
				local on = not OffScreen(cx, cy, w, h, screen)
				local d = math.abs(cx - x) + math.abs(cy - y)
				if not bestD or (on and not bestOn) or (on == bestOn and d < bestD) then
					bestX, bestY, bestD, bestOn = cx, cy, d, on
				end
			end
		end
	end
	if not bestD then return x, y end
	return bestX, bestY
end

-- The row's cell: as big as the biggest of the cards that sit in it (every armed one's; a
-- card with a place of its own is left out by the caller).
local function Cell(p, order, sizes, places)
	local W, H
	for _, slot in ipairs(order) do
		if not places[slot.row.key] and not Layout.AttachGet(slot.row.key) then
			local size = sizes[slot]
			W, H = math.max(W or 0, size[1]), math.max(H or 0, size[2])
		end
	end
	if not W then W, H = Moments.CardSize(p) end
	return W, H
end

Place = function(p)
	local at = Anchor()
	local db = Profile()
	local moments = db and type(db.moments) == "table" and db.moments or {}
	-- A place each, in a row from the anchor, the most urgent first: the order is
	-- fixed out of a fight, so a card always appears where it appeared before.
	local order = {}
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed then order[#order + 1] = slot end
	end
	table.sort(order, function(a, b)
		local pa, pb = Priority(a), Priority(b)
		if pa ~= pb then return pa < pb end
		return a.n < b.n
	end)
	local sizes = {}
	for _, slot in ipairs(order) do sizes[slot] = { Moments.CardSize(p, slot.row.key) } end
	local W, H = Cell(p, order, sizes, moments.layout ~= "stack" and type(moments.places) == "table" and moments.places or {})
	at:ClearAllPoints()
	-- The prompt's spot (PromptMove.Anchor), not the prompt itself: a drag of the prompt
	-- moves no card.
	local origin = PromptMove.Anchor()
	at:SetPoint("CENTER", origin, "CENTER", tonumber(moments.promptX) or 0, tonumber(moments.promptY) or DefaultY(H))
	at:SetSize(W, H)
	-- All in one spot is one box for the spot; otherwise each card has its own place when
	-- it was ever dragged, and the rest sit in the row.
	local stacked = moments.layout == "stack"
	local free = not stacked
	local places = type(moments.places) == "table" and moments.places or {}
	-- Dragged only in the move mode (the options' Move, Prompt/Move.lua): a preview that
	-- shows a look or a size only shows, whoever asked for it. In a row each card's own
	-- handle takes the drag; in one spot the spot's box does.
	local dragging = previewing == true and moving == true
	Mover.Mouse(at, dragging and stacked)
	-- "stack": one spot, for a single card. A level cannot change in a fight, so on a
	-- shared spot only the card on top at the pull could ever take a click: a lit card
	-- under a dark one was dead (the owner's Blink under Counterspell, 29 November).
	-- With two or more armed, they sit in a row like "row", so the lit one is always
	-- clickable. Otherwise a row growing `grow`-wards.
	local stack = stacked and #order <= 1
	local grow = moments.grow
	local gap = Gap()
	local dx, dy = W + gap, 0
	if grow == "left" then dx = -dx
	elseif grow == "up" then dx, dy = 0, H + gap
	elseif grow == "down" then dx, dy = 0, -(H + gap) end
	local ax, ay = tonumber(moments.promptX) or 0, tonumber(moments.promptY) or DefaultY(H)
	-- Attached beside the buff prompt (the move's place panel, a drop in the slot): the
	-- row starts there, and follows the prompt.
	local rowSide = Layout.AttachGet("@row")
	if rowSide then
		local rx, ry = PromptMove.AttachOffset(rowSide, W, H)
		if rx then
			ax, ay = Round(rx), Round(ry)
			at:ClearAllPoints()
			at:SetPoint("CENTER", origin, "CENTER", ax, ay)
		end
	end
	-- A card attached to the buff prompt has the place the side gives it.
	if free and type(moments.attach) == "table" then
		local own = {}
		for k, v in pairs(places) do own[k] = v end
		local held, _, _, screen = {}, Around()
		for _, slot in ipairs(order) do
			local side = Layout.AttachGet(slot.row.key)
			if side then
				local w, h = sizes[slot][1], sizes[slot][2]
				local x, y = PromptMove.AttachOffset(side, w, h)
				if x then own[slot.row.key] = { x = Round(x), y = Round(y) } end
				if x then
					local at = own[slot.row.key]
					at.x, at.y = AttachClear(at.x, at.y, w, h, side, held, screen)
					held[#held + 1] = { at.x, at.y, w / 2, h / 2 }
				end
			end
		end
		places = own
	end
	-- In one spot with two or more cards they sit one after another from the spot, in a
	-- single line.
	local fits, perLine, lines = Fit(order, free, places, ax, ay, dx, dy, W, H,
		(not stacked) and tonumber(moments.perLine) or nil, sizes)
	local placedN = 0
	for i, slot in ipairs(order) do
		do
			local b = slot.button
			local w, h = sizes[slot][1], sizes[slot][2]
			b:ClearAllPoints()
			local own = free and places[slot.row.key]
			local spot = fits[slot]
			if own and spot.own then
				b:SetPoint("CENTER", origin, "CENTER", spot.x, spot.y)
				slot.placedAt = { spot.x, spot.y }
			else
				-- Not dragged yet: the row's next free place.
				b:SetPoint("CENTER", at, "CENTER", spot.ox, spot.oy)
				slot.placedAt = { ax + spot.ox, ay + spot.oy }
			end
			slot.placedSize = { w, h }
			-- Said once each time a card's place is taken from it, so a check-up
			-- shows why a card is not where it was dragged.
			if spot.moved ~= slot.movedOff then
				slot.movedOff = spot.moved
				if spot.moved then
					ns.Trail("fight", ("moment %s: placed in the row's next free place, off %s"):format(slot.row.key,
						spot.moved))
				end
			end
			b:SetSize(w, h)
			if free and dragging then
				local handle = Handle(slot)
				handle:ClearAllPoints()
				handle:SetPoint("CENTER", b, "CENTER", 0, 0)
				handle:SetSize(w, h)
				Mover.Mouse(handle, true)
				handle:Show()
			elseif slot.handle then
				Mover.Mouse(slot.handle, false)
				slot.handle:Hide()
			end
			-- Over the buff prompt, under it: where the two share the screen the
			-- buff prompt takes the click (a level cannot change in a fight). In a
			-- stack the first in the order is the highest.
			Levels(slot, (OverPrompt(slot) and 0 or SELECTED_LEVEL))
			placedN = placedN + 1
			local key = CombatStyle(p)
			local sig = Card.Signature(slot, key, w, h)
			if sig ~= slot.dressSig then
				Card.Dress(slot, key, w, h)
				slot.dressSig = sig
			end
		end
	end
	Moments.rowAt = { ax, ay }
	-- The bar and a mover on each card only while the cards are being moved; a look
	-- tried or a setting shown has the grid alone (Modules/Combat/Placement.lua).
	if Moments.Move then Moments.Move.Show(previewing == true and moving == true, stacked) end
	-- The size they were placed at, so the next scan sees nothing new (Wanted): a refresh
	-- would end the move they were sized in.
	placedSize = moments.cardSize
	local baseW, baseH = Moments.CardSize(p)
	Moments.placed = { side = stack and "stack" or (grow or "right"), w = baseW, h = baseH, look = CombatStyle(p),
		cols = stack and 1 or perLine, perCol = stack and 1 or lines, n = placedN, rightwards = grow ~= "left" }
	return "prompt"
end
Moments.Place = Place
Moments.Anchor = Anchor

function Moments:ResetPosition()
	local db = Profile()
	if InCombatLockdown() or not db or type(db.moments) ~= "table" then return false end
	db.moments.promptX, db.moments.promptY = nil, nil
	db.moments.places = nil
	db.moments.sizes = nil
	db.moments.attach = nil
	Moments.rowAt = nil
	self:Refresh()
	return true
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

-- From a scan (Core.lua's TickBody) when Wanted says something changed, and as
-- a fight ends (Release). Out of combat only.
local function ClosePreview()
	if not previewing then return end
	previewing, moving = false, false
	previewSerial = previewSerial + 1
	if anchor then
		Mover.Mouse(anchor, false)
		if Moments.Move then Moments.Move.Close() end
	end
	-- The grid a look shown had behind it goes with it.
	if ns.Mover then ns.Mover.ShowGrid(false) end
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.handle then
			Mover.Mouse(slot.handle, false)
			slot.handle:Hide()
		end
	end
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.tag then
			Card.Tag(slot, false)
			Card.Pulse(slot, false)
		end
		if slot and not InCombatLockdown() then slot.button:SetFrameStrata("MEDIUM") end
	end
end

local function PartyButtons(wanted, switches)
	local entry = Moments.PartySpell(switches.partyHeal)
	if not entry then return end
	for index = 1, 4 do
		local n = 64 + index
		local row = {
			key = "partyHeal" .. index, slot = n, partyUnit = "party" .. index, partyIndex = index,
			category = "target_heal", ranks = entry.row.ranks, fast = true, cooldown = 0,
			needs = { "fight", "partyfriend", "ready", "usable", "inrange", "friendlowhealth" },
		}
		wanted[n] = { row = row, id = entry.id, name = entry.name, icon = entry.icon }
		if not slots[n] then Create(n) end
	end
end

function Moments:Refresh(keepLit)
	if InCombatLockdown() then return end
	local db = Profile()
	if not db then return end
	-- A refresh re-arms every macro and darkens every card: it ends a preview.
	ClosePreview()
	local mine = caps.moments
	local switches = type(db.moments) == "table" and db.moments or {}
	local wanted = {}
	local on = Active() and db.enabled == true
	if mine and on then
		for _, entry in ipairs(mine.list) do
			if switches[entry.row.key] == true then
				wanted[entry.row.slot] = entry
				if not slots[entry.row.slot] then Create(entry.row.slot) end
			end
		end
		PartyButtons(wanted, switches)
	end
	wipe(byId)
	Sense.LearnLocks(next(wanted) ~= nil and ns.MOMENTS[caps.class] or {})
	wipe(settledOn)
	settledOn.partyHeal = switches.partyHeal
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
				SetIcon(slot, entry.icon)
				-- An own-buff row shares its spell with no clock: its casts are OwnCast's own loop.
				-- A cheaper rank, cast from a bar or a macro, is a cast of the row all the same.
				if entry.id and not entry.row.own and not entry.row.watch and not entry.row.partyUnit then
					for _, id in ipairs(entry.row.ranks or {}) do byId[id] = byId[id] or slot end
					byId[entry.id] = slot
				end
				if entry.row.own or entry.row.watch then Sense.OwnArm(slot, now) end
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
	if any then
		Place(db.prompt)
		Sense.ReadScale()
	else
		-- No row stands: Pin has no place of it to keep (the default is above the prompt).
		Moments.rowAt = nil
	end
	-- What Wanted compares against, kept even with nothing armed so an idle scan
	-- sees no change.
	placedSerial = Prompt.state and Prompt.state.styleSerial
	placedSize = type(db.moments) == "table" and db.moments.cardSize or nil
	if header and header:GetAttribute("state-" .. STATE) ~= "peace" then
		header:SetAttribute("state-" .. STATE, "peace")
	end
	for n = 1, MAX do
		local slot = slots[n]
		if slot then
			-- A button for a fall that a fight ended in the middle of stays up, lit.
			local stays = keepLit and slot.armed and slot.row.peace == true and slot.state == "lit"
			if not stays then
				slot.state, slot.why = "dark", (slot.row and slot.row.peace == true) and "no need yet" or "not in a fight"
				slot.face:SetAlpha(0)
				slot.fading, slot.fadeTo = false, 0
				slot.cover:Hide()
				Card.Tag(slot, false)
				OnLeave(slot)
				GlowOn(slot, false)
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

-- Whether the cards still have the size and the look they were placed with.
local function SameShape(p)
	local at = Moments.placed
	local W, H = Moments.CardSize(p)
	return type(at) == "table" and at.w == W and at.h == H and at.look == CombatStyle(p)
end

-- Whether a scan has anything to do here. With nothing learned and nothing ever
-- made: one field read and no question to the client. Once made, plain fields
-- are compared and the lockdown is asked only when one changed.
function Moments:Wanted()
	local mine = caps.moments
	if (mine == nil or mine.n == 0) and next(slots) == nil then return false end
	local db = Profile()
	if not db then return false end
	local changed = dirtyRefresh
	if not changed then
		if (Active() and db.enabled == true) ~= (settledEnabled == true) or mine ~= settledCaps then
			changed = true
		else
			local m = db.moments
			-- The prompt's shape (a drag, a look, the font, the scale, the list: all end
			-- in ApplyStyle, which moves the serial) and the card size.
			local serial = Prompt.state and Prompt.state.styleSerial
			if type(m) == "table" and m.partyHeal ~= settledOn.partyHeal then
				changed = true
			elseif (type(m) == "table" and m.cardSize or nil) ~= placedSize then
				changed = true
			elseif serial ~= placedSerial then
				-- A refresh ends a preview and a move, so under one the cards are shown
				-- again as they were (Restyle), and only when something of them changed:
				-- every nudge of the prompt in the move mode moves the serial too.
				if not previewing then
					changed = true
				elseif not InCombatLockdown() then
					placedSerial = serial
					if not SameShape(db.prompt) then ns.Guard("combat prompt look", Moments.Restyle) end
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
-- the preview: where the buttons sit, shown out of a fight
---------------------------------------------------------------------------

local PREVIEW_SECONDS = 120

local function Say(text)
	if ns.addon and ns.addon.Print then ns.addon:Print(text) end
end

-- The armed slots.
local function Armed()
	local out = {}
	for n = 1, MAX do
		if slots[n] and slots[n].armed then out[#out + 1] = slots[n] end
	end
	return out
end

-- Whether any button for the moment is armed (the launcher and the options ask).
function Moments.AnyArmed()
	for n = 1, MAX do
		if slots[n] and slots[n].armed then return true end
	end
	return false
end

function Moments.Previewing()
	return previewing == true
end

-- The bar of tools while the cards are moved (Placement.lua), nil before the first move.
function Moments.Mover()
	return Moments.Move and Moments.Move.Bar(true) or nil
end

-- Whether the preview is the move (Move the cards), not a look shown.
function Moments.Moving()
	return previewing == true and moving == true
end

-- Every card of the group in its own place, marked and pulsing, so the player
-- sees where each will appear; the other secure slots hidden.
local function PreviewShow(group)
	local inGroup = {}
	for _, slot in ipairs(group) do inGroup[slot] = true end
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed then
			local shown = inGroup[slot] == true
			slot.routed = shown
			if shown then
				-- Over the options window it was opened from, for as long as it is shown.
				slot.button:SetFrameStrata(PREVIEW_STRATA)
				slot.button:Show()
				slot.inner:SetAlpha(1)
				slot.face:SetAlpha(1)
				slot.fading, slot.fadeTo = false, 1
				Card.ShowReason(slot, "lit")
				Card.Tag(slot, true)
				Card.Pulse(slot, true)
			else
				if slot.button:IsShown() then slot.button:Hide() end
				slot.face:SetAlpha(0)
				Card.Tag(slot, false)
				Card.Pulse(slot, false)
			end
		end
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

-- A look or a setting shown on the preview only shows: it ends when the options window
-- is shut or its page is left (Options/Window/Window.lua). The move is no such preview.
PromptMove.OnOptionsLeft(function()
	if previewing and not moving then EndPreview() end
end)

-- Lights the combat prompt, marked as a preview, so the player sees where it
-- sits and can drag it. It stays until they say they are done (the button
-- again, a right-click on it), a fight starts, or PREVIEW_SECONDS pass. Nothing
-- casts from it: every macro is taken off the buttons and every cover is up,
-- whatever the mouse says. Out of a fight only; a fight that begins ends it
-- before the lockdown (Take). `quiet`: a restyle showing it again says nothing.
function Moments.Preview(quiet, move)
	if InCombatLockdown() or Sense.fighting then
		if not quiet then Say(L["|cffff8080not during a fight|r -- the preview can be shown once it ends."]) end
		return false
	end
	if previewing then ClosePreview() end
	if Moments:Wanted() then Moments:Refresh() end
	local cards = Armed()
	if #cards == 0 then
		if not quiet then Say(L["No combat actions are enabled for this character."]) end
		return false
	end
	if not quiet then
		Say(move and L["Moving the combat cards: drag them, nudge one with the arrow keys or right-click it to type its place. Press Save and close when you are finished. Nothing casts from the preview."]
			or L["Showing the cards. Drag one to move it, and right-click it or press Done moving when you are finished. Nothing casts from the preview."])
	end
	moving = move == true
	previewing = true
	previewSerial = previewSerial + 1
	local serial = previewSerial
	for n = 1, MAX do
		local slot = slots[n]
		if slot and slot.armed then
			Disarm(slot)
			slot.cover:Show()
		end
	end
	Place(Profile().prompt)
	PreviewShow(cards)
	if ns.RefreshOptionsDisplay then ns.Guard("options repaint", ns.RefreshOptionsDisplay) end
	local timer = _G.C_Timer
	if type(timer) ~= "table" or type(timer.After) ~= "function" then return true end
	-- A look shown goes by itself; the move stays until Done, Escape or a fight.
	timer.After(PREVIEW_SECONDS, function()
		if serial == previewSerial and previewing and not moving then ns.Guard("moments", EndPreview) end
	end)
	return true
end

-- The options window's one button: show the preview, or finish it.
function Moments.TogglePreview()
	if previewing then
		-- The move is the one mode of the buff prompt's: ending it is Done, which locks
		-- that too and brings the options back.
		if moving and PromptMove.Finish then
			PromptMove.Finish()
			return false
		end
		-- A look or a setting shown: it goes, and Move opens the mode all the same.
		EndPreview()
	end
	-- Moving is the one move mode, whichever page asked for it.
	return PromptMove.Begin()
end

-- A setting that changes how the prompt looks: applied at once, and shown on
-- the preview, which comes up for it (quietly) so each change is seen as it is
-- made, and stays until the player is done with it.
function Moments.Restyle()
	if InCombatLockdown() or Sense.fighting then return false end
	-- A move under way stays one: the cards keep their handles.
	local wasMoving = previewing and moving
	Moments:Refresh()
	Moments.Preview(true, wasMoving)
	return true
end

-- The options' gallery trying a look on the combat prompt (nil: the chosen one
-- back). Shown on the preview, which comes up for it.
function Moments.TryLook(key)
	if InCombatLockdown() or Sense.fighting then return false end
	Moments.tried = key
	-- The trial over: the preview it brought up goes with it, unless the cards
	-- are being moved.
	if key == nil and previewing and not moving then
		EndPreview()
		return true
	end
	return Moments.Restyle()
end

-- The sound the combat prompt plays, once, so the switch is heard as it is set.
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
			groupHealth = groupHealth or slot.needs.partylowhealth or slot.needs.partyfriend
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
			if needs.casting or needs.enemy or needs.inrange or needs.stealable or needs.removable then
				Register("PLAYER_TARGET_CHANGED")
			end
			if needs.lowmana or needs.lowpower then
				Register("UNIT_POWER_UPDATE", "player")
				Register("UNIT_MAXPOWER", "player")
			end
			if needs.missingown or needs.owngone or needs.packup or needs.selfcleanse or needs.selfimpaired then
				auraPlayer = true
			end
			if needs.stuck and type(_G.C_LossOfControl) == "table" then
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
			if needs.stealable or needs.removable or needs.impaired then auraTarget = true end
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
	-- A look under the pointer in the options is not the one the fight wears.
	if Moments.tried then
		Moments.tried = nil
		Moments:Refresh()
	end
	-- A fight starting in the middle of a preview: every macro is armed again and every
	-- card dark before the lockdown, which would leave them as the preview left them.
	-- A move has ended already, and said so (Prompt/Move.lua, FightStarted).
	if previewing then Moments:Refresh() end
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
			ReadKey(slot)
			SetMouse(slot, true)
			slot.tally = NewTally()
			slot.trailAt, slot.trailCount, slot.heldCount = nil, 0, 0
			slot.onGCD, slot.flip, slot.castOn, slot.castInfo = nil, nil, nil, nil
			slot.state, slot.why, slot.heldWhy = "dark", nil, nil
			slot.rang = nil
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
	for n = 1, MAX do
		local slot = slots[n]
		if slot then
			lastFight[n] = { key = slot.row and slot.row.key, tally = slot.tally, why = slot.why, state = slot.state, armed = slot.armed }
			slot.cover:Hide()
			if slot.armed and slot.row.peace == true and slot.state == "lit" then
				-- A fight ending mid-fall: the button stays up until a read says you landed.
				keepLit = true
			else
				if slot.state ~= "dark" then Apply(slot, "dark") end
				slot.face:SetAlpha(0)
				slot.fading = false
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
	-- Several cards can share the same heal. A second click while the
	-- first cast is in flight must not take credit for the first.
	local sent, healed = plain(cast), false
	for n = 65, MAX do
		local member = slots[n]
		if member and member.armed and member.waitUntil and member.healCast ~= nil
			and member.healCast == sent and Listed(member.row.ranks, id) then
			healed = Went(member)
			break
		end
	end
	if not healed and recentHeal and recentHeal.armed and recentHeal.row.partyUnit
		and recentHeal.healCast == nil and Listed(recentHeal.row.ranks, id)
		and not (sent and slot and slot.healCast == sent) then
		healed = Went(recentHeal)
	end
	Sense.LockCast(id, plain(cast), now, slot ~= nil and slot.waitUntil ~= nil and now <= slot.waitUntil)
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
		slot.castAt = now
		for n = 1, MAX do
			local other = slots[n]
			if other and other.armed and other ~= slot then Cross(slot, other) end
		end
		for _, holder in pairs(shadows) do
			if holder ~= slot then Cross(slot, holder) end
		end
		if not slot.shadow and not healed and (not slot.healCast or slot.healCast == sent) then Went(slot) end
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
	if event == "UNIT_SPELLCAST_SENT" then
		local cast, id = plain(b), plain(c)
		if recentHeal and recentHeal.armed and recentHeal.waitUntil and recentHeal.healCast == nil
			and GetTime() <= recentHeal.waitUntil and Listed(recentHeal.row.ranks, id) then
			recentHeal.healCast = cast
		end
		return Sense.LockSent(plain(a), cast, id)
	end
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
	if event == "GROUP_ROSTER_UPDATE" or event == "UNIT_CONNECTION" then
		-- A secure party token may already point at a different player.
		-- Cover it and dismiss the old tooltip before the next health read.
		Darken("partyfriend", "party changed")
		return Schedule()
	end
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
		if event == "LOSS_OF_CONTROL_ADDED" then Sense.locAt = GetTime() end
		JudgeAll("stuck")
		return Schedule()
	end
	if event == "PLAYER_TARGET_CHANGED" then
		Sense.targets = Sense.targets + 1
		Sense.try = nil
		for n = 1, MAX do
			local slot = slots[n]
			if slot and slot.armed then slot.castOn, slot.flip = nil, nil end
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
			if slot and slot.armed then slot.castOn, slot.flip = nil, nil end
		end
		JudgeAll("schoolhit")
		JudgeAll("casting")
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
			slot.state ~= "dark" and (", says: " .. tostring(slot.reasonText)) or "",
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
	-- Where the cards sit and what they wear, and whether the global cooldown can be read.
	do
		local placed = Moments.placed
		local lookKey, picture
		for n = 1, MAX do
			local slot = slots[n]
			if slot and slot.armed and slot.cardLook then
				lookKey, picture = slot.cardLook, slot.picture
				break
			end
		end
		out[1] = out[1] .. ("; cards: %s of the prompt, %sx%s, %s placed, %s columns, look %s (picture: %s); global cooldown: %s")
			:format(placed and placed.side or "none", tostring(placed and placed.w), tostring(placed and placed.h),
				tostring(placed and placed.n or 0), tostring(placed and placed.cols or 0), tostring(lookKey or "none"),
				tostring(picture or "none"), Sense.GcdWord())
	end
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
				row.slot, (slot and slot.state ~= "dark" and Moments.selected ~= slot and Moments.yielded)
					and "one click, under the buff prompt while it offers a buff" or "one click",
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
	return { icon = slot.card.icon, glow = slot.flare, key = slot.keyText, face = slot.face, inner = slot.inner,
		alpha = slot.fadeTo, fader = fader, card = slot.card,
		flare = slot.flare, tag = slot.tag, mark = slot.mark, hover = slot.hover,
		reason = slot.card.lines.reason, name = slot.card.lines.name, w = slot.cardW, h = slot.cardH,
		neon = slot.card.shot, neonPulse = slot.neonPulse }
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
