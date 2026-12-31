-- Manners -- options window: the controls, one row per definition.
--
-- W.Build(kind, parent, item) makes the row for one control or note of the
-- model (Options/*.lua, reached through ns.WindowBind) and hands back
-- { frame, Layout, Refresh, NaturalWidth, Focus, Flash }. The window anchors
-- the frame and decides where it goes; a row only lays out what is inside it,
-- at the width it is given, and says how tall that made it. A row with a
-- control also notes how far down it the control starts and how tall that is
-- (row.fieldTop, row.fieldHeight), so the window can line two up side by side.
--
-- Every row is plain frames: Frame, Button, EditBox, Slider and ScrollFrame,
-- borders of four textures, text in explicit font strings. No templates, no
-- CheckButton, no UIDropDownMenu (it taints on this client) and no Backdrop,
-- so the game, the test client and the renderer draw the same thing.
--
-- This file holds the theme, the shared pieces, the window's own Button and
-- confirm box, and the plain kinds; WidgetsChoice.lua and WidgetsEntry.lua add
-- the rest to W.KIND.

local _, ns = ...

local W = {}
ns.WindowWidgets = W

-- kind -> { Build, Layout, Refresh, Natural, Focus }, each a function of the row.
local KIND = {}
W.KIND = KIND

local WHITE = "Interface\\Buttons\\WHITE8X8"

---------------------------------------------------------------------------
-- the theme, shared with Window.lua
---------------------------------------------------------------------------

-- Colours from .agents/context/DESIGN.md: dark timber warmed by one flame. Ink and two
-- quieter inks for words; gold only for what acts or wants a look; a switch that is on is a
-- dull amber; the wine red is the cloth's alone (Textures/Menu, WindowHall.lua).
local OWN_FACE = ({ koKR = true, zhCN = true, zhTW = true })[GetLocale()]
local T = {
	WHITE = WHITE,
	gold = { 0.925, 0.741, 0.471 },
	goldSoft = { 0.925, 0.741, 0.471 },
	amber = { 0.700, 0.475, 0.235 },
	rule = { 0.925, 0.804, 0.667, 0.115 },
	-- The line at the left of what belongs to the setting over it.
	thread = { 0.925, 0.741, 0.471, 0.38 },
	ink = { 0.984, 0.953, 0.898 },
	inkSoft = { 0.894, 0.847, 0.792 },
	hint = { 0.745, 0.680, 0.620 },
	-- On the cloth, whose light is brighter than the page's.
	onCloth = { 1, 0.961, 0.894 },
	onClothSoft = { 0.941, 0.867, 0.804 },
	heading = { 1, 0.863, 0.616 },
	-- A tab (WindowChrome.lua): the chosen one is of the page's dark, darker at its foot where the
	-- hem's shadow lies; another, and one under the pointer.
	tabOn = { 0.169, 0.118, 0.129 }, tabFoot = { 0.094, 0.065, 0.072 },
	tabOff = { 0.286, 0.086, 0.141 }, tabHot = { 0.392, 0.133, 0.208 }, tabEdge = { 0.640, 0.400, 0.360 },
	-- Dark words on the gold button.
	onGold = { 0.173, 0.071, 0.031 },
	-- Greyed-out words: as light as keeps 4.5:1 on the ground, the floor the
	-- window holds all its text to.
	dim = { 0.640, 0.580, 0.540 },
	white = { 1, 1, 1 },
	black = { 0, 0, 0 },
	red = { 0.910, 0.514, 0.435 },
	green = { 0.620, 0.830, 0.520 },
	dot = { 0.910, 0.350, 0.280 },
	-- The page's ground where one flat colour stands for it.
	panel = { 0.141, 0.102, 0.114, 1 },
	head1 = { 0.098, 0.067, 0.075 },
	side = { 0.098, 0.067, 0.075 },
	edge = { 0.302, 0.227, 0.208 },
	edgeHi = { 0.612, 0.490, 0.384 },
	line2 = { 0.925, 0.804, 0.667, 0.115 },
	-- The hairline beside a heading, from the one to the other.
	headRule = { 0.925, 0.741, 0.471, 0.42 },
	headRuleEnd = { 0.925, 0.741, 0.471, 0.13 },
	hover = { 0.925, 0.741, 0.471, 0.11 },
	rowHover = { 0.925, 0.741, 0.471, 0.11 },
	field = { 0.075, 0.047, 0.055 },
	fieldEdge = { 0.350, 0.270, 0.245 },
	fieldHi = { 0.957, 0.918, 0.859 },
	fieldOff = { 0.220, 0.165, 0.157 },
	boxEdge = { 0.350, 0.270, 0.245 },
	boxOff = { 0.220, 0.165, 0.157 },
	btnTop = { 0.243, 0.165, 0.176 },
	btnBottom = { 0.176, 0.110, 0.125 },
	btnEdge = { 0.408, 0.314, 0.275 },
	btnOffTop = { 0.141, 0.102, 0.114 },
	btnOffBottom = { 0.141, 0.102, 0.114 },
	btnOffInk = { 0.640, 0.580, 0.540 },
	thumbTop = { 0.746, 0.526, 0.282 },
	thumbOffTop = { 0.360, 0.300, 0.280 },
	modal = { 0.106, 0.067, 0.078 },
	backdrop = { 0, 0, 0, 0.55 },
	flash = { 0.925, 0.741, 0.471, 0.24 },
	-- A note drawn as a block: a faint well with a rule down its left.
	well = { 1, 0.90, 0.80, 0.03 },
	wellRule = { 0.925, 0.804, 0.667, 0.20 },
	-- What asks the player to act (Diagnostics' fix): a lighter well.
	noticeWell = { 1, 0.90, 0.80, 0.07 },
	-- A scroll bar, the page's and a box's.
	barTrack = { 0.925, 0.804, 0.667, 0.07 },
	barThumb = { 0.541, 0.420, 0.333 },
	-- Font objects by name, asked for when used: the client has them all.
	fonts = {
		normal = "GameFontNormal", large = "GameFontNormalLarge", normalSmall = "GameFontNormalSmall",
		label = "GameFontHighlight", small = "GameFontHighlightSmall",
		disabled = "GameFontDisable", disabledSmall = "GameFontDisableSmall",
	},
	-- The sizes the window draws at (DESIGN.md): a section's title 16, a label 14, a second line and
	-- an explanation 12. A font object is set to the size its name stands for (W.SetFont). All of it
	-- is the client's own plain face.
	sizes = {
		GameFontNormalLarge = 16, GameFontNormal = 14, GameFontHighlight = 14, GameFontDisable = 14,
		GameFontHighlightSmall = 12, GameFontNormalSmall = 12, GameFontDisableSmall = 12,
	},
	-- The display face, of the page's title and the addon's name on its banner, and of nothing
	-- else. It has no letters of Korean or Chinese: those clients keep their own.
	display = OWN_FACE and (STANDARD_TEXT_FONT or "Fonts\\2002.TTF") or "Interface\\AddOns\\Manners\\Fonts\\IMFellEnglish.ttf",
	cardSize = 15,
	-- How high a dropdown or a box is, and a button; the gap between two buttons. The halves
	-- of one choice stand closer.
	control = 28, button = 32, controlHead = 32, gap = 8, joined = 4,
}
W.Theme = T

---------------------------------------------------------------------------
-- pieces
---------------------------------------------------------------------------

local function Colour(region, c, alpha)
	region:SetVertexColor(c[1], c[2], c[3], alpha or c[4] or 1)
end
W.Colour = Colour

local function TextColour(fs, c)
	fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
end
W.TextColour = TextColour

-- A flat rectangle in one colour, which the caller anchors.
function W.Solid(parent, layer, sublevel, c)
	local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sublevel)
	t:SetTexture(WHITE)
	if c then Colour(t, c) end
	return t
end

-- A slim scroll bar dragged by the cursor itself, not by the client's Slider:
-- the bar is a plain Frame, its thumb a texture anchored to the bar's top, and
-- the thumb follows the mouse in Lua, so which way a drag scrolls never rests
-- on how a client maps a drag on a vertical Slider. `read()` answers the
-- position and the range, `write(y)` scrolls (it keeps y within them itself).
local function CursorY(bar)
	local _, cy = GetCursorPosition()
	return (tonumber(cy) or 0) / (bar:GetEffectiveScale() or 1)
end

-- How far below the bar's top the thumb sits.
local function ThumbOffset(bar)
	local pos, range = bar._read()
	local travel = bar:GetHeight() - bar._thumb:GetHeight()
	if (tonumber(range) or 0) > 0 and travel > 0 then
		return math.floor(travel * (tonumber(pos) or 0) / range + 0.5)
	end
	return 0
end

-- The thumb where the position says.
function W.PlaceThumb(bar)
	local thumb = bar._thumb
	if not thumb or not bar._read then return end
	thumb:ClearAllPoints()
	thumb:SetPoint("TOP", bar, "TOP", 0, -ThumbOffset(bar))
end

-- Lighter under the pointer and while it is held: it can be dragged.
local function BarLook(bar)
	Colour(bar._thumb, (bar._hot or bar._grab) and T.inkSoft or T.barThumb)
end

local function LetGo(bar)
	bar._grab = nil
	bar:SetScript("OnUpdate", nil)
	BarLook(bar)
end

local function BarHover(bar, on)
	bar._hot = on
	BarLook(bar)
end

local function BarPressed(bar, button)
	if button ~= "LeftButton" then return end
	local thumb = bar._thumb
	local _, range = bar._read()
	range = tonumber(range) or 0
	local travel = bar:GetHeight() - thumb:GetHeight()
	if travel <= 0 or range <= 0 then return end
	local cy = CursorY(bar)
	local top = bar:GetTop() - ThumbOffset(bar)
	if cy > top or cy < top - thumb:GetHeight() then
		-- On the track: the thumb's middle jumps to the cursor.
		bar._write(range * ((bar:GetTop() - cy) - thumb:GetHeight() / 2) / travel)
	end
	local from = bar._read()
	bar._grab = { cy = cy, from = from, travel = travel, range = range, px = travel * (tonumber(from) or 0) / range }
	bar:SetScript("OnUpdate", bar._tick)
	BarLook(bar)
	W.PlaceThumb(bar)
end

local function BarDragged(bar)
	local grab = bar._grab
	if not grab then return LetGo(bar) end
	if type(IsMouseButtonDown) == "function" and not IsMouseButtonDown("LeftButton") then return LetGo(bar) end
	local _, range = bar._read()
	local cy = CursorY(bar)
	-- The page grew or shrank mid-drag (a line painted again), or the thumb
	-- changed length with it: carry on from where the thumb is under the
	-- cursor, with no jump, instead of the press's own travel.
	local travel = bar:GetHeight() - bar._thumb:GetHeight()
	if (range ~= grab.range or travel ~= grab.travel) and travel > 0 and (tonumber(range) or 0) > 0 then
		bar._write(grab.px * range / travel)
		grab.from, grab.cy, grab.range, grab.travel = (bar._read()), cy, range, travel
	end
	-- Screen y grows upward: the mouse moving down makes this positive.
	bar._write(grab.from + (grab.cy - cy) * (tonumber(range) or 0) / grab.travel)
	local pos = bar._read()
	if (tonumber(range) or 0) > 0 and travel > 0 then grab.px = travel * (tonumber(pos) or 0) / range end
	W.PlaceThumb(bar)
end

-- The bar takes the mouse `left` and `right` of itself too: it is thin, and a press
-- that misses a window turns the camera.
function W.DragBar(bar, thumb, read, write, left, right)
	bar._thumb, bar._read, bar._write = thumb, read, write
	bar:EnableMouse(true)
	bar:SetHitRectInsets(-(left or 0), -(right or 0), 0, 0)
	bar:SetScript("OnEnter", function(self) ns.Guard("options bar", BarHover, self, true) end)
	bar:SetScript("OnLeave", function(self) ns.Guard("options bar", BarHover, self, false) end)
	bar._tick = function(self) ns.Guard("options bar", BarDragged, self) end
	bar:SetScript("OnMouseDown", function(self, button) ns.Guard("options bar", BarPressed, self, button) end)
	bar:SetScript("OnMouseUp", function(self) ns.Guard("options bar", LetGo, self) end)
	bar:SetScript("OnHide", function(self)
		self._hot = nil
		ns.Guard("options bar", LetGo, self)
	end)
	-- The height is only known once the client has laid the bar out.
	bar:SetScript("OnSizeChanged", function(self) ns.Guard("options bar", W.PlaceThumb, self) end)
end

-- A two-colour gradient, min at the bottom or left. SetGradient's signature
-- changed between client generations, so a refusal falls back to the flat
-- colour of `max` (Prompt/Prompt.lua's Gradient does the same).
function W.Gradient(tex, orientation, min, max)
	tex:SetTexture(WHITE)
	if tex.SetGradient and CreateColor and pcall(tex.SetGradient, tex, orientation,
		CreateColor(min[1], min[2], min[3], min[4] or 1), CreateColor(max[1], max[2], max[3], max[4] or 1)) then
		return
	end
	Colour(tex, max)
end

-- A one-pixel border of four textures, inside the frame's edge.
function W.Border(frame, c, layer)
	local e = {}
	for i, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local t = W.Solid(frame, layer or "BORDER", 1, c)
		if i <= 2 then
			t:SetPoint(side .. "LEFT", frame, side .. "LEFT", 0, 0)
			t:SetPoint(side .. "RIGHT", frame, side .. "RIGHT", 0, 0)
			t:SetHeight(1)
		else
			t:SetPoint("TOP" .. side, frame, "TOP" .. side, 0, 0)
			t:SetPoint("BOTTOM" .. side, frame, "BOTTOM" .. side, 0, 0)
			t:SetWidth(1)
		end
		e[i] = t
	end
	return e
end

function W.BorderColour(edges, c)
	for _, t in ipairs(edges) do Colour(t, c) end
end

-- The ground of a window of its own beside this one (the favour ledger, Copy
-- names, Report a bug, Manners links): the same timber, an edge light enough to
-- part the two where one lies over the other, and a title band `height` tall,
-- which it answers.
function W.Ground(f, height)
	W.Solid(f, "BACKGROUND", -6, T.panel):SetAllPoints(f)
	W.Border(f, T.edgeHi)
	local band = W.Solid(f, "BACKGROUND", -5, T.head1)
	band:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
	band:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -1)
	band:SetHeight(height - 1)
	local rule = W.Solid(f, "BORDER", 0, T.rule)
	rule:SetPoint("BOTTOMLEFT", band, "BOTTOMLEFT", 0, 0)
	rule:SetPoint("BOTTOMRIGHT", band, "BOTTOMRIGHT", 0, 0)
	rule:SetHeight(1)
	return band
end

-- The dark well a dropdown, a box or a list sits in, and the line that lights round it.
function W.Field(frame)
	local look = { plate = W.Plate(frame, "Field", "BACKGROUND", -2), line = W.Plate(frame, "Line", "BORDER", 1) }
	look.line:Hide()
	return look
end

-- "hover", "focus", "off", "wait" (for a key), "bad", or nil for at rest.
local FIELD_LINE = { hover = { "fieldHi", 0.55 }, focus = { "fieldHi", 0.9 }, wait = { "gold", 1 }, bad = { "red", 1 } }
function W.FieldLook(field, state)
	field.state = state
	local lit = FIELD_LINE[state]
	field.line:SetShown(lit ~= nil)
	if lit then field.line:Tint(T[lit[1]], lit[2]) end
	field.plate:Tint(T.white, state == "off" and 0.5 or 1)
end

-- The client's own face, which has the letters of its language.
function W.FontPath()
	local obj = _G[T.fonts.normal]
	local path = obj and obj.GetFont and obj:GetFont()
	return path or STANDARD_TEXT_FONT
end

-- Every word throws a shadow a unit down.
function W.Shadowed(fs)
	if fs.SetShadowOffset then
		fs:SetShadowOffset(0, -1)
		fs:SetShadowColor(0, 0, 0, 0.8)
	end
end

-- That face at the size DESIGN.md gives the font object's name.
function W.SetFont(fs, font)
	local size = T.sizes[font] or 14
	local path = W.FontPath()
	local obj = _G[font]
	if obj and fs.SetFontObject then fs:SetFontObject(obj) end
	if path and fs.SetFont then
		-- The object's flags are kept; its size and its colour are the window's.
		local _, _, flags = fs.GetFont and fs:GetFont()
		fs:SetFont(path, size, flags or "")
	end
	W.Shadowed(fs)
end

-- A font string in a font object and a colour said out loud, hung by its
-- top-left corner: the client's default colour is not the window's.
function W.Text(parent, font, c, layer)
	local fs = parent:CreateFontString(nil, layer or "OVERLAY")
	W.SetFont(fs, font or T.fonts.label)
	fs:SetJustifyH("LEFT")
	if fs.SetJustifyV then fs:SetJustifyV("TOP") end
	TextColour(fs, c or T.ink)
	return fs
end

-- A text with a player's or a profile's name in it: a name in Cyrillic is drawn
-- in the font's Cyrillic cut where the font has none of its letters
-- (Prompt/Text.lua, FaceFor), and the next one in Latin letters in the font
-- itself again.
function W.SetName(fs, text)
	local path, size, flags = fs:GetFont()
	fs.nameBase = fs.nameBase or path
	local lib = ns.Prompt and ns.Prompt.lib
	local face = lib and lib.FaceFor and lib.FaceFor(fs.nameBase, ns.plain(text)) or fs.nameBase
	if face and face ~= path then fs:SetFont(face, size, flags or "") end
	fs:SetText(text)
end

-- Wrapped at its width between words, and inside a word too wide for it: a
-- line of Chinese has no spaces to break at, and would be cut short.
function W.Wrapping(fs)
	fs:SetWordWrap(true)
	if fs.SetNonSpaceWrap then fs:SetNonSpaceWrap(true) end
	-- Two units more between its lines than the font has.
	if fs.SetSpacing then fs:SetSpacing(2) end
	return fs
end

-- The unbounded width of a string's text, or an estimate where the client
-- will not say.
function W.Measure(fs)
	local measure = fs.GetUnboundedStringWidth or fs.GetStringWidth
	local w = measure and ns.plain(measure(fs))
	if type(w) == "number" and w == w then return w end
	return #tostring(fs:GetText() or "") * 6
end

function W.TextHeight(fs)
	if (fs:GetText() or "") == "" then return 0 end
	local h = fs.GetStringHeight and ns.plain(fs:GetStringHeight())
	if type(h) == "number" and h == h then return h end
	return 12
end

-- A label above a control: wrapped to the width, nothing when empty.
-- Answers its height, `top` with it: the room a slider, a grid or a text box
-- keeps over its label, which a switch and a dropdown have in their own row.
W.LABEL_TOP = 8
function W.PlaceLabel(fs, parent, width, top)
	top = top or 0
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -top)
	fs:SetWidth(width)
	local h = W.TextHeight(fs)
	if h <= 0 then
		fs:Hide()
		return 0
	end
	fs:Show()
	return top + math.ceil(h) + 3
end

-- A settings row (DESIGN.md): its words at the left, its control at the right edge, a second
-- line under the words where one is needed, and a hairline along its foot. W.LINE is the least
-- it is high, set by the page to the measures of the window's size (WindowFlow.lua); the page
-- hands a row more (`row.fill`) where it has room, and the words and the control stay in the
-- middle of it. A field is W.FIELD_W wide.
W.LINE, W.FIELD_H, W.FIELD_W = 36, T.control, 178
-- Between the words and the control, over and under them; the least the words are given beside
-- a control before it goes under them.
local WORDS_GAP, ROW_AIR, WORDS_LEAST = 20, 12, 110

-- How wide a dropdown or a one-line box is: the usual width, or what its longest choice needs.
-- Those of a section stand under each other (`row.matchField`, WindowFlow.lua). Never more than
-- about half of its row: a longer choice is cut, and the list it opens has the whole of it.
function W.FieldWidth(row, width, need)
	return math.min(width, math.max(W.FIELD_W, need or 0, row.matchField or 0), math.max(W.FIELD_W, math.floor(width * 0.52)))
end

-- The words of a row at a width, and how tall they and one line of them are.
local function Words(label, width)
	label:SetHeight(0)
	label:SetWidth(10000)
	local one = math.ceil(W.TextHeight(label))
	label:SetWidth(math.max(1, width))
	return math.ceil(W.TextHeight(label)), one
end

-- How wide the longest word of a row's label is.
local function LongestWord(label)
	local text, most = label:GetText() or "", 0
	if text:find("|", 1, true) then return 0 end
	label:SetWidth(10000)
	for word in text:gmatch("[^ ]+") do
		label:SetText(word)
		most = math.max(most, W.Measure(label))
	end
	label:SetText(text)
	return math.ceil(most) + 1
end

-- Lays a row at a width for a control `fw` wide and answers its height. The control stands at the
-- right end of the words, on the same line: the words take three lines beside it at the most, and
-- it gives way to a long word down to `least` wide. Only what fits neither way has the control on a
-- line of its own under the words, still at the right edge. The control is hung in the middle, unless the kind
-- hangs it itself (none given) by row.controlY, how far down the middle of it is. `never`: it
-- never goes under (a switch, whose words have nearly the whole row).
function W.PlaceLine(row, width, fw, control, never, least)
	local label, x = row.label, row.textX or 0
	local room = width - x - fw - WORDS_GAP
	if least and least < fw and W.Measure(label) > room then
		local word = math.max(WORDS_LEAST, LongestWord(label))
		if word > room then
			fw = math.max(least, fw - (word - room))
			room = width - x - fw - WORDS_GAP
		end
	end
	local words, one = Words(label, room)
	local under = not never and one > 0 and (room < WORDS_LEAST and W.Measure(label) > room or words > one * 3 + 6)
	-- (Under them it stands under the words, never under the icon, and as wide as they may be.)
	if under then
		room = width - x
		fw = room
		words = Words(label, room)
	end
	if not row.rule then
		row.rule = W.Solid(row.frame, "BORDER", nil, T.line2)
		row.rule:SetHeight(1)
		row.rule:SetPoint("BOTTOMLEFT", row.frame, "BOTTOMLEFT", 0, 0)
		row.rule:SetPoint("BOTTOMRIGHT", row.frame, "BOTTOMRIGHT", 0, 0)
	end
	-- A part of a row of several, and one among other things, has no line of its own; one that
	-- stands there as a row like any other (`ruled`) has it, its ribbon and its Reset.
	row.rule:SetShown((not row.parentRow or row.ruled == true) and not row.compact and row.divides ~= false)
	-- How it stands (the layout's `state`), after the words where there is room, else under them.
	local how = row.how
	if row.howText then row.howText:Hide() end
	if how and not row.big and words <= one + 1 and not W.OffNote(row) then
		local fs = row.howText or W.Text(label:GetParent(), T.fonts.small, T.hint)
		row.howText = fs
		fs:SetText(how)
		local at = math.ceil(W.Measure(label)) + 12
		if at + W.Measure(fs) <= room then
			fs:ClearAllPoints()
			fs:SetPoint("LEFT", label, "LEFT", at, 0)
			fs:Show()
			row.how = nil
		end
	end
	-- Why it cannot be used, under the words.
	local why = W.PlaceWhy(row, x, room)
	row.how = how
	local tall = words + (why > 0 and why + W.UNDER or 0)
	local body = under and tall + 4 + W.FIELD_H or math.max(tall, control and control:GetHeight() or 0)
	local low = row.compact and 28 or row.parentRow and W.FIELD_H + 4 or row.big and ns.WindowUI.Measures().fold or W.LINE
	if row.big then body = math.max(body, ns.WindowUI.Measures().foldIcon - 2) end
	local h = math.max((row.fill or low) - (row.below or 0), math.ceil(body) + ROW_AIR)
	local top = math.floor((h - (under and tall + 4 + W.FIELD_H or tall)) / 2)
	label:ClearAllPoints()
	label:SetPoint("TOPLEFT", row.frame, "TOPLEFT", x, -top)
	label:SetHeight(math.max(words, 1))
	if why > 0 then
		row.offNote:ClearAllPoints()
		row.offNote:SetPoint("TOPLEFT", row.frame, "TOPLEFT", x, -(top + words + W.UNDER))
	end
	local cy = under and top + tall + 4 + W.FIELD_H / 2 or h / 2
	if control then
		control:ClearAllPoints()
		control:SetPoint("RIGHT", row.frame, "TOPRIGHT", 0, -cy)
		control:SetWidth(fw)
	end
	if row.icon then
		row.icon:ClearAllPoints()
		row.icon:SetPoint("LEFT", row.frame, "TOPLEFT", 0, -(row.big and h / 2 or top + tall / 2))
	end
	row.lined, row.under = not row.parentRow and not row.compact, under
	row.markY, row.controlW, row.controlY = top + one / 2, under and 0 or fw, cy
	row.fieldTop, row.fieldHeight = cy - W.FIELD_H / 2, W.FIELD_H
	return h
end

-- Text with leading and trailing blank lines dropped: AceConfig spaced its
-- notes with "\n", and the window spaces its rows itself. ASCII white space
-- only: %s follows the C library's locale, and under a Western one takes
-- 0xA0, the last byte of "à" and of the Chinese "加".
function W.Trim(s)
	return (tostring(s or ""):gsub("^[ \t\r\n]+", ""):gsub("[ \t\r\n]+$", ""))
end

---------------------------------------------------------------------------
-- reading the model
---------------------------------------------------------------------------

local function Bind() return ns.WindowBind end

function W.Name(row)
	if not row.item.def then return row.item.title or "" end
	-- Under the buff it is about, a row says neither its name nor, having no
	-- spell in its words, its icon again (Layout.lua, `short`).
	local short = row.item.layout and row.item.layout.short
	return short or Bind().Text(row.item, "name") or ""
end

-- A greyed row's label in its one dim colour: a colour of its own in it, the
-- brackets after a spell's name, stood out brighter than the name.
function W.Dimmed(label)
	return (label:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end

-- Asked at the moment of a click as well as on a repaint, since the model
-- can change in between (a fight starting, a list emptied from chat).
function W.Off(row)
	return row.item.def ~= nil and Bind().Disabled(row.item) == true
end

local function Hold(row, on)
	local ctx = row.ctx
	if ctx and ctx.OnHold then ctx.OnHold(on) end
end
W.Hold = Hold

-- Asks the window to lay the page out again, after a row changed height by
-- itself (an error under a box, a name added to a list). The window's
-- ctx.Relayout where there is one; the row on its own otherwise.
function W.Relayout(row)
	while row.parentRow do row = row.parentRow end
	local ctx = row.ctx
	if ctx and ctx.Relayout then
		ctx.Relayout(row)
	elseif row.width then
		row:Layout(row.width)
	end
end

---------------------------------------------------------------------------
-- committing, and the confirm box
---------------------------------------------------------------------------

-- The row whose commit is under way, handed to any confirm it opens, so the
-- box can put that row right once it is answered; and the box asking now.
local pending, asking
local MODAL_WIDTH = 380

function W.Commit(row, ...)
	pending = row
	local ok, msg = Bind().Commit(row.item, ...)
	pending = nil
	return ok, msg
end

-- Whether this row's change is waiting on the confirm box.
function W.Waiting(row)
	return asking ~= nil and asking.row == row
end

function W.Asking()
	return asking
end

-- The row the window placed: a part of the never-offer list repaints the
-- whole list, since adding a name adds a line to it.
local function Outer(row)
	while row.parentRow do row = row.parentRow end
	return row
end

-- Repainted now, unless a confirm will repaint it once answered.
function W.Settle(row)
	if not W.Waiting(row) then Outer(row):Refresh() end
end

function W.Run(row)
	pending = row
	Bind().Run(row.item)
	pending = nil
	W.Settle(row)
end

function W.Apply(row, ...)
	local ok, msg = W.Commit(row, ...)
	W.Settle(row)
	return ok, msg
end

local function Answer(m, yes)
	if m.answered then return end
	m.answered = true
	if asking == m then asking = nil end
	local fn = yes and m.onYes or m.onNo
	local row = m.row
	m.onYes, m.onNo, m.row = nil, nil, nil
	m:Hide()
	if fn then fn() end
	if row then Outer(row):Refresh() end
end

local function AnswerYes(button) Answer(button.modal, true) end
local function AnswerNo(button) Answer(button.modal, false) end
-- The button that changes nothing always reads the same, in the game's word.
local function NoLabel() return CANCEL or NO end

local modals = setmetatable({}, { __mode = "k" })

local function BuildModal(parent)
	local m = CreateFrame("Frame", nil, parent)
	m:SetAllPoints(parent)
	m:SetFrameLevel((parent.GetFrameLevel and parent:GetFrameLevel() or 1) + 50)
	-- Takes the clicks meant for the window under it while it asks.
	m:EnableMouse(true)
	W.Solid(m, "BACKGROUND", -8, T.backdrop):SetAllPoints(m)
	local box = CreateFrame("Frame", nil, m)
	box:SetPoint("CENTER", m, "CENTER", 0, 0)
	W.Lifted(box)
	m.box = box
	m.text = W.Wrapping(W.Text(box, T.fonts.label, T.ink))
	if m.text.SetSpacing then m.text:SetSpacing(2) end
	m.text:SetJustifyH("CENTER")
	m.text:SetPoint("TOP", box, "TOP", 0, -16)
	m.text:SetWidth(MODAL_WIDTH - 36)
	m.yes = W.Button(box, YES, AnswerYes)
	m.no = W.Button(box, NoLabel(), AnswerNo)
	m.yes.modal, m.no.modal = m, m
	m.answered = true
	m:Hide()
	-- Shut with the window (Escape) is a No.
	m:SetScript("OnHide", function(self) ns.Guard("options confirm", Answer, self, false) end)
	return m
end

-- The confirm, over `parent` (the window): text, a button that does it, named
-- for what it does where the layout says (`answers`; YES otherwise), and Cancel.
-- Asking again while one is open answers the first one No.
-- `noLabel`: the way out named, and gold, where the other answer costs something.
function W.Modal(parent, text, onYes, onNo, yesLabel, noLabel)
	parent = parent or UIParent
	if asking then Answer(asking, false) end
	local m = modals[parent]
	if not m then
		m = BuildModal(parent)
		modals[parent] = m
	end
	m.answered, m.onYes, m.onNo, m.row = false, onYes, onNo, pending
	-- What it names, in the window's gold.
	W.SetName(m.text, ((text or ""):gsub("|cffffd100", "|cffecbd78")))
	local width = math.max(90, W.ButtonLabel(m.yes, yesLabel or YES), W.ButtonLabel(m.no, noLabel or NoLabel()))
	m.no.primary = noLabel ~= nil
	W.ButtonLook(m.no)
	m.yes:SetWidth(width)
	m.no:SetWidth(width)
	m.yes:ClearAllPoints()
	m.yes:SetPoint("BOTTOMRIGHT", m.box, "BOTTOM", -6, 14)
	m.no:ClearAllPoints()
	m.no:SetPoint("BOTTOMLEFT", m.box, "BOTTOM", 6, 14)
	m.box:SetSize(MODAL_WIDTH, 16 + math.ceil(W.TextHeight(m.text)) + 16 + T.button + 14)
	asking = m
	m:Show()
	if m.Raise then m:Raise() end
	-- A question blocks clicks on the page, but the box underneath can
	-- still take Enter. Let go once the row knows it is waiting for us.
	local ui = ns.WindowUI
	if ui and parent == ui.frame then ui.ReleaseKeyboard() end
	return m
end

---------------------------------------------------------------------------
-- the window's button
---------------------------------------------------------------------------

-- One of a few to choose between (`b.chosen`): the button's plate, and the chosen one on a dull
-- amber, the colour of a switch that is on. Never the gold, which is for a page's one thing to
-- press.
function W.ChipLook(b)
	local on = b.chosen
	local off = not b:IsEnabled()
	b.plate:Tint(T.white, off and 0.5 or 1)
	TextColour(b.label, off and T.btnOffInk or T.ink)
	b.wash:SetShown(on and not off)
end

function W.ChipWash(b)
	if not b.plate then
		b.plate = W.Plate(b, "Button")
		W.HoverPlate(b)
	end
	b.wash = W.Plate(b, "Pill", "BACKGROUND", 2)
	b.wash:Hide()
end

-- A plate in a thin line and ink words; greyed out, both faint; the one primary action of a
-- page (`b.primary`) is gold with dark words; what destroys (`b.danger`) says so in its words.
-- Held down it is a unit lower and darker.
local PRESSED = { 0.92, 0.92, 0.92 }

local function ButtonLook(b)
	if b.wash then return W.ChipLook(b) end
	local on = b:IsEnabled() and true or false
	-- The shadow under dark words on gold would double them.
	local gold = b.primary and on
	b.label:SetShadowColor(0, 0, 0, gold and 0 or 0.8)
	b.plate:Wear(gold and "Gold" or "Button")
	-- (Over the bright cloth it stays as dark as its words need.)
	b.plate:Tint(b.held and on and PRESSED or T.white, on and 1 or b.onCloth and 0.9 or 0.5)
	TextColour(b.label, gold and T.onGold or not on and T.btnOffInk or b.danger and T.red or T.ink)
end

W.ButtonLook = ButtonLook

local function ButtonHeld(b, on)
	b.held = on
	local x = b.labelX or 0
	b.label:ClearAllPoints()
	b.label:SetPoint("CENTER", b, "CENTER", x, on and b:IsEnabled() and -1 or 0)
	ButtonLook(b)
end

local function ButtonClicked(b, mouse)
	if b.onClick then b.onClick(b, mouse) end
end

-- The label, and the width it needs: the words and 14 either side. Answers
-- the width.
function W.ButtonLabel(b, label, height)
	b.label:SetText(label or "")
	if height then b.height = height end
	local w = math.max(b.minWidth or 60, math.ceil(W.Measure(b.label)) + 28)
	b:SetSize(w, b.height or T.button)
	return w
end

-- A button on a plate, sized to its label. onClick(button, mouseButton) runs inside ns.Guard.
function W.Button(parent, label, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:RegisterForClicks("LeftButtonUp")
	b.plate = W.Plate(b, "Button")
	W.HoverPlate(b)
	b.label = W.Text(b, T.fonts.label, T.ink)
	b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.label:SetJustifyH("CENTER")
	b.label:SetWordWrap(false)
	b.onClick = onClick
	b:SetScript("OnClick", function(self, mouse) ns.Guard("options button", ButtonClicked, self, mouse) end)
	b:SetScript("OnMouseDown", function(self) ns.Guard("options button", ButtonHeld, self, true) end)
	b:SetScript("OnMouseUp", function(self) ns.Guard("options button", ButtonHeld, self, false) end)
	b:SetScript("OnEnable", function(self) ns.Guard("options button", ButtonLook, self) end)
	b:SetScript("OnDisable", function(self) ns.Guard("options button", ButtonLook, self) end)
	W.ButtonLabel(b, label)
	ButtonLook(b)
	return b
end

-- The button that shuts a window: a cross on a square plate.
function W.CloseButton(parent, size, onClick)
	local b = W.Button(parent, "", onClick)
	b.minWidth = size
	b:SetSize(size, size)
	b.cross = W.Glyph(b, "cross", 16, T.onCloth, "OVERLAY")
	b.cross:SetPoint("CENTER", b, "CENTER", 0, 0)
	return b
end

-- One of those windows' ground with its title and an X in the band. Answers the title.
function W.SmallWindow(f, words)
	local band = W.Ground(f, 36)
	local close = W.CloseButton(f, 26, function() f:Hide() end)
	close:SetPoint("RIGHT", band, "RIGHT", -5, 0)
	local title = W.Text(f, T.fonts.large, T.ink)
	title:SetPoint("LEFT", band, "LEFT", 20, 0)
	title:SetPoint("RIGHT", close, "LEFT", -8, 0)
	title:SetWordWrap(false)
	title:SetText(words)
	return title
end

---------------------------------------------------------------------------
-- tooltips
---------------------------------------------------------------------------

-- Why a greyed-out control is greyed out, from the layout's `offNotes` (a
-- string, or a function asked now), or nil: only while the row is greyed. In
-- the layout rather than the definition, which AceConfig holds to its own
-- members. Asked when the row is laid out and when its tooltip opens.
function W.OffNote(row)
	local item = row.item
	if not (row.off and item and item.def and item.path) then return nil end
	local notes = ns.WindowLayout and ns.WindowLayout.offNotes
	local note = notes and notes[item.path]
	if type(note) == "function" then note = note() end
	if type(note) ~= "string" or note == "" then return nil end
	return note
end

-- The delayed tooltip. A control's tooltip comes after about a second of
-- hover and only adds: what the label does not say. It never repeats the
-- label, and stays silent when the page already shows its text (a note on
-- the page, the reason a greyed row gives under itself). The text is the
-- layout's `tips[path]` (a sentence, or a table of when / what / on / off
-- parts) or else the control's desc. Why a control is greyed is drawn under
-- it (PlaceOffNote), never only here.
W.TIP_DELAY = 1
local tipState = { id = 0, shown = false }

-- Lower-case words and numbers only, for comparing two texts.
local function Norm(s)
	s = tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
	s = s:gsub("[%c%p%s]+", " "):gsub("^ ", ""):gsub(" $", "")
	return s:lower()
end

local function Hex(c)
	return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5))
end

-- The texts the page draws as notes beside its rows: the description rows
-- shown, and the reason under this greyed row.
local function PageTexts(row)
	local set = {}
	local ui = ns.WindowUI
	local state = ui and ui.State and ui.State()
	local model = state and ui.Model and ui.Model(state.page)
	for _, sec in ipairs(model and model.sections or {}) do
		for _, e in ipairs(sec.entries) do
			local r = e.row
			if r and r.frame and r.frame:IsShown() then
				if r.kind == "description" and r.text then set[Norm(r.text:GetText())] = true end
			end
		end
	end
	set[Norm(W.OffNote(row))] = true
	set[""] = nil
	return set
end

-- A tip's sentences, the ones that only say the label left out.
local function Sentences(text, label)
	local out = {}
	text = W.Trim(text)
	local pos = 1
	while pos <= #text do
		local s, e = text:find("^.-[%.!%?]%s+", pos)
		local piece = s and text:sub(s, e) or text:sub(pos)
		pos = (s and e or #text) + 1
		piece = W.Trim(piece)
		local n = Norm(piece)
		if n ~= "" and not (label ~= "" and (n == label or (#n <= #label and label:find(n, 1, true)))) then
			out[#out + 1] = piece
		end
	end
	return table.concat(out, " ")
end

-- The paragraphs a control's tooltip carries, or nil when it has nothing to add.
local function TipParagraphs(row)
	local item = row.item
	if not (item and item.def and item.path) then return nil end
	local tips = ns.WindowLayout and ns.WindowLayout.tips
	local entry = tips and tips[item.path]
	local label = Norm(W.Trim(Bind().Text(item, "name")))
	local shown = PageTexts(row)
	local raw = entry
	if type(entry) == "table" then
		raw = table.concat({ entry.when or "", entry.what or "", entry.on or "", entry.off or "" }, " ")
	elseif entry == nil then
		raw = Bind().Text(item, "desc")
	end
	local paras = {}
	if type(raw) ~= "string" or W.Trim(raw) == "" or shown[Norm(raw)] then
		raw = nil
	elseif type(entry) == "table" then
		local label_of = { when = ns.L["When:"], what = ns.L["What:"], on = ns.L["On:"], off = ns.L["Off:"] }
		for _, key in ipairs({ "when", "what", "on", "off" }) do
			local text = entry[key] and Sentences(entry[key], label) or ""
			if text ~= "" then paras[#paras + 1] = Hex(T.hint) .. label_of[key] .. "|r " .. text end
		end
	else
		local text = Sentences(raw, label)
		if text ~= "" then paras[1] = text end
	end
	-- What the box itself has no room to say.
	if row.kind == "keybinding" then
		paras[#paras + 1] = ns.L["Click, then press the key you want. Right-click removes the key, Escape leaves it as it was."]
	end
	-- Its words are in no place on the page.
	if row.bare then table.insert(paras, 1, W.Trim(Bind().Text(item, "name"))) end
	local changed = W.ChangedLine(row) or W.InsideLine(row)
	if changed then table.insert(paras, 1, changed) end
	if #paras == 0 then return nil end
	return paras
end

local function TipShow(owner)
	local row = owner.row
	if not (row and row.item and row.item.def) then return end
	if owner.IsVisible and not owner:IsVisible() then return end
	local paras = TipParagraphs(row)
	if not paras then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	for _, text in ipairs(paras) do GameTooltip:AddLine(text, 1, 1, 1, true) end
	GameTooltip:Show()
	tipState.shown = true
end

-- Put away a tooltip shown, or one still waiting for its second.
function W.HideTip()
	tipState.id = tipState.id + 1
	if tipState.shown then
		tipState.shown = false
		GameTooltip:Hide()
	end
end

local function TipEnter(owner)
	if owner.hover then owner.hover(owner, true) end
	if owner.row.WashOff then
		owner.row.hot = true
		W.WashLook(owner.row)
	end
	W.RowHover(owner.row, true)
	tipState.id = tipState.id + 1
	local id = tipState.id
	C_Timer.After(W.TIP_DELAY, function()
		if tipState.id == id then ns.Guard("options tooltip", TipShow, owner) end
	end)
end

local function TipLeave(owner)
	if owner.hover then owner.hover(owner, false) end
	if owner.row.WashOff then owner.row.WashOff() end
	W.RowHover(owner.row, false)
	W.HideTip()
	GameTooltip:Hide()
end

-- A button greyed out still says why under the mouse: the client runs no
-- OnEnter on a disabled Button unless told to. For every button that carries
-- a tooltip and can be disabled.
function W.TipsWhileOff(frame)
	if frame.SetMotionScriptsWhileDisabled then frame:SetMotionScriptsWhileDisabled(true) end
end

-- The row's tooltip on `frame`; `hover(frame, on)` also runs, for a field
-- that lights its border under the mouse.
function W.Tip(frame, row, hover)
	frame.row, frame.hover = row, hover
	W.TipsWhileOff(frame)
	frame:SetScript("OnEnter", function(self) ns.Guard("options tooltip", TipEnter, self) end)
	frame:SetScript("OnLeave", function(self) ns.Guard("options tooltip", TipLeave, self) end)
	-- A press puts the tooltip away, as a scroll or a page change does.
	if frame.HookScript then frame:HookScript("OnMouseDown", function() W.HideTip() end) end
end

---------------------------------------------------------------------------
-- the row
---------------------------------------------------------------------------

local Row = {}
Row.__index = Row

-- The greyed-out row's reason (W.OffNote) in hint, laid at a width: its height, 0 for none.
-- The caller hangs it.
function W.PlaceWhy(row, _, width)
	local note = W.OffNote(row) or row.how
	local fs = row.offNote
	if not note then
		if fs then fs:Hide() end
		return 0
	end
	if not fs then
		fs = W.Wrapping(W.Text(row.hit or row.frame, T.fonts.small, T.hint))
		row.offNote = fs
	end
	fs:SetWidth(math.max(1, width))
	-- A control it names is in the window's ink, not the game's yellow: a quiet
	-- line under a greyed row, with the name to look for standing out.
	fs:SetText((note:gsub("|cffffd100", "|cfffbf3e5")))
	fs:Show()
	return math.ceil(W.TextHeight(fs))
end

-- The same under a row that is not one line (a button, a list): answers the row's height with it.
local function PlaceOffNote(row, width, h)
	local why = W.PlaceWhy(row, 0, width)
	if why == 0 then return h end
	row.offNote:ClearAllPoints()
	row.offNote:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -(h + 2))
	return h + 2 + why
end

-- The ribbon of a changed setting stands in a gutter of its own, 15 left of the row, level
-- with the words: a kind whose words are not on its first line says how far down they are
-- (row.markY).
local MARK_X, MARK_Y = -12, 9
local function PlaceMark(row)
	if not row.mark then return end
	row.mark:ClearAllPoints()
	row.mark:SetPoint("LEFT", row.frame, "TOPLEFT", MARK_X, -(row.markY or MARK_Y))
end

function Row.Layout(row, width)
	width = math.max(1, math.floor(width or row.width or 1))
	row.markY, row.lined, row.controlY = nil, nil, nil
	local h = math.ceil(KIND[row.kind].Layout(row, width) or 0)
	-- (Laid by W.PlaceLine, its reason stands in it.)
	if not row.controlY then h = PlaceOffNote(row, width, h) end
	PlaceMark(row)
	row.width, row.height = width, h
	row.frame:SetSize(width, math.max(h, 1))
	return h
end

function Row.Refresh(row)
	row.off = W.Off(row)
	KIND[row.kind].Refresh(row)
end

function Row.NaturalWidth(row)
	local fn = KIND[row.kind].Natural
	return math.ceil(fn and fn(row) or 0)
end

-- What a row that is no settings row (picture cards) grows to where the page has room; nil for
-- one that does not grow.
function Row.Most(row)
	local fn = KIND[row.kind].Most
	return fn and fn(row) or nil
end

-- As `Most`, for one that is a settings row and may grow past the usual (a row with an icon).
function Row.Grown(row)
	local fn = KIND[row.kind].Grown
	return fn and fn(row) or nil
end

function Row.Focus(row)
	local fn = KIND[row.kind].Focus
	if fn then fn(row) end
end

-- A gold wash over the row, fading out over 0.6 s: where search landed.
local FLASH_SECONDS = 0.6

local function FlashStep(frame, elapsed)
	local row = frame.row
	row.flashLeft = row.flashLeft - (tonumber(elapsed) or 0)
	if row.flashLeft <= 0 then
		row.flash:Hide()
		frame:SetScript("OnUpdate", nil)
		return
	end
	row.flash:SetAlpha(row.flashLeft / FLASH_SECONDS)
end

local function FlashUpdate(frame, elapsed)
	ns.Guard("options flash", FlashStep, frame, elapsed)
end

-- Of a row that draws several controls (a composite), the part that is this one's (its
-- kind's `Part`): its frame, and how far down the row it is. Nil for any other row.
function Row.PartOf(row, path)
	local fn = KIND[row.kind].Part
	if fn and path then return fn(row, path) end
end

function Row.Flash(row, path)
	if not row.flash then row.flash = W.Solid(row.frame, "BACKGROUND", -8, T.flash) end
	local part = row:PartOf(path)
	row.flash:SetDrawLayer(part and "OVERLAY" or "BACKGROUND", part and 7 or -8)
	row.flash:ClearAllPoints()
	row.flash:SetPoint("TOPLEFT", part or row.frame, "TOPLEFT", part and 0 or -4, part and 0 or 3)
	row.flash:SetPoint("BOTTOMRIGHT", part or row.frame, "BOTTOMRIGHT", part and 0 or 4, part and 0 or -3)
	row.flashLeft = FLASH_SECONDS
	row.flash:SetAlpha(1)
	row.flash:Show()
	row.frame:SetScript("OnUpdate", FlashUpdate)
end

---------------------------------------------------------------------------
-- the ribbon before a changed setting, and its Reset
---------------------------------------------------------------------------

-- What a default reads like in the mark's tooltip: the words the control
-- itself shows.
local function ShownDefault(row, want)
	local def = row.item.def
	if def.type == "toggle" then return want == true and ns.L["On"] or ns.L["Off"] end
	if def.type == "select" then
		for _, pair in ipairs(Bind().Values(row.item) or {}) do
			if pair[1] == want and type(pair[2]) == "string" then return pair[2] end
		end
		return tostring(want)
	end
	if def.type == "range" then
		if row.show then return tostring(row.show(row, want)) end
		return tostring(want)
	end
	if def.type == "color" and type(want) == "table" then
		local function byte(v) return math.floor((tonumber(v) or 0) * 255 + 0.5) end
		return ("|T%s:12:12:0:0:8:8:0:8:0:8:%d:%d:%d|t"):format(WHITE, byte(want[1]), byte(want[2]), byte(want[3]))
	end
	return tostring(want)
end

-- "You changed this. It was on.", in the control's own words; a setting with no one value to
-- go back to says the first half. Nil where nothing was changed.
local function ChangedLine(row)
	if not (row.mark and row.mark:IsShown()) then return nil end
	local want = ns.WindowUI.DefaultOf(row.item.path, row.item)
	if want == nil then return ns.L["You changed this."] end
	local said = ShownDefault(row, want)
	if row.item.def.type == "toggle" then said = want == true and ns.L["on"] or ns.L["off"] end
	return ns.L["You changed this. It was %s."]:format(said)
end
W.ChangedLine = ChangedLine

-- Of a switch whose own choices are folded into it (`opens`), how many of them were changed.
function W.InsideLine(row)
	return (row.inside or 0) > 0 and ns.L["%d changed in here."]:format(row.inside) or nil
end

-- The row's own setter puts the default back, so its hooks and any confirm
-- run as they do for a hand on the control; then the window repaints.
local function PutBack(row)
	local want = ns.WindowUI.DefaultOf(row.item.path, row.item)
	if want == nil or W.Off(row) then return end
	W.DiscardEdit(row)
	if type(want) == "table" then
		W.Commit(row, want[1], want[2], want[3], want[4] == nil and 1 or want[4])
	else
		W.Commit(row, want)
	end
	if ns.RefreshOptionsDisplay then ns.RefreshOptionsDisplay() end
end
W.PutBack = PutBack

-- Reset, in gold before the control, while the pointer is on a changed row. On a plate of its
-- own, since a long name runs under it.
local function ResetLink(row)
	local b = row.reset
	if b then return b end
	b = CreateFrame("Button", nil, row.frame)
	b:SetFrameLevel(row.frame:GetFrameLevel() + 6)
	b.ground = W.Plate(b, "Field")
	b.text = W.Text(b, T.fonts.small, T.gold)
	b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.text:SetText(ns.L["Reset"])
	b:SetSize(math.ceil(W.Measure(b.text)) + 16, 24)
	b:SetScript("OnClick", function() ns.Guard("options reset", PutBack, row) end)
	b:SetScript("OnEnter", function(self) TextColour(self.text, T.ink) end)
	b:SetScript("OnLeave", function(self)
		TextColour(self.text, T.gold)
		ns.Guard("options reset", W.RowHover, row, false)
	end)
	b.padSkip = true
	b:Hide()
	row.reset = b
	return b
end

-- The pointer on a row, on its words or its control: a changed one offers its Reset. Asked
-- again as the pointer leaves a part of it for another.
function W.RowHover(row, on)
	while row.parentRow and not row.ruled do row = row.parentRow end
	-- A part of a row of several has its ribbon alone, which puts it back at a click.
	if row.single then return end
	local own = row.reset
	if not on and own and (row.frame:IsMouseOver() or own:IsMouseOver()) then return end
	on = on and row.mark ~= nil and row.mark:IsShown() and not W.Off(row)
		and ns.WindowUI.DefaultOf(row.item.path, row.item) ~= nil
	if on then
		local b = ResetLink(row)
		b:ClearAllPoints()
		b:SetPoint("RIGHT", row.frame, "TOPRIGHT", -((row.controlW or 32) + 8), -(row.markY or MARK_Y))
		b:Show()
	elseif own then
		own:Hide()
	end
end

local function MarkEnter(self)
	local row = self.row
	W.RowHover(row, true)
	local line = row.inside and W.InsideLine(row) or ChangedLine(row)
	if not line then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine(line, 1, 1, 1, true)
	GameTooltip:Show()
end

-- Built the first time a row is changed, a button in the gutter at the row's left (PlaceMark):
-- the banner in small, 9 by 18.
function W.ChangedMark(row)
	if row.mark then return row.mark end
	local b = CreateFrame("Button", nil, row.frame)
	b:SetSize(9, 18)
	b:SetHitRectInsets(-3, -3, -4, -4)
	b.row = row
	-- (A gamepad reaches it by a button of its own: WindowPad.lua.)
	b.padSkip = true
	b.ribbon = W.Picture(b, "ARTWORK", 1, "Ribbon")
	b.ribbon:SetAllPoints(b)
	b:SetScript("OnClick", function(self) ns.Guard("options changed mark", PutBack, self.row) end)
	b:SetScript("OnEnter", function(self) ns.Guard("options changed mark", MarkEnter, self) end)
	b:SetScript("OnLeave", function(self)
		GameTooltip:Hide()
		ns.Guard("options changed mark", W.RowHover, self.row, false)
	end)
	b:Hide()
	row.mark = b
	PlaceMark(row)
	return b
end

-- Shown while the setting differs from its default, the row is not greyed out
-- and it stands alone: a part of a composite is not marked. What it shows by is what the
-- foot of the window counts by (UI.CountsChanged).
function W.PaintChanged(row, path)
	local show = false
	if (not row.parentRow or row.ruled) and not W.Off(row) then
		show = ns.WindowUI.CountsChanged(path, row.item)
		-- Or something folded into it was.
		show = show or (row.inside or 0) > 0
	end
	if show then
		local mark = W.ChangedMark(row)
		-- One that comes while the row is looked at comes from clear.
		if row.marked == false and not mark:IsShown() then W.FadeIn(mark, 0.15) end
		mark:Show()
	elseif row.mark then
		row.mark:Hide()
		if row.reset then row.reset:Hide() end
	end
	row.marked = show
end

-- The same before each changed part of a row that draws several (a card, a tile): beside the
-- part where the row says which it is, down its own edge where it does not.
function W.PaintParts(row, items)
	row.marks = row.marks or {}
	-- One that is a row itself (`inner`, by path) has its own.
	if row.inner then
		local rest = {}
		for _, item in ipairs(items) do if not row.inner[item.path] then rest[#rest + 1] = item end end
		for path, own in pairs(row.inner) do W.PaintChanged(own, path) end
		items = rest
	end
	for i, item in ipairs(items) do
		local part = row.marks[i]
		if not part then
			part = setmetatable({ frame = CreateFrame("Frame", nil, row.frame), kind = row.kind, ctx = row.ctx, single = true }, Row)
			row.marks[i] = part
		end
		part.item = item
		local mark = W.ChangedMark(part)
		mark:SetParent(row.frame)
		mark:SetFrameLevel(row.frame:GetFrameLevel() + 5)
		local own = row:PartOf(item.path)
		mark:ClearAllPoints()
		-- (Two of one part, one under the other.)
		local over = 0
		for k = 1, i - 1 do if own and row:PartOf(items[k].path) == own then over = over + 1 end end
		mark:SetPoint("TOPLEFT", own or row.frame, "TOPLEFT", -13, own and -4 - over * 16 or -(4 + (i - 1) * 22))
		mark:Show()
	end
	for i = #items + 1, #row.marks do row.marks[i].mark:Hide() end
end

-- One row for `item`, of `kind` -- the model type, or the layout's widget
-- ("number") or composite ("never"). Built, then read from the model once;
-- the window calls Layout before showing it.
function W.Build(kind, parent, item)
	local k = KIND[kind]
	if not k then error("no widget of kind " .. tostring(kind), 2) end
	item = item or {}
	local frame = CreateFrame("Frame", nil, parent)
	local row = setmetatable({ frame = frame, kind = kind, item = item, ctx = item.ctx or {} }, Row)
	-- The two only some kinds have: asked for by being there.
	row.Cells, row.Lead = k.Cells, k.Lead
	frame.row = row
	k.Build(row)
	row:Refresh()
	return row
end

---------------------------------------------------------------------------
-- the plain kinds
---------------------------------------------------------------------------

-- description: wrapping text, colour codes kept. fontSize "medium" is
-- GameFontHighlight, anything else GameFontHighlightSmall; a page's lead is a
-- size up from that (two points, or as many as the layout's `lead` says). The layout's `hint` draws it grey rather than in the
-- label colour (a colour code in the text still wins). `warn`: the game's own warning sign before
-- it. No line of it is longer than can be read back (W.NOTE_W, about 65 letters).
W.NOTE_W = 470
local WARN_SIGN, WARN_X = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew", 30

local function NoteFont(row)
	local def = row.item.def or {}
	local size = def.fontSize
	if type(size) == "function" then size = size(row.item.info) end
	local font = size == "medium" and T.fonts.label or T.fonts.small
	local layout = row.item.layout or {}
	-- `lead`: two points up, or the number of points it gives (a title).
	local up = layout.lead == true and 2 or tonumber(layout.lead) or 0
	local key = font .. (up > 0 and ("+" .. up) or "") .. (layout.hint and "~" or "")
	if row.fontKey == key then return end
	row.fontKey = key
	W.SetFont(row.text, font)
	if up > 0 then
		local path, px, flags = row.text:GetFont()
		if path then row.text:SetFont(path, (px or 12) + up, flags or "") end
	end
	TextColour(row.text, layout.hint and T.hint or ((up > 0 or layout.warn) and T.ink or T.inkSoft))
end

KIND.description = {
	Build = function(row)
		local fs = W.Wrapping(W.Text(row.frame, T.fonts.small, T.ink))
		if fs.SetSpacing then fs:SetSpacing(2) end
		row.text = fs
		if (row.item.layout or {}).warn then
			row.sign = row.frame:CreateTexture(nil, "ARTWORK")
			row.sign:SetTexture(WARN_SIGN)
			row.sign:SetSize(20, 20)
			row.sign:SetPoint("LEFT", row.frame, "LEFT", 0, 0)
		end
	end,
	Refresh = function(row)
		NoteFont(row)
		-- A note may name somebody: who the prompt is on right now.
		W.SetName(row.text, W.Trim(W.Name(row)))
	end,
	Layout = function(row, width)
		local x = row.sign and WARN_X or 0
		row.text:SetWidth(math.max(1, math.min(W.NOTE_W, width - x)))
		row.text:ClearAllPoints()
		row.text:SetPoint("LEFT", row.frame, "LEFT", x, 0)
		return math.max(row.sign and 20 or 0, math.ceil(W.TextHeight(row.text)))
	end,
	Natural = function(row) return W.Measure(row.text) + (row.sign and WARN_X or 0) end,
}

-- header: a heading, its words in the display face and a hairline beside them to the end of
-- the column. The window's own section titles pass { title = text } instead of a
-- model header.
function W.HeadRule(parent)
	local t = W.Solid(parent, "ARTWORK")
	W.Gradient(t, "HORIZONTAL", T.headRule, T.headRuleEnd)
	t:SetHeight(1)
	return t
end

KIND.header = {
	Build = function(row)
		local fs = W.Text(row.frame, T.fonts.large, T.heading)
		fs:SetWordWrap(false)
		row.text = fs
		row.rule = W.HeadRule(row.frame)
	end,
	Refresh = function(row)
		row.text:SetText(W.Trim(W.Name(row)))
	end,
	Layout = function(row, width)
		local fs = row.text
		fs:ClearAllPoints()
		fs:SetPoint("LEFT", row.frame, "TOPLEFT", 0, -17)
		local wide = math.min(width, math.ceil(W.Measure(fs)) + 1)
		fs:SetWidth(wide)
		row.rule:ClearAllPoints()
		row.rule:SetPoint("LEFT", row.frame, "TOPLEFT", wide + 14, -20)
		row.rule:SetPoint("RIGHT", row.frame, "TOPRIGHT", 0, -20)
		row.rule:SetShown(wide + 40 < width)
		return 34
	end,
	Natural = function(row) return W.Measure(row.text) + 40 end,
}

-- execute: a button sized to its label, which may change (Show my settings as
-- text / Hide the text), through the definition's confirm.
local function ExecuteClicked(b)
	local row = b.row
	if W.Off(row) then return end
	W.Run(row)
end

KIND.execute = {
	Build = function(row)
		local b = W.Button(row.frame, "", ExecuteClicked)
		-- The page's one primary action, gold with dark words.
		if (row.item.layout or {}).primary then
			b.primary = true
			ButtonLook(b)
		end
		b.danger = (row.item.layout or {}).danger
		ButtonLook(b)
		b:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, 0)
		W.Tip(b, row)
		row.button = b
	end,
	Refresh = function(row)
		W.ButtonLabel(row.button, W.Trim(W.Name(row)))
		row.button:SetEnabled(not row.off)
	end,
	Layout = function(row, width)
		local w = W.ButtonLabel(row.button, row.button.label:GetText())
		if w > width then row.button:SetWidth(width) end
		row.fieldTop, row.fieldHeight = 0, T.button
		return T.button
	end,
	Natural = function(row) return row.button:GetWidth() end,
}

-- toggle: a labelled switch (DESIGN.md): the words at the left, and at the
-- right the track, 32 by 18 with a round knob that sits left when off and right when on, dull
-- amber when on and with no On or Off beside it; the whole
-- row, the words and the track, is one click target. A named spell wears
-- its icon before the words.
local SWITCH_W = 22
local SW_W, SW_H, SW_KNOB = 32, 18, 13
W.SWITCH_W, W.SWITCH_H = SW_W, SW_H
-- A white disc with a smooth edge: the knob, and cut in three for a pill, so
-- the ends and the bar between share one edge. It ships at 16, 32 and 64
-- pixels (Textures/Menu/Disc16, Disc32, Disc) and is drawn from the smallest
-- one at least as large as it is on screen: the client shrinks a texture
-- without smoothing it, so a disc drawn from one much larger has a rough edge.
local DISC = "Interface\\AddOns\\Manners\\Textures\\Menu\\Disc"
W.DISC = DISC
-- The disc fills its square but for a 32nd on each side; half of that is kept
-- for its soft edge.
local DISC_IN = 1 / 64

local function DiscFile(region, size)
	local scale = region.GetEffectiveScale and region:GetEffectiveScale()
	local _, high = nil, nil
	if type(GetPhysicalScreenSize) == "function" then _, high = GetPhysicalScreenSize() end
	if type(scale) ~= "number" or type(high) ~= "number" or high <= 0 then return DISC .. "32" end
	local px = size * scale * high / 768
	if px <= 16 then return DISC .. "16" end
	if px <= 32 then return DISC .. "32" end
	return DISC
end

-- `tex` as the disc (or the part of it between `from` and `to` across, 0 to
-- 1), from the file its size on screen asks for.
function W.SetDisc(tex, size, from, to)
	tex:SetTexture(DiscFile(tex, size))
	local span = 1 - 2 * DISC_IN
	tex:SetTexCoord(DISC_IN + (from or 0) * span, DISC_IN + (to or 1) * span, DISC_IN, 1 - DISC_IN)
end

-- The track and its knob. Its picture has both states side by side, each in a square of 32
-- units, so the track's textures stand 7 over and under the switch.
function W.Switch(parent)
	local box = CreateFrame("Frame", nil, parent)
	box:SetSize(SW_W, SW_H)
	local track = CreateFrame("Frame", nil, box)
	track:SetSize(SW_W, SW_H)
	track:SetPoint("RIGHT", box, "RIGHT", 0, 0)
	track.box = box
	box.track = track
	local function Face(sub, left)
		local t = W.Picture(track, "BACKGROUND", sub, "Switch")
		t:SetTexCoord(left, left + 0.5, 0, 1)
		t:SetSize(32, 32)
		t:SetPoint("CENTER", track, "CENTER", 0, 0)
		return t
	end
	box.offFace, box.onFace = Face(1, 0.5), Face(2, 0)
	box.knob = W.Picture(track, "ARTWORK", 3, "Knob")
	box.knob:SetSize(SW_KNOB, SW_KNOB)
	box.isOn = false
	return box
end

-- The switch part of the way from off (0) to on (1): the knob along the track from the side
-- its value has it on, and the one face over the other. A click slides it there (Slide); a
-- paint puts it there.
local SW_TRAVEL, SW_SLIDE = SW_W - SW_KNOB - 6, 0.15

local function SwitchAt(box, p)
	box.onFace:SetAlpha(p)
	box.knob:SetAlpha(0.55 + 0.45 * p)
	box.knob:ClearAllPoints()
	if box.isOn then
		box.knob:SetPoint("RIGHT", box.track, "RIGHT", -3 - (1 - p) * SW_TRAVEL, 0)
	else
		box.knob:SetPoint("LEFT", box.track, "LEFT", 3 + p * SW_TRAVEL, 0)
	end
	box.p = p
end

local function Slide(track, elapsed)
	local box = track.box
	box.slid = (box.slid or 0) + (tonumber(elapsed) or 0) / SW_SLIDE
	local goal = box.isOn and 1 or 0
	if box.slid >= 1 then
		box.sliding = nil
		track:SetScript("OnUpdate", nil)
		SwitchAt(box, goal)
		return
	end
	-- Fast at first and easing in to rest.
	local eased = 1 - (1 - box.slid) ^ 3
	SwitchAt(box, box.from + (goal - box.from) * eased)
end

-- on: the knob to the right on amber; off: to the left on the dark. `off` (the row is greyed)
-- dims all of it. A switch on screen whose value has changed since its last paint slides to it.
function W.SwitchLook(box, on, off)
	on = on and true or false
	local was, painted = box.isOn, box.painted
	box.isOn = on
	box.painted = true
	box.track:SetAlpha(off and 0.5 or 1)
	-- A paint in the middle of a slide to this value leaves the slide be.
	if box.sliding and was == on then return end
	local from = box.p or (was and 1 or 0)
	SwitchAt(box, on and 1 or 0)
	if painted and was ~= on and box.track:IsVisible() and not W.Calm() then
		box.from, box.slid, box.sliding = from, 0, true
		box.track:SetScript("OnUpdate", Slide)
	else
		box.sliding = nil
		box.track:SetScript("OnUpdate", nil)
	end
end

-- A check box, for a named membership in a list (a multi-select): a small dark plate, amber
-- with a tick when it is in.
local CHECK_SIZE = 18

function W.CheckBox(parent)
	local box = CreateFrame("Frame", nil, parent)
	box:SetSize(SWITCH_W, CHECK_SIZE)
	local at = CreateFrame("Frame", nil, box)
	at:SetSize(CHECK_SIZE, CHECK_SIZE)
	at:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
	box.off, box.on = W.Slice(at, "BACKGROUND", 1, "Field", 5), W.Slice(at, "BACKGROUND", 2, "Pill", 5)
	box.tick = W.Glyph(at, "tick", 16, T.ink, "ARTWORK", 3)
	box.tick:SetPoint("CENTER", at, "CENTER", 0, 0)
	box.isOn = false
	return box
end

-- `off` (the row is greyed) dims all of it.
function W.CheckLook(box, on, off)
	on = on and true or false
	box.isOn = on
	box.on:SetShown(on)
	box.tick:SetShown(on)
	box:SetAlpha(off and 0.4 or 1)
end

-- A switch that names a spell wears the spell's icon between the box and the
-- words: the def's `image` (`icon` on a dropdown, whose def takes no image), a
-- texture path or file id, or a function giving one; else the icon of a spell of
-- yours the words name (W.SpellIcon).
local ICON_SIZE, ICON_GAP = 22, 9

-- The names of your class's spells Manners knows (its buffs for others, your
-- own buffs, the combat actions), each to its icon: made again after the
-- capabilities are probed again, not at each repaint.
local spellNames, spellNamesBy = nil, nil
local function SpellNames()
	local caps = ns.caps
	if spellNames then return spellNames, spellNamesBy end
	local names, order = {}, {}
	local texture = C_Spell and C_Spell.GetSpellTexture
	local function Add(id, name)
		if type(name) ~= "string" or #name < 4 or names[name] then return end
		local icon = type(texture) == "function" and ns.plain(ns.safecall(texture, id)) or nil
		if type(icon) == "number" or (type(icon) == "string" and icon ~= "") then
			names[name] = icon
			order[#order + 1] = name
		end
	end
	local class = ns.PlayerClass and ns.PlayerClass()
	if class then
		for _, buff in ipairs((ns.GetClassBuffs and ns.GetClassBuffs(class)) or {}) do
			local id = buff.ranks and buff.ranks[1]
			if id then Add(id, ns.SpellNameFor(id)) end
		end
		for _, family in ipairs((ns.OWN_BUFFS and ns.OWN_BUFFS[class]) or {}) do
			for _, spell in ipairs(family.spells or {}) do
				local id = spell.ranks and spell.ranks[1]
				if id and not spell.item then Add(id, ns.SpellNameFor(id)) end
			end
		end
	end
	local moments = caps and caps.moments
	for _, entry in ipairs(moments and moments.list or {}) do
		if entry.id then Add(entry.id, entry.name or ns.SpellNameFor(entry.id)) end
	end
	-- The longest first, so "Greater Blessing of Kings" wins over "Blessing of Kings".
	table.sort(order, function(a, b) return #a > #b end)
	spellNames, spellNamesBy = names, order
	return names, order
end
do
	local probe = ns.ProbeCapabilities
	if type(probe) == "function" then
		function ns.ProbeCapabilities(...)
			spellNames, spellNamesBy = nil, nil
			return probe(...)
		end
	end
end

-- The icon of the first (longest) spell of yours `text` names, or nil.
function W.SpellIcon(text)
	if type(text) ~= "string" or text == "" then return nil end
	local names, order = SpellNames()
	for _, name in ipairs(order) do
		if text:find(name, 1, true) then return names[name] end
	end
	return nil
end

-- `text` with the icon of the spell it names in front, inline, for words drawn
-- in a single string (a dropdown's label and its choice).
function W.WithIcon(text)
	local icon = W.SpellIcon(text)
	if not icon then return text end
	return ("|T%s:16:16:0:0:64:64:5:59:5:59|t %s"):format(tostring(icon), text)
end

function W.Image(row)
	local def = row.item.def
	local value = def and (def.image or def.icon)
	if def and value == nil then return W.SpellIcon(W.Name(row)) end
	if type(value) == "function" then value = value(row.item.info) end
	if type(value) == "number" or (type(value) == "string" and value ~= "") then return value end
	return nil
end

-- The icon at the left of a switch or a choice, and what it leaves the words:
-- where they start, 0 with none.
function W.RowIcon(parent)
	local icon = parent:CreateTexture(nil, "ARTWORK")
	icon:SetSize(ICON_SIZE, ICON_SIZE)
	icon:SetPoint("LEFT", parent, "LEFT", 0, 0)
	W.Framed(icon)
	icon:Hide()
	return icon
end

-- One of a list with icons (DESIGN.md; the layout's `big`): the icon as large as a fold's, in a
-- dark line, and under the name a second line (`says`: words, or a function giving them). `icon`:
-- one of its own. Switched off, the icon is without colour.
local function BigIcon(row, layout)
	local image = layout.icon
	if type(image) == "function" then image = image() end
	image = image or W.Image(row)
	local says = layout.says
	if type(says) == "function" then says = says() end
	row.big, row.how = true, says
	local size = ns.WindowUI.Measures().foldIcon
	row.icon:SetShown(image ~= nil)
	if not image then return 0 end
	local value = Bind().Value(row.item)
	local on = value ~= false and value ~= "off" and not row.off
	row.icon:SetSize(size, size)
	row.icon:SetTexture(image)
	row.icon:SetDesaturated(not on)
	row.icon:SetAlpha(on and 1 or 0.55)
	return size + 12
end

-- How high a row of such a list grows; nil for any other.
function W.BigMost(row) return row.big and ns.WindowUI.Measures().foldMost or nil end

function W.ShowIcon(row)
	local layout = row.item.layout or {}
	if layout.big then return BigIcon(row, layout) end
	local image = W.Image(row)
	if image then
		row.icon:SetTexture(image)
		row.icon:SetDesaturated(row.off and true or false)
		row.icon:SetAlpha(row.off and 0.55 or 1)
	end
	row.icon:SetShown(image ~= nil)
	return image and ICON_SIZE + ICON_GAP or 0
end

local function ToggleClicked(hit)
	local row = hit.row
	if W.Off(row) then return end
	W.Apply(row, not (Bind().Value(row.item) == true))
end

-- A row that is one target all across: a faint wash under the pointer says so.
function W.WashLook(row)
	row.wash:SetShown(row.hot == true and not row.off and not row.compact and not row.bare)
end

function W.RowWash(row, hit)
	row.wash = W.Solid(hit, "BACKGROUND", nil, T.rowHover)
	row.wash:SetAllPoints(hit)
	row.wash:Hide()
	hit:HookScript("OnEnter", function()
		row.hot = true
		W.WashLook(row)
	end)
	hit:HookScript("OnLeave", function()
		row.hot = false
		W.WashLook(row)
	end)
end

-- A row whose control is not all of it (a dropdown, a slider, a box): the pointer anywhere on
-- it washes it and brings its tooltip, on its words as on its control.
function W.RowTarget(row)
	local f = row.frame
	f:EnableMouse(true)
	W.Tip(f, row)
	W.RowWash(row, f)
	-- Onto the control and off it again, the pointer is still on the row.
	row.WashOff = function()
		row.hot = f:IsMouseOver() == true
		W.WashLook(row)
	end
end

-- A row that sits among other things (the head's master switch, the rail's simple view) is
-- compact: no hairline, and 28 high. One that stands in a heading (`bare`) is its switch alone:
-- the heading says what it is.
-- With choices of its own folded into it (the layout's `opens`), a caret after the switch opens
-- them under it; `opens = false`: none, but room for one, so the switches of a list line up.
-- `leads`: a function; the sign leads to where the rest of it is set.
local CARET = 28

local function Caret(row)
	local b = CreateFrame("Button", nil, row.frame)
	b:SetFrameLevel(row.frame:GetFrameLevel() + 4)
	b:SetSize(CARET, 32)
	b:RegisterForClicks("LeftButtonUp")
	b.sign = W.Glyph(b, "caret", 18)
	b.sign:SetPoint("RIGHT", b, "RIGHT", 0, 0)
	b:SetScript("OnClick", function()
		ns.Guard("options fold", function()
			local leads = (row.item.layout or {}).leads
			if leads then return leads() end
			local open, key = ns.WindowUI.State().open, W.SubKey(row.item.path)
			open[key] = not open[key] or nil
			ns.WindowUI.Refresh()
		end)
	end)
	b:SetScript("OnEnter", function() b.sign:SetVertexColor(T.ink[1], T.ink[2], T.ink[3]) end)
	b:SetScript("OnLeave", function() b.sign:SetVertexColor(T.gold[1], T.gold[2], T.gold[3]) end)
	row.caret = b
	return b
end

KIND.toggle = {
	Build = function(row)
		local hit = CreateFrame("Button", nil, row.frame)
		hit:RegisterForClicks("LeftButtonUp")
		hit:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, 0)
		row.box = W.Switch(hit)
		row.box:SetPoint("RIGHT", hit, "RIGHT", 0, 0)
		row.icon = W.RowIcon(hit)
		local fs = W.Wrapping(W.Text(hit, T.fonts.label, T.ink))
		row.label = fs
		row.textX = 0
		row.bare = (row.item.layout or {}).head == true
		fs:SetShown(not row.bare)
		hit:SetScript("OnClick", function(self) ns.Guard("options toggle", ToggleClicked, self) end)
		-- The tooltip first: its SetScript would put away a hook made before it.
		W.Tip(hit, row)
		W.RowWash(row, hit)
		row.hit = hit
	end,
	Refresh = function(row)
		local name = W.Trim(W.Name(row))
		row.label:SetText(row.off and W.Dimmed(name) or name)
		TextColour(row.label, row.off and T.dim or T.ink)
		row.textX = W.ShowIcon(row)
		local state = (row.item.layout or {}).state
		if not row.big then row.how = state and state() or nil end
		local opens, leads = (row.item.layout or {}).opens, (row.item.layout or {}).leads
		row.inside, row.right = nil, (opens ~= nil or leads) and CARET or 0
		if leads and not row.caret then W.SetGlyph(Caret(row).sign, "right") end
		if opens then
			local n, changed = ns.WindowUI.SubRows(row.item.path)
			local open = ns.WindowUI.State().open[W.SubKey(row.item.path)] == true
			row.inside = not open and changed or nil
			local b = row.caret or Caret(row)
			b:SetShown(n > 0)
			if open then b.sign:SetTexCoord(0, 1 / 8, 1, 0) else W.SetGlyph(b.sign, "caret") end
		end
		W.WashLook(row)
		-- Held off by another setting it does nothing, whatever is saved: drawn off. What only
		-- waits for the end of a fight, or for its spell to be learned, is drawn as it is set.
		local held = row.off and not InCombatLockdown() and W.OffNote(row) ~= nil
		W.SwitchLook(row.box, Bind().Value(row.item) == true and not held, row.off)
		row.hit:SetEnabled(not row.off)
	end,
	Layout = function(row, width)
		local h
		if row.bare then
			h = row.fill or SW_H + 8
			row.markY, row.controlW, row.controlY = h / 2, SW_W, h / 2
			row.fieldTop, row.fieldHeight = (h - SW_H) / 2, SW_H
			-- (Only the switch takes the pointer: the words beside it are the heading's.)
			row.hit:ClearAllPoints()
			row.hit:SetPoint("TOPRIGHT", row.frame, "TOPRIGHT", 0, 0)
			row.hit:SetSize(SW_W, h)
			return h
		else
			local right = row.right or 0
			h = W.PlaceLine(row, width, SW_W + right, nil, true)
			row.fieldTop, row.fieldHeight = row.controlY - SW_H / 2, SW_H
			row.box:ClearAllPoints()
			row.box:SetPoint("RIGHT", row.hit, "RIGHT", -right, 0)
			if row.caret then
				row.caret:ClearAllPoints()
				row.caret:SetPoint("RIGHT", row.frame, "TOPRIGHT", 0, -row.controlY)
			end
		end
		row.hit:SetSize(width, h)
		return h
	end,
	Natural = function(row) return (row.textX or 0) + W.Measure(row.label) + SW_W + 20 end,
	Grown = W.BigMost,
}

---------------------------------------------------------------------------
-- submenu: a row that opens a nested list
---------------------------------------------------------------------------

-- A long run of switches under one master folds into a row of its own: its
-- title, "3 of 5 on" at the right (or "Waiting for the switch above" while the
-- master is off) and a caret. Open, All on and All off sit under it, and the
-- layout's rows that name it (`submenu = <this row's path>`) follow it, drawn
-- only while it is open. The layout gives the row `members` (the paths it
-- counts and sets) and `master` (the switch they wait for).
local SUB_BTN_H = T.button

-- The state key a submenu's open flag is kept under, with the folds'.
function W.SubKey(path) return "sub:" .. tostring(path) end

local function SubOpen(row)
	local ui = ns.WindowUI
	return ui ~= nil and ui.State().open[W.SubKey(row.item.path)] == true
end

local function SubItems(row)
	if not row.members then
		row.members = {}
		for _, path in ipairs((row.item.layout or {}).members or {}) do
			local item = Bind().Item(path, {}, row.ctx)
			if item then row.members[#row.members + 1] = item end
		end
	end
	return row.members
end

-- Whether the switch the members wait for is on now, itself waiting for none.
local function SubLive(row)
	local path = (row.item.layout or {}).master
	if not path then return true end
	row.masterItem = row.masterItem or Bind().Item(path, {}, row.ctx)
	local item = row.masterItem
	return item ~= nil and Bind().Value(item) == true and not Bind().Disabled(item)
end

-- How many of the members drawn are on, and how many are drawn.
local function SubCount(row)
	local on, total = 0, 0
	for _, item in ipairs(SubItems(row)) do
		if not Bind().Hidden(item) then
			total = total + 1
			if Bind().Value(item) == true then on = on + 1 end
		end
	end
	return on, total
end

local function SubAll(row, value)
	if not SubLive(row) then return end
	for _, item in ipairs(SubItems(row)) do
		if not Bind().Hidden(item) and not Bind().Disabled(item) and (Bind().Value(item) == true) ~= value then
			Bind().Commit(item, value)
		end
	end
	if row.ctx.Repaint then row.ctx.Repaint() end
end

local function SubClicked(row)
	local ui = ns.WindowUI
	if not ui then return end
	local open = ui.State().open
	local key = W.SubKey(row.item.path)
	open[key] = not open[key] or nil
	if row.ctx.Repaint then row.ctx.Repaint() end
end

KIND.submenu = {
	Build = function(row)
		local hit = CreateFrame("Button", nil, row.frame)
		hit:RegisterForClicks("LeftButtonUp")
		hit:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, 0)
		local rule = W.Solid(hit, "BORDER", 1, T.rule)
		rule:SetPoint("BOTTOMLEFT", hit, "BOTTOMLEFT", 0, 0)
		rule:SetPoint("BOTTOMRIGHT", hit, "BOTTOMRIGHT", 0, 0)
		rule:SetHeight(1)
		W.Solid(hit, "HIGHLIGHT", nil, T.hover):SetAllPoints(hit)
		row.label = W.Text(hit, T.fonts.label, T.ink)
		row.label:SetPoint("LEFT", hit, "LEFT", 0, 0)
		row.label:SetWordWrap(false)
		row.summary = W.Text(hit, T.fonts.disabledSmall, T.hint)
		row.summary:SetJustifyH("RIGHT")
		row.summary:SetWordWrap(false)
		row.summary:SetPoint("RIGHT", hit, "RIGHT", -26, 0)
		row.chevron = W.Glyph(hit, "right", 16)
		row.chevron:SetPoint("RIGHT", hit, "RIGHT", -2, 0)
		hit:SetScript("OnClick", function() ns.Guard("options submenu", SubClicked, row) end)
		W.Tip(hit, row)
		row.hit = hit
		row.allOn = W.Button(row.frame, ns.L["All on"], function() SubAll(row, true) end)
		row.allOff = W.Button(row.frame, ns.L["All off"], function() SubAll(row, false) end)
		-- Why the two buttons and the rows under them are greyed.
		row.wait = W.Text(row.frame, T.fonts.small, T.hint)
		row.wait:SetWordWrap(false)
		row.wait:SetText(ns.L["Waiting for the switch above"])
	end,
	Refresh = function(row)
		row.label:SetText(W.Trim(W.Name(row)))
		local live, open = SubLive(row), SubOpen(row)
		local on, total = SubCount(row)
		row.live, row.opened = live, open
		row.summary:SetText(live and ns.L["%d of %d on"]:format(on, total) or ns.L["Waiting for the switch above"])
		W.SetGlyph(row.chevron, open and "caret" or "right")
		for _, b in ipairs({ row.allOn, row.allOff }) do
			b:SetShown(open)
			b:SetEnabled(live)
			W.ButtonLook(b)
		end
		row.wait:SetShown(open and not live)
	end,
	Layout = function(row, width)
		local head = row.opened and W.LINE or row.fill or W.LINE
		row.hit:SetSize(width, head)
		row.label:SetWidth(math.max(40, width - math.ceil(W.Measure(row.summary)) - 26 - 12))
		row.markY, row.lined = head / 2, not row.opened
		if not row.opened then return head end
		row.allOn:ClearAllPoints()
		row.allOn:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -(head + 6))
		row.allOff:ClearAllPoints()
		row.allOff:SetPoint("LEFT", row.allOn, "RIGHT", T.gap, 0)
		row.wait:ClearAllPoints()
		row.wait:SetPoint("LEFT", row.allOff, "RIGHT", 14, 0)
		row.allOn:SetHeight(SUB_BTN_H)
		row.allOff:SetHeight(SUB_BTN_H)
		return head + 6 + SUB_BTN_H + 4
	end,
	Natural = function() return 300 end,
}
