-- Manners -- options window: what stands on Home's cloth (WindowHome.lua lays it): the prompt as
-- it is now, in the look worn, with the key at its right end, and who comes after.
--
-- The prompt here is a drawing (WidgetsStage.lua, Stage.Fill): never the secure button, and a
-- press on it only shows where the real one is. Everything it says is read off Page.PromptNow
-- (Options/Shared.lua), which asks what the last scan left.

local _, ns = ...
local L = ns.L
local W = ns.WindowWidgets
local T, KIND = W.Theme, W.KIND

local Home = {}
ns.WindowHome = Home

local function Bind() return ns.WindowBind end
local function UI() return ns.WindowUI end

-- The cloth where names stand on it (W.ClassInk).
local CLOTH = { 0.494, 0.212, 0.286 }
local CLOTH_DIM = { 0.863, 0.753, 0.694 }

-- A name in its class's colour, as a piece of a longer text.
local function Named(name, class, ground)
	local r, g, b = W.ClassInk(class, ground)
	return ("|cff%02x%02x%02x%s|r"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5), name)
end

-- What somebody is called: the first word of their name.
local function Called(name)
	name = tostring(name or "")
	return name:match("^[^ %-]+") or name
end

-- The launcher's line in the window's colours: its words a step softer, so that
-- the setting it names is the bright part of it.
local function PutLine(fs, text, plain)
	text = text or ""
	fs:SetText((text:gsub("|cffffd100", "|cfffff5e4")))
	W.TextColour(fs, plain)
end

---------------------------------------------------------------------------
-- the prompt, as it stands
---------------------------------------------------------------------------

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

-- The person of a new player's practice press, who is nobody.
local function Anna()
	return { name = "Anna", short = "Anna", class = "PRIEST", reason = "owed", buff = (ns.SampleBuff()) }
end

-- A press on the drawing: a new player's is practice, which Anna thanks for; anybody else is
-- shown the real one, which answers with a light over it.
local function PressDrawing(row)
	if row.practice then
		row.thanked = true
		UI().HeroBow()
		UI().Refresh()
		return
	end
	if not InCombatLockdown() and ns.Prompt:Showing() then ns.Prompt:PlayShine(1, 0.90, 0.70, 0.6) end
end

-- What stands at the bar's right end: the key as a quiet cap, the gold Set a key, or that one is
-- waited for. It is the key's own control (general.bindKey), which The prompt has too.
local function KeyWords(row)
	local key = row.key
	if not key then return end
	local b, waits = key.button, W.Capturing() == key
	local set = ns.OptionsPage.KeyShown()
	local gold = not set and not waits and row.golden and not key.off
	row.cap = set ~= nil and not waits
	local cap = row.cap and #set <= 3
	b.look.plate:SetShown(waits or row.cap)
	row.goldPlate:SetShown(gold)
	row.plainPlate:SetShown(not gold and not waits and not row.cap)
	-- (That a key is waited for is said in full right under it.)
	b.text:SetText(waits and "..." or set or L["Set a key"])
	b.text:SetFont(cap and T.display or W.FontPath(), cap and 27 or row.words, "")
	b.text:SetShadowColor(0, 0, 0, gold and 0 or 0.8)
	W.TextColour(b.text, gold and T.onGold or waits and T.gold or key.off and T.dim or T.ink)
	local w = math.max((cap or waits) and row.high or 0, math.ceil(W.Measure(b.text)) + (row.cap and 24 or 38))
	b:SetSize(w, row.high)
end

-- Under the bar while a key is waited for: the two other ways to have it at hand.
local function Popover(row)
	local pop = row.pop
	if pop then return pop end
	-- Over the window, as a list that is opened is: it hangs past the cloth in a low one.
	pop = CreateFrame("Frame", nil, UI().frame)
	row.pop, Home.pop = pop, pop
	pop:SetFrameLevel(row.frame:GetFrameLevel() + 30)
	pop:EnableMouse(true)
	W.Lifted(pop)
	pop.says = W.Wrapping(W.Text(pop, T.fonts.small, T.hint))
	pop.says:SetPoint("TOPLEFT", pop, "TOPLEFT", 16, -12)
	pop.buttons = {}
	for i, path in ipairs({ "general.makeMacro", "general.openBindings" }) do
		local item = Bind().Item(path, {}, row.ctx)
		if item then
			local b = W.Button(pop, "", function()
				W.StopCapture()
				Bind().Run(item)
				UI().Refresh()
			end)
			b.item = item
			pop.buttons[i] = b
		end
	end
	pop:Hide()
	return pop
