-- Manners -- where the fight cards stand: one row, moved as a whole.
--
-- profile.moments.row holds all of it:
--   version  1 once a profile from before the row was carried over (Migrate); none yet:
--            still to do; 0: an older settings string was pasted, all but the place to do
--   place    "under", "over", "left" or "right" of your character, or "free": where it
--            was dragged. From the middle of the screen, never from the buff prompt, so
--            moving the prompt moves no card
--   x, y     for "free": the middle of the whole row, its words included
--   upright  for "free": it stands in columns, as at your left and right
--   size     an icon's size, 40 to 80; none: 56, and 48 from seven cards on
--   frame    "plain" (gold), or one of the icon frames (MomentsCard.lua, Card.SQUARE)
--   words    one short word under each card
--   order    the actions' keys, the first card first. A key this character does not know
--            now keeps its position; a new card joins at the end
--   news     set as a profile's cards became one row, for the options page to say so once
--
-- Up to six cards stand on one line; more on two or more as equal as can be, eight a line
-- at most. The row is always whole on the screen and clear of the buff prompt and of the
-- other fight buttons: pushed aside where it would not be, and drawn smaller only where
-- the screen has no room for it at all. Each secure button hangs on the row's frame.
--
-- Out of a fight only, all of it: where everything stands is settled at a refresh and
-- once more at the pull, before the lockdown, and nothing moves until the fight is over.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local Moments = assert(ns.Moments, "Moments.lua loads first")
local Card = assert(ns.MomentCard, "MomentsCard.lua loads first")
local PromptMove = assert(ns.PromptMove, "the core's move tools load first")
local L = ns.L
local caps = ns.caps
local InCombatLockdown = _G.InCombatLockdown

local Row = {}
Moments.Row = Row

local SIZE_MIN, SIZE_MAX = 40, 80
Row.SIZE_MIN, Row.SIZE_MAX = SIZE_MIN, SIZE_MAX
local USUAL, MANY = 56, 48
-- How many stand on one line before there are two, and the most a line ever holds.
local ONE_LINE, LINE_MAX = 6, 8
-- Between two cards' edges; under a word before the next line; round what the row keeps
-- clear of; and from the edge of the screen.
local GAP, WORD_GAP, CLEAR, MARGIN = 8, 9, 4, 4
-- The smallest an icon is ever drawn, on a screen with no room for the size asked for.
local LEAST = 24
-- Under you: this far up from the foot of the screen, just below the buff prompt's usual
-- place (300 up, Core.lua). The others are shares of the screen.
local UNDER, OVER, ASIDE = 284, 0.18, 0.22
local PLACES = { under = true, over = true, left = true, right = true, free = true }
Row.PLACES = PLACES

local frame

