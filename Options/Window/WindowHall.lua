-- Manners -- options window: the hall itself: the timber under the page and the rail, the
-- cloth over the page with its hem, the banner with the mark, the ribbon of the open page and
-- the line round it all. Drawn once and laid again when the window's size or the head's height
-- changes (UI.LayHall); nothing here reads a setting. The measures of the whole window are here
-- too (UI.Measures), in the two sets DESIGN.md gives and no value between them.

local _, ns = ...
local UI = ns.WindowUI
local W = ns.WindowWidgets
local T = W.Theme

---------------------------------------------------------------------------
-- the two sets of measures
---------------------------------------------------------------------------

local SHORT = {
	rail = 208, head = 102, jumps = 34, foot = 42, x = 24, right = 26, top = 14,
	row = 36, rowMost = 40, fold = 54, foldMost = 60, foldIcon = 38, headLine = 38,
	title = 36, titleY = 17, line = 17.5, columns = 28,
	banner = 134, mark = 60, markY = 10, name = 27, nameY = 75, search = 146, searchH = 30, nav = 180,
	icon = 36, kid = 24, footRow = 32, footIcon = 27, view = 32,
	-- Home's cloth (WindowHome.lua): how deep it is, and a new player's; the prompt; who comes
	-- next, beside it; the buttons under it; the character at the page's right end.
	hero = { head = 262, first = 262, bar = { 3, 98, 392, 80 }, next = { 418, 92, 38, 30 }, buttons = 200, button = 32,
		figure = { 250, 20, 46 } },
	-- The prompt's cloth (WidgetsStage.lua): how deep it is over the links, the band its sample
	-- stands in, the buttons under it, how much larger than the prompt the sample is.
	studio = { head = 228, y = 82, band = 88, buttons = 178, zoom = 1.1 },
	-- The rows of Kindness, lately: how many, how high each, the face, the icons, the words.
	kind = { count = 3, row = 72, face = 48, icon = 38, words = 184, arrow = 48, says = false },
	candles = 82, goal = 64,
	-- The Fight page: the small screen's share of the width and how high it is, the panel beside
	-- it (its heading, its rows, the air over its buttons and the main one's height where it
	-- stands by itself), the letters of a card's word; and the icon of a card to pick.
	stage = { share = 0.596, gap = 28, high = 266, headY = 17, rowsY = 34, row = 35, air = 8, word = 15, tile = 38 },
}
local TALL = {
	rail = 214, head = 114, jumps = 43, foot = 45, x = 30, right = 32, top = 26,
	row = 46, rowMost = 54, fold = 68, foldMost = 87, foldIcon = 46, headLine = 34,
	title = 41, titleY = 21, line = 18, columns = 40,
	banner = 168, mark = 77, markY = 14, name = 31, nameY = 102, search = 182, searchH = 32, nav = 226,
	icon = 46, kid = 28, footRow = 46, footIcon = 30, view = 39,
	hero = { head = 379, first = 343, bar = { 3, 134, 464, 95 }, next = { 505, 128, 36, 28 }, buttons = 264, button = 36,
		figure = { 361, 27, 45 } },
	studio = { head = 336, y = 98, band = 160, buttons = 272, zoom = 2 },
	kind = { count = 5, row = 62, face = 54, icon = 41, words = 227, arrow = 43, says = true },
	candles = 138, goal = 71,
	stage = { share = 0.667, gap = 32, high = 394, headY = 12, rowsY = 27, row = 47, air = 21, main = 39, word = 16, tile = 48 },
}
-- The page's widest: past it the cloth and the hem go on, and the page does not.
UI.PAGE_MOST = 1160
-- The outer line's own width, which nothing stands under.
local EDGE = 4

function UI.Measures()
	return UI.HEIGHT >= 860 and UI.WIDTH >= 1200 and TALL or SHORT
end

-- The width of the page's rows.
function UI.PageWidth()
	local m = UI.Measures()
	return math.min(UI.PAGE_MOST, UI.WIDTH - m.rail - m.x - m.right)
end

---------------------------------------------------------------------------
-- pieces
---------------------------------------------------------------------------

local hall = { round = {} }
UI.hall = hall

