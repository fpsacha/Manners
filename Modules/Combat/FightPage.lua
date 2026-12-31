-- Manners: Combat -- the Fight page as it is drawn: four rows of the options window, each
-- a composite (Options/Window/WindowPage.lua) of the options Options.lua defines, so the
-- search, the reset, the simple view and the fallback dialog go on reading those.
--
--   fighthead    the title, one sentence, and the switch of the whole thing
--   fightrow     one row: its cards at their real size, to be dragged into another order, and
--                a small screen with the four places. More groups: the small screen with each
--                of them where it stands, and the cards of the one clicked. The size, the two
--                buttons Move and Try it, and More, what is wanted now and then
--   fighttiles   a tile an action: the tile is its switch, and the small box on it opens
--                the health or the mana it waits for; the ways to the page's other parts
--   fightline    the frame and three switches
--
-- Colours, fonts, switches and sliders are the window's own (Options/Window/Widgets.lua).
-- A card is drawn by the file that draws it in a fight (MomentsCard.lua). Plain frames
-- all, nothing secure.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local W = assert(ns.WindowWidgets, "Manners options window is missing")
local L = ns.L
local T, KIND = W.Theme, W.KIND
local Card, Moments = ns.MomentCard, ns.Moments
local Groups = Moments.Groups

local function Bind() return ns.WindowBind end

-- The panels: a shade over the page. A tile that is off is darker than one that is on.
local PANEL, PANEL_EDGE = { 0.075, 0.106, 0.176, 1 }, T.fieldEdge
local TILE, TILE_OVER, TILE_OFF, TILE_OFF_OVER = { 0.118, 0.157, 0.243, 1 }, { 0.145, 0.190, 0.290, 1 },
	{ 0.075, 0.106, 0.176, 1 }, { 0.098, 0.133, 0.212, 1 }
local EDGE_ON = { T.gold[1], T.gold[2], T.gold[3], 0.42 }
local CROP = 0.07

---------------------------------------------------------------------------
-- pieces
---------------------------------------------------------------------------

-- A part of a composite as the window's helpers take a row: its option, and the row it
-- stands in, which is painted again after a change.
local function Part(row, name)
	local item = Bind().Item("appearance." .. name, {}, row.ctx)
	return item and { item = item, kind = "part", parentRow = row } or nil
end

local function There(part) return part ~= nil and not Bind().Hidden(part.item) end
local function Name(part) return W.Trim(Bind().Text(part.item, "name")) end

local function Panel(frame, colour)
	local ground = W.Solid(frame, "BACKGROUND", 0, colour or PANEL)
	ground:SetAllPoints(frame)
	return ground, W.Border(frame, PANEL_EDGE)
end

-- `text` in the largest of these sizes that fits `room` on one line. Answers its width.
local function Fit(fs, text, room, ...)
	local path = fs:GetFont()
	fs:SetText(text or "")
	local wide = 0
	for i = 1, select("#", ...) do
		fs:SetFont(path, (select(i, ...)), "")
		wide = math.ceil(W.Measure(fs))
		if wide <= room then break end
	end
	return wide
end

-- A tip at once: its title, a line, and one more under it.
local function Quick(frame, says)
	frame:HookScript("OnEnter", function(self)
		ns.Guard("options tooltip", function()
			local title, line, last = says(self)
			if not title then return end
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(title, 1, 1, 1)
			if line then GameTooltip:AddLine(line, 0.8, 0.8, 0.8, true) end
			if last then GameTooltip:AddLine(last, 1, 0.82, 0, true) end
			GameTooltip:Show()
		end)
	end)
	frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- A switch with its words before it, the whole of it one target.
local SWITCH_W, SWITCH_GAP = 36, 10
local function Pill(row, part)
	local b = CreateFrame("Button", nil, row.frame)
	b:RegisterForClicks("LeftButtonUp")
	b:SetHeight(T.control)
	b.part = part
	b.label = W.Text(b, T.fonts.label, T.ink)
	b.label:SetWordWrap(false)
	b.label:SetPoint("LEFT", b, "LEFT", 0, 0)
	b.box = W.Switch(b)
	b.box.word:Hide()
	b.box:SetPoint("RIGHT", b, "RIGHT", 0, 0)
	b:SetScript("OnClick", function(self)
		ns.Guard("options toggle", function()
			if not W.Off(self.part) then W.Apply(self.part, not (Bind().Value(self.part.item) == true)) end
		end)
	end)
	W.Tip(b, part)
	return b
end

-- Painted; answers its width.
local function PaintPill(b, words)
	local off = W.Off(b.part)
	b.part.off = off
	b.label:SetText(words)
	W.TextColour(b.label, off and T.dim or T.ink)
	W.SwitchLook(b.box, Bind().Value(b.part.item) == true, off)
	b:SetEnabled(not off)
	b:SetWidth(math.ceil(W.Measure(b.label)) + SWITCH_GAP + SWITCH_W)
	return b:GetWidth()
end

-- One of the window's buttons for an option that does something.
local function Press(row, parent, part)
	local b = W.Button(parent, "", function()
		if not W.Off(part) then W.Run(part) end
	end)
	b.part = part
	W.Tip(b, part)
	return b
end

local function PaintPress(b)
	b.part.off = W.Off(b.part)
	b.label:SetText(Name(b.part))
	b:SetEnabled(not b.part.off)
	W.ButtonLook(b)
end

---------------------------------------------------------------------------
-- a small panel over the page: the limits of a tile, the frames to choose from
---------------------------------------------------------------------------

local function CloseOver(screen) screen:Hide() end

-- Over the window and in it, so it is closed by a press beside it and gone with the page.
local function Over()
	local window = ns.WindowUI.frame
	local screen = CreateFrame("Button", nil, window)
	screen:SetAllPoints(window)
	screen:SetFrameLevel((window:GetFrameLevel() or 1) + 40)
	screen:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	screen:EnableMouseWheel(true)
	screen:SetScript("OnMouseWheel", function() end)
	screen:SetScript("OnClick", CloseOver)
	screen:SetScript("OnUpdate", function(self)
		if not (self.owner and self.owner:IsVisible()) then self:Hide() end
	end)
	local panel = CreateFrame("Frame", nil, screen)
	panel:EnableMouse(true)
	W.Solid(panel, "BACKGROUND", -2, T.modal):SetAllPoints(panel)
	W.Border(panel, T.edgeHi)
	screen.panel = panel
	screen:Hide()
	return screen
end

-- Under what it belongs to, or over it (`up`) where the window ends too soon; `side`: the
-- edge the two share.
local function OpenOver(screen, owner, w, h, side, up)
	local panel = screen.panel
	screen.owner = owner
	panel:SetSize(w, h)
	panel:ClearAllPoints()
	if up then
		panel:SetPoint("BOTTOM" .. side, owner, "TOP" .. side, 0, 4)
	else
		panel:SetPoint("TOP" .. side, owner, "BOTTOM" .. side, 0, -4)
	end
	W.HideTip()
	screen:Show()
	if screen.Raise then screen:Raise() end
end

---------------------------------------------------------------------------
-- the head
---------------------------------------------------------------------------

local HEAD_H = 36

KIND.fighthead = {
	Build = function(row)
		row.title = W.Text(row.frame, T.fonts.large, T.gold)
		row.title:SetFont(T.display, 28, "")
		row.title:SetWordWrap(false)
		row.title:SetPoint("LEFT", row.frame, "TOPLEFT", 0, -HEAD_H / 2)
		row.line = W.Wrapping(W.Text(row.frame, T.fonts.label, T.hint))
		row.line:SetJustifyV("MIDDLE")
		row.on, row.news = Part(row, "combatActionOn"), Part(row, "combatActionNews")
		row.pill = Pill(row, row.on)
		row.pill:SetPoint("RIGHT", row.frame, "TOPRIGHT", 0, -HEAD_H / 2)
		-- Said once: put away with the page it was read on.
		row.frame:HookScript("OnShow", function() row.told = There(row.news) or nil end)
		row.frame:HookScript("OnHide", function()
			if not row.told then return end
			row.told = nil
			local settings = Groups.Look()
			if settings then settings.news = nil end
		end)
	end,
	Refresh = function(row)
		row.title:SetText(L["Fight"])
		local news = There(row.news)
		local on = Bind().Value(row.on.item) == true
		row.line:SetText(not on and L["Off. Your picks are kept."] or news and Name(row.news)
			or L["A card lights up when you need it. Click it to cast."])
		W.TextColour(row.line, news and on and T.gold or T.hint)
		row.pillW = PaintPill(row.pill, Name(row.on))
	end,
	Layout = function(row, width)
		local x = math.ceil(W.Measure(row.title)) + 16
		row.line:ClearAllPoints()
		row.line:SetPoint("LEFT", row.frame, "TOPLEFT", x, -HEAD_H / 2 - 2)
		row.line:SetWidth(math.max(60, width - x - row.pillW - 24))
		return HEAD_H
	end,
	Part = function(row) return row.pill, 0 end,
}

