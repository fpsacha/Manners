-- Manners: Combat -- the small screen at the head of the Fight page (FightPage.lua): the hall's
-- cloth in shade, a timber floor with one light, your own character with its back to you, and
-- your cards where they stand on the real screen (Groups.placed), each with its icon, its frame
-- and its word. Everything is drawn a little larger than its share of the real screen, so that
-- an icon can be known and a word read; a group so near the edge that its words would be cut
-- slides in until they fit.
--
-- A click on a card chooses its group, a click beside the groups lets go of it. In the group that
-- is chosen, and where there is only one, a card is dragged to another place of its group, or
-- clicked and moved by the two arrows.
--
-- Plain frames all, nothing secure, and nothing runs but the drag of a card.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local W = assert(ns.WindowWidgets, "Manners options window is missing")
local L = ns.L
local T = W.Theme
local Card, Moments, Words = ns.MomentCard, ns.Moments, ns.CardWords
local Groups = Moments.Groups

local Stage = {}
Moments.Stage = Stage

-- How much larger than its share a card is drawn, at the most and at the least: as large as
-- leaves the groups clear of each other. Smaller only where a group would not fit the picture.
-- A word is never smaller than LEAST.
local LARGE, SMALL, TINY, LEAST = 1.45, 0.85, 0.30, 13
-- From a card to its word beside it and under it; from the edge of the picture to a group.
local BESIDE, UNDER, EDGE = 6, 3, 12
-- How far outside its cards the line round a chosen group stands.
local ROUND = 8
local FLOOR, FEET, HEAD = 0.70, 0.845, 0.13

-- An icon for a picture, a card's name and the word it lights with.
local function Face(key) return Moments.FaceOf(key) end

---------------------------------------------------------------------------
-- where everything stands
---------------------------------------------------------------------------

-- The word a card says here, and the shorter one in place of a name.
local function Says(key)
	local _, _, word, row = Face(key)
	return word or "", ns.OwnTile.Would(row or {}) and L["Buff"] or nil
end

