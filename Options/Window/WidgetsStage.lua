-- Manners -- options window: the look studio. The prompt has a sample on the cloth over its
-- rows (Stage.Paint, called as the page is laid), and two small widgets of the parts below it.
--
-- THE STAGE is the cloth over The prompt: a sample of the prompt in the look worn and the
-- settings as they stand, redrawn at every paint of the window and at every look tried under
-- the pointer on the cards. It does not scroll, so every change below it is seen as it is made.
-- It is a plain sample in the window's own frames, never the prompt's secure button. A painted
-- look is laid from its own pieces by the prompt's own rule (Looks/Painted.lua, Layout and
-- Place), so Width, Height, Icon size and the painted key are on it as they are on the prompt;
-- Earlier art, which each look's own code draws, is the look card's picture (so too
-- where a painting does not fit the prompt and is put away: Looks.PutAway). The
-- words, their face and their colours are the cards' (WidgetsTheme.lua,
-- W.LookCard) and what they say comes from the prompt's own renderer for a
-- made-up person (Prompt:RenderPrimary and ReasonText); nothing on it casts,
-- speaks or moves the real one. The line under the page's name says which look it is, worn or
-- tried on, and what it is (Stage.Line). Beside the sample stands who waits behind it, and a
-- note where there is one; under it Show a sample, Move (the page's gold button) and
-- the four moments the sample shows (Buffed me, My group, A passer-by, Others waiting).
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

local CHIP_H, JOINED = T.control, T.joined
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
-- A row of the list beside the sample.
local ROW_H = 19
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local FLASH = 1.6
-- The cloth as names are measured against it (W.ClassInk).
local CLOTH = { 0.494, 0.212, 0.286 }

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

-- A button on the window's plate; chosen, a dull amber.
local ChipLook = W.ChipLook

local function Chip(parent, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:RegisterForClicks("LeftButtonUp")
	W.ChipWash(b)
	b.label = W.Text(b, T.fonts.small, T.ink)
	b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.label:SetJustifyH("CENTER")
	b.label:SetWordWrap(false)
	b:SetScript("OnClick", function(self) ns.Guard("options look", onClick, self) end)
	b:SetScript("OnEnable", ChipLook)
	b:SetScript("OnDisable", ChipLook)
	return b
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

-- Somebody real in the made-up one's place, while Stage.Lay draws them; and the room at the
-- right end that something else stands in, the key with it (Stage.Fill).
local given, tail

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
local function Fit(p, d, room, tall, zoom)
	local W, H, size = Sizes(p)
	local scale = Clamp(tonumber(p.scale) or 1, 0.5, 3)
	local wanted = (zoom or ZOOM) * scale
	local any = math.min(math.max(wanted, SAMPLE_MIN / W), (tall or TALL) / (H * REACH))
	local k = any
	if d then
		local g = ns.Looks.Painted.Layout(d, W, H, size)
		k = math.min(any, room / (g.right - g.left), (tall or TALL) / (g.y1 - g.y0))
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
	if tail or choice == "hide" or not ns.Looks.DrawsKey(key) then return nil end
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
	-- Nobody on it: the look and the buff, and not a word.
	if given == false then spec = nil end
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
			if tail then line.r = math.min(line.r, ((d and g.keyX + g.keyW / 2 or w) - tail) / w) end
			line.r = math.max(line.r, line.l + 20 / w)
			local says = which == "name" and nameText or reasonText
			Card.PlaceLine(pic, which, line, says)
			-- Beside a button nothing is cut: a longer line is written smaller, down to two thirds.
			local need, room = tail and W.Measure(pic.lines[which]) or 0, (line.r - line.l) * w - 2
			if need > room then
				line.size = line.size * math.max(0.66, room / need)
				Card.PlaceLine(pic, which, line, says)
			end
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

-- The same as large as a box takes it, whatever Scale says: Home's own. `keep`: the room at its
-- right end that a button or the key stands in, on which it writes nothing; `entry` false for a
-- prompt with nobody on it. Answers its size, how
-- far along its bar the place for a key ends, and whether it is a painting.
function Stage.Fill(pic, key, room, high, entry, keep)
	local was = state.situation
	state.situation, given, tail = "owed", entry, keep or 0
	local d = Painting(key)
	local k = 1
	if d then
		local W0, H0, size = Sizes(P())
		local g = ns.Looks.Painted.Layout(d, W0, H0, size)
		k = math.min(room / (g.right - g.left), high / (g.y1 - g.y0))
	end
	local ok, err = pcall(Dress, pic, key, k, math.min(room, high * 4))
	state.situation, given, tail = was, nil, nil
	if not ok then error(err, 0) end
	-- A painting says for itself where its bar ends: at the far edge of the place for a key.
	local far = pic.picW
	if d then
		local W0, H0, size = Sizes(P())
		local g = ns.Looks.Painted.Layout(d, W0 * k, H0 * k, size * k)
		far = g.keyX + g.keyW / 2
	end
	return pic:GetWidth(), pic:GetHeight(), far, d ~= nil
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
	r.name = W.Text(r, T.fonts.small, T.onCloth)
	r.name:SetPoint("LEFT", r.dot, "RIGHT", 6, 0)
	r.name:SetWordWrap(false)
	r.why = W.Text(r, T.fonts.small, T.onClothSoft)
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
		if p.classColor then
			-- Lifted until it reads on the cloth.
			local cr, cg, cb = W.ClassInk(who[2], CLOTH)
			colour = ("|cff%02x%02x%02x"):format(math.floor(cr * 255 + 0.5), math.floor(cg * 255 + 0.5), math.floor(cb * 255 + 0.5))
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

local function Make()
	local cloth = UI().hall.cloth
	local s = CreateFrame("Frame", nil, cloth)
	stage = s
	s:SetFrameLevel(cloth:GetFrameLevel() + 4)
	s:EnableMouse(false)
	s.note = W.Wrapping(W.Text(s, T.fonts.small, T.onClothSoft))
	s.pic = MakePicture(s)
	-- Where on the screen it stands, at the page's right end (the first setup's small screen).
	s.map = ns.WindowPictures.New(s)
	s.list = CreateFrame("Frame", nil, s)
	s.list.rows = {}
	s.moments = {}
	for _, m in ipairs(SITUATIONS) do
		local b = Chip(s, SituationClicked)
		b.id = m[1]
		s.moments[#s.moments + 1] = b
	end
	s.show = W.Button(s, "", function() Press("general.previewStart") end)
	-- The page's one gold button.
	s.move = W.Button(s, "", function() Press("appearance.move") end)
	s.move.primary = true
	for _, b in ipairs({ s.show, s.move }) do
		b.onCloth = true
		W.ButtonLook(b)
	end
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

-- What the note Try it left was said about: the flash, the sound and the
-- example in view. Any of them changed, and the note is no longer true.
local function NoteKey()
	local p, snd = P() or {}, ns.db.profile.sound or {}
	return table.concat({ tostring(p.flashStyle), tostring(p.effects), tostring(snd.enabled), tostring(snd.file),
		tostring(snd.owedOnly), tostring(state.situation) }, "|")
end

-- The line under the page's name: the look in view and what it is, worn or being tried. The one
-- place the page says it (a card has its name alone).
local function LineOf(key, trying)
	local title, line = ns.Looks.Card(key)
	return (trying and L["Trying on"] or L["Wearing"]) .. " " .. L["%s: %s"]:format("|cfffff5e4" .. W.Trim(title) .. "|r", W.Trim(line))
end

function Stage.Line()
	local key = CurrentKey()
	if not (key and ns.Looks.list[key]) then return "" end
	return LineOf(key, Trying())
end

-- How many units deeper the head is for a line of any look that needs a second one, so that a
-- look tried under the pointer moves nothing. Measured once for a width.
local deeper = {}
function Stage.HeadOver(line, width, size)
	local at = width .. "/" .. size
	if deeper[at] then return deeper[at] end
	local was, most = line:GetText(), 0
	for key in pairs(ns.Looks.list) do
		line:SetText(LineOf(key, true))
		most = math.max(most, UI().TextHeight(line, size))
	end
	line:SetText(was or "")
	deeper[at] = most > size * 1.6 and math.ceil(size * 1.15) or 0
	return deeper[at]
end

-- The sample, for the look in view: what a repaint and a look tried under the pointer both ask
-- for. Nothing is placed here but the sample itself, in the middle of the band the head keeps
-- for any look.
local function Fill(s)
	local key = CurrentKey()
	if not (key and ns.Looks.list[key]) then return end
	local trying = Trying()
	local p, at = P(), UI().Measures().studio
	local room = s.maxSample or 520
	local d = Painting(key)
	local k, _, held = Fit(p, d, room, at.band, at.zoom)
	-- A card's picture is as wide as Scale says, whatever Width and Height are.
	local scale = Clamp(tonumber(p.scale) or 1, 0.5, 3)
	local most = math.min(room, at.band * 4)
	local width = math.floor(Clamp(SAMPLE_W * scale, SAMPLE_MIN, most) + 0.5)
	if not d then held = SAMPLE_W * scale > most end
	s.pic:SetAlpha(Clamp(tonumber(p.alpha) or 1, 0.1, 1))
	Dress(s.pic, key, k, width)
	s.drawn = s.pic:GetWidth()
	s.pic:ClearAllPoints()
	s.pic:SetPoint("LEFT", s, "TOPLEFT", s.left, -(s.top + at.band / 2))
	local note = trying and L["Trying on. Click the look to wear it."] or nil
	if not note and held then note = L["Scale %s: drawn smaller to fit here"]:format(tostring(scale)) end
	if not note and Stage.note and Stage.noteKey == NoteKey() then note = Stage.note end
	s.note:SetText(note or "")
end

-- Beside the sample: who waits behind it, and what there is to know of it, one under the other
-- in the middle of the band.
local BESIDE, BESIDE_LEAST = 40, 220
local function PlaceBeside(s)
	local at = UI().Measures().studio
	local x = s.left + math.ceil(s.drawn or SAMPLE_W) + BESIDE
	local width = math.max(BESIDE_LEAST, s.left + s.room - x)
	FillList(s.list, math.min(300, width))
	local listH, noteH = s.list.count * ROW_H, 0
	local noted = s.note:GetText() ~= ""
	s.note:SetShown(noted)
	if noted then
		s.note:SetWidth(math.min(300, width))
		noteH = math.ceil(W.TextHeight(s.note)) + (listH > 0 and 8 or 0)
	end
	local y = s.top + math.floor((at.band - listH - noteH) / 2)
	s.note:ClearAllPoints()
	s.note:SetPoint("TOPLEFT", s, "TOPLEFT", x, -y)
	s.list:ClearAllPoints()
	s.list:SetPoint("TOPLEFT", s, "TOPLEFT", x, -(y + noteH))
	-- The small screen beside them, where the sample and the list leave it its room.
	local mapH = math.min(150, at.band)
	local mapW = math.floor(mapH * 380 / 214)
	local taken = (listH > 0 or noted) and x + math.min(300, width) or x - BESIDE
	local fits = taken + 24 + mapW <= s.left + s.room and mapH >= 100
	s.map:SetShown(fits)
	if fits then
		s.map:Draw("where", mapW)
		s.map:ClearAllPoints()
		s.map:SetPoint("TOPRIGHT", s, "TOPLEFT", s.left + s.room, -(s.top + math.floor((at.band - mapH) / 2)))
	end
end

-- Whether the open page has the sample on its cloth now.
function Stage.Up()
	local page = UI().Layout().pages[UI().page]
	return page ~= nil and page.stage == true and not UI().Searching() and UI().changedOnly ~= UI().page
end

-- The buttons' widths: Show a sample, Move, then the four moments; and whether all of them stand
-- on one line of the page.
local function Wide(s, width)
	local m = UI().Measures()
	s.show.height, s.move.height = m.hero.button, m.hero.button
	local actions = W.ButtonLabel(s.show, ns.Prompt:InTest() and L["Hide the sample"] or L["Show a sample"], m.hero.button)
		+ W.ButtonLabel(s.move, L["Move"], m.hero.button) + 10
	local moments = 0
	for i, b in ipairs(s.moments) do
		b.label:SetText(SITUATIONS[i][2]())
		b.w = math.ceil(W.Measure(b.label)) + 22
		moments = moments + b.w + (i > 1 and JOINED or 0)
	end
	-- A class with nothing for others has the one sample, its own button.
	s.alone = ns.caps.hasClassBuffs ~= true
	if s.alone then state.situation, moments = "owed", 0 end
	return actions, moments, moments == 0 or actions + 24 + moments <= width
end

-- How deep the head is with the sample on it, `over` units more than a line under the name takes.
function Stage.Head(over)
	local s = stage or Make()
	local m = UI().Measures()
	local _, _, one = Wide(s, UI().PageWidth())
	s.over = over
	return m.studio.head + over + (one and 0 or CHIP_H + 8)
end

-- Everything on the cloth placed. The sample and what stands beside it are Fill's.
function Stage.Paint()
	if not Stage.Up() then return Stage.Hide() end
	local s = stage or Make()
	local m, room = UI().Measures(), UI().PageWidth()
	local at, over = m.studio, s.over or 0
	local cloth = UI().hall.cloth
	s:ClearAllPoints()
	s:SetPoint("TOPLEFT", cloth, "TOPLEFT", 0, 0)
	s:SetSize(UI().WIDTH - m.rail, UI().HEADER)
	s.left, s.top, s.room = m.x, at.y + over, room
	s.maxSample = math.max(SAMPLE_MIN, room - BESIDE - BESIDE_LEAST)
	Fill(s)
	PlaceBeside(s)

	local actions, moments, one = Wide(s, room)
	local y = at.buttons + over
	local x = m.x
	for _, b in ipairs({ s.show, s.move }) do
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", s, "TOPLEFT", x, -y)
		x = x + b:GetWidth() + 10
	end
	s.show:SetEnabled(ns.Prompt:InTest() or not InCombatLockdown())
	local moveItem = UI().Item("appearance.move")
	s.move:SetEnabled(moveItem ~= nil and not UI().Disabled(moveItem))
	-- The four moments close together at the page's right end, or on a line of their own.
	local mx, my = m.x + room - moments, y + math.floor((m.hero.button - CHIP_H) / 2)
	if not one then mx, my = m.x, y + m.hero.button + 8 end
	for _, b in ipairs(s.moments) do
		b.chosen = b.id == state.situation
		b:SetSize(b.w, CHIP_H)
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", s, "TOPLEFT", mx, -my)
		ChipLook(b)
		b:SetShown(not s.alone)
		mx = mx + b.w + JOINED
	end
	-- One light, behind the sample.
	UI().heroLamp = { m.x + (s.drawn or SAMPLE_W) / 2, s.top + at.band / 2, 330, at.band }
	s:Show()
	return actions
end

-- The stage's frame, for the tests; nil until Prompt look has been drawn.
function Stage.Frame() return stage end

-- Put away, with another page.
function Stage.Hide()
	if stage and stage:IsShown() then
		Stage.StopFlash()
		stage:Hide()
		UI().heroLamp = nil
	end
	Stage.note = nil
end

-- The look under the pointer changed: its line, the sample and what stands beside it.
function Stage.Touch()
	local s = stage
	if not (s and s:IsShown()) then return end
	Fill(s)
	PlaceBeside(s)
	W.SetName(UI().header.line, Stage.Line())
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
	Stage.noteKey = NoteKey()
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

local MAP_W = 420

local function MapClicked(b)
	local item = UI().Item("appearance.posPreset")
	if item and not UI().Disabled(item) then Bind().Commit(item, b.key) end
end

KIND.placemap = {
	Build = function(row)
		local f = row.frame
		row.screen = CreateFrame("Frame", nil, f)
		W.Plate(row.screen, "Field")
		local function deco(x, y, w, h, c)
			local t = W.Solid(row.screen, "BACKGROUND", 1, c or { 0.180, 0.133, 0.141, 1 })
			t:SetPoint("TOPLEFT", row.screen, "TOPLEFT", 0, 0)
			t.at = { x, y, w, h }
			return t
		end
		row.deco = {
			deco(0.02, 0.03, 0.10, 0.05),
			deco(0.02, 0.62, 0.20, 0.30),
			deco(0.30, 0.93, 0.40, 0.05),
			deco(0.88, 0.03, 0.09, 0.16),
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
			-- Its name beside it, on the side with room for it.
			b.label:ClearAllPoints()
			if (l + bw) * w + 8 + W.Measure(b.label) > w then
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
