-- Manners: Combat -- the small screen at the head of the Fight page (FightPage.lua): the hall's
-- cloth in shade, a timber floor with one light, your own character with its back to you, and
-- your cards where they stand on the real screen (Groups.placed). It is a small true picture:
-- one factor (st.share) from the middle of the screen to the middle of the picture, for every
-- group. Only the icons are never under SEEN, and a group with smaller ones is drawn that much
-- larger round its own middle.
--
-- A word never lies on an icon. Where every word of every group has room all of them are read;
-- else those of the group pointed at and of the chosen one, on whichever side has room, or of
-- the one card under the pointer.
--
-- The hand is the move screen's (Prompt/Move.lua, Placement.lua): what is outlined is what
-- moves. A drag takes the group; in the group that is chosen it takes that one card. It lines
-- up as there, and beside another group its place in it is shown and it joins. The wheel makes
-- a group bigger or smaller, Escape puts back what is held. A click chooses a group; in the
-- chosen one, or the only one, it picks the card, which the two arrows move. While something is
-- held only this picture changes: the real cards are laid out once, at the drop, never in a
-- fight, through the functions the move screen saves with.
--
-- Plain frames all, nothing secure, and nothing runs but while something is held.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local W = assert(ns.WindowWidgets, "Manners options window is missing")
local L = ns.L
local T = W.Theme
local InCombatLockdown = _G.InCombatLockdown
local Card, Moments, Words = ns.MomentCard, ns.Moments, ns.CardWords
local Groups, Mover = Moments.Groups, ns.Mover

local Stage = {}
Moments.Stage = Stage

-- An icon is never smaller than SEEN, a word's letters never than LEAST.
local SEEN, LEAST = 22, 13
-- From a card to its word beside it and under it; from the edge of the picture to a card.
local BESIDE, UNDER, EDGE = 6, 3, 4
-- How far outside its cards the line round a group stands.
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

-- Group `i` as `p` says it (Groups.placed, or what it would be), its middle at x, y of the real
-- screen: its cards from its middle in the picture, and what they cover.
local function Stand(st, i, p, x, y)
	local least, l, r, t, b = math.huge, math.huge, -math.huge, math.huge, -math.huge
	for _, spot in ipairs(p.spots) do
		local half = spot.cell / 2
		least = math.min(least, spot.cell)
		l, r, t, b = math.min(l, spot[1] - half), math.max(r, spot[1] + half), math.min(t, -spot[2] - half), math.max(b, half - spot[2])
	end
	local k = math.min(math.max(st.share, SEEN / least), (st.w - 2 * EDGE) / (r - l), (st.h - 2 * EDGE) / (b - t))
	local out = { i = i, k = k, side = p.words or p.side or "under", l = l * k, r = r * k, t = t * k, b = b * k, cards = {} }
	for n, spot in ipairs(p.spots) do
		out.cards[n] = { key = p.keys[n], x = spot[1] * k, y = -spot[2] * k, cell = spot.cell * k, spot = spot }
	end
	out.x = math.max(EDGE - out.l, math.min(st.w - EDGE - out.r, st.w / 2 + (x or p.x) * st.share))
	out.y = math.max(EDGE - out.t, math.min(st.h - EDGE - out.b, st.h / 2 - (y or p.y) * st.share))
	return out
end

---------------------------------------------------------------------------
-- the words
---------------------------------------------------------------------------

local function Crosses(box, others)
	for _, b in ipairs(others) do
		if box[1] < b[2] and b[1] < box[2] and box[3] < b[4] and b[3] < box[4] then return true end
	end
	return false
end

