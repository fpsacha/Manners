-- Manners -- options window: the controls typed or dragged into -- a slider,
-- a number with nudge arrows, a one-line box, a box of many lines -- and the
-- never-offer list, which is built from five definitions. Added to the kinds
-- Widgets.lua started; see there for what a row is.
--
-- A box is never rewritten while it has the focus or shows an error, so a
-- repaint never takes what the player is typing.

local _, ns = ...
local W = ns.WindowWidgets
local T, KIND = W.Theme, W.KIND
local TextColour = W.TextColour

local function Bind() return ns.WindowBind end

local function Number(v)
	return tonumber(ns.plain(v)) or 0
end

-- What a box shows for the model's value: "" for none.
local function Current(row)
	local v = Bind().Value(row.item)
	if v == nil then return "" end
	return tostring(v)
end

-- A box in the field's dark well, in the small highlight font.
local function Box(parent, justify)
	local box = CreateFrame("EditBox", nil, parent)
	box:EnableMouse(true)
	box:SetAutoFocus(false)
	W.SetFont(box, T.fonts.small)
	TextColour(box, T.ink)
	box:SetTextInsets(7, 7, 0, 0)
	box:SetHeight(28)
	box:SetJustifyH(justify or "LEFT")
	box.look = W.Field(box)
	return box
end

-- Takes the focus away without the box committing on the way out.
local function Leave(row)
	row.leaving = true
	row.box:ClearFocus()
	row.leaving = false
end

local function Focus(row)
	if not row.off and row.box then row.box:SetFocus() end
end

local function ShowError(row, msg)
	if msg == nil then msg = Bind().Text(row.item, "usage") end
	row.error = W.Trim(msg)
	row.err:SetText(row.error)
	row.err:Show()
	W.Relayout(row)
end

local function HideError(row)
	if not row.error then return end
	row.error = nil
	row.err:SetText("")
	row.err:Hide()
	W.Relayout(row)
end

-- A draft belongs to the setting and profile the player began editing.
-- Include a refused entry or a paste which no longer has the focus.
local edits = setmetatable({}, { __mode = "k" })
local function BeginEdit(row)
	edits[row] = true
	row.given = row.box:GetText()
end

function W.DiscardEdit(row)
	if not edits[row] then return end
	-- Multiline pastes check their destination separately on refresh.
	edits[row] = nil
	if row.box:HasFocus() then Leave(row) end
	HideError(row)
end

function W.ForgetEdits()
	for row in pairs(edits) do W.DiscardEdit(row) end
end

-- What the box held as the cursor went into it. Left with that text still in it,
-- nothing was typed, and a value changed meanwhile (a line set, a reset, the gold
-- mark) stands: the old text is never written back over it.
local function Untouched(row)
	return row.given ~= nil and row.box:GetText() == row.given
end

local function ErrorText(parent)
	local fs = W.Wrapping(W.Text(parent, T.fonts.small, T.red))
	fs:Hide()
	return fs
end

local function BoxLook(row)
	local box = row.box
	W.FieldLook(box.look, row.off and "off" or (box:HasFocus() and "focus" or nil))
end

---------------------------------------------------------------------------
-- a number typed into a box: range and number share Enter, Escape and
-- leaving the box, each with its own parse and its own text
---------------------------------------------------------------------------

local function ValueLeft(box)
	local row = box.row
	if not row.leaving and not Untouched(row) and not W.Off(row) then
		local v = row.parse(row, box:GetText() or "")
		if v ~= nil and v ~= Number(Bind().Value(row.item)) then W.Commit(row, v) end
	end
	BoxLook(row)
	W.Settle(row)
end

local function ValueEnter(box) box:ClearFocus() end

local function ValueEscape(box)
	local row = box.row
	box:SetText(row.show(row, Number(Bind().Value(row.item))))
	Leave(row)
	BoxLook(row)
end

local function ValueFocused(box)
	BeginEdit(box.row)
	box:HighlightText()
	BoxLook(box.row)
end

local function ValueScripts(box)
	-- What a fight that starts does with a number half typed (ns.LetGoOfKeyboard).
	box.PutBack = ValueEscape
	box:SetScript("OnEnterPressed", function(self) ns.Guard("options box", ValueEnter, self) end)
	box:SetScript("OnEscapePressed", function(self) ns.Guard("options box", ValueEscape, self) end)
	box:SetScript("OnEditFocusLost", function(self) ns.Guard("options box", ValueLeft, self) end)
	box:SetScript("OnEditFocusGained", function(self) ns.Guard("options box", ValueFocused, self) end)
end

---------------------------------------------------------------------------
-- range: a slider and an editable value beside the label, or under it where the
-- two do not fit; isPercent shows %.
-- Snapped to the step. The window is told while the mouse is held on it.
---------------------------------------------------------------------------

local function Decimals(step)
	local d = tostring(step or 1):match("%.(%d+)$")
	return d and #d or 0
end

local function Bounds(row)
	local def = row.item.def
	local lo, hi = tonumber(def.min) or 0, tonumber(def.max) or 100
	return lo, hi, tonumber(def.step), tonumber(def.softMin) or lo, tonumber(def.softMax) or hi
end

local function Snap(row, v)
	local lo, hi, step = Bounds(row)
	if step and step > 0 then v = lo + math.floor((v - lo) / step + 0.5) * step end
	v = math.max(lo, math.min(hi, v))
	return tonumber(("%." .. Decimals(step) .. "f"):format(v))
end

-- The slider's unit, from the layout's `units` table (Layout.lua): nil for a
-- plain number.
local function UnitOf(row)
	local layout = ns.WindowLayout
	local units = layout and layout.units
	return units and row.item and units[row.item.path] or nil
end

-- A whole number, or the step's decimals: 12 s, 0.5 min.
local function Plain(v, step)
	return ("%." .. Decimals(step) .. "f"):format(v)
end

