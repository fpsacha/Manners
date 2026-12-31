-- Manners: Achievements -- where its two frames on screen sit: the notice's
-- banner (Banner.lua) and the pinned goals (Strip.lua). Each is a piece of the
-- move screen every Move control opens (Prompt/Move.lua). Outside it neither moves.
--
-- A.Placeable(p) takes { id, default = { point, relPoint, x, y }, saved() (the table its
-- place is kept in), frame() (made when first asked for), wanted() (whether it has a part
-- in a move now), strata (its layer out of the move), show(on) (put up to be moved, or done), hangs (kept by its top edge, for
-- one that grows), and for one that can be made bigger sized() (a share of its usual size)
-- and resize(share) } and gives it Put, Reset, Moving and Stop.

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("achievements"), "Manners module API is missing")
local A = assert(ns.Achievements, "Defs.lua comes first")
local Mover, PromptMove = ns.Mover, ns.PromptMove
local InCombatLockdown = _G.InCombatLockdown

local POINTS = { CENTER = true, TOP = true, BOTTOM = true, LEFT = true, RIGHT = true,
	TOPLEFT = true, TOPRIGHT = true, BOTTOMLEFT = true, BOTTOMRIGHT = true }

-- What the move screen asks of it.
local function Thing(p)
	local thing = { id = "@" .. p.id, up = p.Moving, restore = p.Put, back = p.Reset,
		-- A click on it is about achievements, never a spell.
		clicks = function() return false end }
	function thing.where()
		local sw, sh = Mover.Screen()
		local x, y = p.frame():GetCenter()
		if not sw or type(x) ~= "number" or type(y) ~= "number" then return nil end
		return x - sw / 2, y - sh / 2
	end
	function thing.size() return p.frame():GetWidth(), p.frame():GetHeight() end
	function thing.put(x, y)
		p.frame():ClearAllPoints()
		p.frame():SetPoint("CENTER", UIParent, "CENTER", x, y)
	end
	function thing.save(x, y)
		if InCombatLockdown() or type(x) ~= "number" or type(y) ~= "number" then return end
		local at = p.saved()
		if p.hangs then
			at.point, at.relPoint, at.x, at.y = "TOP", "CENTER", x, y + p.frame():GetHeight() / 2
		else
			at.point, at.relPoint, at.x, at.y = "CENTER", "CENTER", x, y
		end
		p.Put()
	end
	function thing.away() return p.saved().point ~= nil end
	function thing.fade(share) p.frame():SetAlpha(share) end
	if p.resize then
		thing.sizeMin, thing.sizeMax, thing.sizeUsual, thing.sizeStep, thing.percent = 0.5, 3, 1, 0.05, true
		thing.sizeGet = p.sized
		function thing.sizeSet(share) p.resize(math.floor(share * 100 + 0.5) / 100) end
	end
	return thing
end

function A.Placeable(p)
	local moving = false

	-- The frame where it is kept, or where it starts.
	function p.Put()
		local f, at = p.frame(), p.saved()
		if not (POINTS[at.point] and type(at.x) == "number" and type(at.y) == "number") then at = p.default end
		f:ClearAllPoints()
		f:SetPoint(at.point, UIParent, POINTS[at.relPoint] and at.relPoint or at.point, at.x, at.y)
	end
	function p.Reset()
		local at = p.saved()
		at.point, at.relPoint, at.x, at.y = nil, nil, nil, nil
		p.Put()
	end
	-- Whether it is up to be moved now.
	function p.Moving() return moving end
	function p.Stop() end

	if not (Mover and PromptMove) then return p end

	function p.Stop()
		if not moving then return end
		moving = false
		p.frame():SetFrameStrata(p.strata)
		p.show(false)
	end
	local function Start()
		if moving or InCombatLockdown() or not (A.Active() and p.wanted()) then return end
		moving = true
		p.show(true)
		p.frame():SetFrameStrata(PromptMove.STRATA)
		p.Put()
	end

	Mover.AddThing(Thing(p))
	-- Its place and size are one step of undo with the rest of the move.
	Mover.Track({
		get = function()
			local at = p.saved()
			return { point = at.point, relPoint = at.relPoint, x = at.x, y = at.y, share = p.sized and p.sized() }
		end,
		set = function(d)
			local at = p.saved()
			at.point, at.relPoint, at.x, at.y = d.point, d.relPoint, d.x, d.y
			if p.resize and p.sized() ~= d.share then p.resize(d.share) end
			if moving then p.Put() end
		end,
	})
	PromptMove.RegisterProvider({ active = p.Moving, start = Start, stop = function() p.Stop() end })
	return p
end

-- What every Move button of the page does: the banner, if there is one, is chosen.
function A.BeginMove()
	if PromptMove then api:Guard("achievements move", PromptMove.Begin, "achievements", "@achievementBanner") end
end