local PAGE = { { 0.169, 0.118, 0.129 }, { 0.141, 0.102, 0.114 }, { 0.102, 0.071, 0.078 }, { 0.106, 0.075, 0.082 } }
local RAIL = { { 0.125, 0.082, 0.102 }, { 0.075, 0.051, 0.059 }, { 0.071, 0.047, 0.055 } }
local FOOT = { { 0.098, 0.067, 0.075 }, { 0.071, 0.047, 0.055 } }
local LAMP, WARM = { 1, 0.541, 0.290 }, { 1, 0.627, 0.294 }
local HEM = { 0.353, 0.122, 0.188 }
local DUSK = { 0.063, 0.012, 0.031 }

local function With(c, a) return { c[1], c[2], c[3], a } end

-- One colour falling into another down a frame. The client's vertical runs from the foot up.
local function Falls(parent, sub, from, to, layer)
	local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
	W.Gradient(t, "VERTICAL", to, from)
	return t
end

-- `t` at x, y from its frame's top left, w by h.
local function Put(t, x, y, w, h)
	t:ClearAllPoints()
	t:SetPoint("TOPLEFT", t:GetParent(), "TOPLEFT", x, -y)
	t:SetSize(math.max(1, w), math.max(1, h))
end

-- A round light round cx, cy, rx and ry out, cut at the edges of a frame w by h.
local function Light(t, cx, cy, rx, ry, w, h)
	local l, r = math.max(0, cx - rx), math.min(w, cx + rx)
	local top, foot = math.max(0, cy - ry), math.min(h, cy + ry)
	Put(t, l, top, r - l, foot - top)
	t:SetTexCoord((l - cx + rx) / (2 * rx), (r - cx + rx) / (2 * rx), (top - cy + ry) / (2 * ry), (foot - cy + ry) / (2 * ry))
end

-- A piece of the cloth, from `from` units along it, as deep as `deep` units of it fill.
local function Cloth(parent, layer, sub) return W.Tiling(parent, layer, sub, "Cloth", 1024, nil) end
local function Hang(t, from, w, h, deep)
	t:SetTexCoord(from / 1024, (from + w) / 1024, 0, h / deep)
end

-- What stands in a corner of the window is cut by it: a texture has a mask for each corner it
-- reaches, white beyond its own square.
local function Cut(t, ...)
	if not t.AddMaskTexture then return end
	for _, corner in ipairs({ ... }) do
		local mask = hall.masks[corner]
		if mask then t:AddMaskTexture(mask) end
	end
end
UI.CutCorner = Cut

-- The four masks of a window's hollowed corners.
local CORNERS = { TL = "TOPLEFT", TR = "TOPRIGHT", BL = "BOTTOMLEFT", BR = "BOTTOMRIGHT" }

function UI.CornerMasks(f)
	local masks = {}
	for corner, point in pairs(CORNERS) do
		local mask = f.CreateMaskTexture and f:CreateMaskTexture()
		if mask then
			mask:SetTexture(W.ART .. "Corner" .. corner, "CLAMPTOWHITE", "CLAMPTOWHITE")
			mask:SetSize(16, 16)
			mask:SetPoint(point, f, point, 0, 0)
			masks[corner] = mask
		end
	end
	return masks
end

-- The cloth that hangs over a page, on a frame of its own, with its hem; and the same laid at a
-- size, `lamp` a second light on it (its middle, and how far out). The first setup's window has
-- one too (FirstSetup.lua).
local HEM_H = 11
function UI.BuildCloth(c)
	c.ground = Cloth(c, "BACKGROUND", 1)
	c.damask = W.Tiling(c, "BACKGROUND", 2, "Damask", 64, 64, T.white, 0.055)
	c.lamp = W.Picture(c, "BACKGROUND", 3, "Glow", LAMP, 0.17, "ADD")
	-- A second light, behind whoever stands before it (UI.heroLamp).
	c.lampRight = W.Picture(c, "BACKGROUND", 3, "Glow", LAMP, 0.30, "ADD")
	c.dusk = c:CreateTexture(nil, "BACKGROUND", nil, 4)
	W.Gradient(c.dusk, "VERTICAL", With(DUSK, 0.50), With(DUSK, 0))
	-- Its hem: a fold of itself, stitched.
	c.hem = W.Solid(c, "BORDER", 1, HEM)
	c.hemLight = c:CreateTexture(nil, "BORDER", nil, 2)
	W.Gradient(c.hemLight, "VERTICAL", With(T.black, 0.12), { 1, 0.886, 0.745, 0.16 })
	c.hemLine = W.Solid(c, "BORDER", 3, With(T.black, 0.35))
	c.stitches = W.Stitches(c, "BORDER", 4)
