-- Where the fight cards stand (Modules/Combat/Row.lua): one row, its shape, its place on
-- any screen, its order, what it keeps clear of, and the one move of an older profile.
--
-- Every scenario name starts with "onerow: ".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive
local CLASS = "PRIEST"

-- A priest who knows everything (a class with many cards), the buff prompt's
-- centre at px, py on a screen of sw x sh; `old` changes the profile before the cards
-- are first put anywhere, as one from before the row.
local function ready(scenario, sw, sh, px, py, old)
	Mock.reset()
	Mock.class = CLASS
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	Mock.screenWidth, Mock.screenHeight = sw or 1365, sh or 768
	Mock.promptCentreY = py or 322
	local ns = load(scenario)
	if not ns then return nil end
	drive(scenario, ns)
	local prompt = ns.Prompt:GetButton()
	local at = { px or (sw or 1365) / 2, py or 322 }
	prompt.GetCenter = function() return at[1], at[2] end
	-- No other fight button, but where a scenario brings one.
	for _, name in ipairs({ "BreakFree", "MendPet", "CureFight", "ReactiveWards" }) do ns[name].Applies = function() return false end end
	-- A name of its own for every spell, or the mock's one name makes one card of them all.
	local named = ns.SpellNameFor
	ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
	ns.Guard("probe combat actions", ns.ProbeCapabilities)
	ns.SpellNameFor = named
	if old then
		local m = ns.db.profile.moments
		m.row = nil
		for name, value in pairs(old(ns, ns.caps.moments.list) or {}) do m[name] = value end
	end
	return ns, at
end

