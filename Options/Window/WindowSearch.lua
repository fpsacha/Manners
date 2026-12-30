-- Manners -- options window: the search box in the title bar and its
-- results over the content. Matching and ranking are
-- ns.WindowSearch's (Search.lua); this file asks the model what is on screen
-- now, shows what was found and jumps to it.

local _, ns = ...
local UI = ns.WindowUI
local C = UI.C
local L = ns.L

local MAX_RESULTS, DELAY = 8, 0.15
-- Hung under the box, as in the game's own Settings window, narrow enough to
-- leave half of the page in view, and wide enough that "Turn on ... first"
-- keeps the whole name of the switch in every language.
local RESULT_W, RESULT_H = 480, 50

-- `at`: the result Enter takes, moved by the arrow keys and by the pointer.
local search = { token = 0, found = {}, buttons = {}, at = 1 }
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
		-- What the simple view leaves out is found after what it shows.
		far = UI.OffShortList(item.path) == true,
	}
end

-- What stands round the page and no page holds: the buttons at the top of the
-- window, the simple view's switch under this box and the footer's reset and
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
	item = UI.side.viewItem
	if item and not UI.Hidden(item) then Put(Ask(B.Text, item, "name"), Ask(B.Text, item, "desc"), nil, "simple") end
	local foot, below = UI.footer, L["Bottom of this window"]
	item = foot.resetItem
	if item and not UI.OwnHidden(item) then
		Put(Ask(B.Text, item, "name"), nil, L["reset default defaults restore"], "reset", below)
	end
	Put(foot.links.tip, nil, L["discord curseforge github link"], "links", below)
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
					for _, e in ipairs(sec.entries) do
						if e.layout.again then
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
	local colour = on and C.red or C.fieldEdge
	for _, edge in ipairs(search.edges) do
		edge:SetColorTexture(colour[1], colour[2], colour[3], colour[4] or 1)
	end
	search.bad = on and true or false
end

function UI.CloseResults()
	if search.results then search.results:Hide() end
	search.found = {}
	search.changed = nil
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
	local icon = ns.WindowWidgets.SpellIcon(UI.Plain(hit.label))
	local x = icon and 40 or 8
	b.icon:SetShown(icon ~= nil)
	if icon then b.icon:SetTexture(icon) end
	b.label:ClearAllPoints()
	b.label:SetPoint("TOPLEFT", b, "TOPLEFT", x, -6)
	b.label:SetWidth(RESULT_W - 16 - x)
	b.where:SetWidth(RESULT_W - 16 - x)
	local section = hit.section ~= "" and hit.section or nil
	local where = UI.Plain(hit.page or "") .. (section and (" > " .. UI.Plain(section)) or "")
	-- Hidden behind a switch: the result opens that switch, and says so in place
	-- of the way there, which the click takes for you.
	if hit.first then where = L["Turn on %s first"]:format(UI.Plain(hit.first)) end
	b.where:SetText(where)
end

local function Cursor()
	if type(GetCursorPosition) == "function" then return GetCursorPosition() end
end

-- The result at `i` is the one Enter takes: a gold edge and the wash say so.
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

-- The same eight rows serve search and What I changed. Moving the view
-- reuses the ranked list rather than reading every setting again.
local function Matches()
	return search.changed and search.changed.list or search.found
end

local function ShowPage(index)
	local list, panel = Matches(), search.results
	local total = #list
	local first = math.floor((index - 1) / MAX_RESULTS) * MAX_RESULTS + 1
	local count = math.min(MAX_RESULTS, total - first + 1)
	search.first = first
	for i, b in ipairs(search.buttons) do
		local hit = list[first + i - 1]
		if hit then
			FillResult(b, hit)
			b:Show()
		else
			b.ref = nil
			b:Hide()
		end
	end
	local paged = total > MAX_RESULTS
	local left = total - first - count + 1
	search.previous:SetShown(first > 1)
	search.changedMore:SetShown(left > 0)
	search.moreLine:SetShown(paged)
	search.rule:SetShown(paged)
	if paged then
		search.moreLine:SetText(("%d - %d  /  %d"):format(first, first + count - 1, total))
		local nextPage = search.changedMore
		nextPage.label:SetText(search.changed and L["%d more"]:format(left) or L["Next"])
		nextPage:SetWidth(math.max(110, math.ceil(ns.WindowWidgets.Measure(nextPage.label)) + 28))
	end
	search.noneLine:SetShown(total == 0)
	if total == 0 then
		search.noneLine:SetText(search.changed and L["Nothing changed from the defaults."] or search.none)
	else
		PointAt(index - first + 1)
	end
	Bad(total == 0 and not search.changed)
	panel:SetHeight(total == 0 and RESULT_H or count * RESULT_H + 8 + (paged and 40 or 0))
	panel:Show()