end

function UI.LayCloth(c, wide, head, lamp)
	c:SetSize(wide, head)
	Put(c.ground, 0, 0, wide, head)
	Hang(c.ground, 0, wide, head, head)
	Put(c.damask, 0, 0, wide, head - HEM_H)
	W.Tile(c.damask, wide, head - HEM_H, 0.36)
	Light(c.lamp, 152, 5, 384, 210, wide, head - HEM_H)
	c.lampRight:SetShown(lamp ~= nil)
	if lamp then Light(c.lampRight, lamp[1], lamp[2], lamp[3], lamp[4], wide, head - HEM_H) end
	Put(c.dusk, 0, math.floor(head * 0.3), wide, head - HEM_H - math.floor(head * 0.3))
	Put(c.hem, 0, head - HEM_H, wide - EDGE, HEM_H)
	Put(c.hemLight, 0, head - HEM_H, wide - EDGE, HEM_H)
	Put(c.hemLine, 0, head - HEM_H - 1, wide - EDGE, 1)
	Put(c.stitches, 0, head - HEM_H + 4, wide - EDGE, 4)
	W.Tile(c.stitches, wide - EDGE, 4)
end

-- A small window's ground, the foot's with it, and the line round it, all cut at its corners.
-- The client takes three masks on a texture and throws at a fourth, so the ground is two halves,
-- each cut by its own two corners. Answers `Lay(w, h)`, which lays the grain at a size, and the
-- cut, which its own cloth ("TL", "TR") and foot ("BL", "BR") take.
function UI.WindowGround(f)
	local masks = UI.CornerMasks(f)
	local function Trim(t, ...)
		for _, corner in ipairs({ ... }) do
			if masks[corner] and t.AddMaskTexture then t:AddMaskTexture(masks[corner]) end
		end
	end
	local grains = {}
	for i = 1, 2 do
		local ground = Falls(f, -8, PAGE[1], PAGE[3])
		grains[i] = W.Tiling(f, "BACKGROUND", -7, "Grain", 128, 128, T.white, 0.5)
		for _, t in ipairs({ ground, grains[i] }) do
			t:SetPoint("TOPLEFT", f, i == 1 and "TOPLEFT" or "TOP", 0, 0)
			t:SetPoint("BOTTOMRIGHT", f, i == 1 and "BOTTOM" or "BOTTOMRIGHT", 0, 0)
			if i == 1 then Trim(t, "TL", "BL") else Trim(t, "TR", "BR") end
		end
	end
	local edge = CreateFrame("Frame", nil, f)
	edge:SetAllPoints(f)
	edge:SetFrameLevel(f:GetFrameLevel() + 38)
	edge:EnableMouse(false)
	edge.line = W.Slice(edge, "OVERLAY", 1, "Edge", 16)
	return function(w, h)
		for i, t in ipairs(grains) do W.Tile(t, w / 2, h, (i - 1) * w / 256) end
	end, Trim
end

function UI.WindowFoot(foot, trim)
	local t = Falls(foot, -2, FOOT[1], FOOT[2])
	t:SetAllPoints(foot)
	trim(t, "BL", "BR")
	local dark, light = W.Solid(foot, "BORDER", 1, T.black), W.Solid(foot, "BORDER", 1, With(T.rule, 0.13))
	for i, line in ipairs({ dark, light }) do
		line:SetHeight(1)
		line:SetPoint("TOPLEFT", foot, "TOPLEFT", 0, 1 - i)
		line:SetPoint("TOPRIGHT", foot, "TOPRIGHT", -EDGE, 1 - i)
	end
end

---------------------------------------------------------------------------
-- built once
---------------------------------------------------------------------------

