-- Manners -- what the move screen draws round the pieces (Move.lua says what is held,
-- chosen and pointed at): the game a little dimmed, white outlines with their corners and
-- sides, the tag, the empty places, where a card will land, the guide lines and one number.
--
-- White belongs to the hand; gold is only a card's own edge, a guide line and Done. Red is
-- where two pieces overlap, or one covers a button of the action bars.
-- Rectangles and text only, all of it on plain frames, out of a fight only.

local _, ns = ...
local L = ns.L
local Mover = assert(ns.Mover, "Move.lua loads first")
local STANDARD_TEXT_FONT = _G.STANDARD_TEXT_FONT

local DARK, WHITE, RED, GOLD = { 0.043, 0.063, 0.110 }, { 1, 1, 1 }, { 0.878, 0.322, 0.247 }, { 0.941, 0.761, 0.341 }
Mover.DARK, Mover.GOLD = DARK, GOLD
local OUT = Mover.OUT
-- How dark the game behind is, and how long that takes.
local DIM, FADE, NOTE = 0.42, 0.15, 0.8
local GRIP, GRIP_HELD, DASH, DASH_LONG = 12, 16, 7, 34
local TAG_HIGH, TAG_PAD, WORD = 24, 6, 15
-- The frames' levels: the glass, the outlines, what is held (Placement.lua), its own outline,
-- the bar (MoveBar.lua) and what is said by the hand.
Mover.LEVEL = { glass = 1, art = 20, held = 100, over = 130, bar = 200, say = 220 }

local dim, glass, art, over
local outlines, holes, landings = {}, {}, {}
local tag, number, line, guides
local dimTo = 0
local note
-- The game's action buttons that are on the screen (Bars).
local bars

local function Solid(parent, layer, c, a, sub)
	local t = parent:CreateTexture(nil, layer, nil, sub)
	t:SetColorTexture(c[1], c[2], c[3], a or 1)
	return t
end
Mover.Solid = Solid

function Mover.Text(parent, size, c, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetFont(STANDARD_TEXT_FONT, size, "")
	fs:SetTextColor(c[1], c[2], c[3])
	fs:SetJustifyH(justify or "CENTER")
	fs:SetWordWrap(false)
	return fs
end

function Mover.Wide(fs)
	local w = fs:GetStringWidth()
	return type(w) == "number" and math.ceil(w) or 0
end

-- A frame's four edges, `thick`, drawn `out` outside it.
function Mover.Edges(frame, c, a, thick, out, layer, sub)
	local e = {}
	for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT", 0 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0 }, { "TOPLEFT", "BOTTOMLEFT", 1 },
		{ "TOPRIGHT", "BOTTOMRIGHT", 1 } }) do
		local t = Solid(frame, layer or "BORDER", c, a, sub)
		local function At(point) return point:find("LEFT") and -out or out, point:find("TOP") and out or -out end
		t:SetPoint(side[1], frame, side[1], At(side[1]))
		t:SetPoint(side[2], frame, side[2], At(side[2]))
		if side[3] == 1 then t:SetWidth(thick) else t:SetHeight(thick) end
		e[i] = t
	end
	return e
end
local Edges = Mover.Edges

local function Colour(list, c, a)
	for _, t in ipairs(list) do t:SetColorTexture(c[1], c[2], c[3], a or 1) end
end
Mover.Tint = Colour

-- A frame over the box { left, right, bottom, top }, from the middle of the screen.
local function Lay(f, b)
	f:ClearAllPoints()
	f:SetPoint("CENTER", UIParent, "CENTER", (b[1] + b[2]) / 2, (b[3] + b[4]) / 2)
	f:SetSize(math.max(1, b[2] - b[1]), math.max(1, b[4] - b[3]))
	f:Show()
end

local function Plain(parent, level)
	local f = CreateFrame("Frame", nil, parent)
	f:SetFrameLevel(level)
	f:EnableMouse(false)
	return f
end

