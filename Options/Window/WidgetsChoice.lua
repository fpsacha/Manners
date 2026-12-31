-- Manners -- options window: the controls that pick from a set -- a dropdown,
-- a grid of checkboxes, a colour and a key. Added to the kinds Widgets.lua
-- started; see there for what a row is.

local _, ns = ...
local W = ns.WindowWidgets
local T, KIND = W.Theme, W.KIND
local TextColour = W.TextColour

local function Bind() return ns.WindowBind end

---------------------------------------------------------------------------
-- select: the label above a field showing the current choice and a chevron;
-- a click opens the client's menu with one radio per value.
---------------------------------------------------------------------------

-- Asked while the menu draws, where a throw takes the whole menu with it.
local function IsChosen(row, key)
	local ok, now = pcall(Bind().Value, row.item)
	return ok and now ~= nil and now == key
end

-- The chosen one is committed again too: a set shown as chosen (Line set) is
-- picked again to reload it, through its confirm.
local function Pick(row, key)
	if W.Off(row) then return end
	W.Apply(row, key)
end

-- The menu is kept on the screen but never scrolls by itself, so a long list
-- (every sound or font a media pack registers, many profiles) would run past
-- the edge out of reach: past twenty entries' height it scrolls. A shorter
-- one is drawn as before.
local MENU_HEIGHT = 20 * 20

-- The Font list shows each font in its own face (a font a media pack
-- registered, as LibSharedMedia has it); every other list is plain.
local function IsFontPick(row)
	return row.item ~= nil and row.item.path == "appearance.font"
end

local function FacePath(key)
	local fetch = LibStub and LibStub("LibSharedMedia-3.0", true)
	return fetch and fetch:Fetch("font", key, true) or nil
end

-- Its choices; without one that has a card of its own (`row.leave`: Whisper, on Words).
local function Choices(row)
	local values = Bind().Values(row.item)
	if not row.leave then return values end
	local out = {}
	for _, v in ipairs(values) do if v[1] ~= row.leave then out[#out + 1] = v end end
	return out
end

local choicesRevision = 0

local function FillMenu(row, root, values)
	local revision = choicesRevision
	local isSelected = function(key) return IsChosen(row, key) end
	local setSelected = function(key)
		if revision == choicesRevision then ns.Guard("options menu", Pick, row, key) end
	end
	if root.SetScrollMode then root:SetScrollMode(MENU_HEIGHT) end
	local faces = IsFontPick(row)
	for _, v in ipairs(values) do
		local radio = root:CreateRadio(v[2], isSelected, setSelected, v[1])
		-- Each font in its own face, where the menu lets its entries be set.
		if faces and radio and radio.AddInitializer then
			local path = FacePath(v[1])
			radio:AddInitializer(function(button)
				local fs = button and (button.fontString or button.Text)
				if path and fs and fs.SetFont then pcall(fs.SetFont, fs, path, 14, "") end
			end)
		end
	end
end

-- The list Manners draws itself, where the client's menu cannot be used: a
-- client without one, or a gamepad switched on (ns.GamepadActive). Plain
-- buttons of our own, so the client's gamepad code has none of its menu frames
-- to refuse. One list, built on first use: `screen` covers the screen under it,
-- so a click anywhere else closes it and the page behind cannot scroll away.
local LIST_ROW_HEIGHT = 28
local LIST_ROWS = 12
local LIST_ARROW_HEIGHT = 14
local LIST_WHEEL_STEP = 3

local list

local function CloseList()
	if list then list.screen:Hide() end
end

-- A profile change can leave the same field visible. Dismiss our list and
-- ignore any later selection from the client's menu for the old profile.
function W.ForgetChoices()
	choicesRevision = choicesRevision + 1
	W.CloseList()
end

local function PaintList()
	local values, row = list.values, list.row
	local hidden = math.max(0, #values - LIST_ROWS)
	list.offset = math.max(0, math.min(list.offset, hidden))
	for i, button in ipairs(list.buttons) do
		local v = values[i + list.offset]
		if v then
			button.key = v[1]
			-- The Font list: each in its own face; any other, the window's, with
			-- a profile named in Cyrillic in letters.
			W.SetFont(button.text, T.fonts.small)
			W.SetName(button.text, v[2])
			if IsFontPick(row) then
				local path = FacePath(v[1])
				if path then pcall(button.text.SetFont, button.text, path, 16, "") end
			end
			local chosen = IsChosen(row, v[1])
			TextColour(button.text, T.ink)
			button.mark:SetShown(chosen)
			button:Show()
		else
			button.key = nil
			button:Hide()
		end
	end
	list.up:SetShown(hidden > 0)
	list.down:SetShown(hidden > 0)
	list.up:SetEnabled(list.offset > 0)
	list.down:SetEnabled(list.offset < hidden)
	list.up.arrow:SetDesaturated(list.offset <= 0)
	list.down.arrow:SetDesaturated(list.offset >= hidden)
end

local function ScrollList(by)
	list.offset = list.offset + by
	PaintList()
end

local function ListPicked(button)
	local row, key = list.row, button.key
	CloseList()
	if key ~= nil then Pick(row, key) end
end

local function ListArrow(direction)
	local b = CreateFrame("Button", nil, list.panel)
	b:RegisterForClicks("LeftButtonUp")
	b:SetHeight(LIST_ARROW_HEIGHT)
	W.Solid(b, "HIGHLIGHT", nil, T.hover):SetAllPoints(b)
	b.arrow = W.Glyph(b, "caret", 14)
	b.arrow:SetPoint("CENTER", b, "CENTER", 0, 0)
	if direction < 0 then b.arrow:SetTexCoord(0, 1 / 8, 1, 0) end
	b:SetScript("OnClick", function()
		ns.Guard("options list", ScrollList, direction * (LIST_ROWS - 1))
	end)
	return b
end

local function ListButton(i)
	local b = CreateFrame("Button", nil, list.panel)
	b:RegisterForClicks("LeftButtonUp")
	b:SetHeight(LIST_ROW_HEIGHT)
	W.Solid(b, "HIGHLIGHT", nil, T.hover):SetAllPoints(b)
	b.mark = W.Glyph(b, "tick", 14)
	b.mark:SetPoint("LEFT", b, "LEFT", 6, 0)
	b.text = W.Text(b, T.fonts.small, T.ink)
	b.text:SetPoint("LEFT", b, "LEFT", 24, 0)
	b.text:SetPoint("RIGHT", b, "RIGHT", -8, 0)
	b.text:SetWordWrap(false)
	b:SetScript("OnClick", function(self) ns.Guard("options list", ListPicked, self) end)
	list.buttons[i] = b
end

local function BuildList()
	local screen = CreateFrame("Button", nil, UIParent)
	screen:SetAllPoints(UIParent)
	-- Over the window, which draws at HIGH.
	screen:SetFrameStrata("FULLSCREEN_DIALOG")
	screen:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	screen:EnableMouseWheel(true)
	screen:SetScript("OnClick", function() ns.Guard("options list", CloseList) end)
	screen:SetScript("OnMouseWheel", function(_, delta)
		ns.Guard("options list", ScrollList, delta > 0 and -LIST_WHEEL_STEP or LIST_WHEEL_STEP)
	end)
	-- The window can shut under it (Escape), taking the field with it.
	screen:SetScript("OnUpdate", function()
		if not (list.field and list.field:IsVisible()) then ns.Guard("options list", CloseList) end
	end)
	screen:SetScript("OnHide", function() list.field, list.row, list.values = nil, nil, nil end)
	local panel = CreateFrame("Frame", nil, screen)
	panel:SetClampedToScreen(true)
	panel:EnableMouse(true)
	W.Lifted(panel)
	list = { screen = screen, panel = panel, buttons = {}, offset = 0 }
	W.choiceList = list
	list.up, list.down = ListArrow(-1), ListArrow(1)
	list.up:SetPoint("TOPLEFT", panel, "TOPLEFT", 3, -3)
	list.up:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -3, -3)
	list.down:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 3, 3)
	list.down:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -3, 3)
	for i = 1, LIST_ROWS do ListButton(i) end
	screen:Hide()
