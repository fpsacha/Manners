-- Manners -- the move screen's top bar (Move.lua): what is about ALL of it, in the middle of
-- the screen, always the same things in the same places:
--   All cards - 48 +, Snap, Try it, Done
-- Left of it, on a plate of its own, the way back and forward: Undo, Redo and Cancel, once
-- something changed. Right of it, on a quiet one, what puts in order: One row and Tidy up, each only while it
-- would change something. So nothing on the bar ever moves for either. What is about the ONE
-- thing that is chosen stands beside that thing (MoveTools.lua).
--
-- While something is moved all of it is gone (it leaves as the drag begins and is back a
-- moment after the drop); while a size is drawn it stays, its number running along. "Keep the
-- changes?" (Keep where Done was), the first setup's line and Try it's Stop take its place.
--
-- Everything here is a plain frame, drawn out of a fight only.

local _, ns = ...
local L = ns.L
local Mover = assert(ns.Mover, "Move.lua loads first")
local S = assert(Mover.STYLE, "MoveStyle.lua loads first")
local InCombatLockdown = _G.InCombatLockdown

-- In from the screen's edge, in from the bar's own, between two things, between two plates.
local TOP, IN, END, APART, BESIDE = 14, 18, 7, 10, 8
-- As it comes and goes it travels this far, from the edge it hangs from.
local WAY = 12
-- The room for the number: 112-112 and 8 clear on either side.
local NUMBER = 76

local bar, back, order
local parts, shownParts = {}, {}
local atFoot = false
-- Whether it is out of the way of a drag, what was on it last (another kind of bar fades
-- in), and the number as it was drawn last.
local away, kind, said = false, nil, nil
-- The bar's own measure for this visit: its width, and what stands without its word.
local measured
-- How far right of the screen's middle its own middle is: the question may be wider than the
-- bar, whose right end stays where it is.
-- `stood`: how wide the bar is but for the question.
local aside, stood = 0, nil

local function Do(fn, ...)
	if InCombatLockdown() then return end
	ns.Guard("move screen", fn, ...)
	Mover.Stale()
	Mover.Repaint()
end
Mover.Do = Do

---------------------------------------------------------------------------
-- the parts
---------------------------------------------------------------------------

local function Label(parent, text, style)
	local fs = Mover.Text(parent, style)
	fs:SetText(text)
	return fs
end
Mover.Label = Label

-- Words on a plate, or alone; `picture` before them.
local function Worded(parent, kind, text, style, high, pad, onClick, picture)
	local b = Mover.Button(parent, kind, onClick)
	b:Words(text, style)
	if picture then
		b.picture = Mover.Glyph(b, picture, 16)
		b.picture:SetPoint("LEFT", b, "LEFT", pad, 0)
	end
	-- Its picture alone where the bar has no room for the word, which then comes on pointing.
	function b:Short(on)
		self.label:SetShown(not on)
		self.tip = on and text or nil
		local wide = on and 0 or Mover.Wide(self.label)
		self.dx = self.picture and 11 or 0
		-- As its words want it, before it is given more.
		self.natural = 2 * pad + (self.picture and 16 or 0) + (self.picture and not on and 7 or 0) + wide
		self:Size(self.natural, high)
		self:Paint()
	end
	b:Short(false)
	return b
end

local function AllBy(by)
	local done = Mover.Stepped("size all", function() return Mover.Cards().Step(by, Mover.Shift()) end)
	-- As far as it goes, the number says so.
	if done then Mover.Sound("catch") else Mover.Refuse("all") end
end

-- One row, Tidy up: something heard, as of a card put down.
local function Order(what)
	return function()
		Do(function()
			if Mover.Cards()[what]() then Mover.Sound("drop") end
		end)
	end
end

local function Rule(parent)
	local t = Mover.Solid(parent, "ARTWORK", S.white, S.rule)
	t:SetSize(1, 24)
	return t
end
Mover.Rule = Rule

