-- Manners -- the move tools, and moving the buff prompt with them.
--
-- ns.Mover is the one set of tools every "move it where you want it" mode uses,
-- out of a fight only:
--
--   bar      the bar at the top of the screen (MoveBar.lua): what is moved, Grid
--            (dim, bright, off), Snap, Undo and Redo, the host's own buttons, Save and
--            close and Close without saving. It can be dragged out of the way.
--   grid     a light grid drawn from the middle of the screen, behind the UI, brighter
--            round the pointer.
--   movers   a frame made a mover (Dress) wears an outline, and its name while it is
--            picked or under the pointer; the host says what it is, where it sits, what
--            it snaps to and how a place is kept.
--   snap     a drag snaps to other boxes' edges and centres (or just beside them,
--            a gap apart), to the screen's edges and middle, then to the grid; a guide
--            line says what it snapped to. Alt held drags freely, Shift one way only.
--   attach   a frame dropped in the slot beside the buff prompt (left, right, above,
--            under) is attached: it moves with the prompt (the host's attachSet).
--   undo     every change made here is one step (Checkpoint): Undo, Redo, and what was
--            there at the start comes back with Close without saving. What is kept is
--            written as it is made, so a fight's start ends the move with it kept.
--   keys     the arrow keys nudge the mover last clicked (or the one under the
--            pointer) a point, ten with Shift; Ctrl Z and Ctrl Y undo and redo; H puts
--            the bar away; Escape asks to keep the new places once something moved,
--            else ends the move. Only those keys are taken, and only while the move is
--            up: every other key goes on to the game.
--   size     the mouse wheel over a mover whose spec has a size (scaleGet, scaleSet)
--            makes it bigger or smaller, a twentieth a notch; the panel has its slider.
--   panel    a right-click on a mover: its place typed in, its own choices.
--
-- A HOST is the mode using the tools: { title, how(), done(), discard(), guard,
-- refresh(), closed(), extras = { { key, text, width, func } } }. A MOVER's SPEC, given
-- to Dress, is { name(), where() -> {x, y}, size() -> W, H, origin() -> px, py,
-- targets() -> boxes, screen, centre, canDrag(), hit() -> fn, nudgeHit() -> fn,
-- save(x, y) -> ok, onto, restore(), back(), backLabel, hint, place(frame, x, y),
-- follow(frame), closeClick(), id, attachGet() -> side, attachSet(side), scaleGet(),
-- scaleSet(value), scaleMin, scaleMax,
-- promptBox() -> { cx, cy, hw, hh } }: places are in points from origin(), a box is
-- { cx, cy, hw, hh, name }. The grid and snap switches are moments.moveGrid (with
-- moments.moveGridBright) and moments.moveSnap, shared by every host. What a host
-- keeps is a TRACKER: Mover.Track({ get() -> data, set(data) }), so one step of
-- undo is every tracker's data.
--
-- COMBAT: a fight's start ends the move before the lockdown (PromptMove.Close here,
-- the cards' own in Modules/Combat): the keys are let go, the drag dropped unsaved,
-- everything hidden. SetPropagateKeyboardInput is never called in a fight, and
-- Lua writes nothing on a secure frame under the lockdown.
--
-- The second half of this file is the one move mode every Move control opens
-- (PromptMove): the buff prompt unlocked is the move, Done locks it, and the combat
-- cards, the fight buttons and the consumables button join it as providers.

local _, ns = ...
local L = ns.L
local Prompt = ns.Prompt
local R = Prompt.regions
local InCombatLockdown = _G.InCombatLockdown
local GetTime = _G.GetTime

local Mover = {}
ns.Mover = Mover

-- How near a snap takes hold, a box's gap beside another, the grid's spacing,
-- and a nudge: a point, ten with Shift.
local SNAP, GAP, GRID, STEP, BIG, EDGE = 8, 6, 32, 1, 10, 8
Mover.SNAP, Mover.GAP, Mover.GRID, Mover.STEP, Mover.BIG, Mover.EDGE = SNAP, GAP, GRID, STEP, BIG, EDGE
local GOLD = { 0.937, 0.776, 0.424 }
local GREEN = { 0.647, 0.867, 0.62 }
local GUARD = "move tools"

local open, host
local selected, hovered, drag
local grid, guides, keys, driver
local movers = {}

local function Saved()
	local db = ns.db and ns.db.profile
	return db and type(db.moments) == "table" and db.moments or {}
end
function Mover.GridOn() return Saved().moveGrid ~= false end
function Mover.SnapOn() return Saved().moveSnap ~= false end
-- The grid is dim (what it always was), bright, or off.
function Mover.GridMode()
	if not Mover.GridOn() then return "off" end
	return Saved().moveGridBright == true and "bright" or "dim"
end
local function Round(v) return math.floor(v + 0.5) end

-- Said at the foot of the screen (MoveBar.lua).
local function Say(text)
	if Mover.Say then Mover.Say(text) end
end

---------------------------------------------------------------------------
-- snapping: pure, in the host's units from its origin
---------------------------------------------------------------------------

-- One axis. v is the box's centre, half its half size; a box is { cx, cy, hw, hh }
-- (i = 1 for x, 2 for y); centre the screen's middle on this axis. The nearest of:
-- an edge or the centre lined up with a box's, an edge a gap beside a box, the
-- screen's middle; else, with the grid on, an edge or the centre on a grid line.
-- Returns where the centre goes and the line to draw (nil for none).
local function Axis(v, half, boxes, i, centre, gridOn, edges)
	local best, bestD, line, why
	local function Try(o, t, shown, label)
		local d = math.abs(v + o - t)
		if d <= SNAP and (not bestD or d < bestD) then best, bestD, line, why = t - o, d, shown, label end
	end
	for _, b in ipairs(boxes) do
		local c, h, name = b[i], b[i + 2], b[5]
		local with = name and L["Lined up with %s"]:format(name) or nil
		Try(-half, c - h, c - h, with)
		Try(0, c, c, with)
		Try(half, c + h, c + h, with)
		Try(-half, c + h + GAP, c + h + GAP, name and (i == 1 and L["Beside %s"] or L["Just above %s"]):format(name) or nil)
		Try(half, c - h - GAP, c - h - GAP, name and (i == 1 and L["Beside %s"] or L["Just under %s"]):format(name) or nil)
	end
	if centre then
		Try(-half, centre, centre, L["Middle of the screen"])
		Try(0, centre, centre, L["Middle of the screen"])
		Try(half, centre, centre, L["Middle of the screen"])
	end
	-- The screen's own edges, a margin in (edges = { left, right, bottom, top } in these units).
	if edges then
		local lo, hi = edges[i * 2 - 1], edges[i * 2]
		Try(-half, lo + EDGE, lo + EDGE, i == 1 and L["Near the left edge"] or L["Near the bottom edge"])
		Try(half, hi - EDGE, hi - EDGE, i == 1 and L["Near the right edge"] or L["Near the top edge"])
	end
	if best then return best, line, why end
	if gridOn and centre then
		Try(-half, centre + Round((v - half - centre) / GRID) * GRID, nil)
		Try(0, centre + Round((v - centre) / GRID) * GRID, nil)
		Try(half, centre + Round((v + half - centre) / GRID) * GRID, nil)
	end
	if best then return best, nil end
	return v, nil
end

-- Where a W x H box dragged to x, y lands, and the guide lines (nil, nil for none), each
-- with the words for what it snapped to. centre is { x, y } of the screen's middle, nil
-- where the client cannot say; edges the screen's { left, right, bottom, top }.
function Mover.Snap(x, y, W, H, boxes, centre, gridOn, edges)
	local gx, gy, wx, wy
	x, gx, wx = Axis(x, W / 2, boxes, 1, centre and centre[1], gridOn, edges)
	y, gy, wy = Axis(y, H / 2, boxes, 2, centre and centre[2], gridOn, edges)
	return x, y, gx, gy, wx, wy
end

---------------------------------------------------------------------------
-- the movers' look
---------------------------------------------------------------------------

local function Edge(art, a, b)
	local t = art:CreateTexture(nil, "OVERLAY")
	t:SetPoint(a, art, a, 0, 0)
	t:SetPoint(b, art, b, 0, 0)
	return t
end

-- A plain outlined box with a name over it, on `frame` (a mover or a host's own
-- outline): fill, four 1-point edges, name and place.
local function Outline(frame)
	local art = CreateFrame("Frame", nil, frame)
	art:SetAllPoints(frame)
	art.fill = art:CreateTexture(nil, "BACKGROUND")
	art.fill:SetAllPoints(art)
	art.edges = { Edge(art, "TOPLEFT", "TOPRIGHT"), Edge(art, "BOTTOMLEFT", "BOTTOMRIGHT"),
		Edge(art, "TOPLEFT", "BOTTOMLEFT"), Edge(art, "TOPRIGHT", "BOTTOMRIGHT") }
	art.edges[1]:SetHeight(1)
	art.edges[2]:SetHeight(1)
	art.edges[3]:SetWidth(1)
	art.edges[4]:SetWidth(1)
	art.name = art:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	art.name:SetPoint("BOTTOMLEFT", art, "TOPLEFT", 1, 3)
	art.where = art:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	art.where:SetPoint("BOTTOMRIGHT", art, "TOPRIGHT", -1, 3)
	art:Hide()
	return art
end
Mover.Outline = Outline

local function Colour(art, r, g, b, a, fill)
	for _, t in ipairs(art.edges) do t:SetColorTexture(r, g, b, a) end
	art.fill:SetColorTexture(r, g, b, fill)
end
Mover.Colour = Colour

local function Where(frame)
	local spec = frame.mover
	return spec and spec.where()
end

local function SizeOf(frame)
	local spec = frame.mover
	if spec and spec.size then
		local w, h = spec.size()
		if w then return w, h end
	end
	return frame:GetWidth(), frame:GetHeight()
end

-- Gold at rest (stronger and thicker picked, brighter under the pointer), green while a
-- frame is held over the slot beside the buff prompt (the prompt glows), red over what
-- it may not sit on. The name shows only on the frame that is picked or under the pointer.
local function Paint(frame)
	local art = frame.moverArt
	if not art then return end
	local wrong = (drag and drag.frame == frame and drag.onto ~= nil) or (frame.flashUntil and GetTime() < frame.flashUntil)
	local lit = frame == selected or frame == hovered or (drag and drag.frame == frame)
	if wrong then
		Colour(art, 1, 0.25, 0.2, 1, 0.18)
	elseif frame.glow then
		Colour(art, GREEN[1], GREEN[2], GREEN[3], 1, 0.16)
	elseif frame == selected then
		Colour(art, GOLD[1], GOLD[2], GOLD[3], 1, 0.14)
	elseif frame == hovered then
		Colour(art, GOLD[1], GOLD[2], GOLD[3], 0.85, 0.08)
	else
		Colour(art, GOLD[1], GOLD[2], GOLD[3], 0.5, 0.03)
	end
	local thick = (frame == selected or frame.glow) and 2 or 1
	art.edges[1]:SetHeight(thick)
	art.edges[2]:SetHeight(thick)
	art.edges[3]:SetWidth(thick)
	art.edges[4]:SetWidth(thick)
	art.name:SetShown(lit and true or false)
	local at = drag and drag.frame == frame and { drag.x, drag.y } or Where(frame)
	if at and (frame == selected or (drag and drag.frame == frame)) then
		art.where:SetText(("%d, %d"):format(Round(at[1]), Round(at[2])))
	else
		art.where:SetText("")
	end
	if frame == selected and Mover.SetNow then Mover.SetNow(frame, at) end
end
Mover.Paint = Paint

local function Select(frame)
	local was = selected
	selected = frame
	if was and was ~= frame then Paint(was) end
	if frame then Paint(frame) end
	if not frame and Mover.SetNow then Mover.SetNow(nil) end
	if Mover.PaintBar and open then Mover.PaintBar() end
end
Mover.Select = Select
function Mover.Selected() return selected end
function Mover.Deselect(frame)
	if selected == frame then selected = nil end
end

---------------------------------------------------------------------------
-- the grid and the guides
---------------------------------------------------------------------------

local function Line(parent, layer)
	local t = parent:CreateTexture(nil, layer or "BACKGROUND")
	t:Hide()
	return t
end

local function Vertical(t, parent, x)
	t:ClearAllPoints()
	t:SetPoint("TOPLEFT", parent, "TOPLEFT", x, 0)
	t:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", x, 0)
	t:SetWidth(1)
	t:Show()
end

local function Horizontal(t, parent, y)
	t:ClearAllPoints()
	t:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, y)
	t:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, y)
	t:SetHeight(1)
	t:Show()
