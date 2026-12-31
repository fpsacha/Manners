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

-- How long a gap takes to open and a group to close up, and how faint the rest of a group is
-- round the one card the outline is about.
local SLIDE, FAINT, COLUMNS = 0.12, 0.35, 8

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

local function Group(i)
	local p, g = Groups.placed[i], Groups.List()[i]
	if not p then return nil end
	local cells = {}
	for k, key in ipairs(p.keys) do cells[k] = Cell(key) end
	local across, down = Grid(p, g)
	return { id = "g:" .. p.keys[1], by = HANDS, group = i, placed = p, n = p.n, x = p.x, y = p.y, w = p.w, h = p.h, box = p.box, cells = cells,
		gap = g.gap or Groups.GAP, upright = p.upright, across = across, down = down, single = p.n == 1, first = p.keys[1],
		-- The one row somebody has, not where a new player has it. With more, One row does it.
		away = g.place == nil and Groups.Count() == 1 or nil,
		-- The right side of a column, the foot of a row, both of a block.
		sides = p.n > 1 and { right = down > 1, bottom = across > 1 } or nil }
end

-- What the word of a card may write, beside it.
local function Words(at, side)
	if not Groups.Look().words then return { at.x - at.cell / 2, at.x + at.cell / 2, at.y - at.cell / 2, at.y + at.cell / 2 } end
	local half, room, high = at.cell / 2, Card.WORD_GAP + Card.WordRoom(at.size), Card.WORD_GAP + Card.WordHeight(at.size)
	return { at.x - half - (side == "left" and room or 0), at.x + half + (side == "right" and room or 0),
		at.y - half - (side == nil and high or 0), at.y + half }
end

local function One(key)
	local at = Groups.at[key]
	local p = at and Groups.placed[at.group]
	if not p then return nil end
	if p.n == 1 then return Group(at.group) end
	return { id = "c:" .. key, by = HANDS, group = at.group, placed = p, key = key, n = p.n, x = at.x, y = at.y, w = at.cell, h = at.cell,
		box = Words(at, p.side), cells = { Cell(key) }, single = true, first = key }
end

local C = {}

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
-- What the tag needs of a card: where it is and what room its word has.
function C.Card(key)
	local at = Groups.at[key]
	local p = at and Groups.placed[at.group]
	if not p then return nil end
	return { x = at.x, y = at.y, cell = at.cell, side = p.side, gap = Card.WORD_GAP, room = Card.WordRoom(at.size) }
end

function C.Steady(change) return Groups.ByHand(nil, change) end
C.Sizes, C.AllOf, C.IsOneRow, C.CanTidy = Groups.Sizes, Groups.AllOf, Groups.IsOneRow, Groups.CanTidy
C.OneRow, C.Tidy, C.SameSize, C.Step = Groups.OneRow, Groups.Tidy, Groups.SameSize, Groups.Step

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
			f.look.icon:SetTexture(file)
			f.look.word:SetText(word or "")
			Layout.Dress(f.look, look.frame, at.size, look.words and (p.side or "under") or nil, Card.WordRoom(at.size), { word or "" })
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

-- Cards on their way: [key] = { from x, from y, to x, to y, seconds left }, on the screen.
local sliding, offset = {}, {}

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

local function Slide(key, x, y)
	local nx, ny = Now(key)
	local s = sliding[key]
	if s and s[3] == x and s[4] == y or not s and nx == x and ny == y then return end
	sliding[key] = { nx, ny, x, y, SLIDE }
end

-- Every frame of the move screen; true while something is on its way.
function C.Tick(elapsed)
	local any = false
	for key, s in pairs(sliding) do
		any = true
		s[5] = s[5] - (elapsed or 0)
		local k = math.min(1, 1 - s[5] / SLIDE)
		if not Groups.at[key] or k >= 1 then sliding[key] = nil end
		if Groups.at[key] then Stand(key, s[1] + (s[3] - s[1]) * k, s[2] + (s[4] - s[2]) * k) end
	end
	return any
end

-- `change` made, and every card that stands elsewhere after it on its way there.
local function Sliding(change)
	local before = {}
	for key in pairs(Groups.at) do before[key] = { Now(key) } end
	wipe(sliding)
	wipe(offset)
	local answer = change()
	for key, at in pairs(Groups.at) do
		local was = before[key]
		if was and (was[1] ~= at.x or was[2] ~= at.y) then
			Stand(key, was[1], was[2])
			Slide(key, at.x, at.y)
		end
	end
	return answer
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
	offset[p.key] = { x, y }
