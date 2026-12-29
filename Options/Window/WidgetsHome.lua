-- Manners -- options window: Home's card, "On your prompt". The layout puts
-- it on general.promptNow with widget = "promptnow". It shows who the prompt is on
-- right now as the prompt draws it (WidgetsStage.lua, Stage.Lay: the look worn, the key on
-- it) and why in the prompt's own words, or, with nobody on it, the reason the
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
local PAD, OUT, BOX_W, BOX_H = 16, 10, 330, 64
local SIDE = PAD - OUT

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
		-- The prompt itself, drawn: the look worn, who and why, the key on it.
		row.box = ns.WindowStage.Picture(f)
		row.box:EnableMouse(false)
		-- Three things done with it, beside it.
		row.look = W.Button(f, L["Change the look"], function() ns.WindowUI.ShowPage("appearance") end)
		W.ButtonLabel(row.look, L["Change the look"])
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
		row.box:Show()
		row.why:SetShown(entry)
		row.look:SetShown(true)
		row.reason:SetShown(not entry)
		row.hint:SetShown(not entry and s.hint ~= nil)
		row.action:SetShown(not entry and s.action ~= nil)
		if entry then
			row.entry = s.entry
			row.look:Show()
			W.SetName(row.why, s.kind == "entry" and L["This is on your screen now."] or s.why or "")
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
			local room = math.min(BOX_W, math.max(160, width - 2 * SIDE))
			local w, tall = ns.WindowStage.Lay(row.box, ns.db.profile.prompt.style, room, row.entry)
			local h = math.max(BOX_H, tall) + 2 * PAD
			row.box:ClearAllPoints()
			row.box:SetPoint("LEFT", f, "TOPLEFT", SIDE, -h / 2)
			local x = SIDE + math.max(w, BOX_W) + 22
			local words = math.max(40, width - x - SIDE)
			row.why:ClearAllPoints()
			row.why:SetWidth(words)
			row.why:SetPoint("BOTTOMLEFT", f, "TOPLEFT", x, -(h / 2 - 4))
			row.look:ClearAllPoints()
			row.look:SetPoint("TOPLEFT", f, "TOPLEFT", x, -(h / 2 + 4))
			return h
		end
		-- Nobody on it: the look worn all the same, and why it is empty beside it.
		local w, tall = ns.WindowStage.Lay(row.box, ns.db.profile.prompt.style, math.min(BOX_W, math.max(160, width - 2 * SIDE)))
		local left = SIDE + math.max(w, BOX_W) + 22
		local inner = math.max(40, width - left - SIDE)
		local y = PAD
		row.reason:ClearAllPoints()
		row.reason:SetPoint("TOPLEFT", f, "TOPLEFT", left, -y)
		row.reason:SetWidth(inner)
		y = y + math.ceil(W.TextHeight(row.reason))
		if s.hint then
			y = y + 6
			row.hint:ClearAllPoints()
			row.hint:SetPoint("TOPLEFT", f, "TOPLEFT", left, -y)
			row.hint:SetWidth(inner)
			y = y + math.ceil(W.TextHeight(row.hint)) + 2
		end
		y = y + 8
		row.look:ClearAllPoints()
		row.look:SetPoint("TOPLEFT", f, "TOPLEFT", left, -y)
		if s.action then
			row.action:ClearAllPoints()
			row.action:SetPoint("LEFT", row.look, "RIGHT", 8, 0)
			if row.look:GetWidth() + 8 + row.action:GetWidth() > inner then
				row.action:ClearAllPoints()
				row.action:SetPoint("TOPLEFT", row.look, "BOTTOMLEFT", 0, -6)
				y = y + 38
			end
		end
		y = math.max(y + 32, tall + PAD)
		row.box:ClearAllPoints()
		row.box:SetPoint("LEFT", f, "TOPLEFT", SIDE, -(y + PAD) / 2)
		return y + PAD
	end,
	Natural = function() return BOX_W + 2 * SIDE end,
}

---------------------------------------------------------------------------
-- after the guided setup: what else is worth a look, a line each with a tick once it is
-- done and a button that goes there; the list goes for good at a press
---------------------------------------------------------------------------

local function Prompt() return ns.db.profile.prompt end

-- How many fight cards are picked, and whether this class has something to give who asks.
local function CardsOn()
	local on = 0
	local usual = ns.defaults.profile.moments or {}
	for key, v in pairs(type(ns.db.profile.moments) == "table" and ns.db.profile.moments or {}) do
		if v == true and usual[key] ~= true then on = on + 1 end
	end
	return on
end

-- Whether one of your own is reminded of; a warrior's shout for himself is its own switch.
local function Reminded()
	local p = ns.db.profile
	return ns.OwnBuffsLive() == true or p.sources.self == true and p.ownBuffs.shoutAlone == true and ns.HasShout() == true
end

local function Prof() return ns.db.profile end

local function Learned()
	return ns.Moments ~= nil and #ns.Moments.Rows() > 0
end

