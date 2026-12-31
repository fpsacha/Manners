-- Manners: Combat -- the Fight page as it is drawn: two rows of the options window, each a
-- composite (Options/Window/WindowPage.lua) of the options Options.lua defines, so the search,
-- the reset, the simple view and the fallback dialog go on reading those.
--
--   fightstage   the small screen with your cards where they stand (FightStage.lua), and beside
--                it what the group clicked on it is set to, or, with none clicked, all of them:
--                size, frame, word, click and sound; Move on screen, Try it, and More for what
--                is wanted now and then
--   fighttiles   a row an action, in columns, by what lights it: its switch, and the box with
--                the health or the mana it waits for
--
-- Colours, fonts, switches and sliders are the window's own (Options/Window/Widgets.lua).
-- Plain frames all, nothing secure.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local W = assert(ns.WindowWidgets, "Manners options window is missing")
local L = ns.L
local T, KIND = W.Theme, W.KIND
local Card, Moments, Stage = ns.MomentCard, ns.Moments, assert(ns.Moments.Stage, "FightStage.lua loads first")
local Groups = Moments.Groups

local function Bind() return ns.WindowBind end
local function Measures() return ns.WindowUI.Measures() end

---------------------------------------------------------------------------
-- pieces
---------------------------------------------------------------------------

-- A part of a composite as the window's helpers take a row: its option, and the row it
-- stands in, which is painted again after a change.
local function Part(row, name)
	local item = Bind().Item("appearance." .. name, {}, row.ctx)
	return item and { item = item, kind = "part", parentRow = row } or nil
end

local function There(part) return part ~= nil and not Bind().Hidden(part.item) end
local function Name(part) return W.Trim(Bind().Text(part.item, "name")) end

-- `text` in the largest of these sizes that fits `room` on one line. Answers its width.
local function Fit(fs, text, room, ...)
	local path = fs:GetFont()
	fs:SetText(text or "")
	local wide = 0
	for i = 1, select("#", ...) do
		fs:SetFont(path, (select(i, ...)), "")
		wide = math.ceil(W.Measure(fs))
		if wide <= room then break end
	end
	return wide
end

-- A tip at once: its title, a line, and one more under it.
local function Quick(frame, says)
	frame:HookScript("OnEnter", function(self)
		ns.Guard("options tooltip", function()
			local title, line, last = says(self)
			if not title then return end
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(title, 1, 1, 1)
			if line then GameTooltip:AddLine(line, 0.8, 0.8, 0.8, true) end
			if last then GameTooltip:AddLine(last, 1, 0.82, 0, true) end
			GameTooltip:Show()
		end)
	end)
	frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- One of the window's buttons for an option that does something.
local function Press(row, parent, part)
	local b = W.Button(parent, "", function()
		if not W.Off(part) then W.Run(part) end
	end)
	b.part = part
	W.Tip(b, part)
	return b
end

local function PaintPress(b)
	b.part.off = W.Off(b.part)
	b.label:SetText(Name(b.part))
	b:SetEnabled(not b.part.off)
	W.ButtonLook(b)
end

---------------------------------------------------------------------------
-- a small panel over the page: the limits of a tile, the frames to choose from
---------------------------------------------------------------------------

local function CloseOver(screen) screen:Hide() end

-- Over the window and in it, so it is closed by a press beside it and gone with the page.
local function Over()
	local window = ns.WindowUI.frame
	local screen = CreateFrame("Button", nil, window)
	screen:SetAllPoints(window)
	screen:SetFrameLevel((window:GetFrameLevel() or 1) + 40)
	screen:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	screen:EnableMouseWheel(true)
	screen:SetScript("OnMouseWheel", function() end)
	screen:SetScript("OnClick", CloseOver)
	screen:SetScript("OnUpdate", function(self)
		if not (self.owner and self.owner:IsVisible()) then self:Hide() end
	end)
	local panel = CreateFrame("Frame", nil, screen)
	panel:EnableMouse(true)
	W.Lifted(panel)
	screen.panel = panel
	screen:Hide()
	return screen
end

-- Under what it belongs to, or over it (`up`) where the window ends too soon; `side`: the
-- edge the two share.
local function OpenOver(screen, owner, w, h, side, up)
	local panel = screen.panel
	screen.owner = owner
	panel:SetSize(w, h)
	panel:ClearAllPoints()
	if up then
		panel:SetPoint("BOTTOM" .. side, owner, "TOP" .. side, 0, 4)
	else
		panel:SetPoint("TOP" .. side, owner, "BOTTOM" .. side, 0, -4)
	end
	W.HideTip()
	screen:Show()
	if screen.Raise then screen:Raise() end
end

-- An icon for a picture, a card's name and the word it lights with.
local function Face(key) return Moments.FaceOf(key) end

-- The line of a tip that says what a card did since the login, and nothing before a fight.
local function Told(key) return Moments.Told(key) end

local PLACES = { "under", "over", "left", "right", "free" }

local function PlaceName(row, key)
	for _, choice in ipairs(Bind().Values(row.place.item)) do
		if choice[1] == key then return choice[2] end
	end
end

-- What the page's settings are of now: the group clicked, all of them, or the only one.
local function Title()
	return Groups.Chosen() and L["This group"] or Groups.Count() > 1 and L["All cards"] or L["Your cards"]
end

---------------------------------------------------------------------------
-- what is wanted now and then, on a small panel of its own
---------------------------------------------------------------------------

local more
local MORE_W = 340

