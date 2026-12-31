-- Manners -- options window: what stands round the page. On the cloth over it: the page's name
-- and its line, the switch of a page that is a module, the tabs of a page of several parts,
-- and at the right Snooze, the master switch and the cross. Under it the foot: the status
-- strip, how many settings of the page were changed, its reset, and what is new. The cloth
-- itself is WindowHall.lua's, the rail beside it WindowRail.lua's.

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

-- Snooze's caret, saying it opens a menu, and the room it takes beside the words.
local CHEVRON_ROOM = 18

---------------------------------------------------------------------------
-- the head: the page's name, Snooze, the switch, the cross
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
	-- The simple view's switch in the rail and the foot's reset are
	-- found the same way, and only lit: the reset is the player's to press.
	local target = key == "enabled" and header.enabled or key == "snooze" and header.snooze
		or key == "simple" and UI.rail.view or key == "reset" and UI.footer.reset or nil
	local frame = target and (target.frame or target)
	if not frame or not frame.CreateTexture then return end
	-- The head's controls and the foot wait behind a new profile's questions, unless looked for.
	if key ~= "simple" and UI.Asking() then
		UI.askedPast = true
		UI.Refresh()
	end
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

-- How high the head's buttons are.
local HEAD_H = ns.WindowWidgets.Theme.controlHead

---------------------------------------------------------------------------
-- a page that is an optional module's has the module's switch right behind its name
---------------------------------------------------------------------------

-- Whether a module's change waits for a reload.
function UI.ModuleWaits(id)
	local module, api = (UI.Layout().modules or {})[id], _G.MannersAPI
	return module ~= nil and api ~= nil and api:ModulePending(module.id) == true
end

-- The same switch as in the page's own first section (Layout.lua, ModuleLead): it asks for the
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

local function ModuleSwitch(h)
	local W = ns.WindowWidgets
	local sw = CreateFrame("Button", nil, h)
	sw:SetSize(W.SWITCH_W, W.SWITCH_H)
	sw:SetHitRectInsets(-6, -6, -8, -8)
	-- Greyed out in a fight, it still says so under the mouse.
	W.TipsWhileOff(sw)
	sw.box = W.Switch(sw)
	sw.box:SetPoint("CENTER", sw, "CENTER", 0, 0)
	-- "Reload" beside it while a change waits.
	sw.state = W.Text(sw, W.Theme.fonts.small, W.Theme.onCloth)
	sw.state:SetPoint("LEFT", sw, "RIGHT", 8, 0)
	sw.state:SetText(L["Reload"])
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
	sw:Hide()
	return sw
end

-- As it stands for the open page; answers the room it takes behind the name, 0 for a page of
-- the core's own.
local function PaintModuleSwitch()
	local sw = header.module
	local module = (UI.Layout().modules or {})[UI.page]
	-- One that is only a part of its page (`part`) has it there.
	if module and module.part then module = nil end
	local item = module and UI.Item(module.switch)
	local shown = item ~= nil and not UI.Searching()
	sw:SetShown(shown)
	if not shown then return 0 end
	local api, B = _G.MannersAPI, ns.WindowBind
	sw.page, sw.switch, sw.module = UI.page, module.switch, module.id
	sw.on = B.Value(item) == true
	sw.pending = api ~= nil and api:ModulePending(sw.module) == true
	local disabled = UI.Disabled(item) or false
	ns.WindowWidgets.SwitchLook(sw.box, sw.on, disabled)
	sw.state:SetShown(sw.pending)
	sw:SetEnabled(not disabled)
	return 16 + sw:GetWidth() + (sw.pending and 8 + math.ceil(UI.TextWidth(sw.state)) or 0)
end

---------------------------------------------------------------------------
-- the tabs of a page
---------------------------------------------------------------------------

-- A strip on the lower edge of the head, a tab for each part of the page (WindowPage.lua,
-- FindTabs). The chosen one is of the page's own dark and runs down over the hem into the page,
-- with a gold line along its top; the others are a deeper red, and lit under the pointer. Too many
-- for the strip, they go sideways, by the wheel or the carets at its ends.
local TAB_GAP, TAB_PAD, TAB_H, HEM = 4, 16, 30, 11

