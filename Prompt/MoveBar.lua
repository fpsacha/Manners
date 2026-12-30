-- Manners -- the move editor's bar, its list of frames, the key legend, the place panel
-- and the "Keep the new places?" question (ns.Mover's face; the tools are Move.lua's).
--
-- The bar at the top of the screen, or at its foot where a frame to be moved would
-- lie under it: Moving Manners and what is picked with its place;
-- Grid (dim, bright, off), the Snap switch, Undo and Redo, ? for the keys, Hide (H),
-- Close (Close without saving once something moved) and Save and close; under it one
-- chip for every frame that moves, a frame that is off saying why; under that the keys.
-- Where one thing alone is moved (HOST.focus) the bar is short: a title, its size, Put back
-- and Done; H shows the rest.
-- A right-click on a frame opens its place panel: X and Y typed, the frame's own
-- choices (where the prompt sits and its scale; which side of the buff prompt another
-- frame moves with) and Centre across the screen. Escape asks "Keep the new places?"
-- when something moved.
--
-- Everything here is drawn out of a fight only: the move ends at the pull before the
-- lockdown (Move.lua), and every button is a plain frame, never a secure one.

local _, ns = ...
local L = ns.L
local Mover = assert(ns.Mover, "Move.lua loads first")
local InCombatLockdown = _G.InCombatLockdown

local GUARD = "move tools"

-- DESIGN.md's palette: ground, field, rule, ink, secondary, hint, gold.
local GROUND = { 0.039, 0.059, 0.102 }
local FIELD = { 0.118, 0.157, 0.243 }
local RULE = { 0.200, 0.247, 0.357 }
local INK = { 0.953, 0.929, 0.882 }
local SECOND = { 0.82, 0.78, 0.71 }
local HINT = { 0.70, 0.667, 0.60 }
local GOLD = { 0.941, 0.761, 0.341 }
local DARK = { 0.13, 0.10, 0.06 }

local bar, panel, ask
-- The keys and what is not turned on are a click away: most who come here move one thing.
local mini, help, others = false, false, false
-- One thing alone is moved (the host's `focus`): its own short bar, until H asks for all of it.
local wide = false
local toastToken = 0

local function Host() return Mover.Host() end
local function Guard(fn, ...) return ns.Guard(Host() and Host().guard or GUARD, fn, ...) end
local function Round(v) return math.floor(v + 0.5) end

---------------------------------------------------------------------------
-- small parts
---------------------------------------------------------------------------

local function Solid(parent, layer, c, a)
	local t = parent:CreateTexture(nil, layer)
	t:SetColorTexture(c[1], c[2], c[3], a or 1)
	return t
end

local function Tint(list, c, a)
	for _, t in ipairs(list) do t:SetColorTexture(c[1], c[2], c[3], a or 1) end
end

-- Four one-point edges round a frame.
local function Edges(frame, c, a)
	local e = {}
	for i = 1, 4 do e[i] = Solid(frame, "BORDER", c, a) end
	e[1]:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	e[1]:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	e[1]:SetHeight(1)
	e[2]:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
	e[2]:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	e[2]:SetHeight(1)
	e[3]:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
	e[3]:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
	e[3]:SetWidth(1)
	e[4]:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
	e[4]:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0)
	e[4]:SetWidth(1)
	return e
end

local function Text(parent, font, c, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
	if c then fs:SetTextColor(c[1], c[2], c[3]) end
	fs:SetJustifyH(justify or "LEFT")
	return fs
end

-- A flat panel: ground, a rim, and (for the bar) a gold rule along the top.
local function Plate(frame, rule)
	local plate = Solid(frame, "BACKGROUND", GROUND, 0.965)
	plate:SetAllPoints(frame)
	frame.rim = Edges(frame, RULE, 1)
	if rule then
		local line = Solid(frame, "ARTWORK", GOLD, 0.9)
		line:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
		line:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0)
		line:SetHeight(2)
	end
end

-- Colours a flat button for its state: primary gold, picked (gold rim and text),
-- hovered, greyed.
local function Paint(b)
	local edge, text, fill, fa = RULE, INK, FIELD, 1
	if b._off then
		edge, text = { 0.2, 0.19, 0.16 }, { 0.5, 0.48, 0.43 }
	elseif b.primary then
		edge, text, fill = GOLD, DARK, GOLD
		if b._hot then fill = { 1, 0.85, 0.52 } end
	elseif b.picked then
		edge, text, fill, fa = GOLD, GOLD, GOLD, 0.12
	elseif b._hot then
		edge, fill, fa = SECOND, SECOND, 0.1
	end
	Tint(b.edges, edge, 1)
	b.fill:SetColorTexture(fill[1], fill[2], fill[3], fa)
	b.label:SetTextColor(text[1], text[2], text[3])
end

-- A flat button that sizes itself to its words (never under `minWidth`).
local function Flat(parent, text, minWidth, onClick, primary)
	local b = CreateFrame("Button", nil, parent)
	b:SetHeight(30)
	b.fill = Solid(b, "BORDER", FIELD, 1)
	b.fill:SetAllPoints(b)
	b.edges = Edges(b, RULE, 1)
	b.label = Text(b, "GameFontHighlight", INK, "CENTER")
	b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.primary, b.minWidth = primary, minWidth
	function b:SetText(t)
		self.label:SetText(t or "")
		local w = self.label:GetStringWidth()
		w = type(w) == "number" and w or 0
		self:SetWidth(math.max(self.minWidth or 0, math.ceil(w) + 26))
	end
	function b:SetPicked(on)
		self.picked = on and true or false
		Paint(self)
	end
	function b:SetOff(off)
		self._off = off and true or false
		if off then self:Disable() else self:Enable() end
		Paint(self)
	end
	b:SetScript("OnEnter", function(self) self._hot = true Paint(self) end)
	b:SetScript("OnLeave", function(self) self._hot = false Paint(self) end)
	b:SetScript("OnClick", function(self, ...) Guard(onClick, self, ...) end)
	b:SetText(text)
	Paint(b)
	return b
