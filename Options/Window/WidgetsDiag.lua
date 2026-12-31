-- Manners -- options window: the Diagnostics page's own pieces.
--
-- THE HERO (`diaghero`, a composite of what holds the prompt back, Mark this
-- moment with its key and Report a bug) is drawn over every tab. Left: Right
-- now, a lamp (green working, amber held, red broken), the headline and the line
-- (Page.DiagState, which reads the launcher's state), the five things a prompt
-- needs in order with the one that stops it lit and the later ones not reached,
-- and under them the button that mends it. Right: Something went wrong? in two
-- numbered steps: the key to mark the moment, beside it a button that marks it
-- now; Report a bug, which makes its own full check-up. Everything on it is
-- a plain frame of the window; a press runs the same control the old page had
-- (nothing here casts, speaks or changes the prompt).
--
-- THE TABS' PIECES: `diagfacts` (the client in one line), `diagbuffs` (a table
-- of every buff, from ns.LeadRows and the capability probe), `diagruler` (how
-- far a passer-by can be), `diagerrors` and `diagclean` (the errors this
-- session, or the word that there are none), `diagseg` (Full check-up or Short
-- summary over the report's box, with Select all and Run it again).

local _, ns = ...
local L = ns.L
local W = ns.WindowWidgets
local T, KIND = W.Theme, W.KIND

local function Bind() return ns.WindowBind end
local function Page() return ns.OptionsPage end

-- The lamp's three colours. Gold stays the window's selection.
local TONE = {
	ok = { 0.502, 0.878, 0.502 },
	warn = { 1, 0.78, 0.30 },
	bad = { 1, 0.42, 0.38 },
}
local CHECK = "Interface\\Buttons\\UI-CheckBox-Check"
local GAP = 14

local function Hex(c)
	return ("%02x%02x%02x"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5),
		math.floor(c[3] * 255 + 0.5))
end

local function Part(row, kind, item)
	if not item then return nil end
	local sub = W.Build(kind, row.frame, item)
	sub.parentRow = row
	return sub
end

local function Wrapped(parent, font, c)
	return W.Wrapping(W.Text(parent, font, c))
end

-- A line of text laid at x, y in `width`; answers its height.
local function Put(fs, parent, x, y, width)
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
	fs:SetWidth(math.max(1, width))
	return math.ceil(W.TextHeight(fs))
end

local function Pressed(fn)
	return function() ns.Guard("options diagnostics", fn) end
end

---------------------------------------------------------------------------
-- the hero
---------------------------------------------------------------------------

local PAD, NODE = 18, 28
local HELP_MIN, HELP_MAX, SIDE_BY_SIDE = 300, 420, 720

local function Node(f)
	local n = CreateFrame("Frame", nil, f)
	n:SetSize(NODE, NODE)
	n.fill = W.Solid(n, "BACKGROUND", -1, T.field)
	n.fill:SetAllPoints(n)
	n.edges = W.Border(n, T.fieldEdge)
	n.mark = W.Text(n, T.fonts.label, T.ink)
	n.mark:SetPoint("CENTER", n, "CENTER", 0, 0)
	n.mark:SetJustifyH("CENTER")
	n.mark:SetWordWrap(false)
	n.tick = n:CreateTexture(nil, "ARTWORK")
	n.tick:SetTexture(CHECK)
	n.tick:SetSize(NODE - 4, NODE - 4)
	n.tick:SetPoint("CENTER", n, "CENTER", 0, 0)
	return n
end

local function Badge(f)
	local b = CreateFrame("Frame", nil, f)
	b:SetSize(24, 24)
	b.edges = W.Border(b, T.fieldEdge)
	b.text = W.Text(b, T.fonts.normalSmall, T.ink)
	b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.text:SetJustifyH("CENTER")
	return b
end

