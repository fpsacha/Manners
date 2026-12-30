-- Manners -- people who ask for a buff in chat, and the chat events that
-- bring the asking in.

local ns = select(2, ...)
local L = ns.L
local addon = ns.addon

local InCombatLockdown = _G.InCombatLockdown
local GetTime = _G.GetTime

-- Core.lua's and Queue.lua's, which load first. The player's class is read
-- through ns.PlayerClass() when it is needed: the probe sets it again.
local plain, ShortName, FirstName, SameName = ns.plain, ns.ShortName, ns.FirstName, ns.SameName

---------------------------------------------------------------------------
-- people who ask for a buff
--
-- "int pls", "fort?", "can I get motw", "buffs please" -- said in /say, /yell,
-- your group's chat or a whisper -- put whoever said it on the prompt, reading
-- "asked for it", for a minute. Nothing is ever said back. The rules are kept
-- simple enough to say on the options page, and err towards silence:
--
--   * eight words at most, a hello and a thank-you not counted; anything
--     longer is a conversation.
--   * it names the buff in whole words, by a name players use (ASK_NAMES) or
--     the spell's own name on this client, which covers other languages,
--     with or without its accents. "buff" or "buffs" names every buff you
--     have, unless a class that is not yours is called ("priest buff pls").
--   * nothing in it says no, or names a potion, a scroll or a book.
--   * it reads as a request: a please or "need" anywhere, an opener (can, any,
--     anyone...), or nothing but the name and filler ("int me"). A buff's name
--     (not a looser word, not "buff") is also asked for by a closing question
--     mark, unless the message opens as a question about it ("who has int?").
--
-- A one-word nickname and "buff" are everyday words too ("int" is an
-- interrupt), so beside one every other word must be a small one. The looser
-- words (might, wisdom, spirit) need a please, a "can I" or, outside your
-- group's chat, to stand alone. The ones that are tactics (mark, shout,
-- horn...) need a please or to stand alone, and never count in group chat,
-- where "mark pls" is about raid markers.
--
-- The polite lines Manners itself asks with (Ask.lua) are known whole, ahead
-- of all this: they are longer than eight words, and name the buff in full.
--
-- Chat text and senders can be secret values (Forever, retail); a secret is
-- never compared, matched or kept, so an unreadable message is no request.
--
-- A request names a person, not a unit: the queue matches it against every
-- unit it walks, and there is no tokenless fallback (a whisper, unlike a
-- favour, is no evidence of range). It is offered only while they lack it.
--
-- The section sits in one do-block, hanging its entry points off ns, because
-- the main chunk is close to the 200 locals Lua 5.1 allows a function.
---------------------------------------------------------------------------

