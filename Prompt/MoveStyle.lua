-- Manners -- how the move screen looks: every colour, size, shadow and kind of button of it
-- in ONE table (Mover.STYLE), and what is made of it: plates, buttons, small pictures and
-- text. MoveArt.lua, MoveBar.lua and MoveTools.lua draw with nothing else.
--
-- The textures (Textures/Move, tools/make_move_textures.py) are white, two texels to a unit,
-- and tinted here, so another palette is an edit of the table alone. A radius is in the
-- texture: SHAPE at the head of that script.
--
-- White is the hand; gold is a card's edge, a measure, the magnet that is on, and Done; red
-- is an overlap. Nothing else has a colour.
--
-- Plain frames only, out of a fight only.

local _, ns = ...
local Mover = assert(ns.Mover, "Move.lua loads first")
local STANDARD_TEXT_FONT = _G.STANDARD_TEXT_FONT

local S = {
	-- The game behind: { r, g, b, how much of it }. The light lies on what will move.
	dark = { 0.020, 0.035, 0.063, 0.72 },
	pool = { 0.588, 0.745, 0.882, 0.10 },
	vignette = { 0.012, 0.020, 0.039, 1 },
	-- From the thing's middle to the light's rim: its half size and this, at least that.
	lightReach = { 340, 300 }, lightLeast = { 430, 400 }, poolShare = 0.7,
	-- How much is left of what is not concerned: round what is chosen or held, round the one
	-- card the tag is about, and until the pointer first comes onto something.
	-- Under a picture of where all of it would go: almost gone.
	rest = 0.70, restOfGroup = 0.55, first = 0.85, foresee = 0.30,

	white = { 1, 1, 1 }, gold = { 0.925, 0.741, 0.471 }, red = { 0.878, 0.322, 0.247 }, black = { 0, 0, 0 },

	-- Shadows: { out, down, how dark }; under a word, which is read over snow as well.
	shadowCard = { 9, 3, 0.75 }, shadowThing = { 6, 3, 0.34 }, shadowWord = { 12, 0, 0.62 }, shadowHeld = { 26, 22, 0.62 }, shadowPlate = { 18, 10, 0.55 },
	-- The outline: its line, the dark round it, the inside, which is dark as well, or white
	-- names were lost on bright ground; the glow of what is chosen.
	line = 0.85, halo = 0.60, fill = 0.12, fillChosen = 0.22, fillTaking = 0.22, inside = { 0.012, 0.024, 0.043 },
	-- A box drawn round pieces, and each of several that are chosen together.
	rope = 0.10, each = 0.55,
	glow = { 0.749, 0.878, 1, 0.10 }, glowOut = 14,
	-- A side under this has the short corners.
	small = 90,
	handle = { 6, 32 }, handleHot = { 7, 38 },
	-- Of a held card: how large, and its white edge.
	lift = 1.12, edge = 2,
	hole = { 0.012, 0.024, 0.043, 0.42 }, holeEdge = 0.20,
	landing = 0.18, landingIcon = 0.45, patch = 0.30, patchWord = 0.45,

	-- Plates: { the fill, the thin line inside the black }: the options window's own
	-- (tools/make_menu_textures.py, plates), each the middle of the two colours it falls between.
	panel = { { 0.145, 0.096, 0.108 }, { 0.408, 0.314, 0.275, 0.85 } },
	raised = { { 0.210, 0.137, 0.151 }, { 0.408, 0.314, 0.275, 0.90 } },
	pressed = { { 0.075, 0.047, 0.055 }, { 0.690, 0.518, 0.318, 0.95 } },
	golden = { { 0.906, 0.718, 0.459 }, { 1, 0.902, 0.722, 0.65 } },
	bright = { { 1, 1, 1 }, { 1, 1, 1, 0 } },
	chip = { { 0.925, 0.741, 0.471 }, { 1, 0.902, 0.722, 0 } },
	-- A corner of a plate, in units: the radius goes with it.
	corner = 8, cornerSmall = 7,
	hover = 0.12, press = 0.08, off = 0.40,
	-- The light that crosses what has just landed: over the card, over its group.
	glint = 0.60, glintGroup = 0.22,

	-- Text: { size, colour }.
	label = { 14, { 0.796, 0.725, 0.671 } }, button = { 15, { 0.945, 0.957, 0.976 } }, number = { 17, { 1, 1, 1 } },
	quiet = { 14, { 0.796, 0.725, 0.671 } }, tag = { 13, { 1, 1, 1 } }, say = { 14, { 0.945, 0.957, 0.976 } },
	done = { 15, { 0.133, 0.094, 0.012 } }, chipText = { 12, { 0.141, 0.102, 0.016 } }, hand = { 28, { 1, 1, 1 } },
	ink = { 0.063, 0.082, 0.122 }, snapOff = { 0.647, 0.580, 0.533 }, magnetOff = { 0.533, 0.471, 0.431 },
	-- What a new player is told once.
	pill = { 15, { 0.063, 0.082, 0.122 } }, pillHigh = 32,
	rule = 0.13,

	-- Heights and rooms.
	barHigh = 48, barWide = 540, barMost = 640, toolsHigh = 46, step = 28, shape = { 34, 30 }, doneHigh = 34, tagHigh = 26, sayHigh = 30, grip = { 30, 16 }, arrow = 22,
}
Mover.STYLE = S

