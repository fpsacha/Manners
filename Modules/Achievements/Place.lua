-- Manners: Achievements -- where its two frames on screen sit: the notice's
-- banner (Banner.lua) and the pinned goals (Strip.lua). Each is moved by the
-- one move mode every Move control opens (Prompt/Move.lua): a handle over the
-- frame, snapped, nudged and undone there. Outside that mode neither moves.
--
-- A.Placeable(p) takes { id, name, chip (its name on the move's bar), default =
-- { point, relPoint, x, y }, saved() (the table its place is kept in), frame()
-- (made when first asked for), wanted() (whether it has a part in a move now),
-- why() (what to turn on when it has none, for the move's bar), show(on) (put up
-- to be moved, or done), hangs (kept by its top edge, for one that grows) } and gives it Put, Reset, Moving, Handle and Stop.

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("achievements"), "Manners module API is missing")
local L = ns.L
local A = assert(ns.Achievements, "Defs.lua comes first")
local Mover, PromptMove = ns.Mover, ns.PromptMove
local InCombatLockdown = _G.InCombatLockdown

local POINTS = { CENTER = true, TOP = true, BOTTOM = true, LEFT = true, RIGHT = true,
	TOPLEFT = true, TOPRIGHT = true, BOTTOMLEFT = true, BOTTOMRIGHT = true }

local function Round(v) return math.floor(v + 0.5) end

-- The screen's size, nil where the client cannot say.
local function Screen()
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	if type(sw) ~= "number" or type(sh) ~= "number" or sw <= 0 or sh <= 0 then return nil end
	return sw, sh
end

-- What the move tools ask of it: where it is, from the middle of the screen.
local function Spec(p)
	local spec = { id = "@" .. p.id, name = function() return p.name end, backLabel = L["Reset position"],
		hint = L["From the middle of the screen, in points: right and up are positive."] }
	local function edges()
		local sw, sh = Screen()
		return sw and { -sw / 2, sw / 2, -sh / 2, sh / 2 } or nil
	end
	function spec.where()
		local sw, sh = Screen()
		local x, y = p.frame():GetCenter()
		if not sw or type(x) ~= "number" or type(y) ~= "number" then return nil end
		return { x - sw / 2, y - sh / 2 }
	end
	function spec.size() return p.frame():GetWidth(), p.frame():GetHeight() end
	function spec.origin()
		local sw, sh = Screen()
		if not sw then return nil end
		return sw / 2, sh / 2
	end
	function spec.canDrag() return Mover.IsOpen(PromptMove.host) and not InCombatLockdown() end
	function spec.targets()
		local box = PromptMove.Box()
		local screen = edges()
		return box and { { box[1], box[2], box[3], box[4], L["the buff prompt"] } } or {}, screen, screen and { 0, 0 } or nil
	end
	function spec.nudgeHit()
		local screen, w, h = edges(), p.frame():GetWidth(), p.frame():GetHeight()
		return function(x, y)
			if screen and (x - w / 2 < screen[1] or x + w / 2 > screen[2] or y - h / 2 < screen[3] or y + h / 2 > screen[4]) then
				return false
			end
			return nil
		end
	end
	function spec.save(x, y)
		if InCombatLockdown() or type(x) ~= "number" or type(y) ~= "number" then return false end
		local at = p.saved()
		if p.hangs then
			at.point, at.relPoint, at.x, at.y = "TOP", "CENTER", Round(x), Round(y + p.frame():GetHeight() / 2)
		else
			at.point, at.relPoint, at.x, at.y = "CENTER", "CENTER", Round(x), Round(y)
		end
		p.Put()
		return true
	end
	function spec.follow(handle)
		p.frame():ClearAllPoints()
		p.frame():SetPoint("CENTER", handle, "CENTER", 0, 0)
	end
	function spec.restore() p.Put() end
	function spec.back() p.Reset() end
	return spec
end

function A.Placeable(p)
	local handle
	local moving = false

	-- The handle as big as the frame, a size of its own: a drag clears its anchors, and
	-- one sized only by them is left 0 x 0.
	function p.Fit()
		if handle then handle:SetSize(p.frame():GetWidth(), p.frame():GetHeight()) end
	end
	-- The frame where it is kept, or where it starts; its handle over it.
	function p.Put()
		local f, at = p.frame(), p.saved()
		if not (POINTS[at.point] and type(at.x) == "number" and type(at.y) == "number") then at = p.default end
		f:ClearAllPoints()
		f:SetPoint(at.point, UIParent, POINTS[at.relPoint] and at.relPoint or at.point, at.x, at.y)
		if handle then
			handle:ClearAllPoints()
			handle:SetPoint("CENTER", f, "CENTER", 0, 0)
			p.Fit()
		end
	end
	function p.Reset()
		local at = p.saved()
		at.point, at.relPoint, at.x, at.y = nil, nil, nil, nil
		p.Put()
	end
	-- Whether it is up to be moved now.
	function p.Moving() return moving end
	function p.Handle() return handle end
	function p.Stop() end

	if not (Mover and PromptMove) then return p end

	local function Stop()
		if not moving then return end
		moving = false
		handle:EnableMouse(false)
		handle:Hide()
		handle.moverArt:Hide()
		Mover.Deselect(handle)
		p.show(false)
	end
	local function Start()
		if moving or InCombatLockdown() or not (A.Active() and p.wanted()) then return end
		moving = true
		p.show(true)
		if not handle then
			handle = CreateFrame("Frame", nil, UIParent)
			handle:SetFrameStrata("TOOLTIP")
			handle:SetClampedToScreen(true)
			handle:SetMovable(true)
			Mover.Dress(handle, Spec(p))
		end
		p.Put()
		handle:EnableMouse(true)
		handle:Show()
		handle.moverArt:Show()
		handle.moverArt.name:SetText(p.name)
		Mover.Paint(handle)
	end
	p.Stop = Stop

	-- Its place is one step of undo with the rest of the move.
	Mover.Track({
		get = function()
			local at = p.saved()
			return { point = at.point, relPoint = at.relPoint, x = at.x, y = at.y }
		end,
		set = function(d)
			local at = p.saved()
			at.point, at.relPoint, at.x, at.y = d.point, d.relPoint, d.x, d.y
			if moving then p.Put() end
		end,
	})
	PromptMove.RegisterProvider({
		module = "achievements",
		-- Listed either way while the module is on: the one that is off says why.
		frames = function()
			if not A.Active() then return {} end
			return { { name = p.chip, on = moving, why = p.why(), frame = p.Handle } }
		end,
		active = p.Moving,
		start = Start,
		stop = Stop,
	})
	return p
end

-- What every Move button of the page does, and its words.
function A.BeginMove()
	if PromptMove then api:Guard("achievements move", PromptMove.Begin, "achievements") end
end
