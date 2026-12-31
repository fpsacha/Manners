-- The fight cards of an older profile (Modules/Combat/Carry.lua): carried over once into
-- groups, each card where its icon stood and as big, neighbours one group only where that
-- moves none of them; the cure and break free with them.
--
-- Every scenario name starts with "carry: ".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive
-- A priest who knows everything, or o.class; the buff prompt's centre at o.px, o.py on a
-- screen of o.sw x o.sh; `old` changes the profile before the cards are first put anywhere.
-- o.others: the cure and break free are there too (an undead's).
local function ready(scenario, o, old)
	local sw, sh, px, py = o.sw, o.sh, o.px, o.py
	Mock.reset()
	Mock.class = o.class or "PRIEST"
	if o.others then Mock.playerRace = "Scourge" end
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	Mock.screenWidth, Mock.screenHeight = sw or 1365, sh or 768
	Mock.promptCentreY = py or 322
	local ns = load(scenario)
	if not ns then return nil end
	drive(scenario, ns)
	local prompt = ns.Prompt:GetButton()
	local at = { px or (sw or 1365) / 2, py or 322 }
	prompt.GetCenter = function() return at[1], at[2] end
	if not o.others then
		for _, name in ipairs({ "BreakFree", "MendPet", "CureFight", "ReactiveWards" }) do ns[name].Applies = function() return false end end
	end
	-- A name of its own for every spell, or the mock's one name makes one card of them all.
	local named = ns.SpellNameFor
	ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
	ns.Guard("probe combat actions", ns.ProbeCapabilities)
	ns.SpellNameFor = named
	if old then
		local m = ns.db.profile.moments
		m.row, m.groups = nil, nil
		for name, value in pairs(old(ns, ns.caps.moments.list) or {}) do m[name] = value end
	end
	return ns, at
end

local function case(scenario, body)
	body(scenario)
	Mock.inCombat = false
	Mock.reset()
end

local function near(a, b, by) return math.abs(a - b) <= (by or 0.6) end


-- Each card's middle and its icon's size, from the profile it is given to the screen.
local function stands(ns, key)
	local at = ns.Moments.Groups.at[key]
	if at then return at.x, at.y, at.size end
end

case("carry: a profile that never moved a card gets the one row, its switches and words, one reason together", function(scenario)
	local ns = ready(scenario, { others = true }, function(ns, list)
		local out = {}
		ns.db.profile.prompt.breakFree, ns.db.profile.prompt.cureFight = true, true
		for i = 1, 6 do out[list[i].row.key] = true end
		out.health, out.alertSound, out.clickThrough = 35, true, true
		return out
	end)
	if ns then
		ns.addon:Tick()
		ns.Moments:Refresh()
		local m = ns.db.profile.moments
		local row, g = m.row, m.groups and m.groups[1]
		if row.version ~= 2 or not g then fail(scenario, "it was not carried over") return end
		if #m.groups ~= 1 or g.place ~= "under" or g.size or row.frame ~= "plain" or row.words ~= true then
			fail(scenario, ("%d groups, %s, size %s, frame %s, words %s"):format(#m.groups, tostring(g.place), tostring(g.size), tostring(row.frame), tostring(row.words)))
		end
		if m.health ~= 35 or m.alertSound ~= true or m.clickThrough ~= true then fail(scenario, "a limit, the sound or the clicks changed") end
		local order, others = {}, {}
		for i, key in ipairs(g.keys) do
			if key:sub(1, 1) == "@" then others[key] = i else order[#order + 1] = key end
		end
		if #order ~= 6 then fail(scenario, #order .. " cards in the row, of 6") end
		local seen, last = {}, nil
		for _, key in ipairs(order) do
			local word = ns.MomentCard.WordOf(ns.caps.moments.byKey[key].row)
			if word ~= last and seen[word] then fail(scenario, word .. " stands in two places of the row") end
			seen[word], last = true, word
		end
		-- The two that matter most are nearest the middle, both on the screen.
		if others["@breakfree"] ~= 4 or others["@cure"] ~= 5 then fail(scenario, "the row is " .. table.concat(g.keys, " ")) end
		if not stands(ns, "@breakfree") or not stands(ns, "@cure") then fail(scenario, "break free or the cure has no place") end
		if row.news ~= true then fail(scenario, "nothing tells the options page that the cards became one row") end
		-- Once: what the player does after stays.
		g.place, m.cardSize, m.promptX = "over", 200, 500
		ns.Moments:Refresh()
		g = m.groups[1]
		if g.place ~= "over" or g.size then fail(scenario, "it was carried over twice") end
	end
end)

-- The owner's own screen, off their picture of 30 December 2026: 2000 x 1062 pixels, 1.0918
-- points each; bars of 134%; the places from the buff prompt.
case("carry: the owner's layout comes through where it stands, as its five groups and the two by themselves", function(scenario)
	local WHERE = { coldsnap = { -825, 615 }, blink = { -825, 487 }, evocation = { -571, 211 }, managem = { -571, 133 },
		counterspell = { 480, 584 }, fireward = { 734, 502 }, ["Ice Barrier"] = { 734, 428 }, frostward = { 734, 359 },
		["Mage Armor"] = { 734, 285 }, slowfall = { 734, 8 } }
	local ids, at = {}, {}
	local ns = ready(scenario, { class = "MAGE", others = true, sw = 2184, sh = 1160, px = 1164, py = 205 }, function(ns, list)
		local out = { layout = "free", placesMigrated = true, places = {}, cardSize = 134, combatPromptSizeSet = true }
		local prompt = ns.db.profile.prompt
		prompt.breakFree, prompt.cureFight, prompt.style = true, true, "hairline"
		for _, entry in ipairs(list) do
			local key = entry.row.key
			local spot = WHERE[key] or key:find("ice%-barrier$") and WHERE["Ice Barrier"] or key == "own_armor" and WHERE["Mage Armor"]
			if spot then
				out[key], out.places[key] = true, { x = spot[1], y = spot[2] }
				ids[#ids + 1], at[key] = key, spot
			end
		end
		out.places["@cure"], out.places["@breakfree"] = { x = 464, y = 457 }, { x = 464, y = 361 }
		return out
	end)
	if not ns then return end
	-- Theirs is a WoW Forever mage: Mists and retail have not all of those spells.
	local flavour = ns.Flavour.flavour
	if flavour == "mists" or flavour == "mainline" then return end
	if #ids ~= 10 then fail(scenario, "SKIPPED -- " .. #ids .. " of the ten cards are known: " .. table.concat(ids, " ")) return end
	ns.addon:Tick()
	ns.Moments:Refresh()
	local m = ns.db.profile.moments
	local Groups = ns.Moments.Groups
	-- An old bar's icon: this far from its middle, 51 by 41 points.
	local dx, dy, side = -97.8, 0, 46
	at["@cure"], at["@breakfree"] = { 464 - dx, 457 - dy }, { 464 - dx, 361 - dy }
	for key, spot in pairs(at) do
		local x, y, size = stands(ns, key)
		if not x then fail(scenario, key .. " has no place") return end
		local wx, wy = spot[1] + dx + 1164 - 1092, spot[2] + dy + 205 - 580
		if math.abs(x - wx) > 3 or math.abs(y - wy) > 3 then
			fail(scenario, ("%s stood at %.0f, %.0f and is at %.0f, %.0f"):format(key, wx, wy, x, y))
		end
		if size ~= side then fail(scenario, ("%s has icons of %s, not %d"):format(key, tostring(size), side)) end
	end
	local got = {}
	for _, g in ipairs(m.groups) do got[#got + 1] = #g.keys end
	table.sort(got)
	if table.concat(got, " ") ~= "1 1 2 2 2 4" then fail(scenario, "its groups hold " .. table.concat(got, " ")) end
	local column = m.groups[1]
	if #column.keys ~= 4 or not column.upright or column.keys[1] ~= "fireward" or column.keys[3] ~= "frostward" then
		fail(scenario, "the first group is " .. table.concat(column.keys, " "))
	end
	if Groups.at.fireward.group ~= 1 or Groups.placed[1].side ~= "right" then fail(scenario, "the column's words are not on its outer side") end
	if m.row.news then fail(scenario, "the page says the cards became one row") end
	-- And there it stays: nothing is settled, tidied or carried again.
	local before = Groups.at.blink.y
	ns.Moments:Take()
	ns.Moments:Refresh()
	if Groups.at.blink.y ~= before then fail(scenario, "Blink moved by itself") end
end)

case("carry: a row that was moved keeps its middle, its order, its size and its frame", function(scenario)
	for _, grow in ipairs({ "right", "left", "down" }) do
		local ns = ready(scenario, {}, function(_, list)
			local out = { promptX = 200, promptY = 300, look = "dragon", grow = grow, cardSize = 180, combatPromptSizeSet = true, gap = 10 }
			for i = 1, 3 do out[list[i].row.key] = true end
			return out
		end)
		if not ns then return end
		ns.Moments:Refresh()
		local m = ns.db.profile.moments
		local g = m.groups[1]
		-- A dragon at 180%: 79 high as a bar, its icon 85% of that, the frame round it.
		local box = math.floor(79 * 0.85 / (0.7485 - 0.2515) * 0.94 + 0.5)
		local x, y = 200, 300 + 322 - 384
		if grow == "right" then x = x + box + 10 elseif grow == "left" then x = x - box - 10 else y = y - box - 10 end
		if g.place or not near(g.x, x, 0.1) or not near(g.y, y, 0.1) then
			fail(scenario, ("%s: the middle is kept at %s, %s and was at %.1f, %.1f"):format(grow, tostring(g.x), tostring(g.y), x, y))
		end
		if m.row.frame ~= "dragon" or m.row.words ~= false then fail(scenario, "the frame became " .. tostring(m.row.frame) .. ", words " .. tostring(m.row.words)) end
		if g.size ~= 67 then fail(scenario, "icons of 67 became " .. tostring(g.size)) end
		-- As far apart as they were.
		if not near((g.gap or 8) + ns.MomentCard.Cell(67), box + 10, 0.2) then fail(scenario, "the gap is " .. tostring(g.gap)) end
		if (g.upright == true) ~= (grow == "down") then fail(scenario, grow .. ": upright is " .. tostring(g.upright)) end
		-- The most urgent was where the old row began.
		local first = grow == "left" and g.keys[3] or g.keys[1]
		local best, urgent = nil, nil
		for i = 1, 3 do
			local r = ns.caps.moments.list[i].row
			local p = ns.Moments.Priority({ row = r, needs = ns.Sense.NeedSet(r) })
			if not best or p < best then best, urgent = p, r.key end
		end
		if first ~= urgent then fail(scenario, grow .. ": the order changed, " .. tostring(first) .. " where " .. tostring(urgent) .. " was") end
		if m.look ~= "dragon" or m.promptX ~= 200 then fail(scenario, "an old value was written over") end
		Mock.reset()
	end
end)

case("carry: cards dragged one by one stay to the point, together only where that moves none", function(scenario)
	-- Icons of 66, 90 from one to the next and a little out of line; one too far off for that,
	-- one of another size beside it, and one out of line.
	local spots = { { 300, 360 }, { 301, 270 }, { 298, 181 }, { 300, -60 }, { 410, -60 }, { 100, 265 } }
	local keys = {}
	local ns = ready(scenario, {}, function(_, list)
		local out = { places = {}, placesMigrated = true, look = "neon", sizes = {} }
		for i, spot in ipairs(spots) do
			keys[i] = list[i].row.key
			out[keys[i]], out.places[keys[i]] = true, { x = spot[1], y = spot[2] }
		end
		out.sizes[keys[5]] = 1.5
		out.places["@breakfree"] = { x = 40, y = 60 }
		return out
	end)
	if ns then
		ns.Moments:Refresh()
		local m = ns.db.profile.moments
		for i, spot in ipairs(spots) do
			local x, y, size = stands(ns, keys[i])
			if not near(x, spot[1], 3) or not near(y, spot[2] - 62, 3) then
				fail(scenario, ("card %d was at %d, %d and is at %s, %s"):format(i, spot[1], spot[2] - 62, x, y))
			end
			if (size == 66) == (i == 5) or i == 5 and size ~= 99 then fail(scenario, "card " .. i .. " has icons of " .. size) end
		end
		local sum = {}
		for _, g in ipairs(m.groups) do sum[#sum + 1] = #g.keys end
		if table.concat(sum, " ") ~= "3 1 1 1 1" then fail(scenario, "the groups hold " .. table.concat(sum, " ")) end
		if m.groups[1].keys[1] ~= keys[1] or not m.groups[1].upright then fail(scenario, "the column is not read from the top") end
		local free = m.groups[ns.Moments.Groups.Of("@breakfree") or 1]
		if free.x ~= 40 or free.y ~= -2 or free.size ~= 66 then fail(scenario, ("break free is kept at %s, %s, icons of %s"):format(tostring(free.x), tostring(free.y), tostring(free.size))) end
		if m.places["@breakfree"].x ~= 40 then fail(scenario, "an old value was written over") end
	end
	-- Attached beside the buff prompt counts as placed; the places a row once left behind do not.
	ns = ready(scenario, {}, function(_, list)
		return { [list[1].row.key] = true, attach = { [list[1].row.key] = "left" }, places = { ["@breakfree"] = { x = 40, y = 200 } }, placesMigrated = true }
	end)
	if ns then
		ns.Moments:Refresh()
		local g = ns.db.profile.moments.groups[1]
		if g.place or g.x > -110 then fail(scenario, "a card attached at the left of the prompt was forgotten") end
		-- Nobody chose a size: a break free that was dragged is as big as the card all the same.
		local free = ns.db.profile.moments.groups[2]
		if not (free and free.keys[1] == "@breakfree" and free.size == g.size) then fail(scenario, "break free has icons of " .. tostring(free and free.size) .. ", the card of " .. tostring(g.size)) end
	end
	ns = ready(scenario, {}, function(_, list)
		return { [list[1].row.key] = true, places = { [list[1].row.key] = { x = 300, y = 300 } } }
	end)
	if ns then
		ns.Moments:Refresh()
		if ns.db.profile.moments.groups[1].place ~= "under" then fail(scenario, "a place nothing read any more moved the row") end
	end
end)

case("carry: what hung at the right of the buff prompt stays there, on nothing, the size of the cards", function(scenario)
	local ns = ready(scenario, { class = "MAGE", others = true }, function(ns, list)
		ns.db.profile.prompt.breakFree, ns.db.profile.prompt.cureFight = true, true
		return { [list[1].row.key] = true, places = { [list[1].row.key] = { x = -300, y = 200 } }, placesMigrated = true, look = "neon" }
	end)
	if not ns then return end
	ns.addon:Tick()
	ns.Moments:Refresh()
	local x, y, size = stands(ns, "@breakfree")
	local cx, cy, other = stands(ns, "@cure")
	if not x or not cx then fail(scenario, "SKIPPED -- no break free or cure") return end
	local cell = ns.MomentCard.Cell(66)
	if size ~= 66 or other ~= 66 then fail(scenario, "they have icons of " .. size .. " and " .. other) end
	-- Ten points from the prompt's right edge, and ten between them.
	if not near(x, 110 + 10 + cell / 2) or not near(y, -62) or not near(cx, x + cell + 10) or cy ~= y then
		fail(scenario, ("break free at %s, %s, the cure at %s, %s"):format(x, y, cx, cy))
	end
	local prompt = ns.Prompt:GetButton()
	prompt.GetCenter = function() return 200, 100 end
	ns.Prompt:ApplyStyle()
	ns.Moments:Take()
	if stands(ns, "@breakfree") ~= x then fail(scenario, "it went along with the buff prompt") end
end)

case("carry: the one row of a branch build keeps its place, its size and its order", function(scenario)
	for _, upright in ipairs({ false, true }) do
		local keys = {}
		local ns = ready(scenario, {}, function(_, list)
			for i = 1, 3 do keys[i] = list[4 - i].row.key end
			local out = { row = { version = 1, place = "free", x = 300, y = 90, upright = upright or nil, size = 64, frame = "steel", words = true, order = { keys[1], "gone", keys[2], keys[3] } } }
			for i = 1, 3 do out[list[i].row.key] = true end
			return out
		end)
		if not ns then return end
		ns.Moments:Refresh()
		local m = ns.db.profile.moments
		local g, p = m.groups[1], ns.Moments.Groups.placed[1]
		if #m.groups ~= 1 or g.size ~= 64 or m.row.frame ~= "steel" or m.row.version ~= 2 or m.row.order or m.row.x then fail(scenario, "it was not carried over whole") return end
		if table.concat(g.keys, " ") ~= table.concat({ keys[1], "gone", keys[2], keys[3] }, " ") then fail(scenario, "the order is " .. table.concat(g.keys, " ")) end
		-- That place was the middle of all it drew, words included.
		if not near((p.box[1] + p.box[2]) / 2, 300, 1) or not near((p.box[3] + p.box[4]) / 2, 90, 1) or p.upright ~= upright then
			fail(scenario, ("its middle is at %s, %s"):format((p.box[1] + p.box[2]) / 2, (p.box[3] + p.box[4]) / 2))
		end
		Mock.reset()
	end
end)

case("carry: nothing is carried over in a fight, nor before the buff prompt stands", function(scenario)
	local ns = ready(scenario, {}, function(_, list) return { [list[1].row.key] = true, promptX = 200, promptY = 300 } end)
	if ns then
		local m, Groups = ns.db.profile.moments, ns.Moments.Groups
		Mock.inCombat = true
		if Groups.Migrate(m) or m.row.version then fail(scenario, "it was carried over in a fight") end
		Mock.inCombat = false
		local styled = ns.Prompt.state.styled
		ns.Prompt.state.styled = nil
		if Groups.Migrate(m) or m.row.version then fail(scenario, "it was carried over before the buff prompt was put anywhere") end
		ns.Prompt.state.styled = styled
		if not Groups.Migrate(m) or m.groups[1].place then fail(scenario, "it was not carried over once it could be") end
	end
end)

-- Where the released version had each card, read off its own code on 30 December 2026: the
-- middle of the card from the middle of the buff prompt, the most urgent card first. `whole`
-- cards that stand as one group are looked at by their middle alone: icons that lay edge on
-- edge need more room now, and bars side by side close up.
case("carry: a row that wrapped, or stepped over something, is where it stood", function(scenario)
	local CASES = {
		{ "four bars in two lines", { promptX = 0 }, whole = { { 1, 2, 3, 4, x = 168, y = 97 } }, lines = 2, n = 4 },
		{ "six bars in a column", { promptX = 200 }, { { 200, 61 }, { 200, 133 }, { 200, 205 }, { 200, 277 }, { 200, 349 }, { 200, -83 } } },
		{ "six bars growing down", { grow = "down", promptX = 0, promptY = 100 },
			{ { 0, 100 }, { 0, -116 }, { 0, -188 }, { 0, -260 }, { 336, 100 }, { 336, 28 } } },
		{ "six icons, the last on a line of its own", { promptX = 300, look = "neon" }, { [6] = { 300, 133 } },
			whole = { { 1, 2, 3, 4, 5, x = 444, y = 61 } }, n = 6 },
		{ "five icons that stepped over the prompt", { promptX = -160, promptY = 0, look = "neon" }, { { -160, 0 } },
			whole = { { 2, 3, 4, 5, x = -52, y = 72 } }, n = 5 },
		{ "a row attached at the left", { attach = { ["@row"] = "left" } }, { { -281, 0 }, { -281, 72 }, { 391, 0 } } },
		{ "two attached at the right", { attach = { "right", "right" } }, { { 281, 0 }, { 281, -70 } } },
		{ "three attached at the right", { attach = { "right", "right", "right" }, look = "neon" }, { { 149, 0 }, { 149, -70 }, { 149, 70 } } },
		{ "attached at the right and above", { attach = { "above", "above", "right" } }, { { 0, 61 }, { -334, 61 }, { 281, -9 } } },
		{ "round one that was dragged", { promptX = -100, promptY = 100, look = "neon", places = { { x = 60, y = 110 } } },
			{ { 60, 110 }, [4] = { -100, 172 } }, whole = { { 2, 3, x = -64, y = 100 } }, n = 4 },
	}
	for _, c in ipairs(CASES) do
		local keys, exact = {}, c[3] or {}
		local ns = ready(scenario, {}, function(ns, list)
			local out, first = { placesMigrated = true }, {}
			for i = 1, c.n or #exact do
				local row = list[i].row
				first[i] = { row = row, rank = ns.Moments.Priority({ row = row, needs = ns.Sense.NeedSet(row) }) }
			end
			table.sort(first, function(a, b)
				if a.rank ~= b.rank then return a.rank < b.rank end
				return a.row.slot < b.row.slot
			end)
			for i, each in ipairs(first) do
				keys[i] = each.row.key
				out[keys[i]] = true
			end
			for name, value in pairs(c[2]) do
				if type(value) == "table" then
					local mine = {}
					for i, each in pairs(value) do mine[keys[i] or i] = each end
					value = mine
				end
				out[name] = value
			end
			return out
		end)
		if not ns then return end
		ns.Moments:Refresh()
		local m, G = ns.db.profile.moments, ns.Moments.Groups
		local _, _, _, ix, iy = G.Old.Card(m, ns.db.profile.prompt, keys[1])
		for i, key in ipairs(keys) do
			local x, y = stands(ns, key)
			if exact[i] and not (near(x - ix, exact[i][1], 3) and near(y - iy + 62, exact[i][2], 3)) then
				fail(scenario, ("%s: card %d stood at %d, %d and is at %.0f, %.0f"):format(c[1], i, exact[i][1], exact[i][2], x - ix, y - iy + 62))
			end
			if math.abs(x) > 683 or math.abs(y) > 384 then fail(scenario, c[1] .. ": card " .. i .. " is off the screen") end
			if G.at[key].size / 2 + 110 > math.abs(x) and G.at[key].size / 2 + 22 > math.abs(y + 62) then
				fail(scenario, c[1] .. ": card " .. i .. " lies on the buff prompt")
			end
		end
		for _, set in ipairs(c.whole or {}) do
			local p = G.placed[G.at[keys[set[1]]].group]
			local wx = p.n > 1 and p.n == #set and p
			-- Bars close up round the middle of the bars, icons stay where theirs was.
			if not wx or not near(p.x, set.x, 1) or not near(p.y + 62, set.y, 1) then
				fail(scenario, ("%s: %d cards round %.0f, %.0f, not %d round %d, %d"):format(c[1], p.n, p.x, p.y + 62, #set, set.x, set.y))
			end
			if c.lines and p.lines ~= c.lines then fail(scenario, c[1] .. ": they stand on " .. p.lines .. " lines") end
		end
		Mock.reset()
	end
end)

case("carry: a card bigger than the others stays so, in a row that was moved and in one that never was", function(scenario)
	for _, x in ipairs({ -300, false }) do
		local keys = {}
		local ns = ready(scenario, {}, function(_, list)
			local out = { promptX = x or nil, promptY = x and 200 or nil, look = "neon", sizes = {} }
			for i = 1, 3 do keys[i] = list[i].row.key out[keys[i]] = true end
			out.sizes[keys[1]], out.sizes["gone"] = 1.5, 2
			return out
		end)
		if not ns then return end
		ns.Moments:Refresh()
		local m = ns.db.profile.moments
		local got = {}
		for i, key in ipairs(keys) do got[i] = select(3, stands(ns, key)) end
		if table.concat(got, " ") ~= "99 66 66" then fail(scenario, (x and "moved" or "never moved") .. ": icons of " .. table.concat(got, " ")) end
		if #m.groups ~= 1 or m.groups[1].size ~= 66 or (m.groups[1].place == nil) ~= (x ~= false) then
			fail(scenario, ("%d groups, the first of %s at %s"):format(#m.groups, tostring(m.groups[1].size), tostring(m.groups[1].place)))
		end
		Mock.reset()
	end
end)

case("carry: an older string brings its one size, whatever sizes were left behind in the profile", function(scenario)
	local ns = ready(scenario, {}, function(_, list)
		return { [list[1].row.key] = true, sizes = { [list[1].row.key] = 0.6 }, row = { version = 2 }, groups = { { place = "under", size = 90, keys = { list[1].row.key } } } }
	end)
	if not ns then return end
	ns.Moments:Refresh()
	local m = ns.db.profile.moments
	m.row.version = 0
	ns.Moments:Refresh()
	if m.groups[1].size or m.groups[1].sizes then fail(scenario, "a string that says nothing of a size gave icons of " .. tostring(m.groups[1].size)) end
	m.row.version, m.cardSize = 0, 200
	ns.Moments:Refresh()
	local usual = math.floor(select(3, ns.Moments.Groups.Old.Card(m, ns.db.profile.prompt)) + 0.5)
	if m.groups[1].size ~= usual then fail(scenario, ("200%% gave icons of %s, not %d"):format(tostring(m.groups[1].size), usual)) end
end)

-- What a character knows, put to the client as a login of another one on the same profile.
local function becomes(ns, class, knows)
	Mock.class = class
	ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
	ns.Guard("probe combat actions", ns.ProbeCapabilities)
	local mine = ns.caps.moments
	if knows and mine then
		local list = {}
		for _, entry in ipairs(mine.list) do
			if knows(entry.row.key) then list[#list + 1] = entry else mine.byKey[entry.row.key] = nil end
		end
		mine.list, mine.n = list, #list
	end
	ns.Moments:Resume()
end

case("carry: a second character on the profile finds its own cards where it had put them", function(scenario)
	local named
	local priest = {}
	local ns = ready(scenario, {}, function(ns, list)
		named = ns.SpellNameFor
		local out = { placesMigrated = true, look = "neon", places = { blink = { x = -300, y = 200 }, evocation = { x = -300, y = 100 }, counterspell = { x = 400, y = 250 } },
			blink = true, evocation = true, counterspell = true, coldsnap = true, slowfall = true, promptX = -100, promptY = 330 }
		for i = 1, 2 do
			priest[i] = list[i].row.key
			out[priest[i]], out.places[priest[i]] = true, { x = 200, y = 60 - i * 90 }
		end
		return out
	end)
	if not ns then return end
	ns.Moments:Refresh()
	local x, y = stands(ns, priest[1])
	if not near(x, 200) or not near(y, -92) then fail(scenario, "the priest's own card is at " .. x .. ", " .. y) end
	-- The buff prompt was moved, and made smaller, before the mage first came.
	ns.Prompt:GetButton().GetCenter = function() return 200, 600 end
	ns.db.profile.prompt.scale = 0.5
	ns.Prompt:ApplyStyle()
	-- Not old enough for Blink yet.
	local grown = false
	becomes(ns, "MAGE", function(key) return key ~= "blink" or grown end)
	local WANT = { evocation = { -300, 38 }, counterspell = { 400, 188 } }
	for key, at in pairs(WANT) do
		-- Not every client has all of them.
		x, y = at[1], at[2]
		if ns.caps.moments.byKey[key] then x, y = stands(ns, key) end
		if not x or not near(x, at[1], 1) or not near(y, at[2], 1) then
			fail(scenario, ("the mage's %s stood at %d, %d and is at %s, %s"):format(key, at[1], at[2], tostring(x), tostring(y)))
		end
	end
	-- Its row, started where the profile's was: a line of what it knows.
	if stands(ns, "coldsnap") or stands(ns, "slowfall") then
		local p = ns.Moments.Groups.placed[ns.Moments.Groups.at[stands(ns, "coldsnap") and "coldsnap" or "slowfall"].group]
		if not near(p.y, 268, 1) then fail(scenario, "the mage's row is at " .. p.x .. ", " .. p.y) end
	end
	-- Blink the day it is learned: where it was dragged to, not behind the others.
	grown = true
	becomes(ns, "MAGE")
	x, y = stands(ns, "blink")
	if not x or not near(x, -300, 1) or not near(y, 138, 1) then fail(scenario, ("Blink, learned later, is at %s, %s"):format(tostring(x), tostring(y))) end
	-- Moved since, it is not carried over again.
	ns.Moments.Groups.Pull("blink", 10, 20)
	becomes(ns, "PRIEST")
	x, y = stands(ns, priest[1])
	if not near(x, 200) or not near(y, -92) then fail(scenario, "the priest's card went to " .. x .. ", " .. y) end
	becomes(ns, "MAGE")
	x, y = stands(ns, "blink")
	if x ~= 10 or y ~= 20 then fail(scenario, "Blink was put back at " .. tostring(x) .. ", " .. tostring(y)) end
	-- One row is one row, for what is learned after it too; and one step takes it back.
	local kept = ns.Moments.Groups.Keep()
	ns.Moments.Groups.OneRow()
	if ns.db.profile.moments.row.was then fail(scenario, "One row leaves old places waiting") end
	ns.Moments.Groups.Restore(kept)
	if not ns.db.profile.moments.row.was or stands(ns, "blink") ~= 10 then fail(scenario, "undo did not bring the places back") end
	ns.SpellNameFor = named
end)

case("carry: another profile is carried over from its own buff prompt, not from the last one's", function(scenario)
	local key
	local ns = ready(scenario, {}, function(_, list)
		key = list[1].row.key
		return { [key] = true }
	end)
	if not ns then return end
	ns.Moments:Refresh()
	local db = ns.db
	Mock.sv.profiles = Mock.sv.profiles or {}
	Mock.sv.profiles["Raid"] = { prompt = { point = "CENTER", relPoint = "CENTER", x = 400, y = 150, locked = true },
		moments = { [key] = true, look = "neon", placesMigrated = true, places = { [key] = { x = -100, y = 50 } } } }
	-- The prompt is where its settings had it when it was last styled, as in the game.
	local style, at = ns.Prompt.ApplyStyle, { 0, -62 }
	ns.Prompt:GetButton().GetCenter = function() return 1365 / 2 + at[1], 384 + at[2] end
	ns.Prompt.ApplyStyle = function(...)
		at = { ns.db.profile.prompt.x, ns.db.profile.prompt.y }
		return style(...)
	end
	db:SetProfile("Raid")
	ns.addon:Tick()
	local x, y = stands(ns, key)
	if not near(x or 0, 300, 1) or not near(y or 0, 200, 1) then
		fail(scenario, ("a card 100 left of a prompt at 400, 150 and 50 over it is at %s, %s"):format(tostring(x), tostring(y)))
	end
	-- Settings put over a profile that is still to be carried over: the prompt as they make it.
	local m = db.profile.moments
	m.row, m.groups, db.profile.prompt.x = nil, nil, 200
	ns.addon:RefreshConfig()
	ns.addon:Tick()
	ns.Prompt.ApplyStyle = style
	if not near(stands(ns, key) or 0, 100, 1) then fail(scenario, "settings put over it: the card is at " .. tostring(stands(ns, key)) .. ", not 100") end
end)