local function MoreButtons(row)
	local out = {}
	for _, name in ipairs({ "OneRow", "Tidy" }) do
		local b = more[name]
		if not b then
			b = Press(row, more.panel, Part(row, "combatAction" .. name))
			more[name] = b
		end
		b:SetShown(There(b.part))
		if b:IsShown() then
			PaintPress(b)
			out[#out + 1] = b
		end
	end
	return out
end

-- The gap, the lines, a usual place for the group (and the player's own, where it had one), One
-- row and Tidy up; laid anew whenever one of them changed something.
local function LayMore(row)
	local panel, y = more.panel, 38
	more.title:SetText(Title())
	for i, name in ipairs({ "Gap", "PerLine" }) do
		local r = more.rows[i]
		if not r then
			r = W.Build("range", panel, Bind().Item("appearance.combatAction" .. name, {}, row.ctx))
			r.parentRow = row
			more.rows[i] = r
		end
		r:Refresh()
		local h = r:Layout(MORE_W - 28)
		r.frame:ClearAllPoints()
		r.frame:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -y)
		y = y + h + 4
	end
	local half = (MORE_W - 28 - 8) / 2
	local now = Bind().Value(row.place.item)
	local function Two(list)
		for i, b in ipairs(list) do
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", panel, "TOPLEFT", 14 + ((i - 1) % 2) * (half + 8), -(y + math.floor((i - 1) / 2) * 36))
			b:SetSize(half, 28)
			Fit(b.label, b.label:GetText(), half - 12, 17, 16, 15, 14, 13)
		end
		if #list > 0 then y = y + math.ceil(#list / 2) * 36 + 4 end
	end
	local places = {}
	for _, key in ipairs(PLACES) do
		local b = more.places[key]
		if not b then
			b = W.Button(panel, "", function() if not W.Off(row.place) then W.Apply(row.place, key) end end)
			W.ChipWash(b)
			more.places[key] = b
		end
		local name = PlaceName(row, key)
		b:SetShown(name ~= nil and (row.group ~= nil or not row.grouped))
		if b:IsShown() then
			b.label:SetText(name)
			b.chosen = now == key
			b:SetEnabled(not W.Off(row.place))
			W.ButtonLook(b)
			places[#places + 1] = b
		end
	end
	Two(places)
	Two(MoreButtons(row))
	panel:SetHeight(y + 8)
	return y + 8
end

local function OpenMore(row)
	if not more then
		more = Over()
		more.rows, more.places = {}, {}
		more.title = W.Text(more.panel, T.fonts.label, T.ink)
		more.title:SetPoint("TOPLEFT", more.panel, "TOPLEFT", 14, -12)
	end
	OpenOver(more, row.more, MORE_W, LayMore(row), "RIGHT")
end


---------------------------------------------------------------------------
-- the frame, chosen by its picture
---------------------------------------------------------------------------

local CELL_W, CELL_H, CELLS = 112, 84, 5
local frames

-- A card in this frame, `side` points wide, with the icon of the row's first card.
local function Sample(parent, side)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(68, 68)
	f:SetScale(side / 68)
	f.art = Card.Art(f)
	return f
end

local function SampleIcon()
	local key = Groups.Keys()[1]
	local first = Moments.Rows()[1]
	return (Face(key or first and first.row.key or ""))
end

local function PaintSample(f, key)
	f.art.icon:SetTexture(SampleIcon())
	Card.Picture(f.art, key, 56)
end

local function OpenFrames(field)
	local part, values = field.part, Bind().Values(field.part.item)
	if W.Off(part) then return end
	frames = frames or Over()
	frames.cells = frames.cells or {}
	local now = Bind().Value(part.item)
	for i, choice in ipairs(values) do
		local b = frames.cells[i]
		if not b then
			b = CreateFrame("Button", nil, frames.panel)
			b:RegisterForClicks("LeftButtonUp")
			b:SetSize(CELL_W - 4, CELL_H - 4)
			b:SetPoint("TOPLEFT", frames.panel, "TOPLEFT", 8 + ((i - 1) % CELLS) * CELL_W, -(8 + math.floor((i - 1) / CELLS) * CELL_H))
			b.wash = W.Plate(b, "Pill", "BACKGROUND", 0)
			b.edges = {}
			W.Solid(b, "HIGHLIGHT", nil, T.hover):SetAllPoints(b)
			b.sample = Sample(b, 46)
			b.sample:SetPoint("TOP", b, "TOP", 0, -8 / (46 / 68))
			b.label = W.Text(b, T.fonts.small, T.ink)
			b.label:SetWordWrap(false)
			b.label:SetJustifyH("CENTER")
			b.label:SetPoint("BOTTOM", b, "BOTTOM", 0, 6)
			b:SetScript("OnClick", function(self)
				frames:Hide()
				ns.Guard("options card frame", W.Apply, part, self.key)
			end)
			frames.cells[i] = b
		end
		b.key = choice[1]
		PaintSample(b.sample, b.key)
		Fit(b.label, choice[2], CELL_W - 10, 16, 15, 14, 13, 12)
		b.label:SetWidth(CELL_W - 6)
		local on = b.key == now
		b.wash:SetShown(on)
		for _, edge in ipairs(b.edges) do edge:SetShown(on) end
	end
	OpenOver(frames, field, 12 + CELLS * CELL_W, 12 + math.ceil(#values / CELLS) * CELL_H, "RIGHT")
end

local SMALL = 22
KIND.fightframe = {
	Build = function(row)
		row.label = W.Wrapping(W.Text(row.frame, T.fonts.label, T.ink))
		local field = CreateFrame("Button", nil, row.frame)
		row.field, field.part = field, row
		field:RegisterForClicks("LeftButtonUp")
		field:SetHeight(T.control)
		field.look = W.Field(field)
		field.sample = Sample(field, SMALL)
		field.sample:SetPoint("LEFT", field, "LEFT", 6 / (SMALL / 68), 0)
		field.value = W.Text(field, T.fonts.small, T.inkSoft)
		field.value:SetWordWrap(false)
		field.value:SetPoint("LEFT", field, "LEFT", 35, 0)
		field.chevron = W.Glyph(field, "caret", 16)
		field.chevron:SetPoint("RIGHT", field, "RIGHT", -7, 0)
		field:SetScript("OnClick", function(self) ns.Guard("options card frame", OpenFrames, self) end)
		W.Tip(field, row, function(self, on) W.FieldLook(self.look, on and "hover" or nil) end)
		W.RowTarget(row)
	end,
	Refresh = function(row)
		row.label:SetText(Name(row))
		local now, widest, value = Bind().Value(row.item), 0, row.field.value
		local size = select(2, value:GetFont())
		for _, choice in ipairs(Bind().Values(row.item)) do
			value:SetText(choice[2])
			widest = math.max(widest, math.ceil(W.Measure(value)))
		end
		for _, choice in ipairs(Bind().Values(row.item)) do
			if choice[1] == now then value:SetText(choice[2]) end
		end
		row.size, row.widest = size, widest
		PaintSample(row.field.sample, now)
	end,
	Layout = function(row, width)
		return W.PlaceLine(row, width, math.min(width, math.max(160, 35 + row.widest + 28)), row.field)
	end,
}

---------------------------------------------------------------------------
-- the small screen, and what is set beside it
---------------------------------------------------------------------------

-- The rows of the panel, in order: the option, the kind of row, its words here.
local ROWS = { { "Size", "range" }, { "Frame", "fightframe" }, { "Words", "toggle", L["Show the word"] },
	{ "ClickCasts", "toggle", L["Click casts"] }, { "Sound", "toggle", L["Sound"] } }

-- A few cards for whoever has none, or the word that stands there while no card does.
local OFFER_W, OFFER_ROW = 236, 52

-- What a card waits for, with the share it waits for where it has one.
local function Waits(card)
	local says = Card.WhenOf(card)
	local tiles = ns.WindowUI.Where("appearance.combatActionStatus")
	for _, action in ipairs(tiles and tiles.e.layout.actions or {}) do
		local limit = action.row == card and action.limits[1]
		if limit then return ("%s %d%%"):format(says, limit.read(card)) end
	end
	return says
end

local function Offer(row)
	local keys = Moments.Started() and {} or Moments.Offer()
	local box, n = row.offer, #keys
	for i = 1, math.max(n, #box) do
		local one = box[i]
		if not one then
			one = { icon = box:CreateTexture(nil, "ARTWORK"), name = W.Wrapping(W.Text(box, T.fonts.small, T.ink)),
				word = W.Wrapping(W.Text(box, T.fonts.small, T.hint)) }
			W.Framed(one.icon)
			box[i] = one
		end
		for _, part in ipairs({ one.icon, one.name, one.word }) do part:SetShown(i <= n) end
		if i <= n then
			local icon, name = Face(keys[i])
			local entry = ns.caps.moments and ns.caps.moments.byKey[keys[i]]
			one.icon:SetTexture(icon)
			one.name:SetText(name or "")
			-- What it waits for, as the row under Pick your cards says it.
			one.word:SetText(entry and Waits(entry.row) or "")
		end
	end
	row.offered = n
	box:SetShown(n > 0)
	if n > 0 then PaintPress(row.start) end
end

-- The offer laid in the right part of a picture `wide`, beside the character: a card a row.
local function LayOffer(row, wide, high)
	local box, n = row.offer, row.offered
	if n == 0 then return end
	local w = math.min(OFFER_W, math.floor(wide * 0.5) - math.floor(high * 0.17) - 14)
	local size = high > 300 and 40 or 32
	local y = 12
	for i = 1, n do
		local one = box[i]
		local x = 14 + size + 12
		one.name:SetWidth(w - x - 10)
		one.word:SetWidth(w - x - 10)
		local words = math.ceil(W.TextHeight(one.name)) + 1 + math.ceil(W.TextHeight(one.word))
		local each = math.max(high > 300 and OFFER_ROW or size + 6, words + 6)
		one.icon:SetSize(size, size)
		one.icon:ClearAllPoints()
		one.icon:SetPoint("TOPLEFT", box, "TOPLEFT", 14, -(y + math.floor((each - size) / 2)))
		one.name:ClearAllPoints()
		one.name:SetPoint("TOPLEFT", box, "TOPLEFT", x, -(y + math.floor((each - words) / 2)))
		one.word:ClearAllPoints()
		one.word:SetPoint("TOPLEFT", one.name, "BOTTOMLEFT", 0, -1)
		y = y + each
	end
	W.ButtonLabel(row.start, row.start.label:GetText(), high > 300 and 36 or 32)
	row.start:SetWidth(math.min(w - 28, math.max(row.start:GetWidth(), 120)))
	row.start:ClearAllPoints()
	row.start:SetPoint("TOP", box, "TOP", 0, -(y + 8))
	row.own_:SetWidth(w - 20)
	y = y + 8 + row.start:GetHeight() + 5 + math.ceil(W.TextHeight(row.own_)) + 9
	box:SetSize(w, y)
	box:ClearAllPoints()
	box:SetPoint("RIGHT", row.stage.frame, "RIGHT", -14, 0)
end

-- What stands on the picture while no card does.
local function Nothing(row)
	local keys, later = Groups.PageKeys()
	local waits = 0
	for _, key in ipairs(keys) do waits = waits + (later[key] and 1 or 0) end
	if row.offered > 0 or Groups.Any() then return "" end
	return waits > 0 and waits == #keys and L["Ready the day you learn it."] or L["Turn on a card below, and it stands here."]
end

-- The buttons under the rows: Move on screen by itself with the two others under it, or all on
-- one line in a low window; one a line where the words are longer than that.
local function LayButtons(row, x, y, width)
	local m = Measures().stage
	local move, try, open = row.move, row.try, row.more
	local function Put(b, bx, by, w, h)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", row.frame, "TOPLEFT", bx, -by)
		b:SetSize(w, h)
	end
	local need = {}
	for i, b in ipairs({ move, try, open }) do need[i] = math.ceil(W.Measure(b.label)) + 24 end
	if not m.main and need[1] + need[2] + need[3] + 20 <= width then
		local side = math.max(70, need[2], need[3])
		if need[1] + 2 * side + 20 > width then side = nil end
		local t, o = side or need[2], side or need[3]
		Put(move, x, y, width - t - o - 20, 34)
		Put(try, x + width - t - o - 10, y, t, 34)
		Put(open, x + width - o, y, o, 34)
		return y + 34
	end
	local main = m.main or 34
	Put(move, x, y, width, main)
	y = y + main + 11
	local half = (width - 11) / 2
	if need[2] <= half and need[3] <= half then
		Put(try, x, y, half, 34)
		Put(open, x + half + 11, y, half, 34)
		return y + 34
	end
	Put(try, x, y, width, 34)
	Put(open, x, y + 45, width, 34)
	return y + 79
end

KIND.fightstage = {
	Build = function(row)
		row.flush = true
		row.pick, row.place = Part(row, "combatActionOrderPick"), Part(row, "combatActionPlace")
		row.news = Part(row, "combatActionNews")
		local function Arrow(name)
			return function(parent)
				local part = Part(row, "combatActionOrder" .. name)
				local b = W.Button(parent, "", function() if not W.Off(part) then W.Run(part) end end)
				b.part = part
				W.Tip(b, part)
				return b
			end
		end
		row.stage = Stage.New(row.frame, { locked = function() return W.Off(row.pick) end,
			pick = function(key) W.Commit(row.pick, key) end, left = Arrow("Left"), right = Arrow("Right") })
		local over = row.stage.frame
		row.offer = CreateFrame("Frame", nil, over)
		row.offer:SetFrameLevel(over:GetFrameLevel() + 8)
		W.Lifted(row.offer)
		-- One option, two faces: the gold button of the offer, and its way back, in whose place
		-- stands the way back from One row and Tidy up too.
		row.start = Press(row, row.offer, Part(row, "combatActionStart"))
		row.start.primary = true
		row.own_ = W.Wrapping(W.Text(row.offer, T.fonts.small, T.hint))
		row.own_:SetJustifyH("CENTER")
		row.own_:SetText(L["or pick your own below"])
		row.own_:SetPoint("TOP", row.start, "BOTTOM", 0, -5)
		row.undo = Part(row, "combatActionBack")
		row.back = ns.WindowUI.Words(over, "", T.gold, function() if not W.Off(row.back.part) then W.Run(row.back.part) end end)
		row.back.part = row.undo
		row.back:SetFrameLevel(over:GetFrameLevel() + 10)
		row.back:SetPoint("BOTTOMRIGHT", over, "BOTTOMRIGHT", -14, 12)
		Quick(row.back, function() return Bind().Text(row.back.part.item, "name"), Bind().Text(row.back.part.item, "desc") end)
		-- Said over the picture: that there is nothing on it yet, or, once, that the cards are a row.
		local front = CreateFrame("Frame", nil, over)
		front:SetFrameLevel(over:GetFrameLevel() + 9)
		front:SetAllPoints(over)
		row.says = W.Wrapping(W.Text(front, T.fonts.label, T.ink))
		row.says:SetJustifyH("CENTER")
		-- Under it, what the hand does there.
		row.hint = W.Text(row.frame, T.fonts.small, T.hint)
		row.hint:SetText(L["Drag your cards. Scroll to resize."])
		row.hint:SetJustifyH("CENTER")
		-- The panel, as a section's is: its name and a count in the bar, its rows, its buttons.
		row.panel = ns.WindowUI.Flow.Box(row.frame)
		row.head = W.Text(row.frame, T.fonts.large, T.heading)
		row.count = W.Text(row.frame, T.fonts.small, T.onClothSoft)
		row.count:SetWordWrap(false)
		row.inner, row.rows = {}, {}
		for i, one in ipairs(ROWS) do
			local r = W.Build(one[2], row.frame, Bind().Item("appearance.combatAction" .. one[1], { short = one[3] }, row.ctx))
			r.parentRow, r.ruled = row, true
			row.rows[i], row.inner[r.item.path] = r, r
			row[one[1]] = r
		end
		row.size = row.Size
		row.move, row.try = Press(row, row.frame, Part(row, "combatActionMove")), Press(row, row.frame, Part(row, "combatActionTry"))
		-- The page's one gold thing, once there is a card to move.
		row.move.primary = true
		row.try:HookScript("OnEnter", function() ns.Guard("options cards lit", Stage.Light, row.stage, true) end)
		row.try:HookScript("OnLeave", function() ns.Guard("options cards lit", Stage.Light, row.stage, false) end)
		row.more = W.Button(row.frame, L["More"], function() OpenMore(row) end)
		W.TipsWhileOff(row.more)
		Quick(row.more, function() return L["More"], L["The gap, how many cards stand on a line, and ways to tidy them."] end)
		row.frame:HookScript("OnShow", function() row.told = There(row.news) or nil end)
		-- What was started here is the player's own once the page is left, no group stays chosen, and
		-- what was new has been read.
		row.frame:HookScript("OnHide", function()
			Moments.KeepStart()
			Moments.KeepPlaces()
			Stage.Rest(row.stage)
			Groups.Choose(nil)
			local settings = row.told and Groups.Look()
			if settings then settings.news = nil end
			row.told = nil
		end)
	end,
	Refresh = function(row)
		if row.stage.held then return end
		row.group, row.grouped = Groups.Chosen(), Groups.Count() > 1
		local look, st = Groups.Look(), row.stage
		st.worded = look ~= nil and look.words == true
		st.resting = ns.db.profile.moments.cardsOff == true
		st.worn = Bind().Value(row.Frame.item) or "plain"
		row.head:SetText(Title())
		-- Those that can light, as the rail and the heading under it count them.
		local n = 0
		for key in pairs(Groups.at) do
			local entry = ns.caps.moments and ns.caps.moments.byKey[key]
			if (not row.group or Groups.at[key].group == row.group) and not (entry and not Moments.CanLight(entry.row)) then n = n + 1 end
		end
		row.count:SetText(n == 0 and "" or n == 1 and L["1 card"] or L["%d cards"]:format(n))
		for _, r in ipairs(row.rows) do r:Refresh() end
		-- Of all the groups: from the smallest card to the largest, which go by as much each.
		local low, high = Groups.Sizes()
		if row.grouped and not row.group and low ~= high and not row.size.box:HasFocus() then row.size.box:SetText(low .. "-" .. high) end
		Offer(row)
		local undo = There(row.undo)
		local back = undo or Moments.Started() ~= nil
		row.back.part = undo and row.undo or row.start.part
		row.back:SetShown(back)
		if back then
			row.back:Say(Name(row.back.part))
			row.back:SetEnabled(not W.Off(row.back.part))
		end
		row.hint:SetShown(Groups.Any() and not W.Off(row.move.part))
		row.says:SetText(There(row.news) and Name(row.news) or Nothing(row))
		PaintPress(row.move)
		PaintPress(row.try)
		for _, b in ipairs({ st.arrows.left, st.arrows.right }) do
			local off = W.Off(b.part)
			b:SetEnabled(not off)
			b.sign:SetAlpha(off and 0.4 or 1)
			W.ButtonLook(b)
		end
		row.more:SetEnabled(not W.Off(row.size))
		W.ButtonLook(row.more)
		if more and more:IsShown() then LayMore(row) end
		-- A setting of its own changed: the picture shows it at once.
		if row.width then row:Layout(row.width) end
	end,
	Layout = function(row, width)
		local m = Measures()
		local s = m.stage
		local wide = math.floor(width * s.share)
		local pad = ns.WindowUI.PANEL_PAD
		local x = wide + s.gap + pad
		local room = width - x - pad
		local middle = -m.headLine / 2
		local tw = math.ceil(W.Measure(row.head))
		local cw = (row.count:GetText() or "") ~= "" and math.ceil(W.Measure(row.count)) + 14 or 0
		row.head:ClearAllPoints()
		row.head:SetPoint("LEFT", row.frame, "TOPLEFT", x, middle)
		row.count:ClearAllPoints()
		row.count:SetPoint("RIGHT", row.frame, "TOPRIGHT", -pad, middle)
		row.count:SetShown(tw + cw + 8 <= room)
		-- The rows, each `more` over its least, and the buttons under them. Answers their foot.
		local function LayPanel(more)
			local y = m.headLine + 3
			for _, r in ipairs(row.rows) do
				r.fill = s.row + more
				local h = r:Layout(room)
				r.frame:ClearAllPoints()
				r.frame:SetPoint("TOPLEFT", row.frame, "TOPLEFT", x, -y)
				r.down = y
				y = y + h
			end
			return LayButtons(row, x, y + s.air, room) + pad - 2, y + s.air
		end
		-- What the page gives the row over its least goes to the picture, a little to the rows
		-- beside it, and the buttons stand at the panel's foot.
		local foot, at = LayPanel(0)
		local high = math.max(s.high, foot, math.min(s.high + s.more, row.fill or 0))
		local more = math.min(14, math.floor((high - foot) / #row.rows))
		if more > 0 then foot, at = LayPanel(more) end
		if high > foot then LayButtons(row, x, at + high - foot, room) end
		row.panel:ClearAllPoints()
		row.panel:SetPoint("TOPLEFT", row.frame, "TOPLEFT", wide + s.gap, 0)
		row.panel:SetSize(width - wide - s.gap, high)
		row.panel.Bar(m.headLine)
		row.stage.high = s.word
		row.stage.frame:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, 0)
		row.hint:SetWidth(wide)
		row.hint:ClearAllPoints()
		row.hint:SetPoint("BOTTOMLEFT", row.frame, "TOPLEFT", 0, -high)
		-- (With a card on it, the line under it says what the hand does there.)
		local tall = Groups.Any() and high - math.ceil(W.TextHeight(row.hint)) - 5 or high
		Stage.Paint(row.stage, wide, tall)
		LayOffer(row, wide, tall)
		-- Said where the offer would stand, or, once there are cards, over them.
		local none = row.offered > 0 or not Groups.Any()
		row.says:ClearAllPoints()
		if none then
			row.says:SetWidth(math.floor(wide * 0.5) - math.floor(tall * 0.17) - 20)
			row.says:SetPoint("RIGHT", row.stage.frame, "RIGHT", -20, 0)
		else
			row.says:SetWidth(math.min(W.NOTE_W, wide * 0.6))
			row.says:SetPoint("TOP", row.stage.frame, "TOP", 0, -12)
		end
		Stage.Bars(row.stage, not none)
		-- The ribbon of what More holds stands in it, before the word.
		local n = 0
		for _, part in ipairs(row.marks or {}) do
			if part.mark:IsShown() and row:PartOf(part.item.path) == row.more then
				part.mark:ClearAllPoints()
				-- (One for all of them.)
				part.mark:SetPoint("LEFT", row.more, "LEFT", 11, 0)
				part.mark:SetFrameLevel(row.more:GetFrameLevel() + 2)
				part.mark:SetShown(n == 0)
				n = n + 1
			end
		end
		row.more.labelX = n > 0 and 8 or 0
		row.more.label:SetPoint("CENTER", row.more, "CENTER", row.more.labelX, 0)
		return high
	end,
	Most = function() local s = Measures().stage return s.high + s.more end,
	Part = function(row, path)
		local name = path:match("combatAction(%a+)$")
		if row.inner[path] then
			local r = row.inner[path]
			return r.frame, r.down or 0
		end
		if name == "Move" then return row.move, 0 end
		if name == "Try" then return row.try, 0 end
		if name == "Gap" or name == "PerLine" or name == "OneRow" or name == "Tidy" or name == "Place" then return row.more, 0 end
		return row.stage.frame, 0
	end,
}

---------------------------------------------------------------------------
-- the cards to pick
---------------------------------------------------------------------------

local BOX_W, BOX_H, BOX_GAP = 48, 27, 12
-- Three columns from this width, and two under it or where a name has a word too long for three.
local THREE = 780
local limits

local function LimitText(item) return ("%d%%"):format(math.floor((tonumber(Bind().Value(item)) or 0) + 0.5)) end

-- What a tile's box shows, for the other cards that wait for the same thing.
local function Like(tile)
	local mine, out = tile.entry.limits[1], {}
	for _, other in ipairs(tile.parentRow.shown) do
		local theirs = not other.later and other.entry.limits[1]
		if theirs and mine.same and theirs.same == mine.same then out[#out + 1] = theirs end
	end
	return mine, out
end

-- One number for them all, written at once and the cards read again once.
local function SetAll(tile)
	if InCombatLockdown() then return end
	local mine, like = Like(tile)
	local m, value = ns.db.profile.moments, mine.read(mine.row)
	for _, limit in ipairs(like) do
		if type(m[limit.field]) ~= "table" then m[limit.field] = {} end
		m[limit.field][limit.row.key] = value
	end
	ns.Guard("combat action threshold", Moments.Refresh, Moments)
	ns.WindowUI.Refresh()
end

-- The button for that, while another of them stands at something else. Answers its height.
local function ForAll(tile, panel, y)
	local mine, like = Like(tile)
	local value, differs = mine.read(mine.row), false
	for _, limit in ipairs(like) do differs = differs or limit.read(limit.row) ~= value end
	local b = limits.all
	if not b then
		b = W.Button(panel, "", function() ns.Guard("options card limits", SetAll, limits.tile) end)
		limits.all = b
	end
	limits.tile = tile
	b:SetShown(#like > 1)
	if #like < 2 then return 0 end
	b:SetEnabled(differs)
	b.label:SetText(L["Use %d%% for every card like it"]:format(value))
	Fit(b.label, b.label:GetText(), 240, 17, 16, 15, 14, 13)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -y)
	b:SetSize(252, 28)
	W.ButtonLook(b)
	return 34
end

-- The sliders of one tile, on a small panel under its box.
local function OpenLimits(box)
	local tile = box.tile
	limits = limits or Over()
	local panel = limits.panel
	if not limits.title then
		limits.title = W.Text(panel, T.fonts.label, T.ink)
		limits.title:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -12)
		limits.title:SetWidth(252)
		limits.title:SetWordWrap(false)
	end
	for _, r in ipairs(limits.rows or {}) do r.frame:Hide() end
	limits.title:SetText(Moments.NameOf(tile.entry.key) or "")
	limits.rows = {}
	local y = 36
	for _, limit in ipairs(tile.entry.limits) do
		tile.sliders = tile.sliders or {}
		local r = tile.sliders[limit.path]
		if not r then
			r = W.Build("range", panel, Bind().Item(limit.path, { short = limit.short }, tile.parentRow.ctx))
			r.parentRow = tile.parentRow
			tile.sliders[limit.path] = r
		end
		r:Refresh()
		local h = r:Layout(252)
		r.frame:ClearAllPoints()
		r.frame:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -y)
		r.frame:Show()
		y = y + h + 6
		limits.rows[#limits.rows + 1] = r
	end
	y = y + ForAll(tile, panel, y)
	-- How far down the window the tile ends, as it is scrolled now.
	local UI = ns.WindowUI
	local at = UI.Where(tile.item.path)
	local low = (UI.view.top or 0) + (at and at.e.y or 0) + tile.down + tile:GetHeight() - (UI.view.scrollY or 0)
	OpenOver(limits, box, 280, y + 6, tile.last and "RIGHT" or "LEFT", low + y + 6 > UI.HEIGHT - 8)
end

local function TileClicked(tile)
	if W.Off(tile) then return end
	W.Apply(tile, not (Bind().Value(tile.item) == true))
end

local function Tile(row, entry)
	local b = CreateFrame("Button", nil, row.frame)
	b:RegisterForClicks("LeftButtonUp")
	b.parentRow, b.kind, b.entry = row, "part", entry
	b.wash = W.Solid(b, "BACKGROUND", nil, T.rowHover)
	b.wash:SetAllPoints(b)
	b.wash:Hide()
	b.rule = W.Solid(b, "BORDER", nil, T.rule)
	b.rule:SetHeight(1)
	b.rule:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
	b.rule:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("LEFT", b, "LEFT", 0, 0)
	W.Framed(b.icon)
	b.name = W.Wrapping(W.Text(b, T.fonts.label, T.ink))
	b.word = W.Wrapping(W.Text(b, T.fonts.small, T.hint))
	b.switch = W.Switch(b)
	b.switch:SetPoint("RIGHT", b, "RIGHT", 0, 0)
	local box = CreateFrame("Button", nil, b)
	b.box = box
	box.tile = b
	box:RegisterForClicks("LeftButtonUp")
	box:SetSize(BOX_W, BOX_H)
	box:SetPoint("RIGHT", b.switch, "LEFT", -BOX_GAP, 0)
	box.look = W.Field(box)
	box.text = W.Text(box, T.fonts.small, T.ink)
	box.text:SetPoint("CENTER", box, "CENTER", 0, 0)
	box:SetScript("OnClick", function(self) ns.Guard("options card limit", OpenLimits, self) end)
	box:SetScript("OnEnter", function(self) W.FieldLook(self.look, "hover") end)
	box:SetScript("OnLeave", function(self) W.FieldLook(self.look, nil) end)
	Quick(box, function()
		return Bind().Text(b.entry.limitItem, "name"), Bind().Text(b.entry.limitItem, "desc")
	end)
	b:SetScript("OnClick", function(self) ns.Guard("options card tile", TileClicked, self) end)
	W.TipsWhileOff(b)
	Quick(b, function()
		local desc = Bind().Text(b.item, "desc")
		if b.cannot then desc = desc .. "\n\n" .. L["Not on this client: the game hides it in a fight"] end
		return b.nameText, desc, Told(b.entry.key)
	end)
	b:HookScript("OnEnter", function(self) self.wash:SetShown(not self.off) end)
	b:HookScript("OnLeave", function(self) self.wash:Hide() end)
	b:HookScript("OnMouseDown", function() GameTooltip:Hide() end)
	return b
end

-- What stands on a tile now. `later`: its spell is still to be learned; `cannot`: this
-- client hides what it waits for.
local function PaintTile(b, later, cannot)
	local entry = b.entry
	b.item, b.later, b.cannot = later and entry.laterItem or entry.item, later, cannot
	b.off = W.Off(b)
	local on = Bind().Value(b.item) == true
	-- All of them at rest while the switch over them is off, what was picked still to be seen.
	local rest = cannot or ns.db.profile.moments.cardsOff == true
	b.lit = on and not later and not rest
	b.icon:SetTexture((Face(entry.key)))
	b.icon:SetDesaturated(not b.lit)
	b.icon:SetAlpha(b.lit and 1 or 0.6)
	b.nameText = Moments.NameOf(entry.key) or entry.key
	b.name:SetText(b.nameText)
	W.TextColour(b.name, b.lit and T.ink or T.inkSoft)
	-- Why it is grey where it is, else what lights it.
	b.word:SetText(later and L["Not learned yet"] or cannot and L["The game hides this in a fight."] or Card.WhenOf(entry.row))
	W.TextColour(b.word, T.hint)
	W.SwitchLook(b.switch, on, b.off or rest and not cannot)
	-- Its limit is set once it is learned.
	local limit = entry.limits[1]
	b.box:SetShown(limit ~= nil and not cannot)
	if limit then
		b.box:SetEnabled(not later)
		b.box:SetAlpha(b.lit and 1 or 0.5)
		b.box.text:SetText(later and ("%d%%"):format(limit.read(limit.row)) or LimitText(entry.limitItem))
	end
end

-- How wide the widest word of its name and of the line under it is.
local function Longest(b)
	local most = 0
	for _, fs in ipairs({ b.name, b.word }) do
		local text = fs:GetText() or ""
		fs:SetWidth(0)
		for word in text:gmatch("[^ ]+") do
			fs:SetText(word)
			most = math.max(most, math.ceil(W.Measure(fs)))
		end
		fs:SetText(text)
	end
	return most
end

-- The room the words of a tile have in one `w` wide.
local function WordRoom(b, w, icon)
	return w - icon - 13 - W.SWITCH_W - 12 - (b.box:IsShown() and BOX_W + BOX_GAP or 0)
end

local function LayTile(b, w, h, icon)
	b:SetSize(w, h)
	b.icon:SetSize(icon, icon)
	local room = WordRoom(b, w, icon)
	b.name:SetWidth(room)
	b.word:SetWidth(room)
	local words = math.ceil(W.TextHeight(b.name)) + W.UNDER + math.ceil(W.TextHeight(b.word))
	b.name:ClearAllPoints()
	b.name:SetPoint("TOPLEFT", b, "TOPLEFT", icon + 13, -math.floor((h - words) / 2))
	b.word:ClearAllPoints()
	b.word:SetPoint("TOPLEFT", b.name, "BOTTOMLEFT", 0, -W.UNDER)
	return words
end

-- The tiles in their order: the learned ones by what lights them, the most urgent first and
-- those of one word together, whether they are on or off, so none moves as it is switched;
-- then what is still to be learned; then what can never light on this client.
local function Order(row)
	local out, later, known, never = {}, {}, {}, {}
	for _, entry in ipairs(row.entries) do
		if not Moments.CanLight(entry.row) then
			local learned = not Bind().Hidden(entry.item)
			if learned or entry.laterItem and not Bind().Hidden(entry.laterItem) then never[#never + 1] = { entry, not learned } end
		elseif not Bind().Hidden(entry.item) then
			known[#known + 1] = { row = entry.row, needs = ns.Sense.NeedSet(entry.row), entry = entry }
		elseif entry.laterItem and not Bind().Hidden(entry.laterItem) then
			later[#later + 1] = entry
		end
	end
	for _, slot in ipairs(Groups.ByReason(known)) do out[#out + 1] = slot.entry end
	return out, later, never
end

-- How the tiles stand at a width: how many columns, how wide each, the icon, and the least one
-- is high with all its words.
local function Grid(row, width)
	local m = Measures()
	local icon, gap = m.stage.tile, m.stage.col
	local cols = width >= THREE and 3 or 2
	local w
	while true do
		w = math.floor((width - (cols - 1) * gap) / cols)
		local fits = true
		for _, b in ipairs(row.shown) do fits = fits and Longest(b) <= WordRoom(b, w, icon) end
		if fits or cols == 1 then break end
		cols = cols - 1
	end
	local least = icon + 10
	for _, b in ipairs(row.shown) do least = math.max(least, LayTile(b, w, m.fold, icon) + 16) end
	return cols, w, gap, icon, least
end

KIND.fighttiles = {
	Build = function(row)
		row.entries, row.byPath, row.tiles = {}, {}, {}
		for _, action in ipairs(row.item.layout.actions or {}) do
			local entry = { key = action.key, row = action.row, limits = action.limits }
			entry.item = Bind().Item(action.path, {}, row.ctx)
			entry.laterItem = Bind().Item(action.path .. "Later", {}, row.ctx)
			entry.limitItem = action.limits[1] and Bind().Item(action.limits[1].path, {}, row.ctx) or nil
			row.entries[#row.entries + 1] = entry
			row.byPath[action.path], row.byPath[action.path .. "Later"] = entry, entry
			for _, limit in ipairs(action.limits) do row.byPath[limit.path] = entry end
		end
	end,
	Refresh = function(row)
		local known, later, never = Order(row)
		row.shown = {}
		for _, b in pairs(row.tiles) do b:Hide() end
		local function Show(entry, waits, cannot)
			local b = row.tiles[entry] or Tile(row, entry)
			row.tiles[entry] = b
			PaintTile(b, waits, cannot)
			b:Show()
			row.shown[#row.shown + 1] = b
		end
		for _, entry in ipairs(known) do Show(entry, false) end
		for _, entry in ipairs(later) do Show(entry, true) end
		for _, each in ipairs(never) do Show(each[1], each[2], true) end
		-- The panel over the page follows what was set on it.
		if limits and limits:IsShown() then
			for _, r in ipairs(limits.rows or {}) do r:Refresh() end
		end
	end,
	-- Down the first column, then the next: those that light for one reason stand together.
	Layout = function(row, width)
		local cols, w, gap, icon, least = Grid(row, width)
		local lines = math.max(1, math.ceil(#row.shown / cols))
		local high = math.max(least, (row.fill or 0) / lines)
		for i, b in ipairs(row.shown) do
			local col, line = math.floor((i - 1) / lines), (i - 1) % lines
			local top, foot = math.floor(line * high + 0.5), math.floor((line + 1) * high + 0.5)
			b.down, b.last = top, col == cols - 1
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", row.frame, "TOPLEFT", col * (w + gap), -top)
			LayTile(b, w, foot - top, icon)
		end
		-- The ribbon of a changed limit stands before its box, any other in the gutter.
		for _, part in ipairs(row.marks or {}) do
			local b = part.mark:IsShown() and row:PartOf(part.item.path)
			if b then
				local box = part.item.path:find("Health$") or part.item.path:find("Mana$")
				part.mark:ClearAllPoints()
				if box then part.mark:SetPoint("RIGHT", b.box, "LEFT", -1, 0) else part.mark:SetPoint("LEFT", b, "LEFT", -15, 0) end
			end
		end
		return math.floor(lines * high + 0.5)
	end,
	-- As many of the page's rows as there are lines, so they grow with the page (WindowFlow.lua).
	Cells = function(row, width)
		local cols, _, _, _, least = Grid(row, width)
		local lines = math.max(1, math.ceil(#row.shown / cols))
		return { { h = lines * least, most = lines * math.max(least, Measures().foldMost), spans = lines, kind = "row" } }
	end,
	Part = function(row, path)
		local entry = row.byPath[path]
		local b = entry and row.tiles[entry]
		if b and b:IsShown() then return b, b.down end
		return nil
	end,
}

-- For the pictures and the scenarios: the two panels over the page.
ns.Moments.Page = {
	Limits = function() return limits end,
	More = function() return more end,
	Frames = function() return frames end,
	Title = Title, OpenLimits = OpenLimits, OpenMore = OpenMore, OpenFrames = OpenFrames,
}
