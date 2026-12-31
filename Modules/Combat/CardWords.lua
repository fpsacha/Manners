-- Manners -- the words of the fight cards: how big their letters are, where a word breaks,
-- and how much room it takes. The one place that measures them; Groups.lua asks, and lays
-- the cards, the outlines and the edges by what it is told.
--
-- THE RULES. A word is never cut, and never on an icon:
--   beside a card, or under one that stands alone, it takes the width it has
--   under the cards of a row two neighbours share what lies between their middles: a short
--   word gives its room to a long one. Where that is not enough, the words stand on two
--   lines; then a buff's name gives way to a shorter word (`short`); then the letters are
--   smaller, for the whole group, down to LEAST; then the cards stand further apart, where
--   nobody chose how far (`spread`); and then that group has no words, none of them
--   the letters are of one size in a group, and in every group with an icon as big
-- No font string is given a width: the client cuts nothing that has none. A word on two
-- lines is written with its line break, so the client chooses no place for it either.
--
-- An entry, one group of cards: { cards = { { says = { every word it may come to say },
-- short = the word in place of a name, size = its icon's }, ... }, apart = { [i] = from the
-- middle of card i to that of the next on its line, nil for the last } }; no `apart`: the
-- words are beside the cards. `spread`: how much further apart the cards may be put; the
-- answer's `extra` says how much they are to be. `high`, `least`, `font`: other letters than the cards' own
-- (the options page). Answered for each: a list, one a card, or false for no words:
--   high   the letters' size
--   said   { [word] = as it is written, with its line break }
--   wide   how wide the widest of them is, tall, how high
--   room   the widest anything else may be there, a person's name
--   key    all of it as one string, for whoever draws only what changed
-- Out of a fight only.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local LSM = LibStub("LibSharedMedia-3.0")
local Card = assert(ns.MomentCard, "MomentsCard.lua loads first")
local plain = ns.plain

local Words = {}
ns.CardWords = Words

-- The smallest letters, what is left between two words, and what the outline adds to one.
local LEAST, APART, OUTLINE = 11, 4, 2
Words.LEAST, Words.APART = LEAST, APART
local FREE = math.huge

-- The player's own font, or the client's where it will not load.
function Words.Font()
	local p = ns.db and ns.db.profile and ns.db.profile.prompt
	return p and LSM:Fetch("font", p.font) or STANDARD_TEXT_FONT
end
function Words.SetFont(text, path, high)
	if not text:SetFont(path, high, "OUTLINE") or not text:GetFont() then
		text:SetFont(STANDARD_TEXT_FONT, high, "OUTLINE")
	end
end

local ruler
-- [font] = { [size] = { [text] = width } }
local widths = {}
local function Wide(text, high, path)
	local sizes = widths[path] or {}
	widths[path] = sizes
	local known = sizes[high] or {}
	sizes[high] = known
	if known[text] then return known[text] end
	ruler = ruler or CreateFrame("Frame", nil, UIParent):CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	ruler:Hide()
	Words.SetFont(ruler, path, high)
	ruler:SetText(text)
	local measure = ruler.GetUnboundedStringWidth or ruler.GetStringWidth
	local w = measure and plain(measure(ruler))
	-- A font still being read answers nothing: a wide guess, and asked again.
	if type(w) ~= "number" or w ~= w or w <= 0 and text ~= "" then return #text * high * 0.6 end
	known[text] = w + OUTLINE
	return known[text]
end

-- On two lines, broken where the longer of them is shortest: at a space, or after a hyphen.
-- Answers it as it is written and how wide that is; nil for a word with no such place.
local function Broken(text, high, path)
	local best, wide
	for at, by in text:gmatch("()([ %-])") do
		local first, second = text:sub(1, by == "-" and at or at - 1), text:sub(at + 1)
		if first ~= "" and second ~= "" then
			local w = math.max(Wide(first, high, path), Wide(second, high, path))
			if not wide or w < wide then best, wide = first .. "\n" .. second, w end
		end
	end
	return best, wide
end

-- What a card writes at this size: on two lines where it can be (`two`), or its short word.
local function Way(card, two, short, high, path)
	local out = { said = {}, wide = 0, lines = 1, short = short }
	for _, text in ipairs(card.says) do
		local shown = short and card.short or text
		local wide = Wide(shown, high, path)
		local broken, w
		if two then broken, w = Broken(shown, high, path) end
		if broken and w < wide then shown, wide, out.lines = broken, w, 2 end
		out.said[text], out.wide = shown, math.max(out.wide, wide)
	end
	return out
end

-- Every word of the group at this size, its cards `extra` further apart than they are; nil
-- where two of them would touch. A row in which one word breaks breaks every word it can:
-- the same word is not one line under one card and two under the next.
local function At(entry, high, path, extra)
	local apart = entry.apart and {}
	for i, far in pairs(entry.apart or {}) do apart[i] = far + extra end
	local ways
	local function Touch(i) return apart[i] and (ways[i].wide + ways[i + 1].wide) / 2 + APART > apart[i] end
	local function All(two)
		ways = {}
		for i, card in ipairs(entry.cards) do ways[i] = Way(card, two, false, high, path) end
		for i = 1, apart and #ways or 0 do if Touch(i) then return false end end
		return true
	end
	if not All(false) and not All(true) then
		for i = 1, #ways do
			for k = i, i + 1 do
				local card = entry.cards[k]
				if Touch(i) and card and card.short and not ways[k].short then
					local way = Way(card, true, true, high, path)
					if way.wide < ways[k].wide then ways[k] = way end
				end
			end
			if Touch(i) then return nil end
		end
	end
	local out = {}
	for i, way in ipairs(ways) do
		local size, room = entry.cards[i].size, FREE
		if apart and apart[i] then room = 2 * (apart[i] - APART) - ways[i + 1].wide end
		if apart and i > 1 and apart[i - 1] then room = math.min(room, 2 * (apart[i - 1] - APART) - ways[i - 1].wide) end
		local said = {}
		for _, text in ipairs(entry.cards[i].says) do said[#said + 1] = way.said[text] end
		out[i] = { high = high, said = way.said, wide = way.wide, room = room,
			-- One line has the height an icon of this size gives it, however small its letters.
			tall = math.max(way.lines * high, size and Card.WordHeight(size) or 0),
			key = table.concat({ path, high, room, table.concat(said, "|") }, ":") }
	end
	return out
end

local function Fit(entry, from)
	for high = from, entry.least or LEAST, -1 do
		local out = At(entry, high, entry.font or Words.Font(), 0)
		if out then return out, high end
	end
	local least = entry.least or LEAST
	for extra = 2, entry.spread or 0, 2 do
		local out = At(entry, least, entry.font or Words.Font(), extra)
		if out then
			out.extra = extra
			return out, least
		end
	end
	return false, 0
end

-- The words of these groups, all of which are on the screen together.
function Words.Solve(entries)
	local fits, highs = {}, {}
	for i, entry in ipairs(entries) do
		local high = entry.high or FREE
		if not entry.high then
			for _, card in ipairs(entry.cards) do high = math.min(high, Card.WordHeight(card.size)) end
		end
		fits[i], highs[i] = Fit(entry, math.max(entry.least or LEAST, high))
	end
	-- Icons of one size have letters of one size, whichever group they are in.
	local again
	repeat
		local lowest = {}
		again = false
		for i, entry in ipairs(entries) do
			for _, card in ipairs(fits[i] and entry.cards or {}) do
				if card.size then lowest[card.size] = math.min(lowest[card.size] or highs[i], highs[i]) end
			end
		end
		for i, entry in ipairs(entries) do
			local low = highs[i]
			for _, card in ipairs(fits[i] and entry.cards or {}) do low = math.min(low, lowest[card.size] or low) end
			if low < highs[i] then
				fits[i], highs[i] = Fit(entry, low)
				again = true
			end
		end
	until not again
	return fits
end

-- One card by itself, for an icon of `size`.
function Words.Alone(says, size) return Words.Solve({ { cards = { { says = says, size = size } } } })[1][1] end

-- How wide a string is as it stands, for one nobody could measure ahead (a name). Allowed in
-- a fight: it only asks. nil where the client will not say.
function Words.Now(text)
	local measure = text.GetUnboundedStringWidth or text.GetStringWidth
	local w = measure and plain(measure(text))
	return type(w) == "number" and w == w and w + OUTLINE or nil
end

-- A font string made a card's word: on its side of the picture (`owner`), `dx` along from its
-- middle, in letters of this size. Never a width.
function Words.Dress(word, owner, side, text)
	Card.HangWord(word, owner, side, text.dx)
	Words.SetFont(word, Words.Font(), text.high)
end

-- What a word covers of a card whose middle is x, y: left, right, bottom, top.
function Words.Box(x, y, cell, side, wide, tall, dx)
	local out = cell / 2 + Card.WORD_GAP
	if side == "left" then return { x - out - wide, x - out, y - tall / 2, y + tall / 2 } end
	if side == "right" then return { x + out, x + out + wide, y - tall / 2, y + tall / 2 } end
	x = x + (dx or 0)
	if side == "over" then return { x - wide / 2, x + wide / 2, y + out, y + out + tall } end
	return { x - wide / 2, x + wide / 2, y - out - tall, y - out }
end
