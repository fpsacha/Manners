-- Manners -- the groups of fight cards in the one move mode (Move on screen,
-- Prompt/Move.lua: ns.PromptMove, ns.Mover).
--
-- The move mode is the core's: a bar of tools at the top of the screen (Grid, Snap,
-- Done), a light grid, an outline and a name on everything that moves, snapping,
-- the arrow keys, a typed place on a right-click. This file puts what is Combat's in
-- it, as a provider: each group of cards is one mover (Modules/Combat/Groups.lua keeps
-- its place, from the middle of the screen). The bar's Reset all is here too.
--
-- The cards are the real ones (Moments.Preview); the cure, break free, Mend Pet and the
-- wards, whose secure buttons a fight alone shows, stand there as a plain picture of
-- themselves (Faces). Where a group is dropped it stays, over whatever is there.
--
-- COMBAT: a fight's start ends the move before the lockdown (Moments:Take ->
-- Refresh -> ClosePreview -> Close): the keys are let go, the drag dropped
-- unsaved, everything hidden. SetPropagateKeyboardInput is never called in a
-- fight. Nothing here runs while nothing is being moved: the drag's OnUpdate frame
-- is shown only during a drag.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local L = ns.L
local Moments = assert(ns.Moments, "Moments.lua loads first")
local Groups = assert(Moments.Groups, "Groups.lua loads first")
local Layout = assert(ns.CombatLayout, "Layout.lua loads first")
local Mover = assert(ns.Mover, "the core's move tools load first")
local PromptMove = assert(ns.PromptMove, "the core's move tools load first")
local InCombatLockdown = _G.InCombatLockdown

local Move = {}
Moments.Move = Move

-- The layer the cards are drawn on while they are moved (Moments.lua, MOVE_STRATA).
local STRATA = "FULLSCREEN_DIALOG"

---------------------------------------------------------------------------
-- a group as a mover
---------------------------------------------------------------------------

local function Anywhere() return nil end

