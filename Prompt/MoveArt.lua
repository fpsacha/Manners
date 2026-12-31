-- Manners -- what the move screen draws round the pieces (Move.lua says what is held,
-- chosen and pointed at): the game dark but for one light, which lies on what will move;
-- a shadow under every piece; white outlines with their corners; the tag, the empty
-- places, where a card will land, the guide lines with how far it is, and one number.
--
-- How any of it looks is Mover.STYLE (MoveStyle.lua). One light, never two: something
-- chosen keeps it, and what is only pointed at then has a thin line and nothing to grab.
-- All of it on plain frames, out of a fight only.

local _, ns = ...
local L = ns.L
local Mover = assert(ns.Mover, "Move.lua loads first")
local S = assert(Mover.STYLE, "MoveStyle.lua loads first")
local Lay, Plain, Picture, Slice = Mover.Lay, Mover.Plain, Mover.Picture, Mover.Slice

local OUT = Mover.OUT
-- How long the dark takes to come, and a size told by the wheel stays.
local FADE, NOTE = 0.15, 0.8
-- The line's texture reaches this far outside the box it is drawn round.
local ROUND = 4
-- From a card to its tag, and to the tag of one that is chosen, clear of its corners.
local TAG_GAP, TAG_FAR, TAG_PAD = 5, 13, 11
-- The frames' levels: the glass, the outlines, what is held (Placement.lua), what lies over
-- it, the toolbar (MoveTools.lua), the bar (MoveBar.lua) and what is said by the hand.
Mover.LEVEL = { glass = 1, art = 20, held = 100, over = 130, tools = 180, bar = 200, say = 220 }

local dim, glass, art, over, under
local outlines, holes, landings, patches, shadows, slabs = {}, {}, {}, {}, {}, {}
local light, tag, number, line, guides
local dimTo = 0
local note
-- Where the light lies: { x, y, half its width, half its height }.
local lit
-- What was dimmed itself: things of the core and the modules.
local faded = {}
-- The game's action buttons that are on the screen (Bars).
local bars

---------------------------------------------------------------------------
-- the dark and its one light
---------------------------------------------------------------------------

local function BuildDark()
	dim = CreateFrame("Frame", "MannersMoveDim", UIParent)
	dim:SetAllPoints(UIParent)
	dim:SetFrameStrata("FULLSCREEN")
	dim:EnableMouse(false)
	light = { hole = Picture(dim, "BACKGROUND", 0, "Light", S.dark), pool = Picture(dim, "BACKGROUND", 2, "Pool", S.pool, nil, "ADD"), rects = {} }
	-- Not pulled to whole pixels either, or there is a seam between them and the light.
	for i = 1, 4 do light.rects[i] = Mover.Unsnapped(Mover.Solid(dim, "BACKGROUND", S.dark, S.dark[4])) end
	local v = Picture(dim, "BACKGROUND", 1, "Vignette", S.vignette)
	v:SetAllPoints(dim)
	dim:SetAlpha(0)
	under = Plain(dim, 2)
	under:SetAllPoints(dim)
end

-- The light on the box { left, right, bottom, top }, and four rectangles of the same dark
-- round it, edge to edge, to the ends of the screen. Without a box it stays where it was.
local function PaintLight(b)
	local sw, sh = Mover.Screen()
	if not sw then return end
	if b then
		local function Round(v) return math.floor(v + 0.5) end
		lit = { Round((b[1] + b[2]) / 2), Round((b[3] + b[4]) / 2), Round(math.max(S.lightLeast[1], (b[2] - b[1]) / 2 + S.lightReach[1])),
			Round(math.max(S.lightLeast[2], (b[4] - b[3]) / 2 + S.lightReach[2])) }
	end
	lit = lit or { 0, 0, S.lightLeast[1], S.lightLeast[2] }
	local x, y, rx, ry = lit[1], lit[2], lit[3], lit[4]
	local function Put(t, l, r, low, top)
		t:SetShown(r > l and top > low)
		t:ClearAllPoints()
		t:SetPoint("CENTER", dim, "CENTER", (l + r) / 2, (low + top) / 2)
		t:SetSize(math.max(0.1, r - l), math.max(0.1, top - low))
	end
	Put(light.hole, x - rx, x + rx, y - ry, y + ry)
	Put(light.pool, x - rx * S.poolShare, x + rx * S.poolShare, y - ry * S.poolShare, y + ry * S.poolShare)
	Put(light.rects[1], -sw / 2, sw / 2, y + ry, sh / 2)
	Put(light.rects[2], -sw / 2, sw / 2, -sh / 2, y - ry)
	local low, top = math.max(-sh / 2, y - ry), math.min(sh / 2, y + ry)
	Put(light.rects[3], -sw / 2, x - rx, low, top)
	Put(light.rects[4], x + rx, sw / 2, low, top)
