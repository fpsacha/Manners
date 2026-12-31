-- Manners -- options window: the search box under the banner and its
-- results, which take the page. Matching and ranking are
-- ns.WindowSearch's (Search.lua); this file asks the model what is on screen
-- now, shows what was found and jumps to it.

local _, ns = ...
local UI = ns.WindowUI
local C = UI.C
local L = ns.L

local DELAY = 0.15
-- How high a result is: its name, and under it the way there.
local RESULT_H = 54
-- From the page's top to the first, and what stays under the last for the buttons that turn the
-- page. As many stand at once as the window has room for, between these two.
local TOP, UNDER, FEWEST, MOST = 18, 62, 8, 18

-- `at`: the result Enter takes, moved by the arrow keys and by the pointer.
local search = { token = 0, found = {}, buttons = {}, at = 1, rows = FEWEST }
UI.search = search

-- Every placed control shown now, with its name, tooltip and choices read
-- with its own info table at this moment. Notes are not searched: their
-- sentences are not settings, and some are dear to compute.
local function Ask(fn, ...)
	local ok, value = pcall(fn, ...)
	if ok then return value end
	return nil
end

-- The layout's other words for a control (`keywords`): a string, or a
-- function asked now.
local function Keywords(path)
	local words = (UI.Layout().keywords or {})[path]
	if type(words) == "function" then words = Ask(words) end
	return type(words) == "string" and words or nil
end

-- A control hidden until a switch is on (the layout's `parents`: Line set
-- under Say a line) is found too, while that switch is shown: choosing it
-- opens the switch, and the result says to turn it on first. Only while
-- that is true: the switch is off, and turning it on would show the control.
-- One hidden with its switch on is hidden for another reason, and one the
-- layout's `parentsIf` answers no for (a courtesy another class has) would
-- stay hidden whatever the switch says; neither is found.
local function Parent(item)
	local layout = UI.Layout()
	local path = (layout.parents or {})[item.path]
	local parent = path and UI.Item(path)
	if not parent or UI.Hidden(parent) then return nil end
	if Ask(ns.WindowBind.Value, parent) == true then return nil end
	local reach = (layout.parentsIf or {})[item.path]
	if type(reach) == "function" and not Ask(reach) then return nil end
	return parent
end

-- The old names of a page, as one string of search words (Layout.lua,
-- pageNames): Who to buff still finds People.
local function Aliases(id)
	local names = (UI.Layout().pageNames or {})[id]
	return names and table.concat(names, " ") or nil
end