-- One group to the tools, by its number. Its place is from the middle of the screen.
local function Spec(i)
	local spec = { id = "@group" .. i, scaleMin = Groups.SIZE_MIN / Groups.USUAL, scaleMax = Groups.SIZE_MAX / Groups.USUAL }
	local function Placed() return Groups.placed[i] end
	function spec.name() return L["Combat cards"] end
	function spec.where()
		local p = Placed()
		return p and { p.x, p.y } or nil
	end
	function spec.size()
		local p = Placed()
		if p then return p.w, p.h end
	end
	function spec.origin()
		local w, h = Groups.Screen()
		return w / 2, h / 2
	end
	function spec.canDrag() return Moments.Moving() and Placed() ~= nil end
	-- It lines up with the buff prompt and with the other groups.
	function spec.targets()
		local w, h = spec.origin()
		local boxes, prompt = {}, PromptMove.Box()
		if prompt then boxes[1] = { prompt[1], prompt[2], prompt[3], prompt[4], L["the buff prompt"] } end
		for k, p in pairs(Groups.placed) do
			if k ~= i then boxes[#boxes + 1] = { p.x, p.y, p.w / 2, p.h / 2, L["the other cards"] } end
		end
		return boxes, { -w, w, -h, h }, { 0, 0 }
	end
	-- An icon's size, as a share of the usual one.
	function spec.scaleGet()
		local p = Placed()
		return (p and p.size or Groups.USUAL) / Groups.USUAL
	end
	function spec.scaleSet(value) return Groups.Resize(i, value * Groups.USUAL) end
	-- The player's place is allowed wherever it is.
	function spec.nudgeHit() return Anywhere end
	function spec.save(x, y) return Groups.Move(i, x, y) end
	function spec.back() Groups.SavePlace(i, "under") end
	-- A drag let go of unsaved.
	function spec.restore() Moments.Place() end
	spec.backLabel = L["Reset position"]
	spec.hint = L["From the middle of the screen, in points: right and up are positive."]
	return spec
end

-- The arrangement as the move began.
local began

-- The move begun for the cards alone (Move on screen on the Fight page): the short bar,
-- about the first group.
function Move.Focus()
	local i = Groups.First()
	return {
		title = L["Drag your row"], sizeMin = Groups.SIZE_MIN, sizeMax = Groups.SIZE_MAX,
		frame = function() return Moments.Moving() and Groups.placed[i] and Groups.Frame(i) or nil end,
		sizeGet = function() return Groups.placed[i] and Groups.placed[i].size or Groups.USUAL end,
		sizeSet = function(size) return Groups.Resize(i, size) end,
		moved = function()
			local p, b = Groups.placed[i], began and began.placed[i]
			return p ~= nil and b ~= nil and (p.x ~= b.x or p.y ~= b.y or p.size ~= b.size or p.upright ~= b.upright)
		end,
		back = function() if began then Groups.Restore(began.groups) end end,
	}
end

---------------------------------------------------------------------------
-- the cards a fight alone shows
---------------------------------------------------------------------------

local faces = {}

-- A plain picture of each of them at its place, or none.
local function Faces(shown)
	for _, card in ipairs(Layout.Cards()) do
		local at, f = shown and Groups.at[card.key], faces[card.key]
		if at and not f then
			f = CreateFrame("Frame", nil, UIParent)
			f:EnableMouse(false)
			f:SetFrameStrata(STRATA)
			f.look = Layout.Face(f)
			faces[card.key] = f
		end
		if at then
			local p, look = Groups.placed[at.group], Groups.Look()
			local file, _, word = card.face()
			f:ClearAllPoints()
			f:SetPoint("CENTER", Groups.Frame(at.group), "CENTER", at.x - p.x, at.y - p.y)
			f:SetSize(at.cell, at.cell)
			f.look.icon:SetTexture(file)
			-- At rest, as the real cards stand in the move.
			ns.MomentCard.Edge(f.look.art, { 0, 0, 0 })
			f.look.word:SetText(word or "")
			Layout.Dress(f.look, look.frame, at.size, look.words and (p.side or "under") or nil, ns.MomentCard.WordRoom(at.size), { word or "" })
		end
		if f then f:SetShown(at ~= nil and at ~= false) end
	end
end
function Move.FaceOf(key) return faces[key] end

---------------------------------------------------------------------------
-- the bar's own button, and the provider
---------------------------------------------------------------------------

local function RowFrame()
	local i = Groups.First()
	return Moments.Moving() and Groups.placed[i] and Groups.Frame(i) or nil
end

-- What the move keeps of the cards, one step of undo: the groups.
Mover.Track({
	get = function() return Groups.Copy() end,
	set = function(list) Groups.Restore(list) end,
})

-- Whether the cards are part of the move now.
local joined = false

PromptMove.RegisterProvider({
	module = "combat",
	frames = function()
		local card = RowFrame()
		return { { name = L["Combat cards"], on = card ~= nil, frame = RowFrame,
			why = L["Turn on an action in In a fight to see its card here."] } }
	end,
	-- With no card on there is nothing of Combat's to move.
	active = function() return joined and (Moments.Moving() or not Moments.AnyArmed()) end,
	joined = function() return joined end,
	start = function()
		joined = true
		Moments.Preview(true)
	end,
	stop = function()
		joined = false
		Moments.EndPreview()
	end,
	extras = {
		{ key = "reset", text = L["Reset all"], width = 90, func = function()
			local before = Mover.Snapshot()
			if Moments:ResetPosition() then Mover.Push(before) end
		end },
	},
})

---------------------------------------------------------------------------
-- the groups' movers
---------------------------------------------------------------------------

local highest = 0

local function Rest(frame)
	Mover.Mouse(frame, false)
	frame.moverArt:Hide()
	Mover.Deselect(frame)
end

-- From every Place while the cards are moved, and as the move begins.
function Move.Show()
	if InCombatLockdown() then return end
	-- The buff prompt is unlocked into the same move, and outlined by it.
	PromptMove.Join()
	Mover.Open(PromptMove.host)
	if not began then
		began = { groups = Groups.Copy(), placed = {} }
		for i, p in pairs(Groups.placed) do began.placed[i] = p end
	end
	for i in ipairs(Groups.List()) do highest = math.max(highest, i) end
	for i = 1, highest do
		local frame = Groups.Frame(i)
		if Groups.placed[i] then
			if not frame.moverArt then
				Mover.Dress(frame, Spec(i))
				-- A little room round the cards, and no wash over them.
				frame.moverArt:ClearAllPoints()
				frame.moverArt:SetPoint("TOPLEFT", frame, "TOPLEFT", -8, 8)
				frame.moverArt:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 8, -8)
				frame.moverArt.fill:SetAlpha(0)
			end
			Mover.Mouse(frame, true)
			frame.moverArt:Show()
			frame.moverArt.name:SetText(frame.mover.name())
			Mover.Paint(frame)
		elseif frame.moverArt then
			Rest(frame)
		end
	end
	Faces(true)
end

function Move.Open() return Moments.Moving() and Mover.IsOpen(PromptMove.host) end

-- The move over (Done, Escape, a fight's start before the lockdown): the drag dropped
-- unsaved, the outlines taken down. The mode itself is PromptMove's.
function Move.Close()
	if Mover.Dragging() then Mover.Cancel() end
	for i = 1, highest do
		if Groups.Frame(i).moverArt then Rest(Groups.Frame(i)) end
	end
	began = nil
	Faces(false)
end