local ART = "Interface\\AddOns\\Manners\\Textures\\Move\\"

function Mover.Solid(parent, layer, c, a, sub)
	local t = parent:CreateTexture(nil, layer, nil, sub)
	t:SetColorTexture(c[1], c[2], c[3], a or 1)
	return t
end

-- What glides is not pulled to whole pixels, or a thin line flickers.
function Mover.Unsnapped(t)
	if t.SetSnapToPixelGrid then
		t:SetSnapToPixelGrid(false)
		t:SetTexelSnappingBias(0)
	end
	return t
end

-- A file of Textures/Move, tinted.
function Mover.Picture(parent, layer, sub, file, c, a, blend)
	local t = parent:CreateTexture(nil, layer, nil, sub)
	t:SetTexture(ART .. file)
	if c then t:SetVertexColor(c[1], c[2], c[3], a or c[4] or 1) end
	if blend then t:SetBlendMode(blend) end
	return Mover.Unsnapped(t)
end

function Mover.Text(parent, style, justify)
	local size, c = style[1], style[2]
	local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetFont(STANDARD_TEXT_FONT, size, style[3] or "")
	fs:SetTextColor(c[1], c[2], c[3])
	fs:SetJustifyH(justify or "CENTER")
	fs:SetWordWrap(false)
	return fs
end

function Mover.Wide(fs)
	local w = fs:GetStringWidth()
	return type(w) == "number" and math.ceil(w) or 0
end

-- A plain frame that takes no mouse.
function Mover.Plain(parent, level)
	local f = CreateFrame("Frame", nil, parent)
	f:SetFrameLevel(level)
	f:EnableMouse(false)
	return f
end

-- A frame over the box { left, right, bottom, top }, from the middle of the screen.
function Mover.Lay(f, b)
	f:ClearAllPoints()
	f:SetPoint("CENTER", UIParent, "CENTER", (b[1] + b[2]) / 2, (b[3] + b[4]) / 2)
	f:SetSize(math.max(1, b[2] - b[1]), math.max(1, b[4] - b[3]))
	f:Show()
end

---------------------------------------------------------------------------
-- nine-slices
---------------------------------------------------------------------------

local SLICE = {}
SLICE.__index = SLICE

