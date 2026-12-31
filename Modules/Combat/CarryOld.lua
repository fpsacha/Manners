-- Manners -- where a released Manners (up to 1.18) had the fight cards on the screen, worked
-- out from what a profile kept: for Carry.lua, which gives them those places as their own.
--
-- What it kept was not where a card stood. The cards nobody dragged stood in a row from a
-- start (promptX, promptY); the row went on in another line where the screen ended, stepped
-- over the buff prompt and over the cards that were dragged, and a card with no clear spot
-- on it went to the nearest one. A card attached to a side of the prompt slid along it past
-- the one attached there before. So the old rules are here once more, as they were.
--
-- Every place here is from the middle of the buff prompt, as the old ones were.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local Groups = assert(ns.Moments and ns.Moments.Groups, "Groups.lua loads first")
local Card = assert(ns.MomentCard, "MomentsCard.lua loads first")

local Old = {}
Groups.Old = Old

local function Round(v) return math.floor(v + 0.5) end
local function Number(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end

-- What an old value was when a profile holds none (its default, which was never saved).
local WAS = { cardSize = 150, look = "same", neonText = false, wordsSide = "right", gap = 6, layout = "row", grow = "right",
	perLine = 0 }
function Old.Value(m, name)
	local value = m[name]
	if type(value) ~= type(WAS[name]) or value ~= value then return WAS[name] end
	return value
end
local Value = Old.Value

-- The size slider's number; its start was 100 once, for a profile that never moved it.
function Old.Percent(m)
	local percent = Value(m, "cardSize")
	if percent == 100 and m.combatPromptSizeSet ~= true then return WAS.cardSize end
	return percent
end
function Old.UsualPercent(m) return Old.Percent(m) == WAS.cardSize end

-- A card's share of that size, its own (moments.sizes): 1 is what they all have.
function Old.Share(m, key)
	local own = type(m.sizes) == "table" and tonumber(m.sizes[key]) or 1
	return own == own and own or 1
end

-- An old card's width and height, its icon's side, and where the icon's middle was from the
-- card's: the buff prompt's shape (`p`) in the look it wore, or an icon in a frame, with the
-- words beside it. `key` nil: a card with no size of its own.
function Old.Card(m, p, key)
	local pw, ph, scale = tonumber(p.width) or 220, tonumber(p.height) or 44, tonumber(p.scale) or 1
	local look = Value(m, "look")
	local sq = Card.IsFrame(look) and Card.SQUARE[look]
	-- No smaller than this: a bar 120 wide, 24 high.
	local least = 24 / math.max(1, ph)
	if not sq then least = math.max(least, 120 / math.max(1, pw)) end
	local all = Old.Percent(m) / 100
	if key then
		local floor = all * scale > 0 and math.ceil(least / (all * scale) * 20 - 0.0001) / 20 or 0.5
		all = all * math.max(0.5, math.min(1, floor), math.min(2, Old.Share(m, key)))
	end
	all = math.max(least, all * scale)
	local w, h = math.max(120, Round(pw * all)), math.max(24, Round(ph * all))
	if sq then
		local box, side, x, y = sq.box, Value(m, "wordsSide"), 0, 0
		local wide, high = box, box
		if Value(m, "neonText") then
			if side == "above" or side == "below" then
				wide, high, y = math.max(box, 2.6), box + 0.52, side == "above" and -0.26 or 0.26
			else
				wide, x = box + 3.2, side == "left" and 1.6 or -1.6
			end
		end
		return Round(h * wide), Round(h * high), sq.icon * h, x * h, y * h
	end
	-- The look's picture was drawn over the whole of the bar, its icon stretched along with it.
	local at = ns.Looks.PreviewIcon(look == "same" and p.style or look) or ns.Looks.PreviewIcon("framed")
	return w, h, math.sqrt((at.r - at.l) * w * (at.b - at.t) * h), ((at.l + at.r) / 2 - 0.5) * w, (0.5 - (at.t + at.b) / 2) * h
end

---------------------------------------------------------------------------
-- what a card would have sat on
---------------------------------------------------------------------------

-- `room`: { hw, hh (half the prompt), screen = { left, right, bottom, top }, taken = boxes }.
local function OffScreen(x, y, w, h, screen)
	return x - w / 2 < screen[1] or x + w / 2 > screen[2] or y - h / 2 < screen[3] or y + h / 2 > screen[4]
end
local function Hits(x, y, w, h, boxes)
	for _, t in ipairs(boxes) do
		if math.abs(x - t[1]) < w / 2 + t[3] and math.abs(y - t[2]) < h / 2 + t[4] then return true end
	end
	return false
end
local function Clear(x, y, w, h, room)
	if math.abs(x) < room.hw + w / 2 and math.abs(y) < room.hh + h / 2 then return false end
	return not Hits(x, y, w, h, room.taken) and not OffScreen(x, y, w, h, room.screen)
end

-- The clear spot nearest to ax, ay: looked for every eight points over the whole screen, and
-- flush against its edges.
local function Nearest(ax, ay, w, h, room)
	local s = room.screen
	local x1, x2, y1, y2 = s[1] + w / 2, s[2] - w / 2, s[3] + h / 2, s[4] - h / 2
	if x1 > x2 or y1 > y2 then return nil end
	local xs, ys = { x1, x2 }, { y1, y2 }
	for i = math.ceil((x1 - ax) / 8), math.floor((x2 - ax) / 8) do xs[#xs + 1] = ax + i * 8 end
	for j = math.ceil((y1 - ay) / 8), math.floor((y2 - ay) / 8) do ys[#ys + 1] = ay + j * 8 end
	-- Of two as near, the right one and the upper one.
	local function Outward(list, from)
		table.sort(list, function(a, b)
			local da, db = math.abs(a - from), math.abs(b - from)
			if da ~= db then return da < db end
			return a > b
		end)
	end
	Outward(xs, ax)
	Outward(ys, ay)
	local bx, by, best
	for _, x in ipairs(xs) do
		local dx = (x - ax) * (x - ax)
		if not best or dx < best then
			for _, y in ipairs(ys) do
				local d = dx + (y - ay) * (y - ay)
				if (not best or d < best) and Clear(x, y, w, h, room) then bx, by, best = x, y, d end
			end
		end
	end
	return bx, by
end

-- A card attached to a side of the prompt, past those attached there before it: along the
-- side, the shortest way that leaves it clear and on the screen.
local function Attached(x, y, w, h, side, held, screen)
	if not Hits(x, y, w, h, held) then return x, y end
	local level = side == "above" or side == "under"
	local bx, by, best, bestOn
	for _, t in ipairs(held) do
		for sign = -1, 1, 2 do
			local cx, cy, whole = x, y, sign < 0 and math.floor or math.ceil
			if level then cx = whole(t[1] + sign * (t[3] + w / 2 + 4)) else cy = whole(t[2] + sign * (t[4] + h / 2 + 4)) end
			if not Hits(cx, cy, w, h, held) then
				local on = not OffScreen(cx, cy, w, h, screen)
				local d = math.abs(cx - x) + math.abs(cy - y)
				if not best or on and not bestOn or on == bestOn and d < best then bx, by, best, bestOn = cx, cy, d, on end
			end
		end
	end
	return bx or x, by or y
end

---------------------------------------------------------------------------
-- where they all stood
---------------------------------------------------------------------------

local SIDES = { right = { 1, 0 }, left = { -1, 0 }, above = { 0, 1 }, under = { 0, -1 } }
-- Beside a prompt of this half width and height: a w x h frame attached on that side.
function Old.Beside(side, w, h, hw, hh)
	local way = SIDES[side]
	if not way then return nil end
	return way[1] * (hw + 6 + w / 2), way[2] * (hh + 6 + h / 2)
end

-- The places cards were dragged to that the old version read: none with all of them in one
-- spot, nor those of a free layout left behind under a row.
local function Dragged(m)
	if Value(m, "layout") == "stack" or m.placesMigrated ~= true and m.layout ~= "free" then return {} end
	return type(m.places) == "table" and m.places or {}
end
local function SideOf(m, key)
	local side = Value(m, "layout") ~= "stack" and type(m.attach) == "table" and m.attach[key]
	return SIDES[side] and side or nil
end

-- Whether a card was ever put somewhere by itself.
function Old.HasPlace(m, key)
	local at = Dragged(m)[key]
	return SideOf(m, key) ~= nil or type(at) == "table" and Number(at.x) and Number(at.y)
end

-- Whether the profile places anything by hand at all.
function Old.Any(m)
	return Number(m.promptX) or Number(m.promptY) or type(m.places) == "table" and next(m.places) ~= nil
		or type(m.attach) == "table" and next(m.attach) ~= nil
end

-- The row's cards on its spots, the next line where the screen or the player's own number
-- ends one, over nothing that is there. `line`: what Stand answers.
local function Row(line, n, x, y, gap, cap, room)
	local grow, W, H = line.grow, line.w, line.h
	local dx, dy = W + gap, 0
	if grow == "left" then dx = -dx elseif grow == "up" then dx, dy = 0, H + gap elseif grow == "down" then dx, dy = 0, -(H + gap) end
	local per = 0
	while per < n and not OffScreen(x + per * dx, y + per * dy, W, H, room.screen) do per = per + 1 end
	per = math.max(1, per)
	if cap >= 1 then per = math.min(per, math.floor(cap)) end
	-- The next line is away from the prompt; the other side once those run out.
	local lx, ly = 0, (y >= 0 and 1 or -1) * (H + gap)
	if dy ~= 0 then lx, ly = (x >= 0 and 1 or -1) * (W + gap), 0 end
	local function Spot(k)
		local at, col = math.floor(k / per), k % per
		if at > n then at = n - at end
		return x + col * dx + at * lx, y + col * dy + at * ly
	end
	local limit = per * (2 * n + 1)
	local function Lay(cards)
		local nextK, crowded = 0, nil
		local before = #room.taken
		line.even = true
		for _, card in ipairs(cards) do
			local k, cx, cy = nextK, nil, nil
			while k < limit and not cx do
				local sx, sy = Spot(k)
				if Clear(sx, sy, card.w, card.h, room) then cx, cy = sx, sy else k = k + 1 end
			end
			if not cx then
				k = nextK
				cx, cy = Nearest(x, y, card.w, card.h, room)
			end
			if not cx then
				-- Nowhere clear at all: its own spot, brought onto the screen.
				crowded = crowded or card
				local s = room.screen
				cx, cy = Spot(nextK)
				if s[2] - s[1] >= card.w then cx = math.max(s[1] + card.w / 2, math.min(s[2] - card.w / 2, cx)) end
				if s[4] - s[3] >= card.h then cy = math.max(s[3] + card.h / 2, math.min(s[4] - card.h / 2, cy)) end
			end
			local sx, sy = Spot(nextK)
			if cx ~= sx or cy ~= sy then line.even = false end
			card.x, card.y, nextK = cx, cy, k + 1
			room.taken[#room.taken + 1] = { cx, cy, card.w / 2, card.h / 2 }
		end
		if crowded then for i = #room.taken, before + 1, -1 do room.taken[i] = nil end end
		return crowded
	end
	local crowded = Lay(line.cards)
	if crowded then
		-- Once more with that one first; in the old order where that finds no more room.
		local first = { crowded }
		for _, card in ipairs(line.cards) do if card ~= crowded then first[#first + 1] = card end end
		if line.cards[1] == crowded or Lay(first) then Lay(line.cards) end
	end
	line.per = math.min(per, math.max(1, #line.cards))
end

-- Where each of `cards` ({ key }, the most urgent first) stood round a prompt whose half size
-- is hw, hh, the screen's edges as `screen`. Fills in x, y (the middle of the card), w, h,
-- icon (its side) and ix, iy (its middle from the card's). Answers the row of those never
-- put anywhere by themselves, { cards, grow, w, h (its cell), gap, per (cards on a line),
-- even (each on the spot after the last) }, and whether the player ever placed any of it.
function Old.Stand(m, p, cards, hw, hh, screen)
	local stack, places = Value(m, "layout") == "stack", Dragged(m)
	local moved = Number(m.promptX) or Number(m.promptY) or false
	local line = { cards = {}, grow = m.layout == "free" and "right" or Value(m, "grow"),
		gap = math.max(0, math.min(60, Round(Value(m, "gap")))) }
	local room, held = { hw = hw, hh = hh, screen = screen, taken = {} }, {}
	local W, H
	for _, card in ipairs(cards) do
		card.w, card.h, card.icon, card.ix, card.iy = Old.Card(m, p, card.key)
		local side, at = SideOf(m, card.key), places[card.key]
		if side then
			card.x, card.y = Old.Beside(side, card.w, card.h, hw, hh)
			card.x, card.y = Attached(Round(card.x), Round(card.y), card.w, card.h, side, held, screen)
			held[#held + 1] = { card.x, card.y, card.w / 2, card.h / 2 }
		elseif type(at) == "table" and Number(at.x) and Number(at.y) then
			card.x, card.y = at.x, at.y
		else
			line.cards[#line.cards + 1] = card
			W, H = math.max(W or 0, card.w), math.max(H or 0, card.h)
		end
		if card.x then
			moved = true
			room.taken[#room.taken + 1] = { card.x, card.y, card.w / 2, card.h / 2 }
		end
	end
	if not W then W, H = Old.Card(m, p) end
	line.w, line.h = W, H
	local x, y = Number(m.promptX) and m.promptX or 0, Number(m.promptY) and m.promptY or math.floor(hh + H / 2 + 6.5)
	local side = type(m.attach) == "table" and SIDES[m.attach["@row"]] and m.attach["@row"]
	if side then
		x, y = Old.Beside(side, W, H, hw, hh)
		x, y, moved = Round(x), Round(y), true
	end
	Row(line, #cards, x, y, line.gap, (stack or m.layout == "free") and 0 or Value(m, "perLine"), room)
	return line, moved
end
