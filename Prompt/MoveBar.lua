-- Manners -- the move screen's one bar (Move.lua): one line at the top of the screen, or at
-- its foot where a piece lies under it. Only what applies is on it, nothing greyed:
--   nothing chosen   All cards - 48 +, One row, Tidy up, Snap, Try it
--   a group          Size, Gap, Row or Column, Same size for all; Usual place for the only one
--   one card         Size, Same size for all
--   anything else    Size where it has one, Usual place when it is elsewhere
-- and Undo, Cancel once something changed, and Done, which never moves: the right end is
-- fixed and the bar grows to the left. While something is moved it fades and lets the mouse
-- through. "Keep the changes?" is asked on its own line.
--
-- Everything here is a plain frame, drawn out of a fight only.

local _, ns = ...
local L = ns.L
local Mover = assert(ns.Mover, "Move.lua loads first")
local InCombatLockdown = _G.InCombatLockdown

local GROUND, EDGE, FIELD = Mover.DARK, { 0.200, 0.251, 0.357 }, { 0.118, 0.157, 0.243 }
local INK, SOFT, GOLD, BRIGHT, NIGHT = { 0.925, 0.894, 0.824 }, { 0.655, 0.635, 0.580 }, Mover.GOLD, { 1, 0.85, 0.52 }, { 0.13, 0.10, 0.06 }
local HIGH, TEXT, STEPPER = 40, 16, 24
-- Its right end, from the middle of the screen, and the room between two things on it.
local RIGHT, APART, IN = 280, 18, 12
local FADED = 0.22

local bar
local parts, shownParts = {}, {}
local atFoot, barRight = false, RIGHT

local function Do(fn, ...)
	if InCombatLockdown() then return end
	ns.Guard("move screen", fn, ...)
	Mover.Stale()
	Mover.Repaint()
end

---------------------------------------------------------------------------
-- the parts
---------------------------------------------------------------------------

local function Hot(b, on)
	b.hot = on
	if b.gold then
		Mover.Tint({ b.fill }, on and BRIGHT or GOLD)
	elseif b.fill then
		Mover.Tint({ b.fill }, on and EDGE or FIELD)
	else
		local c = on and BRIGHT or INK
		b.label:SetTextColor(c[1], c[2], c[3])
	end
end

-- Words to click, a gold button (Done) or a square stepper.
local function Button(text, kind, onClick)
	local b = CreateFrame("Button", nil, bar)
	b.label = Mover.Text(b, TEXT, kind == "gold" and NIGHT or INK)
	b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
	if kind then
		b.gold = kind == "gold"
		b.fill = Mover.Solid(b, "BACKGROUND", b.gold and GOLD or FIELD)
		b.fill:SetAllPoints(b)
		if not b.gold then Mover.Edges(b, EDGE, 1, 1, 0) end
	end
	function b:Say(t)
		self.label:SetText(t)
		local w = Mover.Wide(self.label)
		self:SetSize(kind == "gold" and math.max(84, w + 32) or kind == "step" and STEPPER or w,
			kind == "gold" and 28 or kind == "step" and STEPPER or HIGH - 2)
	end
	b:Say(text)
	b:SetScript("OnEnter", function(self) Hot(self, true) end)
	b:SetScript("OnLeave", function(self) Hot(self, false) end)
	b:SetScript("OnClick", function() onClick() end)
	Hot(b, false)
	return b
end

local function Label(text, c)
	local fs = Mover.Text(bar, TEXT, c)
	fs:SetText(text)
	fs.words = true
	return fs
end

-- All cards bigger or smaller, a group's or a card's size, a group's gap: by one step.
local function Size(by)
	local p = Mover.Chosen()
	if p then return Mover.Grow(p.id, by) end
	Mover.Stepped("size all", function() return Mover.Cards().Step(by * 2) end)
end
local function Gap(by)
	local p = Mover.Chosen()
	Mover.Stepped("gap " .. p.id, function() return p.by.SetGap(p, by) end)
end