local function TabLook(b)
	local T = ns.WindowWidgets.Theme
	local on = b.on
	b.plate:Tint(on and T.tabOn or b.hot and T.tabHot or T.tabOff)
	b.line:SetShown(on)
	b.foot:SetShown(on)
	b.edge:SetShown(not on)
	ns.WindowWidgets.TextColour(b.label, on and T.heading or b.hot and T.onCloth or T.onClothSoft)
end

local function Tab(i)
	local tabs = header.tabs
	local b = tabs.list[i]
	if b then return b end
	local W = ns.WindowWidgets
	local T = W.Theme
	b = CreateFrame("Button", nil, tabs)
	b:RegisterForClicks("LeftButtonUp")
	b.plate = W.Plate(b, "Fill")
	b.edge = W.Plate(b, "Line", "BORDER", 0)
	b.edge:Tint(T.tabEdge, 0.7)
	-- The chosen one has no lower corners: it goes on into the page.
	b.foot = b:CreateTexture(nil, "BACKGROUND", nil, 2)
	W.Gradient(b.foot, "VERTICAL", T.tabFoot, T.tabOn)
	b.foot:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -10)
	b.foot:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
	b.line = W.Solid(b, "BORDER", 1, T.gold)
	b.line:SetPoint("TOPLEFT", b, "TOPLEFT", 5, 0)
	b.line:SetPoint("TOPRIGHT", b, "TOPRIGHT", -5, 0)
	b.line:SetHeight(2)
	b.label = W.Text(b, T.fonts.label, T.onClothSoft)
	b.label:SetPoint("CENTER", b, "TOP", 0, -TAB_H / 2)
	b.label:SetWordWrap(false)
	b:SetScript("OnClick", UI.Guarded(function(self) if not self.on then UI.ShowTab(self.part.key) end end))
	b:SetScript("OnEnter", function(self) self.hot = true TabLook(self) end)
	b:SetScript("OnLeave", function(self) self.hot = nil TabLook(self) end)
	tabs.list[i] = b
	return b
end

-- The tabs from the `at`-th on, as many as have room: none is ever cut.
local function Shift(by)
	local tabs = header.tabs
	local room, count = tabs.room or 0, tabs.count or 0
	-- The last ones all in view is as far as it goes.
	local last, w = count, 0
	for i = count, 1, -1 do
		w = w + tabs.list[i]:GetWidth() + (i < count and TAB_GAP or 0)
		if w <= room then last = i end
	end
	tabs.at = math.max(1, math.min((tabs.at or 1) + by, last))
	local left = tabs.at > 1 and 20 or 0
	local x, more = 0, false
	for i = 1, count do
		local b = tabs.list[i]
		local fits = i >= tabs.at and not more and x + b:GetWidth() <= room
		b:SetShown(fits)
		b.fits = fits
		if fits then
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", tabs, "TOPLEFT", left + x, 0)
			x = x + b:GetWidth() + TAB_GAP
		elseif i >= tabs.at then
			more = true
		end
	end
	tabs.more:SetShown(more)
	tabs.back:SetShown(tabs.at > 1)
end

local function BuildTabs(h)
	local W = ns.WindowWidgets
	local tabs = CreateFrame("Frame", nil, h)
	header.tabs = tabs
	tabs.list = {}
	tabs:SetHeight(TAB_H + HEM)
	local function Caret(name, by)
		local b = CreateFrame("Button", nil, tabs)
		b:SetSize(18, TAB_H)
		b.sign = W.Glyph(b, "right", 16)
		if by < 0 then b.sign:SetTexCoord(2 / 8, 1 / 8, 0, 1) end
		b.sign:SetPoint("CENTER", b, "CENTER", 0, 0)
		b:SetScript("OnClick", UI.Guarded(function() Shift(by) end))
		tabs[name] = b
		return b
	end
	Caret("more", 1):SetPoint("TOPRIGHT", tabs, "TOPRIGHT", 0, 0)
	Caret("back", -1):SetPoint("TOPLEFT", tabs, "TOPLEFT", -2, 0)
	tabs:EnableMouseWheel(true)
	tabs:SetScript("OnMouseWheel", UI.Guarded(function(_, delta) Shift((delta or 0) > 0 and -1 or 1) end))
	tabs:Hide()