-- A square file whose corners keep their shape however large it is drawn. `share`: how much
-- of the file a corner is; `corner`: how big it is drawn.
function Mover.Slice(parent, layer, sub, file, share, corner, blend)
	local s = setmetatable({ corner = corner }, SLICE)
	local cuts = { 0, share, 1 - share, 1 }
	for row = 1, 3 do
		for col = 1, 3 do
			local t = Mover.Picture(parent, layer, sub, file, nil, nil, blend)
			t:SetTexCoord(cuts[col], cuts[col + 1], cuts[row], cuts[row + 1])
			s[#s + 1] = t
		end
	end
	return s
end

-- Round `f`, `out` outside it and `down` lower. A box too small for its corners has smaller
-- ones: `w`, `h` its size, where it is not the frame's own.
function SLICE:Put(f, out, down, w, h)
	out, down = out or 0, down or 0
	local least = math.min(w or f:GetWidth() or 0, h or f:GetHeight() or 0) + 2 * out
	local c = least > 0 and math.min(self.corner, least / 2) or self.corner
	for i, t in ipairs(self) do
		local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
		local top, foot = out - down, -out - down
		t:ClearAllPoints()
		t:SetPoint("TOPLEFT", f, (row == 2 and "BOTTOM" or "TOP") .. (col == 2 and "RIGHT" or "LEFT"),
			col == 0 and -out or col == 1 and c - out or out - c, row == 0 and top or row == 1 and top - c or foot + c)
		t:SetPoint("BOTTOMRIGHT", f, (row == 0 and "TOP" or "BOTTOM") .. (col == 0 and "LEFT" or "RIGHT"),
			col == 0 and c - out or col == 1 and out - c or out, row == 0 and top - c or row == 1 and foot + c or foot)
	end
end
function SLICE:Tint(c, a) for _, t in ipairs(self) do t:SetVertexColor(c[1], c[2], c[3], a or c[4] or 1) end end
function SLICE:SetShown(on) for _, t in ipairs(self) do t:SetShown(on) end end

function Mover.Shadow(parent, layer, sub) return Mover.Slice(parent, layer, sub, "Shadow", 28 / 64, 28) end

---------------------------------------------------------------------------
-- plates and buttons
---------------------------------------------------------------------------

local function Mix(c, by)
	if by >= 0 then return { c[1] + (1 - c[1]) * by, c[2] + (1 - c[2]) * by, c[3] + (1 - c[3]) * by } end
	return { c[1] * (1 + by), c[2] * (1 + by), c[3] * (1 + by) }
end

-- A plate in one of the table's kinds, drawn on `f`, which is as big as it. `shadowed`: a
-- panel's own shadow and grain.
function Mover.Plate(f, kind, small, shadowed)
	local corner = small and S.cornerSmall or S.corner
	local plate = { body = Mover.Slice(f, "BACKGROUND", 1, "Plate", 16 / 64, corner), trim = Mover.Slice(f, "BACKGROUND", 3, "Trim", 16 / 64, corner) }
	if shadowed then
		plate.shadow = Mover.Shadow(f, "BACKGROUND", -8)
		plate.shadow:Tint(S.black, S.shadowPlate[3])
		plate.grain = Mover.Picture(f, "BACKGROUND", 2, "Grain", S.white)
		plate.grain:SetTexture(ART .. "Grain", "REPEAT", "REPEAT")
		plate.grain:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -3)
		plate.grain:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 3)
	end
	-- Laid again when the frame has another size, coloured again when its kind changes.
	function plate:Fit(w, h)
		self.body:Put(f, 0, 0, w, h)
		self.trim:Put(f, 0, 0, w, h)
		if self.shadow then
			self.shadow:Put(f, S.shadowPlate[1], S.shadowPlate[2], w, h)
			self.grain:SetTexCoord(0, (w - 6) / 32, 0, (h - 6) / 32)
		end
	end
	function plate:Wear(name, by)
		local look = name and S[name]
		self.body:SetShown(look ~= nil)
		self.trim:SetShown(look ~= nil)
		if not look then return end
		self.body:Tint(Mix(look[1], by or 0), 1)
		self.trim:Tint(look[2])
	end
	plate:Wear(kind)
	return plate
end

-- A number a button changes: large for a moment as it does. `key`: its motion's.
function Mover.Beat(fs, style, key)
	local size = math.floor(style[1] * Mover.Value("pulse " .. key, 1) + 0.5)
	if fs.beat == size then return end
	fs.beat = size
	fs:SetFont(STANDARD_TEXT_FONT, size, style[3] or "")
end

-- A panel: a frame that takes the mouse, on a plate. It is the glass's, and goes with it. Of
-- a notch of the wheel over it `f.wheel` is told, the pointer's x and y with it.
function Mover.Panel(level, high, mouse)
	local f = CreateFrame("Frame", nil, Mover.Glass())
	f:SetFrameStrata("TOOLTIP")
	f:SetFrameLevel(level)
	f:SetHeight(high)
	f:EnableMouse(mouse ~= false)
	if mouse ~= false then
		f:EnableMouseWheel(true)
		f:SetScript("OnMouseWheel", function(self, delta)
			local x, y = Mover.Pointer()
			if self.wheel and x and Mover.IsOpen() then ns.Guard("move screen", self.wheel, delta, x, y) end
		end)
	end
	f.plate = Mover.Plate(f, "panel", false, true)
	function f:Wide(w)
		if w == self.wide then return end
		self.wide = w
		self:SetSize(w, high)
		self.plate:Fit(w, high)
	end
	f:Hide()
	return f
end

-- One of the small pictures: "play", "undo", "redo", "magnet".
local CELL = { play = 0, undo = 1, magnet = 2, tips = 3 }
function Mover.Glyph(parent, name, size)
	local t = Mover.Picture(parent, "ARTWORK", 1, "Glyphs", S.button[2])
	-- "redo" is undo, the other way round.
	local cell = CELL[name] or CELL.undo
	local l, r = cell / 4, (cell + 1) / 4
	if name == "redo" then l, r = r, l end
	t:SetTexCoord(l, r, 0, 1)
	t:SetSize(size or 16, size or 16)
	return t
end