do
	-- How long a request stands, and how many are kept. The cap is for a city
	-- square full of people asking at once; the oldest goes first.
	local ASK_SECONDS = 60
	local ASK_KEEP = 30
	local ASK_MOST_WORDS = 8

	-- The names players type for each buff, lower case, by the buff's key in
	-- Buffs.lua; only the buffs this character knows are looked up. A leading ~
	-- marks a looser word, a leading ! one that is tactics in a group ("shadow"
	-- is a priest's calling there: "need shadow priest"); any other one-word
	-- name is a nickname. "pw f" is how "pw:f" reads once punctuation is gone.
	local ASK_NAMES = {
		intellect = { "int", "intellect", "ai", "arcane intellect", "brilliance",
			"arcane brilliance" },
		fortitude = { "fort", "fortitude", "stam", "stamina", "pwf", "pw f",
			"power word fortitude", "prayer of fortitude" },
		spirit = { "divine spirit", "prayer of spirit", "~spirit" },
		shadow = { "shadow prot", "shadow protection", "sprot",
			"prayer of shadow protection", "!shadow" },
		motw = { "motw", "gotw", "mark of the wild", "gift of the wild", "!mark" },
		thorns = { "thorns" },
		wisdom = { "bow", "blessing of wisdom", "~wisdom" },
		might = { "bom", "blessing of might", "~might" },
		kings = { "kings", "bok", "blessing of kings" },
		salvation = { "salv", "salvation", "blessing of salvation" },
		light = { "bol", "blessing of light" },
		sanctuary = { "sanc", "sanctuary", "blessing of sanctuary" },
		breath = { "unending breath", "water breathing", "ub", "!breath" },
		-- Your group's alone (Buffs.lua, membersOnly): a passer-by asking is not
		-- answered. Classic Era names its first and last ranks for what they see.
		detectgroup = { "detect invisibility", "detect invis", "detect lesser invisibility",
			"detect greater invisibility" },
		battleshout = { "battle shout", "!shout" },
		emperor = { "legacy of the emperor", "!emperor" },
		whitetiger = { "legacy of the white tiger", "white tiger" },
		darkintent = { "dark intent" },
		hornofwinter = { "horn of winter", "!horn" },
		skyfury = { "skyfury" },
		bronze = { "blessing of the bronze", "bronze" },
		sourceofmagic = { "source of magic" },
		-- The buffs for one target at a time (Buffs.lua, oneTarget), asked for
		-- by name only: "buff pls" names none of them (AskedFor).
		earthshieldtank = { "earth shield" },
		beacon = { "beacon of light", "!beacon" },
		oathoflight = { "oath of light" },
		symbiosis = { "symbiosis" },
		blisteringscales = { "blistering scales" },
		fearward = { "fear ward" },
	}

	local function Set(list)
		local out = {}
		for _, word in ipairs(list) do out[word] = true end
		return out
	end

	-- The small words the rules are made of, in one table to spend one local.
	-- Apostrophes are dropped before any lookup, so "don't" is "dont".
	local ASK = {
		-- Any of every buff you cast.
		generic = Set({ "buff", "buffs", "버프", "버프좀", "增益" }),
		please = Set({ "please", "pls", "plz", "plx", "plox", "pl0x", "plis", "pliz",
			"plez", "plse", "pleas", "plss", "plzz", "need", "gimme",
			"bitte", "svp", "stp", "porfa", "favor", "favore",
			"пожалуйста", "пж", "плз", "плиз", "пжлст" }),
		-- A please of more than one word, as one phrase: none of its words
		-- alone is a please ("ça me plaît"), and beside a nickname each one
		-- had to be a small word, which "por" and "per" are not.
		pleasePhrases = { { "por", "favor" }, { "per", "favore" }, { "sil", "vous", "plait" },
			{ "sil", "vous", "plaît" }, { "sil", "te", "plait" }, { "sil", "te", "plaît" } },
		opener = Set({ "can", "could", "may", "any", "anyone", "anybody", "someone",
			"somebody", "mind" }),
		-- Openers that ask for yourself, as whole phrases, the shipped languages'
		-- too: "someone might" asks for no Might, and "je peux int" is somebody
		-- taking the interrupt.
		openPhrases = { { "can", "i" }, { "can", "you" }, { "can", "u" }, { "could", "i" }, { "could", "you" },
			{ "could", "u" }, { "may", "i" }, { "give", "me" }, { "give", "us" },
			-- German puts its verb last: "kann ich essen" is a meal, and "kann ich int"
			-- somebody taking the interrupt, until "haben" says otherwise.
			{ "kann", "ich", verb = true }, { "könnte", "ich", verb = true }, { "darf", "ich", verb = true },
			{ "puis", "je" }, { "pourrais", "je" }, { "je", "peux", "avoir" }, { "je", "pourrais", "avoir" },
			{ "puedo", "tener" }, { "puedes", "darme" }, { "posso", "avere" }, { "puoi", "darmi" },
			{ "posso", "ter" }, { "pode", "me", "dar" } },
		openVerbs = Set({ "haben", "bekommen", "kriegen" }),
		-- What a message may start with before any of it counts, and stand on its
		-- own beside a nickname: "hey man, can I get..." opens with "can".
		greeting = Set({ "hi", "hey", "hello", "hiya", "heya", "yo", "hallo", "salut", "bonjour", "hola",
			"ciao", "olá", "ola", "oi", "你好", "您好", "안녕하세요",
			"sir", "mate", "man", "bro", "friend", "guys" }),
		-- Opening a question about the buff rather than one asking for it. "who
		-- has int?" is looking for a mage; "who needs int?" and "needs int?" are
		-- a mage offering it. The same openers in the shipped languages follow.
		question = Set({ "is", "are", "does", "do", "did", "what", "whats", "why",
			"how", "which", "when", "where", "should", "would", "was", "were",
			"who", "whos", "wants", "needs",
			"ist", "sind", "hat", "wer", "was", "wie", "warum", "welche", "lohnt",
			"wo", "wann", "wieso", "wozu", "wofür", "weshalb",
			"est", "qui", "quoi", "pourquoi", "comment", "quel", "quelle", "où", "quand",
			"combien",
			-- Spanish and Italian write these with the accent when they ask, and
			-- Among does not fold accents, so each is listed both ways.
			"es", "quien", "quién", "quem", "que", "qué", "por", "como", "cómo",
			"cual", "cuál", "donde", "dónde", "cuando", "cuándo", "cuanto", "cuánto",
			"onde", "quando", "qual",
			"chi", "cosa", "perche", "perché", "dove", "quale",
			"кто", "что", "как", "зачем", "почему", "есть", "где", "когда", "сколько",
			"какой", "какая", "откуда", "куда" }),
		-- Chinese ends a question with a particle before the question mark:
		-- "is it any good?" rather than a bare name asked for.
		questionEnds = Set({ "吗", "嗎", "呢" }),
		never = Set({ "no", "not", "dont", "stop", "nvm", "never", "cant", "wont",
			"nicht", "kein", "keine", "keinen", "keiner", "nein", "pas", "non",
			"não", "nao", "нет", "не" }),
		-- Things with a buff's name on them, begged for before a hard fight:
		-- "any shadow protection potion?", "need tome of arcane brilliance".
		thing = Set({ "potion", "potions", "pot", "pots", "elixir", "elixirs", "draught", "scroll", "scrolls",
			"recipe", "tome", "tomes", "codex", "libram", "book", "glyph",
			"trank", "tränke", "elixier", "schriftrolle", "élixir", "parchemin", "poción", "pocion",
			"pociones", "pergamino", "pozione", "pozioni", "poção", "pocao", "poções", "물약", "영약" }),
		-- Chinese writes them into the name.
		thingInside = { "药水", "藥水", "药剂", "藥劑", "卷轴", "卷軸" },
		-- Chinese and Korean write "don't" inside a word, so these are looked
		-- for anywhere. 别 only before the verbs a buff takes: alone it is also
		-- part of 特别 (especially), 别人 (others) and 区别.
		neverInside = { "不要", "不用", "不需要", "别给", "别加", "别上", "别刷", "别套", "别丢",
			"別給", "別加", "別上", "別刷", "別套", "別丟", "말아", "마세요", "필요없" },
		-- The cap on words, in characters, for Chinese: a sentence there has
		-- no spaces, so it is one long "word".
		mostChars = 12,
		-- What may stand beside a buff's name in a message that is nothing but
		-- the name: "int me", "mage int", "for the kings".
		filler = Set({ "me", "us", "i", "a", "an", "the", "some", "for", "to" }),
		-- The classes stand there too, each with the class it calls; yours goes
		-- by this client's name for it as well (YourClass).
		classes = { mage = "MAGE", mages = "MAGE", priest = "PRIEST", priests = "PRIEST",
			druid = "DRUID", druids = "DRUID", paladin = "PALADIN", paladins = "PALADIN",
			pala = "PALADIN", pally = "PALADIN", pallys = "PALADIN",
			warrior = "WARRIOR", warlock = "WARLOCK", lock = "WARLOCK" },
		classNames = { "LOCALIZED_CLASS_NAMES_MALE", "LOCALIZED_CLASS_NAMES_FEMALE" },
		-- What else may stand beside a nickname or "buff": "can I get int",
		-- "int pls again". Not filler, since "got the int" asks for nothing; nor
		-- are the articles of the other languages, since "j'ai le buff" and
		-- "der Buff" say nothing of wanting one.
		aside = Set({ "get", "got", "have", "give", "can", "would", "you", "u",
			"again", "too", "also", "xd",
			"ein", "eine", "einen", "der", "die", "das", "den", "mir", "mich", "uns", "haben", "bekommen",
			"noch", "auch", "un", "une", "le", "la", "les", "moi", "nous", "avoir", "aussi", "encore",
			"una", "uno", "el", "los", "nos", "tener", "también", "tambien", "il", "lo", "gli", "avere", "anche",
			"um", "uma", "os", "ter", "dar", "também", "tambem", "aí", "좀" }),
		-- A thank-you: beside a request it is small talk, and by itself it asks
		-- for nothing ("thanks for the int").
		thanks = Set({ "ty", "thx", "thanks", "thank", "tyvm", "tysm", "cheers", "danke", "merci", "gracias",
			"grazie", "obrigado", "obrigada", "valeu", "谢谢", "謝謝" }),
		-- Small only as a whole: "you on int?" is about the interrupt, and "int
		-- up?" asks whether it is there.
		asidePhrases = { { "on", "me" }, { "on", "us" }, { "me", "up" }, { "us", "up" }, { "je", "peux" } },
		-- What joins two things asked for at once, after a buff's name, a class
		-- or a please: "motw and thorns pls", "fort pls and ty".
		joiner = Set({ "and", "or", "n", "und", "oder", "et", "ou", "y", "o", "e" }),
		-- Where the tactical words are tactics, not buffs: raid markers, a shout
		-- to pull.
		group = Set({ "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "INSTANCE_CHAT",
			"INSTANCE_CHAT_LEADER" }),
		-- Chinese and Korean write "please" as part of a word, so these are
		-- looked for anywhere.
		pleaseInside = { "请", "請", "부탁", "주세요" },
		-- What a Chinese "word" may be made of and still be a small one ("麻烦给个"
		-- before "buff"), the longer ones first: `true` for one that begs, "buff"
		-- for the buff itself.
		pieces = { { "麻烦", true }, { "麻煩", true }, { "来个", true }, { "來個", true }, { "给个", true },
			{ "給個", true }, { "加个", true }, { "加個", true }, { "上个", true }, { "上個", true },
			{ "给我", true }, { "給我", true }, { "增益", "buff" }, { "你好" }, { "大佬" },
			{ "求" }, { "请" }, { "請" }, { "我" }, { "个" }, { "個" } },
		-- 求 is a please too ("法师求奥术智慧"), but also the end of 要求, 需求,
		-- 追求, 寻求 and 供求, so it counts unless one of these stands just
		-- before it.
		notBeforeQiu = { ["要"] = true, ["需"] = true, ["追"] = true, ["寻"] = true,
			["尋"] = true, ["供"] = true },
		-- A command rather than a word, so it reads the same in every language.
		slash = { SAY = "/say", YELL = "/yell", PARTY = "/party", PARTY_LEADER = "/party",
			RAID = "/raid", RAID_LEADER = "/raid", INSTANCE_CHAT = "/instance",
			INSTANCE_CHAT_LEADER = "/instance", WHISPER = "/whisper" },
		-- What makes a bow in group chat the one that dropped, not the Blessing
		-- of Wisdom: "need bow", "can I have the bow pls".
		prize = Set({ "need", "the", "that", "this", "a" }),
		-- Nicknames that are everyday words where the client speaks one of these
		-- languages: "bom" is good, "ai" ouch or there, "fort" strong. Said
		-- alone they ask for nothing.
		everyday = { ptBR = Set({ "bom", "ai" }), frFR = Set({ "fort", "ai" }), itIT = Set({ "ai" }),
			esES = Set({ "ai" }), esMX = Set({ "ai" }) },
		-- Every buff you have, as a request for "buff pls".
		ANY = {},
	}

	-- Every one-word name in ASK_NAMES, whoever casts it: true, or false for the
	-- tactical ones and for "bow", which is a weapon as well.
	local NICKNAMES = {}
	for _, list in pairs(ASK_NAMES) do
		for _, entry in ipairs(list) do
			local mark, word = entry:match("^([~!]?)(%a+)$")
			if word then NICKNAMES[word] = mark ~= "!" and word ~= "bow" end
		end
	end

	-- Standing requests, oldest first: { name, short, guid, keys, at, expires,
	-- channel, fight, held, full }. `fight` is held through the one going on;
	-- `held` has been, and will not be again.
	local requests = {}
	-- The same list for Courtesy.lua, whose keys ("courtesy:water") ride on a request beside the buffs'.
	ns.standingRequests = requests
	-- For /manners debug: how many messages were read, and why the ones that
	-- were not requests were set aside where that is worth knowing.
	ns.askScan = { heard = 0, unreadable = 0, own = 0, fight = 0, noted = 0 }

	-- A word without its accents, for the names, which many people type that
	-- way. U+00C0 to U+00FF are two bytes, a capital 32 below its small letter.
	local LATIN = "aaaaaaaceeeeiiiidnooooo-ouuuuyty"
	local function Fold(word)
		if not word:find("\195", 1, true) then return word end
		return (word:gsub("\195\159", "ss"):gsub("\195([\128-\191])", function(second)
			local at = second:byte() % 32 + 1
			return LATIN:sub(at, at)
		end))
	end

	-- A message as words, lower case, with the chat frame's escapes out of the
	-- way (a linked spell keeps its bracketed name). Letters, digits and every
	-- byte of a multibyte character make words; everything else separates them.
	--
	-- A to Z spelled out rather than %w and string.lower, which follow the C
	-- locale and can split a Cyrillic or Chinese character in two. Other
	-- scripts are compared by SameWord and looked up by Among.
	--
	-- The common punctuation outside ASCII separates words too: ¡ ¿ « », the
	-- dashes, curly quotes and the ellipsis, the full-width ！ ， ？ and 、 。,
	-- the no-break spaces (three of the French clients have one in "Mot de
	-- pouvoir : Robustesse"), and a curly apostrophe is an apostrophe ("s’il").
	-- Not the full-width colon, which stands inside a spell's name (真言术：韧).
	-- The text handed back is the message as typed, which the Chinese names
	-- and the trailing question mark are read from.
	--
	-- A face (":D", "<3") is no word. Latin letters are parted from the Chinese
	-- and Korean they are typed against: "求buff" is 求 and buff.
	--
	-- The apostrophe is dropped, so "s'il" is "sil" and "don't" is "dont". An
	-- article elided before a vowel ("l'intelligence", "qu'est") glues itself
	-- to the word that way, so the list also holds, as `bare` by position, the
	-- word without it, for the names and openers to be found by; the j of
	-- "j'ai" is no article. And as `fold`, each word without its accents.
	local function Words(text)
		text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
			:gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("[A-Z]", string.lower)
		local split = text:gsub("\194[\160\161\171\187\191]", " "):gsub("\226\128[\147\148\156\157\166\175]", " ")
			:gsub("\239\188[\129\140\159]", " "):gsub("\227\128[\129\130]", " ")
			:gsub("\226\128[\152\153]", "'")
			:gsub("[:;=]%-?[dpo3]%f[^a-z0-9\128-\255]", " "):gsub("<3+", " ")
			:gsub("([\228-\237][\128-\191][\128-\191])([A-Za-z0-9])", "%1 %2")
			:gsub("([A-Za-z0-9])([\228-\237])", "%1 %2")
		local words, bare, fold = {}, {}, {}
		words.bare, words.fold = bare, fold
		for found in split:gmatch("[A-Za-z0-9\128-\255']+") do
			local word = found:gsub("'", "")
			if word ~= "" then
				words[#words + 1] = word
				fold[#words] = Fold(word)
				local rest = found:sub(1, 2) ~= "j'" and found:match("^[a-z][a-z]?'([aeiouh\128-\255].*)$")
				if rest then bare[#words] = rest:gsub("'", "") end
			end
		end
		return words, text
	end

	-- Two words the same, regardless of case. Words only folds A to Z, so a
	-- Russian or a Greek word typed in another case is folded by the client's
	-- own strcmputf8i where there is one, as SameName folds names. Only when
	-- both are in another script: an English word is already folded, so it
	-- matches by equality alone, and asking strcmputf8i of every English word
	-- on every list cost a Russian line seven hundred calls. Nor of a Chinese or
	-- a Korean one (lead bytes 227 and up), which have no capitals.
	local function SameWord(a, b)
		if a == b then return true end
		if not a:find("[\128-\255]") or not b:find("[\128-\255]") then return false end
		if a:find("[\227-\239]") or b:find("[\227-\239]") then return false end
		local caseless = _G.strcmputf8i
		if type(caseless) ~= "function" then return false end
		local ok, cmp = pcall(caseless, a, b)
		return ok and cmp == 0
	end

	-- Whether `word` is one of `set`: a plain lookup, except that a word in
	-- another script, left in its typed case, is compared caselessly ("Не" is
	-- "не"). Only chat events come here, so the walk costs nothing that matters.
	local function Among(set, word)
		if set[word] then return true end
		if not word:find("[\128-\255]") then return false end
		for entry in pairs(set) do
			if SameWord(word, entry) then return true end
		end
		return false
	end

	-- Whether `word`, `fold` without its accents, is word `j` of a name: as it
	-- is written, without accents, or with a German umlaut typed as two letters.
	-- The phrases of ASK hold no folded words and match as they stand there.
	local function Alike(word, fold, name, j)
		return SameWord(word, name[j]) or (name.fold ~= nil and fold == name.fold[j])
			or (name.umlaut ~= nil and word == name.umlaut[j])
	end

	-- Whether word `j` of `name` stands at `at` in the message, by itself or
	-- with an article glued to it.
	local function Stands(words, at, name, j)
		if Alike(words[at], words.fold[at], name, j) then return true end
		local bare = words.bare[at]
		return bare ~= nil and Alike(bare, Fold(bare), name, j)
	end

	-- Marks every place `name` (already words) stands in `words`, in `covered`,
	-- and says whether it was found at all.
	local function Mark(words, name, covered)
		local found = false
		local n = #name
		if n == 0 then return false end
		for i = 1, #words - n + 1 do
			local all = true
			for j = 1, n do
				if not Stands(words, i + j - 1, name, j) then
					all = false
					break
				end
			end
			if all then
				found = true
				for j = 1, n do covered[i + j - 1] = true end
			end
		end
		return found
	end

	-- A name as words, kept by the name. With each word as German is typed on a
	-- keyboard without umlauts, and as `nicknames` what players make of a
	-- client's own name in any language: what follows its colon ("Machtwort:
	-- Seelenstärke" is asked for as Seelenstärke) and the initials of three
	-- words or more (mdw, Mal der Wildnis). Not a single Chinese character after
	-- the colon; and not initials that spell a word of the rules above (Horn of
	-- Winter is no "how") or that ASK_NAMES holds with a rule of its own ("bow").
	--
	-- One of ASK_NAMES (`english`) has no accents to leave out, and is not looked
	-- for in a word that has them: "aí" is Portuguese for there, not Intellect.
	local spelled = {}
	local function Spelled(name, english)
		local known = spelled[name]
		if known then return known end
		known = Words(name)
		if english then known.fold = nil end
		known.umlaut, known.nicknames = {}, {}
		local initials = ""
		for i, word in ipairs(known) do
			known.umlaut[i] = word:gsub("\195[\132\164]", "ae"):gsub("\195[\150\182]", "oe")
				:gsub("\195[\156\188]", "ue"):gsub("\195\159", "ss")
			initials = initials .. (known.bare[i] or word):match("^.[\128-\191]*")
		end
		spelled[name] = known
		local rest = name:gsub("\239\188\154", ":"):match(": *([^:]+)$")
		if rest and #rest >= 6 then known.nicknames[1] = Spelled(rest) end
		if #known >= 3 and NICKNAMES[initials] == nil and not (ASK.question[initials] or ASK.never[initials]
			or ASK.filler[initials] or ASK.aside[initials]) then
			known.nicknames[#known.nicknames + 1] = Spelled(initials)
		end
		return known
	end

	-- How strongly a message names this buff: "strict" for its own name or a
	-- plain name of more than one word, "short" for a one-word nickname,
	-- "everyday" for one that is a word of this client's language as well,
	-- "loot" for the bow, "loose" for one of the ~ words, "tactic" for one of
	-- the ! ones, nil for not at all. The strongest wins. Every place a strict
	-- name stands goes into `strict` as well, and a looser word's places come
	-- back second, for Asks to tell a loose word inside another buff's whole
	-- name ("beacon of faith") from one said on its own.
	local STRENGTH = { tactic = 1, loose = 1, loot = 2, everyday = 2, short = 3, strict = 4 }
	local LOOSER = { ["~"] = "loose", ["!"] = "tactic" }
	local function Names(words, lowered, buff, covered, strict)
		local strength, looseAt
		local own = ns.BuffInfo(buff)
		own = own and own.name
		if type(own) == "string" and own ~= "" then
			local ownWords = Spelled(own)
			if Mark(words, ownWords, covered) then
				Mark(words, ownWords, strict)
				strength = "strict"
			elseif #ownWords == 1 and not ownWords[1]:find("[A-Za-z0-9]")
				and ownWords[1]:find("[\228-\233]") and #ownWords[1] >= 6
				and lowered:find(ownWords[1], 1, true) then
				-- A Chinese name, holding ideographs (lead bytes 228-233) and
				-- perhaps full-width punctuation (真言术：韧): the message has no
				-- spaces either, so the name is found inside a longer "word". Two
				-- characters at least, so it is a name and not a syllable. Not a
				-- Korean or Russian name, which holds no ideograph: those
				-- languages put spaces between words and build other words from
				-- the same syllables.
				strength = "strict"
			end
			for _, name in ipairs(ownWords.nicknames) do
				if Mark(words, name, covered) then strength = strength or "short" end
			end
		end
		local everyday = ASK.everyday[ns.LOCALE]
		for _, entry in ipairs(ASK_NAMES[buff.key] or {}) do
			local looser = LOOSER[entry:sub(1, 1)]
			local name = Spelled(looser and entry:sub(2) or entry, true)
			if Mark(words, name, covered) then
				local this = looser or (#name > 1 and "strict") or (entry == "bow" and "loot")
					or (everyday and everyday[entry] and "everyday") or "short"
				if this == "strict" then Mark(words, name, strict) end
				if looser then
					looseAt = looseAt or {}
					Mark(words, name, looseAt)
				end
				if not strength or STRENGTH[this] > STRENGTH[strength] then strength = this end
			end
		end
		return strength, looseAt
	end

	-- Whether a word is one of the pleases written inside a word
	-- (ASK.pleaseInside), standing by itself: the Chinese one alone, a Korean
	-- one with its ending ("부탁해요"). A small word beside a nickname, as
	-- "pls" is.
	local function PleaseWord(word)
		for _, inside in ipairs(ASK.pleaseInside) do
			if word == inside or (inside:byte() >= 234 and word:sub(1, #inside) == inside) then return true end
		end
		return false
	end

	-- Your class as this client names it, a man of it or a woman, or nil.
	local function ClassNamed(list)
		local names = _G[list]
		local name = type(names) == "table" and plain(names[ns.PlayerClass()]) or nil
		return type(name) == "string" and name ~= "" and name:gsub("[A-Z]", string.lower) or nil
	end
	local function YourClass(word)
		for _, list in ipairs(ASK.classNames) do
			local name = ClassNamed(list)
			if name and Fold(name) == Fold(word) then return true end
		end
		return false
	end

	-- A Chinese "word" taken apart from its start, your class first and then
	-- ASK.pieces: whether nothing else is in it, whether one of them begs, and
	-- whether one is the word for a buff.
	local function Pieces(word)
		if not word:find("[\228-\233]") then return false end
		local begs, buff, found = false, false, true
		local own = ClassNamed(ASK.classNames[1])
		if own and word:sub(1, #own) == own then word = word:sub(#own + 1) end
		while word ~= "" and found do
			found = false
			for _, piece in ipairs(ASK.pieces) do
				if word:sub(1, #piece[1]) == piece[1] then
					word, found = word:sub(#piece[1] + 1), true
					begs, buff = begs or piece[2] == true, buff or piece[2] == "buff"
					break
				end
			end
		end
		return word == "", begs, buff
	end

	-- The buffs you know that `name` is the whole name of, as a set of keys, or
	-- nil: what one of Manners' own lines asks for.
	local function Called(name)
		local words, lowered = Words(name)
		local keys
		for _, buff in ipairs(ns.GetClassBuffs(ns.PlayerClass()) or {}) do
			local covered = {}
			local whole = ns.IsBuffKnown(buff) and Names(words, lowered, buff, covered, {}) ~= nil
			for i = 1, #words do whole = whole and covered[i] == true end
			if whole then
				keys = keys or {}
				keys[buff.key] = true
			end
		end
		return keys
	end

	-- The class of whoever has this GUID, or nil where the client cannot say.
	local function ClassOf(guid)
		local who = _G.GetPlayerInfoByGUID
		if not guid or type(who) ~= "function" then return nil end
		return plain((select(2, who(guid))))
	end

	-- The buffs a message asks for, as a set of keys (ASK.ANY for "buff pls"),
	-- or nil: the rules at the top of this section, in order. `channel` decides
	-- whether the looser words count at all, and `guid` is the speaker's.
	local function Asks(text, channel, guid)
		-- A linked item with a buff's name is still an item inside a polite line.
		local item = text:find("|Hitem:", 1, true) ~= nil
		-- Another Manners asking. A line that names whom it asks is for them
		-- alone: aloud, that is you only where the name or the class is yours,
		-- or where nothing but a hello stands in the name's place.
		local wanted, whom = ns.AskLineBuff(text)
		local asked = not item and wanted and Called(wanted)
		if asked then
			local called, at = Words(channel ~= "WHISPER" and whom or ""), 1
			while called[at] and Among(ASK.greeting, called[at]) do at = at + 1 end
			local name = called[at]
			-- A full address is for one character. A first name alone, a
			-- class and a whisper still have their usual meanings below.
			if ns.caps.unitNameIsSurname and called[at + 1] then
				return SameName(table.concat(called, " ", at), ns.UnitFullName("player")) and asked or nil
			end
			if name == nil or SameName(name, plain(UnitName("player")))
				or ASK.classes[name] == ns.PlayerClass() or YourClass(name) then
				return asked
			end
			return nil
		end

		local words, lowered = Words(text)
		-- Room for a hello and a thank-you, and a longer line costs nothing.
		if #words == 0 or #words > ASK_MOST_WORDS + 4 then return nil end
		local length = 0
		for _, word in ipairs(words) do
			if Among(ASK.never, word) then return nil end
			if Among(ASK.thing, word) then return nil end
			if not (Among(ASK.greeting, word) or Among(ASK.thanks, word)) then length = length + 1 end
		end
		if length > ASK_MOST_WORDS then return nil end
		-- A run holding Chinese ideographs (lead bytes 228-233) is capped by its
		-- characters, counted by their lead bytes. Read off the message as
		-- typed: a sentence is no shorter for the commas Words splits it at.
		for run in lowered:gmatch("[A-Za-z0-9\128-\255']+") do
			if run:find("[\228-\233]") and select(2, run:gsub("[\192-\255]", "")) > ASK.mostChars then
				return nil
			end
		end
		for _, inside in ipairs(ASK.neverInside) do
			if lowered:find(inside, 1, true) then return nil end
		end
		for _, inside in ipairs(ASK.thingInside) do
			if lowered:find(inside, 1, true) then return nil end
		end

		-- Each 求, with the three bytes before it: one Chinese character.
		local pleased, at = false, lowered:find("求", 1, true)
		while at do
			if not ASK.notBeforeQiu[lowered:sub(at - 3, at - 1)] then pleased = true break end
			at = lowered:find("求", at + 3, true)
		end
		-- "Need" said of whoever it is said to offers one: "you guys need buffs?".
		local offers = false
		for i, word in ipairs(words) do
			local who = words[i - 1] == "guys" and words[i - 2] or words[i - 1]
			if word == "need" and (who == "you" or who == "u") then
				offers = true
			elseif Among(ASK.please, word) then
				pleased = true
				break
			end
		end
		if not pleased then
			for _, inside in ipairs(ASK.pleaseInside) do
				if lowered:find(inside, 1, true) then pleased = true break end
			end
		end
		-- A trailing question mark, and what stands before it. The full-width
		-- one is the one Chinese and Japanese type.
		local stem, marked = lowered:gsub("%s+$", ""), false
		if stem:sub(-1) == "?" then
			stem, marked = stem:sub(1, -2), true
		elseif stem:sub(-3) == "？" then
			stem, marked = stem:sub(1, -4), true
		end
		stem = stem:gsub("%s+$", "")
		-- What it opens with, past a hello. "Got int?" asks; "got int, ty" says
		-- it is there.
		local first = 1
		while words[first + 1] and Among(ASK.greeting, words[first]) do first = first + 1 end
		local opens = Among(ASK.opener, words[first]) or (words[first] == "got" and marked)
		-- Not a question about the buff: no opener that asks about it, no
		-- Chinese question particle, and no Hangul (lead bytes 234-237), since
		-- Korean asks about a thing and for it with the same question mark. Nor
		-- one that offers it.
		local questioned = marked and not offers and not Among(ASK.question, words[first])
			and not (words.bare[first] and Among(ASK.question, words.bare[first]))
			and not ASK.questionEnds[stem:sub(-3)] and not lowered:find("[\234-\237]")

		local covered, found, generic = {}, {}, false
		-- The places of the words that are small only as a whole phrase, and of
		-- the Chinese ones made of nothing but small pieces.
		local beside, forYou = {}, false
		for _, phrase in ipairs(ASK.asidePhrases) do Mark(words, phrase, beside) end
		local verb = false
		for _, word in ipairs(words) do verb = verb or Among(ASK.openVerbs, word) end
		for _, phrase in ipairs(ASK.openPhrases) do
			local at = {}
			if (verb or not phrase.verb) and Mark(words, phrase, at) then
				for i in pairs(at) do beside[i] = true end
				if at[first] then opens, forYou = true, true end
			end
		end
		for i, word in ipairs(words) do
			local whole, begs, buff = Pieces(word)
			if whole then beside[i], generic = true, generic or buff end
			-- "给我奥术智慧了" tells of one that was given.
			if begs and not lowered:find("了", 1, true) then pleased = true end
		end
		-- A please of more than one word ("por favor", "s'il vous plaît"),
		-- covered as a whole so that none of its words stands alone.
		for _, phrase in ipairs(ASK.pleasePhrases) do
			if Mark(words, phrase, covered) then pleased = true end
		end
		local strict, loose, everyday = {}, nil, false
		for _, buff in ipairs(ns.GetClassBuffs(ns.PlayerClass()) or {}) do
			if ns.IsBuffKnown(buff) and not item then
				local strength, at = Names(words, lowered, buff, covered, strict)
				found[buff.key] = strength
				everyday = everyday or strength == "everyday"
				if strength == "loose" or strength == "tactic" then
					loose = loose or {}
					loose[buff.key] = at
				end
			end
		end
		-- A courtesy (Courtesy.lua: a service) is named by keys of its own, and judged below as a buff is.
		if ns.Courtesy and ns.Courtesy.Active and ns.Courtesy.Active() then
			ns.Courtesy.Named(words, lowered, found, covered, strict, Mark, Words)
		end
		-- A looser word standing only inside another buff's whole name names
		-- that one, not its own: "beacon of faith pls" is no ask for Beacon of
		-- Light. Nor does it name one just before "need": "I might need a sec".
		for key, at in pairs(loose or {}) do
			local alone = false
			for i in pairs(at) do
				if not strict[i] and words[i + 1] ~= "need" then alone = true break end
			end
			if not alone then found[key] = nil end
		end
		-- "Buff" names all of yours, unless another class is the one called; not
		-- the one it is for ("buff for the warrior pls"), nor the speaker's own
		-- ("can a warrior get a buff?").
		local called, yours = false, false
		for i, word in ipairs(words) do
			if ASK.generic[word] then generic, covered[i] = true, true end
			local class = ASK.classes[word]
			if class and words[i - 1] ~= "for" and words[i - 2] ~= "for" and class ~= ClassOf(guid) then
				called, yours = true, yours or class == ns.PlayerClass()
			end
		end
		-- Nothing but names and filler; and nothing but names and small words,
		-- which is what a nickname, "buff" or a looser word may stand beside.
		-- Another class's nickname is small in a message that asks ("int and
		-- fort pls"), and so is what joins it to the one before. An everyday word
		-- makes it more than names: "bom buff!" says that it was a good one.
		local only, small = not everyday, true
		for i, word in ipairs(words) do
			if not covered[i] and not Among(ASK.filler, word) and not ASK.classes[word] and not YourClass(word) then
				only = false
				local before = words[i - 1]
				if not (beside[i] or Among(ASK.please, word) or Among(ASK.opener, word)
					or Among(ASK.aside, word) or PleaseWord(word)
					or Among(ASK.thanks, word) or Among(ASK.greeting, word)
					or ((pleased or opens) and NICKNAMES[word])
					or (ASK.joiner[word] and before
						and (covered[i - 1] or NICKNAMES[before] or ASK.classes[before] or Among(ASK.please, before)))) then
					small = false
				end
			end
		end
		-- "Would you" asks only among small words: "would you like arcane
		-- intellect?" offers it.
		local asking = pleased or opens or only
			or (small and words[first] == "would" and words[first + 1] == "you")

		local keys
		for key, strength in pairs(found) do
			local counts
			if strength == "strict" then
				counts = asking or questioned
			elseif strength == "short" or (strength == "loot" and not ASK.group[channel]) then
				counts = small and (asking or questioned)
			elseif strength == "everyday" then
				-- "Bom?" asks whether all is well.
				counts = small and (pleased or opens or (questioned and ns.LOCALE ~= "ptBR"))
			elseif strength == "loot" then
				counts = small and pleased
				for _, word in ipairs(words) do
					if ASK.prize[word] then counts = false end
				end
			elseif strength == "loose" then
				counts = small and (pleased or forYou or (only and not ASK.group[channel]))
			else
				counts = small and (pleased or only) and not ASK.group[channel]
			end
			if counts then
				keys = keys or {}
				keys[key] = true
			end
		end
		if not keys and generic and small and asking and (yours or not called) then keys = ASK.ANY end
		return keys
	end

	-- Whether a message is your own: true, false, or nil for could not tell,
	-- which callers treat as yours. The GUID decides where both are readable;
	-- otherwise the whole name, so another Mort on a client with surnames is
	-- not taken for you.
	local function Mine(sender, guid)
		local me = plain(UnitGUID("player"))
		if guid and type(me) == "string" then return guid == me end
		local first = plain(UnitName("player"))
		if type(first) ~= "string" then return nil end
		local short = ShortName(sender)
		-- FiledSender has removed our own realm where it could. When the
		-- realm is unknown, keep treating a possible echo as our own.
		if short == first and short ~= sender and not ns.caps.unitNameIsSurname then
			local realm = _G.GetNormalizedRealmName
			realm = type(realm) == "function" and plain(realm()) or nil
			if type(realm) == "string" and realm ~= "" then return sender == ns.UnitFullName("player") end
		end
		return short == first or short == ns.UnitFullName("player")
	end

	local function Live(request, now)
		return request.fight or request.expires > now
	end

	local function Sweep(now)
		for i = #requests, 1, -1 do
			if not Live(requests[i], now) then table.remove(requests, i) end
		end
	end

	-- After removing the home realm, a bare name on a realm client is
	-- local. Only clients with surnames can address someone by first name.
	local function Qualified(name)
		return type(name) == "string"
			and (name:find("%-", 1, false) or (ns.caps.unitNameIsSurname and name:find("%s")))
	end
	local function RequestName(request, name, short, first)
		if request.full then return SameName(request.full, name) end
		if not ns.caps.unitNameIsSurname or Qualified(request.name) and Qualified(name) then
			return SameName(request.name, name)
		end
		if Qualified(request.name) and not Qualified(name) then
			return SameName(FirstName(request.name), short)
		end
		return SameName(request.short, short)
			or first ~= nil and SameName(request.short, first)
	end
	-- Whether a request was made by the person behind this unit: the GUID
	-- where both sides have one, else the qualified name or its first word.
	local function Made(request, guid, name, short, first, chat)
		if request.guid and guid then return request.guid == guid end
		-- A second message may still carry the original short sender after
		-- a unit filled in the surname. Never use this shortcut for a unit.
		if chat and SameName(request.name, name) then return true end
		return RequestName(request, name, short, first)
	end
	ns.RequestMadeBy = Made

	-- A chat message from `channel` -- SAY, WHISPER and so on -- in the shape
	-- the client hands it over: the text, the sender, and the sender's GUID.
	function ns.NoteRequest(channel, text, sender, guid)
		local db = addon.db and addon.db.profile
		if not (db and db.enabled and db.sources.asked) then return end
		ns.askScan.heard = ns.askScan.heard + 1
		-- plain() before anything else touches them: a secret throws on the
		-- first comparison and must not even be kept.
		text, sender, guid = plain(text), plain(sender), plain(guid)
		if type(text) ~= "string" or type(sender) ~= "string" or sender == "" then
			ns.askScan.unreadable = ns.askScan.unreadable + 1
			return
		end
		if type(guid) ~= "string" or guid == "" then guid = nil end
		if sender:find("-", 1, true) then sender = ns.FiledSender(sender) end
		if Mine(sender, guid) ~= false then
			ns.askScan.own = ns.askScan.own + 1
			return
		end
		local keys = Asks(text, channel, guid)
		if not keys then return end
		local now = GetTime()
		local short = ShortName(sender)
		Sweep(now)
		-- A recognized newer message replaces the person's pending intent,
		-- including when the combat policy below accepts none of it.
		local match, full
		for i = #requests, 1, -1 do
			local previous = requests[i]
			if Made(previous, guid, sender, short, nil, true) then
				-- Two namesakes can both have asked with a GUID. A new
				-- message without one must not replace either by guesswork.
				if match then return end
				match = i
			end
		end
		if match then
			local previous = table.remove(requests, match)
			if ns.caps.unitNameIsSurname and not Qualified(sender) then
				full = previous.full
				guid = guid or previous.guid
			end
		end
		-- A buff in a fight is held only from a whisper. A service can instead
		-- choose to hold the request or let the fighting message go.
		local fighting = InCombatLockdown() and true or nil
		if fighting then
			local filter = ns.Courtesy and ns.Courtesy.FilterFight
			local filtered
			if type(filter) == "function" then
				filtered = filter(keys, channel)
			elseif channel == "WHISPER" then
				filtered = keys
			end
			if not filtered then
				ns.askScan.fight = ns.askScan.fight + 1
				return
			end
			keys = filtered
		end

		-- One standing request per person: asking again starts the minute again
		-- and asks for what the accepted message asks for.
		requests[#requests + 1] = {
			name = sender, short = short, guid = guid, full = full, keys = keys, at = now,
			expires = now + ASK_SECONDS, channel = channel,
			fight = fighting,
		}
		while #requests > ASK_KEEP do table.remove(requests, 1) end
		ns.askScan.noted = ns.askScan.noted + 1
	end

	-- What the person behind `unit`, filed as `full`, asked for, as the part
	-- of `candidates` (the queue's castable list) that answers it, or nil. A
	-- pin still means only that one spell. Nobody of your own class has asked;
	-- a class that cannot be read is not taken for yours. `askOnly` is the
	-- scan's neverAuto spells (ns.AskOnlyBuffs), offered to whoever names one:
	-- "buff pls" names every buff you have, not one Automatic leaves alone.
	-- The second return says whether they named a buff: a plain "buff pls"
	-- names none, and is answered with what suits them, as anybody is who did
	-- not ask (Queue.lua, visit).
	function ns.AskedFor(unit, full, now, candidates, askOnly)
		if #requests == 0 then return nil end
		local db = addon.db and addon.db.profile
		if not (db and db.sources.asked) then return nil end
		if plain(select(2, UnitClass(unit))) == ns.PlayerClass() then return nil end
		local guid = plain(UnitGUID(unit))
		if type(guid) ~= "string" then guid = nil end
		local short, first = ShortName(full), FirstName(full)
		for _, request in ipairs(requests) do
			if Live(request, now) and Made(request, guid, full, short, first) then
				local pinned = ns.PinnedBuff()
				local pool = {}
				for _, buff in ipairs(candidates) do
					if (request.keys == ASK.ANY or request.keys[buff.key])
						and (not pinned or pinned.key == buff.key)
						-- "Buff pls" is no ask for a buff that goes to one target at
						-- a time (Buffs.lua, oneTarget): the walk's rule holds it to
						-- the tank, and a request by name is what lets somebody else
						-- have it.
						and not (buff.oneTarget and request.keys == ASK.ANY) then
						pool[#pool + 1] = buff
					end
				end
				if askOnly and request.keys ~= ASK.ANY then
					for _, buff in ipairs(askOnly) do
						if request.keys[buff.key] then pool[#pool + 1] = buff end
					end
				end
				if #pool == 0 then return nil end
				request.full = full
				return pool, request.keys ~= ASK.ANY and not request.generic
			end
		end
		return nil
	end

	-- Whether any request stands at all, for the queue to know that a walk
	-- could still serve somebody when it has nothing to offer unasked.
	function ns.RequestStanding(now)
		for _, request in ipairs(requests) do
			if Live(request, now) then return true end
		end
		return false
	end

	-- Whether somebody still has a request standing that asks for this buff,
	-- for an asker Queue.lua remembers after the cursor has left them, who has
	-- no unit to match: by the name AskedFor wrote on it when a token matched
	-- it, or by name as ServeRequest closes one (asking again replaces the
	-- request, and the new one has not been matched yet). The pin and the
	-- switches are the queue's to check, against its castable list.
	function ns.StillAsked(full, buffKey, now)
		local db = addon.db and addon.db.profile
		if not (db and db.sources.asked) or type(full) ~= "string" then return false end
		local short = ShortName(full)
		for _, request in ipairs(requests) do
			if Live(request, now) and RequestName(request, full, short, FirstName(full))
				and (request.keys == ASK.ANY or request.keys[buffKey]) then
				return true, request.keys ~= ASK.ANY and not request.generic, request.at
			end
		end
		return false
	end

	-- What of `candidates` somebody no token reaches asked for by name, or nil: for a
	-- favour owed by a class whose buffs replace one another (Queue.lua).
	function ns.NamedUnseen(full, candidates, now)
		if #requests == 0 then return nil end
		local pool
		for _, buff in ipairs(candidates) do
			local standing, byName = ns.StillAsked(full, buff.key, now)
			if standing and byName then
				pool = pool or {}
				pool[#pool + 1] = buff
			end
		end
		return pool
	end

	-- When somebody asked for what a press is about to give them, for the press's
	-- own record (Prompt/Press.lua): the settle answers the request before anybody
	-- is told of it. Only while a module listens for the settle.
	function ns.AskedSince(full, buffKey)
		if not ns.ModulesListen("Favour.Settled") then return nil end
		local _, _, at = ns.StillAsked(full, buffKey, GetTime())
		return at
	end

	-- A buff landed on them. Called from the settle, beside the favour being
	-- settled, with the buff's key. A request is answered buff by buff: the one
	-- that landed comes off it, and it closes once nothing it asked for is
	-- left, so a favour returned, or the first of two buffs, leaves the rest
	-- standing. No key closes it whole. A refusal that arrives after it does
	-- not put anything back -- they can ask again.
	function ns.ServeRequest(name, buffKey)
		if type(name) ~= "string" then return end
		local short = ShortName(name)
		for i = #requests, 1, -1 do
			local request = requests[i]
			-- A request a token has matched answers to the name it wrote on it,
			-- and only that: another realm's Anna is a person of her own.
			if RequestName(request, name, short, FirstName(name)) then
				-- "buff pls" becomes the rest of what you can cast, each to be
				-- given once: whether they carry a buff often cannot be read,
				-- and then only this list stops the same one being offered
				-- again. ASK.ANY itself is shared by every such request, so it
				-- is replaced, never written.
				-- Not a buff for one target at a time (Buffs.lua, oneTarget):
				-- "buff pls" never asked for it (AskedFor), and named here it
				-- would be a request by name, which takes yours off the tank
				-- or off whoever wears it.
				local answers = request.keys == ASK.ANY or buffKey ~= nil and request.keys[buffKey] == true
				if buffKey and request.keys == ASK.ANY then
					-- The remaining keys record progress. None was asked for by name.
					request.generic = true
					request.keys = {}
					for _, buff in ipairs(ns.CastableBuffs()) do
						if not buff.oneTarget then request.keys[buff.key] = true end
					end
				end
				if buffKey then request.keys[buffKey] = nil end
				-- A class whose buffs replace one another has answered with the first: the
				-- others it may stand for would each take the last one off again. Not by one
				-- they did not ask for, pressed as the request came: that one still stands.
				local given = answers and buffKey and ns.EXCLUSIVE_BUFFS[ns.PlayerClass()]
					and ns.FindBuff(ns.PlayerClass(), buffKey)
				if given and not given.oneTarget then
					for _, buff in ipairs(ns.GetClassBuffs(ns.PlayerClass()) or {}) do
						if not buff.oneTarget then request.keys[buff.key] = nil end
					end
				end
				if not buffKey or next(request.keys) == nil then table.remove(requests, i) end
			end
		end
	end

	-- The two ends of a fight: requests standing at the start are held through
	-- it and get their minute from its end -- once, or chained pulls would keep
	-- one "int pls" standing for the whole dungeon.
	function ns.HoldRequestsForFight()
		local now = GetTime()
		for _, request in ipairs(requests) do
			if Live(request, now) and not request.held then request.fight = true end
		end
	end

	function ns.RequestsAfterFight()
		local now = GetTime()
		for _, request in ipairs(requests) do
			if request.fight then
				request.fight = nil
				request.held = true
				request.expires = now + ASK_SECONDS
			end
		end
		Sweep(now)
	end

	-- For /manners debug: one line per standing request, or the reason there
	-- are none.
	function ns.RequestLines()
		local db = addon.db and addon.db.profile
		local lines = {}
		if not (db and db.sources.asked) then
			lines[1] = L["not listening for requests -- %s is switched off."]:format("|cffffd100" .. L["People who ask me in chat"] .. "|r")
			-- A mage's target refreshment needs no chat channel.
			if ns.Courtesy and db and db.sources.courtesyTarget == true then
				ns.Guard("courtesy lines", ns.Courtesy.Lines, lines)
			end
			return lines
		end
		local now = GetTime()
		Sweep(now)
		local scan = ns.askScan
		lines[1] = L["requests: %d messages read, %d unreadable, %d yours, %d asked in a fight and let go, %d asked for a buff"]
			:format(scan.heard, scan.unreadable, scan.own, scan.fight, scan.noted)
		for _, request in ipairs(requests) do
			local what = {}
			if request.keys == ASK.ANY then
				what[1] = L["any buff"]
			else
				for _, buff in ipairs(ns.GetClassBuffs(ns.PlayerClass()) or {}) do
					if request.keys[buff.key] then what[#what + 1] = ns.BuffName(buff) end
				end
				if ns.Courtesy then ns.Courtesy.Describe(request.keys, what) end
			end
			local where = ASK.slash[request.channel] or tostring(request.channel)
			if request.fight then
				lines[#lines + 1] = L["asked in %s: |cffffffff%s|r for %s (held until the fight ends)"]
					:format(where, request.name, table.concat(what, ", "))
			else
				lines[#lines + 1] = L["asked in %s: |cffffffff%s|r for %s (%ds left)"]
					:format(where, request.name, table.concat(what, ", "),
						math.floor(request.expires - now))
			end
		end
		if #requests == 0 then lines[#lines + 1] = L["nobody has asked you for a buff recently."] end
		if ns.Courtesy then ns.Guard("courtesy lines", ns.Courtesy.Lines, lines) end
		return lines
	end
end

-- The channels a request can arrive in, each registered on this client by
-- addons known to work on it. Each hands over the text, the
-- sender and, twelfth, the sender's GUID. Your own whispers arrive as
-- WHISPER_INFORM, which is not listened to.
function addon:CHAT_MSG_SAY(_, text, sender, ...)
	ns.Guard("request", ns.NoteRequest, "SAY", text, sender, (select(10, ...)))
end
function addon:CHAT_MSG_YELL(_, text, sender, ...)
	ns.Guard("request", ns.NoteRequest, "YELL", text, sender, (select(10, ...)))
end
function addon:CHAT_MSG_PARTY(_, text, sender, ...)
	ns.Guard("request", ns.NoteRequest, "PARTY", text, sender, (select(10, ...)))
end
function addon:CHAT_MSG_PARTY_LEADER(_, text, sender, ...)
	ns.Guard("request", ns.NoteRequest, "PARTY_LEADER", text, sender, (select(10, ...)))
end
function addon:CHAT_MSG_RAID(_, text, sender, ...)
	ns.Guard("request", ns.NoteRequest, "RAID", text, sender, (select(10, ...)))
end
function addon:CHAT_MSG_RAID_LEADER(_, text, sender, ...)
	ns.Guard("request", ns.NoteRequest, "RAID_LEADER", text, sender, (select(10, ...)))
end
-- A group the game's group finder made talks here rather than in /party or
-- /raid, whichever the player typed.
function addon:CHAT_MSG_INSTANCE_CHAT(_, text, sender, ...)
	ns.Guard("request", ns.NoteRequest, "INSTANCE_CHAT", text, sender, (select(10, ...)))
end
function addon:CHAT_MSG_INSTANCE_CHAT_LEADER(_, text, sender, ...)
	ns.Guard("request", ns.NoteRequest, "INSTANCE_CHAT_LEADER", text, sender, (select(10, ...)))
end
function addon:CHAT_MSG_WHISPER(_, text, sender, ...)
	ns.Guard("request", ns.NoteRequest, "WHISPER", text, sender, (select(10, ...)))
end
