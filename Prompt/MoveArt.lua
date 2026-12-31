-- Manners -- what the move screen draws round the pieces (Move.lua says what is held,
-- chosen and pointed at): the game dark but for one light, which lies on what will move;
-- a shadow under every piece; white outlines with their corners; the tag, the empty
-- places, where a card will land, the guide lines with how far it is, and one number.
--
-- How any of it looks is Mover.STYLE (MoveStyle.lua). One light, never two: something
-- chosen keeps it, and what is only pointed at then has a thin line and nothing to grab.
-- A picture is drawn from what is true and how far each motion is (MoveMotion.lua): with
-- none under way and nothing changed, nothing is drawn.
-- All of it on plain frames, out of a fight only.

local _, ns = ...
local L = ns.L
local Mover = assert(ns.Mover, "Move.lua loads first")
local S = assert(Mover.STYLE, "MoveStyle.lua loads first")
local Lay, Plain, Picture, Slice = Mover.Lay, Mover.Plain, Mover.Picture, Mover.Slice

local OUT = Mover.OUT
-- How long the dark takes to come and to go, to go for Try it, and what is drawn over it to
-- go as the player ends it; how long a size told by the wheel stays.
local FADE, TRY, LEAVE, NOTE = 0.25, 0.20, 0.10, 0.8
-- How long the outline takes from one thing to the next, and the light.
local LINE, LIGHT = 0.14, 0.22
-- The line's texture reaches this far outside the box it is drawn round.
local ROUND = 4
-- From a card to its tag, and to the tag of one that is chosen, clear of its corners.
local TAG_GAP, TAG_FAR, TAG_PAD = 5, 13, 11
-- The room of the grip before the word, and how long the pointer rests on it before it is told
-- what it is for.
local GRIP, TOLD = 10, 0.5
-- The frames' levels: the glass, the outlines, what is held (Placement.lua), what lies over
-- it, the toolbar (MoveTools.lua), the bar (MoveBar.lua) and what is said by the hand.
Mover.LEVEL = { glass = 1, art = 20, held = 100, over = 130, tools = 180, bar = 200, say = 220 }

local dim, glass, art, over, under
local outlines, holes, landings, patches, shadows, slabs, blots = {}, {}, {}, {}, {}, {}, {}
local light, tag, number, line, guides
local dimTo, dimIn = 0, FADE
-- How long what is drawn still has to fade away, once the screen is closed.
local leaving
-- What a picture had on it last, by what it is about; the outline that has just gone.
local there, last = {}, nil
-- What has just landed and is crossed by a light: { its cards' boxes, its group's }.
local shine
local glints, pill, arrows = {}, nil, nil
-- Since when the pointer rests on the tag, and which.
local onTag, tagSince
local note
-- Where the light lies: { x, y, half its width, half its height }.
local lit
local litBy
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
-- round it, edge to edge, to the ends of the screen. Without a box it stays where it was. To
-- another thing (`who`) it travels.
local function PaintLight(b, who)
	local sw, sh = Mover.Screen()
	if not sw then return end
	if b then
		local function Round(v) return math.floor(v + 0.5) end
		lit = { Round((b[1] + b[2]) / 2), Round((b[3] + b[4]) / 2), Round(math.max(S.lightLeast[1], (b[2] - b[1]) / 2 + S.lightReach[1])),
			Round(math.max(S.lightLeast[2], (b[4] - b[3]) / 2 + S.lightReach[2])) }
	end
	lit = lit or { 0, 0, S.lightLeast[1], S.lightLeast[2] }
	litBy = who or litBy
	light.seen = Mover.Seen("light", litBy, lit, LIGHT)
	light.pool:SetVertexColor(S.pool[1], S.pool[2], S.pool[3], S.pool[4] * Mover.Value("pool", 1))
	local x, y, rx, ry = light.seen[1], light.seen[2], light.seen[3], light.seen[4]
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

-- All that is drawn over the dark, out of sight, and as it was.
local function Gone()
	leaving = nil
	glass:Hide()
	glass:SetAlpha(1)
	line:Hide()
	Mover.Tip(nil)
	Mover.HideBar()
	Mover.HideTools()
end

-- The dark's own script, which goes on a moment after the screen is closed, and ends itself.
local function Fade(self, elapsed)
	elapsed = elapsed or 0
	local a = self:GetAlpha()
	local by = elapsed / dimIn
	a = a < dimTo and math.min(dimTo, a + by) or math.max(dimTo, a - by)
	self:SetAlpha(a)
	if leaving then
		leaving = leaving - elapsed
		if leaving <= 0 then Gone() else glass:SetAlpha(leaving / LEAVE) end
	end
	if a == dimTo and not leaving then
		self:SetScript("OnUpdate", nil)
		if a == 0 then self:Hide() end
	end
