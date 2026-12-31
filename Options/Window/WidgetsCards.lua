-- Manners -- options window: picture cards. A few switches drawn as pictures side
-- by side, each an example of what it does with its setting's name, a switch and a line under it: the
-- composite "cards" of the layout, built from the toggles it names. Added to the
-- kinds Widgets.lua started; see there for what a row is.
--
-- A card is a Button with an example at its top (WidgetsPictures.lua), two font strings
-- and the window's own switch. No template, nothing secure, no OnUpdate but the switch's
-- own slide.

local _, ns = ...
local W = ns.WindowWidgets
local T, KIND = W.Theme, W.KIND

local function Bind() return ns.WindowBind end

-- The words stand under the picture; every card is as tall as the one with the most to say.
local GAP = 14
-- As tall as a card grows where the window has the room, and the least its picture is given.
local MOST, PICTURE = 279, { friend = 132, party = 132, passer = 132, speech = 128, services = 96, achievements = 96, companion = 96,
	towns = 96, dungeons = 96, battle = 96, mana = 96, asking = 96 }
-- From a card's top to its picture, and under its words.
local TOP, FOOT = 18, 15
-- What a card shows, by the path of its setting (WidgetsSpeech.lua); the buffs, for any other.
W.READS = {}

---------------------------------------------------------------------------
-- one card
---------------------------------------------------------------------------

-- A picture card (DESIGN.md): the picture over the name, a line, and, where several of a row may
-- be on, a switch. On, or the one chosen, it is cloth with stitches six in from its edge and a
-- shadow; else a plate, and one that is switched off has its picture without colour.
local PictureCard = {}

function PictureCard:Say(name, line)
	self.name:SetText(name)
	self.line:SetText(line)
end

-- `off`: it cannot be used now. `idle`: on, and nothing comes of it yet.
function PictureCard:Look(on, off, idle)
	self.stale = true
	self:Dress(on and not idle)
	W.TextColour(self.name, self.on and T.onCloth or T.ink)
	W.TextColour(self.line, self.on and T.onClothSoft or T.hint)
	if self.box then W.SwitchLook(self.box, on, off) end
	ns.WindowPictures.Grey(self.art, off or self.box ~= nil and not self.on)
end

-- The room of its words at a width, beside its switch or its field; a line too long to stand
-- there goes under both, over the whole card.
local PAD = 20
function PictureCard:Words(w)
	local side = self.side and self.side:GetWidth() - 12 or self.box and W.SWITCH_W
	local room = w - 2 * PAD - (side and side + 12 or 0)
	-- A name with a word longer than its room is written smaller, never broken in two.
	local text, size = self.name:GetText() or "", T.cardSize
	if self.named ~= text .. room then
		self.named = text .. room
		self.name:SetFont(W.FontPath(), size, "")
		self.name:SetWidth(0)
		for word in text:gmatch("[^ ]+") do
			self.name:SetText(word)
			while size > 11 and W.Measure(self.name) > room do
				size = size - 1
				self.name:SetFont(W.FontPath(), size, "")
			end
		end
		self.name:SetText(text)
	end
	self.name:SetWidth(room)
	self.split = side ~= nil and W.Measure(self.line) > room
	self.line:SetWidth(self.split and w - 2 * PAD or room)
	return math.ceil(W.TextHeight(self.name)) + W.UNDER + math.ceil(W.TextHeight(self.line))
end

-- One that has the page's width to itself (`across`): the picture in its left half, the words and
-- the switch in the right.
local ACROSS_H = 150
function PictureCard:LayAcross(w, h)
	local left = math.floor(w * 0.46)
	local side = self.side or self.box
	local room = w - left - PAD - (side and side:GetWidth() + 24 or 0)
	self.name:SetFont(W.FontPath(), T.cardSize, "")
	self.name:SetWidth(room)
	self.line:SetWidth(math.min(W.NOTE_W, room))
	local words = math.ceil(W.TextHeight(self.name)) + 4 + math.ceil(W.TextHeight(self.line))
	self.name:ClearAllPoints()
	self.name:SetPoint("TOPLEFT", self, "TOPLEFT", left, -math.floor((h - words) / 2))
	self.line:ClearAllPoints()
	self.line:SetPoint("TOPLEFT", self.name, "BOTTOMLEFT", 0, -4)
	self.nameY = h - math.floor((h - words) / 2) - 12
	if side then
		side:ClearAllPoints()
		side:SetPoint("RIGHT", self, "RIGHT", -PAD, 0)
	end
	self.art:Draw(self.picture, left - 2 * PAD, h - 2 * TOP, self)
	self.art:ClearAllPoints()
	self.art:SetPoint("TOPLEFT", self, "TOPLEFT", PAD, -TOP)
end

function PictureCard:Least(w)
	if self.across then return ACROSS_H end
	local high = PICTURE[self.picture] or math.min(self.tall, math.floor(self.tall * (w - 2 * GAP) / self.wide))
	return TOP + high + 10 + self:Words(w) + FOOT