local function UnitText(unit, v, step)
	local kind = unit.kind
	if v == 0 and unit.zero then return unit.zero end
	if kind == "percent" then return ("%d%%"):format(math.floor(v + 0.5)) end
	if kind == "times" then return ("%gx"):format(v) end
	local whole = math.floor(v + 0.5)
	local isWhole = math.abs(v - whole) < 0.0001
	if kind == "seconds" then
		if v < 60 then return (ns.L["%s s"]):format(Plain(v, step)) end
		if not isWhole then return (ns.L["%s s"]):format(Plain(v, step)) end
		if whole % 60 == 0 then return (ns.L["%d min"]):format(whole / 60) end
		return (ns.L["%d min %d s"]):format(math.floor(whole / 60), whole % 60)
	end
	if kind == "minutes" then
		if v < 60 or not isWhole then return (ns.L["%s min"]):format(Plain(v, step)) end
		if whole % 60 == 0 then return (ns.L["%d h"]):format(whole / 60) end
		return (ns.L["%d h %d min"]):format(math.floor(whole / 60), whole % 60)
	end
	return Plain(v, step)
end

-- As many decimals as the step has, kept when they are zeros (1.00, 0.50),
-- as the mock-up shows them, so the box does not jump between 1 and 1.05
-- while the thumb moves. A slider with a unit (Layout.lua, units) says it. An
-- `ends` value stands still at an end of the rail: 10 min, not 10.0 min.
local function RangeText(row, v, ends)
	if row.item.def.isPercent then return ("%d%%"):format(math.floor(v * 100 + 0.5)) end
	local _, _, step = Bounds(row)
	local unit = UnitOf(row)
	if unit then return UnitText(unit, v, ends and v % 1 == 0 and 1 or step) end
	return Plain(v, step)
end

-- Letters after a number, in the unit of the seconds and minutes it names.
local LETTERS = {
	h = 3600, hr = 3600, hrs = 3600, hour = 3600, hours = 3600,
	m = 60, min = 60, mins = 60, minute = 60, minutes = 60,
	s = 1, sec = 1, secs = 1, second = 1, seconds = 1,
}

-- The unit words the box itself shows (UnitText) in the client's language:
-- zhCN 分钟 and 秒, koKR 분 and 초, deDE Std., so the box's own text reads back
-- as the value it showed. Each word follows a %d or %s in its format string.
local localeLearnt = false

local function LearnLocaleLetters()
	if localeLearnt then return end
	localeLearnt = true
	local L = ns.L
	if not L then return end
	local units = {
		{ L["%s s"], 1 }, { L["%s min"], 60 }, { L["%d min"], 60 }, { L["%d h"], 3600 },
		{ L["%d min %d s"], 60, 1 }, { L["%d h %d min"], 3600, 60 },
	}
	for _, unit in ipairs(units) do
		local format = unit[1]
		if type(format) == "string" then
			local n = 1
			for word in format:gmatch("%%[ds]([^%%]*)") do
				n = n + 1
				local factor = unit[n]
				word = word:lower():gsub("[%s%.]", "")
				if factor and word ~= "" and not word:find("%d") then LETTERS[word] = factor end
			end
		end
	end
end

-- "90", "90s", "5m", "5 min", "1h", "1h30", "1 h 30 min": pairs of a number
-- and letters, summed, then put into the setting's own unit. Letters it does
-- not know (another language) leave the number in the setting's own unit.
local function ParseTimed(row, unit, text)
	LearnLocaleLetters()
	local clean = text:lower():gsub(",", ".")
	if clean:find("%.%.") then return nil end
	local own = unit.kind == "minutes" and 60 or 1
	local total, pos, found, last = 0, 1, false, nil
	while true do
		-- A period may finish an abbreviation. After a space it can
		-- start a fraction, as in "1 min .5 min".
		local a, b, num, letters = clean:find("^%s*(%d*%.?%d+)%s*([^%d%s%.]*)%.?%s*", pos)
		if not a then break end
		local factor = LETTERS[letters]
		if letters == "" then
			-- A bare number finishes the duration. Never add two pasted
			-- numbers together or read a second decimal point as a new term.
			if b < #clean then return nil end
			-- A bare number after "1h" is the next smaller unit: 1h30 is 90 min.
			if last == 3600 then factor = 60 elseif last == 60 then factor = 1 else factor = own end
		elseif not factor then
			-- Allow an unfamiliar word at the end, but no signs or exponents.
			if b < #clean or letters:find("%p") then return nil end
			factor = own
		end
		total = total + tonumber(num) * factor
		if total == math.huge then return nil end
		last = factor
		found = true
		pos = b + 1
	end
	if not found or pos <= #clean and clean:find("%S", pos) then return nil end
	return total / own
end

-- Spaces may surround a value, but joining two pasted numbers or clamping
-- an overflow to the end of the slider silently changes the setting.
local function Decimal(text)
	local n = tonumber((text:gsub(",", ".")))
	if n and n > -math.huge and n < math.huge then return n end
end

local function RangeParse(row, text)
	local unit = UnitOf(row)
	-- The word the box shows for 0 (Off, Automatic) is taken back as 0.
	local search = ns.WindowSearch
	if unit and unit.zero and search and search.Normalise(text) == search.Normalise(unit.zero) then
		return Snap(row, 0)
	end
	-- 2x reads as 2: the box shows the unit, so a player may leave it on.
	if unit and unit.kind == "times" then text = text:gsub("[xX]%s*$", ""):gsub("\195\151%s*$", "") end
	if unit and (unit.kind == "seconds" or unit.kind == "minutes") then
		local n = ParseTimed(row, unit, text)
		return n and Snap(row, n) or nil
	end
	if row.item.def.isPercent or (unit and unit.kind == "percent") then text = text:gsub("%%%s*$", "") end
	local n = Decimal(text)
	if not n then return nil end
	if row.item.def.isPercent then n = n / 100 end
	return Snap(row, n)
end

local function SliderMoved(slider, value)
	local row = slider.row
	if row.refreshing or W.Off(row) then return end
	local v = Snap(row, tonumber(value) or 0)
	if v == row.shown then return end
	row.shown = v
	W.Commit(row, v)
	if not row.box:HasFocus() then row.box:SetText(RangeText(row, v)) end
end

-- A hold whose release went missing: a slider laid out afresh under the
-- pointer can miss its OnMouseUp, and the client knows the button is up even
-- then. Let go here, or the slider and its box go on showing where the drag
-- ended instead of the setting. A client that will not say keeps the hold.
local function HoldLost(row)
	if not row.held then return end
	if not row.off and (type(IsMouseButtonDown) ~= "function" or IsMouseButtonDown("LeftButton")) then return end
	row.held = false
	W.Hold(row, false)
end

