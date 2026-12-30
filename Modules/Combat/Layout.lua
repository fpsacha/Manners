-- Manners: Combat -- shared placement for the optional secure fight buttons.

local ns = assert(MannersAPI:ModuleContext("combat"), "Manners module API is missing")

local Layout = {}
ns.CombatLayout = Layout

local GAP = 10
local USUAL = 30
Layout.GAP = GAP

-- A button can fade under a stationary pointer. A late mouse exit can
-- arrive after a different button has already taken the tooltip.
function Layout.HideTip(button)
	local tip = _G.GameTooltip
	if tip and tip:IsOwned(button) then tip:Hide() end
end

function Layout.Size(profile)
	profile = profile or {}
	return math.floor(math.max(24, math.min(48, tonumber(profile.iconSize) or USUAL))
		* (tonumber(profile.scale) or 1) + 0.5)
end

-- How big the buff prompt's own units are against UIParent's.
local function Ratio(b)
	local s, us = b:GetEffectiveScale(), UIParent:GetEffectiveScale()
	if type(s) == "number" and type(us) == "number" and s > 0 and us > 0 then return s / us end
	return 1
end

-- The buff prompt's centre in UIParent's units, the fight buttons' own: a prompt with a
-- scale of its own answers GetCenter in its scaled units, so a place worked out from it
-- unconverted would land away from where it was dropped.
function Layout.PromptCentre()
	local b = ns.Prompt.regions.button
	if not b then return nil end
	local x, y = b:GetCenter()
	if type(x) ~= "number" or type(y) ~= "number" then return nil end
	local k = Ratio(b)
	return x * k, y * k
end

-- The buff prompt's half width and height, and the screen round it (left, right, bottom,
-- top), in the same units; the screen nil where the client cannot say.
function Layout.Around()
	local b = ns.Prompt.regions.button
	if not b then return nil end
	local k = Ratio(b)
	local w, h = b:GetWidth(), b:GetHeight()
	if type(w) ~= "number" or type(h) ~= "number" or w <= 0 or h <= 0 then return nil end
	local cx, cy = b:GetCenter()
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	if type(cx) ~= "number" or type(cy) ~= "number" or type(sw) ~= "number" or type(sh) ~= "number"
		or sw <= 0 or sh <= 0 then
		return w * k / 2, h * k / 2, nil
	end
	return w * k / 2, h * k / 2, { -cx * k, sw - cx * k, -cy * k, sh - cy * k }
end

-- The place a fight button was dragged to (the move mode, Placement.lua): from the
-- centre of the buff prompt's spot, in whole points (moments.places).
function Layout.Spot(key)
	local db = ns.db and ns.db.profile
	local places = db and type(db.moments) == "table" and db.moments.places
	local at = type(places) == "table" and key and places[key]
	local x, y = type(at) == "table" and tonumber(at.x), type(at) == "table" and tonumber(at.y)
	if x and y then return x, y end
	-- Attached to a side of the buff prompt: the place that side gives a button this size.
	local side = Layout.AttachGet(key)
	if side and db then
		local size = Layout.Size(db.prompt)
		local ox, oy = ns.PromptMove.AttachOffset(side, size, size)
		if ox then return math.floor(ox + 0.5), math.floor(oy + 0.5) end
	end
	return nil
end

-- A frame of the move that moves with the buff prompt: moments.attach[key] is the side
-- of the prompt it sits on ("left", "right", "above", "under"), nil for none.
local SIDES = { left = true, right = true, above = true, under = true }
function Layout.AttachGet(key)
	local db = ns.db and ns.db.profile
	local attach = db and type(db.moments) == "table" and db.moments.attach
	local side = type(attach) == "table" and key and attach[key]
	return SIDES[side] and side or nil
end

function Layout.AttachSet(key, side)
	local db = ns.db and ns.db.profile
	if not (db and type(db.moments) == "table" and key) or (side ~= nil and not SIDES[side]) then return false end
	local m = db.moments
	if side == nil then
		if type(m.attach) == "table" then
			m.attach[key] = nil
			if next(m.attach) == nil then m.attach = nil end
		end
		return true
	end
	m.attach = type(m.attach) == "table" and m.attach or {}
	m.attach[key] = side
	return true
end

-- The words on and beside a button (`button.words`, listed where it is made) grow with
-- it: whoever raises the prompt's Scale could not read it.
function Layout.Words(button, size)
	for _, text in ipairs(button.words or {}) do text:SetTextScale(math.max(1, size / USUAL)) end
end

-- Beside `relative`, or, for a button with a key, where it was dragged to: from the
-- buff prompt's spot (ns.PromptMove.Anchor, which a drag of the prompt leaves behind).
function Layout.PlaceRight(button, relative, profile, key)
	button:ClearAllPoints()
	local x, y = Layout.Spot(key)
	if x then
		button:SetPoint("CENTER", ns.PromptMove.Anchor(), "CENTER", x, y)
	else
		if key and relative == ns.Prompt.regions.button then relative = ns.PromptMove.Anchor() end
		button:SetPoint("LEFT", relative, "RIGHT", GAP, 0)
	end
	local size = Layout.Size(profile)
	button:SetSize(size, size)
	Layout.Words(button, size)