end

local function LayPopover(row)
	local waits, carries = row.key ~= nil and W.Capturing() == row.key, ns.Setup.Carrying()
	if not (waits or carries) then
		if row.pop then row.pop:Hide() end
		return
	end
	local pop = Popover(row)
	pop.says:SetText(carries and L["Drop it on any action bar slot."]
		or L["Press the key you want; a mouse button will do too. Escape leaves it as it is."])
	local x, wide, y = 16, 0, 0
	pop.says:SetWidth(360)
	y = 12 + math.ceil(W.TextHeight(pop.says)) + 10
	for _, path in ipairs({ 1, 2 }) do
		local b = pop.buttons[path]
		if b then
			local shown = not Bind().Hidden(b.item)
			b:SetShown(shown)
			if shown then
				local w = W.ButtonLabel(b, Bind().Text(b.item, "name"))
				b:SetEnabled(not Bind().Disabled(b.item))
				if x > 16 and x + w > 440 then x, y = 16, y + T.button + 8 end
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", pop, "TOPLEFT", x, -y)
				x = x + w + T.gap
				wide = math.max(wide, x)
			end
		end
	end
	pop:SetSize(math.max(392, wide + 8), y + T.button + 14)
	pop:ClearAllPoints()
	pop:SetPoint("TOPRIGHT", row.key.button, "BOTTOMRIGHT", 14, -8)
	pop:Show()
end

local GLOW = { 1, 0.690, 0.322 }

