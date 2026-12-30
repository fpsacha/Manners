-- Manners -- options window: the frame's own parts around the page. The
-- header (icon and title, Snooze, the
-- master switch, the X), the status strip, the sidebar's page list and the footer.

local _, ns = ...
local L = ns.L
local UI = ns.WindowUI
local C = UI.C

-- The strip says the launcher's state line only for these: the states that
-- keep the prompt from doing what the player expects. Start here and Who to
-- buff say the rest in full. A place rule holding everybody back, a match that
-- hides the team's buffs and the mana floor (`placeheld`, `shortheld`,
-- `teamhidden`, `mana`), and every kind of person switched off (`nosources`),
-- are among them: a prompt that stays empty in a city is the one a player without
-- a key has no other way to ask about.
local STRIP_KINDS = { off = true, broken = true, unlocked = true, snoozed = true, ownoff = true, blocked = true, mounted = true,
	plates = true, placeheld = true, shortheld = true, nosources = true, teamhidden = true, mana = true }

-- The friendly nameplates off (the launcher's `plates`): the strip carries
-- the same button as Start here and Who to buff, which say it themselves with
-- that button under their passers-by, so the strip leaves those two pages be.
local PLATES_BUTTON = "general.startShowPlates"
local PLATES_SAID_ON = { general = true, people = true }

-- Snooze's chevron, saying it opens a menu: the dropdowns' own arrow, with 6
-- between it and the words.
local CHEVRON, CHEVRON_ROOM = 12, 16

---------------------------------------------------------------------------
-- header: icon and title, Snooze, the
-- switch, the X (Show the prompt and Move are Home's)
---------------------------------------------------------------------------

local header = {}
UI.header = header

-- A menu entry's work. It answers nothing: the menu takes anything a
-- callback returns as its response, and only none (or CloseAll) shuts it, so
-- the guard's `true` left the menu open on stale entries.
local function Entry(item)
	return function() ns.Guard("options snooze", ns.WindowBind.Run, item) end
end

-- The snooze menu, built from the layout's snooze entries, each by its own
-- rules: Stop snoozing is there only while a snooze runs.
local function FillSnooze(_, root)
	local B = ns.WindowBind
	local stop
	for _, item in ipairs(header.snoozeItems) do
		if not UI.Hidden(item) then
			if item.key == "snoozeStop" then
				stop = item
			else
				root:CreateButton(B.Text(item, "name") or item.key, Entry(item))
			end
		end
	end
	if stop then
		if root.CreateDivider then root:CreateDivider() end
		root:CreateButton(B.Text(stop, "name") or stop.key, Entry(stop))
	end
end

local SnoozeClicked

-- Where search lands on a header button: the same gold wash a row gets, and
-- for Snooze its menu opens, since the lengths are what was looked for.
local FLASH_SECONDS = 0.6
local function FlashStep(frame, elapsed)
	frame.flashLeft = frame.flashLeft - (tonumber(elapsed) or 0)
	if frame.flashLeft <= 0 then
		frame.flashWash:Hide()
		frame:SetScript("OnUpdate", nil)
		return
	end
	frame.flashWash:SetAlpha(frame.flashLeft / FLASH_SECONDS)
end

function UI.FlashHeader(key)
	-- The simple view's switch in the sidebar and the footer's two buttons are
	-- found the same way, and only lit: the reset is the player's to press.
	local target = key == "enabled" and header.enabled or key == "snooze" and header.snooze
		or key == "simple" and UI.side.view or key == "reset" and UI.footer.reset
		or key == "links" and UI.footer.links or nil
	local frame = target and (target.frame or target)
	if not frame or not frame.CreateTexture then return end
	if not frame.flashWash then
		frame.flashWash = UI.Solid(frame, "BACKGROUND", C.gold, -8)
		frame.flashWash:SetPoint("TOPLEFT", frame, "TOPLEFT", -3, 3)
		frame.flashWash:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 3, -3)
	end
	frame.flashLeft = FLASH_SECONDS
	frame.flashWash:SetAlpha(1)
	frame.flashWash:Show()
	frame:SetScript("OnUpdate", function(self, elapsed) ns.Guard("options flash", FlashStep, self, elapsed) end)
	-- On a gamepad the button changes the snooze immediately. Search only lights it.
	if key == "snooze" and header.snooze:IsShown() and not ns.GamepadActive() then SnoozeClicked(header.snooze) end
end

function SnoozeClicked(button)
	-- With a gamepad switched on there is no menu (ns.GamepadActive): the button
	-- stops a snooze that runs, and starts the fifteen minutes' otherwise.
	if ns.GamepadActive() then
		local B, start = ns.WindowBind, nil
		for _, item in ipairs(header.snoozeItems) do
			if not UI.Hidden(item) then
				if item.key == "snoozeStop" then
					ns.Guard("options snooze", B.Run, item)
					return
				end
				if item.key == "snooze15" or start == nil then start = item end
			end
		end
		if start then ns.Guard("options snooze", B.Run, start) end
		return
	end
	if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
	ns.WindowWidgets.OpenMenu(button, function(owner, root)
		ns.Guard("options snooze menu", FillSnooze, owner, root)
	end)
end

local function SnoozeTip(button)
	local item = header.snoozeTip
	local text = item and ns.WindowBind.Text(item, "name")
	if not text then return end
	GameTooltip:SetOwner(button, "ANCHOR_BOTTOM")
	GameTooltip:AddLine(UI.Plain(header.snoozeLabel or L["Snooze"]), 1, 0.82, 0)
	GameTooltip:AddLine(text, 1, 1, 1, true)
	GameTooltip:Show()
end

-- How high the title bar's buttons are.
local HEAD_H = ns.WindowWidgets.Theme.controlHead

function UI.BuildHeader(f)
	local W, layout = ns.WindowWidgets, UI.Layout().header
	local h = CreateFrame("Frame", nil, f)
	h:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	h:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
	h:SetHeight(UI.HEADER)
	h:EnableMouse(true)
	h:RegisterForDrag("LeftButton")
	h:SetScript("OnDragStart", function() f:StartMoving() end)
	h:SetScript("OnDragStop", UI.Guarded(function() UI.Dropped() end))
	header.frame = h

	local band = UI.Solid(h, "BACKGROUND", C.headTop)
	band:SetAllPoints()
	local rule = UI.Solid(h, "BORDER", C.edge)
	rule:SetPoint("BOTTOMLEFT")
	rule:SetPoint("BOTTOMRIGHT")
	rule:SetHeight(1)

	local icon = h:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(UI.ICON)
	icon:SetSize(34, 34)
	icon:SetPoint("LEFT", h, "LEFT", 16, 0)
	-- The addon's name, which is not translated.
	local title = UI.Text(h, 22, C.ink)
	title:SetPoint("LEFT", icon, "RIGHT", 10, 0)
	title:SetText("Manners")
	header.title = title
	header.whoX = 16 + 34 + 10 + math.ceil(UI.TextWidth(title)) + 14 + 1 + 14
	-- A hairline, then the class and the profile it plays on: "<Class> · <Profile>".
	local sep = UI.Solid(h, "ARTWORK", C.edge)
	sep:SetSize(1, 26)
	sep:SetPoint("LEFT", title, "RIGHT", 14, 0)
	header.sep = sep
	local who = h:CreateTexture(nil, "ARTWORK")
	who:SetSize(24, 24)
	who:SetPoint("LEFT", sep, "RIGHT", 14, 0)
	header.classIcon = who
	local whoText = UI.Text(h, GameFontHighlightSmall, C.nav)
	whoText:SetPoint("LEFT", sep, "RIGHT", 14, 0)
	whoText:SetWordWrap(false)
	header.who = whoText

	-- The X hides this window, not the header it sits on.
	local close = W.Button(h, "X", function() f:Hide() end)
	close:SetSize(HEAD_H, HEAD_H)
	close:SetPoint("RIGHT", h, "RIGHT", -12, 0)
	header.close = close

	header.enabledItem = UI.Item(layout.enabled)
	if header.enabledItem then
		header.enabled = W.Build("toggle", h, header.enabledItem)
		header.enabled.compact = true
		header.enabled.wordless = true
		header.enabled:Refresh()
	end

	header.snoozeItems = {}
	for _, path in ipairs(layout.snooze or {}) do
		local item = UI.Item(path)
		if item then header.snoozeItems[#header.snoozeItems + 1] = item end
	end
	header.snoozeTip = UI.Item(layout.snoozeTip)
	local snooze = W.Button(h, L["Snooze"], UI.Guarded(SnoozeClicked))
	snooze:HookScript("OnEnter", UI.Guarded(SnoozeTip))
	snooze:HookScript("OnLeave", function() GameTooltip:Hide() end)
	snooze.chevron = snooze:CreateTexture(nil, "ARTWORK")
	snooze.chevron:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
	snooze.chevron:SetSize(CHEVRON, CHEVRON)
	snooze.chevron:SetPoint("RIGHT", snooze, "RIGHT", -11, -2)
	snooze.chevron:SetVertexColor(C.nav[1], C.nav[2], C.nav[3], 1)
	-- The words centred in what the chevron leaves.
	if snooze.label then
		snooze.label:ClearAllPoints()
		snooze.label:SetPoint("CENTER", snooze, "CENTER", -CHEVRON_ROOM / 2, 0)
	end
	header.snooze = snooze
end

-- The class and the profile in use: "<Class> · <Profile>", with the class's
-- own icon before it.
local function PaintWho()
	local class = ns.PlayerClass and ns.PlayerClass()
	local names = _G.LOCALIZED_CLASS_NAMES_MALE or _G.LOCALIZED_CLASS_NAMES_FEMALE or {}
	local name = class and names[class] or (type(UnitClass) == "function" and (UnitClass("player"))) or ""
	local profile = ns.db and ns.db.GetCurrentProfile and ns.db:GetCurrentProfile()
	local text = name
	if type(profile) == "string" and profile ~= "" then text = (name ~= "" and (name .. " \194\183 ") or "") .. profile end
	ns.WindowWidgets.SetName(header.who, text)
	local coords = class and _G.CLASS_ICON_TCOORDS and _G.CLASS_ICON_TCOORDS[class]
	if coords then
		header.classIcon:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CharacterCreate-Classes")
		header.classIcon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
		header.classIcon:Show()
		header.who:ClearAllPoints()
		header.who:SetPoint("LEFT", header.classIcon, "RIGHT", 8, 0)
	else
		header.classIcon:Hide()
		header.who:ClearAllPoints()
		header.who:SetPoint("LEFT", header.sep, "RIGHT", 14, 0)
	end
end

-- The search box's least and most width, and the most the profile's name takes.
local SEARCH_MIN, SEARCH_MAX, WHO_MAX = 170, 320, 150

-- The simple view's switch (Layout.lua, `menu`), beside Snooze on every page: the model's
-- control, drawn and run as the window runs any. Answers the x its left side leaves.
local function PlaceView(h, right)
	local row, item = UI.side.view, UI.side.viewItem
	if not row then return right end
	local shown = not UI.Hidden(item)
	row.frame:SetShown(shown)
	if not shown then return right end
	row.Refresh(row)
	local w = math.min(220, math.ceil(row.NaturalWidth(row) or 130) + 4)
	local height = row.Layout(row, w) or 28
	row.frame:ClearAllPoints()
	row.frame:SetPoint("TOPLEFT", h, "TOPLEFT", right - w, -math.floor((UI.HEADER - height) / 2))
	row.frame:SetSize(w, height)
	return right - w - 18
end

-- Placed from the right edge in: the X, the switch, Snooze, Simple view, the search.
function UI.PaintHeader()
	local B = ns.WindowBind
	PaintWho()
	local h, right = header.frame, UI.WIDTH - 12 - HEAD_H - 18
	local switch = header.enabled
	if switch then
		local item = header.enabledItem
		local shown = not UI.Hidden(item)
		switch.frame:SetShown(shown)
		if shown then
			switch.Refresh(switch)
			local w = math.min(300, math.ceil(switch.NaturalWidth(switch) or 160) + 4)
			local height = switch.Layout(switch, w) or 28
			switch.frame:ClearAllPoints()
			switch.frame:SetPoint("TOPLEFT", h, "TOPLEFT", right - w, -math.floor((UI.HEADER - height) / 2))
			switch.frame:SetSize(w, height)
			right = right - w - 18
		end
	end

	local anySnooze = false
	for _, item in ipairs(header.snoozeItems) do
		if not UI.Hidden(item) then anySnooze = true end
	end
	local snooze = header.snooze
	snooze:SetShown(anySnooze)
	if anySnooze then
		local ends = ns.SnoozeEndsAt and ns.SnoozeEndsAt()
		header.snoozeLabel = ends and L["Snoozed %s"]:format(ends) or L["Snooze"]
		UI.SetButtonText(snooze, header.snoozeLabel)
		local w = math.ceil(UI.Measure(header.snoozeLabel, GameFontHighlight)) + 28 + CHEVRON_ROOM
		snooze:SetSize(w, HEAD_H)
		snooze:ClearAllPoints()
		snooze:SetPoint("TOPLEFT", h, "TOPLEFT", right - w, -(UI.HEADER - HEAD_H) / 2)
		right = right - w - 18
	end
	right = PlaceView(h, right)
	-- The search box: from the page's own left edge, or where the profile's name ends.
	local words = header.classIcon:IsShown() and header.whoX + 32 or header.whoX
	local left = UI.RAIL + UI.LIST + 28
	header.who:SetWidth(math.max(40, math.min(WHO_MAX, math.ceil(UI.TextWidth(header.who)) + 2)))
	left = math.max(left, words + header.who:GetWidth() + 18)
	-- No room for both: the name goes, never the box.
	local fits = right - left >= SEARCH_MIN
	header.who:SetShown(fits)
	if not fits then
		left = math.min(left, words)
		header.classIcon:Hide()
	end
	header.sep:SetShown(fits)
	UI.PlaceSearch(h, left, math.min(SEARCH_MAX, right - left), (UI.HEADER - HEAD_H) / 2)
end

---------------------------------------------------------------------------
-- status strip: the launcher's state line, Lock it, and the combat line
---------------------------------------------------------------------------

local strip = {}
UI.strip = strip
-- How high the strip's one button is.
local SIDE_H = ns.WindowWidgets.Theme.control

function UI.BuildStrip(f)
	local W = ns.WindowWidgets
	local s = CreateFrame("Frame", nil, f)
	-- Over the page only: the rail beside it keeps its whole height.
	s:SetPoint("TOPLEFT", f, "TOPLEFT", UI.SIDEBAR + 1, -UI.HEADER)
	s:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -UI.HEADER)
	s:SetHeight(1)
	local band = UI.Solid(s, "BACKGROUND", C.strip)
	band:SetAllPoints()
	local rule = UI.Solid(s, "BORDER", C.stripEdge)
	rule:SetPoint("BOTTOMLEFT")
	rule:SetPoint("BOTTOMRIGHT")
	rule:SetHeight(1)
	strip.frame = s
	strip.line1 = UI.Text(s, GameFontHighlightSmall)
	strip.line2 = UI.Text(s, GameFontHighlightSmall)
	-- Wrapped inside a word too, for a language with no spaces to break at.
	for _, line in ipairs({ strip.line1, strip.line2 }) do
		line:SetWordWrap(true)
		if line.SetNonSpaceWrap then line:SetNonSpaceWrap(true) end
	end
	strip.lockItem = UI.Item(UI.Layout().strip.lock)
	local lockName = strip.lockItem and ns.WindowBind.Text(strip.lockItem, "name") or L["Lock it"]
	strip.lock = W.Button(s, lockName, UI.Guarded(function()
		if strip.lockItem then ns.WindowBind.Run(strip.lockItem) end
	end))
	strip.lockWidth = math.ceil(UI.Measure(lockName, GameFontHighlight)) + 28
	-- Show friendly nameplates, beside the line that says they are off: Start
	-- here's own button run from here, so the click and its fight rule are one.
	strip.platesItem = UI.Item(PLATES_BUTTON)
	local platesName = strip.platesItem and ns.WindowBind.Text(strip.platesItem, "name") or L["Show friendly nameplates"]
	strip.plates = W.Button(s, platesName, UI.Guarded(function()
		if strip.platesItem and not UI.Disabled(strip.platesItem) then ns.WindowBind.Run(strip.platesItem) end
	end))
	strip.platesName = platesName
	strip.platesWidth = math.ceil(UI.Measure(platesName, GameFontHighlight)) + 28
	strip.height = 0
end

-- Home's card says why nothing is on the prompt, with the one button that
-- helps: the strip leaves that to it while it is on screen.
local function HomeSaysIt()
	if UI.page ~= "general" then return nil end
	local card = UI.Item("general.promptNow")
	if not card or UI.Hidden(card) or UI.HiddenBySimple("general.promptNow") then return nil end
	local state = ns.OptionsPage.PromptNow()
	return state.kind == "empty" and state or nil
end

-- Line 1: the launcher's own line, for the states the player can act on.
local function StateLine()
	if not ns.LauncherState then return nil end
	if HomeSaysIt() then return nil end
	-- Diagnostics says it in its panel, over every tab, with the button that mends it.
	if UI.page == "diagnostics" then return nil end
	local _, line, r, g, b, _, heldOnly, kind = ns.LauncherState()
	if type(line) ~= "string" or not (STRIP_KINDS[kind] or heldOnly) then return nil end
	-- Home draws the button in its opening section: said there while it is drawn.
	if kind == "plates" and PLATES_SAID_ON[UI.page]
		and (UI.page ~= "general" or UI.RowShown(PLATES_BUTTON)) then return nil end
	return line, r or 1, g or 0.82, b or 0, kind
end

-- Whether the strip over the open page says what holds offers back, so a
-- page's Right now line (Page.RightNowNote) leaves that sentence to it. Not
-- the nameplates' line, which holds nobody back.
function UI.StripSays()
	local line, _, _, _, kind = StateLine()
	return line ~= nil and kind ~= "plates"
end

-- Whether the strip carries Show friendly nameplates (PaintStrip): a page with
-- the same button leaves it to the strip.
function UI.StripHasPlates()
	local _, _, _, _, kind = StateLine()
	return kind == "plates" and (strip.lockItem == nil or UI.Hidden(strip.lockItem))
		and strip.platesItem ~= nil and not UI.Hidden(strip.platesItem)
end

-- Whether a control a combat line names is on screen: shown by its own rules,
-- on the short list while the simple view is on, and its fold open, so the line
-- never speaks of something shut away (Home's, Options/Advanced.lua).
function UI.OnScreen(path)
	local needs = UI.Item(path)
	if not needs or UI.Hidden(needs) then return false end
	if UI.HiddenBySimple(path) then return false end
	local w = UI.Where(path)
	-- In the sub-division in view too, where a fold is drawn open.
	return not w or UI.SectionOpen(w.sec)
end

-- Line 2: in a fight, the open page's note on what waits for it to end.
local function CombatLine()
	if not InCombatLockdown() then return nil end
	local B = ns.WindowBind
	local item = UI.Item((UI.Layout().strip.combat or {})[UI.page])
	if not item or UI.Hidden(item) then return nil end
	local text = B.Text(item, "name")
	if not text then return nil end
	-- Not %s, which under a Western locale takes the last byte of "加".
	return (text:gsub("[ \t\r\n]+$", ""))
end

-- Lays the strip out and answers its height: none at all when nothing needs
-- saying.
function UI.PaintStrip()
	-- Its right edge is the page's own, the scroll bar's 13 and the page's 28 in.
	local s, width = strip, UI.WIDTH - UI.SIDEBAR - 1 - 28 - 41
	local line, _, g, _, kind = StateLine()
	local home = HomeSaysIt()
	local lockShown = strip.lockItem ~= nil and not UI.Hidden(strip.lockItem) and not (home and home.action == "lock")
		and UI.page ~= "diagnostics"
	strip.kind = line and kind or nil
	local combat = CombatLine()
	local y, height = 6, 0
	-- Lock it follows its own rule: there whenever the prompt is unlocked.
	s.lock:SetShown(lockShown)
	-- Show friendly nameplates goes with its line, by the button's own rule,
	-- greyed in a fight as the client refuses the setting there. Never beside
	-- Lock it: an unlocked prompt is the line then.
	local platesShown = not lockShown and strip.kind == "plates" and strip.platesItem ~= nil
		and not UI.Hidden(strip.platesItem)
	s.plates:SetShown(platesShown)
	if platesShown and s.plates.SetEnabled then s.plates:SetEnabled(not UI.Disabled(strip.platesItem)) end
	-- Its name follows what is off now (Speech.lua, ns.PlatesButton).
	local platesName = platesShown and ns.WindowBind.Text(strip.platesItem, "name") or strip.platesName
	if platesName ~= strip.platesName then
		strip.platesName, strip.platesWidth = platesName, ns.WindowWidgets.ButtonLabel(s.plates, platesName)
	end
	-- The one button the row holds, on its right.
	local side = lockShown and s.lock or platesShown and s.plates or nil
	local sideWidth = lockShown and strip.lockWidth or platesShown and strip.platesWidth or 0
	if line or side then
		local room = width - (side and (sideWidth + 12) or 0)
		local lineH = 0
		if line then
			s.line1:SetWidth(room)
			-- The launcher's colours are its tooltip's. Here the words are the
			-- window's softer ink with the switch they name in the brighter one,
			-- and only a fault has a colour.
			s.line1:SetText((line:gsub("|cffffd100", "|cfff3ede1")))
			local ink = g <= 0.5 and C.red or C.nav
			s.line1:SetTextColor(ink[1], ink[2], ink[3], 1)
			lineH = UI.TextHeight(s.line1)
			-- One row with Lock it, as the mock-up has it: a line shorter
			-- than the button sits level with its middle.
			local drop = side and math.max(0, math.floor((SIDE_H - lineH) / 2)) or 0
			s.line1:ClearAllPoints()
			s.line1:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 28, -(y + drop))
			s.line1:Show()
		else
			s.line1:Hide()
		end
		if side then
			side:SetSize(sideWidth, SIDE_H)
			side:ClearAllPoints()
			side:SetPoint("TOPRIGHT", s.frame, "TOPRIGHT", -41, -(y + math.max(0, (lineH - SIDE_H) / 2)))
			lineH = math.max(lineH, SIDE_H)
		end
		y = y + lineH + 3
	else
		s.line1:Hide()
	end
	if combat then
		s.line2:SetWidth(width)
		s.line2:SetText(combat)
		s.line2:SetTextColor(C.nav[1], C.nav[2], C.nav[3], 1)
		s.line2:ClearAllPoints()
		s.line2:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 28, -y)
		s.line2:Show()
		y = y + UI.TextHeight(s.line2) + 3
	else
		s.line2:Hide()
	end
	strip.line, strip.combat = line, combat
	if line or combat or side then height = math.ceil(y + 3) end
	s.frame:SetShown(height > 0)
	s.frame:SetHeight(math.max(height, 1))
	strip.height = height
	return height