end

-- While a slider is given its value here, which is no change of the player's.
local filling = false

local function Slider(parent, onChange)
	local s = CreateFrame("Slider", nil, parent)
	s:EnableMouse(true)
	s:SetOrientation("HORIZONTAL")
	s:SetHeight(20)
	s:SetObeyStepOnDrag(true)
	local track = Solid(s, "BACKGROUND", RULE, 1)
	track:SetPoint("LEFT", s, "LEFT", 0, 0)
	track:SetPoint("RIGHT", s, "RIGHT", 0, 0)
	track:SetHeight(4)
	local thumb = Solid(s, "OVERLAY", GOLD, 1)
	thumb:SetSize(10, 18)
	s:SetThumbTexture(thumb)
	-- Gold as far as it is set.
	local done = Solid(s, "BORDER", GOLD, 1)
	done:SetPoint("LEFT", s, "LEFT", 0, 0)
	done:SetPoint("RIGHT", thumb, "LEFT", 0, 0)
	done:SetHeight(4)
	s:SetScript("OnValueChanged", function(self, value)
		if filling then return end
		ns.Guard(GUARD, onChange, value)
	end)
	return s
end

-- Says something at the foot of the screen for a few seconds ("" clears it).
function Mover.Say(text)
	if not (bar and bar.status) then return end
	bar.status:SetText(text or "")
	toastToken = toastToken + 1
	local mine = toastToken
	if text and text ~= "" then
		bar.toast:SetWidth(math.min(640, math.max(220, (bar.status:GetStringWidth() or 0) + 40)))
		bar.toast:Show()
		local timer = _G.C_Timer
		if type(timer) == "table" and type(timer.After) == "function" then
			timer.After(3.6, function()
				if mine == toastToken and bar and bar.toast then bar.toast:Hide() end
			end)
		end
	else
		bar.toast:Hide()
	end
end

---------------------------------------------------------------------------
-- the key legend: what each key does while moving
---------------------------------------------------------------------------

local function Key(name)
	return "|cfff3ede1[" .. name .. "]|r"
end

local function Legend()
	local shift = _G.SHIFT_KEY_TEXT or "Shift"
	local ctrl = _G.CTRL_KEY_TEXT or "Ctrl"
	local alt = _G.ALT_KEY_TEXT or "Alt"
	local esc = _G.KEY_ESCAPE or "Esc"
	local plus = " + "
	return {
		{ Key(L["Drag"]), L["Move it"] },
		{ Key(shift) .. plus .. Key(L["Drag"]), L["One way only"] },
		{ Key(alt) .. plus .. Key(L["Drag"]), L["No snapping"] },
		{ Key(L["Right-click"]), L["Type its place"] },
		{ Key(L["Mouse wheel"]), L["Bigger or smaller"] },
		{ Key(L["Arrow keys"]), L["Nudge a point, ten with Shift"] },
		{ Key(ctrl) .. plus .. Key("Z"), L["Undo"] },
		{ Key(esc), L["Close, asking to save"] },
	}
end

local function MakeLegend(parent)
	local box = CreateFrame("Frame", nil, parent)
	box.fill = Solid(box, "BACKGROUND", GOLD, 0.06)
	box.fill:SetAllPoints(box)
	box.cells = {}
	for i = 1, 8 do
		local keys = Text(box, "GameFontHighlightSmall", nil, "LEFT")
		local what = Text(box, "GameFontHighlightSmall", HINT, "LEFT")
		box.cells[i] = { keys = keys, what = what }
	end
	return box
end

local function PaintLegend()
	local box = bar.legend
	local items = Legend()
	local width = bar:GetWidth() - 24
	local col = width / 4
	for i, cell in ipairs(box.cells) do
		local item = items[i]
		local row, column = math.floor((i - 1) / 4), (i - 1) % 4
		local x, y = 10 + column * col, -8 - row * 40
		cell.keys:ClearAllPoints()
		cell.keys:SetPoint("TOPLEFT", box, "TOPLEFT", x, y)
		cell.keys:SetWidth(col - 14)
		cell.keys:SetText(item[1])
		cell.what:ClearAllPoints()
		cell.what:SetPoint("TOPLEFT", box, "TOPLEFT", x, y - 16)
		cell.what:SetWidth(col - 14)
		cell.what:SetText(item[2])
	end
	box:SetHeight(90)
end

---------------------------------------------------------------------------
-- the bar
---------------------------------------------------------------------------

local function Grip(bar)
	for i = 0, 5 do
		local dot = Solid(bar, "ARTWORK", HINT, 0.9)
		dot:SetSize(3, 3)
		dot:SetPoint("TOPLEFT", bar, "TOPLEFT", 10 + (i % 2) * 5, -17 - math.floor(i / 2) * 6)
	end
end