KIND.diaghero = {
	Build = function(row)
		local f = row.frame
		local parts = {}
		for _, path in ipairs((row.item.layout or {}).ids or {}) do
			parts[tostring(path):match("([^.]+)$")] = Bind().Item(path, {}, row.ctx)
		end
		row.parts = parts
		row.well = W.Solid(f, "BACKGROUND", -3, T.well)
		row.well:SetAllPoints(f)
		row.edges = W.Border(f, T.rule)
		row.split = W.Solid(f, "BORDER", 0, T.rule)
		-- Left: the verdict.
		row.lamp = W.Solid(f, "ARTWORK", 0, TONE.ok)
		row.lamp:SetSize(12, 12)
		row.over = W.Text(f, T.fonts.normalSmall, T.hint)
		row.over:SetWordWrap(false)
		row.head = Wrapped(f, T.fonts.large, T.ink)
		row.line = Wrapped(f, T.fonts.label, T.inkSoft)
		row.road = W.Solid(f, "BORDER", 0, T.rule)
		row.road:SetHeight(2)
		row.nodes = {}
		for i = 1, 5 do
			local n = {}
			n.node = Node(f)
			n.name = Wrapped(f, T.fonts.small, T.ink)
			n.name:SetJustifyH("CENTER")
			n.word = Wrapped(f, T.fonts.disabledSmall, T.hint)
			n.word:SetJustifyH("CENTER")
			row.nodes[i] = n
		end
		row.fix = W.Button(f, "", Pressed(function()
			if row.S and row.S.run then row.S.run() end
		end))
		row.fix.primary = true
		-- Right: two steps.
		row.helpTitle = Wrapped(f, T.fonts.large, T.ink)
		row.helpIntro = Wrapped(f, T.fonts.normalSmall, T.hint)
		row.steps = {}
		local function Step(title, text)
			local s = { badge = Badge(f), title = Wrapped(f, T.fonts.label, T.ink),
				text = Wrapped(f, T.fonts.normalSmall, T.hint) }
			s.title:SetText(title)
			s.text:SetText(text)
			row.steps[#row.steps + 1] = s
			return s
		end
		row.markStep = Step(L["Mark this moment"],
			L["Press your key the instant it happens, even in a fight. The report keeps what Manners saw then."])
		row.bugStep = Step(L["Report it"],
			L["A window with a link that opens the issue on GitHub, filled in, and the report to paste."])
		-- The key is the game's own binding row, built whole: its button is the
		-- keycap, and clicking it waits for a key as it does anywhere.
		row.key = Part(row, "keybinding", parts.markKey)
		if row.key then
			row.key.label:Hide()
			row.key.frame:SetFrameLevel(f:GetFrameLevel() + 2)
		end
		row.setKey = W.Button(f, L["Set key"], Pressed(function()
			local b = row.key and row.key.button
			local click = b and b:GetScript("OnClick")
			-- Up before the press: a box not shown can take no key.
			if click then
				row.key.frame:Show()
				click(b, "LeftButton")
			end
		end))
		W.ButtonLabel(row.setKey, L["Set key"])
		-- Without a key, for what has just happened.
		row.markNow = W.Button(f, parts.markNow and Bind().Text(parts.markNow, "name") or "", Pressed(function()
			if parts.markNow then Bind().Run(parts.markNow) end
		end))
		W.ButtonLabel(row.markNow, row.markNow.label:GetText())
		row.bug = W.Button(f, L["Report a bug"], Pressed(function()
			if parts.reportBug then Bind().Run(parts.reportBug) end
		end))
		W.ButtonLabel(row.bug, L["Report a bug"])
	end,
	Refresh = function(row)
		local S = Page().DiagState()
		row.S = S
		local tone = TONE[S.tone] or TONE.ok
		W.Colour(row.lamp, tone)
		row.over:SetText(L["Right now"])
		row.head:SetText(S.head or "")
		-- What the button is about, where no step stops the prompt (S.note), is said here:
		-- the button stands under this line with no words of its own.
		row.line:SetText(S.note and ((S.line or "") .. " " .. S.note) or S.line or "")
		for i, n in ipairs(row.nodes) do
			local mark, colour, word = tostring(i), T.dim, L["Not reached"]
			n.node.tick:Hide()
			if S.stop == 0 or i < S.stop then
				mark, colour, word = "", TONE.ok, S.words[i]
				if S.idle and i == 5 then mark, colour = "...", TONE.warn end
				n.node.tick:SetShown(mark == "")
				W.Colour(n.node.tick, TONE.ok)
			elseif i == S.stop then
				mark = S.tone == "bad" and "x" or "!"
				colour, word = TONE[S.tone], S.short
			end
			n.node.mark:SetText(mark)
			W.TextColour(n.node.mark, colour)
			W.BorderColour(n.node.edges, (i == S.stop) and colour or ((S.stop == 0 or i < S.stop) and colour or T.fieldOff))
			n.name:SetText(S.steps[i])
			W.TextColour(n.name, (S.stop ~= 0 and i > S.stop) and T.dim or T.ink)
			n.word:SetText(word or "")
			W.TextColour(n.word, (i == S.stop) and colour or T.hint)
		end
		local fix = S.label ~= nil and S.run ~= nil
		row.fix:SetShown(fix)
		if fix then
			W.ButtonLabel(row.fix, S.label)
			W.ButtonLook(row.fix)
		end
		row.helpTitle:SetText(L["Something went wrong?"])
		-- Without a key to bind (a client that cannot) the first step is away.
		local keyed = row.key ~= nil and not ns.WindowUI.Hidden(row.parts.markKey)
		row.keyed = keyed
		row.helpIntro:SetText(keyed and L["Two steps, and the report has all it needs."] or "")
		if row.key then
			row.key:Refresh()
			row.setKey:SetShown(keyed)
			row.setKey:SetEnabled(not row.key.off)
			local bound = Bind().Value(row.key.item)
			row.bound = type(bound) == "string" and bound ~= ""
			W.ButtonLabel(row.setKey, row.bound and L["Change key"] or L["Set key"])
			W.ButtonLook(row.setKey)
		else
			row.setKey:Hide()
		end
		row.markStep.badge:SetShown(keyed)
		row.markStep.title:SetShown(keyed)
		row.markStep.text:SetShown(keyed)
		row.markNow:SetShown(keyed and row.parts.markNow ~= nil)
		local n = 0
		for _, s in ipairs(row.steps) do
			if s ~= row.markStep or keyed then
				n = n + 1
				s.badge.text:SetText(tostring(n))
			end
		end
	end,
	Layout = function(row, width)
		local f = row.frame
		local sideBySide = width >= SIDE_BY_SIDE
		local helpW = sideBySide and math.min(HELP_MAX, math.max(HELP_MIN, math.floor(width * 0.40))) or width
		local mainW = sideBySide and (width - helpW) or width
		-- Left.
		local x0, inner = PAD, math.max(120, mainW - 2 * PAD)
		local y = PAD
		row.lamp:ClearAllPoints()
		row.lamp:SetPoint("TOPLEFT", f, "TOPLEFT", x0, -(y + 28))
		local tx = x0 + 26
		local tw = inner - 26
		y = y + Put(row.over, f, tx, y, tw) + 2
		y = y + Put(row.head, f, tx, y, tw) + 6
		y = y + Put(row.line, f, tx, y, tw) + GAP + 6
		-- The five, one column each.
		local colW = inner / 5
		local top, tall = y, 0
		for i, n in ipairs(row.nodes) do
			local cx = x0 + (i - 0.5) * colW
			n.node:ClearAllPoints()
			n.node:SetPoint("TOP", f, "TOPLEFT", cx, -top)
			local h1 = Put(n.name, f, cx - colW / 2 + 2, top + NODE + 6, colW - 4)
			local h2 = Put(n.word, f, cx - colW / 2 + 2, top + NODE + 6 + h1 + 1, colW - 4)
			tall = math.max(tall, NODE + 6 + h1 + 1 + h2)
		end
		row.road:ClearAllPoints()
		row.road:SetPoint("TOPLEFT", f, "TOPLEFT", x0 + colW / 2, -(top + NODE / 2 - 1))
		row.road:SetWidth(math.max(1, colW * 4))
		y = top + tall + GAP
		-- What mends it, level with the headline that says what is wrong.
		if row.fix:IsShown() then
			row.fix:ClearAllPoints()
			row.fix:SetPoint("TOPLEFT", f, "TOPLEFT", tx, -(y + 4))
			y = y + 4 + T.control + GAP
		end
		local mainH = y + PAD - GAP
		-- Right.
		local hx, hy = sideBySide and (mainW + PAD) or PAD, sideBySide and PAD or (mainH + PAD)
		local hi = math.max(120, helpW - 2 * PAD)
		hy = hy + Put(row.helpTitle, f, hx, hy, hi) + 4
		hy = hy + Put(row.helpIntro, f, hx, hy, hi) + 10
		local text = hi - 34
		-- The keycap once there is a key to show on it, or while one is waited for.
		local cap = row.keyed and (row.bound or W.Capturing() == row.key) or false
		if row.key then row.key.frame:SetShown(cap) end
		for _, s in ipairs(row.steps) do
			if s.badge:IsShown() then
				s.badge:ClearAllPoints()
				s.badge:SetPoint("TOPLEFT", f, "TOPLEFT", hx, -hy)
				local h = Put(s.title, f, hx + 34, hy + 2, text) + 4
				h = h + Put(s.text, f, hx + 34, hy + 2 + h, text) + 6
				local control = 0
				if s == row.markStep then
					-- Left to right, and onto another line where the column runs out.
					local x, line, left = 0, 0, hx + 34
					control = T.button
					local function Beside(frame, w)
						if x > 0 and x + w > text then
							x, line = 0, line + T.button + 6
							control = line + T.button
						end
						frame:ClearAllPoints()
						frame:SetPoint("TOPLEFT", f, "TOPLEFT", left + x, -(hy + 2 + h + line))
						x = x + w + 8
					end
					if cap then
						local kw = math.min(text, math.max(90, math.ceil(W.Measure(row.key.button.text)) + 24))
						Beside(row.key.frame, kw)
						row.key.frame:SetSize(kw, T.button)
						row.key.button:ClearAllPoints()
						row.key.button:SetPoint("TOPLEFT", row.key.frame, "TOPLEFT", 0, 0)
						row.key.button:SetSize(kw, T.button)
					end
					Beside(row.setKey, row.setKey:GetWidth())
					if row.markNow:IsShown() then Beside(row.markNow, row.markNow:GetWidth()) end
				else
					row.bug:ClearAllPoints()
					row.bug:SetPoint("TOPLEFT", f, "TOPLEFT", hx + 34, -(hy + 2 + h))
					control = T.button
				end
				hy = hy + 2 + h + control + 12
			end
		end
		local helpH = hy + PAD - 12
		local total = sideBySide and math.max(mainH, helpH) or helpH
		row.split:ClearAllPoints()
		if sideBySide then
			row.split:SetPoint("TOPLEFT", f, "TOPLEFT", mainW, -1)
			row.split:SetSize(1, total - 2)
			row.split:Show()
		else
			row.split:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -mainH)
			row.split:SetSize(width - 2, 1)
			row.split:Show()
		end
		return total
	end,
	Natural = function() return 420 end,
}