end

local function Fade(self, elapsed)
	local a = self:GetAlpha()
	local by = (elapsed or 0) / FADE
	a = a < dimTo and math.min(dimTo, a + by) or math.max(dimTo, a - by)
	self:SetAlpha(a)
	if a == dimTo then
		self:SetScript("OnUpdate", nil)
		if a == 0 then self:Hide() end
	end
end
local function DimTo(to)
	if dimTo == to then return end
	dimTo = to
	if to > 0 then dim:Show() end
	dim:SetScript("OnUpdate", Fade)
end

---------------------------------------------------------------------------
-- the frames
---------------------------------------------------------------------------

local POINTS = { { -1, 1, "TOPLEFT", -ROUND, ROUND }, { 1, 1, "TOPRIGHT", ROUND, ROUND }, { -1, -1, "BOTTOMLEFT", -ROUND, -ROUND }, { 1, -1, "BOTTOMRIGHT", ROUND, -ROUND } }

-- An outline is laid on the middle of its white line.
local function Outline(n)
	local o = outlines[n]
	if o then return o end
	o = Plain(art, Mover.LEVEL.art + n)
	-- What fills it and glows round it lies under the cards, or it would wash them out.
	o.back = Plain(under, 1)
	local function Ring(f, layer, file) return Slice(f, layer, 1, file, 28 / 64, 14) end
	o.shadow, o.glow = Mover.Shadow(o, "BACKGROUND", -8), Slice(o.back, "BACKGROUND", 0, "Shadow", 28 / 64, 28, "ADD")
	o.shadow:Tint(S.black, S.shadowHeld[3])
	o.glow:Tint(S.glow)
	o.fill, o.halo, o.line = Ring(o.back, "BACKGROUND", "Fill"), Ring(o, "BORDER", "Halo"), Ring(o, "ARTWORK", "Line")
	o.halo:Tint(S.black, S.halo)
	-- A held card's own edge.
	o.edges = {}
	for i = 1, 8 do o.edges[i] = Mover.Solid(o, "ARTWORK", i > 4 and S.black or S.white, 1, i > 4 and 0 or 1) end
	o.corners = {}
	for i, at in ipairs(POINTS) do
		local c = { dark = Picture(o, "ARTWORK", 1, "Corners", S.black, S.halo), white = Picture(o, "ARTWORK", 2, "Corners", S.white) }
		for _, t in pairs(c) do
			t:SetSize(32, 32)
			t:SetPoint(at[3], o, at[3], at[4], at[5])
		end
		o.corners[i] = c
	end
	o.right, o.bottom = Picture(o, "ARTWORK", 3, "Handle", S.white), Picture(o, "ARTWORK", 3, "Handle", S.white)
	o.right:SetPoint("CENTER", o, "RIGHT", 0, 0)
	o.bottom:SetPoint("CENTER", o, "BOTTOM", 0, 0)
	-- A quarter turn.
	o.bottom:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
	outlines[n] = o
	return o
end

-- Four edges inside `f`, `thick`, `out` outside it.
local function Edges(f, from, list, thick, out)
	for i = 1, 4 do
		local t, side = list[from + i], i > 2
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", f, i == 2 and "BOTTOMLEFT" or i == 4 and "TOPRIGHT" or "TOPLEFT", i == 4 and out - thick or -out, i == 2 and thick - out or out)
		t:SetPoint("BOTTOMRIGHT", f, i == 1 and "TOPRIGHT" or i == 3 and "BOTTOMLEFT" or "BOTTOMRIGHT", side and i == 3 and thick - out or out, i == 1 and out - thick or -out)
	end
end

local function Square(list, n, parent, level, dress)
	local s = list[n]
	if not s then
		s = Plain(parent, level)
		dress(s)
		list[n] = s
	end
	return s
end
local function Framed(s, c, a, thick, out)
	s.edges = {}
	for i = 1, 4 do s.edges[i] = Mover.Solid(s, "BORDER", c, a) end
	Edges(s, 0, s.edges, thick, out)
end
local function Hole(s)
	s.fill = Mover.Solid(s, "BACKGROUND", S.hole, S.hole[4])
	s.fill:SetAllPoints(s)
	-- Sunk: the dark is deeper under its upper edge.
	s.deep = Picture(s, "BACKGROUND", 1, "Shadow", S.black, 0.5)
	s.deep:SetTexCoord(0.2, 0.8, 0.5, 1)
	s.deep:SetPoint("TOPLEFT", s, "TOPLEFT", 0, 0)
	s.deep:SetPoint("BOTTOMRIGHT", s, "TOPRIGHT", 0, -12)
	Framed(s, S.white, S.holeEdge, 1, 0)