function UI.BuildHall(f)
	hall.masks = UI.CornerMasks(f)
	-- The page: three lengths of one fall of light, and a grain over them.
	hall.page = { Falls(f, -8, PAGE[1], PAGE[2]), Falls(f, -8, PAGE[2], PAGE[3]), Falls(f, -8, PAGE[3], PAGE[4]) }
	Cut(hall.page[1], "TR")
	Cut(hall.page[3], "BR")
	hall.pageGrain = W.Tiling(f, "BACKGROUND", -7, "Grain", 128, 128, T.white, 0.5)
	Cut(hall.pageGrain, "TR", "BR")
	-- The rail beside it, darker, with its shadow on the page.
	hall.rail = { Falls(f, -6, RAIL[1], RAIL[2]), Falls(f, -6, RAIL[2], RAIL[3]) }
	Cut(hall.rail[1], "TL")
	Cut(hall.rail[2], "BL")
	hall.railGrain = W.Tiling(f, "BACKGROUND", -5, "Grain", 128, 128, T.white, 0.5)
	Cut(hall.railGrain, "TL", "BL")
	hall.railLine = W.Solid(f, "BACKGROUND", -4, With(T.rule, 0.13))
	hall.railShade = f:CreateTexture(nil, "BACKGROUND", nil, -4)
	W.Gradient(hall.railShade, "HORIZONTAL", With(T.black, 0.42), With(T.black, 0))
	-- The hem's shadow, on the page.
	hall.fall = W.Picture(f, "BACKGROUND", -3, "Fall", T.black, 0.62)

	-- The cloth over the page.
	local c = CreateFrame("Frame", nil, f)
	hall.cloth = c
	c:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	UI.BuildCloth(c)
	for _, t in ipairs({ c.ground, c.damask }) do Cut(t, "TR") end

	-- The banner that hangs over the rail, over everything beside it.
	local b = CreateFrame("Frame", nil, f)
	hall.banner = b
	b:SetFrameLevel(f:GetFrameLevel() + 12)
	b.shadow = W.Slice(b, "BACKGROUND", -8, "Shadow", 14, 9, 5)
	b.shadow:Tint(T.black, 0.6)
	b.upper, b.foot = Cloth(b, "BACKGROUND", 1), Cloth(b, "BACKGROUND", 1)
	b.shade = b:CreateTexture(nil, "BACKGROUND", nil, 2)
	W.Gradient(b.shade, "VERTICAL", With(T.black, 0.16), { 1, 0.902, 0.784, 0.04 })
	b.lamp = W.Picture(b, "BACKGROUND", 3, "Glow", WARM, 0.22, "ADD")
	b.foot:SetVertexColor(0.84, 0.84, 0.84, 1)
	-- Its foot is cut to a swallow tail by a mask exactly as large as it.
	local tail = b.CreateMaskTexture and b:CreateMaskTexture()
	if tail then
		tail:SetTexture(W.ART .. "BannerMask")
		tail:SetAllPoints(b.foot)
		b.foot:AddMaskTexture(tail)
	end
	b.sides = {}
	for i = 1, 2 do
		b.sides[i] = W.Tiling(b, "BORDER", 1, "StitchUp", nil, 16, T.white, 0.72)
		b.sides[i]:SetWidth(4)
	end
	b.tail = W.Picture(b, "BORDER", 1, "BannerStitch", T.white, 0.72)
	b.ring = b:CreateTexture(nil, "ARTWORK", nil, 1)
	b.ring:SetVertexColor(T.gold[1] * 0.72, T.gold[2] * 0.62, T.gold[3] * 0.62, 1)
	b.mark = W.Picture(b, "ARTWORK", 2, "Mark")
	b.mark:SetPoint("CENTER", b.ring, "CENTER", 0, 0)
	b.name = W.Text(b, T.fonts.large, T.onCloth, "ARTWORK")
	b.name:SetJustifyH("CENTER")
	b.name:SetWordWrap(false)
	-- The addon's name, which is not translated.
	b.name:SetText("Manners")
	for _, moves in ipairs({ b, c }) do UI.Drags(moves) end

	-- The line round the window, over all of it, taking no click.
	local e = CreateFrame("Frame", nil, f)
	hall.edge = e
	e:SetAllPoints(f)
	e:SetFrameLevel(f:GetFrameLevel() + 38)
	e:EnableMouse(false)
	e.line = W.Slice(e, "OVERLAY", 1, "Edge", 16)
end

-- A part of the frame the window is moved by.
function UI.Drags(frame)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function() UI.frame:StartMoving() end)
	frame:SetScript("OnDragStop", UI.Guarded(function() UI.Dropped() end))
end

-- The foot's ground, on the foot's own frame.
function UI.FootGround(foot)
	UI.WindowFoot(foot, function(t) Cut(t, "BR") end)
end

---------------------------------------------------------------------------
-- laid at a size
---------------------------------------------------------------------------