-- Held down, a button goes on: after WAIT once every EVERY seconds, and twice as fast after LONG.
local WAIT, EVERY, LONG = 0.35, 0.1, 1
local down
-- Buttons on their way to another brightness: painted with every picture until they are there.
local warm, made = {}, 0

-- KINDS of button, as MoveBar.lua and MoveTools.lua ask for them:
--   step    a square with a minus or a plus   gold  Done
--   raised  words on a plate                  quiet words alone
--   switch  a plate only while it is on       shape a small picture, white while it is on
--   number  nothing of its own, over a number: a plate while it is pointed at (Field)
-- `b.on` and `b.off` (nothing more to do) are set by whoever paints it; b:Paint() shows them.
function Mover.Button(parent, kind, onClick)
	local b = CreateFrame("Button", nil, parent)
	b.kind, b.inks = kind, {}
	made = made + 1
	local hot = "button " .. made .. " "
	if kind ~= "quiet" then b.plate = Mover.Plate(b, nil, true) end
	function b:Size(w, h)
		self:SetSize(w, h)
		if self.plate then self.plate:Fit(w, h) end
	end
	function b:Words(text, style)
		self.label = self.label or Mover.Text(self, style)
		self.style = style
		self.label:SetText(text)
		self.label:ClearAllPoints()
		self.label:SetPoint("CENTER", self, "CENTER", 0, 0)
	end
	function b:Paint()
		-- It answers the pointer within the frame, and is all there a moment later; a press at once.
		local by = Mover.Toward(hot, self.hot and not self.off and S.hover or 0, 0.08)
		warm[self] = Mover.Under(hot) or nil
		if self.down then by = -S.press end
		local look = kind == "step" and "raised" or kind == "raised" and "raised" or kind == "gold" and "golden"
			or kind == "number" and self.hot and "pressed" or kind == "switch" and (self.on and "pressed" or self.hot and "raised") or kind == "shape" and (self.on and "bright" or "raised") or nil
		if self.plate then self.plate:Wear(look, by) end
		self:SetAlpha(self.off and S.off or 1)
		if self.label then
			local c = kind == "switch" and not (self.on or self.hot) and S.snapOff or kind == "quiet" and self.hot and S.white or self.style[2]
			self.label:SetTextColor(c[1], c[2], c[3])
		end
		for _, t in ipairs(self.inks) do
			local c = kind == "shape" and self.on and S.ink or S.button[2]
			t:SetVertexColor(c[1], c[2], c[3])
		end
		-- A pressed one is a unit lower.
		if self.label then self.label:SetPoint("CENTER", self, "CENTER", self.dx or 0, self.down and -1 or 0) end
	end
	b:SetScript("OnEnter", function(self)
		self.hot = true
		self:Paint()
		if self.tip then Mover.Tip(self, self.tip) end
	end)
	b:SetScript("OnLeave", function(self)
		self.hot, self.down = false, false
		if down == self then down = nil end
		self:Paint()
		Mover.Tip(nil)
	end)
	b:SetScript("OnMouseDown", function(self, button)
		if button ~= "LeftButton" then return end
		self.down, self.ran = true, nil
		if self.again then down, self.held, self.next = self, 0, WAIT end
		self:Paint()
	end)
	b:SetScript("OnMouseUp", function(self)
		self.down = false
		if down == self then down = nil end
		self:Paint()
	end)
	-- What it did while it was held is not done once more as it is let go.
	b:SetScript("OnClick", function()
		if b.ran then
			b.ran = nil
			return
		end
		-- One that fades away with the screen does nothing.
		if not Mover.IsOpen() then return end
		onClick(b)
	end)
	b:SetScript("OnHide", function(self)
		if self.hot and self.tip then Mover.Tip(nil) end
		self.hot, self.down = false, false
		if down == self then down = nil end
	end)
	b.Do = onClick
	b:Paint()
	return b
end