end
local function Landing(s)
	s.icon = s:CreateTexture(nil, "BACKGROUND", nil, 0)
	s.icon:SetPoint("TOPLEFT", s, "TOPLEFT", 2, -2)
	s.icon:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", -2, 2)
	s.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	s.icon:SetAlpha(S.landingIcon)
	s.fill = Mover.Solid(s, "BACKGROUND", S.white, S.landing, 1)
	s.fill:SetAllPoints(s)
	Framed(s, S.white, 1, 2, 1)
end
local function Patch(s)
	s.fill = Mover.Solid(s, "OVERLAY", S.red, S.patch)
	s.fill:SetAllPoints(s)
end
-- `each`: more of one box: a landing place's picture.
local function Squares(list, boxes, parent, level, dress, each)
	for i, b in ipairs(boxes) do
		local s = Square(list, i, parent, level, dress)
		Lay(s, b)
		if each then each(s, b) end
	end
	for i = #boxes + 1, #list do list[i]:Hide() end
end

local function Plated(level, kind, high, style)
	local f = Plain(glass, level)
	f.plate = Mover.Plate(f, kind, true)
	f.text = Mover.Text(f, style)
	f.text:SetPoint("CENTER", f, "CENTER", 0, 0)
	f.high = high
	function f:Wide(w)
		if self.wide == w then return end
		self.wide = w
		self.plate:Fit(w, high)
	end
	f:Hide()
	return f
end

local function Build()
	BuildDark()
	-- Over everything: a click on the game behind neither turns the camera nor targets.
	glass = CreateFrame("Frame", "MannersMoveGlass", UIParent)
	glass:SetAllPoints(UIParent)
	glass:SetFrameStrata("TOOLTIP")
	glass:SetFrameLevel(Mover.LEVEL.glass)
	glass:EnableMouse(true)
	glass:EnableMouseWheel(true)
	glass:SetScript("OnMouseDown", function(_, button) ns.Guard("move screen", Mover.Down, button) end)
	glass:SetScript("OnMouseUp", function(_, button) ns.Guard("move screen", Mover.Up, button) end)
	glass:SetScript("OnMouseWheel", function(_, delta) ns.Guard("move screen", Mover.Wheel, delta) end)
	glass:SetScript("OnUpdate", function(_, elapsed) ns.Guard("move screen", Mover.Tick, elapsed) end)
	glass:Hide()
	art = Plain(glass, Mover.LEVEL.art)
	art:SetAllPoints(glass)
	over = Plain(glass, Mover.LEVEL.over)
	over:SetAllPoints(glass)
	guides = {}
	for i = 1, 2 do
		local g = Plain(glass, Mover.LEVEL.over + 1)
		g:SetAllPoints(glass)
		g.dark, g.line = Mover.Solid(g, "BORDER", S.black, 0.4), Mover.Solid(g, "ARTWORK", S.gold)
		g.ends = { Mover.Solid(g, "ARTWORK", S.gold), Mover.Solid(g, "ARTWORK", S.gold) }
		g.chip = Plated(Mover.LEVEL.over + 2, "chip", 20, S.chipText)
		g:Hide()
		guides[i] = g
	end
	tag = Plated(Mover.LEVEL.art + 30, "raised", S.tagHigh, S.tag)
	tag.text:SetText(L["Only this"])
	number = Plain(glass, Mover.LEVEL.say)
	number.text = Mover.Text(number, { S.hand[1], S.hand[2], "OUTLINE" })
	number.text:SetPoint("CENTER", number, "CENTER", 0, 0)
	number:Hide()
	line = Mover.Panel(Mover.LEVEL.say, S.sayHigh, false)
	line.text = Mover.Text(line, S.say)
	line.text:SetPoint("CENTER", line, "CENTER", 0, 0)
end

function Mover.ShowArt(on)
	if not dim then
		if not on then return end
		Build()
	end
	note, bars, lit = nil, nil, nil
	if on then
		glass:Show()
	else
		glass:Hide()
		line:Hide()
		Mover.Tip(nil)
		Mover.HideBar()
		if Mover.HideTools then Mover.HideTools() end
		for t in pairs(faded) do t.fade(1) end
		faded = {}
	end
	DimTo(on and 1 or 0)
end
function Mover.Glass() return glass end
function Mover.Dim() return dim end

---------------------------------------------------------------------------
-- the tag
---------------------------------------------------------------------------