---------------------------------------------------------------------------
-- the row panel: the cards as they stand
---------------------------------------------------------------------------

-- The panel as high as one line of cards asks, and as more lines or more groups do.
local ROW_H, ROW_TALL, PAD, HEADING, FOOT = 168, 196, 18, 40, 14
local MAP_W, MAP_H, SIDE_W, BLOCK_GAP = 208, 112, 192, 22
-- The least an icon is on the small screen that shows the groups.
local TINY = 17
-- Whether the panel is the higher one now: the tiles under it give up what it took.
local tall = false

-- An icon for a picture, a card's name and the word it lights with.
local function Face(key) return Moments.FaceOf(key) end

-- The line of a tip that says what a card did since the login, and nothing before a fight.
local function Told(key) return Moments.Told(key) end

-- One of the game's units on the page: the window has a scale of its own.
local function Unit()
	local window = ns.WindowUI.frame:GetEffectiveScale() or 1
	return (UIParent:GetEffectiveScale() or 1) / (window > 0 and window or 1)
end

-- The words under the cards of the row, measured as those on the screen are (CardWords.lua) in
-- the window's own letters, for cards `by` as big: one size for all of them, none cut. nil
-- for no words.
local WORD_HIGH, WORD_LEAST = 13, 9
local function PageWords(row, sizes, g, gap, by)
	local cards, apart, some = {}, Groups.Apart(sizes, gap, g.perLine), false
	for i, key in ipairs(row.keys) do
		local says = row.later[key] and L["When learned"] or row.worded and select(3, Face(key)) or ""
		cards[i], some = { says = { says }, short = says ~= "" and row.byKey[key].named and L["Buff"] or nil }, some or says ~= ""
	end
	for i, far in pairs(apart) do apart[i] = far * by end
	return some and ns.CardWords.Solve({ { cards = cards, apart = apart, high = WORD_HIGH, least = WORD_LEAST,
		font = row.empty:GetFont() } })[1] or nil
end

-- Where each card of the row goes in the room at the left, from its top left, as they stand
-- on the screen and at their real size; where they have no room, all of it smaller. The
-- row that stands is drawn lying.
local function Spread(row)
	local g, sizes, usual = Groups.List()[row.group or Groups.First()] or {}, {}, nil
	usual = g.size or Groups.UsualFor(#row.keys)
	for i, key in ipairs(row.keys) do sizes[i] = Groups.at[key] and Groups.at[key].size or usual end
	local high, unit = row.high - HEADING - FOOT, Unit()
	local by, s, words = unit, nil, nil
	local there = Groups.placed[row.group or Groups.First()]
	local gap = g.gap or there and there.gap or nil
	-- Twice: words on two lines leave the cards less room, and smaller cards the words.
	for _ = 1, 2 do
		local text
		for i, size in ipairs(row.worded and sizes or {}) do
			text = text or {}
			text[i] = { wide = 0, tall = math.max(Card.WordHeight(size), words and words[i].tall / by or 0) }
		end
		s = Groups.Shape(sizes, { gap = gap, perLine = g.perLine, text = text })
		by = math.min(unit, row.leftW / math.max(1, s.l + s.r), high / math.max(1, s.t + s.b))
		words = PageWords(row, sizes, g, gap, by)
	end
	local x, y = row.leftW / 2, HEADING + high / 2 + (s.t - s.b) * by / 2
	row.spots, row.by, row.smaller = {}, by, by < unit * 0.98
	for i, spot in ipairs(s.spots) do
		row.spots[i] = { x + spot[1] * by, y - spot[2] * by, icon = math.max(8, math.floor(spot.size * by)), text = words and words[i] }
	end
end

-- A card at its spot; lit, or at rest, or fainter still while its spell is to be learned.
local function DressCard(b, spot, lit)
	local row, art = b.row, b.art
	local waits = row.later[b.key] == true
	local side = Card.Cell(spot.icon)
	local icon, _, word = Face(b.key)
	word = waits and L["When learned"] or word
	lit = lit and not waits
	b:SetSize(side, side)
	b:SetAlpha(waits and 0.5 or 1)
	art.icon:SetTexture(icon)
	art.icon:SetDesaturated(waits)
	Card.Picture(art, lit and row.frameKey or "plain", spot.icon)
	if not lit then
		art.black:Hide()
		art.gold:Hide()
	end
	for _, edge in ipairs(b.edges) do edge:SetShown(not lit) end
	W.BorderColour(b.edges, row.picked == b.key and T.gold or T.fieldEdge)
	b.word:SetShown((row.worded or waits) and spot.text ~= nil)
	if spot.text then b.word:SetFont(row.empty:GetFont(), spot.text.high, "") end
	b.word:SetText(spot.text and spot.text.said[word] or word)
	W.TextColour(b.word, lit and T.ink or T.hint)
end

local function PutCard(b, spot)
	b:ClearAllPoints()
	b:SetPoint("CENTER", b.row.left, "TOPLEFT", spot[1], -spot[2])
end

-- Every card where its place in `keys` has it, but for one in the hand.
local function SpreadCards(row)
	Spread(row)
	for i, key in ipairs(row.keys) do
		local b = row.byKey[key]
		if b ~= row.held then PutCard(b, row.spots[i]) end
		DressCard(b, row.spots[i], i == 1 and not row.resting)
	end
end

-- The pointer from the panel's top left, in its own units.
local function Pointer(frame)
	local x, y = GetCursorPosition()
	local scale = frame:GetEffectiveScale() or 1
	return (tonumber(x) or 0) / scale - (frame:GetLeft() or 0), (frame:GetTop() or 0) - (tonumber(y) or 0) / scale
end

-- The card in the hand under the pointer, and the others round the place nearest to it.
local function Carry(b)
	local row = b.row
	if row.held ~= b then return end
	local x, y = Pointer(row.left)
	PutCard(b, { x, y })
	local best, near
	for i, spot in ipairs(row.spots) do
		local d = (spot[1] - x) ^ 2 + (spot[2] - y) ^ 2
		if i <= #row.keys and (not near or d < near) then best, near = i, d end
	end
	if best and row.keys[best] ~= b.key then
		for i, key in ipairs(row.keys) do
			if key == b.key then table.remove(row.keys, i) break end
		end
		table.insert(row.keys, best, b.key)
		SpreadCards(row)
	end
end

local function DropCard(b)
	local row = b.row
	if row.held ~= b then return end
	row.held = nil
	b:SetScript("OnUpdate", nil)
	b:SetFrameLevel(row.left:GetFrameLevel() + 2)
	-- A fight has begun with it in the hand: refused, and the row is read again.
	Groups.Reorder(row.keys)
	ns.WindowUI.Refresh()
end

local function LiftCard(b)
	local row = b.row
	if #row.keys < 2 or W.Off(row.pick) then return end
	GameTooltip:Hide()
	row.held, row.picked = b, nil
	b:SetFrameLevel(row.left:GetFrameLevel() + 6)
	b:SetScript("OnUpdate", function(self) ns.Guard("options card order", Carry, self) end)
end

-- A click instead of a drag: the card is chosen, and the two arrows over the row move it.
local function PickCard(b)
	local row = b.row
	if #row.keys < 2 or W.Off(row.pick) then return end
	row.picked = row.picked ~= b.key and b.key or nil
	if row.picked then W.Commit(row.pick, b.key) end
	row:Refresh()
	W.Relayout(row)
end

local function CardButton(row, key)
	local b = CreateFrame("Button", nil, row.left)
	b.row, b.key = row, key
	b:SetFrameLevel(row.left:GetFrameLevel() + 2)
	b:RegisterForClicks("LeftButtonUp")
	b:RegisterForDrag("LeftButton")
	b.art = Card.Art(b)
	b.edges = {}
	for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" },
		{ "TOPRIGHT", "BOTTOMRIGHT" } }) do
		local t = W.Solid(b, "OVERLAY", 1, T.fieldEdge)
		t:SetPoint(side[1], b.art.icon, side[1], 0, 0)
		t:SetPoint(side[2], b.art.icon, side[2], 0, 0)
		if i <= 2 then t:SetHeight(1) else t:SetWidth(1) end
		b.edges[i] = t
	end
	b.word = W.Text(b, T.fonts.small, T.hint)
	b.word:SetJustifyH("CENTER")
	b.word:SetPoint("TOP", b, "BOTTOM", 0, -2)
	b.named = ns.OwnTile.Would((select(4, Face(key))) or {})
	b:SetScript("OnClick", function(self) ns.Guard("options card order", PickCard, self) end)
	b:SetScript("OnDragStart", function(self) ns.Guard("options card order", LiftCard, self) end)
	b:SetScript("OnDragStop", function(self) ns.Guard("options card order", DropCard, self) end)
	b:SetScript("OnHide", function(self) ns.Guard("options card order", DropCard, self) end)
	Quick(b, function()
		if row.held then return nil end
		local _, name, word = Face(b.key)
		return name or word, name and word, Told(b.key)
	end)
	row.byKey[key] = b
	return b