-- A grip: two by three points. `inks`: they are added to these.
function Mover.Grip(parent, inks)
	for i = 0, 5 do
		local t = Mover.Solid(parent, "ARTWORK", S.white)
		t:SetSize(2, 2)
		t:SetPoint("CENTER", parent, "LEFT", 9 + 4 * (i % 2), 4 * (math.floor(i / 2) - 1))
		inks[#inks + 1] = t
	end
end

-- Minus or plus: plain rectangles.
function Mover.Stepper(parent, plus, onClick)
	local b = Mover.Button(parent, "step", onClick)
	b.again = true
	b:Size(S.step, S.step)
	b.bar = Mover.Solid(b, "ARTWORK", S.white)
	b.bar:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.bar:SetSize(10, 2)
	b.inks[1] = b.bar
	if plus then
		b.post = Mover.Solid(b, "ARTWORK", S.white)
		b.post:SetPoint("CENTER", b, "CENTER", 0, 0)
		b.post:SetSize(2, 10)
		b.inks[2] = b.post
	end
	b:Paint()
	return b
end

-- Whether x, from the plate's left end, is on a number or a stepper of it. `from`: where the
-- plate's own Row has put each.
function Mover.OnNumber(less, more, x)
	return less:IsShown() and more:IsShown() and x >= less.from and x <= more.from + S.step
end

function Mover.TickButtons(elapsed)
	local b = down
	if not b then return end
	b.held = b.held + (elapsed or 0)
	while down == b and b.held >= b.next do
		b.next = b.next + (b.held >= LONG and EVERY / 2 or EVERY)
		b.ran = true
		b:Do(true)
	end
end
function Mover.LetButtons() down = nil end

---------------------------------------------------------------------------
-- a number that is typed
---------------------------------------------------------------------------

-- `fs`, a number on `parent`, `wide` its room: a click on it makes it a field. Enter gives
-- `set` what was typed; Escape, a press elsewhere and whatever else happens leave it as it is.
local typed, typing
function Mover.Field(parent, fs, wide, set)
	local b = Mover.Button(parent, "number", function(self)
		if not typed then
			typed = CreateFrame("EditBox", nil, parent)
			typed:SetAutoFocus(false)
			typed:SetNumeric(true)
			typed:SetMaxLetters(3)
			typed:SetJustifyH("CENTER")
			typed:SetScript("OnEnterPressed", function()
				local value, done = tonumber(typed:GetText()), typing
				Mover.EndField()
				if value and done then Mover.Do(done.set, value) end
			end)
			typed:SetScript("OnEscapePressed", function() Mover.EndField() end)
			typed:SetScript("OnEditFocusLost", function() Mover.EndField() end)
		end
		Mover.EndField()
		typing = self
		typed:SetParent(parent)
		typed:SetFrameLevel(parent:GetFrameLevel() + 10)
		typed:SetFont(STANDARD_TEXT_FONT, S.number[1], "")
		typed:SetTextColor(S.number[2][1], S.number[2][2], S.number[2][3])
		typed:ClearAllPoints()
		typed:SetPoint("CENTER", self, "CENTER", 0, 0)
		typed:SetSize(wide, S.step)
		-- "112-37" is no number to begin with.
		typed:SetText((fs:GetText() or ""):match("^(%d+)%%?$") or "")
		fs:SetAlpha(0)
		typed:Show()
		typed:SetFocus()
		typed:HighlightText()
	end)
	b:Size(wide, S.step)
	b:SetPoint("CENTER", fs, "CENTER", 0, 0)
	b.set, b.fs = set, fs
	fs.field = b
	return b
end
function Mover.EndField()
	if not typing then return end
	local was = typing
	typing = nil
	was.fs:SetAlpha(1)
	typed:ClearFocus()
	typed:Hide()
end
-- The field a number is typed in now, nil for none.
function Mover.Typing() return typing and typed or nil end
function Mover.PaintWarm()
	for b in pairs(warm) do b:Paint() end
end

-- Only these of `parts` are to be seen. What stays is never hidden on the way: that would let
-- go of a button the hand holds down.
function Mover.Only(parts, ...)
	local stays = {}
	for _, keys in ipairs({ ... }) do for _, key in ipairs(keys) do stays[key] = true end end
	for key, part in pairs(parts) do
		if not stays[key] then part:Hide() end
		-- A number's own button goes with it.
		if part.field then part.field:SetShown(stays[key] == true) end
	end
end

---------------------------------------------------------------------------
-- a word for a small picture
---------------------------------------------------------------------------

local tip
-- Under `b`, over it at the foot of the screen; none without words.
function Mover.Tip(b, text)
	if not text then
		if tip then tip:Hide() end
		return
	end
	if not tip then
		tip = Mover.Panel(Mover.LEVEL.say, S.sayHigh, false)
		tip.text = Mover.Text(tip, S.say)
		tip.text:SetPoint("CENTER", tip, "CENTER", 0, 0)
	end
	tip.text:SetText(text)
	tip:Wide(Mover.Wide(tip.text) + 24)
	local bottom = b:GetBottom()
	local low = type(bottom) == "number" and bottom < 60
	tip:ClearAllPoints()
	tip:SetPoint(low and "BOTTOM" or "TOP", b, low and "TOP" or "BOTTOM", 0, low and 12 or -12)
	tip:Show()
	tip:SetAlpha(1)
end
function Mover.TipText() return tip and tip:IsShown() and tip.text:GetText() or nil end
