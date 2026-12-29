-- Manners -- options window: the look studio. Prompt look keeps a stage pinned
-- over its tabs (Stage.Paint, drawn by WindowChrome.lua's sub-divisions bar
-- above the chips), and three small widgets of the tabs below it.
--
-- THE STAGE is a sample of the prompt in the look worn and the settings as they
-- stand, redrawn at every paint of the window and at every look tried under
-- the pointer on the cards. It is a plain sample in the window's own frames,
-- never the prompt's secure button. A painted look is laid from its own pieces
-- by the prompt's own rule (Looks/Painted.lua, Layout and Place), so Width,
-- Height, Icon size and the painted key are on it as they are on the prompt;
-- Earlier art, which each look's own code draws, is the look card's picture (so too
-- where a painting does not fit the prompt and is put away: Looks.PutAway). The
-- words, their face and their colours are the cards' (WidgetsTheme.lua,
-- W.LookCard) and what they say comes from the prompt's own renderer for a
-- made-up person (Prompt:RenderPrimary and ReasonText); nothing on it casts,
-- speaks or moves the real one. It stands alone in the middle of its well:
-- looks are chosen on the gallery under the tabs. Under it, on one line, whether
-- it is Wearing the look or Trying it on (a card under the pointer) and the
-- look's name, the look's description under them (the one place the page writes
-- it), the four moments the sample shows (Buffed me, My group, A passer-by,
-- Others waiting, which the Waiting list tab opens on), and two buttons: Show
-- the prompt (Home's own) and Move (the one move mode).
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
local LSM = LibStub("LibSharedMedia-3.0")

local Stage = {}
ns.WindowStage = Stage

local function UI() return ns.WindowUI end
local function Bind() return ns.WindowBind end
local function P() return ns.db and ns.db.profile and ns.db.profile.prompt end

-- The page's margin either side, the stage's padding, and the sample's room.
local MARGIN, PAD = 28, 8
local CHIP_H, GAP, JOINED = T.control, T.gap, T.joined
-- A look card's picture: its width at scale 1, and the least the sample is drawn at.
local SAMPLE_W, SAMPLE_MIN = 300, 120
-- A sample laid from its pieces is drawn this much larger than the prompt at the
-- same scale, and never takes more height than TALL, so that a tall prompt or a
-- big Scale leaves the settings their room.
local ZOOM, TALL = 1.2, 130
-- The most a painting stands over and under its bar, both together, as a share of
-- the bar's height (Lightbringer's): the room the well keeps for any look, so a look
-- tried under the pointer moves nothing.
local REACH = 1.56
-- The prompt's size the cards' pictures were drawn at (the shipped settings).
local CARD_W, CARD_H, CARD_FONT = 220, 44, 13
-- The bright line of the round ring, as a share of its file's half-width.
local RING_ROUND, RING_AT = "Interface\\AddOns\\Manners\\Textures\\Ring", 0.765
-- The plain looks' reason line (Looks/Plain.lua): its colour before any reason's, and
-- how far it is taken towards that.
local PLAIN_REASON, REASON_SHARE = { 0.86, 0.80, 0.68 }, 0.6
-- The room the tooltip is given beside the sample on its own tab.
local TIP_ROOM = 170
local ROW_H = 17
-- The words under the well: the name's line, then two of description.
local INFO_H = 48
local LINE_H = 18
-- The note beside the sample: the least room left of it that the note is
-- written in (else it goes under the sample), and the line kept for it there.
local NOTE_MIN, NOTE_H = 120, 14
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

-- The well's ground: the cards' slate, darker. On the window's own near-black a dark
-- look (Minimal, Ghost, Outline) could not be told from the page.
local WORLD = { 0.137, 0.159, 0.190, 1 }

local FLASH = 1.6

