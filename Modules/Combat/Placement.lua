-- Manners: Combat -- the fight cards in the move screen (Prompt/Move.lua: ns.Mover, whose
-- head says what a piece is and what the hand does).
--
-- A group of cards is one piece, and so is one card of a group (`key`) while the outline is
-- round it alone. Where they stand is Groups.lua's; this file answers what is where, has a
-- card or a group follow the hand, opens the gap a held one would land in, and hands every
-- change to Groups. The cards are the real ones (Moments.Preview), lit, with every macro off
-- their buttons; the cure, break free, Mend Pet and the wards, whose secure buttons a fight
-- alone shows, stand there as a plain picture of themselves (Faces).
--
-- Out of a fight only, all of it: the screen closes before the lockdown.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local Moments = assert(ns.Moments, "Moments.lua loads first")
local Groups = assert(Moments.Groups, "Groups.lua loads first")
local Layout = assert(ns.CombatLayout, "Layout.lua loads first")
local Card = assert(ns.MomentCard, "MomentsCard.lua loads first")
local Mover = assert(ns.Mover, "the core's move screen loads first")
local PromptMove = assert(ns.PromptMove, "the core's move screen loads first")
local InCombatLockdown = _G.InCombatLockdown

local Move = {}
Moments.Move = Move

-- How long a gap takes to open and a group to close up, everything a button changed to be
-- where it goes, and how faint the rest of a group is round the one card the outline is about.
local SLIDE, ALL, FAINT, COLUMNS = 0.14, 0.20, Mover.STYLE.restOfGroup, 8
-- As the screen opens the cards come up from this much lower.
local LOW = 6

---------------------------------------------------------------------------
-- the pieces
---------------------------------------------------------------------------

local HANDS = {}

local function Clicks(key)
	local slot = Groups.Slot(key)
	-- The cure and the others always take a click.
	if not slot then return true end
	return slot.keyLabel == nil and ns.db.profile.moments.clickThrough ~= true
end

local function Cell(key)
	local at = Groups.at[key]
	return { at.x, at.y, at.cell / 2, at.cell / 2, key = key, rank = at.level or 0, clicks = Clicks(key) }
end

-- How many cards stand side by side in a group, and how many over each other.
local function Grid(p, g)
	local long = Groups.Lines(p.n, g.perLine)[1]
	if p.upright then return p.lines, long end
	return long, p.lines
end