end
local function DimTo(to, seconds)
	if dimTo == to then return end
	dimTo, dimIn = to, Mover.Calm() and 0.08 or seconds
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
	-- Pointed at, a corner's thick one comes over it.
	o.corners, o.hots = {}, {}
	for i, at in ipairs(POINTS) do
		local c = { dark = Picture(o, "ARTWORK", 1, "Corners", S.black, S.halo), white = Picture(o, "ARTWORK", 2, "Corners", S.white) }
		local h = { dark = Picture(o, "ARTWORK", 3, "Corners", S.black, S.halo), white = Picture(o, "ARTWORK", 4, "Corners", S.white) }
		for _, list in ipairs({ c, h }) do
			for _, t in pairs(list) do
				t:SetSize(32, 32)
				t:SetPoint(at[3], o, at[3], at[4], at[5])
			end
		end
		o.corners[i], o.hots[i] = c, h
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
	function f:Wide(w, h)
		h = h or high
		if self.wide == w and self.tall == h then return end
		self.wide, self.tall = w, h
		self.plate:Fit(w, h)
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
	for i = 1, 4 do
		local g = Plain(glass, Mover.LEVEL.over + 1)
		g:SetAllPoints(glass)
		g.dark, g.line = Mover.Solid(g, "BORDER", S.black, 0.4), Mover.Solid(g, "ARTWORK", S.gold)
		g.ends = { Mover.Solid(g, "ARTWORK", S.gold), Mover.Solid(g, "ARTWORK", S.gold) }
		g.mark = Mover.Solid(g, "ARTWORK", S.gold)
		g.chip = Plated(Mover.LEVEL.over + 2, "chip", 20, S.chipText)
		g:Hide()
		guides[i] = g
	end
	tag = Plated(Mover.LEVEL.art + 30, "raised", S.tagHigh, S.tag)
	tag.text:ClearAllPoints()
	tag.text:SetPoint("LEFT", tag, "LEFT", TAG_PAD + GRIP, 0)
	tag.inks = {}
	Mover.Grip(tag, tag.inks)
	-- Which way a corner or a side is drawn, beside the pointer.
	arrows = Plain(glass, Mover.LEVEL.say)
	arrows:SetSize(S.arrow, S.arrow)
	arrows.dark, arrows.white = Picture(arrows, "ARTWORK", 1, "Arrows", S.black, S.halo), Picture(arrows, "ARTWORK", 2, "Arrows", S.white)
	arrows.dark:SetAllPoints(arrows)
	arrows.white:SetAllPoints(arrows)
	arrows:Hide()
	number = Plain(glass, Mover.LEVEL.say)
	number.text = Mover.Text(number, { S.hand[1], S.hand[2], "OUTLINE" })
	number.text:SetPoint("CENTER", number, "CENTER", 0, 0)
	number:Hide()
	pill = Plated(Mover.LEVEL.over + 6, "bright", S.pillHigh, S.pill)
	glass:RegisterEvent("UI_SCALE_CHANGED")
	glass:RegisterEvent("DISPLAY_SIZE_CHANGED")
	glass:SetScript("OnEvent", function() ns.Guard("move screen", Mover.Rescaled) end)
	line = Mover.Panel(Mover.LEVEL.say, S.sayHigh, false)
	line.text = Mover.Text(line, S.say)
	line.text:SetPoint("CENTER", line, "CENTER", 0, 0)
end

-- A line is never thinner than a pixel, on however small a screen or UI scale: how many times
-- as thick as its texture it is drawn.
local thick = 1
local function Measure()
	local get, scale = _G.GetPhysicalScreenSize, UIParent:GetEffectiveScale()
	local _, high = nil, nil
	if type(get) == "function" then _, high = get() end
	thick = 1
	-- The client's own rule: 768 units are the screen's height at a scale of 1.
	if type(high) == "number" and high > 0 and type(scale) == "number" and scale > 0 then thick = math.max(1, 768 / high / scale / 1.5) end
end
-- The screen has another size, or the UI another scale, with the move screen up.
function Mover.Rescaled()
	if not Mover.IsOpen() or _G.InCombatLockdown() then return end
	Measure()
	bars, lit = nil, nil
	Mover.ForgetMotion()
	Mover.Remeasure()
	Mover.Stale()
end

-- `gently`: closed by the player, it fades; else it is gone in this call, and nothing of it
-- goes on into a fight.
function Mover.ShowArt(on, gently)
	if not dim then
		if not on then return end
		Build()
	end
	note, bars, lit, litBy, last, shine, onTag, tagSince = nil, nil, nil, nil, nil, nil, nil, nil
	there = {}
	if on then
		if leaving then Gone() end
		Measure()
		glass:EnableMouse(true)
		glass:EnableMouseWheel(true)
		glass:Show()
		under:Show()
	else
		glass:EnableMouse(false)
		glass:EnableMouseWheel(false)
		-- The cards are gone from over their shadows.
		under:Hide()
		for t in pairs(faded) do t.fade(1) end
		faded = {}
		if gently and dim:IsShown() then leaving = LEAVE else Gone() end
	end
	DimTo(on and 1 or 0, FADE)
	if leaving then dim:SetScript("OnUpdate", Fade) end
	if not on and not gently then
		dim:SetScript("OnUpdate", nil)
		dim:SetAlpha(0)
		dim:Hide()
	end
end

---------------------------------------------------------------------------
-- the first visit
---------------------------------------------------------------------------
--
-- Told once for good on this account (db.global): `moveSeen`, true once something was
-- dragged, else how often the screen was ended without; `moveOne`, true once the second line
-- was read; `moveCorner`, true once the pointer was on a corner. Never in the first setup, which has a line of its own.

-- What the first line stands over, and whether the second is wanted, or was up.
local first, one, oneUp
-- The line by a corner: wanted until the pointer has been on one, once ever.
local corner

local function Told()
	local db = ns.db and ns.db.global
	return type(db) == "table" and db or {}
end

-- The screen comes up: the cards to their places, the bar, then the light and the outline of
-- `p`, the biggest group. All of it can be used from the first frame.
function Mover.Arrive(p)
	local known = Told()
	first, one, oneUp, corner = nil, false, false, known.moveCorner ~= true
	if p and not ns.PromptMove.FromSetup() and known.moveSeen ~= true and (tonumber(known.moveSeen) or 0) < 2 then first = p.id end
	local cards = Mover.Cards()
	if cards then cards.Come(first and 0.05 or 0, first and 0.30 or 0.25) end
	Mover.Glide("bar", 0, 1, 0.16, "out", first and 0.20 or 0.05, true)
	local wait = first and 0.35 or 0.15
	Mover.Glide("pool", 0, 1, 0.10, "out", wait, true)
	Mover.Glide("show lead", 0, 1, 0.08, "out", wait, true)
	if first then
		Mover.Glide("show pill", 0, 1, 0.16, "out", wait, true)
		-- Its outline closes on it, this once.
		Mover.Glide("draw", 14, 0, 0.25, "out", wait)
	end
	there = { lead = true, pill = true }
end

-- The hand has taken something: nobody needs to be told that it can.
function Mover.Dragged(p)
	local known = Told()
	known.moveSeen, first = true, nil
	if p.key then known.moveOne = true elseif p.group and p.n > 1 and not known.moveOne then one = true end
end
-- Any press after it was read, and the end of the screen.
function Mover.HintSeen()
	if oneUp then Told().moveOne, one, oneUp = true, false, false end
end
function Mover.HintOver()
	Mover.HintSeen()
	local known = Told()
	if first and known.moveSeen ~= true then known.moveSeen = (tonumber(known.moveSeen) or 0) + 1 end
	first = nil
