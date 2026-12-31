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

local WIDE, HIGH, FOOT, IN = 900, 584, 60, 36
-- How deep the cloth is that a step's question stands on (a step with more on it says so).
local HEAD = 104

local window
-- Every step by its key, and those this character goes through (Flow).
local every, steps = {}, {}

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
	if not (db and Quick() and Quick().Pending()) then return false end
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

-- Whether it was begun and is still to finish: /manners goes on with it.
function FS.Waiting()
	if not (Quick() and Quick().Pending()) then return false end
	return Store() ~= nil and Store().setupStep ~= nil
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

-- A choice drawn as a picture card (WidgetsPictures.lua), dressed as the options' own are: picked,
-- it is cloth.
local function Pick(parent, picture, onPick)
	local card = CreateFrame("Button", nil, parent)
	card:RegisterForClicks("LeftButtonUp")
	W.CardGround(card)
	if picture then card.art, card.picture = ns.WindowPictures.New(card), picture end
	card.name = Words(card, T.cardSize, T.ink, T.display)
	card.line = Words(card, 16, T.hint)
	if card.line.SetSpacing then card.line:SetSpacing(1) end
	card.tag = Words(card, 16, T.hint)
	card.tag:SetWordWrap(false)
	card:SetScript("OnClick", function(self) ns.Guard("first setup", onPick, self) end)
	return card
end

-- A word at the end of the name's line; "" for none.
local function Tag(card, text)
	card.tag:SetText(text)
	card.tagged = text ~= "" and math.ceil(W.Measure(card.tag)) + 12 or 0
end

-- A card that is a switch of its own has the window's switch, under the picture and over the
-- name, which keeps its whole line (LayPick).
local function Switched(card)
	card.switch = W.Switch(card)
end

function FS.Look(card)
	local on = card.picked == true
	card:Dress(on)
	W.TextColour(card.name, on and T.onCloth or T.ink)
	for _, words in ipairs({ card.line, card.tag }) do W.TextColour(words, on and T.onClothSoft or T.hint) end
end

-- The picture at the card's top, its switch under it, then the name with the word at its end.
local PAD = 18
local function LayPick(card, x, y, w, h, tall)
	card:ClearAllPoints()
	card:SetPoint("TOPLEFT", card:GetParent(), "TOPLEFT", x, -y)
	card:SetSize(w, h)
	card:Stretch(x, w, h)
	card.art:ClearAllPoints()
	card.art:SetPoint("TOPLEFT", card, "TOPLEFT", PAD - 4, -PAD)
	tall = tall + PAD
	if card.switch then tall = tall + 28 end
	card.name:ClearAllPoints()
	card.name:SetPoint("TOPLEFT", card, "TOPLEFT", PAD, -(tall + 8))
	card.line:ClearAllPoints()
	card.line:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -4)
	card.line:SetWidth(w - 2 * PAD)
	if card.switch then
		card.switch:ClearAllPoints()
		card.switch:SetPoint("BOTTOMRIGHT", card, "TOPRIGHT", -PAD, -tall)
	end
	card.tag:ClearAllPoints()
	card.tag:SetPoint("RIGHT", card, "TOPRIGHT", -PAD, -(tall + 18))
end

-- A row of them, all as tall as the one with the most to say.
local function LayRow(cards, x, y, w, gap)
	local h, tall = 0, 0
	for _, card in ipairs(cards) do
		-- One that says something has its words large, in a bubble over who hears them.
		tall = math.max(tall, math.floor(card.art:Draw(card.picture, w - 2 * PAD + 8, card.deep and card.deep + 58, card.deep and card or nil) or 0))
		-- Clear of the word at its end.
		card.name:SetWidth(w - 2 * PAD - (card.tagged or 0))
		card.line:SetWidth(w - 2 * PAD)
		h = math.max(h, PAD + (card.switch and 28 or 0) + 8 + math.ceil(W.TextHeight(card.name)) + 4 + math.ceil(W.TextHeight(card.line)) + PAD)
	end
	h = h + tall
	-- A third of what is left under them goes over them.
	y = y + math.max(0, math.floor((HIGH - FOOT - y - h) / 3))
	for i, card in ipairs(cards) do LayPick(card, x + (i - 1) * (w + gap), y, w, h, tall) end
end

-- An example standing on a step by itself, `x` and `y` in from its top right corner.
local function Scene(page, name, w, x, y)
	page.scene = ns.WindowPictures.New(page)
	page.scene:SetPoint("TOPRIGHT", page, "TOPRIGHT", -x, -y)
	page.sceneName, page.sceneWide = name, w
end

local function PaintScene(page) page.scene:Draw(page.sceneName, page.sceneWide) end

