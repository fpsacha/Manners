-- Manners -- options window: what its plates, lines, cloth and small signs are laid from.
-- The files are Textures/Menu (tools/make_menu_textures.py), two texels to a unit; the
-- colours are the theme's (Widgets.lua), and .agents/context/DESIGN.md says what each is for.
-- Plain textures all: a nine-slice is nine of them, hung on the frame's corners, so it goes
-- with the frame's size by itself.

local _, ns = ...
local W = ns.WindowWidgets
local T = W.Theme

local ART = "Interface\\AddOns\\Manners\\Textures\\Menu\\"
W.ART = ART

-- A file of Textures/Menu, tinted where `c` is given.
function W.Picture(parent, layer, sub, file, c, alpha, blend)
	local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub)
	t:SetTexture(ART .. file)
	if c or alpha then
		c = c or T.white
		t:SetVertexColor(c[1], c[2], c[3], alpha or c[4] or 1)
	end
	if blend then t:SetBlendMode(blend) end
	return t
end

-- One that repeats: how many units of the screen its period takes each way (nil: it does not
-- repeat that way), and W.Tile to say how large the frame it fills is now.
function W.Tiling(parent, layer, sub, file, across, down, c, alpha)
	local t = W.Picture(parent, layer, sub, file, c, alpha)
	t:SetTexture(ART .. file, across and "REPEAT" or "CLAMP", down and "REPEAT" or "CLAMP")
	t.across, t.down = across, down
	return t
end

function W.Tile(t, width, height, from)
	from = from or 0
	t:SetTexCoord(from, t.across and from + width / t.across or 1, 0, t.down and height / t.down or 1)
end

---------------------------------------------------------------------------
-- nine-slices
---------------------------------------------------------------------------

local SLICE = {}
SLICE.__index = SLICE

-- A square file round `f` whose corners keep their shape at any size. `corner`: how many units
-- a corner is, two texels each; `out`: how far outside the frame it stands, `down`: how much
-- lower; `on`: the frame that draws it, where that is not the one it stands round.
function W.Slice(f, layer, sub, file, corner, out, down, blend, on)
	local s = setmetatable({ file = file, shown = true }, SLICE)
	local share = corner * 2 / 64
	local cuts = { 0, share, 1 - share, 1 }
	out, down = out or 0, down or 0
	for i = 1, 9 do
		local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
		local t = W.Picture(on or f, layer, sub, file, nil, nil, blend)
		t:SetTexCoord(cuts[col + 1], cuts[col + 2], cuts[row + 1], cuts[row + 2])
		local top, foot = out - down, -out - down
		t:SetPoint("TOPLEFT", f, (row == 2 and "BOTTOM" or "TOP") .. (col == 2 and "RIGHT" or "LEFT"),
			col == 0 and -out or col == 1 and corner - out or out - corner,
			row == 0 and top or row == 1 and top - corner or foot + corner)
		t:SetPoint("BOTTOMRIGHT", f, (row == 0 and "TOP" or "BOTTOM") .. (col == 0 and "LEFT" or "RIGHT"),
			col == 0 and corner - out or col == 1 and out - corner or out,
			row == 0 and top - corner or row == 1 and foot + corner or foot)
		s[i] = t
	end
	return s
end

function SLICE:Tint(c, alpha)
	self.tint = c
	for i = 1, 9 do self[i]:SetVertexColor(c[1], c[2], c[3], alpha or c[4] or 1) end
end

-- Another file of the same shape in its place.
function SLICE:Wear(file)
	if self.file == file then return end
	self.file = file
	for i = 1, 9 do self[i]:SetTexture(ART .. file) end
end

function SLICE:SetShown(on)
	self.shown = on and true or false
	for i = 1, 9 do self[i]:SetShown(self.shown) end
end
function SLICE:Show() self:SetShown(true) end
function SLICE:Hide() self:SetShown(false) end
function SLICE:IsShown() return self.shown end