-- The Snap switch: a track and a knob, then the word.
local function Switch(parent, text, onClick)
	local b = Flat(parent, text, 0, onClick)
	b.track = Solid(b, "ARTWORK", RULE, 1)
	b.track:SetSize(30, 16)
	b.track:SetPoint("LEFT", b, "LEFT", 9, 0)
	b.knob = Solid(b, "OVERLAY", INK, 1)
	b.knob:SetSize(12, 12)
	b.label:ClearAllPoints()
	b.label:SetPoint("LEFT", b, "LEFT", 46, 0)
	b.label:SetJustifyH("LEFT")
	function b:SetText(t)
		self.label:SetText(t or "")
		local w = self.label:GetStringWidth()
		self:SetWidth(46 + math.ceil(type(w) == "number" and w or 0) + 12)
	end
	function b:SetOn(on)
		self.on = on and true or false
		if self.on then
			self.track:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
			self.knob:SetColorTexture(DARK[1], DARK[2], DARK[3], 1)
			self.knob:ClearAllPoints()
			self.knob:SetPoint("RIGHT", self.track, "RIGHT", -2, 0)
		else
			self.track:SetColorTexture(RULE[1], RULE[2], RULE[3], 1)
			self.knob:SetColorTexture(INK[1], INK[2], INK[3], 1)
			self.knob:ClearAllPoints()
			self.knob:SetPoint("LEFT", self.track, "LEFT", 2, 0)
		end
	end
	b:SetText(text)
	b:SetOn(true)
	return b
end

function Mover.Bar(onlyMade)
	if bar or onlyMade then return bar end
	bar = CreateFrame("Frame", "MannersCombatPromptMover", UIParent)
	bar:SetSize(1000, 150)
	bar:SetPoint("TOP", UIParent, "TOP", 0, -14)
	bar:SetFrameStrata("TOOLTIP")
	bar:SetFrameLevel(60)
	bar:SetClampedToScreen(true)
	bar:SetMovable(true)
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	-- Out of the way of a mover: the bar can be dragged too (not kept).
	bar:SetScript("OnDragStart", function(self)
		if InCombatLockdown() then return end
		self.dragged = true
		self:StartMoving()
	end)
	bar:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	Plate(bar, true)
	Grip(bar)
	bar.title = Text(bar, "GameFontHighlightLarge", INK, "LEFT")
	bar.title:SetPoint("TOPLEFT", bar, "TOPLEFT", 30, -10)
	-- The picked frame and where it is, in points, in gold.
	bar.coords = Text(bar, "GameFontNormalSmall", GOLD, "LEFT")
	bar.coords:SetPoint("TOPLEFT", bar, "TOPLEFT", 30, -32)
	bar.coords:SetWidth(240)
	-- What was said last (a refused nudge, a card moved clear): a small card at the foot
	-- of the screen for a few seconds.
	bar.toast = CreateFrame("Frame", nil, bar)
	bar.toast:SetSize(420, 40)
	bar.toast:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 36)
	bar.toast:SetFrameStrata("TOOLTIP")
	bar.toast:SetFrameLevel(70)
	Plate(bar.toast)
	bar.status = Text(bar.toast, "GameFontHighlight", INK, "CENTER")
	bar.status:SetPoint("LEFT", bar.toast, "LEFT", 14, 0)
	bar.status:SetPoint("RIGHT", bar.toast, "RIGHT", -14, 0)
	bar.toast:Hide()

	bar.done = Flat(bar, L["Done"], 110, function() local h = Host() if h and h.done then h.done() end end, true)
	bar.done:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -12, -10)
	bar.discard = Flat(bar, L["Close"], 70, function() local h = Host() if h and h.discard then h.discard() end end)
	bar.discard:SetPoint("RIGHT", bar.done, "LEFT", -6, 0)
	bar.hide = Flat(bar, L["Hide"], 50, function() Mover.Mini(true) end)
	bar.hide:SetPoint("RIGHT", bar.discard, "LEFT", -6, 0)
	bar.help = Flat(bar, "?", 30, function() help = not help Mover.PaintBar() end)
	bar.help:SetPoint("RIGHT", bar.hide, "LEFT", -6, 0)
	bar.redo = Flat(bar, L["Redo"], 54, function() Mover.Redo() end)
	bar.redo:SetPoint("RIGHT", bar.help, "LEFT", -14, 0)
	bar.undo = Flat(bar, L["Undo"], 54, function() Mover.Undo() end)
	bar.undo:SetPoint("RIGHT", bar.redo, "LEFT", -6, 0)
	bar.snap = Switch(bar, L["Snap"], function() Mover.Toggle("moveSnap") end)
	bar.snap:SetPoint("RIGHT", bar.undo, "LEFT", -14, 0)
	bar.grid = Flat(bar, L["Grid: dim"], 96, function() Mover.CycleGrid() end)
	bar.grid:SetPoint("RIGHT", bar.snap, "LEFT", -6, 0)

	bar.pills, bar.dots = {}, {}
	bar.legend = MakeLegend(bar)
	bar.extras = {}
	-- The bar when only the title and the two ways out are left (H).
	bar.show = Flat(bar, L["Show the tools"], 110, function() Mover.Mini(false) end)
	-- The short bar of a move of one thing (PaintFocus): its size, and back where it was.
	bar.sizeLabel, bar.sizeValue = Text(bar, "GameFontHighlight", INK, "LEFT"), Text(bar, "GameFontHighlight", INK, "LEFT")
	bar.sizeLabel:SetText(L["Size"])
	bar.size = Slider(bar, function(value)
		local focus = Host() and Host().focus
		if not focus then return end
		Mover.Checkpoint(true)
		focus.sizeSet(Round(value))
		Mover.PaintBar()
	end)
	bar.size:SetValueStep(1)
	bar.size:SetWidth(120)
	bar.back = Flat(bar, L["Put back"], 96, function()
		local focus = Host() and Host().focus
		if not focus then return end
		Mover.Checkpoint()
		focus.back()
		Mover.PaintBar()
	end)
	bar:Hide()
	return bar