end
function HANDS.Lift(p)
	-- What is held is over the rest.
	for _, c in ipairs(p.key and p.cells or Group(p.group).cells) do
		local slot, f = Groups.Slot(c.key), Frame(c.key)
		f:SetFrameStrata("TOOLTIP")
		if slot then Moments.SetLevel(slot, Mover.LEVEL.held) else f:SetFrameLevel(Mover.LEVEL.held) end
	end
end
function HANDS.Restore() Sliding(Moments.Place) end

local function IdOf(key)
	local at = Groups.at[key]
	return at and "g:" .. Groups.placed[at.group].keys[1] or nil
end

-- Let go at x, y: a card by itself is a group of its own there.
function HANDS.Save(p, x, y)
	Sliding(function()
		-- The held one is under the hand already.
		for _, c in ipairs(p.cells) do offset[c.key] = nil end
		return Groups.ByHand(p.first, function()
			if p.key then return Groups.Pull(p.key, x, y) end
			return Groups.Move(p.group, x, y)
		end)
	end)
	for _, c in ipairs(p.cells) do
		sliding[c.key] = nil
		if Groups.at[c.key] then Stand(c.key, Groups.at[c.key].x, Groups.at[c.key].y) end
	end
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

function HANDS.Home(p) Sliding(function() return Groups.SavePlace(p.group, "under") end) end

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
				land[#land + 1] = { cx - half, cx + half, cy - half, cy + half }
				x, y = x + cx, y + cy
			end
		end
		would[word] = #land > 0 and { word = word, to = to, at = at, upright = upright, after = after, box = after.box, land = land,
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
function C.Join(p, into)
	open = nil
	Sliding(function()
		return Groups.ByHand(p.first, function() return Groups.Join(p.key or p.group, into.to, into.at, into.upright) end)
	end)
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
	Groups.ByHand(p.first, function()
		if base then Groups.From(base) end
		if middle then Groups.Own(p.group, p.placed) end
		if p.key then fits, limited = Groups.ResizeCard(p.key, size) else fits, limited = Groups.Resize(p.group, size) end
	end)
	return fits or size, limited
end
function HANDS.Reach(p, size) return Groups.Reach(p.group, p.key, size) end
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
	Groups.ByHand(p.first, function() return Groups.SetGap(p.group, gap) end)
end

-- `across` cards side by side: one is a column, all of them a row.
local function Shape(p, across)
	local n, many = p.n, p.n > 6
	if across <= 1 then return Groups.SetShape(p.group, true, many and n or nil, p.placed) end
	if across >= n then return Groups.SetShape(p.group, false, many and n or nil, p.placed) end
	return Groups.SetShape(p.group, false, across, p.placed)
end

-- Row, or Column: the other one of what it is.
function HANDS.Turn(p)
	Sliding(function() return Groups.ByHand(p.first, function() return Shape(p, p.upright and math.min(p.n, COLUMNS) or 1) end) end)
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
	Groups.ByHand(p.first, function()
		Groups.From(base)
		Groups.Own(p.group, p.placed)
		return Shape(p, across)
	end)
	return true
end

---------------------------------------------------------------------------
-- how the cards look while they are moved
---------------------------------------------------------------------------

local state = {}

local function Paint()
	local held = {}
	for _, c in ipairs(state.held and state.held.cells or {}) do held[c.key] = true end
	local words = Groups.Look().words == true
	for key, at in pairs(Groups.at) do
		local slot, f = Groups.Slot(key), Frame(key)
		local only = state.only and Groups.at[state.only]
		local faint = only and only.group == at.group and key ~= state.only
		local worded = words and key ~= state.tag and not (held[key] and state.held.single)
		if slot then
			slot.face:SetAlpha(faint and FAINT or 1)
			slot.word:SetShown(worded)
		elseif f then
			f:SetAlpha(faint and FAINT or 1)
			f.look.word:SetShown(worded)
		end
	end
end

-- `only`: the one card the outline is about, the rest of its group faint. `tag`: the card
-- whose word the tag stands for. `held`: the piece in the hand.
function C.Look(new)
	if new.held and not new.held.group then new.held = nil end
	local held = new.held and new.held.id
	if new.only == state.only and new.tag == state.tag and held == (state.held and state.held.id) then return end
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
	for slot in pairs(all) do Card.Write(slot, Card.WordOf(slot.row)) end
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
	Move.trying, open, wouldFor, state = false, nil, nil, {}
	wipe(sliding)
	wipe(offset)
	Faces(false)
end