-- The plates share one shape, corners of 7: Button, Gold, Field, Panel, Pill, Fill and Line.
local CORNER = 7
function W.Plate(f, file, layer, sub) return W.Slice(f, layer or "BACKGROUND", sub or 1, file, CORNER) end

-- What lies over the page: a plate with a soft shadow under it.
function W.Lifted(f, file)
	local shadow = W.Slice(f, "BACKGROUND", -7, "Shadow", 14, 9, 5)
	shadow:Tint(T.black, 0.7)
	return W.Plate(f, file or "Panel", "BACKGROUND", -6), shadow
end

-- A light tint of a plate's own shape, only under the pointer.
function W.HoverPlate(f, alpha)
	local s = W.Slice(f, "HIGHLIGHT", 0, "Fill", CORNER, nil, nil, "ADD")
	s:Tint(T.white, alpha or 0.07)
	return s
end

-- The gamepad's line round what it stands on: ivory, two outside, never gold.
function W.FocusLine(f)
	local s = W.Slice(f, "OVERLAY", 7, "Focus", CORNER + 1, 3)
	s:Tint(T.ink)
	return s
end

---------------------------------------------------------------------------
-- icons
---------------------------------------------------------------------------

-- An icon of the game's (DESIGN.md): its own border cut off, its corners round, on a dark plate
-- with a thin line three units out all round, which comes and goes with it. For a texture
-- wherever it is hung; answers the plate. (One mask a texture: the client takes three.)
local OUT = 3
function W.Framed(icon)
	local parent = icon:GetParent()
	local plate = W.Picture(parent, "ARTWORK", -1, "IconPlate")
	plate:SetPoint("TOPLEFT", icon, "TOPLEFT", -OUT, OUT)
	plate:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", OUT, -OUT)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	local mask = parent.CreateMaskTexture and parent:CreateMaskTexture()
	if mask and icon.AddMaskTexture then
		mask:SetTexture(ART .. "IconMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetAllPoints(icon)
		icon:AddMaskTexture(mask)
	end
	icon.plate = plate
	local setShown = icon.SetShown
	function icon:SetShown(on)
		setShown(self, on)
		plate:SetShown(on)
	end
	function icon:Show() self:SetShown(true) end
	function icon:Hide() self:SetShown(false) end
	plate:SetShown(icon:IsShown())
	return plate
end

-- Between a name and the line under it, wherever two stand together.
W.UNDER = 3

---------------------------------------------------------------------------
-- small signs, stitches
---------------------------------------------------------------------------

local CELLS = { caret = 0, right = 1, arrow = 2, tick = 3, cross = 4, lens = 5, grip = 6, down = 7 }

-- A sign of Glyphs, white and tinted: "caret" points down and opens a list, "right" a row
-- that is shut or leads on, "arrow" from one to the other, "down" down the page.
function W.Glyph(parent, name, size, c, layer, sub)
	local t = W.Picture(parent, layer or "ARTWORK", sub, "Glyphs", c or T.gold)
	t:SetSize(size or 16, size or 16)
	W.SetGlyph(t, name)
	return t
end

function W.SetGlyph(t, name)
	local cell = CELLS[name]
	t.glyph = name
	t:SetTexCoord(cell / 8, (cell + 1) / 8, 0, 1)
end

-- A line of stitches, 4 high and hung by the caller; W.Tile lays it at its length. Only ever
-- on cloth.
function W.Stitches(parent, layer, sub)
	local t = W.Tiling(parent, layer, sub, "Stitch", 16, nil, T.white, 0.72)
	t:SetHeight(4)
	return t
end

-- Stitches all round a piece of cloth, `inset` units in from its edge.
function W.StitchRound(f, inset)
	local round = { over = W.Stitches(f, "BORDER", 2), under = W.Stitches(f, "BORDER", 2) }
	for i, side in ipairs({ "left", "right" }) do
		local t = W.Tiling(f, "BORDER", 2, "StitchUp", nil, 16, T.white, 0.72)
		t:SetWidth(4)
		t:SetPoint(i == 1 and "TOPLEFT" or "TOPRIGHT", f, i == 1 and "TOPLEFT" or "TOPRIGHT", i == 1 and inset or -inset, -inset)
		round[side] = t
	end
	round.over:SetPoint("TOPLEFT", f, "TOPLEFT", inset, -inset)
	round.under:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", inset, inset)
	-- A whole number of stitches each way, so that no corner has half a one.
	function round:Lay(w, h)
		w, h = math.max(1, w - 2 * inset), math.max(1, h - 2 * inset)
		for _, t in ipairs({ self.over, self.under }) do
			t:SetWidth(w)
			t:SetTexCoord(0, math.max(1, math.floor(w / 16 + 0.5)), 0, 1)
		end
		for _, t in ipairs({ self.left, self.right }) do
			t:SetHeight(h)
			t:SetTexCoord(0, 1, 0, math.max(1, math.floor(h / 16 + 0.5)))
		end
	end
	function round:SetShown(on)
		for _, t in ipairs({ self.over, self.under, self.left, self.right }) do t:SetShown(on) end
	end
	return round
end

---------------------------------------------------------------------------
-- motion
---------------------------------------------------------------------------

-- All of it: a switch slides (Widgets.lua), a ribbon and a new page's rows come from clear, a
-- favour returned takes its colour, the newest candle breathes and the character bows
-- (WidgetsFigure.lua). The client's own animations: nothing here runs a frame of Lua.

-- Whether less of it was asked for (*Animations*, *Calm*, which the move screen follows too):
-- then no bow, no breath, and nothing travels.
function W.Calm()
	return ns.db ~= nil and ns.db.profile.prompt.effects == "calm"
end

-- From `from` (clear) to what it is, once. `most` is the alpha it has at rest, 1 where none is given.
function W.FadeIn(region, seconds, from, most)
	local group = region.fadeIn
	if not group then
		group = region:CreateAnimationGroup()
		group.step = group:CreateAnimation("Alpha")
		region.fadeIn = group
	end
	group:Stop()
	group.step:SetFromAlpha(from or 0)
	group.step:SetToAlpha(most or 1)
	group.step:SetDuration(seconds)
	group:Play()
end

-- Up and down between two alphas, `seconds` for both; or no longer.
function W.Breathe(region, on, low, high, seconds)
	local group = region.breath
	on = on == true and not W.Calm()
	if not group then
		if not on then return end
		group = region:CreateAnimationGroup()
		group:SetLooping("BOUNCE")
		local step = group:CreateAnimation("Alpha")
		step:SetFromAlpha(low)
		step:SetToAlpha(high)
		step:SetDuration(seconds / 2)
		if step.SetSmoothing then step:SetSmoothing("IN_OUT") end
		region.breath = group
	end
	if on == (group.on == true) then return end
	group.on = on
	if on then group:Play() else group:Stop() end
end

---------------------------------------------------------------------------
-- a card's ground
---------------------------------------------------------------------------

-- Chosen or on, a card is cloth with stitches inside its edge and a shadow; else a plate, a
-- little lighter under the pointer. `W.CardGround(card)` hangs both on it, `Dress` says which,
-- and `Stretch` lays the cloth at a size, `x` along the row and `inset` for the stitches.
local Ground = {}
local ROUNDS = { TL = "TOPLEFT", TR = "TOPRIGHT", BL = "BOTTOMLEFT", BR = "BOTTOMRIGHT" }

function Ground:Dress(on)
	self.on = on == true
	for _, part in ipairs({ self.cloth, self.clothRight, self.sheen, self.sheenRight, self.stitches, self.shadow }) do part:SetShown(self.on) end
	self.plate:SetShown(not self.on)
end

function Ground:Stretch(x, w, h)
	-- Its own stretch of the cloth, as deep as the head's.
	local from, half = 0.09 + x / 1024, w / 2048
	self.cloth:SetTexCoord(from, from + half, 0, h / 375)
	self.clothRight:SetTexCoord(from + half, from + 2 * half, 0, h / 375)
	self.stitches:Lay(w, h)
end

function W.CardGround(card, inset)
	for name, method in pairs(Ground) do card[name] = method end
	card.shadow = W.Slice(card, "BACKGROUND", -7, "Shadow", 14, 9, 5)
	card.shadow:Tint(T.black, 0.55)
	-- Its corners are as round as the plate's of a card that is off: a mask for each, and the
	-- cloth in two halves, since the client takes three masks on a texture.
	local masks = {}
	for corner, point in pairs(ROUNDS) do
		local mask = card.CreateMaskTexture and card:CreateMaskTexture()
		if mask then
			mask:SetTexture(ART .. "Round" .. corner, "CLAMPTOWHITE", "CLAMPTOWHITE")
			mask:SetSize(8, 8)
			mask:SetPoint(point, card, point, 0, 0)
			masks[corner] = mask
		end
	end
	local function Half(t, right)
		t:SetPoint("TOPLEFT", card, right and "TOP" or "TOPLEFT", 0, 0)
		t:SetPoint("BOTTOMRIGHT", card, right and "BOTTOMRIGHT" or "BOTTOM", 0, 0)
		for _, corner in ipairs(right and { "TR", "BR" } or { "TL", "BL" }) do
			if masks[corner] and t.AddMaskTexture then t:AddMaskTexture(masks[corner]) end
		end
		return t
	end
	local function Sheen(right)
		local t = Half(card:CreateTexture(nil, "BACKGROUND", nil, 2), right)
		W.Gradient(t, "VERTICAL", { 0, 0, 0, 0.24 }, { 1, 0.843, 0.667, 0.09 })
		return t
	end
	card.cloth = Half(W.Tiling(card, "BACKGROUND", 1, "Cloth", 1024, nil), false)
	card.clothRight = Half(W.Tiling(card, "BACKGROUND", 1, "Cloth", 1024, nil), true)
	card.sheen, card.sheenRight = Sheen(false), Sheen(true)
	card.stitches = W.StitchRound(card, inset or 5)
	card.plate = W.Plate(card, "Panel")
	W.HoverPlate(card)
end

---------------------------------------------------------------------------
-- candles
---------------------------------------------------------------------------

-- A candle on its foot, lit or not: the kindnesses of a rank, and, never lit, what stands where
-- there is nothing to show yet. Place it by the middle of its foot. `newest`: the larger flame.
local WAX, WAX_OFF = { { 0.804, 0.725, 0.588 }, { 0.953, 0.902, 0.796 } }, { { 0.263, 0.200, 0.184 }, { 0.353, 0.278, 0.259 } }
local FOOT_LIT, FOOT_OFF, WICK = { 0.580, 0.412, 0.247 }, { 0.231, 0.173, 0.165 }, { 0.361, 0.290, 0.267 }
local GLOW = { 1, 0.690, 0.322 }

function W.Candle(parent)
	local c = { parent = parent }
	c.glow = W.Picture(parent, "BACKGROUND", 2, "Glow", GLOW, 0.36, "ADD")
	c.left, c.right = W.Solid(parent, "BORDER", 1), W.Solid(parent, "BORDER", 1)
	c.foot, c.wick = W.Solid(parent, "BORDER", 2), W.Solid(parent, "BORDER", 1, WICK)
	c.flame = W.Picture(parent, "ARTWORK", 1, "Flame")
	-- `x`, `y`: the middle of its foot's lower edge from the parent's top left; `w` the wax's
	-- width, `h` its height.
	function c:Lay(x, y, w, h, lit, newest)
		self.lit = lit == true
		local wax = lit and WAX or WAX_OFF
		local top = y - 4 - h
		local function Put(t, dx, dy, tw, th)
			t:ClearAllPoints()
			t:SetPoint("TOPLEFT", self.parent, "TOPLEFT", x + dx, -dy)
			t:SetSize(tw, th)
		end
		Put(self.left, -w / 2, top, w / 2, h)
		Put(self.right, 0, top, w / 2, h)
		W.Gradient(self.left, "HORIZONTAL", wax[1], wax[2])
		W.Gradient(self.right, "HORIZONTAL", wax[2], wax[1])
		Put(self.foot, -w * 0.92, y - 4, w * 1.84, 4)
		W.Colour(self.foot, lit and FOOT_LIT or FOOT_OFF)
		local fw, fh = newest and w or w * 0.66, newest and w * 2.08 or w * 1.4
		Put(self.flame, -fw / 2, top - fh + 1, fw, fh)
		Put(self.wick, -0.8, top - 5, 1.6, 5)
		local g = newest and w * 4.6 or w * 2.9
		Put(self.glow, -g / 2, top - fh * 0.45 - g / 2, g, g)
		self.glow:SetAlpha(newest and 0.62 or 0.36)
		self:SetShown(true)
	end
	-- The newest one lit of a rank breathes, for as long as it is shown.
	function c:Breathe(on) W.Breathe(self.glow, on and self.lit, 0.45, 0.62, 4) end
	function c:SetShown(on)
		if not on then self:Breathe(false) end
		for _, t in ipairs({ self.left, self.right, self.foot }) do t:SetShown(on) end
		self.flame:SetShown(on and self.lit)
		self.glow:SetShown(on and self.lit)
		self.wick:SetShown(on and not self.lit)
	end
	return c
end

-- Where a list has nothing to show yet: one candle not lit, 60 high, and under it a sentence
-- that says what will come here, both in the middle of the room there is. `lit`: where nothing
-- to show is good news.
function W.EmptyPlace(parent)
	local e = { candle = W.Candle(parent), says = W.Wrapping(W.Text(parent, T.fonts.label, T.hint)) }
	e.says:SetJustifyH("CENTER")
	function e:Lay(width, high, words, lit)
		self.says:SetText(words)
		self.says:SetWidth(math.min(W.NOTE_W, width - 40))
		local top = math.max(4, math.floor((high - 60 - 14 - W.TextHeight(self.says)) / 2))
		self.candle:Lay(math.floor(width / 2), top + 60, 14, lit and 27 or 51, lit == true, lit == true)
		self.says:ClearAllPoints()
		self.says:SetPoint("TOP", parent, "TOPLEFT", width / 2, -(top + 74))
		self.says:Show()
	end
	function e:Hide()
		self.candle:SetShown(false)
		self.says:Hide()
	end
	e:Hide()
	return e
end

---------------------------------------------------------------------------
-- a name in its class's colour
---------------------------------------------------------------------------

local function Linear(v) return v <= 0.03928 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
local function Light(r, g, b) return 0.2126 * Linear(r) + 0.7152 * Linear(g) + 0.0722 * Linear(b) end

-- The contrast of two colours, 1 to 21.
function W.Contrast(a, b)
	local x, y = Light(a[1], a[2], a[3]), Light(b[1], b[2], b[3])
	if x < y then x, y = y, x end
	return (x + 0.05) / (y + 0.05)
end

-- A class's colour for its people's names on `ground` (the page where none is given), lifted
-- toward white until it can be read there: 4.5 to 1. Answers r, g, b.
function W.ClassInk(class, ground)
	local c = type(class) == "string" and _G.RAID_CLASS_COLORS and _G.RAID_CLASS_COLORS[class]
	if not (c and type(c.r) == "number") then return T.ink[1], T.ink[2], T.ink[3] end
	ground = ground or T.panel
	local out = { c.r, c.g, c.b }
	for step = 1, 20 do
		if W.Contrast(out, ground) >= 4.5 then break end
		local by = step / 20
		out = { c.r + (1 - c.r) * by, c.g + (1 - c.g) * by, c.b + (1 - c.b) * by }
	end
	return out[1], out[2], out[3]
end