-- The tag of a card whose middle is x, y: where its word was, growing away from it, in a row
-- both ways.
function Mover.TagAt(x, y, cell, side, far)
	if not tag then return nil end
	local w, half, gap, high = Mover.Wide(tag.text) + 2 * TAG_PAD, cell / 2, far and TAG_FAR or TAG_GAP, S.tagHigh
	if side == "left" then return { x - half - gap - w, x - half - gap, y - high / 2, y + high / 2 } end
	if side == "right" then return { x + half + gap, x + half + gap + w, y - high / 2, y + high / 2 } end
	if side == "over" then return { x - w / 2, x + w / 2, y + half + gap, y + half + gap + high } end
	return { x - w / 2, x + w / 2, y - half - gap - high, y - half - gap }
end
function Mover.TagBox(key)
	local card = Mover.Cards() and Mover.Cards().Card(key)
	if not card then return nil end
	local mine = Mover.Chosen()
	return Mover.TagAt(card.x, card.y, card.cell, card.side, mine ~= nil and mine.key == key)
end

---------------------------------------------------------------------------
-- overlaps
---------------------------------------------------------------------------

-- The game's own action buttons, by the names every client gives them (Blizzard's
-- Blizzard_ActionBar/Shared/ActionButtonUtil.lua and ActionBar.lua, the same on all five
-- branches of its UI source, WoW Forever 1.60.1.71619, read 30 December 2026).
local BARS = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarLeftButton", "MultiBarRightButton",
	"MultiBar5Button", "MultiBar6Button", "MultiBar7Button", "StanceButton", "PetActionButton" }