end

local function OrderArrow(row, part, left)
	local b = W.Button(row.frame, "", function()
		if W.Off(part) then return end
		W.Run(part)
	end)
	b:SetSize(24, 20)
	b.arrow = b:CreateTexture(nil, "ARTWORK")
	b.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
	b.arrow:SetSize(12, 12)
	b.arrow:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.arrow:SetTexCoord(left and 1 or 0, left and 0 or 1, 0, 1)
	W.Colour(b.arrow, T.gold)
	W.Tip(b, part)
	b.part = part
	return b
end

-- Words that can be pressed, for what is there now and then and asks for no button.
local function Link(row, press, says)
	local b = CreateFrame("Button", nil, row.frame)
	b:RegisterForClicks("LeftButtonUp")
	b:SetHeight(20)
	b:SetHitRectInsets(-4, -4, -3, -3)
	b.label = W.Text(b, T.fonts.small, T.gold)
	b.label:SetWordWrap(false)
	b.label:SetPoint("RIGHT", b, "RIGHT", 0, 0)
	b:SetScript("OnClick", function(self) ns.Guard("options link", press, self) end)
	W.TipsWhileOff(b)
	Quick(b, says)
	b:HookScript("OnEnter", function() W.TextColour(b.label, b:IsEnabled() and T.ink or T.dim) end)
	b:HookScript("OnLeave", function() W.TextColour(b.label, b:IsEnabled() and T.gold or T.dim) end)
	b:Hide()
	return b
end

local function PaintLink(b, words, shown, off, room)
	b:SetShown(shown)
	if not shown then return end
	b:SetEnabled(not off)
	W.TextColour(b.label, off and T.dim or T.gold)
	b:SetWidth(math.min(room, Fit(b.label, words, room, 13, 12, 11, 10) + 1))
end

---------------------------------------------------------------------------
-- the row panel: a few cards for whoever has none
---------------------------------------------------------------------------

local OFFER_W, OFFER_ICON = 104, 46

