-- Manners -- where the fight cards stand: in groups, anywhere the player wants them.
--
-- moments.groups is the list, the first of them "the row", which is all a new player has:
--   x, y     the middle of the group's cards (their words not counted), from the middle of
--            the screen. Never from the buff prompt: moving the prompt moves no card
--   place    in place of x and y, one of the usual places: "under", "over", "left" or
--            "right" of your character. Gone once the group is moved
--   size     an icon's size, 32 to 112; none: 56, and 48 from seven cards on
--   sizes    { [key] = size }: the cards of the group sized by hand, which take their size
--            along wherever they go
--   gap      between two cards' edges; none: 8
--   perLine  how many stand on one line; none: six, and from seven two lines or more
--   upright  the lines stand: columns
--   own      { x, y, upright }: where the player had it before a usual place was chosen for it
--   keys     the cards, the first one first: the keys of actions (MomentsData.lua) and of
--            the cards that are none (Layout.lua: "@cure"). A key this character does not
--            know now keeps its position
-- What is the same for all of them is in moments.row: `frame` ("plain" or an icon frame of
-- MomentsCard.lua), `words` (one short word by each card), `ordered` (the player has put the
-- cards in an order: until then the row keeps the most urgent first), `version`, `was`
-- (both Carry.lua) and `news`.
--
-- THE PLAYER'S PLACE IS THE PLAYER'S. What was put somewhere by hand stays to the point,
-- over another card or a bar, partly past the edge, at login and at a pull; only what is
-- wholly off the screen is drawn at the nearest place on it (and what is kept stays kept).
-- Places Manners picks itself (the usual ones, a new card's) keep clear of the buff prompt
-- and of the other groups, whole on the screen, smaller only where it has no room.
--
-- WHERE TWO CARDS OVERLAP the client never changes which is on top in a fight, and the
-- one on top takes the click there, dark or lit. So each has a band of levels of its own,
-- the most urgent highest and break free over them all.
--
-- Out of a fight only, all of it: settled at a refresh and once more at the pull, before
-- the lockdown, and nothing moves until the fight is over. Every change here is one
-- function; undo is a copy of the groups (Copy), kept by the move tools.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local Moments = assert(ns.Moments, "Moments.lua loads first")
local Card = assert(ns.MomentCard, "MomentsCard.lua loads first")
local Words = assert(ns.CardWords, "CardWords.lua loads first")
local Layout = assert(ns.CombatLayout, "Layout.lua loads first")
local PromptMove = assert(ns.PromptMove, "the core's move tools load first")
local L = ns.L
local InCombatLockdown = _G.InCombatLockdown

local Groups = {}
Moments.Groups = Groups

local SIZE_MIN, SIZE_MAX, USUAL, MANY = 32, 112, 56, 48
local GAP, GAP_MAX = 8, 40
Groups.SIZE_MIN, Groups.SIZE_MAX, Groups.USUAL, Groups.GAP, Groups.GAP_MAX = SIZE_MIN, SIZE_MAX, USUAL, GAP, GAP_MAX
-- How many stand on one line before there are two, and the most a line holds by itself.
local ONE_LINE, LINE_MAX, PER_LINE_MAX = 6, 8, 64
Groups.ONE_LINE = ONE_LINE
-- Round what a usual place keeps clear of, and from the edge of the screen.
local CLEAR, MARGIN = 4, 4
-- The smallest a group at a usual place is drawn, on a screen with no room for its size.
local LEAST = 24
-- Under you: this far up from the foot of the screen, just below the buff prompt's usual
-- place (300 up, Core.lua). The others are shares of the screen.
local UNDER, OVER, ASIDE = 284, 0.18, 0.22
local USUAL_PLACES = { "under", "over", "left", "right" }
local PLACES = { under = true, over = true, left = true, right = true }
Groups.PLACES = PLACES
-- A card's own levels: its button, what is drawn over it, its cover (Moments.lua, Create).
local BAND = 20

-- Where everything stands now: [i] for each group with a card on (Place says what is in
-- it), and by key { x, y, size, cell, group }.
Groups.placed, Groups.at = {}, {}
-- The cards on now, by key: { key, rank, slot or card, button }.
local on = {}
local frames = {}
local watch

local function Round(v) return math.floor(v + 0.5) end
-- Places are kept to a tenth of a point.
local function Tenth(v) return math.floor(v * 10 + 0.5) / 10 end
local function Number(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function Clamp(size) return math.max(SIZE_MIN, math.min(SIZE_MAX, Round(size))) end
-- The gap its words had asked for at a usual place goes with a group that leaves it.
local function KeepGap(g, p) if not g.gap and p.gap ~= GAP then g.gap = p.gap end end
-- A group at a usual place made the player's own, where it stands (`p`).
local function Own(g, p)
	if not (g and g.place and p) then return end
	g.place, g.x, g.y, g.upright, g.own = nil, p.x, p.y, p.upright or nil, nil
	if p.size ~= Groups.UsualFor(p.n) then g.size = p.size end
	KeepGap(g, p)
end
-- A card's own size is drawn in whole points and kept finer: a group made bigger and smaller
-- again step by step leaves its share as it was.
local function Fine(size) return math.max(SIZE_MIN, math.min(SIZE_MAX, math.floor(size * 100 + 0.5) / 100)) end
local function Kept()
	local db = ns.db and ns.db.profile
	return db and type(db.moments) == "table" and db.moments or nil
end

---------------------------------------------------------------------------
-- the settings
---------------------------------------------------------------------------

local function RepairGroup(g, seen)
	local keys = {}
	for _, key in ipairs(type(g.keys) == "table" and g.keys or {}) do
		if type(key) == "string" and not seen[key] then
			seen[key] = true
			keys[#keys + 1] = key
		end
	end
	g.keys = keys
	if not PLACES[g.place] then g.place = nil end
	if g.place or not (Number(g.x) and Number(g.y)) then g.x, g.y = nil, nil end
	if g.upright ~= true then g.upright = nil end
	local own = g.own
	g.own = g.place and type(own) == "table" and Number(own.x) and Number(own.y)
		and { x = own.x, y = own.y, upright = own.upright == true or nil } or nil
	g.size = Number(g.size) and Clamp(g.size) or nil
	g.gap = Number(g.gap) and math.max(0, math.min(400, Tenth(g.gap))) or nil
	g.perLine = Number(g.perLine) and math.max(1, math.min(PER_LINE_MAX, Round(g.perLine))) or nil
	local sizes, here = {}, {}
	for _, key in ipairs(keys) do here[key] = true end
	for key, size in pairs(type(g.sizes) == "table" and g.sizes or {}) do
		if here[key] and Number(size) then sizes[key] = Fine(size) end
	end
	g.sizes = next(sizes) and sizes or nil
end

-- The cards' settings, every value one the rest of this file can use. A profile still to be
-- carried over (Carry.lua) has no groups yet. Answers moments.row.
function Groups.Repair(moments)
	local row = type(moments.row) == "table" and moments.row or {}
	moments.row = row
	if row.frame ~= "plain" and not Card.IsFrame(row.frame) then row.frame = "plain" end
	if type(row.words) ~= "boolean" then row.words = true end
	if type(row.ordered) ~= "boolean" then row.ordered = false end
	if row.version ~= 0 and row.version ~= 1 and row.version ~= 2 then row.version = nil end
	local was = row.was
	if type(was) ~= "table" or type(was.done) ~= "table" or not (Number(was[1]) and Number(was[2]) and Number(was[3]) and Number(was[4])) then
		row.was = nil
	end
	if type(moments.groups) ~= "table" then
		moments.groups = nil
		if row.version == 2 then moments.groups = { { place = "under", keys = {} } } end
		return row
	end
	local out, seen, taken = {}, {}, {}
	for _, g in ipairs(moments.groups) do
		if type(g) == "table" then
			RepairGroup(g, seen)
			if #g.keys > 0 then out[#out + 1] = g end
		end
	end
	if #out == 0 then
		local g = type(moments.groups[1]) == "table" and moments.groups[1] or { place = "under", keys = {} }
		out[1] = g
	end
	for _, g in ipairs(out) do if g.place then taken[g.place] = true end end
	-- One with no place at all has the first usual one nobody has.
	for _, g in ipairs(out) do
		if not g.place and not g.x then
			for _, place in ipairs(USUAL_PLACES) do
				if not g.place and not taken[place] then g.place, taken[place] = place, true end
			end
			g.place = g.place or "under"
		end
	end
	moments.groups = out
	return row
end

-- moments.row: what all the cards share. nil with no profile.
function Groups.Look()
	local moments = Kept()
	if not moments then return nil end
	if type(moments.row) ~= "table" then return Groups.Repair(moments) end
	return moments.row
end

-- The groups; none before an older profile was carried over.
function Groups.List()
	local moments = Kept()
	return moments and type(moments.groups) == "table" and moments.groups or {}
end

-- The groups as they are, for a change to be tried on.
function Groups.Copy(list)
	local out = {}
	for i, g in ipairs(list or Groups.List()) do
		local copy = {}
		for name, value in pairs(g) do
			if type(value) == "table" then
				local inner = {}
				for k, v in pairs(value) do inner[k] = v end
				value = inner
			end
			copy[name] = value
		end
		out[i] = copy
	end
	return out
end

local function Change(change)
	local moments = Kept()
	if InCombatLockdown() or not moments or type(moments.groups) ~= "table" then return false end
	if change(moments.groups, moments) == false then return false end
	Groups.Repair(moments)
	Moments.Place()
	return true
end

-- All that a change of theirs may touch, for a step of undo: the groups, and what moments.row
-- keeps of them. Restore puts it there again.
function Groups.Keep()
	local look = Groups.Look() or {}
	return { groups = Groups.Copy(), was = look.was, ordered = look.ordered }
end
function Groups.Restore(kept)
	return Change(function(_, moments)
		moments.groups = Groups.Copy(kept.groups)
		moments.row.was, moments.row.ordered = kept.was, kept.ordered
	end)
end

-- Which group a card is in, and its position in the list: nil for one in none yet.
function Groups.Of(key, list)
	for i, g in ipairs(list or Groups.List()) do
		for k, each in ipairs(g.keys) do
			if each == key then return i, k end
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- the shape: how many lines, and each card's spot on them
---------------------------------------------------------------------------

-- How many of n cards each line holds, as equal as can be, the longer lines first.
function Groups.Lines(n, perLine)
	if not perLine and n <= ONE_LINE then return { n } end
	local lines = math.max(1, math.ceil(n / (perLine or LINE_MAX)))
	if not perLine then lines = math.max(2, lines) end
	local out = {}
	for i = 1, lines do out[i] = math.floor(n / lines) + (i <= n % lines and 1 or 0) end
	return out
end

-- An icon's size in a group of n cards where the player chose none.
function Groups.UsualFor(n) return n > ONE_LINE and MANY or USUAL end

-- From the middle of each card to that of the next on its line, nil for the last of one.
function Groups.Apart(sizes, gap, perLine)
	local out, at = {}, 0
	for _, count in ipairs(Groups.Lines(#sizes, perLine)) do
		for k = at + 1, at + count - 1 do out[k] = (Card.Cell(sizes[k]) + Card.Cell(sizes[k + 1])) / 2 + (gap or GAP) end
		at = at + count
	end
	return out
end

-- How far what is drawn reaches from the middle, each card's word with it: left, right, top,
-- bottom, of these cards (all of them by default).
local function Reach(out, spots)
	local l, r, t, b = -math.huge, -math.huge, -math.huge, -math.huge
	local function Take(x1, x2, y1, y2) l, r, b, t = math.max(l, -x1), math.max(r, x2), math.max(b, -y1), math.max(t, y2) end
	for _, spot in ipairs(spots or out.spots) do
		local half, text = spot.cell / 2, spot.text
		Take(spot[1] - half, spot[1] + half, spot[2] - half, spot[2] + half)
		if text then Take(unpack(Words.Box(spot[1], spot[2], spot.cell, out.side, text.wide, text.tall, text.dx))) end
	end
	out.l, out.r, out.t, out.b = l, r, t, b
	return out
end

-- The cards of these sizes, `opt`: gap, perLine, `text` (their words as CardWords.lua says
-- them, one a card; none: no words), side (where those are: "left" or "right" of cards that
-- stand, "under" or "over" ones that lie). Answers a table: spots, one a card, { x, y, size,
-- cell, text } from the middle of all the cards; w and h, how far the cards reach; side; and
-- l, r, t, b, how far what is drawn reaches from that middle, the words with it.
function Groups.Shape(sizes, opt)
	local gap, text, side = opt.gap or GAP, opt.text, opt.side or "under"
	local stands = side == "left" or side == "right"
	local lines = Groups.Lines(#sizes, opt.perLine)
	-- Along a line, and from one to the next.
	local spots, at, next_, longest = {}, 0, 0, 0
	local low, first = 0, 0
	for i, count in ipairs(lines) do
		local length, wide, reach = -gap, 0, 0
		for k = at + 1, at + count do
			local cell = Card.Cell(sizes[k])
			length, wide = length + cell + gap, math.max(wide, cell)
			reach = math.max(reach, cell / 2 + (text and Card.WORD_GAP + (stands and text[k].wide or text[k].tall) or 0))
		end
		-- The words are on the far side of a line, but at your left, and over it, on the near one.
		local before, after = wide / 2, reach
		if side == "left" or side == "over" then before, after = reach, wide / 2 end
		local middle = i == 1 and 0 or next_ + gap + before
		next_ = middle + after
		if i == 1 then first = -wide / 2 end
		low = middle + wide / 2
		longest = math.max(longest, length)
		local along = -length / 2
		for k = at + 1, at + count do
			local cell = Card.Cell(sizes[k])
			spots[k] = { along + cell / 2, middle, size = sizes[k], cell = cell, text = text and text[k] or nil }
			along = along + cell + gap
		end
		at = at + count
	end
	local mid = (first + low) / 2
	for _, spot in ipairs(spots) do
		if stands then
			spot[1], spot[2] = spot[2] - mid, -spot[1]
		else
			spot[2] = mid - spot[2]
		end
	end
	local out = { spots = spots, lines = #lines, side = side, worded = text ~= nil, gap = gap }
	out.w, out.h = longest, low - first
	if stands then out.w, out.h = out.h, out.w end
	return Reach(out)
end

-- The cards of a group that are on, in its order.
local function Shown(g)
	local out = {}
	for _, key in ipairs(g.keys) do
		if on[key] then out[#out + 1] = key end
	end
	return out
end

-- Those of them this character has on, whether or not they are on the screen now: Fight cards
-- on may be off, and at a login the cure is made before the actions are.
local function Picked(g)
	local moments, out = Kept(), {}
	for _, key in ipairs(g.keys) do
		if on[key] or moments[key] == true and Moments.Has(key) then out[#out + 1] = key end
	end
	return out
end

-- An icon's size in the group: the player's, else the usual one.
local function SizeOf(g, n) return g.size or Groups.UsualFor(n or #Shown(g)) end

local function Stands(g)
	return g.place == "left" or g.place == "right" or not g.place and g.upright == true
end

-- The side a group has its words on: the outer one of cards that stand, under those that
-- lie. The other one for a group in `turned`, whose words the screen's edge or another
-- group's card would cover there (Arrange).
local OPPOSITE = { left = "right", right = "left", under = "over", over = "under" }
local turned = setmetatable({}, { __mode = "k" })
local function Side(g)
	local side = "under"
	if g.place == "left" or g.place == "right" then side = g.place
	elseif Stands(g) then side = (g.x or 0) < 0 and "left" or "right" end
	return turned[g] and OPPOSITE[side] or side
end

-- Groups at a usual place drawn smaller than the size they have, for want of room (Arrange).
local drawn = setmetatable({}, { __mode = "k" })

-- Each card's size, for icons of `size` in the group (its own by default): one with a size of
-- its own keeps its share of it. `only`: { [key] = size }, one tried at another size.
local function SizesOf(g, keys, size, only)
	local own, out = SizeOf(g, #keys), {}
	size = size or drawn[g] or own
	for i, key in ipairs(keys) do
		local mine = g.sizes and g.sizes[key]
		out[i] = only and only[key] or mine and math.max(math.min(size, SIZE_MIN), math.min(SIZE_MAX, Round(mine * size / own))) or size
	end
	return out
end

-- What a card may say, and what in place of a name.
local function Says(key)
	local item, card = on[key], Layout.Card(key)
	if item and item.slot then return Card.Says(item.slot) end
	if card then return card.words() end
	return { (select(3, Moments.FaceOf(key))) }
end
local function Entry(g, keys, sizes)
	local cards = {}
	for i, key in ipairs(keys) do
		local says, short = Says(key)
		cards[i] = { says = says, short = short, size = sizes[i] }
	end
	-- At a usual place, with no gap of the player's, the cards may make room for their words.
	return { cards = cards, apart = not Stands(g) and Groups.Apart(sizes, g.gap, g.perLine) or nil,
		spread = g.place and not g.gap and GAP_MAX - GAP or nil }
end

-- The groups that are looked at together, where those are not the ones kept: a change tried.
local looked
local function Looking(list, fn)
	looked = list
	local a, b = fn()
	looked = nil
	return a, b
end

-- The words of a group's cards at these sizes, beside every other group as it is; nil for
-- none.
local function TextOf(g, keys, sizes)
	if not Groups.Look().words or #keys == 0 then return nil end
	local entries = { Entry(g, keys, sizes) }
	for _, other in ipairs(looked or Groups.List()) do
		local there = other ~= g and Shown(other) or {}
		if #there > 0 then entries[#entries + 1] = Entry(other, there, SizesOf(other, there)) end
	end
	return Words.Solve(entries)[1] or nil
end

-- The shape of the group's cards that are on, for icons of `size` (its own by default).
local function ShapeOf(g, keys, size, only)
	local sizes = SizesOf(g, keys, size, only)
	local text = TextOf(g, keys, sizes)
	return Groups.Shape(sizes, { gap = (g.gap or GAP) + (text and text.extra or 0), perLine = g.perLine, side = Side(g), text = text })
end

---------------------------------------------------------------------------
-- the place
---------------------------------------------------------------------------

function Groups.Screen()
	local w, h = UIParent:GetWidth(), UIParent:GetHeight()
	if not (Number(w) and Number(h)) or w <= 0 or h <= 0 then return 1365, 768 end
	return w, h
end

-- What a shape drawn with its middle at x, y covers: left, right, bottom, top.
local function Box(x, y, s) return { x - s.l, x + s.r, y - s.b, y + s.t } end
Groups.Box = Box

-- What a w x h box centred at x, y sits on: its name, or nil. `around`: { x, y, half
-- width, half height, name }.
local function On(x, y, w, h, around)
	for _, b in ipairs(around) do
		if math.abs(x - b[1]) < w / 2 + b[3] and math.abs(y - b[2]) < h / 2 + b[4] then return b[5] end
	end
	return nil
end

-- Where a w x h box Manners wants at x, y goes: whole on the screen and clear of what is
-- round it, as near as can be; what it was put clear of; and whether it is clear.
function Groups.Settle(x, y, w, h, around)
	local sw, sh = Groups.Screen()
	local mx, my = math.max(0, (sw - w) / 2 - MARGIN), math.max(0, (sh - h) / 2 - MARGIN)
	local function In(cx, cy) return math.max(-mx, math.min(mx, cx)), math.max(-my, math.min(my, cy)) end
	x, y = In(x, y)
	local fits = w <= sw and h <= sh
	local onto = On(x, y, w, h, around)
	if not onto then return x, y, nil, fits end
	-- Beside each thing round it, and in each corner two of them make.
	local xs, ys = { x }, { y }
	for _, b in ipairs(around) do
		local dx, dy = b[3] + w / 2 + CLEAR, b[4] + h / 2 + CLEAR
		xs[#xs + 1], xs[#xs + 2] = b[1] - dx, b[1] + dx
		ys[#ys + 1], ys[#ys + 2] = b[2] - dy, b[2] + dy
	end
	local bx, by, best
	for _, wx in ipairs(xs) do
		for _, wy in ipairs(ys) do
			local cx, cy = In(wx, wy)
			local d = (cx - x) * (cx - x) + (cy - y) * (cy - y)
			if (not best or d < best) and not On(cx, cy, w, h, around) then bx, by, best = cx, cy, d end
		end
	end
	if best then return bx, by, onto, fits end
	return x, y, onto, false
end

-- A usual place, for a box this big.
local function Home(place, w, h)
	local sw, sh = Groups.Screen()
	if place == "over" then return 0, sh * OVER + h / 2 end
	if place == "left" then return -sw * ASIDE - w / 2, 0 end
	if place == "right" then return sw * ASIDE + w / 2, 0 end
	return 0, UNDER - sh / 2 - h / 2
end

-- A group wholly off the screen (another monitor, another UI scale), at the nearest place
-- whole on it. One that is partly off stays: it was put there.
local function InReach(x, y, s)
	local sw, sh = Groups.Screen()
	local b = Box(x, y, { l = s.w / 2, r = s.w / 2, t = s.h / 2, b = s.h / 2 })
	if b[1] < sw / 2 and b[2] > -sw / 2 and b[3] < sh / 2 and b[4] > -sh / 2 then return x, y end
	local all = Box(0, 0, s)
	return math.max(-sw / 2 - all[1], math.min(sw / 2 - all[2], x)), math.max(-sh / 2 - all[3], math.min(sh / 2 - all[4], y))
end

-- The frame a group's cards hang on. The one frame that is moved.
function Groups.Frame(i)
	i = i or 1
	if frames[i] then return frames[i] end
	local frame = CreateFrame("Frame", "MannersCards" .. i, UIParent)
	frame:SetMovable(true)
	frame:SetFrameStrata("TOOLTIP")
	frame:EnableMouse(false)
	frame:SetSize(1, 1)
	frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
	frame.group = i
	frames[i] = frame
	return frame
end

-- The group whose first card is urgent stands in the row the same way on every login: a
-- card new to the groups joins by how urgent it is, those with one reason together.
function Groups.ByReason(slots)
	local first = {}
	table.sort(slots, function(a, b)
		local pa, pb = Moments.Priority(a), Moments.Priority(b)
		if pa ~= pb then return pa < pb end
		return a.row.slot < b.row.slot
	end)
	local place, word = {}, {}
	for i, slot in ipairs(slots) do
		word[slot] = Card.WordOf(slot.row)
		first[word[slot]] = first[word[slot]] or i
		place[slot] = i
	end
	table.sort(slots, function(a, b)
		local fa, fb = first[word[a]], first[word[b]]
		if fa ~= fb then return fa < fb end
		return place[a] < place[b]
	end)
	return slots
end

-- Where a card of a moved group is: from its place kept and its shape. `which` answers
-- the group's cards that count (Shown).
local function SpotOf(g, key, which)
	local keys = (which or Shown)(g)
	for i, each in ipairs(keys) do
		if each == key then
			local spot = ShapeOf(g, keys).spots[i]
			return g.x + spot[1], g.y + spot[2]
		end
	end
	return nil
end

-- `change` made to a group, with its card `key` left where it stands. One at a usual
-- place centres itself again.
local function Holding(g, key, change, which)
	if g.place or not key then return change() end
	local x, y = SpotOf(g, key, which)
	change()
	if not x then return end
	local nx, ny = SpotOf(g, key, which)
	if nx then g.x, g.y = Tenth(g.x + x - nx), Tenth(g.y + y - ny) end
end

-- As drawn now, made the player's own: a card more or less changes no size after this.
local function KeepSize(g, n) if not g.place then g.size = SizeOf(g, n) end end

-- The cards that are on and in no group: where an older version had them by themselves, else
-- beside the card they belong to, else at the end of the first group this character has a
-- card in. Where that group was put by hand none of its cards moves; the one row at a usual
-- place keeps the most urgent first until the player has given it an order.
local function Adopt(list, slots)
	local new, late = {}, {}
	for _, slot in ipairs(slots) do
		if not Groups.Of(slot.row.key, list) then new[#new + 1] = slot end
	end
	for _, slot in ipairs(Groups.ByReason(new)) do late[#late + 1] = slot.row.key end
	for _, card in ipairs(Layout.Cards()) do
		if on[card.key] and not Groups.Of(card.key, list) then late[#late + 1] = card.key end
	end
	for _, key in ipairs(late) do
		local card, old = Layout.Card(key), Groups.OldSpot(key)
		if old then
			list[#list + 1] = old
			-- The first group is where the next one joins, and what the page is about.
			if #list == 2 and #list[1].keys == 0 then table.remove(list, 1) end
		end
		local i, k = nil, nil
		if card and card.beside then i, k = Groups.Of(card.beside, list) end
		for n, each in ipairs(old and {} or list) do
			for _, there in ipairs(Picked(each)) do
				if not (i or Layout.Card(there)) then i = n end
			end
		end
		local g = list[i or 1]
		local before = not old and Picked(g)
		if before then
			KeepSize(g, #before)
			Holding(g, before[1], function()
				table.insert(g.keys, k and k + 1 or #g.keys + 1, key)
				-- A seventh card stays on the one line.
				if not g.place and not g.perLine and #before == ONE_LINE then g.perLine = LINE_MAX end
			end, Picked)
		end
	end
	local g = list[1]
	if #new == 0 or #list > 1 or not g.place or Groups.Look().ordered then return end
	local sorted, n = Groups.ByReason({ unpack(slots) }), 0
	for k, key in ipairs(g.keys) do
		if on[key] and on[key].slot then
			n = n + 1
			g.keys[k] = sorted[n].row.key
		end
	end
end

-- Every card over those less urgent, each with room for all its frames.
local function Levels()
	local order = {}
	for _, item in pairs(on) do order[#order + 1] = item end
	table.sort(order, function(a, b)
		if a.rank ~= b.rank then return a.rank > b.rank end
		return a.key > b.key
	end)
	for i, item in ipairs(order) do
		local level = i * BAND
		Groups.at[item.key].level = level
		if item.slot then Moments.SetLevel(item.slot, level) else item.card.level(level) end
	end
end

-- Another screen, or another size of it: the cards are looked at again.
local function Watch()
	if watch then return end
	watch = CreateFrame("Frame")
	Groups.watch = watch
	watch:RegisterEvent("UI_SCALE_CHANGED")
	watch:RegisterEvent("DISPLAY_SIZE_CHANGED")
	watch:SetScript("OnEvent", function()
		if not InCombatLockdown() and ns.ModuleActive("combat") then ns.Guard("fight cards", Moments.Place) end
	end)
end

-- The card the player's hand has just put somewhere, or one of each group it held: those
-- groups are none of what a usual place keeps clear of (ByHand).
local dropped
local function GroupsOf(what, list)
	local out = {}
	for _, key in ipairs(type(what) == "table" and what or { what }) do out[Groups.Of(key, list) or 0] = true end
	return out
end

-- The words of a group that lies, slid along under their cards as far as the screen's side
-- asks and their neighbours leave: `p` as Groups.placed says it.
local function Slide(p)
	local edge = Groups.Screen() / 2 - 1
	for way = -1, 1, 2 do
		local limit = {}
		for k = way > 0 and #p.spots or 1, way > 0 and 1 or #p.spots, -way do
			local spot = p.spots[k]
			local text, line = spot.text, spot[2]
			-- How far past what is left to it the word reaches, that way.
			local over = (p.x + spot[1] + (text.dx or 0)) * way + text.wide / 2 - (limit[line] or edge)
			if over > 0.01 then
				local own = {}
				for name, value in pairs(text) do own[name] = value end
				own.dx = (text.dx or 0) - over * way
				spot.text, text = own, own
			end
			limit[line] = (p.x + spot[1] + (text.dx or 0)) * way - text.wide / 2 - Words.APART
		end
	end
end

local function Cross(a, b) return a[1] < b[2] and a[2] > b[1] and a[3] < b[4] and a[4] > b[3] end
local function IconBox(p, spot)
	local x, y, half = p.x + spot[1], p.y + spot[2], spot.cell / 2
	return { x - half, x + half, y - half, y + half }
end
local function WordBox(p, spot)
	local text = p.words and spot.text
	return text and Words.Box(p.x + spot[1], p.y + spot[2], spot.cell, p.words, text.wide, text.tall, text.dx) or nil
end

-- How many of a group's words would not be read whole where they are: past the screen's
-- edge or on a card of another group; on a word of one counts a little less, and that group
-- may still turn its own.
local function Hidden(p, i, placed)
	local n, sw, sh = 0, Groups.Screen()
	for _, spot in ipairs(p.spots) do
		local b = WordBox(p, spot)
		local bad, crossed = b[1] < -sw / 2 or b[2] > sw / 2 or b[3] < -sh / 2 or b[4] > sh / 2, false
		for j, q in pairs(placed) do
			for _, s in ipairs(j ~= i and q.spots or {}) do
				local word = WordBox(q, s)
				if Cross(b, IconBox(q, s)) then bad = true elseif word and Cross(b, word) then crossed = true end
			end
		end
		if bad then n = n + 1 elseif crossed then n = n + 0.9 end
	end
	return n
end

-- Where every group of `list` stands, by its number, as Groups.placed says it.
local function ArrangeOnce(list)
	local placed = {}
	local prompt, around = PromptMove.Box(), {}
	if prompt then around[1] = { prompt[1], prompt[2], prompt[3], prompt[4], L["the buff prompt"] } end
	local loose = GroupsOf(dropped, list)
	local function Put(i, g, keys)
		local size = SizeOf(g, #keys)
		local shape = ShapeOf(g, keys, size)
		local x, y, onto, clear = g.x, g.y, nil, true
		if g.place then
			while true do
				-- The cards of a row are the middle, however far the words at its ends reach.
				if not Stands(g) then shape.l, shape.r = math.max(shape.l, shape.r), math.max(shape.l, shape.r) end
				local w, h = shape.l + shape.r, shape.t + shape.b
				local hx, hy = Home(g.place, w, h)
				x, y, onto, clear = Groups.Settle(hx, hy, w, h, around)
				if clear or size <= LEAST then break end
				size = math.max(LEAST, size - 2)
				shape = ShapeOf(g, keys, size)
			end
			-- The middle of the cards, from the middle of all that is drawn.
			x, y = Round(x + (shape.l - shape.r) / 2), Round(y + (shape.b - shape.t) / 2)
		else
			x, y = InReach(x, y, shape)
		end
		local b = Box(x, y, shape)
		if not loose[i] then
			around[#around + 1] = { (b[1] + b[2]) / 2, (b[3] + b[4]) / 2, (b[2] - b[1]) / 2, (b[4] - b[3]) / 2, L["the other cards"] }
		end
		placed[i] = { x = x, y = y, w = shape.w, h = shape.h, box = b, n = #keys, size = size, lines = shape.lines,
			side = Stands(g) and shape.side or nil, words = shape.worded and shape.side or nil, upright = Stands(g), gap = shape.gap, place = g.place, onto = onto, clear = clear, keys = keys, spots = shape.spots,
			group = g }
	end
	-- What the player put somewhere first: the usual places keep clear of it.
	for _, usual in ipairs({ false, true }) do
		for i, g in ipairs(list) do
			if (g.place ~= nil) == usual then
				local keys = Shown(g)
				if #keys > 0 then Put(i, g, keys) end
			end
		end
	end
	return placed
end

local function Arrange(list)
	return Looking(list ~= Groups.List() and list or nil, function()
		for _, g in ipairs(list) do turned[g], drawn[g] = nil, nil end
		local placed = ArrangeOnce(list)
		-- Icons a usual place had no room for are smaller, and so are the words of icons as big.
		local again = false
		for _, p in pairs(placed) do
			if p.size ~= SizeOf(p.group, p.n) then drawn[p.group], again = p.size, true end
		end
		if again then placed = ArrangeOnce(list) end
		for i, p in pairs(placed) do
			local g = p.group
			local bad = p.words and not g.place and Hidden(p, i, placed) or 0
			if p.words and not p.side then Slide(p) end
			if bad > 0 and p.words and not p.side then bad = Hidden(p, i, placed) end
			if bad > 0 then
				-- On their other side, where more of them are read there.
				turned[g] = true
				local shape = ShapeOf(g, p.keys, p.size)
				local other = { x = p.x, y = p.y, spots = shape.spots, words = shape.worded and shape.side or nil }
				if other.words and not p.side then Slide(other) end
				if other.words and Hidden(other, i, placed) < bad then
					p.spots, p.words, p.w, p.h = other.spots, other.words, shape.w, shape.h
					p.side = p.side and other.words
				else
					turned[g] = nil
				end
			end
			if p.words then p.box = Box(p.x, p.y, Reach({ spots = p.spots, side = p.words })) end
		end
		return placed
	end)
end

-- Every card that is on at its spot, dressed: `slots`, the armed actions, and the cards
-- that are none (Layout.lua). `early`: the actions are not looked through yet, so a card in
-- no group waits for them. From Moments.Place alone.
function Groups.Place(slots, early)
	local moments = Kept()
	if InCombatLockdown() or not moments then return end
	local list = Groups.List()
	wipe(on)
	wipe(Groups.placed)
	wipe(Groups.at)
	if not list[1] then return end
	for _, slot in ipairs(slots) do
		on[slot.row.key] = { key = slot.row.key, rank = Moments.Priority(slot), slot = slot, button = slot.button }
	end
	for _, card in ipairs(Layout.Cards()) do
		local button = card.applies() and card.button()
		if button and not (early and not Groups.Of(card.key, list)) then on[card.key] = { key = card.key, rank = card.rank, card = card, button = button } end
	end
	if next(on) == nil then return end
	Watch()
	if not early then Adopt(list, slots) end
	for i, p in pairs(Arrange(list)) do Groups.placed[i] = p end
	local look = Groups.Look()
	for i, p in pairs(Groups.placed) do
		local f = Groups.Frame(i)
		f:ClearAllPoints()
		f:SetPoint("CENTER", UIParent, "CENTER", p.x, p.y)
		f:SetSize(p.w, p.h)
		for k, key in ipairs(p.keys) do
			local spot, item = p.spots[k], on[key]
			local button = item.button
			button:ClearAllPoints()
			button:SetPoint("CENTER", f, "CENTER", spot[1], spot[2])
			button:SetSize(spot.cell, spot.cell)
			local x, y, text = p.x + spot[1], p.y + spot[2], p.words and spot.text or nil
			-- `text` and `word`: its word as CardWords.lua says it, and what that covers; nil for none.
			Groups.at[key] = { x = x, y = y, size = spot.size, cell = spot.cell, group = i, text = text,
				word = text and Words.Box(x, y, spot.cell, p.words, text.wide, text.tall, text.dx) or nil }
			if item.slot then
				item.slot.placedAt, item.slot.placedSize = { p.x + spot[1], p.y + spot[2] }, { spot.cell, spot.cell }
				Card.Dress(item.slot, look.frame, spot.size, p.words, text)
			else
				item.card.dress(look.frame, spot.size, p.words, text)
			end
		end
		-- Said once each time it is put aside, for the check-up.
		if p.onto and p.onto ~= f.said then ns.Trail("fight", "a group of cards was put clear of " .. p.onto) end
		f.said = p.onto
	end
	Levels()
	for _, card in ipairs(Layout.Cards()) do
		if on[card.key] and card.placed then card.placed(Groups.at[card.key]) end
	end
end

-- The action a card is, nil for one of Layout.lua's, for one that is not on neither.
function Groups.Slot(key) return on[key] and on[key].slot end
function Groups.Button(key) return on[key] and on[key].button end

-- Whether a card of any kind is on and has its button.
function Groups.Any() return next(Groups.placed) ~= nil end

-- The place for a strip of n buttons of this size, `gap` apart, that belongs to a card:
-- over its group (under one in the upper half of the screen), beside one that stands, on
-- no card, not on the buff prompt, nor on another strip (`taken`, boxes that this one is
-- added to). Answers their middles from the middle of the group, and the group's frame.
function Groups.Strip(key, n, size, gap, taken)
	local at = Groups.at[key]
	local p = at and Groups.placed[at.group]
	if not p then return nil end
	local long, half = n * (size + gap) - gap, size / 2
	local sw, sh = Groups.Screen()
	local list = {}
	local function Across(up)
		local y = up and p.box[4] + gap + half or p.box[3] - gap - half
		for _, x in ipairs({ at.x, at.x - at.cell / 2 + long / 2, at.x + at.cell / 2 - long / 2 }) do list[#list + 1] = { x, y, long, size } end
	end
	local function Along(right)
		local x = right and p.box[2] + gap + half or p.box[1] - gap - half
		for _, y in ipairs({ at.y, at.y + at.cell / 2 - long / 2, at.y - at.cell / 2 + long / 2 }) do list[#list + 1] = { x, y, size, long } end
	end
	if p.side then
		-- The words of one that stands are on its outer side.
		Along(p.side == "left")
		Along(p.side ~= "left")
	end
	Across(p.y <= 0)
	Across(p.y > 0)
	if not p.side then
		Along(at.x <= 0)
		Along(at.x > 0)
	end
	-- And a row further out, past a strip already there.
	for i = 1, #list do
		local s = list[i]
		local out = size + gap
		list[#list + 1] = s[3] > s[4] and { s[1], s[2] + (s[2] > p.y and out or -out), s[3], s[4] }
			or { s[1] + (s[1] > p.x and out or -out), s[2], s[3], s[4] }
	end
	local function Free(s, screen)
		local x, y, w, h = s[1], s[2], s[3] / 2, s[4] / 2
		if screen and (x - w < -sw / 2 or x + w > sw / 2 or y - h < -sh / 2 or y + h > sh / 2) then return false end
		local prompt = PromptMove.Box()
		if prompt and math.abs(x - prompt[1]) < w + prompt[3] and math.abs(y - prompt[2]) < h + prompt[4] then return false end
		for _, b in ipairs(taken) do
			if math.abs(x - b[1]) < w + b[3] and math.abs(y - b[2]) < h + b[4] then return false end
		end
		for _, c in pairs(Groups.at) do
			if math.abs(x - c.x) < w + c.cell / 2 and math.abs(y - c.y) < h + c.cell / 2 then return false end
		end
		return true
	end
	local pick
	for _, screen in ipairs({ true, false }) do
		for _, s in ipairs(list) do
			if not pick and Free(s, screen) then pick = s end
		end
	end
	pick = pick or list[1]
	taken[#taken + 1] = { pick[1], pick[2], pick[3] / 2, pick[4] / 2 }
	local spots, across = {}, pick[3] > pick[4]
	for i = 1, n do
		local along = (i - (n + 1) / 2) * (size + gap)
		spots[i] = { pick[1] - p.x + (across and along or 0), pick[2] - p.y - (across and 0 or along) }
	end
	return spots, Groups.Frame(at.group)
end

---------------------------------------------------------------------------
-- changing them. Out of a fight only, each of these; true when it was done
---------------------------------------------------------------------------

-- `change`, a switch the player set: where it puts a card more or less into a group they
-- moved, the others of it stay where they stand.
function Groups.Steady(change)
	local before = {}
	for key, at in pairs(Groups.at) do before[key] = at end
	change()
	if InCombatLockdown() then return end
	local moved = false
	for i, p in pairs(Groups.placed) do
		local g, still = Groups.List()[i], nil
		if not g.place then
			local first, last = p.keys[1], p.keys[#p.keys]
			still = before[first] and first or before[last] and last
			local was = still and before[still]
			if was and was.group == i and (was.x ~= Groups.at[still].x or was.y ~= Groups.at[still].y) then
				g.x, g.y = Tenth(g.x + was.x - Groups.at[still].x), Tenth(g.y + was.y - Groups.at[still].y)
				moved = true
			end
		end
	end
	if moved then Moments.Place() end
end

-- `change`, something the player's hand put somewhere in the move screen, `what` the card
-- it held (nil: a thing that is no card; one of each group, for several). No other card steps aside for it: a group at a
-- usual place that would is the player's own from now on, where it stands.
function Groups.ByHand(what, change)
	local before = {}
	for _, p in pairs(Groups.placed) do
		if p.place then before[p.place] = p end
	end
	dropped = what
	local a, b = change()
	dropped = nil
	if InCombatLockdown() then return a, b end
	local list, moved = Groups.List(), false
	local held = GroupsOf(what, list)
	for i, p in pairs(Arrange(list)) do
		local now, was = Groups.placed[i], p.place and before[p.place]
		if was and now and not held[i] then
			-- Its cards changed (one was taken out): where it stands with them, else where it was.
			local still = (now.w ~= was.w or now.h ~= was.h or now.n ~= was.n) and now or was
			if still.x ~= p.x or still.y ~= p.y or still.size ~= p.size then
				Groups.Own(i, still)
				moved = true
			end
		end
	end
	if moved then Moments.Place() end
	return a, b
end

function Groups.Own(i, p) return Own(Groups.List()[i], p or Groups.placed[i]) end

-- `list` in place of the groups there are, with nothing drawn yet: a change begun again
-- from where the hand took hold. The next change draws it.
function Groups.From(list)
	local moments = Kept()
	if not InCombatLockdown() and moments then moments.groups = Groups.Copy(list) end
end

-- The icons' size of a group (or of one card of it), its middle to each side of what is
-- drawn: left, right, bottom, top.
function Groups.Reach(i, key, size)
	local g = Groups.List()[i]
	if not g then return nil end
	local keys = Shown(g)
	if not (key and #keys > 1) then
		local s = ShapeOf(g, keys, size)
		return -s.l, s.r, -s.b, s.t, s.spots
	end
	local s = ShapeOf(g, keys, nil, { [key] = size })
	for k, each in ipairs(keys) do
		if each == key then
			local x, y = s.spots[k][1], s.spots[k][2]
			Reach(s, { s.spots[k] })
			return -s.l - x, s.r - x, -s.b - y, s.t - y
		end
	end
end

-- The first group with a card on, which the options page and the short move are about.
function Groups.First()
	local list = Groups.List()
	for i = 1, #list do
		if Groups.placed[i] then return i end
	end
	return 1
end

local function Count()
	local n = 0
	for _ in pairs(Groups.placed) do n = n + 1 end
	return n
end
Groups.Count = Count

local function MoveOn(g, p, x, y)
	-- One that stood at your side goes on standing.
	if g.place and p then
		g.upright = p.upright or nil
		KeepGap(g, p)
	end
	g.place, g.x, g.y, g.own = nil, Tenth(x), Tenth(y), nil
end
-- A group's middle to x, y: to the point, whatever is there.
function Groups.Move(i, x, y)
	if not (Number(x) and Number(y)) then return false end
	return Change(function(list)
		if not list[i] then return false end
		MoveOn(list[i], Groups.placed[i], x, y)
	end)
end
-- Several groups (their numbers) as far as each other.
function Groups.MoveAll(which, dx, dy)
	return Change(function(list)
		for _, i in ipairs(which) do
			local p = Groups.placed[i]
			if p then MoveOn(list[i], p, p.x + dx, p.y + dy) end
		end
	end)
end

-- To a usual place; or "free", back to where the player had it, which is kept meanwhile.
function Groups.SavePlace(i, place)
	if not PLACES[place] and place ~= "free" then return false end
	return Change(function(list)
		local g = list[i]
		if not g then return false end
		if place == "free" then
			if not g.own then return false end
			g.place, g.x, g.y, g.upright, g.own = nil, g.own.x, g.own.y, g.own.upright, nil
			return
		end
		if g.x then g.own = { x = g.x, y = g.y, upright = g.upright } end
		g.place, g.x, g.y, g.upright = place, nil, nil, nil
	end)
end

-- Where a group's cards would stand at a usual place, as Groups.placed says it but for what
-- they are kept clear of there; with no card on, where three would.
function Groups.Where(i, place)
	local g = Groups.List()[i]
	local sizes, p = {}, Groups.placed[i]
	for k, spot in ipairs(p and p.spots or { false, false, false }) do sizes[k] = spot and spot.size or USUAL end
	local there = { place = place, gap = g and g.gap, perLine = g and g.perLine }
	local text = p and TextOf(there, p.keys, sizes)
	local s = Groups.Shape(sizes, { gap = (there.gap or GAP) + (text and text.extra or 0), perLine = there.perLine, side = Side(there), text = text })
	if not Stands(there) then s.l, s.r = math.max(s.l, s.r), math.max(s.l, s.r) end
	local x, y = Home(place, s.l + s.r, s.t + s.b)
	return { x = x + (s.l - s.r) / 2, y = y + (s.b - s.t) / 2, w = s.w, h = s.h, spots = s.spots }
end

-- Whether icons of `size` stay on the screen: the whole of a group at a usual place; of a
-- moved one each side that is on it now.
local function Fits(g, keys, now, size)
	local sw, sh = Groups.Screen()
	local s = ShapeOf(g, keys, size)
	if g.place then return s.l + s.r <= sw - 2 * MARGIN and s.t + s.b <= sh - 2 * MARGIN end
	local was, b = Box(g.x, g.y, now), Box(g.x, g.y, s)
	return (b[1] >= -sw / 2 or was[1] < -sw / 2) and (b[2] <= sw / 2 or was[2] > sw / 2)
		and (b[3] >= -sh / 2 or was[3] < -sh / 2) and (b[4] <= sh / 2 or was[4] > sh / 2)
end

-- The largest size up to `size` a group's icons can have round its middle.
function Groups.Largest(i, size)
	local g = Groups.List()[i]
	if not g then return size end
	size = Clamp(size)
	local keys = Shown(g)
	local own = SizeOf(g, #keys)
	if #keys == 0 then return size end
	local now = ShapeOf(g, keys)
	while size > own and size > SIZE_MIN and not Fits(g, keys, now, size) do size = size - 1 end
	return size
end

local function SetSize(g, size)
	local own = SizeOf(g)
	for key, mine in pairs(g.sizes or {}) do g.sizes[key] = Fine(mine * size / own) end
	g.size = size
	-- A card by itself has it as its own, to keep in a group it joins later.
	local keys = Shown(g)
	if #keys == 1 then g.sizes = { [keys[1]] = size } end
end

-- A whole group made this big round its middle, a card with a size of its own in
-- proportion. Answers the size it has now, and whether the screen allowed no more.
function Groups.Resize(i, size)
	if not Number(size) then return false end
	local want = Clamp(size)
	local fits = Groups.Largest(i, want)
	local done = Change(function(list)
		-- Stopped by the screen at the size it has: nothing changed.
		if not list[i] or fits < want and fits == SizeOf(list[i]) then return false end
		SetSize(list[i], fits)
	end)
	return (done or fits < want) and fits, fits < want
end

-- One card made this big, alone or in its group, where it stands: its neighbours make
-- room. Answers as Resize does.
function Groups.ResizeCard(key, size)
	local i = Groups.Of(key)
	local g = i and Groups.List()[i]
	if not (g and Number(size)) then return false end
	if #g.keys == 1 then return Groups.Resize(i, size) end
	local want = Clamp(size)
	local at, sw, sh = Groups.at[key], Groups.Screen()
	local fits = want
	if at then
		local room = 2 * math.min(sw / 2 - math.abs(at.x), sh / 2 - math.abs(at.y))
		while fits > at.size and Card.Cell(fits) > room do fits = fits - 1 end
	end
	local done = Change(function()
		KeepSize(g)
		Holding(g, key, function()
			g.sizes = g.sizes or {}
			g.sizes[key] = fits ~= SizeOf(g) and fits or nil
		end)
	end)
	return done and fits, fits < want
end

-- The usual size again, for a group and every card of it.
function Groups.UsualSize(i)
	return Change(function(list)
		if not list[i] then return false end
		list[i].size, list[i].sizes = nil, nil
	end)
end

-- Between the edges of a group's cards.
function Groups.SetGap(i, gap)
	if not Number(gap) then return false end
	return Change(function(list)
		if not list[i] then return false end
		list[i].gap = math.max(0, math.min(math.max(GAP_MAX, list[i].gap or 0), Round(gap)))
	end)
end

-- A group that was whole on the screen (`was`, as Groups.placed said it) and has another shape
-- now: more lines where one is too long for the screen, and pushed whole onto it. One that
-- was at a usual place keeps clear of the buff prompt and the other groups too, as there.
-- `clear`, for a shape a button gave it: one that would now cover the icon or the word of
-- another piece stands at the nearest free place, no further than it is long; where there is
-- none, or where the player had it over that piece already, it stays. `mine`: { [number] =
-- true }, the groups that are none of the others.
local function Others(mine, was)
	local out = {}
	local function Add(b)
		if not Cross(was.box, b) then out[#out + 1] = { (b[1] + b[2]) / 2, (b[3] + b[4]) / 2, (b[2] - b[1]) / 2, (b[4] - b[3]) / 2, "another piece" } end
	end
	for i, p in pairs(Groups.placed) do
		for _, spot in ipairs(not mine[i] and p.spots or {}) do
			Add(IconBox(p, spot))
			local word = WordBox(p, spot)
			if word then Add(word) end
		end
	end
	for _, b in ipairs(ns.Mover.ThingBoxes()) do Add(b) end
	return out
end
-- What the move screen's outline takes round a group.
local ROOM = 10
local function Aside(x, y, w, h, around)
	if not On(x, y, w, h, around) then return x, y end
	-- With room for the outline, else as near as it goes.
	for _, room in ipairs({ ROOM, 0 }) do
		local nx, ny, _, free = Groups.Settle(x, y, w + 2 * room, h + 2 * room, around)
		if free and math.max(math.abs(nx - x), math.abs(ny - y)) <= math.max(w, h) then return nx, ny end
	end
	return x, y
end
local function KeepWhole(g, i, was, clear, mine)
	local sw, sh = Groups.Screen()
	local b, keys = was.box, Shown(g)
	if b[1] < -sw / 2 or b[2] > sw / 2 or b[3] < -sh / 2 or b[4] > sh / 2 then return end
	local s = ShapeOf(g, keys)
	local function Long() return Stands(g) and s.h > sh - 2 * MARGIN or not Stands(g) and s.w > sw - 2 * MARGIN end
	while Long() and Groups.Lines(#keys, g.perLine)[1] > 1 do
		g.perLine = Groups.Lines(#keys, g.perLine)[1] - 1
		s = ShapeOf(g, keys)
	end
	local around, w, h = {}, s.l + s.r, s.t + s.b
	local prompt = was.place and PromptMove.Box()
	if prompt then around[1] = { prompt[1], prompt[2], prompt[3], prompt[4], "the buff prompt" } end
	for n, p in pairs(was.place and Groups.placed or {}) do
		local b = p.box
		if n ~= i then around[#around + 1] = { (b[1] + b[2]) / 2, (b[3] + b[4]) / 2, (b[2] - b[1]) / 2, (b[4] - b[3]) / 2, "the other cards" } end
	end
	local x, y = Groups.Settle(g.x + (s.r - s.l) / 2, g.y + (s.t - s.b) / 2, w, h, around)
	if clear and not was.place then x, y = Aside(x, y, w, h, Others(mine or { [i] = true }, was)) end
	g.x, g.y = Tenth(x + (s.l - s.r) / 2), Tenth(y + (s.b - s.t) / 2)
end

-- Where a shape's button has just put a group that would have covered something, and from
-- where: its next shape is round the middle it had, so a row made a column again is back.
local slid

-- Lying or standing, and how many on a line (nil: as many as is usual), round its middle.
-- `was`: how it stood when the hand took hold of it (now, by default). `clear`: KeepWhole's.
local function ShapeOn(list, i, upright, perLine, was, clear)
	local g, p = list[i], Groups.placed[i]
	if not g then return false end
	if clear and slid and slid.key == g.keys[1] and g.x == slid.tox and g.y == slid.toy then g.x, g.y = slid.x, slid.y end
	local x, y = g.x, g.y
	-- Over and under you a row lies, at your sides it stands: another shape is a place of its own.
	if g.place and p and (upright == true) ~= p.upright then g.x, g.y, g.place = p.x, p.y, nil end
	if not g.place then g.upright = upright == true or nil end
	g.perLine = perLine
	if not g.place and p then KeepWhole(g, i, was or p, clear) end
	if clear and x and g.x and list == Groups.List() then slid = (g.x ~= x or g.y ~= y) and { key = g.keys[1], x = x, y = y, tox = g.x, toy = g.y } or nil end
end
function Groups.SetShape(i, upright, perLine, was, clear)
	return Change(function(list) return ShapeOn(list, i, upright, perLine, was, clear) end)
end
-- How it would stand then, as Groups.placed says it, and nothing done.
function Groups.WouldShape(i, upright, perLine, _, clear)
	local list = Groups.Copy()
	Looking(list, function() ShapeOn(list, i, upright, perLine, nil, clear) end)
	for _, p in pairs(Arrange(list)) do
		if p.group == list[i] then return p end
	end
	return nil
end

-- The card at whichever end of the group has more cards on that side of position `at`: the
-- longer side does not move as one is taken out there, or put in.
local function Longer(keys, at)
	if #keys == 0 then return nil end
	if at - 1 >= #keys - at + 1 then return keys[1] end
	return keys[#keys]
end

local function Take(list, key)
	local i, k = Groups.Of(key, list)
	if not i then return nil end
	local g = list[i]
	local keys = Shown(g)
	local at = 1
	for n, each in ipairs(keys) do if each == key then at = n end end
	table.remove(keys, at)
	KeepSize(g)
	local size = g.sizes and g.sizes[key] or SizeOf(g, #keys + 1)
	Holding(g, on[key] and Longer(keys, at), function() table.remove(g.keys, k) end)
	local own = g.sizes and g.sizes[key]
	if own then g.sizes[key] = nil end
	return g, size, own
end

-- One card out of its group to stand alone at x, y, as big as it was. The shorter side of
-- the group closes up, the other does not move. Answers the number of its new group.
function Groups.Pull(key, x, y)
	if not (Number(x) and Number(y)) then return false end
	local alone = Groups.Of(key)
	if not alone then return false end
	if #Groups.List()[alone].keys == 1 then return Groups.Move(alone, x, y) and alone end
	local made
	local done = Change(function(list)
		local g, size, own = Take(list, key)
		if not g then return false end
		made = { x = Tenth(x), y = Tenth(y), size = size, gap = g.gap, keys = { key }, sizes = own and { [key] = own } }
		list[#list + 1] = made
	end)
	return done and Groups.Of(made.keys[1]) or false
end

local function OrderOn(list, key, at)
	local i, k = Groups.Of(key, list)
	if not i then return false end
	local g = list[i]
	table.remove(g.keys, k)
	local before, place = Shown(g)[at], #g.keys + 1
	for n, each in ipairs(g.keys) do if each == before then place = n end end
	table.insert(g.keys, place, key)
end

-- A card to another position among those of its own group that are on; the group stays.
function Groups.Order(key, at)
	return Change(function(list)
		Groups.Look().ordered = true
		return OrderOn(list, key, at)
	end)
end

-- A card (its key) or a whole group (its number) put into group `to`, before the card that
-- is `at`-th there now of those that are on. It takes the gap of the group it joins, and the
-- size, but for a card sized by hand, which keeps its own. `upright`: beside a card alone, whether the two stand. Answers the group's number.
local function JoinOn(list, what, to, at, upright)
	local key = type(what) == "string" and what or nil
	local target = list[to]
	if not target or not key and (what == to or not list[what]) then return nil end
	if key and Groups.Of(key, list) == to then
		for k, each in ipairs(Shown(target)) do
			if each == key and at > k then at = at - 1 break end
		end
		OrderOn(list, key, at)
	else
		local coming, sizes = { key }, nil
		local before = Shown(target)[at]
		if key then
			local from, _, own = Take(list, key)
			if not from then return nil end
			sizes = own and { [key] = own }
		else
			coming, sizes = list[what].keys, list[what].sizes
			table.remove(list, what)
		end
		local keys = Shown(target)
		local place, n = #target.keys + 1, #keys + 1
		for k, each in ipairs(target.keys) do if each == before then place = k end end
		for k, each in ipairs(keys) do if each == before then n = k end end
		if #keys == 1 and upright ~= nil then
			-- Standing under you, or lying at your side: a place of its own from now on.
			local p = Groups.placed[to]
			if p and p.upright ~= upright then Own(target, p) end
			target.upright = upright or nil
		end
		KeepSize(target)
		Holding(target, Longer(keys, n), function()
			for k, each in ipairs(coming) do table.insert(target.keys, place + k - 1, each) end
			for each, size in pairs(sizes or {}) do
				target.sizes = target.sizes or {}
				target.sizes[each] = size
			end
			if not target.place and not target.perLine and #Shown(target) > ONE_LINE and #keys <= ONE_LINE then
				target.perLine = LINE_MAX
			end
		end)
	end
	return target
end

function Groups.Join(what, to, at, upright)
	local target
	local done = Change(function(list)
		target = JoinOn(list, what, to, at, upright)
		if target then Groups.Look().ordered = true end
		return target ~= nil
	end)
	return done and Groups.Of(target.keys[1]) or false
end

-- What Join would do, and nothing done: how the group taking it would stand, as
-- Groups.placed says it, or nil.
function Groups.Would(what, to, at, upright)
	local list = Groups.Copy()
	local target = Looking(list, function() return JoinOn(list, what, to, at, upright) end)
	for _, p in pairs(target and Arrange(list) or {}) do
		if p.group == target then return p end
	end
	return nil
end

-- The groups as they are read: those with a card on from left to right, then the others.
local function Reading(list)
	local order = {}
	for i, g in ipairs(list) do order[i] = { g = g, i = i, x = Groups.placed[i] and Groups.placed[i].x or math.huge } end
	table.sort(order, function(a, b)
		if a.x ~= b.x then return a.x < b.x end
		return a.i < b.i
	end)
	return order
end

-- Whether every card that is on stands in one group that lies.
function Groups.IsOneRow()
	return Count() == 0 or Count() == 1 and not Groups.placed[Groups.First()].upright
end

local function InARow(list)
	local row = { place = "under", keys = {} }
	for _, each in ipairs(Reading(list)) do
		for _, key in ipairs(each.g.keys) do row.keys[#row.keys + 1] = key end
	end
	return { row }
end

-- Every card back in one row at the usual place and size. One step of undo.
function Groups.OneRow()
	if InCombatLockdown() or Groups.IsOneRow() then return false end
	ns.Mover.Checkpoint()
	return Change(function(list, moments)
		moments.groups = InARow(list)
		Groups.Look().ordered, Groups.Look().was = true, nil
	end)
end

-- Every card this big, none with a size of its own. One step of undo.
function Groups.SameSize(size)
	if InCombatLockdown() or not Number(size) then return false end
	size = Clamp(size)
	if Groups.AllOf(size) then return false end
	ns.Mover.Checkpoint()
	return Change(function(list)
		for _, g in ipairs(list) do g.size, g.sizes = size, nil end
	end)
end

-- The smallest and the largest size among the cards that are on.
function Groups.Sizes()
	local low, high
	for _, at in pairs(Groups.at) do low, high = math.min(low or at.size, at.size), math.max(high or at.size, at.size) end
	return low or USUAL, high or USUAL
end
function Groups.AllOf(size)
	local low, high = Groups.Sizes()
	return low == size and high == size
end

-- The size most cards have; of two as common, the larger.
local function Common()
	local count, best = {}, nil
	for _, at in pairs(Groups.at) do count[at.size] = (count[at.size] or 0) + 1 end
	for size, n in pairs(count) do
		if not best or n > count[best] or n == count[best] and size > best then best = size end
	end
	return best or USUAL
end

-- Two moved groups that are one line but for the gap between them, made one: lined up to a
-- quarter of a card, at most a card apart. Every card stays as big as it is. `at`: { x, y,
-- w, h } of each, by group.
local function Bring(a, b, key, n)
	local own = b.sizes and b.sizes[key]
	local size = own or SizeOf(b, n)
	a.keys[#a.keys + 1] = key
	if own or size ~= a.size then
		a.sizes = a.sizes or {}
		a.sizes[key] = size
	end
end
local function Meld(list, at)
	for i, a in ipairs(list) do
		for j, b in ipairs(list) do
			local p, q = at[a], at[b]
			if i ~= j and p and q and not a.place and not b.place then
				for _, upright in ipairs({ true, false }) do
					local along, across = upright and "y" or "x", upright and "x" or "y"
					local long, wide = upright and "h" or "w", upright and "w" or "h"
					local cell = math.max(p[wide], q[wide])
					local apart = (upright and p[along] - q[along] or q[along] - p[along]) - (p[long] + q[long]) / 2
					local line = (p.n == 1 or p.lines == 1 and p.upright == upright) and (q.n == 1 or q.lines == 1 and q.upright == upright)
					if line and math.abs(p[across] - q[across]) <= cell / 4 and apart >= -cell / 4 and apart <= cell then
						KeepSize(a, p.n)
						for _, key in ipairs(b.keys) do Bring(a, b, key, q.n) end
						-- The middle of what the two reach together.
						local low = math.min(p[along] - p[long] / 2, q[along] - q[long] / 2)
						local high = math.max(p[along] + p[long] / 2, q[along] + q[long] / 2)
						a[along], a[across] = Tenth((low + high) / 2), Tenth((p[across] + q[across]) / 2)
						a.upright, a.perLine = upright or nil, p.n + q.n > ONE_LINE and p.n + q.n or nil
						at[a] = { x = a.x, y = a.y, n = p.n + q.n, lines = 1, upright = upright,
							[long] = high - low, [wide] = cell }
						table.remove(list, j)
						return true
					end
				end
			end
		end
	end
	return false
end

local function Tidied()
	local list, at = Groups.Copy(), {}
	for i, g in ipairs(list) do at[g] = Groups.placed[i] end
	-- Again for as long as others have come within a card of each other.
	while Meld(list, at) do
		for _, g in ipairs(list) do
			local p = at[g]
			if p and not g.place then
				g.gap = nil
				local s = Looking(list, function() return ShapeOf(g, Shown(g)) end)
				at[g] = { x = g.x, y = g.y, w = s.w, h = s.h, n = p.n, lines = s.lines, upright = Stands(g) }
			end
		end
	end
	for _, g in ipairs(list) do if at[g] then g.gap = nil end end
	return list
end

-- How every group would stand after "Tidy" or "OneRow", as Groups.placed says it, and
-- nothing done.
function Groups.WouldAll(what)
	return Arrange(what == "Tidy" and Tidied() or InARow(Groups.List()))
end

-- One line for each group, to compare two arrangements.
local function Said(list)
	local out = {}
	for i, g in ipairs(list) do
		local n, own = 0, {}
		for _, key in ipairs(g.keys) do if on[key] then n = n + 1 end end
		for key, size in pairs(g.sizes or {}) do if on[key] and Round(size) ~= SizeOf(g) then own[#own + 1] = key .. size end end
		table.sort(own)
		if n > 0 then
			out[#out + 1] = table.concat({ i, tostring(g.place), tostring(g.x), tostring(g.y), g.size or Groups.UsualFor(n), n > 1 and g.gap or GAP,
				table.concat(g.keys, " "), table.concat(own, " ") }, ":")
		end
	end
	return table.concat(out, "|")
end

-- Every card made `share` of what it was in `from` ({ base, low, high }: the groups then, and
-- the smallest and the largest size among them), no further than where the first of them is as
-- small or as large as a card can be: all stop together. A group the screen has no more room
-- for stops by itself. Answers whether anything changed, and the share it came to.
local function Scaled(from, share)
	share = math.max(math.min(1, SIZE_MIN / from.low), math.min(math.max(1, SIZE_MAX / from.high), share))
	local list = Groups.Copy(from.base)
	for i, g in ipairs(list) do
		local own = SizeOf(g)
		local want = Clamp(own * share)
		local size = math.min(want, Groups.Largest(i, want))
		local by = size == want and share or size / own
		for key, mine in pairs(g.sizes or {}) do g.sizes[key] = Fine(mine * by) end
		if size ~= own then g.size = size end
	end
	if Said(list) == Said(Groups.List()) then return false, share end
	return Change(function(_, moments) moments.groups = list end), share
end

-- A run of steps is reckoned from where it began, so no card drifts from its share of the
-- others. It goes on only from the groups exactly as it left them, in the same profile:
-- whatever else was changed since, a shape or a card that is off, is never taken back.
local function Equal(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if not Equal(v, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end
local function GoesOn(run) return run ~= nil and run.of == Kept() and Equal(run.now, Groups.List()) end
local function Left(run) run.of, run.now = Kept(), Groups.Copy() end

-- Every card bigger or smaller by one share: by `by` for the size most of them have. `even`:
-- to the next even sizes, an odd one half as far.
local run
function Groups.Step(by, even)
	if InCombatLockdown() or not Groups.Any() then return false end
	if not GoesOn(run) then
		run = { base = Groups.Copy(), size = Common(), by = 0 }
		run.low, run.high = Groups.Sizes()
	end
	local at = run.size + run.by
	local done, share = Scaled(run, (even and ns.Mover.Even(at, by / 2) or at + by) / run.size)
	run.by = run.size * (share - 1)
	Left(run)
	return done
end

-- Several groups at once (`which`, their numbers) as one thing: their cards and the ways
-- between them, round the middle of all. What it begins from: `p`, { x, y, box } of all.
function Groups.Bundle(which, p)
	local out = { base = Groups.Copy(), which = which, x = p.x, y = p.y, room = math.huge }
	local sw, sh = Groups.Screen()
	for _, i in ipairs(which) do
		Own(out.base[i], Groups.placed[i])
		KeepSize(out.base[i], Groups.placed[i].n)
		for _, spot in ipairs(Groups.placed[i].spots) do
			out.low, out.high = math.min(out.low or spot.size, spot.size), math.max(out.high or spot.size, spot.size)
		end
	end
	for side, edge in ipairs({ -sw / 2, sw / 2, -sh / 2, sh / 2 }) do
		local middle = side < 3 and p.x or p.y
		local way = (p.box[side] - middle) / (edge - middle)
		-- One that is past the edge already was put there.
		if way > 0 and way <= 1 then out.room = math.min(out.room, 1 / way) end
	end
	return out
end
-- Its largest cards made `size` and all else by the same share, all stopping together.
-- Answers the size they have, and whether the screen allowed no more.
function Groups.Scale(from, size)
	if not Number(size) then return false end
	local most = math.min(SIZE_MAX, math.max(from.high, math.floor(from.high * from.room + 1e-6)))
	local fits = math.max(math.min(size, most), math.ceil(from.high * SIZE_MIN / from.low - 1e-6))
	local share = fits / from.high
	Change(function(list, moments)
		moments.groups = Groups.Copy(from.base)
		for _, i in ipairs(from.which) do
			local g = moments.groups[i]
			g.x, g.y = Tenth(from.x + (g.x - from.x) * share), Tenth(from.y + (g.y - from.y) * share)
			for key, mine in pairs(g.sizes or {}) do g.sizes[key] = Fine(mine * share) end
			g.size = Clamp(g.size * share)
		end
		if Equal(moments.groups, list) then
			moments.groups = list
			return false
		end
	end)
	return fits, fits < math.min(size, SIZE_MAX)
end
-- The same by steps, reckoned from where they began.
local bundle
function Groups.Resume(which, p)
	if not GoesOn(bundle) or table.concat(bundle.which, " ") ~= table.concat(which, " ") then bundle = Groups.Bundle(which, p) end
	return bundle
end
function Groups.Paused() if bundle then Left(bundle) end end

-- Every card of these groups this big, each group where it stands.
function Groups.SizeAll(which, size)
	if not Number(size) then return false end
	return Change(function(list)
		for _, i in ipairs(which) do
			local g = list[i]
			g.size, g.sizes = Clamp(size), nil
			local keys = Shown(g)
			if #keys == 1 then g.sizes = { [keys[1]] = g.size } end
		end
	end)
end

-- These groups made one, a column where they stand higher than wide, in the order they are
-- read, every card as big as it is. `all`: { x, y, w, h, box } of them. Answers its number.
function Groups.Gather(which, all)
	local made
	local done = Change(function(list)
		local upright, mine, parts, most = all.h > all.w, {}, {}, nil
		for _, i in ipairs(which) do
			local p = Groups.placed[i]
			mine[i], parts[#parts + 1] = true, { g = list[i], p = p }
			if not most or p.n > most.p.n then most = parts[#parts] end
		end
		table.sort(parts, function(a, b)
			if upright then return a.p.y > b.p.y end
			return a.p.x < b.p.x
		end)
		made = { x = Tenth(all.x), y = Tenth(all.y), upright = upright or nil, gap = most.g.gap, size = SizeOf(most.g, most.p.n), keys = {} }
		local n = 0
		for _, part in ipairs(parts) do
			n = n + part.p.n
			for _, key in ipairs(part.g.keys) do Bring(made, part.g, key, part.p.n) end
		end
		if n > ONE_LINE then made.perLine = LINE_MAX end
		local left = {}
		for i, g in ipairs(list) do
			if i == which[1] then left[#left + 1] = made elseif not mine[i] then left[#left + 1] = g end
		end
		KeepWhole(made, 0, { box = all.box }, true, mine)
		wipe(list)
		for i, g in ipairs(left) do list[i] = g end
		Groups.Look().ordered = true
	end)
	return done and Groups.Of(made.keys[1]) or false
end

-- Every card of a group by itself, where it stands and as big as it is.
function Groups.Split(i)
	local p = Groups.placed[i]
	if not p or p.n < 2 then return false end
	return Change(function(list)
		local g = table.remove(list, i)
		local shown = {}
		for k, key in ipairs(p.keys) do
			local spot, own = p.spots[k], g.sizes and g.sizes[key]
			shown[key] = true
			table.insert(list, i + k - 1, { x = Tenth(p.x + spot[1]), y = Tenth(p.y + spot[2]), size = spot.size, gap = g.gap, keys = { key }, sizes = own and { [key] = own } or nil })
		end
		-- One this character has not on now stays with the first.
		for _, key in ipairs(g.keys) do if not shown[key] then table.insert(list[i].keys, key) end end
	end)
end

-- Every card by as much as makes the smallest `size`, for a slider: while it goes on being
-- pulled it is reckoned from the sizes it began at.
local pulled
function Groups.Spread(size)
	if InCombatLockdown() or not Number(size) then return false end
	local low, high = Groups.Sizes()
	local now = GetTime()
	if not GoesOn(pulled) or now - pulled.at > 2 then pulled = { base = Groups.Copy(), low = low, high = high } end
	local done = Scaled(pulled, size / pulled.low)
	pulled.at = now
	Left(pulled)
	return done
end

-- Whether Tidy would change anything.
function Groups.CanTidy() return Count() > 0 and Said(Tidied()) ~= Said(Groups.List()) end

-- Lined-up neighbours made groups and the usual gap everywhere; every card stays as big as
-- it is and each group keeps its middle. One step of undo.
function Groups.Tidy()
	if InCombatLockdown() or not Groups.CanTidy() then return false end
	ns.Mover.Checkpoint()
	return Change(function(_, moments) moments.groups = Tidied() end)
end

-- One row at the usual place, as a new player has it.
function Groups.Reset()
	return Change(function(list, moments)
		local row = { place = "under", keys = {} }
		for _, g in ipairs(list) do
			for _, key in ipairs(g.keys) do row.keys[#row.keys + 1] = key end
		end
		moments.groups, Groups.Look().was = { row }, nil
	end)
end

-- The look of the arrangement at its usual again, for the page's reset: where each group
-- stands is the player's still.
function Groups.ResetLook()
	return Change(function(list)
		for _, g in ipairs(list) do g.size, g.sizes, g.gap, g.perLine = nil, nil, nil, nil end
		if #list == 1 then list[1].keys = {} end
		Groups.Look().ordered = false
	end)
end

-- Whether anything is not as a new player has it.
function Groups.Moved()
	local list = Groups.List()
	local g = list[1]
	return g ~= nil and (#list > 1 or g.place ~= "under" or g.size ~= nil or g.sizes ~= nil or g.gap ~= nil or g.perLine ~= nil)
end

---------------------------------------------------------------------------
-- for the options page: the actions that are on, as one list
---------------------------------------------------------------------------

-- Their keys in the order of the groups; one that no group has yet last.
function Groups.Keys()
	local moments = Kept()
	local at, new, out, n = {}, {}, {}, 0
	for _, g in ipairs(Groups.List()) do
		for _, key in ipairs(g.keys) do
			n = n + 1
			at[key] = n
		end
	end
	for _, entry in ipairs(Moments.Rows()) do
		local key = entry.row.key
		if moments[key] == true then
			if at[key] then out[#out + 1] = key else new[#new + 1] = { row = entry.row, needs = ns.Sense.NeedSet(entry.row) } end
		end
	end
	table.sort(out, function(a, b) return at[a] < at[b] end)
	for _, slot in ipairs(Groups.ByReason(new)) do out[#out + 1] = slot.row.key end
	return out
end

-- The group the options page is about, chosen on its small screen by one of its cards (its
-- number shifts, its cards stay): nil for all of them, or while there is only one.
local picked
function Groups.Choose(i)
	local p = i and Groups.placed[i]
	picked = p and p.keys[1] or nil
end
function Groups.Chosen()
	local at = picked and Groups.at[picked]
	return at and Count() > 1 and at.group or nil
end

-- What the page draws as a row: the cards of group `i` (nil: of them all) that are on, those
-- that are no action with them, then the actions switched on ahead of being learned, which
-- the second answer names. `at` the places, for one the player has put in its order already.
function Groups.PageKeys(i)
	local moments, out, later, here = Kept(), {}, {}, {}
	local learned = {}
	for _, key in ipairs(Groups.Keys()) do learned[key] = true end
	local function Add(key)
		local card = Layout.Card(key)
		local waits = not card and not learned[key] and moments[key] == true and Moments.Later(key)
		if here[key] or not (learned[key] or waits or card and card.applies()) then return end
		here[key] = true
		out[#out + 1], later[key] = key, waits or nil
	end
	for n, g in ipairs(Groups.List()) do
		for _, key in ipairs(g.keys) do
			if not i or n == i then Add(key) else here[key] = true end
		end
	end
	if not i then
		for _, key in ipairs(Groups.Keys()) do Add(key) end
		for _, row in ipairs(ns.MOMENTS[ns.caps.class] or {}) do Add(row.key) end
	end
	return out, later
end

-- They are put in this order: the places these keys have now are filled again, so one this
-- character does not know, and the cards that are none of these, keep their own.
function Groups.Reorder(keys)
	return Change(function(list)
		Groups.Look().ordered = true
		local mine, n = {}, 0
		for _, key in ipairs(keys) do mine[key] = true end
		for _, g in ipairs(list) do
			for k, key in ipairs(g.keys) do
				if mine[key] then
					n = n + 1
					g.keys[k] = keys[n]
				end
			end
		end
		for i = n + 1, #keys do table.insert(list[1].keys, keys[i]) end
	end)
end

-- For the check-up.
function Groups.Words()
	local parts = {}
	for i, p in pairs(Groups.placed) do
		parts[#parts + 1] = ("%s at %d, %d, %d cards on %d lines, icons of %d%s"):format(p.place or "moved", p.x, p.y, p.n, p.lines,
			p.size, p.clear and "" or ", with no clear place for it")
		if i == 1 then parts[#parts] = "the row " .. parts[#parts] end
	end
	if #parts == 0 then return "no cards placed" end
	table.sort(parts)
	return ("cards in %d groups, frame %s: "):format(#parts, tostring(Groups.Look().frame)) .. table.concat(parts, " / ")
end