KIND.promptnow = {
	Build = function(row)
		local f = row.frame
		row.glow = W.Picture(f, "BACKGROUND", -2, "Glow", GLOW, 0.60, "ADD")
		row.box = ns.WindowStage.Picture(f)
		row.box:EnableMouse(false)
		row.box:SetFrameLevel(f:GetFrameLevel() + 2)
		-- The line round it, under what hangs over a look's edge: thin and dull, or gold and lit.
		row.round = CreateFrame("Frame", nil, f)
		row.round:SetFrameLevel(f:GetFrameLevel() + 1)
		row.round:SetPoint("TOPLEFT", row.box.ground, "TOPLEFT", 0, 0)
		row.round:SetPoint("BOTTOMRIGHT", row.box.ground, "BOTTOMRIGHT", 0, 0)
		row.dull = W.Slice(row.round, "BORDER", 1, "Line", 7, 2)
		row.dull:Tint(T.gold, 0.55)
		row.lit = W.Slice(row.round, "BORDER", 2, "Focus", 8, 3)
		row.lit:Tint(T.gold)
		-- The drawing under the pointer and pressed.
		row.hit = CreateFrame("Button", nil, f)
		row.hit:RegisterForClicks("LeftButtonUp")
		row.hit:SetFrameLevel(f:GetFrameLevel() + 6)
		row.hit:SetAllPoints(row.box.ground)
		row.hit:SetScript("OnClick", function() ns.Guard("options prompt", PressDrawing, row) end)
		row.hit:SetScript("OnEnter", function(self)
			row.glow:SetAlpha(0.85)
			if not row.entry then return end
			GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
			GameTooltip:AddLine(L["A drawing of your prompt. The real one is on your screen: click that one, or press your key."], 1, 1, 1, true)
			GameTooltip:Show()
		end)
		row.hit:SetScript("OnLeave", function()
			row.glow:SetAlpha(0.60)
			GameTooltip:Hide()
		end)
		local item = Bind().Item("general.bindKey", {}, row.ctx)
		if item then
			row.key = W.Build("keybinding", f, item)
			row.key.frame:Hide()
			-- The key's own box, in a place and a dress of its own; it is what waits for the key.
			local b = row.key.button
			b:SetParent(f)
			b:SetFrameLevel(f:GetFrameLevel() + 8)
			b.text:ClearAllPoints()
			b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
			row.plainPlate, row.goldPlate = W.Plate(b, "Button", "BACKGROUND", -1), W.Plate(b, "Gold", "BACKGROUND", 0)
			W.HoverPlate(b)
		end
		row.press = W.Button(f, L["Press it"], function() PressDrawing(row) end)
		row.press:SetFrameLevel(f:GetFrameLevel() + 8)
		-- Beside it with nobody on it, what to know; under it, what Anna says.
		row.hint = W.Wrapping(W.Text(f, T.fonts.small, T.onClothSoft))
		row.says = W.Wrapping(W.Text(f, T.fonts.label, T.onClothSoft))
		-- The one thing that helps, first of the buttons under it (WindowHome.lua places it).
		row.action = W.Button(f:GetParent(), "", function()
			if row.doAction then row.doAction() end
		end)
	end,
	Refresh = function(row)
		row.practice = UI().Asking()
		if not row.practice then row.thanked = nil end
		local s = ns.OptionsPage.PromptNow()
		row.state = s
		row.entry = not row.practice and s.kind == "entry" and s.entry or nil
		row.empty = not row.practice and s.kind == "empty"
		row.action:SetShown(row.empty and s.action ~= nil)
		row.mends = false
		if row.empty and s.action then
			local label, run = ActionOf(row, s.action, s.stop)
			row.doAction = run
			-- Gold for a press that mends something; a look at why is no more than that.
			row.mends = s.action ~= "why"
			row.action.primary = row.mends
			W.ButtonLabel(row.action, label)
			W.ButtonLook(row.action)
		end
		row.hint:SetShown(row.empty and s.hint ~= nil)
		if row.empty then PutLine(row.hint, s.hint, T.onClothSoft) end
		if row.key then
			row.key:Refresh()
			row.keyed = not row.practice and not Bind().Hidden(row.key.item)
			row.key.button:SetShown(row.keyed)
			-- One gold thing at a time: what mends something comes before the key.
			row.golden = not row.mends
		end
		row.press:SetShown(row.practice)
		row.says:SetShown(row.practice)
		if row.practice then
			local name = ns.plain(UnitName("player"))
			row.says:SetText(row.thanked and L["Anna says: %s"]:format("|cffffffff" .. L["Thank you, %s!"]:format(tostring(name or L["friend"])) .. "|r")
				or L["Try it. This one casts nothing, and Anna will thank you all the same."])
		end
	end,
	Layout = function(row, width)
		local f, m = row.frame, UI().Measures()
		local high = m.hero.bar[4]
		row.high, row.words = math.floor(high * 0.56), m.hero.button > 32 and 19 or 17
		local slot = 0
		if row.practice then
			row.press.label:SetFont(W.FontPath(), row.words, "")
			W.ButtonLabel(row.press, L["Press it"], row.high)
			slot = row.press:GetWidth()
		elseif row.keyed then
			KeyWords(row)
			slot = row.key.button:GetWidth()
		end
		local inset = math.floor(high * 0.22)
		-- With nobody on it, and once a practice press has gone, it has no words.
		local entry = false
		if row.practice and not row.thanked then entry = Anna() elseif row.entry then entry = row.entry
		elseif not (row.practice or row.empty) then entry = nil end
		local w, tall, far, painted = ns.WindowStage.Fill(row.box, ns.db.profile.prompt.style, width, high * 1.3, entry, slot > 0 and slot + 18 or nil)
		row.box:SetAlpha((row.empty or row.thanked) and 0.45 or 1)
		row.box:ClearAllPoints()
		row.box:SetPoint("LEFT", f, "TOPLEFT", 0, -high / 2)
		row.isLit = row.entry ~= nil and row.keyed and row.cap or false
		-- A painting has an edge of its own.
		row.dull:SetShown(not row.isLit and not painted)
		row.lit:SetShown(row.isLit and not painted)
		row.glow:SetShown(row.isLit)
		row.glow:ClearAllPoints()
		row.glow:SetPoint("CENTER", f, "TOPLEFT", w / 2, -high / 2)
		row.glow:SetSize(w + 160, tall + 140)
		local over = row.practice and row.press or row.keyed and row.key.button or nil
		if over then
			over:ClearAllPoints()
			over:SetPoint("RIGHT", row.box.ground, "LEFT", painted and far or far - inset, 0)
		end
		local beside = m.hero.next[1] - m.hero.bar[1]
		row.hint:SetWidth(UI().HeroBeside(m))
		row.hint:ClearAllPoints()
		row.hint:SetPoint("LEFT", f, "TOPLEFT", beside, -high / 2)
		row.says:SetWidth(UI().HeroLine(m))
		row.says:ClearAllPoints()
		row.says:SetPoint("TOPLEFT", f, "TOPLEFT", -m.hero.bar[1], -(m.hero.buttons - m.hero.bar[2] - 2))
		if row.key then LayPopover(row) end
		return high
	end,
	Natural = function() return UI().Measures().hero.bar[3] end,
	-- The button that comes before the others under it.
	Lead = function(row) return row.action:IsShown() and row.action or nil end,
}

