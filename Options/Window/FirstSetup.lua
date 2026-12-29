-- Manners -- the first setup: one small window that takes a new player from "what is
-- this" to a practice press, one question at a time, each with a picture.
--
-- It opens by itself once, a moment after the login, for somebody with no Manners settings
-- at all (FS.Fresh), out of a fight; a profile anybody has set up is never asked. Home
-- offers it again while it is unfinished, and /manners setup opens it for anyone.
--
-- Every step writes only what the options' own controls write (Quick.Apply, the key's own
-- setter, prompt.style, the position presets), so what is picked here reads the same there.
-- A plain window in a fight or out of one: nothing on it is secure and nothing is cast;
-- the practice button is a drawing.

local _, ns = ...
local L = ns.L
local W = ns.WindowWidgets
local T = W.Theme

local FS = {}
ns.FirstSetup = FS

local WIDE, HIGH, FOOT, IN = 900, 580, 64, 44
local ART = "Interface\\AddOns\\Manners\\Textures\\Scenes\\"
local GOLD = { T.gold[1], T.gold[2], T.gold[3], 1 }
local GREEN = { 0.45, 0.86, 0.45, 1 }

local window
local steps = {}

local function Quick() return ns.QuickSetup end
local function Prof() return ns.db and ns.db.profile end
local function Store() return ns.db and ns.db.global end

---------------------------------------------------------------------------
-- who it is for
---------------------------------------------------------------------------

-- Somebody with no Manners settings of their own: this profile still asks its questions,
-- and no other profile was ever answered, skipped or in use.
function FS.Fresh()
	local db = ns.db
	if not (db and Quick() and Quick().Asking()) then return false end
	local store = Store()
	if type(store) ~= "table" or store.setupSeen == true then return false end
	local current = type(db.GetCurrentProfile) == "function" and db:GetCurrentProfile()
	for name, saved in pairs(type(db.profiles) == "table" and db.profiles or {}) do
		if type(saved) == "table" then
			if name ~= current and next(saved) ~= nil then return false end
			-- In use before this window came: the options have shown themselves once.
			if saved.moduleWelcome1125 == true or saved.moduleWelcome1124 == true then return false end
		end
	end
	return true
end

-- Whether it was begun, or would begin, and is still to finish: /manners goes on with it.
function FS.Waiting()
	if not (Quick() and Quick().Asking()) then return false end
	return FS.Fresh() or (Store() ~= nil and Store().setupStep ~= nil)
end

---------------------------------------------------------------------------
-- small pieces
---------------------------------------------------------------------------

local function Words(parent, size, colour, face)
	local fs = W.Wrapping(W.Text(parent, T.fonts.label, colour or T.ink))
	local path, _, flags = fs:GetFont()
	fs:SetFont(face or path, size, flags or "")
	if fs.SetSpacing then fs:SetSpacing(3) end
	return fs
end

local function At(fs, x, y, width)
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", fs:GetParent(), "TOPLEFT", x, -y)
	if width then fs:SetWidth(width) end
end

-- A choice drawn as a painted card: picked, it has a gold edge and a tick.
local function Pick(parent, picture, onPick)
	local card = CreateFrame("Button", nil, parent)
	card:RegisterForClicks("LeftButtonUp")
	card.art = card:CreateTexture(nil, "ARTWORK")
	W.Solid(card, "BACKGROUND", 0, { 0.035, 0.051, 0.090, 1 }):SetAllPoints(card)
	if picture then card.art:SetTexture(ART .. picture) end
	card.name = Words(card, 17, T.ink, T.display)
	card.line = Words(card, 13, T.inkSoft)
	if card.line.SetSpacing then card.line:SetSpacing(1) end
	card.edges = W.Border(card, T.fieldEdge, "OVERLAY")
	local within = CreateFrame("Frame", nil, card)
	within:SetPoint("TOPLEFT", card, "TOPLEFT", 1, -1)
	within:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -1, 1)
	card.inner = W.Border(within, GOLD, "OVERLAY")
	card.chip = CreateFrame("Frame", nil, card)
	card.chip:SetPoint("TOPRIGHT", card, "TOPRIGHT", -8, -8)
	W.Solid(card.chip, "BACKGROUND", 3, { 0.024, 0.039, 0.071, 0.88 }):SetAllPoints(card.chip)
	card.tag = Words(card.chip, 12, GOLD)
	card.tag:SetPoint("CENTER", card.chip, "CENTER", 0, 0)
	card.tag:SetWordWrap(false)
	card:SetScript("OnClick", function(self) ns.Guard("first setup", onPick, self) end)
	card:SetScript("OnEnter", function(self) self.over = true FS.Look(self) end)
	card:SetScript("OnLeave", function(self) self.over = false FS.Look(self) end)
	return card
