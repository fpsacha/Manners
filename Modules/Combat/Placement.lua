-- Manners -- the row of fight cards and the fight buttons in the one move mode (Move on
-- screen, Prompt/Move.lua: ns.PromptMove, ns.Mover).
--
-- The move mode is the core's: a bar of tools at the top of the screen (Grid, Snap,
-- Done), a light grid, an outline and a name on everything that moves, snapping,
-- the arrow keys, a typed place on a right-click. This file puts what is Combat's in
-- it, as a provider: the whole row as one mover (Modules/Combat/Row.lua keeps its place,
-- from the middle of the screen), and the break-free and cure buttons, each alone (their
-- places are whole points from the buff prompt's centre: moments.places["@breakfree"],
-- ["@cure"]). The bar's Reset all is here too.
--
-- The row can never be left on the buff prompt or on a fight button (Blizzard does not
-- let an addon change which is on top in a fight): a drop or a typed place is put just
-- clear of it, a nudge onto one is refused.
--
-- COMBAT: a fight's start ends the move before the lockdown (Moments:Take ->
-- Refresh -> ClosePreview -> Close): the keys are let go, the drag dropped
-- unsaved, everything hidden. SetPropagateKeyboardInput is never called in a
-- fight. Nothing here runs while nothing is being moved: the drag's OnUpdate frame
-- is shown only during a drag.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local L = ns.L
local Moments = assert(ns.Moments, "Moments.lua loads first")
local Row = assert(Moments.Row, "Row.lua loads first")
local Card = ns.MomentCard
local Mover = assert(ns.Mover, "the core's move tools load first")
local PromptMove = assert(ns.PromptMove, "the core's move tools load first")
local Layout = assert(ns.CombatLayout, "Layout.lua loads first")
local InCombatLockdown = _G.InCombatLockdown

local Move = {}
Moments.Move = Move

-- The fight buttons' own handles.
local spots = {}

local function Profile() return ns.db and ns.db.profile end
local function Round(v) return math.floor(v + 0.5) end

---------------------------------------------------------------------------
-- the row
---------------------------------------------------------------------------

-- The row to the tools. Its places are from the middle of the screen.
local ROW = { id = "@row", scaleMin = Row.SIZE_MIN / 56, scaleMax = Row.SIZE_MAX / 56 }
function ROW.name() return L["Combat cards"] end
function ROW.where() return Row.At() end
function ROW.size()
	local p = Row.placed
	if p then return p.w, p.h end
end
function ROW.origin()
	local w, h = UIParent:GetWidth(), UIParent:GetHeight()
	if type(w) ~= "number" or type(h) ~= "number" then return nil end
	return w / 2, h / 2
end
function ROW.canDrag() return Moments.Moving() end
function ROW.targets()
	local w, h = ROW.origin()
	return Row.Around(), w and { -w, w, -h, h } or nil, { 0, 0 }
end
-- An icon's size, as a share of the usual one.
function ROW.scaleGet() return (Row.placed and Row.placed.size or 56) / 56 end
function ROW.scaleSet(value) return Row.SaveSize(value * 56) end
function ROW.hit() return Row.Hit() end
ROW.nudgeHit = ROW.hit
function ROW.save(x, y) return Row.Save(x, y) end
function ROW.back() Row.Reset() end
ROW.backLabel = L["Reset position"]
ROW.hint = L["From the middle of the screen, in points: right and up are positive."]

-- The row's settings and where it stood as the move began.
local began
local function Kept()
	local row = Row.Settings()
	return { place = row.place, x = row.x, y = row.y, upright = row.upright, size = row.size }
end
local function Moved()
	local p, b = Row.placed, began and began.placed
	return p ~= nil and b ~= nil and (p.x ~= b.x or p.y ~= b.y or p.size ~= b.size or p.upright ~= b.upright)
end

