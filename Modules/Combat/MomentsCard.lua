-- Manners -- the card a button for the moment is drawn as (Modules/Combat/Moments.lua
-- makes the buttons and says what each waits for). A lit button is a small
-- prompt in the player's own look: the look's picture (the one the Look page's
-- picker shows, Textures/Previews/Preview_<key>.tga, made from the look's own art
-- by tools/make_look_previews.py) with three things written live over it in the
-- look's recorded fonts and colours (Modules/Combat/MomentCardArt.lua): the spell's icon, its
-- name and a short reason line ("you are stunned", "your target is casting").
-- Nothing is drawn in code.
--
-- A look keeps its regions on the one secure prompt, so the card cannot be a live
-- second copy of the prompt: it is the look's picture, and the look's own moving
-- art is not on it. Its motion is a pulse of an ADD copy of that same picture.
--
-- THE FRAMES (built by Moments.lua's Create, the regions here), over the secure
-- button, which has no region of its own and whose alpha is never written:
--   face   a plain gate, alpha 0 at rest, Lua's own
--   inner  on face. THE GAME paints its alpha from a hidden value. The lit card
--          (CardArt on it), the flare and the hover are regions of it, and the key
--          label; so every card region the game decides about is on inner
--   mark   on face above inner, Lua's own: the PREVIEW tag, which the game never
--          paints away
--
-- WHAT LUA MAY DO IN A FIGHT: show and hide flare, hover and tag, play
-- and stop the flare's animation, write the reason's text (no refit) and set the
-- alpha of face and inner. Everything that changes a texture, a font or a point
-- (Dress, SetIcon) is for out of a fight, from Refresh and Place.
--
-- The hidden-value rule: nothing here is ever handed a hidden value. The reason
-- comes from plain facts only; where only the game knows, the line is a general
-- one ("low health").

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local L = ns.L
local Looks = ns.Looks
local CardArt = Looks.CardArt
local InCombatLockdown = _G.InCombatLockdown

local Card = {}
ns.MomentCard = Card

local RING_SQUARE = "Interface\\AddOns\\Manners\\Textures\\RingSq"
-- A look with no picture of its own wears the one of a look that is always drawn.
local FALLBACK_LOOK = "framed"
-- The pictures are 256 x 64; a card's size is its height, and its width four times it.
Card.RATIO = 4

-- THE ICON LOOKS, looks of the combat card alone (never a buff prompt's): the spell's icon
-- in a painted frame, square or round. Their pictures and measures are Looks/IconFrames.lua's
-- (Looks.ICON_FRAMES, made by tools/make_icon_frames.py; Neon's and Halo's by their own
-- tools). A frame of light is drawn over the icon with ADD blending, where black adds
-- nothing; a solid one is drawn over it as it is. A `bare` one (Neon, Halo) is as big as its
-- icon, its light spilling out round it; any other's card holds the whole frame, so two
-- cards side by side never lap. With moments.neonText the name and the reason stand beside
-- the icon, on the side moments.wordsSide names (the switch's saved name is kept).
-- dim: a light frame's alpha on a dark card; low and half: where the alert's pulse dips
-- to and how long one way takes (strongLow, strongHalf for a strong alert); steady
-- with no alert is 1. ink: the words' colours.
Card.NEON = "neon"
Card.HALO = "halo"
local SQUARE = {
	neon = {
		dim = 0.45, low = 0.55, strongLow = 0.35, half = 0.6, strongHalf = 0.35,
		ink = { name = { 1, 0.86, 0.84, 1 }, reason = { 1, 0.38, 0.32, 1 } },
	},
	halo = {
		dim = 0.35, low = 0.6, strongLow = 0.4, half = 1.1, strongHalf = 0.6,
		ink = { name = { 1, 0.95, 0.84, 1 }, reason = { 0.85, 0.7, 0.35, 1 } },
	},
}
Card.SQUARE = SQUARE
-- A solid frame's icon, as a share of the height the size slider gives; and how much of its
-- picture the frame fills (the tool leaves a little room round it).
local SOLID_ICON, FRAME_FILL = 0.85, 0.94
local WHITE_INK = { 1, 0.96, 0.88, 1 }
for key, frame in pairs(Looks.ICON_FRAMES or {}) do
	local sq = SQUARE[key]
	if not sq then
		-- The reason in the frame's own colour, taken half way to white so it reads.
		local g = frame.glow
		sq = { dim = 0.4, low = 0.6, strongLow = 0.4, half = 0.7, strongHalf = 0.35,
			ink = { name = WHITE_INK, reason = { (1 + g[1]) / 2, (1 + g[2]) / 2, (1 + g[3]) / 2, 1 } } }
		SQUARE[key] = sq
	end
	sq.key, sq.light, sq.round, sq.glow, sq.turn = key, frame.light == true, frame.round == true, frame.glow, frame.turn
	local picture, _, at = Looks.IconPicture(key)
	sq.file, sq.at, sq.inner = picture, at, { l = at.l, t = at.t, r = at.r, b = at.b }
	sq.icon = frame.bare and 1 or SOLID_ICON
	sq.box = frame.bare and 1 or SOLID_ICON / (frame.hi - frame.lo) * FRAME_FILL
end

-- Whether a look is one of the square looks.
function Card.IsSquare(key)
	return type(key) == "string" and SQUARE[key] ~= nil
end

-- Whether a look the combat card may wear: "same", a look of the registry, or a square one.
function Card.ValidLook(key)
	if key == "same" or Card.IsSquare(key) then return true end
	return type(key) == "string" and Looks.Allowed()[key] == true
end

-- Whether a square card shows its words beside the square.
function Card.NeonText()
	local m = ns.db and ns.db.profile and ns.db.profile.moments
	return type(m) == "table" and m.neonText == true
end

-- Which side of the icon the words stand on.
Card.SIDES = { right = true, left = true, above = true, below = true }
function Card.WordsSide()
	local m = ns.db and ns.db.profile and ns.db.profile.moments
	local side = type(m) == "table" and m.wordsSide
	return Card.SIDES[side] and side or "right"
end

-- An icon look's card, every length a multiple of the height the size slider gives: its
-- width and height, the icon's left and top on it, and the box the words are written in
-- (nil without words).
local WORDS_WIDE, WORDS_GAP, WORDS_HIGH, UNDER_WIDE = 3.2, 0.12, 0.52, 2.6
function Card.Shape(key)
	local sq = SQUARE[key]
	local box, icon = sq.box, sq.icon
	local edge = (box - icon) / 2
	if not Card.NeonText() then return { w = box, h = box, x = edge, y = edge, icon = icon, box = box } end
	local side = Card.WordsSide()
	if side == "right" or side == "left" then
		local w = box + WORDS_WIDE
		local right = side == "right"
		return { w = w, h = box, x = right and edge or w - box + edge, y = edge, icon = icon, box = box,
			words = { l = right and box + WORDS_GAP or 0.08, r = right and w - 0.08 or w - box - WORDS_GAP,
				t = box / 2 - 0.36, m = box / 2, b = box / 2 + 0.36, side = right and "LEFT" or "RIGHT" } }
	end
	local w, h = math.max(box, UNDER_WIDE), box + WORDS_HIGH
	local top = side == "above" and 0 or box
	return { w = w, h = h, x = (w - icon) / 2, y = (side == "above" and WORDS_HIGH or 0) + edge, icon = icon, box = box,
		words = { l = 0, r = w, t = top + 0.02, m = top + 0.29, b = top + WORDS_HIGH, side = "CENTER" } }
end

-- That card's size for the slider's height.
function Card.IconSize(key, h)
	local shape = Card.Shape(key)
	return math.floor(h * shape.w + 0.5), math.floor(h * shape.h + 0.5)
end

-- A lit card's glow: the look's own colour, one the player picked, or one that says what
-- kind of action it is (moments.glow).
Card.GLOWS = {
	gold = { 1, 0.78, 0.25 }, red = { 1, 0.2, 0.14 }, green = { 0.3, 1, 0.35 }, blue = { 0.3, 0.62, 1 },
	violet = { 0.72, 0.4, 1 }, white = { 1, 1, 1 },
}
local KIND_GLOW = { interrupt = "gold", enemy_dispel = "blue", strip = "blue", self_heal = "green", party_heal = "green",
	target_heal = "green", target_freedom = "green", self_defense = "red", enemy_self_heal = "red",
	self_resource = "violet", self_buff = "white", self_warning = "red" }

-- What kind of action a row is: its category, or for a row written by hand (MomentsData.lua:
-- the mage's, the spells that strip a buff) what its needs say. One reading for the box a
-- switch stands in (Options.lua, ActionGroup) and for the glow's colour, so the two agree.
local KINDS = { control = true, racial = true, other = true }
for kind in pairs(KIND_GLOW) do KINDS[kind] = true end
local function KindByNeeds(row)
	local needs = {}
	for _, need in ipairs(row.needs or {}) do needs[need] = true end
	if needs.casting or needs.interruptible then return "interrupt" end
	if needs.removable or needs.stealable then return "enemy_dispel" end
	if needs.lowmana or needs.lowpower or needs.itemready or needs.partnercooling then return "self_resource" end
	if needs.friendlowhealth or needs.partylowhealth then return "party_heal" end
	if needs.lowhealth then return "self_defense" end
	if row.school then return "self_defense" end
	if needs.stuck or needs.falling or needs.schoolhit then return "control" end
	return "other"
end
-- Read once a row: the glow asks at every change of a card in a fight.
function Card.Kind(row)
	if row.key == "coldsnap" then return "self_defense" end
	if row.category and KINDS[row.category] then return row.category end
	if not row.glowKind then row.glowKind = KindByNeeds(row) end
	return row.glowKind
end

function Card.Glow(slot)
	local m = ns.db and ns.db.profile and ns.db.profile.moments
	local glow = type(m) == "table" and m.glow or "own"
	if glow == "kind" then
		-- As the options say it: gold to interrupt, green to heal, red to defend yourself,
		-- blue to dispel (a buff purged or stolen), violet for mana, rage or energy.
		local kind = KIND_GLOW[Card.Kind(slot.row)] or "gold"
		return Card.GLOWS[kind], true
	end
	if Card.GLOWS[glow] then return Card.GLOWS[glow], true end
	return slot.sq and slot.sq.glow or Card.GLOWS.white, false
end

---------------------------------------------------------------------------
-- the words
---------------------------------------------------------------------------

local function Pair(lit, game) return { lit = lit, game = game or lit } end

-- A row written by hand (MomentsData.lua: the mage's, the spells that strip a buff)
-- has no category: what it says is the need that lit it. Blink's says which loss of
-- control the game named (Sense.stuck, lossKind), a ward's whether the spell on its
-- way or the hit you took lit it (Sense.schoolhit, wardRoute).
local STUNS = { STUN = true, STUN_MECHANIC = true }
local function ByNeed(slot)
	local needs = slot.needs or {}
	if needs.stuck then
		if STUNS[slot.lossKind] then return L["you are stunned"] end
		if slot.lossKind == "ROOT" then return L["you are slowed or rooted"] end
		return L["you have lost control"]
	end
	if needs.lowhealth then return L["your health is low"] end
	if needs.lowmana or needs.lowpower or needs.itemready then return L["your resource is low"] end
	if needs.removable or needs.stealable then return L["your target has a removable buff"] end
	if needs.falling then return L["you are falling"] end
	if needs.schoolhit then
		return slot.wardRoute == "hit" and L["fire or frost just hit you"] or L["your target is casting"]
	end
	return L["combat need detected"]
end

-- The reasons of a row, plain facts only: `lit` where Lua knows the need, `game`
-- where only the game does. One table of every variant per row (the longest
-- fits the line at Dress), and Reason picks the one that is true now.
local function Words(slot)
	local category = slot.row.category
	-- A racial's own need (MomentsData.lua, `says`).
	local says = slot.row.says
	if says == "cleanse" then return Pair(L["a poison, disease or bleed is on you"]) end
	if says == "slowed" then return Pair(L["you are slowed or rooted"]) end
	if says == "stunned" then return Pair(L["you are stunned"]) end
	if says == "control" then return Pair(L["you have lost control"]) end
	if category == "interrupt" or slot.row.key == "counterspell" then return Pair(L["your target is casting"]) end
	if category == "enemy_dispel" or category == "strip" then return Pair(L["your target has a removable buff"]) end
	if category == "target_heal" then return Pair(L["your friendly target is low on health"]) end
	if category == "party_heal" then return Pair(L["someone in your group is low on health"]) end
	if category == "target_freedom" then return Pair(L["your friendly target is slowed or rooted"]) end
	if category == "self_heal" or category == "self_defense" or category == "enemy_self_heal" then
		return Pair(L["your health is low"])
	end
	if category == "self_resource" then return Pair(L["your resource is low"]) end
	if category == "self_buff" then return Pair(L["your own buff is gone"]) end
	if category == "self_warning" then return Pair(L["your %s is on"]:format(slot.watchName or "")) end
	return Pair(ByNeed(slot))
end

-- The words for a state: "lit" and "game" (or the slot's own state).
function Card.Reason(slot, state)
	if slot.row.partyUnit then
		return ns.UnitFullName(slot.row.partyUnit) or L["Party member %d"]:format(slot.row.partyIndex)
	end
	local words = Words(slot)
	if (state or slot.state) == "game" then return words.game end
	return words.lit
end

-- Every variant a row may say, for the fit: the longest of them decides the size
-- and the tag's width, so no variant is wider than the room it was fitted to.
local function Longest(slot)
	local needs, words = slot.needs or {}, Card.Reason(slot, "lit")
	if slot.row.says or slot.row.category then return words end
	local variants = {}
	if needs.stuck then
		variants = { L["you are stunned"], L["you are slowed or rooted"], L["you have lost control"] }
	elseif needs.schoolhit then
		variants = { L["fire or frost just hit you"], L["your target is casting"] }
	end
	for _, text in ipairs(variants) do
		if #text > #words then words = text end
	end
	return words
end

-- The reason written on the card for a state. In a fight this is a SetText on a
-- font string and nothing else, and only when the words differ.
function Card.ShowReason(slot, state)
	local text = Card.Reason(slot, state)
	if text ~= slot.reasonText then
		slot.reasonText = text
		slot.card.lines.reason:SetText(text)
	end
end

---------------------------------------------------------------------------
-- building: regions on the frames Moments.lua made
---------------------------------------------------------------------------

-- The colours the look records for its lines and its tag, put on the live regions.
local function Tint(card)
	for _, name in ipairs(card.names) do
		local fs, spec = card.lines[name], card.textAt and card.textAt[name]
		if fs and spec then
			local c = spec.color
			fs:SetTextColor(c[1], c[2], c[3], c[4])
		end
	end
	local pill = card.pillSpec
	for i, slices in ipairs(card.pill) do
		local layer = pill and pill.layers[i]
		if layer then
			local c = layer.color
			for _, t in ipairs(slices) do t:SetVertexColor(c[1], c[2], c[3], c[4]) end
		end
	end
end

function Card.Build(slot)
	local inner, mark = slot.inner, slot.mark
	slot.card = CardArt.New(inner, { "name", "reason" })
	slot.card.onPill = Tint
	-- The halo: a soft light behind an icon look's frame, in the glow's colour.
	local halo = inner:CreateTexture(nil, "BACKGROUND", nil, 0)
	halo:SetBlendMode("ADD")
	halo:Hide()
	slot.halo = halo
	-- The pulse: an ADD copy of the picture, over the card.
	local flare = inner:CreateTexture(nil, "OVERLAY", nil, 1)
	flare:SetBlendMode("ADD")
	flare:SetAllPoints(inner)
	flare:Hide()
	local pulse = flare:CreateAnimationGroup()
	if type(pulse.SetLooping) == "function" then pulse:SetLooping("BOUNCE") end
	local fade = pulse:CreateAnimation("Alpha")
	fade:SetFromAlpha(0.6)
	fade:SetToAlpha(0.1)
	fade:SetDuration(0.45)
	-- The same picture, a little lit, under the pointer.
	local hover = inner:CreateTexture(nil, "OVERLAY", nil, 2)
	hover:SetBlendMode("ADD")
	hover:SetAllPoints(inner)
	hover:SetAlpha(0.25)
	hover:Hide()
	local keyText = inner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	keyText:SetPoint("BOTTOMRIGHT", inner, "BOTTOMRIGHT", -4, 3)
	keyText:SetText("")
	-- Lua's own layer: the mark of a preview.
	local tag = mark:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	tag:SetPoint("TOPRIGHT", mark, "TOPRIGHT", -4, -3)
	tag:SetText(L["PREVIEW"])
	tag:Hide()
	-- The square looks' breath: the frame's own alpha, bounced between two ends (set to
	-- the look's own at each pulse).
	local neon = slot.card.shot:CreateAnimationGroup()
	if type(neon.SetLooping) == "function" then neon:SetLooping("BOUNCE") end
	local neonFade = neon:CreateAnimation("Alpha")
	neonFade:SetFromAlpha(1)
	neonFade:SetToAlpha(SQUARE.neon.low)
	neonFade:SetDuration(SQUARE.neon.half)
	slot.neonPulse, slot.neonFade = neon, neonFade
	-- The halo's breath, in step with the flare's.
	local breath = halo:CreateAnimationGroup()
	if type(breath.SetLooping) == "function" then breath:SetLooping("BOUNCE") end
	local breathFade = breath:CreateAnimation("Alpha")
	breathFade:SetFromAlpha(1)
	breathFade:SetToAlpha(0.35)
	breathFade:SetDuration(0.7)
	slot.breath, slot.breathFade = breath, breathFade
	-- A card lighting up: its frame lands from a little larger, once.
	local pop = slot.card.shot:CreateAnimationGroup()
	local land = pop:CreateAnimation("Scale")
	if land.SetScaleFrom then
		land:SetScaleFrom(1.35, 1.35)
		land:SetScaleTo(1, 1)
	end
	land:SetDuration(0.16)
	if land.SetSmoothing then land:SetSmoothing("OUT") end
	slot.pop = pop
	-- A frame that turns while it is lit: slowly, all the way round.
	local spin = slot.card.shot:CreateAnimationGroup()
	if type(spin.SetLooping) == "function" then spin:SetLooping("REPEAT") end
	local turn = spin:CreateAnimation("Rotation")
	turn:SetDegrees(-360)
	turn:SetDuration(10)
	slot.spin, slot.turn = spin, turn
	-- The bright copy of a solid frame turns with it: started together, at one pace, or
	-- the copy would stand still over a frame that turns (Clockwork).
	local flareSpin = flare:CreateAnimationGroup()
	if type(flareSpin.SetLooping) == "function" then flareSpin:SetLooping("REPEAT") end
	local flareTurn = flareSpin:CreateAnimation("Rotation")
	flareTurn:SetDegrees(-360)
	flareTurn:SetDuration(10)
	slot.flareSpin, slot.flareTurn = flareSpin, flareTurn
	slot.flare, slot.pulse, slot.pulseFade = flare, pulse, fade
	slot.hover, slot.keyText, slot.tag = hover, keyText, tag
	slot.glow = flare
end

---------------------------------------------------------------------------
-- dressing: out of a fight only
---------------------------------------------------------------------------

-- A change of the spell's icon (a gem).
function Card.SetIcon(slot, file)
	slot.iconFile = file
	local card = slot.card
	if card and card.at then
		card.iconFile = file
		card.icon:SetTexture(file)
	end
end

-- The look's picture cut out of the gallery's backdrop (Textures/Cards/
-- Card_<key>.tga, tools/make_card_cutouts.py): the same size and layout as its
-- preview, transparent round the look, so the prompt over the world shows no
-- box behind it.
local function CardFile(key)
	local file = Looks.PreviewFile(key)
	return type(file) == "string" and (file:gsub("\\Previews\\Preview_([^\\]+)$", "\\Cards\\Card_%1")) or nil
end
Card.CardFile = CardFile

-- What a card's dressing was made from, so a repaint with nothing changed does
-- nothing: the look's picture, the size, the font and the words.
function Card.Signature(slot, key, w, h)
	local p = ns.db and ns.db.profile and ns.db.profile.prompt
	local file = CardFile(key) or CardFile(FALLBACK_LOOK)
	if SQUARE[key] then file = SQUARE[key].file .. tostring(Card.NeonText()) .. Card.WordsSide() end
	return table.concat({ tostring(key), tostring(file), w, h, tostring(p and p.font), tostring(slot.name),
		tostring(slot.row and slot.row.key), tostring(ns.LOCALE) }, ":")
end

-- The card for a look at a size (w x h, four to one): the look's picture, the
-- icon at the look's icon rectangle and the name and reason in the look's own
-- lines. A look with no picture wears framed's.
function Card.Dress(slot, key, w, h)
	if InCombatLockdown() then return end
	if Card.IsSquare(key) then return Card.DressFrame(slot, key, w, h) end
	-- Whatever a square look changed on the regions goes back.
	if slot.neonOn then Card.UndressFrame(slot) end
	local file, at, textAt = CardFile(key), Looks.PreviewIcon(key), Looks.PreviewText(key)
	slot.picture = "own"
	if not file then
		file, at, textAt = CardFile(FALLBACK_LOOK), Looks.PreviewIcon(FALLBACK_LOOK), Looks.PreviewText(FALLBACK_LOOK)
		slot.picture = "framed's"
	end
	slot.cardW, slot.cardH, slot.cardLook = w, h, key
	local words = Longest(slot)
	CardArt.Dress(slot.card, file, at, textAt, slot.iconFile, { name = slot.name, reason = words }, w, h)
	-- Over the flare and the hover, which are copies of the picture: it has a stand-in icon
	-- painted in it, and lit up over the spell's own it would show through.
	slot.card.icon:SetDrawLayer("OVERLAY", 3)
	slot.reasonText = words
	Tint(slot.card)
	slot.flare:SetTexture(file)
	slot.hover:SetTexture(file)
	local k = h / 50
	slot.keyText:ClearAllPoints()
	slot.keyText:SetPoint("BOTTOMRIGHT", slot.inner, "BOTTOMRIGHT", -4 * k, 3 * k)
	-- This is the one visible combat prompt: the whole panel is its click target,
	-- including the text and empty space, never only the spell icon.
	local button, cover = slot.button, slot.cover
	cover:ClearAllPoints()
	button:SetHitRectInsets(0, 0, 0, 0)
	cover:SetAllPoints(button)
end

-- A region over an icon look's picture: placed from the picture's opening, which is the icon's
-- square (side long, its top left at x, y on the anchor).
local function Over(region, anchor, inner, side, x, y)
	local whole = side / (inner.r - inner.l)
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", anchor, "TOPLEFT", (x or 0) - inner.l * whole, -(y or 0) + inner.t * whole)
	region:SetPoint("BOTTOMRIGHT", anchor, "TOPLEFT", (x or 0) + (1 - inner.l) * whole, -(y or 0) - (1 - inner.t) * whole)
end

-- An icon look's card: the spell's icon, the painted frame round it, the halo behind, and the
-- words (when asked for) on the side the player chose. The whole card is the click target.
-- Everything is a fraction of the card's own size (Card.Shape), so it follows it at any
-- size. Out of a fight only.
local HALO_ROUND = "Interface\\AddOns\\Manners\\Textures\\GlowRound"
local HALO_SQUARE = "Interface\\AddOns\\Manners\\Textures\\Glow"
function Card.DressFrame(slot, key, w, h)
	local sq = SQUARE[key]
	local file, inner, ink = sq.file, sq.inner, sq.ink
	slot.picture = "own"
	slot.neon = true
	slot.cardW, slot.cardH, slot.cardLook = w, h, key
	local words = Longest(slot)
	local shape = Card.Shape(key)
	local box = shape.words
	-- One unit of the shape, in points.
	local u = h / shape.h
	local side, x, y = shape.icon * u, shape.x * u, shape.y * u
	local at = { l = x / w, t = y / h, r = (x + side) / w, b = (y + side) / h, round = sq.round, mask = sq.at.mask }
	local textAt = nil
	if box then
		local shadow = { x = 0.02, y = -0.02, color = { 0, 0, 0, 1 } }
		textAt = {
			name = { l = box.l * u / w, t = box.t / shape.h, r = box.r * u / w, b = box.m / shape.h, h = box.side,
				v = "BOTTOM", size = 0.24 / shape.h, color = ink.name, shadow = shadow, flags = "OUTLINE" },
			reason = { l = box.l * u / w, t = box.m / shape.h, r = box.r * u / w, b = box.b / shape.h, h = box.side,
				v = "TOP", size = 0.18 / shape.h, color = ink.reason, shadow = shadow, flags = "OUTLINE" },
		}
	end
	-- Fresh: a card that wore no icon look, or another one (dim and still again).
	local fresh = not slot.neonOn or slot.sq ~= sq
	slot.sq = sq
	CardArt.Dress(slot.card, file, at, textAt, slot.iconFile, box and { name = slot.name, reason = words } or {}, w, h)
	local card = slot.card
	card.icon:SetDrawLayer("ARTWORK", 3)
	card.shot:SetBlendMode(sq.light and "ADD" or "BLEND")
	card.shot:SetDrawLayer("OVERLAY", 0)
	Over(card.shot, card.anchor, inner, side, x, y)
	slot.reasonText = box and words or nil
	Tint(slot.card)
	slot.neonOn = true
	slot.flare:SetTexture(file)
	slot.hover:SetTexture(file)
	Over(slot.hover, slot.inner, inner, side, x, y)
	Over(slot.flare, slot.inner, inner, side, x, y)
	-- The halo reaches past the frame by a share of the icon, the square one further: its
	-- light fades from the middle out.
	local halo, reach = slot.halo, (shape.box - shape.icon) / 2 * u + side * (sq.round and 0.34 or 0.6)
	halo:SetTexture(sq.round and HALO_ROUND or HALO_SQUARE)
	halo:ClearAllPoints()
	halo:SetPoint("TOPLEFT", slot.inner, "TOPLEFT", x - reach, -y + reach)
	halo:SetPoint("BOTTOMRIGHT", slot.inner, "TOPLEFT", x + side + reach, -y - side - reach)
	if sq.turn then
		slot.turn:SetDuration(sq.turn)
		slot.flareTurn:SetDuration(sq.turn)
	end
	local k = side / 50
	slot.keyText:ClearAllPoints()
	slot.keyText:SetPoint("BOTTOMRIGHT", slot.inner, "TOPLEFT", x + side - 4 * k, -y - side + 3 * k)
	local mark = slot.mark
	-- The PREVIEW tag on the icon, not at the card's far right (words beside the icon
	-- widen the card).
	slot.tag:ClearAllPoints()
	slot.tag:SetPoint("TOPRIGHT", mark, "TOPLEFT", x + side - 4 * k, -y - 3 * k)
	local button, cover = slot.button, slot.cover
	cover:ClearAllPoints()
	button:SetHitRectInsets(0, 0, 0, 0)
	cover:SetAllPoints(button)
	-- The frame dim and still until a pulse says otherwise.
	if fresh then
		Card.Still(slot)
		card.shot:SetAlpha(sq.light and sq.dim or 1)
	end
end

-- Everything of an icon look that moves, stopped where it rests.
function Card.Still(slot)
	slot.neonPulse:Stop()
	slot.breath:Stop()
	slot.pop:Stop()
	slot.spin:Stop()
	slot.flareSpin:Stop()
	slot.halo:Hide()
	slot.neonLevel = nil
end

-- A fight button's face in the move mode (Placement.lua): the look's picture cut round its icon, the square button's size, or a square look's frame round the square. Out of a fight only.
function Card.DressSquare(face, key, size)
	if InCombatLockdown() then return end
	local shot, icon = face.shot, face.icon
	-- The icon over the look's picture (its placeholder tile is opaque); a square look's frame over the icon.
	icon:SetDrawLayer("ARTWORK", 3)
	local sq = SQUARE[key]
	if sq then
		shot:SetDrawLayer("OVERLAY", 0)
		shot:SetTexture(sq.file)
		shot:SetBlendMode(sq.light and "ADD" or "BLEND")
		shot:SetTexCoord(0, 1, 0, 1)
		-- The whole frame inside the button's square, the icon in its opening.
		local side = size * sq.icon / sq.box
		local edge = (size - side) / 2
		Over(shot, face.frame, sq.inner, side, edge, edge)
		icon:ClearAllPoints()
		icon:SetPoint("TOPLEFT", face.frame, "TOPLEFT", edge, -edge)
		icon:SetPoint("BOTTOMRIGHT", face.frame, "BOTTOMRIGHT", -edge, edge)
		CardArt.ShapeIcon(face, sq.round and sq.at or nil)
		return
	end
	CardArt.ShapeIcon(face, nil)
	local file, at = CardFile(key), Looks.PreviewIcon(key)
	if not file then
		file, at = CardFile(FALLBACK_LOOK), Looks.PreviewIcon(FALLBACK_LOOK)
	end
	shot:SetDrawLayer("ARTWORK", 0)
	shot:SetBlendMode("BLEND")
	if at and file then
		shot:SetTexture(file)
		local pad = 0.15
		local u = pad / Card.RATIO
		shot:SetTexCoord(math.max(0, at.l - u), math.min(1, at.r + u), math.max(0, at.t - pad), math.min(1, at.b + pad))
		shot:ClearAllPoints()
		shot:SetAllPoints(face.frame)
		local inset = math.floor(size * pad / ((at.b - at.t) + 2 * pad) + 0.5)
		icon:ClearAllPoints()
		icon:SetPoint("TOPLEFT", face.frame, "TOPLEFT", inset, -inset)
		icon:SetPoint("BOTTOMRIGHT", face.frame, "BOTTOMRIGHT", -inset, inset)
	else
		shot:SetTexture(RING_SQUARE)
		shot:SetTexCoord(0, 1, 0, 1)
		shot:ClearAllPoints()
		shot:SetAllPoints(face.frame)
		icon:ClearAllPoints()
		icon:SetAllPoints(face.frame)
	end
end

-- The regions back as a look of the registry has them.
function Card.UndressFrame(slot)
	slot.neonOn, slot.neon, slot.sq = nil, nil, nil
	Card.Still(slot)
	local card = slot.card
	card.shot:SetBlendMode("BLEND")
	card.shot:SetDrawLayer("ARTWORK", 0)
	card.shot:SetAlpha(1)
	slot.hover:ClearAllPoints()
	slot.hover:SetAllPoints(slot.inner)
	slot.flare:ClearAllPoints()
	slot.flare:SetAllPoints(slot.inner)
	slot.tag:ClearAllPoints()
	slot.tag:SetPoint("TOPRIGHT", slot.mark, "TOPRIGHT", -4, -3)
end

---------------------------------------------------------------------------
-- what Lua may show in a fight
---------------------------------------------------------------------------

function Card.Tag(slot, on)
	slot.tag:SetShown(on and true or false)
end

-- An icon look's glow. A dark card is still; a lit one lands (once), its halo stands behind it
-- in the glow's colour and breathes with the alert, a light frame breathes with it, a solid
-- one's bright copy does, and a frame that turns turns. Calm effects, or the alert set to
-- quiet, keep everything steady. Regions, alpha and animations only.
local function PulseIcon(slot, on, level, steady)
	local frame, neon, sq = slot.card.shot, slot.neonPulse, slot.sq
	local flare, pulse, halo, breath = slot.flare, slot.pulse, slot.halo, slot.breath
	if not on then
		pulse:Stop()
		flare:Hide()
		Card.Still(slot)
		frame:SetAlpha(sq.light and sq.dim or 1)
		slot.neonLevel = "dark"
		return
	end
	local quiet = level == "none" or steady
	local now = level == "none" and "none" or steady and "steady" or level
	local colour, chosen = Card.Glow(slot)
	-- The round light is a ring, brightest right at the frame: laid softer than the square one.
	local k = sq.round and 0.55 or 1
	halo:SetVertexColor(colour[1] * k, colour[2] * k, colour[3] * k, 1)
	-- A bright copy of a frame in its own paint, unless the player chose the colour.
	if chosen then flare:SetVertexColor(colour[1], colour[2], colour[3], 1) else flare:SetVertexColor(1, 1, 1, 1) end
	if slot.neonLevel ~= now then
		local lands = not quiet and (slot.neonLevel == nil or slot.neonLevel == "dark")
		neon:Stop()
		breath:Stop()
		pulse:Stop()
		flare:Hide()
		-- The two turns start again together below.
		slot.spin:Stop()
		slot.flareSpin:Stop()
		frame:SetAlpha(1)
		halo:SetAlpha(quiet and (level == "none" and 0.35 or 0.7) or 1)
		if not quiet then
			local strong = level == "strong"
			local low, half = strong and sq.strongLow or sq.low, strong and sq.strongHalf or sq.half
			slot.neonFade:SetToAlpha(low)
			slot.neonFade:SetDuration(half)
			slot.breathFade:SetToAlpha(strong and 0.2 or 0.4)
			slot.breathFade:SetDuration(half)
			slot.pulseFade:SetFromAlpha(strong and 0.7 or 0.4)
			slot.pulseFade:SetToAlpha(0)
			slot.pulseFade:SetDuration(half)
			-- The flare's own ends are the bars': set again when one is next worn.
			slot.pulseLevel = nil
			if lands then slot.pop:Play() end
		end
		slot.neonLevel = now
	end
	halo:Show()
	if quiet then
		slot.spin:Stop()
		slot.flareSpin:Stop()
		return
	end
	if sq.light then
		if not neon:IsPlaying() then neon:Play() end
	else
		flare:Show()
		if not pulse:IsPlaying() then pulse:Play() end
	end
	if not breath:IsPlaying() then breath:Play() end
	if sq.turn and not slot.spin:IsPlaying() then
		slot.flareSpin:Stop()
		slot.spin:Play()
		if not sq.light then slot.flareSpin:Play() end
		-- The copy under the pointer has no turn of its own: not over a frame that turns.
		slot.hover:Hide()
	end
end

-- The flare's breath while a card is lit or left to the game; stopped and hidden
-- when it goes dark. Calm effects, or a quiet fight, keep the flare steady: nothing loops.
function Card.Pulse(slot, on)
	local flare, pulse = slot.flare, slot.pulse
	local m = ns.db and ns.db.profile and ns.db.profile.moments
	local level = type(m) == "table" and m.alert or "pulse"
	if slot.row and slot.row.alert == "strong" then level = "strong" end
	local lib = ns.Prompt and ns.Prompt.lib
	local steady = lib and lib.FullEffects and not lib.FullEffects()
	if slot.neon then return PulseIcon(slot, on, level, steady) end
	if not on or level == "none" then
		pulse:Stop()
		flare:Hide()
		slot.pulseLevel = "none"
		return
	end
	local colour, chosen = Card.Glow(slot)
	if chosen then flare:SetVertexColor(colour[1], colour[2], colour[3], 1) else flare:SetVertexColor(1, 1, 1, 1) end
	if steady then
		pulse:Stop()
		flare:SetAlpha(0.35)
		flare:Show()
		slot.pulseLevel = "steady"
		return
	end
	if slot.pulseLevel ~= level then
		pulse:Stop()
		local fade = slot.pulseFade
		if level == "strong" then
			fade:SetFromAlpha(0.95)
			fade:SetToAlpha(0.25)
			fade:SetDuration(0.25)
		else
			fade:SetFromAlpha(0.55)
			fade:SetToAlpha(0.12)
			fade:SetDuration(0.45)
		end
		slot.pulseLevel = level
	end
	flare:Show()
	if not pulse:IsPlaying() then pulse:Play() end
end