-- The mouse held on the slider or a nudge arrow: the window fades for a look
-- at the prompt, and a repaint leaves the thumb where the player has it.
-- A drag replaces the number in the box. A nudge needs that number until
-- the click lands, since the player may have just typed it.
local function Held(row, on)
	if on and row.off then return false end
	if on and row.slider and row.box:HasFocus() then Leave(row) end
	if not on and not row.held then return false end
	row.held = on
	W.Hold(row, on)
	return true
end

local function SliderHeld(slider, on)
	local row = slider.row
	if Held(row, on) and not on then row:Refresh() end
end

-- The thumb is a round gold knob (the switch's disc), and the rail behind it
-- is gold as far as the thumb: how much of the range is taken reads at a look.
local function ThumbLook(row)
	local c = row.off and T.thumbOffTop or T.thumbTop
	W.SetDisc(row.thumb, 16)
	row.thumb:SetVertexColor(c[1], c[2], c[3], 1)
	row.reach:SetVertexColor(c[1], c[2], c[3], row.off and 0.5 or 0.85)
end

local function BuildSlider(row)
	local s = CreateFrame("Slider", nil, row.frame)
	s:EnableMouse(true)
	s:SetOrientation("HORIZONTAL")
	s:SetHeight(20)
	s:SetObeyStepOnDrag(true)
	s:SetHitRectInsets(0, 0, -4, -4)
	-- The rail is drawn on the slider itself: a child frame would sit a level
	-- above it and cut across the thumb.
	local fill = W.Solid(s, "BACKGROUND", 1, T.fieldOff)
	fill:SetPoint("LEFT", s, "LEFT", 0, 0)
	fill:SetPoint("RIGHT", s, "RIGHT", 0, 0)
	fill:SetHeight(4)
	row.thumb = s:CreateTexture(nil, "OVERLAY")
	row.thumb:SetSize(16, 16)
	s:SetThumbTexture(row.thumb)
	row.reach = W.Solid(s, "BORDER", 1, T.thumbTop)
	row.reach:SetHeight(4)
	row.reach:SetPoint("LEFT", s, "LEFT", 0, 0)
	row.reach:SetPoint("RIGHT", row.thumb, "CENTER", 0, 0)
	s.row = row
	s:SetScript("OnValueChanged", function(self, value) ns.Guard("options slider", SliderMoved, self, value) end)
	s:SetScript("OnMouseDown", function(self) ns.Guard("options slider", SliderHeld, self, true) end)
	s:SetScript("OnMouseUp", function(self) ns.Guard("options slider", SliderHeld, self, false) end)
	return s
end

-- The widest thing a slider with a unit can show in its box, for its width:
-- the word for 0, the most it goes to, and the longest time of two parts within
-- its range (59 minutes and some seconds, 23 hours and some minutes).
local function WidestText(row, unit)
	local _, _, step, _, hi = Bounds(row)
	local forms = { unit.zero or "", RangeText(row, hi) }
	if hi > 60 and (unit.kind == "seconds" or unit.kind == "minutes") then
		local unitsOf60 = math.floor(hi / 60)
		forms[3] = UnitText(unit, (hi % 60 == 0 and unitsOf60 - 1 or unitsOf60) * 60 + 55, step)
	end
	local keep, widest = row.high:GetText(), 0
	for _, text in ipairs(forms) do
		row.high:SetText(text)
		widest = math.max(widest, W.Measure(row.high))
	end
	row.high:SetText(keep or "")
	return widest
end

-- The least a rail is drawn beside its words.
local RAIL_MIN = 150

KIND.range = {
	Build = function(row)
		row.label = W.Wrapping(W.Text(row.frame, T.fonts.label, T.ink))
		row.slider = BuildSlider(row)
		row.box = Box(row.frame, "CENTER")
		row.box.row = row
		row.parse, row.show = RangeParse, RangeText
		ValueScripts(row.box)
		row.low = W.Text(row.frame, T.fonts.small, T.hint)
		row.high = W.Text(row.frame, T.fonts.small, T.hint)
		row.high:SetJustifyH("RIGHT")
		W.Tip(row.slider, row)
		-- A hold ends with the page: a slider hidden under the mouse never
		-- hears the button come up.
		row.frame:SetScript("OnHide", function() ns.Guard("options slider", SliderHeld, row.slider, false) end)
	end,
	Refresh = function(row)
		row.label:SetText(W.Trim(W.Name(row)))
		TextColour(row.label, row.off and T.dim or T.ink)
		if row.off and row.box:HasFocus() then Leave(row) end
		local _, _, step, lo, hi = Bounds(row)
		local v = Number(Bind().Value(row.item))
		HoldLost(row)
		row.refreshing = true
		row.slider:SetMinMaxValues(lo, hi)
		row.slider:SetValueStep(step or 0)
		if not row.held then
			row.slider:SetValue(v)
			row.shown = v
		end
		row.refreshing = false
		if not row.box:HasFocus() then row.box:SetText(RangeText(row, row.held and row.shown or v)) end
		row.low:SetText(RangeText(row, lo, true))
		row.high:SetText(RangeText(row, hi, true))
		-- What the box and the least rail need, so that the dropdowns of the
		-- section start where this does (WindowPage.lua, MatchFields).
		local unit = UnitOf(row)
		row.boxWidth = unit and math.max(72, math.ceil(WidestText(row, unit)) + 18) or 58
		row.fieldNeed = RAIL_MIN + 10 + row.boxWidth
		row.slider:SetEnabled(not row.off)
		row.box:EnableMouse(not row.off)
		TextColour(row.box, row.off and T.dim or T.ink)
		ThumbLook(row)
		BoxLook(row)
	end,
	Layout = function(row, width)
		local boxWidth = row.boxWidth
		-- On one line, as a dropdown is, its rail starting where a dropdown would; the
		-- words for the two ends of the rail only where it is under its label.
		local fw = W.FieldWidth(row, width, row.fieldNeed)
		local line = W.PlaceLine(row, width, fw, row.box)
		row.low:SetShown(line == nil)
		row.high:SetShown(line == nil)
		if line then
			row.box:SetWidth(boxWidth)
			row.slider:ClearAllPoints()
			row.slider:SetPoint("RIGHT", row.box, "LEFT", -10, 0)
			row.slider:SetWidth(fw - boxWidth - 10)
			return line
		end
		local lh = W.PlaceLabel(row.label, row.frame, width, W.LABEL_TOP)
		row.markY = W.LABEL_TOP + 9
		local cw = math.min(width, W.Grow(360, width))
		local sw = math.max(40, cw - (boxWidth + 10))
		row.slider:ClearAllPoints()
		row.slider:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -(lh + 8))
		row.slider:SetWidth(sw)
		row.box:ClearAllPoints()
		row.box:SetPoint("TOPLEFT", row.frame, "TOPLEFT", sw + 10, -lh)
		row.box:SetWidth(boxWidth)
		row.low:ClearAllPoints()
		row.low:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -(lh + 36))
		row.high:ClearAllPoints()
		row.high:SetPoint("TOPRIGHT", row.frame, "TOPLEFT", sw, -(lh + 36))
		row.fieldTop, row.fieldHeight = lh, 28
		return lh + 56
	end,
	Natural = function(row) return math.max(W.Measure(row.label), 200) end,
	Focus = Focus,
}