local function Add(out, item, sec, id, title)
	local B = ns.WindowBind
	local ref, first = { path = item.path, page = id }, nil
	if UI.Hidden(item) then
		local parent = Parent(item)
		if not parent then return end
		first = Ask(B.Text, parent, "name")
		ref = { path = parent.path, page = id, via = item.path }
	else
		-- Shown by its own rule and not drawn: indented under a switch that is
		-- off (WindowPage.lua, UnderOff). Found the same way.
		local switch = Ask(UI.SwitchFor, item.path)
		if switch then
			first = Ask(B.Text, switch, "name")
			ref = { path = switch.path, page = id, via = item.path }
		end
	end
	local choices = {}
	local t = item.def.type
	if t == "select" or t == "multiselect" then
		for _, pair in ipairs(Ask(B.Values, item) or {}) do
			if type(pair[2]) == "string" then choices[#choices + 1] = pair[2] end
		end
	end
	out[#out + 1] = {
		label = Ask(B.Text, item, "name") or "", desc = Ask(B.Text, item, "desc"), choices = choices,
		keywords = Keywords(item.path), first = first,
		section = UI.SectionText(sec), page = title, aliases = Aliases(id), ref = ref,
		-- The other page the same setting stands on.
		also = (UI.Layout().twins or {})[item.path],
		-- What the simple view leaves out is found after what it shows.
		far = UI.OffShortList(item.path) == true,
	}
end

-- What stands round the page and no page holds: the buttons at the top of the
-- window, the simple view's switch in the rail, the foot's reset, and Help's
-- links. Found first, so "snooze" lands on the header's Snooze before the page's
-- own lengths.
local function HeaderEntries(out)
	local B, head = ns.WindowBind, UI.header
	if not head then return end
	local top = L["Top of this window"]
	local function Put(label, desc, keywords, key, place)
		out[#out + 1] = {
			label = label or "", desc = desc, choices = {}, keywords = keywords,
			section = "", page = place or top, ref = { header = key },
		}
	end
	local item
	item = head.enabledItem
	if item and not UI.Hidden(item) then
		Put(Ask(B.Text, item, "name"), Ask(B.Text, item, "desc"), L["on off disable turn off stop"], "enabled")
	end
	local shown = false
	for _, snooze in ipairs(head.snoozeItems or {}) do
		if not UI.Hidden(snooze) then shown = true end
	end
	if shown then
		local tip = head.snoozeTip
		Put(head.snoozeLabel or L["Snooze"], tip and Ask(B.Text, tip, "name"),
			L["snooze pause break hide for a while longer later mute"], "snooze")
	end
	item = UI.rail.viewItem
	if item and not UI.Hidden(item) then Put(Ask(B.Text, item, "name"), Ask(B.Text, item, "desc"), nil, "simple") end
	local foot, below = UI.footer, L["Bottom of this window"]
	item = foot.resetItem
	if item and not UI.OwnHidden(item) then
		Put(Ask(B.Text, item, "name"), nil, L["reset default defaults restore"], "reset", below)
	end
	Put(L["Manners links"], nil, L["discord curseforge github link"], "links", UI.Layout().pages.diagnostics.title)
end

-- The buttons of an order list, which the window draws as arrows on each of its
-- lines (WidgetsOrder.lua; the fight cards' own over their row): no button of that name is on the page a result
-- would open.
local DRAWN_AS_ARROWS = {
	["who.orderUp"] = true, ["who.orderDown"] = true, ["who.askOrderUp"] = true, ["who.askOrderDown"] = true,
	["appearance.combatActionOrderLeft"] = true, ["appearance.combatActionOrderRight"] = true,
}

-- `withoutHeader`: the buttons at the top of the window left out, for the
-- list of what was changed (UI.ShowChanged), which holds settings only.
local function Entries(withoutHeader)
	local layout, out = UI.Layout(), {}
	if not withoutHeader then HeaderEntries(out) end
	for _, group in ipairs(layout.groups) do
		for _, id in ipairs(group) do
			local page = layout.pages[id]
			if page and UI.PageVisible(id) then
				for _, sec in ipairs(UI.Model(id).sections) do
					-- (A new profile's questions are found while they are asked.)
					for _, e in ipairs(sec.def.asks and not sec.def.shows() and {} or sec.entries) do
						if e.layout.again or e.layout.twin then
							-- Found on the pages they are of.
						elseif e.subs then
							for _, sub in ipairs(e.subs) do
								if sub.def.type ~= "description" and not DRAWN_AS_ARROWS[sub.path] then
									Add(out, sub, sec, id, page.title)
								end
							end
						elseif e.isControl then
							Add(out, e.item, sec, id, page.title)
						end
					end
				end
			end
		end
	end
	return out
end
UI.SearchEntries = Entries

---------------------------------------------------------------------------
-- the box
---------------------------------------------------------------------------

local function Bad(on)
	ns.WindowWidgets.FieldLook(search.look, on and "bad" or search.box:HasFocus() and "focus" or nil)
	search.bad = on and true or false
end

-- Whether what was found, or the list of what was changed, has the page.
function UI.Searching() return search.results ~= nil and search.results:IsShown() == true end

-- The head says what has the page, and the foot is the page's own.
local function Swap(shown)
	if not search.results or search.results:IsShown() == shown then return end
	search.results:SetShown(shown)
	UI.view.scroll:SetShown(not shown)
	if UI.built and not UI.painting and UI.frame:IsShown() then UI.Refresh() end
end

function UI.CloseResults()
	search.found = {}
	search.changed = nil
	Swap(false)
end

-- Leaving search drops any search still waiting for typing to settle.
-- The words stay, even when a result was clicked just after a keystroke.
function UI.LeaveSearch()
	search.token = search.token + 1
	search.pending = false
	UI.CloseResults()
	if search.box then search.box:ClearFocus() end
end

-- Opens the page, its fold (kept open), scrolls to the row and flashes it.
function UI.Choose(ref)
	UI.LeaveSearch()
	-- The links are on Help, beside who makes Manners.
	if ref.header == "links" then ref = { path = "diagnostics.aboutNote" } end
	if ref.header then
		UI.FlashHeader(ref.header)
		return nil
	end
	-- A setting found behind its switch (`via`) and not on the short list:
	-- the full view first, or turning the switch on would show nothing.
	if ref.via and UI.OffShortList(ref.via) then ns.SetMenuView("full") end
	local e = UI.Reveal(ref.path)
	local row = e and e.row
	if row and row.Flash then row.Flash(row, ref.path) end
	return e
end

-- One result's label and where it is, on its button.
local function FillResult(b, hit)
	b.ref = hit.ref
	b.label:SetText(UI.Plain(hit.label))
	-- A named spell's own, else the sign its page has in the rail.
	local rail = UI.SectionOf(hit.ref.page or "general")
	local icon = ns.WindowWidgets.SpellIcon(UI.Plain(hit.label)) or rail and rail.icon or nil
	if type(icon) == "function" then icon = Ask(icon) end
	local x = icon and 48 or 0
	b.icon:SetShown(icon ~= nil)
	if icon then b.icon:SetTexture(icon) end
	b.ribbon:SetShown(search.changed ~= nil)
	b.label:ClearAllPoints()
	b.label:SetPoint("TOPLEFT", b, "TOPLEFT", x, -8)
	b.label:SetWidth(b:GetWidth() - 8 - x)
	b.where:SetWidth(b:GetWidth() - 8 - x)
	local section = hit.section ~= "" and hit.section or nil
	-- The page by the word it has in the rail.
	local page = hit.ref.page and rail and #UI.SectionPages(rail) == 1 and rail.title or hit.page
	local where = UI.Plain(page or "") .. (section and (" > " .. UI.Plain(section)) or "")
	if hit.also then where = L["%s, and %s"]:format(where, UI.Layout().pages[hit.also].title) end
	-- Hidden behind a switch: the result opens that switch, and says so in place
	-- of the way there, which the click takes for you.
	if hit.first then where = L["Turn on %s first"]:format(UI.Plain(hit.first)) end
	b.where:SetText(where)
end

local function Cursor()
	if type(GetCursorPosition) == "function" then return GetCursorPosition() end
end

-- The result at `i` is the one Enter takes: washed, with a small arrow at its end.
local function PointAt(i)
	search.at = i
	search.x, search.y = Cursor()
	for n, b in ipairs(search.buttons) do
		b.mark:SetShown(n == i)
		b.hover:SetShown(n == i)
	end
end

-- The pointer on a result marks it, once it has moved since the mark last did:
-- a list that opens under a resting pointer leaves Enter its first result.
local function PointerOn(b)
	local x, y = Cursor()
	if x ~= search.x or y ~= search.y then PointAt(b.number) end
end

local function PointerOff(b) b:SetScript("OnUpdate", nil) end

-- The same rows serve search and What I changed. Moving the view
-- reuses the ranked list rather than reading every setting again.
local function Matches()
	return search.changed and search.changed.list or search.found
end

local function ShowPage(index)
	local list, panel = Matches(), search.results
	local total = #list
	UI.PlaceResults()
	local rows = search.rows
	local first = math.floor((index - 1) / rows) * rows + 1
	local count = math.min(rows, total - first + 1)
	search.first = first
	for i, b in ipairs(search.buttons) do
		local hit = i <= rows and list[first + i - 1]
		if hit then
			FillResult(b, hit)
			b:Show()
		else
			b.ref = nil
			b:Hide()
		end
	end
	local paged = total > rows
	local left = total - first - count + 1
	search.previous:SetShown(first > 1)
	search.changedMore:SetShown(left > 0)
	search.moreLine:SetShown(paged)
	if paged then
		search.moreLine:SetText(("%d - %d  /  %d"):format(first, first + count - 1, total))
		local nextPage = search.changedMore
		nextPage.label:SetText(search.changed and L["%d more"]:format(left) or L["Next"])
		nextPage:SetWidth(math.max(110, math.ceil(ns.WindowWidgets.Measure(nextPage.label)) + 28))
		search.previous:ClearAllPoints()
		search.previous:SetPoint("TOPLEFT", panel, "TOPLEFT", search.x0, -(search.y0 + rows * RESULT_H + 12))
		nextPage:ClearAllPoints()
		nextPage:SetPoint("TOPRIGHT", panel, "TOPLEFT", search.x0 + search.width, -(search.y0 + rows * RESULT_H + 12))
	end
	if total == 0 then
		search.empty:Lay(search.width, 220, search.changed and L["Nothing changed from the defaults."] or search.none)
	else
		search.empty:Hide()
		PointAt(index - first + 1)
	end
	Bad(total == 0 and not search.changed)
	Swap(true)
	UI.header.line:SetText(UI.SearchLine())
end

-- What the head says under the name: the words looked for and how much they found, or how much
-- was changed.
function UI.SearchLine()
	local total = #Matches()
	local count = total == 1 and L["1 setting"] or L["%d settings"]:format(total)
	if search.changed then return total > 0 and count or "" end
	return L["%s: %s"]:format("|cfffff5e4" .. UI.Plain(search.box:GetText() or "") .. "|r", count)
end

local function TurnPage(by)
	if search.pending then UI.RunSearch() return end
	local first = search.first + by * search.rows
	if first >= 1 and first <= #Matches() then ShowPage(first) end
end

-- Remember the actual setting, even when it is reached through another
-- switch. When the box regains focus the results may be in a different order.
local function Destination(ref)
	return ref.via or ref.path or ref.header
end

local function ChooseResult(b)
	if b and b:IsShown() and b.ref then
		if not search.changed and not search.pending then search.resume = Destination(b.ref) end
		UI.Choose(b.ref)
	end
end

function UI.RunSearch()
	local box = search.box
	local text = box and box:GetText() or ""
	search.pending = false
	if text:gsub("[ \t\r\n]", "") == "" then
		UI.CloseResults()
		Bad(false)
		return
	end
	local entries = Entries()
	local found = ns.WindowSearch.Find(text, entries, #entries) or {}
	search.found = found
	search.changed = nil
	local index = 1
	if search.resume then
		for i, hit in ipairs(found) do
			if Destination(hit.ref) == search.resume then index = i break end
		end
		search.resume = nil
	end
	ShowPage(index)
end

-- Every setting shown now that is not at its default, in the page order the window has: what
-- the foot counts on each page (UI.CountsChanged), of all of them.
function UI.AllChanged()
	local list = {}
	for _, hit in ipairs(Entries(true)) do
		-- The control's own path, whichever switch the result opens.
		local own = hit.ref.via or hit.ref.path
		local item = own and UI.Item(own)
		if item and UI.CountsChanged(own, item) then list[#list + 1] = hit end
	end
	return list
end

-- What I changed: those, in the results' place. Built on the click.
function UI.ShowChanged()
	search.token = search.token + 1
	search.pending = false
	search.found = {}
	search.changed = { list = UI.AllChanged() }
	search.resume = nil
	ShowPage(1)
	return search.changed.list
end

-- 0.15 s after typing stops.
local function Typed()
	local box = search.box
	search.resume = nil
	search.placeholder:SetShown((box:GetText() or "") == "" and not box:HasFocus())
	search.token = search.token + 1
	search.pending = true
	local token = search.token
	C_Timer.After(DELAY, function()
		if token == search.token and search.pending then ns.Guard("options search", UI.RunSearch) end
	end)
end

-- Enter takes the result pointed at, the first until the arrow keys or the
-- pointer moved it, searching first if typing has not settled.
local function Entered()
	if search.pending then UI.RunSearch() end
	if not search.results:IsShown() then return end
	local b = search.buttons[search.at]
	ChooseResult(b)
end

-- The up and down arrows walk the list, and stop at its ends.
local function Walked(_, key)
	if key ~= "UP" and key ~= "DOWN" then return end
	if search.pending then UI.RunSearch() end
	if not search.results:IsShown() then return end
	local index = search.first + search.at - 1 + (key == "UP" and -1 or 1)
	if index < 1 or index > #Matches() then return end
	if index < search.first or index >= search.first + search.rows then
		ShowPage(index)
	else
		PointAt(index - search.first + 1)
	end
end

-- The cursor back in the box: what stands in it is chosen, so the next words
-- take its place, and the list it found is there again.
local function Focused(box)
	search.placeholder:Hide()
	search.chip:Hide()
	ns.WindowWidgets.FieldLook(search.look, search.bad and "bad" or "focus")
	box:HighlightText()
	if (box:GetText() or ""):find("[^ \t\r\n]") then UI.RunSearch() end
end

function UI.ClearSearch()
	local box = search.box
	search.token = search.token + 1
	search.pending = false
	ns.WindowSearch.Forget()
	box:SetText("")
	box:ClearFocus()
	search.placeholder:Show()
	UI.CloseResults()
	Bad(false)
end

local function ResultButton(panel, i)
	local W = ns.WindowWidgets
	local b = CreateFrame("Button", nil, panel)
	b:SetHeight(RESULT_H)
	b.hover = W.Solid(b, "BACKGROUND", nil, W.Theme.rowHover)
	b.hover:SetAllPoints()
	b.hover:Hide()
	b.rule = W.Solid(b, "BORDER", nil, W.Theme.rule)
	b.rule:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
	b.rule:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
	b.rule:SetHeight(1)
	-- What Enter takes (PointAt).
	b.mark = W.Glyph(b, "arrow", 16)
	b.mark:SetPoint("RIGHT", b, "RIGHT", -8, 0)
	b.mark:Hide()
	-- The game's icon of a named spell, in front of its result.
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(36, 36)
	b.icon:SetPoint("LEFT", b, "LEFT", 0, 0)
	W.Framed(b.icon)
	b.icon:Hide()
	-- A changed one has the ribbon it has on its page.
	b.ribbon = W.Picture(b, "ARTWORK", 1, "Ribbon")
	b.ribbon:SetSize(9, 18)
	b.ribbon:SetPoint("LEFT", b, "LEFT", -15, 0)
	b.label = UI.Text(b, GameFontHighlight, C.ink)
	b.label:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -8)
	b.label:SetWordWrap(false)
	b.where = UI.Text(b, GameFontDisableSmall, C.hint)
	b.where:SetPoint("TOPLEFT", b.label, "BOTTOMLEFT", 0, -2)
	b.where:SetWordWrap(false)
	b:SetScript("OnClick", UI.Guarded(ChooseResult))
	-- One mark for the keys and the pointer: whichever moved it last.
	b.number = i
	b:SetScript("OnEnter", function(self) self:SetScript("OnUpdate", PointerOn) end)
	b:SetScript("OnLeave", PointerOff)
	b:SetScript("OnHide", PointerOff)
	b:Hide()
	return b
end

-- Over the page's own area, on its ground.
function UI.BuildResults(f)
	local panel = CreateFrame("Frame", nil, f)
	panel:SetAllPoints(UI.view.scroll)
	panel:EnableMouse(true)
	local W = ns.WindowWidgets
	-- Nothing found, or nothing changed: over the page's width, from its left edge.
	local nothing = CreateFrame("Frame", nil, panel)
	nothing:SetSize(1, 1)
	search.nothing, search.empty = nothing, W.EmptyPlace(nothing)
	search.noneLine = search.empty.says
	search.previous = W.Button(panel, L["Back"], function() TurnPage(-1) end)
	search.previous:SetWidth(math.max(110, search.previous:GetWidth()))
	search.changedMore = W.Button(panel, L["Next"], function() TurnPage(1) end)
	search.moreLine = UI.Text(panel, GameFontHighlightSmall, C.hint)
	search.moreLine:SetJustifyH("CENTER")
	panel:EnableMouseWheel(true)
	panel:SetScript("OnMouseWheel", UI.Guarded(function(_, delta)
		if delta ~= 0 then TurnPage(delta > 0 and -1 or 1) end
	end))
	panel:Hide()
	search.results = panel
	UI.results = panel
end

-- The rows at the page's own edges, whatever the window's size.
function UI.PlaceResults()
	local m, panel = UI.Measures(), search.results
	search.x0, search.y0, search.width = m.x, TOP, UI.PageWidth()
	local room = UI.HEIGHT - m.head - UI.FOOTER - TOP - UNDER
	search.rows = math.max(FEWEST, math.min(MOST, math.floor(room / RESULT_H)))
	for i = 1, search.rows do
		local b = search.buttons[i] or ResultButton(panel, i)
		search.buttons[i] = b
		b:SetWidth(search.width)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", panel, "TOPLEFT", m.x, -(TOP + (i - 1) * RESULT_H))
	end
	search.nothing:ClearAllPoints()
	search.nothing:SetPoint("TOPLEFT", panel, "TOPLEFT", m.x, -TOP)
	search.moreLine:ClearAllPoints()
	search.moreLine:SetPoint("TOP", panel, "TOPLEFT", m.x + search.width / 2, -(TOP + search.rows * RESULT_H + 20))
end

-- The list as it stands, laid again at the window's size: more or fewer rows of it.
function UI.LayResults()
	if UI.Searching() then ShowPage(math.max(1, (search.first or 1) + (search.at or 1) - 1)) end
end

-- The box over the rail.
function UI.BuildSearch(parent)
	local W = ns.WindowWidgets
	local box = CreateFrame("EditBox", nil, parent)
	box:SetSize(180, W.Theme.controlHead)
	box:SetAutoFocus(false)
	box:SetFontObject(GameFontHighlight)
	-- The size of the words it stands in for.
	box:SetFont(UI.FontPath(), UI.SizeOf(GameFontHighlightSmall), "")
	box:SetTextColor(C.ink[1], C.ink[2], C.ink[3], 1)
	box:SetTextInsets(32, 8, 0, 0)
	box:SetMaxLetters(60)
	search.look = W.Field(box)
	local icon = W.Glyph(box, "lens", 18, W.Theme.hint)
	icon:SetPoint("LEFT", box, "LEFT", 8, 0)
	search.placeholder = UI.Text(box, GameFontHighlightSmall, C.hint)
	search.placeholder:SetPoint("LEFT", box, "LEFT", 32, 0)
	search.placeholder:SetText(L["Find a setting"])
	-- The key that jumps here, at the right (UI.BuildFindKey).
	search.chip = UI.Text(box, GameFontHighlightSmall, C.hint)
	search.chip:SetAlpha(0.85)
	search.chip:SetPoint("RIGHT", box, "RIGHT", -9, 0)
	search.chip:SetText(L["Ctrl F"])
	-- The client's own words where it has them; the classic clients do not.
	search.none = type(SETTINGS_SEARCH_NOTHING_FOUND) == "string" and SETTINGS_SEARCH_NOTHING_FOUND
		or L["Nothing matches."]
	box:SetScript("OnTextChanged", UI.Guarded(Typed))
	box:SetScript("OnEnterPressed", UI.Guarded(Entered))
	box:SetScript("OnEscapePressed", UI.Guarded(UI.ClearSearch))
	box:SetScript("OnArrowPressed", UI.Guarded(Walked))
	box:SetScript("OnEditFocusGained", UI.Guarded(Focused))
	box:SetScript("OnEditFocusLost", function(self)
		self:HighlightText(0, 0)
		local empty = (self:GetText() or "") == ""
		search.placeholder:SetShown(empty)
		search.chip:SetShown(empty and search.fits == true)
		W.FieldLook(search.look, search.bad and "bad" or nil)
	end)
	search.box = box
end

-- The box in the rail (WindowRail.lua). The key only where the
-- words and it both fit (a longer language, and the smaller window, leave it out).
function UI.PlaceSearch(parent, x, width, y, height)
	local box = search.box
	box:SetSize(width, height)
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	search.fits = UI.TextWidth(search.placeholder, 16) + UI.TextWidth(search.chip, 16) + 8 <= width - 32 - 9
	search.chip:SetShown(search.fits and (box:GetText() or "") == "" and not box:HasFocus())
end

---------------------------------------------------------------------------
-- Ctrl F: the key to Find a setting
---------------------------------------------------------------------------

-- The window takes keys only while it is shown, and none of them away: every
-- key goes on to the game (SetPropagateKeyboardInput) except Ctrl F, which
-- puts the cursor in the search box, and Escape while the results lie over the
-- page, or the page shows its changed settings alone, which puts that away and leaves the window open. Nothing is held while
-- the window is shut,
-- and a key box (WidgetsChoice.lua) takes keys only while it waits, as before
-- (GitHub issue 106).
local function InputBusy()
	local W = ns.WindowWidgets
	return W.Asking() or W.Capturing() or W.PickerUp()
end

function UI.FocusSearch()
	local box = search.box
	if not box or not UI.Shown() or InputBusy() then return false end
	ns.WindowWidgets.CloseList()
	box:SetFocus()
	return true
end

-- Changing keyboard propagation is protected during a fight. Leave the
-- shortcut asleep until the window is both visible and out of lockdown.
function UI.EnableFindKey(f)
	if InCombatLockdown() or not f:IsShown() then return end
	if f.SetPropagateKeyboardInput then f:SetPropagateKeyboardInput(true) end
	f:EnableKeyboard(true)
end

function UI.BuildFindKey(f)
	local function Keys(self, key)
		if InCombatLockdown() then return end
		local take = key == "F" and not InputBusy() and type(IsControlKeyDown) == "function" and IsControlKeyDown()
			and not (type(IsShiftKeyDown) == "function" and IsShiftKeyDown())
			and not (type(IsAltKeyDown) == "function" and IsAltKeyDown())
		-- A question asked over the list is what Escape answers first.
		local drop = ns.WindowWidgets.ListOpen()
		local shut = key == "ESCAPE" and (drop or UI.Searching() or UI.changedOnly ~= nil) and not InputBusy()
		if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(not (take or shut)) end
		if shut and drop then ns.WindowWidgets.CloseList() return end
		if take then UI.FocusSearch() elseif shut and UI.Searching() then UI.CloseResults() elseif shut then UI.ShowChangedHere(false) end
	end
	f:SetScript("OnKeyDown", function(self, key) ns.Guard("options find key", Keys, self, key) end)
	-- After the script: some clients take a key script as asking for keys.
	f:EnableKeyboard(false)
	f:SetScript("OnShow", UI.EnableFindKey)
end
