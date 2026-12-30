-- The third pass over people who ask in chat and over asking politely (December
-- 2026): what counts as a request in the words people use, in the shipped
-- languages and in Manners' own lines, what does not, and the half minute
-- somebody has to have stayed near before they are asked.
--
-- Every scenario name starts with "third-chat:" so the mutations in
-- tests/mutations/third-chat.py can name the one that has to catch them.
--
-- A failure shows a message with its bytes outside ASCII as escapes: the
-- console printing the run may have no character for them.

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, pressButton = H.strangers, H.freshPrompt, H.pressButton

local ANNA = "Anna Aim"
local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "C_Spell", "LOCALIZED_CLASS_NAMES_MALE",
	"LOCALIZED_CLASS_NAMES_FEMALE", "IsResting", "UnitAffectingCombat", "UnitInRange", "UnitIsVisible" }
local original = {}
for _, name in ipairs(TOUCHED) do original[name] = rawget(_G, name) end

local function shown(text)
	return (tostring(text):gsub("[\128-\255]", function(c) return ("\\%d"):format(c:byte()) end))
end

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- The spells as the clients name them (wago.tools SpellName: WoW Forever
-- 1.60.1.71542, and for "tbc" Burning Crusade 2.5.6.71321, whose French has a
-- no-break space before the colon).
local NAMES = {
	enUS = { intellect = "Arcane Intellect", fortitude = "Power Word: Fortitude", spirit = "Divine Spirit",
		shadow = "Shadow Protection", motw = "Mark of the Wild", thorns = "Thorns", wisdom = "Blessing of Wisdom",
		might = "Blessing of Might", kings = "Blessing of Kings", breath = "Unending Breath" },
	deDE = { intellect = "Arkane Intelligenz", fortitude = "Machtwort: Seelenstärke", shadow = "Schattenschutz",
		motw = "Mal der Wildnis", thorns = "Dornen", kings = "Segen der Könige" },
	frFR = { intellect = "Intelligence des arcanes", fortitude = "Mot de pouvoir : Robustesse",
		shadow = "Protection contre l'Ombre", motw = "Marque du fauve", thorns = "Epines",
		kings = "Bénédiction des rois" },
	tbc = { fortitude = "Mot de pouvoir\194\160: Robustesse" },
	esES = { intellect = "Intelecto Arcano", fortitude = "Palabra de poder: entereza", spirit = "Espíritu divino",
		kings = "Bendición de los Reyes" },
	ptBR = { intellect = "Intelecto Arcano", might = "Bênção do Poder", kings = "Bênção dos Reis" },
	koKR = { intellect = "신비한 지능", fortitude = "신의 권능: 인내", shadow = "어둠의 보호" },
	zhCN = { intellect = "奥术智慧", fortitude = "真言术：韧", shadow = "防护暗影" },
	zhTW = { intellect = "秘法智慧", fortitude = "真言術：韌" },
}

local function ranksOf(class, key)
	local probe = load("reading the buff table")
	local buff = probe and probe.FindBuff(class, key)
	return buff and buff.ranks or {}
end