---------------------------------------------------------------------------
-- number: a box with up and down arrows -- 1 a click, 10 with Shift, held
-- between -2000 and 2000 (the exact position, advanced.x and .y).
---------------------------------------------------------------------------

local LIMIT = 2000

local function Clamp(v) return math.max(-LIMIT, math.min(LIMIT, v)) end

local function NumberText(_, v)
	if v == math.floor(v) then return ("%d"):format(v) end
	return ("%.1f"):format(v)
end

local function NumberParse(_, text)
	local n = Decimal(text)
	return n and Clamp(n) or nil
end

local function Nudge(row, by, clicked)
	if W.Off(row) then return end
	if IsShiftKeyDown and IsShiftKeyDown() then by = by * 10 end
	-- A single change, even when the box holds an edit. An incomplete
	-- number or a box left untouched follows the latest saved position.
	local typed
	if row.box:HasFocus() then
		if not Untouched(row) then typed = NumberParse(row, row.box:GetText() or "") end
		if clicked then Leave(row) end
	end
	W.Apply(row, Clamp((typed or Number(Bind().Value(row.item))) + by))
end

local function ArrowClicked(b) Nudge(b.row, b.step, true) end

local function ArrowHeld(b, on) Held(b.row, on) end

-- The arrow keys in the box nudge too, and the box shows where they got to.
local function ArrowKey(box, key)
	local row = box.row
	if key ~= "UP" and key ~= "DOWN" then return end
	Nudge(row, key == "UP" and 1 or -1)
	box:SetText(NumberText(row, Number(Bind().Value(row.item))))
	-- What the box holds now, for Untouched: the number it began with may be typed again.
	row.given = box:GetText()
end

local function Arrow(row, step, file)
	local b = CreateFrame("Button", nil, row.frame)
	b:RegisterForClicks("LeftButtonUp")
	-- The two of them as high as the box they stand beside.
	b:SetSize(26, W.FIELD_H / 2)
	b.face = W.Solid(b, "BACKGROUND", 1)
	b.face:SetAllPoints(b)
	W.Gradient(b.face, "VERTICAL", T.btnBottom, T.btnTop)
	W.Border(b, T.btnEdge)
	W.Solid(b, "HIGHLIGHT", nil, { 1, 1, 1, 0.12 }):SetAllPoints(b)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetTexture(file)
	b.icon:SetSize(9, 9)
	b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
	W.Colour(b.icon, T.ink)
	b.row, b.step = row, step
	b:SetScript("OnClick", function(self) ns.Guard("options nudge", ArrowClicked, self) end)
	b:SetScript("OnMouseDown", function(self) ns.Guard("options nudge", ArrowHeld, self, true) end)
	b:SetScript("OnMouseUp", function(self) ns.Guard("options nudge", ArrowHeld, self, false) end)
	b:SetScript("OnHide", function(self) ns.Guard("options nudge", ArrowHeld, self, false) end)
	return b
end

-- The box, and its two arrows with the gap before them.
local NUMBER_W, ARROW_W = 84, 29

KIND.number = {
	Build = function(row)
		row.label = W.Wrapping(W.Text(row.frame, T.fonts.label, T.ink))
		row.box = Box(row.frame, "RIGHT")
		row.box.row = row
		row.parse, row.show = NumberParse, NumberText
		ValueScripts(row.box)
		row.box:SetScript("OnArrowPressed", function(self, key) ns.Guard("options nudge", ArrowKey, self, key) end)
		row.up = Arrow(row, 1, "Interface\\Buttons\\Arrow-Up-Up")
		row.down = Arrow(row, -1, "Interface\\Buttons\\Arrow-Down-Up")
		W.Tip(row.box, row)
	end,
	Refresh = function(row)
		row.label:SetText(W.Trim(W.Name(row)))
		TextColour(row.label, row.off and T.dim or T.ink)
		if not row.box:HasFocus() then row.box:SetText(NumberText(row, Number(Bind().Value(row.item)))) end
		row.box:EnableMouse(not row.off)
		TextColour(row.box, row.off and T.dim or T.ink)
		row.up:SetEnabled(not row.off)
		row.down:SetEnabled(not row.off)
		row.up.icon:SetDesaturated(row.off and true or false)
		row.down.icon:SetDesaturated(row.off and true or false)
		BoxLook(row)
	end,
	Layout = function(row, width)
		local line = W.PlaceLine(row, width, NUMBER_W + ARROW_W)
		local lh = line and row.fieldTop or W.PlaceLabel(row.label, row.frame, width)
		row.box:ClearAllPoints()
		if line then
			row.box:SetPoint("TOPRIGHT", row.frame, "TOPRIGHT", -ARROW_W, -lh)
		else
			row.box:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -lh)
		end
		row.box:SetWidth(math.min(NUMBER_W, math.max(40, width - ARROW_W)))
		row.up:ClearAllPoints()
		row.up:SetPoint("TOPLEFT", row.box, "TOPRIGHT", 3, 0)
		row.down:ClearAllPoints()
		row.down:SetPoint("BOTTOMLEFT", row.box, "BOTTOMRIGHT", 3, 0)
		row.fieldTop, row.fieldHeight = lh, 28
		return line or lh + 28
	end,
	Natural = function(row) return math.max(W.Measure(row.label), NUMBER_W + ARROW_W) end,
	Focus = Focus,
}