end

-- The tabs of the page in view, as its last paint found them.
local function Parts()
	if UI.Searching() then return {} end
	local m = UI.Model(UI.page)
	return m.tabs or {}, m.tab
end

local function Signature(list, chosen)
	local s = tostring(UI.page) .. ":" .. (chosen and chosen.key or "")
	for _, part in ipairs(list) do s = s .. "," .. part.key .. "=" .. UI.TabText(part) end
	return s
end

-- Whether the tabs painted are no longer the page's: asked once the page is laid, which is what
-- says which of its parts are there.
function UI.TabsStale() return Signature(Parts()) ~= header.tabs.sig end

local function PaintTabs(m)
	local tabs = header.tabs
	local list, chosen = Parts()
	local shown = #list > 0
	if tabs.page ~= UI.page then tabs.page, tabs.at = UI.page, 1 end
	tabs.sig = Signature(list, chosen)
	tabs:SetShown(shown)
	UI.HEADER = header.base + (shown and m.tabs or 0)
	for i = #list + 1, #tabs.list do tabs.list[i]:Hide() end
	if not shown then return end
	local width = UI.PageWidth()
	tabs:SetWidth(width)
	tabs:ClearAllPoints()
	tabs:SetPoint("TOPLEFT", header.frame, "TOPLEFT", m.x, -(UI.HEADER - TAB_H - HEM))
	local now, all = 1, -TAB_GAP
	for i, part in ipairs(list) do
		local b = Tab(i)
		b.part, b.on = part, part == chosen
		if b.on then now = i end
		b.label:SetText(UI.TabText(part))
		b:SetSize(math.ceil(UI.TextWidth(b.label)) + 2 * TAB_PAD, b.on and TAB_H + HEM or TAB_H - 3)
		all = all + b:GetWidth() + TAB_GAP
		TabLook(b)
	end
	tabs.count, tabs.room = #list, all > width and width - 44 or width
	Shift(0)
	-- The chosen one is always in view.
	while not tabs.list[now].fits and tabs.at ~= now do
		local was = tabs.at
		Shift(now < tabs.at and -1 or 1)
		if tabs.at == was then break end
	end
end

---------------------------------------------------------------------------
-- built, and painted
---------------------------------------------------------------------------

function UI.BuildHeader()
	local W, layout = ns.WindowWidgets, UI.Layout().header
	local T = W.Theme
	local h = UI.hall.cloth
	header.frame = h
	header.title = W.Text(h, T.fonts.large, T.onCloth)
	header.title:SetWordWrap(false)
	header.title:SetShadowOffset(0, -2)
	header.line = W.Wrapping(W.Text(h, T.fonts.label, T.onClothSoft))
	header.module = ModuleSwitch(h)
	BuildTabs(h)

	header.close = W.CloseButton(h, HEAD_H - 2, function() UI.frame:Hide() end)

	header.enabledItem = UI.Item(layout.enabled)
	if header.enabledItem then
		header.enabled = W.Build("toggle", h, header.enabledItem)
		header.enabled.compact = true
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
	snooze.chevron = W.Glyph(snooze, "caret", 16)
	snooze.chevron:SetPoint("RIGHT", snooze, "RIGHT", -10, 0)
	-- The words in what the caret leaves.
	snooze.labelX = -CHEVRON_ROOM / 2
	snooze.label:ClearAllPoints()
	snooze.label:SetPoint("CENTER", snooze, "CENTER", snooze.labelX, 0)
	header.snooze = snooze
end

