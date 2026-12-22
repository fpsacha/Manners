-- Manners: Achievements -- the pinned goals on screen: one to three lines, each
-- an achievement's shield, its name, how far it is ("12 / 75") and a thin bar in
-- its kind's colour. Off until Show pinned goals on screen, or the spyglass on a
-- card, turns it on.
--
-- A click opens the goal's card, a right-click takes its pin off. It moves only
-- in the move mode (Place.lua). It is gone in a fight: the two events that say
-- so are registered only while a line is there to hide. It is painted again when
-- a count moves (Bump, Rules.lua) and never by the clock.

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("achievements"), "Manners module API is missing")
local L = ns.L
local A = ns.Achievements
local W, Art = ns.WindowWidgets, A.Art
if not (W and W.KIND and Art) then return end
local T = W.Theme
local InCombatLockdown = _G.InCombatLockdown

local WIDTH, LINE_H, PAD, SHIELD = 230, 36, 6, 28
local FILL, EDGE = { 0.098, 0.090, 0.075, 0.82 }, { 0.286, 0.263, 0.216, 0.9 }
local HOVER = { 1, 1, 1, 0.07 }

local strip, place
local fighting, listening = false, false

local function Wanted()
	return A.Active() and A.Database().strip.shown
end

local function LineTip(b)
	if not b.def then return false end
	GameTooltip:AddLine(b.def.name, 1, 1, 1)
	GameTooltip:AddLine(b.def.desc, 0.82, 0.78, 0.71, true)
	GameTooltip:AddLine(L["Click to open its card. Right-click to take the pin off."], 0.70, 0.67, 0.60, true)
end

local function Clicked(b, button)
	if not b.def then return end
	if button == "RightButton" then
		GameTooltip:Hide()
		A.TogglePin(b.def)
	else
		A.Open(b.def)
	end
end

local function Line(f, i)
	local b = CreateFrame("Button", nil, f)
	b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	b:SetScript("OnClick", function(self, button) api:Guard("pinned goals", Clicked, self, button) end)
	b:SetSize(WIDTH - 2, LINE_H)
	b:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -(PAD + (i - 1) * LINE_H))
	W.Solid(b, "HIGHLIGHT", nil, HOVER):SetAllPoints(b)
	b.shield = Art.Shield(b, SHIELD)
	b.shield:SetPoint("LEFT", b, "LEFT", PAD, 0)
	b.count = W.Text(b, T.fonts.disabledSmall, T.inkSoft)
	b.count:SetWordWrap(false)
	b.count:SetJustifyH("RIGHT")
	b.count:SetPoint("TOPRIGHT", b, "TOPRIGHT", -8, -7)
	b.name = W.Text(b, T.fonts.normalSmall, T.ink)
	b.name:SetWordWrap(false)
	b.name:SetPoint("TOPLEFT", b, "TOPLEFT", PAD + SHIELD + 8, -7)
	b.bar = Art.Bar(b)
	b.bar:SetHeight(3)
	b.bar:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", PAD + SHIELD + 8, 8)
	Art.Later(b, LineTip)
	return b
end

local function Frame()
	if strip then return strip end
	local f = CreateFrame("Frame", nil, UIParent)
	f:SetFrameStrata("LOW")
	f:SetClampedToScreen(true)
	f:SetSize(WIDTH, PAD * 2 + LINE_H)
	f.fill = W.Solid(f, "BACKGROUND", 0, FILL)
	f.fill:SetAllPoints(f)
	W.Border(f, EDGE)
	f.lines = {}
	f:Hide()
	strip = f
	return f
end

local function DressLine(b, st, def)
	b.def = def
	Art.DressShield(b.shield, def, st)
	b.name:SetText(def.name)
	b.count:SetText(L["%s / %s"]:format(Art.Num(A.Value(st, def)), Art.Num(def.goals[A.TierOf(st, def) + 1])))
	local room = WIDTH - 2 - (PAD + SHIELD + 8) - 8
	local countW = math.ceil(W.Measure(b.count)) + 2
	b.count:SetWidth(countW)
	b.name:SetWidth(math.max(1, room - countW - 6))
	b.bar.share = A.Closeness(st, def)
	W.Colour(b.bar.fill, Art.Rgb(A.THEME[def.theme].colour))
	Art.BarWidth(b.bar, room)
end

local events
local function Listen(on)
	if on == listening then return end
	listening = on
	if not events then
		events = CreateFrame("Frame")
		events:SetScript("OnEvent", function(_, event)
			fighting = event == "PLAYER_REGEN_DISABLED"
			api:Guard("pinned goals", A.PaintStrip)
		end)
	end
	for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
		if on then events:RegisterEvent(event) else events:UnregisterEvent(event) end
	end
end

-- What is pinned and still to do, or nothing at all.
function A.PaintStrip()
	local moving = place.Moving()
	if not (Wanted() or strip) then return end
	local st = A.State()
	local pinned = Wanted() and A.Pinned(st) or {}
	local emptied = listening and #pinned == 0 and Wanted()
	Listen(#pinned > 0)
	-- The last one has gone, taken off here or reached: the line under the switch
	-- that says so is on a page no count draws again (Bump, Rules.lua).
	if emptied then api:Guard("achievements repaint", ns.RefreshOptionsDisplay) end
	if not listening then fighting = false end
	-- Moved with nothing pinned, it shows what would be.
	if moving and #pinned == 0 then pinned = A.NextUp(st, 1) end
	if #pinned == 0 or not moving and (fighting or InCombatLockdown()) then
		if strip then strip:Hide() end
		return
	end
	local f = Frame()
	for i, def in ipairs(pinned) do
		f.lines[i] = f.lines[i] or Line(f, i)
		DressLine(f.lines[i], st, def)
		f.lines[i]:Show()
	end
	for i = #pinned + 1, #f.lines do f.lines[i]:Hide() end
	f:SetHeight(PAD * 2 + #pinned * LINE_H)
	place.Fit()
	if not (f:IsShown() or moving) then place.Put() end
	f:Show()
end

place = A.Placeable({
	id = "achievementStrip", name = L["Manners: pinned goals"], chip = L["Pinned goals"],
	default = { point = "LEFT", x = 24, y = 40 },
	-- A line more or less moves none of the others.
	hangs = true,
	saved = function() return A.Database().strip end,
	frame = Frame,
	wanted = Wanted,
	why = function() return L["Turn on %s, in %s."]:format(L["Show pinned goals on screen"], L["Achievements"]) end,
	show = function() A.PaintStrip() end,
})
A.StripPlace = place

function A.ShowStrip(on)
	A.Database().strip.shown = on == true
	A.PaintStrip()
end

-- On screen: pinned, with the pinned goals shown.
function A.IsTracked(st, def)
	return A.Database().strip.shown and A.IsPinned(st, def)
end

-- The spyglass on a card: pins it and shows the pinned goals in one go; on one
-- that is there already, takes it off.
function A.ToggleTrack(def)
	local st = A.State()
	if A.IsTracked(st, def) then return A.TogglePin(def) end
	A.Database().strip.shown = true
	if not A.IsPinned(st, def) then A.TogglePin(def) end
	A.PaintStrip()
end

-- The module is switched off.
function A.PutAwayStrip()
	place.Stop()
	Listen(false)
	if strip then strip:Hide() end
end