---------------------------------------------------------------------------
-- input: one line. Enter commits; Escape puts it back and lets go of the
-- focus; leaving the box commits too, except for a box that is only for
-- typing a command into (Add a name, a new profile), which commits on
-- Enter alone. An empty saved setting still commits when focus leaves. A
-- refused value says why in red under the box and keeps what was typed.
---------------------------------------------------------------------------

local COMMANDS = {
	["profiles.sharePaste"] = true, ["profiles.new"] = true,
	["who.neverAdd"] = true, ["who.neverPaste"] = true, ["who.ownSpellAdd"] = true,
}
local function TypingOnly(row)
	return COMMANDS[row.item.path] == true
end

-- Answers whether the box can let go: true once committed or with nothing
-- to commit, false when the model refused it.
local function Submit(row)
	if W.Off(row) then return false end
	local text = row.box:GetText() or ""
	-- A command waits in its box as typed (a new profile's name): Enter is what
	-- gives it, though the box already holds what it shows.
	if text == Current(row) and not row.error and (text == "" or not TypingOnly(row)) then return true end
	row.busy = true
	local ok, msg = W.Commit(row, text)
	row.busy = false
	if ok == false then
		ShowError(row, msg)
		return false
	end
	HideError(row)
	return true
end

local function InputEnter(box)
	local row = box.row
	if not Submit(row) then return end
	Leave(row)
	W.Settle(row)
end

local function InputEscape(box)
	local row = box.row
	HideError(row)
	box:SetText(Current(row))
	Leave(row)
	BoxLook(row)
end

local function InputLeft(box)
	local row = box.row
	BoxLook(row)
	if row.leaving or row.busy or row.error or W.Waiting(row) or TypingOnly(row) then return end
	if Untouched(row) or Submit(row) then W.Settle(row) end
end

-- Boxes whose text is kept as it is typed, with no Enter: a name the
-- buttons beside it read (Profiles' Duplicate and Rename, a paste into a new
-- profile), since a click on a button leaves the box holding the focus and
-- nothing typed would reach them otherwise.
local LIVE = { ["profiles.name"] = true, ["profiles.pasteName"] = true }
-- The same for a box whose Enter is the command itself, so typing cannot go
-- through its set: what is typed so far is handed to this instead.
local TYPED = { ["profiles.new"] = function(text) ns.Profiles.Typed(text) end }

-- Either kind: the model holds what the box does, letter by letter.
local function Kept(row)
	return LIVE[row.item.path] or TYPED[row.item.path] ~= nil
end

local function InputTyped(box, userInput)
	local row = box.row
	if userInput and row.error then HideError(row) end
	local typed = userInput and not row.busy and not W.Off(row) and TYPED[row.item.path]
	if typed then typed(box:GetText() or "") end
	if userInput and LIVE[row.item.path] and not row.busy and not W.Off(row) then
		row.busy = true
		W.Commit(row, box:GetText() or "")
		row.busy = false
	end
end

-- A box that takes a shift-click as the chat box does: a bag item, a toy or a
-- spell. The client hands the link to ChatFrameUtil.InsertLink, which writes
-- into its own boxes and no other, so the box typed in last is asked after it.
local LINKS = { ["who.ownSpellAdd"] = true }
local linkRow

local function InputEntered(box)
	local row = box.row
	BeginEdit(row)
	if LINKS[row.item.path] then linkRow = row end
	BoxLook(row)
end

local function LinkClicked(text)
	local row = linkRow
	text = ns.plain(text)
	if not row or not row.box:HasFocus() or W.Off(row) or type(text) ~= "string" then return end
	if not (text:find("|Hitem:", 1, true) or text:find("|Hspell:", 1, true)) then return end
	HideError(row)
	row.box:SetText(text)
	-- No box of its own took the link, so the client goes on to split the stack.
	C_Timer.After(0, function()
		local split = _G.StackSplitFrame
		if type(split) == "table" and split.IsShown and split:IsShown() then split:Hide() end
	end)
end

if type(_G.ChatFrameUtil) == "table" and type(_G.ChatFrameUtil.InsertLink) == "function"
	and type(_G.hooksecurefunc) == "function" then
	_G.hooksecurefunc(_G.ChatFrameUtil, "InsertLink", function(text) ns.Guard("options box", LinkClicked, text) end)
end

KIND.input = {
	Build = function(row)
		row.label = W.Wrapping(W.Text(row.frame, T.fonts.label, T.ink))
		local box = Box(row.frame)
		box.row = row
		box:SetScript("OnEnterPressed", function(self) ns.Guard("options box", InputEnter, self) end)
		box:SetScript("OnEscapePressed", function(self) ns.Guard("options box", InputEscape, self) end)
		box:SetScript("OnEditFocusLost", function(self) ns.Guard("options box", InputLeft, self) end)
		box:SetScript("OnEditFocusGained", function(self) ns.Guard("options box", InputEntered, self) end)
		box:SetScript("OnTextChanged", function(self, userInput) ns.Guard("options box", InputTyped, self, userInput) end)
		W.Tip(box, row)
		row.box = box
		row.err = ErrorText(row.frame)
		-- What it asks for, and so a dropdown beside it (WindowPage.lua, MatchFields).
		row.fieldNeed = 240
	end,
	Refresh = function(row)
		row.label:SetText(W.Trim(W.Name(row)))
		TextColour(row.label, row.off and T.dim or T.ink)
		local box = row.box
		if row.off and box:HasFocus() then Leave(row) end
		-- A kept name that differs from the model's was used by a button since
		-- (the profile is made): it goes, though the box still has the focus.
		if Kept(row) and box:HasFocus() and not row.busy and not row.error and box:GetText() ~= Current(row) then
			box:SetText(Current(row))
		end
		if not box:HasFocus() and not row.error then box:SetText(Current(row)) end
		box:EnableMouse(not row.off)
		TextColour(box, row.off and T.dim or T.ink)
		BoxLook(row)
	end,
	Layout = function(row, width)
		-- Under its words where it is part of a list (Add a name).
		local h = not row.parentRow and W.PlaceLine(row, width, W.FieldWidth(row, width, row.fieldNeed), row.box)
		if h then
			row.boxTop = row.fieldTop
		else
			local lh = W.PlaceLabel(row.label, row.frame, width)
			row.boxTop = lh
			row.box:ClearAllPoints()
			row.box:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -lh)
			row.box:SetWidth(math.min(width, W.Grow(360, width)))
			row.fieldTop, row.fieldHeight = lh, 28
			h = lh + 28
		end
		if row.error then
			row.err:ClearAllPoints()
			row.err:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -(h + 3))
			row.err:SetWidth(width)
			-- Clear of the hairline along a one-line row's foot.
			h = h + 3 + math.ceil(W.TextHeight(row.err)) + (row.lined and 7 or 0)
		end
		return h
	end,
	Natural = function(row) return math.max(W.Measure(row.label), 200) end,
	Focus = Focus,
}

