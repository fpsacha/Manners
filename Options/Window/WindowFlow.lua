-- Manners -- options window: how a page lies (DESIGN.md, "How the page fills any window").
--
-- A page is a list of bands, one under the other. A band is one column over the whole width,
-- or two equal halves whose rows are shared: row n at the left and row n at the right are
-- equally high. A section is a panel: a ground a little lighter than the page, one fine line round
-- it, and a bar of the cloth's red with its name at the left and its switch, its count or its link
-- at the right. One with neighbours takes a half with them (UI.ColumnBreaks says where the halves
-- are cut); one alone deals its rows over both. A fold is a panel that is shut; folds stand two by
-- two, and one that is opened takes the whole width with its settings under it.
--
-- Everything is laid at its least height first; what the window has over goes to the rows, then
-- to the cards, then to the room over the headings, each up to its most, and what is still over
-- stays at the foot of the page. Only then is anything put in its place.
--
-- Nothing here asks the model anything: WindowPage.lua judges and reads the rows, and hands
-- over which sections show, what a fold says of itself and which part is off.

local _, ns = ...
local L = ns.L
local UI = ns.WindowUI
local W = ns.WindowWidgets
local T = W.Theme
local C = UI.C

local Flow = {}
UI.Flow = Flow

-- A half is never narrower than this: below two of them the page is one column.
local MIN_HALF = 380
-- One step in, for a choice that belongs to the switch over it.
local INDENT = 22
-- From a panel's line to what stands in it, which is the gutter of the ribbons too, and under its
-- last row; from its bar to its first row.
local PAD, PANEL_FOOT, BAR_FOOT = 16, 1, 3
UI.PANEL_PAD = PAD
-- Over a panel, from and to; between a page's untitled parts; over and under what is no row (a
-- note, a run of buttons, a long box).
local HEAD_GAP, HEAD_GAP_MOST, PART_GAP, AIR = 18, 22, 12, 6
-- Under a row of picture cards.
local CARD_AIR = 10
-- And from a heading to the cards under it.
local CARD_DOWN = 9
local RULE_GAP = 14

-- What the paint under way is laid by: the page's left edge, its width, the room between the
-- halves, one half's width, and the measures of the window's size (UI.Measures).
local x0, wide, between, half, M
-- The share of the width the first of two halves has on a page that says so (the layout's
-- `split`); its sections name the half they stand in (`half`).
local split
-- Whether the first heading of a page of changed settings has been laid; nil on any other page.
local led

-- How many columns a page of this width has.
function UI.ColumnsFor(width)
	return (tonumber(width) or 0) >= 2 * MIN_HALF + UI.Measures().columns and 2 or 1
end

function UI.Columns() return UI.ColumnsFor(UI.PageWidth()) end

---------------------------------------------------------------------------
-- the page's rows, in the order they stand
---------------------------------------------------------------------------

-- The rows of the page under way, { h, most, kind }, and the cells that stand in them.
local rows, cells

local function Row(h, most, kind)
	rows[#rows + 1] = { h = h, most = most or h, kind = kind }
	return #rows
end

local function Gap(least, most) if #rows > 0 then Row(least, most, "gap") end end

-- What a row that holds several things grows as.
local RANK = { gap = 1, card = 2, row = 3 }

-- How many of the page's rows a cell takes: one, but for a tall thing (a box of many lines, a
-- picture) beside other rows, which stands over as many of them as it is high.
local function Spans(cell, alone)
	if cell.spans then return cell.spans end
	if alone or cell.kind == "row" or cell.kind == "gap" or cell.kind == "title" or cell.kind == "card" or cell.h <= 1.6 * W.LINE then return 1 end
	return math.ceil(cell.h / W.LINE)
end