-- A character of world.class who knows world.keys, named as world.names (else
-- the client's language) names them, in a session where only people who ask are
-- offered anything. world: class, keys, locale, names, called (the class as the
-- client names it), flavour. `body` gets the addon and `heard`, which says a
-- line as Anna in a channel and answers with the keys of the buffs she then
-- stands asking for, joined, "any" for a plain "buff", or "nothing".
local function listening(scenario, world, body)
	Mock.reset()
	-- The buffs asked for here are WoW Forever's, unless a case names its client.
	Mock.setFlavour(world.flavour or "camelot")
	Mock.locale = world.locale
	local known, named = {}, {}
	local names = NAMES[world.names or world.locale or "enUS"]
	for _, key in ipairs(world.keys) do
		for _, id in ipairs(ranksOf(world.class, key)) do
			known[id], named[id] = true, names and names[key]
		end
	end
	Mock.reset()
	Mock.setFlavour(world.flavour or "camelot")
	Mock.locale = world.locale
	Mock.class = world.class
	Mock.unitClass = "WARRIOR"
	local restore = strangers({ nameplate1 = { "Anna", "Aim" } })
	local realSpell = C_Spell
	rawset(_G, "C_Spell", setmetatable({
		GetSpellName = function(id) return named[id] or realSpell.GetSpellName(id) end,
	}, { __index = realSpell }))
	rawset(_G, "IsSpellKnown", function(id) return known[id] == true end)
	rawset(_G, "IsPlayerSpell", function(id) return known[id] == true end)
	if world.called then rawset(_G, "LOCALIZED_CLASS_NAMES_MALE", world.called) end
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		local sources = ns.db.profile.sources
		sources.asked, sources.strangers, sources.group = true, false, false
		local function heard(text, channel)
			local event = "CHAT_MSG_" .. (channel or "SAY")
			ns.addon[event](ns.addon, event, text, ANNA, "Common", "", "", "", 0, 0, "", 0, 1, "Player-1-nameplate1")
			local out, any = {}, false
			for _, key in ipairs(world.keys) do
				local asked, byName = ns.StillAsked(ANNA, key, GetTime())
				if asked then
					out[#out + 1] = key
					any = any or not byName
				end
			end
			Mock.advance(61)
			return any and "any" or out[1] and table.concat(out, "+") or "nothing"
		end
		body(ns, heard)
		noErrors(scenario, ns)
	end)
	for _, name in ipairs(TOUCHED) do rawset(_G, name, original[name]) end
	restore()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- Lists of lines, each with what it asks for: { "SAY", "fortitude", "hi fort pls", ... }.
local function reads(scenario, world, lists)
	listening(scenario, world, function(_, heard)
		for _, list in ipairs(lists) do
			for i = 3, #list do
				local got = heard(list[i], list[1])
				if got ~= list[2] then
					fail(scenario, ("%q in %s asks for %s, not %s"):format(shown(list[i]), list[1], got, list[2]))
				end
			end
		end
	end)
end

local PRIEST = { class = "PRIEST", keys = { "fortitude", "spirit", "shadow" } }
local MAGE = { class = "MAGE", keys = { "intellect" } }
local DRUID = { class = "DRUID", keys = { "motw", "thorns" } }
local PALADIN = { class = "PALADIN", keys = { "wisdom", "might", "kings" } }

-- The same character on a client in another language.
local function on(world, locale, more)
	local out = { class = world.class, keys = world.keys, locale = locale }
	for key, value in pairs(more or {}) do out[key] = value end
	return out
end

-- ------------------------------------------------ politeness, and two at once
reads("third-chat: a hello, a thank-you and a face beside a request are small talk", PRIEST, {
	{ "SAY", "fortitude", "hi fort pls", "hey can I get fort?", "fort please, thank you", "give me fort", "fort pls :D",
		"fort pls <3", "fort plz tyvm", "fort please sir", "Hi, could I have fort please? Thank you!",
		"hey priest, fort please", "hi can I get power word fortitude please, thank you" },
	{ "SAY", "any", "hello, can I have a buff please?", "would you buff me?", "hey man can i get a buff" },
	{ "SAY", "nothing", "hey thanks for the fort mate", "hi", "hey, who has power word fortitude?",
		"would you like power word fortitude?",
		"need somebody to tell me whether divine spirit is good" },
})
reads("third-chat: a request for me, not a word about the interrupt", MAGE, {
	{ "PARTY", "intellect", "int on me pls", "int me up pls" },
	{ "PARTY", "nothing", "you on int?", "int up?", "need int on caster", "int on skull pls" },
})
reads("third-chat: two buffs asked for at once are both heard", DRUID, {
	{ "SAY", "motw+thorns", "motw and thorns pls", "can I get motw and thorns please", "motw + thorns pls" },
	{ "SAY", "motw", "motw and int pls", "motw pls and ty" },
	{ "SAY", "nothing", "motw and kick pls", "and motw?" },
})

-- ---------------------------------------- the lines Manners itself asks with
-- Every line of Ask.lua, in each language, said to somebody whose client speaks
-- it, for a buff named as that client names it.
local function said(ns, line, buff, name)
	return (ns.Swap(ns.Swap(ns.Swap(line, "{name}", name), "{buff}", buff), "{class}", "Mage"))
end
for _, locale in ipairs({ "enUS", "deDE", "frFR", "esES", "itIT", "ptBR", "koKR", "zhCN", "zhTW" }) do
	local scenario = "third-chat: Manners' own polite lines are understood (" .. locale .. ")"
	listening(scenario, on(MAGE, locale), function(ns, heard)
		local buff = ns.BuffName(ns.FindBuff("MAGE", "intellect"))
		local lines = {}
		for _, line in pairs(ns.Ask.LINES) do lines[#lines + 1] = line end
		for _, line in ipairs(ns.Ask.POOL) do lines[#lines + 1] = line end
		if #lines ~= 10 then fail(scenario, "SKIPPED -- expected ten lines, found " .. #lines) end
		for _, line in ipairs(lines) do
			for _, name in ipairs({ "Mort", "Mort Defrette" }) do
				local text = said(ns, line, buff, name)
				local got = heard(text, "WHISPER")
				if got ~= "intellect" then fail(scenario, ("%q asks for %s"):format(shown(text), got)) end
			end
		end
	end)
	-- The same lines aloud, for a buff of one word where the language has one:
	-- short enough, with their please, for the rules about words to take too.
	scenario = "third-chat: a polite line said aloud is for the one it names (" .. locale .. ")"
	listening(scenario, on(DRUID, locale), function(ns, heard)
		local buff = ns.BuffName(ns.FindBuff("DRUID", "thorns"))
		local lines = { ns.Ask.LINES.moment, ns.Ask.LINES.may, ns.Ask.LINES.mind }
		for _, line in ipairs(ns.Ask.POOL) do lines[#lines + 1] = line end
		for _, line in ipairs(lines) do
			for name, want in pairs({ Bram = "nothing", ["Bram Bold"] = "nothing", Mort = "thorns" }) do
				local text = said(ns, line, buff, name)
				local got = heard(text, "SAY")
				if got ~= want then
					fail(scenario, ("%q asks for %s, not %s"):format(shown(text), got, want))
				end
			end
		end
	end)
end
do
	local scenario = "third-chat: an English Manners is understood on a German client"
	listening(scenario, on(MAGE, "deDE"), function(_, heard)
		for _, text in ipairs({ "Could I have Arcane Intellect when you have a moment, Mort Defrette? Thank you.",
			"Hello Mort, would you mind casting Arcane Intellect on me? Thanks!" }) do
			local got = heard(text, "WHISPER")
			if got ~= "intellect" then fail(scenario, ("%q asks for %s"):format(text, got)) end
		end
	end)
end
do
	local scenario = "third-chat: a polite line said aloud asks the one it names"
	listening(scenario, MAGE, function(_, heard)
		local LINE = "Could I have Arcane Intellect when you have a moment, %s? Thank you."
		if heard(LINE:format("Mort"), "SAY") ~= "intellect" then
			fail(scenario, "a line with your name in it is not heard in /say")
		end
		if heard("Could any Mage here spare me Arcane Intellect? Thank you.", "SAY") ~= "intellect" then
			fail(scenario, "a line to every mage is not heard in /say")
		end
		if heard(LINE:format("Bram Bold"), "SAY") ~= "nothing" then
			fail(scenario, "a line to Bram put the one who said it on your prompt")
		end
		if heard(LINE:format("Bram"), "SAY") ~= "nothing" then
			fail(scenario, "a first name alone asked the wrong person")
		end
		if heard("Could I have Power Word: Fortitude when you have a moment, Mort? Thank you.", "WHISPER") ~= "nothing" then
			fail(scenario, "a mage was asked for Fortitude and heard Intellect")
		end
	end)
end

reads("third-chat: a polite line that calls you by your class, or by nothing, is yours", DRUID, {
	{ "SAY", "thorns", "Druid, may I ask you for Thorns, please?", "hey, may I ask you for Thorns, please?",
		"Hey Mort, may I ask you for Thorns, please?" },
	{ "SAY", "nothing", "Priest, may I ask you for Thorns, please?", "Hey Bram, may I ask you for Thorns, please?" },
})

-- ------------------------------------------------------- words for other things
reads("third-chat: wisdom, might and spirit asked for in your group are heard", PALADIN, {
	{ "PARTY", "wisdom", "wisdom pls", "can I get wisdom please", "need wisdom", "can i have wisdom", "bow pls" },
	{ "PARTY", "might", "might please", "give me might" },
	{ "PARTY", "might+kings", "kings and might pls" },
	{ "SAY", "wisdom", "bow?", "can I get bow", "can I get wisdom", "wisdom" },
	{ "PARTY", "nothing", "wisdom", "might?", "someone might", "i might need a sec", "might need some" },
	{ "SAY", "nothing", "someone might", "i might need" },
})
reads("third-chat: a dropped bow in group chat is no blessing", PALADIN, {
	{ "PARTY", "nothing", "need bow", "bow?", "can I have the bow pls", "need the bow pls" },
})
reads("third-chat: a priest's shadow and a druid's mark stay tactics in a group", PRIEST, {
	{ "RAID", "spirit", "spirit pls", "can i get spirit" },
	{ "RAID", "shadow", "shadow prot pls" },
	{ "RAID", "nothing", "need shadow priest", "shadow pls", "release spirit pls", "spirit?" },
	{ "SAY", "shadow", "shadow pls" },
})

reads("third-chat: need said of those it is said to offers a buff", MAGE, {
	{ "PARTY", "nothing", "you guys need buffs?", "you guys need buffs", "you guys need int", "you guys need int?",
		"you need buffs?", "u need buff", "hey, you need int?" },
	{ "PARTY", "any", "need buffs guys?", "guys, need buffs pls", "guys need buffs?" },
	{ "PARTY", "intellect", "hey guys need int", "i need int" },
})

-- ------------------------------------------------------------ other languages
reads("third-chat: a buff asked for with its article (deDE)", on(MAGE, "deDE"), {
	{ "SAY", "any", "ein buff bitte", "einen buff bitte", "hallo, kann ich einen buff haben?", "buff mich bitte" },
	{ "SAY", "intellect", "int bitte danke", "hallo int bitte", "kann ich int haben bitte", "int und fort bitte" },
	{ "SAY", "intellect", "kann ich int haben", "darf ich int bekommen" },
	{ "PARTY", "nothing", "der buff", "danke für den buff", "ich kann int", "hallo, wer hat Arkane Intelligenz?",
		"kann ich int", "könnte ich int" },
})
reads("third-chat: a buff asked for with its article (frFR)", on(MAGE, "frFR"), {
	{ "SAY", "any", "un buff svp", "bonjour, un buff svp", "je peux avoir un buff ?" },
	{ "SAY", "intellect", "int svp merci", "je peux avoir int svp", "l'int svp" },
	{ "PARTY", "nothing", "j'ai", "j'ai ?", "j'ai le buff", "j'ai un buff", "je peux int", "puis int", "merci pour le buff" },
})
reads("third-chat: a buff asked for with its article (esES)", on(MAGE, "esES"), {
	{ "SAY", "any", "un buff por favor", "hola, un buff por favor", "puedo tener un buff?" },
	{ "SAY", "intellect", "int por favor gracias", "int y fort por favor" },
	{ "PARTY", "nothing", "gracias por el buff", "el buff" },
})
reads("third-chat: a buff asked for with its article (itIT)", on(MAGE, "itIT", { names = "enUS" }), {
	{ "SAY", "any", "un buff per favore", "posso avere un buff?" },
	{ "SAY", "intellect", "ciao int per favore grazie" },
	{ "PARTY", "nothing", "grazie per il buff" },
})
reads("third-chat: a buff asked for with its article (ptBR)", on(MAGE, "ptBR"), {
	{ "SAY", "any", "um buff por favor", "posso ter um buff?" },
	{ "SAY", "intellect", "int por favor obrigado" },
	{ "PARTY", "nothing", "obrigado pelo buff", "oi, e ai?" },
})

reads("third-chat: a Chinese player asking for a buff is heard", on(MAGE, "zhCN", { called = { MAGE = "法师" } }), {
	{ "SAY", "any", "求buff", "求个buff", "来个buff", "麻烦给个buff", "法师求buff", "求 buff", "求增益", "你好，求buff" },
	{ "SAY", "intellect", "来个奥术智慧", "给我奥术智慧", "法师给我奥术智慧", "求奥术智慧" },
	{ "SAY", "nothing", "谁求buff", "要求buff", "buff没了", "他给我奥术智慧", "法师给我奥术智慧了", "奥术智慧很好",
		"牧师求buff", "增益效果很好" },
})
reads("third-chat: a Taiwanese player asking for a buff is heard", on(MAGE, "zhTW"), {
	{ "SAY", "any", "求buff", "來個buff", "給我buff" },
	{ "SAY", "intellect", "給個秘法智慧" },
})
reads("third-chat: a Korean player asking for a buff is heard",
	{ class = "PRIEST", keys = { "fortitude", "shadow" }, locale = "koKR" }, {
	{ "SAY", "any", "버프 주세요", "버프 부탁드려요", "버프 좀 주세요", "buff좀 주세요" },
	{ "SAY", "fortitude", "인내 주세요", "인내 부탁해요" },
	{ "SAY", "nothing", "버프 좋아요", "어둠의 보호 물약 주세요" },
})

-- ------------------------------------------ what players make of a spell's name
reads("third-chat: the part of a name after its colon is asked for by itself (deDE)",
	{ class = "PRIEST", keys = { "fortitude", "shadow" }, locale = "deDE" }, {
	{ "SAY", "fortitude", "Seelenstärke bitte", "Seelenstärke?", "kann ich Seelenstärke haben?",
		"Machtwort: Seelenstärke bitte" },
	{ "SAY", "nothing", "Seelenstärke ist toll", "meine Seelenstärke bitte" },
})
reads("third-chat: the initials of a name are asked for (deDE)", on(DRUID, "deDE"), {
	{ "SAY", "motw", "mdw bitte", "MdW?" },
	{ "SAY", "motw+thorns", "mdw und Dornen bitte" },
})
reads("third-chat: initials that spell a word are no name",
	{ class = "DEATHKNIGHT", keys = { "hornofwinter" }, flavour = "mists" }, {
	{ "SAY", "hornofwinter", "horn of winter pls", "horn pls" },
	{ "SAY", "nothing", "how?", "how" },
})
reads("third-chat: names typed without their accents (deDE)", on(PALADIN, "deDE", { keys = { "kings" } }), {
	{ "SAY", "kings", "Segen der Könige bitte", "Segen der Konige bitte", "Segen der Koenige bitte", "SEGEN DER KÖNIGE BITTE" },
})
reads("third-chat: names typed without their accents (frFR)", on(DRUID, "frFR"), {
	{ "SAY", "thorns", "épines svp", "Epines svp", "les épines svp" },
	{ "SAY", "motw+thorns", "marque du fauve et épines svp" },
})
reads("third-chat: names typed without their accents (esES)", on(PRIEST, "esES", { keys = { "fortitude", "spirit" } }), {
	{ "SAY", "spirit", "espiritu divino por favor" },
	{ "SAY", "fortitude", "entereza por favor" },
})
reads("third-chat: names typed without their accents (ptBR)", on(PALADIN, "ptBR", { keys = { "kings" } }), {
	{ "SAY", "kings", "bencao dos reis por favor", "Bênção dos Reis por favor" },
})
reads("third-chat: a no-break space in a name does not hide it (frFR)",
	{ class = "PRIEST", keys = { "fortitude" }, locale = "frFR", names = "tbc", flavour = "tbc" }, {
	{ "SAY", "fortitude", "Mot de pouvoir : Robustesse svp", "Mot de pouvoir: Robustesse svp",
		"mot de pouvoir robustesse svp", "Mot de pouvoir\194\160: Robustesse svp" },
})

-- ------------------------------------------------- asked of somebody else, or for something else
reads("third-chat: a buff asked of another class is not asked of you", MAGE, {
	{ "SAY", "nothing", "any priest buffs?", "priest buff pls", "can i get a paladin buff" },
	{ "SAY", "any", "mage buff pls", "any mage buffs?", "mage and priest buffs pls", "buff for the warrior pls", "buff pls" },
	{ "SAY", "intellect", "mage int" },
})
do
	local scenario = "third-chat: somebody who names their own class asks for themselves"
	listening(scenario, MAGE, function(_, heard)
		Mock.guids = { ["Player-1-nameplate1"] = { class = "WARRIOR", name = "Anna", realm = "" } }
		for text, want in pairs({ ["buff warrior pls"] = "any", ["warrior buff pls"] = "any",
			["can a warrior get a buff?"] = "any", ["can you buff the warrior?"] = "any",
			["priest buff pls"] = "nothing", ["any priest buffs?"] = "nothing", ["buffs priest pls"] = "nothing" }) do
			local got = heard(text)
			if got ~= want then fail(scenario, ("%q from a warrior asks for %s, not %s"):format(text, got, want)) end
		end
		Mock.guids = { ["Player-1-nameplate1"] = { class = "PRIEST", name = "Anna", realm = "" } }
		if heard("buff warrior pls") ~= "nothing" then
			fail(scenario, "a priest calling for a warrior's buff is taken for asking you")
		end
	end)
end
reads("third-chat: your class called by its name on this client", on(MAGE, "deDE", { called = { MAGE = "Magier" } }), {
	{ "SAY", "any", "Magier, buff bitte" },
	{ "SAY", "intellect", "Magier int bitte" },
	{ "SAY", "nothing", "Priester buff bitte" },
})
local LINK = "|cffffffff|Hitem:13459::::::::60:::::|h[Greater Shadow Protection Potion]|h|r"
reads("third-chat: a potion, a scroll or a book is not the buff", PRIEST, {
	{ "RAID", "nothing", "anyone got a shadow protection potion?", "need shadow prot pots", "any shadow prot pots?",
		"can I have " .. LINK, "codex prayer of fortitude pls" },
	{ "RAID", "shadow", "shadow protection pls", "|cff71d5ff|Hspell:27683|h[Shadow Protection]|h|r pls" },
})
reads("third-chat: a linked item with a buff's name is not the buff", DRUID, {
	{ "RAID", "nothing", "need |cff1eff00|Hitem:1:::::::::|h[Band of Thorns]|h|r" },
	{ "RAID", "thorns", "need thorns" },
})
reads("third-chat: a potion with a buff's name in it is not the buff (zhCN)",
	{ class = "PRIEST", keys = { "fortitude", "shadow" }, locale = "zhCN" }, {
	{ "SAY", "nothing", "求防护暗影药水" },
	{ "SAY", "shadow", "求防护暗影" },
})
reads("third-chat: a buff somebody says they got is not asked for", MAGE, {
	{ "SAY", "nothing", "got int ty", "got int thanks", "got int", "got buffs ty" },
	{ "SAY", "intellect", "got int?", "anyone got int" },
	{ "SAY", "any", "got buffs?" },
})
reads("third-chat: a nickname that is an everyday word asks for nothing alone (ptBR)", on(PALADIN, "ptBR"), {
	{ "PARTY", "nothing", "bom", "Bom!", "bom?", "o bom", "bom buff", "Bom buff!", "buff bom" },
	{ "PARTY", "might", "bom pls", "bom por favor" },
	{ "PARTY", "might+kings", "bom kings pls" },
})
reads("third-chat: a nickname that is an everyday word asks for nothing alone (frFR)", on(PRIEST, "frFR", { keys = { "fortitude" } }), {
	{ "PARTY", "nothing", "fort", "Fort !", "c'est fort ?", "buff fort", "Fort buff !" },
	{ "PARTY", "fortitude", "fort svp", "fort ?" },
})
reads("third-chat: the same nickname alone still asks in English", PALADIN, {
	{ "PARTY", "might", "bom", "bom?" },
})

reads("third-chat: a Portuguese word for there is no Arcane Intellect", MAGE, {
	{ "SAY", "nothing", "aí", "aí?", "aí pls", "e aí" },
	{ "SAY", "intellect", "ai pls" },
})
reads("third-chat: a Portuguese word for there is a small word", on(MAGE, "ptBR"), {
	{ "PARTY", "nothing", "aí", "aí?", "buff aí" },
	{ "PARTY", "any", "buff aí por favor", "um buff aí pls" },
	{ "PARTY", "intellect", "int aí por favor" },
})

-- ---------------------------------------------------- the half minute near you
-- A warrior with asking on beside priests on nameplates, the arrival wait as it
-- ships.
local function asker(scenario, plates, body)
	Mock.reset()
	Mock.class, Mock.unitClass, Mock.playerHeld = "WARRIOR", "PRIEST", {}
	rawset(_G, "IsResting", function() return false end)
	rawset(_G, "UnitAffectingCombat", function() return false end)
	rawset(_G, "UnitInRange", function() return true, true end)
	rawset(_G, "UnitIsVisible", function() return true end)
	local restore = strangers(plates)
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		ns.db.profile.sources.ask = true
		-- One scan a second, and whom it would ask.
		local function scan(seconds)
			local found
			for _ = 1, seconds or 1 do
				Mock.advance(1)
				found = nil
				for _, entry in ipairs(ns.BuildQueue()) do
					if entry.ask then found = entry.name end
				end
			end
			return found
		end
		body(ns, scan)
		noErrors(scenario, ns)
	end)
	for _, name in ipairs(TOUCHED) do rawset(_G, name, original[name]) end
	restore()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end
local TWO = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Bram", "Bold" } }

for _, rest in ipairs({ 0, 120 }) do
	local scenario = "third-chat: whoever stayed near is asked as the wait ends (" .. rest .. ")"
	asker(scenario, TWO, function(ns, scan)
		ns.db.profile.ask.rest = rest
		local first = scan(40)
		if not first then
			fail(scenario, "SKIPPED -- nobody is asked after forty seconds near")
			return
		end
		ns.Prompt:Refresh()
		pressButton(ns)
		if rest > 0 and scan(rest - 5) then fail(scenario, "somebody is asked inside the wait") end
		local got = scan(rest > 0 and 7 or 2)
		if not got or got == first then
			fail(scenario, ("two seconds after the wait the other priest, near all along, is not asked: %s")
				:format(tostring(got)))
		end
	end)
end

do
	local scenario = "third-chat: somebody who arrives during the wait still has half a minute"
	asker(scenario, { nameplate1 = { "Anna", "Aim" } }, function(ns, scan)
		if not scan(40) then
			fail(scenario, "SKIPPED -- nobody is asked after forty seconds near")
			return
		end
		ns.Prompt:Refresh()
		pressButton(ns)
		-- Bram was there as the ask went out, left, and is back ten seconds
		-- before the two minutes are up.
		scan(110)
		local restore = strangers(TWO)
		ns.nameplateUnits.nameplate2 = true
		if scan(15) then fail(scenario, "Bram is asked within fifteen seconds of arriving") end
		if scan(20) ~= "Bram Bold" then fail(scenario, "Bram is not asked after half a minute near") end
		restore()
	end)
end

do
	local scenario = "third-chat: somebody met again outside an inn has half a minute first"
	asker(scenario, { nameplate1 = { "Anna", "Aim" } }, function(_, scan)
		scan(5)
		rawset(_G, "IsResting", function() return true end)
		scan(60)
		rawset(_G, "IsResting", function() return false end)
		if scan(1) then fail(scenario, "Anna, near once before the inn, is asked at the first scan outside it") end
		if not scan(31) then fail(scenario, "Anna is not asked after half a minute near") end
	end)
	scenario = "third-chat: a fight does not start the half minute again"
	asker(scenario, { nameplate1 = { "Anna", "Aim" } }, function(_, scan)
		scan(25)
		rawset(_G, "UnitAffectingCombat", function(unit) return unit == "player" end)
		scan(20)
		rawset(_G, "UnitAffectingCombat", function() return false end)
		if not scan(6) then fail(scenario, "Anna, beside you through the fight, has to stay another half minute") end
	end)
end
