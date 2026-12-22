-- Manners -- options window: Home's card, "On your prompt". The layout puts
-- it on general.promptNow with widget = "promptnow". It shows who the prompt is on
-- right now with the spell's own icon, the key that presses it, when there is
-- one, and why in the prompt's own words, or, with nobody on it, the reason the
-- launcher gives and the one button that helps (Turn Manners on, Resume, Lock it,
-- the setting or the module that holds offers back, Why is it empty?). Everything
-- it says is read off Page.PromptNow (Options/Shared.lua), which asks what the
-- last scan left. It is a plain sample drawn in the
-- window's own frames: never the prompt's secure button, and a press on it
-- does nothing. The buttons under it (Show the prompt, Move) are the layout's
-- own rows, general.previewStart and general.moveToggle.

local _, ns = ...
local L = ns.L
local W = ns.WindowWidgets
local T, KIND = W.Theme, W.KIND

local function Bind() return ns.WindowBind end

-- The card's measures: the sample's box, its icon, and the room round them. Its
-- face stands OUT past the row on both sides, as the folds' panels under it do
-- (WindowPage.lua, CARD_PAD), so what is on it stands PAD in from the face.
local PAD, OUT, BOX_W, BOX_H, ICON = 16, 10, 310, 64, 50
local SIDE = PAD - OUT
local KEY = 30

-- The key that presses the prompt, as the game writes it, or nil: without one
-- the box says nothing of it, and the name has the room (the fold under the card
-- says there is none).
local function KeyText()
	local setup = ns.Setup
	local key = setup and setup.Key and setup.Key()
	return key and (type(GetBindingText) == "function" and GetBindingText(key) or key)
end

-- The launcher's line in the window's colours: its words a step softer, so that
-- the setting it names is the bright part of it.
local function PutLine(fs, text, plain)
	text = text or ""
	fs:SetText((text:gsub("|cffffd100", "|cfff3ede1")))
	W.TextColour(fs, text:find("|cffffd100", 1, true) and T.inkSoft or plain)
end

-- The one button an empty card carries: what it says and what it does.
local function ActionOf(row, name, stop)
	local ctx = row.ctx
	if name == "fix" then
		local label, run = ns.OptionsPage.FixOf(stop)
		if label and run then return label, run end
	end
	if name == "on" then
		local item = Bind().Item("general.enabled", {}, ctx)
		return L["Turn Manners on"], function()
			if item then Bind().Commit(item, true) end
		end
	elseif name == "resume" then
		local item = Bind().Item("general.snoozeStop", {}, ctx)
		return (item and Bind().Text(item, "name")) or L["Stop snoozing"], function()
			if item then Bind().Run(item) end
		end
	elseif name == "lock" then
		local item = Bind().Item("general.lockNow", {}, ctx)
		return (item and Bind().Text(item, "name")) or L["Lock it"], function()
			if item then Bind().Run(item) end
		end
	end
	return L["Why is it empty?"], function() ns.WindowUI.ShowPage("diagnostics") end
end