end

-- A word in the card's corner, on a dark ground of its own; "" for none.
local function Tag(card, text)
	card.tag:SetText(text)
	card.chip:SetShown(text ~= "")
	card.chip:SetSize(math.ceil(W.Measure(card.tag)) + 14, 20)
end

function FS.Look(card)
	local on = card.picked
	W.BorderColour(card.edges, on and GOLD or (card.over and T.fieldHi or T.fieldEdge))
	for _, t in ipairs(card.inner) do t:SetShown(on == true) end
	local v = on and 1 or (card.over and 0.92 or 0.72)
	if card.ground then W.Colour(card.art, card.ground) else card.art:SetVertexColor(v, v, v) end
	W.TextColour(card.name, on and GOLD or T.ink)
end

-- The picture whole at the card's top, its dark foot running into the words under it.
local SHAPE = 0.92
local function LayPick(card, x, y, w, words)
	local tall = math.floor(w * SHAPE + 0.5)
	local h = tall + words
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", card:GetParent(), "TOPLEFT", x, -y)
	card:SetSize(w, h)
	card.art:ClearAllPoints()
	card.art:SetPoint("TOPLEFT", card, "TOPLEFT", 0, 0)
	card.art:SetSize(w, tall)
	card.art:SetTexCoord(0, 1, 1 - SHAPE, 1)
	card.name:ClearAllPoints()
	card.name:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -math.floor(tall * 0.80))
	card.name:SetWidth(w - 28)
	card.line:ClearAllPoints()
	card.line:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -5)
	card.line:SetWidth(w - 28)
	return h
end

-- Where a scene stands on a step: at the right, over the whole height or a part of it.
local function Scene(page, file, w, h, dy)
	local t = page:CreateTexture(nil, "BACKGROUND", nil, 1)
	t:SetTexture(ART .. file)
	t:SetPoint("TOPRIGHT", page, "TOPRIGHT", 0, -(dy or 0))
	t:SetSize(w, h or w / 2)
	return t
end

local function Heading(page, title, line, width)
	page.title = Words(page, 30, T.gold, T.display)
	At(page.title, IN, 34, width or 620)
	page.title:SetText(title)
	page.line = Words(page, 15, T.inkSoft)
	page.line:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 0, -8)
	page.line:SetWidth(width or 620)
	page.line:SetText(line or "")
end

-- The real prompt drawn small: the look worn, this class's spell, the key.
local function Sample(parent)
	local pic = ns.WindowStage.Picture(parent)
	pic.Show_ = function(self, key, room) return ns.WindowStage.Lay(self, key, room) end
	return pic
end

---------------------------------------------------------------------------
-- the steps. Each: key, Build(page), Paint(page), Leave(page) as Next is pressed.
---------------------------------------------------------------------------

local function Step(key, def)
	def.key = key
	steps[#steps + 1], steps[key] = def, def
end

local picked = {}

Step("welcome", {
	Build = function(page)
		Scene(page, "Setup_Hero", WIDE, WIDE / 2)
		page.title = Words(page, 32, T.gold, T.display)
		At(page.title, IN, 52, 400)
		page.title:SetText(L["Somebody buffs you. Press once, and you buff them back."])
		page.line = Words(page, 15, T.ink)
		page.line:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 0, -16)
		page.line:SetWidth(370)
		page.line:SetText(L["Manners puts a small button on your screen when somebody needs your buff. You press it and your character casts. It never casts by itself."])
		page.pic = Sample(page)
		page.under = Words(page, 13, T.inkSoft)
	end,
	Paint = function(page)
		local _, h = page.pic:Show_(Prof().prompt.style, 330)
		page.pic:ClearAllPoints()
		page.pic:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", IN, 44)
		page.under:ClearAllPoints()
		page.under:SetPoint("TOPLEFT", page.pic, "BOTTOMLEFT", 2, -8)
		page.under:SetWidth(420)
		page.under:SetText(L["This is the button: who, why, and your spell."])
		return h
	end,
	next = function() return L["Set it up"] end,
	skip = function() return L["Skip, use the usual settings"] end,
})

