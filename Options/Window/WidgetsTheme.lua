-- Manners -- options window: the look picker, a gallery of cards. Added to the
-- kinds Widgets.lua started; see there for what a row is.
--
-- The layout places the model's Panel style (a select) with widget = "themes",
-- and this draws it in place of the dropdown: one card per look the registry
-- holds, in the dropdown's order (the dropdown is made from the same list), so
-- a look registered in Looks/ has a card with nothing more done (Looks.Card
-- says what it is called and how it is described). A card is a
-- picture of the look, its name and its line; the chosen one has a gold edge
-- and a tick, the one under the pointer a lighter edge, and a click sets the
-- control as the dropdown's pick does (Bind.Commit: the profile's style, then
-- Prompt:ApplyStyle, which waits for the end of a fight as every change on
-- this page does).
--
-- The pictures are Textures/Previews/Preview_<key>.tga, drawn by
-- tools/make_look_previews.py from the real look code on the mock client. They
-- are not live: a look keeps its regions on the one secure prompt and its text
-- layout in Prompt's own tables, so a second copy of one painting in a card is
-- not something the code can do, and nothing here touches the prompt but the
-- setting itself. So nothing in a card is secure, nothing runs on a timer, and
-- there is no OnUpdate to stop when the window closes. A look the tool has not
-- drawn has a card with the addon's icon where the picture goes.
--
-- Two things on a card are live, laid over the picture. The first is the spell icon. The picture holds a tile
-- where the look draws it (the tool has no game art), and a texture over the
-- picture, at the rectangle the tool recorded for that look (Looks.PreviewIcon),
-- shows the icon of the buff this character casts, cropped as the prompt crops
-- it. The client draws it; no spell art is in any file of the addon. A look
-- that cuts its icon round (Toast, Ribbon, Letter) has the same mask file on the
-- overlay; the others are square, as they are in the picture. A client without
-- mask textures (none of the five) draws them square. The texture is set when
-- the page is painted, so an icon the client had not loaded yet is there the
-- next time the page is drawn.
--
-- The second is the text. The pictures carry none (the tool leaves the
-- name and the reason line out of them), because a picture has one language.
-- Two font strings over each picture, at the rectangles the tool recorded for the
-- look's two lines (Looks.PreviewText), write a sample name, "Anna Aim", which is
-- a name and so the same in every language, and the reason a prompt gives for
-- somebody who buffed you in the client's own words (L["buffed you"], the
-- prompt's default for it, so no string is new). Each is written as the look
-- writes that line: its face where the looks use it (a Latin client, the player's
-- font the default one) else the prompt's own font, its size, colour, shadow and
-- outline, the size scaled with the picture. A line wider than its rectangle is
-- drawn up to a fifth smaller, then cut by the client, as the prompt's are. Set
-- when the page is painted and laid out; nothing is per frame.
--
-- A look's own face is a display serif (Morpheus: Ribbon, Letter and Leather
-- write the name in it), thin, with small letters for its size. A card's picture
-- is smaller than the prompt, and the name scaled down with it was the hardest
-- writing in the window to read (10 units of Morpheus on a card of the window's
-- first size). So the looks draw that name larger than any other face's, which a
-- card follows, and a card writes in the serif only what comes to SERIF_MIN units
-- or more: on a picture smaller than that the name is in the prompt's own font,
-- as every other card's is, and the serif is never drawn smaller to fit.
--
-- A look that sets its reason line in a tag of its own (Luxe's pill) has the tag
-- drawn live as well, round the live words: baked into the picture it was the
-- English words' width, and a German or Korean reason ran past it. The tool
-- records the tag with the line (`pill`: its edges, how far it reaches past the
-- words on either side, its caps, and its layers, each the look's own file as a
-- horizontal three-slice in the look's colour), and the card lays those textures
-- over the picture, under the words, as wide as the words it has just measured.
--
-- The pictures follow *Earlier art*: a look that has an earlier art (a painted
-- look's own code, drawn as before) has a second picture of it, and its card
-- wears that one while the switch is on (Looks.PreviewFile and the rest answer
-- for the art the prompt draws now).
--
-- TABS. Over the cards, a row of tabs: For my class (the looks Looks.FOR_CLASS
-- made for the player's class; only for a class that has some), All, and one
-- per shelf (Looks.CATEGORIES: Minimal, Classic, Themed, Class), each with how
-- many it holds. They are boxed, unlike the underlined sub-divisions in the
-- bar over the page, so the two rows never read as one. The first time it opens
-- on For my class where there is one, else All; the tab last chosen is kept
-- for the session (row.tab: the row lives as long as the window). All lays the
-- shelves out in order, each under a small heading. Under the tabs, one line
-- says what pointing and clicking do, and in a fight that looks wait for its
-- end.
-- With Use my class's look on each character on (Looks.lua, ONE LOOK A CLASS), the line says what a click does then, and a second line in gold under it says which look is in use and why (Looks.InUse: the class's only look, its first, the one picked, or the profile's own for a class with none), naming the profile's own look where it is another. A look tried under the pointer is never the one named.
--
-- TRYING A LOOK. The pointer on a card puts that look on the real prompt at
-- once (the Look page starts the preview, Window.lua's LookOpened, so it is on
-- screen), by the profile's style and Prompt:ApplyStyle, as a pick does; the
-- pointer leaving, the card hidden (another tab, another page, the window
-- shut), a fight starting or the game logging out puts the chosen look back.
-- A click keeps it. Never in a fight: ApplyStyle cannot run there, so the
-- pointer tries nothing. Each look's Hide is its contract that nothing of it
-- stays behind; the change is the same one a click makes. Nothing of it runs
-- per frame: the card's own OnEnter and OnLeave, and two events on a frame of
-- its own, made the first time a look is tried.
--
-- Two cards to a row in the usual window, three at most, as many as the page
-- is wide enough for, every row as tall as its tallest card; a card is a
-- picture, the look's name with a small New for a look new in this release
-- and the tick on the chosen one, and its line. The dropdown, which the
-- fallback dialog keeps, is the same list flat.
--
-- DENSE. A gallery the layout marks `dense = true` (Prompt look's) shows every
-- look at once: no tabs, row.tab always All, the shelves one under another,
-- For my class first where the class has looks of its own (those looks there
-- and on no other shelf: card.shelf), then Minimal, Classic, Themed and Class.
-- Four cards to a row on the page's usual width, three on a narrow one, each a
-- picture and the name, which wraps rather than being cut; no line, which the
-- stage over the tabs writes for the look under the pointer. Trying, clicking
-- and the tick are the same. The combat prompt's gallery is not dense.

local _, ns = ...
local W = ns.WindowWidgets
local T, KIND = W.Theme, W.KIND
local L = ns.L
local LSM = LibStub("LibSharedMedia-3.0")

local function Bind() return ns.WindowBind end

-- Between two cards, from a card's edge to its picture, from that to its name, and under it.
local GAP, PAD, TEXT_GAP, FOOT = 12, 14, 9, 13
-- A shelf's heading on All: its height, the room under it before its cards and over the next.
local HEAD_H, HEAD_GAP, SHELF_GAP = 22, 6, 12
-- The narrowest a card is drawn, and the most to a row: three on the usual
-- 815-wide page.
local MIN_WIDTH, MAX_COLUMNS = 200, 3
-- The same for a gallery laid out `dense` (Prompt look's): four from 150 a
-- card; fewer only if the page is narrower than 630.
local DENSE_MIN, DENSE_COLUMNS = 150, 4
-- The tabs: their height, the room either side of a tab's words and between
-- two tabs, and under the row of them and under the line that follows.
local TAB_H, TAB_PAD, TAB_GAP, TABS_GAP, HINT_GAP = 22, 9, 6, 7, 10
-- In their order: For my class first, then All, then a shelf each.
local TABS = { "mine", "all", "minimal", "classic", "themed", "class" }
-- Textures/Previews are 512 x 128.
local SHOT_RATIO = 4
local ICON = "Interface\\AddOns\\Manners\\Textures\\Manners64"
-- The client's own question mark, for a character with no spell to show.
local UNKNOWN = 134400
-- How the prompt crops a spell icon (Prompt/Panel.lua).
local CROP = { 0.08, 0.92, 0.08, 0.92 }
-- The name the cards write: a name is not translated.
local SAMPLE_NAME = "Anna Aim"
-- The two lines, in the order the tool records them (Looks.PreviewText).
local LINES = { "name", "reason" }
-- The smallest letters a card writes, and how far a line is drawn smaller to fit.
local MIN_SIZE, MIN_SHRINK = 5, 0.8
-- The smallest a look's own display face is written on a card: under it the
-- line is in the prompt's own font.
local SERIF_MIN = 12
-- A line with no face of its own, for LineFace.
local PLAIN = {}
-- A tag's three slices, cut from the file's quarters: the caps and the middle.
local CUTS = { { 0, 0.25 }, { 0.25, 0.75 }, { 0.75, 1 } }
-- The sublevel the tag's first layer is drawn at, over the icon (3) and under
-- the lines (OVERLAY).
local PILL_LEVEL = 4
-- The client languages whose alphabet a look's own face (Morpheus) draws: the
-- rule the looks follow for their own text.
local LATIN = { enUS = true, enGB = true, deDE = true, esES = true, esMX = true, frFR = true,
	itIT = true, ptBR = true }

local SHOT_GROUND = { 0.239, 0.192, 0.200 }
local SHOT_EDGE = { 0, 0, 0, 0.45 }
-- A tab: the chosen one gold on a gold wash, one under the pointer lighter.
local TAB_ON = { T.gold[1], T.gold[2], T.gold[3], 0.13 }
local TAB_HOVER = { 1, 1, 1, 0.05 }
-- A shelf's heading on All, and the hairline after it.
-- In ink: gold here is for the tab in view and the look worn.
local HEAD_INK, HEAD_RULE = T.ink, T.line2

-- Four one-pixel lines round `anchor`, `out` units outside its edge (inside,
-- when negative).
local function Edges(owner, anchor, out, colour, layer, sublevel)
	local lines = {}
	local function line()
		local t = W.Solid(owner, layer, sublevel, colour)
		lines[#lines + 1] = t
		return t
	end
	local top = line()
	top:SetPoint("TOPLEFT", anchor, "TOPLEFT", -out, out)
	top:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", out, out)
	top:SetHeight(1)
	local bottom = line()
	bottom:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT", -out, -out)
	bottom:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", out, -out)
	bottom:SetHeight(1)
	local left = line()
	left:SetPoint("TOPLEFT", anchor, "TOPLEFT", -out, out)
	left:SetPoint("BOTTOMLEFT", anchor, "BOTTOMLEFT", -out, -out)
	left:SetWidth(1)
	local right = line()
	right:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", out, out)
	right:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", out, -out)
	right:SetWidth(1)
	return lines
end

local function Grey(c)
	return 0.3 * c[1] + 0.59 * c[2] + 0.11 * c[3]
end

-- The sample lines in their own colours, or grey and dimmed with the rest of a
-- greyed-out card; the tag round the reason goes grey with them.
local function TintLines(card, off)
	for _, name in ipairs(LINES) do
		local fs, spec = card.lines[name], card.textAt and card.textAt[name]
		if fs and spec then
			local c = spec.color
			if off then
				local grey = Grey(c)
				fs:SetTextColor(grey, grey, grey, c[4])
			else
				fs:SetTextColor(c[1], c[2], c[3], c[4])
			end
			fs:SetAlpha(off and 0.5 or 1)
		end
	end
	local pill = card.pillSpec
	for i, s in ipairs(card.pill) do
		local layer = pill and pill.layers[i]
		for _, t in ipairs(s) do
			if layer then
				local c = layer.color
				if off then
					local grey = Grey(c)
					t:SetVertexColor(grey, grey, grey, c[4])
				else
					t:SetVertexColor(c[1], c[2], c[3], c[4])
				end
			end
			t:SetAlpha(off and 0.5 or 1)
		end
	end
end

-- How a card reads: the look worn is cloth with stitches, any other a plate; and dimmed while
-- the control is greyed out.
local function Look(card)
	local off, on = card.row.off, card.selected == true
	card:Dress(on)
	W.TextColour(card.title, off and T.dim or on and T.onCloth or T.ink)
	W.TextColour(card.desc, off and T.dim or on and T.onClothSoft or T.hint)
	-- Greyed out, the words go to the window's dim (the one tone that keeps
	-- its contrast) and the picture to grey; the card itself stays whole.
	card.shot:SetDesaturated(off and true or false)
	card.shot:SetAlpha(off and 0.5 or 1)
	-- The live icon over the picture goes grey with it.
	card.icon:SetDesaturated(off and true or false)
	card.icon:SetAlpha(off and 0.5 or 1)
	TintLines(card, off)
	card:SetEnabled(not off)
end

---------------------------------------------------------------------------
-- trying a look: the one under the pointer on the real prompt (see the header)
---------------------------------------------------------------------------

-- The look being tried, the chosen one it stands in for, and its card; nil
-- while none is.
local trial
local events

local function PromptSettings()
	return ns.db and ns.db.profile and ns.db.profile.prompt
end

local function Restyle()
	if ns.Prompt and not InCombatLockdown() then ns.Prompt:ApplyStyle() end
	-- The sample over the tabs wears what the prompt now wears.
	if ns.WindowStage then ns.WindowStage.Touch() end
end

-- The chosen look back on the prompt (`redraw`: drawn now; a click about to
-- choose another, or the game logging out, need not).
local function EndTrial(redraw)
	local t = trial
	if not t then return end
	trial = nil
	t.card.trying = false
	-- The table the look was tried on, which a profile switch since may have left.
	local p = t.p
	-- The library strips a value equal to its default before the logout, and on the
	-- profile a switch leaves: the default look tried is then no look at all.
	local now = p and p.style or ns.defaults.profile.prompt.style
	if p and now == t.key then p.style = t.was end
	if redraw and p == PromptSettings() then Restyle() end
end

-- A fight starting (still out of the lockdown, so the chosen look is drawn
-- again before it), or the game logging out (so a look under the pointer is
-- never the one saved).
local function TrialEvent(_, event)
	ns.Guard("options look", EndTrial, event ~= "PLAYER_LOGOUT")
end

local function Try(card)
	local p = PromptSettings()
	if not (p and card.key) or InCombatLockdown() or W.Off(card.row) then return end
	local had = trial ~= nil
	local was = had and trial.was or p.style
	EndTrial(false)
	if card.key == was then
		if had then Restyle() end
		return
	end
	if not events then
		events = CreateFrame("Frame")
		events:RegisterEvent("PLAYER_REGEN_DISABLED")
		events:RegisterEvent("PLAYER_LOGOUT")
		events:SetScript("OnEvent", TrialEvent)
	end
	trial = { key = card.key, was = was, card = card, p = p }
	card.trying = true
	p.style = card.key
	Restyle()
end

local function Clicked(card)
	local row = card.row
	-- The look under the pointer is the one clicked: the chosen one goes back
	-- first, so the click is the pick it would be without the trial.
	if card.trying then EndTrial(false) end
	if W.Off(row) or not card.key or card.selected then return end
	W.Apply(row, card.key)
end

local function Entered(card)
	card.hover = true
	Look(card)
	Try(card)
end

local function Left(card)
	card.hover = false
	Look(card)
	if card.trying then EndTrial(true) end
end

-- A card put away under the pointer (another tab, another page, the window
-- shut) has no OnLeave to wait for.
local function CardHidden(card)
	card.hover = false
	if card.trying then EndTrial(true) end
end

-- The icon the cards wear: the spell of the first buff the prompt would offer
-- this character (CastableBuffs, in the order the prompt walks them; the buff's
-- own icon from the capability probe, which is what the prompt's icon shows),
-- else the first of the class's own buffs it has learned (a hunter's aspect, a
-- shaman's shield), else the client's question mark. Never the icon of a spell
-- the character cannot cast: a card promises what the prompt will show.
local function BuffIcon()
	local function file(info)
		local icon = info and info.icon
		if type(icon) == "number" or type(icon) == "string" then return icon end
	end
	for _, buff in ipairs(ns.CastableBuffs()) do
		local icon = file(ns.BuffInfo(buff))
		if icon then return icon end
	end
	local own = ns.caps.own
	for _, family in ipairs(ns.GetOwnFamilies() or {}) do
		for _, spell in ipairs(family.spells or {}) do
			local info = own and own[spell.key]
			local icon = info and info.known and file(info)
			if icon then return icon end
		end
	end
	return UNKNOWN
end

-- The icon laid at its rectangle in the card's picture: the look's fractions of
-- the picture's width and height, from its top left. Placed when the picture's
-- size is known (Layout) and again when the card is given another look.
local function PlaceIcon(card)
	local at, w, h = card.at, card.picW, card.picH
	if not (at and w and h) then return end
	local icon = card.icon
	icon:ClearAllPoints()
	icon:SetPoint("TOPLEFT", card.ground, "TOPLEFT", at.l * w, -at.t * h)
	icon:SetPoint("BOTTOMRIGHT", card.ground, "TOPLEFT", at.r * w, -at.b * h)
end

-- The icon's shape: the look's own round mask on the overlay of a round look,
-- none on the others, as the prompt masks its icon where masks exist.
local function ShapeIcon(card, at)
	local icon = card.icon
	local round = at and at.round and at.mask and card.CreateMaskTexture and icon.AddMaskTexture
	if round then
		if not card.mask then card.mask = card:CreateMaskTexture() end
		card.mask:SetTexture(at.mask, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		card.mask:ClearAllPoints()
		card.mask:SetAllPoints(icon)
		if not card.masked then
			icon:AddMaskTexture(card.mask)
			card.masked = true
		end
	elseif card.masked then
		icon:RemoveMaskTexture(card.mask)
		card.masked = false
	end
end

-- A card's live icon, for the look it is showing: `at` is where that look's
-- picture holds its icon (nil for a look without one), `file` the spell icon.
-- card.at and card.iconFile are kept for the tests.
local function DressIcon(card, at, file)
	local icon = card.icon
	card.at = at
	if not at then
		ShapeIcon(card, nil)
		card.iconFile = nil
		icon:Hide()
		return
	end
	card.iconFile = file
	icon:SetTexture(file)
	local crop = at.crop or CROP
	icon:SetTexCoord(crop[1], crop[2], crop[3], crop[4])
	ShapeIcon(card, at)
	PlaceIcon(card)
	icon:Show()
end

-- The face a line is written in: the look's own where the looks use it (a client
-- whose alphabet it has, the player's font the default one: AceDB strips a value
-- equal to the default, so only another is a choice), else the prompt's own font.
local function LineFace(spec)
	local p = ns.db and ns.db.profile and ns.db.profile.prompt
	if spec.font then
		local own = ns.defaults and ns.defaults.profile.prompt.font
		local chosen = p and type(p.font) == "string" and p.font ~= own
		if not chosen and (not spec.latin or LATIN[ns.LOCALE or "enUS"]) then return spec.font end
	end
	return p and LSM:Fetch("font", p.font) or STANDARD_TEXT_FONT
end

local function SetFace(fs, path, size, flags)
	if not fs:SetFont(path, size, flags) or not fs:GetFont() then
		fs:SetFont(STANDARD_TEXT_FONT, size, flags)
	end
end

-- A shadow offset in the picture's units, a whole unit at the least: a fraction
-- of one is no shadow.
local function Offset(v)
	local n = math.max(1, math.floor(math.abs(v) + 0.5))
	return v < 0 and -n or n
end

-- The tag's slices for its layer `i`, made the first time a look asks for them.
local function PillSlices(card, i)
	local s = card.pill[i]
	if s then return s end
	s = {}
	for j = 1, 3 do
		local t = card:CreateTexture(nil, "ARTWORK", nil, math.min(7, PILL_LEVEL + i - 1))
		t:SetTexCoord(CUTS[j][1], CUTS[j][2], 0, 1)
		t:Hide()
		s[j] = t
	end
	card.pill[i] = s
	return s
end

local function HidePill(card, from)
	for i = from or 1, #card.pill do
		for _, t in ipairs(card.pill[i]) do t:Hide() end
	end
	if not from then card.pillSpec, card.pillBox = nil, nil end
end

-- The tag a look sets its reason line in, round the line as the card has just
-- fitted it: it reaches `lead` and `tail` past the words (what the line
-- measures, or its rectangle where the client is left to cut it), its edges and
-- its caps scaled with the picture as the letters are, each layer the look's own
-- file in the look's own colour. So a reason in any language wears a tag of its
-- own width, as it does on the prompt. card.pillBox is kept for the tests.
local function PlacePill(card, spec, fs, room)
	local pill = spec.pill
	if not pill then
		HidePill(card)
		return
	end
	local w, h = card.picW, card.picH
	local top, bottom = pill.t * h, pill.b * h
	local height = bottom - top
	local cap = (pill.cap or 0.5) * height
	local left = spec.l * w - pill.lead * h
	local right = spec.l * w + math.min(W.Measure(fs), room) + pill.tail * h
	card.pillSpec, card.pillBox = pill, { left, top, right, bottom }
	for i, layer in ipairs(pill.layers) do
		local s = PillSlices(card, i)
		for _, t in ipairs(s) do
			t:SetTexture(layer.file)
			t:ClearAllPoints()
		end
		s[1]:SetPoint("TOPLEFT", card.ground, "TOPLEFT", left, -top)
		s[1]:SetPoint("BOTTOMRIGHT", card.ground, "TOPLEFT", left + cap, -bottom)
		s[3]:SetPoint("TOPLEFT", card.ground, "TOPLEFT", right - cap, -top)
		s[3]:SetPoint("BOTTOMRIGHT", card.ground, "TOPLEFT", right, -bottom)
		s[2]:SetPoint("TOPLEFT", card.ground, "TOPLEFT", left + cap, -top)
		s[2]:SetPoint("BOTTOMRIGHT", card.ground, "TOPLEFT", right - cap, -bottom)
		for _, t in ipairs(s) do t:Show() end
	end
	HidePill(card, #pill.layers + 1)
	-- Slices made here, at layout, after the card was last painted: tinted now,
	-- or they stay the file's own white until the pointer passes over the card.
	TintLines(card, card.row and card.row.off)
end

-- One line at its rectangle in the picture, in the look's face, at the look's
-- size for this picture (a card's picture is smaller than the 248 x 62 units the
-- tool drew), drawn up to a fifth smaller where the words are wider than the
-- rectangle; what is still too wide the client cuts, as the prompt's lines are.
-- A look's own serif only at SERIF_MIN units or more: where the picture's size
-- for the line is under that it is in the prompt's own font, and a line in the
-- serif is never fitted to less. card.lineFace says which it was.
-- The reason line's tag, where its look has one, is laid round it.
local function PlaceLine(card, name, spec, text)
	local fs, w, h = card.lines[name], card.picW, card.picH
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", card.ground, "TOPLEFT", spec.l * w, -spec.t * h)
	fs:SetPoint("BOTTOMRIGHT", card.ground, "TOPLEFT", spec.r * w, -spec.b * h)
	fs:SetJustifyH(spec.h or "LEFT")
	fs:SetJustifyV(spec.v or "MIDDLE")
	fs:SetWordWrap(false)
	local shadow = spec.shadow
	if shadow then
		local c = shadow.color
		fs:SetShadowColor(c[1], c[2], c[3], c[4])
		fs:SetShadowOffset(Offset(shadow.x * h), Offset(shadow.y * h))
	else
		fs:SetShadowColor(0, 0, 0, 0)
		fs:SetShadowOffset(0, 0)
	end
	local path, flags = LineFace(spec), spec.flags or ""
	local base = math.max(MIN_SIZE, math.floor(spec.size * h + 0.5))
	local least = math.max(MIN_SIZE, math.floor(base * MIN_SHRINK + 0.5))
	if spec.font and path == spec.font then
		if base < SERIF_MIN then path = LineFace(PLAIN) else least = math.max(least, SERIF_MIN) end
	end
	local room = (spec.r - spec.l) * w
	local size = base
	-- A name in Cyrillic, in the font's own cut with its letters (Prompt/Text.lua).
	local lib = ns.Prompt and ns.Prompt.lib
	if lib and lib.FaceFor then path = lib.FaceFor(path, text) end
	SetFace(fs, path, size, flags)
	fs:SetText(text)
	while size > least and W.Measure(fs) > room + 0.5 do
		size = size - 1
		SetFace(fs, path, size, flags)
	end
	-- Kept for the tests: the client has no call that reads the size back.
	card.lineSize[name], card.lineFace[name] = size, path
	if name == "reason" then PlacePill(card, spec, fs, room) end
	fs:Show()
end

-- A picture smaller than its look was drawn for: the two lines are parted by what they need.
local function PartLines(card)
	local name, reason = card.lines.name, card.lines.reason
	local at, w, h = card.textAt, card.picW, card.picH
	if not (at and at.name and at.reason and w and h and name:IsShown() and reason:IsShown()) then return end
	-- (Two that stand side by side need nothing.)
	if at.name.r <= at.reason.l or at.reason.r <= at.name.l then return end
	local need = (W.TextHeight(name) + W.TextHeight(reason)) / 2
	local apart = ((at.reason.t + at.reason.b) - (at.name.t + at.name.b)) / 2 * h
	local by = math.ceil((need - apart) / 2)
	if apart <= 0 or by <= 0 then return end
	for fs, step in pairs({ [name] = by, [reason] = -by }) do
		local spec = fs == name and at.name or at.reason
		fs:ClearAllPoints()
		fs:SetPoint("TOPLEFT", card.ground, "TOPLEFT", spec.l * w, -spec.t * h + step)
		fs:SetPoint("BOTTOMRIGHT", card.ground, "TOPLEFT", spec.r * w, -spec.b * h + step)
	end
end

-- A card's two lines, for the look it is showing: `at` is what the look's
-- picture records for them (nil for a look without any). card.textAt and the
-- rest are kept for the tests. Placed once the picture's size is known (Layout)
-- as well as here, which is when the language and the player's font are read.
local function PlaceText(card)
	local at, w, h = card.textAt, card.picW, card.picH
	for _, name in ipairs(LINES) do
		local spec = at and at[name]
		if spec and w and h then
			PlaceLine(card, name, spec, name == "name" and SAMPLE_NAME or L["buffed you"])
		else
			card.lines[name]:Hide()
			card.lineSize[name], card.lineFace[name] = nil, nil
			if name == "reason" then HidePill(card) end
		end
	end
	PartLines(card)
end

local function DressText(card, at)
	card.textAt = at
	PlaceText(card)
end

local function BuildPicture(card)
	-- The picture, on a ground of its own that shows through where there is
	-- none yet, with the addon's icon on it.
	card.ground = W.Solid(card, "ARTWORK", 0, SHOT_GROUND)
	card.shot = card:CreateTexture(nil, "ARTWORK", nil, 1)
	card.mark = card:CreateTexture(nil, "ARTWORK", nil, 1)
	card.mark:SetTexture(ICON)
	card.mark:SetAlpha(0.35)
	card.mark:SetSize(32, 32)
	card.mark:SetPoint("CENTER", card.ground, "CENTER", 0, 0)
	card.shotEdges = Edges(card, card.ground, 1, SHOT_EDGE, "ARTWORK", 2)
	-- The spell icon, over the tile the picture draws there (see the header).
	card.icon = card:CreateTexture(nil, "ARTWORK", nil, 3)
	card.icon:Hide()
	-- The tag round the reason line, for a look that has one: its slices are
	-- made when a look first asks for them (PillSlices).
	card.pill = {}
	-- The sample name and reason over the picture, in a layer above the icon's.
	card.lines, card.lineSize, card.lineFace = {}, {}, {}
	for _, name in ipairs(LINES) do
		local fs = W.Text(card, T.fonts.small, T.ink, "OVERLAY")
		fs:Hide()
		card.lines[name] = fs
	end
end

local function BuildCard(row, i)
	local card = CreateFrame("Button", nil, row.frame)
	card:RegisterForClicks("LeftButtonUp")
	card.row = row
	W.CardGround(card)

	BuildPicture(card)

	card.title = W.Text(card, T.fonts.label, T.ink)
	card.title:SetWordWrap(false)
	card.desc = W.Wrapping(W.Text(card, T.fonts.small, T.hint))
	-- As many lines as the words take: the row is as tall as its tallest card
	-- (Layout), and a cap of two cut the longest description short in German,
	-- French, Spanish, Portuguese and Italian at the window's smallest.

	-- New, for a look new in this release (Looks.NEW): a word in gold at the end of the name's line.
	card.newTag = W.Text(card, T.fonts.small, T.gold)
	card.newTag:SetText(L["New"])
	card.newTag:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -PAD, FOOT)
	card.newTag:Hide()

	card:SetScript("OnClick", function(self) ns.Guard("options look", Clicked, self) end)
	card:SetScript("OnEnter", function(self) ns.Guard("options look", Entered, self) end)
	card:SetScript("OnLeave", function(self) ns.Guard("options look", Left, self) end)
	card:SetScript("OnHide", function(self) ns.Guard("options look", CardHidden, self) end)
	row.cards[i] = card
	return card
end

---------------------------------------------------------------------------
-- the tabs over the cards (see the header)
---------------------------------------------------------------------------

-- The player's class as UnitClass names it, or nil.
local function PlayerClass()
	return ns.Looks.PlayerClass()
end

local function TabTitle(tab)
	if tab == "worn" then return L["Worn now"] end
	if tab == "mine" then return L["For my class"] end
	if tab == "all" then return L["All"] end
	return ns.Looks.CATEGORY_TITLE[tab] or tab
end

-- Whether the layout asks for every look at once (see the header, DENSE).
local function Dense(row)
	local layout = row.item and row.item.layout
	return type(layout) == "table" and layout.dense == true
end

-- Whether a card is a picture and its name, as many to a row as dense ones: a strip
-- over the page already names the look under the pointer (`brief`).
local function Brief(row)
	local layout = row.item and row.item.layout
	return row.dense or type(layout) == "table" and layout.brief == true
end

-- The cards in view with the one worn first, then For my class's (card.shelf), each group
-- in the order it came in.
local function MineFirst(list)
	local out = {}
	for _, shelf in ipairs({ "worn", "mine", "" }) do
		for _, card in ipairs(list) do
			local own = (card.shelf == "worn" or card.shelf == "mine") and card.shelf or ""
			if own == shelf then out[#out + 1] = card end
		end
	end
	return out
end

-- Whether a look is under a tab: All holds every one, For my class the class's
-- own (`mine`, a set of keys), a shelf's tab that shelf's.
local function Under(tab, key, mine)
	if tab == "all" then return true end
	if tab == "mine" then return mine[key] == true end
	return ns.Looks.Category(key) == tab
end

-- How many looks each tab holds.
local function Counts(values, mine)
	local counts = { all = #values, mine = 0 }
	for _, c in ipairs(ns.Looks.CATEGORIES) do counts[c] = 0 end
	for _, key in ipairs(values) do
		if mine[key] then counts.mine = counts.mine + 1 end
		local c = ns.Looks.Category(key)
		counts[c] = (counts[c] or 0) + 1
	end
	return counts
end

-- How a tab reads: chosen (gold, on a gold wash), under the pointer (lighter),
-- or at rest.
local function TabLook(b)
	local on = b.row.tab == b.tab
	local hot = b.hover and not on
	W.Colour(b.wash, on and TAB_ON or TAB_HOVER)
	b.wash:SetShown((on or hot) and true or false)
	W.BorderColour(b.edges, on and T.gold or (hot and T.edgeHi or T.fieldEdge))
	W.TextColour(b.label, on and T.gold or (hot and T.ink or T.inkSoft))
end

-- A tab chosen: its cards shown, the others put away (a look being tried on a
-- card put away goes back, CardHidden), and the page laid out again. Kept for
-- the session in row.tab.
local function TabClicked(b)
	local row = b.row
	if row.tab == b.tab then return end
	row.tab = b.tab
	row:Refresh()
	W.Relayout(row)
end

local function TabEntered(b)
	b.hover = true
	TabLook(b)
end

local function TabLeft(b)
	b.hover = false
	TabLook(b)
end

local function BuildTab(row, tab)
	local b = CreateFrame("Button", nil, row.frame)
	b:RegisterForClicks("LeftButtonUp")
	b.row, b.tab = row, tab
	local fill = W.Solid(b, "BACKGROUND", -2, T.field)
	fill:SetAllPoints(b)
	b.wash = W.Solid(b, "BACKGROUND", -1, TAB_ON)
	b.wash:SetAllPoints(b)
	b.edges = W.Border(b, T.fieldEdge)
	b.label = W.Text(b, T.fonts.label, T.inkSoft)
	b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
	b.label:SetJustifyH("CENTER")
	b.label:SetWordWrap(false)
	b:SetScript("OnClick", function(self) ns.Guard("options look", TabClicked, self) end)
	b:SetScript("OnEnter", function(self) ns.Guard("options look", TabEntered, self) end)
	b:SetScript("OnLeave", function(self) ns.Guard("options look", TabLeft, self) end)
	row.tabs[tab] = b
	return b
end

-- The line under the tabs: what pointing and clicking do, that the prompt has
-- to be up to see it (on Prompt look, where the button that puts it up stands over
-- the tabs), and in a fight that looks wait for its end.
local function Hint(row)
	if InCombatLockdown() then
		return "|cffffd100" .. L["In a fight a look cannot change: the one you click goes on when the fight ends."] .. "|r"
	end
	local p = PromptSettings()
	local text = L["Point at a look to try it on the prompt; click to keep it."]
	if p and p.classLook == true then
		text = L["Point at a look to try it on the prompt. Click one of your class's looks to wear it; click any other to make it this profile's own look."]
	end
	local prompt = ns.Prompt
	local button = prompt and prompt.GetButton and prompt:GetButton()
	if row.dense and prompt and not prompt:InTest() and not (button and button:IsShown()) then
		text = text .. " " .. L["The prompt is not on screen now: press Show a sample, above."]
	end
	return text
end

-- The line under the hint with Use my class's look on each character on: which
-- look the prompt wears and why (Looks.InUse), and the profile's own look
-- where it is another. Hidden with the switch off. row.whyKind is kept for the
-- tests.
local function Why(row)
	local p = PromptSettings()
	local key, why
	if p then key, why = ns.Looks.InUse(p) end
	row.whyKind = why
	if not p or why == "off" or not key then
		row.whyShown = false
		row.why:SetText("")
		row.why:Hide()
		return
	end
	local name = W.Trim((ns.Looks.Card(key)))
	local text
	if why == "picked" then
		text = L["In use: %s, the one you picked of the looks made for your class."]:format(name)
	elseif why == "first" then
		text = L["In use: %s, the first of the looks made for your class."]:format(name)
	elseif why == "only" then
		text = L["In use: %s, the look made for your class."]:format(name)
	else
		text = L["In use: %s, this profile's own look, as no look is made for your class."]:format(name)
	end
	local own = p.profileStyle
	if why ~= "profile" and type(own) == "string" and own ~= key and ns.Looks.list[own] then
		text = text .. " " .. L["This profile's own look, which every character wears with the class looks off: %s."]:format(W.Trim((ns.Looks.Card(own))))
	end
	row.whyShown = true
	row.why:SetText(text)
	row.why:Show()
end

-- Every tab's words and count, shown while it holds a look (For my class only
-- for a class with looks of its own), and the line under them.
local function PaintTabs(row)
	for _, tab in ipairs(TABS) do
		local n = row.counts[tab] or 0
		local b = row.tabs[tab] or BuildTab(row, tab)
		b.shown = n > 0
		-- Every look at once: no tab.
		if row.dense then b.shown = false end
		b:SetShown(b.shown)
		b.label:SetText(("%s  |cffd5c7b9%d|r"):format(TabTitle(tab), n))
		b.hover = b.hover and b:IsMouseOver() or false
		TabLook(b)
	end
	row.hint:SetText(Hint(row))
	Why(row)
end

-- The line saying which look is in use, at y, while it shows. Answers the y
-- under it.
local function PlaceWhy(row, y, width)
	if row.whyShown then
		row.why:ClearAllPoints()
		row.why:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -y)
		row.why:SetWidth(width)
		row.why.y = y
		y = y + math.ceil(W.TextHeight(row.why)) + HINT_GAP
	end
	return y
end

-- The tabs left to right, onto another line where they run past the width, and
-- the line under them. Answers where the cards start. Dense, no tabs: the
-- line saying which look is in use first, under the switch over the gallery,
-- then the hint.
local function PlaceTabs(row, width)
	local x, y = 0, 0
	for _, tab in ipairs(TABS) do
		local b = row.tabs[tab]
		if b and b.shown then
			local w = math.min(width, math.ceil(W.Measure(b.label)) + 2 * TAB_PAD)
			if x > 0 and x + w > width then x, y = 0, y + TAB_H + TAB_GAP end
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", row.frame, "TOPLEFT", x, -y)
			b:SetSize(w, TAB_H)
			b.x, b.y, b.w = x, y, w
			x = x + w + TAB_GAP
		end
	end
	if row.dense then
		y = PlaceWhy(row, y, width)
	else
		y = y + TAB_H + TABS_GAP
	end
	row.hint:ClearAllPoints()
	row.hint:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -y)
	row.hint:SetWidth(width)
	row.hint.y = y
	y = y + math.ceil(W.TextHeight(row.hint)) + HINT_GAP
	-- The line saying which look is in use, under the hint, while it shows.
	if not row.dense then y = PlaceWhy(row, y, width) end
	return y
end

-- A shelf's heading on All, at `y` from the row's top: its name and how many,
-- and a hairline on to the right edge. Answers where its cards start.
-- row.heads is kept for the tests.
local function PlaceHead(row, cat, y, width)
	local head = row.heads[cat]
	if not head then
		head = CreateFrame("Frame", nil, row.frame)
		head.cat = cat
		head.text = W.Text(head, T.fonts.label, HEAD_INK)
		head.text:SetJustifyH("LEFT")
		head.text:SetWordWrap(false)
		head.text:SetPoint("LEFT", head, "LEFT", 0, 0)
		head.rule = W.Solid(head, "ARTWORK", 0, HEAD_RULE)
		head.rule:SetHeight(1)
		row.heads[cat] = head
	end
	-- A shelf's own name, For my class's on a dense gallery; how many cards it holds.
	head.text:SetText(cat == "worn" and TabTitle(cat)
		or ("%s  |cffd5c7b9%d|r"):format(TabTitle(cat), (row.shelfCounts or row.counts)[cat] or 0))
	head:ClearAllPoints()
	head:SetPoint("TOPLEFT", row.frame, "TOPLEFT", 0, -y)
	head:SetSize(width, HEAD_H)
	head.rule:ClearAllPoints()
	head.rule:SetPoint("LEFT", head, "LEFT", math.min(width, math.ceil(W.Measure(head.text)) + 8), 0)
	head.rule:SetPoint("RIGHT", head, "RIGHT", 0, 0)
	head:Show()
	head.y = y
	return y + HEAD_H + HEAD_GAP
end

KIND.themes = {
	Build = function(row)
		row.heads, row.tabs = {}, {}
		row.cards = {}
		row.count = 0
		row.cols = 1
		row.counts = {}
		row.dense = Dense(row)
		row.hint = W.Wrapping(W.Text(row.frame, T.fonts.small, T.hint))
		-- Which look is in use and why, with Use my class's look on each
		-- character on (Why); hidden with it off.
		row.why = W.Wrapping(W.Text(row.frame, T.fonts.small, T.goldSoft))
		row.why:Hide()
		row.whyShown = false
		-- The gallery put away (another page) or the window shut with a look
		-- being tried: the chosen one goes back, whichever card had the pointer.
		local function away() ns.Guard("options look", EndTrial, true) end
		row.frame:HookScript("OnHide", away)
		local win = row.ctx and row.ctx.Window
		if win and win.HookScript then win:HookScript("OnHide", away) end
	end,

	Refresh = function(row)
		-- The registry's list, as the dropdown is made from it, asked at every
		-- paint: a look registered since has a card the next time the page
		-- is drawn.
		local _, values = ns.Looks.Choices()
		-- The chosen look: while one is tried under the pointer, the one it
		-- stands in for.
		local now = trial and trial.p == PromptSettings() and trial.was or Bind().Value(row.item)
		local mine = {}
		for _, key in ipairs(ns.Looks.ForClass(PlayerClass())) do mine[key] = true end
		row.counts = Counts(values, mine)
		-- Dense: every look at once, under All's shelves; how many each holds.
		row.dense = Dense(row)
		row.shelfCounts = nil
		if row.dense then
			row.tab = "all"
			row.shelfCounts = {}
		end
		-- The first time, For my class where the class has looks of its own,
		-- else All; after that the tab chosen last, while it holds a look.
		if not (row.tab and (row.counts[row.tab] or 0) > 0) then
			row.tab = row.counts.mine > 0 and "mine" or "all"
		end
		PaintTabs(row)
		-- One icon for every card, asked at every paint.
		local spell = BuffIcon()
		for i, key in ipairs(values) do
			local card = row.cards[i] or BuildCard(row, i)
			card.key = key
			card.selected = now ~= nil and now == key
			-- The pointer may have left while the page was away.
			card.hover = card.hover and card:IsMouseOver() or false
			card.category = ns.Looks.Category(key)
			-- The shelf it stands on: dense, a look made for the class on For
			-- my class and on no other.
			-- (And the look that is worn before all of them, by itself.)
			card.shelf = row.dense and (card.selected and "worn" or mine[key] and "mine") or card.category
			if row.shelfCounts then row.shelfCounts[card.shelf] = (row.shelfCounts[card.shelf] or 0) + 1 end
			local title, line = ns.Looks.Card(key)
			card.title:SetText(W.Trim(title))
			-- Dense: the name wraps rather than being cut, and no line (the
			-- stage writes the line of the look under the pointer).
			local brief = Brief(row)
			if brief then W.Wrapping(card.title) end
			card.desc:SetText(brief and "" or W.Trim(line))
			card.desc:SetShown(not brief)
			card.isNew = ns.Looks.IsNew(key)
			card.newTag:SetShown(card.isNew)
			-- The picture of the art the prompt draws now: the earlier art's
			-- while Earlier art is on.
			local file = ns.Looks.PreviewFile(key)
			-- Kept for the tests: the client has no call that reads a texture's
			-- file back.
			card.file = file
			if file then
				card.shot:SetTexture(file)
				card.shot:Show()
				card.mark:Hide()
			else
				card.shot:Hide()
				card.mark:Show()
			end
			DressIcon(card, file and ns.Looks.PreviewIcon(key), spell)
			DressText(card, file and ns.Looks.PreviewText(key))
			Look(card)
			card.inTab = Under(row.tab, key, mine)
			card:SetShown(card.inTab)
		end
		for i = #values + 1, #row.cards do
			row.cards[i].inTab = false
			row.cards[i]:Hide()
		end
		local was = row.count
		row.count = #values
		if was ~= nil and was ~= row.count and was > 0 then W.Relayout(row) end
	end,

	Layout = function(row, width)
		local y = PlaceTabs(row, width)
		for _, head in pairs(row.heads) do head:Hide() end
		-- The cards of the tab in view, in the registry's order.
		local list = {}
		for i = 1, row.count do
			local card = row.cards[i]
			if card.inTab then list[#list + 1] = card end
		end
		-- Dense: For my class's shelf first, the others in the registry's order.
		if row.dense then list = MineFirst(list) end
		local count = #list
		if count == 0 then return y end
		local cols = math.max(1, math.min(MAX_COLUMNS, math.floor((width + GAP) / (MIN_WIDTH + GAP))))
		if Brief(row) then cols = math.max(1, math.min(DENSE_COLUMNS, math.floor((width + GAP) / (DENSE_MIN + GAP)))) end
		row.cols = cols
		local base = math.floor((width - (cols - 1) * GAP) / cols)
		local extra = (width - (cols - 1) * GAP) - base * cols
		-- One height for every picture, so the names line up across a row.
		local shotH = math.floor((base - 2 * PAD) / SHOT_RATIO + 0.5)
		-- All under a heading a shelf, each shelf's cards starting a row.
		local heads = row.tab == "all"
		local i = 1
		while i <= count do
			local cat = list[i].shelf
			if heads and (i == 1 or list[i - 1].shelf ~= cat) then y = PlaceHead(row, cat, i == 1 and y or y + SHELF_GAP, width) end
			local last = math.min(count, i + cols - 1)
			while last > i and heads and list[last].shelf ~= cat do last = last - 1 end
			local x, tallest = 0, 0
			-- Every card of the row, the first few a unit wider where the
			-- width does not divide, so the row runs the whole width.
			local sized = {}
			for k = i, last do
				local card = list[k]
				local w = base + ((k - i) < extra and 1 or 0)
				local inner = w - 2 * PAD
				-- The name leaves room for New where it shows.
				local room = inner - (card.isNew and math.ceil(W.Measure(card.newTag)) + 8 or 0)
				card.title:SetWidth(math.max(20, room))
				card.desc:SetWidth(inner)
				local titleH = math.ceil(W.TextHeight(card.title))
				local descH = math.ceil(W.TextHeight(card.desc))
				local h = PAD + shotH + TEXT_GAP + titleH + (descH > 0 and 2 + descH or 0) + FOOT
				sized[#sized + 1] = { card = card, w = w, h = h, inner = inner, shotH = shotH, titleH = titleH }
				tallest = math.max(tallest, h)
			end
			for _, s in ipairs(sized) do
				local card = s.card
				card:ClearAllPoints()
				card:SetPoint("TOPLEFT", row.frame, "TOPLEFT", x, -y)
				card:SetSize(s.w, tallest)
				card:Stretch(x, s.w, tallest)
				card.ground:ClearAllPoints()
				card.ground:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -PAD)
				card.ground:SetSize(s.inner, s.shotH)
				card.shot:ClearAllPoints()
				card.shot:SetAllPoints(card.ground)
				card.picW, card.picH = s.inner, s.shotH
				PlaceIcon(card)
				PlaceText(card)
				card.title:ClearAllPoints()
				card.title:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -(PAD + s.shotH + TEXT_GAP))
				card.desc:ClearAllPoints()
				card.desc:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -(PAD + s.shotH + TEXT_GAP + s.titleH + 2))
				card.x, card.y, card.w, card.h = x, y, s.w, tallest
				x = x + s.w + GAP
			end
			y = y + tallest + GAP
			i = last + 1
		end
		return y - GAP
	end,

	Natural = function() return MIN_WIDTH end,
}

-- What the look studio's sample (WidgetsStage.lua) is drawn with: the cards' own
-- picture, icon and lines, and the look under the pointer.
W.LookCard = {
	Build = BuildPicture, DressIcon = DressIcon, PlaceLine = PlaceLine, HidePill = HidePill,
	Tint = TintLines, BuffIcon = BuffIcon,
	Trial = function() return trial end,
	EndTrial = EndTrial,
}
