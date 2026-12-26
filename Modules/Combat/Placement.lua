-- Manners -- the combat cards and the fight buttons in the one move mode (the
-- options' Move, Prompt/Move.lua: ns.PromptMove, ns.Mover).
--
-- The move mode is the core's: a bar of tools at the top of the screen (Grid, Snap,
-- Done), a light grid, an outline and a name on everything that moves, snapping,
-- the arrow keys, a typed place on a right-click. This file puts what is Combat's in
-- it, as a provider: each card (In a row: a card dragged has a place of its own, the
-- others stay in the row), or one box for the spot (All in one spot), and the
-- break-free and cure buttons. Each moves alone. The bar's Reset all is here too.
--
-- A card can never be left on another card or on the buff prompt (Blizzard does
-- not let an addon change which is on top in a fight): a drop or a typed place
-- is put just clear (Moments.SaveCardAt), a nudge onto one is refused. Places are
-- whole points from the buff prompt's centre, as they always were; a fight button's
-- place is kept with them (moments.places["@breakfree"], ["@cure"]).
--
-- A look or a setting shown on the preview only shows (the cards take no mouse, no
-- bar comes up), with the grid behind it so a size can be judged.
--
-- COMBAT: a fight's start ends the move before the lockdown (Moments:Take ->
-- Refresh -> ClosePreview -> Close): the keys are let go, the drag dropped
-- unsaved, everything hidden. SetPropagateKeyboardInput is never called in a
-- fight. Nothing here runs while nothing is being moved: the drag's OnUpdate frame
-- is shown only during a drag.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local L = ns.L
local Moments = assert(ns.Moments, "Moments.lua loads first")
local Mover = assert(ns.Mover, "the core's move tools load first")
local PromptMove = assert(ns.PromptMove, "the core's move tools load first")
local Layout = assert(ns.CombatLayout, "Layout.lua loads first")
local InCombatLockdown = _G.InCombatLockdown

local Move = {}
Moments.Move = Move

-- The tools themselves are the core's (Prompt/Move.lua); the names stay here.
Move.SNAP, Move.GAP, Move.GRID, Move.STEP, Move.BIG = Mover.SNAP, Mover.GAP, Mover.GRID, Mover.STEP, Mover.BIG
Move.GridOn, Move.SnapOn, Move.Snap = Mover.GridOn, Mover.SnapOn, Mover.Snap
Move.Paint, Move.Selected, Move.Grid, Move.Guides = Mover.Paint, Mover.Selected, Mover.Grid, Mover.Guides
Move.Step, Move.Cancel, Move.Dragging, Move.Nudge = Mover.Step, Mover.Cancel, Mover.Dragging, Mover.Nudge
Move.KeyDown, Move.Keys, Move.Panel, Move.FillPanel = Mover.KeyDown, Mover.Keys, Mover.Panel, Mover.FillPanel
Move.ApplyPanel, Move.OpenPanel, Move.Bar = Mover.ApplyPanel, Mover.OpenPanel, Mover.Bar

-- The card and the spot's handles, and the fight buttons' own.
local movers = {}
local spots = {}
-- All in one spot: the spot's box is the mover, not the cards.
local stacked = false

local function Profile() return ns.db and ns.db.profile end
local function Round(v) return math.floor(v + 0.5) end

-- What a mover snaps to: the buff prompt, and for a card each other card on show;
-- the screen round the buff prompt (left, right, bottom, top); its middle.
local function Targets(slot)
	local hw, hh, screen = Moments.Around()
	local boxes = {}
	if hw then boxes[1] = { 0, 0, hw, hh, L["the buff prompt"] } end
	if slot then
		for n = 1, Moments.MAX do
			local o = Moments:Slot(n)
			if o and o ~= slot and o.armed and o.placedAt and o.placedSize and o.button:IsShown() then
				boxes[#boxes + 1] = { o.placedAt[1], o.placedAt[2], o.placedSize[1] / 2, o.placedSize[2] / 2,
					tostring(o.name or o.row.key) }
			end
		end
	end
	local centre = screen and { (screen[1] + screen[2]) / 2, (screen[3] + screen[4]) / 2 }
	return boxes, screen, centre
end
Move.Targets = Targets

---------------------------------------------------------------------------
-- what a card, or the spot, is to the tools
---------------------------------------------------------------------------

local function Name(slot)
	return slot and tostring(slot.name or slot.row.key) or L["Combat cards"]
end

-- Whether a box at x, y of this size stays on the screen: nil when it does.
local function EdgeHit(W, H)
	local _, _, screen = Moments.Around()
	return function(x, y)
		if screen and W and (x - W / 2 < screen[1] or x + W / 2 > screen[2] or y - H / 2 < screen[3] or y + H / 2 > screen[4]) then
			return false
		end
		return nil
	end
end