end

---------------------------------------------------------------------------
-- the sub-divisions bar: the open page's second level (Layout.lua,
-- `subpages`), pinned over the page so it never scrolls away. Under the
-- strip and beside the sidebar; none for a page without sub-divisions.
---------------------------------------------------------------------------

local subbar = { chips = {} }
UI.subbar = subbar
-- A tab's height and padding, the gaps between tabs and rows, and the bar's
-- margins: its first tab in line with the page's own left edge, the tabs
-- standing on the bar's bottom rule.
local CHIP_H, CHIP_PAD, CHIP_GAP, ROW_GAP, BAR_PAD, BAR_LEFT = 30, 12, 4, 4, 6, 28 - 12
-- The hairline after Prompt look's first tab: its height, and the room either side.
local SPLIT_H, SPLIT_GAP = 18, 12
-- The page whose first tab stands apart from the others.
local SPLIT_PAGE = "appearance"
local WHITE = { 1, 1, 1 }
-- A tab at rest is its words alone, in the rail's grey, with a faint wash
-- under the pointer. The one in view is in gold over a gold line that lies on
-- the bar's rule: words and one line, no boxes.
local TAB_TOP = { 0.165, 0.153, 0.133 }
local TAB_EDGE = { 0.286, 0.263, 0.216 }
local TAB_HOVER = { 1, 1, 1, 0.07 }