end

-- The host's own buttons (Reset all): at the right end of the chips' first row.
-- Answers the width they take there.
local function LayoutExtras(top)
	local host, taken = Host(), 0
	for _, b in pairs(bar.extras) do b:Hide() end
	local right = bar
	local first = true
	for _, extra in ipairs(host and host.extras or {}) do
		if not extra.shown or extra.shown() then
			local b = bar.extras[extra.key]
			if not b then
				b = Flat(bar, "", extra.width or 80, function() extra.func() end)
				b:SetHeight(26)
				bar.extras[extra.key] = b
			end
			b:SetText(type(extra.text) == "function" and extra.text() or extra.text)
			b:ClearAllPoints()
			if first then
				b:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -12, top)
			else
				b:SetPoint("RIGHT", right, "LEFT", -6, 0)
			end
			first, right = false, b
			taken = taken + b:GetWidth() + 6
			b:Show()
		end
	end
	return taken
end

-- One chip for every frame: a dot, its name; a frame that is off says why.
local function Pill(i)
	local p = bar.pills[i]
	if p then return p end
	p = Flat(bar, "", 0, function(self) if self.entry and self.entry.pick then self.entry.pick() end end)
	p:SetHeight(26)
	p.dot = Solid(p, "OVERLAY", GOLD, 1)
	p.dot:SetSize(7, 7)
	p.dot:SetPoint("LEFT", p, "LEFT", 10, 0)
	p.label:ClearAllPoints()
	p.label:SetPoint("LEFT", p, "LEFT", 24, 0)
	p.label:SetJustifyH("LEFT")
	p.why = Text(p, "GameFontHighlightSmall", HINT, "LEFT")
	p.why:SetPoint("LEFT", p.label, "RIGHT", 8, 0)
	bar.pills[i] = p
	return p
end