end

-- Lines every GRID points out from the middle of the screen, the middle ones
-- brighter: gold, dim (the usual) or bright. Drawn again only when the screen's size or
-- the brightness changed. While a move is up the lines round the pointer light up.
local LitStep

local function Shade(middle)
	local bright = Saved().moveGridBright == true
	return middle and (bright and 0.5 or 0.3) or (bright and 0.2 or 0.08)
end

local function DrawGrid()
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	if type(sw) ~= "number" or type(sh) ~= "number" or sw <= 0 or sh <= 0 then return end
	if not grid then
		grid = CreateFrame("Frame", "MannersCardGrid", UIParent)
		grid:SetAllPoints(UIParent)
		grid:SetFrameStrata("BACKGROUND")
		grid:EnableMouse(false)
		grid.lines = {}
		grid.lit = {}
		grid:SetScript("OnUpdate", function() LitStep() end)
		grid:Hide()
	end
	local bright = Saved().moveGridBright == true
	if grid.w == sw and grid.h == sh and grid.bright == bright then return end
	grid.w, grid.h, grid.bright = sw, sh, bright
	for _, t in ipairs(grid.lines) do t:Hide() end
	local used = 0
	local function Put(vertical, at, middle)
		used = used + 1
		local t = grid.lines[used]
		if not t then
			t = Line(grid)
			grid.lines[used] = t
		end
		if vertical then Vertical(t, grid, at) else Horizontal(t, grid, at) end
		t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], Shade(middle))
	end
	local cx, cy = sw / 2, sh / 2
	for k = 0, math.ceil(cx / GRID) do
		Put(true, cx + k * GRID, k == 0)
		if k > 0 then Put(true, cx - k * GRID, false) end
	end
	for k = 0, math.ceil(cy / GRID) do
		Put(false, cy + k * GRID, k == 0)
		if k > 0 then Put(false, cy - k * GRID, false) end
	end
	grid.used = used
end

local GUIDE = { 0.965, 0.824, 0.478 }