-- Where those on the screen are, read once each time the move screen opens.
local function Bars()
	if bars then return bars end
	bars = {}
	local sw, sh = Mover.Screen()
	local us = UIParent:GetEffectiveScale()
	for _, name in ipairs(sw and BARS or {}) do
		for i = 1, 12 do
			local b = _G[name .. i]
			if type(b) == "table" and b.IsVisible and ns.plain(b:IsVisible()) == true then
				local l, r, bottom, top = ns.plain(b:GetLeft()), ns.plain(b:GetRight()), ns.plain(b:GetBottom()), ns.plain(b:GetTop())
				local s = ns.plain(b:GetEffectiveScale())
				if type(l) == "number" and type(r) == "number" and type(bottom) == "number" and type(top) == "number" and type(s) == "number" then
					local k = s / us
					bars[#bars + 1] = { l * k - sw / 2, r * k - sw / 2, bottom * k - sh / 2, top * k - sh / 2 }
				end
			end
		end
	end
	return bars
end

-- What two boxes share, nil for nothing.
local function Shared(a, b)
	local l, r, low, top = math.max(a[1], b[1]), math.min(a[2], b[2]), math.max(a[3], b[3]), math.min(a[4], b[4])
	return r - l > 0.5 and top - low > 0.5 and { l, r, low, top } or nil
end

-- Whether a cell of the piece that takes a click is over one of them.
local function OnBar(p, patches)
	local on = false
	for _, b in ipairs(Bars()) do
		for _, c in ipairs(p.cells) do
			local patch = c.clicks and Shared(Mover.CellBox(c), b)
			if patch then on, patches[#patches + 1] = true, patch end
		end
	end
	return on
end

-- The pieces that take a click this one takes too, whether it covers an action button, and
-- every patch they share.
function Mover.Clash(p)
	local out, patches = {}, {}
	for _, q in ipairs(Mover.Pieces()) do
		if q.id ~= p.id and not (p.group and q.group == p.group) then
			local on = false
			for _, a in ipairs(p.cells) do
				for _, b in ipairs(q.cells) do
					local patch = a.clicks and b.clicks and Shared(Mover.CellBox(a), Mover.CellBox(b))
					if patch then on, patches[#patches + 1] = true, patch end
				end
			end
			if on then out[#out + 1] = q end
		end
	end
	return out, OnBar(p, patches), patches
end

---------------------------------------------------------------------------
-- painting
---------------------------------------------------------------------------

local function Moved(b, dx, dy) return { b[1] + dx, b[2] + dx, b[3] + dy, b[4] + dy } end

-- `o`: { box (its white line), red, thin (only pointed at), grips, sides, grip and side (the
-- one pointed at or held), fill, glow, held (a deep shadow), tight (a held card's own edge) }.
local function PaintOutline(n, o)
	local f, b = Outline(n), o.box
	Lay(f, b)
	local w, h = b[2] - b[1], b[4] - b[3]
	local low = o.tight and Mover.LEVEL.held - 10 or Mover.LEVEL.art + n
	f:SetFrameLevel(low)
	f.back:SetShown(o.fill ~= nil or o.glow == true)
	if f.back:IsShown() then Lay(f.back, b) end
	local c = o.red and S.red or S.white
	f.red = o.red == true
	f.shadow:SetShown(o.held == true)
	if o.held then f.shadow:Put(f, S.shadowHeld[1], S.shadowHeld[2], w, h) end
	f.glow:SetShown(o.glow == true)
	if o.glow then f.glow:Put(f, S.glowOut, 0, w, h) end
	for _, part in ipairs({ "fill", "halo", "line" }) do
		f[part]:SetShown(not o.tight and (part ~= "fill" or o.fill ~= nil))
		if not o.tight then f[part]:Put(f, ROUND, 0, w, h) end
	end
	if o.fill then f.fill:Tint(S.washed, o.fill) end
	f.line:Tint(c, S.line)
	for i, t in ipairs(f.edges) do
		t:SetShown(o.tight == true)
		if o.tight and i < 5 then t:SetColorTexture(c[1], c[2], c[3], 1) end
	end
	if o.tight then
		Edges(f, 0, f.edges, S.edge, S.edge)
		Edges(f, 4, f.edges, 1, S.edge + 1)
	end
	local short = math.min(w, h) < S.small and 1 or 0
	f.hot = nil
	for i, at in ipairs(POINTS) do
		local hot = o.grip and o.grip[1] == at[1] and o.grip[2] == at[2]
		local cell = (hot and 2 or 0) + short
		local l, r = cell / 4, (cell + 1) / 4
		if at[1] > 0 then l, r = r, l end
		for part, t in pairs(f.corners[i]) do
			local top = part == "dark" and 0.5 or 0
			t:SetShown(o.grips == true)
			t:SetTexCoord(l, r, at[2] > 0 and top or top + 0.5, at[2] > 0 and top + 0.5 or top)
		end
		f.corners[i].white:SetVertexColor(c[1], c[2], c[3])
		if hot then f.hot = at end
	end
	for _, side in ipairs({ "right", "bottom" }) do
		local size = o.side == side and S.handleHot or S.handle
		-- The capsule is 6 by 32 of a picture of 16 by 64.
		local across, along = 16 * size[1] / 6, 64 * size[2] / 32
		f[side]:SetShown(o.sides ~= nil and o.sides[side] == true)
		f[side]:SetSize(side == "right" and across or along, side == "right" and along or across)
		f[side]:SetVertexColor(c[1], c[2], c[3])
	end
end

-- A soft shadow under every card, and one more under a group: it is felt without a box.
-- `held`: the piece in the hand, by how much it is away from its place.
local function PaintShadows(held)
	local boxes, wide = {}, {}
	for _, p in ipairs(Mover.Trying() and {} or Mover.Pieces()) do
		local mine = held and held.part == "piece" and (held.piece.id == p.id or held.piece.key and held.piece.group == p.group)
		local out, down
		if p.thing then
			out, down = 6, S.shadowCard[2]
			if not mine then wide[#wide + 1] = { p.x - p.w / 2 - out, p.x + p.w / 2 + out, p.y - p.h / 2 - out - down, p.y + p.h / 2 + out - down, S.shadowGroup[3] } end
		else
			for _, c in ipairs(p.cells) do
				if not mine or held.piece.key and c.key ~= held.piece.key then
					out, down = S.shadowCard[1], S.shadowCard[2]
					boxes[#boxes + 1] = { c[1] - c[3] - out, c[1] + c[3] + out, c[2] - c[4] - out - down, c[2] + c[4] + out - down }
				end
			end
			if p.n > 1 and not mine then
				out, down = S.shadowGroup[1], S.shadowGroup[2]
				wide[#wide + 1] = { p.x - p.w / 2 - out, p.x + p.w / 2 + out, p.y - p.h / 2 - out - down, p.y + p.h / 2 + out - down, S.shadowGroup[3] }
			end
		end
	end
	Squares(slabs, wide, under, 2, function(s) s.fill = Mover.Shadow(s, "BACKGROUND", 0) end, function(s, b)
		s.fill:Put(s, 0, 0, b[2] - b[1], b[4] - b[3])
		s.fill:Tint(S.black, b[5])
	end)
	Squares(shadows, boxes, under, 3, function(s)
		s.fill = Picture(s, "BACKGROUND", 1, "Shadow", S.black, S.shadowCard[3])
		s.fill:SetAllPoints(s)
	end)
end

---------------------------------------------------------------------------
-- the number, and the line of words
---------------------------------------------------------------------------

function Mover.SizeText(size, percent)
	if percent then return ("%d%%"):format(math.floor(size * 100 + 0.5)) end
	return tostring(math.floor(size + 0.5))
end

-- A size, large and white: by one card where its word stands, for anything else beside the
-- corner that is held.
local function Say(text, words, p, dir)
	number.text:SetFont(_G.STANDARD_TEXT_FONT, words and S.number[1] or S.hand[1], "OUTLINE")
	number.text:SetText(text)
	local w, h = Mover.Wide(number.text) + 4, S.hand[1] + 4
	local o, sw, sh = Mover.Outline(p), Mover.Screen()
	local card = p.single and p.group and Mover.Cards().Card(p.first)
	local x, y = dir[1] < 0 and o[1] - 14 - w / 2 or o[2] + 14 + w / 2, dir[2] < 0 and o[3] or o[4]
	if card then
		x, y = p.x, p.y
		local by = card.cell / 2 + 20
		if card.side == "left" then x = x - by - w / 2 elseif card.side == "right" then x = x + by + w / 2
		else y = y + (card.side == "over" and 1 or -1) * (card.cell / 2 + 10 + h / 2) end
	end
	if sw then
		x = math.max(-sw / 2 + w / 2, math.min(sw / 2 - w / 2, x))
		y = math.max(-sh / 2 + h / 2, math.min(sh / 2 - h / 2, y))
	end
	Lay(number, { x - w / 2, x + w / 2, y - h / 2, y + h / 2 })
	return card and p.first or nil
end

-- The size a wheel or a key has just set, beside the piece for a moment.
function Mover.Note(id, size, limited)
	note = { id = id, size = size, limited = limited, left = NOTE }
end

function Mover.TickArt(elapsed)
	if not note then return end
	note.left = note.left - (elapsed or 0)
	if note.left <= 0 then
		note = nil
		number:Hide()
		Mover.Stale()
	end
end

-- What a piece is told of itself: one line under it, beyond its toolbar, and over it at the
-- foot of the screen.
local function Tell(p, text)
	line:SetShown(text ~= nil)
	if not text then return end
	line.text:SetText(text)
	line:Wide(Mover.Wide(line.text) + 28)
	local w, h, o = line.wide, S.sayHigh, Mover.Outline(p)
	local sw, sh = Mover.Screen()
	local tools = Mover.ToolsBox and Mover.ToolsBox()
	local x, low = (o[1] + o[2]) / 2, o[3]
	if tools and tools[4] <= o[3] then low = tools[3] end
	local y = low - 10 - h / 2
	if sw then
		x = math.max(-sw / 2 + w / 2 + 8, math.min(sw / 2 - w / 2 - 8, x))
		if y - h / 2 < -sh / 2 + 8 then y = (tools and tools[3] >= o[4] and tools[4] or o[4]) + 10 + h / 2 end
	end
	line:ClearAllPoints()
	line:SetPoint("CENTER", UIParent, "CENTER", x, y)
end

---------------------------------------------------------------------------
-- guides
---------------------------------------------------------------------------

-- From where to where a guide goes, along the lined-up way or, for two things side by side
-- and for the screen's edge, across it. `i`: 1 for a line up and down at x, 2 for one across at y.
-- `b`: the held thing's box; `with`: the other's box, or the "middle", "low" or "high" end
-- of the screen. Answers { upright, at, from, to, how far, or nil }.
local function Way(i, at, b, with)
	local sw, sh = Mover.Screen()
	if not sw then return nil end
	local lo, hi = i == 1 and 3 or 1, i == 1 and 4 or 2
	local a, z = i == 1 and 1 or 3, i == 1 and 2 or 4
	local far = i == 1 and sh / 2 or sw / 2
	local ends = i == 1 and sw / 2 or sh / 2
	local function Line(along, where, from, to) return { along == (i == 1), where, from, to, math.floor(to - from + 0.5) } end
	if with == "low" then return Line(false, (b[lo] + b[hi]) / 2, -ends, b[a]) end
	if with == "high" then return Line(false, (b[lo] + b[hi]) / 2, b[z], ends) end
	if with == "middle" then
		if far - b[hi] < b[lo] + far then return Line(true, at, b[hi], far) end
		return Line(true, at, -far, b[lo])
	end
	if with[hi] <= b[lo] then return Line(true, at, with[hi], b[lo]) end
	if with[lo] >= b[hi] then return Line(true, at, b[hi], with[lo]) end
	local middle = (math.max(b[lo], with[lo]) + math.min(b[hi], with[hi])) / 2
	if with[z] <= b[a] then return Line(false, middle, with[z], b[a]) end
	if with[a] >= b[z] then return Line(false, middle, b[z], with[a]) end
	-- One over the other: the line alone.
	return { i == 1, at, math.min(b[lo], with[lo]), math.max(b[hi], with[hi]) }
end

local function Guide(i, at, b, with)
	local g = guides[i]
	local way = at and with and Way(i, at, b, with)
	g:SetShown(way ~= nil and way ~= false)
	g.chip:SetShown(way and way[5] ~= nil or false)
	g.way = way or nil
	if not way then return end
	local upright, where, from, to, far = way[1], way[2], way[3], way[4], way[5]
	-- Clear of both things, where there is room for that.
	local clear = to - from > 16 and 4 or 0
	from, to = from + clear, to - clear
	local function Put(t, pos, long, thick)
		t:ClearAllPoints()
		t:SetPoint("CENTER", UIParent, "CENTER", upright and where or pos, upright and pos or where)
		t:SetSize(upright and thick or long, upright and long or thick)
	end
	local middle, long = (from + to) / 2, math.max(1, to - from)
	Put(g.line, middle, long, 1.6)
	Put(g.dark, middle, long, 3.6)
	Put(g.ends[1], from + 0.8, 1.6, 12)
	Put(g.ends[2], to - 0.8, 1.6, 12)
	if not far then return end
	g.chip.text:SetText(tostring(far))
	local w = Mover.Wide(g.chip.text) + 14
	g.chip:Wide(w)
	-- Beside the line where it would hide it.
	local aside = far < 40 and (upright and w / 2 + 12 or 22) or 0
	local x, y = upright and where + aside or middle, upright and middle or where + aside
	Lay(g.chip, { x - w / 2, x + w / 2, y - 10, y + 10 })
end

---------------------------------------------------------------------------
-- all of it
---------------------------------------------------------------------------

-- What is not concerned stands back. `bright`: { [group] = true }, or by the id of a thing.
local function StandBack(share, bright)
	for _, p in ipairs(Mover.Pieces()) do
		if p.thing and p.thing.fade then
			faded[p.thing] = true
			p.thing.fade(bright[p.id] and 1 or share)
		end
	end
end

function Mover.PaintArt(held, chosen, pointed, tagged, pointedId)
	if not art then return end
	local list, holes_, land, red_ = {}, {}, {}, {}
	local cards = Mover.Cards()
	local about, text, lightOn, guideBox
	local showing = Mover.Trying() == false
	local bright, share, only = {}, 1, nil
	local function Red(p)
		local red, bar, shared = Mover.Clash(p)
		for _, b in ipairs(shared) do red_[#red_ + 1] = b end
		return red, #red > 0 or bar
	end
	if held and showing then
		local p, into = held.piece, held.into
		share = S.rest
		if held.part == "piece" then
			local dx, dy = held.x - p.x, held.y - p.y
			local at = { id = p.id, group = p.group, cells = {}, box = Moved(p.box, dx, dy) }
			for i, c in ipairs(p.cells) do
				at.cells[i] = { c[1] + dx, c[2] + dy, c[3], c[4], clicks = c.clicks }
				-- Where it was, until it is let go.
				if not (into and into.own) then holes_[i] = { c[1] - c[3], c[1] + c[3], c[2] - c[4], c[2] + c[4] } end
			end
			local red, on = {}, false
			if not into then red, on = Red(at) end
			guideBox = at.box
			local box = Moved(Mover.Outline(p), dx, dy)
			if p.single and p.group then
				-- A card in the hand is a little larger, and wears its own white edge.
				local by = p.w * S.lift / 2
				box = { held.x - by, held.x + by, held.y - by, held.y + by }
			end
			if into then
				list[1] = { box = Mover.Grown(into.out, OUT), fill = S.fillTaking, glow = true }
				land = into.land
			end
			list[#list + 1] = { box = box, tight = p.single == true and p.group ~= nil, held = true, red = on, fill = not p.single and S.fillChosen or nil }
			for _, q in ipairs(red) do list[#list + 1] = { box = Mover.Outline(q), red = true } end
			lightOn = into and into.out or box
			if p.group and not p.key then bright[p.group] = true end
			if into then bright[into.to] = true end
		else
			local now = Mover.Find(held.id)
			if now then
				local red, on = Red(now)
				list[1] = { box = Mover.Outline(now), grips = now.by.Size(now) ~= nil, sides = now.sides, grip = held.part == "corner" and held.dir or nil,
					side = held.part == "side" and held.dir or nil, red = on, glow = true, fill = not now.key and S.fillChosen or nil }
				for _, q in ipairs(red) do list[#list + 1] = { box = Mover.Outline(q), red = true } end
				lightOn = now.box
				if now.group and not now.key then bright[now.group] = true end
			end
		end
		bright[p.id] = true
	elseif showing then
		local lead, other = Mover.Lead()
		if chosen then share = S.rest elseif Mover.Opening() then share = S.first end
		-- Pointing at one card of the chosen group, the outline is that card's alone, and the
		-- light stays on the group.
		lightOn = chosen and chosen.box or pointed and pointed.box
		only = lead and lead.key and lead.id == pointedId and lead.key or nil
		local drawn = {}
		local over_ = Mover.over or {}
		for _, p in ipairs({ lead or false, other or false }) do
			if p then
				local red, on = Red(p)
				local first = p == lead
				drawn[p.id] = true
				local mine = first and over_.id == p.id
				list[#list + 1] = { box = Mover.Outline(p), red = on, grips = first and p.by.Size(p) ~= nil, sides = chosen and p.id == chosen.id and p.sides or nil,
					grip = mine and over_.part == "corner" and over_.dir or nil, side = mine and over_.part == "side" and over_.dir or nil,
					fill = first and not p.key and (chosen and S.fillChosen or S.fill) or nil, glow = first and chosen ~= nil }
				if not about and on then
					about = p
					text = #red > 0 and L["The one on top takes the click"] or L["Clicks here will not reach your bar"]
				end
				for _, q in ipairs(red) do
					if not drawn[q.id] and not (lead and q.id == lead.id) and not (other and q.id == other.id) then
						drawn[q.id] = true
						list[#list + 1] = { box = Mover.Outline(q), red = true }
					end
				end
			end
		end
		for _, p in ipairs({ chosen or false, not chosen and pointed or false }) do
			if p then
				bright[p.id] = true
				if p.group and not p.key then bright[p.group] = true end
			end
		end
	end
	DimTo(showing and 1 or 0)
	PaintLight(lightOn)
	PaintShadows(held)
	for i, o in ipairs(list) do PaintOutline(i, o) end
	for i = #list + 1, #outlines do
		outlines[i]:Hide()
		outlines[i].back:Hide()
	end
	Mover.outlined = list
	local low = Mover.LEVEL.art - 10
	Squares(holes, holes_, art, low, Hole)
	Squares(landings, land, art, low, Landing, function(s, b) s.icon:SetTexture(cards and cards.Icon(b.key)) end)
	Squares(patches, red_, over, Mover.LEVEL.over, Patch)
	Guide(1, held and held.gx, guideBox, held and held.wx)
	Guide(2, held and held.gy, guideBox, held and held.wy)
	Tell(about, text)
	-- The tag, white once it is what the outline is about.
	if not tagged and chosen and chosen.key then tagged = chosen.key end
	local box = not held and showing and tagged and Mover.TagBox(tagged)
	tag:SetShown(box ~= nil and box ~= false)
	if box then
		Lay(tag, box)
		tag:Wide(box[2] - box[1])
		local on = pointedId == "c:" .. tagged or chosen ~= nil and chosen.key == tagged
		tag.plate:Wear(on and "bright" or "raised")
		local c = on and S.ink or S.tag[2]
		tag.text:SetTextColor(c[1], c[2], c[3])
		tag.on = on
	end
	-- The number.
	local p = note and Mover.Find(note.id)
	local sized
	if held and held.part == "corner" and held.size then
		local now = Mover.Find(held.id) or held.piece
		local _, _, _, _, percent = now.by.Size(now)
		sized = Say(held.limited and L["Largest that fits"] or Mover.SizeText(held.size, percent), held.limited, now, held.dir)
	elseif p and showing and not held then
		local _, _, _, _, percent = p.by.Size(p)
		sized = Say(note.limited and L["Largest that fits"] or Mover.SizeText(note.size, percent), note.limited, p, { 1, 1 })
		if box and tagged == sized then tag:Hide() end
	else
		number:Hide()
	end
	StandBack(share, bright)
	if cards then
		cards.Look({ only = only, tag = box and tagged or nil, sized = sized, share = share, bright = bright, one = held and held.piece.key or chosen and chosen.key or nil,
			held = held and held.part == "piece" and held.piece or nil, x = held and held.x, y = held and held.y })
	end
end

-- For the tests: what is drawn now.
function Mover.Drawn()
	local out = { outlines = Mover.outlined or {}, holes = 0, landings = 0, patches = 0, tag = tag and tag:IsShown() and tag or nil,
		number = number and number:IsShown() and number.text:GetText() or nil, line = line and line:IsShown() and line.text:GetText() or nil,
		numberAt = number, light = lit, dark = light, landing = landings[1], dimmed = dimTo }
	for _, s in ipairs(holes) do if s:IsShown() then out.holes = out.holes + 1 end end
	for _, s in ipairs(landings) do if s:IsShown() then out.landings = out.landings + 1 end end
	for _, s in ipairs(patches) do if s:IsShown() then out.patches = out.patches + 1 end end
	if guides then
		out.gx = guides[1]:IsShown() and guides[1] or nil
		out.gy = guides[2]:IsShown() and guides[2] or nil
	end
	return out
end