end

local function OpenList(field, row, values)
	if #values == 0 then return end
	if not list then BuildList() end
	list.field, list.row, list.values = field, row, values

	-- Opens with the current choice in view.
	list.offset = 0
	for i, v in ipairs(values) do
		if IsChosen(row, v[1]) and i > LIST_ROWS then list.offset = i - 1 end
	end

	local shown = math.min(#values, LIST_ROWS)
	local arrows = #values > LIST_ROWS and LIST_ARROW_HEIGHT or 0
	for i, button in ipairs(list.buttons) do
		button:ClearAllPoints()
		button:SetPoint("TOPLEFT", list.panel, "TOPLEFT", 3, -(3 + arrows + (i - 1) * LIST_ROW_HEIGHT))
		button:SetPoint("TOPRIGHT", list.panel, "TOPRIGHT", -3, -(3 + arrows + (i - 1) * LIST_ROW_HEIGHT))
	end

	-- At the field's own width and scale: the window has a scale of its own.
	list.panel:SetScale(field:GetEffectiveScale() / UIParent:GetEffectiveScale())
	-- The tick and its room are more than the caret's in the field.
	list.panel:SetSize(math.max(field:GetWidth(), (row.listNeed or row.fieldNeed or 0) + 4), shown * LIST_ROW_HEIGHT + 2 * arrows + 6)
	list.panel:ClearAllPoints()
	list.panel:SetPoint("TOPLEFT", field, "BOTTOMLEFT", 0, -2)
	PaintList()
	list.screen:Show()
end

-- The game's own menu, under `owner` and as wide as it, as the game's dropdowns open
-- theirs. MenuUtil.CreateContextMenu, which opens it where the pointer is, is for a
-- client that has not all of the pieces. `fill(owner, root)` writes its entries.
function W.OpenMenu(owner, fill)
	local manager = type(Menu) == "table" and type(Menu.GetManager) == "function" and Menu.GetManager() or nil
	if not (manager and manager.OpenMenu and Menu.PopulateDescription and MenuUtil.CreateRootMenuDescription
		and type(MenuVariants) == "table" and MenuVariants.GetDefaultContextMenuMixin
		and type(AnchorUtil) == "table" and AnchorUtil.CreateAnchor) then
		return MenuUtil.CreateContextMenu(owner, fill)
	end
	local root = MenuUtil.CreateRootMenuDescription(MenuVariants.GetDefaultContextMenuMixin())
	Menu.PopulateDescription(fill, owner, root)
	-- The menu is drawn at the screen's scale, and the window has one of its own.
	if root.SetMinimumWidth then
		root:SetMinimumWidth(owner:GetWidth() * owner:GetEffectiveScale() / UIParent:GetEffectiveScale())
	end
	local menu = manager:OpenMenu(owner, root, AnchorUtil.CreateAnchor("TOPLEFT", owner, "BOTTOMLEFT", 0, -2))
	-- The sound CreateContextMenu makes.
	if menu and type(SOUNDKIT) == "table" and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON then
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	end
	return menu
end

local function SelectClicked(field)
	local row = field.row
	if W.Off(row) then return end
	local values = Choices(row)
	if type(MenuUtil) ~= "table" or type(MenuUtil.CreateContextMenu) ~= "function" or ns.GamepadActive() then
		OpenList(field, row, values)
		return
	end
	W.OpenMenu(field, function(_, root)
		ns.Guard("options menu", FillMenu, row, root, values)
	end)
end

local function FieldHover(field, on)
	if field.row.off then return end
	W.FieldLook(field.look, on and "hover" or nil)
end

-- A choice as the field says it while the list is shut (the layout's `shut`, by its key): the
-- list has the whole of it.
local function Shut(row, v)
	local shut = (row.item.layout or {}).shut
	return shut and shut(v[1]) or v[2]
end

local function ChoiceLabel(row)
	local now = Bind().Value(row.item)
	if row.leave and now == row.leave then now = row.stands end
	for _, v in ipairs(row.values or {}) do
		if v[1] == now then return Shut(row, v) end
	end
	return row.item.layout and row.item.layout.placeholder or ""
end

local function Widest(row)
	local w, list = 0, 0
	for _, v in ipairs(row.values or {}) do
		row.measure:SetText(v[2])
		list = math.max(list, W.Measure(row.measure))
		row.measure:SetText(Shut(row, v))
		w = math.max(w, W.Measure(row.measure))
	end
	return w, list
end

local FIELD_H = W.FIELD_H

KIND.select = {
	Build = function(row)
		row.label = W.Wrapping(W.Text(row.frame, T.fonts.label, T.ink))
		local field = CreateFrame("Button", nil, row.frame)
		field:RegisterForClicks("LeftButtonUp")
		field:SetHeight(FIELD_H)
		field.look = W.Field(field)
		local value = W.Text(field, T.fonts.small, T.ink)
		value:SetPoint("LEFT", field, "LEFT", 9, 0)
		value:SetPoint("RIGHT", field, "RIGHT", -24, 0)
		value:SetWordWrap(false)
		local chevron = W.Glyph(field, "caret", 16)
		chevron:SetPoint("RIGHT", field, "RIGHT", -6, 0)
		field:SetScript("OnClick", function(self) ns.Guard("options menu", SelectClicked, self) end)
		W.Tip(field, row, FieldHover)
		row.field, row.value, row.chevron = field, value, chevron
		row.measure = W.Text(row.frame, T.fonts.small)
		row.measure:Hide()
		row.icon = W.RowIcon(row.frame)
		row.textX = 0
		W.RowTarget(row)
	end,
	Refresh = function(row)
		row.label:SetText(W.Trim(W.Name(row)))
		TextColour(row.label, row.off and T.dim or T.ink)
		-- The same icon a switch wears, so the words of both start at one place.
		row.textX = W.ShowIcon(row)
		row.values = Choices(row)
		-- What its longest choice needs, for a layout that lines up two
		-- dropdowns (WindowFlow.lua, MatchFields).
		local shut, open = Widest(row)
		row.fieldNeed, row.listNeed = math.ceil(shut) + 40, math.ceil(open) + 40
		-- A profile may be named in Cyrillic.
		W.SetName(row.value, W.WithIcon(ChoiceLabel(row)))
		TextColour(row.value, row.off and T.dim or T.ink)
		-- The tint is what colours the arrow, so greying it out takes the tint.
		row.chevron:SetDesaturated(row.off and true or false)
		W.Colour(row.chevron, row.off and T.dim or T.gold)
		W.FieldLook(row.field.look, row.off and "off" or nil)
		row.field:SetEnabled(not row.off)
	end,
	Layout = function(row, width)
		row.field:SetHeight(FIELD_H)
		return W.PlaceLine(row, width, W.FieldWidth(row, width, row.fieldNeed), row.field, nil, 132)
	end,
	Natural = function(row) return math.max((row.textX or 0) + W.Measure(row.label), Widest(row) + 40) end,
	Grown = W.BigMost,
}

---------------------------------------------------------------------------
-- multiselect: a tick-list. Up to eight short names stand on the row itself as pills (the
-- layout's `pills`: the raid's groups, by their numbers); more are behind a field that says how
-- many are chosen and opens them in columns, over the page, where one tick after another can
-- be given. get(info, key) and set(info, key, on).
---------------------------------------------------------------------------

local PILL_W, PILL_H, PILL_STEP = 27, 25, 31
local TICK_H, TICK_AIR = 30, 10

local function GridClicked(hit)
	local row = hit.row
	if W.Off(row) then return end
	W.Apply(row, hit.key, not (Bind().Value(row.item, hit.key) == true))
end

local function Tick(row, i)
	local hit = CreateFrame("Button", nil, row.ticks or row.frame)
	hit:RegisterForClicks("LeftButtonUp")
	if row.ticks then
		hit.box = W.CheckBox(hit)
		hit.box:SetPoint("LEFT", hit, "LEFT", 0, 0)
		-- The icon of a spell the choice names (W.SpellIcon), between box and words.
		hit.icon = hit:CreateTexture(nil, "ARTWORK")
		hit.icon:SetSize(22, 22)
		hit.icon:SetPoint("LEFT", hit, "LEFT", 25, 0)
		hit.icon:Hide()
		hit.text = W.Text(hit, T.fonts.small, T.ink)
	else
		hit:SetSize(PILL_W, PILL_H)
		hit.plate, hit.on = W.Plate(hit, "Field"), W.Plate(hit, "Pill", "BACKGROUND", 2)
		W.HoverPlate(hit)
		hit.text = W.Text(hit, T.fonts.small, T.ink)
		hit.text:SetPoint("CENTER", hit, "CENTER", 0, 0)
	end
	hit.text:SetWordWrap(false)
	hit:SetScript("OnClick", function(self) ns.Guard("options toggle", GridClicked, self) end)
	W.Tip(hit, row)
	row.boxes[i] = hit
	return hit
end

-- One of them as it is set now. Answers whether it is chosen.
local function PaintTick(row, hit, key, name)
	hit.key = key
	hit.isOn = Bind().Value(row.item, key) == true
	hit:SetEnabled(not row.off)
	hit:Show()
	if not row.ticks then
		hit.text:SetText(name:match("%d+") or name)
		hit.on:SetShown(hit.isOn)
		hit.on:Tint(T.white, row.off and 0.5 or 1)
		TextColour(hit.text, (row.off or not hit.isOn) and T.dim or T.ink)
		return hit.isOn
	end
	hit.text:SetText(name)
	TextColour(hit.text, row.off and T.dim or T.ink)
	W.CheckLook(hit.box, hit.isOn, row.off)
	-- A class's own icon where the choice is a class (its key is the
	-- class token), else the icon of a spell the words name.
	local coords = type(key) == "string" and _G.CLASS_ICON_TCOORDS and _G.CLASS_ICON_TCOORDS[key] or nil
	local icon = coords and "Interface\\GLUES\\CHARACTERCREATE\\UI-CharacterCreate-Classes" or W.SpellIcon(name)
	if icon then
		hit.icon:SetTexture(icon)
		if coords then
			hit.icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
		else
			hit.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
		end
	end
	hit.icon:SetShown(icon ~= nil)
	hit.textX = icon and 54 or 28
	hit.text:ClearAllPoints()
	hit.text:SetPoint("LEFT", hit, "LEFT", hit.textX, 0)
	return hit.isOn
end

-- The list over the page: what covers the screen under it, so that a click anywhere else shuts
-- it, and the row it is open for.
local cover, ticking

local function CloseTicks()
	if ticking then ticking.ticks:Hide() end
	ticking = nil
	if cover then cover:Hide() end
end
W.CloseTicks = CloseTicks

local function Cover()
	if cover then return cover end
	cover = CreateFrame("Button", nil, UIParent)
	cover:SetAllPoints(UIParent)
	cover:SetFrameStrata("FULLSCREEN_DIALOG")
	cover:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	-- (The page under it cannot scroll away.)
	cover:EnableMouseWheel(true)
	cover:SetScript("OnMouseWheel", function() end)
	cover:SetScript("OnClick", function() ns.Guard("options list", CloseTicks) end)
	cover:SetScript("OnUpdate", function()
		if not (ticking and ticking.field:IsVisible()) then ns.Guard("options list", CloseTicks) end
	end)
	cover:Hide()
	return cover
end

-- The boxes in columns of twelve at the most, two columns from seven of them.
local function LayTicks(row)
	local n, widest = row.count or 0, 0
	for i = 1, n do widest = math.max(widest, math.ceil(W.Measure(row.boxes[i].text)) + row.boxes[i].textX) end
	local cols = math.max(n > 6 and 2 or 1, math.ceil(n / 12))
	local rows, w = math.ceil(n / cols), widest + 18
	for i = 1, n do
		local hit = row.boxes[i]
		hit:ClearAllPoints()
		hit:SetPoint("TOPLEFT", row.ticks, "TOPLEFT", TICK_AIR + math.floor((i - 1) / rows) * w, -(TICK_AIR - 2 + ((i - 1) % rows) * TICK_H))
		hit:SetSize(widest, TICK_H)
	end
	row.ticks:SetSize(math.max(row.field:GetWidth(), 2 * TICK_AIR + cols * w - 18), 2 * TICK_AIR - 4 + rows * TICK_H)
end

local function TicksClicked(field)
	local row = field.row
	if W.Off(row) or (row.count or 0) == 0 then return end
	if ticking == row then return CloseTicks() end
	CloseTicks()
	ticking = row
	local over = Cover()
	row.ticks:SetParent(over)
	row.ticks:SetScale(field:GetEffectiveScale() / UIParent:GetEffectiveScale())
	LayTicks(row)
	row.ticks:ClearAllPoints()
	row.ticks:SetPoint("TOPRIGHT", field, "BOTTOMRIGHT", 0, -2)
	row.ticks:Show()
	over:Show()
end

local function TicksWords(row, chosen, only)
	if chosen == 0 then return ns.L["None"] end
	if chosen == row.count then return ns.L["All %d"]:format(chosen) end
	return chosen == 1 and only or ns.L["%d chosen"]:format(chosen)
end

KIND.multiselect = {
	Build = function(row)
		row.label = W.Wrapping(W.Text(row.frame, T.fonts.label, T.ink))
		row.boxes = {}
		if not (row.item.layout or {}).pills then
			local field = CreateFrame("Button", nil, row.frame)
			field:RegisterForClicks("LeftButtonUp")
			field:SetHeight(FIELD_H)
			field.look = W.Field(field)
			row.value = W.Text(field, T.fonts.small, T.ink)
			row.value:SetPoint("LEFT", field, "LEFT", 9, 0)
			row.value:SetPoint("RIGHT", field, "RIGHT", -24, 0)
			row.value:SetWordWrap(false)
			row.chevron = W.Glyph(field, "caret", 16)
			row.chevron:SetPoint("RIGHT", field, "RIGHT", -6, 0)
			field:SetScript("OnClick", function(self) ns.Guard("options list", TicksClicked, self) end)
			W.Tip(field, row, FieldHover)
			row.field = field
			row.ticks = CreateFrame("Frame", nil, row.frame)
			row.ticks:SetClampedToScreen(true)
			row.ticks:EnableMouse(true)
			W.Lifted(row.ticks)
			row.ticks:Hide()
		end
		W.RowTarget(row)
	end,
	Refresh = function(row)
		row.label:SetText(W.Trim(W.Name(row)))
		TextColour(row.label, row.off and T.dim or T.ink)
		local values, was = Bind().Values(row.item), row.count
		local chosen, only = 0, nil
		for i, v in ipairs(values) do
			if PaintTick(row, row.boxes[i] or Tick(row, i), v[1], tostring(v[2])) then chosen, only = chosen + 1, v[2] end
		end
		for i = #values + 1, #row.boxes do row.boxes[i]:Hide() end
		row.count = #values
		if row.field then
			row.value:SetText(TicksWords(row, chosen, only))
			TextColour(row.value, row.off and T.dim or T.ink)
			W.Colour(row.chevron, row.off and T.dim or T.gold)
			W.FieldLook(row.field.look, row.off and "off" or nil)
			row.field:SetEnabled(not row.off)
			if ticking == row then LayTicks(row) end
		end
		if was and was ~= row.count then W.Relayout(row) end
	end,
	Layout = function(row, width)
		if row.field then
			row.field:SetHeight(FIELD_H)
			return W.PlaceLine(row, width, W.FieldWidth(row, width), row.field, nil, 132)
		end
		local n = row.count or 0
		local h = W.PlaceLine(row, width, n * PILL_STEP - (PILL_STEP - PILL_W))
		for i = 1, n do
			local hit = row.boxes[i]
			hit:ClearAllPoints()
			hit:SetPoint("RIGHT", row.frame, "TOPRIGHT", -(n - i) * PILL_STEP, -row.controlY)
		end
		return h
	end,
	Natural = function(row) return W.Measure(row.label) + (row.field and W.FIELD_W or (row.count or 0) * PILL_STEP) + 20 end,
}

---------------------------------------------------------------------------
-- color: a swatch over a checkerboard, so a see-through colour shows as one,
-- opening the game's colour picker. Changes go to the model live; Cancel puts
-- back the colour it opened on. The window is told the picker is held open,
-- so it can fade for a look at the prompt.
---------------------------------------------------------------------------

-- Tileset\Generic\Checkers, with the corner AceGUI's colour swatch uses.
local CHECKERS = 188523

local picking, hookedPicker

local function HasAlpha(row)
	local h = row.item.def and row.item.def.hasAlpha
	if type(h) == "function" then h = h(row.item.info) end
	return h == true
end

-- The opacity slider of the classic family's picker (Classic Era, TBC, Mists)
-- is the old one behind the new API: its 0 is the "+" end, opaque, so its
-- value is transparency. Forever's and retail's answer the alpha itself.
-- Both ways are the same flip; the rounding keeps 1 - (1 - a) from drifting a
-- stored alpha by a float's last digit.
local function SliderAlpha(v)
	if type(v) ~= "number" or not (ns.Flavour and ns.Flavour.family == "classic") then return v end
	return math.floor((1 - v) * 10000 + 0.5) / 10000
end

local function PickerClosed()
	local row = picking
	picking = nil
	if row then W.Hold(row, false) end
end

-- Whether the game's colour picker is up for one of these swatches. The window
-- fades for as long as it is, which a slider or arrow let go of meanwhile
-- (the window keeps one flag for all holds) must not end.
function W.PickerUp()
	local picker = _G.ColorPickerFrame
	return picking ~= nil and type(picker) == "table" and picker.IsShown and picker:IsShown() and true or false
end

-- The client calls swatchFunc and then opacityFunc for every move of the
-- picker, so the second finds nothing new and is let go: one commit, one
-- repaint and one restyle a move.
local function Live(row)
	if picking ~= row or W.Off(row) then return end
	local r, g, b = ColorPickerFrame:GetColorRGB()
	local a = 1
	if HasAlpha(row) and ColorPickerFrame.GetColorAlpha then a = SliderAlpha(ColorPickerFrame:GetColorAlpha()) end
	local last = row.live
	if last[1] == r and last[2] == g and last[3] == b and last[4] == a then return end
	last[1], last[2], last[3], last[4] = r, g, b, a
	W.Apply(row, r, g, b, a)
end

local function Restore(row)
	local p = row.before
	if p then W.Apply(row, p[1], p[2], p[3], p[4]) end
end

local function OpenPicker(row, r, g, b, a)
	local live = function() ns.Guard("options colour", Live, row) end
	ColorPickerFrame:SetupColorPickerAndShow({
		r = r, g = g, b = b, opacity = SliderAlpha(a), hasOpacity = HasAlpha(row),
		swatchFunc = live, opacityFunc = live,
		cancelFunc = function() ns.Guard("options colour", Restore, row) end,
	})
end

local function SwatchClicked(hit)
	local row = hit.row
	local picker = ColorPickerFrame
	if W.Off(row) or type(picker) ~= "table" or type(picker.SetupColorPickerAndShow) ~= "function" then return end
	if hookedPicker ~= picker and picker.HookScript then
		hookedPicker = picker
		picker:HookScript("OnHide", function() ns.Guard("options colour", PickerClosed) end)
	end
	-- A picker still up for another swatch is not shown again, so the classic
	-- one would never run its OnShow and keep the first swatch's opacity
	-- slider: closed first, as AceGUI's swatch does.
	if picker.IsShown and picker:IsShown() and picker.Hide then picker:Hide() end
	if picking and picking ~= row then W.Hold(picking, false) end
	local r, g, b, a = Bind().Value(row.item)
	r, g, b, a = tonumber(r) or 1, tonumber(g) or 1, tonumber(b) or 1, tonumber(a) or 1
	row.before, row.live = { r, g, b, a }, { r, g, b, a }
	picking = row
	W.Hold(row, true)
	OpenPicker(row, r, g, b, a)
end

local function Inset(region, frame, by)
	region:SetPoint("TOPLEFT", frame, "TOPLEFT", by, -by)
	region:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -by, by)