local function Offer(row)
	local keys = ns.Moments.Started() and {} or ns.Moments.Offer()
	local n = #keys
	row.offer = row.offer or {}
	for i = 1, math.max(n, #row.offer) do
		local one = row.offer[i]
		if not one then
			one = { icon = row.left:CreateTexture(nil, "ARTWORK"), name = W.Text(row.left, T.fonts.small, T.ink) }
			one.icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
			one.icon:SetSize(OFFER_ICON, OFFER_ICON)
			one.name:SetWordWrap(false)
			one.name:SetJustifyH("CENTER")
			one.name:SetPoint("TOP", one.icon, "BOTTOM", 0, -4)
			one.name:SetWidth(OFFER_W - 6)
			row.offer[i] = one
		end
		one.icon:SetShown(i <= n)
		one.name:SetShown(i <= n)
		if i <= n then
			local icon, name = Face(keys[i])
			one.icon:SetTexture(icon)
			Fit(one.name, name or "", OFFER_W - 8, 13, 12, 11, 10)
		end
	end
	row.start:SetShown(n > 0)
	row.own_:SetShown(n > 0)
	row.offered = n
end

local function LayOffer(row)
	local n = row.offered or 0
	if n == 0 then return end
	for i = 1, n do
		row.offer[i].icon:SetPoint("TOP", row.left, "TOPLEFT", row.leftW / 2 + (i - (n + 1) / 2) * OFFER_W, -HEADING)
	end
	local w = math.max(150, math.min(row.leftW * 0.5, math.ceil(W.Measure(row.start.label)) + 32))
	local all = w + 14 + math.min(row.leftW - w - 14, math.ceil(W.Measure(row.own_)))
	row.start:ClearAllPoints()
	row.start:SetSize(w, 30)
	row.start:SetPoint("TOPLEFT", row.left, "TOPLEFT", (row.leftW - all) / 2, -(HEADING + OFFER_ICON + 28))
	row.own_:SetPoint("LEFT", row.start, "RIGHT", 14, 0)
end

---------------------------------------------------------------------------
-- the row panel: the small screen. One row has the four usual places on it; more groups are
-- drawn where they stand, each to be clicked and set by itself
---------------------------------------------------------------------------

local PLACES = { "under", "over", "left", "right" }
local DOT_REST = { 0.45, 0.50, 0.60, 1 }
local INK = { 0.055, 0.078, 0.133, 1 }

-- The share a group's icons are drawn at to be `least` points wide, round its own middle.
local function Bigger(p, by, least)
	return p.spots[1] and by * math.max(1, least / (p.spots[1].cell * by)) or by
end

-- How wide the icons of the groups are drawn at least: enough to know them by, unless two
-- groups that stand apart would then lie on each other.
local function Tiny(row)
	for least = TINY, 1, -1 do
		local clear = true
		for i, p in pairs(Groups.placed) do
			for j, q in pairs(Groups.placed) do
				if i < j then
					local a, b = Bigger(p, row.share, least), Bigger(q, row.share, least)
					clear = clear and (math.abs(p.x - q.x) * row.share >= (p.w * a + q.w * b) / 2 + 6
						or math.abs(p.y - q.y) * row.share >= (p.h * a + q.h * b) / 2 + 6)
				end
			end
		end
		if clear then return least end
	end
	return 1
end

-- A picture `b` of cards that stand as `p` says (Groups.placed), `by` the small screen's
-- share of the real one: a square for each, or its icon at least `icons` wide.
local function DrawStand(b, p, by, icons)
	local k = icons and Bigger(p, by, icons) or by
	b:SetSize(math.max(7, p.w * k + 6), math.max(7, p.h * k + 6))
	for i = 1, math.max(#p.spots, #b.dots) do
		local dot, spot = b.dots[i], p.spots[i]
		if not dot then
			dot = b:CreateTexture(nil, "ARTWORK")
			if icons then dot:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP) else dot:SetTexture("Interface\\Buttons\\WHITE8X8") end
			b.dots[i] = dot
		end
		dot:SetShown(spot ~= nil)
		if spot then
			local side = math.max(3, spot.cell * k - (icons and 1 or 2))
			dot:SetSize(side, side)
			dot:ClearAllPoints()
			dot:SetPoint("CENTER", b, "CENTER", spot[1] * k, spot[2] * k)
			if icons then dot:SetTexture((Face(p.keys[i]))) end
		end
	end
end

-- On the small screen where it is on the real one, whole.
local function PutStand(row, b, p)
	local hw, hh = b:GetWidth() / 2 + 1, b:GetHeight() / 2 + 1
	local x, y = row.mapW / 2 + p.x * row.share, row.mapH / 2 - p.y * row.share
	b:ClearAllPoints()
	b:SetPoint("CENTER", row.map, "TOPLEFT", math.max(hw, math.min(row.mapW - hw, x)), -math.max(hh, math.min(row.mapH - hh, y)))
end

local function MarkStand(b, on)
	for _, dot in ipairs(b.dots) do W.Colour(dot, on and T.gold or DOT_REST) end
	W.BorderColour(b.edges, on and T.gold or DOT_REST)
	b.wash:SetShown(on)
end

local function Stand(row)
	local b = CreateFrame("Button", nil, row.map)
	b:RegisterForClicks("LeftButtonUp")
	b:SetHitRectInsets(-5, -5, -5, -5)
	b.dots = {}
	W.ChipWash(b, 2)
	W.TipsWhileOff(b)
	return b
end

local function PlaceName(row, key)
	for _, choice in ipairs(Bind().Values(row.place.item)) do
		if choice[1] == key then return choice[2] end
	end
end

local function Spot(row, key)
	local b = Stand(row)
	b.key = key
	b.ground = W.Solid(b, "BACKGROUND", 1, INK)
	b.ground:SetAllPoints(b)
	b.edges = W.Border(b, DOT_REST)
	b:SetScript("OnClick", function(self)
		ns.Guard("options card place", function()
			if not W.Off(row.place) then W.Apply(row.place, self.key) end
		end)
	end)
	Quick(b, function() return PlaceName(row, key), Bind().Text(row.place.item, "desc") end)
	return b
end

-- One of the groups: its cards' icons, an edge only under the pointer and while chosen.
local function GroupButton(row, n)
	local b = Stand(row)
	b.edges = W.Border(b, T.ink)
	b:SetScript("OnClick", function(self)
		ns.Guard("options card group", function()
			Groups.Choose(Groups.Chosen() ~= self.group and self.group or nil)
			row.picked = nil
			ns.WindowUI.Refresh()
		end)
	end)
	Quick(b, function()
		local p, names = Groups.placed[b.group], {}
		for i, key in ipairs(p and p.keys or {}) do names[i] = select(2, Face(key)) or select(3, Face(key)) end
		return table.concat(names, ", "), L["Click to set this group by itself."]
	end)
	local function Edge(on)
		local chosen = Groups.Chosen() == b.group
		for _, edge in ipairs(b.edges) do edge:SetShown(on or chosen) end
		W.BorderColour(b.edges, chosen and T.gold or T.ink)
		b.wash:SetShown(chosen)
	end
	b.Edge = Edge
	b:HookScript("OnEnter", function() Edge(true) end)
	b:HookScript("OnLeave", function() Edge(false) end)
	row.groupsAt[n] = b
	return b
end

local function Map(row)
	-- A press beside the groups lets go of the one chosen.
	local map = CreateFrame("Button", nil, row.frame)
	row.map = map
	map:SetScript("OnClick", function()
		if not Groups.Chosen() then return end
		Groups.Choose(nil)
		ns.WindowUI.Refresh()
	end)
	W.Solid(map, "BACKGROUND", 0, { 0.149, 0.196, 0.302, 1 }):SetAllPoints(map)
	W.Border(map, T.fieldEdge)
	-- You, and the bars at the foot of the screen.
	row.head = map:CreateTexture(nil, "ARTWORK")
	row.head:SetVertexColor(INK[1], INK[2], INK[3], 1)
	row.body = {}
	for i = 1, 4 do row.body[i] = W.Solid(map, "ARTWORK", 0, INK) end
	row.spotsAt, row.groupsAt = {}, {}
	for _, key in ipairs(PLACES) do row.spotsAt[key] = Spot(row, key) end
	-- Where it was moved to, when that is none of the four.
	row.own = Spot(row, "free")
	row.own:EnableMouse(false)
end

local BODY = { { -9, -6, 18, 7 }, { -10, 1, 20, 7 }, { -11, 8, 22, 7 }, { -54, 43, 108, 9 } }
-- The small screen as large as its room, in the real one's shape, and you in its middle.
local function SizeMap(row, w, h)
	local sw, sh = Groups.Screen()
	row.share = math.min(w / sw, h / sh)
	row.mapW, row.mapH = sw * row.share, sh * row.share
	row.map:SetSize(row.mapW, row.mapH)
	local k = row.share * 1365 / MAP_W
	W.SetDisc(row.head, 13)
	row.head:SetSize(13 * k, 13 * k)
	row.head:SetPoint("CENTER", row.map, "CENTER", 0, 14 * k)
	for i, part in ipairs(BODY) do
		row.body[i]:ClearAllPoints()
		row.body[i]:SetPoint("TOPLEFT", row.map, "CENTER", part[1] * k, -part[2] * k)
		row.body[i]:SetSize(part[3] * k, part[4] * k)
	end
end

local function PaintMap(row)
	local place, off = Bind().Value(row.place.item), W.Off(row.place)
	row.map:SetAlpha(off and 0.5 or 1)
	for key, b in pairs(row.spotsAt) do
		b:SetShown(not row.grouped)
		if not row.grouped then
			local p = Groups.Where(Groups.First(), key)
			DrawStand(b, p, row.share)
			PutStand(row, b, p)
			MarkStand(b, key == place)
			b:SetEnabled(not off)
		end
	end
	local at = not row.grouped and place == "free" and Groups.placed[Groups.First()] or nil
	row.own:SetShown(at ~= nil)
	if at then
		DrawStand(row.own, at, row.share)
		PutStand(row, row.own, at)
		MarkStand(row.own, true)
		row.own:SetFrameLevel(row.map:GetFrameLevel() + 3)
	end
	local n, least = 0, row.grouped and Tiny(row)
	for i, p in pairs(row.grouped and Groups.placed or {}) do
		n = n + 1
		local b = row.groupsAt[n] or GroupButton(row, n)
		b.group = i
		DrawStand(b, p, row.share, least)
		PutStand(row, b, p)
		b:Show()
		b.Edge(false)
	end
	for i = n + 1, #row.groupsAt do row.groupsAt[i]:Hide() end
end

---------------------------------------------------------------------------
-- the row panel: what is wanted now and then, on a small panel of its own
---------------------------------------------------------------------------

local more
local MORE_W = 264

local function MoreButtons(row)
	local out = {}
	for _, name in ipairs({ "OneRow", "Tidy" }) do
		local b = more[name]
		if not b then
			b = Press(row, more.panel, Part(row, "combatAction" .. name))
			more[name] = b
		end
		b:SetShown(There(b.part))
		if b:IsShown() then
			PaintPress(b)
			out[#out + 1] = b
		end
	end
	return out
end

-- The gap, the lines, a usual place for a group chosen, One row and Tidy up; laid anew
-- whenever one of them changed something.
local function LayMore(row)
	local panel, y = more.panel, 38
	more.title:SetText(row.group and L["This group"] or row.grouped and L["All cards"] or L["Your row"])
	for i, name in ipairs({ "Gap", "PerLine" }) do
		local r = more.rows[i]
		if not r then
			r = W.Build("range", panel, Bind().Item("appearance.combatAction" .. name, {}, row.ctx))
			r.parentRow = row
			more.rows[i] = r
		end
		r:Refresh()
		local h = r:Layout(MORE_W - 28)
		r.frame:ClearAllPoints()
		r.frame:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -y)
		y = y + h + 4
	end
	local half = (MORE_W - 28 - 8) / 2
	local now = Bind().Value(row.place.item)
	local function Two(list)
		for i, b in ipairs(list) do
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", panel, "TOPLEFT", 14 + ((i - 1) % 2) * (half + 8), -(y + math.floor((i - 1) / 2) * 34))
			b:SetSize(half, 28)
			Fit(b.label, b.label:GetText(), half - 8, 13, 12, 11, 10)
		end
		if #list > 0 then y = y + math.ceil(#list / 2) * 34 + 4 end
	end
	local places = {}
	for _, key in ipairs(PLACES) do
		local b = more.places[key]
		if not b then
			b = W.Button(panel, "", function() if not W.Off(row.place) then W.Apply(row.place, key) end end)
			W.ChipWash(b, 1)
			more.places[key] = b
		end
		b:SetShown(row.group ~= nil)
		if row.group then
			b.label:SetText(PlaceName(row, key))
			b.chosen = now == key
			b:SetEnabled(not W.Off(row.place))
			W.ButtonLook(b)
			places[#places + 1] = b
		end
	end
	Two(places)
	Two(MoreButtons(row))
	panel:SetHeight(y + 8)
	return y + 8
end

local function OpenMore(row)
	if not more then
		more = Over()
		more.rows, more.places = {}, {}
		more.title = W.Text(more.panel, T.fonts.label, T.gold)
		more.title:SetPoint("TOPLEFT", more.panel, "TOPLEFT", 14, -12)
	end
	OpenOver(more, row.more, MORE_W, LayMore(row), "RIGHT")
end

---------------------------------------------------------------------------
-- the row panel
---------------------------------------------------------------------------

local function Heading(row, words)
	local fs = W.Text(row.frame, T.fonts.large, T.ink)
	fs:SetFont(fs:GetFont(), 16, "")
	fs:SetWordWrap(false)
	fs:SetText(words)
	return fs
end

-- The three blocks: the cards, the small screen, the size with the two buttons.
local function Arrange(row)
	local width = row.wide
	local sideX = width - PAD - SIDE_W
	local top = row.grouped and 15 or HEADING
	SizeMap(row, row.grouped and 330 or MAP_W, row.grouped and row.high - 2 * top or MAP_H)
	-- The groups come first, as large as the panel lets them; one row is itself first.
	local leftX, mapX, lineX
	if row.grouped then
		mapX, leftX, lineX = PAD, PAD + row.mapW + BLOCK_GAP, sideX - BLOCK_GAP
		row.leftW = lineX - BLOCK_GAP + 4 - leftX
	else
		leftX, mapX = PAD, sideX - BLOCK_GAP - MAP_W
		lineX = mapX - BLOCK_GAP
		row.leftW = lineX - BLOCK_GAP + 4 - PAD
	end
	row.left:ClearAllPoints()
	row.left:SetPoint("TOPLEFT", row.frame, "TOPLEFT", leftX, 0)
	row.left:SetSize(row.leftW, row.high)
	row.head1:ClearAllPoints()
	row.head1:SetPoint("TOPLEFT", row.frame, "TOPLEFT", leftX, -13)
	row.head2:SetPoint("TOPLEFT", row.frame, "TOPLEFT", mapX, -13)
	row.head2:SetShown(not row.grouped)
	row.head3:SetPoint("TOPLEFT", row.frame, "TOPLEFT", sideX, -13)
	row.line:ClearAllPoints()
	row.line:SetPoint("TOP", row.frame, "TOPLEFT", lineX, -PAD)
	row.line:SetPoint("BOTTOM", row.frame, "BOTTOMLEFT", lineX, PAD)
	row.map:ClearAllPoints()
	row.map:SetPoint("TOPLEFT", row.frame, "TOPLEFT", mapX, -top)
	PaintMap(row)
	local picked, right = row.picked ~= nil, leftX + row.leftW
	row.toRight:ClearAllPoints()
	row.toRight:SetPoint("TOPRIGHT", row.frame, "TOPLEFT", right, -12)
	row.toLeft:SetPoint("RIGHT", row.toRight, "LEFT", -T.joined, 0)
	row.hint:ClearAllPoints()
	row.hint:SetPoint("TOPRIGHT", row.frame, "TOPLEFT", right - (picked and 62 or 0), -16)
	row.back:ClearAllPoints()
	row.back:SetPoint("TOPRIGHT", row.frame, "TOPLEFT", right, -12)
	local g = Groups.List()[Groups.First()]
	row.mine:ClearAllPoints()
	row.mine:SetPoint("TOPRIGHT", row.frame, "TOPLEFT", mapX + row.mapW, -12)
	PaintLink(row.mine, L["Your own place"], not row.grouped and g ~= nil and g.own ~= nil, W.Off(row.place), MAP_W - math.ceil(W.Measure(row.head2)) - 12)
	row.more:ClearAllPoints()
	row.more:SetPoint("TOPRIGHT", row.frame, "TOPLEFT", sideX + SIDE_W, -12)
	PaintLink(row.more, L["More"], true, W.Off(row.size), SIDE_W - math.ceil(W.Measure(row.head3)) - 12)
	row.empty:ClearAllPoints()
	row.empty:SetPoint(row.waiting and "BOTTOM" or "CENTER", row.left, row.waiting and "BOTTOM" or "CENTER", 0, row.waiting and 8 or -8)
	row.empty:SetWidth(row.leftW - 40)
	SpreadCards(row)
	row.small:SetText(row.smaller and #row.keys > 0 and not picked and L["Shown smaller"] or "")
	LayOffer(row)
end

KIND.fightrow = {
	Build = function(row)
		Panel(row.frame)
		row.keys, row.later, row.byKey, row.spots, row.high = {}, {}, {}, {}, ROW_H
		row.pick, row.place = Part(row, "combatActionOrderPick"), Part(row, "combatActionPlace")
		row.left = CreateFrame("Frame", nil, row.frame)
		row.head1, row.head2, row.head3 = Heading(row, L["Your row"]), Heading(row, L["Place"]), Heading(row, L["Size"])
		row.hint = W.Text(row.frame, T.fonts.small, T.hint)
		row.hint:SetWordWrap(false)
		row.hint:SetJustifyH("RIGHT")
		row.small = W.Text(row.frame, T.fonts.small, T.dim)
		row.small:SetWordWrap(false)
		row.small:SetPoint("LEFT", row.head1, "RIGHT", 10, -1)
		row.toLeft = OrderArrow(row, Part(row, "combatActionOrderLeft"), true)
		row.toRight = OrderArrow(row, Part(row, "combatActionOrderRight"), false)
		row.empty = W.Wrapping(W.Text(row.frame, T.fonts.label, T.hint))
		row.empty:SetJustifyH("CENTER")
		-- One option, two faces: the gold button of the offer, and its way back. In that place
		-- too the way back from One row and Tidy up.
		local start = Part(row, "combatActionStart")
		row.undo = Part(row, "combatActionBack")
		row.start = Press(row, row.left, start)
		row.start.primary = true
		row.own_ = W.Text(row.left, T.fonts.label, T.hint)
		row.own_:SetText(L["or pick your own below"])
		row.back = Link(row, function() if not W.Off(row.back.part) then W.Run(row.back.part) end end,
			function() return Bind().Text(row.back.part.item, "name"), Bind().Text(row.back.part.item, "desc") end)
		row.line = W.Solid(row.frame, "BORDER", 1, T.fieldEdge)
		row.line:SetWidth(1)
		Map(row)
		row.mine = Link(row, function() if not W.Off(row.place) then W.Apply(row.place, "free") end end,
			function() return L["Your own place"], L["Back to where you had put it."] end)
		row.more = Link(row, function() OpenMore(row) end,
			function() return L["More"], L["The gap, how many cards stand on a line, and ways to tidy them."] end)
		row.size = W.Build("range", row.frame, Bind().Item("appearance.combatActionSize", {}, row.ctx))
		row.size.parentRow = row
		row.size.label:Hide()
		row.move, row.try = Press(row, row.frame, Part(row, "combatActionMove")), Press(row, row.frame, Part(row, "combatActionTry"))
		-- The one of the two that is a setting of its own: marked as the page marks a choice.
		W.ChipWash(row.move, 1)
		row.move.chosen = true
		W.Colour(row.move.face, T.panel)
		-- What was started here is the player's own once the page is left, and no group stays chosen.
		row.frame:HookScript("OnHide", function()
			ns.Moments.KeepStart()
			ns.Moments.KeepPlaces()
			Groups.Choose(nil)
		end)
	end,
	Refresh = function(row)
		if row.held then return end
		row.group, row.grouped = Groups.Chosen(), Groups.Count() > 1
		row.keys, row.later = Groups.PageKeys(row.group)
		row.resting = ns.db.profile.moments.cardsOff == true
		local blank = row.grouped and not row.group
		if blank then row.keys = {} end
		local look = Groups.Look()
		row.frameKey = Bind().Value(Bind().Item("appearance.combatActionFrame", {}, row.ctx)) or "plain"
		local here, waits = {}, 0
		for _, key in ipairs(row.keys) do
			here[key] = true
			waits = waits + (row.later[key] and 1 or 0)
			if not row.byKey[key] then CardButton(row, key) end
		end
		for key, b in pairs(row.byKey) do b:SetShown(here[key] == true) end
		if not here[row.picked] or W.Off(row.pick) then row.picked = nil end
		local n = #row.keys
		local picked = row.picked ~= nil
		local g = Groups.List()[row.group or Groups.First()]
		local lines = #Groups.Lines(math.max(1, n), g and g.perLine)
		-- On three lines and more there is no room to read a word: the tip has it.
		row.worded = look ~= nil and look.words == true and lines < 3
		row.high = (row.grouped or lines > 2 or lines == 2 and row.worded) and ROW_TALL or ROW_H
		tall = row.high > ROW_H
		row.head1:SetText(blank and L["Your cards"] or row.group and L["This group"] or L["Your row"])
		local undo = There(row.undo)
		local started = undo or ns.Moments.Started() ~= nil
		row.hint:SetText(picked and (select(2, Face(row.picked)) or "") or n > 1 and not started and not W.Off(row.pick) and L["Drag to reorder"] or "")
		W.TextColour(row.hint, picked and T.ink or T.hint)
		for _, b in ipairs({ row.toLeft, row.toRight }) do
			b:SetShown(picked)
			local off = W.Off(b.part)
			b:SetEnabled(not off)
			b.arrow:SetDesaturated(off)
			b.arrow:SetAlpha(off and 0.4 or 1)
		end
		Offer(row)
		PaintPress(row.start)
		row.back.part = undo and row.undo or row.start.part
		PaintLink(row.back, Name(row.back.part), started and not picked, W.Off(row.back.part), 200)
		row.empty:SetText(blank and L["Click a group to set it by itself, or move them all on the screen."]
			or n == 0 and row.offered == 0 and L["Turn on a card below, and it stands here."]
			or n > 0 and waits == n and L["Ready the day you learn it."] or "")
		row.waiting = n > 0 and waits == n
		if row.leftW then Arrange(row) end
		row.size:Refresh()
		row.size.low:Hide()
		row.size.high:Hide()
		-- Of all the groups: from the smallest card to the largest, which go by as much each.
		local low, high = Groups.Sizes()
		if blank and low ~= high and not row.size.box:HasFocus() then row.size.box:SetText(low .. "-" .. high) end
		PaintPress(row.move)
		PaintPress(row.try)
		if more and more:IsShown() then LayMore(row) end
	end,
	Layout = function(row, width)
		row.wide = width
		Arrange(row)
		local sideX = width - PAD - SIDE_W
		-- The slider and its box, then the two buttons under them.
		local boxW = 44
		row.size.frame:ClearAllPoints()
		row.size.frame:SetPoint("TOPLEFT", row.frame, "TOPLEFT", sideX, -HEADING)
		row.size.frame:SetSize(SIDE_W, 28)
		row.size.slider:ClearAllPoints()
		row.size.slider:SetPoint("LEFT", row.size.frame, "LEFT", 0, 0)
		row.size.slider:SetWidth(SIDE_W - boxW - 14)
		row.size.box:ClearAllPoints()
		row.size.box:SetPoint("RIGHT", row.size.frame, "RIGHT", 0, 0)
		row.size.box:SetWidth(boxW)
		for i, b in ipairs({ row.move, row.try }) do
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", row.frame, "TOPLEFT", sideX, -(HEADING + 40 + (i - 1) * 40))
			b:SetSize(SIDE_W, 32)
			Fit(b.label, b.label:GetText(), SIDE_W - 12, 14, 13, 12, 11)
		end
		return row.high
	end,
	Part = function(row, path)
		local name = path:match("combatAction(%a+)$")
		if name == "Place" or name == "Group" then return row.map, 0 end
		if name == "Size" then return row.size.frame, 0 end
		if name == "Move" then return row.move, 0 end
		if name == "Try" then return row.try, 0 end
		if name == "Gap" or name == "PerLine" or name == "OneRow" or name == "Tidy" then return row.more, 0 end
		return row.left, 0
	end,
}

---------------------------------------------------------------------------
-- the tiles
---------------------------------------------------------------------------

local TILE_GAP, TILE_LEAST, TILE_MOST = 8, 216, 5
-- They are as high as the room of the page lets them, lower and then lowest with more of them.
local TILE_H, TILE_LOW, TILE_FLAT, TILES_ROOM = 84, 64, 54, 300
local TILES_HEAD = 30
-- The line over the tiles still to be learned, and over those this client keeps dark.
local HEAD_ROOM = 22
local BOX_W, BOX_H = 38, 18
local limits

local function LimitText(item) return ("%d%%"):format(math.floor((tonumber(Bind().Value(item)) or 0) + 0.5)) end

-- What a tile's box shows, for the other cards that wait for the same thing.
local function Like(tile)
	local mine, out = tile.entry.limits[1], {}
	for _, other in ipairs(tile.parentRow.shown) do
		local theirs = not other.later and other.entry.limits[1]
		if theirs and mine.same and theirs.same == mine.same then out[#out + 1] = theirs end
	end
	return mine, out
end

-- One number for them all, written at once and the cards read again once.
local function SetAll(tile)
	if InCombatLockdown() then return end
	local mine, like = Like(tile)
	local m, value = ns.db.profile.moments, mine.read(mine.row)
	for _, limit in ipairs(like) do
		if type(m[limit.field]) ~= "table" then m[limit.field] = {} end
		m[limit.field][limit.row.key] = value
	end
	ns.Guard("combat action threshold", Moments.Refresh, Moments)
	ns.WindowUI.Refresh()
end

-- The button for that, while another of them stands at something else. Answers its height.
local function ForAll(tile, panel, y)
	local mine, like = Like(tile)
	local value, differs = mine.read(mine.row), false
	for _, limit in ipairs(like) do differs = differs or limit.read(limit.row) ~= value end
	local b = limits.all
	if not b then
		b = W.Button(panel, "", function() ns.Guard("options card limits", SetAll, limits.tile) end)
		limits.all = b
	end
	limits.tile = tile
	b:SetShown(#like > 1)
	if #like < 2 then return 0 end
	b:SetEnabled(differs)
	b.label:SetText(L["Use %d%% for every card like it"]:format(value))
	Fit(b.label, b.label:GetText(), 240, 13, 12, 11, 10)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -y)
	b:SetSize(252, 28)
	W.ButtonLook(b)
	return 34
end

-- The sliders of one tile, on a small panel under its box.
local function OpenLimits(box)
	local tile = box.tile
	limits = limits or Over()
	local panel = limits.panel
	if not limits.title then
		limits.title = W.Text(panel, T.fonts.label, T.gold)
		limits.title:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -12)
		limits.title:SetWidth(252)
		limits.title:SetWordWrap(false)
	end
	for _, r in ipairs(limits.rows or {}) do r.frame:Hide() end
	limits.title:SetText(Moments.NameOf(tile.entry.key) or "")
	limits.rows = {}
	local y = 36
	for _, limit in ipairs(tile.entry.limits) do
		tile.sliders = tile.sliders or {}
		local r = tile.sliders[limit.path]
		if not r then
			r = W.Build("range", panel, Bind().Item(limit.path, { short = limit.short }, tile.parentRow.ctx))
			r.parentRow = tile.parentRow
			tile.sliders[limit.path] = r
		end
		r:Refresh()
		local h = r:Layout(252)
		r.frame:ClearAllPoints()
		r.frame:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -y)
		r.frame:Show()
		y = y + h + 6
		limits.rows[#limits.rows + 1] = r
	end
	y = y + ForAll(tile, panel, y)
	-- How far down the window the tile ends, as it is scrolled now.
	local UI = ns.WindowUI
	local at = UI.Where(tile.item.path)
	local low = (UI.view.top or 0) + (at and at.e.y or 0) + tile.down + tile:GetHeight() - (UI.view.scrollY or 0)
	OpenOver(limits, box, 280, y + 6, tile.last and "RIGHT" or "LEFT", low + y + 6 > UI.HEIGHT - 8)
end

local function TileClicked(tile)
	if W.Off(tile) then return end
	W.Apply(tile, not (Bind().Value(tile.item) == true))
end

local function TileHover(tile, on)
	tile.hot = on
	local lit = tile.lit
	W.Colour(tile.ground, on and (lit and TILE_OVER or TILE_OFF_OVER) or (lit and TILE or TILE_OFF))
end

local function Tile(row, entry)
	local b = CreateFrame("Button", nil, row.frame)
	b:RegisterForClicks("LeftButtonUp")
	b.parentRow, b.kind, b.entry = row, "part", entry
	b.ground, b.edges = Panel(b, TILE_OFF)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
	b.name = W.Wrapping(W.Text(b, T.fonts.label, T.ink))
	if b.name.SetMaxLines then b.name:SetMaxLines(2) end
	b.word = W.Wrapping(W.Text(b, T.fonts.small, T.hint))
	if b.word.SetMaxLines then b.word:SetMaxLines(2) end
	b.switch = W.Switch(b)
	b.switch.word:Hide()
	local box = CreateFrame("Button", nil, b)
	b.box = box
	box.tile = b
	box:RegisterForClicks("LeftButtonUp")
	box:SetSize(BOX_W, BOX_H)
	box:SetHitRectInsets(-4, -4, -5, -5)
	box.ground = W.Solid(box, "BACKGROUND", 1, { 0.039, 0.059, 0.102, 1 })
	box.ground:SetAllPoints(box)
	box.edges = W.Border(box, T.fieldEdge)
	box.text = W.Text(box, T.fonts.small, T.ink)
	box.text:SetFont(box.text:GetFont(), 12, "")
	box.text:SetPoint("CENTER", box, "CENTER", 0, 0)
	box:SetScript("OnClick", function(self) ns.Guard("options card limit", OpenLimits, self) end)
	box:SetScript("OnEnter", function(self) W.BorderColour(self.edges, T.fieldHi) end)
	box:SetScript("OnLeave", function(self) W.BorderColour(self.edges, T.fieldEdge) end)
	Quick(box, function()
		return Bind().Text(b.entry.limitItem, "name"), Bind().Text(b.entry.limitItem, "desc")
	end)
	b:SetScript("OnClick", function(self) ns.Guard("options card tile", TileClicked, self) end)
	W.TipsWhileOff(b)
	Quick(b, function()
		local desc = Bind().Text(b.item, "desc")
		if b.cannot then desc = desc .. "\n\n" .. L["Not on this client: the game hides it in a fight"] end
		return b.nameText, desc, Told(b.entry.key)
	end)
	b:HookScript("OnEnter", function(self) TileHover(self, true) end)
	b:HookScript("OnLeave", function(self) TileHover(self, false) end)
	b:HookScript("OnMouseDown", function() GameTooltip:Hide() end)
	return b
end

-- What stands on a tile now. `later`: its spell is still to be learned; `cannot`: this
-- client hides what it waits for.
local function PaintTile(b, later, cannot)
	local entry = b.entry
	b.item, b.later, b.cannot = later and entry.laterItem or entry.item, later, cannot
	b.off = W.Off(b)
	local on = Bind().Value(b.item) == true
	-- All of them at rest while Fight cards on is off, what was picked still to be seen.
	local rest = cannot or ns.db.profile.moments.cardsOff == true
	b.lit = on and not later and not rest
	TileHover(b, b.hot == true)
	W.BorderColour(b.edges, on and not rest and EDGE_ON or T.fieldEdge)
	b.icon:SetTexture((Face(entry.key)))
	b.icon:SetDesaturated(not b.lit)
	b.icon:SetAlpha(b.lit and 1 or 0.6)
	b.nameText = Moments.NameOf(entry.key) or entry.key
	W.TextColour(b.name, b.lit and T.ink or T.dim)
	b.wordText = Card.WhenOf(entry.row)
	local limit = entry.limits[1]
	-- Its limit is set once it is learned.
	if limit and (later or cannot) then b.wordText = ("%s %d%%"):format(b.wordText, limit.read(limit.row)) end
	W.TextColour(b.word, b.lit and T.gold or T.dim)
	W.SwitchLook(b.switch, on, b.off or rest and not cannot)
	b.box:SetShown(not later and not cannot and entry.limitItem ~= nil)
	if b.box:IsShown() then
		b.box.text:SetText(LimitText(entry.limitItem))
		W.TextColour(b.box.text, b.lit and T.ink or T.dim)
	end
end

local function IconSide(h) return h == TILE_H and 52 or h - 20 end

-- Whether the words of a tile leave no room on their line for its box: it goes under the
-- switch then, on every tile, so the boxes stand in one column.
local function Apart(b, w, h)
	if not b.box:IsShown() then return false end
	local room = w - 12 - IconSide(h) - 9 - SWITCH_W - 16 - BOX_W - 6
	return Fit(b.word, b.wordText, room, 13, 12) > room
end

local function LayTile(b, w, h, apart)
	local icon = IconSide(h)
	b:SetSize(w, h)
	b.icon:SetSize(icon, icon)
	b.icon:ClearAllPoints()
	b.icon:SetPoint("LEFT", b, "LEFT", 12, 0)
	b.switch:ClearAllPoints()
	b.switch:SetPoint("RIGHT", b, "RIGHT", -10, 0)
	local x = 12 + icon + 9
	local room = w - x - SWITCH_W - 10 - 6
	-- One line where it fits, else two of the smaller letters.
	Fit(b.name, b.nameText, room, 15, 14, 13, 12)
	b.name:SetWidth(room)
	local nameH = math.ceil(W.TextHeight(b.name))
	local boxed = b.box:IsShown()
	apart = apart and boxed
	local said = Fit(b.word, b.wordText, room - (boxed and not apart and BOX_W + 6 or 0), 13, 12, 11)
	b.word:SetWidth(math.min(said + 1, room))
	-- Too long at its smallest: onto a second line.
	local lineH = math.max(boxed and not apart and BOX_H or 15, math.ceil(W.TextHeight(b.word)))
	local top = math.floor((h - nameH - 5 - lineH) / 2)
	b.name:ClearAllPoints()
	b.name:SetPoint("TOPLEFT", b, "TOPLEFT", x, -top)
	b.word:ClearAllPoints()
	b.word:SetPoint("LEFT", b, "TOPLEFT", x, -(top + nameH + 5 + lineH / 2))
	b.box:ClearAllPoints()
	if apart then
		b.switch:SetPoint("RIGHT", b, "RIGHT", -10, 11)
		b.box:SetPoint("RIGHT", b, "RIGHT", -10, -13)
	else
		b.box:SetPoint("LEFT", b.word, "RIGHT", 6, 0)
	end
end

-- The tiles in their order: the learned ones by what lights them, the most urgent first and
-- those of one word together, whether they are on or off, so none moves as it is switched;
-- then what is still to be learned; then what can never light on this client.
local function Order(row)
	local out, later, known, never = {}, {}, {}, {}
	for _, entry in ipairs(row.entries) do
		if not Moments.CanLight(entry.row) then
			local learned = not Bind().Hidden(entry.item)
			if learned or entry.laterItem and not Bind().Hidden(entry.laterItem) then never[#never + 1] = { entry, not learned } end
		elseif not Bind().Hidden(entry.item) then
			known[#known + 1] = { row = entry.row, needs = ns.Sense.NeedSet(entry.row), entry = entry }
		elseif entry.laterItem and not Bind().Hidden(entry.laterItem) then
			later[#later + 1] = entry
		end
	end
	for _, slot in ipairs(Groups.ByReason(known)) do out[#out + 1] = slot.entry end
	return out, later, never
end

KIND.fighttiles = {
	Build = function(row)
		row.heading = Heading(row, L["Pick your cards"])
		row.heading:SetFont(T.display, 18, "")
		row.heading:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -4)
		row.count = W.Text(row.frame, T.fonts.small, T.hint)
		row.count:SetWordWrap(false)
		row.count:SetPoint("LEFT", row.heading, "RIGHT", 14, -1)
		-- What a fight has beside the cards, in sight whatever the tiles come to.
		row.ways = { Press(row, row.frame, Part(row, "combatActionPrompt")), Press(row, row.frame, Part(row, "combatActionButtons")) }
		row.laterHead, row.neverHead = W.Text(row.frame, T.fonts.label, T.hint), W.Wrapping(W.Text(row.frame, T.fonts.label, T.hint))
		row.laterHead:SetText(L["Not learned yet"])
		row.neverHead:SetText(L["Not on this client: the game hides it in a fight"])
		row.status = Part(row, "combatActionStatus")
		row.entries, row.byPath, row.tiles = {}, {}, {}
		for _, action in ipairs(row.item.layout.actions or {}) do
			local entry = { key = action.key, row = action.row, limits = action.limits }
			entry.item = Bind().Item(action.path, {}, row.ctx)
			entry.laterItem = Bind().Item(action.path .. "Later", {}, row.ctx)
			entry.limitItem = action.limits[1] and Bind().Item(action.limits[1].path, {}, row.ctx) or nil
			row.entries[#row.entries + 1] = entry
			row.byPath[action.path], row.byPath[action.path .. "Later"] = entry, entry
			for _, limit in ipairs(action.limits) do row.byPath[limit.path] = entry end
		end
	end,
	Refresh = function(row)
		local known, later, never = Order(row)
		row.shown = {}
		for _, b in pairs(row.tiles) do b:Hide() end
		local function Show(entry, waits, cannot)
			local b = row.tiles[entry] or Tile(row, entry)
			row.tiles[entry] = b
			PaintTile(b, waits, cannot)
			b:Show()
			row.shown[#row.shown + 1] = b
		end
		for _, entry in ipairs(known) do Show(entry, false) end
		for _, entry in ipairs(later) do Show(entry, true) end
		for _, each in ipairs(never) do Show(each[1], each[2], true) end
		row.runs = { { #known }, { #later, row.laterHead }, { #never, row.neverHead } }
		-- Where the view leaves something of those parts to lead to.
		for _, b in ipairs(row.ways) do
			b:SetShown(b.part ~= nil and There(b.part) and #ns.WindowUI.SubsShown("combat") > 1)
			if b.part then PaintPress(b) end
		end
		row.count:SetText(Name(row.status))
		-- The panel over the page follows what was set on it.
		if limits and limits:IsShown() then
			for _, r in ipairs(limits.rows or {}) do r:Refresh() end
		end
	end,
	Layout = function(row, width)
		local cols = math.max(1, math.min(TILE_MOST, math.floor((width + TILE_GAP) / (TILE_LEAST + TILE_GAP))))
		local w = math.floor((width - (cols - 1) * TILE_GAP) / cols)
		local right = 0
		for _, b in ipairs(row.ways) do
			if b:IsShown() then
				b:ClearAllPoints()
				b:SetSize(math.max(96, math.ceil(W.Measure(b.label)) + 24), 24)
				b:SetPoint("TOPRIGHT", row.frame, "TOPRIGHT", -right, -1)
				right = right + b:GetWidth() + 8
			end
		end
		-- Lower ones where there are more than the page has room for.
		local lines, heads = 0, 0
		for _, run in ipairs(row.runs) do
			lines = lines + math.ceil(run[1] / cols)
			if run[2] and run[1] > 0 then heads = heads + HEAD_ROOM end
		end
		local room, h = TILES_ROOM - heads - (tall and ROW_TALL - ROW_H or 0), TILE_LOW
		for _, high in ipairs({ TILE_FLAT, TILE_LOW, TILE_H }) do
			if lines * (high + TILE_GAP) <= room then h = high end
		end
		local y, i, apart = TILES_HEAD, 0, false
		for _, b in ipairs(row.shown) do apart = Apart(b, w, h) or apart end
		for _, run in ipairs(row.runs) do
			local n, head = run[1], run[2]
			if head then
				head:SetShown(n > 0)
				if n > 0 then
					head:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -(y + 1))
					head:SetWidth(width)
					y = y + HEAD_ROOM
				end
			end
			for k = 1, n do
				i = i + 1
				local b = row.shown[i]
				b.down, b.last = y + math.floor((k - 1) / cols) * (h + TILE_GAP), k % cols == 0
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", row.frame, "TOPLEFT", ((k - 1) % cols) * (w + TILE_GAP), -b.down)
				LayTile(b, w, h, apart)
			end
			y = y + math.ceil(n / cols) * (h + TILE_GAP)
		end
		return y - (i > 0 and TILE_GAP or 0)
	end,
	Part = function(row, path)
		for _, b in ipairs(row.ways) do
			if b.part and b.part.item.path == path and b:IsShown() then return b, 0 end
		end
		local entry = row.byPath[path]
		local b = entry and row.tiles[entry]
		if b and b:IsShown() then return b, b.down end
		return nil
	end,
}

---------------------------------------------------------------------------
-- the last line
---------------------------------------------------------------------------

local LINE_H, LINE_PAD, SMALL = 46, 18, 26
local CELL_W, CELL_H, CELLS = 104, 82, 5
local frames

-- A card in this frame, `side` points wide, with the icon of the row's first card.
local function Sample(parent, side)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(68, 68)
	f:SetScale(side / 68)
	f.art = Card.Art(f)
	return f
end

local function SampleIcon()
	local key = Groups.Keys()[1]
	local first = Moments.Rows()[1]
	return (Face(key or first and first.row.key or ""))
end

local function PaintSample(f, key)
	f.art.icon:SetTexture(SampleIcon())
	Card.Picture(f.art, key, 56)
end

local function OpenFrames(field)
	local part, values = field.part, Bind().Values(field.part.item)
	if W.Off(part) then return end
	frames = frames or Over()
	frames.cells = frames.cells or {}
	local now = Bind().Value(part.item)
	for i, choice in ipairs(values) do
		local b = frames.cells[i]
		if not b then
			b = CreateFrame("Button", nil, frames.panel)
			b:RegisterForClicks("LeftButtonUp")
			b:SetSize(CELL_W - 4, CELL_H - 4)
			b:SetPoint("TOPLEFT", frames.panel, "TOPLEFT", 8 + ((i - 1) % CELLS) * CELL_W, -(8 + math.floor((i - 1) / CELLS) * CELL_H))
			W.ChipWash(b, 0)
			b.edges = W.Border(b, T.gold)
			W.Solid(b, "HIGHLIGHT", nil, T.hover):SetAllPoints(b)
			b.sample = Sample(b, 46)
			b.sample:SetPoint("TOP", b, "TOP", 0, -8 / (46 / 68))
			b.label = W.Text(b, T.fonts.small, T.ink)
			b.label:SetWordWrap(false)
			b.label:SetJustifyH("CENTER")
			b.label:SetPoint("BOTTOM", b, "BOTTOM", 0, 6)
			b:SetScript("OnClick", function(self)
				frames:Hide()
				ns.Guard("options card frame", W.Apply, part, self.key)
			end)
			frames.cells[i] = b
		end
		b.key = choice[1]
		PaintSample(b.sample, b.key)
		Fit(b.label, choice[2], CELL_W - 10, 13, 12, 11)
		b.label:SetWidth(CELL_W - 6)
		local on = b.key == now
		W.TextColour(b.label, on and T.gold or T.ink)
		b.wash:SetShown(on)
		for _, edge in ipairs(b.edges) do edge:SetShown(on) end
	end
	OpenOver(frames, field, 12 + CELLS * CELL_W, 12 + math.ceil(#values / CELLS) * CELL_H, "LEFT", true)
end

KIND.fightline = {
	Build = function(row)
		Panel(row.frame)
		row.frameLabel = W.Text(row.frame, T.fonts.label, T.ink)
		row.frameLabel:SetWordWrap(false)
		local part = Part(row, "combatActionFrame")
		local field = CreateFrame("Button", nil, row.frame)
		row.field = field
		field.part = part
		field:RegisterForClicks("LeftButtonUp")
		field:SetHeight(T.control)
		field.look = W.Field(field)
		field.sample = Sample(field, SMALL - 4)
		field.sample:SetPoint("LEFT", field, "LEFT", 5 / ((SMALL - 4) / 68), 0)
		field.value = W.Text(field, T.fonts.small, T.ink)
		field.value:SetWordWrap(false)
		field.value:SetPoint("LEFT", field, "LEFT", 35, 0)
		field.chevron = field:CreateTexture(nil, "ARTWORK")
		field.chevron:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
		field.chevron:SetSize(12, 12)
		field.chevron:SetPoint("RIGHT", field, "RIGHT", -8, -2)
		W.Colour(field.chevron, T.inkSoft)
		field:SetScript("OnClick", function(self) ns.Guard("options card frame", OpenFrames, self) end)
		W.Tip(field, part, function(self, on) W.FieldLook(self.look, on and "hover" or nil) end)
		row.pills = {}
		for i, one in ipairs({ { "combatActionWords", L["Word under card"] }, { "combatActionClickCasts", L["Click casts"] },
			{ "combatActionSound", L["Sound"] } }) do
			local b = Pill(row, Part(row, one[1]))
			b.words = one[2]
			row.pills[i] = b
		end
	end,
	Refresh = function(row)
		row.frameLabel:SetText(Name(row.field.part))
		local now, widest = Bind().Value(row.field.part.item), 0
		local value = row.field.value
		for _, choice in ipairs(Bind().Values(row.field.part.item)) do
			value:SetText(choice[2])
			widest = math.max(widest, math.ceil(W.Measure(value)))
		end
		for _, choice in ipairs(Bind().Values(row.field.part.item)) do
			if choice[1] == now then value:SetText(choice[2]) end
		end
		row.field:SetWidth(35 + widest + 28)
		PaintSample(row.field.sample, now)
		for _, b in ipairs(row.pills) do PaintPill(b, b.words) end
	end,
	-- Left to right with one gap between them all.
	Layout = function(row, width)
		local first = math.ceil(W.Measure(row.frameLabel)) + 9 + row.field:GetWidth()
		local need = first
		for _, b in ipairs(row.pills) do need = need + b:GetWidth() end
		local gap = math.min(44, math.floor((width - 2 * LINE_PAD - need) / #row.pills))
		local y = LINE_H / 2
		row.frameLabel:SetPoint("LEFT", row.frame, "TOPLEFT", LINE_PAD, -y)
		row.field:ClearAllPoints()
		row.field:SetPoint("LEFT", row.frame, "TOPLEFT", LINE_PAD + first - row.field:GetWidth(), -y)
		local x = LINE_PAD + first + gap
		for _, b in ipairs(row.pills) do
			b:ClearAllPoints()
			b:SetPoint("LEFT", row.frame, "TOPLEFT", x, -y)
			x = x + b:GetWidth() + gap
		end
		return LINE_H
	end,
	Part = function(row, path)
		local name = path:match("combatAction(%a+)$")
		if name == "Frame" then return row.field, 0 end
		for _, b in ipairs(row.pills) do
			if b.part.item.path == path then return b, 0 end
		end
		return nil
	end,
}

-- For the pictures and the scenarios: the two panels over the page.
ns.Moments.Page = {
	Limits = function() return limits end,
	More = function() return more end,
	Frames = function() return frames end,
	OpenLimits = OpenLimits, OpenMore = OpenMore, OpenFrames = OpenFrames, Pick = PickCard,
}
