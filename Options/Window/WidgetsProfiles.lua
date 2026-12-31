-- Manners -- options window: the profiles as cards, the picked one on cloth, in place of the
-- dropdown they are picked from (the layout's widget = "profiles" on profiles.choose). A card
-- has the profile's name, who is on it, and where automatic switching goes to it; a click picks
-- it, and the buttons under the cards act on the one picked. What a card says comes from
-- ns.Profiles.List (AutoProfile.lua), read as the page is painted.

local _, ns = ...
local L = ns.L
local W = ns.WindowWidgets
local T, KIND = W.Theme, W.KIND

local GAP, PAD, FACE, LEAST = 14, 16, 46, 78
-- As high as a card grows where the window has the room.
local MOST = 120
-- The narrowest a card is; and the icon of a profile this character is not on.
local MIN_WIDTH = 270
local BOOK = "Interface\\Icons\\INV_Misc_Book_09"

-- The first letter large, where it is a plain one: a line of its own begins with it.
local function Line(text) return (text:gsub("^[a-z]", string.upper)) end

local function Card(row, i)
	local card = row.cards[i]
	if card then return card end
	card = CreateFrame("Button", nil, row.frame)
	card:RegisterForClicks("LeftButtonUp")
	W.CardGround(card)
	card.face = W.Face(card)
	card.icon = card:CreateTexture(nil, "ARTWORK")
	card.icon:SetTexture(BOOK)
	card.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	card.icon:SetSize(FACE - 6, FACE - 6)
	card.name = W.Wrapping(W.Text(card, T.fonts.large, T.ink))
	card.line = W.Wrapping(W.Text(card, T.fonts.small, T.hint))
	card.used = W.Text(card, T.fonts.small, T.onCloth)
	card.used:SetText(L["In use"])
	card:SetScript("OnClick", function(self)
		ns.Guard("options profiles", function() if not W.Off(row) then W.Apply(row, self.key) end end)
	end)
	row.cards[i] = card
	return card
end

KIND.profiles = {
	Build = function(row) row.cards, row.count = {}, 0 end,
	Refresh = function(row)
		local list, picked = ns.Profiles.List(), ns.WindowBind.Value(row.item)
		for i, it in ipairs(list) do
			local card = Card(row, i)
			card.key, card.picked, card.inUse = it.name, it.name == picked, it.inUse
			card:Dress(card.picked)
			card.name:SetFont(T.display, T.cardSize, "")
			card.name.nameBase = nil
			W.SetName(card.name, it.name)
			local says = { Line(it.who) .. "." }
			if it.where then says[#says + 1] = L["Used in %s."]:format(it.where) end
			if it.start then says[#says + 1] = L["New characters start here."] end
			if it.why then says[#says + 1] = it.why end
			card.line:SetText(table.concat(says, " "))
			W.TextColour(card.name, card.picked and T.onCloth or T.ink)
			W.TextColour(card.line, card.picked and T.onClothSoft or T.hint)
			-- Your face on the one you play with; a book for any other.
			card.face:SetShown(it.inUse)
			card.icon:SetShown(not it.inUse)
			if it.inUse then card.face:Show_("player") end
			card.used:SetShown(it.inUse)
			W.TextColour(card.used, card.picked and T.onCloth or T.ink)
			card:Show()
		end
		for i = #list + 1, #row.cards do row.cards[i]:Hide() end
		row.count = #list
	end,
	Layout = function(row, width)
		local cols = math.max(1, math.min(3, math.floor((width + GAP) / (MIN_WIDTH + GAP))))
		-- One or two stand under the page's halves.
		local gap = GAP
		if cols > 2 and row.count <= 2 then cols, gap = 2, ns.WindowUI.Measures().columns end
		local w = math.floor((width - (cols - 1) * gap) / cols)
		-- What the page hands them is shared by their rows.
		local rows = math.max(1, math.ceil(row.count / cols))
		local least = math.max(LEAST, math.floor(((row.fill or 0) + GAP) / rows) - GAP)
		row.rows = rows
		local y = 0
		for first = 1, row.count, cols do
			local h, sized = least, {}
			local last = math.min(row.count, first + cols - 1)
			for i = first, last do
				local card = row.cards[i]
				local x = PAD + FACE + 12
				local used = card.inUse and math.ceil(W.Measure(card.used)) + 12 or 0
				card.name:SetWidth(w - x - PAD - used)
				card.line:SetWidth(w - x - PAD)
				sized[i] = math.ceil(W.TextHeight(card.name)) + 2 + math.ceil(W.TextHeight(card.line))
				h = math.max(h, sized[i] + 2 * PAD)
			end
			for i = first, last do
				local card, x = row.cards[i], (i - first) * (w + gap)
				card:ClearAllPoints()
				card:SetPoint("TOPLEFT", row.frame, "TOPLEFT", x, -y)
				card:SetSize(w, h)
				card:Stretch(x, w, h)
				card.face:Lay(FACE)
				card.face:ClearAllPoints()
				card.face:SetPoint("LEFT", card, "LEFT", PAD, 0)
				card.icon:ClearAllPoints()
				card.icon:SetPoint("LEFT", card, "LEFT", PAD + 3, 0)
				card.name:ClearAllPoints()
				card.name:SetPoint("TOPLEFT", card, "TOPLEFT", PAD + FACE + 12, -math.floor((h - sized[i]) / 2))
				card.line:ClearAllPoints()
				card.line:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -2)
				card.used:ClearAllPoints()
				card.used:SetPoint("RIGHT", card, "TOPRIGHT", -PAD, -math.floor((h - sized[i]) / 2) - 13)
			end
			y = y + h + GAP
		end
		return math.max(1, y - GAP)
	end,
	Most = function(row) return (row.rows or 1) * (MOST + GAP) - GAP end,
	Natural = function() return MIN_WIDTH end,
}
