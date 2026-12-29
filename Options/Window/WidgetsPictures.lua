-- Manners -- options window: the small examples. A page's head, a card and a step of the
-- first setup each have one: what the setting does, laid out with the game's own icons
-- and portraits, by how it is set now. Nothing here is a file of Manners' own but the
-- disc under a portrait.
--
-- A picture is a plain frame that keeps its textures and strings and lays them again at
-- every Draw: Pictures.New(parent), then Draw(name, width). Its numbers are in units of
-- the drawing (a card's is 230 by 140, a head's 340 by 116), multiplied by one factor.
-- Nothing secure, no script but what the caller gives it.

local _, ns = ...
local L = ns.L
local W = ns.WindowWidgets
local T = W.Theme

local Pictures = {}
ns.WindowPictures = Pictures

local ICONS = "Interface\\Icons\\"
local FACES = "Interface\\CharacterFrame\\TemporaryPortrait-"
local INTELLECT, FORTITUDE = ICONS .. "Spell_Holy_MagicalSentry", ICONS .. "Spell_Holy_WordFortitude"
local EDGE, DARK, GOLD = { 0.29, 0.32, 0.41, 1 }, { 0.02, 0.028, 0.048, 1 }, { T.gold[1], T.gold[2], T.gold[3], 1 }
local SAY = { 1, 0.50, 0.25, 1 }
local BARS = { health = { 0.16, 0.72, 0.22, 1 }, mana = { 0.18, 0.42, 0.95, 1 }, rage = { 0.80, 0.16, 0.13, 1 } }
local WHITE = { 1, 1, 1, 1 }

---------------------------------------------------------------------------
-- what is set, and whose it is
---------------------------------------------------------------------------

-- A control's value as its row shows it; false for one this character has not.
local function On(path)
	local item = ns.WindowUI.Item(path)
	return item ~= nil and not ns.WindowBind.Hidden(item) and ns.WindowBind.Value(item) == true
end

local function Icon(buff)
	local info = buff and ns.BuffInfo(buff)
	return info and ns.plain(info.icon) or nil
end

-- The buff this character gives; without one, what the People cards stand for anyway.
local function Given()
	local buff = ns.ResolveBuff(true) or (ns.GetClassBuffs(ns.caps.class) or {})[1]
	return Icon(buff) or INTELLECT, buff
end

-- What somebody else gives: never the same one.
local function Theirs() return ns.caps.class == "PRIEST" and INTELLECT or FORTITUDE end

-- The people about, of this character's own side: a portrait and a class each, of the pairs
-- every client has.
local PEOPLE = {
	Alliance = {
		anna = { "Female-Human", "PRIEST" }, elowen = { "Female-NightElf", "DRUID" }, aldric = { "Male-Dwarf", "PALADIN" },
		brannoc = { "Male-Human", "WARRIOR" }, mira = { "Female-Gnome", "WARLOCK" },
	},
	Horde = {
		anna = { "Female-Scourge", "PRIEST" }, elowen = { "Female-Tauren", "DRUID" }, aldric = { "Male-Troll", "SHAMAN" },
		brannoc = { "Male-Orc", "WARRIOR" }, mira = { "Female-Orc", "WARLOCK" },
	},
}
local NAMES = { anna = "Anna", elowen = "Elowen", aldric = "Aldric", brannoc = "Brannoc", mira = "Mira" }

local function Side()
	local side = type(UnitFactionGroup) == "function" and ns.plain(UnitFactionGroup("player")) or nil
	return PEOPLE[side] or PEOPLE.Alliance
end

local function ClassColour(class)
	local c = type(RAID_CLASS_COLORS) == "table" and RAID_CLASS_COLORS[class] or nil
	return c and c.r and { c.r, c.g, c.b, 1 } or T.ink
end

local function ColourOf(who) return ClassColour(Side()[who][2]) end

local function ClassName(class)
	local names = _G.LOCALIZED_CLASS_NAMES_MALE
	return type(names) == "table" and names[class] or ""
end

local function MyName()
	local name = ns.plain(UnitName("player"))
	return type(name) == "string" and name or L["You"]
end

---------------------------------------------------------------------------
-- the pieces
---------------------------------------------------------------------------