-- Faint squares where it stood, once it is anywhere else.
local was
local function PaintWas(on)
	if not on then
		if was then was:Hide() end
		return
	end
	if not was then
		was = CreateFrame("Frame", nil, UIParent)
		was:SetFrameStrata("HIGH")
		was:EnableMouse(false)
		was.squares = {}
		was.text = was:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		was.text:SetPoint("TOP", was, "BOTTOM", 0, -6)
		was.text:SetTextColor(0.82, 0.78, 0.71)
		was.text:SetText(L["Was here"])
	end
	local b = began.placed
	was:ClearAllPoints()
	was:SetPoint("CENTER", UIParent, "CENTER", b.x, b.y)
	was:SetSize(b.w, b.h)
	for i = 1, math.max(#b.spots, #was.squares) do
		local at, square = b.spots[i], was.squares[i]
		if at and not square then
			square = { rim = was:CreateTexture(nil, "BACKGROUND"), fill = was:CreateTexture(nil, "BORDER") }
			square.rim:SetColorTexture(0.7, 0.67, 0.6, 0.55)
			square.fill:SetColorTexture(0.118, 0.157, 0.243, 0.6)
			square.fill:SetPoint("TOPLEFT", square.rim, "TOPLEFT", 1, -1)
			square.fill:SetPoint("BOTTOMRIGHT", square.rim, "BOTTOMRIGHT", -1, 1)
			was.squares[i] = square
		end
		square.rim:SetShown(at ~= nil)
		square.fill:SetShown(at ~= nil)
		if at then
			square.rim:ClearAllPoints()
			square.rim:SetPoint("CENTER", was, "CENTER", at[1], at[2])
			square.rim:SetSize(b.cell, b.cell)
		end
	end
	was:Show()
end

function ROW.follow() PaintWas(true) end
-- A drag let go of unsaved.
function ROW.restore() Moments.Place() end

-- The move begun for the row alone (Move on screen on the Fight page): the short bar.
Move.FOCUS = {
	title = L["Drag your row"], sizeMin = Row.SIZE_MIN, sizeMax = Row.SIZE_MAX,
	frame = function() return Moments.Moving() and Row.placed and Row.Frame() or nil end,
	-- The size asked for: a small screen may draw it smaller.
	sizeGet = function() return Row.Size(Row.placed and Row.placed.n or 1) end,
	sizeSet = Row.SaveSize,
	moved = Moved,
	back = function()
		if InCombatLockdown() or not began then return end
		local row = Row.Settings()
		for _, field in ipairs({ "place", "x", "y", "upright", "size" }) do row[field] = began.row[field] end
		Moments.Place()
	end,
}

---------------------------------------------------------------------------
-- the fight buttons: break free and the cure
---------------------------------------------------------------------------

-- What a fight button snaps to: the buff prompt, the screen's edges and its middle.
local function Targets()
	local hw, hh, screen = Layout.Around()
	return hw and { { 0, 0, hw, hh, L["the buff prompt"] } } or {}, screen,
		screen and { (screen[1] + screen[2]) / 2, (screen[3] + screen[4]) / 2 } or nil
end

-- Whether a box at x, y of this size stays on the screen: nil when it does.
local function EdgeHit(W, H)
	local _, _, screen = Layout.Around()
	return function(x, y)
		if screen and W and (x - W / 2 < screen[1] or x + W / 2 > screen[2] or y - H / 2 < screen[3] or y + H / 2 > screen[4]) then
			return false
		end
		return nil
	end
end

-- Where a fight button's centre is from the buff prompt's, in UIParent's units.
local function OffsetNow(button)
	local px, py = Layout.PromptCentre()
	local x, y = button:GetCenter()
	if not (px and type(x) == "number" and type(y) == "number") then return nil end
	local k, s, us = 1, button:GetEffectiveScale(), UIParent:GetEffectiveScale()
	if type(s) == "number" and type(us) == "number" and s > 0 and us > 0 then k = s / us end
	return x * k - px, y * k - py
end

local function SetSpot(key, x, y)
	local db = Profile()
	if InCombatLockdown() or not (db and type(db.moments) == "table") then return false end
	if x == nil then
		if type(db.moments.places) == "table" then
			db.moments.places[key] = nil
			if next(db.moments.places) == nil then db.moments.places = nil end
		end
		return true
	end
	db.moments.places = type(db.moments.places) == "table" and db.moments.places or {}
	db.moments.places[key] = { x = x, y = y }
	return true
end

-- The fight buttons the move shows: key, label, the button, how it is put again.
local FIGHT = {
	{ key = "@breakfree",
		module = function() return ns.BreakFree end,
		face = function() return ns.BreakFree.Face() end,
		label = function() return L["Break free: %s"]:format(ns.BreakFree.Name() or "") end },
	{ key = "@cure",
		module = function() return ns.CureFight end,
		face = function() return ns.CureFight.Face() end,
		label = function() return L["Cures"] end },
}

-- A fight button's handle keeps a size of its own: a drag clears its anchors, and a handle sized only by them is left 0 x 0.
local DressFace
local function Cover(handle, button)
	handle:ClearAllPoints()
	handle:SetPoint("CENTER", button, "CENTER", 0, 0)
	handle:SetSize(button:GetWidth(), button:GetHeight())
	if handle.face then DressFace(handle) end
end

local function FightSpec(def, handle)
	local spec = { id = def.key }
	local function Button() return def.module():Button() end
	function spec.name() return def.label() end
	function spec.where()
		local x, y = OffsetNow(Button())
		return x and { x, y } or nil
	end
	function spec.size()
		local b = Button()
		return b:GetWidth(), b:GetHeight()
	end
	function spec.origin() return Layout.PromptCentre() end
	function spec.canDrag() return Mover.IsOpen(PromptMove.host) end
	function spec.targets() return Targets() end
	function spec.nudgeHit()
		local b = Button()
		return EdgeHit(b:GetWidth(), b:GetHeight())
	end
	-- Each moves alone: the cure hanging beside break free keeps its own place first, the
	-- one it had before a drag: hung on break free, it goes along with it.
	local stood
	local function CureStands()
		if def.key ~= "@breakfree" or Layout.Spot("@cure") ~= nil then return nil end
		local cure = ns.CureFight and ns.CureFight.Applies() and ns.CureFight:Button()
		if not cure then return nil end
		local cx, cy = OffsetNow(cure)
		return cx and { cx, cy } or nil
	end
	local function KeepCure()
		local at = stood or CureStands()
		stood = nil
		if at and Layout.Spot("@cure") == nil then SetSpot("@cure", at[1], at[2]) end
	end
	function spec.save(x, y)
		KeepCure()
		if not SetSpot(def.key, x, y) then
			spec.restore()
			return false
		end
		def.module().Replace()
		if ns.CureFight and ns.CureFight.Replace then ns.CureFight.Replace() end
		Cover(handle, Button())
		return true
	end
	function spec.back()
		SetSpot(def.key, nil)
		Layout.AttachSet(def.key, nil)
		def.module().Replace()
		if ns.CureFight and ns.CureFight.Replace then ns.CureFight.Replace() end
		Cover(handle, Button())
	end
	spec.backLabel = L["Reset position"]
	-- The button follows its handle while it is dragged.
	function spec.follow(h)
		stood = CureStands()
		local b = Button()
		b:ClearAllPoints()
		b:SetPoint("CENTER", h, "CENTER", 0, 0)
	end
	function spec.restore()
		stood = nil
		def.module().Replace()
		if ns.CureFight and ns.CureFight.Replace then ns.CureFight.Replace() end
		Cover(handle, Button())
	end
	spec.hint = L["From the buff prompt's centre, in points: right and up are positive."]
	function spec.promptBox()
		local hw, hh = Layout.Around()
		return hw and { 0, 0, hw, hh } or nil
	end
	function spec.attachGet() return Layout.AttachGet(def.key) end
	function spec.attachSet(side)
		if InCombatLockdown() then return end
		if side == nil then
			-- Let go: where it sits becomes its own place.
			local x, y = OffsetNow(Button())
			Layout.AttachSet(def.key, nil)
			if x then SetSpot(def.key, Round(x), Round(y)) end
		else
			KeepCure()
			Layout.AttachSet(def.key, side)
			SetSpot(def.key, nil)
		end
		def.module().Replace()
		if ns.CureFight and ns.CureFight.Replace then ns.CureFight.Replace() end
		Cover(handle, Button())
	end
	return spec
end

function DressFace(h)
	local def = h.fight
	local file, name = def.face()
	local size = h:GetWidth()
	h.face.icon:SetTexture(file)
	local row = Row.Settings()
	Card.Picture(h.face, row and row.frame or "plain", size)
	-- Layout's GAP between boxes is 10: two names side by side meet and never overlap.
	h.face.name:SetWidth(size + 10)
	h.face.name:SetText(name or def.label())
	h.face.frame:Show()
end

local function FightHandle(def)
	local h = spots[def.key]
	if h then return h end
	h = CreateFrame("Frame", nil, UIParent)
	h:SetFrameStrata("TOOLTIP")
	h:SetClampedToScreen(true)
	h:SetMovable(true)
	h:Hide()
	spots[def.key] = h
	h.fight = def
	Mover.Dress(h, FightSpec(def, h))
	-- A face on the box, only while it is moved: the spell's icon as the cards wear theirs,
	-- its name under it.
	local f = CreateFrame("Frame", nil, h)
	f:SetAllPoints(h)
	f:SetFrameLevel(h:GetFrameLevel() + 1)
	h.moverArt:SetFrameLevel(h:GetFrameLevel() + 3)
	h.face = Card.Art(f)
	h.face.frame = f
	h.face.name = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	h.face.name:SetPoint("TOP", f, "BOTTOM", 0, -3)
	h.face.name:SetJustifyH("CENTER")
	h.face.name:SetWordWrap(true)
	h.face.name:SetMaxLines(2)
	f:Hide()
	return h
end

-- A fight button is moved while it applies (this character has it, the switch is on)
-- and has been made.
local function FightShown(def)
	local module = def.module()
	if not (module and module.Applies and module.Applies()) then return false end
	local b = module:Button()
	return b ~= nil
end

local function ShowFight()
	for _, def in ipairs(FIGHT) do
		local h = spots[def.key]
		if FightShown(def) then
			h = FightHandle(def)
			Cover(h, def.module():Button())
			h:EnableMouse(true)
			h:Show()
			h.moverArt:Show()
			-- The name sits under the face, like the cards'.
			h.moverArt.name:SetText("")
			Mover.Paint(h)
		elseif h then
			h:EnableMouse(false)
			h:Hide()
			h.moverArt:Hide()
			if h.face then h.face.frame:Hide() end
			Mover.Deselect(h)
		end
	end
end

local function HideFight()
	for _, h in pairs(spots) do
		h:EnableMouse(false)
		h:Hide()
		h.moverArt:Hide()
		if h.face then h.face.frame:Hide() end
		Mover.Deselect(h)
	end
end

-- Whether the fight buttons are part of the move now: kept here, since a character with
-- no combat card armed still moves break free and the cure.
local joined = false

-- Both buttons put again, where the places kept say (a place forgotten or moved), and
-- their handles back over them.
local function ReplaceFight()
	if InCombatLockdown() then return end
	if ns.BreakFree and ns.BreakFree.Replace then ns.BreakFree.Replace() end
	if ns.CureFight and ns.CureFight.Replace then ns.CureFight.Replace() end
	if joined then ShowFight() end
end

-- The buff prompt grew or shrank: a button attached to a side of it goes to where that
-- side is now, as the consumables button does, and what hangs round one that was dragged
-- may have to turn another way to keep off the prompt (CureFight.lua, Shape).
PromptMove.OnAnchored(function()
	if Layout.Spot("@breakfree") or Layout.Spot("@cure") then ReplaceFight() end
end)

-- The buff prompt moved by dx, dy (right and up): each fight button stays where it
-- stands. One with a place of its own gives that much back; one that was never moved
-- becomes a place of its own.
local function PinFight(dx, dy)
	if InCombatLockdown() then return end
	local db = Profile()
	for _, at in pairs(db and type(db.moments) == "table" and type(db.moments.places) == "table" and db.moments.places or {}) do
		if type(at) == "table" and tonumber(at.x) and tonumber(at.y) then at.x, at.y = at.x - dx, at.y - dy end
	end
	-- Every button that has no place yet is read first, while both still hang where the
	-- prompt's spot put them (the cure hangs on break free), then given its place, and
	-- only then are both put again, those that already had one included.
	local seeds = {}
	for _, def in ipairs(FIGHT) do
		local module = def.module()
		local button = module and module.Applies and module.Applies() and module:Button()
		if button and Layout.Spot(def.key) == nil then
			local x, y = OffsetNow(button)
			if x then seeds[#seeds + 1] = { def.key, Round(x - dx), Round(y - dy) } end
		end
	end
	for _, seed in ipairs(seeds) do SetSpot(seed[1], seed[2], seed[3]) end
	ReplaceFight()
end

---------------------------------------------------------------------------
-- the bar's own button, and the provider
---------------------------------------------------------------------------

-- The row and the fight buttons share the move with the buff prompt: the same bar, grid,
-- keys and Done (Prompt/Move.lua). What is theirs goes in with them: Reset all. The
-- frames of the move the bar lists: the row and the fight buttons; each off says why.
local function RowFrame()
	return Moments.Moving() and Row.placed and Row.Frame() or nil
end

local function FightFrame()
	for _, def in ipairs(FIGHT) do
		local h = spots[def.key]
		if h and h:IsShown() then return h end
	end
	return nil
end

-- What the move keeps of the combat frames, one step of undo: the row, the fight buttons'
-- places, and what is attached to the buff prompt.
local function CopyFlat(t)
	if type(t) ~= "table" then return nil end
	local out = {}
	for k, v in pairs(t) do out[k] = v end
	return out
end
local function CopyPlaces(t)
	if type(t) ~= "table" then return nil end
	local out = {}
	for k, v in pairs(t) do out[k] = type(v) == "table" and { x = v.x, y = v.y } or v end
	return out
end
Mover.Track({
	get = function()
		local db = Profile()
		local m = db and db.moments
		if type(m) ~= "table" then return {} end
		local row = Row.Settings()
		return { row = { place = row.place, x = row.x, y = row.y, upright = row.upright, size = row.size },
			places = CopyPlaces(m.places), attach = CopyFlat(m.attach) }
	end,
	set = function(d)
		local db = Profile()
		local m = db and db.moments
		if InCombatLockdown() or type(m) ~= "table" then return end
		m.places, m.attach = CopyPlaces(d.places), CopyFlat(d.attach)
		local row = Row.Settings()
		if d.row then row.place, row.x, row.y, row.upright, row.size = d.row.place, d.row.x, d.row.y, d.row.upright, d.row.size end
		Moments.Place()
		ReplaceFight()
	end,
})

PromptMove.RegisterProvider({
	module = "combat",
	frames = function()
		local card, fight = RowFrame(), FightFrame()
		return {
			{ name = L["Combat cards"], on = card ~= nil, frame = function() return RowFrame() end,
				why = L["Turn on an action in In a fight to see its card here."] },
			{ name = L["Fight buttons"], on = fight ~= nil, frame = function() return FightFrame() end,
				why = L["Turn on a fight button in In a fight."] },
		}
	end,
	attached = function()
		local db = Profile()
		return db and type(db.moments) == "table" and type(db.moments.attach) == "table" and db.moments.attach or {}
	end,
	-- With a card armed the preview is the move; with none, the fight buttons alone are.
	active = function() return joined and (Moments.Moving() or not Moments.AnyArmed()) end,
	joined = function() return joined end,
	start = function()
		joined = true
		Moments.Preview(true)
		ShowFight()
	end,
	stop = function()
		joined = false
		Moments.EndPreview()
		HideFight()
	end,
	extras = {
		{ key = "reset", text = L["Reset all"], width = 90, func = function()
			local before = Mover.Snapshot()
			if Moments:ResetPosition() then
				Mover.Push(before)
				ReplaceFight()
			end
		end },
	},
})
PromptMove.RegisterFollower({
	pin = PinFight,
})

---------------------------------------------------------------------------
-- the row's mover
---------------------------------------------------------------------------

-- From every Place while the row is moved, and as the move begins.
function Move.Show()
	if InCombatLockdown() then return end
	local frame = Row.Frame()
	if not frame.moverArt then Mover.Dress(frame, ROW) end
	-- The buff prompt is unlocked into the same move, and outlined by it.
	PromptMove.Join()
	Mover.Open(PromptMove.host)
	Mover.Mouse(frame, true)
	-- A little room round the cards, on a dark ground under them.
	if not frame.ground then
		frame.moverArt:ClearAllPoints()
		frame.moverArt:SetPoint("TOPLEFT", frame, "TOPLEFT", -8, 8)
		frame.moverArt:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 8, -8)
		frame.moverArt.fill:SetAlpha(0)
		local ground = CreateFrame("Frame", nil, UIParent)
		ground:SetFrameStrata("FULLSCREEN")
		ground:SetAllPoints(frame.moverArt)
		local dark = ground:CreateTexture(nil, "BACKGROUND")
		dark:SetColorTexture(0.039, 0.059, 0.102, 0.8)
		dark:SetAllPoints(ground)
		frame.ground = ground
	end
	frame.ground:Show()
	if not began then began = { row = Kept(), placed = Row.placed } end
	PaintWas(Moved())
	frame.moverArt:Show()
	frame.moverArt.name:SetText(ROW.name())
	Mover.Paint(frame)
	ShowFight()
end

-- A fight button's mover, for tests.
function Move.FightHandle(key) return spots[key] end

function Move.Open() return Moments.Moving() and Mover.IsOpen(PromptMove.host) end

-- The move over (Done, Escape, a fight's start before the lockdown): the drag dropped
-- unsaved, the outline taken down. The mode itself is PromptMove's.
function Move.Close()
	if Mover.Dragging() then Mover.Cancel() end
	local frame = Row.Frame()
	if not frame.moverArt then return end
	Mover.Mouse(frame, false)
	frame.moverArt:Hide()
	frame.ground:Hide()
	began = nil
	PaintWas(false)
	Mover.Deselect(frame)
end