-- The four moments, in the order the buttons stand.
local SITUATIONS = {
	{ "owed", function() return L["Buffed me"] end },
	{ "group", function() return L["My group"] end },
	{ "stranger", function() return L["A passer-by"] end },
	{ "queue", function() return L["Others waiting"] end },
}
local PEOPLE = {
	owed = { "Anna Aim", "PRIEST", "owed", "Wardens of Dawn" },
	group = { "Gwen Hollow", "PALADIN", "group", "Silver Vigil" },
	stranger = { "Brannoc Vale", "WARRIOR", "nearby", "Ironvow" },
}
PEOPLE.queue = PEOPLE.owed
-- In the order they are offered in: who asked, the group, then passers-by.
local WAITING = {
	{ "Lysa Fen", "PRIEST", "asked" },
	{ "Gwen Hollow", "PALADIN", "group" },
	{ "Brannoc Vale", "WARRIOR", "nearby" },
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
local ChipLook = W.ChipLook

local function Chip(parent, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:RegisterForClicks("LeftButtonUp")
	b.fill = W.Solid(b, "BACKGROUND", -1, T.field)
	b.fill:SetAllPoints(b)
	W.ChipWash(b, 0)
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

-- Somebody real in the made-up one's place, while Stage.Lay draws them.
local given

-- A made-up person for the prompt's own renderer.
local function Person(situation)
	if given then return given end
	local who = PEOPLE[situation] or PEOPLE.owed
	local p = P()
	-- A class with nothing for anybody else is shown what its own button says: a buff
	-- of its own run out, or somebody to ask.
	if ns.caps.hasClassBuffs ~= true and situation == "owed" then
		local buff, reason = ns.SampleBuff()
		if reason == "self" then
			local name = ns.plain(UnitName("player")) or who[1]
			return { name = name, short = name, class = ns.caps.class, reason = reason, buff = buff }
		elseif reason == "ask" then
			return { name = who[1], short = who[1], class = "PRIEST", reason = reason, ask = true, buff = buff }
		end
	end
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
-- lines as { left, right, r, g, b, the right half's grey }, in the mode chosen
-- (nil for Off).
function Stage.TipLines()
	local p = P()
	local mode = p and p.tooltip or "short"
	if mode == "off" then return nil end
	local entry = Person(state.situation)
	local spell = ns.EntrySpellName and ns.EntrySpellName(entry) or ""
	local why = Said(ns.Prompt.ReasonText, entry)
	local lines = {}
	local function add(left, right, r, g, b, grey)
		lines[#lines + 1] = { left, right, r or 0.7, g or 0.7, b or 0.7, grey or 0.8 }
	end
	local brief = mode ~= "full"
	if mode == "shift" then add(L["Hold Shift for more"], nil, 0.5, 0.5, 0.5) end
	if not brief then add("Manners", nil, 1, 0.82, 0) end
	add(entry.name, spell, 1, 1, 1)
	if why ~= "" then add(why) end
	if brief and mode ~= "shift" then
		add(L["Click to cast."], L["Hold Shift for more"], 0.75, 0.75, 0.75, 0.5)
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

-- The painting a look is laid from on the sample, or nil for Earlier art, a painting
-- the prompt puts away and a look with none, which wear a card's picture.
local function Painting(key)
	if ns.Looks.EarlierShown(key) or ns.Looks.PutAway(key) then return nil end
	return ns.PaintedData and ns.PaintedData[key]
end

-- The prompt's own size, as the settings have it.
local function Sizes(p)
	return tonumber(p.width) or CARD_W, tonumber(p.height) or CARD_H, tonumber(p.fontSize) or CARD_FONT
end

-- How much larger than the prompt the sample is drawn: the player's Scale, less where
-- the well has no room for it. `any` is what every look may take; one that hangs its
-- ends past the prompt may be held to less by the well's width. Last, whether that is
-- smaller than the prompt itself.
local function Fit(p, d, room)
	local W, H, size = Sizes(p)
	local scale = Clamp(tonumber(p.scale) or 1, 0.5, 3)
	local wanted = ZOOM * scale
	local any = math.min(math.max(wanted, SAMPLE_MIN / W), TALL / (H * REACH))
	local k = any
	if d then
		local g = ns.Looks.Painted.Layout(d, W, H, size)
		k = math.min(any, room / (g.right - g.left))
	end
	return k, any, k < scale - 0.01
end

-- Where a line of the look stands on a prompt of this size: its card's rectangle (at
-- the shipped size) read back into the prompt's own units by the icon, which is the
-- same thing in both, moved with the painting's text and grown with the font.
local function PaintedLine(spec, at, d, g, k, W, H, size, fill)
	local g0 = ns.Looks.Painted.Layout(d, CARD_W, CARD_H, CARD_FONT)
	local unit = 2 * g0.socketR * fill / (at.b - at.t)
	local ox, oy = (at.l + at.r) / 2 * unit * 4 - g0.socketX, (at.t + at.b) / 2 * unit - g0.socketY
	local grown = size / CARD_FONT
	local out = {}
	for key, v in pairs(spec) do out[key] = v end
	local function down(v) return (g.textY + (v * unit - oy - g0.textY) * grown * k) / H end
	out.l = (g.textX + (spec.l * unit * 4 - ox - g0.textX) * k) / W
	out.r = 1 - (CARD_W - (spec.r * unit * 4 - ox)) * k / W
	out.t, out.b = down(spec.t), down(spec.b)
	local em = unit * grown * k / H
	out.size = spec.size * em
	if spec.shadow then
		out.shadow = { x = spec.shadow.x * em, y = spec.shadow.y * em, color = spec.shadow.color }
	end
	if spec.pill then
		out.pill = {}
		for key, v in pairs(spec.pill) do out.pill[key] = v end
		out.pill.t, out.pill.b = down(spec.pill.t), down(spec.pill.b)
		out.pill.lead, out.pill.tail = spec.pill.lead * em, spec.pill.tail * em
	end
	return out
end

-- The reason's colour on the sample's icon and beside it, in `r, g, b`: a round ring on
-- a round icon, four lines round a square one, a stripe left of it, each where Put the
-- colour on asks for it and the look draws it (Looks.AccentKind).
local function Marks(pic, key, round, size, r, g, b)
	local p = P()
	local mode, kind = p.accentMode or "icon", ns.Looks.AccentKind(key)
	local ring = mode ~= "off" and (kind == "ring" or kind == nil and mode ~= "stripe") and p.showIcon ~= false
	local stripe = kind == nil and (mode == "stripe" or mode == "both")
	pic.ringRound:SetShown(ring and round)
	pic.ring:SetShown(ring and not round)
	if ring and round then
		pic.ringRound:ClearAllPoints()
		pic.ringRound:SetPoint("CENTER", pic.icon, "CENTER", 0, 0)
		pic.ringRound:SetSize(size / RING_AT, size / RING_AT)
		pic.ringRound:SetVertexColor(r, g, b, 1)
	elseif ring then
		pic.ring:ClearAllPoints()
		pic.ring:SetPoint("TOPLEFT", pic.icon, "TOPLEFT", -1, 1)
		pic.ring:SetPoint("BOTTOMRIGHT", pic.icon, "BOTTOMRIGHT", 1, -1)
		W.BorderColour(pic.ring.edges, { r, g, b, 1 })
	end
	pic.stripe:SetShown(stripe)
	if stripe then
		W.Colour(pic.stripe, { r, g, b, 1 })
		pic.stripe:ClearAllPoints()
		pic.stripe:SetPoint("TOPRIGHT", pic.icon, "TOPLEFT", -3, 0)
		pic.stripe:SetPoint("BOTTOMLEFT", pic.icon, "BOTTOMLEFT", -6, 0)
	end
end

-- The key bound to the prompt, where this look with these settings shows it.
local function WantedKey(key)
	local choice = P().keycap
	if choice == "hide" or not ns.Looks.DrawsKey(key) then return nil end
	return (choice == "show" or ns.Looks.KeyDefault(key)) and KeyText() or nil
end

-- The painting's pieces at the prompt's own size, `k` times: what is laid here is what
-- Looks/Painted.lua lays on the prompt. Answers the layout and the keycap's letter.
local function LayPainting(pic, key, d, k)
	local Painted = ns.Looks.Painted
	local p = P()
	local W0, H0, size = Sizes(p)
	local g = Painted.Layout(d, W0 * k, H0 * k, size * k)
	pic:SetSize(math.ceil(g.right - g.left), math.ceil(g.y1 - g.y0))
	pic.ground:ClearAllPoints()
	pic.ground:SetPoint("TOPLEFT", pic, "TOPLEFT", -g.left, g.y0)
	pic.ground:SetSize(g.W, g.H)
	pic.picW, pic.picH, pic.file = g.W, g.H, nil
	local bar = pic.bar
	bar.data = d
	for i, part in ipairs({ "left", "middle", "right" }) do bar.pieces[i]:SetTexture(d[part].file) end
	bar.keycap:SetTexture(d.keycap.file)
	Painted.Place(bar, pic.ground, g)
	local text = Painted.KeyFits(g, g.textX, size * k) and WantedKey(key) or nil
	bar.keycap:SetShown(text ~= nil)
	bar.letter:SetShown(text ~= nil)
	if text then
		local short = ns.Looks.ShortKey(text)
		local path = LSM:Fetch("font", p.font) or STANDARD_TEXT_FONT
		local tall, flags = math.max(6, math.floor(math.min((size - 3) * k, g.keyH * 0.7))), g.keyOutline and "OUTLINE" or ""
		if not bar.letter:SetFont(path, tall, flags) or not bar.letter:GetFont() then bar.letter:SetFont(STANDARD_TEXT_FONT, tall, flags) end
		local ink = g.keyInk or { 1, 1, 1 }
		bar.letter:SetTextColor(ink[1], ink[2], ink[3], 1)
		bar.letter:SetText(type(short) == "string" and short ~= "" and short or text)
		bar.letter:ClearAllPoints()
		bar.letter:SetPoint("CENTER", pic.ground, "TOPLEFT", g.keyX, -g.keyY)
	end
	return g, text ~= nil
end

-- What only one of the two samples draws: the card's picture on its slate, or the
-- painting's pieces.
local function ShowSample(pic, painted, file)
	pic.ground:SetShown(not painted)
	for _, t in ipairs(pic.shotEdges) do t:SetShown(not painted) end
	pic.shot:SetShown(not painted and file ~= nil)
	pic.mark:SetShown(not painted and file == nil)
	if not painted then
		for _, t in ipairs(pic.bar.pieces) do t:Hide() end
		pic.bar.keycap:Hide()
		pic.bar.letter:Hide()
	end
end

local function Dress(pic, key, k, width)
	local p = P()
	local d = Painting(key)
	local file = ns.Looks.PreviewFile(key)
	local at = file and ns.Looks.PreviewIcon(key)
	local spec = file and ns.Looks.PreviewText(key)
	if ns.Looks.PutAway(key) then file, at, spec = ns.Looks.PreviewEarlier(key) end
	local look = ns.Looks.Get(key) or ns.Looks.Dress(key)
	local fill = look and look.paintedIconFill or 0.98
	local w, h, g, keyUp
	ShowSample(pic, d ~= nil, file)
	if d then
		g, keyUp = LayPainting(pic, key, d, k)
		w, h = g.W, g.H
	else
		w, h = width, math.floor(width / 4 + 0.5)
		pic:SetSize(w, h)
		pic.ground:ClearAllPoints()
		pic.ground:SetPoint("TOPLEFT", pic, "TOPLEFT", 0, 0)
		pic.ground:SetSize(w, h)
		pic.shot:ClearAllPoints()
		pic.shot:SetAllPoints(pic.ground)
		pic.picW, pic.picH, pic.file = w, h, file
		if file then pic.shot:SetTexture(file) end
	end

	-- The icon: where the look keeps it, as large as Icon size says, round as
	-- the look or Round icon makes it, and the reason's colour round it.
	local person = Person(state.situation)
	local r, gr, b = ns.Prompt:AccentColor(person.reason)
	pic.cover:Hide()
	if at then
		local box = {}
		for name, v in pairs(at) do box[name] = v end
		if p.roundIcon == true and not box.round then
			box.round, box.mask = true, ROUND
		end
		local cx, cy, size
		if d then
			cx, cy, size = g.socketX, g.socketY, ns.Looks.Painted.IconSize(p, g, fill, look and look.IconSize ~= nil,
				look and look.paintedIconMost)
		else
			cx, cy = (at.l + at.r) / 2 * w, (at.t + at.b) / 2 * h
			size = (at.b - at.t) * h * Clamp((tonumber(p.iconSize) or 30) / 30, 0.5, 1.25)
		end
		box.l, box.r, box.t, box.b = (cx - size / 2) / w, (cx + size / 2) / w, (cy - size / 2) / h, (cy + size / 2) / h
		Card.DressIcon(pic, box, Card.BuffIcon())
		if p.showIcon == false then
			-- A painting has its empty socket; a card's picture has an icon in it.
			pic.icon:Hide()
			if not d then
				pic.cover:ClearAllPoints()
				pic.cover:SetPoint("TOPLEFT", pic.ground, "TOPLEFT", at.l * w, -at.t * h)
				pic.cover:SetPoint("BOTTOMRIGHT", pic.ground, "TOPLEFT", at.r * w, -at.b * h)
				pic.cover:Show()
			end
		end
		Marks(pic, key, box.round == true, size, r, gr, b)
	else
		Card.DressIcon(pic, nil, nil)
		pic.ringRound:Hide()
		pic.ring:Hide()
		pic.stripe:Hide()
	end

	-- The two lines, in the look's own rectangles and face.
	local grown = Clamp((tonumber(p.fontSize) or 13) / 13, 0.5, 2.5)
	local showSub = p.showSub ~= false
	if d and showSub then
		local _, H0, size = Sizes(p)
		showSub = H0 >= ns.TwoLineHeight(size, key)
	end
	local lines = { name = nil, reason = nil }
	local count = state.situation == "queue" and #WAITING or 0
	-- A class colour is worked out for the look worn, on its own ground: on another one's
	-- card the name keeps that look's ink (white on the Letter's paper else).
	local named = person
	if key ~= P().style then
		named = {}
		for k, v in pairs(person) do named[k] = v end
		named.class = nil
	end
	local nameText = Said(ns.Prompt.RenderPrimary, named, count)
	local reasonText = Said(ns.Prompt.ReasonText, person)
	if spec and spec.name then
		local shadow = p.textShadow ~= false
		local function line(of)
			if not (d and at) then return CopyLine(of, grown, shadow) end
			local W0, H0, size = Sizes(p)
			local out = PaintedLine(of, at, d, g, k, W0 * k, H0 * k, size, fill)
			if not shadow and ns.Looks.Get(key) == nil then out.shadow = nil end
			if keyUp then out.r = math.min(out.r, (g.keyX - g.keyW / 2 - 4) / w) end
			return out
		end
		local name = line(spec.name)
		if not showSub and spec.reason then
			local under = line(spec.reason)
			name.t = math.min(name.t, under.t)
			name.b = math.max(name.b, under.b)
			name.v = "MIDDLE"
		end
		lines.name = name
		if showSub and spec.reason then
			local reason = line(spec.reason)
			-- A look that has the reason's colour in those words alone.
			if ns.Looks.AccentKind(key) == "line" then
				local base = d and d.ink.reason or PLAIN_REASON
				local share = p.accentMode == "off" and 0 or REASON_SHARE
				reason.color = { base[1] + (r - base[1]) * share, base[2] + (gr - base[2]) * share,
					base[3] + (b - base[3]) * share, 1 }
			end
			lines.reason = reason
		end
	end

	-- How many wait, at the end of the name line or left of the painted key, and the
	-- key at the end of a card's picture.
	pic.key:Hide()
	pic.count:Hide()
	local name = lines.name
	if name then
		local x = name.r * w - (d and 0 or 4)
		local cy = d and g.keyY or (name.t + name.b) / 2 * h
		local text = not d and WantedKey(key) or nil
		if text then
			pic.key.text:SetText(text)
			local wide = math.max(16, math.ceil(W.Measure(pic.key.text)) + 8)
			pic.key:SetSize(wide, 16)
			pic.key:ClearAllPoints()
			pic.key:SetPoint("RIGHT", pic.ground, "TOPLEFT", x, -cy)
			pic.key:Show()
			x = x - wide - 4
		end
		if state.situation == "queue" and p.showCount ~= false then
			pic.count:SetText("+" .. #WAITING)
			pic.count:ClearAllPoints()
			pic.count:SetPoint("RIGHT", pic.ground, "TOPLEFT", x, -cy)
			pic.count:Show()
			if d then
				local room = (x - math.ceil(W.Measure(pic.count)) - 4) / w
				name.r = math.min(name.r, room)
				if lines.reason then lines.reason.r = math.min(lines.reason.r, room) end
			end
		end
	end

	pic.textAt = lines
	for _, which in ipairs({ "name", "reason" }) do
		local line = lines[which]
		if line then
			line.r = math.max(line.r, line.l + 20 / w)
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
		local cr, cg, cb, a = Rgb(p.fontColor, { 1, 1, 1, 1 })
		if not (cr == 1 and cg == 1 and cb == 1) then fs:SetTextColor(cr, cg, cb, a) end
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
	pic.ringRound = pic:CreateTexture(nil, "ARTWORK", nil, 5)
	pic.ringRound:SetTexture(RING_ROUND)
	pic.ringRound:Hide()
	-- A painted look's three pieces under the icon, its keycap and the letter on it.
	pic.bar = { pieces = {} }
	for i = 1, 3 do pic.bar.pieces[i] = pic:CreateTexture(nil, "ARTWORK", nil, 1) end
	pic.bar.keycap = pic:CreateTexture(nil, "ARTWORK", nil, 2)
	pic.bar.letter = pic:CreateFontString(nil, "OVERLAY")
	pic.bar.letter:SetFont(STANDARD_TEXT_FONT, 10, "")
	pic.bar.letter:Hide()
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

-- The same sample for another window (FirstSetup.lua, Home's card): `key`'s look with
-- this player's settings and somebody who has just buffed them, no wider than `room`.
-- Answers its size.
function Stage.Picture(parent) return MakePicture(parent) end

-- `entry`: who the prompt is on, instead of the made-up one.
function Stage.Lay(pic, key, room, entry)
	local was = state.situation
	state.situation, given = "owed", entry
	local d = Painting(key)
	local k = d and Fit(P(), d, room) or 1
	local ok, err = pcall(Dress, pic, key, k, math.min(room, SAMPLE_W))
	state.situation, given = was, nil
	if not ok then error(err, 0) end
	return pic:GetWidth(), pic:GetHeight()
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
	-- Picked, so it stays when the Waiting list tab is left.
	state.before = nil
	if state.situation == b.id then return end
	state.situation = b.id
	UI().Refresh()
end

-- The Waiting list tab opens on Others waiting, the one moment its settings show in;
-- the moment shown before comes back with the next tab.
local function FollowTab()
	local sub = UI().SubInView("appearance")
	local tab = sub and sub.key
	if tab == state.tab then return end
	local was = state.tab
	state.tab = tab
	if tab == "appearance.queue" then
		state.before, state.situation = state.situation, "queue"
	elseif was == "appearance.queue" and state.before then
		state.situation, state.before = state.before, nil
	end
end

local function Press(path)
	local item = UI().Item(path)
	if item and not UI().Disabled(item) then Bind().Run(item) end
end

local function Make(bar)
	local s = CreateFrame("Frame", nil, bar)
	stage = s
	s.well = CreateFrame("Frame", nil, s)
	W.Solid(s.well, "BACKGROUND", -1, WORLD):SetAllPoints(s.well)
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
	-- The words under the sample: Wearing and the name on one line.
	s.eyebrow = W.Text(s, T.fonts.normalSmall, T.hint)
	s.eyebrow:SetWordWrap(false)
	s.name = W.Text(s, T.fonts.normal, T.gold)
	s.name:SetWordWrap(false)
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
					GameTooltip:AddDoubleLine(ln[1], ln[2], ln[3], ln[4], ln[5], ln[6], ln[6], ln[6])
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

-- The tooltip's box beside a sample `pw` wide in a well `room` wide: its lines, in the
-- mode chosen, wrapped in the room there is. Beside the prompt it stands next to the
-- sample; where the game shows tooltips, at the right end. Answers how tall it is, so
-- that the well is made to hold it (nothing on the other tabs).
local function PaintTip(s, room, pw)
	local tip = s.tip
	if not Stage.OnTooltipTab() then
		tip:Hide()
		return 0
	end
	local lines = Stage.TipLines() or { { L["No tooltip on the prompt."], nil, 0.7, 0.7, 0.7 } }
	local most = math.max(60, math.floor((room - pw) / 2) - 10 - PAD)
	local width = 0
	for i, ln in ipairs(lines) do
		local fs = tip.lines[i]
		if not fs then
			fs = W.Wrapping(W.Text(tip, T.fonts.small, T.ink))
			fs:SetJustifyH("LEFT")
			tip.lines[i] = fs
		end
		local text = ln[2] and (ln[1] .. "  " .. (ln[6] == 0.5 and "|cff808080" or "|cffcccccc") .. ln[2] .. "|r") or ln[1]
		fs:SetText(text)
		fs:SetTextColor(ln[3], ln[4], ln[5], 1)
		fs:Show()
		width = math.max(width, math.ceil(W.Measure(fs)) + 1)
	end
	for i = #lines + 1, #tip.lines do tip.lines[i]:Hide() end
	width = math.min(most, width + 12)
	local y = 4
	for i = 1, #lines do
		local fs = tip.lines[i]
		fs:SetWidth(width - 12)
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", tip, "TOPLEFT", 6, -y)
		y = y + math.ceil(W.TextHeight(fs)) + 2
	end
	local height = y + 2
	tip:SetSize(width, height)
	tip:ClearAllPoints()
	if P().tooltipPosition == "game" then
		tip:SetPoint("BOTTOMRIGHT", s.well, "BOTTOMRIGHT", -PAD, PAD)
	else
		tip:SetPoint("TOPLEFT", s.well, "TOPLEFT", math.ceil((room + pw) / 2) + 10, -PAD)
	end
	tip:Show()
	return height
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
-- tried under the pointer both ask for. Nothing is placed here but the sample itself,
-- in the middle of the room Paint kept for any look (s.band).
local function Fill(s)
	local key = CurrentKey()
	if not (key and ns.Looks.list[key]) then return end
	local trying = Trying()
	local title, line = ns.Looks.Card(key)
	-- No upper-casing: a byte-wise upper() corrupts a UTF-8 word (Korean, Chinese).
	s.eyebrow:SetText(trying and L["Trying on"] or L["Wearing"])
	s.name:SetText(W.Trim(title))
	s.desc:SetText(W.Trim(line))
	local p = P()
	local room = s.maxSample or 520
	local d = Painting(key)
	local k, any, held = Fit(p, d, room)
	-- A card's picture is as wide as Scale says, whatever Width and Height are.
	local scale = Clamp(tonumber(p.scale) or 1, 0.5, 3)
	local most = math.min(room, TALL * 4)
	local width = math.floor(Clamp(SAMPLE_W * scale, SAMPLE_MIN, most) + 0.5)
	if not d then held = SAMPLE_W * scale > most end
	local _, H = Sizes(p)
	-- Room for a card's picture wherever a look may wear one, not the look in view alone.
	local card = p.classicArt == true or ns.Looks.PutAway("framed") or ns.Looks.PutAway("minimal")
	s.band = math.ceil(math.max(H * any * REACH, card and width / 4 or 0, SAMPLE_MIN / 4))
	s.pic:SetAlpha(Clamp(tonumber(p.alpha) or 1, 0.1, 1))
	Dress(s.pic, key, k, width)
	s.drawn = s.pic:GetWidth()
	s.pic:ClearAllPoints()
	s.pic:SetPoint("TOP", s.well, "TOP", 0, -(PAD + math.max(0, math.floor((s.band - s.pic:GetHeight()) / 2))))
	local note = trying and L["Trying on. Click the look to wear it."] or nil
	if not note and held then note = L["Scale %s: drawn smaller to fit here"]:format(tostring(scale)) end
	if not note and Stage.note and Stage.noteSub == (UI().SubInView("appearance") or {}).key
		and Stage.noteKey == NoteKey() then note = Stage.note end
	s.note:SetText(note or "")
end

-- The name's line sized to the words Fill wrote, in the width Paint gave it:
-- Wearing whole, the name in what is left.
local function PlaceWords(s)
	local eyeW = math.ceil(W.Measure(s.eyebrow)) + 2
	s.eyebrow:SetWidth(eyeW)
	s.name:SetWidth(math.max(20, math.min(math.ceil(W.Measure(s.name)) + 4, (s.textW or SAMPLE_W) - eyeW - 6)))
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
	FollowTab()
	local room = math.max(300, width - 2 * MARGIN)
	-- The moment buttons and the two actions, measured first.
	local moments = 0
	for _, b in ipairs(s.moments) do
		b.label:SetText(SITUATIONS[_][2]())
		b.w = math.ceil(W.Measure(b.label)) + 22
		moments = moments + b.w + JOINED
	end
	moments = moments - JOINED
	-- A class with nothing for others has the one sample, its own button.
	local alone = ns.caps.hasClassBuffs ~= true
	if alone then state.situation, moments = "owed", 0 end
	s.show.label:SetText(ns.Prompt:InTest() and L["Hide the sample"] or L["Show a sample"])
	s.move.label:SetText(L["Move"])
	local showW, moveW = math.ceil(W.Measure(s.show.label)) + 22, math.ceil(W.Measure(s.move.label)) + 22
	local actions = showW + moveW + GAP
	local right = math.max(moments, actions)
	local sideBySide = room - right - 16 >= 220

	-- The well: the sample alone in its middle, with room beside it for the tooltip on
	-- its own tab.
	s.maxSample = math.max(SAMPLE_MIN, room - 2 * PAD - (Stage.OnTooltipTab() and 2 * TIP_ROOM or 150))
	Fill(s)
	local pw = s.drawn or SAMPLE_W
	FillList(s.list, math.max(SAMPLE_W, pw))
	local listH = s.list.count * ROW_H
	local wellH = math.max((s.band or 0) + (listH > 0 and listH + 6 or 0), PaintTip(s, room, pw)) + 2 * PAD
	-- Too little room beside a big sample: a line under it for the note, kept
	-- whether or not one is written, so a look tried under the pointer fits.
	s.room = room
	if Gutter(room, pw) < NOTE_MIN then wellH = wellH + NOTE_H end
	s.well:ClearAllPoints()
	s.well:SetPoint("TOPLEFT", s, "TOPLEFT", MARGIN, -PAD)
	s.well:SetSize(room, wellH)
	s.list:ClearAllPoints()
	s.list:SetPoint("TOP", s.pic, "BOTTOM", 0, -6)
	PlaceNote(s)

	-- The words and the buttons under it.
	local y = PAD + wellH + 6
	local textW = sideBySide and (room - right - 16) or room
	s.textW = textW
	-- Wearing and the name on one baseline, then the description.
	s.eyebrow:ClearAllPoints()
	s.eyebrow:SetPoint("BOTTOMLEFT", s, "TOPLEFT", MARGIN + 2, -(y + LINE_H))
	s.name:ClearAllPoints()
	s.name:SetPoint("BOTTOMLEFT", s.eyebrow, "BOTTOMRIGHT", 6, 0)
	PlaceWords(s)
	s.desc:ClearAllPoints()
	s.desc:SetPoint("TOPLEFT", s, "TOPLEFT", MARGIN + 2, -(y + LINE_H + 2))
	s.desc:SetWidth(textW)
	-- The moments close together, right-aligned beside the words (the actions under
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
	local mx = sideBySide and (MARGIN + room - moments) or MARGIN
	for i, b in ipairs(s.moments) do
		b.chosen = b.id == state.situation
		b.label:SetText(SITUATIONS[i][2]())
		b:SetSize(b.w, CHIP_H)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", s, "TOPLEFT", mx, -my)
		ChipLook(b)
		b:SetShown(not alone)
		mx = mx + b.w + JOINED
	end
	PlaceChip(s.show, s.show.label:GetText(), ax, ay, showW)
	PlaceChip(s.move, s.move.label:GetText(), ax + showW + GAP, ay, moveW)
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
	PlaceWords(s)
	PlaceNote(s)
	return s.drawn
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

-- In the order they are offered in.
local REASONS = {
	{ "target", function() return L["My target"] end },
	{ "owed", function() return L["Buffed me"] end },
	{ "asked", function() return L["Asked in chat"] end },
	{ "group", function() return L["My group"] end },
	{ "nearby", function() return L["A passer-by"] end },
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
		-- Where the look worn puts it, which for some is one place whatever is picked.
		local kind = mode ~= "off" and ns.Looks.AccentKind(p.style)
		if kind then mode = kind == "line" and "line" or "icon" end
		local where = {
			icon = L["Shown as a ring round the icon."],
			stripe = L["Shown as a stripe on the left edge."],
			both = L["Shown as a ring and a stripe."],
			line = L["Shown on the words that say why."],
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

-- Where the prompt itself falls, for the first setup's small screen (WidgetsPictures.lua).
function ns.WindowPictures.PromptBox()
	local p = P() or {}
	local scale = tonumber(p.scale) or 1
	return Box(p.point or "CENTER", p.relPoint or "CENTER", p.x, p.y, (tonumber(p.width) or 220) * scale, (tonumber(p.height) or 44) * scale, scale)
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
		row.hint:SetText(L["Click a place on the map. Move, above, drags the real prompt."])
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
		row.hint:SetPoint("TOPLEFT", row.screen, "BOTTOMLEFT", 0, -8)
		row.hint:SetWidth(width)
		return h + 8 + math.ceil(W.TextHeight(row.hint)) + 6
	end,
	Natural = function() return 200 end,
}