---------------------------------------------------------------------------
-- who comes after
---------------------------------------------------------------------------

local FOR = { owed = L["buffed you"], group = L["in your group"], target = L["your target"], nearby = L["passer-by"],
	asked = L["asked for it"], self = L["your own buff"], ask = L["to ask for"], care = L["Pet care"], bond = L["Pet care"], thank = L["Thank you"] }

local function Why(entry)
	if entry.res then return L["Resurrection"] end
	if entry.cure then return L["Cure"] end
	return FOR[entry.reason] or FOR.nearby
end

-- The two behind the one on the prompt, nor whoever the same press lands on.
function Home.After(most)
	local now, out = ns.Prompt:Showing(), {}
	if not now then return out end
	local queue = ns.Prompt.state and ns.Prompt.state.pickedFrom
	for _, entry in ipairs(type(queue) == "table" and queue or {}) do
		if #out < most and entry.name ~= now.name and not (now.covers and now.covers[entry.name]) then out[#out + 1] = entry end
	end
	return out
end

KIND.nextup = {
	Build = function(row)
		row.head = W.Text(row.frame, T.fonts.small, CLOTH_DIM)
		row.head:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 3, 0)
		row.head:SetText(L["Then"])
		row.people = {}
		for i = 1, 2 do
			local p = { face = W.Face(row.frame), text = W.Text(row.frame, T.fonts.small, CLOTH_DIM) }
			p.text:SetWordWrap(true)
			row.people[i] = p
		end
	end,
	Refresh = function(row)
		row.after = Home.After(2)
		for i, p in ipairs(row.people) do
			local entry = row.after[i]
			p.face:SetShown(entry ~= nil)
			p.text:SetShown(entry ~= nil)
			if entry then
				local mine = entry.reason == "self"
				p.face:Show_(mine and "player" or { name = entry.name, class = entry.class })
				local name = mine and L["You"] or Called(entry.short or entry.name)
				W.SetName(p.text, Named(name, mine and ns.caps.class or entry.class, CLOTH) .. ", " .. Why(entry))
			end
		end
	end,
	Layout = function(row, width)
		local at = UI().Measures().hero.next
		local pitch, size = at[3], at[4]
		for i, p in ipairs(row.people) do
			local middle = -(25 + (i - 1) * pitch + pitch / 2)
			p.face:Lay(size)
			p.face:ClearAllPoints()
			p.face:SetPoint("LEFT", row.frame, "TOPLEFT", 3, middle)
			p.text:SetWidth(math.max(60, width - size - 16))
			p.text:ClearAllPoints()
			p.text:SetPoint("LEFT", row.frame, "TOPLEFT", size + 15, middle)
		end
		return 25 + 2 * pitch
	end,
	Natural = function() return 180 end,
}
