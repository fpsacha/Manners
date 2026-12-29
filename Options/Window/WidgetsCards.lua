-- Manners -- options window: painted cards. A few switches drawn as pictures side
-- by side, each a scene with its setting's name, a switch and a line under it: the
-- composite "cards" of the layout, built from the toggles it names. Added to the
-- kinds Widgets.lua started; see there for what a row is.
--
-- A card is a Button with one texture (Textures/Scenes: a painting with
-- round corners and a dark foot of its own, where the words lie), two font
-- strings and the window's own switch. No template, nothing secure, no OnUpdate but
-- the switch's own slide.

local _, ns = ...
local W = ns.WindowWidgets
local T, KIND = W.Theme, W.KIND

local function Bind() return ns.WindowBind end

local ART = "Interface\\AddOns\\Manners\\Textures\\Scenes\\"
-- A card is a little taller than it is wide, its picture square at the top; the words lie on
-- the picture's own dark foot.
local GAP, SHAPE, WIDEST = 16, 0.92, 360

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
	card.art = card:CreateTexture(nil, "ARTWORK")
	card.art:SetTexture(ART .. picture)
	card.art:SetPoint("TOPLEFT")
	card.name = W.Text(card, T.fonts.large, T.ink)
	card.name:SetFont(T.display, 17, "")
	W.Wrapping(card.name)
	card.line = W.Text(card, T.fonts.small, T.hint)
	W.Wrapping(card.line)
	card.box = W.Switch(card)
	card.box.word:Hide()
	card:SetScript("OnClick", function(self) ns.Guard("options card", Clicked, self) end)
	card:SetScript("OnEnter", function(self) if not self.off then self.art:SetVertexColor(1.12, 1.12, 1.12) end end)
	card:SetScript("OnLeave", function(self) ns.Guard("options card", row.Refresh, row) end)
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
			local v = (on and not card.off) and 1 or 0.45
			card.art:SetVertexColor(v, v, v)
		end
	end,
	Layout = function(row, width)
		local n = #row.cards -- the width of a full row, whoever is missing
		local w = math.min(WIDEST, math.floor((width - (n - 1) * GAP) / math.max(1, n)))
		local h = math.floor(w * SHAPE)
		for i, card in ipairs(row.shown or row.cards) do
			card:ClearAllPoints()
			card:SetPoint("TOPLEFT", row.frame, "TOPLEFT", (i - 1) * (w + GAP), 0)
			card:SetSize(w, h)
			card.art:SetSize(w, h)
			card.art:SetTexCoord(0, 1, 1 - SHAPE, 1)
			card.line:ClearAllPoints()
			card.line:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 13, 11)
			card.line:SetWidth(w - 26)
			card.name:ClearAllPoints()
			card.name:SetPoint("BOTTOMLEFT", card.line, "TOPLEFT", 0, 5)
			card.name:SetWidth(w - 26 - 42)
			card.box:ClearAllPoints()
			card.box:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -12, 11 + math.ceil(W.TextHeight(card.line)) + 4)
		end
		return h
	end,
}
