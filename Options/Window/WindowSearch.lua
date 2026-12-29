-- Manners -- options window: the search box at the top of the sidebar and its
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
-- lines (WidgetsOrder.lua): no button of that name is on the page a result
-- would open.
local DRAWN_AS_ARROWS = {
	["who.orderUp"] = true, ["who.orderDown"] = true, ["who.askOrderUp"] = true, ["who.askOrderDown"] = true,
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

-- A page shown by any other way than a result (the sidebar, a link, /manners
-- export): the results stop covering it, the box lets go of the keyboard, and
-- a search still waiting for typing to settle is dropped. The words stay.
function UI.LeaveSearch()
	search.token = search.token + 1
	search.pending = false
	UI.CloseResults()
	if search.box then search.box:ClearFocus() end
end

-- Opens the page, its fold (kept open), scrolls to the row and flashes it.
function UI.Choose(ref)
	UI.CloseResults()
	if search.box then search.box:ClearFocus() end
	if ref.header then
		UI.FlashHeader(ref.header)
		return nil
	end
	-- A setting found behind its switch (`via`) and not on the short list:
	-- the full view first, or turning the switch on would show nothing.
	if ref.via and UI.OffShortList(ref.via) then ns.SetMenuView("full") end
	local e = UI.Reveal(ref.path)
	local row = e and e.row
	if row and row.Flash then row.Flash(row) end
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

-- How many results the list shows.
local function Listed()
	local count = 0
	for _, b in ipairs(search.buttons) do
		if b:IsShown() then count = count + 1 end
	end
	return count
end

-- `found` holds one more than is shown when there are more: the last line
-- then says to keep typing, rather than the list ending as if it were all.
local function ShowResults(found)
	local panel = search.results
	local count = 0
	for i = 1, MAX_RESULTS do
		local b, hit = search.buttons[i], found[i]
		if hit then
			count = i
			FillResult(b, hit)
			b:Show()
		else
			b:Hide()
		end
	end
	if count == 0 then
		-- The client's own sentence for an empty search where it has one,
		-- ours where it has not; the box goes red as well.
		search.moreLine:Hide()
		search.changedMore:Hide()
		search.noneLine:SetText(search.none)
		search.noneLine:Show()
		panel:SetHeight(RESULT_H)
		panel:Show()
		Bad(true)
		return
	end
	search.noneLine:Hide()
	search.changedMore:Hide()
	Bad(false)
	PointAt(1)
	local more = found[MAX_RESULTS + 1] ~= nil
	search.moreLine:SetShown(more)
	panel:SetHeight(count * RESULT_H + 8 + (more and 20 or 0))
	panel:Show()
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
	-- One more than the list shows, to know whether there are more.
	local found = ns.WindowSearch.Find(text, Entries(), MAX_RESULTS + 1) or {}
	search.found = found
	search.changed = nil
	ShowResults(found)
end

-- The next eight changed settings, with a last line saying how many more
-- there are when there are.
local function ShowChangedPage()
	local state = search.changed
	local list, from = state.list, state.from
	local panel = search.results
	search.moreLine:Hide()
	if #list == 0 then
		for i = 1, MAX_RESULTS do search.buttons[i]:Hide() end
		search.changedMore:Hide()
		search.noneLine:SetText(L["Nothing changed from the defaults."])
		search.noneLine:Show()
		panel:SetHeight(RESULT_H)
		panel:Show()
		Bad(false)
		return
	end
	search.noneLine:Hide()
	Bad(false)
	local count = 0
	for i = 1, MAX_RESULTS do
		local b, hit = search.buttons[i], list[from + i - 1]
		if hit then
			count = i
			FillResult(b, hit)
			b:Show()
		else
			b:Hide()
		end
	end
	PointAt(1)
	local left = #list - (from + count - 1)
	local more = search.changedMore
	more:SetShown(left > 0)
	if left > 0 then
		more.label:SetText(L["%d more"]:format(left))
		more:ClearAllPoints()
		more:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -(4 + count * RESULT_H))
	end
	panel:SetHeight(count * RESULT_H + 8 + (left > 0 and 24 or 0))
	panel:Show()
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
	search.changed = { list = list, from = 1 }
	ShowChangedPage()
	return list
end

-- 0.15 s after typing stops.
local function Typed()
	local box = search.box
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
	if b and b:IsShown() and b.ref then UI.Choose(b.ref) end
end

-- The up and down arrows walk the list, and stop at its ends.
local function Walked(_, key)
	if key ~= "UP" and key ~= "DOWN" then return end
	if search.pending then UI.RunSearch() end
	local count = search.results:IsShown() and Listed() or 0
	if count > 0 then PointAt(math.max(1, math.min(count, search.at + (key == "UP" and -1 or 1)))) end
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
	b:SetScript("OnClick", UI.Guarded(function(self) if self.ref then UI.Choose(self.ref) end end))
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
	-- Under the last result, when the search found more than the list holds.
	search.moreLine = UI.Text(panel, GameFontDisableSmall, C.hint)
	search.moreLine:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -(4 + MAX_RESULTS * RESULT_H + 4))
	search.moreLine:SetText(L["More matches: keep typing"])
	search.moreLine:Hide()
	-- What I changed, when it runs past one panel: the next eight on a click.
	local more = CreateFrame("Button", nil, panel)
	more:SetSize(RESULT_W - 8, 24)
	more.hover = UI.Solid(more, "BACKGROUND", C.hover)
	more.hover:SetAllPoints()
	more.hover:Hide()
	more.label = UI.Text(more, GameFontHighlightSmall, C.ink)
	more.label:SetPoint("LEFT", more, "LEFT", 8, 0)
	more:SetScript("OnClick", UI.Guarded(function()
		local state = search.changed
		if not state then return end
		state.from = state.from + MAX_RESULTS
		ShowChangedPage()
	end))
	more:SetScript("OnEnter", function(self) self.hover:Show() end)
	more:SetScript("OnLeave", function(self) self.hover:Hide() end)
	more:Hide()
	search.changedMore = more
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
function UI.FocusSearch()
	local box = search.box
	if not box or not UI.Shown() then return false end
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
		local take = key == "F" and type(IsControlKeyDown) == "function" and IsControlKeyDown()
			and not (type(IsShiftKeyDown) == "function" and IsShiftKeyDown())
			and not (type(IsAltKeyDown) == "function" and IsAltKeyDown())
		-- A question asked over the list is what Escape answers first.
		local shut = key == "ESCAPE" and search.results:IsShown() and not ns.WindowWidgets.Asking()
		if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(not (take or shut)) end
		if take then UI.FocusSearch() elseif shut then UI.CloseResults() end
	end
	f:SetScript("OnKeyDown", function(self, key) ns.Guard("options find key", Keys, self, key) end)
	-- After the script: some clients take a key script as asking for keys.
	f:EnableKeyboard(false)
	f:SetScript("OnShow", UI.EnableFindKey)
end