end

local SWATCH_W = 36

KIND.color = {
	Build = function(row)
		local hit = CreateFrame("Button", nil, row.frame)
		hit:RegisterForClicks("LeftButtonUp")
		hit:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, 0)
		-- The size of a switch's track, and where one stands: at the right edge.
		local swatch = CreateFrame("Frame", nil, hit)
		swatch:SetSize(SWATCH_W, 20)
		swatch:SetPoint("RIGHT", hit, "RIGHT", 0, 0)
		local checker = swatch:CreateTexture(nil, "BACKGROUND", nil, 1)
		checker:SetTexture(CHECKERS)
		checker:SetTexCoord(0.25, 0, 0.5, 0.25)
		checker:SetDesaturated(true)
		checker:SetVertexColor(1, 1, 1, 0.75)
		Inset(checker, swatch, 2)
		row.colour = W.Solid(swatch, "ARTWORK")
		Inset(row.colour, swatch, 2)
		swatch.edges = W.Border(swatch, T.boxEdge)
		local fs = W.Wrapping(W.Text(hit, T.fonts.label, T.ink))
		hit:SetScript("OnClick", function(self) ns.Guard("options colour", SwatchClicked, self) end)
		W.Tip(hit, row)
		W.RowWash(row, hit)
		row.hit, row.swatch, row.label = hit, swatch, fs
	end,
	Refresh = function(row)
		row.label:SetText(W.Trim(W.Name(row)))
		TextColour(row.label, row.off and T.dim or T.ink)
		local r, g, b, a = Bind().Value(row.item)
		row.colour:SetVertexColor(tonumber(r) or 1, tonumber(g) or 1, tonumber(b) or 1,
			(tonumber(a) or 1) * (row.off and 0.4 or 1))
		row.colour:SetDesaturated(row.off and true or false)
		W.BorderColour(row.swatch.edges, row.off and T.boxOff or T.boxEdge)
		W.WashLook(row)
		row.hit:SetEnabled(not row.off)
	end,
	-- As a switch: the whole row is the target.
	Layout = function(row, width)
		local h = W.PlaceLine(row, width, SWATCH_W, nil, true)
		row.hit:SetSize(width, h)
		return h
	end,
	Natural = function(row) return SWATCH_W + 24 + W.Measure(row.label) end,
}