-- A box with room for the tag of any card of `p` (a group as it is placed, or would be).
local function Roomy(p)
	local b = { p.box[1], p.box[2], p.box[3], p.box[4] }
	for _, spot in ipairs(#p.spots > 1 and p.spots or {}) do
		local t = Mover.TagAt(p.x + spot[1], p.y + spot[2], spot.cell, p.words or p.side)
		if t then b = { math.min(b[1], t[1]), math.max(b[2], t[2]), math.min(b[3], t[3]), math.max(b[4], t[4]) } end
	end
	return b
end

-- Which of the three pictures it is: "column", "block" (as many a line as there are lines),
-- "row", or nil for a shape made by its side that is none of them.
local function Squarely(n) return math.ceil(math.sqrt(n)) end
local function Named(p, across, down)
	if p.upright and p.lines == 1 then return "column" end
	if down == 1 or p.n > COLUMNS and across == COLUMNS then return "row" end
	return p.n > 3 and across == Squarely(p.n) and "block" or nil
end

local function Group(i)
	local p, g = Groups.placed[i], Groups.List()[i]
	if not p then return nil end
	local cells = {}
	for k, key in ipairs(p.keys) do cells[k] = Cell(key) end
	local across, down = Grid(p, g)
	return { id = "g:" .. p.keys[1], by = HANDS, group = i, placed = p, n = p.n, x = p.x, y = p.y, w = p.w, h = p.h, box = p.box, out = Roomy(p), cells = cells,
		shape = Named(p, across, down),
		gap = p.gap, upright = p.upright, across = across, down = down, single = p.n == 1, first = p.keys[1],
		-- The one row somebody has, not where a new player has it. With more, One row does it.
		away = g.place == nil and Groups.Count() == 1 or nil,
		-- The right side of a column, the foot of a row, both of a block.
		sides = p.n > 1 and { right = down > 1, bottom = across > 1 } or nil }
end

-- A card and its word.
local function Whole(at)
	local half, word = at.cell / 2, at.word
	local b = { at.x - half, at.x + half, at.y - half, at.y + half }
	if not word then return b end
	return { math.min(b[1], word[1]), math.max(b[2], word[2]), math.min(b[3], word[3]), math.max(b[4], word[4]) }
end

local function One(key)
	local at = Groups.at[key]
	local p = at and Groups.placed[at.group]
	if not p then return nil end
	if p.n == 1 then return Group(at.group) end
	local half = at.cell / 2
	return { id = "c:" .. key, by = HANDS, group = at.group, placed = p, key = key, n = p.n, x = at.x, y = at.y, w = at.cell, h = at.cell,
		icon = { at.x - half, at.x + half, at.y - half, at.y + half },
		box = Whole(at), cells = { Cell(key) }, single = true, first = key }
end

local C = { LEAST = Groups.SIZE_MIN, MOST = Groups.SIZE_MAX, GAP_MOST = Groups.GAP_MAX }

function C.up() return Moments.Moving() end
function C.Any() return Groups.Any() end
function C.Pieces()
	local out = {}
	for i in ipairs(Groups.List()) do out[#out + 1] = Group(i) end
	return out
end
-- The group a card is in, or (`alone`) the card by itself.
function C.Find(key, alone)
	if alone then return One(key) end
	local at = Groups.at[key]
	return at and Group(at.group) or nil
end
-- What the tag needs of a card: where it is, where its word is and how wide.
function C.Card(key)
	local at = Groups.at[key]
	local p = at and Groups.placed[at.group]
	if not p then return nil end
	return { x = at.x, y = at.y, cell = at.cell, side = p.words or p.side, gap = Card.WORD_GAP, room = at.text and at.text.wide or 0 }
end

function C.Steady(change) return Groups.ByHand(nil, change) end
C.Sizes, C.AllOf, C.IsOneRow, C.CanTidy = Groups.Sizes, Groups.AllOf, Groups.IsOneRow, Groups.CanTidy

---------------------------------------------------------------------------
-- the cards a fight alone shows
---------------------------------------------------------------------------

local faces = {}

-- A plain picture of each of them at its place, or none.
local function Faces(shown)
	for _, card in ipairs(Layout.Cards()) do
		local at, f = shown and Groups.at[card.key], faces[card.key]
		if at and not f then
			f = CreateFrame("Frame", nil, UIParent)
			f:EnableMouse(false)
			f.look = Layout.Face(f)
			faces[card.key] = f
		end
		if at then
			local p, look = Groups.placed[at.group], Groups.Look()
			local file, _, word = card.face()
			f:SetFrameStrata(PromptMove.STRATA)
			f:SetFrameLevel(at.level)
			f:ClearAllPoints()
			f:SetPoint("CENTER", Groups.Frame(at.group), "CENTER", at.x - p.x, at.y - p.y)
			f:SetSize(at.cell, at.cell)
			f.file = file
			f.look.icon:SetTexture(file)
			Layout.Dress(f.look, look.frame, at.size, p.words, at.text)
			Layout.Say(f.look, word or "")
		end
		if f then f:SetShown(at ~= nil and at ~= false) end
	end
end
function Move.FaceOf(key) return faces[key] end

-- What is drawn of a card in the move screen: a real button, or the picture of one.
local function Frame(key) return Groups.Slot(key) and Groups.Button(key) or faces[key] end

---------------------------------------------------------------------------
-- following the hand
---------------------------------------------------------------------------

-- Cards on their way: [key] = { from x, from y, to x, to y }, on the screen, their motion
-- "card <key>"; and where each is seen that is not at its place.
local sliding, offset = {}, {}
-- The one card that flies from the hand to its place, on its copy: { key, dx, dy, size }.
local flight
-- Those still coming up as the screen opens (C.Come).
local coming = {}

local function Stand(key, x, y)
	local f, at = Frame(key), Groups.at[key]
	if not (f and at) or InCombatLockdown() then return end
	offset[key] = { x, y }
	local p = Groups.placed[at.group]
	f:ClearAllPoints()
	f:SetPoint("CENTER", Groups.Frame(at.group), "CENTER", x - p.x, y - p.y)
end
local function Now(key)
	local at = Groups.at[key]
	local now = offset[key]
	return now and now[1] or at.x, now and now[2] or at.y
end
-- Where a card is seen, which is where a press takes it.
function C.Now(key)
	if not Groups.at[key] then return nil end
	return Now(key)
end

-- Along the way as far as its motion is; one that has none (calm effects) is there.
local function Along(key, s)
	local k = Mover.Value("card " .. key, 1)
	if not Mover.Under("card " .. key) then sliding[key] = nil end
	if Groups.at[key] then Stand(key, s[1] + (s[3] - s[1]) * k, s[2] + (s[4] - s[2]) * k) end
end

local function Slide(key, x, y, seconds, ease)
	local nx, ny = Now(key)
	local s = sliding[key]
	if s and s[3] == x and s[4] == y or not s and nx == x and ny == y then return end
	sliding[key] = { nx, ny, x, y }
	Mover.End("card " .. key)
	Mover.Glide("card " .. key, 0, 1, seconds or SLIDE, ease)
	Along(key, sliding[key])
end

-- Every frame of the move screen; true while something is on its way.
function C.Tick()
	local any = next(sliding) ~= nil
	for key, s in pairs(sliding) do Along(key, s) end
	return any
end

-- `change` made, and every card that stands elsewhere after it on its way there, the outline
-- and the light with them.
local function Sliding(change, seconds, ease)
	local before, any = {}, false
	for key in pairs(Groups.at) do before[key] = { Now(key) } end
	wipe(sliding)
	wipe(offset)
	local answer, more = change()
	for key, at in pairs(Groups.at) do
		local was = before[key]
		if was and (was[1] ~= at.x or was[2] ~= at.y) then
			any = true
			Stand(key, was[1], was[2])
			Slide(key, at.x, at.y, seconds, ease)
		end
	end
	if any then Mover.Together(seconds or SLIDE, ease or "out") end
	return answer, more
end
-- What a button or an undo changed: all of it together.
function C.Slide(change) return Sliding(change, ALL, "both") end
for _, name in ipairs({ "OneRow", "Tidy", "SameSize", "Step" }) do
	C[name] = function(by) return C.Slide(function() return Groups[name](by) end) end
end

-- At its place at once.
local function Rest(key)
	sliding[key] = nil
	Mover.End("card " .. key)
	local at = Groups.at[key]
	if at then Stand(key, at.x, at.y) end
end

-- One card from where the hand had it, `size` big there, to its place, growing smaller.
local function Land(key, x, y, size, seconds, ease)
	local at = Groups.at[key]
	flight = nil
	Mover.End("fly")
	Mover.Glide("fly", 1, 0, seconds, ease)
	if at and Mover.Under("fly") then flight = { key = key, dx = x - at.x, dy = y - at.y, size = size } end
end
-- That card, where it is seen, and how much of the hand is still on it: 1 to 0.
function C.Flight()
	local at = flight and Groups.at[flight.key]
	local v = at and Mover.Value("fly", 0) or 0
	if v <= 0 then return nil end
	return flight.key, at.x + flight.dx * v, at.y + flight.dy * v, v
end

-- `change` made of what the hand has at x, y, which then flies to where that puts it.
local function Fly(p, x, y, change, seconds, ease)
	local size = Groups.at[p.first].size
	for _, c in ipairs(p.cells) do offset[c.key] = not p.single and { c[1] + x - p.x, c[2] + y - p.y } or nil end
	local answer = Sliding(change, seconds, ease)
	if p.single then
		Rest(p.first)
		Land(p.first, x, y, size, seconds, ease)
	end
	return answer
end
-- Escape: back to its empty place.
function C.Back(p, x, y, change) return Fly(p, x, y, change, 0.18, "both") end
-- How far from its place the piece is seen that the hand closes on.
function HANDS.Aside(p)
	if not p.single then return 0, 0 end
	local at, _, x, y = Groups.at[p.first], C.Flight()
	if not x or flight.key ~= p.first then x, y = Now(p.first) end
	return x - at.x, y - at.y
end

function HANDS.Put(p, x, y)
	if InCombatLockdown() then return end
	if not p.key then
		local f = Groups.Frame(p.group)
		f:ClearAllPoints()
		f:SetPoint("CENTER", UIParent, "CENTER", x, y)
		return
	end
	local f = Frame(p.key)
	f:ClearAllPoints()
	f:SetPoint("CENTER", UIParent, "CENTER", x, y)
	sliding[p.key], offset[p.key] = nil, { x, y }
end
function HANDS.Lift(p)
	-- Taken as the screen opens, it is up at once.
	for _, c in ipairs(p.cells) do
		Mover.End("come " .. c.key)
		if coming[c.key] and not sliding[c.key] then Stand(c.key, Groups.at[c.key].x, Groups.at[c.key].y) end
		coming[c.key] = nil
	end
	-- What is held is over the rest.
	for _, c in ipairs(p.key and p.cells or Group(p.group).cells) do
		local slot, f = Groups.Slot(c.key), Frame(c.key)
		f:SetFrameStrata("TOOLTIP")
		if slot then Moments.SetLevel(slot, Mover.LEVEL.held) else f:SetFrameLevel(Mover.LEVEL.held) end
	end
end
function HANDS.Restore(p, x, y) Fly(p, x, y, Moments.Place, 0.12) end

local function IdOf(key)
	local at = Groups.at[key]
	return at and "g:" .. Groups.placed[at.group].keys[1] or nil
end

-- Let go at x, y: a card by itself is a group of its own there. `dropped`: by the hand.
function HANDS.Save(p, x, y, dropped)
	local size = Groups.at[p.first].size
	Sliding(function()
		-- The held one is under the hand already.
		for _, c in ipairs(p.cells) do offset[c.key] = nil end
		return Groups.ByHand(p.first, function()
			if p.key then return Groups.Pull(p.key, x, y) end
			return Groups.Move(p.group, x, y)
		end)
	end)
	for _, c in ipairs(p.cells) do Rest(c.key) end
	if dropped and p.single then Land(p.first, x, y, size, 0.12) end
	return IdOf(p.first)
end

-- One card of a group a place along, the way of the arrow; false where there is none.
function HANDS.Order(p, dx, dy)
	local by = p.placed.upright and -dy or not p.placed.upright and dx or 0
	local keys, at = p.placed.keys, 1
	for k, key in ipairs(keys) do if key == p.key then at = k end end
	at = at + (by > 0 and 1 or by < 0 and -1 or 0)
	if by == 0 or not keys[at] then return false end
	return Sliding(function()
		return Groups.ByHand(p.first, function() return Groups.Order(p.key, at) end)
	end)
end

function HANDS.Home(p) C.Slide(function() return Groups.SavePlace(p.group, "under") end) end

---------------------------------------------------------------------------
-- joining
---------------------------------------------------------------------------

-- What was worked out for the piece that is held; forgotten when it is let go.
local would, wouldFor = {}, nil

local function Would(p, to, at, upright)
	if wouldFor ~= p then would, wouldFor = {}, p end
	local word = to .. ":" .. at .. ":" .. tostring(upright)
	if would[word] == nil then
		local after = Groups.Would(p.key or p.group, to, at, upright)
		local mine, land, x, y = {}, {}, 0, 0
		for _, c in ipairs(p.cells) do mine[c.key] = true end
		for k, key in ipairs(after and after.keys or {}) do
			if mine[key] then
				local spot = after.spots[k]
				local cx, cy, half = after.x + spot[1], after.y + spot[2], spot.cell / 2
				land[#land + 1] = { cx - half, cx + half, cy - half, cy + half, key = key }
				x, y = x + cx, y + cy
			end
		end
		would[word] = #land > 0 and { word = word, to = to, at = at, upright = upright, after = after, box = after.box, out = Roomy(after), land = land,
			own = p.key ~= nil and to == p.group, x = x / #land, y = y / #land } or false
	end
	return would[word] or nil
end

-- Before which card of a group something at x, y goes: by the nearest of them, on its near
-- side or its far one.
local function Before(p, x, y)
	local best, near
	for k, spot in ipairs(p.spots) do
		local dx, dy = x - p.x - spot[1], y - p.y - spot[2]
		local far = dx * dx + dy * dy
		if not near or far < near then best, near = k, far end
	end
	local spot = p.spots[best]
	local past = p.upright and y - p.y < spot[2] or not p.upright and x - p.x > spot[1]
	return past and best + 1 or best
end

-- The place in a group the held piece would take: with the hand (hx, hy) inside another
-- group's outline, or with the piece itself (x, y) within `near` of the next place at its
-- ends (none with Snap off). Beside a card alone, left or right makes a row, over or under a
-- column.
function C.Over(p, hx, hy, x, y, near)
	for i in ipairs(Groups.List()) do
		local q = Groups.placed[i]
		if q and (i ~= p.group or p.key) and Mover.Inside(q.box, hx, hy, Mover.OUT) then
			if q.n > 1 then
				local into = Would(p, i, Before(q, hx, hy))
				if into and into.own then
					-- Back where it was taken from.
					local at = Groups.at[p.key]
					into.same = into.x == at.x and into.y == at.y
				end
				return into
			end
			local dx, dy = hx - q.x, hy - q.y
			if math.abs(dx) >= math.abs(dy) then return Would(p, i, dx < 0 and 1 or 2, false) end
			return Would(p, i, dy > 0 and 1 or 2, true)
		end
	end
	if not near then return nil end
	local best, bestFar
	for i in ipairs(Groups.List()) do
		local q = Groups.placed[i]
		local reach = near + math.max(p.w, p.h) * 2
		if q and i ~= p.group and Mover.Inside(q.box, x, y, reach) then
			local tries = q.n == 1 and { { 1, false }, { 2, false }, { 1, true }, { 2, true } } or q.lines == 1 and { { 1 }, { q.n + 1 } } or { { q.n + 1 } }
			for _, t in ipairs(tries) do
				local into = Would(p, i, t[1], t[2])
				local far = into and math.max(math.abs(into.x - x), math.abs(into.y - y))
				if far and far <= near and (not bestFar or far < bestFar) then best, bestFar = into, far end
			end
		end
	end
	return best
end

local open
-- The gap opens: the cards of the group that takes it make room.
function C.Open(p, into)
	open = into
	local mine = {}
	for _, c in ipairs(p.cells) do mine[c.key] = true end
	for k, key in ipairs(into.after.keys) do
		local spot = into.after.spots[k]
		if not mine[key] then Slide(key, into.after.x + spot[1], into.after.y + spot[2]) end
	end
end
function C.Close()
	for _, key in ipairs(open and open.after.keys or {}) do
		local held = Mover.Held()
		if Groups.at[key] and not (held and held.piece.first == key) then Slide(key, Groups.at[key].x, Groups.at[key].y) end
	end
	open = nil
end
function C.Join(p, into, x, y)
	open = nil
	Fly(p, x, y, function()
		return Groups.ByHand(p.first, function() return Groups.Join(p.key or p.group, into.to, into.at, into.upright) end)
	end, SLIDE)
	return IdOf(p.first)
end

---------------------------------------------------------------------------
-- size and shape
---------------------------------------------------------------------------

function HANDS.Base() return Groups.Copy() end
function HANDS.Size(p)
	local size = p.key and Groups.at[p.key].size or Groups.placed[p.group].size
	return size, Groups.SIZE_MIN, Groups.SIZE_MAX, 2
end
-- `middle`: by a corner, begun again each time from `base`, what the hand took hold of.
function HANDS.SetSize(p, size, middle, base)
	local fits, limited
	local function Set()
		Groups.ByHand(p.first, function()
			if base then Groups.From(base) end
			if middle then Groups.Own(p.group, p.placed) end
			if p.key then fits, limited = Groups.ResizeCard(p.key, size) else fits, limited = Groups.Resize(p.group, size) end
		end)
	end
	if base then Set() else C.Slide(Set) end
	return fits or size, limited
end
function HANDS.Reach(p, size)
	-- One card of a group: the card alone, which its corners are round.
	local half = p.key and Card.Cell(size) / 2
	if half then return -half, half, -half, half end
	local l, r, b, t, spots = Groups.Reach(p.group, nil, size)
	local o = Roomy({ x = 0, y = 0, box = { l, r, b, t }, spots = spots, words = p.placed.words, side = p.placed.side })
	return o[1], o[2], o[3], o[4]
end
-- The sizes the others have, which a corner holds at.
function HANDS.Others(p)
	local out = {}
	for key, at in pairs(Groups.at) do
		if p.key and key ~= p.key or at.group ~= p.group then out[#out + 1] = at.size end
	end
	return out
end
function HANDS.Usual(p)
	Groups.ByHand(p.first, function()
		if p.key then return Groups.ResizeCard(p.key, Groups.UsualFor(p.n)) end
		return Groups.UsualSize(p.group)
	end)
end

-- By steps of two; one larger than any the bar gives comes down to the largest at once.
function HANDS.SetGap(p, by)
	local gap = p.gap + 2 * by
	if by < 0 and p.gap > Groups.GAP_MAX then gap = Groups.GAP_MAX end
	C.Slide(function() Groups.ByHand(p.first, function() return Groups.SetGap(p.group, gap) end) end)
end

-- `across` cards side by side: one is a column, all of them a row. `set`: what does it, or
-- only says what it would do.
local function Shape(p, across, set)
	local n, many = p.n, p.n > 6
	set = set or Groups.SetShape
	if across <= 1 then return set(p.group, true, many and n or nil, p.placed) end
	if across >= n then return set(p.group, false, many and n or nil, p.placed) end
	return set(p.group, false, across, p.placed)
end
local function Across(p, shape) return shape == "column" and 1 or shape == "block" and Squarely(p.n) or math.min(p.n, COLUMNS) end

-- "column", "block" or "row".
function HANDS.SetShape(p, shape)
	if shape == p.shape then return end
	C.Slide(function() return Groups.ByHand(p.first, function() return Shape(p, Across(p, shape)) end) end)
end
-- The outline it would have then, nil for the shape it is in.
function HANDS.WouldShape(p, shape)
	local after = shape ~= p.shape and Shape(p, Across(p, shape), Groups.WouldShape)
	return after and Mover.Grown(Roomy(after), Mover.OUT) or nil
end

-- A side pulled by `travel`: one card's width is one card more or less beside each other
-- (the right side) or over each other (the foot). True when the shape changed.
function HANDS.SetSide(p, side, travel, base)
	local cell = Groups.at[p.first].cell + p.gap
	local across
	if side == "right" then
		across = p.across + math.floor(travel / cell + 0.5)
	else
		across = math.ceil(p.n / math.max(1, math.min(p.n, p.down + math.floor(travel / cell + 0.5))))
	end
	across = math.max(1, math.min(p.n, COLUMNS, across))
	-- A column too long for the screen stands on two lines: what was asked for counts.
	if across == (p.asked or p.across) then return false end
	p.asked = across
	Sliding(function()
		Groups.ByHand(p.first, function()
			Groups.From(base)
			Groups.Own(p.group, p.placed)
			return Shape(p, across)
		end)
	end)
	return true
end

---------------------------------------------------------------------------
-- how the cards look while they are moved
---------------------------------------------------------------------------

local state = {}

-- The icon a card shows now.
function C.Icon(key)
	local slot = Groups.Slot(key)
	if slot then return slot.iconFile end
	return faces[key] and faces[key].file or nil
end

-- One card in the hand is drawn a little larger, on a plain copy: no secure frame is ever
-- scaled, and what is kept is the plain place. `lifted`: how much of that, 0 to 1; `from`:
-- the size it had in the hand, where its place has another.
local copy
local function Copy(key, x, y, lifted, from)
	local at = key and Groups.at[key]
	if not at then
		if copy then copy:Hide() end
		return
	end
	if not copy then
		copy = CreateFrame("Frame", nil, UIParent)
		copy:EnableMouse(false)
		copy:SetFrameStrata("TOOLTIP")
		copy:SetFrameLevel(Mover.LEVEL.held + 5)
		copy.look = Layout.Face(copy)
	end
	local large = 1 + (Mover.STYLE.lift - 1) * lifted
	local size = (at.size + ((from or at.size) - at.size) * lifted) * large
	copy.look.icon:SetTexture(C.Icon(key))
	Layout.Dress(copy.look, Groups.Look().frame, size, nil, nil)
	copy:SetSize(at.cell * size / at.size, at.cell * size / at.size)
	copy:ClearAllPoints()
	copy:SetPoint("CENTER", UIParent, "CENTER", x, y)
	copy:Show()
end
function Move.Copied() return copy and copy:IsShown() and copy or nil end

-- A card that stands back is under a thin dark, its word faint: made see-through itself, the
-- gold under its icon would shine through it. In a painted frame, whose rim is no square,
-- the whole card is faint.
local shades = {}
local function Shade(key, at, share)
	local s = shades[key]
	if share >= 1 then
		if s then s:Hide() end
		return
	end
	if not s then
		s = CreateFrame("Frame", nil, UIParent)
		s:EnableMouse(false)
		s:SetFrameStrata(PromptMove.STRATA)
		s.fill = Mover.Solid(s, "OVERLAY", Mover.STYLE.dark)
		s.fill:SetAllPoints(s)
		shades[key] = s
	end
	s.fill:SetAlpha(1 - share)
	s:SetFrameLevel(at.level + 18)
	s:SetSize(at.cell, at.cell)
	s:ClearAllPoints()
	s:SetPoint("CENTER", Frame(key), "CENTER", 0, 0)
	s:Show()
end
function Move.ShadeOf(key) return shades[key] and shades[key]:IsShown() and shades[key].fill:GetAlpha() or 0 end

-- The cards come up to their places as the screen opens, from the left, all of them within
-- `whole` seconds however many they are.
function C.Come(wait, whole)
	local keys, each = {}, 0.18
	for key in pairs(Groups.at) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b)
		local p, q = Groups.at[a], Groups.at[b]
		if p.x ~= q.x then return p.x < q.x end
		return p.y > q.y
	end)
	local apart = math.min(0.02, (whole - each) / math.max(1, #keys - 1))
	for i, key in ipairs(keys) do
		coming[key] = true
		Mover.Glide("come " .. key, 0, 1, each, "out", wait + (i - 1) * apart, true)
	end
end

local function Paint()
	local held, plain = {}, Groups.Look().frame == "plain"
	for _, c in ipairs(state.held and state.held.cells or {}) do held[c.key] = true end
	for key, at in pairs(Groups.at) do
		local come = coming[key] and Mover.Value("come " .. key, 1) or 1
		local slot, f = Groups.Slot(key), Frame(key)
		local only = state.only and Groups.at[state.only]
		local single = held[key] and state.held.single or state.flying == key
		local share = 1
		if single then
			share = 0
		elseif only and only.group == at.group and key ~= state.only then
			share = FAINT
		elseif state.share and not held[key] and key ~= state.one and not state.bright[at.group] and key ~= state.only then
			share = state.share
		end
		if not single then share = Mover.Toward("share " .. key, share, 0.12) end
		if coming[key] and not sliding[key] and not held[key] then Stand(key, at.x, at.y - (Mover.Calm() and 0 or LOW * (1 - come))) end
		if come >= 1 then coming[key] = nil end
		local worded = at.text ~= nil and key ~= state.tag and key ~= state.sized and not single
		if slot then
			slot.face:SetAlpha((plain and share > 0 and 1 or share) * come)
			slot.word:SetAlpha(plain and share > 0 and share or 1)
			slot.word:SetShown(worded)
		elseif f then
			f:SetAlpha((plain and share > 0 and 1 or share) * come)
			f.look.word:SetAlpha(plain and share > 0 and share or 1)
			f.look.word:SetShown(worded)
		end
		Shade(key, at, plain and share > 0 and 1 - (1 - share) * come or 1)
	end
end

-- `only`: the one card the outline is about, the rest of its group faint. `tag`: the card
-- whose word the tag stands for, `sized`: the number. `held`: the piece in the hand, at x, y.
-- `share`: how much is left of what is not concerned, which `bright` (groups) and `one` (a
-- card) are.
function C.Look(new)
	if new.held and not new.held.group then new.held = nil end
	local single = new.held and new.held.single
	if single then flight = nil end
	local key, x, y, v = C.Flight()
	if single then Copy(new.held.first, new.x, new.y, Mover.Value("lift", 1)) else Copy(key, x, y, v, key and flight.size) end
	new.flying = key
	local lit = {}
	for i in ipairs(Groups.List()) do lit[i] = new.bright and new.bright[i] and "1" or "0" end
	new.says = table.concat({ tostring(new.only), tostring(new.tag), tostring(new.sized), tostring(new.one), tostring(new.held and new.held.id),
		tostring(new.share), table.concat(lit), tostring(key) }, "|")
	if new.says == state.says and not Mover.Moving() then return end
	state = new
	Paint()
end

-- Every card lit, over the dimmed game, with nothing to click.
local function Lit()
	local all = {}
	for key in pairs(Groups.at) do
		local slot = Groups.Slot(key)
		if slot then all[slot] = true end
	end
	Moments.Pose(all, true)
	-- Each with the word it would light with.
	for slot in pairs(all) do Card.Write(slot, Card.WordShown(slot)) end
	Faces(true)
	Paint()
end

-- From every Place while the cards are moved, and as the screen opens.
function Move.Show()
	if InCombatLockdown() then return end
	wipe(offset)
	wouldFor = nil
	-- Try it has them as it wants them.
	if Move.trying then
		Faces(false)
	else
		Lit()
	end
	local held = Mover.Held()
	if held and held.piece.group and held.part == "piece" and Groups.at[held.piece.first] then
		held.piece.by.Lift(held.piece)
		held.piece.by.Put(held.piece, held.x, held.y)
	end
	Mover.Stale()
end

---------------------------------------------------------------------------
-- Try it, and the provider
---------------------------------------------------------------------------

function C.Try(over)
	Move.trying = true
	Faces(false)
	Moments.Try.Play(function()
		if Move.trying then over() end
	end)
end
function C.EndTry()
	if not Move.trying then return end
	Move.trying = false
	Moments.Try.Halt()
	if Moments.Moving() then Lit() end
end

Mover.AddCards(C)

-- What is kept of the cards, one step of undo: the groups.
Mover.Track({
	get = Groups.Keep,
	set = Groups.Restore,
})

-- Whether the cards are part of it now.
local joined = false

PromptMove.RegisterProvider({
	active = function() return joined and (Moments.Moving() or not Moments.AnyArmed()) end,
	joined = function() return joined end,
	start = function()
		joined = true
		Moments.Preview(true)
	end,
	stop = function()
		joined = false
		Moments.EndPreview()
	end,
})

-- The move over (Done, Escape, a fight's start before the lockdown).
function Move.Close()
	Move.trying, open, wouldFor, state, flight = false, nil, nil, {}, nil
	-- Nothing of the move is left on a card, and none of them is left on its way.
	for key in pairs(offset) do Rest(key) end
	wipe(coming)
	for key in pairs(Groups.at) do
		local slot = Groups.Slot(key)
		if slot then slot.face:SetAlpha(1) elseif faces[key] then faces[key]:SetAlpha(1) end
	end
	for key, s in pairs(shades) do
		s:Hide()
		local slot = Groups.Slot(key)
		if slot then slot.word:SetAlpha(1) end
	end
	wipe(sliding)
	wipe(offset)
	Faces(false)
	Copy(nil)
end