end

local function TurnPage(by)
	if search.pending then UI.RunSearch() return end
	local first = search.first + by * MAX_RESULTS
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

-- The footer's What I changed: every setting shown now that is not at its
-- default, in the page order the window has, in the results panel. Built on
-- the click, never on a repaint.
function UI.ShowChanged()
	search.token = search.token + 1
	search.pending = false
	local list = {}
	for _, hit in ipairs(Entries(true)) do
		-- The control's own path, whichever switch the result opens.
		local own = hit.ref.via or hit.ref.path
		local item = own and UI.Item(own)
		if item and (UI.IsChanged(own, item) or UI.Differs(own, item)) then list[#list + 1] = hit end
	end
	search.found = {}
	search.changed = { list = list }
	search.resume = nil
	ShowPage(1)
	return list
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
	if index < search.first or index >= search.first + MAX_RESULTS then
		ShowPage(index)
	else
		PointAt(index - search.first + 1)
	end
end

-- The cursor back in the box: what stands in it is chosen, so the next words
-- take its place, and the list it found is there again.
local function Focused(box)
	search.placeholder:Hide()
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
	local b = CreateFrame("Button", nil, panel)
	b:SetSize(RESULT_W - 8, RESULT_H)
	b:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -(4 + (i - 1) * RESULT_H))
	b.hover = UI.Solid(b, "BACKGROUND", C.hover)
	b.hover:SetAllPoints()
	b.hover:Hide()
	-- What Enter takes, said with a gold edge (PointAt).
	b.mark = UI.Solid(b, "ARTWORK", C.gold)
	b.mark:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
	b.mark:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
	b.mark:SetWidth(2)
	b.mark:Hide()
	-- The game's icon of a named spell, in front of its result.
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(24, 24)
	b.icon:SetPoint("LEFT", b, "LEFT", 8, 0)
	b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.icon:Hide()
	b.label = UI.Text(b, GameFontHighlight, C.ink)
	b.label:SetPoint("TOPLEFT", b, "TOPLEFT", 8, -6)
	b.label:SetWidth(RESULT_W - 24)
	b.label:SetWordWrap(false)
	b.where = UI.Text(b, GameFontDisableSmall, C.hint)
	b.where:SetPoint("TOPLEFT", b.label, "BOTTOMLEFT", 0, -2)
	b.where:SetWidth(RESULT_W - 24)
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

local function BuildResults()
	local f = UI.frame
	local panel = CreateFrame("Frame", nil, f)
	panel:SetSize(RESULT_W, RESULT_H)
	panel:SetFrameLevel((f:GetFrameLevel() or 1) + 30)
	panel:EnableMouse(true)
	-- Opaque: the page under it would read through even a 2% gap.
	local bg = UI.Solid(panel, "BACKGROUND", C.side)
	bg:SetAllPoints()
	-- A darker ring outside the edge, the depth the mock-up's shadow gives.
	for i, alpha in ipairs({ 0.6, 0.3 }) do
		local shade = UI.Solid(panel, "BACKGROUND", { 0, 0, 0, alpha }, -i)
		shade:SetPoint("TOPLEFT", panel, "TOPLEFT", -i, i)
		shade:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", i, -i - 1)
	end
	for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", 0 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0 },
		{ "TOPLEFT", "BOTTOMLEFT", 1 }, { "TOPRIGHT", "BOTTOMRIGHT", 1 } }) do
		local t = UI.Solid(panel, "BORDER", C.fieldEdge)
		t:SetPoint(side[1])
		t:SetPoint(side[2])
		if side[3] == 1 then t:SetWidth(1) else t:SetHeight(1) end
	end
	for i = 1, MAX_RESULTS do search.buttons[i] = ResultButton(panel, i) end
	search.noneLine = UI.Text(panel, GameFontDisable, C.hint)
	search.noneLine:SetPoint("LEFT", panel, "LEFT", 12, 0)
	search.noneLine:Hide()
	-- Keep the controls below the last row, including a short final page.
	local W = ns.WindowWidgets
	search.previous = W.Button(panel, L["Back"], function() TurnPage(-1) end)
	search.previous:SetSize(math.max(110, search.previous:GetWidth()), 28)
	search.previous:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 8, 8)
	search.changedMore = W.Button(panel, L["Next"], function() TurnPage(1) end)
	search.changedMore:SetHeight(28)
	search.changedMore:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -8, 8)
	search.moreLine = UI.Text(panel, GameFontHighlightSmall, C.hint)
	search.moreLine:SetPoint("CENTER", panel, "BOTTOM", 0, 22)
	search.rule = UI.Solid(panel, "ARTWORK", C.line)
	search.rule:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 5, 42)
	search.rule:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -5, 42)
	search.rule:SetHeight(1)
	panel:EnableMouseWheel(true)
	panel:SetScript("OnMouseWheel", UI.Guarded(function(_, delta)
		if delta ~= 0 then TurnPage(delta > 0 and -1 or 1) end
	end))
	-- Under the box, over the open page.
	panel:SetPoint("TOPLEFT", search.box, "BOTTOMLEFT", 0, -4)
	panel:Hide()
	-- A click on the page beside the list puts the list away, as a click beside
	-- a dropdown's does: over the page and under the list, there while it is.
	local cover = CreateFrame("Button", nil, f)
	cover:SetAllPoints(UI.view.scroll)
	cover:SetFrameLevel(panel:GetFrameLevel() - 1)
	cover:SetScript("OnClick", UI.Guarded(UI.LeaveSearch))
	cover:Hide()
	panel:SetScript("OnShow", function() cover:Show() end)
	panel:SetScript("OnHide", function() cover:Hide() end)
	search.results = panel
	UI.results = panel