function UI.BuildSubBar(f)
	local bar = CreateFrame("Frame", nil, f)
	bar:SetHeight(1)
	local band = UI.Solid(bar, "BACKGROUND", C.side)
	band:SetAllPoints()
	local rule = UI.Solid(bar, "BORDER", TAB_EDGE)
	rule:SetPoint("BOTTOMLEFT")
	rule:SetPoint("BOTTOMRIGHT")
	rule:SetHeight(1)
	-- The wheel over the bar scrolls the page under it, as over the page.
	bar:EnableMouseWheel(true)
	bar:SetScript("OnMouseWheel", UI.Guarded(function(_, delta) UI.WheelBy(-(delta or 0) * 48) end))
	-- On Prompt look, a hairline between the first tab (the looks) and the rest
	-- (what to adjust): a rule like a section's, no tab and no words.
	subbar.split = UI.Solid(bar, "ARTWORK", C.faint)
	subbar.split:SetSize(1, SPLIT_H)
	subbar.split:Hide()
	bar:Hide()
	subbar.frame = bar
	subbar.height = 0
end

local function Edge(b, layer)
	local t = b:CreateTexture(nil, layer or "BORDER")
	t:SetTexture("Interface\\Buttons\\WHITE8X8")
	return t
end

local function TabLook(b)
	local on, hover = b.on, b.hovered
	b.left:Hide()
	b.right:Hide()
	b.top:Hide()
	b.face:Hide()
	b.mark:SetShown(on)
	b.hover:SetShown(hover and not on)
	local c = on and C.gold or (hover and WHITE or C.nav)
	b.label:SetTextColor(c[1], c[2], c[3], 1)
