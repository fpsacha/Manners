-- Manners -- the combat cards' sample: a strip pinned over the In a fight page's Look
-- (WindowLayout.pinned, painted by Options/Window/WindowChrome.lua as Prompt
-- look's stage is), with up to three of the player's own cards lit in the look worn, or
-- the one under the pointer in the gallery. A look is tried here and nowhere else: the
-- cards on the screen stood over the very settings being chosen.
--
-- Plain frames dressed by the cards' own code (MomentsCard.lua), so what is shown is the
-- card and no drawing of it. The strip is as tall whatever the look, or the gallery
-- would move under the pointer. Nothing here is secure, and nothing is dressed in a fight.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local L = ns.L
local Moments = assert(ns.Moments, "Moments.lua loads first")
local Card = assert(ns.MomentCard, "MomentsCard.lua loads first")
local Sense = assert(ns.Sense, "MomentsSense.lua loads first")
local InCombatLockdown = _G.InCombatLockdown

local Sample = {}
Moments.Sample = Sample

local MOST = 3
local MARGIN, PAD, LINE, WELL = 28, 8, 18, 96
-- The tallest a card is drawn: the light round it needs the rest of the well.
local TALLEST = 62

local strip

-- The cards shown: those switched on, else what the character has learned, else the
-- class's first ones.
local function Rows()
	local all, on, has = ns.MOMENTS and ns.MOMENTS[ns.caps.class] or {}, {}, {}
	local switches = ns.db.profile.moments
	for _, row in ipairs(all) do
		if Moments.NameOf(row.key) and Moments.IconOf(row.key) then
			if Moments.Has(row.key) then
				has[#has + 1] = row
				if switches[row.key] == true then on[#on + 1] = row end
			end
		end
	end
	if #on > 0 then return on end
	if #has > 0 then return has end
	return all
end

local function NewCard(parent)
	local f = CreateFrame("Frame", nil, parent)
	local slot = { button = f, face = f }
	slot.inner = CreateFrame("Frame", nil, f)
	slot.inner:SetAllPoints(f)
	slot.mark = CreateFrame("Frame", nil, f)
	slot.mark:SetAllPoints(f)
	slot.cover = CreateFrame("Frame", nil, f)
	Card.Build(slot)
	return slot
end

local function Make(bar, W)
	local s = CreateFrame("Frame", nil, bar)
	s.eyebrow = W.Text(s, W.Theme.fonts.normalSmall, W.Theme.hint)
	s.eyebrow:SetPoint("BOTTOMLEFT", s, "TOPLEFT", MARGIN, -(PAD + LINE - 4))
	s.eyebrow:SetWordWrap(false)
	s.title = W.Text(s, W.Theme.fonts.normal, W.Theme.gold)
	s.title:SetPoint("BOTTOMLEFT", s.eyebrow, "BOTTOMRIGHT", 6, 0)
	s.title:SetWordWrap(false)
	s.well = CreateFrame("Frame", nil, s)
	W.Solid(s.well, "BACKGROUND", 0, W.Theme.field):SetAllPoints(s.well)
	W.Border(s.well, W.Theme.fieldEdge)
	if s.well.SetClipsChildren then s.well:SetClipsChildren(true) end
	s.cards = {}
	return s
end

local function Fill(s)
	local p = ns.db.profile.prompt
	local key = Moments.CombatStyle(p)
	s.eyebrow:SetText(Moments.tried and L["Trying on"] or L["Wearing"])
	s.title:SetText((ns.Looks.Card(key)))
	if InCombatLockdown() then return end
	local w, h = Moments.CardSize(p)
	local k = math.min(1, TALLEST / h)
	local gap = math.max(6, tonumber(ns.db.profile.moments.gap) or 6)
	-- An icon alone shows its light past its edge: room for it.
	if Card.IsSquare(key) then gap = math.max(gap, math.floor(h * 0.4)) end
	local rows = Rows()
	local n = math.min(MOST, #rows)
	local room = s.room - 2 * PAD
	while n > 1 and (n * w + (n - 1) * gap) * k > room do n = n - 1 end
	if n > 0 then k = math.min(k, room / w) end
	local whole = n * w + (n - 1) * gap
	for i = 1, math.max(n, #s.cards) do
		local slot = s.cards[i]
		if i <= n then
			if not slot then
				slot = NewCard(s.well)
				s.cards[i] = slot
			end
			local row = rows[i]
			slot.row, slot.name, slot.needs = row, Moments.NameOf(row.key), Sense.NeedSet(row)
			slot.watchName = slot.name
			local icon = Moments.IconOf(row.key)
			if icon ~= slot.iconFile then Card.SetIcon(slot, icon) end
			slot.button:SetScale(k)
			slot.button:SetSize(w, h)
			slot.button:ClearAllPoints()
			slot.button:SetPoint("CENTER", s.well, "CENTER", (i - 1) * (w + gap) + w / 2 - whole / 2, 0)
			local sig = Card.Signature(slot, key, w, h) .. tostring(icon)
			if sig ~= slot.dressSig then
				Card.Dress(slot, key, w, h)
				slot.dressSig = sig
			end
			slot.button:Show()
			Card.ShowReason(slot, "lit")
			Card.Pulse(slot, true)
		else
			Card.Pulse(slot, false)
			slot.button:Hide()
		end
	end
end

-- Placed at the top of the bar, `width` wide: its height, 0 on the page's other parts.
function Sample.Paint(bar, width, W)
	local ui = ns.WindowUI
	local sub = ui.SubInView("combat")
	if not (sub and sub.key == "combat.adjust") or MannersAPI:ModuleActive("combat") ~= true then
		Sample.Hide()
		return 0
	end
	strip = strip or Make(bar, W)
	local s = strip
	s.room = math.max(300, width - 2 * MARGIN)
	s:ClearAllPoints()
	s:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
	s:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
	s.height = PAD + LINE + WELL + PAD
	s:SetHeight(s.height)
	s.well:ClearAllPoints()
	s.well:SetPoint("TOPLEFT", s, "TOPLEFT", MARGIN, -(PAD + LINE))
	s.well:SetSize(s.room, WELL)
	s:Show()
	Fill(s)
	return s.height
end

function Sample.Hide()
	if strip then strip:Hide() end
end

-- A look under the pointer, or a setting of the cards' look: drawn again where it is.
function Sample.Touch()
	if strip and strip:IsShown() then Fill(strip) end
end

-- For the tests; nil until the page has been drawn.
function Sample.Frame() return strip end

local layout = ns.WindowLayout
if layout then
	layout.pinned = layout.pinned or {}
	layout.pinned.combat = Sample
end
