-- Manners: Combat -- shared placement for the optional secure fight buttons.

local ns = assert(MannersAPI:ModuleContext("combat"), "Manners module API is missing")

local Layout = {}
ns.CombatLayout = Layout

local GAP = 10

function Layout.Size(profile)
	profile = profile or {}
	return math.floor(math.max(24, math.min(48, tonumber(profile.iconSize) or 30))
		* (tonumber(profile.scale) or 1) + 0.5)
end

-- The place a fight button was dragged to (the move mode, Placement.lua): from the
-- centre of the buff prompt's spot, in whole points, kept with the cards' places.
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
end

function Layout.PlaceBelow(button, relative, profile)
	button:ClearAllPoints()
	button:SetPoint("TOP", relative, "BOTTOM", 0, -GAP)
	local size = Layout.Size(profile)
	button:SetSize(size, size)
end

function Layout.RightOf(...)
	for index = 1, select("#", ...) do
		local component = select(index, ...)
		if component and type(component.Button) == "function" then
			local button = component:Button()
			local macro = button and button:GetAttribute("macrotext1")
			if type(macro) == "string" and macro ~= "" then return button end
		end
	end
	return ns.Prompt.regions.button
end