local function LayBanner(m)
	local b = hall.banner
	local w, h = m.rail - 28, m.banner
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", UI.frame, "TOPLEFT", 14, 0)
	b:SetSize(w, h)
	Put(b.upper, 0, 0, w, h - 32)
	Hang(b.upper, 223, w, h - 32, 268)
	Put(b.foot, 0, h - 32, w, 32)
	b.foot:SetTexCoord(223 / 1024, (223 + w) / 1024, (h - 32) / 268, h / 268)
	Put(b.shade, 0, 0, w, h - 32)
	Light(b.lamp, w / 2, h * 0.34, 107, h * 0.66 - 32, w, h - 32)
	for i, side in ipairs(b.sides) do
		Put(side, i == 1 and 6 or w - 10, 0, 4, h - 9)
		W.Tile(side, 4, h - 9)
	end
	Put(b.tail, 0, h - 32, w, 32)
	Put(b.ring, (w - m.mark - 4) / 2, m.markY - 2, m.mark + 4, m.mark + 4)
	W.SetDisc(b.ring, m.mark + 4)
	b.mark:SetSize(m.mark, m.mark)
	b.name:SetFont(T.display, m.name, "")
	W.Shadowed(b.name)
	b.name:ClearAllPoints()
	b.name:SetPoint("TOP", b, "TOP", 0, -m.nameY)
end

function UI.LayHall()
	local m, w, h = UI.Measures(), UI.WIDTH, UI.HEIGHT
	local head, wide = UI.HEADER, w - m.rail
	local upper = 232
	local lower = math.max(upper + 10, math.floor(h * 0.62))
	Put(hall.page[1], m.rail, 0, wide, upper)
	Put(hall.page[2], m.rail, upper, wide, lower - upper)
	Put(hall.page[3], m.rail, lower, wide, h - lower)
	Put(hall.pageGrain, m.rail, 0, wide, h)
	W.Tile(hall.pageGrain, wide, h)
	Put(hall.rail[1], 0, 0, m.rail, math.floor(h * 0.7))
	Put(hall.rail[2], 0, math.floor(h * 0.7), m.rail, h - math.floor(h * 0.7))
	Put(hall.railGrain, 0, 0, m.rail, h)
	W.Tile(hall.railGrain, m.rail, h)
	Put(hall.railLine, m.rail - 1, 0, 1, h - EDGE)
	Put(hall.railShade, m.rail, head, 16, h - head - EDGE)
	Put(hall.fall, m.rail, head, wide - EDGE, 27)

	UI.LayCloth(hall.cloth, wide, head, UI.heroLamp)
	LayBanner(m)
end

---------------------------------------------------------------------------
-- the ribbon behind the open page's row in the rail
---------------------------------------------------------------------------

-- Cloth from the window's edge to a notched end, with a line of stitches along both sides.
function UI.Ribbon(parent)
	local r = CreateFrame("Frame", nil, parent)
	r.body, r.tip = Cloth(r, "BACKGROUND", 1), Cloth(r, "BACKGROUND", 1)
	r.shade = r:CreateTexture(nil, "BACKGROUND", nil, 2)
	W.Gradient(r.shade, "HORIZONTAL", { 1, 0.784, 0.549, 0.16 }, With(T.black, 0.10))
	local notch = r.CreateMaskTexture and r:CreateMaskTexture()
	if notch then
		notch:SetTexture(W.ART .. "RibbonMask")
		notch:SetAllPoints(r.tip)
		r.tip:AddMaskTexture(notch)
	end
	r.over, r.under = W.Stitches(r, "BORDER", 1), W.Stitches(r, "BORDER", 1)
	function r:Lay(w, h)
		self:SetSize(w, h)
		local tip = 30
		Put(self.body, 0, 0, w - tip, h)
		Hang(self.body, 107, w - tip, h, 179)
		Put(self.tip, w - tip, 0, tip, h)
		self.tip:SetTexCoord((107 + w - tip) / 1024, (107 + w) / 1024, 0, h / 179)
		Put(self.shade, 0, 0, w - tip, h)
		for i, line in ipairs({ self.over, self.under }) do
			Put(line, EDGE, i == 1 and (h < 60 and 1 or 3) or h - (h < 60 and 5 or 7), w - 22, 4)
			W.Tile(line, w - 22, 4)
		end
	end
	return r
end
