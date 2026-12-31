-- Manners: Achievements -- the painted pieces and the small ones the page is
-- made of (Standing.lua, Board.lua and Records.lua draw with them).
--
-- The textures are this module's own, so they ship with it alone: the crests of
-- the twelve ranks, the frame round an achievement's icon in four metals, the
-- covered shield of a hidden moment, an emblem for each kind and the pin's star.
-- tools/make_achievement_textures.py cuts them from the paintings in
-- art/achievements/; nothing here draws a picture.

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("achievements"), "Manners module API is missing")
local L = ns.L
local A = assert(ns.Achievements, "Defs.lua comes first")
local W = ns.WindowWidgets
if not (W and W.KIND) then return end
local T = W.Theme

local Art = {}
A.Art = Art

local PATH = "Interface\\AddOns\\Manners_Achievements\\Textures\\"
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

-- The square that covers a frame's whole opening, in shares of the frame from
-- its top left corner (art/achievements/pieces.json, shield.icon_square).
local ICON = { left = 0.11719, top = 0.11328, right = 0.88281, bottom = 0.87891 }

-- The metal by how many goals are left to reach: an achievement of one goal
-- goes straight to gold, one of three by way of bronze and silver.
local METALS = { [0] = "ShieldGold", "ShieldSilver", "ShieldBronze" }

function Art.Crest(rank)
	return ("%sRank%02d"):format(PATH, rank)
end

function Art.Pin()
	return PATH .. "Pin"
end

-- The notice's ribbon with its shield, and the mask over the shield's opening.
function Art.Banner() return PATH .. "Banner" end
function Art.BannerMask() return PATH .. "BannerMask" end

function Art.EmblemFile(theme)
	return PATH .. A.THEME[theme].emblem
end

-- The art is stored at 128 and drawn from there down to 28: the client is asked
-- for its smoother filter, as it uses for its own maps at any zoom.
function Art.Put(tex, file)
	tex:SetTexture(file, nil, nil, "TRILINEAR")
end

-- "ec8fa3" as { r, g, b }.
function Art.Rgb(hex)
	return { (tonumber(hex:sub(1, 2), 16) or 255) / 255, (tonumber(hex:sub(3, 4), 16) or 255) / 255,
		(tonumber(hex:sub(5, 6), 16) or 255) / 255 }
end