local function PaintPills(top, taken)
	local entries, off = {}, {}
	for _, e in ipairs(ns.PromptMove and ns.PromptMove.Frames and ns.PromptMove.Frames() or {}) do
		local to = e.on and entries or off
		to[#to + 1] = e
	end
	if #off > 0 then
		entries[#entries + 1] = { on = true, name = others and L["Hide what is off"] or L["%d more, not turned on"]:format(#off),
			pick = function() others = not others Mover.PaintBar() end }
		if others then for _, e in ipairs(off) do entries[#entries + 1] = e end end
	end
	local selected = Mover.Selected()
	local width = bar:GetWidth() - 24
	local x, y, rowH = 12, top, 28
	for i, e in ipairs(entries) do
		local p = Pill(i)
		p.entry = e
		p.label:SetText(e.name)
		local w = 36 + math.ceil(p.label:GetStringWidth() or 0)
		if e.on then
			p.why:SetText("")
			p.dot:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
			p:SetOff(false)
			p.picked = e.frame ~= nil and e.frame() == selected and selected ~= nil
		else
			p.why:SetText(e.why or "")
			p.dot:SetColorTexture(HINT[1], HINT[2], HINT[3], 0.5)
			p.picked = false
			p:SetOff(true)
			w = w + 8 + math.ceil(p.why:GetStringWidth() or 0)
			-- A greyed chip still reads in full: its reason is the point of it.
			p.label:SetTextColor(SECOND[1], SECOND[2], SECOND[3])
			p.why:SetTextColor(HINT[1], HINT[2], HINT[3])
		end
		p:SetWidth(w)
		if x + w > width - (y == top and taken or 0) and x > 12 then x, y = 12, y - rowH end
		p:ClearAllPoints()
		p:SetPoint("TOPLEFT", bar, "TOPLEFT", x, y)
		p:Show()
		if e.on then Paint(p) end
		x = x + w + 6
	end
	for i = #entries + 1, #bar.pills do bar.pills[i]:Hide() end
	return y - rowH
end

-- The picked frame's name and place under the title, in the bar's own units.
function Mover.SetNow(frame, at)
	if not bar then return end
	local spec = frame and frame.mover
	if not spec then
		bar.coords:SetText(L["Drag to move it. Mouse wheel: bigger or smaller."])
		return
	end
	if at then
		bar.coords:SetText(("%s · X %d · Y %d"):format(spec.name(), Round(at[1]), Round(at[2])))
	else
		bar.coords:SetText(spec.name())
	end
end

-- The bar when one thing alone is being moved (Move on screen, for the row of fight
-- cards): what to do, its size, back where it was, and Done. H shows every tool.
local function PaintFocus(focus)
	for _, b in ipairs({ bar.grid, bar.snap, bar.undo, bar.redo, bar.help, bar.hide, bar.legend, bar.discard, bar.show }) do b:Hide() end
	for _, p in ipairs(bar.pills) do p:Hide() end
	for _, b in pairs(bar.extras) do b:Hide() end
	bar.coords:SetText("")
	bar.title:SetText(focus.title)
	bar.title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
	local x = 30
	local function Next(region, gap, width)
		region:ClearAllPoints()
		region:SetPoint("LEFT", bar, "LEFT", x, 0)
		region:Show()
		x = x + math.ceil(width or region:GetStringWidth() or 0) + gap
	end
	Next(bar.title, 44)
	Next(bar.sizeLabel, 14)
	filling = true
	bar.size:SetMinMaxValues(focus.sizeMin, focus.sizeMax)
	bar.size:SetValue(focus.sizeGet())
	filling = false
	Next(bar.size, 14, 120)
	bar.sizeValue:SetText(tostring(Round(focus.sizeGet())))
	Next(bar.sizeValue, 30)
	Next(bar.back, 10, bar.back:GetWidth())
	bar.back:SetOff(not focus.moved())
	x = x + bar.done:GetWidth() + 14
	bar.done:Show()
	bar:SetSize(x, 58)
	bar.done:ClearAllPoints()
	bar.done:SetPoint("RIGHT", bar, "RIGHT", -14, 0)
end

-- Everything the bar shows, painted again from what is true now.
function Mover.PaintBar()
	if not bar then return end
	local host = Host()
	bar.title:SetText(host and (type(host.title) == "function" and host.title() or host.title) or "")
	local sel = Mover.Selected()
	if sel and sel.mover then
		local at = sel.mover.where()
		Mover.SetNow(sel, at)
	else
		Mover.SetNow(nil)
	end
	local mode = Mover.GridMode()
	bar.grid:SetText(mode == "bright" and L["Grid: bright"] or mode == "off" and L["Grid: off"] or L["Grid: dim"])
	bar.snap:SetOn(Mover.SnapOn())
	local dirty = Mover.Dirty()
	bar.undo:SetOff(not Mover.CanUndo())
	bar.redo:SetOff(not Mover.CanRedo())
	-- One way out until something moved; then also the way that puts it back.
	bar.discard:SetText(L["Close without saving"])
	bar.done:SetText(L["Done"])
	bar.done:SetOff(false)
	bar.help:SetPicked(help)
	for _, b in ipairs({ bar.sizeLabel, bar.sizeValue, bar.size, bar.back }) do b:Hide() end
	local focus = host and host.focus
	if focus and not wide then return PaintFocus(focus) end
	bar.done:ClearAllPoints()
	bar.done:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -12, -10)
	bar.title:SetTextColor(INK[1], INK[2], INK[3])
	bar.title:ClearAllPoints()
	bar.title:SetPoint("TOPLEFT", bar, "TOPLEFT", 30, -10)
	-- From the first setup: the one thing to do, and the way back.
	if ns.FirstSetup and ns.FirstSetup.dragging then
		bar:SetSize(math.min(620, UIParent:GetWidth() - 30), 60)
		bar.title:SetText(L["Drag the button where you want it"])
		bar.coords:SetWidth(420)
		bar.coords:SetText(L["The mouse wheel makes it bigger or smaller."])
		for _, b in ipairs({ bar.grid, bar.snap, bar.undo, bar.redo, bar.help, bar.hide, bar.legend, bar.discard, bar.show }) do b:Hide() end
		for _, p in ipairs(bar.pills) do p:Hide() end
		for _, b in pairs(bar.extras) do b:Hide() end
		bar.done:SetText(L["Done"])
		bar.done:Show()
		return
	end
	bar.coords:SetWidth(mini and 240 or 330)
	if mini then
		bar:SetSize(math.min(760, UIParent:GetWidth() - 30), 56)
		for _, b in ipairs({ bar.grid, bar.snap, bar.undo, bar.redo, bar.help, bar.hide, bar.legend }) do b:Hide() end
		for _, p in ipairs(bar.pills) do p:Hide() end
		for _, b in pairs(bar.extras) do b:Hide() end
		bar.done:Show()
		bar.discard:Hide()
		bar.show:ClearAllPoints()
		bar.show:SetPoint("RIGHT", bar.done, "LEFT", -6, 0)
		bar.show:Show()
		return
	end
	local screen = UIParent:GetWidth()
	bar:SetWidth(math.min(1000, (type(screen) == "number" and screen or 1000) - 30))
	bar.show:Hide()
	for _, b in ipairs({ bar.grid, bar.snap, bar.undo, bar.redo, bar.help, bar.hide, bar.done }) do b:Show() end
	bar.discard:SetShown(dirty)
	local bottom = PaintPills(-56, LayoutExtras(-56))
	if help then
		bar.legend:ClearAllPoints()
		bar.legend:SetPoint("TOPLEFT", bar, "TOPLEFT", 12, bottom - 4)
		bar.legend:SetPoint("TOPRIGHT", bar, "TOPRIGHT", -12, bottom - 4)
		PaintLegend()
		bar.legend:Show()
		bottom = bottom - 4 - 90
	else
		bar.legend:Hide()
	end
	bar:SetHeight(-bottom + 12)
end
Mover.Repaint = Mover.PaintBar

-- How many of the frames being moved lie under the bar with its foot at `bottom`, in
-- UIParent's units.
local function Covered(bottom)
	local us, w, h = UIParent:GetEffectiveScale(), bar:GetWidth(), bar:GetHeight()
	local left, n = (UIParent:GetWidth() - w) / 2, 0
	for _, e in ipairs(ns.PromptMove and ns.PromptMove.Frames() or {}) do
		local f = e.on and e.frame and e.frame()
		local x1, x2, y1, y2
		if f then x1, x2, y1, y2 = f:GetLeft(), f:GetRight(), f:GetBottom(), f:GetTop() end
		if type(x1) == "number" and type(x2) == "number" and type(y1) == "number" and type(y2) == "number" then
			local k = f:GetEffectiveScale() / us
			if x1 * k < left + w and x2 * k > left and y1 * k < bottom + h and y2 * k > bottom then n = n + 1 end
		end
	end
	return n
end

-- Where the bar stands as a move opens, once every frame of it is up: at the top of
-- the screen, or at its foot when fewer of them are under it there. One the player
-- dragged somewhere stays.
local INSET = 14
function Mover.PlaceBar()
	if not bar or bar.dragged then return end
	local top = Covered(UIParent:GetHeight() - INSET - bar:GetHeight())
	local foot = top > 0 and Covered(INSET) < top
	bar:ClearAllPoints()
	bar:SetPoint(foot and "BOTTOM" or "TOP", UIParent, foot and "BOTTOM" or "TOP", 0, foot and INSET or -INSET)
	bar.toast:ClearAllPoints()
	if foot then
		bar.toast:SetPoint("BOTTOM", bar, "TOP", 0, 8)
	else
		bar.toast:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 36)
	end