---------------------------------------------------------------------------
-- the frames
---------------------------------------------------------------------------

local function Grip(parent)
	local g = { black = Solid(parent, "OVERLAY", { 0, 0, 0 }, 1, 1), white = Solid(parent, "OVERLAY", WHITE, 1, 2) }
	function g:Put(show, point, w, h)
		self.black:SetShown(show)
		self.white:SetShown(show)
		if not show then return end
		self.white:ClearAllPoints()
		self.white:SetPoint("CENTER", parent, point, 0, 0)
		self.white:SetSize(w, h)
		self.black:ClearAllPoints()
		self.black:SetPoint("CENTER", parent, point, 0, 0)
		self.black:SetSize(w + 2, h + 2)
	end
	return g
end

local POINTS = { { -1, 1, "TOPLEFT" }, { 1, 1, "TOPRIGHT" }, { -1, -1, "BOTTOMLEFT" }, { 1, -1, "BOTTOMRIGHT" } }

-- An outline is laid on the middle of its white line.
local function Outline(n)
	local o = outlines[n]
	if o then return o end
	o = Plain(art, Mover.LEVEL.art + n)
	o.dark = Edges(o, { 0, 0, 0 }, 0.6, 1, 2, "BORDER")
	o.white = Edges(o, WHITE, 1, 2, 1, "ARTWORK")
	o.grips = {}
	for i = 1, 4 do o.grips[i] = Grip(o) end
	o.right, o.bottom = Grip(o), Grip(o)
	outlines[n] = o
	return o
end

local function Square(list, n, dress)
	local s = list[n]
	if not s then
		s = Plain(art, Mover.LEVEL.art - 10)
		s.fill = Solid(s, "BACKGROUND", WHITE, 1)
		s.fill:SetAllPoints(s)
		dress(s)
		list[n] = s
	end
	return s
end
local function Hole(s)
	s.fill:SetColorTexture(0.04, 0.055, 0.09, 0.45)
	Edges(s, WHITE, 0.35, 1, 0)
end
local function Landing(s)
	s.fill:SetColorTexture(1, 1, 1, 0.18)
	Edges(s, WHITE, 1, 2, 0)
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

local function Build()
	dim = CreateFrame("Frame", "MannersMoveDim", UIParent)
	dim:SetAllPoints(UIParent)
	dim:SetFrameStrata("FULLSCREEN")
	dim:EnableMouse(false)
	Solid(dim, "BACKGROUND", { 0, 0, 0 }, DIM):SetAllPoints(dim)
	dim:SetAlpha(0)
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
	guides = { Solid(over, "ARTWORK", GOLD, 0.9), Solid(over, "ARTWORK", GOLD, 0.9) }
	guides[1]:SetWidth(1)
	guides[2]:SetHeight(1)
	tag = Plain(glass, Mover.LEVEL.art + 30)
	tag:SetHeight(TAG_HIGH)
	tag.fill = Solid(tag, "BACKGROUND", DARK)
	tag.fill:SetAllPoints(tag)
	Edges(tag, WHITE, 1, 1, 0)
	tag.text = Mover.Text(tag, WORD, WHITE)
	tag.text:SetPoint("CENTER", tag, "CENTER", 0, 0)
	tag.text:SetText(L["Only this"])
	number = Plain(glass, Mover.LEVEL.say)
	Solid(number, "BACKGROUND", DARK):SetAllPoints(number)
	number.text = Mover.Text(number, 20, WHITE)
	number.text:SetPoint("CENTER", number, "CENTER", 0, 0)
	line = Plain(glass, Mover.LEVEL.say)
	Solid(line, "BACKGROUND", DARK):SetAllPoints(line)
	line.text = Mover.Text(line, WORD, WHITE)
	line.text:SetPoint("CENTER", line, "CENTER", 0, 0)
end