local Kit = {}
Kit.__index = Kit

function Kit:Texture(layer, sub)
	local n = self.used[layer] + 1
	self.used[layer] = n
	local pool = self.pool[layer]
	local t = pool[n]
	if not t then
		t = self.frame:CreateTexture(nil, layer)
		pool[n] = t
	end
	t:SetDrawLayer(layer, sub or 0)
	t:SetTexCoord(0, 1, 0, 1)
	t:SetDesaturated(false)
	t:SetBlendMode("BLEND")
	t:SetVertexColor(1, 1, 1, 1)
	t:Show()
	return t
end

-- Where a piece stands, from the drawing's top left; the picture's own left edge with it.
function Kit:Put(region, x, y, w, h)
	local k = self.k
	region:ClearAllPoints()
	region:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x * k, -y * k)
	region:SetSize(math.max(1, w * k), math.max(1, h * k))
	self.left = math.min(self.left, x)
	return region
end

function Kit:Fill(x, y, w, h, c, layer, sub)
	local t = self:Put(self:Texture(layer or "BACKGROUND", sub), x, y, w, h)
	W.Colour(t, c)
	return t
end

-- A picture file; `cut` takes that share off each side.
function Kit:File(file, x, y, w, h, layer, sub, cut)
	local t = self:Put(self:Texture(layer or "ARTWORK", sub), x, y, w, h)
	t:SetTexture(file)
	if cut then t:SetTexCoord(cut, 1 - cut, cut, 1 - cut) end
	return t
end

-- A spell's or an item's icon in the game's own cut. `state`: "lit" in gold, "off" without
-- colour, "dim" darker, "gone" an empty place that wants it.
function Kit:Icon(file, x, y, s, state)
	local lit = state == "lit" or state == "gone"
	self:Fill(x - 2.5, y - 2.5, s + 5, s + 5, lit and GOLD or EDGE, "BORDER", 0)
	self:Fill(x - 1.2, y - 1.2, s + 2.4, s + 2.4, DARK, "BORDER", 1)
	if state == "lit" then
		local glow = self:File("Interface\\Buttons\\UI-ActionButton-Border", x - s * 0.42, y - s * 0.42, s * 1.84, s * 1.84, "OVERLAY", 0)
		glow:SetBlendMode("ADD")
		glow:SetVertexColor(1, 0.82, 0.35, 0.75)
	end
	local t = self:File(file, x, y, s, s, "ARTWORK", 0, 0.07)
	if state == "off" or state == "gone" then
		t:SetDesaturated(true)
		t:SetVertexColor(1, 1, 1, state == "gone" and 0.34 or 0.45)
	end
	if state == "dim" then t:SetVertexColor(0.55, 0.55, 0.55, 1) end
	return t
end

-- Somebody's portrait in a dark ring: this character's own face for "me".
function Kit:Face(who, x, y, s)
	W.SetDisc(self:Put(self:Texture("BORDER", 0), x - 3, y - 3, s + 6, s + 6), (s + 6) * self.k)
	self:Tint(EDGE)
	W.SetDisc(self:Put(self:Texture("BORDER", 1), x - 1.6, y - 1.6, s + 3.2, s + 3.2), (s + 3.2) * self.k)
	self:Tint(DARK)
	local t = self:Put(self:Texture("ARTWORK", 0), x, y, s, s)
	if who == "me" and type(SetPortraitTexture) == "function" then
		SetPortraitTexture(t, "player")
	elseif who == "pet" and type(SetPortraitTexture) == "function" and ns.plain(UnitExists("pet")) then
		SetPortraitTexture(t, "pet")
	else
		t:SetTexture(who == "pet" and FACES .. "Pet" or FACES .. (Side()[who] or Side().brannoc)[1])
	end
	return t
end

-- The last BORDER piece in a colour.
function Kit:Tint(c)
	self.pool.BORDER[self.used.BORDER]:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
end

