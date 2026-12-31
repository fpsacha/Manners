-- Manners -- the card a fight action is drawn as (Modules/Combat/Moments.lua makes the
-- buttons and says when each is needed, Groups.lua where they stand): the spell's icon in a
-- plain gold edge, or in one of the painted icon frames, and one short white word under it
-- that says why. The icon is the name. While it is lit it stands still.
--
-- THE FRAMES (built by Moments.lua's Create, the regions here), over the secure
-- button, which has no region of its own and whose alpha is never written:
--   face   a plain gate, alpha 0 at rest, Lua's own. The peek is on it: the icon, faint,
--          under the pointer, where only the game knows whether the card is lit
--   inner  on face, over the peek. THE GAME may paint its alpha from a hidden value, so
--          the whole card is on it, edge, icon, word and the flash of a press: a card
--          the game lights looks like any other
--   mark   on face above inner, Lua's own: the ring that grows once round a card Lua
--          has just seen needed. An extra: nothing is told by it alone
--
-- WHAT LUA MAY DO IN A FIGHT: show and hide the peek, the flash and the word, colour the
-- edge, play the ring, write the word's text and set the alpha of face and inner.
-- Everything that changes a texture, a font or a point (Dress, SetIcon) is for out of a
-- fight, from Refresh and Row.Place.
--
-- The hidden-value rule: nothing here is ever handed a hidden value. The words come from
-- plain facts only; where only the game knows, they are the need's own ("Low health").

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local LSM = LibStub("LibSharedMedia-3.0")
local L = ns.L
local Looks = ns.Looks
local plain = ns.plain
local InCombatLockdown = _G.InCombatLockdown

local Card = {}
ns.MomentCard = Card

-- Outside the icon: the gold (4 at the usual 56, never under 3), then the black, on every
-- side. A card is as big as its icon and both (Cell), whichever frame it wears, so a frame
-- changes no place and no click.
function Card.Rim(size)
	local gold, black = math.max(3, math.floor(size / 14 + 0.5)), math.max(1, math.floor(size / 28 + 0.5))
	return gold + black, black
end
function Card.Cell(size) return size + 2 * Card.Rim(size) end
local GOLD, WHITE = { 1, 0.824, 0.243 }, { 1, 1, 1 }
-- How a spell's icon is cropped: its built-in border goes.
local CROP = 0.07
-- The word: this far under the card, this high for an icon of this size, and as wide as
-- one card may write before the next one's begins.
Card.WORD_GAP = 3
function Card.WordHeight(size) return math.floor(8 + size / 8 + 0.5) end
function Card.WordRoom(size) return size + 18 end

-- THE ICON FRAMES: painted, square or round, their pictures and measures those of
-- Looks/IconFrames.lua (Looks.ICON_FRAMES, made by tools/make_icon_frames.py; Neon's and
-- Halo's by their own tools). A frame of light is drawn over the icon with ADD blending,
-- where black adds nothing; a solid one as it is. `icon` and `box`: the icon and the whole
-- frame as shares of one height. A solid frame is drawn as wide as the room between two
-- cards, its icon as big as that leaves; a `bare` one (Neon, Halo) keeps the icon's whole
-- size and its light spills out round it.
local SQUARE = {}
Card.SQUARE = SQUARE
local SOLID_ICON, FRAME_FILL = 0.85, 0.94
for key, painted in pairs(Looks.ICON_FRAMES or {}) do
	local file, light, at = Looks.IconPicture(key)
	SQUARE[key] = { key = key, file = file, light = light, at = at, round = painted.round == true, bare = painted.bare == true,
		icon = painted.bare and 1 or SOLID_ICON,
		box = painted.bare and 1 or SOLID_ICON / (painted.hi - painted.lo) * FRAME_FILL }
end

function Card.IsFrame(key)
	return type(key) == "string" and SQUARE[key] ~= nil
end

---------------------------------------------------------------------------
-- the words
---------------------------------------------------------------------------

-- What kind of action a row is: its category, or for a row written by hand (MomentsData.lua:
-- the mage's, the spells that strip a buff) what its needs say. One reading for the box a
-- switch stands in (Options.lua, ActionGroup) and for the word on the card, so the two agree.
local KINDS = {}
for _, kind in ipairs({ "control", "racial", "other", "interrupt", "enemy_dispel", "strip", "self_heal", "party_heal",
	"target_heal", "target_freedom", "self_defense", "enemy_self_heal", "self_resource", "self_buff", "self_warning" }) do
	KINDS[kind] = true
end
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
-- Read once a row.
function Card.Kind(row)
	if row.key == "coldsnap" then return "self_defense" end
	if row.category and KINDS[row.category] then return row.category end
	if not row.kindRead then row.kindRead = KindByNeeds(row) end
	return row.kindRead
end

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

-- What is said of a card for your own buff while only the game knows whether it is on.
Card.CALM = L["Lights up when this buff of yours drops in a fight. While the buff is on, its icon stands dim in its place."]

-- The whole sentence, for the tooltip.
function Card.Reason(slot)
	local category = slot.row.category
	-- A racial's own need (MomentsData.lua, `says`).
	local says = slot.row.says
	if says == "cleanse" then return L["a poison, disease or bleed is on you"] end
	if says == "slowed" then return L["you are slowed or rooted"] end
	if says == "stunned" then return L["you are stunned"] end
	if says == "control" then return L["you have lost control"] end
	if category == "interrupt" or slot.row.key == "counterspell" then return L["your target is casting"] end
	if category == "enemy_dispel" or category == "strip" then return L["your target has a removable buff"] end
	if category == "target_heal" then return L["your friendly target is low on health"] end
	if category == "party_heal" then return L["someone in your group is low on health"] end
	if category == "target_freedom" then return L["your friendly target is slowed or rooted"] end
	if category == "self_heal" or category == "self_defense" or category == "enemy_self_heal" then
		return L["your health is low"]
	end
	if category == "self_resource" then return L["your resource is low"] end
	if category == "self_buff" then return L["your own buff is gone"] end
	if category == "self_warning" then return L["your %s is on"]:format(slot.watchName or "") end
	return ByNeed(slot)
end

-- The one word on the card: why it is lit, never what it does. `kind` is what the client
-- named a loss of control.
local POWERS = { [0] = L["Low mana"], [1] = L["Low rage"], [3] = L["Low energy"] }
local function Held(kind)
	if STUNS[kind] then return L["Stunned"] end
	if kind == "ROOT" then return L["Rooted"] end
	return L["No control"]
end
local function ShortByNeed(needs, row, kind)
	if needs.stuck then return Held(kind) end
	if needs.lowhealth then return L["Low health"] end
	if needs.lowmana or needs.itemready then return L["Low mana"] end
	if needs.lowpower then
		local power = type(_G.UnitPowerType) == "function" and plain(_G.UnitPowerType("player")) or nil
		return POWERS[power] or L["Low power"]
	end
	if needs.removable or needs.stealable then return L["Enemy buff"] end
	if needs.falling then return L["Falling"] end
	if needs.schoolhit then return row.school == 16 and L["Frost hits"] or L["Fire hits"] end
	return L["Needed"]
end
local SAYS = { cleanse = L["Debuff"], slowed = L["Slowed"], stunned = L["Stunned"], control = L["No control"] }
local SHORT = { interrupt = L["Casting"], enemy_dispel = L["Enemy buff"], strip = L["Enemy buff"], target_heal = L["Friend low"],
	party_heal = L["Friend low"], target_freedom = L["Friend stuck"], self_heal = L["Low health"],
	self_defense = L["Low health"], enemy_self_heal = L["Low health"], self_buff = L["Buff gone"], self_warning = L["Pack is on"] }
local function Short(row, needs, kind)
	if SAYS[row.says] then return SAYS[row.says] end
	if row.key == "counterspell" then return SHORT.interrupt end
	if SHORT[row.category] then return SHORT[row.category] end
	return ShortByNeed(needs, row, kind)
end
function Card.Word(slot) return Short(slot.row, slot.needs or {}, slot.lossKind) end

-- The word an action would light with, for the options page and for the order of a row.
function Card.WordOf(row)
	local needs = {}
	for _, need in ipairs(row.needs or {}) do needs[need] = true end
	return Short(row, needs, "STUN")
end

-- What an action waits for, as a tile of the options page says it. One that waits for a
-- share of something ends in the number, which the tile writes after it.
function Card.WhenOf(row)
	local needs, says = {}, row.says
	for _, need in ipairs(row.needs or {}) do needs[need] = true end
	if says == "cleanse" then return L["Debuff on you"] end
	if says == "slowed" then return L["Slowed or rooted"] end
	if says == "stunned" then return SAYS.stunned end
	if says == "control" then return SAYS.control end
	if needs.casting or needs.interruptible then return L["Target is casting"] end
	if needs.owngone then return L["Your buff is gone"] end
	if needs.packup then return SHORT.self_warning end
	if needs.removable or needs.stealable then return L["Target has a buff"] end
	-- Where the client names no loss of control, only a stun is told from the rest.
	if needs.stuck then return ns.caps.secretRestrictions == true and L["Stunned"] or L["Stunned or rooted"] end
	if needs.falling then return L["You are falling"] end
	if needs.schoolhit then return row.school == 16 and L["Frost hits you"] or L["Fire hits you"] end
	if needs.impaired then return SHORT.target_freedom end
	if needs.lowmana then return L["Mana below"] end
	if needs.lowpower then return L["Resource below"] end
	if needs.lowhealth then return L["Health below"] end
	if needs.friendlowhealth or needs.partylowhealth then return L["Friend below"] end
	return L["Needed"]
end

-- Every word a card may come to say in a fight: the widest decides the size of them all.
local function Variants(slot)
	local needs = slot.needs or {}
	if slot.row.says or SHORT[slot.row.category] then return { Card.Word(slot) } end
	if needs.stuck then return { Held("STUN"), Held("ROOT"), Held(nil) } end
	if needs.lowpower and not needs.lowmana then return { Card.Word(slot), POWERS[0], POWERS[1], POWERS[3] } end
	return { Card.Word(slot) }
end

-- The word written for what is true now. In a fight this is a SetText on a font string
-- and nothing else, and only when the word differs. `text`: another, in the move screen.
function Card.Write(slot, text)
	text = text or Card.Word(slot)
	if text ~= slot.wordText then
		slot.wordText = text
		slot.word:SetText(text)
	end
end

---------------------------------------------------------------------------
-- the picture: an icon in its edge or frame, on any plain frame
---------------------------------------------------------------------------

-- The regions of one card's picture on `owner` (a card's inner frame, a fight button's box
-- in the move mode, a tile of the options page).
function Card.Art(owner)
	local art = { owner = owner }
	art.black = owner:CreateTexture(nil, "BACKGROUND")
	art.black:SetColorTexture(0, 0, 0, 1)
	art.black:SetAllPoints(owner)
	art.gold = owner:CreateTexture(nil, "BORDER")
	art.icon = owner:CreateTexture(nil, "ARTWORK")
	art.icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
	art.shot = owner:CreateTexture(nil, "OVERLAY", nil, 0)
	art.shot:Hide()
	Card.Edge(art, GOLD)
	return art
end

function Card.Edge(art, colour)
	art.gold:SetColorTexture(colour[1], colour[2], colour[3], 1)
end

local function Shape(art, at)
	local icon, owner = art.icon, art.owner
	if at and at.round and at.mask and owner.CreateMaskTexture and icon.AddMaskTexture then
		if not art.mask then
			art.mask = owner:CreateMaskTexture()
			art.mask:SetTexture(at.mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
			art.mask:SetAllPoints(icon)
		end
		if not art.masked then
			icon:AddMaskTexture(art.mask)
			art.masked = true
		end
	elseif art.masked then
		icon:RemoveMaskTexture(art.mask)
		art.masked = false
	end
end

-- How big the icon is drawn, for a card made for icons of `size`.
function Card.IconSide(key, size)
	local sq = SQUARE[key]
	if not sq or sq.bare then return size end
	return math.min(size, math.floor((Card.Cell(size) + 8) * sq.icon / sq.box))
end

-- The picture for an icon of `size`, in this frame, on a square as big as its Cell; `room`,
-- the widest its painting may be (a frame of light spills a little past that). Out of a
-- fight only.
function Card.Picture(art, key, size, room)
	local sq = SQUARE[key]
	local icon, shot = art.icon, art.shot
	local _, black = Card.Rim(size)
	art.gold:ClearAllPoints()
	art.gold:SetPoint("TOPLEFT", art.owner, "TOPLEFT", black, -black)
	art.gold:SetPoint("BOTTOMRIGHT", art.owner, "BOTTOMRIGHT", -black, black)
	size = Card.IconSide(key, size)
	icon:ClearAllPoints()
	icon:SetPoint("CENTER", art.owner, "CENTER", 0, 0)
	icon:SetSize(size, size)
	art.black:SetShown(sq == nil)
	art.gold:SetShown(sq == nil)
	shot:SetShown(sq ~= nil)
	Shape(art, sq and sq.at)
	if sq then
		-- The painting's opening is the icon's square.
		local whole = size / (sq.at.r - sq.at.l)
		shot:SetTexture(sq.file)
		shot:SetBlendMode(sq.light and "ADD" or "BLEND")
		shot:ClearAllPoints()
		shot:SetPoint("CENTER", art.owner, "CENTER", 0, 0)
		local drawn = math.min(whole, room or whole)
		local cut = (1 - drawn / whole) / 2
		shot:SetTexCoord(cut, 1 - cut, cut, 1 - cut)
		shot:SetSize(drawn, drawn)
	end
end

---------------------------------------------------------------------------
-- a card of the row: regions on the frames Moments.lua made
---------------------------------------------------------------------------

local RING_FROM, RING_TO, RING_SECONDS = 68, 84, 0.35

function Card.Build(slot)
	local inner, mark = slot.inner, slot.mark
	slot.card = Card.Art(inner)
	slot.word = inner:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	slot.word:SetWordWrap(false)
	-- A press: the edge white and the icon washed, for a moment.
	slot.wash = inner:CreateTexture(nil, "OVERLAY", nil, 2)
	slot.wash:SetColorTexture(1, 1, 1, 0.3)
	slot.wash:SetAllPoints(slot.card.icon)
	slot.wash:Hide()
	-- Under the card: what a click here would cast.
	slot.peek = slot.face:CreateTexture(nil, "ARTWORK")
	slot.peek:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
	slot.peek:SetPoint("CENTER", slot.face, "CENTER", 0, 0)
	slot.peek:SetAlpha(0.45)
	slot.peek:Hide()
	-- One thin square of gold, growing and gone.
	local ring = CreateFrame("Frame", nil, mark)
	ring:SetAllPoints(mark)
	for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" },
		{ "TOPRIGHT", "BOTTOMRIGHT" } }) do
		local line = ring:CreateTexture(nil, "OVERLAY")
		line:SetPoint(side[1], ring, side[1], 0, 0)
		line:SetPoint(side[2], ring, side[2], 0, 0)
		line:SetSize(2, 2)
		line:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
	end
	ring:Hide()
	local grows = ring:CreateAnimationGroup()
	local scale, fade = grows:CreateAnimation("Scale"), grows:CreateAnimation("Alpha")
	if scale.SetScaleFrom then
		scale:SetScaleFrom(1, 1)
		scale:SetScaleTo(RING_TO / RING_FROM, RING_TO / RING_FROM)
	end
	scale:SetDuration(RING_SECONDS)
	fade:SetFromAlpha(1)
	fade:SetToAlpha(0)
	fade:SetDuration(RING_SECONDS)
	grows:SetScript("OnFinished", function() ring:Hide() end)
	slot.ring, slot.grows = ring, grows
end

-- A change of the spell's icon (a gem).
function Card.SetIcon(slot, file)
	slot.iconFile = file
	slot.card.icon:SetTexture(file)
	slot.peek:SetTexture(file)
end

local function Measure(text)
	local measure = text.GetUnboundedStringWidth or text.GetStringWidth
	local w = measure and plain(measure(text))
	if type(w) == "number" and w == w then return w end
	return #tostring(text:GetText() or "") * 6
end

local function SetFace(text, path, size)
	if not text:SetFont(path, size, "OUTLINE") or not text:GetFont() then
		text:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
	end
end

-- A word on its side of a card's picture (`owner`).
function Card.HangWord(word, owner, side)
	word:ClearAllPoints()
	if side == "under" then
		word:SetPoint("TOP", owner, "BOTTOM", 0, -Card.WORD_GAP)
	elseif side == "left" then
		word:SetPoint("RIGHT", owner, "LEFT", -Card.WORD_GAP, 0)
	else
		word:SetPoint("LEFT", owner, "RIGHT", Card.WORD_GAP, 0)
	end
	word:SetJustifyH(side == "under" and "CENTER" or side == "left" and "RIGHT" or "LEFT")
	word:SetTextColor(1, 1, 1)
end

-- The player's own font, by name, for whoever dresses a card anew when it changes.
function Card.Font()
	local p = ns.db and ns.db.profile and ns.db.profile.prompt
	return tostring(p and p.font)
end

-- A word in the player's own font, for an icon of `size`, in `room` points: a little
-- smaller where the widest it may say (`texts`) would run into the next card's; what is
-- still too long the client cuts. Answers how wide that is.
function Card.FitWord(word, size, room, texts)
	local p = ns.db and ns.db.profile and ns.db.profile.prompt
	local path, high = p and LSM:Fetch("font", p.font) or STANDARD_TEXT_FONT, Card.WordHeight(size)
	local least, wide = math.max(8, high - 3), 0
	while true do
		SetFace(word, path, high)
		local widest = 0
		for _, text in ipairs(texts) do
			word:SetText(text)
			widest = math.max(widest, Measure(word))
		end
		wide = math.min(widest, room)
		if widest <= room or high <= least then break end
		high = high - 1
	end
	word:SetWidth(room)
	return wide
end

-- A card's word on its side of it.
local function PlaceWord(slot, size, side, room)
	local word = slot.word
	slot.worded, slot.wordWide = side ~= nil, 0
	word:SetShown(side ~= nil)
	if not side then return end
	Card.HangWord(word, slot.inner, slot.tiled and "under" or side)
	if slot.tiled then
		-- On the card, where the game's tile covers it with the rest.
		room = size + 4
		word:ClearAllPoints()
		word:SetPoint("BOTTOM", slot.inner, "BOTTOM", 0, (Card.Rim(size)))
	end
	slot.wordRoom = room
	slot.wordWide = Card.FitWord(word, size, room, Variants(slot))
	slot.wordText = nil
	Card.Write(slot)
end

-- The card for icons of `size` in this frame, its word on `side` ("under", "left",
-- "right", nil for none) in `room` points. Out of a fight only, and only when something of
-- it changed.
function Card.Dress(slot, key, size, side, room)
	if InCombatLockdown() then return end
	room = room or Card.WordRoom(size)
	local sig = table.concat({ key, size, tostring(side), room, Card.Font(), slot.row.key, tostring(slot.tiled), tostring(slot.boxed) }, ":")
	if sig == slot.dressed then return end
	slot.dressed = sig
	-- As far as a card reaches before the next one, which is what a calm tile may cover.
	local whole = SQUARE[key] and Card.Cell(size) + 8 or Card.Cell(size)
	Card.Picture(slot.card, key, size, slot.tiled and whole or nil)
	local icon = Card.IconSide(key, size)
	slot.peek:SetSize(icon, icon)
	PlaceWord(slot, size, side, room)
	if not ns.OwnTile.Fit(slot, key, size, whole, slot.wordWide, Card.WordHeight(size)) then slot.dressed = nil end
	if not ns.NeedBox.Fit(slot, key, size, side) then slot.dressed = nil end
	Card.Rest(slot)
end

---------------------------------------------------------------------------
-- what Lua may show in a fight
---------------------------------------------------------------------------

-- As a lit card stands: gold, its word under it, no flash.
function Card.Rest(slot)
	Card.Edge(slot.card, GOLD)
	slot.wash:Hide()
	slot.word:SetShown(slot.worded == true)
end

-- Pressed: white for a moment, the word gone at once. Moments.lua says when each is back.
function Card.Press(slot)
	Card.Edge(slot.card, WHITE)
	slot.wash:Show()
	slot.word:Hide()
end
function Card.Pressed(slot)
	Card.Edge(slot.card, GOLD)
	slot.wash:Hide()
end

-- A card at rest in the move mode: where it will be, and not lit.
function Card.Calm(slot)
	Card.Rest(slot)
	Card.Edge(slot.card, { 0, 0, 0 })
end

-- The ring once round a card just seen needed. With Animations on Calm there is none.
function Card.Ring(slot)
	local lib = ns.Prompt and ns.Prompt.lib
	if not (lib and lib.FullEffects and lib.FullEffects()) then return end
	slot.grows:Stop()
	slot.ring:Show()
	slot.grows:Play()
end