local function Serves()
	local none = ns.WindowUI.Item("who.servicesNone")
	return none ~= nil and ns.WindowUI.Hidden(none) and ns.ModuleActive("services")
end

local function Pressed() return ns.OptionsPage.HasPrompt() == true end

local STEPS = {
	{ name = L["Put it on a key"], line = L["Quicker than a click."], shown = Pressed, done = function() return ns.Setup.Key() ~= nil end,
		go = function()
			local e = ns.WindowUI.Reveal("general.bindKey")
			if e and e.row then W.WaitForKey(e.row) end
		end, button = L["Set a key"] },
	{ name = L["Pick a look"], line = L["Thirty-one of them, some made for your class."], shown = Pressed,
		done = function() return ns.db.global ~= nil and ns.db.global.setupLook == true or Prompt().style ~= ns.defaults.profile.prompt.style end,
		go = function() ns.WindowUI.ShowPage("appearance") end, button = L["See the looks"] },
	{ name = L["Say thank you"], line = L["A /thank for whoever buffs you, or a line of your own."],
		done = function() return ns.db.profile.prompt.thankEmote == true or ns.db.profile.prompt.thankWhisper == true or Prof().speech.enabled == true end,
		go = function() ns.WindowUI.ShowPage("click") end, button = L["See the words"] },
	{ name = L["Your own buffs"], line = function()
			return Reminded() and L["Reminders are on: food, oils and flasks can join them."] or L["Be reminded when one of yours runs out."]
		end, shown = function()
			local mine = ns.WindowUI.Item("who.self")
			return mine ~= nil and not ns.WindowUI.Hidden(mine)
		end, done = Reminded,
		go = function() ns.WindowUI.ShowPage("self") end, button = L["See the reminders"] },
	{ name = L["In a fight"], line = function()
			local on = CardsOn()
			return on > 0 and L["Cards on: %d"]:format(on) or L["Pick the spells whose card lights up when you need them."]
		end, shown = Learned, done = function() return CardsOn() > 0 end, go = function() ns.WindowUI.ShowPage("combat") end, button = L["Pick cards"] },
	{ name = L["For people who ask"], line = L["What your class can make or cast for somebody who asks in chat."],
		shown = Serves, done = function() return ns.db.profile.sources.asked == true end,
		go = function() ns.WindowUI.ShowPage("services") end, button = L["See the services"] },
}

KIND.nextsteps = {
	Build = function(row)
		row.lines = {}
		for i, step in ipairs(STEPS) do
			local r = {}
			r.tick = row.frame:CreateTexture(nil, "ARTWORK")
			r.tick:SetSize(18, 18)
			r.tick:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
			r.mark = W.Text(row.frame, T.fonts.label, T.gold)
			r.name = W.Text(row.frame, T.fonts.label, T.ink)
			r.name:SetText(step.name)
			r.line = W.Wrapping(W.Text(row.frame, T.fonts.small, T.hint))
			r.button = W.Button(row.frame, step.button, function() step.go() end)
			W.ButtonLabel(r.button, step.button, 28)
			row.lines[i] = r
		end
		row.away = W.Button(row.frame, L["Hide this list"], function()
			ns.db.global.nextSteps = nil
			ns.WindowUI.Refresh()
		end)
		W.ButtonLabel(row.away, L["Hide this list"], 28)
	end,
	Refresh = function(row)
		local n = 0
		for i, step in ipairs(STEPS) do
			local r, done = row.lines[i], step.done()
			r.here = not step.shown or step.shown() == true
			if r.here then n = n + 1 end
			r.mark:SetText(tostring(n))
			for _, part in ipairs({ r.name, r.line, r.button }) do part:SetShown(r.here) end
			r.tick:SetShown(r.here and done)
			r.mark:SetShown(r.here and not done)
			r.line:SetText(type(step.line) == "function" and step.line() or step.line)
			W.TextColour(r.name, done and T.inkSoft or T.ink)
		end
	end,
	Layout = function(row, width)
		local y, wide = 4, 0
		for _, r in ipairs(row.lines) do wide = math.max(wide, r.button:GetWidth()) end
		for _, r in ipairs(row.lines) do
			if r.here then
			r.button:ClearAllPoints()
			r.button:SetPoint("TOPRIGHT", row.frame, "TOPRIGHT", 0, -y)
			r.button:SetWidth(wide)
			r.tick:ClearAllPoints()
			r.tick:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -(y + 2))
			r.mark:ClearAllPoints()
			r.mark:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 5, -(y + 3))
			r.name:ClearAllPoints()
			r.name:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 28, -(y + 1))
			r.line:ClearAllPoints()
			r.line:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2)
			r.line:SetWidth(math.max(60, width - 28 - wide - 16))
			y = y + math.max(38, 20 + math.ceil(W.TextHeight(r.line)) + 8)
			end
		end
		row.away:ClearAllPoints()
		row.away:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -(y + 4))
		return y + 36
	end,
	Natural = function() return 400 end,
}
