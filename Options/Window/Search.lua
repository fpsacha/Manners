-- Manners -- options window: what the search box finds, and in what order.
--
-- The window builds the entries when a query runs (every control shown right
-- now, with its name, tooltip and choices asked then) and draws the results;
-- this is only the matching, so it can be tested without a frame in sight.
--
--   entries = { { label = s, choices = { s, ... }, desc = s, section = s, page = s, aliases = s, ref = any }, ... }
--   Search.Find(query, entries, limit) -> the matching entries, best first

local _, ns = ...

local Search = {}
ns.WindowSearch = Search

local find, gsub, lower, char = string.find, string.gsub, string.lower, string.char

-- The UI's escapes, which are drawn, not read: colour (|cAARRGGBB, or a named
-- colour |cn...:), its end |r, textures |T...|t and atlases |A...|a. A link's
-- text stays; a line break is a space, so two lines never run into one word.
-- Byte ranges spelt out rather than %x or %s: those follow the C library's
-- locale, and under a Western one %s takes 0xA0, the second byte of "à".
local HEX = "[0-9A-Fa-f]"
local ESCAPES = {
	{ "|c" .. HEX:rep(8), "" },
	{ "|cn[^:|]*:", "" },
	{ "|r", "" },
	{ "|T.-|t", "" },
	{ "|A.-|a", "" },
	{ "|H.-|h(.-)|h", "%1" },
	{ "|n", " " },
	{ "[ \t\r\n]+", " " },
}

-- Case is folded by hand, for the same reason: string.lower under a Western
-- locale turns the first byte of "Ä" into another letter. So ASCII capitals
-- go through string.lower one run at a time, and then the two-byte capitals:
-- Latin-1's À to Þ (0xC3 0x80-0x9E, but not 0x97, the multiplication sign)
-- are their small letters plus 0x20, and Œ and Ÿ sit apart. That is every
-- capital German, French, Spanish, Italian and Portuguese write; Korean and
-- Chinese have no case. Russian is folded too, though Manners has no Russian
-- text: a ruRU client's spell names, which the choices and labels hold, are
-- Cyrillic and start with a capital. А to П (0xD0 0x90-0x9F) are their small
-- letters plus 0x20; Р to Я (0xD0 0xA0-0xAF) move on to 0xD1 0x80-0x8F; Ё
-- sits apart.
local function SmallLatin1(byte)
	return "\195" .. char(byte:byte() + 32)
end
local function SmallCyrillic(byte)
	byte = byte:byte()
	if byte == 129 then return "\209\145" end
	if byte < 160 then return "\208" .. char(byte + 32) end
	return "\209" .. char(byte - 32)
end
local TWO_BYTE = { ["\197\146"] = "\197\147", ["\197\184"] = "\195\191" }

local function Fold(text)
	text = gsub(text, "[A-Z]+", lower)
	text = gsub(text, "\195([\128-\150\152-\158])", SmallLatin1)
	text = gsub(text, "\208([\129\144-\175])", SmallCyrillic)
	return (gsub(text, "\197[\146\184]", TWO_BYTE))
end

-- What each text folded to, while the box is in use: every pause in typing
-- compares every label, choice and tooltip again, and the folding was half of
-- what that cost. Let go of with the search and with the window (Forget).
local folded = {}

-- The text as the box compares it: no escapes, one space between words, no
-- case. Anything that is not a plain string (a secret, a number) is "".
function Search.Normalise(text)
	local raw = ns.plain(text)
	if type(raw) ~= "string" then return "" end
	local known = folded[raw]
	if known then return known end
	text = raw
	for i = 1, #ESCAPES do
		text = gsub(text, ESCAPES[i][1], ESCAPES[i][2])
	end
	text = Fold((gsub(gsub(text, "^ ", ""), " $", "")))
	folded[raw] = text
	return text
end

function Search.Forget() folded = {} end

local function Has(text, query)
	return find(Search.Normalise(text), query, 1, true) ~= nil
end

-- A byte a word cannot go on through: an ASCII space or punctuation. A UTF-8
-- letter's bytes are all 0x80 and up, so "é" never starts a word in the
-- middle of one.
local BOUNDARY = "[ !\"#$%%&'()*+,%-./:;<=>?@%[\\%]^_`{|}~]"

-- The marks a word starts after that are not ASCII, by their UTF-8 bytes: the
-- quotes the translations open with (German „ ‚ and “ ‘ ’, French « ‹ and
-- » › the other way round), Spanish ¿ ¡, the dashes, the ellipsis and a
-- no-break space. A lead byte is never a letter's continuation byte, so the
-- two or three bytes before the match are the whole mark.
local MARKS = {
	["\194\160"] = true, ["\194\161"] = true, ["\194\171"] = true, ["\194\187"] = true, ["\194\191"] = true,
	["\226\128\147"] = true, ["\226\128\148"] = true, ["\226\128\152"] = true, ["\226\128\153"] = true,
	["\226\128\154"] = true, ["\226\128\156"] = true, ["\226\128\157"] = true, ["\226\128\158"] = true,
	["\226\128\166"] = true, ["\226\128\185"] = true, ["\226\128\186"] = true,
}