-- Who gets the buffs: the cards of People, one of which is picked.
local WHO = {
	{ key = "favours", art = "Card_Friend", name = L["People who buff me"], line = L["You buff them back. Nobody else."] },
	{ key = "group", art = "Card_Party", name = L["My group too"], line = L["And anybody in my party or raid who is missing my buff."] },
	{ key = "nearby", art = "Card_Passer", name = L["Everyone near me"], line = L["And passers-by who are missing my buff."] },
}

local function Usual(list, value)
	-- What a new profile starts with is the usual choice.
	return value == (list == "who" and (ns.OnlyReachesGroup() and "group" or "nearby") or "silent")
end

local function PaintPicks(page, now, list)
	for _, card in ipairs(page.cards) do
		card.picked = card.key == now
		Tag(card, Usual(list, card.key) and L["Usual"] or "")
		FS.Look(card)
	end
end

local function Now(list, slot)
	local q = Quick()
	if picked[slot] then return picked[slot] end
	if q.Pending() then return q.FirstPick(list) end
	return q.Match(list)
end

Step("who", {
	Build = function(page)
		Heading(page, L["Who do you want to buff?"], L["Pick one. You can change it any time, person by person."], 800)
		page.cards = {}
		for i, def in ipairs(WHO) do
			local card = Pick(page, def.art, function(self) picked.who = self.key FS.Paint() end)
			card.key = def.key
			card.name:SetText(def.name)
			card.line:SetText(def.line)
			page.cards[i] = card
		end
	end,
	Paint = function(page)
		local values, shown = Quick().FirstValues(Quick().WHO), {}
		for _, card in ipairs(page.cards) do
			card:SetShown(values[card.key] ~= nil)
			if values[card.key] then shown[#shown + 1] = card end
		end
		local gap, y = 18, 128
		local w = math.min(290, math.floor((WIDE - 2 * IN - (#shown - 1) * gap) / #shown))
		local x = math.floor((WIDE - #shown * w - (#shown - 1) * gap) / 2)
		for i, card in ipairs(shown) do LayPick(card, x + (i - 1) * (w + gap), y, w, 48) end
		PaintPicks(page, Now(Quick().WHO, "who"), "who")
	end,
	Leave = function()
		local now = Now(Quick().WHO, "who")
		if now and now ~= "custom" and (picked.who or Quick().Pending()) then Quick().Apply(Quick().WHO, now) end
	end,
})

-- The key: a click is enough, or a key pressed into the box. A key the game uses already
-- says what it does now, and is taken only on a yes (Setup.KeyTaken).
local FREE = { "G", "H", "F", "X", "Z", "V", "J", "K", "Y", "F5", "F6", "F7", "BUTTON4", "BUTTON5" }

local function FreeKeys()
	local out = {}
	if type(GetBindingAction) ~= "function" then return out end
	for _, key in ipairs(FREE) do
		local now = ns.plain(GetBindingAction(key))
		if (now == nil or now == "") and #out < 3 then out[#out + 1] = key end
	end
	return out
end

local function KeyName(key)
	local text = type(GetBindingText) == "function" and ns.plain(GetBindingText(key)) or nil
	return type(text) == "string" and text ~= "" and text or key
end

Step("key", {
	Build = function(page)
		Scene(page, "Setup_Key", 820, 410, 0)
		Heading(page, L["How do you want to press it?"], L["A click with the mouse always works. A key is quicker."], 470)
		page.box = CreateFrame("Frame", nil, page)
		page.box:SetSize(420, 150)
		page.box:SetPoint("TOPLEFT", page, "TOPLEFT", IN, -176)
		W.Solid(page.box, "BACKGROUND", 2, { T.panel[1], T.panel[2], T.panel[3], 0.88 }):SetAllPoints(page.box)
		W.Border(page.box, T.fieldEdge)
		page.item = ns.WindowUI.Item("general.bindKey")
		if page.item then
			local item = setmetatable({ ctx = { Window = window } }, { __index = page.item })
			page.row = W.Build("keybinding", page.box, item)
			page.row.divides = false
		end
		page.state = Words(page.box, 14, T.inkSoft)
		page.free = Words(page, 14, T.inkSoft)
		page.free:SetText(L["Keys you are not using:"])
		page.keys = {}
		for i = 1, 3 do
			local b = W.Button(page, "", function(self) if page.row then W.Apply(page.row, self.key) end FS.Paint() end)
			page.keys[i] = b
		end
	end,
	Paint = function(page)
		local key = ns.Setup.Key()
		if page.row then
			page.row:Refresh()
			page.row.frame:ClearAllPoints()
			page.row.frame:SetPoint("TOPLEFT", page.box, "TOPLEFT", 18, -16)
			local h = page.row:Layout(384) or 40
			page.row.frame:SetSize(384, h)
		end
		page.state:ClearAllPoints()
		page.state:SetPoint("BOTTOMLEFT", page.box, "BOTTOMLEFT", 18, 18)
		page.state:SetWidth(384)
		page.state:SetText(key and L["%s is your key. Press it when the button is up."]:format(KeyName(key))
			or L["Click the box, then press the key you want. No key is fine too: you click the button."])
		W.TextColour(page.state, key and GREEN or T.inkSoft)
		local free = FreeKeys()
		page.free:ClearAllPoints()
		page.free:SetPoint("TOPLEFT", page.box, "BOTTOMLEFT", 2, -20)
		page.free:SetShown(#free > 0 and not key)
		local x = math.ceil(W.Measure(page.free)) + 12
		for i, b in ipairs(page.keys) do
			b:SetShown(free[i] ~= nil and not key)
			if free[i] then
				b.key = free[i]
				local w = W.ButtonLabel(b, KeyName(free[i]), 28)
				b:ClearAllPoints()
				b:SetPoint("LEFT", page.free, "LEFT", x, 0)
				x = x + w + 8
			end
		end
	end,
	next = function() return ns.Setup.Key() and L["Next"] or L["I will click it"] end,
})

-- A few looks: this class's own first, then the ones furthest apart.
local LOOKS = { "glass", "ribbon", "letter", "arcane", "playerframe", "minimal", "ebon" }

local function LookKeys()
	local out, have = {}, {}
	local function Add(key)
		if key and not have[key] and #out < 6 and (ns.Looks.Get(key) or ns.Looks.Dress(key)) then
			out[#out + 1], have[key] = key, true
		end
	end
	Add(picked.look0 or Prof().prompt.style)
	for key, class in pairs(ns.Looks.FOR_CLASS) do
		if class == ns.caps.class and (class ~= "MAGE" or key == "frost") then Add(key) end
	end
	if ns.caps.class == "WARRIOR" then Add("warchief") end
	for _, key in ipairs(LOOKS) do Add(key) end
	return out
end

Step("look", {
	Build = function(page)
		Heading(page, L["Pick a look"], L["There are thirty-one. Here are six to start with; the rest are under Prompt look."], 800)
		page.cards = {}
		for i = 1, 6 do
			local card = Pick(page, nil, function(self)
				Prof().prompt.style = self.key
				ns.Prompt:ApplyStyle()
				FS.Paint()
			end)
			card.art:SetTexture("Interface\\Buttons\\WHITE8X8")
			card.pic = Sample(card)
			card.pic:EnableMouse(false)
			page.cards[i] = card
		end
	end,
	Leave = function() Store().setupLook = true end,
	Paint = function(page)
		picked.look0 = picked.look0 or Prof().prompt.style
		local keys, gap = LookKeys(), 16
		local w = math.floor((WIDE - 2 * IN - 2 * gap) / 3)
		for i, card in ipairs(page.cards) do
			local key = keys[i]
			card:SetShown(key ~= nil)
			if key then
				card.key = key
				local title = ns.Looks.Card(key)
				card.picked = Prof().prompt.style == key
				card:ClearAllPoints()
				card:SetPoint("TOPLEFT", page, "TOPLEFT", IN + ((i - 1) % 3) * (w + gap), -(128 + math.floor((i - 1) / 3) * 184))
				card:SetSize(w, 168)
				card.art:SetAllPoints(card)
				card.name:ClearAllPoints()
				card.name:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 14, 12)
				card.name:SetWidth(w - 28)
				card.name:SetText(title)
				card.line:SetText("")
				card.ground = { T.panel[1] * 1.5, T.panel[2] * 1.5, T.panel[3] * 1.5, 1 }
				FS.Look(card)
				card.pic:Show_(key, w - 28)
				card.pic:ClearAllPoints()
				card.pic:SetPoint("CENTER", card, "CENTER", 0, 14)
				Tag(card, ns.Looks.FOR_CLASS[key] == ns.caps.class and L["Your class"] or "")
			end
		end
	end,
})

-- What the character says, each with a taste of it.
local VOICE = {
	{ key = "silent", art = "Setup_Silent", name = L["Nothing"], line = function() return L["You buff in silence."] end },
	{ key = "thank", art = "Setup_Thank", name = L["A /thank"], line = function() return L["Your character bows to whoever buffs you."] end },
	{ key = "polite", art = "Setup_Polite", name = L["A polite line"], line = function()
		return ("\"%s\""):format(ns.Swap(ns.PHRASE_SETS.polite.lines[1], "{name}", "Anna"))
	end },
	{ key = "incharacter", art = "Setup_Character", name = L["In character"], line = function()
		local said = ns.InCharacter and ns.safecall(ns.InCharacter.Pick, { short = "Anna", name = "Anna", reason = "owed",
			buff = ns.ResolveBuff(true), sampleClass = ns.caps.class }, "/say", 90)
		return type(said) == "string" and said ~= "" and ("\"%s\""):format((said:gsub("^/+%a+%s+", ""))) or L["Said aloud in /say with every buff, in words that fit your race and class."]
	end },
}

Step("voice", {
	Build = function(page)
		Heading(page, L["Should your character say something?"], L["Other players hear it. Silence is fine: most people start with it."], 800)
		page.cards = {}
		for i, def in ipairs(VOICE) do
			local card = Pick(page, def.art, function(self) picked.voice = self.key FS.Paint() end)
			card.key = def.key
			card.name:SetText(def.name)
			card.says = def.line()
			page.cards[i] = card
		end
	end,
	Paint = function(page)
		local values, shown = Quick().FirstValues(Quick().VOICE), {}
		for _, card in ipairs(page.cards) do
			card:SetShown(values[card.key] ~= nil)
			if values[card.key] then shown[#shown + 1] = card end
		end
		local gap = 14
		local w = math.floor((WIDE - 2 * IN - (#shown - 1) * gap) / #shown)
		for i, card in ipairs(shown) do
			card.line:SetText(card.says)
			LayPick(card, IN + (i - 1) * (w + gap), 138, w, 92)
		end
		PaintPicks(page, Now(Quick().VOICE, "voice"), "voice")
	end,
	Leave = function()
		local now = Now(Quick().VOICE, "voice")
		if now and now ~= "custom" and (picked.voice or Quick().Pending()) then Quick().Apply(Quick().VOICE, now) end
	end,
})

-- Where it stands: the three places on a small screen, or dragged by hand.
Step("place", {
	Build = function(page)
		Scene(page, "Setup_Where", 820, 410, 0)
		Heading(page, L["Where should it stand?"], L["Click a place on the little screen."], 440)
		page.map = CreateFrame("Frame", nil, page)
		page.map:SetSize(480, 270)
		page.map:SetPoint("TOPLEFT", page, "TOPLEFT", IN, -142)
		W.Solid(page.map, "BACKGROUND", 2, { 0.10, 0.13, 0.12, 0.96 }):SetAllPoints(page.map)
		W.Border(page.map, T.fieldEdge)
		-- The screen as a player knows it: portrait, chat, minimap, action bars, themselves.
		for _, d in ipairs({ { 0.02, 0.03, 0.17, 0.09 }, { 0.02, 0.66, 0.26, 0.29 }, { 0.86, 0.04, 0.12, 0.20 },
			{ 0.30, 0.90, 0.40, 0.07 }, { 0.485, 0.42, 0.03, 0.16 } }) do
			local t = W.Solid(page.map, "BACKGROUND", 3, { 0.20, 0.24, 0.23, 1 })
			t:SetPoint("TOPLEFT", page.map, "TOPLEFT", d[1] * 480, -d[2] * 270)
			t:SetSize(d[3] * 480, d[4] * 270)
		end
		page.spots = {}
		for i, place in ipairs({ { "centre", 0.5, 0.67 }, { "bars", 0.5, 0.81 }, { "minimap", 0.88, 0.33 } }) do
			local b = CreateFrame("Button", nil, page.map)
			b:RegisterForClicks("LeftButtonUp")
			b.key = place[1]
			b.face = W.Solid(b, "BACKGROUND", 4, { 0.12, 0.15, 0.22, 1 })
			b.face:SetAllPoints(b)
			b.edges = W.Border(b, T.fieldEdge)
			b.label = Words(b, 12, T.ink)
			b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
			b.label:SetWordWrap(false)
			for _, preset in ipairs(ns.POSITION_PRESETS) do
				if preset.key == b.key then b.label:SetText(preset.name) end
			end
			b:SetSize(math.ceil(W.Measure(b.label)) + 20, 26)
			local x = math.min(480 - b:GetWidth() / 2 - 6, place[2] * 480)
			b:SetPoint("CENTER", page.map, "TOPLEFT", x, -place[3] * 270)
			b:SetScript("OnClick", function(self) ns.Guard("first setup", function()
				ns.ApplyPositionPreset(self.key)
				FS.Paint()
			end) end)
			page.spots[i] = b
		end
		page.drag = W.Button(page, L["Drag it myself"], function() FS.Drag() end)
		W.ButtonLabel(page.drag, L["Drag it myself"], 30)
		page.drag:SetPoint("TOPLEFT", page.map, "BOTTOMLEFT", 0, -14)
		page.own = Words(page, 13, GREEN)
		page.own:SetPoint("LEFT", page.drag, "RIGHT", 14, 0)
	end,
	Paint = function(page)
		local here = ns.CurrentPositionPreset()
		for _, b in ipairs(page.spots) do
			local on = b.key == here
			W.BorderColour(b.edges, on and GOLD or T.fieldEdge)
			W.TextColour(b.label, on and GOLD or T.ink)
		end
		page.own:SetText(here == nil and L["It stands where you dragged it."] or "")
		page.drag:SetEnabled(not InCombatLockdown())
	end,
})

-- What it all came to, and a press to practise on. Nothing is cast.
local practised

Step("ready", {
	Build = function(page)
		Scene(page, "Setup_Ready", WIDE, WIDE / 2)
		Heading(page, L["You are ready"], nil, 400)
		-- The words on a dark ground that falls away over the picture.
		local dark = { T.panel[1], T.panel[2], T.panel[3], 0.94 }
		local back = W.Solid(page, "BACKGROUND", 2, dark)
		back:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
		back:SetPoint("BOTTOMRIGHT", page, "TOPLEFT", 330, -450)
		local fade = page:CreateTexture(nil, "BACKGROUND", nil, 2)
		fade:SetPoint("TOPLEFT", back, "TOPRIGHT", 0, 0)
		fade:SetPoint("BOTTOMRIGHT", back, "BOTTOMRIGHT", 230, 0)
		ns.WindowUI.Gradient(fade, "HORIZONTAL", dark, { dark[1], dark[2], dark[3], 0 })
		page.rows = {}
		for i = 1, 5 do
			local r = Words(page, 14, T.ink)
			r:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 0, -14 - (i - 1) * 26)
			r:SetWidth(350)
			r:SetWordWrap(false)
			page.rows[i] = r
		end
		page.try = CreateFrame("Button", nil, page)
		page.try:RegisterForClicks("LeftButtonUp")
		page.try:SetSize(WIDE - 2 * IN, 160)
		page.try:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", IN, 24)
		W.Solid(page.try, "BACKGROUND", 2, { T.panel[1], T.panel[2], T.panel[3], 0.9 }):SetAllPoints(page.try)
		page.try.edges = W.Border(page.try, T.fieldEdge)
		page.try:SetScript("OnClick", function() ns.Guard("first setup", FS.Practise) end)
		page.pic = Sample(page.try)
		page.pic:EnableMouse(false)
		page.say = Words(page.try, 20, T.gold, T.display)
		page.hint = Words(page.try, 14, T.inkSoft)
	end,
	Paint = function(page)
		local q, p = Quick(), Prof()
		local key = ns.Setup.Key()
		local function row(i, what, value) page.rows[i]:SetText("|cffb3aa99" .. what .. "|r  " .. value) end
		row(1, L["Buffs:"], ns.WindowUI.PageState("people") or "")
		row(2, L["Press:"], key and KeyName(key) .. " " .. L["or a click"] or L["a click"])
		row(3, L["Look:"], (ns.Looks.Card(p.prompt.style)))
		local voice = q.Find(q.VOICE, q.Match(q.VOICE))
		row(4, L["Says:"], voice and voice.name or q.VoiceSummary())
		page.rows[5]:SetText(L["The button shows itself when somebody needs your buff, and hides when nobody does."])
		W.TextColour(page.rows[5], T.inkSoft)
		page.rows[5]:SetWordWrap(true)
		page.pic:Show_(p.prompt.style, 330)
		page.pic:ClearAllPoints()
		page.pic:SetPoint("LEFT", page.try, "LEFT", 26, 0)
		page.say:ClearAllPoints()
		page.say:SetPoint("BOTTOMLEFT", page.try, "LEFT", 390, 4)
		page.say:SetWidth(400)
		page.hint:ClearAllPoints()
		page.hint:SetPoint("TOPLEFT", page.try, "LEFT", 390, -6)
		page.hint:SetWidth(400)
		if practised then
			page.say:SetText(L["Buffed! That is all there is to it."])
			W.TextColour(page.say, GREEN)
			page.hint:SetText(L["Practice only: nothing was cast."])
		else
			page.say:SetText(L["Try it: Anna has just buffed you."])
			W.TextColour(page.say, GOLD)
			page.hint:SetText(key and L["Press %s, or click the button."]:format(KeyName(key)) or L["Click the button."])
		end
		W.BorderColour(page.try.edges, practised and GREEN or GOLD)
	end,
	next = function() return L["Start playing"] end,
	skip = function() return L["See all the settings"] end,
})

---------------------------------------------------------------------------
-- the window
---------------------------------------------------------------------------

local at = 1

function FS.Practise()
	if practised or not (window and window:IsShown() and steps[at].key == "ready") then return false end
	practised = true
	FS.Paint()
	return true
end

-- What the last step writes down, and the window with it: the questions are answered.
local function Finish(open)
	local q = Quick()
	if q.Pending() then
		Prof().firstRun = "answered"
		q.first = {}
	end
	Store().setupSeen, Store().setupStep, Store().nextSteps = true, nil, true
	window:Hide()
	ns.Prompt:Refresh()
	if open then ns.OpenOptions("general", true) else ns.addon:Print(L["All set. The button comes up by itself when there is somebody to buff. |cffffd100/manners|r opens the settings."]) end
	ns.RefreshOptionsDisplay()
end

local function Go(n)
	at = math.max(1, math.min(#steps, n))
	if Quick().Pending() then Store().setupStep = at end
	practised = nil
	FS.Paint()
end

local function Next()
	local step = steps[at]
	if step.Leave then step.Leave(step.page) end
	if at == #steps then return Finish(false) end
	Go(at + 1)
end

local function Skip()
	if at == #steps then return Finish(true) end
	-- The usual settings are what a new profile has: straight to the practice press.
	Go(#steps)
end

-- The prompt dragged by hand: this window away, and back when the move is over.
function FS.Drag()
	if InCombatLockdown() then return end
	window:Hide()
	FS.dragging = true
	if not ns.PromptMove.Begin(false) then
		FS.dragging = nil
		window:Show()
	end
end

function FS.Dragged()
	if not FS.dragging then return end
	FS.dragging = nil
	FS.Open()
end

local function Build()
	window = CreateFrame("Frame", "MannersFirstSetup", UIParent)
	window:SetSize(WIDE, HIGH)
	window:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
	window:SetFrameStrata("HIGH")
	if window.SetToplevel then window:SetToplevel(true) end
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	window:EnableMouse(true)
	window:RegisterForDrag("LeftButton")
	window:SetScript("OnDragStart", function(self) self:StartMoving() end)
	window:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() self:SetUserPlaced(false) end)
	window:Hide()
	if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "MannersFirstSetup") end
	W.Solid(window, "BACKGROUND", -6, T.panel):SetAllPoints(window)
	W.Border(window, T.fieldEdge)
	FS.window = window

	local foot = CreateFrame("Frame", nil, window)
	foot:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 1, 1)
	foot:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -1, 1)
	foot:SetHeight(FOOT)
	W.Solid(foot, "BACKGROUND", -4, T.head1):SetAllPoints(foot)
	foot:SetFrameLevel(window:GetFrameLevel() + 12)
	window.foot = foot
	window.back = W.Button(foot, L["Back"], function() Go(at - 1) end)
	W.ButtonLabel(window.back, L["Back"], 34)
	window.back:SetPoint("LEFT", foot, "LEFT", IN, 0)
	window.next = W.Button(foot, "", Next)
	window.next.primary = true
	window.next:SetPoint("RIGHT", foot, "RIGHT", -IN, 0)
	window.skip = W.Button(foot, "", Skip)
	window.skip:SetPoint("RIGHT", window.next, "LEFT", -12, 0)
	window.dots = {}
	for i = 1, #steps do
		local dot = W.Solid(foot, "ARTWORK", 0, T.hint)
		dot:SetSize(18, 4)
		dot:SetPoint("LEFT", window.back, "RIGHT", 22 + (i - 1) * 24, 0)
		window.dots[i] = dot
	end
	window.close = W.Button(window, "X", function() window:Hide() end)
	window.close:SetSize(28, 28)
	window.close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -12, -12)
	window.close:SetFrameLevel(window:GetFrameLevel() + 14)

	-- The practice press by its key: read only on the last step, and every key goes on to
	-- the game as well.
	window:SetScript("OnKeyDown", function(_, key)
		local bound = ns.Setup.Key()
		if bound and key == bound:gsub("^.*%-", "") then ns.Guard("first setup", FS.Practise) end
	end)
	window:SetScript("OnHide", function()
		if not InCombatLockdown() then window:EnableKeyboard(false) end
		if W.StopCapture then W.StopCapture() end
		if FS.dragging or not Quick().Asking() then return end
		if not FS.said then
			FS.said = true
			ns.addon:Print(L["Manners works with the usual settings meanwhile. |cffffd100/manners|r goes on with the setup."])
		end
		ns.RefreshOptionsDisplay()
	end)
end

function FS.Paint()
	if not window then return end
	local step = steps[at]
	if not step.page then
		step.page = CreateFrame("Frame", nil, window)
		step.page:SetPoint("TOPLEFT", window, "TOPLEFT", 1, -1)
		step.page:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -1, FOOT + 1)
		step.Build(step.page)
	end
	for _, other in ipairs(steps) do
		if other.page then other.page:SetShown(other == step) end
	end
	step.Paint(step.page)
	window.back:SetShown(at > 1)
	for i, dot in ipairs(window.dots) do
		W.Colour(dot, i == at and GOLD or (i < at and T.inkSoft or T.fieldEdge))
		dot:SetShown(at > 1)
	end
	W.ButtonLabel(window.next, step.next and step.next() or L["Next"], 34)
	W.ButtonLook(window.next)
	local skip = step.skip and step.skip()
	window.skip:SetShown(skip ~= nil)
	if skip then W.ButtonLabel(window.skip, skip, 34) end
	if step.key == "ready" and not InCombatLockdown() then
		if window.SetPropagateKeyboardInput then window:SetPropagateKeyboardInput(true) end
		window:EnableKeyboard(true)
	elseif not InCombatLockdown() then
		window:EnableKeyboard(false)
	end
end

-- Opens it, where it was left or at the start. For anyone: with settings of their own it
-- shows them, and changes only what is picked.
function FS.Open(first)
	if not (ns.db and Quick() and ns.OptionsPage.HasClassBuffs()) then return false end
	if not window then Build() end
	if first then at = 1 elseif Quick().Pending() then at = tonumber(Store().setupStep) or 1 end
	picked, practised = {}, nil
	at = math.max(1, math.min(#steps, at))
	if ns.OptionsOpen and ns.OptionsOpen() then ns.CloseOptions() end
	Store().setupSeen = true
	if Quick().Pending() then Store().setupStep = at end
	window:Show()
	window:Raise()
	FS.Paint()
	return true
end

function FS.IsOpen() return window ~= nil and window:IsShown() == true end
