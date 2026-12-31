-- Manners -- options window: the rail, everything one can go to, at the window's left. Under
-- the banner (WindowHall.lua) and the search box stand the sections (Layout.lua, `rail`), each
-- with its icon, its name and a live word that says how it is set; the pages of the open one
-- under it, the page in view in gold; and at the foot Profiles, Help and the simple view. A
-- section holds pages of the model, which know nothing of it: a press opens the section's page
-- last open. A section whose module is off has its icon grey and says Off; one with a page
-- that warns has a red dot, whose reason is in its tip; one with nothing for this character is
-- not there.

local _, ns = ...
local L = ns.L
local UI = ns.WindowUI
local C = UI.C

local rail = { buttons = {}, kids = {}, last = {} }
UI.rail = rail

local function Sections() return UI.Layout().rail or {} end

-- The section a page belongs to. A page no section names (a module's that came with
-- its folder) is one of the extras.
function UI.SectionOf(id)
	local last
	for _, sec in ipairs(Sections()) do
		for _, page in ipairs(sec.pages) do
			if page == id then return sec end
		end
		if sec.rest then last = sec end
	end
	return last
end

-- The pages of a section, in the order of the model's own groups for the rest.
function UI.SectionPages(sec)
	local out, seen = {}, {}
	for _, id in ipairs(sec.pages) do out[#out + 1], seen[id] = id, true end
	if sec.rest then
		for _, group in ipairs(UI.Layout().groups) do
			for _, id in ipairs(group) do
				if not seen[id] and UI.SectionOf(id) == sec then out[#out + 1], seen[id] = id, true end
			end
		end
	end
	return out
end

-- Those of them listed for this character.
function UI.SectionListed(sec)
	local out = {}
	for _, id in ipairs(UI.SectionPages(sec)) do
		local useless = id ~= UI.page and (UI.Layout().useless or {})[id]
		if UI.Layout().pages[id] and UI.PageListed(id) and not (useless and useless()) then out[#out + 1] = id end
	end
	return out
end

-- Whether a page is an optional module's and that module is off.
function UI.ModuleOff(id)
	local module = (UI.Layout().modules or {})[id]
	local item = module and UI.Item(module.switch)
	return item ~= nil and item ~= false and ns.WindowBind.Value(item) ~= true
end

-- Whether the section is one module's page and that module is off.
function UI.SectionOff(sec) return #sec.pages == 1 and UI.ModuleOff(sec.pages[1]) end

-- How a page is set now, for the word under its name (Layout.lua, `states`), or nil; and a
-- shorter one, where it has one.
function UI.PageState(id)
	local state = (UI.Layout().states or {})[id]
	local text, less
	if type(state) == "function" then
		text, less = state()
	elseif state then
		local item = UI.Item(state)
		-- A class with nothing for others has no pick to name; one buff alone is a pick, though
		-- its page draws no dropdown for it.
		if not item or ns.WindowBind.Hidden(item) and not ns.OptionsPage.HasClassBuffs() then return nil end
		local value = ns.WindowBind.Value(item)
		for _, choice in ipairs(ns.WindowBind.Values(item)) do
			if choice[1] == value then text = choice[2] end
		end
	end
	if type(text) ~= "string" or text == "" then return nil end
	-- What a choice adds in brackets is for its own page, where there is room.
	text = UI.Plain(text)
	local short = text:gsub("%s*%b()", ""):gsub("\239\188\136.-\239\188\137", "")
	return short ~= "" and short or text, less
end

-- Whether a module's page is there and does nothing yet: nothing of it was picked.
function UI.PageIdle(id)
	local idle = (UI.Layout().idle or {})[id]
	return idle ~= nil and idle() == true
end

-- Off a page the view just chosen leaves nothing of: to the first of its section that is
-- listed, else Home.
function UI.LeaveEmptyPage()
	if not UI.Shown() or UI.PageListed(UI.page) or (UI.Layout().modules or {})[UI.page] then return end
	local sec = UI.SectionOf(UI.page)
	for _, id in ipairs(sec and UI.SectionListed(sec) or {}) do
		if id ~= UI.page and UI.PageListed(id) then return UI.ShowPage(id) end
	end
	UI.ShowPage("general")
end

---------------------------------------------------------------------------
-- what warns
---------------------------------------------------------------------------

-- Whether a page has something to warn of: its red dot.
function UI.PageWarned(id)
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

-- What it warns of, in the words of the notes that say it on the page (Page.WarnAt).
function UI.Warnings(id)
	local out = {}
	local at = ns.OptionsPage.WarnAt
	if type(at) ~= "table" or not UI.PageWarned(id) then return out end
	for path, fn in pairs(at) do
		local w = UI.Where(path)
		if w and w.page == id then
			local ok, on = pcall(fn)
			if not ok then
				ns.Guard("options red dot " .. path, error, on, 0)
			elseif on then
				local text = w.e.item and ns.WindowBind.Text(w.e.item, "name")
				if type(text) == "string" and text ~= "" then out[#out + 1] = UI.Plain(text) end
			end
		end
	end
	table.sort(out)
	return out
end

-- A row's tip: a word cut short in the rail, whole, and what its red dot is about.
local function Tip(b, pages)
	local lines = {}
	if b.live and UI.TextWidth(b.sub) > b.sub:GetWidth() then lines[1] = b.live end
	for _, id in ipairs(pages) do
		for _, text in ipairs(UI.Warnings(id)) do lines[#lines + 1] = text end
	end
	if #lines == 0 then return end
	GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
	for _, text in ipairs(lines) do GameTooltip:AddLine(text, 1, 1, 1, true) end
	GameTooltip:Show()
end

---------------------------------------------------------------------------
-- the rows
---------------------------------------------------------------------------

-- The page a press opens: the section's last, while it is still listed.
local function Open(b)
	local listed = UI.SectionListed(b.sec)
	local id = listed[1]
	for _, page in ipairs(listed) do
		if page == rail.last[b.sec.key] then id = page end
	end
	if id then UI.ShowPage(id) end
end

-- What a section's row says under its name: how its first page is set, or Off.
local function LiveWord(sec, off)
	if off then return L["Off"] end
	if sec.foot then return nil end
	return UI.PageState(sec.pages[1])
end

local function Button(sec)
	local W = ns.WindowWidgets
	local b = CreateFrame("Button", nil, sec.foot and rail.frame or rail.inner)
	b.sec = sec
	b.hover = W.Solid(b, "BACKGROUND", nil, W.Theme.rowHover)
	b.hover:SetPoint("TOPLEFT", b, "TOPLEFT", 4, -4)
	b.hover:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -6, 4)
	b.hover:Hide()
	b.icon = b:CreateTexture(nil, "ARTWORK", nil, 1)
	b.icon:SetTexture(sec.icon)
	b.under = W.Framed(b.icon)
	b.name = UI.Text(b, GameFontHighlight, C.nav)
	b.name:SetWordWrap(false)
	b.sub = UI.Text(b, GameFontHighlightSmall, C.hint)
	b.sub:SetWordWrap(false)
	b.dot = UI.Dot(b, C.dot)
	b.dot:SetPoint("CENTER", b.icon, "TOPRIGHT", -1, -1)
	b:SetScript("OnClick", UI.Guarded(Open))
	b:SetScript("OnEnter", UI.Guarded(function(self)
		self.hover:SetShown(not self.on)
		Tip(self, UI.SectionListed(self.sec))
	end))
	b:SetScript("OnLeave", function(self)
		self.hover:Hide()
		GameTooltip:Hide()
	end)
	rail.buttons[sec.key] = b
	return b
end

-- A page of the open section, under it.
local function Kid(i)
	local b = rail.kids[i]
	if b then return b end
	b = CreateFrame("Button", nil, rail.inner)
	b.name = UI.Text(b, GameFontHighlightSmall, C.nav)
	b.name:SetWordWrap(true)
	b.sub = b.name
	b.off = UI.Text(b, GameFontHighlightSmall, C.hint)
	b.off:SetWordWrap(false)
	b.off:SetPoint("RIGHT", b, "RIGHT", 0, 0)
	b.off:SetText(L["Off"])
	b.dot = UI.Dot(b, C.dot)
	b.dot:SetPoint("RIGHT", b.name, "LEFT", -5, 0)
	b:SetScript("OnClick", UI.Guarded(function(self) UI.ShowPage(self.id) end))
	b:SetScript("OnEnter", UI.Guarded(function(self)
		local c = self.id == UI.page and C.gold or C.ink
		self.name:SetTextColor(c[1], c[2], c[3], 1)
		Tip(self, { self.id })
	end))
	b:SetScript("OnLeave", function(self)
		local c = self.id == UI.page and C.gold or C.nav
		self.name:SetTextColor(c[1], c[2], c[3], 1)
		GameTooltip:Hide()
	end)
	rail.kids[i] = b
	return b
end

-- The wheel over the rail, while it holds more than it shows.
local function Wheel(_, delta)
	if (rail.range or 0) <= 0 then return end
	rail.scrollY = math.max(0, math.min((rail.scrollY or 0) - (delta or 0) * 40, rail.range))
	UI.Refresh()
end

function UI.BuildRail(f)
	local W, layout = ns.WindowWidgets, UI.Layout()
	rail.frame = CreateFrame("Frame", nil, f)
	rail.frame:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
	UI.Drags(rail.frame)
	UI.BuildSearch(rail.frame)
	-- The sections stand in a frame that cuts what the window is too low for.
	rail.inner = CreateFrame("Frame", nil, rail.frame)
	if rail.inner.SetClipsChildren then rail.inner:SetClipsChildren(true) end
	rail.inner:EnableMouseWheel(true)
	rail.inner:SetScript("OnMouseWheel", UI.Guarded(Wheel))
	rail.ribbon = UI.Ribbon(rail.inner)
	rail.last = {}
	for _, sec in ipairs(Sections()) do Button(sec) end
	-- The simple view, the last thing of all.
	rail.line = W.Solid(rail.frame, "ARTWORK", nil, W.Theme.rule)
	rail.line:SetHeight(1)
	rail.viewItem = UI.Item((layout.menu or {}).simple)
	if rail.viewItem then
		rail.view = W.Build("toggle", rail.frame, rail.viewItem)
		rail.view.compact = true
	end
end

---------------------------------------------------------------------------
-- laid out
---------------------------------------------------------------------------

-- The least and the most from one row to the next; and the least once the live words are gone.
local PITCH_LEAST, PITCH_MOST = 48, 81
local PITCH_BARE = 42
-- The room under the pages of the open section, before the next.
local KIDS_FOOT = 6

local function Kids(sec)
	local listed = sec.foot and {} or UI.SectionListed(sec)
	return #listed > 1 and listed or {}
end

-- The room a page's name has under its section, and how high its row is there: a name too
-- long for one line, in another language, has a second.
local function KidRoom(id, m)
	local room = m.rail - (23 + m.icon + 13) - 6
	if UI.ModuleOff(id) then room = room - math.ceil(UI.Measure(L["Off"], GameFontHighlightSmall)) - 6 end
	local page = UI.Layout().pages[id]
	local two = UI.Measure(page and page.title or id, GameFontHighlightSmall) > room
	return room, two and m.kid + 18 or m.kid
end

-- Where everything of the rail stands at this size: one answer for every page, counted for the
-- section with the most under it, so nothing moves from page to page.
local function Measured(m)
	local rows, most, foot = 0, 0, 0
	for _, sec in ipairs(Sections()) do
		if #UI.SectionListed(sec) > 0 then
			if sec.foot then foot = foot + 1 else rows = rows + 1 end
			local high = 0
			for _, id in ipairs(Kids(sec)) do
				local _, h = KidRoom(id, m)
				high = high + h
			end
			most = math.max(most, high)
		end
	end
	local view = rail.view and not UI.Hidden(rail.viewItem) and m.view + 4 or 6
	local room = UI.HEIGHT - m.nav - view - foot * m.footRow
	local kids = most > 0 and most + KIDS_FOOT or 0
	local pitch = math.floor((room - kids) / math.max(1, rows))
	local worded = pitch >= PITCH_LEAST
	pitch = math.max(PITCH_BARE, math.min(PITCH_MOST, pitch))
	return { pitch = pitch, worded = worded, room = room, view = view, all = rows * pitch + kids }
end

local function PaintSection(b, sec, m, at, open)
	local pages = UI.SectionListed(sec)
	local off, on = UI.SectionOff(sec), sec == open
	local size = sec.foot and m.footIcon or m.icon
	b.on = on
	b:SetSize(m.rail, sec.foot and m.footRow or at.pitch)
	b.icon:SetSize(size, size)
	b.icon:ClearAllPoints()
	b.icon:SetPoint("LEFT", b, "LEFT", 23 + (m.icon - size) / 2, 0)
	b.icon:SetDesaturated(off)
	b.icon:SetAlpha(off and 0.45 or 1)
	local live, less
	if at.worded and not at.asking then live, less = LiveWord(sec, off) end
	-- The rest of the window waits while a new profile's questions have Home; it still works, so
	-- its names can still be read.
	local waits = at.asking and not on
	b.name:SetAlpha(waits and 0.60 or 1)
	b.under:SetAlpha(waits and 0.42 or 1)
	if waits then b.icon:SetAlpha(0.42) end
	local left = 23 + m.icon + 13
	b.live = live
	b.name:SetText(sec.title)
	local c = on and C.onCloth or (off and C.hint or C.nav)
	b.name:SetTextColor(c[1], c[2], c[3], 1)
	b.name:SetWidth(m.rail - left - 16)
	b.name:ClearAllPoints()
	b.sub:SetShown(live ~= nil)
	if live then
		ns.WindowWidgets.SetName(b.sub, live)
		c = on and C.onClothSoft or C.hint
		b.sub:SetTextColor(c[1], c[2], c[3], 1)
		local room = m.rail - left - 21
		-- A word is never cut: the shorter one, or a size down, or none, and the tip has it whole.
		if UI.TextWidth(b.sub) > room and less then ns.WindowWidgets.SetName(b.sub, less) end
		b.sub:SetFont((b.sub:GetFont()), UI.TextWidth(b.sub) > room and 15.5 or 16, "")
		b.sub:SetWidth(room)
		b.sub:SetShown(UI.TextWidth(b.sub) <= room)
		b.sub:ClearAllPoints()
		b.sub:SetPoint("TOPLEFT", b, "LEFT", left, -2)
	end
	if b.sub:IsShown() then
		b.name:SetPoint("BOTTOMLEFT", b, "LEFT", left, 1)
	else
		b.name:SetPoint("LEFT", b, "LEFT", left, 0)
	end
	local warned = false
	for _, id in ipairs(pages) do warned = warned or UI.PageWarned(id) end
	b.dot:SetShown(warned)
end

local function PaintKid(b, id, m, y)
	local page = UI.Layout().pages[id]
	local left = 23 + m.icon + 13
	local room, height = KidRoom(id, m)
	b.id = id
	b:SetSize(m.rail - left - 6, height)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", rail.inner, "TOPLEFT", left, -y)
	b.off:SetShown(UI.ModuleOff(id))
	b.name:ClearAllPoints()
	b.name:SetPoint("LEFT", b, "LEFT", 0, 0)
	b.name:SetWidth(room)
	b.name:SetText(page.title or id)
	local c = id == UI.page and C.gold or C.nav
	b.name:SetTextColor(c[1], c[2], c[3], 1)
	b.dot:SetShown(UI.PageWarned(id))
	b:Show()
	return height
end

-- The open section's ribbon, under its words.
local function PlaceRibbon(b, m)
	local r = rail.ribbon
	local under = b:GetParent()
	r:SetParent(under)
	r:SetFrameLevel(under:GetFrameLevel())
	r:ClearAllPoints()
	r:SetPoint("LEFT", b, "LEFT", 0, 0)
	r:Lay(m.rail - 5, b:GetHeight() - (b.sec.foot and 1 or b:GetHeight() < 60 and 0 or 9))
	r:Show()
end

local function PlaceView(m, view)
	local row, item = rail.view, rail.viewItem
	local shown = row ~= nil and not UI.Hidden(item)
	rail.line:SetShown(shown)
	if row then row.frame:SetShown(shown) end
	if not shown then return end
	row.Refresh(row)
	local w = m.rail - 23 - 16
	local h = row.Layout(row, w) or 28
	row.frame:ClearAllPoints()
	row.frame:SetPoint("BOTTOMLEFT", rail.frame, "BOTTOMLEFT", 23, 3 + (m.view - h) / 2)
	rail.line:ClearAllPoints()
	rail.line:SetPoint("BOTTOMLEFT", rail.frame, "BOTTOMLEFT", 23, view - 1)
	rail.line:SetWidth(w)
end

-- Which pages are there at all for this character, for the window to know when the one in view
-- is gone.
local function ListPages(layout)
	UI.visiblePages = {}
	for _, group in ipairs(layout.groups) do
		for _, id in ipairs(group) do
			UI.visiblePages[id] = layout.pages[id] and UI.PageListed(id) and true or nil
		end
	end
end

function UI.PaintRail()
	local m = UI.Measures()
	ListPages(UI.Layout())
	local open = UI.SectionOf(UI.page)
	if open then rail.last[open.key] = UI.page end
	-- What was found, or changed, is no page of the rail: no ribbon then.
	if UI.Searching() then open = nil end
	rail.frame:SetSize(m.rail, UI.HEIGHT)
	UI.PlaceSearch(rail.frame, 14, m.rail - 28, m.search, m.searchH)
	local at = Measured(m)
	at.asking = UI.Asking()
	rail.pitch = at.pitch
	rail.inner:ClearAllPoints()
	rail.inner:SetPoint("TOPLEFT", rail.frame, "TOPLEFT", 0, -m.nav)
	rail.inner:SetSize(m.rail, at.room)
	rail.range = math.max(0, at.all - at.room)
	rail.scrollY = math.max(0, math.min(rail.scrollY or 0, rail.range))
	local y, foot, kids = -rail.scrollY, 0, 0
	for _, sec in ipairs(Sections()) do if sec.foot and #UI.SectionListed(sec) > 0 then foot = foot + 1 end end
	rail.ribbon:Hide()
	for _, sec in ipairs(Sections()) do
		local b = rail.buttons[sec.key]
		b:SetShown(#UI.SectionListed(sec) > 0)
		if b:IsShown() then
			PaintSection(b, sec, m, at, open)
			b:ClearAllPoints()
			if sec.foot then
				-- From the bottom up, in the order they are named.
				foot = foot - 1
				b:SetPoint("BOTTOMLEFT", rail.frame, "BOTTOMLEFT", 0, at.view + foot * m.footRow)
			else
				b:SetPoint("TOPLEFT", rail.inner, "TOPLEFT", 0, -y)
				y = y + at.pitch
			end
			if b.on then
				PlaceRibbon(b, m)
				for _, id in ipairs(Kids(sec)) do
					kids = kids + 1
					y = y + PaintKid(Kid(kids), id, m, y)
				end
				if kids > 0 then y = y + KIDS_FOOT end
			end
		end
	end
	for i = kids + 1, #rail.kids do rail.kids[i]:Hide() end
	PlaceView(m, at.view)
	if rail.view then rail.view.frame:SetAlpha(at.asking and 0.60 or 1) end
end