end

-- The move opened or closed: the question put away, the whole bar back, nothing said.
function Mover.Quiet()
	mini, wide = false, false
	if ask then ask:Hide() end
	toastToken = toastToken + 1
	if bar then
		bar.toast:Hide()
		bar.status:SetText("")
	end
end

function Mover.Mini(on)
	-- Of a move of one thing, the short bar is what is left.
	if Host() and Host().focus then
		wide = on ~= true
		return Mover.PaintBar()
	end
	mini = on == true
	if not mini and bar then bar.show:Hide() end
	Mover.PaintBar()
end
function Mover.IsMini() return mini end
function Mover.ToggleBar()
	if Host() and Host().focus then return Mover.Mini(wide) end
	Mover.Mini(not mini)
end

---------------------------------------------------------------------------
-- Keep the new places?
---------------------------------------------------------------------------

local function Ask()
	if ask then return ask end
	ask = CreateFrame("Frame", "MannersMoveAsk", UIParent)
	ask:SetAllPoints(UIParent)
	ask:SetFrameStrata("TOOLTIP")
	ask:SetFrameLevel(100)
	ask:EnableMouse(true)
	local dim = Solid(ask, "BACKGROUND", { 0, 0, 0 }, 0.62)
	dim:SetAllPoints(ask)
	local card = CreateFrame("Frame", nil, ask)
	card:SetSize(480, 150)
	card:SetPoint("CENTER", ask, "CENTER", 0, 0)
	card:SetFrameLevel(ask:GetFrameLevel() + 2)
	Plate(card)
	ask.card = card
	ask.title = Text(card, "GameFontHighlightLarge", INK, "LEFT")
	ask.title:SetPoint("TOPLEFT", card, "TOPLEFT", 20, -16)
	ask.title:SetText(L["Keep the new places?"])
	ask.text = Text(card, "GameFontHighlight", SECOND, "LEFT")
	ask.text:SetPoint("TOPLEFT", ask.title, "BOTTOMLEFT", 0, -8)
	ask.text:SetWidth(440)
	ask.text:SetText(L["You moved things since you opened Move. Save them, or put everything back as it was."])
	ask.save = Flat(card, L["Save and close"], 100, function() Mover.Ask(false) local h = Host() if h and h.done then h.done() end end, true)
	ask.save:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 20, 16)
	ask.discard = Flat(card, L["Close without saving"], 100, function() Mover.Ask(false) local h = Host() if h and h.discard then h.discard() end end)
	ask.discard:SetPoint("LEFT", ask.save, "RIGHT", 8, 0)
	ask.keep = Flat(card, L["Keep moving"], 90, function() Mover.Ask(false) end)
	ask.keep:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -20, 16)
	ask:Hide()
	return ask
end

function Mover.Ask(on)
	if on then
		if InCombatLockdown() then return end
		Ask():Show()
	elseif ask then
		ask:Hide()
	end
end
function Mover.AskShown() return ask ~= nil and ask:IsShown() end
function Mover.AskFrame() return ask end

---------------------------------------------------------------------------
-- the place panel
---------------------------------------------------------------------------

local SIDES = {
	{ "left", L["Left"] }, { "right", L["Right"] }, { "above", L["Above"] }, { "under", L["Under"] },
}

-- What is said when a frame is attached beside the buff prompt, and over the guide while
-- one is held there.
local ATTACHED = {
	right = L["Attached to the right of the buff prompt: it moves with it."],
	left = L["Attached to the left of the buff prompt: it moves with it."],
	above = L["Attached above the buff prompt: it moves with it."],
	under = L["Attached under the buff prompt: it moves with it."],
}
local LET_GO = {
	right = L["Let go to attach it to the right of the buff prompt"],
	left = L["Let go to attach it to the left of the buff prompt"],
	above = L["Let go to attach it above the buff prompt"],
	under = L["Let go to attach it under the buff prompt"],
}
function Mover.AttachedText(side) return ATTACHED[side] or "" end
function Mover.LetGoText(side) return LET_GO[side] or "" end

local function Box(parent, label)
	local text = Text(parent, "GameFontHighlightSmall", HINT, "LEFT")
	text:SetText(label)
	local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
	box:SetSize(72, 22)
	box:SetAutoFocus(false)
	box:SetMaxLetters(6)
	box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	box:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
		ns.Guard(GUARD, Mover.ApplyPanel)
	end)
	return text, box
end