local function Guides(gx, gy, px, py, wx, wy, attach, d)
	if not guides then
		if gx == nil and gy == nil then return end
		guides = CreateFrame("Frame", nil, UIParent)
		guides:SetAllPoints(UIParent)
		guides:SetFrameStrata("TOOLTIP")
		guides:EnableMouse(false)
		guides.x, guides.y = Line(guides, "OVERLAY"), Line(guides, "OVERLAY")
		guides.xb, guides.yb = guides:CreateTexture(nil, "ARTWORK"), guides:CreateTexture(nil, "ARTWORK")
		guides.xl = guides:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		guides.yl = guides:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		for _, key in ipairs({ "xb", "yb" }) do guides[key]:Hide() end
		for _, key in ipairs({ "xl", "yl" }) do guides[key]:SetTextColor(0.13, 0.1, 0.06) end
	end
	local c = attach and GREEN or GUIDE
	guides.x:SetColorTexture(c[1], c[2], c[3], 0.9)
	guides.y:SetColorTexture(c[1], c[2], c[3], 0.9)
	if gx and px then Vertical(guides.x, guides, px + gx) else guides.x:Hide() end
	if gy and py then Horizontal(guides.y, guides, py + gy) else guides.y:Hide() end
	guides.gx, guides.gy = gx, gy
	-- The words for what it snapped to, by the line: under the frame for a vertical line,
	-- past its right edge for a horizontal one.
	local function Label(fs, bg, show, text, point, x, y)
		if show and text and text ~= "" then
			fs:ClearAllPoints()
			fs:SetPoint(point, guides, "BOTTOMLEFT", x, y)
			fs:SetText(text)
			bg:SetColorTexture(c[1], c[2], c[3], 1)
			bg:ClearAllPoints()
			bg:SetPoint("TOPLEFT", fs, "TOPLEFT", -5, 3)
			bg:SetPoint("BOTTOMRIGHT", fs, "BOTTOMRIGHT", 5, -3)
			fs:Show()
			bg:Show()
		else
			fs:SetText("")
			fs:Hide()
			bg:Hide()
		end
	end
	local on = d ~= nil and px ~= nil
	local lowest = on and (py + d.y - d.H / 2 - 12) or 0
	Label(guides.xl, guides.xb, gx and on, attach and Mover.LetGoText(attach) or wx, "TOPLEFT",
		(px or 0) + (gx or 0) + 8, lowest)
	Label(guides.yl, guides.yb, gy and on and not attach, wy, "BOTTOMLEFT",
		(px or 0) + (d and (d.x + d.W / 2 + 14) or 0), (py or 0) + (gy or 0) + 5)
end
function Mover.Grid() return grid end

function Mover.Guides()
	if not guides then return nil, nil end
	return guides.gx, guides.gy
end

-- The words by the guide lines, for what each snapped to (nil where none is shown).
function Mover.GuideWords()
	if not guides then return nil, nil end
	return guides.xl:IsShown() and guides.xl:GetText() or nil, guides.yl:IsShown() and guides.yl:GetText() or nil
end

---------------------------------------------------------------------------
-- dragging
---------------------------------------------------------------------------

local function Cursor()
	local get = _G.GetCursorPosition
	if type(get) ~= "function" then return nil end
	local x, y = get()
	local s = UIParent:GetEffectiveScale()
	if type(x) ~= "number" or type(y) ~= "number" or type(s) ~= "number" or s <= 0 then return nil end
	return x / s, y / s
end

-- The lines round the pointer, lit while a move is up: segments of the grid's own lines
-- that fade out from the pointer. Out of a move, or with the grid off, none.
local LIT = 150
function LitStep()
	local g = grid
	if not g then return end
	local cx, cy
	if open and Mover.GridMode() ~= "off" then cx, cy = Cursor() end
	if not cx then
		if g.litOn then
			for _, t in ipairs(g.lit) do t:Hide() end
			g.litOn, g.lx, g.ly = false, nil, nil
		end
		return
	end
	if g.lx == cx and g.ly == cy and g.litOn then return end
	g.lx, g.ly, g.litOn = cx, cy, true
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	if type(sw) ~= "number" or type(sh) ~= "number" then return end
	local mx, my = sw / 2, sh / 2
	local used = 0
	local function Seg(vertical, at, centre)
		used = used + 1
		local t = g.lit[used]
		if not t then
			t = Line(g, "ARTWORK")
			g.lit[used] = t
		end
		local fade = 1 - math.abs(at - centre) / LIT
		t:ClearAllPoints()
		if vertical then
			t:SetPoint("BOTTOMLEFT", g, "BOTTOMLEFT", at, math.max(0, cy - LIT))
			t:SetSize(1, math.min(sh, cy + LIT) - math.max(0, cy - LIT))
		else
			t:SetPoint("BOTTOMLEFT", g, "BOTTOMLEFT", math.max(0, cx - LIT), at)
			t:SetSize(math.min(sw, cx + LIT) - math.max(0, cx - LIT), 1)
		end
		t:SetColorTexture(0.965, 0.824, 0.478, 0.5 * fade)
		t:Show()
	end
	for k = math.ceil((cx - LIT - mx) / GRID), math.floor((cx + LIT - mx) / GRID) do
		local at = mx + k * GRID
		if at >= 0 and at <= sw then Seg(true, at, cx) end
	end
	for k = math.ceil((cy - LIT - my) / GRID), math.floor((cy + LIT - my) / GRID) do
		local at = my + k * GRID
		if at >= 0 and at <= sh then Seg(false, at, cy) end
	end
	for i = used + 1, #g.lit do g.lit[i]:Hide() end
end

-- Where a mover is put at x, y in UIParent's units (its own way, or its centre there).
local function Put(frame, ax, ay)
	local spec = frame.mover
	if spec and spec.place then return spec.place(frame, ax, ay) end
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", ax, ay)
end

-- Where the drag has the mover now, snapped and kept on the screen.
local function Step()
	local d = drag
	if not d then return end
	if InCombatLockdown() then return Mover.Cancel() end
	local x, y
	local cx, cy
	if d.cursor then cx, cy = Cursor() end
	if cx then
		x, y = cx + d.dx - d.px, cy + d.dy - d.py
		-- Shift: one way only, the way the pointer has gone further.
		if IsShiftKeyDown and IsShiftKeyDown() then
			d.lock = math.abs(x - d.x0) >= math.abs(y - d.y0) and "x" or "y"
			if d.lock == "x" then y = d.y0 else x = d.x0 end
		else
			d.lock = nil
		end
	else
		-- No pointer to follow (the frame was moved for us): where it is now.
		local fx, fy = d.frame:GetCenter()
		if type(fx) ~= "number" or type(fy) ~= "number" then return end
		x, y = fx - d.px, fy - d.py
	end
	local gx, gy, wx, wy
	local snapped = Mover.SnapOn() and not (IsAltKeyDown and IsAltKeyDown())
	if snapped then
		x, y, gx, gy, wx, wy = Mover.Snap(x, y, d.W, d.H, d.boxes, d.centre, open and Mover.GridOn(), d.screen)
		-- One way only: the other way stays where the drag began, and its line is not drawn.
		if d.lock == "x" then y, gy = d.y0, nil elseif d.lock == "y" then x, gx = d.x0, nil end
	end
	local s = d.screen
	if s then
		x = math.max(s[1] + d.W / 2, math.min(s[2] - d.W / 2, x))
		y = math.max(s[3] + d.H / 2, math.min(s[4] - d.H / 2, y))
	end
	d.x, d.y = x, y
	if cx then Put(d.frame, d.px + x, d.py + y) end
	-- Over the slot beside the buff prompt: let go to attach it (the prompt glows).
	local side = snapped and not d.lock and d.spec.attachSet and d.spec.promptBox and Mover.AttachSide(x, y, d.W, d.H, d.spec.promptBox()) or nil
	if side and d.spec.id and Mover.AttachTaken and Mover.AttachTaken(side, d.spec.id) then side = nil end
	d.attach = side
	if Mover.OnAttachHint then Mover.OnAttachHint(side) end
	Guides(gx, gy, d.px, d.py, wx, wy, side, d)
	if d.hit then d.onto = d.hit(x, y) end
	Paint(d.frame)
end
Mover.Step = Step