end

function PictureCard:Lay(x, w, h)
	self:ClearAllPoints()
	self:SetPoint("TOPLEFT", self:GetParent(), "TOPLEFT", x, 0)
	self:SetSize(w, h)
	self:Stretch(x, w, h)
	if self.across then return self:LayAcross(w, h) end
	local words = self:Words(w)
	self.line:ClearAllPoints()
	self.line:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", PAD, FOOT)
	self.name:ClearAllPoints()
	self.name:SetPoint("BOTTOMLEFT", self.line, "TOPLEFT", 0, W.UNDER)
	self.nameY = FOOT + words - 12
	local side = self.side or self.box
	if side then
		side:ClearAllPoints()
		side:SetPoint("RIGHT", self, "BOTTOMRIGHT", self.side and -14 or -PAD, self.split and self.nameY + 2 or FOOT + words / 2)
	end
	self.art:ClearAllPoints()
	if ns.WindowPictures.IsFlex(self.picture) then
		self.art:Draw(self.picture, w - 2 * GAP, h - words - FOOT - 10 - TOP, self)
		self.art:SetPoint("TOPLEFT", self, "TOPLEFT", GAP, -TOP)
		return
	end
	-- The picture in the middle of what is over the words, no larger than it was drawn for.
	local over = h - words - FOOT - 12
	local k = math.min(1.06, w / self.wide, over / self.tall)
	-- Drawn again only after a Refresh: a drag of the window's grip scales the drawing.
	if self.stale or not self.art.drawn then
		self.art:Draw(self.picture, math.floor(self.wide * k))
		self.stale = nil
	else
		self.art:Fit(math.floor(self.wide * k))
	end
	self.art:SetPoint("CENTER", self, "TOP", 0, -(10 + over / 2) / (self.art:GetScale() or 1))
end

-- `picture`: a drawing of WidgetsPictures.lua; `switched`: it has a switch of its own.
function W.PictureCard(parent, picture, switched, press)
	local card = CreateFrame("Button", nil, parent)
	for name, method in pairs(PictureCard) do card[name] = method end
	card:RegisterForClicks("LeftButtonUp")
	W.CardGround(card)
	card.picture, card.art = picture, ns.WindowPictures.New(card)
	card.wide, card.tall = ns.WindowPictures.Size(picture)
	card.name = W.Wrapping(W.Text(card, T.fonts.large, T.ink))
	card.name:SetFont(W.FontPath(), T.cardSize, "")
	card.line = W.Wrapping(W.Text(card, T.fonts.small, T.hint))
	card.box = switched and W.Switch(card) or nil
	card:SetScript("OnClick", function() ns.Guard("options card", press) end)
	return card
end

---------------------------------------------------------------------------
-- a row of cards
---------------------------------------------------------------------------

