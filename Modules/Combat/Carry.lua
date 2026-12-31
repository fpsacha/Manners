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
-- in a frame: the new card is the icon alone, in the very spot and size that icon had
-- (CarryOld.lua works the spots out as the old version did). Neighbours become one group
-- only where that moves none of them by more than NEAR. Whoever never moved a card has the
-- one row at its usual place, the cure and the others in it.
--
-- ONE PROFILE, MANY CHARACTERS. They all start on one shared profile, and each knows only
-- its own spells. So the character that comes first is carried over, and what the places
-- were counted from is kept (moments.row.was: the prompt's box and shape that day, `done`
-- the classes that had their turn): another class has its own cards carried over at its
-- first login (Late), and a card learned or switched on later goes where it was once
-- dragged (OldSpot). One row and the page's reset forget it (Groups.lua).

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local Moments = assert(ns.Moments, "Moments.lua loads first")
local Groups = assert(Moments.Groups, "Groups.lua loads first")
local Card = assert(ns.MomentCard, "MomentsCard.lua loads first")
local Layout = assert(ns.CombatLayout, "Layout.lua loads first")
local Old = assert(Groups.Old, "CarryOld.lua loads first")
local PromptMove = assert(ns.PromptMove, "the core's move tools load first")
local caps = ns.caps
local InCombatLockdown = _G.InCombatLockdown

-- How far joining neighbours may move one of them; how far apart two may be, in cards.
local NEAR, APART = 3, 1.5

local function Round(v) return math.floor(v + 0.5) end
local function Tenth(v) return math.floor(v * 10 + 0.5) / 10 end
local function Number(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
local function Clamp(size) return math.max(Groups.SIZE_MIN, math.min(Groups.SIZE_MAX, Round(size))) end

-- The actions this character had on, the most urgent first.
local function OldCards(m)
	local out = {}
	for _, row in ipairs(ns.MOMENTS and ns.MOMENTS[caps.class] or {}) do
		if m[row.key] == true and Moments.Has(row.key) then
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

-- Each old card's icon from the middle of the screen (`x`, `y`, `size` on each; `wasX`,
-- `wasY` the middle of the whole card), the buff prompt's box being `prompt`. Answers the row
-- of those never put anywhere by themselves, and whether the player ever placed any.
local function OldPlaces(m, p, cards, prompt)
	local sw, sh = Groups.Screen()
	local line, moved = Old.Stand(m, p, cards, prompt[3], prompt[4],
		{ -sw / 2 - prompt[1], sw / 2 - prompt[1], -sh / 2 - prompt[2], sh / 2 - prompt[2] })
	for _, card in ipairs(cards) do
		card.size, card.wasX, card.wasY = Clamp(card.icon), card.x + prompt[1], card.y + prompt[2]
		card.x, card.y = card.wasX + card.ix, card.wasY + card.iy
	end
	return line, moved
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
		if not x and attach[key] then x, y = Old.Beside(attach[key], side, side, prompt[3], prompt[4]) end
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

-- The size most of these cards have.
local function Common(cards)
	local count, best = {}, nil
	for _, card in ipairs(cards) do count[card.size] = (count[card.size] or 0) + 1 end
	for size, n in pairs(count) do
		if not best or n > count[best] or n == count[best] and size > best then best = size end
	end
	return best or Groups.USUAL
end

-- Cards that stood evenly, `per` on a line, `step` from one to the next and `apart` from line
-- to line, as one group round the same middle: every icon in its place, but for bars side by
-- side, whose icons were a bar apart: those close up (the second answer).
local function Even(list, per, step, apart, tall)
	local size, wide = Common(list), 0
	for i = 1, per do wide = wide + Card.Cell(list[i].size) end
	local gap = apart - Card.Cell(size)
	if per > 1 then gap = step - (wide - (Card.Cell(list[1].size) + Card.Cell(list[per].size)) / 2) / (per - 1) end
	local closes = gap > APART * Card.Cell(size)
	local l, r, t, d = math.huge, -math.huge, -math.huge, math.huge
	local g = { size = size, upright = tall or nil, keys = {}, sizes = {}, gap = not closes and Tenth(math.max(0, gap)) or nil }
	for i, card in ipairs(list) do
		local x, y, half = closes and card.wasX or card.x, closes and card.wasY or card.y, Card.Cell(card.size) / 2
		l, r, t, d = math.min(l, x - half), math.max(r, x + half), math.max(t, y + half), math.min(d, y - half)
		g.keys[i] = card.key
		if card.size ~= size then g.sizes[card.key] = card.size end
	end
	g.x, g.y = Tenth((l + r) / 2), Tenth((t + d) / 2)
	if per < #list or #list > 6 then g.perLine = per end
	return g, closes