---------------------------------------------------------------------------
-- multiline: a scrolling box as many lines tall as the definition asks (or as
-- its text needs, Lines), with
-- a slim bar while the text runs past it, and Accept, lit only while the text
-- differs from the model's. A read-only box (its set throws typing away: the
-- settings as text, the bug report) has no Accept and selects everything when
-- clicked, ready to copy.
---------------------------------------------------------------------------

local READ_ONLY = { ["profiles.shareText"] = true, ["diagnostics.report"] = true,
	["diagnostics.selftest"] = true }

local function ReadOnly(row)
	return READ_ONLY[row.item.path] == true or (row.item.layout or {}).readOnly == true
end

-- How many rows tall: the definition's number, or, with the layout's `lines`,
-- what the box holds and two to type in, between the fewest and the most.
local function Lines(row)
	local fit = (row.item.layout or {}).lines
	if fit then
		local _, breaks = Current(row):gsub("\n", "")
		local held = Current(row) == "" and 0 or breaks + 1
		return math.max(fit[1], math.min(fit[2], held + 2))
	end
	local m = row.item.def and row.item.def.multiline
	return type(m) == "number" and m or 4
end

local function LineHeight(row)
	local _, size = row.box:GetFont()
	return (tonumber(size) or 10) + 3
end

local function AcceptState(row)
	if row.accept then row.accept:SetEnabled(not row.off and (row.box:GetText() or "") ~= Current(row)) end
end

-- The box's own slim bar, as the content's: shown only while the text runs
-- past the box, so a half-cut last line says there is more, and kept level
-- with the scroll however it moved (the wheel, the cursor, the bar).
local function BarRange(row)
	return tonumber(ns.plain(row.scroll:GetVerticalScrollRange())) or 0
end

local function BarSync(row)
	local scroll, bar = row.scroll, row.bar
	if not bar then return end
	local range = BarRange(row)
	bar:SetShown(range > 0)
	if range <= 0 then return end
	local height = tonumber(ns.plain(scroll:GetHeight())) or 0
	row.thumb:SetHeight(math.max(16, math.floor((height - 6) * height / (height + range))))
	W.PlaceThumb(bar)
end