-- Cards side by side, all as high as the tallest needs or as the page hands the row. Two over the
-- whole page stand under its halves. Answers the height.
function W.LayCards(row, cards, width)
	local alone = #cards == 1 and (row.item.layout or {}).across == true and width >= 640
	local n = (row.item.layout or {}).across and 1 or math.max(2, #cards)
	if cards[1] then cards[1].across = alone end
	local gap = n == 2 and width >= 640 and ns.WindowUI.Measures().columns or GAP
	local w = math.floor((width - (n - 1) * gap) / n)
	local least = 0
	for _, card in ipairs(cards) do least = math.max(least, card:Least(w)) end
	local h = math.max(least, row.fill or 0)
	for i, card in ipairs(cards) do card:Lay((i - 1) * (w + gap), w, h) end
	-- The ribbon of a changed one stands before its name.
	for _, part in ipairs(row.marks or {}) do
		local card = part.mark:IsShown() and row:PartOf(part.item.path)
		if card then
			part.mark:ClearAllPoints()
			part.mark:SetPoint("LEFT", card, "BOTTOMLEFT", card == cards[1] and -15 or -13, card.nameY)
		end
	end
	return h
end

---------------------------------------------------------------------------
-- the switches of a page, a card each
---------------------------------------------------------------------------

local function Clicked(card)
	if card.off then return end
	Bind().Commit(card.item, not (Bind().Value(card.item) == true))
	card.row:Refresh()
end

local function Card(row, item, picture)
	local card
	card = W.PictureCard(row.frame, picture, true, function() Clicked(card) end)
	-- The pointer tells what the short name leaves out.
	W.Tip(card, { item = item, frame = card, kind = "toggle", bare = true, single = true })
	card.row, card.item = row, item
	return card
end

-- What each of a few settings brings, to read while the switch over them is off: an icon, its name
-- and what it does (the layout's `icons`, and `tips`). Two to a row; nothing of it can be pressed.
KIND.glance = {
	Build = function(row)
		row.lines = {}
		local layout = row.item.layout
		local tips = ns.WindowLayout.tips or {}
		for i, path in ipairs(layout.ids) do
			local item = Bind().Item(path, {}, row.ctx)
			if item then
				local f = CreateFrame("Frame", nil, row.frame)
				f.icon = f:CreateTexture(nil, "ARTWORK")
				f.icon:SetPoint("LEFT", f, "LEFT", 0, 0)
				f.icon:SetTexture(layout.icons[i])
				W.Framed(f.icon)
				f.name = W.Wrapping(W.Text(f, T.fonts.label, T.ink))
				f.line = W.Wrapping(W.Text(f, T.fonts.small, T.hint))
				f.rule = W.Solid(f, "BORDER", nil, T.rule)
				f.rule:SetHeight(1)
				f.rule:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
				f.rule:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
				f.item, f.says = item, (tips[path] or {}).what or ""
				row.lines[#row.lines + 1] = f
			end
		end
	end,
	Refresh = function(row)
		for _, f in ipairs(row.lines) do
			f.name:SetText(Bind().Text(f.item, "name") or "")
			f.line:SetText(f.says)
		end
	end,
	Layout = function(row, width)
		local m = ns.WindowUI.Measures()
		local cols = ns.WindowUI.ColumnsFor(width)
		local w, size = math.floor((width - (cols - 1) * m.columns) / cols), m.foldIcon
		local least = m.fold
		for _, f in ipairs(row.lines) do
			f.name:SetWidth(w - size - 12)
			f.line:SetWidth(w - size - 12)
			f.words = math.ceil(W.TextHeight(f.name)) + W.UNDER + math.ceil(W.TextHeight(f.line))
			least = math.max(least, f.words + 12)
		end
		row.rows = math.ceil(#row.lines / cols)
		local high = math.max(least, math.floor((row.fill or 0) / math.max(1, row.rows)))
		for i, f in ipairs(row.lines) do
			f:SetSize(w, high)
			f:ClearAllPoints()
			f:SetPoint("TOPLEFT", row.frame, "TOPLEFT", ((i - 1) % cols) * (w + m.columns), -math.floor((i - 1) / cols) * high)
			f.icon:SetSize(size, size)
			f.name:ClearAllPoints()
			f.name:SetPoint("TOPLEFT", f, "TOPLEFT", size + 12, -math.floor((high - f.words) / 2))
			f.line:ClearAllPoints()
			f.line:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -W.UNDER)
		end
		return math.max(1, row.rows * high)
	end,
	Most = function(row) return (row.rows or 1) * ns.WindowUI.Measures().foldMost end,
}

KIND.cards = {
	Build = function(row)
		local layout = row.item.layout or {}
		row.cards = {}
		for i, path in ipairs(layout.ids or {}) do
			local item = Bind().Item(path, {}, row.ctx)
			if item then
				local card = Card(row, item, layout.pictures[i])
				card.says, card.short = layout.says[i], (layout.names or {})[i]
				-- A module's card: what its page says while a change waits for a reload.
				card.page = (layout.pages or {})[i]
				-- Nothing in it for this class: not drawn.
				card.useless = card.page and ns.WindowUI.Layout().useless[card.page]
				card.waits = card.page and Bind().Item(path .. "State", {}, row.ctx) or nil
				row.cards[#row.cards + 1] = card
			end
		end
	end,
	Refresh = function(row)
		row.shown = {}
		for _, card in ipairs(row.cards) do
			-- One the model hides (a shout reaches no passer-by) is not drawn, and the rest close up.
			local shown = not Bind().Hidden(card.item) and not (card.useless and card.useless())
			card:SetShown(shown)
			if shown then row.shown[#row.shown + 1] = card end
			card.off = Bind().Disabled(card.item)
			local on = Bind().Value(card.item) == true
			local waits = card.waits and ns.WindowUI.ModuleWaits(card.page) and Bind().Text(card.waits, "name")
			-- An extra that is there says how it is set, as its row in the list does.
			local state = card.page and on and ns.WindowUI.PageState(card.page) or nil
			local says = type(card.says) == "function" and card.says() or card.says
			card:Say(card.short or Bind().Text(card.item, "name") or "", waits or state or says or "")
			-- What its picture is of, read here and only here: a drag lays it again and asks nothing.
			if shown then (W.READS[card.item.path] or ns.WindowPictures.Read)(card) end
			-- One that is there and does nothing yet: its plate, its picture without colour.
			card:Look(on, card.off, card.page ~= nil and on and ns.WindowUI.PageIdle(card.page))
		end
	end,
	Layout = function(row, width) return W.LayCards(row, row.shown or row.cards, width) end,
	Most = function(row) return (row.item.layout or {}).most or MOST end,
	Part = function(row, path)
		for _, card in ipairs(row.shown or row.cards) do
			if card.item.path == path then return card, 0 end
		end
	end,
}
