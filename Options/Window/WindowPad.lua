-- Manners -- options window: a gamepad's way through it. The directional pad goes from one
-- control to the next, each with an ivory line round it and washed as under the pointer; the
-- bottom face button presses it, left and right move a slider, the top one puts a changed
-- setting back, the right one goes back a step as Escape does, and the shoulders turn the page.
--
-- Those nine buttons are lent by override bindings (SetOverrideBindingClick, the game's names for
-- them from Blizzard_SharedXML/Shared/GamepadConstants.lua of WoW Forever 1.60.1) for as long as
-- the window is open, a gamepad is switched on (ns.GamepadActive) and no fight is on; every other
-- button, and all of them once it is shut, are the game's. They are given back at the pull,
-- before the lockdown, and lent again after the fight.

local _, ns = ...
local UI = ns.WindowUI
local W = ns.WindowWidgets

local Pad = {}
UI.Pad = Pad

-- The game's name for each button, and what it does here.
local BUTTONS = { PADDUP = "up", PADDDOWN = "down", PADDLEFT = "left", PADDRIGHT = "right", PAD1 = "press", PAD2 = "back",
	PAD4 = "reset", PADLSHOULDER = "before", PADRSHOULDER = "after" }
-- A slider goes from end to end in this many presses, or in its own steps where they are larger.
local PRESSES = 20

-- The window it is in now, and the control it stands on.
local window, at, line, keys

-- What is over the window has the pad to itself: a question, or a list that is open.
local function Root()
	local asks = W.Asking()
	if asks and asks:IsVisible() then return asks end
	local over = W.ListPanel()
	if over then return over end
	return window
end

-- A frame's edges on the screen: left, right, top, bottom.
function Pad.Edges(f)
	local k = f:GetEffectiveScale()
	local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
	if not (l and r and t and b) then return nil end
	return l * k, r * k, t * k, b * k
end

-- Something to press: shown, live, with a use of its own, and no small sign the row has already.
local function Usable(f)
	if f.padSkip or not f:IsVisible() or f.IsEnabled and not f:IsEnabled() then return false end
	local kind = f:GetObjectType()
	if kind == "EditBox" or kind == "Slider" then return not (type(f.row) == "table" and f.row.item and W.Off(f.row)) end
	if kind ~= "Button" and kind ~= "CheckButton" or f:GetScript("OnClick") == nil then return false end
	local l, r, t, b = Pad.Edges(f)
	return l ~= nil and r - l >= 8 and t - b >= 8
end

