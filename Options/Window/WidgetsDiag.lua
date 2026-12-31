-- Manners -- options window: the Diagnostics page's own pieces.
--
-- The verdict is the line under the page's name, with a candle behind the name that is lit
-- while nothing holds the prompt back (Page.DiagState, which reads the launcher's state).
--
-- `diagchecks`: the five things a prompt needs in order, a row each, ticked as far as they
-- hold; the one that stops it with why, and the button that mends it at its end; the later ones
-- not reached. `diaghelp`, beside it: Something went wrong? in two steps: the key to mark the
-- moment and a button that marks it now; Report a bug, which makes its own full check-up.
-- Everything here is a plain frame of the window; a press runs the control itself (nothing
-- casts, speaks or changes the prompt).
--
-- THE REST: `diagfacts` (the client in one line), `diagbuffs` (a table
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

-- What holds wears the amber of a switch that is on; what waits is gold, a fault is red.
local TONE = { ok = { 0.82, 0.60, 0.34 }, warn = T.gold, bad = T.red }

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
-- the five things a prompt needs
---------------------------------------------------------------------------

local SIGN = 18

local function Parts(row)
	local parts = {}
	for _, path in ipairs((row.item.layout or {}).ids or {}) do
		parts[tostring(path):match("([^.]+)$")] = Bind().Item(path, {}, row.ctx)
	end
	row.parts = parts
	return parts
end

-- One of the five in `width`, from its own top: its words beside its name, or under it where
-- both have no room on one line. Answers how high it is.
local function LayCheck(row, n, width)
	local x = SIGN + 12
	local room = width - x - (n.fixed and row.fix:GetWidth() + 16 or 0)
	n.name:SetWidth(0)
	local wide = math.ceil(W.Measure(n.name)) + 2
	n.word:SetWidth(0)
	n.beside = not n.fixed and wide + 20 + math.ceil(W.Measure(n.word)) <= room
	n.name:SetWidth(n.beside and wide or room)
	n.word:SetWidth(n.beside and room - wide - 12 or room)
	n.word:SetJustifyH(n.beside and "RIGHT" or "LEFT")
	n.tall = math.ceil(W.TextHeight(n.name)) + (n.beside and 0 or 1 + math.ceil(W.TextHeight(n.word)))
	return math.max(n.tall + 12, n.fixed and T.button + 8 or 0)
end

KIND.diagchecks = {
	Build = function(row)
		local f = row.frame
		Parts(row)
		row.nodes = {}
		for i = 1, 5 do
			row.nodes[i] = { sign = W.Glyph(f, "tick", SIGN, TONE.ok), name = Wrapped(f, T.fonts.label, T.ink),
				word = Wrapped(f, T.fonts.small, T.inkSoft), rule = W.Solid(f, "BORDER", 0, T.rule) }
			row.nodes[i].rule:SetHeight(1)
		end
		row.fix = W.Button(f, "", Pressed(function()
			if row.S and row.S.run then row.S.run() end
		end))
		row.fix.primary = true
	end,
	Refresh = function(row)
		local S = Page().DiagState()
		row.S = S
		local fix = S.label ~= nil and S.run ~= nil
		row.fix:SetShown(fix)
		if fix then
			W.ButtonLabel(row.fix, S.label)
			W.ButtonLook(row.fix)
		end
		for i, n in ipairs(row.nodes) do
			local stops, holds = i == S.stop, S.stop == 0 or i < S.stop
			-- What the button is about where no step stops the prompt (S.note): the last one's.
			n.fixed = fix and (stops or S.stop == 0 and i == 5)
			local waits = holds and S.idle and i == 5
			n.sign:SetShown(holds and not waits or stops)
			W.SetGlyph(n.sign, stops and "cross" or "tick")
			local c = stops and (TONE[S.tone] or TONE.warn) or TONE.ok
			n.sign:SetVertexColor(c[1], c[2], c[3], 1)
			n.name:SetText(S.steps[i])
			n.word:SetText(stops and S.short or holds and S.words[i] or L["Not reached"])
			W.TextColour(n.name, (holds or stops) and T.ink or T.dim)
			W.TextColour(n.word, stops and c or holds and T.inkSoft or T.dim)
		end
	end,
	Layout = function(row, width)
		local high, least = row.fill, 0
		for _, n in ipairs(row.nodes) do least = math.max(least, LayCheck(row, n, width)) end
		local each = math.max(least, high and high / 5 or least)
		for i, n in ipairs(row.nodes) do
			local top = (i - 1) * each
			n.sign:ClearAllPoints()
			n.sign:SetPoint("LEFT", row.frame, "TOPLEFT", 0, -(top + each / 2))
			n.name:ClearAllPoints()
			n.name:SetPoint("TOPLEFT", row.frame, "TOPLEFT", SIGN + 12, -(top + (each - n.tall) / 2))
			n.word:ClearAllPoints()
			if n.beside then
				n.word:SetPoint("RIGHT", row.frame, "TOPRIGHT", 0, -(top + each / 2))
			else
				n.word:SetPoint("TOPLEFT", n.name, "BOTTOMLEFT", 0, -1)
			end
			n.rule:ClearAllPoints()
			n.rule:SetPoint("BOTTOMLEFT", row.frame, "TOPLEFT", 0, -(top + each))
			n.rule:SetWidth(width)
			if n.fixed then
				row.fix:ClearAllPoints()
				row.fix:SetPoint("RIGHT", row.frame, "TOPRIGHT", 0, -(top + each / 2))
			end
		end
		return math.ceil(each * 5)
	end,
	-- Five of the page's rows.
	Cells = function(row, width)
		local m = ns.WindowUI.Measures()
		local h = math.max(row:Layout(width), 5 * m.row)
		return { { h = h, most = math.max(h, 5 * m.rowMost), spans = 5, kind = "row", width = width } }
	end,
	Natural = function() return 420 end,
}

---------------------------------------------------------------------------
-- something went wrong
---------------------------------------------------------------------------

KIND.diaghelp = {
	Build = function(row)
		local f = row.frame
		local parts = Parts(row)
		row.steps = {}
		local function Step(title, text)
			local s = { title = Wrapped(f, T.fonts.label, T.ink), text = Wrapped(f, T.fonts.small, T.hint),
				rule = W.Solid(f, "BORDER", 0, T.rule), words = title }
			s.rule:SetHeight(1)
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
		-- Without a key, for what has just happened.
		row.markNow = W.Button(f, parts.markNow and Bind().Text(parts.markNow, "name") or "", Pressed(function()
			if parts.markNow then Bind().Run(parts.markNow) end
		end))
		row.bug = W.Button(f, L["Report a bug"], Pressed(function()
			if parts.reportBug then Bind().Run(parts.reportBug) end
		end))
	end,
	Refresh = function(row)
		-- Without a key to bind (a client that cannot) the first step is away.
		local keyed = row.key ~= nil and not ns.WindowUI.Hidden(row.parts.markKey)
		row.keyed = keyed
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
		for _, part in ipairs({ row.markStep.title, row.markStep.text, row.markStep.rule }) do part:SetShown(keyed) end
		row.markNow:SetShown(keyed and row.parts.markNow ~= nil)
		row.markStep.title:SetText("1. " .. row.markStep.words)
		row.bugStep.title:SetText((keyed and "2. " or "") .. row.bugStep.words)
		-- The page's gold button, unless what holds the prompt back has it.
		row.bug.primary = Page().DiagState().run == nil
		W.ButtonLook(row.bug)
	end,
	Layout = function(row, width)
		local f = row.frame
		-- The keycap once there is a key to show on it, or while one is waited for.
		local cap = row.keyed and (row.bound or W.Capturing() == row.key) or false
		if row.key then row.key.frame:SetShown(cap) end
		-- What the page has over is air, half over and half under each step.
		local laid, y = {}, 0
		local function Run(s, top)
			local at = top + Put(s.title, f, 0, top, width) + 2
			at = at + Put(s.text, f, 0, at, math.min(width, W.NOTE_W)) + 8
			local x, line = 0, 0
			local function Beside(frame, w)
				if x > 0 and x + w > width then x, line = 0, line + T.button + 6 end
				frame:ClearAllPoints()
				frame:SetPoint("TOPLEFT", f, "TOPLEFT", x, -(at + line))
				x = x + w + 8
			end
			if s == row.markStep then
				if cap then
					local kw = math.min(width, math.max(90, math.ceil(W.Measure(row.key.button.text)) + 24))
					Beside(row.key.frame, kw)
					row.key.frame:SetSize(kw, T.button)
					row.key.button:ClearAllPoints()
					row.key.button:SetPoint("TOPLEFT", row.key.frame, "TOPLEFT", 0, 0)
					row.key.button:SetSize(kw, T.button)
				end
				Beside(row.setKey, row.setKey:GetWidth())
				if row.markNow:IsShown() then Beside(row.markNow, row.markNow:GetWidth()) end
			else
				Beside(row.bug, row.bug:GetWidth())
			end
			return at + line + T.button
		end
		for _, s in ipairs(row.steps) do
			if s ~= row.markStep or row.keyed then laid[#laid + 1] = s end
		end
		local need = 0
		for _, s in ipairs(laid) do need = need + Run(s, 0) end
		local air = math.max(10, math.floor(((row.fill or 0) - need) / (2 * #laid)))
		for _, s in ipairs(laid) do
			y = Run(s, y + air) + air
			s.rule:ClearAllPoints()
			s.rule:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, -y)
			s.rule:SetWidth(width)
		end
		return y
	end,
	-- As many of the page's rows as the five things beside it.
	Cells = function(row, width, beside)
		local h = row:Layout(width)
		return { { h = h, spans = 5, kind = "loose", width = width } }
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
					W.TextColour(r.cells[c], good and T.ink or ((d.own and c == 2) and T.hint or T.ink))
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
		row.zone = W.Solid(row.bar, "ARTWORK", 0, { TONE.ok[1], TONE.ok[2], TONE.ok[3], 0.45 })
		row.tick = W.Solid(row.bar, "OVERLAY", 0, T.ink)
		row.tick:SetWidth(2)
		row.setText = W.Text(f, T.fonts.normalSmall, T.inkSoft)
		row.setText:SetWordWrap(false)
		row.readText = W.Text(f, T.fonts.normalSmall, T.ink)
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

-- None: the one place of this kind whose candle is lit.
KIND.diagclean = {
	Build = function(row) row.empty = W.EmptyPlace(row.frame) end,
	Refresh = function() end,
	Layout = function(row, width)
		row.empty:Lay(width, 150, L["No errors. All is well."], true)
		return 150
	end,
	Natural = function() return 420 end,
}

---------------------------------------------------------------------------
-- the report's two buttons: a full check-up, or the short summary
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
		-- Each runs at once and shows what came of it; the one shown is marked.
		row.full = W.Button(f, L["Run a full check-up"], Pressed(function()
			Page().reportOpen = false
			local item = Bind().Item("diagnostics.fullReport", {}, row.ctx)
			if item then Bind().Run(item) end
			ShowAgain()
		end))
		row.short = W.Button(f, L["Short summary"], Pressed(function()
			Page().reportOpen = true
			ShowAgain()
		end))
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
	end,
	Refresh = function(row)
		local P = Page()
		local short = P.reportOpen == true
		local text = (short and ns.ShortReport) and ns.ShortReport() or P.fullText
		row.shown = short or P.fullText ~= nil
		row.full.chosen, row.short.chosen = not short and P.fullText ~= nil, short
		W.ButtonLook(row.full)
		W.ButtonLook(row.short)
		row.tag:SetText(row.shown and L["%d lines, %d characters"]:format(Lines(text or ""), #(text or "")) or "")
		row.select:SetShown(row.shown)
	end,
	Layout = function(row, width)
		local y = 0
		row.full:ClearAllPoints()
		row.full:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, 0)
		row.short:ClearAllPoints()
		row.short:SetPoint("TOPLEFT", row.full, "TOPRIGHT", T.gap, 0)
		local x = row.full:GetWidth() + row.short:GetWidth() + T.gap + 14
		-- The buttons at the right, in a second row when the width runs out.
		local rx, down = width, 0
		local both = row.select:IsShown() and row.select:GetWidth() + T.gap or 0
		if x - 14 + both > width then down = T.button + 8 end
		local function Right(b)
			if not b:IsShown() then return end
			rx = rx - b:GetWidth()
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", row.frame, "TOPLEFT", rx, -down)
			rx = rx - T.gap
		end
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

---------------------------------------------------------------------------
-- how things stand now
---------------------------------------------------------------------------

-- A note of several lines, the first its heading (Right now, on Myself): a quiet block of its own,
-- a line for each thing, its name in one column and how it stands in the next.
local NOW_PAD, NOW_GAP, NOW_AIR = 12, 14, 5

KIND.standsnow = {
	Build = function(row)
		row.well = W.Plate(row.frame, "Fill")
		row.well:Tint(T.tabFoot, 0.55)
		row.head = W.Text(row.frame, T.fonts.label, T.heading)
		row.head:SetPoint("TOPLEFT", row.frame, "TOPLEFT", NOW_PAD, -9)
		row.lines = {}
	end,
	Refresh = function(row)
		local n = 0
		for line in (W.Trim(W.Name(row)):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "\n"):gmatch("(.-)\n") do
			if n == 0 then
				row.head:SetText(line)
			elseif line ~= "" then
				local r = row.lines[n]
				if not r then
					r = { name = W.Wrapping(W.Text(row.frame, T.fonts.small, T.ink)), says = W.Wrapping(W.Text(row.frame, T.fonts.small, T.inkSoft)) }
					row.lines[n] = r
				end
				-- A sentence with no name before it takes the whole line.
				local name, says = line:match("^([^:]+):%s+(.+)$")
				r.name:SetText(name or "")
				r.says:SetText(says or line)
				r.named = name ~= nil
			end
			n = n + 1
		end
		row.count = math.max(0, n - 1)
		for i, r in ipairs(row.lines) do
			r.name:SetShown(i <= row.count and r.named)
			r.says:SetShown(i <= row.count)
		end
	end,
	Layout = function(row, width)
		local room, names = width - 2 * NOW_PAD, 0
		for i = 1, row.count do
			local r = row.lines[i]
			if r.named then names = math.max(names, math.ceil(W.Measure(r.name)) + 1) end
		end
		names = math.min(names, math.floor(room * 0.42))
		local y = 9 + math.ceil(W.TextHeight(row.head)) + 7
		for i = 1, row.count do
			local r = row.lines[i]
			local x = r.named and names + NOW_GAP or 0
			r.name:SetWidth(math.max(1, names))
			r.says:SetWidth(math.max(1, room - x))
			r.name:ClearAllPoints()
			r.name:SetPoint("TOPLEFT", row.frame, "TOPLEFT", NOW_PAD, -y)
			r.says:ClearAllPoints()
			r.says:SetPoint("TOPLEFT", row.frame, "TOPLEFT", NOW_PAD + x, -y)
			y = y + math.ceil(math.max(r.named and W.TextHeight(r.name) or 0, W.TextHeight(r.says))) + NOW_AIR
		end
		return y + 5
	end,
	Natural = function() return 300 end,
}
