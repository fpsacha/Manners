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
local GAP, WIDEST, FOOT = 14, 380, 13
-- As tall as a card grows where the window has the room.
local MOST = 279
local GROUND, OVER = { 0.106, 0.067, 0.078, 1 }, { 0.176, 0.118, 0.133, 1 }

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

function PictureCard:Look(on)
	self.on = on == true
	self.cloth:SetShown(self.on)
	self.sheen:SetShown(self.on)
	self.stitches:SetShown(self.on)
	self.shadow:SetShown(self.on)
	self.plate:SetShown(not self.on)
	W.TextColour(self.name, self.on and T.onCloth or T.ink)
	W.TextColour(self.line, self.on and T.onClothSoft or T.hint)
	if self.box then W.SwitchLook(self.box, self.on) end
	ns.WindowPictures.Grey(self.art, self.box ~= nil and not self.on)
end

function PictureCard:Lay(x, w, h)
	self:ClearAllPoints()
	self:SetPoint("TOPLEFT", self:GetParent(), "TOPLEFT", x, 0)
	self:SetSize(w, h)
	-- Its own stretch of the cloth, as deep as the head's.
	self.cloth:SetTexCoord(0.09 + x / 1024, 0.09 + (x + w) / 1024, 0, h / 375)
	self.stitches:Lay(w, h)
	local pad = 20
	local room = w - 2 * pad - (self.box and W.SWITCH_W + 12 or 0)
	self.name:SetWidth(room)
	self.line:SetWidth(room)
	local words = math.ceil(W.TextHeight(self.name)) + 2 + math.ceil(W.TextHeight(self.line))
	self.line:ClearAllPoints()
	self.line:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", pad, 15)
	self.name:ClearAllPoints()
	self.name:SetPoint("BOTTOMLEFT", self.line, "TOPLEFT", 0, 2)
	if self.box then
		self.box:ClearAllPoints()
		self.box:SetPoint("RIGHT", self, "BOTTOMRIGHT", -pad, 15 + words / 2)
	end
	-- The picture in the middle of what is over the words, no larger than it was drawn for.
	local over = h - words - 15 - 12
	local k = math.min(1.06, w / self.wide, over / self.tall)
	self.art:Draw(self.picture, math.floor(self.wide * k))
	self.art:ClearAllPoints()
	self.art:SetPoint("CENTER", self, "TOP", 0, -(10 + over / 2))
end

-- `picture`: a drawing of WidgetsPictures.lua; `switched`: it has a switch of its own.
function W.PictureCard(parent, picture, switched, press)
	local card = CreateFrame("Button", nil, parent)
	for name, method in pairs(PictureCard) do card[name] = method end
	card:RegisterForClicks("LeftButtonUp")
	card.shadow = W.Slice(card, "BACKGROUND", -7, "Shadow", 14, 9, 5)
	card.shadow:Tint(T.black, 0.55)
	card.cloth = W.Tiling(card, "BACKGROUND", 1, "Cloth", 1024, nil)
	card.cloth:SetAllPoints(card)
	card.sheen = card:CreateTexture(nil, "BACKGROUND", nil, 2)
	card.sheen:SetAllPoints(card)
	W.Gradient(card.sheen, "VERTICAL", { 0, 0, 0, 0.24 }, { 1, 0.843, 0.667, 0.09 })
	card.stitches = W.StitchRound(card, 5)
	card.plate = W.Plate(card, "Panel")
	W.HoverPlate(card)
	card.picture, card.art = picture, ns.WindowPictures.New(card)
	card.wide, card.tall = ns.WindowPictures.Size(picture)
	card.name = W.Wrapping(W.Text(card, T.fonts.large, T.ink))
	card.name:SetFont(T.display, T.cardSize, "")
	card.line = W.Wrapping(W.Text(card, T.fonts.small, T.hint))
	card.box = switched and W.Switch(card) or nil
	card:SetScript("OnClick", function() ns.Guard("options card", press) end)
	return card
end

---------------------------------------------------------------------------
-- the switches of a page, a card each
---------------------------------------------------------------------------