end
function Mover.Glass() return glass end
function Mover.Dim() return dim end

---------------------------------------------------------------------------
-- the tag
---------------------------------------------------------------------------

-- How wide a word is on the tag.
local widths, measure = {}, nil
local function WordWide(name)
	if not widths[name] then
		measure = measure or Mover.Text(tag, S.tag)
		measure:SetText(name)
		widths[name] = Mover.Wide(measure)
		measure:SetText("")
	end
	return widths[name]
end

-- The tag of a card whose middle is x, y and whose word is `name`: that word with a grip
-- before it, where the word was, growing away from the card. In a row it is no wider than the
-- card, whose neighbours have words too: where the word has no room there, the grip alone
-- stands on the foot of its icon, and the word stays. The second answer: whether it has the word.
function Mover.TagAt(x, y, cell, side, far, name)
	if not tag then return nil end
	local w, half, gap, high = name and WordWide(name) + 2 * TAG_PAD + GRIP or math.huge, cell / 2, far and TAG_FAR or TAG_GAP, S.tagHigh
	if not name or side ~= "left" and side ~= "right" and w > cell then
		w, high = S.grip[1], S.grip[2]
		local low = y - half + 2
		return { x - w / 2, x + w / 2, low, low + high }, false
	end
	if side == "left" then return { x - half - gap - w, x - half - gap, y - high / 2, y + high / 2 }, true end
	if side == "right" then return { x + half + gap, x + half + gap + w, y - high / 2, y + high / 2 }, true end
	if side == "over" then return { x - w / 2, x + w / 2, y + half + gap, y + half + gap + high }, true end
	return { x - w / 2, x + w / 2, y - half - gap - high, y - half - gap }, true
end
function Mover.TagBox(key)
	local card = Mover.Cards() and Mover.Cards().Card(key)
	if not card then return nil end
	local mine = Mover.Chosen()
	return Mover.TagAt(card.x, card.y, card.cell, card.side, mine ~= nil and mine.key == key, card.name)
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