---------------------------------------------------------------------------
-- the client in one line
---------------------------------------------------------------------------

KIND.diagfacts = {
	Build = function(row)
		row.text = Wrapped(row.frame, T.fonts.small, T.ink)
		row.text:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, 0)
		if row.text.SetSpacing then row.text:SetSpacing(3) end
	end,
	Refresh = function(row)
		local parts = {}
		for _, fact in ipairs(Page().ClientFacts()) do
			parts[#parts + 1] = ("|cff%s%s|r |cff%s%s|r"):format(Hex(T.hint), fact[1], Hex(T.ink), fact[2])
		end
		row.text:SetText(table.concat(parts, "     "))
	end,
	Layout = function(row, width)
		row.text:SetWidth(width)
		return math.ceil(W.TextHeight(row.text)) + 4
	end,
	Natural = function(row) return 300 end,
}

---------------------------------------------------------------------------
-- the table of buffs
---------------------------------------------------------------------------

local COLS = { 0.25, 0.10, 0.13, 0.09, 0.14, 0.15, 0.14 }
local ROW_H, ICON = 40, 24

local function Cell(row)
	local c = W.Wrapping(W.Text(row.frame, T.fonts.small, T.ink))
	return c
end

local function Heads()
	return { L["Buff"], L["Learned"], L["Sees who has it"], L["Lasts"], L["Topped up at"],
		L["In a raid or dungeon"], L["Outside your group"] }
