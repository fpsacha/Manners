-- Manners: Combat -- the Fight page as it is drawn: four rows of the options window, each
-- a composite (Options/Window/WindowPage.lua) of the options Options.lua defines, so the
-- search, the reset, the simple view and the fallback dialog go on reading those.
--
--   fighthead    the title, one sentence, and the switch of the whole thing
--   fightrow     the cards as they stand, to be dragged into another order; a small screen
--                with the four places; the size, and the two buttons Move and Try it
--   fighttiles   a tile an action: the tile is its switch, and the small box on it opens
--                the health or the mana it waits for
--   fightline    the frame, three switches, and the way to the page's other parts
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
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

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

-- A tip at once, for what has no words of its own on the page.
local function Quick(frame, says)
	frame:HookScript("OnEnter", function(self)
		ns.Guard("options tooltip", function()
			local title, line = says(self)
			if not title then return end
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(title, 1, 1, 1)
			if line then GameTooltip:AddLine(line, 0.8, 0.8, 0.8, true) end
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
		row.line:SetText(news and Name(row.news) or L["A card lights up when you need it. Click it to cast."])
		W.TextColour(row.line, news and T.gold or T.hint)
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

local ROW_H, PAD, HEADING, FOOT = 168, 18, 40, 14
local MAP_W, MAP_H, SIDE_W, BLOCK_GAP = 208, 112, 192, 22
-- One line of cards: their icons, and from one to the next. More lines stand closer.
local ICON, STEP, CLOSER = 58, 74, 57

-- The icon of an action, for a picture.
local function IconOf(key) return ns.plain(Moments.IconOf(key)) or FALLBACK_ICON end

-- The word an action lights with.
local function WordOf(key)
	for _, entry in ipairs(Moments.Rows()) do
		if entry.row.key == key then return Card.WordOf(entry.row) end
	end
	return ""
end

-- Where each of n cards goes in the room at the left, from its top left: the spots, an
-- icon's size, and whether there is room for the words.
local function Spots(n, w)
	local lines = Groups.Lines(n)
	local step = math.min(#lines == 1 and STEP or CLOSER, math.floor(w / math.max(1, lines[1])))
	local high = ROW_H - HEADING - FOOT
	if #lines > 1 then step = math.min(step, math.floor(high / #lines)) end
	local icon = #lines == 1 and math.min(ICON, step - 14) or step - 9
	local out = {}
	local top = #lines == 1 and (high - 18) / 2 or (high - (#lines - 1) * step) / 2
	for i, count in ipairs(lines) do
		for k = 1, count do
			out[#out + 1] = { w / 2 + (k - (count + 1) / 2) * step, HEADING + top + (i - 1) * step }
		end
	end
	return out, icon, #lines == 1, step
end

-- A card at its spot; lit, or at rest.
local function DressCard(b, lit)
	local row, art = b.row, b.art
	local side = Card.Cell(row.icon)
	b:SetSize(side, side)
	art.icon:SetTexture(IconOf(b.key))
	Card.Picture(art, lit and row.frameKey or "plain", row.icon)
	if not lit then
		art.black:Hide()
		art.gold:Hide()
	end
	for _, edge in ipairs(b.edges) do edge:SetShown(not lit) end
	W.BorderColour(b.edges, row.picked == b.key and T.gold or T.fieldEdge)
	b.word:SetShown(row.worded)
	if row.worded then
		Fit(b.word, WordOf(b.key), row.step - 4, 13, 12, 11, 10)
		b.word:SetWidth(row.step - 2)
		W.TextColour(b.word, lit and T.ink or T.hint)
	end
end

local function PutCard(b, spot)
	b:ClearAllPoints()
	b:SetPoint("CENTER", b.row.left, "TOPLEFT", spot[1], -spot[2])
end

-- Every card where its place in `keys` has it, but for one in the hand.
local function LayCards(row)
	for i, key in ipairs(row.keys) do
		local b = row.byKey[key]
		if b ~= row.held then PutCard(b, row.spots[i]) end
		DressCard(b, i == 1)
	end
end

local function SpreadCards(row)
	row.spots, row.icon, row.worded, row.step = Spots(#row.keys, row.leftW)
	LayCards(row)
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
		LayCards(row)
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
	b.word:SetWordWrap(false)
	b.word:SetJustifyH("CENTER")
	b.word:SetPoint("TOP", b, "BOTTOM", 0, -3)
	b:SetScript("OnClick", function(self) ns.Guard("options card order", PickCard, self) end)
	b:SetScript("OnDragStart", function(self) ns.Guard("options card order", LiftCard, self) end)
	b:SetScript("OnDragStop", function(self) ns.Guard("options card order", DropCard, self) end)
	b:SetScript("OnHide", function(self) ns.Guard("options card order", DropCard, self) end)
	Quick(b, function()
		if row.held then return nil end
		return Moments.NameOf(b.key), WordOf(b.key)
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

---------------------------------------------------------------------------
-- the row panel: the small screen, and the four places on it
---------------------------------------------------------------------------

local SPOT_LONG, SPOT_THIN, DOT, DOT_STEP = 78, 18, 9, 12
local SPOTS = {
	over = { 104, 19 }, under = { 104, 86 }, left = { 28, 56, true }, right = { 180, 56, true },
}
local DOT_REST = { 0.45, 0.50, 0.60, 1 }

-- A strip with a square for each card, six at most.
local function SpotLook(b, upright, n, on)
	b:SetSize(upright and SPOT_THIN or SPOT_LONG, upright and SPOT_LONG or SPOT_THIN)
	n = math.max(1, math.min(6, n))
	for i, dot in ipairs(b.dots) do
		dot:SetShown(i <= n)
		dot:ClearAllPoints()
		local at = (i - (n + 1) / 2) * DOT_STEP
		dot:SetPoint("CENTER", b, "CENTER", upright and 0 or at, upright and -at or 0)
		W.Colour(dot, on and T.gold or DOT_REST)
	end
	W.BorderColour(b.edges, on and T.gold or DOT_REST)
	b.wash:SetShown(on)
end

local function Spot(row, key)
	local b = CreateFrame("Button", nil, row.map)
	b:RegisterForClicks("LeftButtonUp")
	b.key = key
	W.Solid(b, "BACKGROUND", 1, { 0.055, 0.078, 0.133, 1 }):SetAllPoints(b)
	W.ChipWash(b, 2)
	b.edges, b.dots = W.Border(b, DOT_REST), {}
	for i = 1, 6 do
		b.dots[i] = W.Solid(b, "ARTWORK", 0, DOT_REST)
		b.dots[i]:SetSize(DOT, DOT)
	end
	return b
end

local function Map(row)
	local map = CreateFrame("Frame", nil, row.frame)
	row.map = map
	map:SetSize(MAP_W, MAP_H)
	W.Solid(map, "BACKGROUND", 0, { 0.149, 0.196, 0.302, 1 }):SetAllPoints(map)
	W.Border(map, T.fieldEdge)
	-- You, and the bars at the foot of the screen.
	local ink = { 0.055, 0.078, 0.133, 1 }
	row.head = map:CreateTexture(nil, "ARTWORK")
	row.head:SetPoint("CENTER", map, "TOPLEFT", 104, -42)
	row.head:SetVertexColor(ink[1], ink[2], ink[3], 1)
	for _, part in ipairs({ { 95, 50, 18, 7 }, { 94, 57, 20, 7 }, { 93, 64, 22, 7 } }) do
		local body = W.Solid(map, "ARTWORK", 0, ink)
		body:SetPoint("TOPLEFT", map, "TOPLEFT", part[1], -part[2])
		body:SetSize(part[3], part[4])
	end
	local bars = W.Solid(map, "ARTWORK", 0, ink)
	bars:SetPoint("TOPLEFT", map, "TOPLEFT", 50, -99)
	bars:SetSize(108, 9)
	row.spotsAt = {}
	for key, at in pairs(SPOTS) do
		local b = Spot(row, key)
		b:SetPoint("CENTER", map, "TOPLEFT", at[1], -at[2])
		b:SetHitRectInsets(-5, -5, -5, -5)
		b:SetScript("OnClick", function(self)
			ns.Guard("options card place", function()
				if not W.Off(row.place) then W.Apply(row.place, self.key) end
			end)
		end)
		W.TipsWhileOff(b)
		Quick(b, function()
			for _, choice in ipairs(Bind().Values(row.place.item)) do
				if choice[1] == key then return choice[2], Bind().Text(row.place.item, "desc") end
			end
		end)
		row.spotsAt[key] = b
	end
	-- Where it was moved to, when that is none of the four.
	row.own = Spot(row, "free")
	row.own:EnableMouse(false)
end

local function PaintMap(row)
	local place, n = Bind().Value(row.place.item), #row.keys
	W.SetDisc(row.head, 13)
	row.head:SetSize(13, 13)
	row.map:SetAlpha(W.Off(row.place) and 0.5 or 1)
	for key, b in pairs(row.spotsAt) do
		SpotLook(b, SPOTS[key][3], n, key == place)
		b:SetEnabled(not W.Off(row.place))
	end
	local at = place == "free" and Groups.placed[Groups.First()] or nil
	row.own:SetShown(at ~= nil)
	if not at then return end
	SpotLook(row.own, at.upright == true, n, true)
	local sw, sh = math.max(1, UIParent:GetWidth()), math.max(1, UIParent:GetHeight())
	local hw, hh = row.own:GetWidth() / 2 + 2, row.own:GetHeight() / 2 + 2
	local x, y = MAP_W * (0.5 + at.x / sw), MAP_H * (0.5 - at.y / sh)
	row.own:ClearAllPoints()
	row.own:SetPoint("CENTER", row.map, "TOPLEFT", math.max(hw, math.min(MAP_W - hw, x)), -math.max(hh, math.min(MAP_H - hh, y)))
	row.own:SetFrameLevel(row.map:GetFrameLevel() + 3)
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

KIND.fightrow = {
	Build = function(row)
		Panel(row.frame)
		row.keys, row.byKey, row.spots, row.icon = {}, {}, {}, ICON
		row.pick, row.place = Part(row, "combatActionOrderPick"), Part(row, "combatActionPlace")
		row.left = CreateFrame("Frame", nil, row.frame)
		row.left:SetPoint("TOPLEFT", row.frame, "TOPLEFT", PAD, 0)
		row.head1, row.head2, row.head3 = Heading(row, L["Your row"]), Heading(row, L["Place"]), Heading(row, L["Size"])
		row.hint = W.Text(row.frame, T.fonts.small, T.hint)
		row.hint:SetWordWrap(false)
		row.hint:SetJustifyH("RIGHT")
		row.toLeft = OrderArrow(row, Part(row, "combatActionOrderLeft"), true)
		row.toRight = OrderArrow(row, Part(row, "combatActionOrderRight"), false)
		row.empty = W.Wrapping(W.Text(row.frame, T.fonts.label, T.hint))
		row.empty:SetJustifyH("CENTER")
		row.line = W.Solid(row.frame, "BORDER", 1, T.fieldEdge)
		row.line:SetWidth(1)
		Map(row)
		row.size = W.Build("range", row.frame, Bind().Item("appearance.combatActionSize", {}, row.ctx))
		row.size.parentRow = row
		row.size.label:Hide()
		row.move, row.try = Press(row, row.frame, Part(row, "combatActionMove")), Press(row, row.frame, Part(row, "combatActionTry"))
		-- The one of the two that is a setting of its own: marked as the page marks a choice.
		W.ChipWash(row.move, 1)
		row.move.chosen = true
		W.Colour(row.move.face, T.panel)
	end,
	Refresh = function(row)
		if row.held then return end
		row.keys = Groups.Keys()
		row.frameKey = Bind().Value(row.frameItem or Bind().Item("appearance.combatActionFrame", {}, row.ctx)) or "plain"
		local here = {}
		for _, key in ipairs(row.keys) do
			here[key] = true
			if not row.byKey[key] then CardButton(row, key) end
		end
		for key, b in pairs(row.byKey) do b:SetShown(here[key] == true) end
		if not here[row.picked] or W.Off(row.pick) then row.picked = nil end
		local n = #row.keys
		local picked = row.picked ~= nil
		row.hint:SetText(picked and (Moments.NameOf(row.picked) or "") or n > 1 and L["Drag to reorder"] or "")
		W.TextColour(row.hint, picked and T.ink or T.hint)
		for _, b in ipairs({ row.toLeft, row.toRight }) do
			b:SetShown(picked)
			local off = W.Off(b.part)
			b:SetEnabled(not off)
			b.arrow:SetDesaturated(off)
			b.arrow:SetAlpha(off and 0.4 or 1)
		end
		row.empty:SetText(n == 0 and L["Turn on a card below, and it stands here."] or "")
		PaintMap(row)
		row.size:Refresh()
		row.size.low:Hide()
		row.size.high:Hide()
		PaintPress(row.move)
		PaintPress(row.try)
		if row.leftW then SpreadCards(row) end
	end,
	Layout = function(row, width)
		local sideX = width - PAD - SIDE_W
		local mapX = sideX - BLOCK_GAP - MAP_W
		local lineX = mapX - BLOCK_GAP
		row.leftW = lineX - BLOCK_GAP + 4 - PAD
		row.left:SetSize(row.leftW, ROW_H)
		row.head1:SetPoint("TOPLEFT", row.frame, "TOPLEFT", PAD, -13)
		row.head2:SetPoint("TOPLEFT", row.frame, "TOPLEFT", mapX, -13)
		row.head3:SetPoint("TOPLEFT", row.frame, "TOPLEFT", sideX, -13)
		row.line:ClearAllPoints()
		row.line:SetPoint("TOP", row.frame, "TOPLEFT", lineX, -PAD)
		row.line:SetPoint("BOTTOM", row.frame, "BOTTOMLEFT", lineX, PAD)
		row.map:ClearAllPoints()
		row.map:SetPoint("TOPLEFT", row.frame, "TOPLEFT", mapX, -HEADING)
		local picked = row.picked ~= nil
		row.toRight:SetPoint("TOPRIGHT", row.frame, "TOPLEFT", PAD + row.leftW, -12)
		row.toLeft:SetPoint("RIGHT", row.toRight, "LEFT", -T.joined, 0)
		row.hint:ClearAllPoints()
		row.hint:SetPoint("TOPRIGHT", row.frame, "TOPLEFT", PAD + row.leftW - (picked and 62 or 0), -16)
		row.empty:SetPoint("CENTER", row.left, "CENTER", 0, -8)
		row.empty:SetWidth(row.leftW - 40)
		SpreadCards(row)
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
		return ROW_H
	end,
	Part = function(row, path)
		local name = path:match("combatAction(%a+)$")
		if name == "Place" then return row.map, 0 end
		if name == "Size" then return row.size.frame, 0 end
		if name == "Move" then return row.move, 0 end
		if name == "Try" then return row.try, 0 end
		return row.left, 0
	end,
}

---------------------------------------------------------------------------
-- the tiles
---------------------------------------------------------------------------

local TILE_GAP, TILE_LEAST, TILE_MOST = 8, 216, 5
-- With more than three lines of them they are lower, so that sixteen still stand on the page.
local TILE_H, TILE_LOW, LINES = 84, 64, 3
local TILES_HEAD = 30
local BOX_W, BOX_H = 38, 18
local limits

local function LimitText(item) return ("%d%%"):format(math.floor((tonumber(Bind().Value(item)) or 0) + 0.5)) end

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
	b.word = W.Text(b, T.fonts.small, T.hint)
	b.word:SetWordWrap(false)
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
	-- As a row for its tooltip: the option it is the switch of is on it (`item`).
	W.Tip(b, b, TileHover)
	return b
end

-- What stands on a tile now. `later`: its spell is still to be learned.
local function PaintTile(b, later)
	local entry = b.entry
	b.item, b.later = later and entry.laterItem or entry.item, later
	b.off = W.Off(b)
	local on = Bind().Value(b.item) == true
	b.lit = on and not later
	TileHover(b, b.hot == true)
	W.BorderColour(b.edges, b.lit and EDGE_ON or T.fieldEdge)
	b.icon:SetTexture(IconOf(entry.key))
	b.icon:SetDesaturated(not b.lit)
	b.icon:SetAlpha(b.lit and 1 or 0.6)
	b.nameText = Moments.NameOf(entry.key) or entry.key
	W.TextColour(b.name, b.lit and T.ink or T.dim)
	b.wordText = later and L["Not learned yet"] or Card.WordOf(entry.row)
	W.TextColour(b.word, b.lit and T.gold or T.dim)
	W.SwitchLook(b.switch, on, b.off)
	b.box:SetShown(not later and entry.limitItem ~= nil)
	if b.box:IsShown() then
		b.box.text:SetText(LimitText(entry.limitItem))
		W.TextColour(b.box.text, b.lit and T.ink or T.dim)
	end
end

local function LayTile(b, w, h)
	local low = h < TILE_H
	local icon = low and 42 or 52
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
	local said = Fit(b.word, b.wordText, room - (boxed and BOX_W + 6 or 0), 13, 12, 11)
	-- Words too long to share the line with their box: the box goes under the switch.
	local apart = boxed and said + BOX_W + 6 > room
	if apart then said = Fit(b.word, b.wordText, room, 13, 12, 11) end
	local lineH = boxed and not apart and BOX_H or 15
	local top = math.floor((h - nameH - 5 - lineH) / 2)
	b.name:ClearAllPoints()
	b.name:SetPoint("TOPLEFT", b, "TOPLEFT", x, -top)
	b.word:ClearAllPoints()
	b.word:SetPoint("LEFT", b, "TOPLEFT", x, -(top + nameH + 5 + lineH / 2))
	b.word:SetWidth(math.min(said + 1, room))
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
-- then what is still to be learned.
local function Order(row)
	local out, later, known = {}, {}, {}
	for _, entry in ipairs(row.entries) do
		if not Bind().Hidden(entry.item) then
			known[#known + 1] = { row = entry.row, needs = ns.Sense.NeedSet(entry.row), entry = entry }
		elseif entry.laterItem and not Bind().Hidden(entry.laterItem) then
			later[#later + 1] = entry
		end
	end
	for _, slot in ipairs(Groups.ByReason(known)) do out[#out + 1] = slot.entry end
	return out, later
end

KIND.fighttiles = {
	Build = function(row)
		row.heading = Heading(row, L["Pick your cards"])
		row.heading:SetFont(T.display, 18, "")
		row.heading:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -4)
		row.count = W.Text(row.frame, T.fonts.small, T.hint)
		row.count:SetJustifyH("RIGHT")
		row.count:SetWordWrap(false)
		row.count:SetPoint("TOPRIGHT", row.frame, "TOPRIGHT", 0, -8)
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
		local known, later = Order(row)
		row.shown = {}
		for _, b in pairs(row.tiles) do b:Hide() end
		local function Show(entry, waits)
			local b = row.tiles[entry] or Tile(row, entry)
			row.tiles[entry] = b
			PaintTile(b, waits)
			b:Show()
			row.shown[#row.shown + 1] = b
		end
		for _, entry in ipairs(known) do Show(entry, false) end
		for _, entry in ipairs(later) do Show(entry, true) end
		row.count:SetText(Name(row.status))
		-- The panel over the page follows what was set on it.
		if limits and limits:IsShown() then
			for _, r in ipairs(limits.rows or {}) do r:Refresh() end
		end
	end,
	Layout = function(row, width)
		local cols = math.max(1, math.min(TILE_MOST, math.floor((width + TILE_GAP) / (TILE_LEAST + TILE_GAP))))
		local w = math.floor((width - (cols - 1) * TILE_GAP) / cols)
		local n = #row.shown
		local h = math.ceil(n / cols) > LINES and TILE_LOW or TILE_H
		for i, b in ipairs(row.shown) do
			local line = math.floor((i - 1) / cols)
			b.down, b.last = TILES_HEAD + line * (h + TILE_GAP), i % cols == 0
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", row.frame, "TOPLEFT", ((i - 1) % cols) * (w + TILE_GAP), -b.down)
			LayTile(b, w, h)
		end
		return TILES_HEAD + math.ceil(n / cols) * (h + TILE_GAP) - (n > 0 and TILE_GAP or 0)
	end,
	Part = function(row, path)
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
	return IconOf(key or first and first.row.key or "")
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
		row.go = Press(row, row.frame, Part(row, "combatActionPrompt"))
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
		-- Where the view leaves something of those parts to lead to.
		row.go:SetShown(There(row.go.part) and #ns.WindowUI.SubsShown("combat") > 1)
		PaintPress(row.go)
	end,
	-- Left to right with one gap between them all, the button at the right edge; onto a
	-- second line where a language needs it.
	Layout = function(row, width)
		local first = math.ceil(W.Measure(row.frameLabel)) + 9 + row.field:GetWidth()
		local goW = row.go:IsShown() and math.max(150, math.ceil(W.Measure(row.go.label)) + 32) or 0
		row.go:SetSize(math.max(1, goW), T.control)
		local need = first
		for _, b in ipairs(row.pills) do need = need + b:GetWidth() end
		local free = width - 2 * LINE_PAD - need - goW
		local parts = #row.pills + (goW > 0 and 1 or 0)
		local gap = math.min(34, math.floor(free / parts))
		local two = gap < 14
		local y = LINE_H / 2
		if two then gap = math.min(34, math.floor((width - 2 * LINE_PAD - need) / #row.pills)) end
		row.frameLabel:SetPoint("LEFT", row.frame, "TOPLEFT", LINE_PAD, -y)
		row.field:ClearAllPoints()
		row.field:SetPoint("LEFT", row.frame, "TOPLEFT", LINE_PAD + first - row.field:GetWidth(), -y)
		local x = LINE_PAD + first + gap
		for _, b in ipairs(row.pills) do
			b:ClearAllPoints()
			b:SetPoint("LEFT", row.frame, "TOPLEFT", x, -y)
			x = x + b:GetWidth() + gap
		end
		row.go:ClearAllPoints()
		row.go:SetPoint("RIGHT", row.frame, "TOPRIGHT", -LINE_PAD, -(two and y + 36 or y))
		return LINE_H + (two and goW > 0 and 36 or 0)
	end,
	Part = function(row, path)
		local name = path:match("combatAction(%a+)$")
		if name == "Frame" then return row.field, 0 end
		for _, b in ipairs(row.pills) do
			if b.part.item.path == path then return b, 0 end
		end
		return name == "Prompt" and row.go or nil, 0
	end,
}

-- For the pictures and the scenarios: the two panels over the page.
ns.Moments.Page = {
	Limits = function() return limits end,
	Frames = function() return frames end,
	OpenLimits = OpenLimits, OpenFrames = OpenFrames, Pick = PickCard,
}