function Mover.ShowArt(on)
	if not dim then
		if not on then return end
		Build()
	end
	dimTo = on and 1 or 0
	note, bars = nil, nil
	if on then
		dim:Show()
		glass:Show()
	else
		glass:Hide()
		Mover.HideBar()
	end
	dim:SetScript("OnUpdate", Fade)
end
function Mover.Glass() return glass end
function Mover.Dim() return dim end

---------------------------------------------------------------------------
-- the tag
---------------------------------------------------------------------------

-- Where the tag of a card is: exactly where its word was, growing away from its card, in a
-- row both ways.
function Mover.TagBox(key)
	local card = Mover.Cards() and Mover.Cards().Card(key)
	if not (card and tag) then return nil end
	local w = math.max(Mover.Wide(tag.text) + 2 * TAG_PAD, card.room - 1)
	local half, gap = card.cell / 2, card.gap
	if card.side == "left" then return { card.x - half - gap - w, card.x - half - gap, card.y - TAG_HIGH / 2, card.y + TAG_HIGH / 2 } end
	if card.side == "right" then return { card.x + half + gap, card.x + half + gap + w, card.y - TAG_HIGH / 2, card.y + TAG_HIGH / 2 } end
	if card.side == "over" then return { card.x - w / 2, card.x + w / 2, card.y + half + gap, card.y + half + gap + TAG_HIGH } end
	return { card.x - w / 2, card.x + w / 2, card.y - half - gap - TAG_HIGH, card.y - half - gap }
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

-- Whether a cell of the piece that takes a click is over one of them.
local function OnBar(p)
	for _, b in ipairs(Bars()) do
		for _, c in ipairs(p.cells) do
			if c.clicks and c[1] - c[3] < b[2] and c[1] + c[3] > b[1] and c[2] - c[4] < b[4] and c[2] + c[4] > b[3] then return true end
		end
	end
	return false
end

-- The pieces that take a click this one takes too, and whether it covers an action button.
function Mover.Clash(p)
	local out = {}
	for _, q in ipairs(Mover.Pieces()) do
		if q.id ~= p.id and not (p.group and q.group == p.group) then
			local on = false
			for _, a in ipairs(p.cells) do
				for _, b in ipairs(q.cells) do
					if a.clicks and b.clicks and math.abs(a[1] - b[1]) < a[3] + b[3] - 0.5 and math.abs(a[2] - b[2]) < a[4] + b[4] - 0.5 then on = true end
				end
			end
			if on then out[#out + 1] = q end
		end
	end
	return out, OnBar(p)
end

---------------------------------------------------------------------------
-- painting
---------------------------------------------------------------------------

-- `o`: { box, grips, sides, red, tight, grip (the one held) }.
local function PaintOutline(n, o)
	local f = Outline(n)
	local by = o.tight and 1 or OUT + 1
	Lay(f, { o.box[1] - by, o.box[2] + by, o.box[3] - by, o.box[4] + by })
	f:SetFrameLevel(o.tight and Mover.LEVEL.held - 10 or Mover.LEVEL.art + n)
	Colour(f.white, o.red and RED or WHITE)
	f.red = o.red == true
	for i, at in ipairs(POINTS) do
		local mine = o.grip and o.grip[1] == at[1] and o.grip[2] == at[2]
		local side = mine and GRIP_HELD or GRIP
		f.grips[i]:Put(o.grips == true, at[3], side, side)
	end
	f.right:Put(o.sides ~= nil and o.sides.right == true, "RIGHT", DASH, DASH_LONG)
	f.bottom:Put(o.sides ~= nil and o.sides.bottom == true, "BOTTOM", DASH_LONG, DASH)
	-- A held card's shadow.
	if o.tight and not f.shadow then
		f.shadow = Solid(f, "BACKGROUND", { 0, 0, 0 }, 0.4)
		f.shadow:SetPoint("TOPLEFT", f, "TOPLEFT", 5, -8)
		f.shadow:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 5, -8)
	end
	if f.shadow then f.shadow:SetShown(o.tight == true) end