-- The cards of others that take a click this one takes too, whether it covers an action
-- button, every patch they share, and every word that cannot be read for it, of its own or of
-- another. What covers a word is told by the patch alone.
function Mover.Clash(p)
	local out, patches, words = {}, {}, {}
	local function Word(word, by)
		if word and by and Shared(word, by) then words[#words + 1] = word end
	end
	for _, q in ipairs(Mover.Pieces()) do
		if q.id ~= p.id and not (q.group and (p.group == q.group or p.set and p.set[q.group])) then
			for _, b in ipairs(q.cells) do
				local on, there = false, Mover.CellBox(b)
				for _, a in ipairs(p.cells) do
					local here = Mover.CellBox(a)
					local patch = a.clicks and b.clicks and Shared(here, there)
					if patch then on, patches[#patches + 1] = true, patch end
					Word(a.word, there)
					Word(b.word, here)
					Word(a.word, b.word)
				end
				if on then out[#out + 1] = b end
			end
		end
	end
	return out, OnBar(p, patches), patches, words
end

---------------------------------------------------------------------------
-- painting
---------------------------------------------------------------------------

local function Moved(b, dx, dy) return { b[1] + dx, b[2] + dx, b[3] + dy, b[4] + dy } end

-- How much of something there is, that comes in a moment: all there but on its first pictures.
local seen = {}
local function Fresh(key, seconds)
	if not there[key] and not seen[key] then Mover.Glide("show " .. key, 0.35, 1, seconds or 0.08, "out", 0, true) end
	seen[key] = true
	return Mover.Value("show " .. key, 1)
end

-- `o`: { box (its white line), red, thin (only pointed at), grips, sides, grip and side (the
-- one pointed at or held), fill, glow, held (how much of a deep shadow), tight (a held card's
-- own edge), alpha }.
local function PaintOutline(n, o)
	local f, b = Outline(n), o.box
	Lay(f, b)
	f:SetAlpha(o.alpha or 1)
	f.back:SetAlpha(o.alpha or 1)
	local w, h = b[2] - b[1], b[4] - b[3]
	local low = o.tight and Mover.LEVEL.held - 10 or Mover.LEVEL.art + n
	f:SetFrameLevel(low)
	f.back:SetShown(o.fill ~= nil or o.glow == true)
	if f.back:IsShown() then Lay(f.back, b) end
	local c = o.red and S.red or S.white
	f.red = o.red == true
	local deep = o.held or 0
	f.shadow:SetShown(deep > 0)
	if deep > 0 then
		f.shadow:Put(f, S.shadowHeld[1], S.shadowHeld[2], w, h)
		f.shadow:Tint(S.black, S.shadowHeld[3] * deep)
	end
	f.glow:SetShown(o.glow == true)
	if o.glow then f.glow:Put(f, S.glowOut, 0, w, h) end
	for _, part in ipairs({ "fill", "halo", "line" }) do
		f[part]:SetShown(not o.tight and (part ~= "fill" or o.fill ~= nil))
		f[part].corner = 14 * thick
		if not o.tight then f[part]:Put(f, ROUND * thick, 0, w, h) end
	end
	if o.fill then f.fill:Tint(o.rope and S.white or S.inside, o.fill) end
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
		-- It answers in the frame it is pointed at in, and is all there a moment later.
		local much = Mover.Toward("grip " .. n .. " " .. i, hot and 1 or 0, 0.08)
		for k, list in ipairs({ f.corners[i], f.hots[i] }) do
			local cell = 2 * (k - 1) + short
			local l, r = cell / 4, (cell + 1) / 4
			if at[1] > 0 then l, r = r, l end
			for part, t in pairs(list) do
				local top = part == "dark" and 0.5 or 0
				t:SetShown(o.grips == true and (k == 1 or much > 0))
				t:SetTexCoord(l, r, at[2] > 0 and top or top + 0.5, at[2] > 0 and top + 0.5 or top)
				local tint, share = part == "dark" and S.black or c, (part == "dark" and S.halo or 1) * (k == 1 and 1 or much)
				t:SetVertexColor(tint[1], tint[2], tint[3], share)
			end
		end
		if hot then f.hot = at end
	end
	for _, side in ipairs({ "right", "bottom" }) do
		local much = Mover.Toward("side " .. n .. side, o.side == side and 1 or 0, 0.08)
		local size = { S.handle[1] + (S.handleHot[1] - S.handle[1]) * much, S.handle[2] + (S.handleHot[2] - S.handle[2]) * much }
		-- The capsule is 6 by 32 of a picture of 16 by 64.
		local across, along = 16 * size[1] / 6, 64 * size[2] / 32
		f[side]:SetShown(o.sides ~= nil and o.sides[side] == true)
		f[side]:SetSize(side == "right" and across or along, side == "right" and along or across)
		f[side]:SetVertexColor(c[1], c[2], c[3])
	end
end

-- A soft shadow under every card and every thing, and a dark ground under every word, which is
-- white and has to be read over snow too. `held`: the piece in the hand, by how much it is
-- away from its place; `flying`: the card on its way from it; `without`: the cards whose word
-- is not to be seen.
local function PaintShadows(held, flying, without)
	local boxes, wide, words = {}, {}, {}
	local cards = Mover.Cards()
	for _, p in ipairs(Mover.Trying() and {} or Mover.Pieces()) do
		local h = held and held.part == "piece" and held.piece
		local mine = h and (h.id == p.id or p.group and (h.set and h.set[p.group] or h.key and h.group == p.group))
		local out, down = S.shadowThing[1], S.shadowThing[2]
		if p.thing then
			if not mine then wide[#wide + 1] = { p.x - p.w / 2 - out, p.x + p.w / 2 + out, p.y - p.h / 2 - out - down, p.y + p.h / 2 + out - down } end
		elseif cards then
			for _, c in ipairs(p.cells) do
				if (not mine or h.key and c.key ~= h.key) and c.key ~= flying then
					out, down = S.shadowCard[1], S.shadowCard[2]
					-- Under it where it is seen, on its way too.
					local x, y = cards.Now(c.key)
					boxes[#boxes + 1] = { x - c[3] - out, x + c[3] + out, y - c[4] - out - down, y + c[4] + out - down }
					if c.word and not without[c.key] then words[#words + 1] = Mover.Grown(Moved(c.word, x - c[1], y - c[2]), S.shadowWord[1]) end
				elseif mine and not h.single and c.word then
					words[#words + 1] = Mover.Grown(Moved(c.word, held.x - h.x, held.y - h.y), S.shadowWord[1])
				end
			end
		end
	end
	local function Sliced(dark)
		return function(s)
			s.fill = Mover.Shadow(s, "BACKGROUND", 0)
			s.fill:Tint(S.black, dark)
		end
	end
	local function Fit(s, b) s.fill:Put(s, 0, 0, b[2] - b[1], b[4] - b[3]) end
	Squares(slabs, wide, under, 2, Sliced(S.shadowThing[3]), Fit)
	Squares(blots, words, under, 4, Sliced(S.shadowWord[3]), Fit)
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
	Mover.Beat(number.text, { words and S.number[1] or S.hand[1], nil, "OUTLINE" }, "hand")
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
	x = x + Mover.Aside("hand")
	Lay(number, { x - w / 2, x + w / 2, y - h / 2, y + h / 2 })
	return card and p.first or nil
end

-- The size a wheel or a key has just set, beside the piece for a moment.
function Mover.Note(id, size, limited)
	note = { id = id, size = size, limited = limited, left = NOTE }
end

function Mover.TickArt(elapsed)
	Mover.MoveArrows()
	-- The moment the pointer has rested on the tag long enough.
	if onTag and not Mover.Held() then
		local since = _G.GetTime() - tagSince
		if since >= TOLD and since - (elapsed or 0) < TOLD then Mover.Stale() end
	end
	if not note then return end
	note.left = note.left - (elapsed or 0)
	if note.left <= 0 then
		note = nil
		number:Hide()
		Mover.Stale()
	end
end

-- What a piece is told of itself: one line, under it and its toolbar, over them, right or
-- left: the first place that is whole on the screen and covers nothing, else the one that
-- covers least.
local function Tell(p, text, onto)
	line:SetShown(text ~= nil)
	if not text then return end
	line:SetAlpha(Fresh("tell", 0.12))
	line.text:SetText(text)
	line:Wide(Mover.Wide(line.text) + 28)
	local w, h, o = line.wide, S.sayHigh, Mover.Outline(p)
	local tools = Mover.ToolsBox()
	local all = tools and { math.min(o[1], tools[1]), math.max(o[2], tools[2]), math.min(o[3], tools[3]), math.max(o[4], tools[4]) } or o
	local sw, sh = Mover.Screen()
	if not sw then sw, sh = 1365, 768 end
	local inTheWay = { o, tools, Mover.BarBox() }
	for _, q in ipairs(Mover.Pieces()) do inTheWay[#inTheWay + 1] = q.box end
	local best, least
	-- Past all that it covers, too.
	local far = all
	for _, c in ipairs(onto or {}) do
		local q = c.key and Mover.Find("g:" .. c.key)
		local x = q and q.box or Mover.CellBox(c)
		far = { math.min(far[1], x[1]), math.max(far[2], x[2]), math.min(far[3], x[3]), math.max(far[4], x[4]) }
	end
	for _, round in ipairs({ o, all, far }) do
		local x, y = (round[1] + round[2]) / 2, (round[3] + round[4]) / 2
		for _, at in ipairs({ { x, round[3] - 10 - h / 2 }, { x, round[4] + 10 + h / 2 }, { round[2] + 10 + w / 2, y }, { round[1] - 10 - w / 2, y } }) do
			local cx = math.max(-sw / 2 + w / 2 + 8, math.min(sw / 2 - w / 2 - 8, at[1]))
			local cy = math.max(-sh / 2 + h / 2 + 8, math.min(sh / 2 - h / 2 - 8, at[2]))
			local b, bad = { cx - w / 2, cx + w / 2, cy - h / 2, cy + h / 2 }, 0
			for _, q in pairs(inTheWay) do
				local patch = Shared(b, q)
				if patch then bad = bad + (patch[2] - patch[1]) * (patch[4] - patch[3]) end
			end
			if not least or bad < least then best, least = { cx, cy }, bad end
		end
	end
	line:ClearAllPoints()
	line:SetPoint("CENTER", UIParent, "CENTER", best[1], best[2])
end

---------------------------------------------------------------------------
-- guides
---------------------------------------------------------------------------

-- From where to where a guide goes, along the lined-up way or, for two things side by side
-- and for the screen's edge, across it. `i`: 1 for a line up and down at x, 2 for one across at y.
-- `b`: the held thing's box; `with`: the other's box, or the "middle", "low" or "high" end
-- of the screen. Answers { upright, at, from, to, how far, or nil }, and { from, to } of a
-- short mark on the edge it lined up with, where that is one of the other's.
local function Way(i, at, b, with, plain)
	local sw, sh = Mover.Screen()
	if not sw then return nil end
	if with.mode then
		-- The way from the held thing to its neighbour, and the one that is as long.
		local p, q = with[1], with[2]
		local n = i == 1 and 1 or 3
		local across = (plain[4 - n] + plain[5 - n]) / 2
		local function Between(from, to) return { i ~= 1, across, from, to, math.floor(to - from + 0.5) } end
		local pair = Between(p[i] + p[i + 2], q[i] - q[i + 2])
		if with.mode == "after" then return Between(q[i] + q[i + 2], plain[n]), nil, pair end
		if with.mode == "before" then return Between(plain[n + 1], p[i] - p[i + 2]), nil, pair end
		return Between(p[i] + p[i + 2], plain[n]), nil, Between(plain[n + 1], q[i] - q[i + 2])
	end
	local mark
	for e = 2 * i - 1, 2 * i do
		if type(with) == "table" and with.icons and math.abs(at - with.icons[e]) < 0.6 then mark = true end
	end
	local function Marked(way)
		-- On the near end of that edge: the words of a card may lie between.
		local w = mark and with.icons
		local lo = i == 1 and 3 or 1
		if not w then return way end
		if w[lo + 1] <= b[lo] then return way, { w[lo + 1] - 14, w[lo + 1] } end
		if w[lo] >= b[lo + 1] then return way, { w[lo], w[lo] + 14 } end
		return way
	end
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
	if with[hi] <= b[lo] then return Marked(Line(true, at, with[hi], b[lo])) end
	if with[lo] >= b[hi] then return Marked(Line(true, at, b[hi], with[lo])) end
	local middle = (math.max(b[lo], with[lo]) + math.min(b[hi], with[hi])) / 2
	if with[z] <= b[a] then return Line(false, middle, with[z], b[a]) end
	if with[a] >= b[z] then return Line(false, middle, b[z], with[a]) end
	-- One over the other: the line alone.
	return { i == 1, at, math.min(b[lo], with[lo]), math.max(b[hi], with[hi]) }
end

-- Guide `n`: 1 and 2 the held thing's, one each way; 3 and 4 the way each is as long as.
local function Guide(n, way, mark)
	local g, key = guides[n], "guide " .. n
	if way and not g.way then
		Mover.Glide(key, 0.35, 1, 0.06, "out", 0, true)
	elseif g.way and not way then
		Mover.Glide(key, 1, 0, 0.10, "in", 0, true)
	end
	g.way = way or nil
	local much = Mover.Value(key, way and 1 or 0)
	g:SetShown(much > 0)
	g:SetAlpha(much)
	-- One that goes stays where it was.
	if not way then
		if much <= 0 then g.chip:Hide() end
		g.chip:SetAlpha(much)
		return
	end
	g.chip:SetAlpha(much)
	g.chip:SetShown(way[5] ~= nil)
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
	g.mark:SetShown(mark ~= nil)
	if mark then Put(g.mark, (mark[1] + mark[2]) / 2, mark[2] - mark[1], 1.6) end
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
-- a light over what has landed, and a word to a new player
---------------------------------------------------------------------------

-- `boxes` have just been let go of, or are about to land, in the group whose box is `group`.
function Mover.Shine(boxes, group)
	shine = { group }
	for _, b in ipairs(boxes) do shine[#shine + 1] = b end
	Mover.End("shine")
	Mover.Glide("shine", 0, 1, 0.25, "both", 0.14)
end

local function PaintShine(showing)
	local v = shine and showing and Mover.Value("shine", 1) or 1
	local on = v > 0 and v < 1
	for i = 1, math.max(#glints, on and #shine or 0) do
		local f = glints[i]
		if not f and on then
			f = Plain(glass, Mover.LEVEL.over + 3)
			if f.SetClipsChildren then f:SetClipsChildren(true) end
			f.band = Picture(f, "ARTWORK", 1, "Pool", S.white, 1, "ADD")
			glints[i] = f
		end
		if f and on and shine[i] then
			local b = shine[i]
			local w, h = b[2] - b[1], b[4] - b[3]
			Lay(f, b)
			-- A soft band, taller than the box, from beyond its left side to beyond its right.
			local wide = math.min(w, 90)
			f.band:SetSize(wide, 2 * h)
			f.band:ClearAllPoints()
			f.band:SetPoint("CENTER", f, "CENTER", (w + wide) * (v - 0.5), 0)
			f.band:SetVertexColor(1, 1, 1, i == 1 and S.glintGroup or S.glint)
		elseif f then
			f:Hide()
		end
	end
	if not on and not Mover.Under("shine") then shine = nil end
end

-- One line at a time: over the group a new player sees outlined, or beside the tag.
local cornerUp = false
local function PaintPill(showing, held, box, tagged, resting)
	local over_ = Mover.over
	local text, b
	local w, h = 0, S.pillHigh
	local function Say_(words)
		text = words
		pill.text:SetText(words)
		w = Mover.Wide(pill.text) + 36
	end
	local p = showing and not held and not Mover.Rope() and not Mover.Asking() and first and Mover.Find(first)
	if p then
		Say_(L["Drag it anywhere"])
		-- Over it, or where it covers nothing else: under it, right or left.
		local o, sw, sh = Mover.Outline(p), Mover.Screen()
		local x, y = (o[1] + o[2]) / 2, (o[3] + o[4]) / 2
		for _, at in ipairs({ { x, o[4] + 16 + h / 2 }, { x, o[3] - 16 - h / 2 }, { o[2] + 16 + w / 2, y }, { o[1] - 16 - w / 2, y } }) do
			local try = { at[1] - w / 2, at[1] + w / 2, at[2] - h / 2, at[2] + h / 2 }
			local bar = Mover.BarBox()
			local free = sw == nil or try[1] >= 8 - sw / 2 and try[2] <= sw / 2 - 8 and try[3] >= 8 - sh / 2 and try[4] <= sh / 2 - 8
			free = free and not (bar and Shared(bar, try))
			for _, q in ipairs(Mover.Pieces()) do free = free and not Shared(q.box, try) end
			if free or not b then b = try end
			if free then break end
		end
	elseif (one or resting) and box and showing and not held then
		Say_(L["Drag this for one card"])
		h = S.tagHigh
		local mine = tagged and Mover.Cards() and Mover.Cards().Card(tagged)
		local y = (box[3] + box[4]) / 2
		local x = mine and mine.side == "left" and box[1] - 6 - w or box[2] + 6
		-- By a row it is under it, where it covers no word.
		if mine and mine.side ~= "left" and mine.side ~= "right" then
			x, y = (box[1] + box[2]) / 2 - w / 2, Mover.Outline(Mover.Find("g:" .. tagged))[3] - 6 - h / 2
		end
		b = { x, x + w, y - h / 2, y + h / 2 }
	elseif corner and showing and not held and not Mover.Asking() and over_ and over_.part == "corner" then
		Say_(L["Drag to resize"])
		h = S.tagHigh
		local q = Mover.Find(over_.id)
		local o, d = Mover.Outline(q), over_.dir
		local x, y = d[1] < 0 and o[1] - 18 - w or o[2] + 44, d[2] < 0 and o[3] - 14 or o[4] + 14
		b = { x, x + w, y - h / 2, y + h / 2 }
		cornerUp = true
	end
	-- Read once, it is known.
	if cornerUp and not (over_ and over_.part == "corner") then
		Told().moveCorner, corner, cornerUp = true, false, false
	end
	local tools = Mover.ToolsBox()
	if b and tools and text and p and Shared(tools, b) then b = nil end
	pill:SetShown(b ~= nil)
	if not b then return end
	oneUp = oneUp or one and not p and not cornerUp
	local sw = Mover.Screen()
	if sw then
		local by = math.max(0, -sw / 2 + 8 - b[1]) - math.max(0, b[2] - sw / 2 + 8)
		b[1], b[2] = b[1] + by, b[2] + by
	end
	Lay(pill, b)
	pill.plate:Fit(w, h)
	pill:SetAlpha(Fresh("pill", 0.16))
end

---------------------------------------------------------------------------
-- all of it
---------------------------------------------------------------------------

-- What is not concerned stands back. `bright`: { [group] = true }, or by the id of a thing.
local function StandBack(share, bright)
	for _, p in ipairs(Mover.Pieces()) do
		if p.thing and p.thing.fade then
			faded[p.thing] = true
			p.thing.fade(Mover.Toward("thing " .. p.id, bright[p.id] and 1 or share, 0.12))
		end
	end
end

-- The groups that lie over all that stands back: what is chosen, or in the hand.
local function Tops(held, chosen)
	local p = held and held.piece or chosen
	return p and (p.set or p.group and { [p.group] = true }) or nil
end

-- The arrows beside the pointer while a corner or a side would be, or is, drawn.
function Mover.PaintArrows()
	local held, over_ = Mover.Held(), Mover.over
	local dir = nil
	if held then dir = held.dir elseif not Mover.Trying() and not Mover.Asking() and over_ then dir = over_.dir end
	arrows:SetShown(dir ~= nil)
	if not dir then return end
	-- The picture has a level pair, and one from upper left to lower right.
	local l, r = 0, 0.5
	if type(dir) == "table" then
		l, r = 0.5, 1
		if dir[1] * dir[2] > 0 then l, r = r, l end
	end
	for _, t in ipairs({ arrows.dark, arrows.white }) do
		local top = t == arrows.dark and 0.5 or 0
		if dir == "bottom" then t:SetTexCoord(l, top + 0.5, r, top + 0.5, l, top, r, top) else t:SetTexCoord(l, r, top, top + 0.5) end
	end
	arrows.dir = dir
	Mover.MoveArrows()
end
function Mover.MoveArrows()
	local x, y = Mover.Pointer()
	if not (x and arrows and arrows:IsShown()) then return end
	arrows:ClearAllPoints()
	arrows:SetPoint("CENTER", UIParent, "CENTER", x + 24, y + 4)
end

function Mover.PaintArt(held, chosen, pointed, tagged, pointedId)
	if not art then return end
	local list, holes_, land, red_ = {}, {}, {}, {}
	local cards = Mover.Cards()
	local about, text, onto, lightOn, lightBy, guideBox, plainBox
	local soft, icons = {}, {}
	local showing = Mover.Trying() == false
	seen = {}
	local bright, share, only = {}, 1, nil
	local function Red(p)
		local red, bar, shared, words = Mover.Clash(p)
		for _, b in ipairs(shared) do red_[#red_ + 1] = b end
		for _, b in ipairs(words) do soft[#soft + 1] = b end
		return red, #red > 0 or bar
	end
	-- The one card that is meant, not all of its group.
	local function RedOf(c) return { box = Mover.Grown(Mover.CellBox(c), 5), red = true } end
	-- The groups of a piece are not among what stands back.
	local function Bright(q)
		bright[q.id] = true
		if q.group and not q.key then bright[q.group] = true end
		for i in pairs(q.set or {}) do bright[i] = true end
	end
	if held and showing then
		local p, into = held.piece, held.into
		share = S.rest
		if held.part == "piece" then
			local dx, dy = held.x - p.x, held.y - p.y
			local at = { id = p.id, group = p.group, set = p.set, cells = {}, box = Moved(p.box, dx, dy) }
			local mine = p.single and p.group ~= nil
			for i, c in ipairs(p.cells) do
				at.cells[i] = { c[1] + dx, c[2] + dy, c[3], c[4], clicks = c.clicks, word = not mine and c.word and Moved(c.word, dx, dy) or nil }
				-- Where it was, until it is let go.
				if not (into and into.own) then holes_[i] = { c[1] - c[3], c[1] + c[3], c[2] - c[4], c[2] + c[4] } end
			end
			local red, on = {}, false
			if not into then red, on = Red(at) end
			guideBox, plainBox = at.box, { held.x - p.w / 2, held.x + p.w / 2, held.y - p.h / 2, held.y + p.h / 2 }
			local box = Moved(Mover.Outline(p), dx, dy)
			-- Picked up: how much of it is done.
			local up = Mover.Value("lift", 1)
			if p.single and p.group then
				-- A card in the hand is a little larger, and wears its own white edge.
				local by = p.w * (1 + (S.lift - 1) * up) / 2
				box = { held.x - by, held.x + by, held.y - by, held.y + by }
			end
			if into then
				list[1] = { box = Mover.Seen("into", into.word, Mover.Grown(into.out, OUT), LINE), fill = S.fillTaking, glow = true, alpha = Fresh("into " .. into.to) }
				land = into.land
			end
			-- Where the hand is, this frame.
			Mover.Place("lead", "hand", box)
			seen.lead = true
			list[#list + 1] = { box = box, tight = p.single == true and p.group ~= nil, held = up, red = on, fill = not p.single and S.fillChosen or nil }
			for _, c in ipairs(red) do list[#list + 1] = RedOf(c) end
			lightOn, lightBy = into and into.out or box, into and "into " .. into.to or "hand"
			Bright(p)
			if into then bright[into.to] = true end
		else
			local now = Mover.Find(held.id)
			if now then
				local red, on = Red(now)
				-- The hand draws a corner; a side turns the group, whose cards travel.
				if held.part == "corner" then Mover.Place("lead", now.id, Mover.Outline(now)) end
				seen.lead = true
				list[1] = { box = Mover.Seen("lead", now.id, Mover.Outline(now), LINE), grips = now.by.Size(now) ~= nil, sides = now.sides, grip = held.part == "corner" and held.dir or nil,
					side = held.part == "side" and held.dir or nil, red = on, glow = true, fill = not now.key and S.fillChosen or nil }
				for _, c in ipairs(red) do list[#list + 1] = RedOf(c) end
				lightOn, lightBy = now.box, now.id
				Bright(now)
			end
		end
		bright[p.id] = true
	elseif showing then
		local lead, other = Mover.Lead()
		-- While it is asked whether to keep the changes there is nothing to take hold of.
		local asking = Mover.Asking()
		if chosen then share = S.rest elseif Mover.Opening() then share = S.first end
		-- Pointing at one card of the chosen group, the outline is that card's alone, and the
		-- light stays on the group.
		local on_ = chosen or Mover.Rested()
		lightOn, lightBy = on_ and on_.box, on_ and on_.id
		-- A visit's first outline waits for the cards, unless the pointer is on something.
		if not Mover.Opening() then
			for _, name in ipairs({ "show lead", "pool", "draw" }) do Mover.End(name) end
		end
		only = lead and lead.key and lead.id == pointedId and lead.key or nil
		local drawn = {}
		local over_ = Mover.over or {}
		for _, p in ipairs({ lead or false, other or false }) do
			if p then
				local red, on = Red(p)
				local first = p == lead
				drawn[p.id] = true
				local mine = first and over_.id == p.id
				local box, much = Mover.Outline(p), nil
				if first then
					box, much = Mover.Seen("lead", p.id, box, LINE), Fresh("lead")
					box = Mover.Grown(Moved(box, Mover.Aside("line"), 0), Mover.Value("draw", 0))
				else
					much = Fresh("other " .. p.id)
				end
				list[#list + 1] = { box = box, alpha = much, held = first and Mover.Value("settle", 0) or nil, red = on, grips = first and not asking and p.by.Size(p) ~= nil, sides = not asking and chosen and p.id == chosen.id and p.sides or nil,
					grip = mine and over_.part == "corner" and over_.dir or nil, side = mine and over_.part == "side" and over_.dir or nil,
					fill = first and not p.key and not p.set and (chosen and S.fillChosen or S.fill) or nil, glow = first and chosen ~= nil }
				if not about and on then
					about, onto = p, red
					text = #red > 0 and L["The one on top takes the click"] or L["Clicks here will not reach your bar"]
				end
				for _, c in ipairs(red) do
					if not drawn[c] then
						drawn[c] = true
						list[#list + 1] = RedOf(c)
					end
				end
				-- Of several chosen together each has a thin line of its own.
				for _, key in ipairs(p.set and p.names or {}) do
					local q = Mover.Find("g:" .. key)
					list[#list + 1] = { box = Mover.Grown(q.box, 5), alpha = S.each, fill = S.fillChosen }
				end
			end
		end
		for _, p in ipairs({ chosen or false, not chosen and pointed or false }) do
			if p then Bright(p) end
		end
	end
	DimTo(showing and 1 or 0, TRY)
	PaintLight(lightOn, lightBy)
	-- What the button under the pointer would make of the group, or of them all: the outline
	-- and the cards where they would stand, the present ones standing back; red where it would
	-- still cover something.
	local would = showing and not (held or Mover.Rope() or Mover.Asking()) and Mover.Previewed()
	if would then
		-- What stays stays as it is; what would go is faint where it is now.
		share, bright, soft, red_, text = S.foresee, {}, {}, {}, nil
		for _, q in ipairs(Mover.Pieces()) do Bright(q) end
		for _, o in ipairs(list) do o.alpha, o.grips, o.sides, o.fill, o.glow = S.foresee, nil, nil, nil, nil end
		for _, q in ipairs(would) do
			if not q.still then
				local on = false
				for _, c in ipairs(q.cells) do bright[cards.GroupOf(c.key)] = nil end
				if q.id then _, on = Red(q) end
				list[#list + 1] = { box = q.box, red = on, alpha = 0.9 * Fresh("would") }
				for _, b in ipairs(q.icons) do icons[#icons + 1] = b end
			end
		end
		land = icons
	end
	-- The box the hand draws round pieces.
	local rope = showing and Mover.Rope()
	if rope and rope[3] then
		list[#list + 1] = { box = { math.min(rope[1], rope[3]), math.max(rope[1], rope[3]), math.min(rope[2], rope[4]), math.max(rope[2], rope[4]) }, fill = S.rope, rope = true }
	end
	Mover.outlined = {}
	for i, o in ipairs(list) do Mover.outlined[i] = o end
	-- What was let go of still comes down to its place, the shadow closing under it.
	local flying, fx, fy, left
	if cards and showing and not held then flying, fx, fy, left = cards.Flight() end
	if flying then
		local by = cards.Card(flying).cell * (1 + (S.lift - 1) * left) / 2
		list[#list + 1] = { box = { fx - by, fx + by, fy - by, fy + by }, tight = true, held = left, alpha = left }
	end
	-- An outline that is about nothing any more goes as it stood.
	if seen.lead then
		last = list[1]
		Mover.End("gone")
	else
		if there.lead then
			Mover.Gone("lead")
			Mover.Glide("gone", 1, 0, 0.10, "in", 0, true)
		end
		local much = Mover.Value("gone", 0)
		if last and much > 0 then list[#list + 1] = { box = last.box, grips = last.grips, sides = last.sides, alpha = much } end
	end
	if not (held and held.into) then Mover.Gone("into") end
	-- The tag, white once it is what the outline is about.
	if not tagged and chosen and chosen.key then tagged = chosen.key end
	if would or rope or Mover.Asking() then tagged = nil end
	local box, worded
	if not held and showing and tagged then box, worded = Mover.TagBox(tagged) end
	if box and cards then
		-- Not beside a card that is still on its way there.
		local at, x, y = cards.Card(tagged), cards.Now(tagged)
		if tagged == flying or math.abs(at.x - x) + math.abs(at.y - y) > 8 then box = nil end
	end
	-- Nor under a word the number stands for.
	local numbered = held and held.part == "corner" and held.piece or note and Mover.Find(note.id)
	PaintShadows(held, flying, { [box and worded and tagged or 0] = true, [numbered and numbered.single and numbered.first or 0] = true })
	for i, o in ipairs(list) do PaintOutline(i, o) end
	for i = #list + 1, #outlines do
		outlines[i]:Hide()
		outlines[i].back:Hide()
	end
	local low = Mover.LEVEL.art - 10
	Squares(holes, holes_, art, low, Hole)
	Squares(landings, land, art, low, Landing, function(s, b)
		s.icon:SetTexture(cards and cards.Icon(b.key))
		s:SetAlpha(Fresh("land"))
	end)
	for _, b in ipairs(soft) do red_[#red_ + 1] = { b[1], b[2], b[3], b[4], word = true } end
	Squares(patches, red_, over, Mover.LEVEL.over, Patch, function(s, b) s.fill:SetAlpha(b.word and S.patchWord / S.patch or 1) end)
	for i, at in ipairs({ held and held.gx or false, held and held.gy or false }) do
		local way, mark, pair = nil, nil, nil
		if at and guideBox then way, mark, pair = Way(i, at, guideBox, i == 1 and held.wx or held.wy, plainBox) end
		Guide(i, way, mark)
		Guide(i + 2, pair)
	end
	Tell(about, text, onto)
	tag:SetShown(box ~= nil)
	if box then
		Lay(tag, box)
		tag:SetAlpha(Fresh("tag " .. tagged))
		tag:Wide(box[2] - box[1], box[4] - box[3])
		tag.text:SetText(worded and cards.Card(tagged).name or "")
		local on = pointedId == "c:" .. tagged or chosen ~= nil and chosen.key == tagged
		tag.plate:Wear(on and "bright" or "raised")
		local c = on and S.ink or S.tag[2]
		tag.text:SetTextColor(c[1], c[2], c[3])
		-- By the word, or in the middle of a plate that is all grip.
		for k, t in ipairs(tag.inks) do
			t:SetVertexColor(c[1], c[2], c[3])
			t:ClearAllPoints()
			local across, down = 4 * ((k - 1) % 2), 4 * (math.floor((k - 1) / 2) - 1)
			if worded then t:SetPoint("CENTER", tag, "LEFT", 11 + across, down) else t:SetPoint("CENTER", tag, "CENTER", down, across - 2) end
		end
		tag.on = on
	end
	-- Rested on, it says what it is for.
	local at_ = box and (Mover.over or {}).part == "tag" and tagged or nil
	if at_ ~= onTag then onTag, tagSince = at_, at_ and _G.GetTime() or nil end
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
	PaintShine(showing)
	PaintPill(showing, held, tag:IsShown() and box or nil, tagged, onTag and _G.GetTime() - tagSince >= TOLD)
	Mover.PaintArrows()
	StandBack(share, bright)
	Mover.PaintWarm()
	there = seen
	Mover.TogetherOver()
	if cards then
		cards.Look({ only = only, tag = box and worded and tagged or nil, top = would == nil and Tops(held, chosen) or nil, sized = sized, share = share, bright = bright, one = held and held.piece.key or chosen and chosen.key or nil,
			held = held and held.part == "piece" and held.piece or nil, x = held and held.x, y = held and held.y })
	end
end

-- For the tests: what is drawn now.
function Mover.Drawn()
	local out = { outlines = Mover.outlined or {}, holes = 0, landings = 0, patches = 0, shines = 0, words = 0, thick = thick, tag = tag and tag:IsShown() and tag or nil, arrows = arrows and arrows:IsShown() and arrows.dir or nil, land = landings,
		number = number and number:IsShown() and number.text:GetText() or nil, line = line and line:IsShown() and line.text:GetText() or nil, lineAt = line, drawn = outlines,
		numberAt = number, light = light and light.seen, pillAt = pill, pill = pill and pill:IsShown() and pill.text:GetText() or nil, dark = light, landing = landings[1], dimmed = dimTo }
	for _, s in ipairs(glints) do if s:IsShown() then out.shines = out.shines + 1 end end
	for _, s in ipairs(holes) do if s:IsShown() then out.holes = out.holes + 1 end end
	for _, s in ipairs(landings) do if s:IsShown() then out.landings = out.landings + 1 end end
	for _, s in ipairs(blots) do if s:IsShown() then out.words = out.words + 1 end end
	for _, s in ipairs(patches) do if s:IsShown() then out.patches = out.patches + 1 end end
	if guides then
		out.gx = guides[1]:IsShown() and guides[1].way and guides[1] or nil
		out.gy = guides[2]:IsShown() and guides[2].way and guides[2] or nil
		out.evenX, out.evenY = guides[3]:IsShown() and guides[3].way and guides[3] or nil, guides[4]:IsShown() and guides[4].way and guides[4] or nil
	end
	return out
end
