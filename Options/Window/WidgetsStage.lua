-- Manners -- options window: the look studio. Prompt look keeps a stage pinned
-- over its tabs (Stage.Paint, drawn by WindowChrome.lua's sub-divisions bar
-- above the chips), and three small widgets of the tabs below it.
--
-- THE STAGE is a sample of the prompt in the look worn and the settings as they
-- stand, redrawn at every paint of the window and at every look tried under
-- the pointer on the cards. It is a plain sample in the window's own frames,
-- never the prompt's secure button: the picture, the icon and the two lines are
-- the look cards' own (WidgetsTheme.lua, W.LookCard), the words come from the
-- prompt's own renderer for a made-up person (Prompt:RenderPrimary and
-- ReasonText), and nothing on it casts, speaks or moves the real one. It stands
-- alone in the middle of its well: looks are chosen on the gallery under the
-- tabs. Under it, on one line, whether it is Wearing the look or Trying it on
-- (a card under the pointer), the look's name and its shelf, the look's
-- description under them (the one place the page writes it), the four moments
-- the sample shows (Buffed you, Your group, A passer-by, Others waiting), and
-- two buttons: Show it on my screen (Home's own Show the prompt) and Move it
-- (the one move mode).
--
-- Nothing here runs per frame but the alert's own flash, which sets its
-- OnUpdate for a second or two and takes it away again.
--
-- THE WIDGETS: `legend` (Colour: the five reasons in the palette now), `placemap`
-- (Size and place: a small screen with a spot for each place the prompt can
-- sit, and the prompt where it is), both plain frames of the window.

local _, ns = ...
local L = ns.L
local W = ns.WindowWidgets
local T, KIND = W.Theme, W.KIND
local Card = W.LookCard

local Stage = {}
ns.WindowStage = Stage

local function UI() return ns.WindowUI end
local function Bind() return ns.WindowBind end
local function P() return ns.db and ns.db.profile and ns.db.profile.prompt end

-- The page's margin either side, the stage's padding, and the sample's room.
local MARGIN, PAD = 28, 8
local CHIP_H = 26
-- The sample's width at scale 1, and the least and most it is drawn at.
local SAMPLE_W, SAMPLE_MIN = 300, 120
local ROW_H = 17
-- The words under the well: the name's line, then two of description.
local INFO_H = 48
local LINE_H = 18
-- The least the look's name keeps beside Wearing before the shelf, which goes first.
local NAME_ROOM = 40
-- The note beside the sample: the least room left of it that the note is
-- written in (else it goes under the sample), and the line kept for it there.
local NOTE_MIN, NOTE_H = 120, 14
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local WASH_ON = { T.gold[1], T.gold[2], T.gold[3], 0.13 }
local FLASH = 1.6

-- The four moments, in the order the buttons stand.
local SITUATIONS = {
	{ "owed", function() return L["Buffed you"] end },
	{ "group", function() return L["Your group"] end },
	{ "stranger", function() return L["A passer-by"] end },
	{ "queue", function() return L["Others waiting"] end },
}
local PEOPLE = {
	owed = { "Anna Aim", "DRUID", "owed", "Wardens of Dawn" },
	group = { "Gwen Hollow", "PALADIN", "group", "Silver Vigil" },
	stranger = { "Brannoc Vale", "WARRIOR", "nearby", "Ironvow" },
}
PEOPLE.queue = PEOPLE.owed
local WAITING = {
	{ "Gwen Hollow", "PALADIN", "group" },
	{ "Brannoc Vale", "WARRIOR", "nearby" },
	{ "Lysa Fen", "PRIEST", "asked" },
	{ "Corwin Ash", "MAGE", "nearby" },
	{ "Tamsin Reed", "ROGUE", "nearby" },
}

-- What the window remembers for the session: the moment the sample shows.
local state = { situation = "owed" }
Stage.state = state
local stage

---------------------------------------------------------------------------
-- small pieces
---------------------------------------------------------------------------

-- A flat button: the dark field in a light edge; chosen, a gold edge and words.
local function ChipLook(b)
	local on = b.chosen
	local off = not b:IsEnabled()
	W.BorderColour(b.edges, off and T.fieldOff or (on and T.gold or (b.hovered and T.fieldHi or T.btnEdge)))
	W.TextColour(b.label, off and T.btnOffInk or (on and T.gold or T.ink))
	b.wash:SetShown(on and not off)
end

local function Chip(parent, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:RegisterForClicks("LeftButtonUp")
	b.fill = W.Solid(b, "BACKGROUND", -1, T.field)
	b.fill:SetAllPoints(b)
	b.wash = W.Solid(b, "BACKGROUND", 0, WASH_ON)
	b.wash:SetAllPoints(b)
	b.wash:Hide()
	b.edges = W.Border(b, T.btnEdge)
	W.Solid(b, "HIGHLIGHT", nil, { 1, 1, 1, 0.08 }):SetAllPoints(b)
	b.label = W.Text(b, T.fonts.small, T.ink)
	b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.label:SetJustifyH("CENTER")
	b.label:SetWordWrap(false)
	b:SetScript("OnClick", function(self) ns.Guard("options look", onClick, self) end)
	b:SetScript("OnEnter", function(self)
		self.hovered = true
		ChipLook(self)
	end)
	b:SetScript("OnLeave", function(self)
		self.hovered = false
		ChipLook(self)
	end)
	b:SetScript("OnEnable", ChipLook)
	b:SetScript("OnDisable", ChipLook)
	return b
end

-- A chip sized to its words and put at x, y from the stage's top left.
local function PlaceChip(b, text, x, y, minWidth)
	b.label:SetText(text)
	local w = math.max(minWidth or 0, math.ceil(W.Measure(b.label)) + 22)
	b:SetSize(w, CHIP_H)
	b:ClearAllPoints()
	b:SetPoint("TOPLEFT", stage, "TOPLEFT", x, -y)
	ChipLook(b)
	b:Show()
	return w
end

local function Clamp(v, lo, hi)
	return math.max(lo, math.min(hi, v))
end

-- A colour table of the profile ({ r, g, b, a }), or the fallback.
local function Rgb(c, fallback)
	if type(c) == "table" and type(c[1]) == "number" then return c[1], c[2], c[3], c[4] or 1 end
	return fallback[1], fallback[2], fallback[3], fallback[4] or 1
end

-- The key bound to the prompt as the game writes it, or nil.
local function KeyText()
	local key = ns.Looks and ns.Looks.BoundKey and ns.Looks.BoundKey()
	if type(key) ~= "string" or key == "" then return nil end
	return key
end

-- The first buff this character casts, for the {buff} of a reason line.
local function SampleBuff()
	local list = ns.CastableBuffs and ns.CastableBuffs() or {}
	return list[1]
end

-- A made-up person for the prompt's own renderer.
local function Person(situation)
	local who = PEOPLE[situation] or PEOPLE.owed
	local p = P()
	return {
		name = who[1], short = who[1], class = who[2], reason = who[3],
		buff = SampleBuff(), guild = p and p.showGuild == true and who[4] or nil,
	}
end

local function Said(fn, ...)
	local ok, text = pcall(fn, ns.Prompt, ...)
	if ok and type(text) == "string" then return text end
	return ""
end

---------------------------------------------------------------------------
-- the look's words, as the sample reads them
---------------------------------------------------------------------------

-- The tooltip a hover on the prompt would show for the sample person: its
-- lines as { left, right, r, g, b }, in the mode chosen (nil for Off).
function Stage.TipLines()
	local p = P()
	local mode = p and p.tooltip or "short"
	if mode == "off" then return nil end
	local entry = Person(state.situation)
	local spell = ns.EntrySpellName and ns.EntrySpellName(entry) or ""
	local why = Said(ns.Prompt.ReasonText, entry)
	local lines = {}
	local function add(left, right, r, g, b)
		lines[#lines + 1] = { left, right, r or 0.7, g or 0.7, b or 0.7 }
	end
	local brief = mode ~= "full"
	if mode == "shift" then add(L["Hold Shift for more"], nil, 0.5, 0.5, 0.5) end
	if not brief then add("Manners", nil, 1, 0.82, 0) end
	add(entry.name, spell, 1, 1, 1)
	if why ~= "" then add(why) end
	if brief and mode ~= "shift" then
		add(L["Hold Shift for more"], nil, 0.5, 0.5, 0.5)
	elseif not brief then
		add(L["Click to cast. %s for options."]:format("|cffffd100/manners|r"), nil, 0.5, 0.5, 0.5)
		add(L["Right-click to skip this one."], nil, 0.5, 0.5, 0.5)
	end
	return lines
end

---------------------------------------------------------------------------
-- the picture, the icon and the lines
---------------------------------------------------------------------------

-- The rectangles the look records, copied so the settings can reshape them
-- (the writing's size, the shadow) without touching the look's own table.
local function CopyLine(spec, scale, shadow)
	local out = {}
	for k, v in pairs(spec) do out[k] = v end
	out.size = spec.size * scale
	if not shadow then out.shadow = nil end
	return out
end

local function Dress(pic, key, width)
	local p = P()
	local file = ns.Looks.PreviewFile(key)
	local h = math.floor(width / 4 + 0.5)
	pic:SetSize(width, h)
	pic.ground:ClearAllPoints()
	pic.ground:SetPoint("TOPLEFT", pic, "TOPLEFT", 0, 0)
	pic.ground:SetSize(width, h)
	pic.shot:ClearAllPoints()
	pic.shot:SetAllPoints(pic.ground)
	pic.picW, pic.picH, pic.file = width, h, file
	if file then
		pic.shot:SetTexture(file)
		pic.shot:Show()
		pic.mark:Hide()
	else
		pic.shot:Hide()
		pic.mark:Show()
	end

	-- The icon: where the look keeps it, as large as Icon size says, round as
	-- the look or Round icon makes it, a ring and a stripe in the reason's colour.
	local at = file and ns.Looks.PreviewIcon(key)
	local person = Person(state.situation)
	local ring, stripe = pic.ring, pic.stripe
	ring:Hide()
	stripe:Hide()
	pic.cover:Hide()
	if at then
		local box = {}
		for k, v in pairs(at) do box[k] = v end
		if p.roundIcon == true and not box.round then
			box.round, box.mask = true, ROUND
		end
		if p.showIcon == false then
			Card.DressIcon(pic, nil, nil)
			pic.cover:ClearAllPoints()
			pic.cover:SetPoint("TOPLEFT", pic.ground, "TOPLEFT", at.l * width, -at.t * h)
			pic.cover:SetPoint("BOTTOMRIGHT", pic.ground, "TOPLEFT", at.r * width, -at.b * h)
			pic.cover:Show()
		else
			Card.DressIcon(pic, box, Card.BuffIcon())
			local z = Clamp((tonumber(p.iconSize) or 30) / 30, 0.5, 1.25)
			if z ~= 1 then
				local cx, cy = (at.l + at.r) / 2 * width, (at.t + at.b) / 2 * h
				pic.icon:ClearAllPoints()
				pic.icon:SetPoint("CENTER", pic.ground, "TOPLEFT", cx, -cy)
				pic.icon:SetSize((at.r - at.l) * width * z, (at.b - at.t) * h * z)
			end
			local mode = p.accentMode or "icon"
			local r, g, b = ns.Prompt:AccentColor(person.reason)
			if mode == "icon" or mode == "both" then
				ring:ClearAllPoints()
				ring:SetPoint("TOPLEFT", pic.icon, "TOPLEFT", -1, 1)
				ring:SetPoint("BOTTOMRIGHT", pic.icon, "BOTTOMRIGHT", 1, -1)
				W.BorderColour(ring.edges, { r, g, b, 1 })
				ring:Show()
			end
			if mode == "stripe" or mode == "both" then
				W.Colour(stripe, { r, g, b, 1 })
				stripe:ClearAllPoints()
				stripe:SetPoint("TOPRIGHT", pic.ground, "TOPLEFT", at.l * width - 3, -at.t * h)
				stripe:SetPoint("BOTTOMLEFT", pic.ground, "TOPLEFT", at.l * width - 6, -at.b * h)
				stripe:Show()
			end
		end
	else
		Card.DressIcon(pic, nil, nil)
	end

	-- The two lines, in the look's own rectangles and face.
	local spec = file and ns.Looks.PreviewText(key)
	local k = Clamp((tonumber(p.fontSize) or 13) / 13, 0.5, 2.5)
	local showSub = p.showSub ~= false
	local lines = { name = nil, reason = nil }
	local count = state.situation == "queue" and #WAITING or 0
	local nameText = Said(ns.Prompt.RenderPrimary, person, count)
	local reasonText = Said(ns.Prompt.ReasonText, person)
	if spec and spec.name then
		local name = CopyLine(spec.name, k, p.textShadow ~= false)
		if not showSub and spec.reason then
			name.t = math.min(spec.name.t, spec.reason.t)
			name.b = math.max(spec.name.b, spec.reason.b)
			name.v = "MIDDLE"
		end
		lines.name = name
		if showSub and spec.reason then lines.reason = CopyLine(spec.reason, k, p.textShadow ~= false) end
	end
	pic.textAt = lines
	for _, which in ipairs({ "name", "reason" }) do
		local line = lines[which]
		if line then
			Card.PlaceLine(pic, which, line, which == "name" and nameText or reasonText)
		else
			pic.lines[which]:Hide()
			pic.lineSize[which], pic.lineFace[which] = nil, nil
			if which == "reason" then Card.HidePill(pic) end
		end
	end
	Card.Tint(pic, false)
	-- A colour of the player's own on the name, else the look's.
	local fs = pic.lines.name
	if lines.name and fs and p.fontColor then
		local r, g, b, a = Rgb(p.fontColor, { 1, 1, 1, 1 })
		if not (r == 1 and g == 1 and b == 1) then fs:SetTextColor(r, g, b, a) end
	end

	-- The key and how many wait, at the end of the name line.
	pic.key:Hide()
	pic.count:Hide()
	local at2 = lines.name
	if at2 then
		local x = at2.r * width - 4
		local cy = (at2.t + at2.b) / 2 * h
		local choice = p.keycap
		local wanted = choice == "show" or (choice ~= "hide" and ns.Looks.KeyDefault(key))
		local text = KeyText()
		if wanted and text and ns.Looks.DrawsKey(key) then
			pic.key.text:SetText(text)
			local w = math.max(16, math.ceil(W.Measure(pic.key.text)) + 8)
			pic.key:SetSize(w, 16)
			pic.key:ClearAllPoints()
			pic.key:SetPoint("RIGHT", pic.ground, "TOPLEFT", x, -cy)
			pic.key:Show()
			x = x - w - 4
		end
		if state.situation == "queue" and p.showCount ~= false then
			pic.count:SetText("+" .. #WAITING)
			pic.count:ClearAllPoints()
			pic.count:SetPoint("RIGHT", pic.ground, "TOPLEFT", x, -cy)
			pic.count:Show()
		end
	end
end

local function MakePicture(parent)
	local pic = CreateFrame("Frame", nil, parent)
	Card.Build(pic)
	pic.cover = W.Solid(pic, "ARTWORK", 3, { 0.07, 0.07, 0.09, 1 })
	pic.cover:Hide()
	pic.stripe = W.Solid(pic, "ARTWORK", 3, { 1, 1, 1, 1 })
	pic.stripe:Hide()
	pic.ring = CreateFrame("Frame", nil, pic)
	pic.ring.edges = W.Border(pic.ring, { 1, 1, 1, 1 }, "OVERLAY")
	pic.ring:Hide()
	pic.flash = W.Solid(pic, "OVERLAY", 6, { 1, 1, 1, 0 })
	pic.flash:SetAllPoints(pic.ground)
	pic.flash:Hide()
	pic.key = CreateFrame("Frame", nil, pic)
	W.Solid(pic.key, "BACKGROUND", 0, { 0.06, 0.06, 0.08, 0.85 }):SetAllPoints(pic.key)
	W.Border(pic.key, T.fieldEdge)
	pic.key.text = W.Text(pic.key, T.fonts.small, T.ink)
	pic.key.text:SetPoint("CENTER", pic.key, "CENTER", 0, 0)
	pic.key:Hide()
	pic.count = W.Text(pic, T.fonts.small, T.ink)
	pic.count:Hide()
	pic.row = { off = false }
	return pic
end

---------------------------------------------------------------------------
-- the list under the sample, for Others waiting
---------------------------------------------------------------------------

local function ListRow(list, i)
	local r = list.rows[i]
	if r then return r end
	r = CreateFrame("Frame", nil, list)
	r:SetHeight(ROW_H)
	r.dot = W.Solid(r, "ARTWORK", 0, { 1, 1, 1, 1 })
	r.dot:SetSize(8, 8)
	r.dot:SetPoint("LEFT", r, "LEFT", 0, 0)
	r.name = W.Text(r, T.fonts.small, T.ink)
	r.name:SetPoint("LEFT", r.dot, "RIGHT", 6, 0)
	r.name:SetWordWrap(false)
	r.why = W.Text(r, T.fonts.small, T.hint)
	r.why:SetWordWrap(false)
	list.rows[i] = r
	return r
end

local function FillList(list, width)
	local p = P()
	local n = Clamp(math.floor(tonumber(p.queueRows) or 3), 1, 5)
	local shown = state.situation == "queue" and p.showQueue == true
	list:SetShown(shown)
	list.count = shown and n or 0
	if not shown then return end
	list:SetSize(width, n * ROW_H)
	for i = 1, #list.rows do list.rows[i]:Hide() end
	for i = 1, n do
		local who = WAITING[i]
		local r = ListRow(list, i)
		r:ClearAllPoints()
		r:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -(i - 1) * ROW_H)
		r:SetWidth(width)
		local c = ns.Prompt.lib.ReasonColor(who[3])
		W.Colour(r.dot, { c[1], c[2], c[3], 1 })
		local entry = { name = who[1], short = who[1], class = who[2], reason = who[3], buff = SampleBuff() }
		local colour = "|cffffffff"
		if p.classColor and RAID_CLASS_COLORS and RAID_CLASS_COLORS[who[2]] then
			colour = "|c" .. (RAID_CLASS_COLORS[who[2]].colorStr or "ffffffff")
		end
		r.name:SetText(colour .. who[1] .. "|r")
		r.why:SetText(Said(ns.Prompt.ReasonText, entry))
		r.name:SetWidth(math.min(120, math.max(60, width * 0.4)))
		r.why:ClearAllPoints()
		r.why:SetPoint("LEFT", r.name, "RIGHT", 8, 0)
		r.why:SetPoint("RIGHT", r, "RIGHT", 0, 0)
		r:Show()
	end
end

---------------------------------------------------------------------------
-- the stage itself
---------------------------------------------------------------------------

local function CurrentKey()
	local p = P()
	return p and p.style
end

-- Whether a look is being tried under the pointer (WidgetsTheme.lua).
local function Trying()
	local t = Card.Trial()
	local p = P()
	return t ~= nil and t.p == p and t.key == (p and p.style) and not t.own
end

local function SituationClicked(b)
	if state.situation == b.id then return end
	state.situation = b.id
	UI().Refresh()
end

local function Press(path)
	local item = UI().Item(path)
	if item and not UI().Disabled(item) then Bind().Run(item) end
end

local function Make(bar)
	local s = CreateFrame("Frame", nil, bar)
	stage = s
	s.well = CreateFrame("Frame", nil, s)
	W.Solid(s.well, "BACKGROUND", -1, T.well):SetAllPoints(s.well)
	W.Border(s.well, T.rule)
	s.note = W.Wrapping(W.Text(s.well, T.fonts.normalSmall, T.hint))
	s.pic = MakePicture(s.well)
	s.list = CreateFrame("Frame", nil, s.well)
	s.list.rows = {}
	-- The tooltip on the sample, drawn beside it on the Tooltip tab.
	s.tip = CreateFrame("Frame", nil, s.well)
	W.Solid(s.tip, "BACKGROUND", -1, { 0.04, 0.04, 0.06, 0.92 }):SetAllPoints(s.tip)
	W.Border(s.tip, T.fieldEdge)
	s.tip.lines = {}
	s.tip:Hide()
	-- The words under the sample: Wearing, the name and the shelf on one line.
	s.eyebrow = W.Text(s, T.fonts.normalSmall, T.hint)
	s.eyebrow:SetWordWrap(false)
	s.name = W.Text(s, T.fonts.normal, T.gold)
	s.name:SetWordWrap(false)
	s.shelf = W.Text(s, T.fonts.small, T.hint)
	s.shelf:SetWordWrap(false)
	s.shelf:SetJustifyH("LEFT")
	s.desc = W.Wrapping(W.Text(s, T.fonts.small, T.inkSoft))
	if s.desc.SetMaxLines then s.desc:SetMaxLines(2) end
	s.moments = {}
	for _, m in ipairs(SITUATIONS) do
		local b = Chip(s, SituationClicked)
		b.id = m[1]
		s.moments[#s.moments + 1] = b
	end
	s.show = Chip(s, function() Press("general.previewStart") end)
	s.move = Chip(s, function() Press("appearance.move") end)
	-- Pointing at the sample shows its tooltip, as pointing at the prompt does.
	s.pic:EnableMouse(true)
	s.pic:SetScript("OnEnter", function(self)
		ns.Guard("options look", function()
			local lines = Stage.TipLines()
			if not lines then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			for _, ln in ipairs(lines) do
				if ln[2] then
					GameTooltip:AddDoubleLine(ln[1], ln[2], 1, 1, 1, 0.8, 0.8, 0.8)
				else
					GameTooltip:AddLine(ln[1], ln[3], ln[4], ln[5], true)
				end
			end
			GameTooltip:Show()
		end)
	end)
	s.pic:SetScript("OnLeave", function() GameTooltip:Hide() end)
	s:SetScript("OnHide", function() Stage.StopFlash() end)
	return s
end

-- The tooltip's box beside the sample: its lines, drawn in the mode chosen.
local function PaintTip(s, x, y, maxWidth)
	local lines = Stage.TipLines()
	local tip = s.tip
	local pinned = Stage.OnTooltipTab()
	if not pinned then
		tip:Hide()
		return
	end
	if not lines then lines = { { L["No tooltip on the prompt."], nil, 0.7, 0.7, 0.7 } } end
	local width, height = 0, 8
	for i, ln in ipairs(lines) do
		local fs = tip.lines[i]
		if not fs then
			fs = W.Text(tip, T.fonts.small, T.ink)
			fs:SetWordWrap(false)
			tip.lines[i] = fs
		end
		local text = ln[2] and (ln[1] .. "  |cffcccccc" .. ln[2] .. "|r") or ln[1]
		fs:SetText(text)
		fs:SetTextColor(ln[3] == 1 and 1 or ln[3], ln[4], ln[5], 1)
		if ln[2] then fs:SetTextColor(1, 1, 1, 1) end
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", tip, "TOPLEFT", 6, -(4 + (i - 1) * 16))
		fs:Show()
		width = math.max(width, math.ceil(W.Measure(fs)))
		height = height + 16
	end
	for i = #lines + 1, #tip.lines do tip.lines[i]:Hide() end
	width = math.min(maxWidth, width + 12)
	tip:SetSize(width, height)
	tip:ClearAllPoints()
	tip:SetPoint("TOPLEFT", s.well, "TOPLEFT", x, -y)
	tip:Show()
	s.tipWidth, s.tipHeight = width, height
end

-- Whether the tab in view is the Tooltip tab.
function Stage.OnTooltipTab()
	local sub = UI() and UI().SubInView and UI().SubInView("appearance")
	return sub ~= nil and sub.key == "appearance.hover"
end

-- What the note Try it left was said about: the flash, the sound and the
-- example in view. Any of them changed, and the note is no longer true.
local function NoteKey()
	local p, snd = P() or {}, ns.db.profile.sound or {}
	return table.concat({ tostring(p.flashStyle), tostring(p.effects), tostring(snd.enabled), tostring(snd.file),
		tostring(snd.owedOnly), tostring(state.situation) }, "|")
end

-- The words and the sample, for the look in view: what a repaint and a look
-- tried under the pointer both ask for. Nothing is placed here.
local function Fill(s)
	local key = CurrentKey()
	if not (key and ns.Looks.list[key]) then return end
	local trying = Trying()
	local title, line = ns.Looks.Card(key)
	-- No upper-casing: a byte-wise upper() corrupts a UTF-8 word (Korean, Chinese).
	s.eyebrow:SetText(trying and L["Trying on"] or L["Wearing"])
	s.name:SetText(W.Trim(title))
	local shelf = ns.Looks.CATEGORY_TITLE[ns.Looks.Category(key)] or ""
	s.shelf:SetText(shelf)
	s.desc:SetText(W.Trim(line))
	local p = P()
	local scale = Clamp(tonumber(p.scale) or 1, 0.5, 3)
	local width = math.floor(Clamp(SAMPLE_W * scale, SAMPLE_MIN, s.maxSample or 520) + 0.5)
	s.pic:SetAlpha(Clamp(tonumber(p.alpha) or 1, 0.1, 1))
	Dress(s.pic, key, width)
	s.drawn = width
	local note = trying and L["Trying on. Click the look to wear it."] or nil
	if not note and scale * SAMPLE_W > (s.maxSample or 520) and width < SAMPLE_W * scale then
		note = L["Scale %s: drawn smaller to fit here"]:format(tostring(scale))
	end
	if not note and Stage.note and Stage.noteSub == (UI().SubInView("appearance") or {}).key
		and Stage.noteKey == NoteKey() then note = Stage.note end
	s.note:SetText(note or "")
end

-- The name's line sized to the words Fill wrote, in the width Paint gave it:
-- Wearing whole, the name as wide as it needs while 40 is left past it, the
-- shelf in what remains, put away where under 20 does.
local function PlaceWords(s)
	local textW = s.textW or SAMPLE_W
	local eyeW = math.ceil(W.Measure(s.eyebrow)) + 2
	s.eyebrow:SetWidth(eyeW)
	local nameW = math.max(20, math.min(math.ceil(W.Measure(s.name)) + 4, textW - eyeW - 6 - NAME_ROOM))
	s.name:SetWidth(nameW)
	local rest = textW - eyeW - 6 - nameW - 10
	s.shelf:SetWidth(math.max(1, rest))
	-- A look named after its shelf (Minimal on Minimal) says it once.
	local shelf = s.shelf:GetText() or ""
	s.shelf:SetShown(rest >= 20 and shelf ~= "" and shelf ~= s.name:GetText())
end

-- The room left of a sample `pw` wide in the middle of a well `room` wide,
-- past the note's inset and a gap before the sample.
local function Gutter(room, pw) return math.floor((room - pw) / 2) - (PAD + 8) - 8 end

-- The note (Trying on, drawn smaller) at the well's top-left, wrapped in the
-- room left of the sample, or under the sample (or its waiting list) where that
-- room is too narrow, on the line Paint keeps for it there.
local function PlaceNote(s)
	local room = s.room or 300
	local gutter = Gutter(room, s.drawn or SAMPLE_W)
	s.noteUnder = gutter < NOTE_MIN
	s.note:ClearAllPoints()
	if s.noteUnder then
		local under = (s.list.count or 0) > 0 and s.list or s.pic
		s.note:SetPoint("TOP", under, "BOTTOM", 0, -2)
		s.note:SetWidth(math.max(60, room - 2 * (PAD + 8)))
		s.note:SetJustifyH("CENTER")
		if s.note.SetMaxLines then s.note:SetMaxLines(1) end
	else
		s.note:SetPoint("TOPLEFT", s.well, "TOPLEFT", PAD + 8, -6)
		s.note:SetWidth(gutter)
		s.note:SetJustifyH("LEFT")
		if s.note.SetMaxLines then s.note:SetMaxLines(3) end
	end
	s.note:SetShown(s.note:GetText() ~= "")
end

-- Everything of the stage placed in `width`, from the top of the bar. Answers
-- its height. The sample and the words are Fill's.
function Stage.Paint(bar, width)
	local s = stage or Make(bar)
	s:ClearAllPoints()
	s:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, 0)
	s:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, 0)
	local room = math.max(300, width - 2 * MARGIN)
	-- The moment buttons and the two actions, measured first.
	local moments = 0
	for _, b in ipairs(s.moments) do
		b.label:SetText(SITUATIONS[_][2]())
		b.w = math.ceil(W.Measure(b.label)) + 22
		moments = moments + b.w + 3
	end
	s.show.label:SetText(ns.Prompt:InTest() and L["Hide it on my screen"] or L["Show it on my screen"])
	s.move.label:SetText(L["Move it"])
	local showW, moveW = math.ceil(W.Measure(s.show.label)) + 22, math.ceil(W.Measure(s.move.label)) + 22
	local actions = showW + moveW + 8
	local right = math.max(moments, actions)
	local sideBySide = room - right - 16 >= 220

	-- The well: the sample alone in its middle.
	s.maxSample = math.max(SAMPLE_MIN, room - 2 * PAD - 150)
	local p = P()
	Fill(s)
	local pw = s.drawn or SAMPLE_W
	local ph = math.floor(pw / 4 + 0.5)
	FillList(s.list, pw)
	local listH = s.list.count * ROW_H
	local wellH = math.max(ph + (listH > 0 and listH + 6 or 0) + 2 * PAD, SAMPLE_MIN / 4 + 2 * PAD)
	-- Too little room beside a big sample: a line under it for the note, kept
	-- whether or not one is written, so a look tried under the pointer fits.
	s.room = room
	if Gutter(room, pw) < NOTE_MIN then wellH = wellH + NOTE_H end
	s.well:ClearAllPoints()
	s.well:SetPoint("TOPLEFT", s, "TOPLEFT", MARGIN, -PAD)
	s.well:SetSize(room, wellH)
	s.pic:ClearAllPoints()
	s.pic:SetPoint("TOP", s.well, "TOP", 0, -PAD)
	s.list:ClearAllPoints()
	s.list:SetPoint("TOPLEFT", s.pic, "BOTTOMLEFT", 0, -6)
	PlaceNote(s)
	-- The tooltip beside the sample on its own tab.
	local pos = p.tooltipPosition == "game" and "corner" or "beside"
	local tipX = (room + pw) / 2 + 10
	if pos == "corner" then tipX = room - PAD - 10 - 150 end
	PaintTip(s, tipX, PAD, math.max(80, room - tipX - PAD - 4))

	-- The words and the buttons under it.
	local y = PAD + wellH + 6
	local textW = sideBySide and (room - right - 16) or room
	s.textW = textW
	-- Wearing, the name and the shelf on one baseline, then the description.
	s.eyebrow:ClearAllPoints()
	s.eyebrow:SetPoint("BOTTOMLEFT", s, "TOPLEFT", MARGIN + 2, -(y + LINE_H))
	s.name:ClearAllPoints()
	s.name:SetPoint("BOTTOMLEFT", s.eyebrow, "BOTTOMRIGHT", 6, 0)
	s.shelf:ClearAllPoints()
	s.shelf:SetPoint("BOTTOMLEFT", s.name, "BOTTOMRIGHT", 10, 0)
	PlaceWords(s)
	s.desc:ClearAllPoints()
	s.desc:SetPoint("TOPLEFT", s, "TOPLEFT", MARGIN + 2, -(y + LINE_H + 2))
	s.desc:SetWidth(textW)
	-- The moments touching, right-aligned beside the words (the actions under
	-- them), or under the words with the actions on their row where they fit.
	local my, ax, ay
	if sideBySide then
		my = y
		ax, ay = MARGIN + room - actions, y + CHIP_H + 6
	else
		my = y + INFO_H + 4
		ax, ay = MARGIN + room - actions, my
		if MARGIN + moments + 12 > ax then ay = my + CHIP_H + 6 end
	end
	local mx = sideBySide and (MARGIN + room - moments + 3) or MARGIN
	for i, b in ipairs(s.moments) do
		b.chosen = b.id == state.situation
		b.label:SetText(SITUATIONS[i][2]())
		b:SetSize(b.w, CHIP_H)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", s, "TOPLEFT", mx, -my)
		ChipLook(b)
		b:Show()
		mx = mx + b.w + 3
	end
	PlaceChip(s.show, s.show.label:GetText(), ax, ay, showW)
	PlaceChip(s.move, s.move.label:GetText(), ax + showW + 8, ay, moveW)
	s.show:SetEnabled(ns.Prompt:InTest() or not InCombatLockdown())
	local moveItem = UI().Item("appearance.move")
	s.move:SetEnabled(moveItem ~= nil and not UI().Disabled(moveItem))
	ChipLook(s.show)
	ChipLook(s.move)
	local bottom = math.max(y + INFO_H, ay + CHIP_H)
	s:Show()
	local height = bottom + PAD
	s:SetHeight(height)
	s.height = height
	return height
end

-- The stage's frame, for the tests; nil until Prompt look has been drawn.
function Stage.Frame() return stage end

-- Put away, with another page.
function Stage.Hide()
	if stage then
		Stage.StopFlash()
		stage:Hide()
	end
	Stage.note = nil
end

-- The look under the pointer changed: the words and the sample, nothing placed.
function Stage.Touch()
	local s = stage
	if not (s and s:IsShown()) then return end
	Fill(s)
	local pw = s.drawn or SAMPLE_W
	s.pic:ClearAllPoints()
	s.pic:SetPoint("TOP", s.well, "TOP", 0, -PAD)
	PlaceWords(s)
	PlaceNote(s)
	return pw
end

---------------------------------------------------------------------------
-- the alert, tried on the sample
---------------------------------------------------------------------------

function Stage.StopFlash()
	local s = stage
	if not s then return end
	s.pic:SetScript("OnUpdate", nil)
	s.pic.flash:Hide()
	s.pic.flashAt = nil
end

local function FlashStep(pic, elapsed)
	pic.flashAt = (pic.flashAt or 0) + elapsed
	local t, total = pic.flashAt, pic.flashTotal or FLASH
	if t >= total then
		Stage.StopFlash()
		return
	end
	local pulses = pic.flashPulses or 1
	local phase = (t / total * pulses) % 1
	local a = math.sin(phase * math.pi)
	pic.flash:SetAlpha(a * (pic.flashStrength or 0.45))
end

-- The flash and the sound the settings give, played over the sample once; the
-- note on the stage says which were not played, and why.
function Stage.PlayAlert()
	local s = stage
	local p = P()
	if not (s and p) then return end
	local said = {}
	local style = p.flashStyle
	Stage.StopFlash()
	if style == "off" then
		said[#said + 1] = L["No flash."]
	else
		local pic = s.pic
		pic.flashPulses = style == "once" and 1 or 3
		pic.flashTotal = style == "once" and 0.7 or FLASH
		pic.flashStrength = p.effects == "calm" and 0.25 or 0.45
		pic.flashAt = 0
		pic.flash:SetAlpha(0)
		pic.flash:Show()
		pic:SetScript("OnUpdate", FlashStep)
		said[#said + 1] = style == "once" and L["One flash."] or L["It flashes until you buff them back."]
	end
	local snd = ns.db.profile.sound
	if not (snd and snd.enabled) then
		said[#said + 1] = L["Sound is off."]
	elseif snd.owedOnly and state.situation ~= "owed" and state.situation ~= "queue" then
		said[#said + 1] = L["No sound: it plays only for people who buff you."]
	else
		ns.Guard("options look", ns.PlayPromptSound, snd.file)
		said[#said + 1] = L["Sound: %s."]:format(tostring(snd.file or ""))
	end
	Stage.note = table.concat(said, " ")
	local sub = UI().SubInView("appearance")
	Stage.noteSub, Stage.noteKey = sub and sub.key, NoteKey()
	if UI().Refresh then UI().Refresh() end
	-- Refresh repainted the sample: the flash goes on over the new one.
end

---------------------------------------------------------------------------
-- the colours as they are now (Colour)
---------------------------------------------------------------------------

local REASONS = {
	{ "owed", function() return L["Buffed me"] end },
	{ "target", function() return L["My target"] end },
	{ "group", function() return L["My group"] end },
	{ "nearby", function() return L["A passer-by"] end },
	{ "asked", function() return L["Asked in chat"] end },
}
local LEGEND_ROW = 24

KIND.legend = {
	Build = function(row)
		row.rows = {}
		row.line = W.Wrapping(W.Text(row.frame, T.fonts.small, T.hint))
		for i = 1, #REASONS do
			local r = {}
			r.swatch = W.Solid(row.frame, "ARTWORK", 0, { 1, 1, 1, 1 })
			r.swatch:SetSize(14, 14)
			r.label = W.Text(row.frame, T.fonts.label, T.ink)
			r.label:SetWordWrap(false)
			row.rows[i] = r
		end
	end,
	Refresh = function(row)
		local p = P() or {}
		local by = p.accentByReason ~= false
		local mode = p.accentMode or "icon"
		local where = {
			icon = L["Shown as a ring round the icon."],
			stripe = L["Shown as a stripe on the left edge."],
			both = L["Shown as a ring and a stripe."],
			off = L["Shown nowhere."],
		}
		row.line:SetText((by and L["Each reason has its own colour."] or L["One colour for everybody."])
			.. " " .. (where[mode] or ""))
		for i, def in ipairs(REASONS) do
			local r = row.rows[i]
			local rr, gg, bb = ns.Prompt:AccentColor(def[1])
			W.Colour(r.swatch, { rr, gg, bb, 1 })
			r.label:SetText(def[2]())
			W.TextColour(r.label, by and T.ink or T.dim)
		end
	end,
	Layout = function(row, width)
		row.line:ClearAllPoints()
		row.line:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, 0)
		row.line:SetWidth(width)
		local y = math.ceil(W.TextHeight(row.line)) + 8
		for i, r in ipairs(row.rows) do
			r.swatch:ClearAllPoints()
			r.swatch:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 2, -(y + 5))
			r.label:ClearAllPoints()
			r.label:SetPoint("LEFT", r.swatch, "RIGHT", 10, 0)
			r.label:SetWidth(math.max(40, width - 30))
			y = y + LEGEND_ROW
		end
		return y
	end,
	Natural = function() return 260 end,
}

---------------------------------------------------------------------------
-- where it sits, on a small screen (Size and place)
---------------------------------------------------------------------------

-- Where each place the prompt can sit, and the prompt itself, fall on a
-- screen drawn at 16 : 9, from the anchors and the offsets the setting keeps.
local function Fractions(point)
	local x = point:find("LEFT") and 0 or (point:find("RIGHT") and 1 or 0.5)
	local y = point:find("TOP") and 0 or (point:find("BOTTOM") and 1 or 0.5)
	return x, y
end

-- The box of a prompt anchored `point` to `relPoint` of the screen at x, y, as
-- fractions of the screen from its top left: left, top, width, height.
local function Box(point, relPoint, x, y, w, h, scale)
	local sw = math.max(1, UIParent:GetWidth())
	local sh = math.max(1, UIParent:GetHeight())
	local rx, ry = Fractions(relPoint)
	local px, py = Fractions(point)
	local ax = rx * sw + (tonumber(x) or 0) * scale
	local ay = ry * sh - (tonumber(y) or 0) * scale
	local left = ax - px * w
	local top = ay - py * h
	return left / sw, top / sh, w / sw, h / sh
end

local MAP_W = 300

local function MapClicked(b)
	local item = UI().Item("appearance.posPreset")
	if item and not UI().Disabled(item) then Bind().Commit(item, b.key) end
end

KIND.placemap = {
	Build = function(row)
		local f = row.frame
		row.screen = CreateFrame("Frame", nil, f)
		W.Solid(row.screen, "BACKGROUND", 0, { 0.10, 0.12, 0.10, 1 }):SetAllPoints(row.screen)
		W.Border(row.screen, T.fieldEdge)
		local function deco(x, y, w, h, c)
			local t = W.Solid(row.screen, "BACKGROUND", 1, c or { 0.06, 0.07, 0.06, 1 })
			t:SetPoint("TOPLEFT", row.screen, "TOPLEFT", 0, 0)
			t.at = { x, y, w, h }
			return t
		end
		row.deco = {
			deco(0.02, 0.03, 0.10, 0.05),
			deco(0.02, 0.62, 0.20, 0.30),
			deco(0.30, 0.93, 0.40, 0.05, { 0.16, 0.17, 0.15, 1 }),
			deco(0.88, 0.03, 0.09, 0.16, { 0.2, 0.22, 0.19, 1 }),
		}
		row.spots = {}
		row.prompt = CreateFrame("Frame", nil, row.screen)
		W.Solid(row.prompt, "ARTWORK", 3, T.gold):SetAllPoints(row.prompt)
		row.hint = W.Wrapping(W.Text(f, T.fonts.small, T.hint))
	end,
	Refresh = function(row)
		local p = P() or {}
		row.hint:SetText(L["Click a place on the map. Move it, above, drags the real prompt."])
		for i, preset in ipairs(ns.POSITION_PRESETS) do
			local b = row.spots[i]
			if not b then
				b = CreateFrame("Button", nil, row.screen)
				b:RegisterForClicks("LeftButtonUp")
				b.edges = W.Border(b, T.fieldEdge)
				W.Solid(b, "HIGHLIGHT", nil, { 1, 1, 1, 0.12 }):SetAllPoints(b)
				b.label = W.Text(b, T.fonts.small, T.ink)
				b.label:SetWordWrap(false)
				b:SetScript("OnClick", function(self) ns.Guard("options look", MapClicked, self) end)
				row.spots[i] = b
			end
			b.key, b.preset = preset.key, preset
			b.label:SetText(preset.name)
			local here = ns.CurrentPositionPreset() == preset.key
			W.BorderColour(b.edges, here and T.gold or T.fieldEdge)
			W.TextColour(b.label, here and T.gold or T.ink)
		end
		row.p = p
	end,
	Layout = function(row, width)
		local p = row.p or P() or {}
		local w = math.min(MAP_W, width)
		local h = math.floor(w * 9 / 16 + 0.5)
		row.screen:ClearAllPoints()
		row.screen:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, 0)
		row.screen:SetSize(w, h)
		for _, t in ipairs(row.deco) do
			t:ClearAllPoints()
			t:SetPoint("TOPLEFT", row.screen, "TOPLEFT", t.at[1] * w, -t.at[2] * h)
			t:SetSize(t.at[3] * w, t.at[4] * h)
		end
		local scale = tonumber(p.scale) or 1
		local pw, ph = (tonumber(p.width) or 220) * scale, (tonumber(p.height) or 44) * scale
		for _, b in ipairs(row.spots) do
			local preset = b.preset
			local l, t, bw, bh = Box(preset.point, preset.relPoint, preset.x, preset.y, pw, ph, scale)
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", row.screen, "TOPLEFT", l * w, -t * h)
			b:SetSize(math.max(8, bw * w), math.max(6, bh * h))
			-- Its name beside it, on the side with room: left of a spot on the
			-- right half of the screen.
			b.label:ClearAllPoints()
			if l + bw / 2 > 0.6 then
				b.label:SetPoint("RIGHT", b, "LEFT", -4, 0)
				b.label:SetJustifyH("RIGHT")
			else
				b.label:SetPoint("LEFT", b, "RIGHT", 4, 0)
				b.label:SetJustifyH("LEFT")
			end
		end
		local l, t, bw, bh = Box(p.point or "BOTTOM", p.relPoint or "BOTTOM", p.x, p.y, pw, ph, scale)
		row.prompt:ClearAllPoints()
		row.prompt:SetPoint("TOPLEFT", row.screen, "TOPLEFT", l * w, -t * h)
		row.prompt:SetSize(math.max(6, bw * w), math.max(4, bh * h))
		row.hint:ClearAllPoints()
		row.hint:SetPoint("TOPLEFT", row.screen, "BOTTOMLEFT", 0, -22)
		row.hint:SetWidth(width)
		return h + 22 + math.ceil(W.TextHeight(row.hint)) + 6
	end,
	Natural = function() return 200 end,
}