local function Walk(f, out)
	for _, kid in ipairs({ f:GetChildren() }) do
		if kid:IsShown() then
			if Usable(kid) then out[#out + 1] = kid end
			Walk(kid, out)
		end
	end
	return out
end

-- Everything it can stand on now.
function Pad.Stops() return Walk(Root(), {}) end

local AXIS = { left = { -1, 0 }, right = { 1, 0 }, up = { 0, 1 }, down = { 0, -1 } }

-- The nearest control that way: what lies straight ahead comes before what lies aside.
local function Next(from, way)
	local l, r, t, b = Pad.Edges(from)
	if not l then return nil end
	local dx, dy = AXIS[way][1], AXIS[way][2]
	local cx, cy = (l + r) / 2, (t + b) / 2
	local best, least
	for _, f in ipairs(Pad.Stops()) do
		local fl, fr, ft, fb = Pad.Edges(f)
		if f ~= from and fl then
			local mx, my = (fl + fr) / 2, (ft + fb) / 2
			local ahead = dx ~= 0 and (mx - cx) * dx or (my - cy) * dy
			local gap = dx ~= 0 and math.max(0, dx > 0 and fl - r or l - fr) or math.max(0, dy > 0 and fb - t or b - ft)
			-- How far it lies aside: nothing where the two stand in line.
			local aside = dx ~= 0 and math.max(0, fb - t, b - ft) or math.max(0, fl - r, l - fr)
			if ahead > 1 then
				-- To the side, whatever stands on the same line comes first, however far.
				local far = gap + (dx ~= 0 and aside > 0 and 10000 or 3 * aside) + aside + ahead * 0.01 + (dx ~= 0 and math.abs(my - cy) or math.abs(mx - cx)) * 0.02
				if not least or far < least then best, least = f, far end
			end
		end
	end
	return best
end

Pad.Next = Next

local function Tell(f, script)
	local fn = f:GetScript(script)
	if fn then fn(f) end
end

local function Leave()
	if at then
		Tell(at, "OnLeave")
		if at.GetObjectType and at:GetObjectType() == "EditBox" and at:HasFocus() then at:ClearFocus() end
	end
	at = nil
	if line then line:Hide() end
end

-- Brings what it stands on into view, where it is on the page that scrolls.
local function Show(f)
	local view = UI.view
	local up = f
	while up and up ~= view.child do up = up:GetParent() end
	if not up or window ~= UI.frame then return end
	local _, _, top, foot = Pad.Edges(f)
	local _, _, vt, vb = Pad.Edges(view.scroll)
	if not (top and vt) then return end
	local k = view.scroll:GetEffectiveScale()
	if top > vt - 8 * k then UI.ScrollTo(view.scrollY - (top - vt) / k - 40)
	elseif foot < vb + 8 * k then UI.ScrollTo(view.scrollY + (vb - foot) / k + 40) end
end

local function StandOn(f)
	if at ~= f then Leave() end
	at = f
	if not f then return end
	Show(f)
	if not line then
		line = CreateFrame("Frame", nil, f)
		line:EnableMouse(false)
		W.FocusLine(line)
		Pad.line = line
	end
	line:SetParent(f)
	line:SetFrameLevel(f:GetFrameLevel() + 6)
	line:ClearAllPoints()
	line:SetAllPoints(f)
	line:Show()
	-- As the pointer has it: the wash, the tooltip and Reset before the control.
	Tell(f, "OnEnter")
end
Pad.StandOn = StandOn

function Pad.At() return at end

-- Where it begins: the page's first control, or that of whatever is over it.
local function First()
	local best, bt, bl
	local inside = Root() == UI.frame and UI.view.child or nil
	for _, f in ipairs(inside and Walk(inside, {}) or Pad.Stops()) do
		local l, _, t = Pad.Edges(f)
		if l and (not best or t > bt + 4 or t > bt - 4 and l < bl) then best, bt, bl = f, t, l end
	end
	return best or Pad.Stops()[1]
end
Pad.First = First

-- The ribbon of a changed setting nearest to what it stands on, in the same row.
local function Mark()
	local f = at
	while f and f ~= window do
		local best, least
		local _, _, t, b = Pad.Edges(at)
		for _, kid in ipairs({ f:GetChildren() }) do
			if kid.ribbon and kid:IsVisible() and kid:GetScript("OnClick") then
				local _, _, kt, kb = Pad.Edges(kid)
				local far = kt and math.abs((kt + kb) - (t + b)) or math.huge
				if not least or far < least then best, least = kid, far end
			end
		end
		if best then return best end
		f = f:GetParent()
	end
end

local function Slide(f, by)
	local row = f.row
	local lo, hi = f:GetMinMaxValues()
	local step = f:GetValueStep() or 0
	if not (row and lo and hi) or W.Off(row) then return end
	local each = (hi - lo) / PRESSES
	if step > 0 then each = math.max(step, math.floor(each / step + 0.5) * step) end
	W.Apply(row, math.max(lo, math.min(hi, (tonumber(ns.WindowBind.Value(row.item)) or lo) + by * each)))
end

local function TurnPage(by)
	if window ~= UI.frame or Root() ~= window then return end
	local pages, now = {}, 1
	for _, sec in ipairs(UI.Layout().rail) do
		for _, id in ipairs(UI.SectionPages(sec)) do
			if (UI.visiblePages or {})[id] then
				pages[#pages + 1] = id
				if id == UI.page then now = #pages end
			end
		end
	end
	Leave()
	UI.ShowPage(pages[(now - 1 + by) % #pages + 1])
	StandOn(First())
end

local function Back()
	if W.ListOpen() then W.CloseList()
	elseif W.Asking() then
		if W.Asking().no then W.Asking().no:Click("LeftButton") end
	elseif window == UI.frame and UI.Searching() then UI.CloseResults()
	elseif window == UI.frame and UI.changedOnly then UI.ShowChangedHere(false)
	else window:Hide() end
end

-- One press of the pad.
function Pad.Does(what)
	if not (window and window:IsShown()) then return end
	-- What it stood on has gone, with its page or its list.
	if at and not (at:IsVisible() and Usable(at)) then Leave() end
	if what == "back" then
		Leave()
		return Back()
	elseif what == "before" or what == "after" then
		return TurnPage(what == "after" and 1 or -1)
	elseif not at then
		return StandOn(First())
	elseif what == "press" then
		if at:GetObjectType() == "EditBox" then at:SetFocus()
		elseif at:GetObjectType() ~= "Slider" then
			local on = at
			Tell(on, "OnLeave")
			on:Click("LeftButton")
			-- The same control as it stands after the press; a list that opened has the pad.
			if at == on and on:IsVisible() and Root() == window then StandOn(on) elseif Root() ~= window then StandOn(First()) end
		end
	elseif what == "reset" then
		local mark = Mark()
		if mark then mark:Click("LeftButton") end
	elseif (what == "left" or what == "right") and at:GetObjectType() == "Slider" then
		Slide(at, what == "right" and 1 or -1)
	else
		local to = Next(at, what)
		if to then StandOn(to) end
	end
end

---------------------------------------------------------------------------
-- the buttons, lent and given back
---------------------------------------------------------------------------

local function GiveBack()
	Leave()
	if not InCombatLockdown() and keys then ClearOverrideBindings(keys) end
	window = nil
end

local function Lend(f)
	if InCombatLockdown() or not (f:IsVisible() and ns.GamepadActive()) then return end
	if not keys then
		keys = CreateFrame("Frame", nil, UIParent)
		for key, what in pairs(BUTTONS) do
			local b = CreateFrame("Button", "MannersMenu" .. key, keys)
			b:RegisterForClicks("AnyDown")
			b:SetScript("OnClick", function() ns.Guard("options gamepad", Pad.Does, what) end)
		end
	end
	window = f
	ClearOverrideBindings(keys)
	for key in pairs(BUTTONS) do SetOverrideBindingClick(keys, true, key, "MannersMenu" .. key, "LeftButton") end
end

-- Gives a window of the options the pad while it is shown.
function Pad.Follow(f)
	f:HookScript("OnShow", function() ns.Guard("options gamepad", Lend, f) end)
	f:HookScript("OnHide", function() if window == f then ns.Guard("options gamepad", GiveBack) end end)
	local fights = CreateFrame("Frame", nil, f)
	fights:RegisterEvent("PLAYER_REGEN_DISABLED")
	fights:RegisterEvent("PLAYER_REGEN_ENABLED")
	-- One switched on or plugged in while the window is open, or taken away (GamePadDocumentation.lua,
	-- forever and classic_era branches).
	for _, event in ipairs({ "GAME_PAD_ACTIVE_CHANGED", "GAME_PAD_CONNECTED", "GAME_PAD_DISCONNECTED" }) do
		ns.safecall(fights.RegisterEvent, fights, event)
	end
	fights:SetScript("OnEvent", function(_, event)
		if event ~= "PLAYER_REGEN_DISABLED" and ns.GamepadActive() then
			if window ~= f then ns.Guard("options gamepad", Lend, f) end
		elseif window == f then ns.Guard("options gamepad", GiveBack) end
	end)
end