-- One band: a list of cells for each of its columns, laid in rows they share.
local function Band(...)
	local columns = { ... }
	local base = #rows
	for c, column in ipairs(columns) do
		local n = base
		for _, cell in ipairs(column) do
			local spans = Spans(cell, #columns == 1)
			cell.x, cell.w = (cell.x or x0 + (c - 1) * (half + between)) + (cell.inset or 0), cell.w or half
			cell.column, cell.from, cell.to = c, n + 1, n + spans
			cells[#cells + 1] = cell
			for _ = 1, spans do
				n = n + 1
				local row = rows[n] or rows[Row(0)]
				row.h = math.max(row.h, cell.h / spans)
				if RANK[cell.kind] and RANK[cell.kind] >= (RANK[row.kind] or 0) then
					row.most, row.kind = math.max(row.kind == cell.kind and row.most or 0, (cell.most or cell.h) / spans), cell.kind
				end
				row.most = math.max(row.most, row.h)
			end
		end
	end
	-- Two panels side by side end on one line: the last of the shorter half goes down to the other's foot.
	if #columns == 2 then
		for _, column in ipairs(columns) do
			local last = column[#column]
			if last and last.panel then last.panel.foot = #rows end
		end
	end
end

-- The rows in the order they get what the window has over.
local ORDER = { "row", "card", "gap" }

local function Fill(room)
	rows.least = 0
	for _, row in ipairs(rows) do rows.least = rows.least + row.h end
	room = room - rows.least
	for _, kind in ipairs(ORDER) do
		local want = 0
		for _, row in ipairs(rows) do if row.kind == kind then want = want + row.most - row.h end end
		if room <= 0 then return end
		if want > 0 then
			local share, given = math.min(1, room / want), 0
			for _, row in ipairs(rows) do
				if row.kind == kind then
					local more = math.floor((row.most - row.h) * share)
					row.h, given = row.h + more, given + more
				end
			end
			room = room - given
		end
	end
end

---------------------------------------------------------------------------
-- cells: one row, a run of buttons, a heading, a fold
---------------------------------------------------------------------------

-- A row's own frame put on the page: its place kept for the scroll, the search and the ribbon.
local function Put(e, x, y, w, h)
	e.x, e.y, e.h = x, y, h
	local frame = e.row.frame
	frame:SetSize(w, math.max(1, h))
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", UI.view.child, "TOPLEFT", x, -y)
	frame:Show()
end

local function Usable(e) return e.visible and e.row ~= nil end

-- How far in a row starts: `indent = true` one step, `indent = 2` two (a
-- choice that belongs to a switch which is itself indented).
local function Level(e)
	local n = e.layout.indent
	return not n and 0 or n == true and 1 or tonumber(n) or 1
end

-- A setting that belongs to the one over it has a thin line at its left, as long as its row, so
-- that those of one switch hang on one line.
local function Thread(e, level, over, high)
	local line = e.thread
	if level == 0 then
		if line then line:Hide() end
		return
	end
	local frame = e.row.frame
	if not line then
		line = W.Solid(frame, "BORDER", nil, T.thread)
		line:SetWidth(2)
		e.thread = line
	end
	line:ClearAllPoints()
	line:SetPoint("TOPLEFT", frame, "TOPLEFT", 7 - INDENT, over)
	line:SetHeight(math.max(1, high))
	line:Show()
end

local function RowCell(e, width)
	local row, dx = e.row, Level(e) * INDENT
	row.fill = nil
	-- How high its row may grow, where it is not a plain settings row.
	local grown = row.Grown and row:Grown() or M.rowMost
	local h = math.ceil(row:Layout(width - dx) or 20)
	-- One of the page's rows, with a hairline at its foot: as high as its neighbour.
	if row.lined then
		return { h = h, most = math.max(h, grown), kind = "row", w = width, place = function(x, y, w, high)
			row.fill = high
			Put(e, x + dx, y, w - dx, row:Layout(w - dx))
			Thread(e, Level(e), 0, high)
		end }
	end
	-- A row of picture cards has a most of its own.
	local most = row.Most and row:Most() or nil
	local headed = e.kind ~= "cards" and e.kind ~= "voice" or e.sec.title == nil
	local air, under = most and (headed and 0 or CARD_DOWN) or AIR, most and CARD_AIR or AIR
	-- (One that is a part of the page by itself, with its own air: the Fight page's screen.)
	if row.flush then air, under = 0, 0 end
	return { h = h + air + under, most = most and most + air + under, kind = most and "card" or "loose", w = width, place = function(x, y, w, high)
		if most then
			row.fill = high - air - under
			h = row:Layout(w - dx)
		end
		-- In the middle of a row it has to itself, at the top of several.
		local down = not most and high <= 1.6 * W.LINE and math.floor((high - h) / 2) or air
		Put(e, x + dx, y + down, w - dx, h)
		Thread(e, Level(e), down, high)
	end }
end

local function NaturalWidth(e)
	local w = e.row.NaturalWidth and e.row:NaturalWidth()
	return type(w) == "number" and w or math.huge
end

-- A run of buttons (the layout's `buttons`): the shown ones left to right at their own widths,
-- a gap between, onto the next line where the width runs out.
local ROW_GAP = 6
local function ButtonsCell(list, width)
	local parts, line, at, y, tallest = {}, {}, 0, 0, 0
	local dx = Level(list[1]) * INDENT
	width = width - dx
	-- A note level with the buttons it stands beside.
	local function Settle()
		for _, p in ipairs(line) do p.y = p.y + math.floor((tallest - p.h) / 2) end
		line = {}
	end
	for _, e in ipairs(list) do
		local w = math.min(NaturalWidth(e), width)
		if at > 0 and at + w > width then
			Settle()
			y, at, tallest = y + tallest + ROW_GAP, 0, 0
		end
		e.row.fill = nil
		local p = { e = e, x = at, y = y, w = w, h = math.ceil(e.row:Layout(w) or 20) }
		at = at + w + T.gap
		parts[#parts + 1], line[#line + 1] = p, p
		tallest = math.max(tallest, p.h)
	end
	Settle()
	local h = y + tallest
	return { h = h + 2 * AIR, kind = "loose", w = width + dx, place = function(x, top, _, high)
		local down = high <= 1.6 * W.LINE and math.floor((high - h) / 2) or AIR
		for _, p in ipairs(parts) do
			Put(p.e, x + dx + p.x, top + down + p.y, p.w, p.h)
			Thread(p.e, p.x == 0 and p.y == 0 and Level(p.e) or 0, down, high)
		end
	end }
end

-- A warning and the button that mends it, at the right end of its words.
local function WarnCell(note, press, width)
	local bw = NaturalWidth(press)
	local w = width - bw - 24
	if w < 200 then return nil end
	local h = math.max(math.ceil(note.row:Layout(w)), math.ceil(press.row:Layout(bw)))
	return { h = h + 2 * AIR, kind = "loose", w = width, place = function(x, y, _, high)
		local nh = note.row:Layout(w)
		Put(note, x, y + math.floor((high - nh) / 2), w, nh)
		Put(press, x + width - bw, y + math.floor((high - T.button) / 2), bw, T.button)
	end }
end

---------------------------------------------------------------------------
-- panels
---------------------------------------------------------------------------

-- The ground, the line and the bar of a section. They are drawn on the page itself, under every
-- row; the frame they hang on draws nothing.
local GROUND, EDGE, CLOTH = { 0.200, 0.145, 0.160 }, { 0.420, 0.318, 0.290 }, { 0.392, 0.125, 0.204 }

local function BuildBox(child)
	local box = CreateFrame("Frame", nil, child)
	box:EnableMouse(false)
	box.head = CreateFrame("Frame", nil, box)
	box.head:SetPoint("TOPLEFT", box, "TOPLEFT", 1, -1)
	box.head:SetPoint("TOPRIGHT", box, "TOPRIGHT", -1, -1)
	box.ground = W.Slice(box, "BACKGROUND", 1, "Fill", 7, nil, nil, nil, child)
	box.ground:Tint(GROUND)
	box.bar = W.Slice(box.head, "BACKGROUND", 2, "Fill", 7, nil, nil, nil, child)
	box.bar:Tint(CLOTH)
	box.line = W.Slice(box, "BORDER", 1, "Line", 7, nil, nil, nil, child)
	box.line:Tint(EDGE)
	box.parts = { box.ground, box.bar, box.line }
	return box
end

-- The same for a row that draws a panel of its own (the Fight page's).
function Flow.Box(parent)
	local box = BuildBox(parent)
	function box.Bar(high) box.head:SetHeight(math.max(1, high - 1)) end
	return box
end

local function HideBox(sec)
	if not sec.box then return end
	sec.box:Hide()
	for _, part in ipairs(sec.box.parts) do part:Hide() end
end

-- `p`: { sec, x, w, bar (how high its bar is, none without a name), top, bottom }, the last two found
-- as its cells are placed.
local function LayBox(p)
	local box = p.sec.box
	if not box then
		box = BuildBox(UI.view.child)
		p.sec.box = box
	end
	box:ClearAllPoints()
	box:SetPoint("TOPLEFT", UI.view.child, "TOPLEFT", p.x, -p.top)
	box:SetSize(p.w, p.bottom - p.top + PANEL_FOOT)
	box:Show()
	box.ground:Show()
	box.line:Show()
	box.head:SetHeight(math.max(1, (p.bar or 1) - 1))
	box.bar:SetShown(p.bar ~= nil)
end

local function Panel(sec, x, w) return { sec = sec, x = x, w = w } end

-- The cells of a panel, a step in from its line.
local function In(p, list)
	for _, cell in ipairs(list) do
		cell.panel = p
		cell.inset = cell.inset or PAD
	end
	return list
end

local function HideTitle(sec)
	if sec.beside then sec.beside:Hide() end
	if sec.title then
		sec.title:Hide()
		sec.rule:Hide()
		sec.wash:Hide()
	end
end

-- A heading: its words in a panel's bar, and the part's own switch at the right where it has one
-- there (the layout's `head`). Words too long for one line take a second one. The one over a
-- page's folds has no panel (none given): a hairline beside it.
local function TitleCell(sec, width, p)
	local title = sec.title
	title:SetText(UI.SectionText(sec))
	local head = sec.head and Usable(sec.head) and sec.head or nil
	local room = head and width - math.max(W.SWITCH_W, head.row.link and head.row:NaturalWidth() or 0) - 16 or width
	-- Or words of its own at that end: a count, or a link (the layout's `aside`).
	local says, press
	local less
	if sec.def.aside then says, press, less = sec.def.aside() end
	-- Over the changed settings alone, in the first heading: the way to those of every page.
	local leads = led == false
	if leads then says, press, less, led = L["Everything I changed: %d"]:format(#UI.AllChanged()), UI.ShowChanged, nil, true end
	-- (Beside the switch, where there is one; short words where the long ones have no room.)
	local far = head and W.SWITCH_W + 14 or 0
	if says then
		if not sec.beside then
			sec.beside = UI.Words(UI.view.child, "", T.inkSoft, function(b) if b.press then b.press() end end)
		end
		sec.beside.press = press
		sec.beside:EnableMouse(press ~= nil)
		sec.beside:Say(says, press and T.gold or T.onClothSoft)
		if less and width - far - sec.beside:GetWidth() - 60 < UI.TextWidth(title, 16) then sec.beside:Say(less, T.onClothSoft) end
		room = width - far - sec.beside:GetWidth() - 16
		if leads then UI.view.everything = sec.beside end
	elseif sec.beside then
		sec.beside:Hide()
	end
	local tw = math.ceil(UI.TextWidth(title, 16)) + 1
	local tall = M.headLine
	title:SetWordWrap(tw > room)
	if tw > room then
		tw = room
		title:SetWidth(tw)
		tall = tall - 16 + math.ceil(W.TextHeight(title))
	end
	if p then p.bar = tall end
	return { h = tall + BAR_FOOT, kind = "title", w = width, sec = sec, place = function(x, y, w, high)
		local child, rule = UI.view.child, sec.rule
		if sec.button then sec.button:Hide() end
		sec.y = y
		local middle = -(y + tall / 2)
		title:SetWidth(tw)
		title:ClearAllPoints()
		title:SetPoint("LEFT", child, "TOPLEFT", x, middle)
		title:Show()
		rule:ClearAllPoints()
		rule:SetPoint("LEFT", child, "TOPLEFT", x + tw + RULE_GAP, middle - 3)
		rule:SetPoint("RIGHT", child, "TOPLEFT", x + room, middle - 3)
		rule:SetShown(not p and tw + RULE_GAP + 24 < room)
		if says then
			sec.beside:ClearAllPoints()
			sec.beside:SetPoint("RIGHT", child, "TOPLEFT", x + w - far + 2, middle)
			sec.beside:Show()
		end
		sec.wash:ClearAllPoints()
		sec.wash:SetPoint("TOPLEFT", child, "TOPLEFT", x - PAD, -y)
		sec.wash:SetSize(w + 2 * PAD, tall)
		if head then
			head.row.fill = tall
			-- Its row runs under the words of the heading, for the ribbon before them.
			head.row.frame:SetFrameLevel(child:GetFrameLevel() + 3)
			Put(head, x, y, w, head.row:Layout(w))
		end
	end }
end

-- Marks the cells of a section, so that the first of them placed says where it stands.
local function Of(sec, list)
	for _, cell in ipairs(list) do cell.sec = sec end
	return list
end

---------------------------------------------------------------------------
-- folds
---------------------------------------------------------------------------

-- The icon's picture as the last judge read it (WindowPage.lua, Judge), dimmed while every
-- control of the section is greyed out. A game icon has a border of its own baked in and is
-- cropped as a row's is; the addon's own art fills its square.
local function PaintIcon(tex, sec)
	local icon = sec.iconTex
	tex:SetTexture(icon)
	if type(icon) == "string" and icon:find("^Interface\\AddOns\\") then
		tex:SetTexCoord(0, 1, 0, 1)
	else
		tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	end
	tex:SetDesaturated(sec.iconDim and true or false)
	tex:SetAlpha(sec.iconDim and 0.55 or 1)
end

-- Reset on a fold that names what it puts back (Layout.lua, `reset`), before the caret as a
-- row's stands before its control: there while the pointer is on a fold that was changed. A
-- press on it does not open or shut the fold.
local function FoldReset(sec, b)
	local link = CreateFrame("Button", nil, b)
	link.text = W.Text(link, T.fonts.small, T.gold)
	link.text:SetPoint("CENTER", link, "CENTER", 0, 0)
	link.text:SetText(L["Reset"])
	link:SetSize(math.ceil(W.Measure(link.text)) + 12, 24)
	link:SetPoint("RIGHT", b, "RIGHT", -(28 + PAD + (sec.head and W.SWITCH_W + 10 or 0)), 0)
	link:SetScript("OnClick", UI.Guarded(function() ns.OptionsPage.ResetFields(sec.page, sec.def.reset) end))
	-- The fold stays lit under it: it is part of it.
	link:SetScript("OnEnter", UI.Guarded(function(self)
		b.Lit(true)
		W.TextColour(self.text, T.ink)
	end))
	link:SetScript("OnLeave", UI.Guarded(function(self)
		b.Lit(false)
		W.TextColour(self.text, T.gold)
	end))
	link:Hide()
	return link
end

-- A fold: a row with an icon, its name, one line that says how it stands, and a caret.
function Flow.FoldButton(sec, child)
	local b = CreateFrame("Button", nil, child)
	b.hover = W.Solid(b, "BACKGROUND", nil, T.rowHover)
	b.hover:SetAllPoints()
	b.hover:Hide()
	-- It runs from line to line of its panel, and its words are a step in as a row's are.
	b.chevron = W.Glyph(b, "caret", 18)
	b.chevron:SetPoint("RIGHT", b, "RIGHT", -PAD, 0)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetPoint("LEFT", b, "LEFT", PAD, 0)
	W.Framed(b.icon)
	b.label = W.Text(b, T.fonts.label, T.ink)
	b.label:SetWordWrap(false)
	b.summary = W.Text(b, T.fonts.small, T.hint)
	-- The ribbon of what was changed in it, in the gutter as a row's.
	b.dot = CreateFrame("Button", nil, b)
	b.dot:SetSize(9, 18)
	b.dot:SetHitRectInsets(-3, -3, -4, -4)
	b.dot:SetPoint("LEFT", b, "LEFT", 4, 0)
	W.Picture(b.dot, "ARTWORK", 1, "Ribbon"):SetAllPoints()
	function b.Lit(on)
		on = on or b:IsMouseOver() == true
		b.hover:SetShown(on)
		if b.reset then b.reset:SetShown(on and (b.count or 0) > 0) end
	end
	b.dot:SetScript("OnEnter", UI.Guarded(function(self)
		b.Lit(true)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(L["%d changed in here."]:format(b.count or 0), 1, 1, 1, true)
		GameTooltip:Show()
	end))
	b.dot:SetScript("OnLeave", UI.Guarded(function()
		b.Lit(false)
		GameTooltip:Hide()
	end))
	if sec.def.reset then b.reset = FoldReset(sec, b) end
	b:SetScript("OnClick", UI.Guarded(function() UI.ToggleFold(sec) end))
	b:SetScript("OnEnter", UI.Guarded(function() b.Lit(true) end))
	b:SetScript("OnLeave", UI.Guarded(function() b.Lit(false) end))
	b:Hide()
	return b
end

-- Its words at a width; answers how tall they are.
local ICON_GAP, CARET = 12, 28
local function FoldWords(sec, width)
	local b, size = sec.button, M.foldIcon
	b.count = sec.changes or 0
	b.dot:SetShown(b.count > 0 and not UI.SectionOpen(sec))
	-- One that stands among the settings of the part before it (`asRow`) is a row like them: its
	-- name, and how it stands before the caret.
	if sec.def.asRow then
		b.icon:Hide()
		b.summary:SetText(sec.saysShort or sec.says or "")
		b.summary:SetWidth(math.ceil(W.Measure(b.summary)) + 2)
		b.label:SetText(UI.SectionText(sec))
		b.label:SetWidth(width - CARET - math.ceil(W.Measure(b.summary)) - 16)
		return math.ceil(W.TextHeight(b.label))
	end
	local x = sec.iconTex and size + ICON_GAP or 0
	b.icon:SetShown(sec.iconTex ~= nil)
	b.icon:SetSize(size, size)
	if sec.iconTex then PaintIcon(b.icon, sec) end
	local room = width - x - CARET - (sec.head and Usable(sec.head) and W.SWITCH_W + 14 or 0)
	b.label:SetText(UI.SectionText(sec))
	b.label:SetWidth(room)
	local says, short = sec.says or "", sec.saysShort
	b.summary:SetWidth(room)
	b.summary:SetText(says)
	if short and W.Measure(b.summary) > room then b.summary:SetText(short) end
	b.textX = x
	return math.ceil(W.TextHeight(b.label)) + W.UNDER + math.ceil(W.TextHeight(b.summary))
end

local function FoldCell(sec, width, p)
	local words = FoldWords(sec, width)
	local row = sec.def.asRow
	local least = math.max(row and M.row or M.fold, words + 2 * AIR)
	-- Open, it is the bar of what is under it.
	local mine = p ~= nil and not row and UI.SectionOpen(sec)
	return { h = least, most = math.max(least, row and M.rowMost or M.foldMost), kind = "row", w = width, sec = sec, place = function(x, y, w, high)
		local b = sec.button
		HideTitle(sec)
		sec.y = y
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", UI.view.child, "TOPLEFT", x - PAD, -y)
		b:SetSize(w + 2 * PAD, high)
		if mine then p.bar = high end
		W.TextColour(b.label, mine and T.heading or T.ink)
		W.TextColour(b.summary, mine and T.onClothSoft or T.hint)
		local top = (high - words) / 2
		b.label:ClearAllPoints()
		b.label:SetPoint("TOPLEFT", b, "TOPLEFT", PAD + (row and 0 or b.textX), -top)
		b.summary:ClearAllPoints()
		if row then
			b.summary:SetPoint("RIGHT", b, "RIGHT", -CARET - PAD, 0)
		else
			b.summary:SetPoint("TOPLEFT", b.label, "BOTTOMLEFT", 0, -W.UNDER)
		end
		-- Pointing down when shut, up when open.
		local open = UI.SectionOpen(sec)
		b.open = open
		W.SetGlyph(b.chevron, "caret")
		if open then b.chevron:SetTexCoord(0, 1 / 8, 1, 0) end
		b:Show()
		b.Lit(false)
		-- Its own switch, before the caret: turned without opening it.
		local head = sec.head
		if head and Usable(head) then
			head.row.fill = high
			head.row.frame:SetFrameLevel(b:GetFrameLevel() + 3)
			Put(head, x, y, w - CARET, head.row:Layout(w - CARET))
			if head.row.mark then head.row.mark:Hide() end
		end
	end }
end

---------------------------------------------------------------------------
-- a part that is off
---------------------------------------------------------------------------

-- What the part would do while its switch, in its heading, is off (the layout's `off`):
-- a picture, a sentence and the button that works all the same. Over the whole width the
-- picture has the left half and the words the right; in a half they stand under it.
local OFF_H, OFF_HALF_H = 100, 150

local function OffCell(sec, width)
	local off = sec.def.off
	local f = sec.offPart
	if not f then
		f = CreateFrame("Frame", nil, UI.view.child)
		f:SetFrameLevel(UI.view.child:GetFrameLevel() + 3)
		f.art = ns.WindowPictures.New(f)
		f.art:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
		f.says = W.Wrapping(W.Text(f, T.fonts.label, T.inkSoft))
		sec.offPart = f
	end
	local press = off.press and UI.Where(off.press)
	press = press and Usable(press.e) and press.e or nil
	local two = UI.ColumnsFor(width) == 2
	local half = two and math.floor((width - between) / 2) or width
	local h = two and OFF_H or OFF_HALF_H
	-- One whose cards stay where they are has the sentence alone.
	if not off.picture then
		f.art:Hide()
		f.says:SetText(type(off.says) == "function" and off.says() or off.says)
		f.says:SetWidth(math.min(W.NOTE_W, width))
		h = math.ceil(W.TextHeight(f.says))
		return { h = h + 2 * AIR, kind = "loose", w = width, place = function(x, y)
			f:SetSize(width, h)
			f:ClearAllPoints()
			f:SetPoint("TOPLEFT", UI.view.child, "TOPLEFT", x, -y - AIR)
			f.says:ClearAllPoints()
			f.says:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
			f:Show()
		end }
	end
	-- Under the picture the words have as many lines as they need.
	if not two then
		f.says:SetText(type(off.says) == "function" and off.says() or off.says)
		f.says:SetWidth(math.min(W.NOTE_W, width))
		h = math.max(h, OFF_H + math.ceil(W.TextHeight(f.says)) + 14 + (press and T.button or 0))
	end
	return { h = h + 2 * AIR, kind = "loose", w = width, place = function(x, y, w, high)
		y = y + AIR
		f:SetSize(w, h)
		f:ClearAllPoints()
		f:SetPoint("TOPLEFT", UI.view.child, "TOPLEFT", x, -y)
		f:Show()
		f.art:Draw(off.picture, two and half or math.min(w, half))
		f.says:SetText(type(off.says) == "function" and off.says() or off.says)
		f.says:ClearAllPoints()
		local bw = press and NaturalWidth(press) or 0
		local left = two and half + between or 0
		-- The button at the end of the words, or under them where that leaves them no room.
		local beside = press ~= nil and w - left - bw - 24 >= 220
		f.says:SetWidth(math.min(W.NOTE_W, w - left - (beside and bw + 24 or 0)))
		if not two then
			f.says:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 8)
		elseif press and not beside then
			f.says:SetPoint("TOPLEFT", f, "TOPLEFT", left, -10)
		else
			f.says:SetPoint("LEFT", f, "LEFT", left, 0)
		end
		if press then
			press.row:Layout(bw)
			Put(press, beside and x + w - bw or x + left, y + (beside and two and (h - T.button) / 2 or h - T.button), bw, T.button)
		end
	end }
end

local function IsOff(sec)
	return sec.isOff == true and (sec.def.off.when ~= nil or Usable(sec.head)) and not UI.Flat()
end

---------------------------------------------------------------------------
-- a section's rows, put together
---------------------------------------------------------------------------

-- Fields of one `match` are as wide as the widest of them, so that two questions one under the
-- other line up in any language; those of a section line up while none of them is so wide that
-- the others would be stretched for it.
local FIELDS = { select = true, input = true, multiselect = true }
local MATCH_MOST = 240

local function MatchFields(sec)
	local widest = {}
	for _, e in ipairs(sec.entries) do
		local tag = e.layout.match or FIELDS[e.kind] and "section" or nil
		local need = e.row and e.row.fieldNeed or 0
		if tag and Usable(e) and (e.layout.match or need <= MATCH_MOST) then widest[tag] = math.max(widest[tag] or 0, need) end
	end
	for _, e in ipairs(sec.entries) do
		local tag = e.layout.match or FIELDS[e.kind] and "section" or nil
		if tag and e.row then e.row.matchField = widest[tag] end
	end
end

-- What stands in half a page; anything else (a gallery, a table, a box of many lines) has the
-- whole width of a section that is alone.
local NARROW = { toggle = true, select = true, range = true, input = true, color = true, keybinding = true,
	number = true, multiselect = true, submenu = true, description = true, execute = true, order = true, never = true }

-- The section's shown rows as units, one or a run of buttons each: { list, level, kind }. What
-- is not shown is put away.
local function Units(sec)
	local out, i = {}, 1
	local list = sec.entries
	MatchFields(sec)
	local off = IsOff(sec)
	if sec.offPart then sec.offPart:Hide() end
	while i <= #list do
		local e = list[i]
		if not Usable(e) or e == sec.head or off and e.path == sec.def.off.press then
			if e.row and e ~= sec.head then e.row.frame:Hide() end
			if e.row and e == sec.head and not Usable(e) then e.row.frame:Hide() end
			i = i + 1
		elseif e.layout.buttons then
			local run = {}
			while list[i] and list[i].layout.buttons do
				if Usable(list[i]) then run[#run + 1] = list[i] elseif list[i].row then list[i].row.frame:Hide() end
				i = i + 1
			end
			out[#out + 1] = { list = run, level = Level(run[1]), kind = "buttons" }
		else
			local after = list[i + 1]
			local mended = e.layout.warn and after and after.layout.mends and Usable(after)
			out[#out + 1] = { list = mended and { e, after } or { e }, level = Level(e), kind = mended and "warn" or e.kind }
			i = i + (mended and 2 or 1)
		end
	end
	if off then
		-- Under the cards, over a row that still counts for something else.
		local at = #out + 1
		for k = #out, 1, -1 do if out[k].kind ~= "voice" then at = k end end
		table.insert(out, sec.def.off.picture and #out + 1 or at, { kind = "off", level = 0, list = {} })
	end
	return out
end

-- How many rows stand in the other half, for a cell that goes by them (Flow.Run).
local shared = 1

local function CellsOf(sec, unit, width)
	if unit.kind == "off" then return { OffCell(sec, width) } end
	if unit.kind == "buttons" then return { ButtonsCell(unit.list, width) } end
	if unit.kind == "warn" then
		local cell = WarnCell(unit.list[1], unit.list[2], width)
		if cell then return { cell } end
	end
	local out = {}
	for _, e in ipairs(unit.list) do
		-- One that takes several of the page's rows says so itself, and what follows it.
		if e.row.Cells then
			e.row.fill = nil
			for i, cell in ipairs(e.row:Cells(width, shared)) do
				cell.w = width
				if i == 1 then
					cell.place = function(x, y, w, high)
						e.row.fill = high
						Put(e, x, y, w, e.row:Layout(w))
					end
				end
				out[#out + 1] = cell
			end
		else
			out[#out + 1] = RowCell(e, width)
		end
	end
	return out
end

local function PutAway(sec)
	for _, e in ipairs(sec.entries) do if e.row then e.row.frame:Hide() end end
	if sec.offPart then sec.offPart:Hide() end
end

-- Whether a section has a heading here.
-- (One whose row draws the heading itself, beside a picture, has its name for the links alone.)
local function Titled(sec) return sec.title ~= nil and not sec.def.drawn and not UI.AsFold(sec) end

-- Whether it is a panel: one with a name, a fold, or a nameless one of settings. Pictures and
-- notes that stand by themselves are none, nor what the window adds under a page.
local PLAIN = { toggle = true, select = true, range = true, input = true, submenu = true, multiselect = true }
local function Boxed(sec)
	if sec.def.box ~= nil then return sec.def.box end
	if UI.AsFold(sec) or Titled(sec) then return true end
	if sec.def.drawn or sec.chrome then return false end
	for _, e in ipairs(sec.entries) do if Usable(e) and PLAIN[e.kind] then return true end end
	return false
end

-- All of a section in one column, `x` from the page's edge where it is not the column's own.
local function Column(sec, width)
	local p = Boxed(sec) and Panel(sec, nil, width) or nil
	local inner = p and width - 2 * PAD or width
	local out = {}
	if UI.AsFold(sec) then
		if not UI.SectionOpen(sec) then PutAway(sec) end
		out[1] = FoldCell(sec, inner, p)
	else
		if Titled(sec) then out[1] = TitleCell(sec, inner, p) end
		for _, unit in ipairs(Units(sec)) do
			for _, cell in ipairs(CellsOf(sec, unit, inner)) do out[#out + 1] = cell end
		end
	end
	return p and In(p, Of(sec, out)) or Of(sec, out)
end

local function Height(list)
	local h = 0
	for _, cell in ipairs(list) do h = h + cell.h end
	return h
end

-- Units dealt over the two halves of a panel, a switch never parted from what is indented under it
-- nor a row from the note under it. A switch with more under it than half of all there is stands
-- over the two halves of its own.
local MANY = 4
local function Deal(sec, units, p)
	if #units == 0 then return end
	local inset = p and PAD or 0
	local half = math.floor((wide - 2 * inset - between) / 2)
	local blocks, least = {}, math.huge
	for _, unit in ipairs(units) do least = math.min(least, unit.level) end
	for _, unit in ipairs(units) do
		if #blocks == 0 or unit.level <= least and unit.kind ~= "description" then blocks[#blocks + 1] = {} end
		table.insert(blocks[#blocks], unit)
	end
	-- One switch by itself has the whole width: no control stands in the middle of a panel.
	if #blocks == 1 and #units == 1 and p then
		return Band(In(p, Of(sec, CellsOf(sec, units[1], wide - 2 * PAD))))
	end
	local heights, parts, all = {}, {}, 0
	for i, block in ipairs(blocks) do
		parts[i] = {}
		for _, unit in ipairs(block) do
			for _, cell in ipairs(CellsOf(sec, unit, half)) do table.insert(parts[i], cell) end
		end
		heights[i] = Height(parts[i])
		all = all + heights[i]
	end
	for i, block in ipairs(blocks) do
		if #block > MANY and heights[i] > all / 2 then
			local before, under, after = {}, {}, {}
			for k, other in ipairs(blocks) do
				for n, unit in ipairs(other) do
					if k < i or k == i and n == 1 then before[#before + 1] = unit
					elseif k == i then under[#under + 1] = unit
					else after[#after + 1] = unit end
				end
			end
			Deal(sec, before, p)
			Deal(sec, under, p)
			return Deal(sec, after, p)
		end
	end
	local cut = UI.ColumnBreaks(heights, 2)[2] or #blocks + 1
	local columns = { {}, {} }
	for i, part in ipairs(parts) do
		local c = i < cut and 1 or 2
		for _, cell in ipairs(part) do
			cell.x, cell.inset, cell.panel, cell.w = x0 + inset + (c - 1) * (half + between), 0, p, cell.w or half
			table.insert(columns[c], cell)
		end
	end
	Band(Of(sec, columns[1]), Of(sec, columns[2]))
end

-- The rows of a section that has the page's width to itself, in its panel where it has one.
local function Alone(sec, p)
	local inner = p and wide - 2 * PAD or wide
	local function Across(list)
		if #list == 0 then return end
		if p then In(p, list) end
		Band(Of(sec, list))
	end
	if half == wide then
		local list = {}
		for _, unit in ipairs(Units(sec)) do
			for _, cell in ipairs(CellsOf(sec, unit, inner)) do list[#list + 1] = cell end
		end
		return Across(list)
	end
	local column = math.floor((inner - between) / 2)
	local units = {}
	local function Out()
		Deal(sec, units, p)
		units = {}
	end
	for _, unit in ipairs(Units(sec)) do
		local narrow = NARROW[unit.kind] or unit.kind == "buttons" or false
		if narrow and unit.kind == "buttons" then
			local w = 0
			for _, e in ipairs(unit.list) do w = w + NaturalWidth(e) + T.gap end
			narrow = w - T.gap <= column
		end
		-- A note over the rows is read across them; one after a row belongs to it.
		if unit.kind == "description" and #units == 0 and unit.level == 0 then narrow = false end
		if narrow then
			units[#units + 1] = unit
		else
			Out()
			Across(CellsOf(sec, unit, inner))
		end
	end
	Out()
end

---------------------------------------------------------------------------
-- a page: begun, its sections in order, and finished
---------------------------------------------------------------------------

-- `m` gets how many columns the page has.
function Flow.Begin(m)
	M = UI.Measures()
	led = nil
	if UI.changedOnly == m.id then led = false end
	split = m.page.split
	x0, wide, between = M.x, UI.PageWidth(), M.columns
	for _, sec in ipairs(m.sections) do Flow.HideBox(sec) end
	W.LINE = M.row
	rows, cells = {}, {}
	m.columns = UI.ColumnsFor(wide)
	half = m.columns == 2 and math.floor((wide - between) / 2) or wide
end

local function Before(sec) if Boxed(sec) then Gap(HEAD_GAP, HEAD_GAP_MOST) else Gap(sec.def.close and 0 or PART_GAP) end end

-- A section over the page's whole width, with the folds that are the last rows of it.
function Flow.Whole(sec, rest)
	Before(sec)
	local p = Boxed(sec) and Panel(sec, x0, wide) or nil
	local inner = p and wide - 2 * PAD or wide
	if UI.AsFold(sec) then
		Band(In(p, Of(sec, { FoldCell(sec, inner, p) })))
		if UI.SectionOpen(sec) then Alone(sec, p) else PutAway(sec) end
	else
		if Titled(sec) then Band(In(p, { TitleCell(sec, inner, p) })) end
		Alone(sec, p)
	end
	for _, fold in ipairs(rest or {}) do
		Band(In(p, Of(fold, { FoldCell(fold, inner, p) })))
		if UI.SectionOpen(fold) then Alone(fold, p) else PutAway(fold) end
	end
end

-- Two halves of unequal width, each section in the one it names; a fold among them stands at the
-- end of its half, and opened has its settings under both.
local function Uneven(run)
	local first = math.floor((wide - between) * split)
	local widths, at = { first, wide - between - first }, { x0, x0 + first + between }
	Before(run[1])
	local columns, opened = { {}, {} }, {}
	-- The second first: a list in the first goes by how many rows stand beside it.
	for side = 2, 1, -1 do
		for _, sec in ipairs(run) do
			if (sec.def.half or 1) == side then
				local cells = Column(sec, widths[side])
				if UI.AsFold(sec) and UI.SectionOpen(sec) then opened[#opened + 1] = sec end
				if #columns[side] > 0 then
					table.insert(columns[side], { h = HEAD_GAP, most = HEAD_GAP_MOST, kind = "gap", x = at[side], w = widths[side], place = function() end })
				end
				for _, cell in ipairs(cells) do
					cell.x, cell.w = at[side], widths[side] - 2 * (cell.inset or 0)
					if cell.panel then cell.panel.x = at[side] end
					table.insert(columns[side], cell)
				end
			end
		end
		shared = 0
		for _, cell in ipairs(columns[side]) do if cell.kind == "row" then shared = shared + 1 end end
	end
	shared = 1
	Band(columns[1], columns[2])
	for _, sec in ipairs(opened) do
		Gap(HEAD_GAP)
		sec.under = sec.under or {}
		Alone(sec, Panel(sec.under, x0, wide))
	end
end

-- Sections beside each other: in order, each whole, the first half filled first.
function Flow.Run(run)
	-- (A fold that is a row stays with the part it ends.)
	local parts = {}
	for _, sec in ipairs(run) do
		if #parts > 0 and sec.def.asRow and UI.AsFold(sec) then
			local part = parts[#parts]
			part.rest = part.rest or {}
			table.insert(part.rest, sec)
		else
			parts[#parts + 1] = { sec = sec }
		end
	end
	if #parts == 1 or half == wide then
		for _, part in ipairs(parts) do Flow.Whole(part.sec, part.rest) end
		return
	end
	if split then return Uneven(run) end
	Before(run[1])
	local lists, heights = {}, {}
	for i, part in ipairs(parts) do
		lists[i] = Column(part.sec, half)
		local p = lists[i][1] and lists[i][1].panel
		for _, fold in ipairs(part.rest or {}) do
			local cells = In(p, Of(fold, { FoldCell(fold, half - 2 * PAD, p) }))
			if UI.SectionOpen(fold) then
				for _, unit in ipairs(Units(fold)) do
					for _, cell in ipairs(In(p, Of(fold, CellsOf(fold, unit, half - 2 * PAD)))) do cells[#cells + 1] = cell end
				end
			else
				PutAway(fold)
			end
			for _, cell in ipairs(cells) do table.insert(lists[i], cell) end
		end
		heights[i] = Height(lists[i]) + HEAD_GAP
	end
	local cut = UI.ColumnBreaks(heights, 2)[2]
	local columns = { {}, {} }
	for i, list in ipairs(lists) do
		local c = i < cut and 1 or 2
		local column, boxed = columns[c], list[1] and list[1].panel
		if boxed then boxed.x = x0 + (c - 1) * (half + between) end
		if #column > 0 then
			column[#column + 1] = { h = boxed and HEAD_GAP or PART_GAP, most = boxed and HEAD_GAP_MOST or PART_GAP,
				kind = "gap", place = function() end }
		end
		for _, cell in ipairs(list) do column[#column + 1] = cell end
	end
	Band(columns[1], columns[2])
end

-- Folds, two by two, under one heading where the page has one for them (`caption`); an open
-- one over the whole width, its settings under it.
function Flow.Folds(run, caption)
	if caption then
		Gap(HEAD_GAP, HEAD_GAP_MOST)
		Band({ TitleCell(caption, wide) })
	else
		Gap(HEAD_GAP, HEAD_GAP_MOST)
	end
	local waiting, any
	local function Out()
		if waiting then
			if any then Gap(PART_GAP + PANEL_FOOT) end
			any = true
			Band(waiting[1], waiting[2])
		end
		waiting = nil
	end
	for _, sec in ipairs(run) do
		if UI.SectionOpen(sec) then
			Out()
			if any then Gap(PART_GAP + PANEL_FOOT) end
			any = true
			local p = Panel(sec, x0, wide)
			Band(In(p, Of(sec, { FoldCell(sec, wide - 2 * PAD, p) })))
			Alone(sec, p)
		else
			local list = Column(sec, half)
			list[1].panel.x = x0 + (waiting and half + between or 0)
			if waiting then
				waiting[2] = list
				Out()
			else
				waiting = { list, {} }
				if half == wide then
					waiting[2] = nil
					Out()
				end
			end
		end
	end
	Out()
end

-- How far down the page goes with everything at its least, from `top`.
function Flow.Least(top)
	return top + (rows.least or 0) + PANEL_FOOT
end

-- Everything put in its place, from `top` down, in a window with `room` for it. Answers the y
-- under the last of it.
function Flow.Finish(top, room)
	Fill(room - top - PANEL_FOOT)
	local at = { top }
	for i, row in ipairs(rows) do at[i + 1] = at[i] + row.h end
	local seen, panels = {}, {}
	for _, cell in ipairs(cells) do
		local sec, y = cell.sec, at[cell.from]
		local p = cell.panel
		if p then
			if not p.top then panels[#panels + 1] = p end
			p.top, p.bottom = math.min(p.top or y, y), math.max(p.bottom or 0, at[cell.to + 1])
		end
		if sec then
			if not seen[sec] then sec.column, sec.left, sec.width, sec.top = cell.column, cell.x - x0, cell.w, y end
			if seen[sec] and seen[sec] ~= cell.column then sec.column, sec.left, sec.width = 1, p and PAD or 0, p and wide - 2 * PAD or wide end
			seen[sec] = seen[sec] or cell.column
		end
		cell.place(cell.x, y, cell.w, at[cell.to + 1] - y)
	end
	for _, p in ipairs(panels) do
		if p.foot then p.bottom = math.max(p.bottom, at[p.foot + 1]) end
		LayBox(p)
	end
	return at[#at] + (#panels > 0 and PANEL_FOOT or 0)
end

---------------------------------------------------------------------------
-- headings, built
---------------------------------------------------------------------------

-- The panels of the last paint, put away before the next.
function Flow.HideBox(sec)
	HideBox(sec)
	if sec.under then HideBox(sec.under) end
end

function Flow.SectionTitle(sec, child)
	sec.title = W.Text(child, T.fonts.large, T.heading, "ARTWORK")
	sec.title:Hide()
	sec.rule = W.HeadRule(child)
	sec.rule:Hide()
	-- Where a link down the page has just led (UI.JumpTo).
	sec.wash = UI.Solid(child, "BACKGROUND", T.flash, 4)
	sec.wash:Hide()
end

function Flow.HideSection(sec)
	HideTitle(sec)
	Flow.HideBox(sec)
	if sec.button then sec.button:Hide() end
	if sec.offPart then sec.offPart:Hide() end
	for _, e in ipairs(sec.entries or {}) do
		if e.row then e.row.frame:Hide() end
	end
end