-- What the page is called: the word pressed in the rail, and a page under a section with the
-- section's before it, a step quieter.
function UI.PageHeading()
	if UI.Searching() then return UI.search.changed and L["What I changed"] or L["Find a setting"] end
	local page = UI.Layout().pages[UI.page]
	local heading = page.heading
	if type(heading) == "function" then heading = heading() end
	if heading then return heading end
	local sec = UI.SectionOf(UI.page)
	if not sec then return page.title or "" end
	if #UI.SectionPages(sec) == 1 then return sec.title end
	return L["%s: %s"]:format(sec.title, "|cfffff5e4" .. (page.title or "") .. "|r"), true
end

-- The line under it: what the page is for, or by a function what it says now ("" for none).
local function PageLine()
	if UI.Searching() then return UI.SearchLine() end
	local page = UI.Layout().pages[UI.page]
	if page.blurbNow then return page.blurbNow() or "" end
	return page.blurb or ""
end

-- The controls at the right, placed from the edge in: the cross, the switch, Snooze. Answers
-- where they begin.
local function PlaceControls(m)
	local h, right = header.frame, UI.WIDTH - m.rail - 20
	local asking = UI.Asking()
	local middle = -(m.titleY + 10)
	header.close:ClearAllPoints()
	header.close:SetPoint("RIGHT", h, "TOPLEFT", right, middle)
	right = right - header.close:GetWidth() - 14
	local switch = header.enabled
	if switch then
		local item = header.enabledItem
		local shown = not UI.Hidden(item) and not asking
		switch.frame:SetShown(shown)
		if shown then
			switch.Refresh(switch)
			local w = math.min(300, math.ceil(switch.NaturalWidth(switch) or 160) + 4)
			local height = switch.Layout(switch, w) or 28
			switch.frame:ClearAllPoints()
			switch.frame:SetPoint("RIGHT", h, "TOPLEFT", right, middle)
			switch.frame:SetSize(w, height)
			right = right - w - 18
		end
	end

	local anySnooze = false
	for _, item in ipairs(header.snoozeItems) do
		if not UI.Hidden(item) and not asking then anySnooze = true end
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
		snooze:SetPoint("RIGHT", h, "TOPLEFT", right, middle)
		right = right - w - 18
	end
	return right
end

-- The name in the largest size it fits at beside the controls, whatever the language.
local NAME_LEAST = 24