end

-- The glow of a lit button: a pulse, or with Animations on Calm the same light standing
-- still. Off, both are put away. Regions alone, so a fight may have it.
function Layout.Glow(glow, pulse, on)
	local loops = on and ns.Prompt.lib.FullEffects()
	if loops then
		if not pulse:IsPlaying() then pulse:Play() end
	else
		pulse:Stop()
		glow:SetAlpha(on and 0.6 or 1)
	end
	glow:SetShown(on)
end

function Layout.PlaceBelow(button, relative, profile)
	button:ClearAllPoints()
	button:SetPoint("TOP", relative, "BOTTOM", 0, -GAP)
	local size = Layout.Size(profile)
	button:SetSize(size, size)
	Layout.Words(button, size)
end

-- Whether a box w wide and h high, centred at x, y from the buff prompt's centre, is
-- clear of the prompt.
function Layout.Clear(x, y, w, h)
	local hw, hh = Layout.Around()
	return not hw or math.abs(x) >= hw + w / 2 or math.abs(y) >= hh + h / 2
end

-- Whether that box is on the screen too (a button past the edge is pushed back, onto the
-- one beside it) and clear of the break-free button: at its own place, else at the
-- prompt's right.
function Layout.Roomy(x, y, w, h)
	local hw, _, screen = Layout.Around()
	if screen and (x - w / 2 < screen[1] or x + w / 2 > screen[2] or y - h / 2 < screen[3] or y + h / 2 > screen[4]) then
		return false
	end
	if not (hw and ns.BreakFree and ns.BreakFree.Applies()) then return true end
	local size = Layout.Size(ns.db.profile.prompt)
	local bx, by = Layout.Spot("@breakfree")
	if not bx then bx, by = hw + GAP + size / 2, 0 end
	return math.abs(x - bx) >= (w + size) / 2 or math.abs(y - by) >= (h + size) / 2
end

-- Whether the place at the right of a button centred at x, y (from the buff prompt's
-- centre) is clear of the prompt, for a column of `rows` buttons there: a cover on the
-- prompt would take every click of it for the whole fight.
local function RightClear(profile, x, y, rows)
	local size = Layout.Size(profile)
	local step = size + GAP
	for n = 0, rows - 1 do
		if not Layout.Clear(x + step, y - n * step, size, size) then return false end
	end
	return true
end

-- The break-free button, for a fight button that hangs at its right, or nil: nobody has
-- it, or it was put at the prompt's left, where its right is the prompt itself. The
-- place is read only for one that has been moved: by default it is the prompt's right.
function Layout.BesideBreakFree(profile, rows)
	local bf = ns.BreakFree
	local button = bf and bf.Applies() and bf:Button() or nil
	if not button then return nil end
	local x, y = Layout.Spot("@breakfree")
	if x and not RightClear(profile, x, y, rows or 1) then return nil end
	return button
end

-- What the reactive wards (two, one under the other) hang at the right of: the cure's
-- button or break free, the first of them armed with that place clear of the prompt and
-- of the other one; else the prompt. With neither ever moved it is simply the first of
-- them, as each hangs at the right of the one before.
local function Armed(component)
	local button = component and type(component.Button) == "function" and component:Button()
	local macro = button and button:GetAttribute("macrotext1")
	return type(macro) == "string" and macro ~= "" and button or nil
end

function Layout.WardsBeside(profile)
	local cure, bf = Armed(ns.CureFight), Armed(ns.BreakFree)
	local cx, cy = Layout.Spot("@cure")
	local bx, by = Layout.Spot("@breakfree")
	local prompt = ns.Prompt.regions.button
	if not cx and not bx then return cure or bf or prompt end
	local hw = Layout.Around()
	if not hw then return cure or bf or prompt end
	local size = Layout.Size(profile)
	local step = size + GAP
	local rows = cure and ns.CureFight:Button(2) and 2 or 1
	-- Where each is, from the prompt's centre: its own place, or at the prompt's right;
	-- a cure never moved is at break free's right while that is clear (BesideBreakFree).
	if bf and not bx then bx, by = hw + GAP + size / 2, 0 end
	if cure and not cx then
		if bf and RightClear(profile, bx, by, rows) then cx, cy = bx + step, by else cx, cy = hw + GAP + size / 2, 0 end
	end
	-- Two wards at x, y against `n` buttons of one column at ox, oy.
	local function Over(x, y, ox, oy, n)
		if math.abs(x - ox) >= size then return false end
		return y + size / 2 > oy - (n - 1) * step - size / 2 and y - step - size / 2 < oy + size / 2
	end
	if cure and RightClear(profile, cx, cy, 2) and not (bf and Over(cx + step, cy, bx, by, 1)) then return cure end
	if bf and RightClear(profile, bx, by, 2) and not (cure and Over(bx + step, by, cx, cy, rows)) then return bf end
	return prompt
end
