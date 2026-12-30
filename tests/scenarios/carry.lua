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
		-- A dragon at 180%: 79.2 high as a bar, its icon 85% of that, the frame round it.
		local box = 79.2 * 0.85 / (0.7485 - 0.2515) * 0.94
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
		local serial = ns.Prompt.state.styleSerial
		ns.Prompt.state.styleSerial = nil
		if Groups.Migrate(m) or m.row.version then fail(scenario, "it was carried over before the buff prompt was put anywhere") end
		ns.Prompt.state.styleSerial = serial
		if not Groups.Migrate(m) or m.groups[1].place then fail(scenario, "it was not carried over once it could be") end
	end
end)