end

-- The row of cards nobody dragged one by one: one group, where one can stand so. Else (some
-- stepped over the buff prompt, or the last line was not full) a group for each stretch of
-- neighbours on it, and the cards left over.
local function RowGroups(line)
	local list, tall = {}, line.grow == "up" or line.grow == "down"
	for i, card in ipairs(line.cards) do list[i] = card end
	if #list == 0 then return {}, {} end
	-- As they were seen: left to right, or top to bottom, one line after another.
	local a, b, way = tall and "wasY" or "wasX", tall and "wasX" or "wasY", tall and -1 or 1
	table.sort(list, function(c, d)
		if c[b] ~= d[b] then return c[b] * way > d[b] * way end
		return c[a] * way < d[a] * way
	end)
	local step, apart = (tall and line.h or line.w) + line.gap, (tall and line.w or line.h) + line.gap
	if line.even then
		local g, closes = Even(list, line.per, step, apart, tall)
		if closes or #list == line.per or #list % line.per == 0 and (line.per == 1 or math.abs(step - apart) <= NEAR) then return { g }, {} end
	end
	local out, left, run = {}, {}, {}
	for i, card in ipairs(list) do
		run[#run + 1] = card
		local after = list[i + 1]
		if not after or after[b] ~= card[b] or math.abs((after[a] - card[a]) * way - step) > 0.5 then
			if #run > 1 then out[#out + 1] = (Even(run, #run, step, apart, tall)) else left[#left + 1] = card end
			run = {}
		end
	end
	return out, left
end

---------------------------------------------------------------------------
-- the one move
---------------------------------------------------------------------------

-- Whether everything it reads is there: the character, and the buff prompt put where this
-- profile has it (another profile's style is on it for a moment after a switch).
local function Ready()
	local state = ns.Prompt.state
	return caps.class ~= nil and ns.Prompt.regions.button ~= nil and state ~= nil
		and state.styled == true and not InCombatLockdown()
end

-- The size the player chose for all the cards, nil for the usual one.
local function ChosenSize(m, p)
	if Old.UsualPercent(m) then return nil end
	return Clamp((select(3, Old.Card(m, p))))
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

-- One group in place of nothing, or behind those there are.
local function Append(list, g) if g and #g.keys > 0 then list[#list + 1] = g end end

-- The groups this character's old cards make, those left out that a group has already
-- (`list`): the row or the most actions first, that is where a card switched on later joins.
-- nil where the player never placed any of them, with their row in its place.
local function Carried(m, p, cards, prompt, list)
	local line, moved = OldPlaces(m, p, cards, prompt)
	moved = moved and #cards > 0
	local size = ChosenSize(m, p)
	local dragged, beside = OldButtons(m, p, prompt, moved and Common(cards) or size or Groups.USUAL)
	local function New(each)
		local out = {}
		for _, card in ipairs(each) do if not Groups.Of(card.key or card, list) then out[#out + 1] = card end end
		return out
	end
	local lined = New(line.cards)
	dragged, beside = New(dragged), New(beside)
	if not moved then
		local keys, sizes = {}, {}
		for i, card in ipairs(Groups.ByReason(New(cards))) do
			keys[i] = card.key
			if Old.Share(m, card.key) ~= 1 then
				size = size or Clamp((select(3, Old.Card(m, p))))
				if card.size ~= size then sizes[card.key] = card.size end
			end
		end
		return Cluster(dragged), { place = "under", size = size, sizes = sizes, keys = InRow(keys, beside) }
	end
	-- One of the row in a group already leaves a hole in it: the others keep their places.
	local rows, loose = {}, New(dragged)
	local row, left = {}, lined
	if #lined == #line.cards then row, left = RowGroups(line) end
	for _, card in ipairs(line.cards) do rows[card.key] = true end
	for _, card in ipairs(New(cards)) do if not rows[card.key] then loose[#loose + 1] = card end end
	for _, card in ipairs(left) do loose[#loose + 1] = card end
	local out = Cluster(loose)
	for _, g in ipairs(row) do out[#out + 1] = g end
	local count = {}
	for _, g in ipairs(out) do
		-- One whole row is the first group, whatever else there is.
		count[g] = #row == 1 and #left == 0 and g == row[1] and 1000 or 0
		for _, key in ipairs(g.keys) do if not Layout.Card(key) then count[g] = count[g] + 1 end end
	end
	table.sort(out, function(a, b)
		if count[a] ~= count[b] then return count[a] > count[b] end
		return a.keys[1] < b.keys[1]
	end)
	-- What hung at the right of the buff prompt stays at its right, on nothing now.
	if #beside > 0 then
		local common = Common(cards)
		local wide = #beside * (Card.Cell(common) + 10) - 10
		out[#out + 1] = { x = Tenth(prompt[1] + prompt[3] + 10 + wide / 2), y = Tenth(prompt[2]), size = common, gap = 10, keys = beside }
	end
	return out
end

-- Another class on the profile, its own cards carried over the first time any of them is on.
local function Late(m, was)
	if not was or was.done[caps.class] or not Ready() then return false end
	local cards, list = OldCards(m), m.groups
	if #cards == 0 then return false end
	was.done[caps.class] = true
	local groups, row = Carried(m, was, cards, was, list)
	for _, g in ipairs(groups) do Append(list, g) end
	-- Never moved, they are in the row at the usual place, with whoever is there.
	local home
	for _, g in ipairs(list) do if g.place == "under" then home = home or g end end
	if row and home then
		for _, key in ipairs(row.keys) do home.keys[#home.keys + 1] = key end
	else
		Append(list, row)
	end
	Groups.Repair(m)
	return true
end

-- A card in no group yet, by itself where the player once dragged it: a spell not known, or
-- switched off, when the others were carried over. nil for one that never was.
function Groups.OldSpot(key)
	local m = ns.db.profile.moments
	local was = Groups.Look().was
	if not was or Layout.Card(key) or not Old.HasPlace(m, key) then return nil end
	local card = { key = key }
	OldPlaces(m, was, { card }, was)
	return { x = Tenth(card.x), y = Tenth(card.y), size = card.size, keys = { key } }
end

-- Asked at every refresh; done once a profile (and once a class on it), out of a fight, when
-- all it reads is there.
function Groups.Migrate(m)
	local row = Groups.Repair(m)
	if row.version == 2 then return Late(m, row.was) end
	local version, p = row.version, ns.db.profile.prompt
	-- A string pasted over groups says nothing of a place, so it waits for none.
	local pasted = version == 0 and type(m.groups) == "table" and not InCombatLockdown()
	local prompt = Ready() and PromptMove.Box()
	if not (prompt or pasted) then return false end
	row.version = 2
	if version == 1 and type(m.groups) ~= "table" then
		m.groups = FromRow(m, row, prompt, p)
		for _, field in ipairs({ "place", "x", "y", "upright", "size", "order" }) do row[field] = nil end
		Groups.Repair(m)
		return true
	end
	local look = Old.Value(m, "look")
	row.frame = Card.IsFrame(look) and look or "plain"
	-- A bar always said its reason; an icon in a frame only when asked to.
	row.words = row.frame == "plain" or Old.Value(m, "neonText")
	if pasted then
		-- The string's one size: sizes of single cards are none of what it says.
		local size = ChosenSize(m, p)
		for _, g in ipairs(m.groups) do g.size, g.sizes = size, nil end
		Groups.Repair(m)
		return true
	end
	local cards = OldCards(m)
	if Old.Any(m) then
		row.was = { prompt[1], prompt[2], prompt[3], prompt[4], width = p.width, height = p.height, scale = p.scale,
			iconSize = p.iconSize, style = p.style, done = { [caps.class] = #cards > 0 or nil } }
	end
	local list, home = Carried(m, p, cards, prompt, {})
	-- For the options page to say so once.
	if home and #cards > 0 then row.news = true end
	if home then table.insert(list, 1, home) end
	m.groups = list
	Groups.Repair(m)
	return true
end