local function MakePanel()
	if panel then return panel end
	panel = CreateFrame("Frame", "MannersCardPlace", UIParent)
	panel:SetSize(320, 300)
	panel:SetFrameStrata("TOOLTIP")
	panel:SetFrameLevel(80)
	panel:SetClampedToScreen(true)
	panel:EnableMouse(true)
	Plate(panel)
	panel.title = Text(panel, "GameFontNormal", GOLD, "LEFT")
	panel.title:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -12)
	panel.hint = Text(panel, "GameFontHighlightSmall", HINT, "LEFT")
	panel.hint:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -34)
	panel.hint:SetWidth(292)
	panel.hint:SetWordWrap(true)
	local xl, xb = Box(panel, "X")
	local yl, yb = Box(panel, "Y")
	panel.x, panel.y, panel.xl, panel.yl = xb, yb, xl, yl
	panel.set = Flat(panel, L["Set"], 56, function() Mover.ApplyPanel() end, true)
	panel.set:SetHeight(24)
	panel.close = Flat(panel, "x", 26, function() panel:Hide() end)
	panel.close:SetHeight(24)
	panel.close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -10, -8)
	-- Where it sits (the buff prompt): its presets.
	panel.whereLabel = Text(panel, "GameFontHighlightSmall", SECOND, "LEFT")
	panel.whereLabel:SetText(L["Where it sits"])
	panel.presets = {}
	for i, preset in ipairs(ns.POSITION_PRESETS or {}) do
		local b = Flat(panel, preset.name, 0, function()
			Mover.Checkpoint()
			if ns.ApplyPositionPreset then ns.ApplyPositionPreset(preset.key) end
			if ns.PromptMove then ns.PromptMove.AfterPrompt() end
			Mover.FillPanel()
		end)
		b:SetHeight(26)
		b.key = preset.key
		panel.presets[i] = b
	end
	panel.scaleLabel = Text(panel, "GameFontHighlightSmall", SECOND, "LEFT")
	panel.scaleLabel:SetText(L["Scale"])
	panel.scaleValue = Text(panel, "GameFontHighlightSmall", INK, "RIGHT")
	panel.scale = Slider(panel, function(value)
		local frame = panel.frame
		local spec = frame and frame.mover
		if not (spec and spec.scaleSet) then return end
		Mover.Checkpoint(true)
		spec.scaleSet(value)
		panel.scaleValue:SetText(("%d%%"):format(Round(value * 100)))
		-- Where it is now: a card of the row steps along as it grows.
		local at = spec.where()
		panel.x:SetText(at and tostring(Round(at[1])) or "")
		panel.y:SetText(at and tostring(Round(at[2])) or "")
		Mover.Paint(frame)
	end)
	panel.scale:SetMinMaxValues(0.5, 3)
	panel.scale:SetValueStep(0.05)
	-- Moves with the buff prompt: No, Left, Right, Above, Under.
	panel.attachLabel = Text(panel, "GameFontHighlightSmall", SECOND, "LEFT")
	panel.attachLabel:SetText(L["Moves with the buff prompt"])
	panel.attach = {}
	panel.attach.none = Flat(panel, L["No"], 44, function() Mover.AttachPanel(nil) end)
	panel.attach.none:SetHeight(26)
	for _, s in ipairs(SIDES) do
		local side = s[1]
		panel.attach[side] = Flat(panel, s[2], 48, function() Mover.AttachPanel(side) end)
		panel.attach[side]:SetHeight(26)
		panel.attach[side].side = side
	end
	panel.centre = Flat(panel, L["Centre across the screen"], 0, function() Mover.CentrePanel() end)
	panel.centre:SetHeight(26)
	panel.back = Flat(panel, L["Reset position"], 0, function()
		local frame = panel.frame
		if not (frame and frame.mover.back) then return end
		Mover.Checkpoint()
		frame.mover.back()
		Mover.FillPanel()
		Mover.Paint(frame)
	end)
	panel.back:SetHeight(26)
	panel:Hide()
	return panel
end
Mover.MakePanel = MakePanel
function Mover.Panel() return panel end

local function Row(buttons, x, y, width)
	local cx, cy = x, y
	for _, b in ipairs(buttons) do
		local w = b:GetWidth()
		if cx + w > x + width and cx > x then cx, cy = x, cy - 32 end
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", panel, "TOPLEFT", cx, cy)
		b:Show()
		cx = cx + w + 6
	end
	return cy - 32
end