-- The words of a group (of its card `only`) on this side, by key; nil where one of them has no
-- room: on an icon, on a word of `taken`, or past the picture. What they cover joins `taken`.
local function On(st, g, side, only, taken)
	local lies = side == "under" or side == "over"
	local which, cards, apart = {}, {}, lies and {} or nil
	for _, at in ipairs(g.cards) do
		local word, short = Says(at.key)
		if word ~= "" and (not only or at.key == only) then
			which[#which + 1], cards[#cards + 1] = at, { says = { word }, short = short }
		end
	end
	for n = 1, lies and #which - 1 or 0 do
		if math.abs(which[n].y - which[n + 1].y) < 1 then apart[n] = math.abs(which[n + 1].x - which[n].x) end
	end
	local text = Words.Solve({ { cards = cards, apart = apart, high = st.high, least = LEAST, font = W.FontPath() } })[1]
	if not text then return nil end
	local out, boxes = {}, {}
	for n, at in ipairs(which) do
		local wide, tall, half = text[n].wide + 2, math.ceil(text[n].tall * 1.2), at.cell / 2
		local x, y, box = g.x + at.x, g.y + at.y, nil
		if side == "left" then box = { x - half - BESIDE - wide, x - half - BESIDE, y - tall / 2, y + tall / 2 }
		elseif side == "right" then box = { x + half + BESIDE, x + half + BESIDE + wide, y - tall / 2, y + tall / 2 }
		elseif side == "over" then box = { x - wide / 2, x + wide / 2, y - half - UNDER - tall, y - half - UNDER }
		else box = { x - wide / 2, x + wide / 2, y + half + UNDER, y + half + UNDER + tall } end
		if box[1] < EDGE or box[2] > st.w - EDGE or box[3] < EDGE or box[4] > st.h - EDGE
			or Crosses(box, st.icons) or Crosses(box, taken) or Crosses(box, boxes) then return nil end
		boxes[n] = box
		out[at.key] = { word = text[n].said[cards[n].says[1]], high = text[n].high, side = side, box = box }
	end
	for _, box in ipairs(boxes) do taken[#taken + 1] = box end
	return out
end

-- On the side they have on the screen, else on the first that has room.
local SIDES = { "under", "right", "left", "over" }
local function Read(st, g, only, taken)
	local out = On(st, g, g.side, only, taken)
	for _, side in ipairs(SIDES) do
		out = out or side ~= g.side and On(st, g, side, only, taken) or nil
	end
	return out
end

-- Every word of every group, or nil where one of them has no room.
local function ReadAll(st)
	local out, taken = {}, {}
	for i in ipairs(Groups.List()) do
		local g = st.made[i]
		local said = not g and {} or Read(st, g, nil, taken)
		if not said then return nil end
		for key, one in pairs(said) do out[key] = one end
	end
	return out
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
end

-- Its word as Read has it, or none.
local function Write(b, said)
	b.word:SetShown(said ~= nil)
	b.dusk:SetShown(said ~= nil)
	if not said then return end
	local side = said.side
	b.word:SetFont(W.FontPath(), said.high, "")
	b.word:SetText(said.word)
	b.word:ClearAllPoints()
	if side == "left" then
		b.word:SetPoint("RIGHT", b, "LEFT", -BESIDE, 0)
	elseif side == "right" then
		b.word:SetPoint("LEFT", b, "RIGHT", BESIDE, 0)
	elseif side == "over" then
		b.word:SetPoint("BOTTOM", b, "TOP", 0, UNDER)
	else
		b.word:SetPoint("TOP", b, "BOTTOM", 0, -UNDER)
	end
	b.dusk:ClearAllPoints()
	b.dusk:SetPoint("TOPLEFT", b.word, "TOPLEFT", -18, 12)
	b.dusk:SetPoint("BOTTOMRIGHT", b.word, "BOTTOMRIGHT", 18, -12)
	b.word:SetJustifyH(side == "left" and "RIGHT" or side == "right" and "LEFT" or "CENTER")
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

-- Whether anything may be moved here now.
local function Moves(st) return not (InCombatLockdown() or st.resting or Moments.Moving()) end

-- Whether a drag of this card takes it alone: its group is the chosen one, or the only one with
-- a card picked.
local function Alone(st, key)
	local at = Groups.at[key]
	local p = at and Groups.placed[at.group]
	if not p or p.n < 2 then return false end
	if Groups.Count() > 1 then return Groups.Chosen() == at.group end
	return st.picked ~= nil
end

-- What the pointer and the choice change: the words that are read, the line round a group, the
-- ring round one card. White is what a drag would take.
local function Point(st)
	local chosen, over = Groups.Chosen(), st.over and Groups.at[st.over] and Groups.at[st.over].group
	local said, taken = st.all or {}, {}
	if st.worded and not st.all and not st.held then
		for _, i in ipairs({ over or 0, chosen ~= over and chosen or 0 }) do
			local g = st.made[i]
			local some = g and (Read(st, g, nil, taken) or i == over and st.card and Read(st, g, st.card, taken)) or {}
			for key, one in pairs(some) do said[key] = one end
		end
	end
	local held, into = st.held, st.held and st.held.into
	local alone = st.card and not held and Moves(st) and Alone(st, st.card)
	for key, b in pairs(st.cards) do
		local at = Groups.at[key]
		local moving = held and at and (held.mine[key] or into and into.to == at.group)
		Write(b, b:IsShown() and not moving and said[key] or nil)
		b.ring:SetShown(st.picked == key and not held or alone and st.card == key or held ~= nil and held.piece.single and held.piece.first == key)
	end
	for _, g in ipairs(st.groups) do
		local made = g:IsShown() and st.made[g.i]
		if made then
			local l, r, t, b = made.x + made.l, made.x + made.r, made.y + made.t, made.y + made.b
			for _, at in ipairs(made.cards) do
				local box = said[at.key] and said[at.key].box
				if box then l, r, t, b = math.min(l, box[1]), math.max(r, box[2]), math.min(t, box[3]), math.max(b, box[4]) end
			end
			l, r, t, b = math.max(1, l - ROUND), math.min(st.w - 1, r + ROUND), math.max(1, t - ROUND), math.min(st.h - 1, b + ROUND)
			g:ClearAllPoints()
			g:SetPoint("TOPLEFT", st.frame, "TOPLEFT", l, -t)
			g:SetSize(r - l, b - t)
			local on = not held and (g.i == chosen or g.i == over and not alone)
			g.line:SetShown(on)
			g.wash:SetShown(on and g.i == chosen)
			if on then g.line:Tint(T.white, (g.i == chosen or Moves(st)) and 0.95 or 0.4) end
		end
	end
	Mover.Cursor(held ~= nil or over ~= nil and Moves(st))
end

-- The pointer came onto a card, or between the cards of a group (`key` one of them), or left.
local function Over(st, key, card)
	st.over, st.card = key, card
	if not st.held then Point(st) end
end

---------------------------------------------------------------------------
-- the hand
---------------------------------------------------------------------------

-- The pointer on the real screen, from its middle: over a group that is drawn larger than its
-- share, at the same place of it.
local function Real(st, px, py, but)
	for i, g in pairs(st.made) do
		if i ~= but and px >= g.x + g.l and px <= g.x + g.r and py >= g.y + g.t and py <= g.y + g.b then
			return Groups.placed[i].x + (px - g.x) / g.k, Groups.placed[i].y - (py - g.y) / g.k
		end
	end
	return (px - st.w / 2) / st.share, (st.h / 2 - py) / st.share
end

local function Landing(st, n)
	local f = st.lands[n]
	if not f then
		f = CreateFrame("Frame", nil, st.frame)
		f:SetFrameLevel(st.frame:GetFrameLevel() + 5)
		f.wash = W.Plate(f, "Fill", "BACKGROUND", 1)
		f.wash:Tint(T.white, 0.12)
		f.line = W.Plate(f, "Line", "BORDER", 1)
		f.line:Tint(T.white, 0.95)
		st.lands[n] = f
	end
	return f
end

-- What is held under the hand, the group that would take it with its place open, and the lines
-- it is lined up on.
local function Draw(st)
	local d, n = st.held, 0
	local p, into = d.piece, d.into
	if d.drawn ~= into then
		d.drawn = into
		for i, made in pairs(st.made) do
			local g = into and into.to == i and Stand(st, i, into.after) or made
			for _, at in ipairs(g.cards) do
				if d.mine[at.key] then
					if g ~= made then
						n = n + 1
						local f = Landing(st, n)
						f:ClearAllPoints()
						f:SetPoint("CENTER", st.frame, "TOPLEFT", g.x + at.x, -(g.y + at.y))
						f:SetSize(at.cell + 4, at.cell + 4)
						f:Show()
					end
				elseif st.cards[at.key] then
					PutCard(st, st.cards[at.key], g.x + at.x, g.y + at.y)
				end
			end
		end
		for i = n + 1, #st.lands do st.lands[i]:Hide() end
		Point(st)
	end
	if p.key then
		PutCard(st, st.cards[p.key], st.w / 2 + d.x * st.share, st.h / 2 - d.y * st.share)
	else
		local g = Stand(st, p.group, p.placed, d.x, d.y)
		for _, at in ipairs(g.cards) do PutCard(st, st.cards[at.key], g.x + at.x, g.y + at.y) end
	end
	st.guideX:SetShown(d.gx ~= nil)
	st.guideY:SetShown(d.gy ~= nil)
	if d.gx then st.guideX:SetPoint("TOP", st.frame, "TOPLEFT", st.w / 2 + d.gx * st.share, -1) end
	if d.gy then st.guideY:SetPoint("LEFT", st.frame, "TOPLEFT", 1, d.gy * st.share - st.h / 2) end
end

-- The hand opened, however: nothing has been written yet.
local function End(st)
	local d = st.held
	st.held = nil
	for key in pairs(d and d.mine or {}) do st.cards[key]:SetFrameLevel(st.frame:GetFrameLevel() + 6) end
	for _, f in ipairs(st.lands) do f:Hide() end
	st.guideX:Hide()
	st.guideY:Hide()
	st.hand:Hide()
	return d
end

-- Back where it was: Escape, or a fight.
local function LetGo(st)
	if not st.held then return end
	End(st)
	ns.WindowUI.Refresh()
end

-- As Mover's own (Prompt/Move.lua, Carry): a place in a group first, else lined up, and with Alt
-- neither.
local function Carry(st)
	local d = st.held
	if not d then return end
	if InCombatLockdown() then return LetGo(st) end
	local px, py = Pointer(st.frame)
	local free = IsAltKeyDown ~= nil and IsAltKeyDown() and true or false
	if px == d.lastX and py == d.lastY and free == d.free then return end
	d.lastX, d.lastY, d.free = px, py, free
	local p, e, snap = d.piece, d.edges, Mover.SnapOn() and not free
	local x, y = p.x + (px - d.px) / st.share, p.y - (py - d.py) / st.share
	x, y = math.max(e[1], math.min(e[2], x)), math.max(e[3], math.min(e[4], y))
	local hx, hy = Real(st, px, py, not p.key and p.group or nil)
	d.gx, d.gy = nil, nil
	d.into = not free and Moments.Move.Hands.Over(p, hx, hy, x, y, snap and Mover.NEAR or nil) or nil
	if snap and not d.into then x, y, d.gx, d.gy = Mover.Snap(x, y, p.w, p.h, d.boxes, e, d.beyond) end
	d.x, d.y, d.whole = x, y, snap
	Draw(st)
end

local function Lift(st, key, alone)
	if st.held or not Moves(st) then return end
	local hands = Moments.Move.Hands
	local p = hands.Find(key, alone)
	if not p then return end
	GameTooltip:Hide()
	local sw, sh = Groups.Screen()
	local d = { piece = p, x = p.x, y = p.y, before = Groups.Keep(), mine = {}, edges = { -sw / 2, sw / 2, -sh / 2, sh / 2 },
		boxes = Mover.Boxes(p, hands.Pieces()), beyond = { p.x - p.box[1], p.box[2] - p.x, p.y - p.box[3], p.box[4] - p.y } }
	d.px, d.py = Pointer(st.frame)
	for _, c in ipairs(p.cells) do
		d.mine[c.key] = true
		st.cards[c.key]:SetFrameLevel(st.frame:GetFrameLevel() + 12)
	end
	st.held = d
	st.hand:SetPropagateKeyboardInput(true)
	st.hand:Show()
	Point(st)
end

local function Drop(st)
	if not st.held then return end
	Carry(st)
	local d = st.held and End(st)
	-- A fight has begun with it in the hand: it is back already.
	if not d or InCombatLockdown() then return end
	local p, into, hands = d.piece, d.into, Moments.Move.Hands
	local moved = into and not into.same or not into and (d.x ~= p.x or d.y ~= p.y)
	if moved then
		local function Whole(v) return d.whole and math.floor(v + 0.5) or math.floor(v * 10 + 0.5) / 10 end
		if into then hands.Join(p, into) else hands.Put(p, Whole(d.x), Whole(d.y)) end
		Moments.Remember(d.before)
	end
	-- A card taken alone stays the one that is chosen, wherever it is now.
	if p.key then
		Groups.Choose(Groups.at[p.key].group)
		st.picked = p.key
		st.pick(p.key)
	end
	ns.WindowUI.Refresh()
end

-- The wheel, as the move screen's: to the next even size. Where nothing may be moved it is the
-- page's.
local function Wheel(st, key, delta)
	if st.held then return end
	local at = Groups.at[key]
	if not (at and Moves(st)) then return ns.WindowUI.WheelBy(-delta * 48) end
	local before, now = Groups.Keep(), Groups.placed[at.group].size
	local size = math.max(Groups.SIZE_MIN, math.min(Groups.SIZE_MAX, Mover.Even(now, delta)))
	if size == now then return end
	Groups.ByHand(key, function() return Groups.Resize(at.group, size) end)
	if Groups.placed[Groups.at[key].group].size == now then return end
	Moments.Remember(before, "size " .. key)
	ns.WindowUI.Refresh()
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
	b:SetScript("OnDragStart", function() ns.Guard("options card move", Lift, st, key, Alone(st, key)) end)
	b:SetScript("OnDragStop", function() ns.Guard("options card move", Drop, st) end)
	b:EnableMouseWheel(true)
	b:SetScript("OnMouseWheel", function(_, delta) ns.Guard("options card size", Wheel, st, key, delta) end)
	b:SetScript("OnEnter", function(self)
		ns.Guard("options tooltip", function()
			Over(st, key, key)
			if st.held then return end
			local _, name, word = Face(key)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(name or word or "", 1, 1, 1)
			if name and word and word ~= "" then GameTooltip:AddLine(word, 0.8, 0.8, 0.8, true) end
			local told = Moments.Told(key)
			if told then GameTooltip:AddLine(told, 1, 0.82, 0, true) end
			local more = Groups.Count() > 1 and Groups.Chosen() ~= self.group and L["Click to set this group by itself."]
				or Orders(self) and Alone(st, key) and L["Drag to reorder"]
			if more then GameTooltip:AddLine(more, 0.8, 0.8, 0.8, true) end
			GameTooltip:Show()
		end)
	end)
	b:SetScript("OnLeave", function()
		GameTooltip:Hide()
		ns.Guard("options tooltip", Over, st)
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
	-- Taken between its cards, or by its edge, it is always the whole group.
	local function Key() return Groups.placed[g.i] and Groups.placed[g.i].keys[1] end
	g:RegisterForDrag("LeftButton")
	g:SetScript("OnDragStart", function() ns.Guard("options card move", Lift, st, Key(), false) end)
	g:SetScript("OnDragStop", function() ns.Guard("options card move", Drop, st) end)
	g:EnableMouseWheel(true)
	g:SetScript("OnMouseWheel", function(_, delta) ns.Guard("options card size", Wheel, st, Key(), delta) end)
	g:SetScript("OnEnter", function() ns.Guard("options card group", Over, st, Key()) end)
	g:SetScript("OnLeave", function() ns.Guard("options card group", Over, st) end)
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
	-- What a held piece is lined up on.
	st.guideX, st.guideY = W.Solid(f, "ARTWORK", 1, T.gold), W.Solid(f, "ARTWORK", 1, T.gold)
	st.guideX:Hide()
	st.guideY:Hide()
end

-- There while something is held: it follows the pointer, and Escape is its own; every other key
-- goes on to the game. The window gone, or the page, nothing is held any more.
local function Hand(st)
	local hand = CreateFrame("Frame", nil, st.frame)
	st.hand = hand
	hand:Hide()
	hand:SetFrameStrata("TOOLTIP")
	hand:EnableKeyboard(true)
	hand:SetScript("OnUpdate", function() ns.Guard("options card move", Carry, st) end)
	hand:SetScript("OnKeyDown", function(self, key)
		if InCombatLockdown() then return end
		self:SetPropagateKeyboardInput(key ~= "ESCAPE")
		if key == "ESCAPE" then ns.Guard("options card move", LetGo, st) end
	end)
	hand:SetScript("OnHide", function() if st.held then ns.Guard("options card move", End, st) end end)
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
	local st = { frame = f, cards = {}, groups = {}, lands = {}, made = {}, icons = {}, locked = opt.locked, pick = opt.pick }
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
	Hand(st)
	Arrows(st, opt.left, opt.right)
	return st
end

-- Off the page: the character is let go, and no card stays picked.
function Stage.Rest(st)
	st.picked, st.over, st.card = nil, nil, nil
	Mover.Cursor(false)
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
	st.guideX:SetSize(1, h - 2)
	st.guideY:SetSize(w - 2, 1)
	st.first = First()
	local picked = st.picked and Groups.at[st.picked]
	if not picked or st.locked() or Groups.Count() > 1 and Groups.Chosen() ~= picked.group then st.picked = nil end
	local seen, n = {}, 0
	st.made, st.icons = {}, {}
	for i, p in pairs(Groups.placed) do
		local group = Stand(st, i, p)
		n = n + 1
		st.made[i] = group
		local g = st.groups[n] or NewGroup(st, n)
		g.i = i
		g:Show()
		for _, at in ipairs(group.cards) do
			local b = st.cards[at.key] or NewCard(st, at.key)
			local x, y, half = group.x + at.x, group.y + at.y, at.cell / 2
			seen[at.key] = true
			st.icons[#st.icons + 1] = { x - half, x + half, y - half, y + half }
			PutCard(st, b, x, y)
			Dress(st, b, group, at, at.key == st.first)
			b:Show()
		end
	end
	for i = n + 1, #st.groups do st.groups[i]:Hide() end
	for key, b in pairs(st.cards) do if not seen[key] then b:Hide() end end
	st.all = st.worded and ReadAll(st) or nil
	Point(st)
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