local function IsOn(card) return Bind().Value(card.item) == true end

local function Clicked(card)
	if card.off then return end
	Bind().Commit(card.item, not (Bind().Value(card.item) == true))
	card.row:Refresh()
end

local function Card(row, item, picture)
	local card = CreateFrame("Button", nil, row.frame)
	card:RegisterForClicks("LeftButtonUp")
	card.row, card.item = row, item
	card.ground = W.Solid(card, "BACKGROUND", 0, GROUND)
	card.ground:SetAllPoints(card)
	card.edges = W.Border(card, T.fieldEdge)
	card.art = ns.WindowPictures.New(card)
	card.art:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)
	card.picture = picture
	card.name = W.Text(card, T.fonts.large, T.ink)
	card.name:SetFont(T.display, T.cardSize, "")
	W.Wrapping(card.name)
	card.line = W.Text(card, T.fonts.small, T.hint)
	W.Wrapping(card.line)
	card.box = W.Switch(card)
	card:SetScript("OnClick", function(self) ns.Guard("options card", Clicked, self) end)
	card:SetScript("OnEnter", function(self) if not self.off then W.Colour(self.ground, OVER) end end)
	card:SetScript("OnLeave", function(self) W.Colour(self.ground, GROUND) end)
	return card
end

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
			card.stale = true
			if shown then row.shown[#row.shown + 1] = card end
			card.off = Bind().Disabled(card.item)
			local on = Bind().Value(card.item) == true
			card.name:SetText(card.short or Bind().Text(card.item, "name") or "")
			local waits = card.waits and ns.WindowUI.ModuleWaits(card.page) and Bind().Text(card.waits, "name")
			local says = card.says
			if type(says) == "function" then says = says() end
			-- An extra that is there says how it is set, as its row in the list does.
			local state = card.page and IsOn(card) and ns.WindowUI.PageState(card.page) or nil
			card.line:SetText(waits or state or says or "")
			W.SwitchLook(card.box, on, card.off)
			-- A switch that is off dims its picture: the page is read at a glance.
			ns.WindowPictures.Grey(card.art, not on or card.off)
		end
	end,
	Layout = function(row, width)
		local n = #row.cards -- the width of a full row, whoever is missing
		local w = math.min(WIDEST, math.floor((width - (n - 1) * GAP) / math.max(1, n)))
		local tall, said = 0, 0
		for _, card in ipairs(row.shown or row.cards) do
			-- Read again only after a Refresh: a drag of the window's grip scales the drawing.
			if card.stale or not card.art.drawn then
				tall, card.stale = math.floor(card.art:Draw(card.picture, w) or 0), nil
			else
				tall = math.floor(card.art:Fit(w))
			end
			card.name:SetWidth(w - 2 * FOOT - 42)
			card.line:SetWidth(w - 2 * FOOT)
			said = math.max(said, math.ceil(W.TextHeight(card.name)) + 5 + math.ceil(W.TextHeight(card.line)))
		end
		local least = tall + 6 + said + 12
		local h = math.max(least, row.fill or 0)
		-- The words stay at the foot; the picture is in the middle of what is over them.
		tall = tall + h - least
		for i, card in ipairs(row.shown or row.cards) do
			card:ClearAllPoints()
			card:SetPoint("TOPLEFT", row.frame, "TOPLEFT", (i - 1) * (w + GAP), 0)
			card:SetSize(w, h)
			card.art:ClearAllPoints()
			card.art:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -math.floor((h - least) / 2) / (card.art:GetScale() or 1))
			card.name:ClearAllPoints()
			card.name:SetPoint("TOPLEFT", card, "TOPLEFT", FOOT, -(tall + 6))
			card.line:ClearAllPoints()
			card.line:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -5)
			card.box:ClearAllPoints()
			card.box:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -(tall + 4))
		end
		return h
	end,
	Most = function() return MOST end,
	Part = function(row, path)
		for _, card in ipairs(row.shown or row.cards) do
			if card.item.path == path then return card, 0 end
		end
	end,
}