end

-- A tab, made the first time the bar needs one more. `key` nil is All.
local function Chip(i)
	local b = CreateFrame("Button", nil, subbar.frame)
	b:SetHeight(CHIP_H)
	b.face = b:CreateTexture(nil, "BACKGROUND")
	b.face:SetTexture("Interface\\Buttons\\WHITE8X8")
	b.face:SetVertexColor(TAB_TOP[1], TAB_TOP[2], TAB_TOP[3], 1)
	b.face:SetAllPoints()
	b.hover = UI.Solid(b, "ARTWORK", TAB_HOVER)
	b.hover:SetAllPoints()
	b.hover:Hide()
	b.top, b.left, b.right = Edge(b), Edge(b), Edge(b)
	b.top:SetPoint("TOPLEFT")
	b.top:SetPoint("TOPRIGHT")
	b.top:SetHeight(1)
	-- The one in view: a gold line along its foot, on the bar's rule.
	b.mark = UI.Solid(b, "OVERLAY", C.gold)
	b.mark:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", CHIP_PAD - 4, 0)
	b.mark:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -(CHIP_PAD - 4), 0)
	b.mark:SetHeight(2)
	b.left:SetPoint("TOPLEFT")
	b.left:SetPoint("BOTTOMLEFT")
	b.left:SetWidth(1)
	b.right:SetPoint("TOPRIGHT")
	b.right:SetPoint("BOTTOMRIGHT")
	b.right:SetWidth(1)
	b.label = UI.Text(b, GameFontHighlight, C.nav)
	b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.label:SetWordWrap(false)
	b.dot = UI.Dot(b, C.dot)
	b.dot:SetPoint("CENTER", b, "TOPRIGHT", -4, -5)
	b:SetScript("OnClick", UI.Guarded(function(self) UI.ShowSub(self.page, self.key) end))
	b:SetScript("OnEnter", function(self) self.hovered = true TabLook(self) end)
	b:SetScript("OnLeave", function(self) self.hovered = false TabLook(self) end)
	subbar.chips[i] = b
	return b
end

-- Which sub-divisions hold a warning shown now: Page.WarnAt's, each where the
-- layout places the note that says it, while the page has its red dot.
local function SubWarnings(id)
	local out = {}
	local at = ns.OptionsPage.WarnAt
	if type(at) ~= "table" or not UI.PageWarned(id) then return out end
	for path, fn in pairs(at) do
		local w = UI.Where(path)
		if w and w.page == id and w.sec.sub then
			local ok, on = pcall(fn)
			if not ok then
				ns.Guard("options red dot " .. path, error, on, 0)
			elseif on then
				out[w.sec.sub] = true
			end
		end
	end
	return out
end

-- What the bar shows, in one string: the page, the sub-divisions listed and
-- the one in view. A paint of the page that changes it paints the bar again.
local function Signature(id)
	local current = UI.SubInView(id)
	local s = tostring(id) .. ":" .. tostring(current and current.key)
	for _, sub in ipairs(UI.SubsShown(id)) do s = s .. "," .. sub.key end
	return s
end

function UI.SubsStale()
	return subbar.sig ~= Signature(UI.page)
end

-- One chip at x, y: its label, marked when it is in view. Answers its width.
local function PaintChip(b, label, selected, warned, x, y)
	b.label:SetText(label)
	b.on = selected
	local w = math.ceil(UI.TextWidth(b.label, 12)) + 2 * CHIP_PAD
	b:SetWidth(w)
	-- The tab in view reaches one pixel down, over the bar's rule.
	b:SetHeight(selected and CHIP_H + 1 or CHIP_H)
	b:SetFrameLevel(subbar.frame:GetFrameLevel() + (selected and 3 or 2))
	TabLook(b)
	b.dot:SetShown(warned)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", subbar.frame, "TOPLEFT", x, -y)
	b:Show()
	return w
end

-- Lays the bar out at the top of the content area, `top` down the window:
-- All, then each sub-division with something to show, left to right and onto
-- another row where the width runs out. Answers its height, 0 when hidden.
function UI.PaintSubBar(top)
	local bar, id = subbar.frame, UI.page
	-- In the short list where the page is its section's only one (UI.SubsInList).
	local subs = id and not UI.SubsInList(id) and UI.SubsShown(id) or {}
	subbar.sig = Signature(id)
	local used, height = 0, 0
	local split = subbar.split
	split:Hide()
	-- Prompt look keeps its stage over the tabs (WidgetsStage.lua): the bar
	-- begins with it, and the tabs stand under.
	local stage = ns.WindowStage
	local pre = 0
	local width = UI.WIDTH - UI.SIDEBAR - 13
	if id == "appearance" and stage and (UI.visiblePages or {})[id] then
		pre = stage.Paint(bar, width)
	elseif stage then
		stage.Hide()
	end
	-- A module's page keeps a strip of its own there (Modules/Combat/Sample.lua).
	for page, strip in pairs(UI.Layout().pinned or {}) do
		if page == id and (UI.visiblePages or {})[id] then
			pre = strip.Paint(bar, width, ns.WindowWidgets)
		else
			strip.Hide()
		end
	end
	if #subs > 0 then
		local current, warned = UI.SubInView(id), SubWarnings(id)
		local right = UI.WIDTH - UI.SIDEBAR - 1 - 28 - BAR_PAD
		local x, y = BAR_LEFT, BAR_PAD + pre
		local function Add(key, label, selected, dot)
			used = used + 1
			local b = subbar.chips[used] or Chip(used)
			b.page, b.key = id, key
			local w = PaintChip(b, label, selected, dot, x, y)
			-- Too wide for what is left of the row: the next row.
			if x > BAR_LEFT and x + w > right then
				x, y = BAR_LEFT, y + CHIP_H + ROW_GAP
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", bar, "TOPLEFT", x, -y)
			end
			x = x + w + CHIP_GAP
		end
		if not UI.NoAll(id) then Add(nil, L["All"], current == nil, false) end
		for i, sub in ipairs(subs) do
			Add(sub.key, UI.Plain(UI.SubLabel(sub)), current == sub, warned[sub] == true)
			-- The hairline after the first tab: between it and the second.
			if i == 1 and id == SPLIT_PAGE and #subs > 1 and used == 1 then
				local sx = x - CHIP_GAP + SPLIT_GAP
				split:ClearAllPoints()
				split:SetPoint("TOPLEFT", bar, "TOPLEFT", sx, -(y + (CHIP_H - SPLIT_H) / 2))
				split:Show()
				x = sx + 1 + SPLIT_GAP
			end
		end
		height = y + CHIP_H + 1
	else
		height = pre
	end
	if height > 0 then
		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", UI.frame, "TOPLEFT", UI.SIDEBAR + 1, -top)
		bar:SetPoint("TOPRIGHT", UI.frame, "TOPRIGHT", -1, -top)
		bar:SetHeight(height)
	end
	bar:SetShown(height > 0)
	for k = used + 1, #subbar.chips do subbar.chips[k]:Hide() end
	subbar.height = height
	return height