-- 1234 as 1,234 (the client's own way where it has one).
function Art.Num(n)
	n = tonumber(n) or 0
	if type(BreakUpLargeNumbers) == "function" then
		local s = BreakUpLargeNumbers(n)
		if type(s) == "string" then return s end
	end
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

function Art.Dated(at)
	return date("%Y-%m-%d", at)
end

-- A font string of the window's at a size of its own.
function Art.Size(fs, size)
	local path, _, flags = fs:GetFont()
	fs:SetFont(path or W.FontPath(), size, flags or "")
	return fs
end

---------------------------------------------------------------------------
-- an achievement's shield
---------------------------------------------------------------------------

-- The frame with the achievement's icon cut to its opening.
-- `plain`: in the options window, which has no metal in it: the icon alone, square, in a dark line,
-- an amber one once every goal is reached; only a hidden moment keeps its covered shield.
function Art.Shield(parent, size, plain)
	local s = CreateFrame("Frame", nil, parent)
	s.plain = plain
	if plain then
		s.line = W.Solid(s, "BORDER", 0, T.black)
		s.line:SetPoint("TOPLEFT", s, "TOPLEFT", -1, 1)
		s.line:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", 1, -1)
	end
	s.face = s:CreateTexture(nil, "ARTWORK", nil, 0)
	s.face:SetAllPoints(s)
	s.icon = s:CreateTexture(nil, "ARTWORK", nil, 1)
	s.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
	if not plain and s.CreateMaskTexture and s.icon.AddMaskTexture then
		s.mask = s:CreateMaskTexture()
		s.mask:SetTexture(PATH .. "ShieldMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		s.mask:SetAllPoints(s)
		s.icon:AddMaskTexture(s.mask)
	end
	Art.ShieldSize(s, size)
	return s
end

function Art.ShieldSize(s, size)
	s:SetSize(size, size)
	s.icon:ClearAllPoints()
	if s.plain then
		s.icon:SetAllPoints(s)
		return
	end
	s.icon:SetPoint("TOPLEFT", s, "TOPLEFT", size * ICON.left, -size * ICON.top)
	s.icon:SetPoint("BOTTOMRIGHT", s, "TOPLEFT", size * ICON.right, -size * ICON.bottom)
end

-- A hidden one's cloth, cold, warm and nearly there (A.Warmth): the painting
-- itself is the middle one.
local CLOTH = { [0] = { 0.72, 0.80, 0.94 }, { 1, 1, 1 }, { 1, 0.80, 0.52 } }

-- In the window: the painting only for a hidden one, the line for the rest.
local function Plain(s)
	if not s.plain then return end
	local veiled = s.metal == "Veiled"
	s.face:SetShown(veiled)
	s.line:SetShown(not veiled)
	W.Colour(s.line, s.metal == "ShieldGold" and T.amber or T.black)
end

-- Dressed for `def` as the character has it: the metal of the goals reached,
-- the icon in grey until something was counted for it, a hidden one under its
-- cloth, warmer as it is nearer. `away`: one this character cannot earn. `goal`: the metal it had then,
-- when that goal was the last one reached.
function Art.DressShield(s, def, st, away, goal)
	local tier = goal or A.TierOf(st, def)
	if A.Secret(st, def) then
		s.metal = "Veiled"
		s.icon:Hide()
	else
		s.metal = tier > 0 and METALS[#def.goals - tier] or "ShieldNone"
		local started = tier > 0 or A.Value(st, def) > 0
		s.icon:SetTexture(A.ICONS .. def.icon)
		s.icon:SetDesaturated(not started)
		s.icon:SetAlpha(started and 1 or 0.6)
		s.icon:Show()
	end
	Art.Put(s.face, PATH .. s.metal)
	s.warmth = s.metal == "Veiled" and A.Warmth(st, def) or nil
	W.Colour(s.face, s.warmth and CLOTH[s.warmth] or T.white)
	Plain(s)
	s:SetAlpha(away and 0.55 or 1)
end

-- A season's seal (Weekly.lua): its own icon in gold once the season earned it, in
-- the bare frame and in grey until then.
function Art.DressSeal(s, season)
	s.metal = season.sealed and "ShieldGold" or "ShieldNone"
	s.icon:SetTexture(season.icon)
	s.icon:SetDesaturated(not season.sealed)
	s.icon:SetAlpha(season.sealed and 1 or 0.6)
	s.icon:Show()
	s.warmth = nil
	W.Colour(s.face, T.white)
	Art.Put(s.face, PATH .. s.metal)
	Plain(s)
end

-- The emblem of a kind. The calling's has its field left out of it: the field is a
-- grey one of its own under the rim and the book, and it alone takes the class's
-- colour. A white one (a priest's) is a warm dusk instead: white under the white
-- book was a shield switched off.
local DUSK = { 0.62, 0.55, 0.42 }
function Art.Emblem(tex, theme)
	Art.Put(tex, PATH .. theme.emblem)
	W.Colour(tex, T.white)
	if theme.tint and not tex.field then
		tex.field = tex:GetParent():CreateTexture(nil, "ARTWORK", nil, -1)
		tex.field:SetAllPoints(tex)
		Art.Put(tex.field, PATH .. "CallingField")
	end
	if tex.field then
		tex.field:SetShown(theme.tint == true)
		local c = Art.Rgb(theme.colour)
		W.Colour(tex.field, math.min(c[1], c[2], c[3]) > 0.9 and DUSK or c)
	end
end

---------------------------------------------------------------------------
-- small pieces
---------------------------------------------------------------------------

local TRACK = { 0.071, 0.071, 0.078 }

-- A bar: a dark track and a fill, the fill's share kept until it is laid out.
function Art.Bar(parent, fill)
	local bar = CreateFrame("Frame", nil, parent)
	bar.track = W.Solid(bar, "BACKGROUND", 0, TRACK)
	bar.track:SetAllPoints(bar)
	bar.fill = W.Solid(bar, "ARTWORK", 0, fill or T.amber)
	bar.fill:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
	bar.fill:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, 0)
	bar.share = 0
	return bar
end

function Art.BarWidth(bar, width)
	bar:SetWidth(math.max(1, width))
	local w = math.floor(width * math.max(0, math.min(1, bar.share)) + 0.5)
	bar.fill:SetWidth(math.max(1, w))
	bar.fill:SetShown(w > 0)
end

-- A small round dot, `rim` round it so it reads on a painted edge.
function Art.Dot(parent, size, colour)
	local dot = CreateFrame("Frame", nil, parent)
	dot:SetSize(size, size)
	dot.rim = dot:CreateTexture(nil, "ARTWORK", nil, 0)
	dot.rim:SetTexture(ROUND)
	dot.rim:SetAllPoints(dot)
	W.Colour(dot.rim, T.side)
	dot.core = dot:CreateTexture(nil, "ARTWORK", nil, 1)
	dot.core:SetTexture(ROUND)
	dot.core:SetPoint("TOPLEFT", dot, "TOPLEFT", 2, -2)
	dot.core:SetPoint("BOTTOMRIGHT", dot, "BOTTOMRIGHT", -2, 2)
	W.Colour(dot.core, colour)
	return dot
end

-- A tooltip after the window's second of hover (W.TIP_DELAY), put away on
-- leaving or a press; `fill(frame)` adds the lines, and answers false for none.
local tipId = 0
local function ShowTip(frame, id, fill)
	if id ~= tipId or (frame.IsVisible and not frame:IsVisible()) then return end
	GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
	if fill(frame) == false then
		GameTooltip:Hide()
		return
	end
	GameTooltip:Show()
end

function Art.Later(frame, fill)
	frame:SetScript("OnEnter", function(self)
		tipId = tipId + 1
		local id = tipId
		C_Timer.After(W.TIP_DELAY or 1, function() api:Guard("achievement tooltip", ShowTip, self, id, fill) end)
	end)
	frame:SetScript("OnLeave", function()
		tipId = tipId + 1
		GameTooltip:Hide()
	end)
	if frame.HookScript then frame:HookScript("OnMouseDown", function()
		tipId = tipId + 1
		GameTooltip:Hide()
	end) end
end

-- A flat button of no words of its own, clicked through the guard.
function Art.Hit(parent, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:RegisterForClicks("LeftButtonUp")
	b:SetScript("OnClick", function(self) api:Guard("achievement click", onClick, self) end)
	return b
end

-- A word on the window's plate: a kind or a part of the Show choice. Chosen, it is a dull amber,
-- as a switch that is on.
function Art.Choice(parent, onClick)
	local b = Art.Hit(parent, onClick)
	W.ChipWash(b)
	b.label = W.Text(b, T.fonts.small, T.ink)
	b.label:SetWordWrap(false)
	return b
end

function Art.ChoiceLook(b, on)
	b.on, b.chosen = on, on
	W.ChipLook(b)
end

-- The star that pins an achievement to Next up: gold while it is pinned, a dim
-- grey while it is not. `b.def` is what it pins.
local function StarTip(b)
	if not b.def then return false end
	local pinned = A.IsPinned(A.State(), b.def)
	GameTooltip:AddLine(pinned and L["Pinned to Next up. Click to take the pin off."]
		or L["Pin it to Next up. Three at most: a fourth takes the place of the oldest."], 1, 1, 1, true)
end

function Art.Star(parent, size)
	local b = Art.Hit(parent, function(self)
		if not self.def then return end
		A.TogglePin(self.def)
		Art.Repaint()
	end)
	b:SetSize(size + 6, size + 6)
	b.star = b:CreateTexture(nil, "ARTWORK")
	b.star:SetSize(size, size)
	b.star:SetPoint("CENTER", b, "CENTER", 0, 0)
	Art.Put(b.star, Art.Pin())
	W.Solid(b, "HIGHLIGHT", nil, { 1, 1, 1, 0.10 }):SetAllPoints(b)
	Art.Later(b, StarTip)
	return b
end

-- The spyglass that puts an achievement on screen, beside its star: in colour
-- while it is there. Its picture is in the files of all five clients
-- (ManifestInterfaceData, wago.tools, 2026-12-18).
local function TrackTip(b)
	if not b.def then return false end
	GameTooltip:AddLine(A.IsTracked(A.State(), b.def) and L["On screen. Click to take it off."]
		or L["Track on screen: pins it, and shows your pinned goals over the game."], 1, 1, 1, true)
end

function Art.Track(parent, size)
	local b = Art.Hit(parent, function(self)
		if not self.def then return end
		A.ToggleTrack(self.def)
		Art.Repaint()
	end)
	b:SetSize(size + 6, size + 6)
	b.glass = b:CreateTexture(nil, "ARTWORK")
	b.glass:SetSize(size, size)
	b.glass:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.glass:SetTexture(A.ICONS .. "INV_Misc_Spyglass_01")
	b.glass:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	W.Solid(b, "HIGHLIGHT", nil, { 1, 1, 1, 0.10 }):SetAllPoints(b)
	Art.Later(b, TrackTip)
	return b
end

function Art.TrackLook(b, def, tracked)
	b.def, b.tracked = def, tracked
	b.glass:SetDesaturated(not tracked)
	b.glass:SetAlpha(tracked and 1 or 0.45)
end

function Art.StarLook(b, def, pinned)
	b.def, b.pinned = def, pinned
	b.star:SetDesaturated(not pinned)
	b.star:SetAlpha(pinned and 1 or 0.38)
end

-- The page painted again, after a click on it changed what it shows.
function Art.Repaint()
	if ns.RefreshOptionsDisplay then api:Guard("achievements repaint", ns.RefreshOptionsDisplay) end
end