-- A plain frame dragged by the cursor in Lua (Widgets.lua's DragBar), as the
-- page's own bar is.
local function ScrollBar(row)
	local bar = CreateFrame("Frame", nil, row.frame)
	bar:SetWidth(6)
	local level = row.scroll.GetFrameLevel and row.scroll:GetFrameLevel()
	if level and bar.SetFrameLevel then bar:SetFrameLevel(level + 2) end
	W.Solid(bar, "BACKGROUND", nil, T.barTrack):SetAllPoints(bar)
	row.thumb = W.Solid(bar, "ARTWORK", nil, T.barThumb)
	row.thumb:SetSize(6, 16)
	bar:SetPoint("TOPRIGHT", row.scroll, "TOPRIGHT", -2, -3)
	bar:SetPoint("BOTTOMRIGHT", row.scroll, "BOTTOMRIGHT", -2, 3)
	bar.row = row
	W.DragBar(bar, row.thumb, function()
		return row.scroll:GetVerticalScroll(), BarRange(row)
	end, function(y)
		row.scroll:SetVerticalScroll(math.max(0, math.min(BarRange(row), tonumber(y) or 0)))
		BarSync(row)
	end, 4, 0)
	bar:Hide()
	return bar
end

local function AcceptClicked(b)
	local row = b.row
	if W.Off(row) or W.Waiting(row) then return end
	local ok, msg = W.Commit(row, row.box:GetText() or "")
	if ok == false then
		ShowError(row, msg)
		return
	end
	row.pasteProfile = nil
	HideError(row)
	if not W.Waiting(row) then row.box:SetText(Current(row)) end
	Leave(row)
	W.Settle(row)
end

local function MultiTyped(box, userInput)
	local row = box.row
	-- A paste has an empty getter. Keep it while the player fills in
	-- the destination name or changes another option on this page.
	if userInput and TypingOnly(row) then row.pasteProfile = ns.db.profile end
	if userInput and ReadOnly(row) then
		box:SetText(Current(row))
		box:HighlightText()
		return
	end
	if userInput and row.error then HideError(row) end
	AcceptState(row)
	row.scroll:UpdateScrollChildRect()
	BarSync(row)
end

local function MultiEscape(box)
	local row = box.row
	row.pasteProfile = nil
	HideError(row)
	box:SetText(Current(row))
	Leave(row)
	AcceptState(row)
end

local function MultiFocus(box, on)
	local row = box.row
	if on then BeginEdit(row) end
	W.FieldLook(row.scroll.look, row.off and "off" or (on and "focus" or nil))
	if ReadOnly(row) then
		if on then box:HighlightText() else box:HighlightText(0, 0) end
	end
end

-- Leaving the box keeps what was typed, as leaving a one-line box does, so
-- closing the window (which takes the focus) no longer throws your own lines
-- away: a player typed them, closed the window and found them gone. Accept
-- still commits at once. A box for typing into (an empty one, the paste box)
-- and a refused text wait for Accept, and a confirm asks first as ever.
local function MultiLeft(box)
	local row = box.row
	MultiFocus(box, false)
	if row.leaving or row.busy or row.error or ReadOnly(row) or W.Waiting(row) or TypingOnly(row) then return end
	if Untouched(row) or Submit(row) then
		W.Settle(row)
		AcceptState(row)
	end
end

-- Keeps the line being typed on in view. The client tells the cursor's move
-- before the box has grown to hold a new line, so the scroll range is the
-- old one until the next frame; the follow waits for that frame, as
-- Blizzard's own ScrollingEdit does, and takes the range as it then stands.
local function Follow(row)
	row.following = false
	local scroll = row.scroll
	scroll:UpdateScrollChildRect()
	local y, h = row.cursorY or 0, row.cursorH or 0
	local top, height = scroll:GetVerticalScroll(), scroll:GetHeight()
	local to = top
	if y < top then
		to = y
	elseif y + h > top + height then
		to = y + h - height
	end
	if to ~= top then
		local range = tonumber(ns.plain(scroll:GetVerticalScrollRange())) or 0
		scroll:SetVerticalScroll(math.max(0, math.min(range, to)))
	end
	BarSync(row)
end

local function FollowCursor(box, _, y, _, h)
	local row = box.row
	row.cursorY, row.cursorH = -(tonumber(y) or 0), tonumber(h) or 0
	if row.following then return end
	row.following = true
	C_Timer.After(0, function() ns.Guard("options box", Follow, row) end)
end

local function Wheel(scroll, delta)
	local row = scroll.row
	delta = tonumber(delta) or 0
	local top = scroll:GetVerticalScroll()
	local v = top - delta * LineHeight(row) * 3
	local to = math.max(0, math.min(scroll:GetVerticalScrollRange(), v))
	scroll:SetVerticalScroll(to)
	BarSync(row)
	-- The client gives the wheel to the first frame that takes it and does not
	-- pass it up, so a box with nothing left to scroll that way hands it to the
	-- page, or the page would stop under the pointer.
	if to == top and delta ~= 0 and row.ctx.ScrollPage then row.ctx.ScrollPage(delta) end
end

local function ScrollMoved(scroll) BarSync(scroll.row) end

local function ScrollClicked(scroll)
	Focus(scroll.row)
end

local function MultiScripts(row)
	local box, scroll = row.box, row.scroll
	box:SetScript("OnEscapePressed", function(self) ns.Guard("options box", MultiEscape, self) end)
	box:SetScript("OnTextChanged", function(self, userInput) ns.Guard("options box", MultiTyped, self, userInput) end)
	box:SetScript("OnCursorChanged", function(self, x, y, w, h)
		ns.Guard("options box", FollowCursor, self, x, y, w, h)
	end)
	box:SetScript("OnEditFocusGained", function(self) ns.Guard("options box", MultiFocus, self, true) end)
	box:SetScript("OnEditFocusLost", function(self) ns.Guard("options box", MultiLeft, self) end)
	scroll:SetScript("OnMouseDown", function(self) ns.Guard("options box", ScrollClicked, self) end)
	scroll:SetScript("OnMouseWheel", function(self, delta) ns.Guard("options box", Wheel, self, delta) end)
	-- The client's word that the text grew or shrank under the box.
	scroll:SetScript("OnScrollRangeChanged", function(self) ns.Guard("options box", ScrollMoved, self) end)
	local bar = row.bar
	bar:EnableMouseWheel(true)
	bar:SetScript("OnMouseWheel", function(self, delta) ns.Guard("options box", Wheel, row.scroll, delta) end)
end

KIND.multiline = {
	Build = function(row)
		row.label = W.Wrapping(W.Text(row.frame, T.fonts.label, T.ink))
		local scroll = CreateFrame("ScrollFrame", nil, row.frame)
		scroll.look = W.Field(scroll)
		scroll:EnableMouse(true)
		scroll:EnableMouseWheel(true)
		scroll.row = row
		local box = CreateFrame("EditBox", nil, scroll)
		box:SetMultiLine(true)
		box:SetAutoFocus(false)
		box:SetMaxLetters(0)
		W.SetFont(box, T.fonts.small)
		TextColour(box, T.ink)
		box:SetTextInsets(8, 8, 6, 6)
		box.row = row
		scroll:SetScrollChild(box)
		row.scroll, row.box = scroll, box
		row.bar = ScrollBar(row)
		MultiScripts(row)
		if TypingOnly(row) then
			row.frame:SetScript("OnHide", function() ns.Guard("options box", MultiEscape, box) end)
		end
		W.Tip(box, row)
		if not ReadOnly(row) then
			row.accept = W.Button(row.frame, ACCEPT, AcceptClicked)
			row.accept.row = row
		end
		row.err = ErrorText(row.frame)
	end,
	Refresh = function(row)
		row.label:SetText(W.Trim(W.Name(row)))
		TextColour(row.label, row.off and T.dim or T.ink)
		local box = row.box
		if row.pasteProfile and row.pasteProfile ~= ns.db.profile then MultiEscape(box) end
		if row.off and box:HasFocus() then Leave(row) end
		if not box:HasFocus() and not row.error and not row.pasteProfile then
			local v = Current(row)
			if box:GetText() ~= v then box:SetText(v) end
		end
		box:EnableMouse(not row.off)
		TextColour(box, row.off and T.dim or (ReadOnly(row) and T.inkSoft or T.ink))
		W.FieldLook(row.scroll.look, row.off and "off" or (box:HasFocus() and "focus" or nil))
		AcceptState(row)
	end,
	Layout = function(row, width)
		local lh = W.PlaceLabel(row.label, row.frame, width, W.LABEL_TOP)
		local boxHeight = Lines(row) * LineHeight(row) + 12
		row.scroll:ClearAllPoints()
		row.scroll:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -lh)
		row.scroll:SetSize(width, boxHeight)
		row.box:SetSize(width, boxHeight)
		row.scroll:UpdateScrollChildRect()
		row.fieldTop, row.fieldHeight = lh, boxHeight
		BarSync(row)
		local y, below = lh + boxHeight, 0
		local errRoom = width
		if row.accept then
			row.accept:ClearAllPoints()
			row.accept:SetPoint("TOPRIGHT", row.frame, "TOPLEFT", width, -(y + 4))
			below = 38
			errRoom = width - row.accept:GetWidth() - 10
		end
		if row.error then
			row.err:ClearAllPoints()
			row.err:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -(y + 5))
			row.err:SetWidth(math.max(1, errRoom))
			below = math.max(below, 5 + math.ceil(W.TextHeight(row.err)))
		end
		return y + below
	end,
	Natural = function(row) return math.max(W.Measure(row.label), 200) end,
	Focus = Focus,
}