end

---------------------------------------------------------------------------
-- sidebar: the search box, then the pages in their groups
---------------------------------------------------------------------------

-- Profiles' second line: the profile's name, cut to fit, with "Current
-- Profile: <name>" as its tooltip.
local function ProfileName()
	local db = ns.db
	if not (db and db.GetCurrentProfile) then return nil end
	local name = db:GetCurrentProfile()
	return type(name) == "string" and name or nil
end

local function PageTip(button)
	-- A line cut short in the list is whole in the tip.
	if button.state and button.id ~= "profiles" and UI.Measure(button.state, GameFontDisableSmall) > button.sub:GetWidth() then
		GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
		GameTooltip:AddLine(button.state, 1, 1, 1, true)
		GameTooltip:Show()
	end
	if button.id ~= "profiles" then return end
	local item = UI.Item("profiles.current")
	local text = item and ns.WindowBind.Text(item, "name")
	if not text then return end
	GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
	GameTooltip:AddLine(text, 1, 1, 1, true)
	GameTooltip:Show()
end

-- Whether a module's change waits for a reload.
function UI.ModuleWaits(id)
	local module, api = (UI.Layout().modules or {})[id], _G.MannersAPI
	return module ~= nil and api ~= nil and api:ModulePending(module.id) == true
end

-- An optional module's row carries its own switch at the right (Layout.lua,
-- `modules`): the same switch as on the module's page, which asks for the
-- change and marks Reload pending and never reloads by itself. While a change
-- waits, a press takes it back; a loaded module waits for a fight to end.
local function ModuleTip(sw)
	local page = UI.Layout().pages[sw.page]
	local name = page and page.title or sw.page
	GameTooltip:SetOwner(sw, "ANCHOR_RIGHT")
	local item = UI.Item(sw.switch)
	if sw.pending then
		GameTooltip:AddLine(L["Undo: %s changes at the next reload"]:format(name), 1, 1, 1, true)
	elseif sw.on then
		GameTooltip:AddLine(L["Turn off %s"]:format(name), 1, 1, 1, true)
	else
		GameTooltip:AddLine(L["Turn on %s"]:format(name), 1, 1, 1, true)
	end
	if item and UI.Disabled(item) then
		GameTooltip:AddLine(ns.ModuleMissing(sw.module) or L["Available after the fight."], 0.8, 0.8, 0.8, true)
	end
	GameTooltip:Show()
end

local function ModuleSwitch(b, id, module)
	local W = ns.WindowWidgets
	local sw = CreateFrame("Button", nil, b)
	sw.page, sw.switch, sw.module = id, module.switch, module.id
	sw:SetSize(36, 20)
	sw:SetHitRectInsets(-6, -6, -4, -4)
	sw:SetPoint("RIGHT", b, "RIGHT", -8, 0)
	-- Greyed out in a fight, it still says so under the mouse.
	W.TipsWhileOff(sw)
	-- The labelled switch of the rest of the window; its word is "Reload"
	-- while a change waits, under the page's name (PaintPageButton), and
	-- nothing otherwise (the track says the state).
	sw.box = W.Switch(sw)
	sw.box:SetPoint("RIGHT", sw, "RIGHT", 0, 0)
	sw.track, sw.state = sw.box.track, sw.box.word
	sw:SetScript("OnClick", UI.Guarded(function(self)
		local api, B = _G.MannersAPI, ns.WindowBind
		local item = UI.Item(self.switch)
		if not (api and item) or UI.Disabled(item) then return end
		if api:ModulePending(self.module) then
			api:CancelModuleChange(self.module)
		else
			B.Commit(item, B.Value(item) ~= true)
		end
		UI.Refresh()
	end))
	sw:SetScript("OnEnter", UI.Guarded(function(self) ModuleTip(self) end))
	sw:SetScript("OnLeave", function() GameTooltip:Hide() end)
	b.moduleSwitch = sw
	return sw
end

-- The switch as it stands: on is gold, off is a plain track, and a change that
-- waits for the reload says so (a quiet label, in full ink).
local function PaintModuleSwitch(b)
	local sw = b.moduleSwitch
	local api = _G.MannersAPI
	local item = UI.Item(sw.switch)
	local B = ns.WindowBind
	sw.on = item ~= nil and B.Value(item) == true
	sw.pending = api ~= nil and api:ModulePending(sw.module) == true
	local disabled = item ~= nil and UI.Disabled(item) or false
	ns.WindowWidgets.SwitchLook(sw.box, sw.on, disabled)
	sw.state:SetText(L["Reload"])
	sw.state:SetShown(sw.pending)
	sw.track:SetAlpha(sw.pending and 0.7 or (disabled and 0.5 or 1))
	sw:SetEnabled(not disabled)
end

-- A rail row is at least 29 high, the whole row the target; the open page
-- has the gold wash and bar, a quiet hover otherwise.
local RAIL_ROW = 29
-- Where in a row its icon and its name start: the icon at the sidebar's one inset.
local ICON_X, NAME_X = UI.RAIL_IN - UI.RAIL_ROW_IN, 36

local function PageButton(id)
	local side = UI.side
	local b = CreateFrame("Button", nil, side.frame)
	b.id = id
	b:SetWidth(UI.LIST - 16)
	b.hover = UI.Solid(b, "BACKGROUND", C.hover)
	b.hover:SetAllPoints()
	b.hover:Hide()
	-- The open page's wash: gold by its bar, falling away to the right.
	b.lit = UI.Solid(b, "BACKGROUND", C.field)
	b.lit:SetAllPoints()
	b.lit:Hide()
	b.selected = b:CreateTexture(nil, "BACKGROUND", nil, 1)
	b.selected:SetAllPoints()
	UI.Gradient(b.selected, "HORIZONTAL", { C.gold[1], C.gold[2], C.gold[3], 0.26 }, { C.gold[1], C.gold[2], C.gold[3], 0.05 })
	b.bar = UI.Solid(b, "ARTWORK", C.gold)
	b.bar:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
	b.bar:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
	b.bar:SetWidth(3)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(20, 20)
	b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", ICON_X, -5)
	b.name = UI.Text(b, GameFontHighlightSmall, C.nav)
	b.name:SetWidth(UI.LIST - 16 - 40 - 8)
	b.name:SetPoint("TOPLEFT", b, "TOPLEFT", NAME_X, -6)
	b.sub = UI.Text(b, GameFontDisableSmall, C.hint)
	b.sub:SetWidth(UI.LIST - 16 - NAME_X - 2)
	b.sub:SetWordWrap(false)
	b.dot = UI.Dot(b, C.dot)
	b.dot:SetPoint("TOPRIGHT", b, "TOPRIGHT", -6, -12)
	local module = (UI.Layout().modules or {})[id]
	if module then
		ModuleSwitch(b, id, module)
		-- The name leaves room for the switch.
		b.name:SetWidth(UI.LIST - 16 - NAME_X - 8 - 44)
	end
	b:SetScript("OnClick", UI.Guarded(function() UI.ShowPage(id) end))
	b:SetScript("OnEnter", UI.Guarded(function(self)
		self.hover:Show()
		PageTip(self)
	end))
	b:SetScript("OnLeave", function(self)
		self.hover:Hide()
		GameTooltip:Hide()
	end)
	side.buttons[id] = b
	return b
end

-- The wheel over the rail, while it has more than it shows.
local function RailWheel(_, delta)
	local side = UI.side
	if (side.range or 0) <= 0 then return end
	side.scrollY = math.max(0, math.min((side.scrollY or 0) - (delta or 0) * 40, side.range))
	UI.Refresh()