end

-- Built into the title bar.
function UI.BuildSearch(parent)
	local box = CreateFrame("EditBox", nil, parent)
	box:SetSize(200, ns.WindowWidgets.Theme.controlHead)
	box:SetAutoFocus(false)
	box:SetFontObject(GameFontHighlight)
	-- The size of the words it stands in for.
	box:SetFont(UI.FontPath(), UI.SizeOf(GameFontHighlight), "")
	box:SetTextInsets(28, 52, 0, 0)
	box:SetMaxLetters(60)
	local bg = UI.Solid(box, "BACKGROUND", C.field)
	bg:SetAllPoints()
	search.edges = {}
	for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", 0 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0 },
		{ "TOPLEFT", "BOTTOMLEFT", 1 }, { "TOPRIGHT", "BOTTOMRIGHT", 1 } }) do
		local t = UI.Solid(box, "BORDER", C.fieldEdge)
		t:SetPoint(side[1])
		t:SetPoint(side[2])
		if side[3] == 1 then t:SetWidth(1) else t:SetHeight(1) end
		search.edges[#search.edges + 1] = t
	end
	local icon = box:CreateTexture(nil, "ARTWORK")
	icon:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
	icon:SetSize(14, 14)
	icon:SetPoint("LEFT", box, "LEFT", 8, -1)
	icon:SetVertexColor(C.hint[1], C.hint[2], C.hint[3], 1)
	search.placeholder = UI.Text(box, GameFontDisable, C.hint)
	search.placeholder:SetPoint("LEFT", box, "LEFT", 28, 0)
	search.placeholder:SetText(L["Find a setting"])
	-- The key that jumps here, as a small chip at the right (UI.BuildFindKey).
	search.chip = UI.Text(box, GameFontDisableSmall, C.hint)
	search.chip:SetPoint("RIGHT", box, "RIGHT", -8, 0)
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
		search.placeholder:SetShown((self:GetText() or "") == "")
	end)
	search.box = box
	BuildResults()
end

-- The box in the title bar (WindowChrome.lua, PaintHeader). The key's chip only where the
-- words and the chip both fit it (a longer language leaves the chip out).
function UI.PlaceSearch(h, x, width, y)
	local box = search.box
	box:SetWidth(width)
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", h, "TOPLEFT", x, -y)
	search.chip:SetShown(UI.TextWidth(search.placeholder, 16) + UI.TextWidth(search.chip, 13) + 4 <= width - 28 - 8)
end

---------------------------------------------------------------------------
-- Ctrl F: the key to Find a setting
---------------------------------------------------------------------------

-- The window takes keys only while it is shown, and none of them away: every
-- key goes on to the game (SetPropagateKeyboardInput) except Ctrl F, which
-- puts the cursor in the search box, and Escape while the results lie over the
-- page, which puts those away and leaves the window open. Nothing is held while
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
		local list = ns.WindowWidgets.choiceList
		local drop = list and list.screen:IsShown()
		local shut = key == "ESCAPE" and (drop or search.results:IsShown()) and not InputBusy()
		if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(not (take or shut)) end
		if shut and drop then ns.WindowWidgets.CloseList() return end
		if take then UI.FocusSearch() elseif shut then UI.CloseResults() end
	end
	f:SetScript("OnKeyDown", function(self, key) ns.Guard("options find key", Keys, self, key) end)
	-- After the script: some clients take a key script as asking for keys.
	f:EnableKeyboard(false)
	f:SetScript("OnShow", UI.EnableFindKey)
end