---------------------------------------------------------------------------
-- never: the never-offer list as one piece, from five definitions (the
-- layout's ids): neverNote is the caption and the empty state; each name of
-- neverPick's values is a row with an X that does what picking it and
-- pressing neverRemove did, chat line included; neverAdd is the box under the
-- list and neverClear the button beside it, with its confirm, while somebody
-- is on the list to be cleared off it.
---------------------------------------------------------------------------

local NEVER_PARTS = { neverNote = "note", neverPick = "pick", neverRemove = "remove",
	neverAdd = "add", neverClear = "clear" }
local NEVER_ORDER = { "note", "pick", "remove", "add", "clear" }
local LIST_WIDTH, ADD_WIDTH, LINE = 360, 280, 28
-- A list longer than this goes into columns, each at least so wide: a guild
-- pasted into the box under it made a page several windows tall.
local ONE_COLUMN, COLUMN_WIDTH = 8, 250

local function RemoveClicked(x)
	local row = x.row
	if not (row.pick and row.remove) or Bind().Disabled(row.pick) then return end
	Bind().Commit(row.pick, x.name)
	Bind().Run(row.remove)
	row:Refresh()
end

local function RemoveTip(x)
	local row = x.row
	local text = row.remove and Bind().Text(row.remove, "name")
	if not text or text == "" then return end
	GameTooltip:SetOwner(x, "ANCHOR_RIGHT")
	GameTooltip:AddLine(text, 1, 1, 1)
	GameTooltip:Show()
end

local function NameLine(row, i)
	local line = CreateFrame("Frame", nil, row.list)
	line:SetHeight(LINE)
	line.text = W.Text(line, T.fonts.label, T.white)
	line.text:SetPoint("LEFT", line, "LEFT", 8, 0)
	line.text:SetPoint("RIGHT", line, "RIGHT", -28, 0)
	line.text:SetWordWrap(false)
	local x = CreateFrame("Button", nil, line)
	x:RegisterForClicks("LeftButtonUp")
	x:SetSize(LINE, LINE)
	x:SetPoint("RIGHT", line, "RIGHT", -2, 0)
	local icon = x:CreateTexture(nil, "ARTWORK")
	icon:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
	icon:SetSize(14, 14)
	icon:SetPoint("CENTER", x, "CENTER", 0, 0)
	W.Solid(x, "HIGHLIGHT", nil, { 1, 0.31, 0.24, 0.16 }):SetAllPoints(x)
	x.row = row
	x:SetScript("OnClick", function(self) ns.Guard("options never", RemoveClicked, self) end)
	x:SetScript("OnEnter", function(self) ns.Guard("options tooltip", RemoveTip, self) end)
	x:SetScript("OnLeave", function() GameTooltip:Hide() end)
	line.x = x
	row.lines[i] = line
	return line
end

local function Part(row, kind, item)
	if not item then return nil end
	local sub = W.Build(kind, row.frame, item)
	sub.parentRow = row
	return sub
end

local function PlaceList(row, width, y)
	local n = row.count or 0
	row.list:SetShown(n > 0)
	if n == 0 then return y end
	local w, columns = math.min(width, W.Grow(LIST_WIDTH, width)), 1
	if n > ONE_COLUMN then w, columns = width, math.max(1, math.floor(width / COLUMN_WIDTH)) end
	-- Down the first column, then the next, as the names are sorted.
	local rows, cell = math.ceil(n / columns), (w - 6) / columns
	local h = 6 + rows * LINE + (rows - 1) * 2
	row.list:ClearAllPoints()
	row.list:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -y)
	row.list:SetSize(w, h)
	for i = 1, n do
		local line = row.lines[i]
		line:ClearAllPoints()
		line:SetPoint("TOPLEFT", row.list, "TOPLEFT", 3 + math.floor((i - 1) / rows) * cell,
			-(3 + ((i - 1) % rows) * (LINE + 2)))
		line:SetWidth(cell)
	end
	return y + h + 8
end

-- The add box, and Clear the list level with its box when both fit across,
-- under it when not. Answers the height they take.
local function PlaceAdd(row, width, y)
	local h, addWidth = 0, 0
	if row.add then
		addWidth = math.min(width, W.Grow(ADD_WIDTH, width))
		h = row.add:Layout(addWidth)
		row.add.frame:ClearAllPoints()
		row.add.frame:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -y)
	end
	if row.clear and (row.count or 0) > 0 then
		local cw = row.clear:NaturalWidth()
		row.clear:Layout(cw)
		row.clear.frame:ClearAllPoints()
		if row.add and addWidth + 12 + cw <= width then
			local top = (row.add.boxTop or 0) - 1
			row.clear.frame:SetPoint("TOPLEFT", row.frame, "TOPLEFT", addWidth + 12, -(y + top))
			h = math.max(h, top + 34)
		else
			row.clear.frame:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -(y + h + (h > 0 and 6 or 0)))
			h = h + (h > 0 and 6 or 0) + 34
		end
	end
	return h
end

KIND.never = {
	Build = function(row)
		local parts = {}
		for i, path in ipairs((row.item.layout or {}).ids or {}) do
			local which = NEVER_PARTS[tostring(path):match("([^.]+)$")] or NEVER_ORDER[i]
			if which then parts[which] = Bind().Item(path, {}, row.ctx) end
		end
		row.pick, row.remove = parts.pick, parts.remove
		row.note = Part(row, "description", parts.note)
		row.list = CreateFrame("Frame", nil, row.frame)
		W.Field(row.list)
		row.lines = {}
		row.add = Part(row, "input", parts.add)
		row.clear = Part(row, "execute", parts.clear)
	end,
	Refresh = function(row)
		if row.note then row.note:Refresh() end
		if row.add then row.add:Refresh() end
		if row.clear then row.clear:Refresh() end
		local names = row.pick and Bind().Values(row.pick) or {}
		for i, v in ipairs(names) do
			local line = row.lines[i] or NameLine(row, i)
			W.SetName(line.text, v[2])
			line.x.name = v[1]
			line:Show()
		end
		for i = #names + 1, #row.lines do row.lines[i]:Hide() end
		local was = row.count
		row.count = #names
		row.list:SetShown(#names > 0)
		if row.clear then row.clear.frame:SetShown(#names > 0) end
		if was and was ~= row.count then W.Relayout(row) end
	end,
	Layout = function(row, width)
		local y = 0
		if row.note then
			local h = row.note:Layout(width)
			row.note.frame:ClearAllPoints()
			row.note.frame:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, 0)
			if h > 0 then y = h + 8 end
		end
		y = PlaceList(row, width, y)
		return y + PlaceAdd(row, width, y)
	end,
	Natural = function() return LIST_WIDTH end,
	Focus = function(row) if row.add then row.add:Focus() end end,
}