end

function UI.BuildSidebar()
	local side, layout = UI.side, UI.Layout()
	if side.frame.SetClipsChildren then side.frame:SetClipsChildren(true) end
	-- The room over the section's name.
	side.top = 14
	UI.BuildSearch(header.frame)
	side.frame:EnableMouseWheel(true)
	side.frame:SetScript("OnMouseWheel", UI.Guarded(RailWheel))
	side.viewItem = UI.Item((layout.menu or {}).simple)
	if side.viewItem then
		side.view = ns.WindowWidgets.Build("toggle", header.frame, side.viewItem)
		side.view.compact = true
		-- The track says the state, as the module switches' do.
		side.view.wordless = true
	end
	side.subs = {}
	side.title = UI.Text(side.frame, 20, C.gold)
	side.title:SetFont(ns.WindowWidgets.Theme.display, 20, "")
	side.title:SetWordWrap(false)
	side.title:SetWidth(UI.LIST - 2 * UI.RAIL_IN)
	side.state = UI.Text(side.frame, GameFontDisableSmall, C.hint)
	side.state:SetWordWrap(false)
	side.state:SetWidth(UI.LIST - 2 * UI.RAIL_IN)
	for _, group in ipairs(layout.groups) do
		for _, id in ipairs(group) do PageButton(id) end
	end
end

-- Whether a page has anything for this character, and its red dot.
local function Warned(id)
	local warn = ns.OptionsPage.Warn
	local fn = type(warn) == "table" and warn[id]
	if type(fn) ~= "function" then return false end
	local ok, on = pcall(fn)
	if not ok then
		ns.Guard("options red dot " .. id, error, on, 0)
		return false
	end
	return on and true or false
end
UI.PageWarned = Warned

-- `compact`: the sidebar did not fit at its normal size (UI.PaintSidebar), so
-- how it is set is left out and a name of two lines has less air round it. The icon keeps its size.
local function PaintPageButton(b, page, y, compact)
	local icon = page.icon
	if type(icon) == "function" then icon = icon() end
	b.icon:SetTexture(icon or UI.ICON)
	-- A game icon has a border of its own baked in: cropped, as the game's
	-- own buttons crop it. The addon's own art fills its square.
	if type(icon) == "string" and icon:find("^Interface\\Icons\\") then
		b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	else
		b.icon:SetTexCoord(0, 1, 0, 1)
	end
	b.name:SetText(page.title or b.id)
	-- The one page of its section: the row is the module's switch, and says how it stands.
	if b.lead then
		local item = UI.Item(b.moduleSwitch.switch)
		b.name:SetText(item and ns.WindowBind.Value(item) == true and L["Turned on"] or L["Turned off"])
	end
	b.icon:SetShown(not b.lead)
	local selected = b.id == UI.page and not b.lead
	b.lit:SetShown(b.lead == true)
	b.selected:SetShown(selected)
	b.bar:SetShown(selected)
	-- The open page reads in ink, the others a step down; its second line (the
	-- profile's name) keeps its own grey.
	local c = selected and C.ink or C.nav
	b.name:SetTextColor(c[1], c[2], c[3], 1)
	b.sub:SetTextColor(C.hint[1], C.hint[2], C.hint[3], 1)
	b.dot:SetShown(Warned(b.id))
	if b.moduleSwitch then PaintModuleSwitch(b) end
	b.compact = compact or nil
	b.icon:ClearAllPoints()
	b.name:ClearAllPoints()
	local text = math.ceil(UI.TextHeight(b.name))
	local height = math.max(compact and 29 or RAIL_ROW, text + (compact and 6 or 10))
	-- Under the name, how the page is set (UI.PageState); a module's row has its switch.
	local waiting = b.moduleSwitch and b.moduleSwitch.pending
	local profile = b.id == "profiles" and ProfileName() or not compact and (b.lead or not b.moduleSwitch) and not (b.lead and UI.ModuleOff(b.id)) and UI.PageState(b.id) or nil
	b.state = not waiting and profile or nil
	if profile then
		ns.WindowWidgets.SetName(b.sub, profile)
		-- Clear of a module's switch at the right of the row.
		b.sub:SetWidth(UI.LIST - 16 - (b.lead and 12 + 50 or NAME_X + 2))
		b.sub:Show()
		height = height + math.ceil(UI.TextHeight(b.sub, 13)) + 1
	else
		b.sub:Hide()
	end
	-- "Reload" on a line of its own under the name, as the profile's is: beside
	-- the switch it was written across the end of a long name.
	local waits = b.moduleSwitch and b.moduleSwitch.pending and b.moduleSwitch.state or nil
	local lines = waits and text + math.ceil(UI.TextHeight(waits, 13)) or text
	if waits then height = math.max(height, lines + (compact and 6 or 8)) end
	-- The icon and the name centred on the row's first line.
	local first = math.max(compact and 29 or RAIL_ROW, text + (compact and 6 or 10))
	b.icon:SetPoint("LEFT", b, "TOPLEFT", ICON_X, -first / 2)
	b.name:SetPoint("LEFT", b, "TOPLEFT", b.lead and 12 or NAME_X, -first / 2)
	if profile then
		b.sub:ClearAllPoints()
		b.sub:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -1)
	end
	if waits then
		-- The two lines together in the middle of the row, level with the switch.
		b.icon:ClearAllPoints()
		b.icon:SetPoint("LEFT", b, "LEFT", ICON_X, 0)
		b.name:ClearAllPoints()
		b.name:SetPoint("TOPLEFT", b, "TOPLEFT", b.lead and 12 or NAME_X, -math.floor((height - lines) / 2))
		waits:ClearAllPoints()
		waits:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, 0)
	end
	b:SetHeight(height)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", UI.side.frame, "TOPLEFT", UI.RAIL_ROW_IN, -(y - (UI.side.scrollY or 0)))
	b:Show()
	return height
end

-- A row of the short list for a sub-division of the section's one page, made the first
-- time the list needs one more. `key` nil is All.
local function SubRow(side, i)
	local b = side.subs[i]
	if b then return b end
	b = CreateFrame("Button", nil, side.frame)
	b:SetSize(UI.LIST - 16, RAIL_ROW)
	b.hover = UI.Solid(b, "BACKGROUND", C.hover)
	b.hover:SetAllPoints()
	b.hover:Hide()
	b.wash = UI.Solid(b, "BACKGROUND", { C.gold[1], C.gold[2], C.gold[3], 0.18 })
	b.wash:SetAllPoints()
	b.bar = UI.Solid(b, "ARTWORK", C.gold)
	b.bar:SetPoint("TOPLEFT")
	b.bar:SetPoint("BOTTOMLEFT")
	b.bar:SetWidth(3)
	b.name = UI.Text(b, GameFontHighlightSmall, C.nav)
	b.name:SetPoint("LEFT", b, "LEFT", 12, 0)
	b.name:SetWidth(UI.LIST - 16 - 24)
	-- By the names a tab has over a page: the same thing in the other place.
	b.label, b.mark = b.name, b.bar
	b.dot = UI.Dot(b, C.dot)
	b.dot:SetPoint("RIGHT", b, "RIGHT", -6, 0)
	b:SetScript("OnClick", UI.Guarded(function(self) UI.ShowSub(self.page, self.key) end))
	b:SetScript("OnEnter", function(self) self.hover:Show() end)
	b:SetScript("OnLeave", function(self) self.hover:Hide() end)
	side.subs[i] = b
	return b
end

-- Whether a page's sub-divisions are in the short list, not in tabs over it: the page
-- is its section's only one, so the list has nothing else to name.
function UI.SubsInList(id)
	local sec = UI.SectionOf(id)
	return sec ~= nil and #UI.SectionPages(sec) == 1
end