end

local function Seconds(n)
	if n == nil then return "" end
	return ns.TimeText(n)
end

-- The words of one row's cells.
local function Words(d)
	local cells = {}
	if d.own then
		cells[2] = L["Your own buff"]
	else
		cells[2] = d.known and L["Yes"] or L["No"]
		cells[3] = d.readable and L["Yes"] or L["No"]
	end
	if d.never then
		cells[4] = d.lasts and Seconds(d.lasts) or d.unknown and L["Unknown"] or L["No timer"]
		cells[5] = L["Never"]
	elseif d.unknown then
		cells[4] = L["Unknown"]
		cells[5], cells[6] = L["%s left"]:format(Seconds(d.at)), Seconds(d.raid)
	else
		cells[4] = Seconds(d.lasts)
		cells[5], cells[6] = L["%s left"]:format(Seconds(d.at)), Seconds(d.raid)
		if d.out then cells[7] = Seconds(d.out) end
	end
	return cells
end

local function TableRow(row, i)
	local r = { cells = {} }
	r.icon = row.frame:CreateTexture(nil, "ARTWORK")
	r.icon:SetSize(ICON, ICON)
	r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	r.rule = W.Solid(row.frame, "BORDER", 0, T.rule)
	r.rule:SetHeight(1)
	for c = 1, 7 do r.cells[c] = Cell(row) end
	row.pool[i] = r
	return r
end