local function Build()
	local function Add(key, part) parts[key] = part end
	Add("all", Label(L["All cards"], SOFT))
	Add("size", Label(L["Size"], SOFT))
	Add("less", Button("-", "step", function() Do(Size, -1) end))
	Add("sizeIs", Label("", INK))
	Add("more", Button("+", "step", function() Do(Size, 1) end))
	Add("gap", Label(L["Gap"], SOFT))
	Add("nearer", Button("-", "step", function() Do(Gap, -1) end))
	Add("gapIs", Label("", INK))
	Add("wider", Button("+", "step", function() Do(Gap, 1) end))
	Add("turn", Button("", nil, function()
		Do(function()
			local p = Mover.Chosen()
			Mover.Checkpoint()
			p.by.Turn(p)
		end)
	end))
	Add("same", Button(L["Same size for all"], nil, function()
		Do(function()
			local p = Mover.Chosen()
			Mover.Cards().SameSize(p.by.Size(p))
		end)
	end))
	Add("oneRow", Button(L["One row"], nil, function() Do(function() Mover.Cards().OneRow() end) end))
	Add("tidy", Button(L["Tidy up"], nil, function() Do(function() Mover.Cards().Tidy() end) end))
	Add("snap", Button(L["Snap"], nil, function() Mover.ToggleSnap() end))
	local snap = parts.snap
	snap.track = Mover.Solid(snap, "ARTWORK", GOLD)
	snap.track:SetSize(34, 16)
	snap.track:SetPoint("RIGHT", snap, "RIGHT", 0, 0)
	snap.knob = Mover.Solid(snap, "OVERLAY", NIGHT)
	snap.knob:SetSize(12, 12)
	snap.label:ClearAllPoints()
	snap.label:SetPoint("LEFT", snap, "LEFT", 0, 0)
	snap:SetWidth(Mover.Wide(snap.label) + 10 + 34)
	Add("home", Button(L["Usual place"], nil, function()
		Do(function()
			local p = Mover.Chosen()
			Mover.Checkpoint()
			if p.thing then Mover.Steady(p.thing.back) else p.by.Home(p) end
		end)
	end))
	Add("rule", Mover.Solid(bar, "ARTWORK", EDGE))
	parts.rule:SetSize(1, 26)
	Add("undo", Button(L["Undo"], nil, function() Do(Mover.Undo) end))
	Add("cancel", Button(L["Cancel"], nil, function() Mover.Discard() end))
	Add("try", Button(L["Try it"], nil, function() Mover.Try() end))
	Add("stop", Button(L["Stop"], nil, function() Mover.EndTry() end))
	Add("place", Label(L["Drag the button where you want it"], INK))
	Add("ask", Label(L["Keep the changes?"], INK))
	Add("keep", Button(L["Keep"], "gold", function() Mover.Finish() end))
	Add("drop", Button(L["Drop"], nil, function() Mover.Discard() end))
	Add("stay", Button(L["Stay"], nil, function() Do(Mover.Ask, false) end))
	Add("done", Button(L["Done"], "gold", function() Mover.Finish() end))
end

function Mover.Bar() return bar end
function Mover.BarPart(key)
	local part = parts[key]
	return part and part:IsShown() and part or nil
end
-- What is on it now, from left to right.
function Mover.BarParts() return shownParts end

---------------------------------------------------------------------------
-- what is on it
---------------------------------------------------------------------------