end

local function Squares(list, boxes, dress)
	for i, b in ipairs(boxes) do Lay(Square(list, i, dress), b) end
	for i = #boxes + 1, #list do list[i]:Hide() end
end

-- A number (or a word) beside a corner of a box, kept on the screen.
local function Say(text, box, dir)
	number.text:SetText(text)
	local w, h = math.max(42, Mover.Wide(number.text) + 16), 28
	local sw, sh = Mover.Screen()
	local x = dir[1] < 0 and box[1] - OUT - 14 - w / 2 or box[2] + OUT + 14 + w / 2
	local y = dir[2] < 0 and box[3] - OUT or box[4] + OUT
	if sw then
		x = math.max(-sw / 2 + w / 2, math.min(sw / 2 - w / 2, x))
		y = math.max(-sh / 2 + h / 2, math.min(sh / 2 - h / 2, y))
	end
	Lay(number, { x - w / 2, x + w / 2, y - h / 2, y + h / 2 })
end

function Mover.SizeText(size, percent)
	if percent then return ("%d%%"):format(math.floor(size * 100 + 0.5)) end
	return tostring(math.floor(size + 0.5))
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
	end
end

local function Guide(gx, gy)
	local sw, sh = Mover.Screen()
	guides[1]:SetShown(gx ~= nil)
	guides[2]:SetShown(gy ~= nil)
	if gx then
		guides[1]:ClearAllPoints()
		guides[1]:SetPoint("CENTER", UIParent, "CENTER", gx, 0)
		guides[1]:SetHeight(sh or 1)
	end
	if gy then
		guides[2]:ClearAllPoints()
		guides[2]:SetPoint("CENTER", UIParent, "CENTER", 0, gy)
		guides[2]:SetWidth(sw or 1)
	end
end

-- What a piece is told of itself: one line under it, over it at the foot of the screen.
local function Tell(p, text)
	line:SetShown(text ~= nil)
	if not text then return end
	line.text:SetText(text)
	local w, sw, sh = Mover.Wide(line.text) + 2 * TAG_PAD, Mover.Screen()
	local x, y = (p.box[1] + p.box[2]) / 2, p.box[3] - OUT - 8 - TAG_HIGH / 2
	if sw then
		x = math.max(-sw / 2 + w / 2, math.min(sw / 2 - w / 2, x))
		if y - TAG_HIGH / 2 < -sh / 2 then y = p.box[4] + OUT + 8 + TAG_HIGH / 2 end
	end
	Lay(line, { x - w / 2, x + w / 2, y - TAG_HIGH / 2, y + TAG_HIGH / 2 })
end