function Kit:Words(text, x, y, w, size, colour, justify, wraps)
	local n = self.used.words + 1
	self.used.words = n
	local fs = self.pool.words[n]
	if not fs then
		fs = W.Text(self.frame, T.fonts.label, T.ink, "OVERLAY")
		fs.face = fs:GetFont()
		self.pool.words[n] = fs
	end
	fs:SetFont(fs.face, math.max(8, math.floor(size * self.k + 0.5)), "")
	fs.nameBase = nil
	fs:SetShadowColor(0, 0, 0, 1)
	fs:SetShadowOffset(1, -1)
	fs:SetWordWrap(wraps == true)
	fs:SetJustifyH(justify or "CENTER")
	W.TextColour(fs, colour or T.ink)
	fs:ClearAllPoints()
	fs:SetPoint("TOPLEFT", self.frame, "TOPLEFT", x * self.k, -y * self.k)
	fs:SetWidth(w * self.k)
	W.SetName(fs, text)
	fs:Show()
	self.left = math.min(self.left, x)
	return fs
end

function Kit:Bar(x, y, w, kind)
	self:Fill(x - 1, y - 1, w + 2, 7, DARK, "ARTWORK", 1)
	local c = BARS[kind or "health"]
	self:File("Interface\\TargetingFrame\\UI-StatusBar", x, y, w, 5, "ARTWORK", 2):SetVertexColor(c[1], c[2], c[3], 1)
end

-- From x1 to x2, whichever way.
function Kit:Arrow(x1, x2, y)
	local right = x2 > x1
	self:Fill(math.min(x1, x2) + (right and 0 or 7), y - 1, math.abs(x2 - x1) - 7, 2, GOLD, "BORDER", 2)
	local head = self:File("Interface\\ChatFrame\\ChatFrameExpandArrow", right and x2 - 11 or x2 - 1, y - 6, 12, 12, "BORDER", 3)
	if not right then head:SetTexCoord(1, 0, 0, 1) end
end

-- A tick or a cross in the corner of what it judges.
function Kit:Mark(yes, x, y, s)
	self:File(yes and "Interface\\RaidFrame\\ReadyCheck-Ready" or "Interface\\PaperDollInfoFrame\\UI-GearManager-LeaveItem-Transparent",
		x, y, s, s, "OVERLAY", 2)
end

function Kit:Panel(x, y, w, h, edge)
	self:Fill(x - 1, y - 1, w + 2, h + 2, edge or EDGE, "BACKGROUND", 1)
	self:Fill(x, y, w, h, DARK, "BACKGROUND", 2)
end

-- What somebody says: words, or an icon with a question mark.
function Kit:Says(text, x, y, w, h, colour)
	self:Panel(x, y, w, h, { 0.55, 0.58, 0.66, 1 })
	local size = 13
	local fs = self:Words(text, x + 7, y + 6, w - 14, size, colour or WHITE, "CENTER", true)
	-- Smaller until it fits, then cut by its own box.
	while size > 9 and W.TextHeight(fs) > (h - 10) * self.k do
		size = size - 1
		fs:SetFont(fs.face, math.max(8, math.floor(size * self.k + 0.5)), "")
	end
	fs:SetHeight((h - 10) * self.k)
	if fs.SetJustifyV then fs:SetJustifyV("MIDDLE") end
end

function Kit:Asks(icon, x, y)
	self:Panel(x, y, 64, 38, { 0.55, 0.58, 0.66, 1 })
	self:Icon(icon, x + 8, y + 7, 24)
	self:Words("?", x + 36, y + 7, 22, 20, GOLD)
end

function Kit:Key(text, x, y, s)
	self:Panel(x, y, s, s, { 0.66, 0.68, 0.74, 1 })
	self:Words(text, x, y + s * 0.22, s, s * 0.5, T.ink)
end

---------------------------------------------------------------------------
-- the cards, 230 by 140
---------------------------------------------------------------------------

local CARD = {}

function CARD.friend(kit)
	kit:Face("anna", 20, 42, 56)
	kit:Words(NAMES.anna, 0, 106, 96, 13, ColourOf("anna"))
	kit:Face("me", 154, 42, 56)
	kit:Words(MyName(), 134, 106, 96, 13, ClassColour(ns.caps.class))
	kit:Arrow(84, 147, 42)
	kit:Icon(Theirs(), 102, 28, 28)
	kit:Arrow(147, 84, 96)
	kit:Icon(Given(), 102, 82, 28, "lit")
end