-- The spec the tools take for a card's handle (slot) or the spot's box (nil).
local function SpecFor(frame, slot)
	local spec = { id = slot and slot.row.key or "@row" }
	function spec.name() return Name(slot) end
	function spec.where()
		if slot then return slot.placedAt end
		return Moments.rowAt
	end
	function spec.size()
		if slot and slot.placedSize then return slot.placedSize[1], slot.placedSize[2] end
	end
	function spec.origin() return Moments.PromptCentre() end
	-- Only in the move mode: a look shown or a setting tried never drags.
	function spec.canDrag() return Moments.Moving() end
	function spec.targets() return Targets(slot) end
	-- The size: a card's own beside the others' (Moments.SaveCardSize), the spot's the size of
	-- the cards.
	if slot then
		-- The least is where the card stops shrinking (Moments.SizeFloor), read again at
		-- every Place (Move.Show): the wheel and the slider stop there.
		spec.scaleMin, spec.scaleMax = Moments.SizeFloor(), Moments.SIZE_MAX
		function spec.scaleGet() return Moments.SizeOf(slot.row.key) end
		function spec.scaleSet(value) return Moments.SaveCardSize(slot, value) end
	else
		spec.scaleMin, spec.scaleMax = 0.75, 2
		function spec.scaleGet()
			local db = Profile()
			return (db and type(db.moments) == "table" and tonumber(db.moments.cardSize) or 150) / 100
		end
		function spec.scaleSet(value)
			local db = Profile()
			if InCombatLockdown() or not (db and type(db.moments) == "table") then return false end
			db.moments.cardSize, db.moments.combatPromptSizeSet = Round(value * 100), true
			Moments.Place(db.prompt)
			return true
		end
	end
	if slot then
		-- Built once for a drag: what a card would sit on there.
		function spec.hit() return (Moments.Hitter(slot)) end
		spec.nudgeHit = spec.hit
		function spec.save(x, y) return Moments.SaveCardAt(slot, x, y) end
		function spec.back() Moments.ForgetCard(slot) end
		spec.backLabel = L["Back in the row"]
		-- The card follows its handle while it is dragged.
		function spec.follow(handle)
			local b = slot.button
			b:ClearAllPoints()
			b:SetPoint("CENTER", handle, "CENTER", 0, 0)
		end
	else
		-- The spot has only the screen's edge to keep to.
		function spec.nudgeHit() return EdgeHit(frame:GetWidth(), frame:GetHeight()) end
		function spec.save(x, y) return Moments.SaveRowAt(x, y) end
		function spec.back() Moments.ForgetRow() end
		spec.backLabel = L["Reset"]
	end
	spec.hint = L["From the buff prompt's centre, in points: right and up are positive."]
	-- Beside the buff prompt, attached: it moves with the prompt.
	function spec.promptBox()
		local hw, hh = Moments.Around()
		return hw and { 0, 0, hw, hh } or nil
	end
	function spec.attachGet() return Layout.AttachGet(spec.id) end
	function spec.attachSet(side)
		local db = Profile()
		if InCombatLockdown() or not (db and type(db.moments) == "table") then return end
		local m = db.moments
		if side == nil then
			-- Let go: where it sits becomes its own place.
			local at = slot and slot.placedAt or Moments.rowAt
			Layout.AttachSet(spec.id, nil)
			if at and slot then
				m.places = type(m.places) == "table" and m.places or {}
				m.places[spec.id] = { x = Round(at[1]), y = Round(at[2]) }
			elseif at then
				m.promptX, m.promptY = Round(at[1]), Round(at[2])
			end
		else
			Layout.AttachSet(spec.id, side)
			if slot and type(m.places) == "table" then
				m.places[spec.id] = nil
				if next(m.places) == nil then m.places = nil end
			end
		end
		Moments.Place(db.prompt)
	end
	-- A drag let go of unsaved: the cards go back to their places.
	function spec.restore()
		local db = Profile()
		if db then Moments.Place(db.prompt) end
	end
	return spec
end

---------------------------------------------------------------------------
-- the fight buttons: break free and the cure
---------------------------------------------------------------------------

-- Where a fight button's centre is from the buff prompt's, in UIParent's units.
local function OffsetNow(button)
	local px, py = Moments.PromptCentre()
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

-- A fight button's handle keeps a size of its own, as a card's does (Moments.lua's
-- handle): a drag clears its anchors, and a handle sized only by them is left 0 x 0.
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
	function spec.origin() return Moments.PromptCentre() end
	function spec.canDrag() return Mover.IsOpen(PromptMove.host) end
	function spec.targets() return Targets(nil) end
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
		local hw, hh = Moments.Around()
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
	local db = Profile()
	h.face.icon:SetTexture(file)
	ns.MomentCard.DressSquare(h.face, Moments.CombatStyle(db.prompt), size)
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
	-- The look's face on the box, only while it is moved: the spell's icon in the combat
	-- card look, its name under it.
	local f = CreateFrame("Frame", nil, h)
	f:SetAllPoints(h)
	f:SetFrameLevel(h:GetFrameLevel() + 1)
	h.moverArt:SetFrameLevel(h:GetFrameLevel() + 3)
	h.face = { frame = f, owner = f, shot = f:CreateTexture(nil, "ARTWORK", nil, 0), icon = f:CreateTexture(nil, "ARTWORK", nil, 3) }
	h.face.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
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