local function LaySubs(side, id, y)
	local used = 0
	local subs = UI.SubsShown(id)
	if #subs > 0 then
		local current, warned = UI.SubInView(id), SubWarnings(id)
		local function Add(key, label, selected, dot)
			used = used + 1
			local b = SubRow(side, used)
			b.page, b.key = id, key
			b.name:SetText(label)
			b.wash:SetShown(selected)
			b.bar:SetShown(selected)
			local c = selected and C.ink or C.nav
			b.name:SetTextColor(c[1], c[2], c[3], 1)
			b.dot:SetShown(dot)
			local h = math.max(RAIL_ROW, math.ceil(UI.TextHeight(b.name)) + 10)
			b:SetHeight(h)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", side.frame, "TOPLEFT", UI.RAIL_ROW_IN, -(y - (side.scrollY or 0)))
			b:Show()
			y = y + h + 1
		end
		if not UI.NoAll(id) then Add(nil, L["All"], current == nil, false) end
		for _, sub in ipairs(subs) do Add(sub.key, UI.Plain(UI.SubLabel(sub)), current == sub, warned[sub] == true) end
	end
	for i = used + 1, #side.subs do side.subs[i]:Hide() end
	return y
end

-- The short list of the section in view: its name, then its pages, each a row with its
-- module's switch where it has one; or, where it is a single page, that module's switch
-- and the page's own sub-divisions. Answers the y under the last row.
local function LaySidebar(side, layout, compact)
	local y = side.top
	UI.visiblePages = {}
	for _, group in ipairs(layout.groups) do
		for _, id in ipairs(group) do
			local listed = layout.pages[id] and UI.PageListed(id)
			UI.visiblePages[id] = listed and true or nil
			if side.buttons[id] then side.buttons[id]:Hide() end
		end
	end
	local sec = UI.SectionOf(UI.page)
	if not sec then return y end
	side.title:SetText(sec.title)
	side.title:ClearAllPoints()
	side.title:SetPoint("TOPLEFT", side.frame, "TOPLEFT", UI.RAIL_IN, -(y - (side.scrollY or 0)))
	y = y + math.ceil(UI.TextHeight(side.title, 20)) + 8
	local listed = UI.SectionListed(sec)
	local alone = UI.SubsInList(UI.page)
	-- A page whose parts are the list has no row of its own to say how it is set.
	local state = alone and not (layout.modules or {})[UI.page] and #UI.SubsShown(UI.page) > 0 and UI.PageState(UI.page) or nil
	side.state:SetShown(state ~= nil)
	if state then
		ns.WindowWidgets.SetName(side.state, state)
		side.state:ClearAllPoints()
		side.state:SetPoint("TOPLEFT", side.title, "BOTTOMLEFT", 0, -1)
		y = y + 12
	end
	for _, id in ipairs(listed) do
		local b = side.buttons[id]
		b.lead = alone and b.moduleSwitch ~= nil
		if not alone or b.lead then y = y + PaintPageButton(b, layout.pages[id], y, compact) + (b.lead and 8 or 1) end
	end
	return LaySubs(side, alone and listed[1] or nil, y)
end

-- Pages with no control for this character leave the sidebar; a hairline
-- separates the groups that still have one. Laid out at the usual size, and
-- its bottom kept for UI.FitSidebar.
function UI.PaintSidebar()
	local side = UI.side
	side.bottom = LaySidebar(side, UI.Layout(), false) - 1
	UI.PaintRail()
end

-- The sidebar does not scroll, so a list that runs past the room under the
-- strip (a long strip above it, a longer language, the smallest window) is
-- laid out again smaller. Asked after the strip is painted, which is what
-- decides the room (`top`: the sidebar's top edge); only on that paint,
-- nothing per frame.
function UI.FitSidebar(top)
	local side = UI.side
	-- A few pixels kept free: a font that draws a little taller than it
	-- measures must not push the last page under the footer.
	local room = UI.HEIGHT - UI.FOOTER - top - 8
	local bottom = side.bottom
	if bottom and bottom > room then
		bottom = LaySidebar(side, UI.Layout(), true) - 1
	end
	-- What still does not fit scrolls, by the wheel (the rail scrolls by itself, DESIGN.md).
	side.bottom = bottom
	side.range = math.max(0, (bottom or 0) - room)
	local was = side.scrollY or 0
	side.scrollY = math.max(0, math.min(was, side.range))
	if side.range > 0 and side.scrollY ~= was or side.scrollY > 0 then
		LaySidebar(side, UI.Layout(), true)
	end
end

---------------------------------------------------------------------------
-- footer: the per-page reset, who makes Manners, the build at the right, Close
---------------------------------------------------------------------------

local footer = {}
UI.footer = footer
-- Between a button and what stands in the middle; the size who makes Manners
-- is written at (the author asked for it larger and easier to see than the
-- hint it was, 1.11.25); the smallest it is set to fit.
local FOOT_GAP, FOOT_ABOUT, FOOT_SMALLEST = 8, 14, 7

function UI.BuildFooter(f)
	local W, layout = ns.WindowWidgets, UI.Layout().footer
	local foot = CreateFrame("Frame", nil, f)
	foot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
	foot:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	foot:SetHeight(UI.FOOTER)
	local rule = UI.Solid(foot, "BORDER", C.edge)
	rule:SetPoint("TOPLEFT")
	rule:SetPoint("TOPRIGHT")
	rule:SetHeight(1)
	footer.frame = foot
	footer.resetItem = UI.Item(layout.reset)
	local label = footer.resetItem and ns.WindowBind.Text(footer.resetItem, "name") or ""
	footer.reset = W.Button(foot, label, UI.Guarded(function()
		if footer.resetItem then ns.WindowBind.Run(footer.resetItem) end
	end))
	footer.reset:SetSize(math.ceil(UI.Measure(label, GameFontHighlight)) + 28, 28)
	-- After the three square buttons, which have no words and so keep their places
	-- on every page, those with no reset too.
	footer.reset:SetPoint("LEFT", foot, "LEFT", UI.RAIL_IN + 3 * (28 + FOOT_GAP), 0)
	-- Every setting that is not at its default, in the results panel.
	-- A square button wearing the changed mark itself (the gold dot beside each
	-- changed setting), its name in the tooltip: a worded button took the room
	-- who makes Manners is written in, and the line shrank below the build.
	local changedLabel = L["What I changed"]
	-- A second press puts the list away again.
	footer.changed = W.Button(foot, "", UI.Guarded(function()
		if UI.search.changed and UI.search.results:IsShown() then UI.CloseResults() else UI.ShowChanged() end
	end))
	footer.changed.minWidth = 28
	footer.changed:SetSize(28, 28)
	footer.changed:SetPoint("LEFT", foot, "LEFT", UI.RAIL_IN, 0)
	footer.changed.dot = UI.Dot(footer.changed, C.gold)
	footer.changed.dot:SetPoint("CENTER", footer.changed, "CENTER", 0, 0)
	footer.changed.tip = changedLabel
	footer.changed:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(changedLabel, 1, 1, 1)
		GameTooltip:Show()
	end)
	footer.changed:HookScript("OnLeave", function() GameTooltip:Hide() end)
	-- Report a bug (Options/BugReport.lua): the Diagnostics mark, a square
	-- button like the one before it.
	local bugLabel = L["Report a bug"]
	footer.bug = W.Button(foot, "", UI.Guarded(function() ns.BugReport.Show() end))
	footer.bug.minWidth = 28
	footer.bug:SetSize(28, 28)
	footer.bug:SetPoint("LEFT", footer.changed, "RIGHT", FOOT_GAP, 0)
	footer.bug.icon = footer.bug:CreateTexture(nil, "OVERLAY")
	footer.bug.icon:SetTexture("Interface\\Icons\\INV_Misc_Spyglass_01")
	footer.bug.icon:SetPoint("TOPLEFT", footer.bug, "TOPLEFT", 3, -3)
	footer.bug.icon:SetPoint("BOTTOMRIGHT", footer.bug, "BOTTOMRIGHT", -3, 3)
	footer.bug.tip = bugLabel
	footer.bug:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(bugLabel, 1, 1, 1)
		GameTooltip:AddLine(L["A link to GitHub and the report to paste, in one window."], 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	footer.bug:HookScript("OnLeave", function() GameTooltip:Hide() end)
	-- Links (Options/Links.lua): Discord, CurseForge and GitHub to copy, a
	-- square button like the two before it.
	local linksLabel = L["Manners links"]
	footer.links = W.Button(foot, "", UI.Guarded(function() ns.Links.Show() end))
	footer.links.minWidth = 28
	footer.links:SetSize(28, 28)
	footer.links:SetPoint("LEFT", footer.bug, "RIGHT", FOOT_GAP, 0)
	footer.links.icon = footer.links:CreateTexture(nil, "OVERLAY")
	footer.links.icon:SetTexture("Interface\\Icons\\INV_Letter_15")
	footer.links.icon:SetPoint("TOPLEFT", footer.links, "TOPLEFT", 3, -3)
	footer.links.icon:SetPoint("BOTTOMRIGHT", footer.links, "BOTTOMRIGHT", -3, 3)
	footer.links.tip = linksLabel
	footer.links:HookScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(linksLabel, 1, 1, 1)
		GameTooltip:AddLine(L["Discord, CurseForge and GitHub, to copy."], 0.8, 0.8, 0.8, true)
		GameTooltip:Show()
	end)
	footer.links:HookScript("OnLeave", function() GameTooltip:Hide() end)
	footer.buildItem = UI.Item(layout.build)
	local closeLabel = CLOSE or ""
	footer.close = W.Button(foot, closeLabel, function() f:Hide() end)
	-- 64 at least: the Report a bug button beside the other square one took the room.
	footer.close:SetSize(math.max(72, math.ceil(UI.Measure(closeLabel, GameFontHighlight)) + 28), 28)
	-- Clear of the resize grip in the corner (Window.lua, BuildGrip).
	footer.close:SetPoint("RIGHT", foot, "RIGHT", -24, 0)
	-- Between the two buttons, on every page: who makes Manners, in the
	-- window's own ink at a size to be read, in the middle of the room; and
	-- the build, small and grey, at the right beside Close.
	local mid = CreateFrame("Frame", nil, foot)
	-- From where the reset ends whether the page has one or not: the line stays put.
	mid:SetPoint("TOPLEFT", footer.reset, "TOPRIGHT", FOOT_GAP, 0)
	mid:SetPoint("BOTTOMRIGHT", footer.close, "BOTTOMLEFT", -FOOT_GAP, 0)
	footer.mid = mid
	footer.build = UI.Text(mid, GameFontDisableSmall, C.hint)
	footer.build:SetJustifyH("RIGHT")
	footer.aboutItem = UI.Item(layout.about)
	footer.about = UI.Text(mid, FOOT_ABOUT, C.ink)
	footer.about:SetJustifyH("CENTER")
	if footer.about.SetWordWrap then footer.about:SetWordWrap(false) end
	footer.aboutFont = { footer.about:GetFont() }
	-- The line is a way to reach the author, where the character it names can
	-- be reached: on WoW Forever only. A left click opens a whisper to them in
	-- the chat box (nothing is sent: the player writes and sends it), a right
	-- click looks them up with /who. It asks for nothing, as the line itself
	-- never does (tests/scenarios/about.lua).
	if ns.Flavour and ns.Flavour.flavour == "camelot" then
		local hit = CreateFrame("Button", nil, mid)
		-- Over the name alone, placed in PaintFooter from the widths of the
		-- words before it and of the name: a font string cannot say where one
		-- of its words is. `measure` is never shown.
		footer.measure = UI.Text(mid, FOOT_ABOUT, C.ink)
		footer.measure:Hide()
		hit:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		hit:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(tostring(ns.AUTHOR), C.gold[1], C.gold[2], C.gold[3])
			GameTooltip:AddLine(L["Click to whisper."], 1, 1, 1)
			GameTooltip:AddLine(L["Right-click to look them up."], 1, 1, 1)
			GameTooltip:Show()
		end)
		hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
		hit:SetScript("OnClick", UI.Guarded(function(_, button) UI.AuthorClicked(button) end))
		footer.aboutHit = hit
	end
