-- Manners -- options window: the rail, the column of big icons at the window's left.
--
-- One icon a section (Layout.lua, `rail`): Home, Buffing, Myself, Prompt, Fight and
-- Extras from the top, Help at the foot. A section holds pages of the model, which know
-- nothing of it: a press opens the section's page last open, and beside the rail the
-- short list (WindowChrome.lua, LaySidebar) names what else is in it. A section whose
-- module is off has its icon grey and says so; one with a page that warns has the red
-- dot; one with nothing for this character is not there.

local _, ns = ...
local L = ns.L
local UI = ns.WindowUI
local C = UI.C

local rail = { buttons = {} }
UI.rail = rail

-- An icon's square, the row it stands in, and the room over the first.
local ICON, ROW, TOP = 38, 66, 10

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

-- Whether the short list has anything to list: a section of one page without
-- sub-divisions (Home) has none, and the page takes its room; so does a part of a page
-- drawn over the whole width (UI.WholePart).
function UI.ListShown()
	local sec = UI.SectionOf(UI.page)
	if not sec then return true end
	if UI.WholePart(UI.page) then return false end
	return #UI.SectionListed(sec) > 1 or (UI.Layout().modules or {})[UI.page] ~= nil or #UI.SubsShown(UI.page) > 0
end

-- How a page is set now, for the line under its name (Layout.lua, `states`), or nil.
function UI.PageState(id)
	local state = (UI.Layout().states or {})[id]
	local text
	if type(state) == "function" then
		text = state()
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
	return short ~= "" and short or text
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

-- The page a press opens: the section's last, while it is still listed.
local function Open(b)
	local listed = UI.SectionListed(b.sec)
	local id = listed[1]
	for _, page in ipairs(listed) do
		if page == rail.last[b.sec.key] then id = page end
	end
	if id then UI.ShowPage(id) end
end

local function Button(sec)
	local b = CreateFrame("Button", nil, rail.frame)
	b.sec = sec
	b:SetSize(UI.RAIL - 12, ROW - 4)
	b.wash = UI.Solid(b, "BACKGROUND", { C.gold[1], C.gold[2], C.gold[3], 0.20 })
	b.wash:SetAllPoints()
	b.hover = UI.Solid(b, "BACKGROUND", C.hover)
	b.hover:SetAllPoints()
	b.hover:Hide()
	b.bar = UI.Solid(b, "ARTWORK", C.gold)
	b.bar:SetPoint("TOPLEFT")
	b.bar:SetPoint("BOTTOMLEFT")
	b.bar:SetWidth(3)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(ICON, ICON)
	b.icon:SetPoint("TOP", b, "TOP", 0, -5)
	b.icon:SetTexture(sec.icon)
	b.name = UI.Text(b, GameFontDisableSmall, C.nav)
	b.name:SetJustifyH("CENTER")
	b.name:SetWordWrap(false)
	b.name:SetPoint("TOP", b.icon, "BOTTOM", 0, -3)
	b.name:SetWidth(UI.RAIL - 12)
	b.dot = UI.Dot(b, C.dot)
	b.dot:SetPoint("CENTER", b.icon, "TOPRIGHT", 0, 0)
	b:SetScript("OnClick", UI.Guarded(Open))
	b:SetScript("OnEnter", function(self) self.hover:Show() end)
	b:SetScript("OnLeave", function(self) self.hover:Hide() end)
	rail.buttons[sec.key] = b
	return b
end

function UI.BuildRail(f)
	rail.frame = CreateFrame("Frame", nil, f)
	rail.frame:SetWidth(UI.RAIL)
	rail.last = {}
	UI.Solid(rail.frame, "BACKGROUND", C.rail):SetAllPoints()
	for _, sec in ipairs(Sections()) do Button(sec) end
end

function UI.PaintRail()
	local open = UI.SectionOf(UI.page)
	if open then rail.last[open.key] = UI.page end
	local y, foot, all = TOP, 0, 0
	for _, sec in ipairs(Sections()) do if #UI.SectionListed(sec) > 0 then all = all + 1 end end
	-- Closer together in the smallest window.
	local step = math.min(ROW, math.floor((UI.HEIGHT - UI.HEADER - UI.FOOTER - TOP - 8) / math.max(1, all)))
	-- The foot's from the bottom up, in the order they are named.
	for _, sec in ipairs(Sections()) do if sec.foot and #UI.SectionListed(sec) > 0 then foot = foot + 1 end end
	for _, sec in ipairs(Sections()) do
		local b = rail.buttons[sec.key]
		local pages = UI.SectionListed(sec)
		b:SetShown(#pages > 0)
		if #pages > 0 then
			local off, on = UI.SectionOff(sec), sec == open
			b.wash:SetShown(on)
			b.bar:SetShown(on)
			b.icon:SetDesaturated(off)
			b.icon:SetAlpha(off and 0.45 or 1)
			b.name:SetText(off and L["%s: off"]:format(sec.title) or sec.title)
			local c = on and C.ink or (off and C.hint or C.nav)
			b.name:SetTextColor(c[1], c[2], c[3], 1)
			local warned = false
			for _, id in ipairs(pages) do warned = warned or UI.PageWarned(id) end
			b.dot:SetShown(warned)
			b:ClearAllPoints()
			if sec.foot then
				foot = foot - 1
				b:SetPoint("BOTTOM", rail.frame, "BOTTOM", 0, 8 + foot * step)
			else
				b:SetPoint("TOP", rail.frame, "TOP", 0, -y)
				y = y + step
			end
		end
	end
end
