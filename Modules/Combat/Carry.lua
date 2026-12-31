-- Manners -- the fight cards of an older profile, carried over once into groups
-- (Groups.lua), its old values left as they were. moments.row.version says how far:
--   none  from a released Manners: each card where it was dragged, or in a row that hung on
--         the buff prompt; the cure and break free beside the prompt or dragged from it
--   0     such a settings string was pasted over a profile that has its groups already: the
--         look and the size of the cards come of it, their places are the player's
--   1     one row for every card (never released), with moments.row's place, size and order
--   2     groups
--
-- NOTHING MOVES ON THE SCREEN BY IT. A card was a bar with its icon at one end, or an icon
-- in a frame: the new card is the icon alone, in the very spot and size that icon had.
-- Neighbours become one group only where that moves none of them by more than NEAR. Whoever
-- never moved a card has the one row at its usual place, the cure and the others in it.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local Moments = assert(ns.Moments, "Moments.lua loads first")
local Groups = assert(Moments.Groups, "Groups.lua loads first")
local Card = assert(ns.MomentCard, "MomentsCard.lua loads first")
local Layout = assert(ns.CombatLayout, "Layout.lua loads first")
local PromptMove = assert(ns.PromptMove, "the core's move tools load first")
local caps = ns.caps
local InCombatLockdown = _G.InCombatLockdown

-- How far joining neighbours may move one of them; how far apart two may be, in cards.
local NEAR, APART = 3, 1.5