local function Round(v) return math.floor(v + 0.5) end
local function Profile() return ns.db and ns.db.profile end
local function Number(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end

---------------------------------------------------------------------------
-- the settings
---------------------------------------------------------------------------

-- The row's settings, every value one the rest of this file can use.
function Row.Repair(moments)
	local row = type(moments.row) == "table" and moments.row or {}
	moments.row = row
	if not PLACES[row.place] then row.place = "under" end
	if not (Number(row.x) and Number(row.y)) then
		row.x, row.y = nil, nil
		if row.place == "free" then row.place = "under" end
	end
	if row.upright ~= true then row.upright = nil end
	row.size = Number(row.size) and math.max(SIZE_MIN, math.min(SIZE_MAX, Round(row.size))) or nil
	if row.frame ~= "plain" and not Card.IsFrame(row.frame) then row.frame = "plain" end
	if type(row.words) ~= "boolean" then row.words = true end
	local order, seen = {}, {}
	for _, key in ipairs(type(row.order) == "table" and row.order or {}) do
		if type(key) == "string" and not seen[key] then
			seen[key] = true
			order[#order + 1] = key
		end
	end
	row.order = order
	if row.version ~= 0 and row.version ~= 1 then row.version = nil end
	return row
end

function Row.Settings()
	local db = Profile()
	local moments = db and db.moments
	if type(moments) ~= "table" then return nil end
	if type(moments.row) ~= "table" or type(moments.row.order) ~= "table" then return Row.Repair(moments) end
	return moments.row
end

-- An icon's size for `n` cards: the player's, else the usual one.
function Row.Size(n)
	local row = Row.Settings()
	return row and row.size or (n > ONE_LINE and MANY or USUAL)
end

-- Out of a fight only, each of these: the setting, and the row put again.
local function Change(change)
	local row = Row.Settings()
	if InCombatLockdown() or not row then return false end
	change(row)
	Moments.Place()
	return true
end

function Row.SaveSize(size)
	if not Number(size) then return false end
	return Change(function(row) row.size = math.max(SIZE_MIN, math.min(SIZE_MAX, Round(size))) end)
end

function Row.SavePlace(place)
	if not PLACES[place] then return false end
	return Change(function(row)
		-- Where it stands now becomes its own place.
		if place == "free" and Row.placed and row.place ~= "free" then
			row.x, row.y, row.upright = Row.placed.x, Row.placed.y, Row.placed.upright or nil
		end
		row.place = (place ~= "free" or row.x) and place or "under"
	end)
end

-- Dragged, nudged or typed: the middle of the whole row, from the middle of the screen.
-- Answers whether it was kept, and what it had to be put clear of, if anything.
function Row.Save(x, y)
	if not (Number(x) and Number(y)) then return false end
	local onto
	local kept = Change(function(row)
		row.upright = Row.placed and Row.placed.upright or nil
		row.place, row.x, row.y = "free", Round(x), Round(y)
	end)
	if not kept then return false end
	if Row.placed then
		local row = Row.Settings()
		row.x, row.y, onto = Row.placed.x, Row.placed.y, Row.placed.onto
	end
	return true, onto
end

-- The usual place and size again.
function Row.Reset()
	return Change(function(row) row.place, row.x, row.y, row.upright, row.size = "under", nil, nil, nil, nil end)
end

---------------------------------------------------------------------------
-- the shape: how many lines, and each card's spot on them
---------------------------------------------------------------------------

-- How many cards each line holds, as equal as can be, the longer lines first.
function Row.Lines(n)
	if n <= ONE_LINE then return { n } end
	local lines = math.max(2, math.ceil(n / LINE_MAX))
	local out = {}
	for i = 1, lines do out[i] = math.floor(n / lines) + (i <= n % lines and 1 or 0) end
	return out
end

-- The spots of n cards of this icon size round the middle of the whole row (right and up
-- positive), its width and height, and a card's side. `side`: where an upright row's
-- words are written, "left" or "right".
function Row.Shape(n, size, words, side)
	local lines = Row.Lines(n)
	local cell = size + 2 * Card.EDGE
	local pitch = cell + GAP
	local longest = lines[1] * pitch - GAP
	local spots = {}
	if side then
		local word = words and Card.WORD_GAP + Card.WordRoom(size) or 0
		local step = words and cell + word + GAP or pitch
		local w, h = #lines * step - GAP, longest
		if not words then w = #lines * pitch - GAP end
		for i, count in ipairs(lines) do
			local x = -w / 2 + (side == "left" and word or 0) + cell / 2 + (i - 1) * step
			for k = 1, count do spots[#spots + 1] = { x, (count - 1) * pitch / 2 - (k - 1) * pitch } end
		end
		return spots, w, h, cell
	end
	local word = words and Card.WORD_GAP + Card.WordHeight(size) or 0
	local step = words and cell + word + WORD_GAP or pitch
	local w, h = longest, (#lines - 1) * step + cell + word
	for i, count in ipairs(lines) do
		for k = 1, count do
			spots[#spots + 1] = { -(count - 1) * pitch / 2 + (k - 1) * pitch, h / 2 - cell / 2 - (i - 1) * step }
		end
	end
	return spots, w, h, cell
end

---------------------------------------------------------------------------
-- the place
---------------------------------------------------------------------------

local function Screen()
	local w, h = UIParent:GetWidth(), UIParent:GetHeight()
	if not (Number(w) and Number(h)) or w <= 0 or h <= 0 then return 1365, 768 end
	return w, h
end

-- What the row keeps clear of, from the middle of the screen: { x, y, half width, half
-- height, name }. The buff prompt, and each other fight button this character has.
function Row.Around()
	local out = {}
	local prompt = PromptMove.Box()
	if prompt then out[1] = { prompt[1], prompt[2], prompt[3], prompt[4], L["the buff prompt"] } end
	local sw, sh = Screen()
	local function Button(b)
		if type(b) ~= "table" then return end
		local x, y = b:GetCenter()
		local w, h, s, us = b:GetWidth(), b:GetHeight(), b:GetEffectiveScale(), UIParent:GetEffectiveScale()
		if not (Number(x) and Number(y) and Number(w) and Number(h) and Number(s) and Number(us)) or us <= 0 then return end
		local k = s / us
		out[#out + 1] = { x * k - sw / 2, y * k - sh / 2, w * k / 2, h * k / 2, L["a fight button"] }
	end
	local free, mend, cure, wards = ns.BreakFree, ns.MendPet, ns.CureFight, ns.ReactiveWards
	if free and free.Applies() then Button(free:Button()) end
	if mend and mend.Applies() then Button(mend:Button()) end
	if cure and cure.Applies() then
		Button(cure:Button())
		Button(cure:Button(2))
	end
	if wards and wards.Applies() then
		Button(wards:Button("fire"))
		Button(wards:Button("frost"))
	end
	return out
end

-- What a w x h box centred at x, y sits on: its name, or nil.
local function On(x, y, w, h, around)
	for _, b in ipairs(around) do
		if math.abs(x - b[1]) < w / 2 + b[3] and math.abs(y - b[2]) < h / 2 + b[4] then return b[5] end
	end
	return nil
end

-- Where a w x h row wanted at x, y goes: whole on the screen and clear of what is
-- round it, as near as can be; what it was put clear of; and whether it is clear.
function Row.Settle(x, y, w, h, around)
	local sw, sh = Screen()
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

-- The place the settings name, for a row this big.
local function Home(row, w, h)
	local sw, sh = Screen()
	if row.place == "free" and row.x then return row.x, row.y end
	if row.place == "over" then return 0, sh * OVER + h / 2 end
	if row.place == "left" then return -sw * ASIDE - w / 2, 0 end
	if row.place == "right" then return sw * ASIDE + w / 2, 0 end
	return 0, UNDER - sh / 2 - h / 2
end

-- The side an upright row's words are on (the outer one), nil for a row that lies.
local function Side(row)
	if row.place == "left" or row.place == "right" then return row.place end
	if row.place == "free" and row.upright then return row.x < 0 and "left" or "right" end
	return nil
end

-- The one frame that is moved. Every card's button hangs on it.
function Row.Frame()
	if frame then return frame end
	frame = CreateFrame("Frame", "MannersCombatRow", UIParent)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:SetFrameStrata("TOOLTIP")
	frame:EnableMouse(false)
	return frame
end

-- The armed cards, the row's first one first. A card new to the row joins at its end:
-- several at once by how urgent each is, those with one reason together.
function Row.Order(slots)
	local row = Row.Settings()
	local at, new = {}, {}
	for i, key in ipairs(row.order) do at[key] = i end
	for _, slot in ipairs(slots) do
		if not at[slot.row.key] then new[#new + 1] = slot end
	end
	Row.ByReason(new)
	for _, slot in ipairs(new) do
		row.order[#row.order + 1] = slot.row.key
		at[slot.row.key] = #row.order
	end
	table.sort(slots, function(a, b) return at[a.row.key] < at[b.row.key] end)
	return slots
end

-- The keys of the cards that are on, in the row's order, for the options page; one the
-- row has not placed yet last.
function Row.Keys()
	local row, moments = Row.Settings(), Profile().moments
	local at, new, out = {}, {}, {}
	for i, key in ipairs(row.order) do at[key] = i end
	for _, entry in ipairs(Moments.Rows()) do
		local key = entry.row.key
		if moments[key] == true then
			if at[key] then out[#out + 1] = key else new[#new + 1] = { row = entry.row, needs = ns.Sense.NeedSet(entry.row) } end
		end
	end
	table.sort(out, function(a, b) return at[a] < at[b] end)
	for _, slot in ipairs(Row.ByReason(new)) do out[#out + 1] = slot.row.key end
	return out
end

-- The cards that are on put in this order. The places in the list that a key of theirs has
-- now are filled again, so one this character does not know keeps its own.
function Row.Reorder(keys)
	return Change(function(row)
		local mine, n, order = {}, 0, {}
		for _, key in ipairs(keys) do mine[key] = true end
		for _, key in ipairs(row.order) do
			if mine[key] then
				n = n + 1
				order[#order + 1] = keys[n]
			else
				order[#order + 1] = key
			end
		end
		for i = n + 1, #keys do order[#order + 1] = keys[i] end
		row.order = order
	end)
end

-- The most urgent first, and with each the others lit by the same word.
function Row.ByReason(slots)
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

-- Every armed card at its spot, dressed. The first size that has room is the one drawn.
function Row.Place(slots)
	local row = Row.Settings()
	local f = Row.Frame()
	if InCombatLockdown() or not row then return end
	Row.Order(slots)
	local n = #slots
	if n == 0 then
		Row.placed = nil
		return
	end
	local side, around = Side(row), Row.Around()
	local size = Row.Size(n)
	local spots, w, h, cell, x, y, onto, clear
	while true do
		spots, w, h, cell = Row.Shape(n, size, row.words, side)
		local hx, hy = Home(row, w, h)
		x, y, onto, clear = Row.Settle(hx, hy, w, h, around)
		if clear or size <= LEAST then break end
		size = math.max(LEAST, size - 2)
	end
	x, y = Round(x), Round(y)
	f:ClearAllPoints()
	f:SetPoint("CENTER", UIParent, "CENTER", x, y)
	f:SetSize(w, h)
	for i, slot in ipairs(slots) do
		local spot, button = spots[i], slot.button
		button:ClearAllPoints()
		button:SetPoint("CENTER", f, "CENTER", spot[1], spot[2])
		button:SetSize(cell, cell)
		slot.placedAt = { x + spot[1], y + spot[2] }
		slot.placedSize = { cell, cell }
		Card.Dress(slot, row.frame, size, row.words and (side or "under") or nil)
	end
	Row.placed = { x = x, y = y, w = w, h = h, n = n, size = size, lines = #Row.Lines(n), upright = side ~= nil,
		place = row.place, frame = row.frame, onto = onto, clear = clear,
		spots = spots, cell = cell }
	-- Said once each time it is put aside, for the check-up.
	if onto ~= Row.said then
		Row.said = onto
		if onto then ns.Trail("fight", "the row of cards was put clear of " .. onto) end
	end
end

-- For the check-up.
function Row.Words()
	local p = Row.placed
	if not p then return "no row" end
	return ("row %s at %d, %d, %d cards on %d lines, icons of %d, frame %s%s"):format(p.place, p.x, p.y, p.n, p.lines, p.size,
		p.frame, p.clear and "" or ", with no clear place for it")
end

---------------------------------------------------------------------------
-- the move mode (Placement.lua): the whole row is one thing that moves
---------------------------------------------------------------------------

-- Where it stands, from the middle of the screen; nil with no card to show.
function Row.At()
	local p = Row.placed
	return p and { p.x, p.y } or nil
end

-- What it would sit on at x, y: a name, false off the screen, nil for nothing.
function Row.Hit()
	local p, around = Row.placed, Row.Around()
	local sw, sh = Screen()
	return function(x, y)
		if not p then return nil end
		local onto = On(x, y, p.w, p.h, around)
		if onto then return onto end
		if math.abs(x) + p.w / 2 > sw / 2 or math.abs(y) + p.h / 2 > sh / 2 then return false end
		return nil
	end
end

---------------------------------------------------------------------------
-- a profile from before the row: carried over once, its old values left as they were
---------------------------------------------------------------------------

-- What an old value was when a profile holds none (its default, which was never saved).
local OLD = { cardSize = 150, look = "same", neonText = false, wordsSide = "right", gap = 6, layout = "row", grow = "right",
	perLine = 0 }
local function Old(m, name)
	local value = m[name]
	if type(value) ~= type(OLD[name]) or value ~= value then return OLD[name] end
	return value
end

-- The size slider's start was 100 once, for a profile that never moved it.
local function OldPercent(m)
	local percent = Old(m, "cardSize")
	if percent == 100 and m.combatPromptSizeSet ~= true then return OLD.cardSize end
	return percent
end

-- An old card's width and height, and its icon's side: the buff prompt's shape in the
-- look it wore, or an icon in a frame, with the words beside it.
local function OldCard(m, p, key)
	local own = type(m.sizes) == "table" and tonumber(m.sizes[key]) or 1
	local all = OldPercent(m) / 100 * math.max(0.5, math.min(2, own)) * (tonumber(p.scale) or 1)
	local w, h = math.max(120, (tonumber(p.width) or 220) * all), math.max(24, (tonumber(p.height) or 44) * all)
	local look = Old(m, "look")
	local sq = Card.IsFrame(look) and Card.SQUARE[look]
	if sq then
		local box, side = sq.box * h, Old(m, "wordsSide")
		w, h = box, box
		if Old(m, "neonText") then
			if side == "above" or side == "below" then w, h = math.max(box, 2.6 * box / sq.box), box + 0.52 * box / sq.box
			else w = box + 3.2 * box / sq.box end
		end
		return w, h, sq.icon * box / sq.box
	end
	local at = ns.Looks.PreviewIcon(look == "same" and p.style or look)
	return w, h, at and (at.b - at.t) * h or h * 0.8
end

local function Median(list)
	table.sort(list)
	local n = #list
	if n == 0 then return nil end
	return n % 2 == 1 and list[(n + 1) / 2] or (list[n / 2] + list[n / 2 + 1]) / 2
end

-- The cards this character had on, as slots enough for the order and the words.
local function OldCards(m)
	local out = {}
	for _, row in ipairs(ns.MOMENTS and ns.MOMENTS[caps.class] or {}) do
		if m[row.key] == true and (not caps.moments or Moments.Has(row.key)) then
			out[#out + 1] = { row = row, needs = ns.Sense.NeedSet(row) }
		end
	end
	table.sort(out, function(a, b)
		local pa, pb = Moments.Priority(a), Moments.Priority(b)
		if pa ~= pb then return pa < pb end
		return a.row.slot < b.row.slot
	end)
	return out
end

-- Where each old card stood from the middle of the screen (`at` on each), or false when
-- the player never moved any of them. Also whether they were stacked.
local function OldPlaces(m, p, cards)
	local prompt = PromptMove.Box()
	if not prompt then return false end
	local stack, spots = Old(m, "layout") == "stack", type(m.places) == "table" and m.places or {}
	-- A row once left the places of an earlier free layout behind, unread.
	if stack or m.placesMigrated ~= true and m.layout ~= "free" then spots = {} end
	local attach = not stack and type(m.attach) == "table" and m.attach or {}
	local rowSide = type(m.attach) == "table" and m.attach["@row"]
	local moved, apart, line = Number(m.promptX) or Number(m.promptY) or false, 0, {}
	local W, H = 0, 0
	for _, card in ipairs(cards) do
		local w, h = OldCard(m, p, card.row.key)
		local own, side = spots[card.row.key], attach[card.row.key]
		local x, y
		if side then
			x, y = PromptMove.AttachOffset(side, w, h)
		elseif type(own) == "table" and Number(own.x) and Number(own.y) then
			x, y = own.x, own.y
		end
		if x then
			card.at, apart = { x, y }, apart + 1
		else
			line[#line + 1] = card
			W, H = math.max(W, w), math.max(H, h)
		end
	end
	local x, y = Number(m.promptX) and m.promptX or 0, Number(m.promptY) and m.promptY or prompt[4] + H / 2 + 6
	if rowSide then
		local ax, ay = PromptMove.AttachOffset(rowSide, W, H)
		if ax then x, y, moved = ax, ay, true end
	end
	local grow, gap, per = Old(m, "grow"), math.max(0, math.min(60, Old(m, "gap"))), Old(m, "perLine")
	if stack or per < 1 or m.layout == "free" then per = math.max(1, #line) end
	if m.layout == "free" then grow = "right" end
	local tall = grow == "up" or grow == "down"
	for i, card in ipairs(line) do
		local along, across = (i - 1) % per, math.floor((i - 1) / per)
		if tall then
			card.at = { x + (x >= 0 and 1 or -1) * across * (W + gap), y + (grow == "up" and 1 or -1) * along * (H + gap) }
		else
			card.at = { x + (grow == "left" and -1 or 1) * along * (W + gap), y + (y >= 0 and 1 or -1) * across * (H + gap) }
		end
	end
	if not (moved or apart > 0) then return false end
	local left, right, low, high = math.huge, -math.huge, math.huge, -math.huge
	for _, card in ipairs(cards) do
		left, right = math.min(left, card.at[1]), math.max(right, card.at[1])
		low, high = math.min(low, card.at[2]), math.max(high, card.at[2])
		card.at = { card.at[1] + prompt[1], card.at[2] + prompt[2] }
	end
	local upright = high - low > right - left
	return true, upright, apart > 0
end

-- Whether everything a carry-over reads is there: the character, and the buff prompt
-- where the profile puts it.
local function Ready()
	return caps.class ~= nil and ns.Prompt.regions.button ~= nil and ns.Prompt.state ~= nil
		and ns.Prompt.state.styleSerial ~= nil and not InCombatLockdown()
end

-- The old cards as one row. Every switch, limit and sound is where it always was, and
-- nothing is switched on. Asked at every refresh; done once a profile.
function Row.Migrate(moments)
	local row = Row.Repair(moments)
	if row.version == 1 then return false end
	if not Ready() then return false end
	local pasted, p = row.version == 0, Profile().prompt
	row.version = 1
	local cards = OldCards(moments)
	local look = Old(moments, "look")
	row.frame = Card.IsFrame(look) and look or "plain"
	-- A bar always said its reason; an icon in a frame only when asked to.
	row.words = row.frame == "plain" or Old(moments, "neonText")
	-- A size only for somebody who chose one.
	row.size = nil
	if OldPercent(moments) ~= OLD.cardSize or type(moments.sizes) == "table" and next(moments.sizes) ~= nil then
		local icons = {}
		for _, card in ipairs(cards) do icons[#icons + 1] = select(3, OldCard(moments, p, card.row.key)) end
		if #icons == 0 then icons[1] = select(3, OldCard(moments, p, "")) end
		row.size = math.max(SIZE_MIN, math.min(SIZE_MAX, Round(Median(icons))))
	end
	if pasted then return true end
	local arranged, upright, apart = OldPlaces(moments, p, cards)
	if arranged and #cards > 0 then
		local xs, ys = {}, {}
		for _, card in ipairs(cards) do xs[#xs + 1], ys[#ys + 1] = card.at[1], card.at[2] end
		local x, y
		if apart then
			x, y = Median(xs), Median(ys)
		else
			x, y = (math.min(unpack(xs)) + math.max(unpack(xs))) / 2, (math.min(unpack(ys)) + math.max(unpack(ys))) / 2
		end
		row.place, row.upright = "free", upright or nil
		-- The middle of the cards; the row's own counts the words with them.
		local size = Row.Size(#cards)
		if row.words and upright then x = x + (x < 0 and -1 or 1) * (Card.WORD_GAP + Card.WordRoom(size)) / 2
		elseif row.words then y = y - (Card.WORD_GAP + Card.WordHeight(size)) / 2 end
		row.x, row.y = Round(x), Round(y)
		-- As they were seen: left to right, or top to bottom.
		local a, b = upright and 2 or 1, upright and 1 or 2
		local way = upright and -1 or 1
		table.sort(cards, function(c, d)
			if c.at[a] ~= d.at[a] then return c.at[a] * way < d.at[a] * way end
			if c.at[b] ~= d.at[b] then return c.at[b] * way > d.at[b] * way end
			return c.row.slot < d.row.slot
		end)
	else
		Row.ByReason(cards)
	end
	row.order = {}
	for _, card in ipairs(cards) do row.order[#row.order + 1] = card.row.key end
	if #cards > 0 then row.news = true end
	return true
end