local function Build()
	bar = Mover.Panel(Mover.LEVEL.bar, S.barHigh)
	back, order = Mover.Panel(Mover.LEVEL.bar, S.barHigh), Mover.Panel(Mover.LEVEL.bar, S.barHigh)
	-- The wheel over the number is its two buttons.
	function bar.wheel(delta, x)
		if Mover.OnNumber(parts.allLess, parts.allMore, x + bar.wide / 2) then Do(AllBy, delta > 0 and 1 or -1) end
	end
	local function Add(key, part) parts[key] = part end
	Add("all", Label(bar, L["All cards"], S.label))
	Add("allLess", Mover.Stepper(bar, false, function() Do(AllBy, -1) end))
	Add("allIs", Label(bar, "", S.number))
	Mover.Field(bar, parts.allIs, NUMBER, function(size)
		if Mover.Cards().SameSize(size) then Mover.Sound("catch") else Mover.Refuse("all") end
	end)
	Add("allMore", Mover.Stepper(bar, true, function() Do(AllBy, 1) end))
	Add("rule", Rule(bar))
	Add("snap", Worded(bar, "switch", L["Snap"], S.button, 32, 11, function() Mover.ToggleSnap() end, "magnet"))
	parts.snap.tips = Mover.Glyph(parts.snap, "tips", 16)
	parts.snap.tips:SetAllPoints(parts.snap.picture)
	Add("try", Worded(bar, "raised", L["Try it"], S.button, 32, 11, function() Mover.Try() end, "play"))
	Add("stop", Worded(bar, "raised", L["Stop"], S.button, S.doneHigh, 28, function() Mover.EndTry() end))
	Add("place", Label(bar, L["Drag the button where you want it"], S.button))
	Add("ask", Label(bar, L["Keep the changes?"], S.button))
	Add("keep", Worded(bar, "gold", L["Keep"], S.done, S.doneHigh, 22, function() Mover.Finish() end))
	Add("drop", Worded(bar, "raised", L["Discard"], S.button, S.doneHigh, 16, function() Mover.Discard() end))
	Add("stay", Worded(bar, "raised", L["Go on editing"], S.button, S.doneHigh, 16, function() Do(Mover.Ask, false) end))
	Add("done", Worded(bar, "gold", L["Done"], S.done, S.doneHigh, 24, function() Mover.Finish() end))
	-- Held down they run to the start, or the end, however many steps that is, within two seconds.
	for key, way in pairs({ undo = { L["Undo"], "Undo", "CanUndo" }, redo = { L["Redo"], "Redo", "CanRedo" } }) do
		local function Step() return Mover[way[2]]() end
		Add(key, Mover.Button(back, "raised", function(self, running)
			if not running then
				if Mover[way[3]]() then Mover.Sound("drop") end
				return Do(Step)
			end
			if not self.each then self.each = math.ceil(#Mover.Steps()[key] / 15) end
			Do(function() for _ = 1, self.each do Step() end end)
		end))
		local b = parts[key]
		b.again, b.tip = true, way[1]
		b:Size(38, S.doneHigh)
		b.picture = Mover.Glyph(b, key, 20)
		b.picture:SetPoint("CENTER", b, "CENTER", 0, 0)
		b:HookScript("OnMouseDown", function(self) self.each = nil end)
	end
	Add("backRule", Rule(back))
	Add("cancel", Worded(back, "quiet", L["Cancel"], S.quiet, S.doneHigh, 4, function() Do(Mover.Cancel) end))
	Add("oneRow", Worded(order, "quiet", L["One row"], S.quiet, S.doneHigh, 4, Order("OneRow")))
	Add("tidy", Worded(order, "quiet", L["Tidy up"], S.quiet, S.doneHigh, 4, Order("Tidy")))
	-- Pointed at, either shows how all of it would stand.
	for key, what in pairs({ oneRow = "OneRow", tidy = "Tidy" }) do
		Mover.Foresees(parts[key], function() return Mover.Cards() and Mover.Cards().WouldAll(what) end)
	end
end

function Mover.Bar() return bar end
function Mover.BarPart(key)
	local part = parts[key] or Mover.ToolPart and Mover.ToolPart(key)
	return part and part:IsShown() and part or nil
end
-- What is on it now, from left to right: the way back, the bar, what puts in order.
function Mover.BarParts() return shownParts end

---------------------------------------------------------------------------
-- what is on it
---------------------------------------------------------------------------

local ASK, BACK = { "ask", "stay", "drop", "keep" }, { "undo", "redo", "backRule", "cancel" }
local USUAL, NO_CARDS = { "all", "allLess", "allIs", "allMore", "rule", "snap", "try", "done" }, { "snap", "done" }

local function Wanted()
	if Mover.Trying() then return { "stop" } end
	if Mover.Asking() then return ASK end
	if ns.PromptMove.FromSetup() then return { "place", "done" } end
	local cards = Mover.Cards()
	return cards and cards.Any() and USUAL or NO_CARDS
end

local AFTER = { allLess = 0, allIs = 0, allMore = 14, rule = 14, undo = 4, redo = 14, backRule = 14 }
local function Wide(key)
	local part = parts[key]
	return key == "allIs" and NUMBER or (key == "rule" or key == "backRule") and 1 or part.inks and part:GetWidth() or Mover.Wide(part)
end
local function Long(keys, ends)
	local w = ends or IN + END
	for i, key in ipairs(keys) do w = w + Wide(key) + (i < #keys and (AFTER[key] or APART) or 0) end
	return w
end

-- Once a visit, from its words: at least as wide as the table says, and where the language
-- or the screen has no room, Snap and then Try it with their pictures alone.
local function Measure(sw)
	if measured then return measured end
	-- The plates at its sides are whole on the screen as well, both words on each.
	local beside = math.max(Long(BACK, END + 12), Long({ "oneRow", "tidy" }, 24))
	-- On a wide screen the words have the room they need.
	local most = math.min(sw < 1400 and S.barMost or math.max(S.barMost, 0.45 * sw), sw - 72, math.max(sw - 2 * (beside + BESIDE + 8), Mover.Wide(parts.all) + 340))
	for _, key in ipairs({ "snap", "try", "done" }) do parts[key]:Short(false) end
	if Long(USUAL) > most then parts.snap:Short(true) end
	if Long(USUAL) > most then parts.try:Short(true) end
	measured = math.max(math.min(S.barWide, most), Long(USUAL))
	return measured
end
function Mover.NewVisit()
	measured, atFoot, away, kind, said, stood = nil, false, false, nil, nil, nil
	if bar then Mover.HideBar() end
end
-- The screen has another size, or the UI another scale.
function Mover.Remeasure() measured = nil end

-- Laid from the left; `w`: as wide as this, what is over given to Done, or (`apart`) left
-- between the first and the others.
local function Row(f, keys, first, last, w, apart)
	local x, spare = first, apart and w - Long(keys, first + last) or 0
	for i, key in ipairs(keys) do
		local part, wide = parts[key], Wide(key)
		if w and not apart and i == #keys then
			wide = w - last - x
			part:Size(wide, S.doneHigh)
		end
		if i == 2 then x = x + spare end
		part:ClearAllPoints()
		part.from = x
		if key == "allIs" then part:SetPoint("CENTER", f, "LEFT", x + wide / 2 + Mover.Aside("all"), 0) else part:SetPoint("LEFT", f, "LEFT", x, 0) end
		part:Show()
		x = x + wide + (i < #keys and (AFTER[key] or APART) or 0)
	end
	f:Wide(w or x + last)
	f:Show()
end

local function Paint()
	local cards = Mover.Cards()
	if cards and cards.Any() then
		local low, high = cards.Sizes()
		local text = low == high and tostring(low) or low .. "\226\128\147" .. high
		if said and said ~= text and not Mover.Held() then Mover.Pulse("all") end
		said = text
		parts.allIs:SetText(text)
		Mover.Beat(parts.allIs, S.number, "all")
		parts.allLess.off, parts.allMore.off = high <= cards.LEAST, low >= cards.MOST
		parts.allLess:Paint()
		parts.allMore:Paint()
	end
	local snap, on = parts.snap, Mover.SnapOn()
	snap.on = on
	snap:Paint()
	local c = on and S.gold or S.magnetOff
	snap.picture:SetVertexColor(c[1], c[2], c[3])
	snap.tips:SetShown(on)
end

-- Where it hangs, `v` of it there.
local function Stand(v)
	local point = atFoot and "BOTTOM" or "TOP"
	local y = (Mover.Calm() and 0 or WAY * (1 - v)) - TOP
	bar:ClearAllPoints()
	bar:SetPoint(point, UIParent, point, aside, atFoot and -y or y)
	for _, f in ipairs({ bar, back, order }) do f:SetAlpha(v) end
end

function Mover.PaintBar()
	if not Mover.IsOpen() then return end
	if not bar then Build() end
	local held = Mover.Held()
	shownParts = {}
	-- Out of the way of what is moved, which can then be put anywhere.
	if held and held.part == "piece" then
		if not away then
			away = true
			Mover.LetButtons()
			Mover.Glide("bar", 1, 0, 0.12, "in", 0, true)
		end
		local v = Mover.Value("bar", 0)
		if v <= 0 then return Mover.HideBar() end
		return Stand(v)
	end
	if away then
		away = false
		Mover.End("bar")
		Mover.Glide("bar", 0, 1, 0.16, "out", 0.15, true)
	end
	local sw = Mover.Screen() or 1365
	local keys = Wanted()
	if kind and kind ~= keys[1] then
		Mover.End("bar")
		Mover.Glide("bar", 0, 1, 0.16, "out", 0, true)
	end
	kind = keys[1]
	local before, after = {}, {}
	if keys == USUAL or keys == NO_CARDS then
		local cards = Mover.Cards()
		-- All undone it stays: what was undone can be done again.
		if Mover.CanUndo() or Mover.CanRedo() then before = BACK end
		if cards and cards.Any() and not cards.IsOneRow() then after[1] = "oneRow" end
		if cards and cards.CanTidy() then after[#after + 1] = "tidy" end
	end
	Mover.Only(parts, before, keys, after)
	for key, can in pairs({ undo = Mover.CanUndo(), redo = Mover.CanRedo() }) do
		parts[key].off = not can
		parts[key]:Paint()
	end
	local wide = keys == USUAL and Measure(sw) or nil
	if keys == ASK then
		-- Keep is where Done stood, and as wide.
		parts.keep:Size(math.max(parts.done:GetWidth(), parts.keep.natural), S.doneHigh)
		wide = math.max(stood or 0, Long(ASK))
	end
	aside = keys == ASK and stood and (stood - wide) / 2 or 0
	Row(bar, keys, keys[1] == "stop" and END or IN, END, wide, keys == ASK)
	if keys == USUAL or keys == NO_CARDS then stood = bar.wide end
	Paint()
	Stand(Mover.Value("bar", 1))
	-- The two beside it fade in with the first change.
	for name, f in pairs({ before = back, after = order }) do
		local n = name == "before" and #before or #after
		if n > 0 and not f:IsShown() then Mover.Glide("plate " .. name, 0.2, 1, 0.12, "out", 0, true) end
		f:SetAlpha(Mover.Value("bar", 1) * Mover.Value("plate " .. name, 1))
	end
	back:SetShown(#before > 0)
	order:SetShown(#after > 0)
	if #before > 0 then
		Row(back, before, END, 12)
		back:ClearAllPoints()
		back:SetPoint("RIGHT", bar, "LEFT", -BESIDE, 0)
	end
	if #after > 0 then
		Row(order, after, 12, 12)
		order:ClearAllPoints()
		order:SetPoint("LEFT", bar, "RIGHT", BESIDE, 0)
	end
	for _, list in ipairs({ before, keys, after }) do
		for _, key in ipairs(list) do shownParts[#shownParts + 1] = key end
	end
end

function Mover.HideBar()
	if not bar then return end
	Mover.LetButtons()
	bar:Hide()
	back:Hide()
	order:Hide()
end

-- What it covers now, from the middle of the screen: { left, right, bottom, top }.
function Mover.BarBox()
	local sw, sh = Mover.Screen()
	if not (bar and sw and bar:IsShown()) then return nil end
	local left, right = aside - bar.wide / 2, aside + bar.wide / 2
	if back:IsShown() then left = left - BESIDE - back.wide end
	if order:IsShown() then right = right + BESIDE + order.wide end
	local low = atFoot and TOP - sh / 2 or sh / 2 - TOP - S.barHigh
	return { left, right, low, low + S.barHigh }
end

-- At the top of the screen, or at its foot when fewer pieces lie under it there. Looked at
-- as the screen opens and as something is let go of, never while the hand is on the bar.
function Mover.PlaceBar()
	local _, sh = Mover.Screen()
	atFoot = false
	Mover.PaintBar()
	local b = Mover.BarBox()
	if not b then return end
	local function Covered(low, high)
		local n = 0
		for _, p in ipairs(Mover.Pieces()) do
			if p.box[1] < b[2] and p.box[2] > b[1] and p.box[3] < high and p.box[4] > low then n = n + 1 end
		end
		return n
	end
	local top = Covered(b[3], sh / 2)
	atFoot = top > 0 and Covered(-sh / 2, TOP + S.barHigh - sh / 2) < top
	Mover.PaintBar()
end