end

-- What a click on the footer's line does (see BuildFooter). The whisper goes
-- through the game's own chat box; the look-up through its /who.
function UI.AuthorClicked(button)
	local name = ns.AUTHOR
	if type(name) ~= "string" or name == "" then return end
	if button == "RightButton" then
		local who = C_FriendList and C_FriendList.SendWho or _G.SendWho
		if type(who) == "function" then who('n-"' .. name .. '"') end
		return
	end
	-- The chat box's own opener; the old name of it is only there while the
	-- client keeps its retired names (its loadDeprecationFallbacks).
	local util = _G.ChatFrameUtil
	local open = type(util) == "table" and util.OpenChat or _G.ChatFrame_OpenChat
	if type(open) == "function" then open("/w " .. name .. " ") end
end

-- How wide the build stands at the right of the footer, its gap included; 0
-- with no build written.
local function BuildRoom()
	local text = footer.build and footer.build:GetText()
	if not text or text == "" then return 0 end
	local _, size = footer.build:GetFont()
	return math.ceil(UI.TextWidth(footer.build, size or 10)) + FOOT_GAP
end

-- The room who makes Manners has: between the footer's buttons, whatever their
-- labels' language, less the build at the right.
function UI.FooterRoom()
	local reset, close = footer.reset:GetWidth() or 0, footer.close:GetWidth() or 0
	-- The inset and the square buttons at the left; Close stands 24 in at the right.
	local left = UI.RAIL_IN + 3 * (28 + FOOT_GAP)
	return UI.WIDTH - left - reset - close - 24 - 2 * FOOT_GAP - 6 - BuildRoom()
end

-- The reset's own hidden rule answers for the page in view (ns.OptionsTab),
-- and its tab's does not: Advanced is no page of the window.
function UI.PaintFooter()
	local B = ns.WindowBind
	local item = footer.resetItem
	local shown = item ~= nil and not UI.OwnHidden(item)
	footer.reset:SetShown(shown)
	if item then footer.reset:SetEnabled(not UI.Disabled(item)) end
	local build = footer.buildItem and B.Text(footer.buildItem, "name")
	-- The number alone: the line beside it already names Manners, and the
	-- room went to the Links button.
	footer.build:SetText(build and (UI.Plain(build):gsub("^Manners%s+", "")) or "")
	-- The build at the right, beside Close.
	footer.build:ClearAllPoints()
	footer.build:SetPoint("RIGHT", footer.mid, "RIGHT", 0, 0)
	-- Who makes Manners, the name in gold as the line gives it. One line: a
	-- language that needs more than the room is set smaller, never cut short.
	-- The name is the one link in the line, in the window's gold.
	local about = footer.aboutItem and B.Text(footer.aboutItem, "name", true) or ""
	about = about:gsub("|cffffd100", "|cffefc66c")
	local fs, font = footer.about, footer.aboutFont
	local room = UI.FooterRoom()
	if about ~= footer.aboutText or room ~= footer.aboutRoom then
		footer.aboutText, footer.aboutRoom = about, room
		local path, size, flags = font[1] or UI.FontPath(), font[2] or FOOT_ABOUT, font[3] or ""
		if path then fs:SetFont(path, size, flags) end
		fs:SetText(about)
		local wide = UI.TextWidth(fs, size)
		if path and wide > room then
			fs:SetFont(path, math.max(FOOT_SMALLEST, math.floor(size * room / wide)), flags)
		end
	end
	-- In the middle of the room the build leaves, on the footer's own line.
	fs:ClearAllPoints()
	fs:SetPoint("CENTER", footer.mid, "CENTER", -BuildRoom() / 2, 0)
	fs:SetShown(about ~= "")
	-- The click area, over the author's name where the line has it.
	local hit = footer.aboutHit
	if hit then
		local plainLine, name = UI.Plain(about), tostring(ns.AUTHOR or "")
		local at = name ~= "" and plainLine:find(name, 1, true) or nil
		if at then
			local m = footer.measure
			local path, size, flags = fs:GetFont()
			if path then m:SetFont(path, size, flags or "") end
			m:SetText(plainLine:sub(1, at - 1))
			local before = at > 1 and UI.TextWidth(m, size) or 0
			m:SetText(name)
			local wide = UI.TextWidth(m, size)
			hit:ClearAllPoints()
			hit:SetPoint("LEFT", fs, "LEFT", before, 0)
			hit:SetSize(math.max(1, wide), (size or FOOT_ABOUT) + 6)
		end
		hit:SetShown(at ~= nil)
	end
end