function Mover.PaintArt(held, chosen, pointed, tagged, pointedId)
	if not art then return end
	local list, holes_, land = {}, {}, {}
	local cards = Mover.Cards()
	local about, text
	local showing = Mover.Trying() == false
	if held and showing then
		local p, into = held.piece, held.into
		if held.part == "piece" then
			local dx, dy = held.x - p.x, held.y - p.y
			local at = { id = p.id, group = p.group, cells = {}, box = { p.box[1] + dx, p.box[2] + dx, p.box[3] + dy, p.box[4] + dy } }
			for i, c in ipairs(p.cells) do
				at.cells[i] = { c[1] + dx, c[2] + dy, c[3], c[4], clicks = c.clicks }
				-- Where it was, until it is let go.
				if not (into and into.own) then holes_[i] = { c[1] - c[3], c[1] + c[3], c[2] - c[4], c[2] + c[4] } end
			end
			local red, bar = {}, false
			if not into then red, bar = Mover.Clash(at) end
			local box = at.box
			if p.single then box = { held.x - p.w / 2, held.x + p.w / 2, held.y - p.h / 2, held.y + p.h / 2 } end
			if into then
				list[1] = { box = into.box }
				land = into.land
			end
			list[#list + 1] = { box = box, tight = p.single, red = #red > 0 or bar }
			for _, q in ipairs(red) do list[#list + 1] = { box = q.box, red = true } end
		else
			local now = Mover.Find(held.id)
			if now then
				local red, bar = Mover.Clash(now)
				list[1] = { box = now.box, grips = now.by.Size(now) ~= nil, sides = now.sides, grip = held.part == "corner" and held.dir or nil,
					red = #red > 0 or bar }
				for _, q in ipairs(red) do list[#list + 1] = { box = q.box, red = true } end
			end
		end
	elseif showing then
		-- Pointing at one card of the chosen group, the outline is that card's alone.
		if chosen and pointed and pointed.key and not chosen.key and pointed.group == chosen.group then chosen = nil end
		if pointed and chosen and pointed.id == chosen.id then pointed = nil end
		local drawn = {}
		for _, p in ipairs({ chosen or false, pointed or false }) do
			if p then
				local red, bar = Mover.Clash(p)
				drawn[p.id] = true
				list[#list + 1] = { box = p.box, grips = p.by.Size(p) ~= nil, sides = p.sides, red = #red > 0 or bar }
				if not about and (#red > 0 or bar) then
					about = p
					text = #red > 0 and L["The one on top takes the click"] or L["Clicks here will not reach your bar"]
				end
				for _, q in ipairs(red) do
					if not drawn[q.id] and not (chosen and q.id == chosen.id) and not (pointed and q.id == pointed.id) then
						drawn[q.id] = true
						list[#list + 1] = { box = q.box, red = true }
					end
				end
			end
		end
	end
	for i, o in ipairs(list) do PaintOutline(i, o) end
	for i = #list + 1, #outlines do outlines[i]:Hide() end
	Mover.outlined = list
	Squares(holes, holes_, Hole)
	Squares(landings, land, Landing)
	Guide(held and held.gx, held and held.gy)
	Tell(about, text)
	-- The tag, white once it is what the outline is about.
	local box = not held and showing and tagged and Mover.TagBox(tagged)
	tag:SetShown(box ~= nil and box ~= false)
	if box then
		Lay(tag, box)
		local on = pointedId == "c:" .. tagged or chosen ~= nil and chosen.key == tagged
		Colour({ tag.fill }, on and WHITE or DARK)
		local c = on and DARK or WHITE
		tag.text:SetTextColor(c[1], c[2], c[3])
		tag.on = on
	end
	-- The number.
	local p = note and Mover.Find(note.id)
	if held and held.part == "corner" and held.size then
		local now = Mover.Find(held.id) or held.piece
		local _, _, _, _, percent = now.by.Size(now)
		Say(held.limited and L["Largest that fits"] or Mover.SizeText(held.size, percent), now.box, held.dir)
	elseif p and showing then
		local _, _, _, _, percent = p.by.Size(p)
		Say(note.limited and L["Largest that fits"] or Mover.SizeText(note.size, percent), p.box, { 1, 1 })
	else
		number:Hide()
	end
	if cards then
		-- The rest of a group fades round the one card the outline is about.
		local only = not held and showing and pointedId and pointedId:match("^c:(.*)$") or nil
		cards.Look({ only = only, tag = box and tagged or nil, held = held and held.part == "piece" and held.piece or nil })
	end
end

-- For the tests: what is drawn now.
function Mover.Drawn()
	local out = { outlines = Mover.outlined or {}, holes = 0, landings = 0, tag = tag and tag:IsShown() and tag or nil,
		number = number and number:IsShown() and number.text:GetText() or nil, line = line and line:IsShown() and line.text:GetText() or nil }
	for _, s in ipairs(holes) do if s:IsShown() then out.holes = out.holes + 1 end end
	for _, s in ipairs(landings) do if s:IsShown() then out.landings = out.landings + 1 end end
	if guides then
		out.gx = guides[1]:IsShown() and guides[1] or nil
		out.gy = guides[2]:IsShown() and guides[2] or nil
	end
	return out
end
