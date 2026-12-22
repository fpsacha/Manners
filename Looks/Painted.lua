-- Manners -- painted looks: a look's frame drawn from one painting instead of
-- the art its own code laid out.
--
-- THE IDEA. A painting of the whole bar (art/looks/<key>/, not shipped) is cut by
-- tools/make_painted_look.py into three pieces -- the LEFT end with the icon's
-- socket, the MIDDLE run the game stretches, the RIGHT end with the keycap and the
-- end ornament -- written to Textures/Painted/<Key>/, with every number the game
-- needs in Looks/PaintedData.lua (ns.PaintedData), all of it as fractions of the
-- bar's core height, so any prompt size works. This file lays the three pieces
-- behind the words of a look that has such data, and leaves everything else to
-- the look: its Attention, Flourish, outcome, reason colouring, chips, list,
-- fight, hover and its moving layers.
--
-- HOW A LOOK TAKES IT UP. Nothing is called from the look's own Build, Apply,
-- Styled or Hide: at load this file wraps those four methods of every look
-- ns.PaintedData names (so the look's own code reads as it did, and the diff to
-- wire a look is a few fields and two small methods). On the look:
--
--   paintedHides       the names of the look's fields (a region, or a list of
--                      them) its painted frame replaces: kept hidden while the
--                      painting is up, whatever the look's own code shows.
--   paintedIconFill    how much of the socket's width the icon fills (0.98).
--   paintedIconMost    the most of it the icon fills at the largest Icon size (all of
--                      it), on a look whose reason's colour lies round the icon there.
--   paintedWordsEnd    where the words end, in core heights from the bar's right, on
--                      a look whose well stops short of its keycap (Painted.Layout).
--   PaintedPlace(g, p, above) -> textX, chipRoom   optional. After the look's own
--                      Apply and after this file has laid the pieces and put the
--                      icon in the socket: move what the look keeps (its lights,
--                      its tags, the moving layers) onto the painting, by `g`
--                      (Painted.Layout, below). Returns where the text starts
--                      and the room the lines keep at the right with the chip
--                      up (nil: g.textX, and the look's own chipRoom).
--   PaintedEnd(x)      optional, with PaintedPlace. Where the look's lines, its
--                      count and what runs beside them end: `x` (Painted.LineEnd),
--                      told by the look's own PaintedPlace and again when a key
--                      bound or unbound since moves it.
--   PaintedStyled(g)   optional. After the look's own Styled and after the ink
--                      was set to the painted well's: colours read against it.
--   Painted.Tone(look, r, g, b, grey)   from the look's own dressing (a fight's
--                      dim, a refusal's grey): the pieces in that colour.
--
-- THE SWITCH. *Earlier art* (prompt.classicArt, on the Look page) draws every look
-- exactly as before: with it on, the wrapped methods are the look's own and nothing
-- of this file is on the screen (its pieces hidden, every muffled region given
-- back its own Show).
--
-- Painted.Socket cuts a painting's icon socket out alone, for the small consumables
-- button (Modules/MyBuffs/Supplies.lua) to wear.
--
-- The rules every look keeps hold here: the pieces are textures of `art` (never
-- anchored to by a secure frame), coloured through Looks.Colour, laid out only in
-- Apply (ApplyStyle, out of combat), with no pcall and no OnUpdate.

local _, ns = ...
local Looks = ns.Looks
local Colour = Looks.Colour

local Painted = {}
Looks.Painted = Painted

local PARTS = { "left", "middle", "right" }
-- A painting in dark ink: the contrast a class colour and a colour code are
-- held to on it, and how far a class colour is first taken to the ink (the
-- figures the letter's parchment wears).
local DARK_CONTRAST, DARK_INK_SHARE = 5, 0.55
-- The keycap is a fourth piece (art.keycap), over the right end.
local ICON_FILL = 0.98

-- Whether the player wants the painted frames: Earlier art is off.
local function Wanted()
	local p = ns.db and ns.db.profile and ns.db.profile.prompt
	return not (p and p.classicArt)
end

-- Whether the look draws from its painting now.
function Painted.On(look)
	local art = look and look.paintedArt
	return art ~= nil and art.on == true
end

---------------------------------------------------------------------------
-- muffling: a region the painting replaces stays hidden whatever the look's
-- own code shows, and gets its own Show back when the painting goes
---------------------------------------------------------------------------

local function Noop() end
local function StayHidden(self) self:Hide() end

local function Muffle(t)
	if t.paintedMuffled then return end
	-- What the region held under these names itself (nil for a method it takes
	-- from its kind), put back as it was.
	t.paintedMuffled = { rawget(t, "Show") or false, rawget(t, "SetShown") or false }
	t:Hide()
	t.Show = Noop
	t.SetShown = StayHidden
end

local function Unmuffle(t)
	local saved = t.paintedMuffled
	if not saved then return end
	t.Show = saved[1] or nil
	t.SetShown = saved[2] or nil
	t.paintedMuffled = nil
end

-- Every region a look names: a field holding a region, or a list of them.
local function Each(look, fn)
	for _, field in ipairs(look.paintedHides or {}) do
		local v = look[field]
		if type(v) == "table" then
			if type(v.Hide) == "function" then
				fn(v)
			else
				for _, t in ipairs(v) do
					if type(t) == "table" and type(t.Hide) == "function" then fn(t) end
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- layout
---------------------------------------------------------------------------

-- Where everything goes for a prompt W x H, in units from art's top left, y
-- running down. The core fills the prompt's height; the middle takes what the
-- two ends leave. On a prompt too short for the whole painting the ends are cut
-- back, the left first (from its inner side: the well, never the socket nor
-- where the text starts), then the right (never the keycap nor the ornament);
-- shorter still, the whole bar is drawn smaller, centred in the height.
--
-- The words want ROOM_EMS of the font's size between the well's start and the
-- keycap. Where the prompt is too short for that, the painting's two ends hang
-- past its edges, as far as is wanted and no further than the data allows (the
-- left one never past the socket's hole, the right one never past the
-- keycap), the left first; the prompt itself (the secure button) is the size the
-- player set. On a painting with slim ends nothing hangs. `wordsEnd`: a look
-- whose words stop short of its keycap (Leather, at its well's end) says where, in
-- core heights from the bar's right.
local ROOM_EMS = 9.5
-- The least a keycap is drawn across, in core heights: painted smaller, its key
-- could not be read beside the name. It grows from its right side, so what is
-- painted past it stays clear, and with no well to stand in (a bare look, its
-- keycap on a line) from its foot.
local KEY_LEAST = 0.40

function Painted.Layout(d, W, H, fontSize, wordsEnd)
	local unit = math.max(1, H)
	local grow = math.max(1, KEY_LEAST / d.keycap.w)
	local keyW = d.keycap.w * grow
	local keyX = d.keycap.x + (keyW - d.keycap.w) / 2
	local keyY = d.keycap.y - (d.bare and (grow - 1) * d.keycap.h / 2 or 0)
	local keyRight = keyX + keyW / 2
	local short = ROOM_EMS * (fontSize or 0) - (W - (d.textX + math.max(wordsEnd or 0, keyRight)) * unit)
	local hl, hr = 0, 0
	if short > 0 then
		hl = math.min(short, (d.hangLeft or 0) * unit)
		hr = math.min(short - hl, (d.hangRight or 0) * unit)
	end
	local left, right = -hl, W + hr
	local L, R = d.left.w, d.right.w
	local lw, rw = L, R
	local over = L + R - (right - left) / unit
	if over > 0 then
		local cut = math.min(over, math.max(0, L - d.leftMin))
		lw, over = L - cut, over - cut
		cut = math.min(over, math.max(0, R - d.rightMin))
		rw, over = R - cut, over - cut
		if over > 0 then
			-- Drawn smaller: the hangs keep their share of the smaller core.
			local hlu, hru = hl / unit, hr / unit
			unit = W / (lw + rw - hlu - hru)
			hl, hr = hlu * unit, hru * unit
			left, right = -hl, W + hr
		end
	end
	local top = (H - unit) / 2
	local g = {
		unit = unit, top = top, W = W, H = H, left = left, right = right, hangL = hl, hangR = hr,
		y0 = top - d.above * unit, y1 = top + (1 + d.below) * unit,
		x1 = left + lw * unit, x2 = right - rw * unit,
		-- The texcoords of the two ends where they were cut back.
		leftR = d.left.r * lw / L, rightL = d.right.r * (1 - rw / R),
		socketX = left + d.socket.x * unit, socketY = top + d.socket.y * unit, socketR = d.socket.r * unit,
		square = d.socket.shape ~= "round",
		textX = left + d.textX * unit, textY = top + d.textY * unit,
		keyX = right - keyX * unit, keyY = top + keyY * unit,
		keyW = keyW * unit, keyH = d.keycap.h * grow * unit, keyGrow = grow,
		endX = right - d.ornament.x * unit, endY = top + d.ornament.y * unit,
		wellTop = top + d.well.top * unit, wellBottom = top + d.well.bottom * unit,
		keyInk = d.keyInk, keyOutline = d.keyOutline,
	}
	if g.x2 < g.x1 then g.x2 = g.x1 end
	return g
end

local function Box(t, rel, x0, y0, x1, y1)
	t:ClearAllPoints()
	t:SetPoint("TOPLEFT", rel, "TOPLEFT", x0, -y0)
	t:SetPoint("BOTTOMRIGHT", rel, "TOPLEFT", x1, -y1)
end

-- How far the middle reaches under each end: the pieces butted edge to edge
-- meet at a fraction of a pixel, and the game can leave a hairline of the
-- world between them there (not on a see-through pane, which would show the
-- overlap: Place).
local SEAM = 1

-- The three pieces over the layout (and Prompt/Panel.lua's framed painting's).
local function Place(art, rel, g)
	local d, s = art.data, art.pieces
	Box(s[1], rel, g.left, g.y0, g.x1, g.y1)
	s[1]:SetTexCoord(0, g.leftR, 0, d.left.b)
	-- A look with a shadow round it has the shadow's band taken off each end's
	-- inner edge (tools/make_painted_look.py, seam): the middle covers it all.
	local seam = math.max(SEAM, (d.seam or 0) * g.unit)
	-- A see-through pane (the data's pane) drawn twice where the pieces overlap would show a darker line down the bar there: its pieces meet edge to edge instead.
	if d.pane then seam = 0 end
	Box(s[2], rel, g.x1 - seam, g.y0, g.x2 + seam, g.y1)
	s[2]:SetTexCoord(0, d.middle.r, 0, d.middle.b)
	Box(s[3], rel, g.x2, g.y0, g.right, g.y1)
	s[3]:SetTexCoord(g.rightL, d.right.r, 0, d.right.b)
	s[1]:Show()
	s[2]:SetShown(g.x2 - g.x1 > 0.5)
	s[3]:Show()
	-- The keycap, a piece of its own over the right end (the frame under it is
	-- whole): where the keycap is painted, at the painting's own scale (or grown
	-- to KEY_LEAST).
	local c, k = d.keycap, art.keycap
	local u = g.unit * g.keyGrow
	local kx, ky = g.keyX + c.dx * u, g.keyY + c.dy * u
	Box(k, rel, kx - c.pw * u / 2, ky - c.ph * u / 2, kx + c.pw * u / 2, ky + c.ph * u / 2)
	k:SetTexCoord(0, c.r, 0, c.b)
end
Painted.Place = Place

-- A painting's socket cut out on its own, for a small button in the look's own art (Modules/MyBuffs/Supplies.lua): the left piece's texcoords of a square round the icon's hole, as far as the rim reaches (SOCKET_RIM times the hole's radius) and never past the piece, the share of that square the icon fills, and whether the socket is round.
local SOCKET_RIM = 1.45
function Painted.Socket(d)
	local s, l = d.socket, d.left
	local tall = d.above + 1 + d.below
	local h = math.min(s.r * SOCKET_RIM, s.x, l.w - s.x, s.y + d.above, 1 + d.below - s.y)
	return (s.x - h) / l.w * l.r, (s.x + h) / l.w * l.r, (d.above + s.y - h) / tall * l.b, (d.above + s.y + h) / tall * l.b, s.r * ICON_FILL / h, s.shape == "round"
end

-- The least room, in ems of the font's size, the words keep between where they
-- start and the keycap: on a prompt too narrow for the painting (the bar drawn
-- smaller) the keycap and its letter step aside, as the earlier art's key tag
-- did, rather than stand where the name must go.
local KEY_ROOM_EMS = 4

-- Whether the painted keycap is up: the painting up, a key bound to the prompt,
-- and Show my key on the prompt (Looks.KeyWanted) asking for it; and not over
-- an outcome, which the look's own letter leaves too, nor where the look found no
-- room for the key's label (keyAside, the Warrior's).
function Painted.KeyShown(look)
	local art = look and look.paintedArt
	return art ~= nil and art.on == true and art.keyFits ~= false and Looks.KeyWanted(look)
		and Looks.BoundKey() ~= nil and not look.outcomeOn and not look.keyAside
end

-- Whether the words keep KEY_ROOM_EMS beside the keycap where they start at
-- textX (art.keyFits, read by KeyShown; the framed painting asks it itself).
local function KeyFits(g, textX, fontSize)
	return g.keyX - g.keyW / 2 - textX >= KEY_ROOM_EMS * (fontSize or 0)
end
Painted.KeyFits = KeyFits

-- Where a look's lines, and the count after them, end on the painting: at the
-- keycap's near side while a key is bound and wanted on the prompt, at its far
-- side while none is, so no line is cut beside an empty place. An outcome, which
-- hides the keycap for a moment, does not ask here: the words would jump. A well
-- that ends before its keycap (the data's band) keeps its lines short of it.
function Painted.LineEnd(look, g)
	local art = look.paintedArt
	if art.data.band or (art.keyFits ~= false and Looks.KeyWanted(look) and Looks.BoundKey() ~= nil) then
		return g.keyX - g.keyW / 2
	end
	return g.keyX + g.keyW / 2
end

-- The key's letter held to its keycap: a label too wide for it at the look's
-- own size (two modifiers, a controller's two buttons) is written smaller, its
-- glyphs with it. Letters stop at KEY_FONT_LEAST; between glyphs there is only a
-- plus to read, so those go on to KEY_GLYPH_LEAST, and may fill the keycap to
-- its rim. Measured when the label changes.
-- KeyFont is told once a look has set the letter's face and size.
local KEY_FONT_LEAST, KEY_GLYPH_LEAST = 7, 5
function Painted.KeyFont(look)
	local art, fs = look.paintedArt, look.keyText
	if art and fs then
		local path, size, flags = fs:GetFont()
		art.keyFont = path and { path, size, flags or "" } or nil
		art.keyStale = true
	end
end

function Painted.FitKey(look)
	local art, fs = look.paintedArt, look.keyText
	-- No layout yet: a look put on again asks from its own Apply (Luxe).
	local font = art and art.g and art.keyFont
	if not (font and fs) then return end
	local text = fs:GetText()
	if type(text) ~= "string" or text == "" or (text == art.keyCut and not art.keyStale) then return end
	local label = text == art.keyCut and art.keyLabel or text
	local glyphs = label:find("|A:", 1, true) ~= nil
	local size, room = font[2], art.g.keyW - (glyphs and 0 or 2)
	local least = glyphs and KEY_GLYPH_LEAST or KEY_FONT_LEAST
	fs:SetFont(font[1], size, font[3])
	fs:SetText(label)
	local w = look.kit.TextWidth(fs)
	while w and w > room and size > least do
		size = size - 1
		fs:SetFont(font[1], size, font[3])
		local k = size / font[2]
		fs:SetText((label:gsub("(|A:[^:|]+):(%d+):(%d+)", function(glyph, h, wide)
			return ("%s:%d:%d"):format(glyph, h * k + 0.5, wide * k + 0.5)
		end)))
		w = look.kit.TextWidth(fs)
	end
	art.keyLabel, art.keyCut, art.keyStale = label, fs:GetText(), nil
end

local function ShowKeycap(look)
	local art = look.paintedArt
	if not art then return end
	-- Never over a prompt a press does nothing on (unlocked, nobody armed): the
	-- letter leaves it there, and the keycap was drawn blank.
	local up = Painted.KeyShown(look) and Looks.KeyActs(look.kit)
	art.keycap:SetShown(up)
	-- The look's own letter goes with the keycap it is written on.
	if not up and art.on and look.keyText then look.keyText:Hide() end
end

-- How wide the icon is in a painted socket: `fill` of its hole at the default Icon
-- size, smaller or larger as the setting says, never past the hole (or `reach` of it:
-- paintedIconMost). An icon held
-- down only by a small prompt (ns.IconCeiling) fills the socket as the default does.
-- `fixed`: a look that says its own size has the slider greyed out, so it is not read.
-- The framed and minimal paintings (Prompt/Panel.lua) and the options' sample ask it too.
function Painted.IconSize(p, g, fill, fixed, reach)
	local size = 2 * g.socketR * (fill or ICON_FILL)
	local asked = not fixed and tonumber(p and p.iconSize)
	if asked and asked > 0 then
		local most = ns.IconCeiling(p)
		local scale = math.max(0.5, math.min(1.25, math.min(asked, most) / math.min(30, most)))
		size = math.min(2 * g.socketR * (reach or 1), size * scale)
	end
	return size
end

-- The icon's size on a look whose painting sets it whatever the slider says
-- (its IconSize, which the options page quotes), or nil under Earlier art.
function Painted.OwnIconSize(look, p)
	local d = ns.PaintedData and ns.PaintedData[look.key]
	if not d or p.classicArt then return nil end
	local g = Painted.Layout(d, p.width or 220, p.height or 44, p.fontSize)
	return math.floor(Painted.IconSize(p, g, look.paintedIconFill, true) + 0.5)
end

-- The live spell icon in the socket; its shape (a mask) is the look's own, by
-- its own rule about "Round the icon off".
local function PlaceIcon(look, kit, g, p)
	local size = Painted.IconSize(p, g, look.paintedIconFill, look.IconSize ~= nil, look.paintedIconMost)
	g.iconSize = size
	local icon = kit.icon
	icon:ClearAllPoints()
	icon:SetSize(size, size)
	icon:SetPoint("CENTER", kit.art, "TOPLEFT", g.socketX, -g.socketY)
end

-- The painting taken down: its pieces hidden, every muffled region given back.
local function Release(look)
	local art = look.paintedArt
	if not art then return end
	art.on, art.g, art.keyFits = false, nil, nil
	for _, t in ipairs(art.pieces) do t:Hide() end
	art.keycap:Hide()
	Each(look, Unmuffle)
end

function Painted.Tone(look, r, g, b, grey)
	local art = look.paintedArt
	if not (art and art.on) then return end
	for _, t in ipairs(art.pieces) do
		t:SetDesaturated(grey and true or false)
		Colour(t, r, g, b)
	end
	art.keycap:SetDesaturated(grey and true or false)
	Colour(art.keycap, r, g, b)
end

-- The player chose a font colour of their own (AceDB keeps only a change).
local function ChosenColour(p)
	local d = ns.defaults and ns.defaults.profile.prompt.fontColor
	local c = p and p.fontColor
	if type(c) ~= "table" or type(d) ~= "table" then return false end
	for i = 1, 3 do
		if math.abs((c[i] or 1) - (d[i] or 1)) > 0.002 then return true end
	end
	return false
end

-- A painting with words in ink of its own (dark on a light ground: the data's
-- ink.name and ink.reason): the name and the reason line in it, held to the
-- ground's contrast, and no shadow (a dark shadow under dark ink smudges it).
-- The reason's tint and a class colour take it from there (the look's
-- PaintReason over ink.sub; classContrast and classInk on the look).
local function DarkInk(kit, words, p)
	if not ChosenColour(p) then
		local n = words.name
		local r, g, b = kit.Legible(n[1], n[2], n[3], 4.5)
		kit.name:SetTextColor(r, g, b, 1)
	end
	local c = words.reason
	local r, g, b = kit.Legible(c[1], c[2], c[3], 4.5)
	kit.ink.sub = { r, g, b }
	kit.sub:SetTextColor(r, g, b, 1)
	kit.name:SetShadowOffset(0, 0)
	kit.sub:SetShadowOffset(0, 0)
end

-- The ground the words stand on: the painted well at its darkest and its
-- brightest, whatever panel colour was picked for the art before the paintings.
local function Ground(ink, d)
	ink.light, ink.lo, ink.hi = d.ink.light, d.ink.lo, d.ink.hi
	ink.codes = {}
end

---------------------------------------------------------------------------
-- the wrapping
---------------------------------------------------------------------------

function Painted.Wrap(look, d)
	local build, apply, styled, hide, chip = look.Build, look.Apply, look.Styled, look.Hide, look.Chip
	-- Words in the painting's own dark ink on a light ground: a class-coloured
	-- name and every colour code taken dark enough to read on it, the name
	-- first part of the way to the ink (Looks/Looks.lua: classContrast,
	-- classInk), unless the look says so itself (Letter's own figures).
	if d.ink.light == false and d.ink.name and look.classContrast == nil then
		local n = d.ink.name
		look.classContrast, look.codeContrast = DARK_CONTRAST, DARK_CONTRAST
		look.classInk = { n[1], n[2], n[3], DARK_INK_SHARE }
	end

	function look:Build(kit)
		build(self, kit)
		local pieces = {}
		for i, part in ipairs(PARTS) do
			local t = kit.art:CreateTexture(nil, "BACKGROUND", nil, -5)
			t:SetTexture(d[part].file)
			t:Hide()
			Looks.Hold(t)
			pieces[i] = t
		end
		local keycap = kit.art:CreateTexture(nil, "BACKGROUND", nil, -4)
		keycap:SetTexture(d.keycap.file)
		keycap:Hide()
		Looks.Hold(keycap)
		self.paintedArt = { data = d, pieces = pieces, keycap = keycap, on = false }
	end

	function look:Apply(p, above)
		local art = self.paintedArt
		-- A plain look (Looks/Plain.lua) has no earlier art: Earlier art leaves
		-- it painted.
		if not (art and (Wanted() or self.paintedOnly)) then
			Release(self)
			return apply(self, p, above)
		end
		Each(self, Muffle)
		art.on = true
		local textX, chipRoom = apply(self, p, above)
		local g = Painted.Layout(d, p.width, p.height, p.fontSize, self.paintedWordsEnd)
		g.round = Looks.roundAlways[self.key] == true or Looks.roundPainted[self.key] == true or p.roundIcon == true
		art.g = g
		Place(art, self.kit.art, g)
		-- The keycap only where the words keep their room beside it, known
		-- before the look places what it keeps (it may ask KeyShown).
		art.keyFits = KeyFits(g, g.textX, p.fontSize)
		ShowKeycap(self)
		PlaceIcon(self, self.kit, g, p)
		art.lineEnd = Painted.LineEnd(self, g)
		if self.PaintedPlace then
			local x, room = self:PaintedPlace(g, p, above)
			return x or g.textX, room or chipRoom
		end
		return g.textX, chipRoom
	end

	function look:Styled(p, twoLine)
		local art = self.paintedArt
		local on = art and art.on
		local kit = self.kit
		if on then
			-- Before the look's own colours, which are chosen by the ground: with a
			-- light Panel colour they came out dark, on a painting that is not. The
			-- name Prompt wrote dark for that panel goes light again with them.
			local ink = kit.ink
			if d.ink.light and not ink.light and not ChosenColour(p) then
				local alpha = type(p.fontColor) == "table" and tonumber(p.fontColor[4]) or 1
				kit.name:SetTextColor(1, 1, 1, alpha)
				if p.textShadow ~= false then
					kit.name:SetShadowColor(0, 0, 0, 0.9)
					kit.name:SetShadowOffset(1, -1)
				end
			end
			Ground(ink, d)
		end
		if styled then styled(self, p, twoLine) end
		if not on then return end
		-- Again after them, for a look that wrote a ground of its own.
		Ground(kit.ink, d)
		if d.ink.name then DarkInk(kit, d.ink, p) end
		if self.PaintedStyled then self:PaintedStyled(art.g) end
		Painted.KeyFont(self)
	end

	function look:Hide()
		hide(self)
		Release(self)
	end

	-- At every repaint: the keycap follows a key bound or unbound since, and
	-- the lines the place it leaves or takes.
	if chip then
		function look:Chip(on)
			local art = self.paintedArt
			if art and art.g and self.PaintedEnd then
				local x = Painted.LineEnd(self, art.g)
				if x ~= art.lineEnd then
					art.lineEnd = x
					self:PaintedEnd(x)
					self.kit.fit.right = nil
				end
			end
			local up = chip(self, on)
			Painted.FitKey(self)
			ShowKeycap(self)
			return up
		end
	end
end

-- Every look the data names, wrapped once, at load (this file is loaded after
-- every look and before Prompt/).
for key, d in pairs(ns.PaintedData or {}) do
	local look = Looks.list[key]
	if look and not look.native and not look.fallback and type(look.Apply) == "function" then
		Painted.Wrap(look, d)
	end
end