KIND.diagbuffs = {
	Build = function(row)
		row.pool, row.heads, row.groups = {}, {}, {}
		for c = 1, 7 do
			local h = W.Wrapping(W.Text(row.frame, T.fonts.disabledSmall, T.hint))
			row.heads[c] = h
		end
		row.headRule = W.Solid(row.frame, "BORDER", 0, T.rule)
		row.headRule:SetHeight(1)
		row.note = Wrapped(row.frame, T.fonts.small, T.hint)
		row.problems = Wrapped(row.frame, T.fonts.small, T.red)
	end,
	Refresh = function(row)
		local rows, give, own = ns.LeadRows(), {}, {}
		for _, d in ipairs(rows) do
			if d.own then own[#own + 1] = d else give[#give + 1] = d end
		end
		row.give, row.own = give, own
		local heads = Heads()
		for c = 1, 7 do row.heads[c]:SetText(heads[c]) end
		row.note:SetText(L["Where Manners cannot see a buff, people are still offered, but some may already have it."])
		row.problems:SetText(table.concat(Page().BuffProblems(), "\n"))
		-- Pool: group captions, then buffs.
		row.list = {}
		if #give > 0 then row.list[#row.list + 1] = { caption = L["Buffs you give"] } end
		for _, d in ipairs(give) do row.list[#row.list + 1] = d end
		if #own > 0 then row.list[#row.list + 1] = { caption = L["Your own buffs"] } end
		for _, d in ipairs(own) do row.list[#row.list + 1] = d end
		for i, d in ipairs(row.list) do
			local r = row.pool[i] or TableRow(row, i)
			r.d = d
			if d.caption then
				r.icon:Hide()
				r.cells[1]:SetText(d.caption)
				W.TextColour(r.cells[1], T.inkSoft)
				for c = 2, 7 do r.cells[c]:SetText("") end
			else
				local icon = W.SpellIcon(d.name)
				r.icon:SetShown(icon ~= nil)
				if icon then r.icon:SetTexture(icon) end
				r.cells[1]:SetText(d.name)
				W.TextColour(r.cells[1], T.ink)
				local words = Words(d)
				for c = 2, 7 do
					r.cells[c]:SetText(words[c] or "")
					local good = (c == 2 or c == 3) and not d.own and words[c] == L["Yes"]
					W.TextColour(r.cells[c], good and TONE.ok or ((d.own and c == 2) and T.hint or T.ink))
				end
			end
			r.rule:Show()
			for c = 1, 7 do r.cells[c]:Show() end
		end
		for i = #row.list + 1, #row.pool do
			local r = row.pool[i]
			r.icon:Hide()
			r.rule:Hide()
			for c = 1, 7 do r.cells[c]:Hide() end
		end
		row.count = #row.list
	end,
	Layout = function(row, width)
		local xs, x = {}, 0
		for c = 1, 7 do
			xs[c] = x
			x = x + COLS[c] * width
		end
		local function Wd(c) return math.max(20, COLS[c] * width - 8) end
		local y, headH = 0, 0
		for c = 1, 7 do
			headH = math.max(headH, Put(row.heads[c], row.frame, xs[c], y + 4, Wd(c)))
		end
		y = y + headH + 10
		row.headRule:ClearAllPoints()
		row.headRule:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -y)
		row.headRule:SetWidth(width)
		y = y + 1
		for i = 1, row.count do
			local r = row.pool[i]
			local d = r.d
			local h = ROW_H
			if d.caption then
				h = 34
				r.cells[1]:ClearAllPoints()
				r.cells[1]:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -(y + 9))
				r.cells[1]:SetWidth(width)
			else
				local ix = r.icon:IsShown() and (ICON + 8) or 0
				-- Every cell's width and height first, then each in the middle of the
				-- row the tallest makes, level with the icon.
				local tall, high = 0, {}
				for c = 1, 7 do
					local w = Wd(c)
					if c == 1 then w = math.max(20, w - ix) end
					-- Your own buff spans the two cells of what is learned and seen.
					if d.own and c == 2 then w = Wd(2) + Wd(3) end
					r.cells[c]:SetWidth(w)
					high[c] = math.ceil(W.TextHeight(r.cells[c]))
					tall = math.max(tall, high[c])
				end
				h = math.max(ROW_H, tall + 12)
				r.icon:ClearAllPoints()
				r.icon:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -(y + (h - ICON) / 2))
				for c = 1, 7 do
					r.cells[c]:ClearAllPoints()
					r.cells[c]:SetPoint("TOPLEFT", row.frame, "TOPLEFT", c == 1 and ix or xs[c],
						-(y + math.floor((h - high[c]) / 2)))
				end
			end
			r.rule:ClearAllPoints()
			r.rule:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -(y + h - 1))
			r.rule:SetWidth(width)
			y = y + h
		end
		y = y + 8
		y = y + Put(row.note, row.frame, 0, y, width) + 6
		if (row.problems:GetText() or "") ~= "" then
			row.problems:Show()
			y = y + Put(row.problems, row.frame, 0, y, width) + 6
		else
			row.problems:Hide()
		end
		return y
	end,
	Natural = function() return 520 end,
}

---------------------------------------------------------------------------
-- how far a passer-by can be
---------------------------------------------------------------------------

local RULER_MAX, BAR_H, YARDS = 40, 22, { 0, 10, 20, 30, 40 }