local function Heading(page, title, line, width)
	page.title = Words(page, 34, T.onCloth, T.display)
	At(page.title, IN, 16, width or 620)
	page.title:SetText(title)
	page.line = Words(page, 17.5, T.onClothSoft)
	page.line:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 1, -4)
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
	every[#every + 1], every[key] = def, def
end

-- Whether somebody set up already is looking at it again (/manners setup).
local function Again() return not Quick().Pending() end

-- A class with a buff for other people is asked about them; one without picks what else
-- Manners does for it, and sets the button up only where that gives it one.
local ALONG, ALONE = { "welcome", "who", "key", "look", "voice", "place", "ready" }, { "alone", "key", "look", "place", "ready" }
local function Alone() return ns.OptionsPage.HasClassBuffs() ~= true end

local Pressed
local function Flow()
	steps = {}
	for _, key in ipairs(Alone() and ALONE or ALONG) do
		if key == "alone" or not Alone() or Pressed() then steps[#steps + 1] = every[key] end
	end
end

Step("welcome", {
	head = 346,
	Build = function(page)
		Scene(page, "hero", 416, 34, 66)
		page.mark = page:CreateTexture(nil, "ARTWORK")
		page.mark:SetTexture(ns.WindowUI.ICON)
		page.mark:SetSize(34, 34)
		page.mark:SetPoint("TOPLEFT", page, "TOPLEFT", IN, -34)
		page.brand = Words(page, 20, T.onCloth, T.display)
		page.brand:SetPoint("LEFT", page.mark, "RIGHT", 10, 0)
		page.brand:SetText("Manners")
		page.title = Words(page, 34, T.onCloth, T.display)
		At(page.title, IN, 88, 420)
		page.title:SetText(L["Somebody buffs you."] .. "\n" .. L["One press buffs them back."])
		page.line = Words(page, 17.5, T.onClothSoft)
		page.line:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 0, -14)
		page.line:SetWidth(350)
		page.line:SetText(L["Manners puts a small button on your screen when somebody needs your buff. You press it and your character casts. It never casts by itself."])
		page.pic = Sample(page)
		page.under = Words(page, 17, T.ink)
	end,
	Paint = function(page)
		PaintScene(page)
		local _, h = page.pic:Show_(Prof().prompt.style, 330)
		page.pic:ClearAllPoints()
		page.pic:SetPoint("LEFT", page, "TOPLEFT", IN, -(346 + HIGH - FOOT) / 2)
		page.under:ClearAllPoints()
		page.under:SetPoint("LEFT", page.pic, "RIGHT", 30, 0)
		page.under:SetWidth(WIDE - 2 * IN - 360)
		page.under:SetText(L["This is the button: who, why, and your spell."])
		return h
	end,
	next = function() return Again() and L["Change something"] or L["Set it up"] end,
	skip = function() return Again() and L["Keep my settings"] or L["Skip, use the usual settings"] end,
})

-- Who gets the buffs: the cards of People, one of which is picked.
local WHO = {
	{ key = "favours", art = "friend", name = L["People who buff me"], line = L["You buff them back, and anyone you target."] },
	{ key = "group", art = "party", name = L["My group too"], line = L["And anybody in my party or raid who is missing my buff."] },
	{ key = "nearby", art = "passer", name = L["Everyone near me"], line = L["And passers-by who are missing my buff."] },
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

-- What is picked: what a new profile starts with until something was, then what is set.
local function Now(list, slot)
	local q = Quick()
	if q.Pending() and not (type(Store().setupChose) == "table" and Store().setupChose[slot]) then return q.FirstPick(list) end
	return q.Match(list)
end

-- Written down as it is picked, so closing the window half way loses nothing.
local function Choose(list, slot, key)
	Quick().Apply(list, key)
	if type(Store().setupChose) ~= "table" then Store().setupChose = {} end
	Store().setupChose[slot] = true
	FS.Paint()
end

Step("who", {
	Build = function(page)
		Heading(page, L["Who do you want to buff?"], L["Pick one. You can change this later."], 800)
		page.cards = {}
		for i, def in ipairs(WHO) do
			local card = Pick(page, def.art, function(self) Choose(Quick().WHO, "who", self.key) end)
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
		PaintPicks(page, Now(Quick().WHO, "who"), "who")
		LayRow(shown, x, y, w, gap)
	end,
	Leave = function()
		if Quick().Pending() then Quick().Apply(Quick().WHO, Now(Quick().WHO, "who")) end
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
		Scene(page, "press", 350, 34, 170)
		Heading(page, L["How do you want to press it?"], L["A click with the mouse always works. A key is quicker."], 800)
		page.box = CreateFrame("Frame", nil, page)
		page.box:SetSize(420, 214)
		page.box:SetPoint("TOPLEFT", page, "TOPLEFT", IN, -176)
		W.Plate(page.box, "Panel")
		page.item = ns.WindowUI.Item("general.bindKey")
		if page.item then
			local def = setmetatable({ name = L["Your key"] }, { __index = page.item.def })
			-- Show a key chosen here. Walking through setup again leaves the look alone.
			def.set = function(info, key)
				local old = ns.Setup.Key()
				page.item.def.set(info, key)
				local p = Prof().prompt
				if key and key ~= old and key == ns.Setup.Key() and p.keycap == "look" then
					p.keycap = "show"
					ns.Prompt:ApplyStyle()
				end
			end
			local item = setmetatable({ def = def, ctx = { Window = window, Repaint = function() FS.Paint() end } }, { __index = page.item })
			page.row = W.Build("keybinding", page.box, item)
			page.row.divides = false
		end
		page.state = Words(page.box, 17, T.inkSoft)
		page.free = Words(page.box, 16, T.hint)
		page.free:SetText(L["Keys you are not using:"])
		page.keys = {}
		for i = 1, 4 do
			page.keys[i] = W.Button(page.box, "", function(self)
				if self.key == "" then ns.Setup.SetKey("") elseif page.row then W.Apply(page.row, self.key) end
				FS.Paint()
			end)
		end
	end,
	Paint = function(page)
		PaintScene(page)
		local key = ns.Setup.Key()
		local y = 14
		if page.row then
			page.row:Refresh()
			page.row.frame:ClearAllPoints()
			page.row.frame:SetPoint("TOPLEFT", page.box, "TOPLEFT", 18, -y)
			local h = page.row:Layout(384) or 40
			page.row.frame:SetSize(384, h)
			y = y + h + 12
		end
		At(page.state, 18, y, 384)
		page.state:SetText(key and L["%s is your key. Press it when the button is up."]:format(KeyName(key))
			or L["Click the box, then press the key you want. No key is fine too: you click the button."])
		W.TextColour(page.state, key and T.ink or T.inkSoft)
		y = y + math.max(38, math.ceil(W.TextHeight(page.state))) + 16
		local free = FreeKeys()
		-- The way back to none, with the keys to change to.
		if key then free[#free + 1] = "" end
		At(page.free, 18, y)
		page.free:SetShown(#free > 0)
		local x = 18
		for i, b in ipairs(page.keys) do
			b:SetShown(free[i] ~= nil)
			if free[i] then
				b.key = free[i]
				local w = W.ButtonLabel(b, free[i] == "" and L["No key"] or KeyName(free[i]), 30)
				b:ClearAllPoints()
				b:SetPoint("TOPLEFT", page.box, "TOPLEFT", x, -(y + 22))
				x = x + w + 8
			end
		end
		page.box:SetHeight(y + 22 + 30 + 16)
	end,
	next = function() return ns.Setup.Key() and L["Next"] or L["I will click it"] end,
})

-- A few looks: this class's own first, then the ones furthest apart.
local LOOKS = { "glass", "ribbon", "letter", "arcane", "playerframe", "minimal", "ebon" }

local first
local function LookKeys()
	local out, have = {}, {}
	local function Add(key)
		if key and not have[key] and #out < 6 and (ns.Looks.Get(key) or ns.Looks.Dress(key)) then
			out[#out + 1], have[key] = key, true
		end
	end
	Add(first)
	for key, class in pairs(ns.Looks.FOR_CLASS) do
		if class == ns.caps.class and (class ~= "MAGE" or key == "frost") then Add(key) end
	end
	if ns.caps.class == "WARRIOR" then Add("warchief") end
	for _, key in ipairs(LOOKS) do Add(key) end
	return out
end

Step("look", {
	Build = function(page)
		Heading(page, L["Pick a look"], L["There are thirty-one. Here are six to start with; you can see them all later."], 800)
		page.cards = {}
		for i = 1, 6 do
			local card = Pick(page, nil, function(self)
				Prof().prompt.style = self.key
				ns.Prompt:ApplyStyle()
				FS.Paint()
			end)
			card.pic = Sample(card)
			card.pic:EnableMouse(false)
			page.cards[i] = card
		end
	end,
	Leave = function() Store().setupLook = true end,
	Paint = function(page)
		first = first or Prof().prompt.style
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
				card:SetPoint("TOPLEFT", page, "TOPLEFT", IN + ((i - 1) % 3) * (w + gap), -(HEAD + 24 + math.floor((i - 1) / 3) * 196))
				card:SetSize(w, 180)
				card:Stretch(((i - 1) % 3) * (w + gap), w, 180)
				card.name:ClearAllPoints()
				card.name:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 18, 16)
				card.name:SetWidth(w - 28)
				card.name:SetText(title)
				card.line:SetText("")
				FS.Look(card)
				card.pic:Show_(key, w - 36)
				card.pic:ClearAllPoints()
				card.pic:SetPoint("CENTER", card, "CENTER", 0, 14)
				card.tag:ClearAllPoints()
				card.tag:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -18, 18)
				Tag(card, ns.Looks.FOR_CLASS[key] == ns.caps.class and L["Your class"] or "")
			end
		end
	end,
})

-- What the character says, each with a taste of it: the emote's own sentence, a line of the set.
local VOICE = {
	{ key = "silent", says = function() return "...", T.hint end, name = L["Nothing"], line = function() return L["You buff in silence."] end },
	{ key = "thank", says = function() return ns.WindowPictures.Emote("THANK"), ns.WindowPictures.SPOKEN.EMOTE end, name = L["A /thank"], line = function() return L["Your character bows to whoever buffs you."] end },
	{ key = "polite", says = function() return ns.WindowPictures.Line("polite"), ns.WindowPictures.SPOKEN.SAY end, name = L["A polite line"], line = function() return L["Said aloud in /say when you buff somebody back."] end },
	{ key = "incharacter", says = function() return ns.WindowPictures.Line("incharacter"), ns.WindowPictures.SPOKEN.SAY end, name = L["In character"], line = function()
		return L["Said aloud in /say with every buff, in words that fit your race and class."]
	end },
}

-- Whether what is on puts a button up: a thank-you alone has nothing to press.
function Pressed()
	for _, path in ipairs({ "who.self", "who.beastAll", "general.startAsk" }) do
		local item = ns.WindowUI.Item(path)
		if item and not ns.WindowUI.Hidden(item) and ns.WindowBind.Value(item) == true then return true end
	end
	return false
end

-- For a class with no buff to give: what is left, each card a switch of its own.
local FOR_ME = {
	{ path = "click.thankEmote", art = "speech", name = L["Say thank you"], says = L["A /thank for whoever buffs you."] },
	{ path = "who.self", art = "mirror", name = L["My own buffs"], says = L["A button when one of yours is missing: food, oils, what your class has."] },
	{ path = "who.beastAll", art = "pets", name = L["My pet"], says = L["A button to feed, mend or call it, and a kind word now and then."] },
	{ path = "general.startAsk", art = "ask", name = L["Ask for a buff"], says = L["A button that politely asks somebody near you for a buff you are missing."] },
}

-- The cards this character has: settled as the setup opens, so none comes or goes under
-- the pointer as another is clicked.
local held
local function ForMe()
	if held then return held end
	held = {}
	for _, def in ipairs(FOR_ME) do
		local item = ns.WindowUI.Item(def.path)
		if item and not ns.WindowUI.Hidden(item) then held[#held + 1] = def held[def.path] = true end
	end
	return held
end

local function Does(def) return ns.WindowBind.Value(ns.WindowUI.Item(def.path)) == true end

local function AnyOn()
	for _, def in ipairs(ForMe()) do if Does(def) then return true end end
	return false
end

Step("alone", {
	Build = function(page)
		Heading(page, L["What should Manners do for you?"], L["Your class has no buff to give other players, but there is more to good manners. Pick as many as you like."], 800)
		page.cards = {}
		for i, def in ipairs(FOR_ME) do
			local card = Pick(page, def.art, function(self)
				ns.WindowBind.Commit(self.item, ns.WindowBind.Value(self.item) ~= true)
				FS.Paint()
			end)
			card.key, card.item = def.path, ns.WindowUI.Item(def.path)
			if def.art == "speech" then
				card.deep, card.faces = 72, ns.WindowPictures.NEAR
				card.text, card.colour = ns.WindowPictures.Emote("THANK"), ns.WindowPictures.SPOKEN.EMOTE
			end
			card.name:SetText(def.name)
			card.line:SetText(def.says)
			Switched(card)
			page.cards[i] = card
		end
	end,
	Paint = function(page)
		local shown = {}
		for _, card in ipairs(page.cards) do
			local there = card.item ~= nil and ForMe()[card.key] == true
			card:SetShown(there)
			if there then
				shown[#shown + 1] = card
				card.picked = ns.WindowBind.Value(card.item) == true
				Tag(card, "")
				W.SwitchLook(card.switch, card.picked)
				FS.Look(card)
			end
		end
		-- In the middle, never larger than three to a row.
		local n, gap = math.max(3, #shown), 16
		local w = math.floor((WIDE - 2 * IN - (n - 1) * gap) / n)
		LayRow(shown, math.floor((WIDE - #shown * w - (#shown - 1) * gap) / 2), 138, w, gap)
	end,
	-- Nothing on would leave Manners with nothing to do: the button offers the first.
	Leave = function()
		if not AnyOn() then ns.WindowBind.Commit(ns.WindowUI.Item(FOR_ME[1].path), true) end
	end,
	next = function()
		if not AnyOn() then return L["Turn on %s"]:format(FOR_ME[1].name) end
		return #steps > 1 and L["Next"] or L["Start playing"]
	end,
	skip = function() return Again() and L["Keep my settings"] or L["Skip, use the usual settings"] end,
})

Step("voice", {
	Build = function(page)
		Heading(page, L["Should your character say something?"], L["Other players hear it. Silence is fine: most people start with it."], 800)
		page.cards = {}
		for i, def in ipairs(VOICE) do
			local card = Pick(page, "speech", function(self) Choose(Quick().VOICE, "voice", self.key) end)
			card.key, card.deep, card.faces = def.key, 112, ns.WindowPictures.NEAR
			card.text, card.colour = def.says()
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
		for _, card in ipairs(shown) do card.line:SetText(card.says) end
		PaintPicks(page, Now(Quick().VOICE, "voice"), "voice")
		LayRow(shown, IN, 138, w, gap)
	end,
	Leave = function()
		if Quick().Pending() then Quick().Apply(Quick().VOICE, Now(Quick().VOICE, "voice")) end
	end,
})

-- Where it stands. The window makes way: a strip at the top of the screen, and the button
-- itself up in its place under it (the prompt's own preview), moving as a place is picked.
Step("place", {
	head = 124,
	small = 322,
	wide = 740,
	Build = function(page)
		Scene(page, "where", 150, 58, 12)
		Heading(page, L["Where should it stand?"], L["Look at your screen: the button is there now. Pick a place and it moves."], 470)
		page.spots = {}
		for i, preset in ipairs(ns.POSITION_PRESETS) do
			local b = W.Button(page, preset.name, function(self) ns.ApplyPositionPreset(self.key) FS.Paint() end)
			b.key = preset.key
			W.ButtonLabel(b, preset.name, 34)
			W.ChipWash(b)
			page.spots[i] = b
		end
		page.drag = W.Button(page, L["Drag it myself"], function() FS.Drag() end)
		W.ButtonLabel(page.drag, L["Drag it myself"], 34)
	end,
	Paint = function(page)
		PaintScene(page)
		local here, x, y = ns.CurrentPositionPreset(), IN, 146
		local all = {}
		for _, b in ipairs(page.spots) do all[#all + 1] = b end
		all[#all + 1] = page.drag
		for _, b in ipairs(all) do
			if x > IN and x + b:GetWidth() > 740 - IN then x, y = IN, y + 42 end
			b:ClearAllPoints()
			b:SetPoint("TOPLEFT", page, "TOPLEFT", x, -y)
			x = x + b:GetWidth() + 8
			b.chosen = b.key == here
			W.ButtonLook(b)
		end
		page.drag:SetEnabled(not InCombatLockdown())
		if not InCombatLockdown() and Prof().enabled and not ns.Prompt:InTest() then
			FS.previewing = true
			ns.Prompt:ToggleTest(true)
		end
	end,
})

-- What a place is called, for the last step.
local function PlaceName()
	local here = ns.CurrentPositionPreset()
	for _, preset in ipairs(ns.POSITION_PRESETS) do
		if preset.key == here then return preset.name end
	end
	return L["Where I dragged it"]
end

-- The name on the card that is picked.
local function CardName(list, key, other)
	for _, def in ipairs(list) do
		if def.key == key then return def.name end
	end
	return other or ""
end

-- What it all came to, and a press to practise on. Nothing is cast.
local practised, fighting

-- Only offer a key this window can take away from the real prompt. Mouse and
-- controller bindings still appear in the summary above the practice button.
local function PracticeKey(chord)
	if fighting or InCombatLockdown() or not window.SetPropagateKeyboardInput then return end
	for _, key in ipairs(ns.Setup.Keys()) do
		local name = key:match("([^-]+)$") or "-"
		if (not chord or key == chord) and not name:match("^BUTTON%d+$")
			and not name:match("^MOUSEWHEEL") and not name:match("^PAD") then return key end
	end
end

Step("ready", {
	head = 306,
	Build = function(page)
		Scene(page, "hero", 400, 34, 48)
		Heading(page, L["You are ready"], nil, 400)
		page.rows = {}
		for i = 1, 6 do
			local r = Words(page, 17, T.onCloth)
			r:SetPoint("TOPLEFT", page.title, "BOTTOMLEFT", 1, -10 - (i - 1) * 24)
			r:SetWidth(350)
			r:SetWordWrap(false)
			page.rows[i] = r
		end
		page.try = CreateFrame("Button", nil, page)
		page.try:RegisterForClicks("LeftButtonUp")
		page.try:SetSize(WIDE - 2 * IN, HIGH - FOOT - 306 - 48)
		page.try:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", IN, 24)
		W.Plate(page.try, "Panel")
		W.HoverPlate(page.try)
		page.try:SetScript("OnClick", function() ns.Guard("first setup", FS.Practise) end)
		page.pic = Sample(page.try)
		page.pic:EnableMouse(false)
		page.done = W.Glyph(page.try, "tick", 64)
		page.done:SetPoint("LEFT", page.try, "LEFT", 150, 0)
		page.say = Words(page.try, 20, T.heading, T.display)
		page.hint = Words(page.try, 16, T.inkSoft)
	end,
	Paint = function(page)
		PaintScene(page)
		local q, p = Quick(), Prof()
		local key = ns.Setup.Key()
		local function row(i, what, value) page.rows[i]:SetText("|cfff0ddcd" .. what .. "|r  " .. value) end
		if Alone() then
			local on = {}
			for _, def in ipairs(ForMe()) do
				if Does(def) then on[#on + 1] = def.name end
			end
			row(1, L["Does:"], table.concat(on, ", "))
		else
			row(1, L["Buffs:"], CardName(WHO, q.Match(q.WHO), ns.WindowUI.PageState("people")))
		end
		row(2, L["Press:"], key and L["%s, or a click"]:format(KeyName(key)) or L["Click"])
		row(3, L["Look:"], (ns.Looks.Card(p.prompt.style)))
		local voice = q.Find(q.VOICE, q.Match(q.VOICE))
		row(4, L["Says:"], CardName(VOICE, q.Match(q.VOICE), voice and voice.name or q.VoiceSummary()))
		row(5, L["Place:"], PlaceName())
		page.rows[6]:SetText(Alone() and L["The button shows itself when there is something to press, and hides when there is not."]
			or L["The button shows itself when somebody needs your buff, and hides when nobody does."])
		W.TextColour(page.rows[6], T.onClothSoft)
		page.rows[6]:SetWordWrap(true)
		page.pic:Show_(p.prompt.style, 330)
		page.pic:ClearAllPoints()
		page.pic:SetPoint("LEFT", page.try, "LEFT", 26, 0)
		page.say:ClearAllPoints()
		page.say:SetPoint("BOTTOMLEFT", page.try, "LEFT", 390, 4)
		page.say:SetWidth(400)
		page.hint:ClearAllPoints()
		page.hint:SetPoint("TOPLEFT", page.try, "LEFT", 390, -6)
		page.hint:SetWidth(400)
		-- Pressed, it goes, as it does in the game: a tick stands where it was.
		page.pic:SetShown(not practised)
		page.done:SetShown(practised == true)
		if practised then
			page.say:SetText(Alone() and L["Done! That is all there is to it."] or L["Buffed! That is all there is to it."])
			W.TextColour(page.say, T.ink)
			page.hint:SetText(L["Practice only: nothing was cast."])
		else
			page.say:SetText(Alone() and L["Try it: this is your button."] or L["Try it: Anna has just buffed you."])
			W.TextColour(page.say, T.ink)
			local offered = PracticeKey()
			page.hint:SetText(offered and L["Press %s, or click the button."]:format(KeyName(offered)) or L["Click the button."])
		end
	end,
	next = function() return L["Start playing"] end,
	skip = function() return L["Open the settings"] end,
})

---------------------------------------------------------------------------
-- the window
---------------------------------------------------------------------------

local at = 1

-- The step it is on and its page, for the tests.
function FS.At() return steps[at] and steps[at].key, steps[at] and steps[at].page end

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
	if open then
		ns.OpenOptions("general", true)
	elseif not ns.OptionsPage.HasPrompt() then
		ns.addon:Print(L["All set. |cffffd100/manners|r opens the settings."])
	elseif Alone() then
		ns.addon:Print(L["All set. The button comes up by itself when there is something to press. |cffffd100/manners|r opens the settings."])
	else
		ns.addon:Print(L["All set. The button comes up by itself when there is somebody to buff. |cffffd100/manners|r opens the settings."])
	end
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
	if at == #steps and steps[at].key ~= "alone" then return Finish(true) end
	if Again() then window:Hide() return end
	if Alone() then return Finish(false) end
	-- The usual settings are what a new profile has: straight to the practice press.
	Go(#steps)
end

-- The prompt dragged by hand: this window away, and back when the move is over.
function FS.Drag()
	if InCombatLockdown() then return end
	FS.dragging = true
	window:Hide()
	if not ns.PromptMove.Begin(false, "prompt") then
		FS.dragging = nil
		window:Show()
	end
end

-- (The file's own `window` only once all of it is there: one that failed is no open window.)
local function Build()
	local window = CreateFrame("Frame", "MannersFirstSetup", UIParent)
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
	local lay, trim = ns.WindowUI.WindowGround(window)
	window.LayGrain = lay
	-- The cloth the question stands on, as deep as the step asks (Dress).
	window.cloth = CreateFrame("Frame", nil, window)
	window.cloth:SetPoint("TOPLEFT", window, "TOPLEFT", 0, 0)
	window.cloth:EnableMouse(false)
	ns.WindowUI.BuildCloth(window.cloth)
	for _, t in ipairs({ window.cloth.ground, window.cloth.damask }) do trim(t, "TL", "TR") end
	window.fall = W.Picture(window, "BACKGROUND", -3, "Fall", T.black, 0.62)
	window.fall:SetPoint("TOPLEFT", window.cloth, "BOTTOMLEFT", 0, 0)
	window.fall:SetPoint("TOPRIGHT", window.cloth, "BOTTOMRIGHT", -4, 0)
	window.fall:SetHeight(27)

	local foot = CreateFrame("Frame", nil, window)
	foot:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", 0, 0)
	foot:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", 0, 0)
	foot:SetHeight(FOOT)
	ns.WindowUI.WindowFoot(foot, trim)
	foot:SetFrameLevel(window:GetFrameLevel() + 12)
	window.foot = foot
	window.back = W.Button(foot, L["Back"], function() Go(at - 1) end)
	W.ButtonLabel(window.back, L["Back"], 34)
	window.back:SetPoint("LEFT", foot, "LEFT", IN, 0)
	-- Whose window it is, where the first page has no room of its own to say it.
	window.mark = foot:CreateTexture(nil, "ARTWORK")
	window.mark:SetTexture(ns.WindowUI.ICON)
	window.mark:SetSize(28, 28)
	window.mark:SetPoint("LEFT", foot, "LEFT", IN, 0)
	window.brand = Words(foot, 17, T.ink, T.display)
	window.brand:SetPoint("LEFT", window.mark, "RIGHT", 10, 0)
	window.brand:SetText("Manners")
	window.next = W.Button(foot, "", Next)
	window.next.primary = true
	window.next:SetPoint("RIGHT", foot, "RIGHT", -IN, 0)
	window.skip = W.Button(foot, "", Skip)
	window.skip:SetPoint("RIGHT", window.next, "LEFT", -12, 0)
	window.dots = {}
	for i = 1, #every do
		local dot = W.Solid(foot, "ARTWORK", 0, T.hint)
		dot:SetSize(18, 4)
		dot:SetPoint("LEFT", window.back, "RIGHT", 22 + (i - 1) * 24, 0)
		window.dots[i] = dot
	end
	window.close = W.CloseButton(window, 28, function() window:Hide() end)
	window.close:SetPoint("TOPRIGHT", window, "TOPRIGHT", -12, -12)
	window.close:SetFrameLevel(window:GetFrameLevel() + 14)

	-- Take only the exact binding, including repeat presses. Set propagation last
	-- because showing the tick repaints the page and enables its keyboard again.
	window:SetScript("OnKeyDown", function(self, key)
		if fighting or InCombatLockdown() or steps[at].key ~= "ready" then return end
		local matched = PracticeKey(W.KeyChord(key)) ~= nil
		if matched then ns.Guard("first setup", FS.Practise) end
		self:SetPropagateKeyboardInput(not matched)
	end)
	window:EnableKeyboard(false)
	window:RegisterEvent("PLAYER_REGEN_DISABLED")
	window:RegisterEvent("PLAYER_REGEN_ENABLED")
	window:SetScript("OnEvent", function(self, event)
		fighting = event == "PLAYER_REGEN_DISABLED"
		if not self:IsVisible() then return end
		if fighting then self:EnableKeyboard(false) end
		if fighting and W.StopCapture then W.StopCapture() end
		if steps[at].key == "ready" or steps[at].key == "key" then ns.Guard("first setup", FS.Paint) end
	end)
	-- The whole UI may have been hidden across a pull. Rebuild the hint and
	-- check whether the key is safe to take each time the page comes back.
	window:SetScript("OnShow", function() ns.Guard("first setup", FS.Paint) end)
	window:SetScript("OnHide", function()
		window:EnableKeyboard(false)
		if W.StopCapture then W.StopCapture() end
		FS.EndPreview()
		-- Hidden with the whole screen's art (Alt-Z): it comes back with it.
		if window:IsShown() or FS.dragging or not Quick().Pending() then return end
		-- Everything answered: shut there is the same as Start playing.
		if steps[at].key == "ready" then return Finish(false) end
		if not FS.said then
			FS.said = true
			ns.addon:Print(L["Your choices so far are kept. |cffffd100/manners|r goes on with the setup."])
		end
		ns.RefreshOptionsDisplay()
	end)
	ns.WindowUI.Pad.Follow(window)
	return window
end

-- The button put up on the screen for the place step, taken down with it.
function FS.EndPreview()
	-- Only its own: one asked for with /manners test is left.
	if not FS.previewing then return end
	FS.previewing = nil
	if ns.Prompt and ns.Prompt:InTest() then ns.Prompt:ExitTest(nil, true) ns.Prompt:Refresh() end
end

-- Whether that step is up: the preview stays for as long as it is.
function FS.Placing() return FS.IsOpen() and steps[at].key == "place" end

-- In the middle of the screen, or for a step that shows the screen itself a strip at its top;
-- and the cloth as deep as the step has it, a light behind what stands at its right.
local function Size(step)
	local w, h = step.small and step.wide or WIDE, step.small or HIGH
	local head, page = step.head or HEAD, step.page
	-- (And a line deeper where the language needs one.)
	if not step.head and page.title then head = math.max(head, 20 + math.ceil(W.TextHeight(page.title)) + math.ceil(W.TextHeight(page.line)) + 20) end
	ns.WindowUI.LayCloth(window.cloth, w, head, step.head and { w - 240, head * 0.48, 270, head * 0.6 } or nil)
	window.LayGrain(w, h)
	local small = step.small ~= nil
	if window.small == small then return end
	window.small = small
	window:SetSize(step.wide or WIDE, step.small or HIGH)
	window:ClearAllPoints()
	if small then window:SetPoint("TOP", UIParent, "TOP", 0, -16) else window:SetPoint("CENTER", UIParent, "CENTER", 0, 20) end
end

function FS.Paint()
	if not window then return end
	Flow()
	at = math.min(at, #steps)
	local step = steps[at]
	if step.key ~= "place" then FS.EndPreview() end
	if not step.page then
		step.page = CreateFrame("Frame", nil, window)
		step.page:SetPoint("TOPLEFT", window, "TOPLEFT", 0, 0)
		step.page:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", 0, FOOT)
		step.page:SetFrameLevel(window:GetFrameLevel() + 4)
		step.Build(step.page)
	end
	Size(step)
	for _, other in ipairs(every) do
		if other.page then other.page:SetShown(other == step) end
	end
	step.Paint(step.page)
	window.back:SetShown(at > 1)
	window.mark:SetShown(step.key == "alone")
	window.brand:SetShown(step.key == "alone")
	for i, dot in ipairs(window.dots) do
		W.Colour(dot, i == at and T.gold or (i < at and T.inkSoft or T.fieldEdge))
		dot:SetShown(at > 1 and i <= #steps)
	end
	W.ButtonLabel(window.next, step.next and step.next() or L["Next"], 34)
	W.ButtonLook(window.next)
	local skip = step.skip and step.skip()
	window.skip:SetShown(skip ~= nil)
	if skip then W.ButtonLabel(window.skip, skip, 34) end
	if step.key == "ready" and window:IsVisible() and PracticeKey() then
		window:SetPropagateKeyboardInput(true)
		window:EnableKeyboard(true)
	else
		window:EnableKeyboard(false)
	end
end

-- Opens it, where it was left or at the start. For anyone: with settings of their own it
-- shows them, and changes only what is picked.
function FS.Open(fromStart)
	if not (ns.db and Quick()) then return false end
	Flow()
	if not window then
		window = Build()
		FS.window = window
	end
	if fromStart then at = 1 elseif Quick().Pending() then at = tonumber(Store().setupStep) or 1 end
	practised, first, held = nil, nil, nil
	at = math.max(1, math.min(#steps, at))
	if ns.OptionsOpen and ns.OptionsOpen() then ns.CloseOptions() end
	Store().setupSeen = true
	if Quick().Pending() then Store().setupStep = at end
	if window:IsShown() then FS.Paint() else window:Show() end
	window:Raise()
	return true
end

function FS.IsOpen() return window ~= nil and window:IsShown() == true end