-- Group `i`, whose place Groups.placed says, `z` times as large as its share: its cards from
-- the middle of the group, and what it covers. `keys`: another order, while one is dragged.
local function Stand(st, i, p, z, keys)
	local k = st.share * z
	keys = keys or p.keys
	local side = st.worded and (p.words or p.side or "under") or nil
	local lies = side == "under" or side == "over"
	local out = { i = i, k = k, side = side, cards = {} }
	local lines, order = {}, {}
	for n, spot in ipairs(p.spots) do
		local line = lines[spot[2]]
		if not line then
			line = {}
			lines[spot[2]], order[#order + 1] = line, spot[2]
		end
		line[#line + 1] = n
	end
	table.sort(order, function(a, b) return a > b end)
	local text, extra
	if side then
		local cards, apart = {}, lies and {} or nil
		for n, key in ipairs(keys) do
			local word, short = Says(key)
			cards[n] = { says = { word }, short = short }
		end
		for _, line in pairs(lies and lines or {}) do
			for at = 1, #line - 1 do apart[line[at]] = math.abs(p.spots[line[at + 1]][1] - p.spots[line[at]][1]) * k end
		end
		text = Words.Solve({ { cards = cards, apart = apart, high = st.high, least = LEAST, spread = 120, font = W.FontPath() } })[1]
		extra = text and text.extra
	end
	-- The lines from the top down, no nearer to each other than their words allow.
	local y, last = 0, nil
	for _, at in ipairs(order) do
		local line, high = lines[at], 0
		for _, n in ipairs(line) do
			local spot, words = p.spots[n], text and text[n]
			local cell = spot.cell * k
			local tall = words and lies and UNDER + math.ceil(words.tall * 1.2) or 0
			high = math.max(high, cell + tall)
		end
		y = last and math.max((last.at - at) * k, last.high + 3) + last.y or 0
		last = { at = at, high = high, y = y }
		for m, n in ipairs(line) do
			local spot, words = p.spots[n], text and text[n]
			local word = Says(keys[n])
			local x = spot[1] * k + (extra or 0) * (m - (#line + 1) / 2)
			out.cards[n] = { key = keys[n], x = x, y = y, cell = spot.cell * k, spot = spot, high = words and words.high,
				word = words and (words.said[word] or word) or nil }
			local c, half = out.cards[n], spot.cell * k / 2
			local l, r, t, b = x - half, x + half, y - half, y + half
			if words then
				local wide, tall = words.wide + 2, math.ceil(words.tall * 1.2)
				if side == "left" then l = l - BESIDE - wide elseif side == "right" then r = r + BESIDE + wide
				else
					l, r = math.min(l, x - wide / 2), math.max(r, x + wide / 2)
					if side == "under" then b = b + UNDER + tall else t = t - UNDER - tall end
				end
				c.wide = wide
			end
			out.l, out.r = math.min(out.l or l, l), math.max(out.r or r, r)
			out.t, out.b = math.min(out.t or t, t), math.max(out.b or b, b)
		end
	end
	-- The middle of its cards where the group's is, and then as far in as all of it asks.
	local gx, gy = st.w / 2 + p.x * st.share, st.h / 2 - p.y * st.share - y / 2
	out.x = math.max(EDGE - out.l, math.min(st.w - EDGE - out.r, gx))
	out.y = math.max(EDGE - out.t, math.min(st.h - EDGE - out.b, gy))
	return out
end

local function Apart(a, b, by)
	return a.x + a.r + by <= b.x + b.l or b.x + b.r + by <= a.x + a.l or a.y + a.b + by <= b.y + b.t or b.y + b.b + by <= a.y + a.t
end
local function RealApart(p, q)
	local a, b = p.box, q.box
	return a[2] <= b[1] or b[2] <= a[1] or a[4] <= b[3] or b[4] <= a[3]
end

-- All the groups, as large as leaves apart what is apart on the real screen.
local function Solve(st)
	local made
	for z = LARGE, TINY, -0.05 do
		local clear, whole = true, true
		made = {}
		for i, p in pairs(Groups.placed) do
			local g = Stand(st, i, p, z)
			made[i] = g
			whole = whole and g.r - g.l <= st.w - 2 * EDGE and g.b - g.t <= st.h - 2 * EDGE
		end
		for i, a in pairs(made) do
			for j, b in pairs(made) do
				if i < j and not Apart(a, b, 4) and RealApart(Groups.placed[i], Groups.placed[j]) then clear = false end
			end
		end
		st.z = z
		if whole and (clear or z < SMALL) then break end
	end
	return made or {}
end

---------------------------------------------------------------------------
-- a card
---------------------------------------------------------------------------

local function PutCard(st, b, x, y)
	b:ClearAllPoints()
	b:SetPoint("CENTER", st.frame, "TOPLEFT", x, -y)
end

-- `at`: its place in its group (Stand); `lit`: the one card shown as it lights.
local function Dress(st, b, group, at, lit)
	local icon, _, _ = Face(b.key)
	b.group, b.at = group.i, at
	b:SetSize(at.cell, at.cell)
	b.pic:SetSize(at.spot.cell, at.spot.cell)
	b.pic:SetScale(math.max(0.05, at.cell / at.spot.cell))
	b.art.icon:SetTexture(icon)
	b.art.icon:SetDesaturated(st.resting)
	b:SetAlpha(st.resting and 0.5 or 1)
	Card.Picture(b.art, st.worn, at.spot.size)
	b.glow:SetShown(lit and not st.resting)
	b.glow:SetSize(at.cell * 2.6, at.cell * 2.6)
	b.ring:SetShown(st.picked == b.key)
	b.word:SetShown(at.word ~= nil)
	b.dusk:SetShown(at.word ~= nil)
	if not at.word then return end
	b.word:SetFont(W.FontPath(), at.high, "")
	b.word:SetText(at.word)
	b.word:ClearAllPoints()
	if group.side == "left" then
		b.word:SetPoint("RIGHT", b, "LEFT", -BESIDE, 0)
	elseif group.side == "right" then
		b.word:SetPoint("LEFT", b, "RIGHT", BESIDE, 0)
	elseif group.side == "over" then
		b.word:SetPoint("BOTTOM", b, "TOP", 0, UNDER)
	else
		b.word:SetPoint("TOP", b, "BOTTOM", 0, -UNDER)
	end
	b.dusk:ClearAllPoints()
	b.dusk:SetPoint("TOPLEFT", b.word, "TOPLEFT", -18, 12)
	b.dusk:SetPoint("BOTTOMRIGHT", b.word, "BOTTOMRIGHT", 18, -12)
	b.word:SetJustifyH(group.side == "left" and "RIGHT" or group.side == "right" and "LEFT" or "CENTER")
end

-- The pointer from the picture's top left, in its own units.
local function Pointer(frame)
	local x, y = GetCursorPosition()
	local scale = frame:GetEffectiveScale() or 1
	return (tonumber(x) or 0) / scale - (frame:GetLeft() or 0), (frame:GetTop() or 0) - (tonumber(y) or 0) / scale
end

-- Whether the cards of this one's group may be put in another order now.
local function Orders(b)
	local st = b.stage
	local p = Groups.placed[b.group]
	return p ~= nil and #p.keys > 1 and not st.locked()
end

-- The cards of the group under way, each where `keys` has it, but for the one in the hand.
local function Spread(st)
	local group = Stand(st, st.moving, Groups.placed[st.moving], st.z, st.keys)
	for n, at in ipairs(group.cards) do
		local b = st.cards[st.keys[n]]
		if b ~= st.held then PutCard(st, b, group.x + at.x, group.y + at.y) end
		Dress(st, b, group, at, b.key == st.first)
	end
	st.spots = group
end

-- The card in the hand under the pointer, and the others round the place nearest to it.
local function Carry(b)
	local st = b.stage
	if st.held ~= b then return end
	local x, y = Pointer(st.frame)
	PutCard(st, b, x, y)
	local best, near
	for n, at in ipairs(st.spots.cards) do
		local d = (st.spots.x + at.x - x) ^ 2 + (st.spots.y + at.y - y) ^ 2
		if not near or d < near then best, near = n, d end
	end
	if not best or st.keys[best] == b.key then return end
	for n, key in ipairs(st.keys) do
		if key == b.key then table.remove(st.keys, n) break end
	end
	table.insert(st.keys, best, b.key)
	Spread(st)
end

local function Drop(b)
	local st = b.stage
	if st.held ~= b then return end
	st.held = nil
	b:SetScript("OnUpdate", nil)
	b:SetFrameLevel(st.frame:GetFrameLevel() + 6)
	-- A fight has begun with it in the hand: refused, and the cards are read again.
	Groups.Reorder(st.keys)
	ns.WindowUI.Refresh()
end

local function Lift(b)
	local st = b.stage
	if not Orders(b) then return end
	GameTooltip:Hide()
	if Groups.Count() > 1 and Groups.Chosen() ~= b.group then
		Groups.Choose(b.group)
		ns.WindowUI.Refresh()
	end
	st.moving, st.keys = b.group, {}
	for n, key in ipairs(Groups.placed[b.group].keys) do st.keys[n] = key end
	st.held, st.picked = b, nil
	Spread(st)
	b:SetFrameLevel(st.frame:GetFrameLevel() + 12)
	b:SetScript("OnUpdate", function(self) ns.Guard("options card order", Carry, self) end)
end

-- Its group chosen; or, in the one that is, the card, which the two arrows then move.
local function Press(b)
	local st = b.stage
	if Groups.Count() > 1 and Groups.Chosen() ~= b.group then
		st.picked = nil
		Groups.Choose(b.group)
	elseif Orders(b) then
		st.picked = st.picked ~= b.key and b.key or nil
		if st.picked then st.pick(b.key) end
	end
	ns.WindowUI.Refresh()
end

-- The line round the groups: the chosen one's, and faint under the pointer.
local function Lines(st, over)
	local chosen = Groups.Chosen()
	for i, g in pairs(st.groups) do
		local on = g:IsShown() and (g.i == chosen or over ~= nil and g.i == over and Groups.Count() > 1)
		g.line:SetShown(on)
		g.wash:SetShown(on and g.i == chosen)
		if on then g.line:Tint(T.white, g.i == chosen and 0.95 or 0.4) end
		st.groups[i] = g
	end
end

local function NewCard(st, key)
	local b = CreateFrame("Button", nil, st.frame)
	b.stage, b.key = st, key
	b:SetFrameLevel(st.frame:GetFrameLevel() + 6)
	b:RegisterForClicks("LeftButtonUp")
	b:RegisterForDrag("LeftButton")
	b.glow = W.Picture(b, "BACKGROUND", -6, "Glow", { 1, 0.690, 0.322 }, 0.62, "ADD")
	b.glow:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.pic = CreateFrame("Frame", nil, b)
	b.pic:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.art = Card.Art(b.pic)
	b.ring = W.Slice(b, "OVERLAY", 6, "Focus", 8, 3)
	b.ring:Tint(T.ink)
	-- A dusk behind its word, which may stand before the light.
	b.dusk = W.Picture(b, "BACKGROUND", -5, "Glow", T.black, 0.75)
	b.word = W.Text(b, T.fonts.small, T.white)
	b.word:SetWordWrap(true)
	b:SetScript("OnClick", function(self) ns.Guard("options card order", Press, self) end)
	b:SetScript("OnDragStart", function(self) ns.Guard("options card order", Lift, self) end)
	b:SetScript("OnDragStop", function(self) ns.Guard("options card order", Drop, self) end)
	b:SetScript("OnHide", function(self) ns.Guard("options card order", Drop, self) end)
	b:SetScript("OnEnter", function(self)
		ns.Guard("options tooltip", function()
			if st.held then return end
			Lines(st, self.group)
			local _, name, word = Face(key)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(name or word or "", 1, 1, 1)
			if name and word and word ~= "" then GameTooltip:AddLine(word, 0.8, 0.8, 0.8, true) end
			local told = Moments.Told(key)
			if told then GameTooltip:AddLine(told, 1, 0.82, 0, true) end
			local more = Groups.Count() > 1 and Groups.Chosen() ~= self.group and L["Click to set this group by itself."]
				or Orders(self) and L["Drag to reorder"]
			if more then GameTooltip:AddLine(more, 0.8, 0.8, 0.8, true) end
			GameTooltip:Show()
		end)
	end)
	b:SetScript("OnLeave", function()
		GameTooltip:Hide()
		ns.Guard("options tooltip", Lines, st)
	end)
	st.cards[key] = b
	return b
end

-- What lies under a group's cards: a press between them is a press on the group.
local function NewGroup(st, n)
	local g = CreateFrame("Button", nil, st.frame)
	g:SetFrameLevel(st.frame:GetFrameLevel() + 4)
	g:RegisterForClicks("LeftButtonUp")
	g.wash = W.Plate(g, "Fill", "BACKGROUND", 1)
	g.wash:Tint(T.white, 0.04)
	g.line = W.Plate(g, "Line", "BORDER", 1)
	g:SetScript("OnClick", function(self)
		ns.Guard("options card group", function()
			st.picked = nil
			Groups.Choose(Groups.Chosen() ~= self.i and self.i or nil)
			ns.WindowUI.Refresh()
		end)
	end)
	g:SetScript("OnEnter", function(self) ns.Guard("options card group", Lines, st, self.i) end)
	g:SetScript("OnLeave", function() ns.Guard("options card group", Lines, st) end)
	st.groups[n] = g
	return g
end

---------------------------------------------------------------------------
-- the scene
---------------------------------------------------------------------------

local SLOTS = 12

local function Scene(st)
	local f = st.frame
	st.cloth = W.Tiling(f, "BACKGROUND", -7, "Cloth", 1024, nil, { 0.44, 0.38, 0.40 })
	st.shade = f:CreateTexture(nil, "BACKGROUND", nil, -6)
	W.Gradient(st.shade, "VERTICAL", { 0.060, 0.020, 0.030, 0.10 }, { 0.060, 0.020, 0.030, 0.62 })
	st.light = W.Picture(f, "BACKGROUND", -5, "Glow", { 1, 0.541, 0.290 }, 0.42, "ADD")
	st.floor = f:CreateTexture(nil, "BACKGROUND", nil, -4)
	W.Gradient(st.floor, "VERTICAL", { 0.090, 0.062, 0.060, 1 }, { 0.205, 0.130, 0.110, 1 })
	st.grain = W.Tiling(f, "BACKGROUND", -3, "Grain", 128, 128, nil, 0.5)
	st.sill = W.Solid(f, "BACKGROUND", -2, { 0, 0, 0, 0.45 })
	st.pool = W.Picture(f, "BACKGROUND", -2, "Glow", { 0.85, 0.50, 0.24 }, 0.26, "ADD")
	st.under = W.Picture(f, "BACKGROUND", -1, "Glow", T.black, 0.85)
	st.figure = W.Figure(f, true)
	st.figure:SetFrameLevel(f:GetFrameLevel() + 2)
	-- The bars at the foot of the screen.
	st.slots = {}
	for i = 1, SLOTS do
		local edge = W.Solid(f, "BORDER", 0, { 0.925, 0.804, 0.667, 0.14 })
		local hole = W.Solid(f, "BORDER", 1, { 0.055, 0.035, 0.040, 1 })
		hole:SetPoint("TOPLEFT", edge, "TOPLEFT", 1, -1)
		hole:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT", -1, 1)
		edge.hole = hole
		st.slots[i] = edge
	end
	st.edge = W.Plate(f, "Line", "BORDER", 3)
	st.edge:Tint(T.btnEdge)
end

local function LayScene(st, w, h)
	local f = st.frame
	local floor = math.floor(h * FLOOR)
	local function Put(t, x, y, tw, th)
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
		t:SetSize(math.max(1, tw), math.max(1, th))
	end
	Put(st.cloth, 1, 1, w - 2, floor - 1)
	st.cloth:SetTexCoord(0.05, 0.05 + w / 1024, 0.05, 0.75)
	Put(st.shade, 1, 1, w - 2, floor - 1)
	-- The light, round the figure and cut at the picture's edges.
	local cx, cy, rx = w / 2, h * 0.46, math.min(w / 2 - 1, h * 0.72)
	local ry = h * 0.62
	local top, foot = math.max(1, cy - ry), floor
	Put(st.light, cx - rx, top, 2 * rx, foot - top)
	st.light:SetTexCoord(0, 1, (top - cy + ry) / (2 * ry), (foot - cy + ry) / (2 * ry))
	Put(st.floor, 1, floor, w - 2, h - floor - 1)
	Put(st.grain, 1, 1, w - 2, h - 2)
	W.Tile(st.grain, w, h)
	Put(st.sill, 1, floor, w - 2, 2)
	Put(st.pool, cx - h * 0.62, h * FEET - h * 0.15, h * 1.24, h * 0.30)
	Put(st.under, cx - h * 0.19, h * FEET - h * 0.035, h * 0.38, h * 0.07)
	local high = math.floor(h * (FEET - HEAD))
	st.figure:ClearAllPoints()
	st.figure:SetPoint("TOP", f, "TOPLEFT", cx, -math.floor(h * HEAD))
	st.figure:Lay(math.floor(high * 0.8), high)
	local side, pitch = math.floor(h * 0.043), h * 0.0513
	for i, slot in ipairs(st.slots) do
		Put(slot, math.floor(cx + (i - (SLOTS + 1) / 2) * pitch - side / 2), math.floor(h * 0.935), side, side)
	end
end

-- The action bar's places at the foot of the picture: there with cards over them.
function Stage.Bars(st, on)
	for _, slot in ipairs(st.slots) do
		slot:SetShown(on)
		slot.hole:SetShown(on)
	end
end

-- `st.arrows`: what moves the card that was clicked, at the foot of the picture.
local function Arrows(st, left, right)
	local a = CreateFrame("Frame", nil, st.frame)
	a:SetFrameLevel(st.frame:GetFrameLevel() + 14)
	a:SetPoint("BOTTOMLEFT", st.frame, "BOTTOMLEFT", 10, 10)
	W.Lifted(a)
	a.name = W.Text(a, T.fonts.small, T.ink)
	a.name:SetWordWrap(false)
	a.name:SetPoint("LEFT", a, "LEFT", 12, 0)
	a.left, a.right = left(a), right(a)
	for i, b in ipairs({ a.left, a.right }) do
		b:SetSize(28, 26)
		b.sign = W.Glyph(b, "right", 16)
		if i == 1 then b.sign:SetTexCoord(2 / 8, 1 / 8, 0, 1) end
		b.sign:SetPoint("CENTER", b, "CENTER", 0, 0)
	end
	a.right:SetPoint("RIGHT", a, "RIGHT", -6, 0)
	a.left:SetPoint("RIGHT", a.right, "LEFT", -T.joined, 0)
	a:Hide()
	st.arrows = a
end

---------------------------------------------------------------------------
-- for the page
---------------------------------------------------------------------------

-- `opt`: locked() whether the cards may not be put in order now, pick(key) a card was clicked,
-- left(parent) and right(parent) its two buttons. What the page says before a Paint: st.worded,
-- st.resting, st.worn (the frame), st.high (the letters' size).
function Stage.New(parent, opt)
	local f = CreateFrame("Button", nil, parent)
	local st = { frame = f, cards = {}, groups = {}, locked = opt.locked, pick = opt.pick }
	f:RegisterForClicks("LeftButtonUp")
	f:SetScript("OnClick", function()
		ns.Guard("options card group", function()
			if not (Groups.Chosen() or st.picked) then return end
			st.picked = nil
			Groups.Choose(nil)
			ns.WindowUI.Refresh()
		end)
	end)
	Scene(st)
	Arrows(st, opt.left, opt.right)
	return st
end

-- Off the page: the character is let go, and no card stays picked.
function Stage.Rest(st)
	st.picked = nil
	st.figure:Rest()
end

-- The one that is shown as it lights: the most urgent of them.
local function First()
	local best, level
	for key, at in pairs(Groups.at) do
		if Groups.Slot(key) and (not level or (at.level or 0) > level) then best, level = key, at.level or 0 end
	end
	return best
end

function Stage.Paint(st, w, h)
	if st.held then return end
	st.w, st.h = w, h
	st.frame:SetSize(w, h)
	LayScene(st, w, h)
	if st.frame:IsVisible() then st.figure:Stand() end
	local sw, sh = Groups.Screen()
	st.share = math.min(w / sw, h / sh)
	st.first = First()
	local picked = st.picked and Groups.at[st.picked]
	if not picked or st.locked() or Groups.Count() > 1 and Groups.Chosen() ~= picked.group then st.picked = nil end
	local made, seen, n = Solve(st), {}, 0
	st.made = made
	for i, group in pairs(made) do
		n = n + 1
		local g = st.groups[n] or NewGroup(st, n)
		g.i = i
		g:ClearAllPoints()
		g:SetPoint("TOPLEFT", st.frame, "TOPLEFT", group.x + group.l - ROUND, -(group.y + group.t - ROUND))
		g:SetSize(group.r - group.l + 2 * ROUND, group.b - group.t + 2 * ROUND)
		g:Show()
		for _, at in ipairs(group.cards) do
			local b = st.cards[at.key] or NewCard(st, at.key)
			seen[at.key] = true
			PutCard(st, b, group.x + at.x, group.y + at.y)
			Dress(st, b, group, at, at.key == st.first)
			b:Show()
		end
	end
	for i = n + 1, #st.groups do st.groups[i]:Hide() end
	for key, b in pairs(st.cards) do if not seen[key] then b:Hide() end end
	Lines(st)
	st.arrows:SetShown(st.picked ~= nil)
	if st.picked then
		st.arrows.name:SetText((select(2, Face(st.picked))) or "")
		st.arrows:SetSize(12 + math.ceil(W.Measure(st.arrows.name)) + 14 + 2 * 28 + T.joined + 6, 38)
	end
end

-- While the pointer is on Try it, all of them are shown as they light.
function Stage.Light(st, on)
	for key, b in pairs(st.cards) do
		if b:IsShown() then b.glow:SetShown((on or key == st.first) and not st.resting) end
	end
end
