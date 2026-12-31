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
-- lower.
function W.Slice(f, layer, sub, file, corner, out, down, blend)
	local s = setmetatable({ file = file, shown = true }, SLICE)
	local share = corner * 2 / 64
	local cuts = { 0, share, 1 - share, 1 }
	out, down = out or 0, down or 0
	for i = 1, 9 do
		local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
		local t = W.Picture(f, layer, sub, file, nil, nil, blend)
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
	if not c then return T.ink[1], T.ink[2], T.ink[3] end
	ground = ground or T.panel
	local out = { c.r, c.g, c.b }
	for step = 1, 20 do
		if W.Contrast(out, ground) >= 4.5 then break end
		local by = step / 20
		out = { c.r + (1 - c.r) * by, c.g + (1 - c.g) * by, c.b + (1 - c.b) * by }
	end
	return out[1], out[2], out[3]
end