function CARD.party(kit)
	local icon = Given()
	for i, who in ipairs({ "elowen", "mira", "anna", "aldric" }) do
		local y = 14 + (i - 1) * 31
		kit:Face(who, 34, y, 23)
		kit:Words(NAMES[who], 66, y - 1, 92, 12, ColourOf(who), "LEFT")
		kit:Bar(67, y + 17, 86)
		kit:Icon(icon, 172, y + 1, 21, who == "anna" and "gone" or nil)
	end
end

function CARD.passer(kit)
	kit:Face("aldric", 20, 58, 44)
	kit:Words(NAMES.aldric, 0, 30, 84, 12, ColourOf("aldric"))
	kit:Bar(20, 46, 44)
	kit:Face("elowen", 84, 48, 62)
	kit:Words(NAMES.elowen, 70, 18, 90, 13, ColourOf("elowen"))
	kit:Bar(84, 36, 62)
	kit:Face("mira", 168, 62, 42)
	kit:Words(NAMES.mira, 148, 34, 82, 12, ColourOf("mira"))
	kit:Bar(168, 50, 42)
	kit:Icon(Given(), 130, 92, 28, "lit")
end

-- What this class can hand out, with whether it does.
local GOODS = {
	MAGE = { { "Water", "INV_Drink_18" }, { "Food", "INV_Misc_Food_Wheat_01" }, { "Portals", "Spell_Arcane_PortalStormWind" }, { "SlowFall", "Spell_Magic_FeatherFall" } },
	WARLOCK = { { "Healthstones", "INV_Stone_04" }, { "Summons", "Spell_Shadow_Twilight" }, { "Soulstone", "Spell_Shadow_SoulGem" } },
	PRIEST = { { "Levitate", "Spell_Holy_LayOnHands" } },
	SHAMAN = { { "WaterWalking", "Spell_Frost_WindWalkOn" } },
}