-- The first `n` cards of the class on; the armed slots in the row's order.
local function arm(ns, n)
	local m = ns.db.profile.moments
	for i, entry in ipairs(ns.caps.moments.list) do m[entry.row.key] = i <= n end
	ns.Moments:Refresh()
	local out = {}
	for _, entry in ipairs(ns.caps.moments.list) do
		local slot = ns.Moments:Slot(entry.row.slot)
		if slot and slot.armed then out[#out + 1] = slot end
	end
	table.sort(out, function(a, b)
		if a.placedAt[2] ~= b.placedAt[2] then return a.placedAt[2] > b.placedAt[2] end
		return a.placedAt[1] < b.placedAt[1]
	end)
	return out
end

local function keys(slots)
	local out = {}
	for i, slot in ipairs(slots) do out[i] = slot.row.key end
	return table.concat(out, " ")
end

local function case(scenario, body)
	body(scenario)
	Mock.inCombat = false
	Mock.reset()
end

local function near(a, b, by) return math.abs(a - b) <= (by or 0.6) end

case("onerow: one to six cards are one centred line, seven and more two or more, eight a line at most", function(scenario)
	local ns = ready(scenario)
	if ns then
		local Row = ns.Moments.Row
		for n, want in pairs({ [1] = "1", [6] = "6", [7] = "4 3", [8] = "4 4", [12] = "6 6", [16] = "8 8", [17] = "6 6 5", [40] = "8 8 8 8 8" }) do
			local got = table.concat(Row.Lines(n), " ")
			if got ~= want then fail(scenario, n .. " cards stand " .. got .. ", not " .. want) end
		end
		local slots = arm(ns, 6)
		if #slots < 6 then fail(scenario, "SKIPPED -- fewer than six cards") return end
		for i, slot in ipairs(slots) do
			if not near(slot.placedAt[1], (i - 3.5) * 76) or not near(slot.placedAt[2], slots[1].placedAt[2], 0) then
				fail(scenario, ("card %d of six is at %s, %s"):format(i, slot.placedAt[1], slot.placedAt[2]))
			end
			if slot.button:GetWidth() ~= 68 or slot.button:GetHeight() ~= 68 then
				fail(scenario, "a card of six is not 68 wide and high: " .. tostring(slot.button:GetWidth()))
			end
			local at = slot.button.points[1]
			if at[2] ~= Row.Frame() then fail(scenario, "a card hangs on something else than the row's frame") end
		end
		-- Just under the buff prompt's usual place: 134 below the middle of a screen 768 high.
		if not near(slots[1].placedAt[2], -134, 1) then fail(scenario, "the row is at " .. slots[1].placedAt[2] .. ", not 134 below the middle") end
		slots = arm(ns, 7)
		if slots[1].button:GetWidth() ~= 60 then fail(scenario, "seven cards are not made for icons of 48: " .. slots[1].button:GetWidth()) end
		local top, second = 0, 0
		for _, slot in ipairs(slots) do
			if near(slot.placedAt[2], slots[1].placedAt[2]) then top = top + 1 else second = second + 1 end
		end
		if top ~= 4 or second ~= 3 then fail(scenario, ("seven cards stand %d and %d"):format(top, second)) end
		if not near(slots[1].placedAt[2] - slots[7].placedAt[2], 86) then
			fail(scenario, "the second line is " .. (slots[1].placedAt[2] - slots[7].placedAt[2]) .. " below the first, not 86")
		end
		if not near(slots[5].placedAt[1] + slots[7].placedAt[1], 0) then fail(scenario, "the second line is not centred") end
		Row.SaveSize(70)
		if slots[1].button:GetWidth() ~= 82 then fail(scenario, "a size the player chose is not kept with seven cards") end
		Row.SaveSize(500)
		if ns.db.profile.moments.row.size ~= 80 then fail(scenario, "a size past 80 was kept") end
	end
end)

case("onerow: at your left and right the row stands upright, over and under you it lies", function(scenario)
	local ns = ready(scenario)
	if ns then
		local Row = ns.Moments.Row
		local slots = arm(ns, 4)
		if #slots < 4 then fail(scenario, "SKIPPED -- fewer than four cards") return end
		for _, place in ipairs({ "left", "right", "over", "under" }) do
			Row.SavePlace(place)
			local a, b = slots[1].placedAt, slots[4].placedAt
			local upright = place == "left" or place == "right"
			if upright ~= (a[1] == b[1]) or upright == (a[2] == b[2]) then fail(scenario, place .. " has the wrong shape") end
			if place == "left" and a[1] > -200 or place == "right" and a[1] < 200 or place == "over" and a[2] < 100
				or place == "under" and a[2] > -100 then
				fail(scenario, ("%s puts a card at %s, %s"):format(place, a[1], a[2]))
			end
			-- The words of an upright row are on its outer side.
			local word = slots[1].word.points[1]
			local want = place == "left" and "RIGHT" or place == "right" and "LEFT" or "TOP"
			if word[1] ~= want then fail(scenario, place .. " writes its words from " .. tostring(word[1])) end
		end
	end
end)

case("onerow: whole on the screen, no card on another, on the buff prompt or on a fight button, wherever they are", function(scenario)
	local tried = 0
	for _, screen in ipairs({ { 1365, 768 }, { 1024, 768 }, { 2000, 1125 }, { 2133, 1200 } }) do
		local sw, sh = screen[1], screen[2]
		local ns, at = ready(scenario, sw, sh)
		if not ns then return end
		local Row = ns.Moments.Row
		local free = CreateFrame("Button", nil, UIParent)
		free:SetSize(40, 40)
		free.GetCenter = function() return at[1] + 140, at[2] end
		ns.BreakFree.Applies = function() return true end
		ns.BreakFree.Button = function() return free end
		for _, n in ipairs({ 1, 6, 7, 16 }) do
			for _, spot in ipairs({ { 0.5, 0.42 }, { 0.5, 0.3 }, { 0.5, 0.05 }, { 0.12, 0.5 }, { 0.85, 0.6 } }) do
				at[1], at[2] = math.floor(sw * spot[1]), math.floor(sh * spot[2])
				for _, place in ipairs({ "under", "over", "left", "right", "free" }) do
					for _, words in ipairs({ true, false }) do
						local row = ns.db.profile.moments.row
						row.place, row.x, row.y, row.words = place, -4000, at[2] - sh / 2, words
						local slots = arm(ns, n)
						if #slots < n and n < 16 then fail(scenario, "SKIPPED -- fewer cards than asked") return end
						local where = ("%d cards %s, words %s, the prompt at %d %d on %d x %d"):format(#slots, place, tostring(words),
							at[1], at[2], sw, sh)
						tried = tried + 1
						local p = Row.placed
						if math.abs(p.x) + p.w / 2 > sw / 2 + 0.6 or math.abs(p.y) + p.h / 2 > sh / 2 + 0.6 then
							fail(scenario, "off the screen: " .. where)
							return
						end
						for i, slot in ipairs(slots) do
							local a, half = slot.placedAt, slot.placedSize[1] / 2
							if math.abs(a[1]) + half > p.x + p.w / 2 + math.abs(p.x) * 2 + 1 then fail(scenario, "a card out of its row: " .. where) return end
							for name, b in pairs({ ["the buff prompt"] = { at[1], at[2], 110, 22 }, ["break free"] = { at[1] + 140, at[2], 20, 20 } }) do
								if math.abs(a[1] + sw / 2 - b[1]) < half + b[3] - 0.6 and math.abs(a[2] + sh / 2 - b[2]) < half + b[4] - 0.6 then
									fail(scenario, slot.row.key .. " is on " .. name .. ": " .. where)
									return
								end
							end
							for j = 1, i - 1 do
								local o = slots[j].placedAt
								if math.abs(a[1] - o[1]) < 2 * half and math.abs(a[2] - o[2]) < 2 * half then
									fail(scenario, slot.row.key .. " is on " .. slots[j].row.key .. ": " .. where)
									return
								end
							end
						end
					end
				end
			end
		end
		Mock.reset()
	end
	if tried < 700 then fail(scenario, "SKIPPED -- only " .. tried .. " places tried") end
end)

case("onerow: on a small screen the cards are drawn smaller rather than off it", function(scenario)
	local ns = ready(scenario, 420, 320, 210, 40)
	if ns then
		ns.db.profile.moments.row.size = 80
		local slots = arm(ns, 12)
		if #slots < 12 then fail(scenario, "SKIPPED -- fewer than twelve cards") return end
		local p = ns.Moments.Row.placed
		if p.size >= 80 or p.w > 420 or p.h > 320 then fail(scenario, ("icons of %d, %d x %d"):format(p.size, p.w, p.h)) end
		if ns.db.profile.moments.row.size ~= 80 then fail(scenario, "the size the player chose was changed") end
	end
end)

case("onerow: moving the buff prompt moves no card, but one put on the row pushes it clear", function(scenario)
	local ns, at = ready(scenario)
	if ns then
		local slots = arm(ns, 3)
		local x, y = slots[1].placedAt[1], slots[1].placedAt[2]
		at[1], at[2] = 300, 600
		ns.Prompt:ApplyStyle()
		if not ns.Moments:Wanted() then fail(scenario, "a prompt moved is not looked at by the next scan") end
		ns.Moments:Refresh()
		if slots[1].placedAt[1] ~= x or slots[1].placedAt[2] ~= y then fail(scenario, "the cards went along with the buff prompt") end
		at[1], at[2] = 1365 / 2, 768 / 2 - 134
		-- Before the pull, though no scan has run since.
		ns.Moments:Take()
		local p = ns.Moments.Row.placed
		if not p.onto or math.abs(p.y + 134) < p.h / 2 + 22 and math.abs(p.x) < p.w / 2 + 110 then
			fail(scenario, ("a buff prompt dropped on the row left it there: %d, %d"):format(p.x, p.y))
		end
		if ns.db.profile.moments.row.place ~= "under" then fail(scenario, "being pushed aside changed the place chosen") end
	end
end)

case("onerow: the order is the player's, a new card joins at the right end, one switched off keeps its position", function(scenario)
	local ns = ready(scenario)
	if ns then
		local m, list = ns.db.profile.moments, ns.caps.moments.list
		local a, b, c = list[1].row.key, list[2].row.key, list[3].row.key
		m[c], m[a] = true, false
		ns.Moments:Refresh()
		m[a] = true
		ns.Moments:Refresh()
		m[b] = true
		ns.Moments:Refresh()
		local got = keys(arm(ns, 3))
		if got ~= c .. " " .. a .. " " .. b then fail(scenario, "switched on one by one they stand: " .. got) end
		m.row.order = { b, "not-known-now", c, a }
		got = keys(arm(ns, 3))
		if got ~= b .. " " .. c .. " " .. a then fail(scenario, "the saved order is not kept: " .. got) end
		m[c] = false
		ns.Moments:Refresh()
		m[c] = true
		ns.Moments:Refresh()
		got = keys(arm(ns, 3))
		if got ~= b .. " " .. c .. " " .. a then fail(scenario, "switched off and on again it lost its position: " .. got) end
		if table.concat(m.row.order, " ") ~= table.concat({ b, "not-known-now", c, a }, " ") then
			fail(scenario, "a key not known now lost its position: " .. table.concat(m.row.order, " "))
		end
	end
end)

case("onerow: a place dragged is kept, the row moved as one, and put back by Reset", function(scenario)
	local ns = ready(scenario)
	if ns then
		local Row = ns.Moments.Row
		local slots = arm(ns, 3)
		local gap = slots[2].placedAt[1] - slots[1].placedAt[1]
		local ok = Row.Save(250, 150)
		local row = ns.db.profile.moments.row
		if not ok or row.place ~= "free" or row.x ~= 250 or row.y ~= 150 then
			fail(scenario, ("dropped at 250, 150 it is kept %s at %s, %s"):format(tostring(row.place), tostring(row.x), tostring(row.y)))
		end
		if slots[2].placedAt[1] ~= 250 or slots[2].placedAt[1] - slots[1].placedAt[1] ~= gap then fail(scenario, "the cards did not move as one") end
		-- On the buff prompt: put clear of it, and that is what is kept.
		local _, onto = Row.Save(0, -62)
		if onto ~= "the buff prompt" then fail(scenario, "dropped on the buff prompt it was put clear of " .. tostring(onto)) end
		if row.x ~= Row.placed.x or row.y ~= Row.placed.y or row.y == -62 then fail(scenario, "the place kept is not the one shown") end
		if Row.Hit()(0, -62) ~= "the buff prompt" or Row.Hit()(3000, 0) ~= false or Row.Hit()(400, 200) ~= nil then
			fail(scenario, "a drag is not told what it is over")
		end
		-- Upright it stays upright where it is dragged.
		Row.SavePlace("left")
		Row.Save(300, 100)
		if slots[1].placedAt[1] ~= slots[3].placedAt[1] then fail(scenario, "an upright row lay down as it was dragged") end
		Row.Reset()
		if row.place ~= "under" or row.x or row.y or row.upright or row.size then fail(scenario, "Reset did not put the row back") end
		Mock.inCombat = true
		if Row.Save(10, 10) or Row.SaveSize(60) or Row.SavePlace("over") then fail(scenario, "the row was changed in a fight") end
		Mock.inCombat = false
	end
end)

case("onerow: settings gone wrong are mended", function(scenario)
	local ns = ready(scenario)
	if ns then
		local Row = ns.Moments.Row
		local m = { row = { place = "sideways", x = 0 / 0, y = 3, size = 999, frame = "tin", words = "yes", order = { "a", 4, "a", "b" },
			version = "two", upright = 1 } }
		local row = Row.Repair(m)
		if row.place ~= "under" or row.x or row.size ~= 80 or row.frame ~= "plain" or row.words ~= true
			or table.concat(row.order, " ") ~= "a b" or row.version ~= nil or row.upright ~= nil then
			fail(scenario, "a value nobody can pick was kept")
		end
		row = Row.Repair({ row = { place = "free" } })
		if row.place ~= "under" then fail(scenario, "a free place with no place in it was kept") end
		if type(Row.Repair({ row = 7 }).order) ~= "table" then fail(scenario, "a row that is no table was kept") end
		if Row.SavePlace("tin") or Row.SaveSize("big") then fail(scenario, "a value nobody can pick was taken") end
	end
end)

---------------------------------------------------------------------------
-- a profile from before the row
---------------------------------------------------------------------------

case("onerow: an old profile that never moved a card gets the usual place, its switches and words, one reason together", function(scenario)
	local ns = ready(scenario, nil, nil, nil, nil, function(_, list)
		local out = {}
		for i = 1, 6 do out[list[i].row.key] = true end
		out.health, out.alertSound, out.clickThrough = 35, true, true
		return out
	end)
	if ns then
		ns.Moments:Refresh()
		local m = ns.db.profile.moments
		local row = m.row
		if row.version ~= 1 then fail(scenario, "it was not carried over") return end
		if row.place ~= "under" or row.size or row.frame ~= "plain" or row.words ~= true then
			fail(scenario, ("%s, size %s, frame %s, words %s"):format(tostring(row.place), tostring(row.size), tostring(row.frame), tostring(row.words)))
		end
		if m.health ~= 35 or m.alertSound ~= true or m.clickThrough ~= true then fail(scenario, "a limit, the sound or the clicks changed") end
		local on, seen, last = 0, {}, nil
		for _, entry in ipairs(ns.caps.moments.list) do if m[entry.row.key] then on = on + 1 end end
		if on ~= 6 or #row.order ~= 6 then fail(scenario, ("%d switches on, %d in the order, of 6"):format(on, #row.order)) end
		for _, key in ipairs(row.order) do
			local word = ns.MomentCard.WordOf(ns.caps.moments.byKey[key].row)
			if word ~= last and seen[word] then fail(scenario, word .. " stands in two places of the row") end
			seen[word], last = true, word
		end
		if row.news ~= true then fail(scenario, "nothing tells the options page that the cards became one row") end
		-- Once: what the player does after stays.
		row.place, m.cardSize, m.promptX = "over", 200, 500
		ns.Moments:Refresh()
		if row.place ~= "over" or row.size then fail(scenario, "it was carried over twice") end
	end
end)

case("onerow: an old row that was moved keeps its middle, its order, its size and its frame", function(scenario)
	for _, grow in ipairs({ "right", "left", "down" }) do
		local ns = ready(scenario, nil, nil, nil, nil, function(_, list)
			local out = { promptX = 200, promptY = 300, look = "dragon", grow = grow, cardSize = 180, combatPromptSizeSet = true, gap = 10 }
			for i = 1, 3 do out[list[i].row.key] = true end
			return out
		end)
		if not ns then return end
		ns.Moments:Refresh()
		local m = ns.db.profile.moments
		local row = m.row
		-- A dragon at 180%: 79.2 high as a bar, its icon 85% of that, the frame round it.
		local box = 79.2 * 0.85 / (0.7485 - 0.2515) * 0.94
		local x, y = 200, 300 + 322 - 384
		if grow == "right" then x = x + box + 10 elseif grow == "left" then x = x - box - 10 else y = y - box - 10 end
		if row.place ~= "free" or not near(row.x, x, 2) or not near(row.y, y, 2) then
			fail(scenario, ("%s: the middle is kept at %s, %s and was at %d, %d"):format(grow, tostring(row.x), tostring(row.y), x, y))
		end
		if row.frame ~= "dragon" then fail(scenario, "the frame became " .. tostring(row.frame)) end
		if row.words ~= false then fail(scenario, "an icon that had no words has them now") end
		if row.size ~= 67 then fail(scenario, "icons of 67 became " .. tostring(row.size)) end
		if (row.upright == true) ~= (grow == "down") then fail(scenario, grow .. ": upright is " .. tostring(row.upright)) end
		-- The most urgent was where the old row began.
		local first = grow == "left" and row.order[3] or row.order[1]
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

case("onerow: old cards dragged one by one become a row at their middle, read as they stood", function(scenario)
	for _, tall in ipairs({ false, true }) do
		local want
		local ns = ready(scenario, nil, nil, nil, nil, function(_, list)
			local a, b, c = list[1].row.key, list[2].row.key, list[3].row.key
			want = tall and { b, c, a } or { c, a, b }
			local places = tall and { [b] = { x = 300, y = 300 }, [c] = { x = 310, y = 200 }, [a] = { x = 300, y = 100 } }
				or { [c] = { x = -300, y = 200 }, [a] = { x = -100, y = 210 }, [b] = { x = 200, y = 200 } }
			places["@breakfree"] = { x = 40, y = 60 }
			return { [a] = true, [b] = true, [c] = true, places = places, placesMigrated = true, look = "frost" }
		end)
		if not ns then return end
		ns.Moments:Refresh()
		local m = ns.db.profile.moments
		local row = m.row
		local x, y = tall and 300 or -100, 200 + 322 - 384
		if row.place ~= "free" or not near(row.x, x, 60) or not near(row.y, y, 12) then
			fail(scenario, ("the middle is kept at %s, %s and was at %d, %d"):format(tostring(row.x), tostring(row.y), x, y))
		end
		if (row.upright == true) ~= tall then fail(scenario, "upright is " .. tostring(row.upright)) end
		if table.concat(row.order, " ") ~= table.concat(want, " ") then fail(scenario, "they are read " .. table.concat(row.order, " ")) end
		if row.frame ~= "plain" or row.words ~= true or row.size then fail(scenario, "a bar did not become the plain card") end
		if not (m.places and m.places["@breakfree"] and m.places["@breakfree"].x == 40) then fail(scenario, "break free lost its place") end
		Mock.reset()
	end
	-- Attached beside the buff prompt counts as placed; the places a row once left behind do not.
	local ns = ready(scenario, nil, nil, nil, nil, function(_, list)
		return { [list[1].row.key] = true, attach = { [list[1].row.key] = "left" } }
	end)
	if ns then
		ns.Moments:Refresh()
		if ns.db.profile.moments.row.place ~= "free" or ns.db.profile.moments.row.x > -110 then fail(scenario, "a card attached at the left of the prompt was forgotten") end
	end
	ns = ready(scenario, nil, nil, nil, nil, function(_, list)
		return { [list[1].row.key] = true, places = { [list[1].row.key] = { x = 300, y = 300 } } }
	end)
	if ns then
		ns.Moments:Refresh()
		if ns.db.profile.moments.row.place ~= "under" then fail(scenario, "a place nothing read any more moved the row") end
	end
end)

case("onerow: nothing is carried over in a fight, nor before the buff prompt stands", function(scenario)
	local ns = ready(scenario, nil, nil, nil, nil, function(_, list) return { [list[1].row.key] = true, promptX = 200, promptY = 300 } end)
	if ns then
		local m, Row = ns.db.profile.moments, ns.Moments.Row
		Mock.inCombat = true
		if Row.Migrate(m) or m.row.version then fail(scenario, "it was carried over in a fight") end
		Mock.inCombat = false
		local serial = ns.Prompt.state.styleSerial
		ns.Prompt.state.styleSerial = nil
		if Row.Migrate(m) or m.row.version then fail(scenario, "it was carried over before the buff prompt was put anywhere") end
		ns.Prompt.state.styleSerial = serial
		if not Row.Migrate(m) or m.row.place ~= "free" then fail(scenario, "it was not carried over once it could be") end
	end
end)

case("onerow: a settings string carries the row's look and order, never its place, and an older string is carried over", function(scenario)
	local ns = ready(scenario)
	if ns then
		local Row = ns.Moments.Row
		arm(ns, 3)
		local m = ns.db.profile.moments
		m.row.order = { m.row.order[2], m.row.order[1], m.row.order[3] }
		local order = table.concat(m.row.order, " ")
		m.row.frame, m.row.words, m.row.size = "steel", false, 64
		Row.Save(250, 150)
		local text = ns.ExportSettings()
		if not text:find("moments.row.version=1", 1, true) or not text:find("moments.row.frame=steel", 1, true) then fail(scenario, "the row is not in the string: " .. text) end
		if text:find("moments.row.x", 1, true) or text:find("moments.row.place", 1, true) then fail(scenario, "the place on this screen is in the string") end
		m.row.order, m.row.frame, m.row.words, m.row.size = {}, "plain", true, nil
		Row.SavePlace("over")
		if not ns.ImportSettings(text) then fail(scenario, "its own string is refused") return end
		local row = ns.db.profile.moments.row
		if row.frame ~= "steel" or row.words ~= false or row.size ~= 64 or table.concat(row.order, " ") ~= order then
			fail(scenario, ("read back: %s, words %s, size %s, %s"):format(tostring(row.frame), tostring(row.words), tostring(row.size), table.concat(row.order, " ")))
		end
		if row.place ~= "over" then fail(scenario, "a string moved the row to " .. tostring(row.place)) end
		-- One from before the row: signed as any other.
		local function signed(body)
			local h = 0
			body = "MNR1:" .. body
			for i = 1, #body do h = (h * 31 + body:byte(i)) % 16777213 end
			return ("%s:%06x"):format(body, h)
		end
		-- With a card on, and the old place of a profile carried over long ago still in it.
		local m2 = ns.db.profile.moments
		m2.promptX, m2.promptY = 300, 200
		local ok, said = ns.ImportSettings(signed("moments." .. ns.caps.moments.list[1].row.key .. "=1;moments.cardSize=180;moments.look=dragon;moments.neonText=1;moments.gap=12;moments.perLine=3"))
		row = ns.db.profile.moments.row
		if not ok then fail(scenario, "an older string is refused: " .. tostring(said)) return end
		if row.version ~= 1 or row.frame ~= "dragon" or row.words ~= true or row.size ~= 67 then
			fail(scenario, ("an older string became %s, words %s, size %s"):format(tostring(row.frame), tostring(row.words), tostring(row.size)))
		end
		if row.place ~= "over" then fail(scenario, "an older string moved the row") end
		ns.UndoImport()
		row = ns.db.profile.moments.row
		if row.frame ~= "steel" or row.size ~= 64 then fail(scenario, "undoing it did not bring the row back") end
		-- 100 there was chosen: on a profile it may be the slider's first start.
		ns.ImportSettings(signed("moments.cardSize=100"))
		if ns.db.profile.moments.row.size ~= 40 then fail(scenario, "a size of 100 sent on purpose came over as " .. tostring(ns.db.profile.moments.row.size)) end
		ns = ready(scenario)
		ns.Moments:Refresh()
		if ns.ExportSettings():find("moments.row", 1, true) then fail(scenario, "the usual row is in a string: " .. ns.ExportSettings()) end
	end
end)