KIND.promptnow = {
	Build = function(row)
		local f = row.frame
		row.face = CreateFrame("Frame", nil, f)
		row.face:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
		row.face:SetPoint("TOPLEFT", f, "TOPLEFT", -OUT, 0)
		row.face:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", OUT, 0)
		row.well = W.Solid(row.face, "BACKGROUND", -1, T.well)
		row.well:SetAllPoints(row.face)
		row.edges = W.Border(row.face, T.rule)
		-- The sample prompt: a dark box in a light rule.
		row.box = CreateFrame("Frame", nil, f)
		row.box:SetSize(BOX_W, BOX_H)
		W.Field(row.box)
		row.icon = row.box:CreateTexture(nil, "ARTWORK")
		row.icon:SetSize(ICON, ICON)
		row.icon:SetPoint("LEFT", row.box, "LEFT", 7, 0)
		row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		row.who = W.Text(row.box, T.fonts.large, T.ink)
		row.who:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 10, -3)
		row.who:SetWordWrap(false)
		row.spell = W.Text(row.box, T.fonts.small, T.inkSoft)
		row.spell:SetPoint("TOPLEFT", row.who, "BOTTOMLEFT", 0, -2)
		row.spell:SetWordWrap(false)
		row.chip = CreateFrame("Frame", nil, row.box)
		row.chip:SetSize(KEY, KEY)
		row.chip:SetPoint("RIGHT", row.box, "RIGHT", -10, 0)
		W.Border(row.chip, T.fieldEdge)
		row.keyText = W.Text(row.chip, T.fonts.small, T.ink)
		row.keyText:SetPoint("CENTER", row.chip, "CENTER", 0, 0)
		row.keyText:SetJustifyH("CENTER")
		-- Why, to the right of the box and level with its middle.
		row.why = W.Wrapping(W.Text(f, T.fonts.label, T.ink))
		if row.why.SetJustifyV then row.why:SetJustifyV("MIDDLE") end
		-- An empty prompt: the reason, what to know, the one button.
		row.reason = W.Wrapping(W.Text(f, T.fonts.label, T.ink))
		row.hint = W.Wrapping(W.Text(f, T.fonts.small, T.hint))
		row.action = W.Button(f, "", function()
			if row.doAction then row.doAction() end
		end)
	end,
	Refresh = function(row)
		local s = ns.OptionsPage.PromptNow()
		row.state = s
		local entry = s.kind ~= "empty"
		row.box:SetShown(entry)
		row.why:SetShown(entry)
		row.reason:SetShown(not entry)
		row.hint:SetShown(not entry and s.hint ~= nil)
		row.action:SetShown(not entry and s.action ~= nil)
		if entry then
			local key = KeyText()
			row.icon:SetTexture(s.icon)
			W.SetName(row.who, s.who or "")
			row.spell:SetText(s.spell or "")
			row.keyText:SetText(key or "")
			row.chip:SetShown(key ~= nil)
			row.chip:SetWidth(math.max(KEY, math.ceil(W.Measure(row.keyText)) + 16))
			W.SetName(row.why, s.why or "")
		else
			PutLine(row.reason, s.reason, T.ink)
			PutLine(row.hint, s.hint, T.hint)
			if s.action then
				local label, run = ActionOf(row, s.action, s.stop)
				row.doAction = run
				-- Gold for a press that mends something; a look at why is no more than that.
				row.action.primary = s.action ~= "why"
				W.ButtonLabel(row.action, label)
				W.ButtonLook(row.action)
			end
		end
	end,
	Layout = function(row, width)
		local s = row.state or ns.OptionsPage.PromptNow()
		local f = row.frame
		if s.kind ~= "empty" then
			local h = BOX_H + 2 * PAD
			row.box:ClearAllPoints()
			row.box:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE, -PAD)
			row.box:SetWidth(math.min(BOX_W, math.max(160, width - 2 * SIDE)))
			local x = SIDE + row.box:GetWidth() + 18
			row.why:ClearAllPoints()
			row.why:SetPoint("LEFT", f, "TOPLEFT", x, -(PAD + BOX_H / 2))
			row.why:SetWidth(math.max(40, width - x - SIDE))
			local chip = row.chip:IsShown() and row.chip:GetWidth() + 10 or 0
			local words = math.max(40, row.box:GetWidth() - ICON - 7 - chip - 10 - 10)
			row.who:SetWidth(words)
			row.spell:SetWidth(words)
			return h
		end
		local inner = math.max(40, width - 2 * SIDE)
		local y = PAD
		row.reason:ClearAllPoints()
		row.reason:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE, -y)
		row.reason:SetWidth(inner)
		y = y + math.ceil(W.TextHeight(row.reason))
		if s.hint then
			y = y + 6
			row.hint:ClearAllPoints()
			row.hint:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE, -y)
			row.hint:SetWidth(inner)
			y = y + math.ceil(W.TextHeight(row.hint)) + 2
		end
		if s.action then
			y = y + (s.hint and 6 or 12)
			row.action:ClearAllPoints()
			row.action:SetPoint("TOPLEFT", f, "TOPLEFT", SIDE, -y)
			row.action:SetWidth(math.min(inner, row.action:GetWidth()))
			y = y + (row.action.height or 32)
		end
		return y + PAD
	end,
	Natural = function() return BOX_W + 2 * SIDE end,
}