local function Goods(kit, y, size, step, from)
	local goods = GOODS[ns.caps.class] or GOODS.MAGE
	local x = from - (#goods * step - (step - size)) / 2
	for i, one in ipairs(goods) do
		kit:Icon(ICONS .. one[2], x + (i - 1) * step, y, size, On("who.courtesy" .. one[1]) and "lit" or nil)
	end
	return ICONS .. goods[1][2]
end

function CARD.services(kit)
	local first = Goods(kit, 90, 34, 45, 115)
	kit:Face("aldric", 44, 20, 46)
	kit:Asks(first, 108, 24)
end

-- The first ones of the character's own board, each as it stands there.
function CARD.achievements(kit)
	local A = ns.Achievements
	local n = 0
	for _, def in ipairs(A and A.List and A.List() or {}) do
		local st = A.State and A.State()
		if n < 8 and def.icon and not (st and A.Secret(st, def)) then
			local tier = st and A.TierOf(st, def) or 0
			kit:Icon(A.ICONS .. def.icon, 29 + (n % 4) * 46, 22 + math.floor(n / 4) * 50, 34, tier > 0 and "lit" or "dim")
			n = n + 1
		end
	end
	for i = n, 7 do
		kit:Icon(ICONS .. "INV_Misc_Ribbon_01", 29 + (i % 4) * 46, 22 + math.floor(i / 4) * 50, 34, "off")
	end
end

function CARD.companion(kit)
	kit:Face("me", 26, 40, 58)
	kit:Arrow(92, 146, 69)
	kit:Icon(ICONS .. "INV_Misc_PetBiscuit_01", 104, 53, 30, "lit")
	kit:Icon(ICONS .. "Ability_Hunter_Pet_Cat", 152, 42, 54)
end

function CARD.pets(kit)
	kit:Face("pet", 84, 14, 62)
	for i, icon in ipairs({ "Ability_Hunter_MendPet", "Ability_Hunter_BeastTraining", "Ability_Hunter_BeastCall" }) do
		kit:Icon(ICONS .. icon, 44 + (i - 1) * 54, 92, 34, i == 1 and "lit" or nil)
	end
end

-- The character's own buffs: up to `most` of them, the last thing on the list the one missing.
local FOOD = ICONS .. "Spell_Misc_Food"
local function Mine(most)
	local out, families = {}, ns.KnownOwnFamilies()
	if #families == 0 then families = ns.GetOwnFamilies(ns.caps.class) or {} end
	for _, family in ipairs(families) do
		local icon = #out < most - 2 and not family.tracking and not ns.ItemFamily(family) and Icon(family.spells[1])
		if icon then out[#out + 1] = icon end
	end
	out[#out + 1] = FOOD
	out[#out + 1] = ICONS .. "INV_Potion_32"
	return out
end

local function Reminders(kit, y, size, step, middle, most)
	local mine = Mine(most)
	local x = middle - (#mine * step - (step - size)) / 2
	for i, icon in ipairs(mine) do kit:Icon(icon, x + (i - 1) * step, y, size, i == 1 and "gone" or nil) end
	return mine[1], x
end

function CARD.mirror(kit)
	local missing = Reminders(kit, 94, 32, 42, 115, 4)
	kit:Face("me", 40, 18, 56)
	kit:Arrow(190, 104, 46)
	kit:Icon(missing, 134, 30, 32, "lit")
end

function CARD.ask(kit)
	kit:Face("me", 22, 62, 54)
	kit:Asks(Theirs(), 60, 14)
	kit:Face("anna", 154, 62, 54)
	kit:Arrow(146, 84, 92)
end

-- One line this character would say to Anna.
function Pictures.Line(set)
	local own = set == "incharacter" and ns.InCharacter and ns.InCharacter.CLASS and ns.InCharacter.CLASS[ns.caps.class]
	local line = own and own.thanks and own.thanks[1]
	if not line and set == "incharacter" and ns.InCharacter then
		local said = ns.safecall(ns.InCharacter.Pick, { short = "Anna", name = "Anna", reason = "owed",
			buff = ns.ResolveBuff(true), sampleClass = ns.caps.class }, "/say", 90)
		line = type(said) == "string" and said ~= "" and said:gsub("^/+%a+%s+", "") or nil
	end
	return ns.Swap(line or ns.PHRASE_SETS.polite.lines[1], "{name}", "Anna")
end

function CARD.silent(kit)
	kit:Face("me", 30, 48, 60)
	kit:Says("...", 108, 26, 72, 40, T.hint)
	kit:Mark(false, 164, 48, 28)
end

function CARD.thank(kit)
	kit:Face("me", 30, 48, 60)
	kit:Says("/thank", 108, 26, 92, 40, SAY)
end

function CARD.polite(kit)
	kit:Face("me", 12, 60, 50)
	kit:Says(Pictures.Line("polite"), 74, 14, 146, 100)
end

function CARD.character(kit)
	kit:Face("me", 12, 60, 50)
	kit:Says(Pictures.Line("incharacter"), 74, 14, 146, 100)
end

---------------------------------------------------------------------------
-- the heads, 340 by 116
---------------------------------------------------------------------------

local HEAD = {}

-- Who the buff is for: people with mana alone, where that is asked.
function HEAD.who(kit)
	local icon, buff = Given()
	if not buff then return false end
	kit:Icon(icon, 44, 28, 58, "lit")
	kit:Arrow(114, 148, 57)
	local mana = buff.manaOnly == true
	for i, who in ipairs({ "anna", "elowen", "brannoc" }) do
		local x, class = 160 + (i - 1) * 62, Side()[who][2]
		kit:Face(who, x, 22, 44)
		kit:Bar(x, 74, 44, not mana and "health" or i == 3 and "rage" or "mana")
		kit:Words(ClassName(class), x - 10, 84, 64, 12, ClassColour(class))
		kit:Mark(not (mana and i == 3 and On("who.relevantOnly")), x + 26, 46, 22)
	end
end

-- Where and when nothing is offered: a cross on each that is asked for.
function HEAD.quiet(kit)
	for i, one in ipairs({
		{ "who.quietInTowns", "INV_Drink_04" }, { "who.quietInInstances", "INV_Misc_Key_03" }, { "when.hideMounted", "Ability_Mount_RidingHorse" },
		{ "when.hideFishing", "Trade_Fishing" }, { "when.hideInFight", "Ability_DualWield" },
	}) do
		local x, held = 40 + (i - 1) * 61, On(one[1])
		kit:Icon(ICONS .. one[2], x, 34, 46, held and "off" or nil)
		kit:Mark(not held, x + 24, 58, 26)
	end
end

-- What is said now, or nothing at all.
function HEAD.click(kit)
	local speech = ns.db.profile.speech
	kit:Face("me", 70, 30, 62)
	if On("click.enabled") then
		local set = speech.phrases == ns.PhraseSetText("incharacter") and "incharacter" or "polite"
		kit:Says(Pictures.Line(set), 148, 14, 184, 78)
	elseif On("click.thankWhisper") then
		kit:Says(Pictures.Line("polite"), 148, 14, 184, 78, { 1, 0.50, 1, 1 })
	elseif On("click.thankEmote") then
		kit:Says("/thank", 148, 28, 96, 42, SAY)
	else
		-- Silent: what is not said.
		kit:Says(Pictures.Line("polite"), 148, 14, 184, 78, T.hint)
		kit:Mark(false, 312, 72, 28)
	end
end

function HEAD.self(kit)
	local minutes = _G.MINUTE_ONELETTER_ABBR
	local mine = Mine(5)
	local x = 336 - #mine * 58 + 12
	for i, icon in ipairs(mine) do
		local at = x + (i - 1) * 58
		kit:Icon(icon, at, 26, 44, i == 1 and "gone" or nil)
		if i > 1 and type(minutes) == "string" then kit:Words(minutes:format(({ 0, 28, 14, 51, 9 })[i]), at - 8, 78, 60, 13) end
	end
end

-- The actions picked, else the first ones there are to pick, without colour.
function HEAD.combat(kit)
	local moments = ns.Moments
	if not moments then return false end
	local rows, picked = moments.Rows(), {}
	for _, want in ipairs({ true, false }) do
		for _, entry in ipairs(rows) do
			local on = ns.db.profile.moments[entry.row.key] == true
			if on == want and #picked < 3 and entry.icon then picked[#picked + 1] = { entry, on } end
		end
	end
	if #picked == 0 then return false end
	for i, one in ipairs(picked) do
		local x = 336 - (#picked - i + 1) * 88 + 14
		kit:Icon(one[1].icon, x, 16, 60, one[2] and "lit" or "dim")
		kit:Words(one[1].name, x - 13, 84, 86, 12, one[2] and T.ink or T.hint)
	end
end

function HEAD.services(kit)
	-- The page itself says so to a class with none.
	if ns.WindowLayout.useless.services() then return false end
	local first = Goods(kit, 64, 38, 50, 228)
	kit:Face("aldric", 160, 6, 42)
	kit:Asks(first, 218, 8)
end

function HEAD.companion(kit)
	kit:Face("me", 128, 26, 60)
	kit:Arrow(198, 262, 56)
	kit:Icon(ICONS .. "INV_Misc_PetBiscuit_01", 214, 40, 32, "lit")
	kit:Icon(ICONS .. "Ability_Hunter_Pet_Cat", 270, 28, 56)
end

function HEAD.pet(kit)
	kit:Face("pet", 90, 24, 64)
	for i, icon in ipairs({ "Ability_Hunter_MendPet", "Ability_Hunter_BeastTraining", "Ability_Hunter_BeastCall" }) do
		kit:Icon(ICONS .. icon, 180 + (i - 1) * 54, 36, 40, i == 1 and "lit" or nil)
	end
end

-- Characters on one profile, by its name.
function HEAD.profiles(kit)
	kit:Face("me", 78, 20, 52)
	kit:Arrow(172, 138, 46)
	kit:Icon(ICONS .. "INV_Misc_Book_09", 182, 20, 52)
	kit:Arrow(244, 278, 46)
	kit:Face("elowen", 284, 20, 52)
	kit:Words(ns.db.GetCurrentProfile and ns.db:GetCurrentProfile() or "", 138, 84, 140, 13, GOLD)
end

---------------------------------------------------------------------------
-- the first setup's own
---------------------------------------------------------------------------

-- What Manners is for, large: 440 by 250.
function HEAD.hero(kit)
	kit:Face("anna", 24, 74, 118)
	kit:Words(NAMES.anna, 3, 206, 160, 22, ColourOf("anna"))
	kit:Face("me", 298, 74, 118)
	kit:Words(MyName(), 277, 206, 160, 22, ClassColour(ns.caps.class))
	kit:Arrow(152, 288, 78)
	kit:Icon(Theirs(), 192, 50, 56)
	kit:Arrow(288, 152, 178)
	kit:Icon(Given(), 188, 146, 64, "lit")
end

-- A press, and where the buff goes: 340 by 300.
function HEAD.press(kit)
	local key = ns.Setup and ns.Setup.Key and ns.Setup.Key()
	local text = key and type(GetBindingText) == "function" and ns.plain(GetBindingText(key)) or key
	if key then
		kit:Key(type(text) == "string" and text or key, 24, 104, 74)
	else
		-- No key: the mouse is what presses it.
		kit:Panel(24, 104, 74, 74, { 0.66, 0.68, 0.74, 1 })
		kit:File("Interface\\Cursor\\Point", 42, 118, 48, 48, "ARTWORK", 0)
	end
	kit:Arrow(110, 142, 141)
	kit:Icon(Given(), 150, 112, 58, "lit")
	kit:Arrow(220, 252, 141)
	kit:Face("anna", 262, 102, 76)
	kit:Words(NAMES.anna, 246, 188, 108, 16, ColourOf("anna"))
end

-- The screen with the button on it, by the prompt's own place: 380 by 214.
function HEAD.where(kit)
	local x, y, w, h = Pictures.PromptBox()
	kit:Panel(0, 0, 380, 214)
	for _, d in ipairs({ { 0.02, 0.03, 0.13, 0.06 }, { 0.02, 0.66, 0.20, 0.28 }, { 0.30, 0.92, 0.40, 0.06 }, { 0.88, 0.03, 0.10, 0.17 } }) do
		kit:Fill(d[1] * 380, d[2] * 214, d[3] * 380, d[4] * 214, { 0.10, 0.125, 0.18, 1 }, "BACKGROUND", 3)
	end
	kit:Face("me", 178, 92, 24)
	kit:Fill(x * 380, y * 214, math.max(26, w * 380), math.max(8, h * 214), GOLD, "OVERLAY", 1)
end

---------------------------------------------------------------------------
-- drawing one
---------------------------------------------------------------------------

local SIZES = { hero = { 440, 250 }, press = { 354, 230 }, where = { 380, 214 } }

local function SizeOf(name)
	if CARD[name] then return 230, 140 end
	local own = SIZES[name]
	return own and own[1] or 340, own and own[2] or 116
end

local Picture = {}

-- Draws `name` as wide as asked. Answers the height, and how much of the width it fills
-- from its right edge; nil where this character has nothing to show there.
function Picture:Draw(name, width)
	local kit = self.kit
	local w, h = SizeOf(name)
	local used = kit.used
	used.BACKGROUND, used.BORDER, used.ARTWORK, used.OVERLAY, used.words = 0, 0, 0, 0, 0
	kit.k, kit.left = width / w, w
	local there = (CARD[name] or HEAD[name])(kit) ~= false
	for layer, pool in pairs(kit.pool) do
		for i = used[layer] + 1, #pool do pool[i]:Hide() end
	end
	self.name = name
	self:SetShown(there)
	if not there then return nil end
	self:SetSize(width, h * kit.k)
	if self.grey then Pictures.Grey(self, true) end
	return h * kit.k, (w - kit.left) * kit.k
end

function Pictures.New(parent)
	local f = CreateFrame("Frame", nil, parent)
	f.kit = setmetatable({ frame = f, k = 1, left = 0, used = {},
		pool = { BACKGROUND = {}, BORDER = {}, ARTWORK = {}, OVERLAY = {}, words = {} } }, Kit)
	f.Draw = Picture.Draw
	return f
end

function Pictures.Has(name) return CARD[name] ~= nil or HEAD[name] ~= nil end

-- Without colour as a whole, for a card or a module that is off. Asked after or before a Draw.
function Pictures.Grey(pic, off)
	pic.grey = off == true
	pic:SetAlpha(off and 0.45 or 1)
	if not off then return end
	for _, layer in ipairs({ "BORDER", "ARTWORK", "OVERLAY" }) do
		for _, t in ipairs(pic.kit.pool[layer]) do t:SetDesaturated(true) end
	end
end