-- The buff prompt moved by dx, dy: a fight button with a place of its own gave that much
-- back already (Moments.Pin walks every place kept, the cards' and these); one that was
-- never moved becomes a place of its own, so it stays where it stands.
local function PinFight(dx, dy)
	if InCombatLockdown() then return end
	-- Every button that has no place yet is read first, while both still hang where the
	-- prompt's spot put them (the cure hangs on break free), then given its place, and
	-- only then are both put again, those that already had one included (Moments.Pin
	-- moved the number, not the button).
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

-- The cards and the fight buttons share the move with the buff prompt: the same bar,
-- grid, keys and Done (Prompt/Move.lua). What is theirs goes in with them: Reset all.
-- The frames of the move the bar lists: the combat prompt (a card, or the spot's box in one
-- spot) and the fight buttons; each off says why.
local function CardFrame()
	if not (Moments.Moving() and Moments.AnyArmed()) then return nil end
	if stacked then
		local anchor = Moments.Anchor()
		return anchor:IsMouseEnabled() and anchor or nil
	end
	for n = 1, Moments.MAX do
		local slot = Moments:Slot(n)
		if slot and slot.handle and slot.handle:IsShown() then return slot.handle end
	end
	return nil
end

local function FightFrame()
	for _, def in ipairs(FIGHT) do
		local h = spots[def.key]
		if h and h:IsShown() then return h end
	end
	return nil
end

-- What the move keeps of the combat frames, one step of undo: the row's start, each card's
-- own place, the fight buttons' places, and what is attached to the buff prompt.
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
		return { promptX = m.promptX, promptY = m.promptY, places = CopyPlaces(m.places), attach = CopyFlat(m.attach),
			sizes = CopyFlat(m.sizes), cardSize = m.cardSize }
	end,
	set = function(d)
		local db = Profile()
		local m = db and db.moments
		if InCombatLockdown() or type(m) ~= "table" then return end
		m.promptX, m.promptY, m.places, m.attach = d.promptX, d.promptY, CopyPlaces(d.places), CopyFlat(d.attach)
		m.sizes, m.cardSize = CopyFlat(d.sizes), d.cardSize
		Moments.Place(db.prompt)
		ReplaceFight()
	end,
})

PromptMove.RegisterProvider({
	module = "combat",
	frames = function()
		local card, fight = CardFrame(), FightFrame()
		return {
			{ name = L["Combat cards"], on = card ~= nil, frame = function() return CardFrame() end,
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
		Moments.Preview(true, true)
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
				Moments.Preview(true, true)
			end
		end },
	},
})
PromptMove.RegisterFollower({
	pin = function(dx, dy)
		Moments.Pin(dx, dy)
		PinFight(dx, dy)
	end,
})

---------------------------------------------------------------------------
-- the movers
---------------------------------------------------------------------------

-- A card's handle, or the spot's drag frame (slot nil), made a mover.
function Move.Dress(frame, slot)
	if frame.moverArt then return end
	frame.moverSlot = slot
	Mover.Dress(frame, SpecFor(frame, slot))
	movers[#movers + 1] = frame
end

-- From every Place (Moments.lua): the move's movers up while the cards are moved, the
-- grid alone while a look or a setting is shown, nothing else.
function Move.Show(on, isStacked)
	if not on or InCombatLockdown() then
		Move.Close()
		-- The fight buttons stay in a move that has no card to show.
		if joined and not InCombatLockdown() then ShowFight() end
		Mover.ShowGrid(Moments.Previewing())
		return
	end
	stacked = isStacked == true
	-- The buff prompt is unlocked into the same move, and outlined by it.
	PromptMove.Join()
	Mover.Open(PromptMove.host)
	for _, frame in ipairs(movers) do
		local slot = frame.moverSlot
		local shown = frame:IsShown() and frame:IsMouseEnabled() and (slot ~= nil) == (not stacked)
		frame.moverArt:SetShown(shown)
		if slot and frame.mover then frame.mover.scaleMin = Moments.SizeFloor() end
		if shown then
			frame.moverArt.name:SetText(Name(slot))
			Mover.Paint(frame)
		else
			Mover.Deselect(frame)
		end
	end
	ShowFight()
end

-- A fight button's mover, for tests.
function Move.FightHandle(key) return spots[key] end

function Move.Open() return Moments.Moving() and Mover.IsOpen(PromptMove.host) end

-- The move over (Done, Escape, a fight's start before the lockdown, the preview
-- ended): the drag dropped unsaved, the keys let go, the tools hidden.
-- The mode itself is PromptMove's (Done, a lock, a fight): this only lets go of what is
-- the cards': a drag dropped unsaved, their outlines taken down.
function Move.Close()
	if Mover.Dragging() then Mover.Cancel() end
	for _, frame in ipairs(movers) do
		frame.moverArt:Hide()
		Mover.Deselect(frame)
	end
end
