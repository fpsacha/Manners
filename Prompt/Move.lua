-- Manners -- the move screen: one editor for everything Manners shows on screen.
--
-- THE ONE RULE: the white outline is what will move. Point, look at the outline, drag.
--
-- Every piece stands at its real place and size over a game a little dimmed. One frame over
-- all of it (the glass) takes the mouse, and this file says what is under the pointer:
--   a card     the outline goes round its whole group; dragging it moves the group
--   the tag    (a grip and the card's word, where that was; the grip alone on the foot of the
--              icon where a row has no room) or Shift: the outline goes round that one card,
--              and dragging takes it out of its group
--   a corner   the piece grows or shrinks round its middle, which does not move
--   a side     of a chosen group: how many of its cards stand on a line
--   nothing    a click there chooses nothing, and nothing is chosen as it opens; a drag draws
--              a box, and every group with a card in it is chosen, to be moved, sized or made
--              one group together. Ctrl and a click adds a group to them, or takes it away
-- A click chooses and moves nothing: a drag starts after 4 points. A click on a card of the
-- group that is chosen already chooses that card. What is chosen keeps its outline, and is
-- what the toolbar beside it (MoveTools.lua) and the keys are about. How all of it looks is
-- one table (MoveStyle.lua), how it moves and sounds MoveMotion.lua.
--
-- PIECES. A PIECE is a table made anew whenever something changed (Pieces): id, x, y (its
-- middle, from the middle of the screen, in UIParent's units, as every place here), w, h
-- (without its words), box ({ left, right, bottom, top }, what is drawn, words too), out (the
-- same with room for the tag of any of its cards), icon (one card of a group: the card alone), cells
-- ({ x, y, half width, half height, key, rank, clicks }, what takes the click) and `by`, its
-- hands: Put, Save, Restore, Size, SetSize, Usual, Reach. An id is "prompt", "@..." for a
-- thing of a module, "g:<card>" for the group that card is in and "c:<card>" for a card of
-- a group by itself, "s:<card> <card>" for several groups together; it goes on meaning the same as groups are taken apart and joined.
--   A THING (a plain frame's place: the buff prompt here, the banner, the consumables
-- button) is registered by its module: { id, up(), where(), size(), put(x, y), save(x, y),
-- restore(), clicks(), and where it has them sizeGet, sizeSet, sizeMin, sizeMax, sizeUsual,
-- sizeStep, percent, back(), away(), fade(share) }. THE CARDS are Combat's (Modules/Combat/Placement.lua).
--
-- UNDO: every change is one step (Checkpoint, Push); what a host keeps is a TRACKER
-- (Track({ get, set })). What the hand does is kept as it is made, so a crash or a fight
-- loses nothing, and Cancel puts back what was there as the screen opened.
--
-- COMBAT: a fight's start closes it before the lockdown (PromptMove.FightStarted): what is
-- held stays where the hand has it, the keys are let go, and it opens again after the
-- fight. SetPropagateKeyboardInput is never called in a fight, and Lua writes nothing on a
-- secure frame under the lockdown. No fight data is read for any of it.
--
-- The second half is the one mode every Move control opens (PromptMove): the buff prompt
-- unlocked is the mode, Done locks it, and the modules' pieces join as providers.

local _, ns = ...
local L = ns.L
local Prompt = ns.Prompt
local R = Prompt.regions
local InCombatLockdown = _G.InCombatLockdown
local GetTime = _G.GetTime

local Mover = {}
ns.Mover = Mover

-- A drag begins after START points. A snap takes hold SNAP away, a place in a group NEAR;
-- GAP is the usual one beside another piece, EDGE from the screen's edge, OUT from a piece
-- to its outline. The outline goes LINGER seconds after the pointer left.
local START, SNAP, NEAR, GAP, EDGE, OUT = 4, 8, 24, 8, 8, 12
-- Of one card of a group: round the card alone, not its word.
local CLOSE = 6
local STEP, BIG = 1, 10
local LINGER, JOIN_AFTER, PULL_SECONDS, RUN, KEEP, TWICE = 0.2, 0.1, 0.1, 0.9, 200, 0.4
-- With nothing chosen the light goes to a piece the pointer has rested on this long.
local REST = 0.08
Mover.OUT = OUT
-- A corner is grabbed in a square this big, a side this deep (both on the outline).
-- Of one card beside another in its group a corner reaches further over its own icon, so
-- that it is LEAST deep without the neighbour's, which is always the neighbour's.
local CORNER, SIDE, LEAST = 24, 12, 16
local GUARD = "move screen"

local open, host = false, nil
local chosen, pointed, awayAt
-- What the light is on with nothing chosen, and since when the pointer is on what it is on.
local rested, pointedAt
-- The outline shown as it opens, until the pointer comes onto something.
local shown
local tag
local pressed, held, lastClick
-- The box that is being drawn round pieces: { from x, from y, to x, to y, was (the id chosen
-- before), with (the piece it adds to) }.
local rope
local trying, asking = false, false
local dirty = true
local keys

local function Saved()
	local db = ns.db and ns.db.profile
	return db and type(db.moments) == "table" and db.moments or {}
end
function Mover.SnapOn() return Saved().moveSnap ~= false end
function Mover.ToggleSnap()
	Saved().moveSnap = not Mover.SnapOn()
	Mover.Sound(Mover.SnapOn() and "on" or "off")
	Mover.Repaint()
	if ns.RefreshOptionsDisplay then ns.Guard("options repaint", ns.RefreshOptionsDisplay) end
end
local function Round(v) return math.floor(v + 0.5) end
local function Alt() return IsAltKeyDown ~= nil and IsAltKeyDown() and true or false end
local function Ctrl() return IsControlKeyDown ~= nil and IsControlKeyDown() and true or false end
local function Shift() return IsShiftKeyDown ~= nil and IsShiftKeyDown() and true or false end

Mover.Shift = Shift

-- A size `steps` steps of two further on, on even numbers: an odd one goes to the next first.
function Mover.Even(v, steps)
	if steps > 0 then return (math.floor(v / 2 + 1e-6) + steps) * 2 end
	return (math.ceil(v / 2 - 1e-6) + steps) * 2
end

-- The screen's size in UIParent's units; nil where the client cannot say.
local function Screen()
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	if type(sw) ~= "number" or type(sh) ~= "number" or sw <= 0 or sh <= 0 then return nil end
	return sw, sh
end
Mover.Screen = Screen

-- The pointer, from the middle of the screen.
local function Pointer()
	local get = _G.GetCursorPosition
	local sw, sh = Screen()
	if type(get) ~= "function" or not sw then return nil end
	local x, y = get()
	local s = UIParent:GetEffectiveScale()
	if type(x) ~= "number" or type(y) ~= "number" or type(s) ~= "number" or s <= 0 then return nil end
	return x / s - sw / 2, y / s - sh / 2
end
Mover.Pointer = Pointer

---------------------------------------------------------------------------
-- snapping: pure
---------------------------------------------------------------------------

-- As far from a thing as two of its line are from each other, or in the middle between two:
-- where the middle goes, by how much that is off, and { mode, the two }. `boxes` as for Axis,
-- `cross` and `across` the piece's middle and half its size the other way.
local function Evenly(v, half, boxes, i, cross)
	local line = {}
	for _, b in ipairs(boxes) do if math.abs(b[3 - i] - cross) <= SNAP then line[#line + 1] = b end end
	table.sort(line, function(a, b) return a[i] < b[i] end)
	local best, off, what
	local function Try(t, mode, a, b)
		local d = math.abs(v - t)
		if d <= SNAP and (not off or d < off) then best, off, what = t, d, { mode = mode, a, b } end
	end
	for n = 1, #line - 1 do
		local a, b = line[n], line[n + 1]
		local from, to = a[i] + a[i + 2], b[i] - b[i + 2]
		if to > from then
			Try(b[i] + b[i + 2] + to - from + half, "after", a, b)
			Try(a[i] - a[i + 2] - (to - from) - half, "before", a, b)
			if to - from > 2 * half then Try((from + to) / 2, "between", a, b) end
		end
	end
	return best, off, what
end

-- One axis. v is the piece's middle, half its half size; a box is { x, y, half width, half
-- height } (i = 1 for x, 2 for y); lo and hi the screen's edges. The nearest within SNAP of:
-- lined up with a box's middle or edge, the usual gap beside it, as far from it as the next
-- two of that line are from each other, the screen's middle, or EDGE in from its edges. A card lines up with a card, but beside another and at the screen's
-- edge its word counts too: `low` and `high`, how far the piece reaches each way with it, and
-- a box's own { left, right, bottom, top } in b.box; `other` and `across` its middle and half its
-- size the other way. Answers where the middle goes, the line
-- to draw (nil for none) and what it lined up with: a box, the "middle", "low" or "high"
-- end of the screen, or Evenly's.
local function Axis(v, half, boxes, i, lo, hi, low, high, other, across)
	local best, bestD, line, with, nearest
	-- Of two lined up alike the nearer one, `far` its distance the other way.
	local function Try(o, t, what, far)
		local d = math.abs(v + o - t)
		far = far or math.huge
		if d <= SNAP and (not bestD or d < bestD or d == bestD and far < nearest) then best, bestD, line, with, nearest = t - o, d, t, what, far end
	end
	if lo then
		Try(0, (lo + hi) / 2, "middle")
		Try(-low, lo + EDGE, "low")
		Try(high, hi - EDGE, "high")
	end
	for _, b in ipairs(boxes) do
		local c, h = b[i], b[i + 2]
		local box = b.box
		local what, far = box or b, math.abs(b[3 - i] - (other or 0))
		Try(0, c, what, far)
		Try(-half, c - h, what, far)
		Try(half, c + h, what, far)
		-- A gap is one only between things that stand side by side.
		if far < (across or math.huge) + b[5 - i] then
			Try(-low, (box and box[2 * i] or c + h) + GAP, what, far)
			Try(high, (box and box[2 * i - 1] or c - h) - GAP, what, far)
		end
	end
	local even, off, two = Evenly(v, half, boxes, i, other or 0)
	if even and (not bestD or off <= bestD) then return even, even, two end
	return best or v, line, with
end

-- Where a W x H piece dragged to x, y lands among `boxes`, the guide lines (nil, nil for
-- none) and what each lined up with. screen: { left, right, bottom, top }, nil where the client cannot say. `reach`:
-- how far the piece goes from its middle, { left, right, bottom, top }; W and H by default.
function Mover.Snap(x, y, W, H, boxes, screen, reach)
	local gx, gy, wx, wy
	reach = reach or { W / 2, W / 2, H / 2, H / 2 }
	x, gx, wx = Axis(x, W / 2, boxes, 1, screen and screen[1], screen and screen[2], reach[1], reach[2], y, H / 2)
	y, gy, wy = Axis(y, H / 2, boxes, 2, screen and screen[3], screen and screen[4], reach[3], reach[4], x, W / 2)
	return x, y, gx, gy, wx, wy
end

---------------------------------------------------------------------------
-- the pieces
---------------------------------------------------------------------------

local things, cards = {}, nil
local made

-- A thing's hands.
local THING = {}
function THING.Put(p, x, y) p.thing.put(x, y) end
function THING.Restore(p) p.thing.restore() end
function THING.Aside() return 0, 0 end
function THING.Save(p, x, y)
	Mover.Steady(function() p.thing.save(x, y) end)
	return p.id
end
function THING.Size(p)
	local t = p.thing
	if not t.sizeSet then return nil end
	return t.sizeGet(), t.sizeMin, t.sizeMax, t.sizeStep, t.percent
end
-- As large as leaves it on the screen; `middle`: its middle does not move.
function THING.SetSize(p, size, middle)
	local t = p.thing
	local now, sw, sh = p.size0, Screen()
	size = math.max(t.sizeMin, math.min(t.sizeMax, size))
	local room = sw and math.max(now, now * math.min((sw / 2 - math.abs(p.x)) / (p.w / 2), (sh / 2 - math.abs(p.y)) / (p.h / 2)))
	local fits = room and math.max(t.sizeMin, math.min(size, math.floor(room / t.sizeStep + 1e-6) * t.sizeStep)) or size
	fits = math.max(fits, math.min(now, size))
	Mover.Steady(function()
		t.sizeSet(fits)
		if middle then t.save(p.x, p.y) end
	end)
	return fits, fits < size
end
function THING.Usual(p) return THING.SetSize(p, p.thing.sizeUsual, true) end
function THING.Reach(p, size)
	local k = size / p.size0
	return -p.w * k / 2, p.w * k / 2, -p.h * k / 2, p.h * k / 2
end

function Mover.AddThing(t) things[#things + 1] = t end
function Mover.AddCards(c) cards = c end
-- The cards' hands, while they are in the screen.
function Mover.Cards() return open and cards and cards.up() and cards or nil end

-- `change` made with no fight card stepping aside for it.
function Mover.Steady(change)
	local c = Mover.Cards()
	if c then return c.Steady(change) end
	return change()
end

local function ThingPiece(t)
	if not t.up() then return nil end
	local x, y = t.where()
	local w, h = t.size()
	if type(x) ~= "number" or type(w) ~= "number" then return nil end
	return { id = t.id, by = THING, thing = t, x = x, y = y, w = w, h = h, size0 = t.sizeGet and t.sizeGet(),
		box = { x - w / 2, x + w / 2, y - h / 2, y + h / 2 },
		cells = { { x, y, w / 2, h / 2, rank = 0, clicks = t.clicks == nil or t.clicks() } } }
end

-- What the things cover, as boxes.
function Mover.ThingBoxes()
	local out = {}
	for _, t in ipairs(open and things or {}) do
		local p = ThingPiece(t)
		if p then out[#out + 1] = p.box end
	end
	return out
end

-- Every piece that is up: the things, then the groups of cards.
function Mover.Pieces()
	if made then return made end
	made = {}
	for _, t in ipairs(things) do made[#made + 1] = ThingPiece(t) end
	local c = Mover.Cards()
	if c then for _, p in ipairs(c.Pieces()) do made[#made + 1] = p end end
	return made
end

-- The piece an id means now, nil for one that is gone. A card that is all of its group is
-- the group.
function Mover.Find(id)
	if not id then return nil end
	local key = id:match("^[gc]:(.*)$")
	if key then
		local c = Mover.Cards()
		return c and c.Find(key, id:sub(1, 1) == "c") or nil
	end
	local several = id:match("^s:(.*)$")
	if several then
		local c = Mover.Cards()
		return c and c.Several(several) or nil
	end
	for _, p in ipairs(Mover.Pieces()) do
		if p.id == id then return p end
	end
	return nil
end
local Find = Mover.Find

-- Something moved or changed: read again, and drawn again.
function Mover.Stale()
	made = nil
	dirty = true
end

-- A box { left, right, bottom, top } made larger by `by` on every side.
function Mover.Grown(b, by) return { b[1] - by, b[2] + by, b[3] - by, b[4] + by } end

function Mover.Chosen() return Find(chosen) end
function Mover.Pointed() return Find(pointed) end
function Mover.Rested() return Find(rested) end
function Mover.Held() return held end
function Mover.Rope() return rope end
function Mover.Dragging() return held ~= nil end
function Mover.Trying() return trying end
function Mover.Asking() return asking end
-- Until the pointer first comes onto something.
function Mover.Opening() return shown ~= nil end

-- Of what is chosen and what is pointed at, the one with the corners, and the other, which has
-- a thin line and nothing to grab. One card of the chosen group pointed at by its tag leads.
function Mover.Lead()
	local mine, other = Find(chosen), Find(pointed)
	if not (mine and other) then return mine or other end
	if other.key and not mine.key and other.group == mine.group then return other end
	return mine, other.id ~= mine.id and other or nil
end

function Mover.Choose(id)
	local p = Find(id)
	chosen = p and p.id or nil
	shown, dirty = nil, true
end

---------------------------------------------------------------------------
-- what is under the pointer
---------------------------------------------------------------------------

local function Inside(b, x, y, by)
	by = by or 0
	return x >= b[1] - by and x <= b[2] + by and y >= b[3] - by and y <= b[4] + by
end
Mover.Inside = Inside

-- The outline of a piece: { left, right, bottom, top }.
function Mover.Outline(p)
	if p.icon then return Mover.Grown(p.icon, CLOSE) end
	return Mover.Grown(p.out or p.box, OUT)
end

local CORNERS = { { 1, 4 }, { 2, 4 }, { 1, 3 }, { 2, 3 } }

-- What takes the click of a cell, as a box.
function Mover.CellBox(c) return { c[1] - c[3], c[1] + c[3], c[2] - c[4], c[2] + c[4] } end

-- How far over its own card a corner of one card of a group is grabbed, at edge `e`: further
-- where a neighbour is near, whose icon is always its own (Handle).
local function Inward(p, whole, e)
	local mine, across, out = p.icon, e < 3 and 3 or 1, CORNER / 2 + CLOSE
	for _, c in ipairs(whole.cells) do
		local b = Mover.CellBox(c)
		if c.key ~= p.key and b[across] < mine[across + 1] and b[across + 1] > mine[across] then
			local gap = e % 2 == 0 and b[e - 1] - mine[e] or e % 2 == 1 and mine[e] - b[e + 1] or 0
			if gap > -1 then out = math.min(out, math.max(0, gap) / 2) end
		end
	end
	return math.max(CORNER / 2 - CLOSE, LEAST - out)
end

-- Whether x, y is where the corner at the edges `h` and `v` of a piece is grabbed.
local function OnCorner(p, o, h, v, x, y)
	if not p.icon then return math.abs(x - o[h]) <= CORNER / 2 and math.abs(y - o[v]) <= CORNER / 2 end
	local whole = Mover.Find("g:" .. p.key)
	for _, c in ipairs(whole.cells) do
		if c.key ~= p.key and Mover.Inside(Mover.CellBox(c), x, y) then return false end
	end
	local function On(e, at)
		local past = (at - p.icon[e]) * (e % 2 == 0 and 1 or -1)
		return past <= CORNER / 2 + CLOSE and past >= -Inward(p, whole, e)
	end
	return On(h, x) and On(v, y)
end

-- A corner or a side of a piece's outline at x, y: corners win. A corner answers its two
-- directions, a side "right" or "bottom", of a chosen group alone (`sides`).
local function Handle(p, x, y, sides)
	local o = Mover.Outline(p)
	if p.by.Size(p) then
		for _, c in ipairs(CORNERS) do
			if OnCorner(p, o, c[1], c[2], x, y) then
				return "corner", { c[1] == 1 and -1 or 1, c[2] == 3 and -1 or 1 }
			end
		end
	end
	sides = sides and p.sides or {}
	if sides.right and math.abs(x - o[2]) <= SIDE / 2 and y > o[3] and y < o[4] then return "side", "right" end
	if sides.bottom and math.abs(y - o[3]) <= SIDE / 2 and x > o[1] and x < o[2] then return "side", "bottom" end
	return nil
end

-- Every piece with a card or a frame at x, y: the one that is chosen first, then the top one.
local function Under(x, y)
	local out, mine, cards = {}, Find(chosen), Mover.Cards()
	for _, p in ipairs(Mover.Pieces()) do
		for _, c in ipairs(p.cells) do
			-- A card on its way is where it is seen as well.
			local sx, sy = c[1], c[2]
			if c.key and cards then sx, sy = cards.Now(c.key) end
			if math.abs(x - c[1]) <= c[3] and math.abs(y - c[2]) <= c[4] or sx and math.abs(x - sx) <= c[3] and math.abs(y - sy) <= c[4] then
				-- One card chosen by itself is its own piece.
				-- So are several.
				if mine and (mine.key and c.key == mine.key or mine.set and p.group and mine.set[p.group]) then p = mine end
				out[#out + 1] = { p = p, key = c.key, rank = c.rank, first = mine ~= nil and p.id == mine.id }
				break
			end
		end
	end
	table.sort(out, function(a, b)
		if a.first ~= b.first then return a.first end
		return a.rank > b.rank
	end)
	return out
end

-- What is at x, y: { part, id, dir, key }. `part`: "corner", "side", "tag" or "piece".
local function At(x, y)
	if Mover.OnPlate and Mover.OnPlate(x, y) then return nil end
	-- The outline with the corners has the first word.
	local up = { Mover.Lead() }
	if up[1] then
		local part, dir = Handle(up[1], x, y, up[1].id == chosen)
		if part then return { part = part, id = up[1].id, dir = dir } end
	end
	local box = tag and Mover.TagBox and Mover.TagBox(tag)
	if box and Inside(box, x, y) then return { part = "tag", id = "c:" .. tag, key = tag } end
	local under = Under(x, y)
	if under[1] then return { part = "piece", id = under[1].p.id, key = under[1].key, under = under } end
	-- From a card to its tag, and between the cards of a group.
	for i = 1, 2 do
		local p = up[i]
		if p and Inside(Mover.Outline(p), x, y) then return { part = "piece", id = p.id, space = true } end
	end
	for _, p in ipairs(Mover.Pieces()) do
		if Inside(p.box, x, y) then return { part = "piece", id = p.id, space = true } end
	end
	return nil
end

-- Shift is the tag of the card under the pointer.
local function Alone(at)
	if at and at.part == "piece" and at.key and Shift() then
		local one = Find("c:" .. at.key)
		if one then return { part = "piece", id = one.id, key = at.key } end
	end
	return at
end

-- The tag is on the last card of a group that was pointed at, while the pointer is inside
-- the group's outline.
local function TagFor(at, x, y)
	if at and at.key then
		local c = Mover.Cards()
		local one = c and c.Find(at.key, true)
		return one and one.key or nil
	end
	local group = tag and Find("g:" .. tag)
	if group and (at or Inside(Mover.Outline(group), x, y)) then
		if at and at.part == "piece" and at.id ~= group.id and at.id ~= "c:" .. tag then return nil end
		return tag
	end
	return nil
end

local function Point(x, y)
	local at = Alone(At(x, y))
	local id = at and at.id or nil
	local now = GetTime()
	local new, on = pointed, not (at and at.id:sub(1, 2) == "s:") and TagFor(at, x, y) or nil
	if id then
		new, awayAt, shown = id, nil, nil
	elseif pointed and pointed ~= shown then
		awayAt = awayAt or now
		if now - awayAt >= LINGER then new, awayAt = nil, nil else on = on or tag end
	end
	-- A corner or a side answers the pointer as well.
	local was = Mover.over
	local grip = at and at.dir and (type(at.dir) == "table" and at.dir[1] .. at.dir[2] or at.dir) or nil
	if new ~= pointed then pointedAt = now end
	if new ~= pointed or on ~= tag or grip ~= (was and was.grip) then
		pointed, tag, dirty = new, on, true
	end
	if pointed and pointed ~= rested and now - pointedAt >= REST then rested, dirty = pointed, true end
	if at then at.grip = grip end
	Mover.over = at
end

---------------------------------------------------------------------------
-- undo and redo
---------------------------------------------------------------------------

local trackers = {}
local undo, redo, base = {}, {}, nil
local lastStep, lastRun

function Mover.Track(t) trackers[#trackers + 1] = t end

function Mover.Snapshot()
	local snap = {}
	for i, t in ipairs(trackers) do snap[i] = t.get() end
	return snap
end

-- `slide`: how the cards go there; all of them together, by default.
local function Restore(snap, slide)
	if InCombatLockdown() or not snap then return end
	local cards = Mover.Cards()
	-- What a button would have made of them is another thing now.
	if Mover.Unsee then Mover.Unsee() end
	slide = slide or cards and cards.Slide or function(change) change() end
	slide(function()
		for i, t in ipairs(trackers) do
			if snap[i] ~= nil then ns.Guard(GUARD, t.set, snap[i]) end
		end
	end)
	Mover.Stale()
	Mover.Repaint()
end

-- `snap` (what was there before) is one step that can be undone; what was undone and not
-- done again is forgotten.
function Mover.Push(snap)
	undo[#undo + 1] = snap
	if #undo > KEEP then table.remove(undo, 1) end
	redo = {}
	dirty = true
end

-- Before a change is made: what is there now becomes a step. `run`, a word for what is
-- being done: the same again within RUN seconds is the same step.
function Mover.Checkpoint(run)
	if InCombatLockdown() or not open then return end
	local now = GetTime()
	if run and run == lastRun and now - lastStep < RUN then
		lastStep = now
		return
	end
	lastRun, lastStep = run, now
	Mover.Push(Mover.Snapshot())
end

-- Whether two of a tracker's answers say the same.
local function Same(a, b)
	if type(a) ~= "table" or type(b) ~= "table" then return a == b end
	for k, v in pairs(a) do if not Same(v, b[k]) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end

-- `change` made as one step (`run` as for Checkpoint), and as none where it changed nothing:
-- a gap already at nothing, a size the screen allows no more of.
function Mover.Stepped(run, change)
	if InCombatLockdown() or not open then return end
	local now = GetTime()
	local before = not (run == lastRun and now - lastStep < RUN) and Mover.Snapshot() or nil
	local answer, more = change()
	if not before then
		lastStep = now
	elseif not Same(before, Mover.Snapshot()) then
		lastRun, lastStep = run, now
		Mover.Push(before)
	end
	return answer, more
end

local function Back(from, to)
	if #from == 0 or InCombatLockdown() or held or rope then return false end
	to[#to + 1] = Mover.Snapshot()
	lastRun = nil
	Restore(table.remove(from))
	return true
end
function Mover.Undo() return Back(undo, redo) end
function Mover.Redo() return Back(redo, undo) end
function Mover.Dirty() return #undo > 0 end
Mover.CanUndo = Mover.Dirty
function Mover.CanRedo() return #redo > 0 end

-- Everything as it was when the screen opened.
function Mover.Revert()
	if not base or InCombatLockdown() then return false end
	undo, redo, lastRun = {}, {}, nil
	Restore(base)
	return true
end

---------------------------------------------------------------------------
-- the hand
---------------------------------------------------------------------------

-- What a held piece lines up with: the others (of `pieces`, or all that are up), and how far each
-- reaches with its words.
local function Boxes(but, pieces)
	local out = {}
	for _, p in ipairs(pieces or Mover.Pieces()) do
		if p.id ~= but.id and not (p.group and (p.group == but.group or but.set and but.set[p.group])) then
			-- `icons`: without the words, for the mark on an edge that lines up.
			p.box.icons = { p.x - p.w / 2, p.x + p.w / 2, p.y - p.h / 2, p.y + p.h / 2 }
			out[#out + 1] = { p.x, p.y, p.w / 2, p.h / 2, box = p.box }
		end
	end
	return out
end

Mover.Boxes, Mover.NEAR = Boxes, NEAR

local function Edges()
	local sw, sh = Screen()
	return sw and { -sw / 2, sw / 2, -sh / 2, sh / 2 } or nil
end

-- The hand closes on what it pressed.
local function Grab(at)
	local p = Find(at.id)
	if not p or InCombatLockdown() then return end
	held = { part = at.part == "tag" and "piece" or at.part, id = p.id, piece = p, x = p.x, y = p.y, x0 = p.x, y0 = p.y,
		px = at.x, py = at.y, dx = p.x - at.x, dy = p.y - at.y, snap = Mover.Snapshot(), at = GetTime(), dir = at.dir }
	chosen, shown, pointed, tag = p.id, nil, nil, nil
	if held.part == "piece" then
		Mover.Dragged(p)
		Mover.Sound("lift")
		Mover.Cursor(true)
		Mover.End("lift")
		Mover.Glide("lift", 0, 1, PULL_SECONDS)
		-- Taken while it was still on its way: from where it is seen, under the hand at once.
		held.ax, held.ay = p.by.Aside(p)
		held.boxes, held.edges = Boxes(p), Edges()
		held.beyond = { p.x - p.box[1], p.box[2] - p.x, p.y - p.box[3], p.box[4] - p.y }
		if p.key then
			-- Taken by its tag it slides under the hand.
			local reach = p.w * 0.3
			held.tx, held.ty = math.max(-reach, math.min(reach, held.dx)), math.max(-reach, math.min(reach, held.dy))
		end
		if p.by.Lift then p.by.Lift(p) end
	else
		held.base = p.by.Base and p.by.Base(p)
	end
	if held.part == "corner" then
		-- Which size puts that corner where the hand is: looked up, not worked out.
		local _, low, high, step = p.by.Size(p)
		held.reach, held.size0 = {}, p.by.Size(p)
		for size = low, high + 1e-6, step >= 1 and 1 or step do
			local l, r, b, t = p.by.Reach(p, size)
			held.reach[#held.reach + 1] = { size, at.dir[1] < 0 and l or r, at.dir[2] < 0 and b or t }
		end
		local b = p.icon or p.out or p.box
		local x, y = at.dir[1] < 0 and b[1] or b[2], at.dir[2] < 0 and b[3] or b[4]
		held.ox, held.oy = x - at.x, y - at.y
	end
	Mover.Stale()
end

-- The held piece where the hand has it: lined up, or shown its place in a group.
local function Carry(x, y)
	local d = held
	local dx, dy = d.dx, d.dy
	local left = Mover.Calm() and 0 or (1 - math.min(1, (GetTime() - d.at) / PULL_SECONDS)) ^ 3
	if d.tx then dx, dy = d.tx + (dx - d.tx) * left, d.ty + (dy - d.ty) * left end
	dx, dy = dx + d.ax * left, dy + d.ay * left
	local free = Alt()
	d.x, d.y, d.gx, d.gy, d.wx, d.wy = x + dx, y + dy, nil, nil, nil, nil
	d.whole = Mover.SnapOn() and not free
	local c = d.piece.group and Mover.Cards()
	local into = c and not free and c.Over(d.piece, x, y, d.x, d.y, Mover.SnapOn() and NEAR or nil) or nil
	local word = into and into.word
	if word ~= d.intoWord then
		d.intoWord, d.intoAt = word, GetTime()
		if d.into then c.Close() end
		d.into = nil
	end
	if into and not d.into and GetTime() - d.intoAt >= JOIN_AFTER then
		d.into = into
		c.Open(d.piece, into)
		Mover.Sound("catch")
	end
	local gx, gy = d.lastX, d.lastY
	if not into and d.whole then d.x, d.y, d.gx, d.gy, d.wx, d.wy = Mover.Snap(d.x, d.y, d.piece.w, d.piece.h, d.boxes, d.edges, d.beyond) end
	local sw, sh = Screen()
	if d.piece.thing and sw then
		-- The client keeps these frames whole on the screen (a card may stand partly off it).
		local rx, ry = math.max(0, (sw - d.piece.w) / 2), math.max(0, (sh - d.piece.h) / 2)
		d.x, d.y = math.max(-rx, math.min(rx, d.x)), math.max(-ry, math.min(ry, d.y))
	end
	d.lastX, d.lastY = d.gx, d.gy
	if d.gx and d.gx ~= gx or d.gy and d.gy ~= gy then Mover.Sound("catch") end
	d.piece.by.Put(d.piece, d.x, d.y)
end

-- The largest step nearest to the hand; a size another group has holds a little.
local function Stretch(x, y)
	local d = held
	local want, near
	for _, r in ipairs(d.reach) do
		local ex, ey = d.piece.x + r[2] - (x + d.ox), d.piece.y + r[3] - (y + d.oy)
		local far = ex * ex + ey * ey
		if not near or far < near then want, near = r[1], far end
	end
	local caught = want == d.reach[1][1] or want == d.reach[#d.reach][1]
	for _, size in ipairs(d.piece.by.Others and d.piece.by.Others(d.piece) or {}) do
		if math.abs(want - size) <= 1.5 then want, caught = size, true end
	end
	if want == d.want then return end
	local stopped = d.limited
	d.want = want
	d.size, d.limited = d.piece.by.SetSize(d.piece, want, true, d.base)
	if d.limited and not stopped then
		-- As far as the screen goes.
		Mover.Refuse("hand")
		caught = true
	end
	if caught then Mover.Sound("catch") end
	Mover.Stale()
end

local function Shape(x, y)
	local d = held
	local travel = d.dir == "right" and x - d.px or d.py - y
	if d.piece.by.SetSide(d.piece, d.dir, travel, d.base) then
		d.changed = true
		Mover.Sound("catch")
		Mover.Stale()
	end
end

local function Step(x, y)
	if held.part == "piece" then return Carry(x, y) end
	if held.part == "corner" then return Stretch(x, y) end
	return Shape(x, y)
end

-- The hand opens. `still`: a fight, or the screen closing; it stays where it is and joins
-- nothing.
local function Drop(still)
	local d = held
	held = nil
	Mover.Cursor(false)
	if InCombatLockdown() then return end
	local p = d.piece
	if d.part == "piece" then
		local c = p.group and Mover.Cards()
		if not still then Mover.Sound("drop") end
		if d.x == d.x0 and d.y == d.y0 and not d.into then
			p.by.Restore(p, d.x, d.y)
		elseif d.into and not still then
			chosen = c.Join(p, d.into, d.x, d.y) or chosen
			Mover.Shine(d.into.land, d.into.out)
			if not (d.into.same) then Mover.Push(d.snap) end
		else
			local x, y = d.x, d.y
			if d.whole then x, y = Round(x), Round(y) else x, y = Round(x * 10) / 10, Round(y * 10) / 10 end
			chosen = p.by.Save(p, x, y, not still) or chosen
			Mover.Push(d.snap)
			-- A group comes down as well, its shadow closing.
			if not still and not (p.single and p.group) then Mover.Glide("settle", 1, 0, 0.12) end
		end
	elseif d.changed or d.size and d.size ~= d.size0 then
		Mover.Push(d.snap)
	elseif d.size then
		Restore(d.snap)
	end
	lastRun = nil
	Mover.Stale()
	local now = Find(chosen)
	chosen = now and now.id or nil
	if Mover.PlaceBar and not still then Mover.PlaceBar() end
end

-- What is held goes back where it was, by Escape.
local function LetGo()
	local d = held
	held, pressed = nil, nil
	Mover.Cursor(false)
	local p = d.piece
	local cards = d.part == "piece" and (p.group or p.set) and Mover.Cards()
	if not InCombatLockdown() then Restore(d.snap, cards and function(change) return cards.Back(p, d.x, d.y, change) end) end
	Mover.Stale()
end

-- A press that moved nothing: it chooses. A second at the same spot has the next piece
-- under it, and on a corner the usual size.
local function Click(at)
	local last, now = lastClick, GetTime()
	local again = last and math.abs(last.x - at.x) < START and math.abs(last.y - at.y) < START and last or nil
	if at.part == "corner" and again and again.part == "corner" and now - again.at <= TWICE then
		local p = Find(at.id)
		lastClick = nil
		Mover.Checkpoint()
		p.by.Usual(p)
		Mover.Stale()
		return Mover.Choose(at.id)
	end
	local id = at.id
	local under = at.under
	if at.key and Ctrl() and Mover.Cards() then
		lastClick = nil
		Mover.Choose(Mover.Cards().Toggle(Find(chosen), at.key))
		pointed = chosen
		return
	end
	if again and again.id == chosen and under and #under > 1 then
		id = under[2].p.id
	elseif id == chosen and at.part == "piece" and at.key then
		-- The group is chosen already: the card of it.
		-- Of several, the group that was clicked.
		local one = Find((id:sub(1, 2) == "s:" and "g:" or "c:") .. at.key)
		id = one and one.id or id
	end
	Mover.Choose(id)
	-- One card chosen, and another of its group clicked: the group again.
	pointed = chosen
	lastClick = { x = at.x, y = at.y, at = now, id = chosen, part = at.part }
end

-- A box drawn from empty ground, to x, y: the groups with a card in it are chosen as it goes.
local function Draw(x, y)
	rope[3], rope[4] = x, y
	local c = Mover.Cards()
	local box = { math.min(rope[1], x), math.max(rope[1], x), math.min(rope[2], y), math.max(rope[2], y) }
	chosen = c and c.Within(box, rope.with) or nil
	dirty = true
end

function Mover.Down(button)
	if not open or button ~= "LeftButton" or InCombatLockdown() then return end
	Mover.EndField()
	if trying then return Mover.EndTry() end
	local x, y = Pointer()
	if not x then return end
	if asking then Mover.Ask(false) end
	Mover.HintSeen()
	Point(x, y)
	pressed = Mover.over or { part = "nothing" }
	pressed.x, pressed.y = x, y
end

function Mover.Up(button)
	if button ~= "LeftButton" then return end
	local at = pressed
	pressed = nil
	if rope then
		rope, dirty = nil, true
	elseif held then
		local x, y = Pointer()
		if x then Step(x, y) end
		Drop()
	elseif at and open then
		Click(at)
	end
	Mover.Repaint()
end

-- Every frame while the screen is up.
function Mover.Tick(elapsed)
	if not open then return end
	if InCombatLockdown() then return Mover.Close() end
	if not trying then
		local x, y = Pointer()
		if x then
			if pressed and not held and pressed.id and (math.abs(x - pressed.x) >= START or math.abs(y - pressed.y) >= START) then
				Grab(pressed)
			end
			if pressed and not (held or rope or pressed.id) and Mover.Cards() and (math.abs(x - pressed.x) >= START or math.abs(y - pressed.y) >= START) then
				rope = { pressed.x, pressed.y, was = chosen, with = Ctrl() and Find(chosen) or nil }
				shown, pointed, tag = nil, nil, nil
			end
			if held then
				Step(x, y)
				dirty = true
			elseif rope then
				if x ~= rope[3] or y ~= rope[4] then Draw(x, y) end
			elseif not pressed then
				Point(x, y)
			end
			if Mover.TickTools then Mover.TickTools(x, y) end
		end
	end
	if Mover.TickButtons then ns.Guard(GUARD, Mover.TickButtons, elapsed) end
	-- What began this frame is on its way in it.
	if Mover.TickMotion(elapsed) then dirty = true end
	local c = Mover.Cards()
	if c and c.Tick() then dirty = true end
	if Mover.TickArt then Mover.TickArt(elapsed) end
	if dirty then Mover.Repaint() end
end

-- A piece made bigger or smaller by the wheel, a key or the bar: to the next even sizes, or by
-- a twentieth of a thing sized by share; `one`: by a single point. `exact`: made that size.
function Mover.Grow(id, steps, one, exact)
	local p = Find(id)
	local now, low, high, step = nil, nil, nil, nil
	if p then now, low, high, step = p.by.Size(p) end
	if not now or held or rope or not open or InCombatLockdown() then return false end
	local want = exact
	if want then want = Round(want * 100) / 100
	elseif step < 1 then want = one and now + steps / 100 or Round((now + steps * step) / step) * step
	else want = one and now + steps or Mover.Even(now, steps) end
	want = math.max(low, math.min(high, want))
	local size, limited = now, false
	-- A number for several is the size of each.
	local set = exact and p.by.Exactly or p.by.SetSize
	if want ~= now or exact and p.by.Exactly then size, limited = Mover.Stepped((exact and "exact " or "size ") .. p.id, function() return set(p, want) end) end
	Mover.Stale()
	-- As small or as large as it can be: the number says so all the same.
	if want == now or limited then Mover.Refuse("hand") else Mover.Pulse("hand") end
	if want == now or limited then Mover.Refuse("size") end
	if want ~= now then Mover.Sound("catch") end
	Mover.Note(id, size, limited)
	Mover.Repaint()
	return want ~= now
end

function Mover.Wheel(delta)
	if trying or held or rope or asking then return end
	local x, y = Pointer()
	if x then Point(x, y) end
	if Mover.over then Mover.Grow(Mover.over.id, delta) end
end

-- By an arrow key. One card of a group changes places with its neighbour that way: only the
-- hand takes it out, or the group would close up under it.
function Mover.Nudge(id, dx, dy)
	local p = Find(id)
	if not p or held or rope or InCombatLockdown() then return false end
	if p.key then
		-- Across its group, or past its end, there is no place to go.
		if not Mover.Stepped("order " .. p.id, function() return p.by.Order(p, dx, dy) end) then Mover.Refuse("line") end
	else
		Mover.Checkpoint("nudge " .. p.id)
		p.by.Save(p, p.x + dx, p.y + dy)
	end
	Mover.Stale()
	Mover.Repaint()
	return true
end

---------------------------------------------------------------------------
-- the keys
---------------------------------------------------------------------------

local ARROWS = { UP = { 0, 1 }, DOWN = { 0, -1 }, LEFT = { -1, 0 }, RIGHT = { 1, 0 } }
local SIZES = { ["+"] = 1, ["="] = 1, NUMPADPLUS = 1, ["-"] = -1, NUMPADMINUS = -1 }

-- Escape: what is held goes back, and so does what a box had chosen; the question is taken
-- back; else nothing is chosen; else the screen closes, asking first once something changed.
local function Escape()
	if held then
		LetGo()
	elseif rope then
		chosen, rope, pressed, dirty = rope.was, nil, nil, true
	elseif asking then
		Mover.Ask(false)
	elseif chosen then
		Mover.Choose(nil)
	elseif Mover.Dirty() then
		Mover.Ask(true)
	else
		return host and host.done and host.done()
	end
	Mover.Repaint()
end

-- What a key does here, nil for one that is the game's.
local function Does(key)
	if trying then return Mover.EndTry end
	-- A number is being typed: every key is the field's.
	if Mover.Typing() then return nil end
	if key == "ESCAPE" then return Escape end
	if key == "ENTER" and asking then return host and host.done end
	if asking then return nil end
	local ctrl = IsControlKeyDown and IsControlKeyDown()
	if ctrl and key == "Z" then return Shift() and Mover.Redo or Mover.Undo end
	if ctrl and key == "Y" then return Mover.Redo end
	if ctrl or Alt() or held or rope then return nil end
	if key == "ENTER" then return host and host.done end
	local target = Find(chosen) and chosen or Find(pointed) and pointed or nil
	if not target then return nil end
	if ARROWS[key] then
		local far = Shift() and BIG or STEP
		-- Shift is by ten here, not the one card under the pointer.
		if far == BIG and target ~= chosen then target = target:gsub("^c:", "g:") end
		return function() Mover.Nudge(target, ARROWS[key][1] * far, ARROWS[key][2] * far) end
	end
	if SIZES[key] then return function() Mover.Grow(target, SIZES[key]) end end
	return nil
end

-- Never in a fight, and only while the screen is up. Every key that is not named here goes
-- on to the game.
local function KeyDown(self, key)
	if InCombatLockdown() then return end
	local does = Does(key)
	self:SetPropagateKeyboardInput(does == nil)
	if does then ns.Guard(GUARD, does) end
end
Mover.KeyDown = KeyDown

local function Keys()
	if keys then return keys end
	keys = CreateFrame("Frame", "MannersCardMoveKeys", UIParent)
	keys:SetScript("OnKeyDown", KeyDown)
	keys:SetScript("OnKeyUp", function(self)
		if not InCombatLockdown() then self:SetPropagateKeyboardInput(true) end
	end)
	keys:Hide()
	return keys
end
function Mover.Keys() return keys end

---------------------------------------------------------------------------
-- the screen
---------------------------------------------------------------------------

-- Everything drawn from what is true now.
function Mover.Repaint()
	dirty = false
	if not open then return end
	-- The bar first: the toolbar keeps clear of it, and what is said of a piece of both.
	if Mover.PaintBar then Mover.PaintBar() end
	if Mover.PaintTools then Mover.PaintTools() end
	if Mover.PaintArt then Mover.PaintArt(held, Find(chosen), Find(pointed), tag, pointed) end
end

-- "Keep the changes?" on the bar's own line.
function Mover.Ask(on)
	asking = on == true
	pointed, tag = nil, nil
	dirty = true
end

-- Try it: the fight at the real places, with the outlines and the bar's tools away. Any
-- click or key ends it.
function Mover.Try()
	local c = Mover.Cards()
	if not c or held or rope or trying or InCombatLockdown() then return end
	Mover.Still()
	trying, pointed, tag, dirty = true, nil, nil, true
	Mover.Repaint()
	c.Try(Mover.EndTry)
end
function Mover.EndTry()
	if not trying then return end
	trying = false
	local c = Mover.Cards()
	if c then c.EndTry() end
	Mover.Repaint()
end

-- The screen up for `h` ({ done(), discard(), closed() }). `steps`: the undo it had before a
-- fight closed it.
function Mover.Open(h, steps)
	if InCombatLockdown() or open then return end
	open, host = true, h
	chosen, pointed, shown, tag, held, pressed, lastClick, rope = nil, nil, nil, nil, nil, nil, nil, nil
	trying, asking, awayAt, rested, pointedAt = false, false, nil, nil, GetTime()
	Mover.ForgetMotion()
	Mover.over = nil
	undo, redo, lastRun = {}, {}, nil
	if steps then
		undo, redo, base = steps.undo, steps.redo, steps.base
	else
		base = Mover.Snapshot()
	end
	Mover.Stale()
	if Mover.NewVisit then Mover.NewVisit() end
	Mover.ShowArt(true)
	local k = Keys()
	k:EnableKeyboard(true)
	k:SetPropagateKeyboardInput(true)
	k:Show()
end

-- Shown as if pointed at until the pointer comes onto something, so the handles are seen
-- at once: the biggest group of cards, or the prompt where no card is on.
function Mover.ShowFirst()
	local best
	for _, p in ipairs(Mover.Pieces()) do
		if p.group and (not best or p.n > best.n) then best = p end
	end
	best = best or Mover.Pieces()[1]
	pointed = best and best.id or nil
	shown, rested, dirty = pointed, pointed, true
	Mover.Arrive(best)
end

function Mover.IsOpen(h) return open == true and (h == nil or host == h) end

-- What a fight leaves to come back to.
function Mover.Steps() return { undo = undo, redo = redo, base = base, chosen = chosen } end

-- What is held stays where the hand has it.
function Mover.Settle()
	Mover.EndField()
	if held then Drop(true) end
	pressed, rope = nil, nil
end

-- Over, however it ended: the keys let go, everything hidden, and nothing more kept than
-- what was. Before a fight's lockdown, never in it but to hide plain frames. `gently`: the
-- player ended it, so what was drawn fades; else all of it is gone in this call.
function Mover.Close(gently)
	if not open then return end
	Mover.EndTry()
	Mover.Settle()
	open = false
	chosen, pointed, shown, tag, held, pressed = nil, nil, nil, nil, nil, nil
	asking = false
	Mover.Cursor(false)
	undo, redo, base, lastRun = {}, {}, nil, nil
	made = nil
	if keys then
		-- The key that closed it (Escape, Enter) is not passed on: the next Open lets go again.
		if not InCombatLockdown() then keys:EnableKeyboard(false) end
		keys:Hide()
	end
	Mover.ShowArt(false, gently == true and not InCombatLockdown())
	Mover.ForgetMotion()
	local was = host
	host = nil
	if was and was.closed then was.closed() end
end

-- Cancel. More than one step is not thrown away by one press: it is asked about first.
function Mover.Cancel()
	if #undo > 1 and not asking then return Mover.Ask(true) end
	Mover.Discard()
end
function Mover.Finish() if host and host.done then host.done() end end
function Mover.Discard() if host and host.discard then host.discard() end end

---------------------------------------------------------------------------
-- the one mode: the buff prompt and every module's pieces
---------------------------------------------------------------------------
--
-- Every Move control on every page (the options window's header, Look, the Fight page, My
-- own buffs, Achievements, /manners move) opens this one mode: PromptMove.Begin. The options
-- window is put away, the prompt is unlocked (an unlocked prompt is what the screen is up
-- for, and it casts nothing), and every PROVIDER ({ active(), joined(), start(), stop() })
-- puts its pieces up. Done and Escape end it: everything locked, the window back on the page
-- it was opened from.

local PromptMove = {}
ns.PromptMove = PromptMove

local fighting, starting = false, false
-- Whether it is being opened, which unlocks the prompt: the bar says how it ends, not chat.
function PromptMove.Starting() return starting end
-- Where it was begun from: the options page to come back to, nil for none.
local returnPage
-- What comes back after the fight that closed it.
local after
-- The layer everything stands on while it is moved, over the dimmed game.
PromptMove.STRATA = "FULLSCREEN_DIALOG"

-- How big the prompt's own units are against UIParent's.
local function Ratio()
	local b = R.button
	local s, us = b:GetEffectiveScale(), UIParent:GetEffectiveScale()
	if type(s) == "number" and type(us) == "number" and s > 0 and us > 0 then return s / us end
	return 1
end

local THE_PROMPT = { id = "prompt", sizeMin = 0.5, sizeMax = 3, sizeUsual = 1, sizeStep = 0.05, percent = true }

function THE_PROMPT.up() return R.button ~= nil and open and R.button:IsShown() == true end
-- The prompt's middle from the middle of the screen, in UIParent's units.
function THE_PROMPT.where()
	local b = R.button
	local sw, sh = Screen()
	if not (b and sw) then return nil end
	local x, y = b:GetCenter()
	if type(x) ~= "number" or type(y) ~= "number" then return nil end
	local k = Ratio()
	return x * k - sw / 2, y * k - sh / 2
end
function THE_PROMPT.size()
	local b = R.button
	local w, h = b:GetWidth(), b:GetHeight()
	if type(w) ~= "number" or type(h) ~= "number" then return nil end
	local k = Ratio()
	return w * k, h * k
end
function THE_PROMPT.sizeGet() return tonumber(ns.db.profile.prompt.scale) or 1 end
function THE_PROMPT.sizeSet(value)
	if InCombatLockdown() then return end
	ns.db.profile.prompt.scale = Round(value * 100) / 100
	Prompt:ApplyStyle()
	if ns.RefreshOptionsDisplay then ns.Guard("options repaint", ns.RefreshOptionsDisplay) end
end
-- A drag moves the prompt itself (its offsets are in its own scaled units).
function THE_PROMPT.put(x, y)
	local s = THE_PROMPT.sizeGet()
	R.button:ClearAllPoints()
	R.button:SetPoint("CENTER", UIParent, "CENTER", x / s, y / s)
end
-- Kept from the middle of the screen, wherever it is. Out of a fight only.
function THE_PROMPT.save(x, y)
	if InCombatLockdown() or type(x) ~= "number" or type(y) ~= "number" then return end
	local p = ns.db.profile.prompt
	p.point, p.relPoint, p.x, p.y = "CENTER", "CENTER", x, y
	Prompt:ApplyStyle()
end
function THE_PROMPT.restore() Prompt:ApplyStyle() end
function THE_PROMPT.fade(share) R.button:SetAlpha((tonumber(ns.db.profile.prompt.alpha) or 1) * share) end
function THE_PROMPT.away()
	local d, now = ns.defaults.profile.prompt, ns.db.profile.prompt
	return now.point ~= d.point or now.relPoint ~= d.relPoint or now.x ~= d.x or now.y ~= d.y
end
function THE_PROMPT.back()
	local d, now = ns.defaults.profile.prompt, ns.db.profile.prompt
	now.point, now.relPoint, now.x, now.y = d.point, d.relPoint, d.x, d.y
	Prompt:ApplyStyle()
end
Mover.AddThing(THE_PROMPT)

-- Its place and scale are one step of undo with everything else.
Mover.Track({
	get = function()
		local p = ns.db.profile.prompt
		return { point = p.point, relPoint = p.relPoint, x = p.x, y = p.y, scale = p.scale }
	end,
	set = function(d)
		if InCombatLockdown() then return end
		local p = ns.db.profile.prompt
		p.point, p.relPoint, p.x, p.y, p.scale = d.point, d.relPoint, d.x, d.y, d.scale
		Prompt:ApplyStyle()
	end,
})

-- The buff prompt's size, and its box { x, y, half width, half height } from the middle of
-- the screen, in UIParent's units.
function PromptMove.Size() return THE_PROMPT.size() end
function PromptMove.Box()
	local x, y = THE_PROMPT.where()
	local w, h = THE_PROMPT.size()
	if not (x and w) then return nil end
	return { x, y, w / 2, h / 2 }
end

-- Where a w x h frame an older version kept attached on `side` of the prompt sat from the
-- prompt's middle: what was attached is given that place as its own.
function PromptMove.AttachOffset(side, w, h)
	local pw, ph = PromptMove.Size()
	if not (pw and ph) then return nil end
	if side == "right" then return pw / 2 + 6 + w / 2, 0 end
	if side == "left" then return -(pw / 2 + 6 + w / 2), 0 end
	if side == "above" then return 0, ph / 2 + 6 + h / 2 end
	if side == "under" then return 0, -(ph / 2 + 6 + h / 2) end
	return nil
end

local providers = {}
local HOST = {}
PromptMove.host = HOST
function PromptMove.RegisterProvider(p) providers[#providers + 1] = p end

function PromptMove.Active() return Mover.IsOpen(HOST) end

local joining = false
-- Whether it is the player who ends it (Done, Escape).
local gently = false
-- The profile's prompt settings it was opened on.
local moved

function PromptMove.Fighting() return fighting end

local function FromSetup() return ns.FirstSetup ~= nil and ns.FirstSetup.dragging == true end
PromptMove.FromSetup = FromSetup

local function StopAll()
	for _, p in ipairs(providers) do
		-- `joined`: a part that put something up and no longer says it is active (its
		-- preview ended under it) is stopped all the same.
		if p.active() or (p.joined and p.joined()) then ns.Guard("prompt move provider", p.stop) end
	end
end

-- From the first setup only the prompt is moved.
local function StartAll()
	joining = true
	for _, p in ipairs(providers) do
		if not p.active() and not FromSetup() then ns.Guard("prompt move providers", p.start) end
	end
	joining = false
end

local function Editing()
	return Prompt.EditUnlocked and Prompt:EditUnlocked() and true or false
end

-- Done, Escape: the prompt locked where it stands, as /manners lock does, every part ended
-- with it, and the options window back on the page it was begun from.
function HOST.done()
	-- Locking closes the screen. Only an explicit finish returns to the setup.
	local setup, page = FromSetup(), returnPage
	returnPage = nil
	-- What is held is dropped while everything is still up.
	Mover.Settle()
	if Mover.IsOpen(HOST) then
		Mover.Sound("close")
		Mover.HintOver()
		gently = true
	end
	if ns.addon and ns.addon.HandleSlash then ns.addon:HandleSlash("lock") end
	StopAll()
	if Mover.IsOpen(HOST) then Mover.Close(true) end
	gently = false
	if page and ns.OpenOptions and not InCombatLockdown() and not fighting then
		ns.Guard("options reopen", ns.OpenOptions, page, true)
	end
	if setup and not InCombatLockdown() and not fighting then ns.FirstSetup.Open() end
end
PromptMove.Finish = HOST.done

-- Discard: everything as it was when it opened, then the same end as Done.
function HOST.discard()
	if Mover.Dirty() then Mover.Revert() end
	HOST.done()
end
PromptMove.Discard = HOST.discard

function HOST.closed()
	-- A fight, a profile change and /manners lock all bypass Done.
	if ns.FirstSetup then ns.FirstSetup.dragging = nil end
	if R.button and not InCombatLockdown() then R.button:SetFrameStrata("MEDIUM") end
	Prompt:Refresh()
end

-- Whether the prompt is up to be moved: unlocked, the addon on, out of a fight, and not in
-- the game's Edit Mode, which moves it its own way.
local function Wanted()
	local db = ns.db and ns.db.profile
	if not (db and R.button) or fighting or InCombatLockdown() then return false end
	return db.enabled == true and db.prompt.locked == false and not Editing()
end

local choose
-- Ended for good, everything kept and no page to come back to: a profile change, Edit Mode.
local function Leave()
	returnPage = nil
	Mover.Settle()
	Mover.Close()
	StopAll()
end

-- From every ApplyStyle and the end of a fight: the screen up while the prompt is unlocked,
-- down when it is locked or a fight began. It brings every provider's pieces up, once.
function PromptMove.Sync()
	if joining then return end
	local now = ns.db and ns.db.profile.prompt
	-- Another profile in the middle of it: it ends, and the profile left is locked. Its undo
	-- is not the new profile's.
	if Mover.IsOpen(HOST) and moved and moved ~= now then
		local left = moved
		moved = nil
		joining = true
		Leave()
		joining = false
		left.locked = true
	end
	if not Wanted() then
		local db = ns.db and ns.db.profile
		-- Locked by any road ends the whole of it; a fight or the addon off ends only what
		-- is the prompt's own (the providers end themselves).
		if db and db.enabled and db.prompt.locked == true then StopAll() end
		returnPage = nil
		if Mover.IsOpen(HOST) then Mover.Close(gently) end
		return
	end
	if Mover.IsOpen(HOST) then
		-- A drag of the prompt is where the hand has it, whatever styles it meanwhile.
		if held and held.piece.thing == THE_PROMPT and held.part == "piece" then THE_PROMPT.put(held.x, held.y) end
		-- A part whose preview ended under it, or that was switched on again, is asked back.
		if not held then StartAll() end
		return Mover.Stale()
	end
	moved = now
	joining = true
	Mover.Open(HOST, after and after.steps)
	R.button:SetFrameStrata(PromptMove.STRATA)
	-- With its sample on it, before anybody asks how big it is.
	Prompt:Refresh()
	StartAll()
	Mover.Stale()
	Mover.ShowFirst()
	Mover.Sound("open")
	if choose then Mover.Choose(choose) end
	if Mover.PlaceBar then Mover.PlaceBar() end
	Mover.Repaint()
end

-- Manners switched off, by any road, while things are being moved: the whole of it ends.
-- What was moved is kept.
function PromptMove.Off()
	if not Mover.IsOpen(HOST) then return end
	local p = ns.db.profile.prompt
	if not Editing() then p.locked = true end
	Leave()
end

-- The one way in: the options window put away, the prompt unlocked, every piece up. `page`
-- is the options page to come back to; by default the one in view, none when the window is
-- not open. `id`: that page's own piece, chosen. Out of a fight only.
function PromptMove.Begin(page, id)
	local db = ns.db and ns.db.profile
	if not db or InCombatLockdown() or fighting or Editing() then return false end
	if Mover.IsOpen(HOST) then return true end
	local window = ns.OptionsOpen and ns.OptionsOpen()
	if page == nil and window and ns.OptionsTab then page = ns.OptionsTab() end
	local back = window and page or nil
	-- The window sits over the spot the prompt starts at: out of the way, whenever there is
	-- a prompt up to drag.
	if window and ns.CloseOptions and db.enabled then ns.Guard("options close", ns.CloseOptions) end
	choose, starting = id, true
	if ns.addon and ns.addon.HandleSlash then ns.Guard("move screen", ns.addon.HandleSlash, ns.addon, "unlock") end
	choose, starting = nil, false
	if not Mover.IsOpen(HOST) then
		-- Nothing to drag (the addon is off): the window stays as it was.
		if window and not (ns.OptionsOpen and ns.OptionsOpen()) and ns.OpenOptions then
			ns.Guard("options reopen", ns.OpenOptions, back, true)
		end
		return false
	end
	returnPage = back
	return true
end

-- The game's Edit Mode opens, or the character logs out: closed, everything kept.
function PromptMove.Leave()
	after = nil
	if not Mover.IsOpen(HOST) then return end
	local p = ns.db.profile.prompt
	if not Editing() then p.locked = true end
	Leave()
end

-- A fight's start, before the lockdown: what is held stays where the hand has it, and the
-- screen closes to come back when the fight is over.
function PromptMove.FightStarted()
	fighting = true
	if not Mover.IsOpen(HOST) then
		StopAll()
		-- Just ended, it may still be fading.
		Mover.ShowArt(false)
		return
	end
	Mover.EndTry()
	Mover.Settle()
	after = { steps = Mover.Steps(), page = returnPage, prompt = ns.db.profile.prompt, setup = FromSetup() }
	returnPage = nil
	StopAll()
	Mover.Close()
	ns.addon:Print(L["A fight began. Everything you placed is kept."])
	-- Locked (a flag, written before the lockdown), so the prompt works in the fight. One
	-- unlocked for Edit Mode stays so.
	local db = ns.db and ns.db.profile
	if db and not Editing() then db.prompt.locked = true end
end

-- Up again as it was, unless the player opened something else or went another way.
local function ComeBack()
	local was = after
	after = nil
	local db = ns.db and ns.db.profile
	if not was or not db or was.prompt ~= db.prompt or db.enabled ~= true or db.prompt.locked == false then return end
	if ns.OptionsOpen and ns.OptionsOpen() then return end
	after = was
	if was.setup and ns.FirstSetup then ns.FirstSetup.dragging = true end
	if PromptMove.Begin(false, was.steps.chosen) then returnPage = was.page end
	after = nil
end

function PromptMove.FightEnded()
	fighting = false
	if not after then return PromptMove.Sync() end
	-- Once everything else has heard that the fight is over.
	_G.C_Timer.After(0.5, function()
		if InCombatLockdown() or fighting then return end
		ns.Guard("move screen after the fight", ComeBack)
	end)
end