-- Sets how tall the head is (UI.HEADER). Painted before the page, and again after it where the
-- tabs of the page changed with it (UI.TabsStale).
function UI.PaintHeader()
	local W = ns.WindowWidgets
	local T = W.Theme
	local m = UI.Measures()
	local right = PlaceControls(m)
	local title, line = header.title, header.line
	local words, under = UI.PageHeading()
	W.TextColour(title, under and T.onClothSoft or T.onCloth)
	local face = T.display
	title:SetFont(face, m.title, "")
	-- A profile, or a player, may be named in letters the face has not.
	title.nameBase = nil
	W.SetName(title, words)
	local behind = PaintModuleSwitch()
	local size, room = m.title, right - m.x - behind - 16
	local wide = W.Measure(title)
	if wide > room then
		size = math.max(NAME_LEAST, math.floor(size * room / wide))
		title:SetFont((title:GetFont()), size, "")
		wide = W.Measure(title)
	end
	title:ClearAllPoints()
	-- By its middle, so a smaller name stands on the same line.
	title:SetPoint("LEFT", header.frame, "TOPLEFT", m.x, -(m.titleY + m.title / 2))
	header.module:ClearAllPoints()
	header.module:SetPoint("LEFT", header.frame, "TOPLEFT", m.x + math.ceil(wide) + 16, -(m.titleY + m.title / 2 + 2))

	-- A page that is well or not has a candle there, lit or not (the layout's `candle`).
	local candle = not UI.Searching() and UI.Layout().pages[UI.page].candle
	if candle and not header.candle then header.candle = W.Candle(header.frame) end
	if candle then
		header.candle:Lay(m.x + math.ceil(wide) + 30, m.titleY + m.title - 5, 9, 17, candle() == true, true)
	elseif header.candle then
		header.candle:SetShown(false)
	end

	line:SetFont(W.FontPath(), m.line, "")
	line.nameBase = nil
	-- What the launcher's line names is the bright part of it.
	W.SetName(line, (PageLine():gsub("|cffffd100", "|cfffff5e4")))
	local hero = UI.HeroUp()
	line:SetWidth(hero and UI.HeroLine(m) or UI.PageWidth())
	line:ClearAllPoints()
	line:SetPoint("TOPLEFT", header.frame, "TOPLEFT", m.x + 1, -(m.titleY + m.title + 7))
	-- One line, and the head deeper by what the words need more.
	-- On Home as much deeper as the lines after the second need: the scene has room for two.
	local tall = UI.TextHeight(line, m.line)
	if ns.WindowStage.Up() then
		-- The sample's cloth, as deep for any look tried on it.
		header.base = ns.WindowStage.Head(ns.WindowStage.HeadOver(line, UI.PageWidth(), m.line))
	elseif hero then
		header.base = UI.HeroHead(m, math.max(0, math.ceil(m.titleY + m.title + 7 + tall + 8 - m.hero.bar[2])))
	else
		header.base = m.head + (tall > m.line * 1.6 and math.ceil(math.max(m.line * 1.15, tall - m.line * 1.3)) or 0)
	end
	PaintTabs(m)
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
	-- At the top of the foot, over the page's own words there.
	s:SetHeight(1)
	local rule = UI.Solid(s, "BORDER", C.line)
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
	local s, m = strip, UI.Measures()
	local width = UI.PageWidth()
	s.frame:ClearAllPoints()
	s.frame:SetPoint("TOPLEFT", UI.footer.frame, "TOPLEFT", m.x, 0)
	s.frame:SetWidth(width)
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
			s.line1:SetText((line:gsub("|cffffd100", "|cfff4eadb")))
			local ink = g <= 0.5 and C.red or C.nav
			s.line1:SetTextColor(ink[1], ink[2], ink[3], 1)
			lineH = UI.TextHeight(s.line1)
			-- One row with Lock it, as the mock-up has it: a line shorter
			-- than the button sits level with its middle.
			local drop = side and math.max(0, math.floor((SIDE_H - lineH) / 2)) or 0
			s.line1:ClearAllPoints()
			s.line1:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, -(y + drop))
			s.line1:Show()
		else
			s.line1:Hide()
		end
		if side then
			side:SetSize(sideWidth, SIDE_H)
			side:ClearAllPoints()
			side:SetPoint("TOPRIGHT", s.frame, "TOPRIGHT", 0, -(y + math.max(0, (lineH - SIDE_H) / 2)))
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
		s.line2:SetPoint("TOPLEFT", s.frame, "TOPLEFT", 0, -y)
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
-- the foot: how many settings of this page were changed, its reset, what is new
---------------------------------------------------------------------------

local footer = {}
UI.footer = footer

-- Words that are pressed and stand on no plate; `c` their colour at rest.
local function Words(parent, text, c, press)
	local W = ns.WindowWidgets
	local b = CreateFrame("Button", nil, parent)
	b:RegisterForClicks("LeftButtonUp")
	b:SetHitRectInsets(-6, -6, -4, -4)
	b.colour = c
	b.label = W.Text(b, W.Theme.fonts.small, c)
	b.label:SetWordWrap(false)
	b.label:SetPoint("LEFT", b, "LEFT", 0, 0)
	function b:Say(words, colour)
		self.label:SetText(words)
		self.colour = colour or self.colour
		W.TextColour(self.label, self:IsEnabled() and self.colour or W.Theme.dim)
		self:SetSize(math.ceil(UI.TextWidth(self.label)) + 2, 24)
	end
	b:SetScript("OnClick", UI.Guarded(press))
	b:SetScript("OnEnter", function(self) if self:IsEnabled() then W.TextColour(self.label, W.Theme.onCloth) end end)
	b:SetScript("OnLeave", function(self) W.TextColour(self.label, self:IsEnabled() and self.colour or W.Theme.dim) end)
	b:Say(text)
	return b
end
UI.Words = Words

-- The newest release's number, as its notes give it.
local function Newest()
	local news = type(ns.WhatsNew) == "table" and ns.WhatsNew[1]
	return news and news.version or tostring(ns.BUILD or "")