---------------------------------------------------------------------------
-- keybinding: a capture button. Click it, then press the key, a mouse button
-- other than the two that work it, a controller button, or turn the wheel; Escape cancels, a
-- right-click clears it. It says so while it waits ("Press a key..."), and its
-- tooltip says the rest. Written through the definition's set
-- (Setup.SetKey), which refuses in a fight; the control is greyed out there
-- by its own disabled anyway.
---------------------------------------------------------------------------

local MODIFIER_KEYS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true,
	RALT = true, LMETA = true, RMETA = true, UNKNOWN = true }

-- The mouse buttons as the game spells them in a binding, up to the 31 its own
-- key bindings take (Blizzard's BindingUtil.lua).
local MOUSE_KEYS = { MiddleButton = "BUTTON3" }
for n = 4, 31 do MOUSE_KEYS["Button" .. n] = "BUTTON" .. n end

local capturing
local StopCapture

local function KeyLook(row, hover)
	W.FieldLook(row.button.look, capturing == row and "wait" or row.off and "off" or hover and "hover" or nil)
end

local KeyPressed

local function KeyText(key)
	if type(key) ~= "string" or key == "" then return nil end
	if type(GetBindingText) == "function" then
		local text = GetBindingText(key)
		if type(text) == "string" and text ~= "" then return text end
	end
	return key
end

-- What the box says: that it waits for a key, the key, or that there is none.
-- Home reads its rows again after every scan, so the wait is asked here too.
local function KeyWords(row)
	local fs = row.button.text
	if capturing == row then
		fs:SetText(ns.L["Press a key..."])
		TextColour(fs, T.gold)
		return
	end
	local text = KeyText(Bind().Value(row.item))
	fs:SetText(text or ns.L["Click to set a key"])
	TextColour(fs, row.off and T.dim or (text and T.white or T.hint))
end

-- A wait begun or over: the words, and the box as wide as they need. Not for a
-- box put away with its page, which is what ended the wait.
local function KeyWaits(row)
	KeyLook(row)
	KeyWords(row)
	if row.button:IsVisible() then W.Relayout(row) end
end

-- A hidden text field that takes the keyboard focus while a key is waited for:
-- the client hands every key to the focused box before any frame, so a key
-- reaches the capture even where another frame on screen takes the keyboard
-- first (on WoW Forever a click on the box lit it and no key ever arrived, while
-- a mouse button, which comes through the click, was taken). Unprotected and
-- written out of a fight only (the control is greyed in one).
local function Grabber(row)
	local grab = row.grab
	if grab then return grab end
	grab = CreateFrame("EditBox", nil, row.button)
	grab:SetSize(1, 1)
	grab:SetPoint("TOPLEFT", row.button, "TOPLEFT", 0, 0)
	grab:SetAlpha(0)
	grab:SetAutoFocus(false)
	grab.row = row
	grab:SetScript("OnKeyDown", function(self, key) ns.Guard("options key", KeyPressed, self, key) end)
	grab:SetScript("OnEscapePressed", function(self) ns.Guard("options key", KeyPressed, self, "ESCAPE") end)
	grab:SetScript("OnEnterPressed", function(self) ns.Guard("options key", KeyPressed, self, "ENTER") end)
	grab:SetScript("OnTabPressed", function(self) ns.Guard("options key", KeyPressed, self, "TAB") end)
	grab:SetScript("OnSpacePressed", function(self) ns.Guard("options key", KeyPressed, self, "SPACE") end)
	-- Typed characters never stay in it.
	grab:SetScript("OnTextChanged", function(self) if self:GetText() ~= "" then self:SetText("") end end)
	-- The focus going elsewhere (a click on the world, another box) ends the wait.
	grab:SetScript("OnEditFocusLost", function(self) ns.Guard("options key", function()
		if capturing == self.row then StopCapture(self.row) end
	end) end)
	row.grab = grab
	return grab
end

function StopCapture(row)
	if not row or capturing ~= row then return end
	capturing = nil
	if row.grab and row.grab:HasFocus() then row.grab:ClearFocus() end
	row.button:EnableKeyboard(false)
	row.button:EnableMouseWheel(false)
	if row.button.EnableGamePadButton then row.button:EnableGamePadButton(false) end
	KeyWaits(row)
end

-- The keyboard and the wheel are the button's only while it waits, so
-- nothing else the player types is taken from the game, and the wheel
-- scrolls the page over it the rest of the time. A box with the focus (the
-- search box, clicked into just before) lets go of it, as the capture's own
-- hidden text field takes the focus (Grabber): the client hands keys to the
-- focused box ahead of any frame.
local function StartCapture(row)
	if InCombatLockdown() then return end
	if capturing and capturing ~= row then StopCapture(capturing) end
	capturing = row
	row.button:EnableKeyboard(true)
	row.button:SetPropagateKeyboardInput(false)
	row.button:EnableMouseWheel(true)
	-- A controller button is a key to bind too, only while one is waited for.
	if row.button.EnableGamePadButton then row.button:EnableGamePadButton(true) end
	Grabber(row):SetFocus()
	KeyWaits(row)
end

-- A key box asked to wait for its key at once (Home's Set a key).
function W.WaitForKey(row)
	if row and row.kind == "keybinding" and not W.Off(row) then StartCapture(row) end
end

-- The chord as the game spells a binding: ALT-, CTRL-, SHIFT- (and META- on
-- a Mac), in that order, before the key.
local function Chord(key)
	local prefix = ""
	if IsAltKeyDown and IsAltKeyDown() then prefix = prefix .. "ALT-" end
	if IsControlKeyDown and IsControlKeyDown() then prefix = prefix .. "CTRL-" end
	if IsShiftKeyDown and IsShiftKeyDown() then prefix = prefix .. "SHIFT-" end
	if IsMetaKeyDown and IsMetaKeyDown() then prefix = prefix .. "META-" end
	return prefix .. key
end
W.KeyChord = Chord

-- The key, mouse button or turn of the wheel that ends a capture, bound with
-- the modifiers held.
local function Take(row, key)
	StopCapture(row)
	if W.Off(row) then return end
	W.Apply(row, Chord(key))
end

function KeyPressed(button, key)
	local row = button.row
	if capturing ~= row then return end
	if key == "ESCAPE" then
		StopCapture(row)
		return
	end
	-- A modifier on its own is the start of a chord, not the key.
	if MODIFIER_KEYS[key] then return end
	Take(row, key)
end

-- The controller's triggers or bumpers can be set to act as Shift, Ctrl or
-- Alt; one of those on its own starts a chord, as a modifier key does.
local PAD_MODIFIER_CVARS = { "GamePadEmulateShift", "GamePadEmulateCtrl", "GamePadEmulateAlt" }

local function PadModifier(key)
	if type(GetCVar) ~= "function" then return false end
	for _, name in ipairs(PAD_MODIFIER_CVARS) do
		if GetCVar(name) == key then return true end
	end
	return false
end

-- A controller button (PAD1, PADDUP, PADLSHOULDER, ...) is bound as a key is.
local function PadPressed(button, key)
	local row = button.row
	if capturing ~= row or type(key) ~= "string" or key == "" then return end
	if PadModifier(key) then return end
	Take(row, key)
end

local function KeyWheel(button, delta)
	local row = button.row
	if capturing ~= row then return end
	Take(row, (tonumber(delta) or 0) >= 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")
end

local function KeyClicked(button, mouse)
	local row = button.row
	if W.Off(row) then
		StopCapture(row)
		return
	end
	-- The other mouse buttons are keys to bind, and only while one is waited
	-- for.
	if MOUSE_KEYS[mouse] then
		if capturing == row then Take(row, MOUSE_KEYS[mouse]) end
		return
	end
	if mouse == "RightButton" then
		StopCapture(row)
		W.Apply(row, "")
	elseif capturing == row then
		StopCapture(row)
	else
		StartCapture(row)
	end
end

local function KeyHover(button, on) KeyLook(button.row, on) end

KIND.keybinding = {
	Build = function(row)
		row.label = W.Wrapping(W.Text(row.frame, T.fonts.label, T.ink))
		local b = CreateFrame("Button", nil, row.frame)
		b:RegisterForClicks("AnyUp")
		b:SetHeight(W.FIELD_H)
		b.look = W.Field(b)
		b.text = W.Text(b, T.fonts.label, T.white)
		b.text:SetPoint("LEFT", b, "LEFT", 8, 0)
		b.text:SetPoint("RIGHT", b, "RIGHT", -8, 0)
		b.text:SetJustifyH("CENTER")
		b.text:SetWordWrap(false)
		b:SetScript("OnClick", function(self, mouse) ns.Guard("options key", KeyClicked, self, mouse) end)
		b:SetScript("OnKeyDown", function(self, key) ns.Guard("options key", KeyPressed, self, key) end)
		b:SetScript("OnMouseWheel", function(self, delta) ns.Guard("options key", KeyWheel, self, delta) end)
		if b.EnableGamePadButton then
			b:SetScript("OnGamePadButtonDown", function(self, key) ns.Guard("options key", PadPressed, self, key) end)
		end
		b:SetScript("OnHide", function(self) ns.Guard("options key", StopCapture, self.row) end)
		-- Setting a key or wheel script turns that input on in the client:
		-- left on, the idle box ate every key while its page showed (GitHub
		-- issue 106). It takes them only while it waits (StartCapture).
		b:EnableKeyboard(false)
		b:EnableMouseWheel(false)
		if b.EnableGamePadButton then b:EnableGamePadButton(false) end
		W.Tip(b, row, KeyHover)
		row.button = b
		W.RowTarget(row)
	end,
	Refresh = function(row)
		row.label:SetText(W.Trim(W.Name(row)))
		TextColour(row.label, row.off and T.dim or T.ink)
		-- A fight starting greys it out, and a button holding the keyboard
		-- must not go on holding it.
		if row.off then StopCapture(row) end
		KeyWords(row)
		row.button:SetEnabled(not row.off)
		KeyLook(row)
	end,
	Layout = function(row, width)
		local b = row.button
		return W.PlaceLine(row, width, math.min(width, math.max(W.FIELD_W, math.ceil(W.Measure(b.text)) + 24)), b)
	end,
	Natural = function(row) return math.max(W.Measure(row.label), 150) end,
}

-- The list Manners draws itself, put away: it lies over the whole screen, and a
-- fight's first click would go into closing it.
function W.ListOpen()
	return list ~= nil and list.screen:IsShown() or cover ~= nil and cover:IsShown()
end

-- The one that is, for what must stay in it (WindowPad.lua).
function W.ListPanel()
	if list and list.screen:IsShown() then return list.panel end
	return ticking and cover and cover:IsShown() and ticking.ticks or nil
end

function W.CloseList()
	CloseList()
	W.CloseTicks()
end

-- The key row waiting for a key, or nil.
function W.Capturing() return capturing end

-- A fight starting lets go of the keyboard at once: the next key pressed is
-- for the fight, and the binding could not be set in it anyway.
function W.StopCapture()
	if capturing then StopCapture(capturing) end
end