local function DragStart(self)
	local spec = self.mover
	if drag or InCombatLockdown() or not (spec and spec.canDrag()) then return end
	local at = spec.where()
	local px, py = spec.origin()
	if not (at and px) then return end
	local W, H = SizeOf(self)
	local boxes, screen, centre = spec.targets()
	local cx, cy = Cursor()
	-- Picked up from beside the buff prompt: it lets go (where it sits stays its own place).
	local was = spec.attachGet and spec.attachGet() or nil
	drag = { frame = self, spec = spec, px = px, py = py, x = at[1], y = at[2], W = W, H = H,
		x0 = at[1], y0 = at[2], was = was, snap = Mover.Snapshot(),
		boxes = boxes, screen = screen, centre = centre, cursor = cx ~= nil,
		dx = cx and (px + at[1] - cx) or 0, dy = cy and (py + at[2] - cy) or 0,
		hit = spec.hit and spec.hit() or nil }
	Select(self)
	local panel = Mover.Panel()
	if panel then panel:Hide() end
	Put(self, px + at[1], py + at[2])
	if spec.follow then spec.follow(self) end
	if not driver then
		driver = CreateFrame("Frame")
		driver:SetScript("OnUpdate", Step)
	end
	driver:Show()
end

-- The drop: kept where it landed (a card just clear of what it would sit on).
local function DragStop(self)
	if not (drag and drag.frame == self) then return end
	Step()
	local d = drag
	if not d then return end
	drag = nil
	if driver then driver:Hide() end
	Guides(nil, nil)
	if Mover.OnAttachHint then Mover.OnAttachHint(nil) end
	if InCombatLockdown() then return end
	-- A press that never moved the frame is a click, not a change.
	if d.x == d.x0 and d.y == d.y0 and not d.attach then
		-- What was hung on the handle for the drag goes back where it was.
		if d.spec.follow and d.spec.restore then d.spec.restore() end
		Paint(self)
		return
	end
	Mover.Push(d.snap)
	if d.attach then
		d.spec.attachSet(d.attach)
		Say(Mover.AttachedText(d.attach))
		Paint(self)
		return
	end
	if d.was then Mover.Detach(self, d.x, d.y) end
	local _, onto = d.spec.save(d.x, d.y)
	if onto then
		Say(L["Moved just clear of %s: a card under another can't be clicked in a fight."]:format(onto))
	elseif d.was then
		Say(L["No longer attached to the buff prompt."])
	end
	Paint(self)
end

-- A drag let go of unsaved (a fight, the move ended): everything goes back to its place.
function Mover.Cancel()
	local d = drag
	drag = nil
	if driver then driver:Hide() end
	Guides(nil, nil)
	if Mover.OnAttachHint then Mover.OnAttachHint(nil) end
	if d and not InCombatLockdown() and d.spec.restore then d.spec.restore() end
end
function Mover.Dragging() return drag ~= nil end

---------------------------------------------------------------------------
-- nudging and typed places
---------------------------------------------------------------------------

local function Flash(frame)
	frame.flashUntil = GetTime() + 0.6
	Paint(frame)
	local timer = _G.C_Timer
	if type(timer) == "table" and type(timer.After) == "function" then
		timer.After(0.65, function() Paint(frame) end)
	end
end

-- A mover moved by dx, dy points. Never onto what it may not sit on, nor off the
-- screen: it stays and says why.
function Mover.Nudge(frame, dx, dy)
	local spec = frame and frame.mover
	if not spec or InCombatLockdown() then return false end
	local at = spec.where()
	if not at then return false end
	local x, y = at[1] + dx, at[2] + dy
	local onto = (spec.nudgeHit())(x, y)
	if onto ~= nil then
		Flash(frame)
		Say(L["It can't go there: it would sit on %s."]:format(onto or L["the edge of the screen"]))
		return false
	end
	-- A run of nudges is one step of undo.
	Mover.Checkpoint(true)
	local was = Mover.Detach(frame)
	spec.save(x, y)
	Say(was and L["No longer attached to the buff prompt."] or "")
	Paint(frame)
	local panel = Mover.Panel()
	if panel and panel:IsShown() and panel.frame == frame then Mover.FillPanel() end
	if Mover.PaintBar then Mover.PaintBar() end
	return true
end

local ARROWS = { UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }

-- The move's keys: the arrows, Ctrl Z and Ctrl Y, H and Escape, nothing else; never in a
-- fight, and only while the move is up (the frame takes the keyboard when it opens and
-- lets go when it closes).
local function KeyDown(self, key)
	if InCombatLockdown() then return end
	if key == "ESCAPE" then
		self:SetPropagateKeyboardInput(false)
		local panel = Mover.Panel()
		if Mover.AskShown() then
			-- The question is asked: Escape keeps moving.
			Mover.Ask(false)
		elseif panel and panel:IsShown() then
			panel:Hide()
		elseif Mover.Dirty() then
			Mover.Ask(true)
		elseif host and host.done then
			ns.Guard(host.guard or GUARD, host.done)
		end
		return
	end
	-- Asked "Keep the new places?": only its buttons and Escape answer.
	if Mover.AskShown() then
		self:SetPropagateKeyboardInput(true)
		return
	end
	local ctrl = IsControlKeyDown and IsControlKeyDown()
	if ctrl and (key == "Z" or key == "Y") then
		self:SetPropagateKeyboardInput(false)
		local shift = IsShiftKeyDown and IsShiftKeyDown()
		if key == "Y" or shift then Mover.Redo() else Mover.Undo() end
		return
	end
	if key == "H" and not ctrl and not (IsAltKeyDown and IsAltKeyDown()) then
		self:SetPropagateKeyboardInput(false)
		if Mover.ToggleBar then Mover.ToggleBar() end
		return
	end
	local arrow = ARROWS[key]
	local target = selected or hovered
	if arrow and target and not drag then
		self:SetPropagateKeyboardInput(false)
		local step = (IsShiftKeyDown and IsShiftKeyDown()) and BIG or STEP
		ns.Guard(GUARD, Mover.Nudge, target, arrow[1] * step, arrow[2] * step)
		return
	end
	self:SetPropagateKeyboardInput(true)
end
Mover.KeyDown = KeyDown

local function Keys()
	if keys then return keys end
	keys = CreateFrame("Frame", "MannersCardMoveKeys", UIParent)
	keys:SetScript("OnKeyDown", KeyDown)
	keys:SetScript("OnKeyUp", function(self)
		if not InCombatLockdown() then self:SetPropagateKeyboardInput(true) end
	end)
	keys:Hide()
	return keys
end
function Mover.Keys() return keys end

---------------------------------------------------------------------------
-- undo, redo, and what comes back when the move is closed without saving
---------------------------------------------------------------------------

local trackers = {}
local undo, redo, base = {}, {}, nil
local lastStep