end

function UI.BuildFooter(f)
	local W, layout = ns.WindowWidgets, UI.Layout().footer
	local T = W.Theme
	local foot = CreateFrame("Frame", nil, f)
	foot:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
	foot:SetFrameLevel(f:GetFrameLevel() + 8)
	foot:EnableMouse(true)
	UI.FootGround(foot)
	footer.frame = foot
	-- Pressed, the page shows its changed settings alone; pressed again, or Escape, all of it.
	footer.changed = W.Button(foot, "", UI.Guarded(function() UI.ShowChangedHere(UI.changedOnly ~= UI.page) end))
	W.ChipWash(footer.changed)
	footer.changed.ribbon = W.Picture(footer.changed, "ARTWORK", 1, "Ribbon")
	footer.changed.ribbon:SetSize(9, 18)
	footer.changed.ribbon:SetPoint("LEFT", footer.changed, "LEFT", 14, 0)
	footer.changed.labelX = 9
	footer.resetItem = UI.Item(layout.reset)
	local label = footer.resetItem and ns.WindowBind.Text(footer.resetItem, "name") or ""
	footer.reset = Words(foot, label, T.inkSoft, function()
		if footer.resetItem then ns.WindowBind.Run(footer.resetItem) end
	end)
	-- What the newest release brought, on Help; in gold on Home until it was opened once.
	footer.news = Words(foot, L["What is new in %s"]:format(Newest()), T.inkSoft, function()
		UI.State().newsSeen = Newest()
		UI.Reveal("general.newsHead1")
	end)
end

-- The reset's own hidden rule answers for the page in view (ns.OptionsTab),
-- and its tab's does not: Advanced is no page of the window.
function UI.PaintFooter()
	local m = UI.Measures()
	local W = ns.WindowWidgets
	local T = W.Theme
	footer.frame:SetSize(UI.WIDTH - m.rail, UI.FOOTER)
	local middle, x = m.foot / 2 + 1, m.x
	local count = UI.Searching() and 0 or UI.PageChanges()
	local changed = footer.changed
	changed:SetShown(count > 0)
	if count > 0 then
		changed.chosen = UI.changedOnly == UI.page
		local w = W.ButtonLabel(changed, changed.chosen and L["Show the whole page"] or count == 1 and L["Show the changed one"] or L["Show the %d changed"]:format(count)) + 16
		changed:SetWidth(w)
		changed.label:ClearAllPoints()
		changed.label:SetPoint("CENTER", changed, "CENTER", changed.labelX, 0)
		W.ButtonLook(changed)
		changed:ClearAllPoints()
		changed:SetPoint("LEFT", footer.frame, "BOTTOMLEFT", x, middle)
		x = x + w + 20
	end
	local item = footer.resetItem
	local shown = item ~= nil and not UI.OwnHidden(item) and not UI.Searching()
	-- While a new profile's questions wait the foot is only the strip's, where that has something
	-- to say.
	local asking = UI.Asking()
	footer.frame:SetShown(not asking or strip.height > 0)
	if asking then
		changed:Hide()
		footer.reset:Hide()
		footer.news:Hide()
		return
	end
	footer.reset:SetShown(shown)
	if shown then
		footer.reset:SetEnabled(not UI.Disabled(item))
		footer.reset:Say(ns.WindowBind.Text(item, "name") or "")
		footer.reset:ClearAllPoints()
		footer.reset:SetPoint("LEFT", footer.frame, "BOTTOMLEFT", x, middle)
		x = x + footer.reset:GetWidth() + 24
	end
	local news = footer.news
	local fresh = UI.page == "general" and UI.State().newsSeen ~= Newest()
	news:Say(L["What is new in %s"]:format(Newest()), fresh and T.gold or T.inkSoft)
	-- Where a long language leaves it no room it gives way: the notes are on Help.
	news:SetShown(x + news:GetWidth() + 40 <= UI.WIDTH - m.rail)
	news:ClearAllPoints()
	news:SetPoint("RIGHT", footer.frame, "BOTTOMRIGHT", -36, middle)
end