local function AfterBoundary(text, at)
	if at == 1 or find(text:sub(at - 1, at - 1), BOUNDARY) then return true end
	return MARKS[text:sub(at - 2, at - 1)] == true or MARKS[text:sub(at - 3, at - 1)] == true
end

-- Whether the query starts a word of the text: a tooltip's sentence says
-- "says" and "stays", which a search for "say" is not after. A query holding
-- a byte from 0xE0 up (Chinese, Korean, written without spaces) matches
-- anywhere, as a label does.
local function AtWordStart(text, query)
	text = Search.Normalise(text)
	if find(query, "[\224-\255]") then return find(text, query, 1, true) ~= nil end
	local from = 1
	while true do
		local at = find(text, query, from, true)
		if not at then return false end
		if AfterBoundary(text, at) then return true end
		from = at + 1
	end
end
Search.AtWordStart = AtWordStart

-- How well an entry matches, 0 best: its label at the start of a word, then
-- anywhere in the label, a choice's label or one of its keywords (other words
-- people use for it, the layout's `keywords`) at the start of a word, its
-- tooltip at the start of a word, then the section or page. nil when nothing
-- does.
local function Rank(entry, query)
	if type(entry) ~= "table" then return nil end
	if AtWordStart(entry.label, query) then return 0 end
	if Has(entry.label, query) then return 1 end
	if type(entry.choices) == "table" then
		for _, choice in pairs(entry.choices) do
			if Has(choice, query) then return 1 end
		end
	end
	if entry.keywords and AtWordStart(entry.keywords, query) then return 1 end
	if AtWordStart(entry.desc, query) then return 2 end
	if Has(entry.section, query) or Has(entry.page, query) or Has(entry.aliases, query) then return 3 end
	return nil
end

-- The US spellings the addon's English uses the UK way. A query is ranked as
-- typed and folded, the better rank wins: Spanish and Portuguese write
-- "color" and "favor" for real. Not armor: the game spells its spells Armor.
local SPELLING = { color = "colour", gray = "grey", favor = "favour", center = "centre", behavior = "behaviour" }

local function Folded(query)
	return (gsub(query, "%S+", function(word) return SPELLING[word] end))
end

-- Words a phrase can lose ("how do I turn off ..."): one whole string a
-- translator gets, split on spaces, built when first asked.
local FILLER
local function Filler()
	if not FILLER then
		FILLER = {}
		local text = Search.Normalise(ns.L["how do i to turn off on stop disable enable the a an my me of in for is can"])
		for word in text:gmatch("%S+") do FILLER[word] = true end
	end
	return FILLER
end

local function Best(entry, query, folded)
	local rank = Rank(entry, query)
	if folded ~= query then
		local other = Rank(entry, folded)
		if other and (not rank or other < rank) then rank = other end
	end
	return rank
end

-- A phrase with its filler words dropped: every word left must rank, the
-- entry's rank its worst word's.
local function PhraseRank(entry, words)
	local worst
	for _, word in ipairs(words) do
		local rank = Best(entry, word, Folded(word))
		if not rank then return nil end
		if not worst or rank > worst then worst = rank end
	end
	return worst
end

local function Collect(entries, rankOf, limit)
	-- Within a rank, what the view in use leaves out (`far`) comes after what it shows.
	local ranks, found = { {}, {}, {}, {}, {}, {}, {}, {} }, {}
	for _, entry in ipairs(entries) do
		local rank = rankOf(entry)
		if rank then
			local list = ranks[rank * 2 + (entry.far and 2 or 1)]
			list[#list + 1] = entry
		end
	end
	for _, list in ipairs(ranks) do
		for _, entry in ipairs(list) do
			if #found >= limit then return found end
			found[#found + 1] = entry
		end
	end
	return found
end

-- At most `limit` entries (8 when not given), best rank first and, within a
-- rank, in the order they were given: page order, so the list reads as the
-- window does. A plain substring match, so "whisp" finds Where to say it.
-- When the whole query finds nothing and holds a space, it is tried again
-- without its filler words.
function Search.Find(query, entries, limit)
	query = Search.Normalise(query)
	limit = tonumber(limit) or 8
	if query == "" or type(entries) ~= "table" or limit < 1 then return {} end
	local folded = Folded(query)
	local found = Collect(entries, function(entry) return Best(entry, query, folded) end, limit)
	if #found > 0 or not find(query, " ", 1, true) then return found end
	local words, filler = {}, Filler()
	for word in query:gmatch("%S+") do
		if not filler[word] then words[#words + 1] = word end
	end
	if #words == 0 then return found end
	return Collect(entries, function(entry) return PhraseRank(entry, words) end, limit)
end