local function Wanted()
	if Mover.Trying() then return { "stop" } end
	if Mover.Asking() then return { "ask", "keep", "drop", "stay" } end
	if ns.PromptMove.FromSetup() then return { "place", "done" } end
	local out = {}
	local function Put(...) for _, key in ipairs({ ... }) do out[#out + 1] = key end end
	local p, cards = Mover.Chosen(), Mover.Cards()
	local any = cards and cards.Any()
	if p then
		local size, _, _, _, percent = p.by.Size(p)
		if size then
			Put("size", "less", "sizeIs", "more")
			parts.sizeIs:SetText(Mover.SizeText(size, percent))
		end
		if p.group and not p.key and p.n > 1 then
			Put("gap", "nearer", "gapIs", "wider", "turn")
			parts.gapIs:SetText(tostring(p.gap))
			parts.turn:Say(p.upright and L["Row"] or L["Column"])
		end
		if p.group and not cards.AllOf(size) then Put("same") end
		if p.away or p.thing and p.thing.away and p.thing.away() then Put("home") end
	else
		if any then
			local low, high = cards.Sizes()
			Put("all", "less", "sizeIs", "more")
			parts.sizeIs:SetText(low == high and tostring(low) or low .. "-" .. high)
			if not cards.IsOneRow() then Put("oneRow") end
			if cards.CanTidy() then Put("tidy") end
		end
		Put("snap")
	end
	if #out > 0 then Put("rule") end
	if Mover.Dirty() then
		if Mover.CanUndo() then Put("undo") end
		Put("cancel")
	end
	if not p and any then Put("try") end
	Put("done")
	return out
end

-- Numbers hold still between their two steppers.
local ROOM = { sizeIs = 46, gapIs = 34 }
local CLOSE = { less = true, sizeIs = true, nearer = true, gapIs = true }

local function Width(key)
	local part = parts[key]
	if ROOM[key] then return math.max(ROOM[key], Mover.Wide(part) + 8) end
	return part.words and Mover.Wide(part) or part:GetWidth()
end

local function Long(keys)
	local w = 2 * IN
	for i, key in ipairs(keys) do w = w + Width(key) + (i < #keys and (CLOSE[key] and 2 or APART) or 0) end
	return w
end

local function Without(keys, ...)
	local gone, out = {}, {}
	for _, key in ipairs({ ... }) do gone[key] = true end
	for _, key in ipairs(keys) do if not gone[key] then out[#out + 1] = key end end
	return out
end

function Mover.PaintBar()
	if not Mover.IsOpen() then return end
	if not bar then
		bar = CreateFrame("Frame", "MannersCombatPromptMover", UIParent)
		bar:SetFrameStrata("TOOLTIP")
		bar:SetFrameLevel(Mover.LEVEL.bar)
		bar:SetHeight(HIGH)
		Mover.Solid(bar, "BACKGROUND", GROUND, 1):SetAllPoints(bar)
		Mover.Edges(bar, EDGE, 1, 1, 0)
		Build()
	end
	-- Which end of the screen it stands at is looked for by PlaceBar alone.
	local keys = Wanted()
	local sw = Mover.Screen() or 1365
	local room, right = sw / 2 + RIGHT, RIGHT
	if Long(keys) > room then keys = Without(keys, "gap", "nearer", "gapIs", "wider") end
	if Long(keys) > room then keys = Without(keys, "turn") end
	local w = Long(keys)
	-- On a screen too narrow for the rest of it, as far right as it takes.
	if w > room then right = math.min(sw / 2, w - sw / 2) end
	for _, part in pairs(parts) do part:Hide() end
	local x = IN
	for i, key in ipairs(keys) do
		local part, wide = parts[key], Width(key)
		part:ClearAllPoints()
		if ROOM[key] then
			part:SetPoint("CENTER", bar, "LEFT", x + wide / 2, 0)
		else
			part:SetPoint("LEFT", bar, "LEFT", x, 0)
		end
		part:Show()
		x = x + wide + (i < #keys and (CLOSE[key] and 2 or APART) or 0)
	end
	shownParts = keys
	local on = Mover.SnapOn()
	Mover.Tint({ parts.snap.track }, on and GOLD or EDGE)
	Mover.Tint({ parts.snap.knob }, on and NIGHT or INK)
	parts.snap.knob:ClearAllPoints()
	parts.snap.knob:SetPoint(on and "RIGHT" or "LEFT", parts.snap.track, on and "RIGHT" or "LEFT", on and -2 or 2, 0)
	bar:SetWidth(w)
	barRight = right
	bar:ClearAllPoints()
	bar:SetPoint(atFoot and "BOTTOMRIGHT" or "TOPRIGHT", UIParent, atFoot and "BOTTOM" or "TOP", right, 0)
	-- Out of the way of what is moved; a size held stays readable on it.
	local held = Mover.Held()
	local away = held ~= nil and held.part == "piece"
	bar:SetAlpha(away and FADED or 1)
	bar:EnableMouse(not away)
	for _, part in pairs(parts) do
		if part.label then part:EnableMouse(not away) end
	end
	bar:Show()
end

function Mover.HideBar()
	if bar then bar:Hide() end
end

-- At the top of the screen, or at its foot when fewer pieces lie under it there. Looked at
-- as the screen opens and as something is let go of, never while the hand is on the bar.
function Mover.PlaceBar()
	local sw, sh = Mover.Screen()
	Mover.PaintBar()
	if not (bar and sw) then return end
	local right = barRight
	local left = right - bar:GetWidth()
	local function Covered(low, high)
		local n = 0
		for _, p in ipairs(Mover.Pieces()) do
			if p.box[1] < right and p.box[2] > left and p.box[3] < high and p.box[4] > low then n = n + 1 end
		end
		return n
	end
	local top = Covered(sh / 2 - HIGH, sh / 2)
	atFoot = top > 0 and Covered(-sh / 2, HIGH - sh / 2) < top
	Mover.PaintBar()
end