local function Round(v) return math.floor(v + 0.5) end
local function Tenth(v) return math.floor(v * 10 + 0.5) / 10 end
local function Number(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function Clamp(size) return math.max(Groups.SIZE_MIN, math.min(Groups.SIZE_MAX, Round(size))) end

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

-- An old card's width and height, its icon's side, and where the icon's middle was from the
-- card's: the buff prompt's shape in the look it wore, or an icon in a frame, with the
-- words beside it.
local function OldCard(m, p, key)
	local own = type(m.sizes) == "table" and tonumber(m.sizes[key]) or 1
	local all = OldPercent(m) / 100 * math.max(0.5, math.min(2, own)) * (tonumber(p.scale) or 1)
	local w, h = math.max(120, (tonumber(p.width) or 220) * all), math.max(24, (tonumber(p.height) or 44) * all)
	local look = Old(m, "look")
	local sq = Card.IsFrame(look) and Card.SQUARE[look]
	if sq then
		local box, side, x, y = sq.box * h, Old(m, "wordsSide"), 0, 0
		w, h = box, box
		if Old(m, "neonText") then
			local u = box / sq.box
			if side == "above" or side == "below" then
				w, h, y = math.max(box, 2.6 * u), box + 0.52 * u, (side == "above" and -0.26 or 0.26) * u
			else
				w, x = box + 3.2 * u, (side == "left" and 1.6 or -1.6) * u
			end
		end
		return w, h, sq.icon * box / sq.box, x, y
	end
	-- The look's picture was drawn over the whole of the bar, its icon stretched along with it.
	local at = ns.Looks.PreviewIcon(look == "same" and p.style or look) or ns.Looks.PreviewIcon("framed")
	return w, h, math.sqrt((at.r - at.l) * w * (at.b - at.t) * h), ((at.l + at.r) / 2 - 0.5) * w, (0.5 - (at.t + at.b) / 2) * h
end

local function Median(list)
	table.sort(list)
	local n = #list
	if n == 0 then return nil end
	return n % 2 == 1 and list[(n + 1) / 2] or (list[n / 2] + list[n / 2 + 1]) / 2
end

-- The actions this character had on, the most urgent first.
local function OldCards(m)
	local out = {}
	for _, row in ipairs(ns.MOMENTS and ns.MOMENTS[caps.class] or {}) do
		if m[row.key] == true and (not caps.moments or Moments.Has(row.key)) then
			out[#out + 1] = { key = row.key, row = row, needs = ns.Sense.NeedSet(row) }
		end
	end
	table.sort(out, function(a, b)
		local pa, pb = Moments.Priority(a), Moments.Priority(b)
		if pa ~= pb then return pa < pb end
		return a.row.slot < b.row.slot
	end)
	return out
end

-- Each old card's icon from the middle of the screen (`x`, `y`, `size` on each). The ones
-- never dragged by themselves stood in a line that was one thing: answers how it stood,
-- { cards, tall, pitch, per }, and whether the player ever put any of them anywhere.
local function OldPlaces(m, p, cards, prompt)
	local stack, spots = Old(m, "layout") == "stack", type(m.places) == "table" and m.places or {}
	-- A row once left the places of an earlier free layout behind, unread.
	if stack or m.placesMigrated ~= true and m.layout ~= "free" then spots = {} end
	local attach = not stack and type(m.attach) == "table" and m.attach or {}
	local rowSide = type(m.attach) == "table" and m.attach["@row"]
	local moved, line, W, H = Number(m.promptX) or Number(m.promptY) or false, {}, 0, 0
	for _, card in ipairs(cards) do
		local w, h, icon, ix, iy = OldCard(m, p, card.key)
		local own, side = spots[card.key], attach[card.key]
		local x, y
		if side then
			x, y = PromptMove.AttachOffset(side, w, h)
		elseif type(own) == "table" and Number(own.x) and Number(own.y) then
			x, y = own.x, own.y
		end
		card.size, card.ix, card.iy = Clamp(icon), ix, iy
		if x then
			card.x, card.y, moved = x, y, true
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
			card.x = x + (x >= 0 and 1 or -1) * across * (W + gap)
			card.y = y + (grow == "up" and 1 or -1) * along * (H + gap)
		else
			card.x = x + (grow == "left" and -1 or 1) * along * (W + gap)
			card.y = y + (y >= 0 and 1 or -1) * across * (H + gap)
		end
	end
	for _, card in ipairs(cards) do
		-- The middle of the old card, then of its icon.
		card.wasX, card.wasY = card.x + prompt[1], card.y + prompt[2]
		card.x, card.y = card.wasX + card.ix, card.wasY + card.iy
	end
	return { cards = line, tall = tall, pitch = (tall and H or W) + gap, per = per }, moved
end

---------------------------------------------------------------------------
-- the cards that are none of the page's actions
---------------------------------------------------------------------------

-- Those of them that stood round the buff prompt, by it: break free at its right, the cure
-- at the right of that, then Mend Pet or the wards. Dragged ones have a place of their own.
-- A second cure stood under the first.
local function OldButtons(m, p, prompt, size)
	local side = math.floor(math.max(24, math.min(48, tonumber(p.iconSize) or 30)) * (tonumber(p.scale) or 1) + 0.5)
	local places, attach = type(m.places) == "table" and m.places or {}, type(m.attach) == "table" and m.attach or {}
	local out, beside, step = {}, {}, Card.Cell(size) + 10
	for _, key in ipairs({ "@breakfree", "@cure", "@mendpet", "@fireward" }) do
		local at, x, y = places[key], nil, nil
		if type(at) == "table" and tonumber(at.x) and tonumber(at.y) then x, y = tonumber(at.x), tonumber(at.y) end
		if not x and attach[key] then x, y = PromptMove.AttachOffset(attach[key], side, side) end
		local card = Layout.Card(key)
		local on = card and card.applies()
		if x then
			x, y = x + prompt[1], y + prompt[2]
		elseif key == "@cure" and on and out[1] then
			-- It hung at the right of a break free dragged elsewhere.
			x, y = out[1].x + step, out[1].y
		end
		if x then
			out[#out + 1] = { key = key, x = x, y = y, size = size }
			local second = key == "@cure" and Layout.Card("@cure2")
			if second and second.applies() then out[#out + 1] = { key = "@cure2", x = x, y = y - step, size = size } end
		elseif on then
			beside[#beside + 1] = key
		end
	end
	return out, beside
end

---------------------------------------------------------------------------
-- neighbours made groups
---------------------------------------------------------------------------

-- The group these cards make, `list` from left to right or from the top down, and whether
-- each of them stands in it where it stood.
local function Made(list, upright)
	local first, last, size = list[1], list[#list], list[1].size
	local along, across = upright and "y" or "x", upright and "x" or "y"
	local cell = Card.Cell(size)
	local gap = #list > 1 and math.max(0, math.abs(last[along] - first[along]) / (#list - 1) - cell) or 0
	local low, high = math.huge, -math.huge
	for _, card in ipairs(list) do low, high = math.min(low, card[across]), math.max(high, card[across]) end
	local g = { size = size, gap = Tenth(gap), upright = upright or nil, perLine = #list > 6 and #list or nil, keys = {},
		[along] = Tenth((first[along] + last[along]) / 2), [across] = Tenth((low + high) / 2) }
	local fits = high - low <= NEAR and gap <= APART * cell
	for i, card in ipairs(list) do
		g.keys[i] = card.key
		local at = g[along] + (upright and -1 or 1) * (i - (#list + 1) / 2) * (cell + g.gap)
		if card.size ~= size or math.abs(at - card[along]) > NEAR then fits = false end
	end
	return g, fits
end

-- The cards as the fewest groups that move none of them: the longest line first.
local function Cluster(cards)
	local left, out = {}, {}
	for i, card in ipairs(cards) do left[i] = card end
	while #left > 0 do
		local best, count
		for _, upright in ipairs({ true, false }) do
			local along, across = upright and "y" or "x", upright and "x" or "y"
			local order = {}
			for i, card in ipairs(left) do order[i] = card end
			table.sort(order, function(a, b)
				if a[along] ~= b[along] then
					if upright then return a[along] > b[along] end
					return a[along] < b[along]
				end
				return a.key < b.key
			end)
			for i, start in ipairs(order) do
				local line = { start }
				for k = i + 1, #order do
					local card = order[k]
					if math.abs(card[across] - start[across]) <= NEAR and card[along] ~= line[#line][along] then
						line[#line + 1] = card
						local g, fits = Made(line, upright)
						if not fits then break end
						if not best or #line > #best.keys then best, count = g, #line end
					end
				end
			end
		end
		if not best then break end
		out[#out + 1] = best
		local taken = {}
		for i = 1, count do taken[best.keys[i]] = true end
		for i = #left, 1, -1 do if taken[left[i].key] then table.remove(left, i) end end
	end
	for _, card in ipairs(left) do out[#out + 1] = { x = Tenth(card.x), y = Tenth(card.y), size = card.size, keys = { card.key } } end
	return out
end

-- The line of cards nobody dragged one by one, as one group where it stood. Bars side by
-- side had their icons a bar apart: such a line closes up round its middle.
local function LineGroup(line)
	local list, xs, ys, sizes = {}, {}, {}, {}
	for i, card in ipairs(line.cards) do list[i], sizes[i] = card, card.size end
	local size = Clamp(Median(sizes))
	local gap = line.pitch - Card.Cell(size)
	local closes = gap > APART * Card.Cell(size)
	for i, card in ipairs(list) do
		xs[i], ys[i] = closes and card.wasX or card.x, closes and card.wasY or card.y
	end
	-- As they were seen: left to right, or top to bottom, one line after another.
	local a, b, way = line.tall and "wasY" or "wasX", line.tall and "wasX" or "wasY", line.tall and -1 or 1
	table.sort(list, function(c, d)
		if c[b] ~= d[b] then return c[b] * way > d[b] * way end
		return c[a] * way < d[a] * way
	end)
	local g = { size = size, upright = line.tall or nil, keys = {}, gap = not closes and Tenth(math.max(0, gap)) or nil,
		x = Tenth((math.min(unpack(xs)) + math.max(unpack(xs))) / 2), y = Tenth((math.min(unpack(ys)) + math.max(unpack(ys))) / 2) }
	for i, card in ipairs(list) do g.keys[i] = card.key end
	if #list > 1 and (line.per < #list or #list > 6) then g.perLine = math.min(line.per, #list) end
	return g
end

---------------------------------------------------------------------------
-- the one move
---------------------------------------------------------------------------

-- Whether everything it reads is there: the character, and the buff prompt where the
-- profile puts it.
local function Ready()
	return caps.class ~= nil and ns.Prompt.regions.button ~= nil and ns.Prompt.state ~= nil
		and ns.Prompt.state.styleSerial ~= nil and not InCombatLockdown()
end

-- A size only for somebody who chose one.
local function ChosenSize(m, p, cards)
	if OldPercent(m) == OLD.cardSize and not (type(m.sizes) == "table" and next(m.sizes) ~= nil) then return nil end
	local icons = {}
	for _, card in ipairs(cards) do icons[#icons + 1] = select(3, OldCard(m, p, card.key)) end
	if #icons == 0 then icons[1] = select(3, OldCard(m, p, "")) end
	return Clamp(Median(icons))
end

-- The size most of these cards have.
local function Common(cards)
	local count, best = {}, nil
	for _, card in ipairs(cards) do count[card.size] = (count[card.size] or 0) + 1 end
	for size, n in pairs(count) do
		if not best or n > count[best] or n == count[best] and size > best then best = size end
	end
	return best or Groups.USUAL
end

-- The cure and break free into the middle of a new player's row, the others at its end.
local function InRow(keys, beside)
	local out, half = {}, math.floor(#keys / 2)
	for i = 1, half do out[i] = keys[i] end
	for _, key in ipairs(beside) do if key == "@breakfree" or key == "@cure" then out[#out + 1] = key end end
	for i = half + 1, #keys do out[#out + 1] = keys[i] end
	for _, key in ipairs(beside) do if key ~= "@breakfree" and key ~= "@cure" then out[#out + 1] = key end end
	return out
end

-- From one row for every card: that row is the first group.
local function FromRow(m, row, prompt, p)
	local n = #OldCards(m)
	local g = { place = Groups.PLACES[row.place] and row.place or nil, size = Number(row.size) and Clamp(row.size) or nil,
		upright = row.place == "free" and row.upright == true or nil, keys = type(row.order) == "table" and row.order or {} }
	if row.place == "free" and Number(row.x) and Number(row.y) then
		-- Its middle counted the words.
		local size, x, y = g.size or Groups.UsualFor(n), row.x, row.y
		if row.words ~= false and g.upright then x = x - (x < 0 and -1 or 1) * (Card.WORD_GAP + Card.WordRoom(size)) / 2
		elseif row.words ~= false then y = y + (Card.WORD_GAP + Card.WordHeight(size)) / 2 end
		g.x, g.y = Tenth(x), Tenth(y)
	end
	if not g.x then g.place = g.place or "under" end
	if g.keys[1] then Groups.Look().ordered = true end
	local dragged, beside = OldButtons(m, p, prompt, g.size or Groups.UsualFor(n))
	g.keys = InRow(g.keys, beside)
	local list = { g }
	for _, each in ipairs(Cluster(dragged)) do list[#list + 1] = each end
	return list
end

-- Asked at every refresh; done once a profile, out of a fight, when all it reads is there.
function Groups.Migrate(m)
	local row = Groups.Repair(m)
	if row.version == 2 then return false end
	local prompt = Ready() and PromptMove.Box()
	if not prompt then return false end
	local version, p = row.version, ns.db.profile.prompt
	row.version = 2
	if version == 1 and type(m.groups) ~= "table" then
		m.groups = FromRow(m, row, prompt, p)
		for _, field in ipairs({ "place", "x", "y", "upright", "size", "order" }) do row[field] = nil end
		Groups.Repair(m)
		return true
	end
	local cards, look = OldCards(m), Old(m, "look")
	row.frame = Card.IsFrame(look) and look or "plain"
	-- A bar always said its reason; an icon in a frame only when asked to.
	row.words = row.frame == "plain" or Old(m, "neonText")
	local size = ChosenSize(m, p, cards)
	if version == 0 and type(m.groups) == "table" then
		for _, g in ipairs(m.groups) do g.size, g.sizes = size, nil end
		Groups.Repair(m)
		return true
	end
	local line, moved = OldPlaces(m, p, cards, prompt)
	local dragged, beside = OldButtons(m, p, prompt, #cards > 0 and moved and Common(cards) or size or Groups.USUAL)
	local list = {}
	if moved and #cards > 0 then
		local loose, held = {}, {}
		for _, card in ipairs(line.cards) do held[card.key] = true end
		for _, card in ipairs(cards) do if not held[card.key] then loose[#loose + 1] = card end end
		for _, card in ipairs(dragged) do loose[#loose + 1] = card end
		list = Cluster(loose)
		-- The most actions first: that is where a card switched on later joins.
		local count = {}
		for _, g in ipairs(list) do
			count[g] = 0
			for _, key in ipairs(g.keys) do if not Layout.Card(key) then count[g] = count[g] + 1 end end
		end
		table.sort(list, function(a, b)
			if count[a] ~= count[b] then return count[a] > count[b] end
			return a.keys[1] < b.keys[1]
		end)
		if #line.cards > 0 then table.insert(list, 1, LineGroup(line)) end
		-- What hung at the right of the buff prompt stays at its right, on nothing now.
		if #beside > 0 then
			local common = Common(cards)
			local wide = #beside * (Card.Cell(common) + 10) - 10
			list[#list + 1] = { x = Tenth(prompt[1] + prompt[3] + 10 + wide / 2), y = Tenth(prompt[2]), size = common, gap = 10, keys = beside }
		end
	else
		local keys = {}
		for i, card in ipairs(Groups.ByReason(cards)) do keys[i] = card.key end
		list = { { place = "under", size = size, keys = InRow(keys, beside) } }
		for _, g in ipairs(Cluster(dragged)) do list[#list + 1] = g end
		-- For the options page to say so once.
		if #cards > 0 then row.news = true end
	end
	m.groups = list
	Groups.Repair(m)
	return true
end
