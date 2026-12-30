-- Manners: Combat -- Try it: the row of cards where it really stands, going through what a
-- fight brings, out of a fight and with nothing that can be cast.
--
-- The options window is put away; every card calm in its place, then one needed, three
-- needed, one of them pressed, and the window is back on the page: eight seconds or so.
-- Escape ends it at once, and so does a fight, before the lockdown. What is shown is the
-- preview Moments.lua keeps (Preview, Pose): every macro off its button, every cover up.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local Moments = assert(ns.Moments, "Moments.lua loads first")
local Card, L = ns.MomentCard, ns.L
local InCombatLockdown = _G.InCombatLockdown

local Try = {}
Moments.Try = Try

-- What shows, and for how long: which cards of the row are lit, whether the others are
-- seen at rest, and which one is pressed.
local STEPS = {
	{ 1.6, {}, true },
	{ 1.8, { 1 }, false },
	{ 2.4, { 1, 3, 5 }, false },
	{ 0.12, { 1, 3, 5 }, false, 1 },
	{ 1.8, { 3, 5 }, false },
}
Try.STEPS = STEPS

local frame
local run, back = 0, false
-- What to tell when the steps are over, in the move screen.
local over

function Try.Running() return frame ~= nil and frame:IsShown() == true end

-- The row's slots, the first card first.
local function Slots()
	local out = {}
	for _, key in ipairs(Moments.Groups.Keys()) do
		for _, entry in ipairs(Moments.Rows()) do
			local slot = entry.row.key == key and Moments:Slot(entry.row.slot)
			if slot and slot.armed then out[#out + 1] = slot end
		end
	end
	return out
end

-- The end, whatever brought it: the cards as they were, and the window back where it was
-- opened from, but in a fight.
local function Ended()
	run = run + 1
	Moments.EndPreview()
	if back and not InCombatLockdown() then ns.OpenOptions("combat", true) end
	back = false
end

function Try.Stop()
	if Try.Running() then frame:Hide() end
end

local function Step(token, i)
	if token ~= run then return end
	local step = STEPS[i]
	-- Something else ended the preview (a fight, the cards read again): nothing to show.
	if not step or not Moments.Previewing() then
		if over then return over() end
		return Try.Stop()
	end
	local slots, lit = Slots(), {}
	for _, n in ipairs(step[2]) do
		if slots[n] then lit[slots[n]] = true end
	end
	-- With fewer cards than that, the last of them stays lit.
	if next(lit) == nil and #step[2] > 0 and i < #STEPS and slots[1] then lit[slots[1]] = true end
	Moments.Pose(lit, step[3])
	if step[4] and slots[step[4]] then Card.Press(slots[step[4]]) end
	_G.C_Timer.After(step[1], function() ns.Guard("try the cards", Step, token, i + 1) end)
end

-- The same from the move screen (Placement.lua), which has the cards up already: `done` is
-- told when it is over. Halt ends it before that.
function Try.Play(done)
	run, over = run + 1, done
	Step(run, 1)
end
function Try.Halt()
	run, over = run + 1, nil
end

local function Build()
	-- Named, for Escape to close it as it closes any window.
	frame = CreateFrame("Frame", "MannersTryCards", UIParent)
	frame:Hide()
	frame:SetSize(420, 40)
	frame:SetPoint("TOP", UIParent, "TOP", 0, -60)
	frame:SetFrameStrata("DIALOG")
	local ground = frame:CreateTexture(nil, "BACKGROUND")
	ground:SetAllPoints(frame)
	ground:SetColorTexture(0.055, 0.078, 0.133, 0.92)
	local text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:SetPoint("CENTER", frame, "CENTER", 0, 0)
	text:SetText(L["This is how your cards light up in a fight. Escape ends it."])
	frame.text = text
	frame:SetWidth(math.max(320, math.ceil(text:GetStringWidth() or 0) + 40))
	if type(_G.UISpecialFrames) == "table" then table.insert(_G.UISpecialFrames, "MannersTryCards") end
	frame:RegisterEvent("PLAYER_REGEN_DISABLED")
	frame:SetScript("OnEvent", function()
		back = false
		ns.Guard("try the cards", Try.Stop)
	end)
	frame:SetScript("OnHide", function() ns.Guard("try the cards", Ended) end)
end

function Try.Start()
	if InCombatLockdown() or Try.Running() or Moments.Moving() then return false end
	if not Moments.Preview(false) then return false end
	if not frame then Build() end
	back = ns.OptionsOpen() == true
	if back then ns.CloseOptions() end
	frame:Show()
	run, over = run + 1, nil
	Step(run, 1)
	return true
end