KIND.diagruler = {
	Build = function(row)
		local f = row.frame
		row.title = W.Text(f, T.fonts.label, T.ink)
		row.title:SetWordWrap(false)
		row.bar = CreateFrame("Frame", nil, f)
		W.Field(row.bar)
		row.zone = W.Solid(row.bar, "ARTWORK", 0, { T.gold[1], T.gold[2], T.gold[3], 0.22 })
		row.tick = W.Solid(row.bar, "OVERLAY", 0, TONE.ok)
		row.tick:SetWidth(2)
		row.setText = W.Text(f, T.fonts.normalSmall, T.gold)
		row.setText:SetWordWrap(false)
		row.readText = W.Text(f, T.fonts.normalSmall, TONE.ok)
		row.readText:SetWordWrap(false)
		row.marks = {}
		for i, yards in ipairs(YARDS) do
			local m = W.Text(f, T.fonts.disabledSmall, T.hint)
			m:SetWordWrap(false)
			m:SetText(i == #YARDS and L["%d yd"]:format(yards) or tostring(yards))
			row.marks[i] = m
		end
		row.legend = Wrapped(f, T.fonts.small, T.inkSoft)
		row.plain = Wrapped(f, T.fonts.small, T.hint)
	end,
	Refresh = function(row)
		local d = ns.ProximityRuler and ns.ProximityRuler()
		row.d = d
		row.title:SetText(L["How far a passer-by can be"])
		if not d then
			row.plain:SetText(Page().PlainSources(L["Passer-by distance: %s"]:format(tostring(ns.ProximitySummary()))))
			return
		end
		row.setText:SetText(L["Your setting: %s, %d yd"]:format(d.name, d.set))
		row.readText:SetText(L["Read up to %d yd"]:format(d.real))
		local last = d.asked > 0 and L["Answered for %d of %d at the last scan"]:format(d.answered, d.asked)
			or L["Nobody measured yet"]
		row.legend:SetText(("|cff%s%s|r  %s\n|cff%s%s|r  %s"):format(Hex(T.hint), L["Read with"],
			Page().PlainSources(d.source), Hex(T.hint), L["Last passer-by"], last))
	end,
	Layout = function(row, width)
		local f = row.frame
		local y = Put(row.title, f, 0, 0, width) + 12
		local d = row.d
		row.bar:SetShown(d ~= nil)
		row.setText:SetShown(d ~= nil)
		row.readText:SetShown(d ~= nil)
		row.legend:SetShown(d ~= nil)
		row.plain:SetShown(d == nil)
		for _, m in ipairs(row.marks) do m:SetShown(d ~= nil) end
		if not d then
			return y + Put(row.plain, f, 0, y, width)
		end
		local bw = math.min(width, 640)
		local function At(yards) return math.floor(math.min(RULER_MAX, yards) / RULER_MAX * bw) end
		y = y + Put(row.setText, f, 0, y, bw) + 4
		row.bar:ClearAllPoints()
		row.bar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
		row.bar:SetSize(bw, BAR_H)
		row.zone:ClearAllPoints()
		row.zone:SetPoint("TOPLEFT", row.bar, "TOPLEFT", 1, -1)
		row.zone:SetSize(math.max(1, At(d.set) - 1), BAR_H - 2)
		row.tick:ClearAllPoints()
		row.tick:SetPoint("TOPLEFT", row.bar, "TOPLEFT", math.min(bw - 3, At(d.real)), -1)
		row.tick:SetHeight(BAR_H - 2)
		y = y + BAR_H + 4
		for i, yards in ipairs(YARDS) do
			local m = row.marks[i]
			m:ClearAllPoints()
			local x = At(yards)
			if i == #YARDS then
				m:SetPoint("TOPRIGHT", f, "TOPLEFT", bw, -y)
			else
				m:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
			end
		end
		y = y + 20
		row.readText:ClearAllPoints()
		row.readText:SetPoint("TOPLEFT", f, "TOPLEFT", math.min(math.max(0, bw - 160), At(d.real)), -y)
		y = y + 24
		return y + Put(row.legend, f, 0, y, width) + 4
	end,
	Natural = function() return 420 end,
}

---------------------------------------------------------------------------
-- errors this session
---------------------------------------------------------------------------

local TIME_W, WHERE_W, TIMES_W = 74, 120, 44

local function ErrorLine(row, i)
	local l = {}
	l.time = W.Text(row.frame, T.fonts.normalSmall, T.hint)
	l.time:SetWordWrap(false)
	l.where = Wrapped(row.frame, T.fonts.small, T.ink)
	l.text = Wrapped(row.frame, T.fonts.small, T.red)
	l.times = W.Text(row.frame, T.fonts.normalSmall, T.hint)
	l.times:SetWordWrap(false)
	l.times:SetJustifyH("RIGHT")
	l.rule = W.Solid(row.frame, "BORDER", 0, T.rule)
	l.rule:SetHeight(1)
	row.lines[i] = l
	return l
end

KIND.diagerrors = {
	Build = function(row)
		row.lines = {}
		row.head = W.Text(row.frame, T.fonts.label, T.ink)
		row.head:SetWordWrap(false)
		row.note = Wrapped(row.frame, T.fonts.small, T.hint)
	end,
	Refresh = function(row)
		local groups, byKey = {}, {}
		for _, e in ipairs(ns.errors) do
			local key = tostring(e.where) .. "\n" .. tostring(e.err)
			local g = byKey[key]
			if not g then
				g = { at = e.at, where = e.where, err = e.err, n = 0 }
				byKey[key] = g
				groups[#groups + 1] = g
			end
			g.n = g.n + 1
		end
		row.groups = groups
		row.head:SetText(L["%d errors, %d times in all"]:format(#groups, ns.errorCount or #ns.errors))
		row.note:SetText(L["The oldest first, each with how many times it happened."])
		for i, g in ipairs(groups) do
			local l = row.lines[i] or ErrorLine(row, i)
			l.time:SetText(tostring(g.at))
			l.where:SetText(tostring(g.where))
			l.text:SetText(ns.PlainText(g.err))
			l.times:SetText("x" .. g.n)
			for _, part in ipairs({ l.time, l.where, l.text, l.times, l.rule }) do part:Show() end
		end
		for i = #groups + 1, #row.lines do
			local l = row.lines[i]
			for _, part in ipairs({ l.time, l.where, l.text, l.times, l.rule }) do part:Hide() end
		end
	end,
	Layout = function(row, width)
		local y = Put(row.head, row.frame, 0, 0, width) + 12
		local msgX = TIME_W + WHERE_W + 16
		local msgW = math.max(60, width - msgX - TIMES_W - 8)
		for i, g in ipairs(row.groups) do
			local l = row.lines[i]
			Put(l.time, row.frame, 0, y + 8, TIME_W)
			local h1 = Put(l.where, row.frame, TIME_W + 8, y + 8, WHERE_W)
			local h2 = Put(l.text, row.frame, msgX, y + 8, msgW)
			l.times:ClearAllPoints()
			l.times:SetPoint("TOPRIGHT", row.frame, "TOPLEFT", width, -(y + 8))
			l.times:SetWidth(TIMES_W)
			local h = math.max(h1, h2, 20) + 16
			l.rule:ClearAllPoints()
			l.rule:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -(y + h - 1))
			l.rule:SetWidth(width)
			y = y + h
		end
		return y + 8 + Put(row.note, row.frame, 0, y + 8, width)
	end,
	Natural = function() return 420 end,
}

KIND.diagclean = {
	Build = function(row)
		local f = row.frame
		row.box = CreateFrame("Frame", nil, f)
		row.box:SetSize(NODE, NODE)
		W.Solid(row.box, "BACKGROUND", -1, T.field):SetAllPoints(row.box)
		row.edges = W.Border(row.box, TONE.ok)
		row.tick = row.box:CreateTexture(nil, "ARTWORK")
		row.tick:SetTexture(CHECK)
		row.tick:SetSize(NODE - 4, NODE - 4)
		row.tick:SetPoint("CENTER", row.box, "CENTER", 0, 0)
		W.Colour(row.tick, TONE.ok)
		row.head = Wrapped(f, T.fonts.large, T.ink)
		row.text = Wrapped(f, T.fonts.small, T.hint)
	end,
	Refresh = function(row)
		row.head:SetText(L["Nothing has gone wrong this session"])
		row.text:SetText(L["An error lands here the moment it happens, with the file and line, and goes into the report."])
	end,
	Layout = function(row, width)
		local f = row.frame
		row.box:ClearAllPoints()
		row.box:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -4)
		local x, w = NODE + 14, math.max(60, width - NODE - 14)
		local y = 0
		y = y + Put(row.head, f, x, y, w) + 4
		y = y + Put(row.text, f, x, y, w)
		return math.max(y, NODE + 8)
	end,
	Natural = function() return 420 end,
}

---------------------------------------------------------------------------
-- the report's switch: Full check-up or Short summary
---------------------------------------------------------------------------

local function Lines(text)
	local n = 1
	for _ in tostring(text):gmatch("\n") do n = n + 1 end
	return n
end

local function ShowAgain()
	if ns.RefreshOptionsDisplay then ns.RefreshOptionsDisplay() end
end

KIND.diagseg = {
	Build = function(row)
		local f = row.frame
		row.full = W.Button(f, L["Full check-up"], Pressed(function()
			Page().reportOpen = false
			ShowAgain()
		end))
		row.short = W.Button(f, L["Short summary"], Pressed(function()
			Page().reportOpen = true
			ShowAgain()
		end))
		-- The two halves of a choice: the chosen one is not a button to press.
		W.ChipWash(row.full)
		W.ChipWash(row.short)
		row.tag = W.Text(f, T.fonts.normalSmall, T.hint)
		row.tag:SetWordWrap(false)
		row.select = W.Button(f, L["Select all"], Pressed(function()
			local r = ns.WindowUI.RowFor("diagnostics.report")
			if r and r.box then
				r:Focus()
				r.box:HighlightText()
			end
		end))
		row.run = W.Button(f, L["Run a full check-up"], Pressed(function()
			local item = Bind().Item("diagnostics.fullReport", {}, row.ctx)
			if item then Bind().Run(item) end
		end))
	end,
	Refresh = function(row)
		local P = Page()
		local short = P.reportOpen == true
		local text = (short and ns.ShortReport) and ns.ShortReport() or P.fullText
		row.shown = short or P.fullText ~= nil
		row.full.chosen, row.short.chosen = not short, short
		W.ButtonLook(row.full)
		W.ButtonLook(row.short)
		row.tag:SetText(row.shown and L["%d lines, %d characters"]:format(Lines(text or ""), #(text or "")) or "")
		W.ButtonLabel(row.run, (not short and P.fullText ~= nil) and L["Run it again"] or L["Run a full check-up"])
		row.run.primary = not short and P.fullText == nil
		W.ButtonLook(row.run)
		row.run:SetShown(not short)
		row.select:SetShown(row.shown)
	end,
	Layout = function(row, width)
		local y = 0
		row.full:ClearAllPoints()
		row.full:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, 0)
		row.short:ClearAllPoints()
		row.short:SetPoint("TOPLEFT", row.full, "TOPRIGHT", T.joined, 0)
		local x = row.full:GetWidth() + row.short:GetWidth() + T.joined + 14
		-- The buttons at the right, in a second row when the width runs out.
		local rx, down = width, 0
		local both = (row.run:IsShown() and row.run:GetWidth() + T.gap or 0) + (row.select:IsShown() and row.select:GetWidth() + T.gap or 0)
		if x - 14 + both > width then down = T.button + 8 end
		local function Right(b)
			if not b:IsShown() then return end
			rx = rx - b:GetWidth()
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", row.frame, "TOPLEFT", rx, -down)
			rx = rx - T.gap
		end
		Right(row.run)
		Right(row.select)
		-- How long the report is: behind the choice, before the buttons under it, or on a line
		-- of its own.
		local wide = row.shown and W.Measure(row.tag) or 0
		y = down + T.button
		row.tag:ClearAllPoints()
		if down == 0 and wide <= rx - x then
			row.tag:SetPoint("TOPLEFT", row.frame, "TOPLEFT", x, -8)
		elseif down > 0 and wide <= rx then
			row.tag:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -(down + 8))
		else
			row.tag:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -(y + 8))
			y = y + 28
		end
		return y + 8
	end,
	Natural = function() return 420 end,
}

---------------------------------------------------------------------------
-- who makes Manners, its version, and where it is on the web
---------------------------------------------------------------------------

-- What a click on the author's name does. The whisper goes through the game's own chat box,
-- which the player writes and sends; the look-up through its /who.
function ns.WindowWidgets.AuthorClicked(button)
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

KIND.about = {
	Build = function(row)
		local f = row.frame
		row.words = W.Wrapping(W.Text(f, T.fonts.label, T.ink))
		row.words:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
		row.build = W.Text(f, T.fonts.small, T.hint)
		row.links = W.Button(f, L["Manners links"], Pressed(function() ns.Links.Show() end))
		row.links:HookScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:AddLine(L["Discord, CurseForge and GitHub, to copy."], 1, 1, 1, true)
			GameTooltip:Show()
		end)
		row.links:HookScript("OnLeave", function() GameTooltip:Hide() end)
		row.parts = {}
		for i, path in ipairs((row.item.layout or {}).ids or {}) do row.parts[i] = Bind().Item(path, {}, row.ctx) end
		-- The author can be reached where the character the line names plays, on WoW Forever
		-- only: a left click opens a whisper in the chat box (nothing is sent), a right click
		-- looks them up. It asks for nothing, as the line itself never does
		-- (tests/scenarios/about.lua).
		if ns.Flavour and ns.Flavour.flavour == "camelot" then
			-- Over the name alone, placed by the widths of the words before it and of the name:
			-- a font string cannot say where one of its words is. `measure` is never shown.
			row.measure = W.Text(f, T.fonts.label, T.ink)
			row.measure:Hide()
			local hit = CreateFrame("Button", nil, f)
			hit:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			hit:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_TOP")
				GameTooltip:AddLine(tostring(ns.AUTHOR), T.gold[1], T.gold[2], T.gold[3])
				GameTooltip:AddLine(L["Click to whisper."], 1, 1, 1)
				GameTooltip:AddLine(L["Right-click to look them up."], 1, 1, 1)
				GameTooltip:Show()
			end)
			hit:SetScript("OnLeave", function() GameTooltip:Hide() end)
			hit:SetScript("OnClick", function(_, button) ns.Guard("options author", W.AuthorClicked, button) end)
			row.hit = hit
		end
	end,
	Refresh = function(row)
		local about, build = row.parts[1], row.parts[2]
		-- The name is the one link in the line, in the window's gold.
		row.words:SetText(((about and Bind().Text(about, "name", true) or ""):gsub("|cffffd100", "|cffecbd78")))
		row.build:SetText(ns.WindowUI.Plain(build and Bind().Text(build, "name") or ""))
	end,
	Layout = function(row, width)
		row.words:SetWidth(width)
		local y = math.ceil(W.TextHeight(row.words)) + 6
		row.build:ClearAllPoints()
		row.build:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -y)
		y = y + math.ceil(W.TextHeight(row.build)) + 10
		row.links:ClearAllPoints()
		row.links:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -y)
		local hit, name = row.hit, tostring(ns.AUTHOR or "")
		if hit then
			local line = ns.WindowUI.Plain(row.words:GetText())
			local at = name ~= "" and line:find(name, 1, true) or nil
			local m = row.measure
			local before = 0
			if at and at > 1 then
				m:SetText(line:sub(1, at - 1))
				before = W.Measure(m)
			end
			m:SetText(name)
			local wide = W.Measure(m)
			-- On the line's first row, or nowhere: broken over two, the name has no one place.
			hit:SetShown(at ~= nil and before + wide <= width)
			hit:ClearAllPoints()
			hit:SetPoint("TOPLEFT", row.frame, "TOPLEFT", before, 3)
			hit:SetSize(math.max(1, wide), 24)
		end
		return y + T.button + 4
	end,
	Natural = function() return 420 end,
}