-- Lays the panel out for the frame it is on and puts that frame's place in it.
function Mover.FillPanel()
	if not panel or not panel.frame then return end
	local frame = panel.frame
	local spec = frame.mover
	filling = true
	panel.title:SetText(spec.name())
	local side = spec.attachGet and spec.attachGet() or nil
	panel.hint:SetText(side and L["Attached to the buff prompt. Setting a place lets it go."] or spec.hint or "")
	local at = spec.where()
	panel.x:SetText(at and tostring(Round(at[1])) or "")
	panel.y:SetText(at and tostring(Round(at[2])) or "")
	local y = -62
	panel.xl:ClearAllPoints()
	panel.xl:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, y)
	panel.x:ClearAllPoints()
	panel.x:SetPoint("TOPLEFT", panel, "TOPLEFT", 20, y - 14)
	panel.yl:ClearAllPoints()
	panel.yl:SetPoint("TOPLEFT", panel, "TOPLEFT", 112, y)
	panel.y:ClearAllPoints()
	panel.y:SetPoint("TOPLEFT", panel, "TOPLEFT", 118, y - 14)
	panel.set:ClearAllPoints()
	panel.set:SetPoint("TOPLEFT", panel, "TOPLEFT", 206, y - 12)
	y = y - 52
	local isPrompt = spec.presets == true
	panel.whereLabel:SetShown(isPrompt)
	local sized = spec.scaleSet ~= nil
	panel.scaleLabel:SetShown(sized)
	panel.scaleValue:SetShown(sized)
	panel.scale:SetShown(sized)
	for _, b in ipairs(panel.presets) do b:SetShown(isPrompt) end
	panel.attachLabel:SetShown(spec.attachSet ~= nil)
	for _, b in pairs(panel.attach) do b:SetShown(spec.attachSet ~= nil) end
	if isPrompt then
		panel.whereLabel:ClearAllPoints()
		panel.whereLabel:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, y)
		local now = ns.CurrentPositionPreset and ns.CurrentPositionPreset() or nil
		for _, b in ipairs(panel.presets) do b:SetPicked(b.key == now) end
		y = Row(panel.presets, 14, y - 18, 292) - 2
	end
	if sized then
		panel.scaleLabel:SetText(isPrompt and L["Scale"] or L["Size"])
		panel.scaleLabel:ClearAllPoints()
		panel.scaleLabel:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, y)
		panel.scaleValue:ClearAllPoints()
		panel.scaleValue:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -14, y)
		panel.scale:ClearAllPoints()
		panel.scale:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, y - 18)
		panel.scale:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -14, y - 18)
		local scale = tonumber(spec.scaleGet()) or 1
		panel.scale:SetMinMaxValues(spec.scaleMin, spec.scaleMax)
		panel.scale:SetValue(scale)
		panel.scaleValue:SetText(("%d%%"):format(Round(scale * 100)))
		y = y - 44
	end
	if spec.attachSet then
		panel.attachLabel:ClearAllPoints()
		panel.attachLabel:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, y)
		local list = { panel.attach.none }
		panel.attach.none:SetPicked(side == nil)
		for _, s in ipairs(SIDES) do
			local b = panel.attach[s[1]]
			local taken = ns.PromptMove.AttachTaken(s[1], spec.id)
			b:SetPicked(side == s[1])
			b:SetOff(taken ~= nil and side ~= s[1])
			list[#list + 1] = b
		end
		y = Row(list, 14, y - 18, 292)
	end
	panel.centre:ClearAllPoints()
	panel.centre:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, y - 4)
	panel.back:ClearAllPoints()
	panel.back:SetPoint("LEFT", panel.centre, "RIGHT", 6, 0)
	panel.back:SetText(spec.backLabel or L["Reset position"])
	panel.centre:SetShown(spec.targets ~= nil)
	panel.back:SetShown(spec.back ~= nil)
	panel:SetHeight(-y + 44)
	filling = false
end

-- The typed place, as a drop: just clear of what it would sit on (and no longer attached).
function Mover.ApplyPanel()
	if not panel or not panel.frame or InCombatLockdown() then return false end
	local x, y = tonumber(panel.x:GetText()), tonumber(panel.y:GetText())
	if not (x and y) then
		Mover.Say(L["Type a number in X and in Y."])
		return false
	end
	local frame = panel.frame
	Mover.Checkpoint()
	Mover.Detach(frame)
	local _, onto = frame.mover.save(x, y)
	Mover.Say(onto and L["Moved just clear of %s: a card under another can't be clicked in a fight."]:format(onto) or "")
	Mover.Select(frame)
	Mover.FillPanel()
	Mover.PaintBar()
	return true
end

function Mover.AttachPanel(side)
	local frame = panel and panel.frame
	local spec = frame and frame.mover
	if not (spec and spec.attachSet) or InCombatLockdown() then return end
	Mover.Checkpoint()
	if side == nil then
		Mover.Detach(frame)
		Mover.Say(L["No longer attached to the buff prompt."])
	else
		spec.attachSet(side)
		Mover.Say(Mover.AttachedText(side))
	end
	Mover.FillPanel()
	Mover.Paint(frame)
	Mover.PaintBar()
end

-- Centre across the screen: the screen's middle on x, the height kept.
function Mover.CentrePanel()
	local frame = panel and panel.frame
	local spec = frame and frame.mover
	if not spec or InCombatLockdown() then return end
	local _, _, centre = spec.targets()
	local at = spec.where()
	if not (centre and at) then return end
	Mover.Checkpoint()
	Mover.Detach(frame)
	spec.save(centre[1], at[2])
	Mover.Say(L["%s is centred across the screen."]:format(spec.name()))
	Mover.FillPanel()
	Mover.Paint(frame)
	Mover.PaintBar()
end

-- Beside the frame it is for (the right, else the left), kept on the screen.
function Mover.OpenPanel(frame)
	if not frame or InCombatLockdown() then return end
	local p = MakePanel()
	p.frame = frame
	Mover.Select(frame)
	Mover.FillPanel()
	p:ClearAllPoints()
	p:SetPoint("TOPLEFT", frame, "TOPRIGHT", 14, 0)
	p:Show()
	local right, sw = p:GetRight(), UIParent:GetWidth()
	if type(right) == "number" and type(sw) == "number" and right > sw - 4 then
		p:ClearAllPoints()
		p:SetPoint("TOPRIGHT", frame, "TOPLEFT", -14, 0)
	end
	-- Left where it came up: hung on the frame, the size slider would slide away from the
	-- pointer as the frame it sizes grows.
	local left, top = p:GetLeft(), p:GetTop()
	if type(left) == "number" and type(top) == "number" then
		p:ClearAllPoints()
		p:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
	end
end