-- A TRACKER is what a host keeps: get() the data now (a copy), set(data) put back, with
-- whatever it takes to show it. The first is the buff prompt's own (PromptMove).
function Mover.Track(t)
	trackers[#trackers + 1] = t
end

function Mover.Snapshot()
	local snap = {}
	for i, t in ipairs(trackers) do snap[i] = t.get() end
	return snap
end

local function Restore(snap)
	if InCombatLockdown() or not snap then return end
	for i, t in ipairs(trackers) do
		if snap[i] ~= nil then ns.Guard(GUARD, t.set, snap[i]) end
	end
	for _, frame in ipairs(movers) do Paint(frame) end
	local panel = Mover.Panel()
	if panel and panel:IsShown() then Mover.FillPanel() end
	if Mover.PaintBar then Mover.PaintBar() end
end

-- `snap` (what was there before) joins the steps that can be undone; what was undone
-- and not redone is forgotten.
function Mover.Push(snap)
	undo[#undo + 1] = snap
	if #undo > 60 then table.remove(undo, 1) end
	redo = {}
	if Mover.PaintBar and open then Mover.PaintBar() end
end

-- Before a change is made: what is there now becomes a step. `run`: a run of changes
-- (a nudge, the scale slider) within a second is one step.
function Mover.Checkpoint(run)
	if InCombatLockdown() or not open then return end
	local now = GetTime()
	if run and lastStep and now - lastStep < 0.9 then
		lastStep = now
		return
	end
	lastStep = run and now or nil
	Mover.Push(Mover.Snapshot())
end

function Mover.Undo()
	if #undo == 0 or InCombatLockdown() then return false end
	redo[#redo + 1] = Mover.Snapshot()
	lastStep = nil
	Restore(table.remove(undo))
	return true
end

function Mover.Redo()
	if #redo == 0 or InCombatLockdown() then return false end
	undo[#undo + 1] = Mover.Snapshot()
	lastStep = nil
	Restore(table.remove(redo))
	return true
end

function Mover.Dirty() return #undo > 0 end
function Mover.CanUndo() return #undo > 0 end
function Mover.CanRedo() return #redo > 0 end

-- Everything as it was when the move opened (Close without saving).
function Mover.Revert()
	if not base or InCombatLockdown() then return false end
	undo, redo, lastStep = {}, {}, nil
	Restore(base)
	return true
end

-- A frame that moves with the buff prompt lets go, keeping where it sits as its own
-- place. True when it was attached.
function Mover.Detach(frame)
	local spec = frame and frame.mover
	if spec and spec.attachGet and spec.attachGet() ~= nil then
		spec.attachSet(nil)
		return true
	end
	return false
end

-- Which side of the buff prompt a W x H box centred at x, y sits on, when it sits in the
-- slot a gap beside it exactly; box is the prompt's { cx, cy, hw, hh }.
function Mover.AttachSide(x, y, W, H, box)
	if not box then return nil end
	local cx, cy, hw, hh = box[1], box[2], box[3], box[4]
	local slots = {
		right = { cx + hw + GAP + W / 2, cy }, left = { cx - hw - GAP - W / 2, cy },
		above = { cx, cy + hh + GAP + H / 2 }, under = { cx, cy - hh - GAP - H / 2 },
	}
	for side, at in pairs(slots) do
		if math.abs(x - at[1]) <= 2 and math.abs(y - at[2]) <= 2 then return side end
	end
	return nil
end

-- The bar's Grid button: dim, bright, off, dim. Snap flips.
function Mover.CycleGrid()
	local db = ns.db and ns.db.profile
	if not (db and type(db.moments) == "table") then return end
	local m = db.moments
	if m.moveGrid == false then
		m.moveGrid, m.moveGridBright = true, nil
	elseif m.moveGridBright == true then
		m.moveGrid, m.moveGridBright = false, nil
	else
		m.moveGridBright = true
	end
	if host and host.refresh then host.refresh() end
	if ns.RefreshOptionsDisplay then ns.Guard("options repaint", ns.RefreshOptionsDisplay) end
end

function Mover.Toggle(field)
	local db = ns.db and ns.db.profile
	if not (db and type(db.moments) == "table") then return end
	db.moments[field] = db.moments[field] == false
	if host and host.refresh then host.refresh() end
	if ns.RefreshOptionsDisplay then ns.Guard("options repaint", ns.RefreshOptionsDisplay) end
end

---------------------------------------------------------------------------
-- the movers and the mode
---------------------------------------------------------------------------

-- A mover's mouse and wheel, on while it can be moved. Out of a fight only, as every
-- change to a mover is.
function Mover.Mouse(frame, on)
	frame:EnableMouse(on)
	frame:EnableMouseWheel(on and frame.mover ~= nil and frame.mover.scaleSet ~= nil)
end

-- A mover made bigger or smaller, by `steps` twentieths; true when it could be.
function Mover.Resize(frame, steps)
	local spec = frame and frame.mover
	if not (spec and spec.scaleSet) or not open or drag or InCombatLockdown() then return false end
	local now = tonumber(spec.scaleGet()) or 1
	local value = math.max(spec.scaleMin, math.min(spec.scaleMax, Round((now + steps * 0.05) * 20) / 20))
	if value == now then return false end
	Mover.Checkpoint(true)
	spec.scaleSet(value)
	Mover.Say(L["%s: size %d%%"]:format(spec.name(), Round(value * 100)))
	local panel = Mover.Panel()
	if panel and panel:IsShown() then Mover.FillPanel() end
	Paint(frame)
	return true
end

-- A frame made a mover by its spec: outlined, dragged, clicked, nudged, resized.
function Mover.Dress(frame, spec)
	if frame.moverArt then return end
	frame.mover = spec
	frame.moverArt = Outline(frame)
	frame:RegisterForDrag("LeftButton")
	frame:SetScript("OnDragStart", function(self) ns.Guard(GUARD, DragStart, self) end)
	frame:SetScript("OnDragStop", function(self) ns.Guard(GUARD, DragStop, self) end)
	frame:SetScript("OnMouseDown", function(self, button)
		if button == "LeftButton" and open then Select(self) end
	end)
	frame:SetScript("OnMouseUp", function(self, button)
		if button ~= "RightButton" then return end
		-- While moving, a right-click types the place; what is shown for a look or a
		-- setting ends with it.
		if open then
			ns.Guard(GUARD, Mover.OpenPanel, self)
		elseif spec.closeClick then
			ns.Guard(GUARD, spec.closeClick)
		end
	end)
	if spec.scaleSet then
		frame:SetScript("OnMouseWheel", function(self, delta) ns.Guard(GUARD, Mover.Resize, self, delta) end)
	end
	-- Off until the host turns the frame's mouse on (Mover.Mouse): a frame that stays up
	-- outside the move (the combat cards' spot) would keep the wheel from the camera.
	frame:EnableMouseWheel(false)
	frame:SetScript("OnEnter", function(self)
		hovered = self
		Paint(self)
	end)
	frame:SetScript("OnLeave", function(self)
		if hovered == self then hovered = nil end
		Paint(self)
	end)
	movers[#movers + 1] = frame
end

-- The tools up for `h`: the bar, the grid and the keys. Another host's move is
-- ended first. Out of a fight only.
function Mover.Open(h)
	if InCombatLockdown() then return Mover.Close() end
	if open and host ~= h then Mover.Close(true) end
	local opening = not open
	open, host = true, h
	if opening then
		-- What is there now is what Close without saving brings back.
		undo, redo, lastStep, base = {}, {}, nil, Mover.Snapshot()
		if Mover.Quiet then Mover.Quiet() end
	end
	Mover.Bar():Show()
	Mover.PaintBar()
	if opening then Say("") end
	if Mover.GridOn() then
		DrawGrid()
		if grid then grid:Show() end
	elseif grid then
		grid:Hide()
	end
	local k = Keys()
	if not k:IsShown() then
		k:EnableKeyboard(true)
		k:SetPropagateKeyboardInput(true)
		k:Show()
	end
end

-- The grid alone, while a look is previewed (no move is up): drawn when asked for,
-- put away when not; never taken down under a move that is open.
function Mover.ShowGrid(on)
	if open then return end
	if on and Mover.GridOn() then
		DrawGrid()
		if grid then grid:Show() end
	elseif grid then
		grid:Hide()
	end
end

function Mover.IsOpen(h) return open == true and (h == nil or host == h) end
function Mover.Host() return host end

-- The move over (Done, Escape, a fight's start before the lockdown): the drag
-- dropped unsaved, the keys let go, the tools hidden. `quiet`: another host is
-- taking the tools, so nobody else is told they are free.
function Mover.Close(quiet)
	if drag then Mover.Cancel() end
	if not open then return end
	open = false
	selected, hovered = nil, nil
	undo, redo, lastStep, base = {}, {}, nil, nil
	if Mover.Quiet then Mover.Quiet() end
	if keys then
		if not InCombatLockdown() then
			keys:SetPropagateKeyboardInput(true)
			keys:EnableKeyboard(false)
		end
		keys:Hide()
	end
	local bar, panel = Mover.Bar(true), Mover.Panel()
	if bar then bar:Hide() end
	if grid then grid:Hide() end
	if panel then panel:Hide() end
	Guides(nil, nil)
	if Mover.OnAttachHint then Mover.OnAttachHint(nil) end
	for _, frame in ipairs(movers) do
		frame.moverArt:Hide()
		frame.flashUntil = nil
		frame.glow = nil
	end
	local was = host
	host = nil
	if was and was.closed then was.closed() end
	if not quiet and Mover.idle then Mover.idle() end
end

---------------------------------------------------------------------------
-- the one move mode: the buff prompt, every combat card, the fight buttons and
-- the consumables button, each moved alone
---------------------------------------------------------------------------
--
-- Every Move control on every page (the options window's header, Look, the Combat
-- page, My own buffs, /manners move) opens this one mode: PromptMove.Begin. The
-- options window is put away, the prompt is unlocked (an unlocked prompt is what
-- the tools are up for, and it casts nothing), and every PROVIDER (the combat cards,
-- the fight buttons, the consumables button) puts its movers in the same session.
-- Done and Escape end it: everything locked, the options window back on the page it
-- was opened from. Nothing locks when a drag is let go.
--
-- Each item moves alone: what sits relative to the buff prompt (the cards, the fight
-- buttons) hangs on PromptMove.Anchor(), a plain frame left where the prompt was, and
-- a drop of the prompt hands every FOLLOWER the distance it moved so they all stay
-- where they stand.

local PromptMove = {}
ns.PromptMove = PromptMove

local handle
local fighting = false
-- Where the move was begun from: the options page to come back to, nil for none.
local returnPage
-- The prompt is being dragged now: what hangs on its anchor stays put.
local held = false

-- The screen's size in UIParent's units; nil where the client cannot say.
local function Screen()
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	if type(sw) ~= "number" or type(sh) ~= "number" or sw <= 0 or sh <= 0 then return nil end
	return sw, sh
end

-- How big the prompt's own units are against UIParent's.
local function Ratio()
	local b = R.button
	local s, us = b:GetEffectiveScale(), UIParent:GetEffectiveScale()
	if type(s) == "number" and type(us) == "number" and s > 0 and us > 0 then return s / us end
	return 1
end

-- The prompt's centre from the middle of the screen, in UIParent's units.
local function CentreNow()
	local b = R.button
	local sw, sh = Screen()
	if not (b and sw) then return nil end
	local x, y = b:GetCenter()
	if type(x) ~= "number" or type(y) ~= "number" then return nil end
	local k = Ratio()
	return x * k - sw / 2, y * k - sh / 2
end

local function Limit()
	local sw, sh = Screen()
	if not sw then return nil end
	return { -sw / 2, sw / 2, -sh / 2, sh / 2 }
end

---------------------------------------------------------------------------
-- the anchor: the prompt's place as the things set relative to it know it
---------------------------------------------------------------------------

local anchor
local followers = {}

-- A plain frame at the prompt's centre, the size of the prompt: the combat cards and
-- the fight buttons are placed from it, not from the prompt, so a drag of the prompt
-- moves none of them. It is put back on the prompt whenever the prompt's style is
-- applied (SnapAnchor), so a preset or Edit Mode still brings them along as before.
function PromptMove.Anchor()
	if anchor then return anchor end
	anchor = CreateFrame("Frame", "MannersPromptSpot", UIParent)
	anchor:SetSize(1, 1)
	anchor:EnableMouse(false)
	PromptMove.SnapAnchor(true)
	return anchor
end

-- What sits beside the prompt attached (the consumables button, a card, a fight button)
-- is placed again when the prompt's size changed: fn() is told out of a fight.
local anchored = {}
function PromptMove.OnAnchored(fn)
	anchored[#anchored + 1] = fn
end

-- Out of a fight only (nothing of the cards moves under the lockdown); never while
-- the prompt itself is being dragged.
function PromptMove.SnapAnchor(first)
	if not anchor or (held and not first) or (InCombatLockdown() and not first) then return end
	local b = R.button
	if not b then return end
	local sw = Screen()
	local x, y = b:GetCenter()
	anchor:ClearAllPoints()
	if sw and type(x) == "number" and type(y) == "number" then
		local k = Ratio()
		local w, h = b:GetWidth(), b:GetHeight()
		anchor:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * k, y * k)
		if type(w) == "number" and type(h) == "number" and w > 0 and h > 0 then anchor:SetSize(w * k, h * k) end
		anchor.at = { x * k, y * k }
		-- The prompt grew or shrank: whatever is attached to it is put again.
		local sized = ("%.2f:%.2f"):format(type(w) == "number" and w * k or 0, type(h) == "number" and h * k or 0)
		if anchor.sized ~= sized then
			anchor.sized = sized
			if not first and not InCombatLockdown() then
				for _, fn in ipairs(anchored) do ns.Guard("prompt move attached", fn) end
			end
		end
	else
		-- The client cannot say where the prompt is yet: with it, until it can.
		anchor:SetAllPoints(b)
		anchor.at = nil
	end
end

-- A FOLLOWER hangs on the anchor: { pin = function(dx, dy) }, told how far the prompt
-- was moved (UIParent's units, right and up positive) so it can keep its own place.
function PromptMove.RegisterFollower(f)
	followers[#followers + 1] = f
end

-- Applies `change` (which moves the prompt) and then keeps every follower where it
-- stood. `x, y`: where the prompt's centre will be from the middle of the screen, when
-- the change says it; else read after.
local function Keep(change, x, y)
	local sw, sh = Screen()
	local from = anchor and anchor.at
	held = false
	change()
	if not (sw and from) then return end
	if x == nil then x, y = CentreNow() end
	if x == nil then return end
	-- Whole points, once, so no follower is left on a fraction.
	local dx, dy = Round(x - (from[1] - sw / 2)), Round(y - (from[2] - sh / 2))
	if dx == 0 and dy == 0 then return end
	for _, f in ipairs(followers) do ns.Guard("prompt move followers", f.pin, dx, dy) end
end

local SPEC = { id = "prompt", presets = true }

function SPEC.name() return L["Buff prompt"] end
function SPEC.where()
	local x, y = CentreNow()
	return x and { x, y } or nil
end
function SPEC.size()
	local b = R.button
	local w, h = b:GetWidth(), b:GetHeight()
	local k = Ratio()
	if type(w) ~= "number" or type(h) ~= "number" then return nil end
	return w * k, h * k
end
function SPEC.origin()
	local sw, sh = Screen()
	if not sw then return nil end
	return sw / 2, sh / 2
end
function SPEC.canDrag() return Mover.IsOpen(PromptMove.host) and not fighting end
SPEC.scaleMin, SPEC.scaleMax = 0.5, 3
function SPEC.scaleGet() return tonumber(ns.db and ns.db.profile.prompt.scale) or 1 end
function SPEC.scaleSet(value) PromptMove.SetScale(value) end

-- The middle of the screen. The cards and the fight buttons are placed from the
-- anchor, so they stay where they are: the prompt snaps to the screen only.
function SPEC.targets()
	local sw = Screen()
	return {}, Limit(), sw and { 0, 0 } or nil
end

function SPEC.nudgeHit()
	local screen = Limit()
	local W, H = SPEC.size()
	return function(x, y)
		if screen and W and (x - W / 2 < screen[1] or x + W / 2 > screen[2] or y - H / 2 < screen[3] or y + H / 2 > screen[4]) then
			return false
		end
		return nil
	end
end

-- The place kept: from the middle of the screen, in whole points, where the
-- prompt always keeps it (point, relPoint, x, y). Out of a fight only.
function SPEC.save(x, y)
	if InCombatLockdown() or type(x) ~= "number" or type(y) ~= "number" then return false end
	-- On the screen, where the client would keep it: the followers are told how far it went.
	local screen, W, H = Limit(), SPEC.size()
	if screen and W then
		x = math.max(screen[1] + W / 2, math.min(screen[2] - W / 2, x))
		y = math.max(screen[3] + H / 2, math.min(screen[4] - H / 2, y))
	end
	Keep(function()
		local p = ns.db.profile.prompt
		p.point, p.relPoint = "CENTER", "CENTER"
		p.x, p.y = Round(x), Round(y)
		Prompt:ApplyStyle()
	end, Round(x), Round(y))
	return true
end

-- A drag moves the prompt itself (its offsets are in its own scaled units).
function SPEC.place(_, ax, ay)
	local b = R.button
	local s = tonumber(ns.db.profile.prompt.scale) or 1
	held = true
	b:ClearAllPoints()
	b:SetPoint("CENTER", UIParent, "BOTTOMLEFT", ax / s, ay / s)
end

function SPEC.restore()
	Keep(function() Prompt:ApplyStyle() end)
end

SPEC.backLabel = L["Reset position"]
SPEC.hint = L["From the middle of the screen, in points: right and up are positive."]
function SPEC.back()
	Keep(function()
		local d, now = ns.defaults.profile.prompt, ns.db.profile.prompt
		now.point, now.relPoint, now.x, now.y = d.point, d.relPoint, d.x, d.y
		Prompt:ApplyStyle()
	end)
end

-- The prompt's own place and scale are one step of undo with everything else.
Mover.Track({
	get = function()
		local p = ns.db.profile.prompt
		return { point = p.point, relPoint = p.relPoint, x = p.x, y = p.y, scale = p.scale }
	end,
	set = function(d)
		if InCombatLockdown() then return end
		local p = ns.db.profile.prompt
		p.point, p.relPoint, p.x, p.y, p.scale = d.point, d.relPoint, d.x, d.y, d.scale
		Prompt:ApplyStyle()
	end,
})

-- The buff prompt's size, and its box { cx, cy, hw, hh } from the middle of the screen,
-- in UIParent's units; what attached frames are placed from.
function PromptMove.Size() return SPEC.size() end
function PromptMove.Box()
	local x, y = CentreNow()
	local w, h = SPEC.size()
	if not (x and w) then return nil end
	return { x, y, w / 2, h / 2 }
end

-- Where a w x h frame attached on `side` of the prompt sits from the prompt's centre.
function PromptMove.AttachOffset(side, w, h)
	local pw, ph = PromptMove.Size()
	if not (pw and ph) then return nil end
	local gap = Mover.GAP
	if side == "right" then return pw / 2 + gap + w / 2, 0 end
	if side == "left" then return -(pw / 2 + gap + w / 2), 0 end
	if side == "above" then return 0, ph / 2 + gap + h / 2 end
	if side == "under" then return 0, -(ph / 2 + gap + h / 2) end
	return nil
end

-- The overlay on the prompt that takes the drag and the clicks while it is moved:
-- a plain frame over the button (the button's own scripts stay as they are).
local function Handle()
	if handle then return handle end
	handle = CreateFrame("Frame", "MannersPromptMover", UIParent)
	handle:SetFrameStrata("TOOLTIP")
	handle:EnableMouse(true)
	handle:SetAllPoints(R.button)
	Mover.Dress(handle, SPEC)
	handle:Hide()
	return handle
end
function PromptMove.Handle() return handle end

-- One mode, whoever opened it. A provider (Manners: Combat for its cards and fight
-- buttons, Manners: My Buffs for the consumables button) puts its own movers in the
-- same session: { active(), start(), stop(), extras }.
local providers = {}

local HOST = {
	guard = "prompt move",
	extras = {},
}
PromptMove.host = HOST

function HOST.title() return L["Moving Manners"] end

function PromptMove.RegisterProvider(p)
	providers[#providers + 1] = p
	for _, extra in ipairs(p.extras or {}) do
		extra.shown = extra.shown or function() return p.active() end
		HOST.extras[#HOST.extras + 1] = extra
	end
end
-- The name it had when only the cards joined.
PromptMove.RegisterPartner = PromptMove.RegisterProvider

-- Whether the mode is up.
function PromptMove.Active() return Mover.IsOpen(HOST) end

local joining = false
-- The profile's prompt settings the move was opened on.
local moved

-- Everything's part of the move ended, the prompt first locked where it stands.
local function StopAll()
	for _, p in ipairs(providers) do
		-- `joined`: a part that put something up and no longer says it is active
		-- (its preview ended under it) is stopped all the same, or what it put up
		-- stays on the screen taking clicks.
		if p.active() or (p.joined and p.joined()) then ns.Guard("prompt move provider", p.stop) end
	end
end

-- Whether a hook of the options window leaving is due: what a look being tried left
-- on screen goes (Window.lua, the page left or the window shut).
local leftHooks = {}
function PromptMove.OnOptionsLeft(fn) leftHooks[#leftHooks + 1] = fn end
function PromptMove.OptionsLeft()
	for _, fn in ipairs(leftHooks) do ns.Guard("options left", fn) end
end

-- Done, Escape: the prompt locked where it stands, as /manners lock does, every part
-- of the move ended with it, and the options window back on the page the move was
-- begun from.
function HOST.done()
	-- Locking closes the mover. Only an explicit finish should return to setup.
	local setup = ns.FirstSetup and ns.FirstSetup.dragging
	local page = returnPage
	returnPage = nil
	if ns.addon and ns.addon.HandleSlash then ns.addon:HandleSlash("lock") end
	StopAll()
	if Mover.IsOpen(HOST) then Mover.Close() end
	if page and ns.OpenOptions and not InCombatLockdown() and not fighting then
		ns.Guard("options reopen", ns.OpenOptions, page, true)
	end
	-- Dragged from the first setup: back to it.
	if setup and not InCombatLockdown() and not fighting then ns.FirstSetup.Open() end
end
PromptMove.Finish = HOST.done

-- Close without saving: everything as it was when the move opened, then the same end as
-- Save and close.
function HOST.discard()
	if Mover.Dirty() then Mover.Revert() end
	HOST.done()
end
PromptMove.Discard = HOST.discard

function HOST.refresh() PromptMove.Sync() end

-- A frame held over the slot beside the prompt makes the prompt glow.
function Mover.OnAttachHint(side)
	local h = handle
	if not h then return end
	local on = side ~= nil
	if (h.glow == true) ~= on then
		h.glow = on or nil
		Paint(h)
	end
end

-- The scale the place panel's slider sets (the same value as Look's Scale).
function PromptMove.SetScale(value)
	local p = ns.db and ns.db.profile.prompt
	if not p or InCombatLockdown() or type(value) ~= "number" then return end
	p.scale = value
	Prompt:ApplyStyle()
	if ns.RefreshOptionsDisplay then ns.Guard("options repaint", ns.RefreshOptionsDisplay) end
end

-- After a preset: the bar and the outlines say where things are now.
function PromptMove.AfterPrompt()
	if Mover.PaintBar then Mover.PaintBar() end
end

-- Who sits on `side` of the prompt, attached: a provider says { id = side } for what it
-- holds attached. Nothing but the id asking is skipped.
function PromptMove.AttachTaken(side, notId)
	for _, p in ipairs(providers) do
		if p.attached then
			for id, at in pairs(p.attached()) do
				if at == side and id ~= notId then return id end
			end
		end
	end
	return nil
end

-- One chip for every frame in the move, in the bar: { name, on, why, frame() }. A frame
-- of a module that is not loaded, or whose switch is off, is listed off, with the reason.
function PromptMove.Frames()
	local out = { { name = L["Buff prompt"], on = true, frame = function() return handle end } }
	local have = {}
	for _, p in ipairs(providers) do
		if p.module then have[p.module] = true end
		if p.frames then
			for _, e in ipairs(p.frames()) do out[#out + 1] = e end
		end
	end
	-- A module's own switch and the page it is on, read now: the options load
	-- after this file.
	local function Needs(label, path, page)
		local where = ns.TabName(path)
		return L["Turn on %s first (%s)."]:format(label, where ~= "" and where or page)
	end
	if not have.combat then
		local why = Needs(L["Manners: Combat"], "general.modulesCombat", L["In a fight"])
		out[#out + 1] = { name = L["Combat cards"], on = false, why = why }
		out[#out + 1] = { name = L["Fight buttons"], on = false, why = why }
	end
	if not have.mybuffs then
		out[#out + 1] = { name = L["Consumables button"], on = false,
			why = Needs(L["Manners: My Buffs"], "general.modulesMyBuffs", L["My own buffs"]) }
	end
	for _, e in ipairs(out) do
		e.pick = e.pick or function()
			local f = e.frame and e.frame()
			if f then Mover.Select(f) end
		end
	end
	return out
end

function HOST.closed()
	-- A fight, a profile change and /manners lock all bypass Done.
	if ns.FirstSetup then ns.FirstSetup.dragging = nil end
	if handle then
		Mover.Mouse(handle, false)
		handle:Hide()
	end
end

-- Whether the prompt is up to be moved: unlocked, the addon on, out of a fight,
-- and not in the game's Edit Mode, which moves it its own way.
local function Wanted()
	local db = ns.db and ns.db.profile
	if not (db and R.button) or fighting or InCombatLockdown() then return false end
	if not db.enabled or db.prompt.locked ~= false then return false end
	if Prompt.EditUnlocked and Prompt:EditUnlocked() then return false end
	return true
end

-- From every ApplyStyle and the end of a fight: the tools up while the prompt is
-- unlocked, down when it is locked or a fight began. Opening them brings every
-- provider's movers up with them, once.
function PromptMove.Sync()
	if joining then return end
	-- Another profile in the middle of a move: the move ends, and the profile left is
	-- locked, as at a fight's start. Its undo is not the new profile's.
	local now = ns.db and ns.db.profile.prompt
	if Mover.IsOpen(HOST) and moved and moved ~= now then
		local left = moved
		moved, returnPage = nil, nil
		Mover.Close()
		StopAll()
		left.locked = true
	end
	PromptMove.SnapAnchor()
	if not Wanted() then
		local db = ns.db and ns.db.profile
		local locked = db and db.enabled and db.prompt.locked == true
		-- Locked by any road ends the whole move; a fight or the addon off ends
		-- only what is the prompt's own (the providers end themselves).
		if locked then StopAll() end
		-- Ended by any road but Done (a lock, the launcher): no page is waiting any more.
		returnPage = nil
		if Mover.IsOpen(HOST) then Mover.Close() end
		if handle then handle:Hide() end
		return
	end
	local opening = not Mover.IsOpen(HOST)
	Mover.Open(HOST)
	moved = now
	local h = Handle()
	Mover.Mouse(h, true)
	h:Show()
	h.moverArt:Show()
	h.moverArt.name:SetText(SPEC.name())
	Paint(h)
	for _, p in ipairs(providers) do
		-- From the first setup only the prompt is moved.
		if not p.active() and not (ns.FirstSetup and ns.FirstSetup.dragging) then
			joining = true
			ns.Guard("prompt move providers", p.start)
			joining = false
		end
	end
	-- The bar was painted before any of them had its frame up.
	if Mover.PaintBar then Mover.PaintBar() end
	if opening and Mover.PlaceBar then Mover.PlaceBar() end
end

-- Manners switched off, by any road, while things are being moved: the whole move ends
-- and what it put up goes with the prompt, as at a fight's start. What was moved is kept.
function PromptMove.Off()
	if not Mover.IsOpen(HOST) then return end
	returnPage = nil
	Mover.Close()
	StopAll()
	local p = ns.db.profile.prompt
	if not (Prompt.EditUnlocked and Prompt:EditUnlocked()) then p.locked = true end
end

-- The one way in: the options window put away, the prompt unlocked, every mover up.
-- `page` is the options page to come back to; by default the one in view, none when
-- the window is not open. Out of a fight only.
function PromptMove.Begin(page)
	local db = ns.db and ns.db.profile
	if not db or InCombatLockdown() or fighting then return false end
	if Prompt.EditUnlocked and Prompt:EditUnlocked() then return false end
	-- Already up: every provider is asked again (a preview of the cards may have ended).
	if Mover.IsOpen(HOST) then
		PromptMove.Sync()
		return true
	end
	local open = ns.OptionsOpen and ns.OptionsOpen()
	if page == nil and open and ns.OptionsTab then page = ns.OptionsTab() end
	returnPage = open and page or nil
	-- The window sits over the spot the prompt starts at, and a prompt behind it
	-- cannot be dragged: out of the way, whenever there is a prompt up to drag.
	if open and ns.CloseOptions and db.enabled then ns.Guard("options close", ns.CloseOptions) end
	if ns.addon and ns.addon.HandleSlash then ns.addon:HandleSlash("unlock") end
	if not Mover.IsOpen(HOST) then
		-- Nothing to drag (the addon is off): the window stays as it was.
		if open and not (ns.OptionsOpen and ns.OptionsOpen()) and ns.OpenOptions then
			ns.Guard("options reopen", ns.OpenOptions, returnPage, true)
		end
		returnPage = nil
		return false
	end
	return true
end

-- The combat cards' move (their Move button) once unlocked the prompt so it was in
-- the same move: now the same road, kept for the older callers.
function PromptMove.Join()
	local db = ns.db and ns.db.profile
	if not (db and db.enabled) or InCombatLockdown() or fighting or db.prompt.locked == false then return end
	if Prompt.EditUnlocked and Prompt:EditUnlocked() then return end
	if Prompt:InTest() then Prompt:ExitTest(nil, true) end
	db.prompt.locked = false
	joining = true
	ns.Guard("prompt move join", Prompt.Refresh, Prompt)
	joining = false
	PromptMove.Sync()
end

-- A fight's start, before the lockdown: the move ends and nothing is written.
function PromptMove.FightStarted()
	fighting = true
	returnPage = nil
	held = false
	local was = Mover.IsOpen(HOST)
	StopAll()
	if was then
		Mover.Close(true)
		-- Said here, where the move ends for everything in it: the bar, the grid and the
		-- outlines are gone at once, and it looks like a fault that lost the work.
		ns.addon:Print(L["A fight began, so moving stopped. Every place you set is kept."])
	end
	-- The move ends cleanly: the prompt is locked (a flag, written before the lockdown),
	-- so nothing opens again when the fight ends. A prompt unlocked for Edit Mode stays so.
	local db = ns.db and ns.db.profile
	if was and db and db.prompt.locked == false and not (Prompt.EditUnlocked and Prompt:EditUnlocked()) then
		db.prompt.locked = true
	end
end

function PromptMove.FightEnded()
	fighting = false
	PromptMove.Sync()
end
