-- The fight cards as a new player has them (Modules/Combat/Groups.lua): one row, its shape,
-- its usual places on any screen, its order, what it keeps clear of, and what of it is in a
-- settings string. Groups of the player's own are groups.lua, an older profile carry.lua.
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
		m.row, m.groups = nil, nil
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
		local Groups = ns.Moments.Groups
		for n, want in pairs({ [1] = "1", [6] = "6", [7] = "4 3", [8] = "4 4", [12] = "6 6", [16] = "8 8", [17] = "6 6 5", [40] = "8 8 8 8 8" }) do
			local got = table.concat(Groups.Lines(n), " ")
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
			if at[2] ~= Groups.Frame(1) then fail(scenario, "a card hangs on something else than the group's frame") end
		end
		-- Just under the buff prompt's usual place: 134 below the middle of a screen 768 high.
		if not near(slots[1].placedAt[2], -134, 1) then fail(scenario, "the row is at " .. slots[1].placedAt[2] .. ", not 134 below the middle") end
		slots = arm(ns, 7)
		if slots[1].button:GetWidth() ~= 58 then fail(scenario, "seven cards are not made for icons of 48: " .. slots[1].button:GetWidth()) end
		local top, second = 0, 0
		for _, slot in ipairs(slots) do
			if near(slot.placedAt[2], slots[1].placedAt[2]) then top = top + 1 else second = second + 1 end
		end
		if top ~= 4 or second ~= 3 then fail(scenario, ("seven cards stand %d and %d"):format(top, second)) end
		-- A card of 58, its word on two lines of 14, 3 from it, and the gap of 8.
		if not near(slots[1].placedAt[2] - slots[7].placedAt[2], 97) then
			fail(scenario, "the second line is " .. (slots[1].placedAt[2] - slots[7].placedAt[2]) .. " below the first, not 97")
		end
		if not near(slots[5].placedAt[1] + slots[7].placedAt[1], 0) then fail(scenario, "the second line is not centred") end
		Groups.Resize(1, 70)
		if slots[1].button:GetWidth() ~= 82 then fail(scenario, "a size the player chose is not kept with seven cards") end
		Groups.Resize(1, 500)
		if ns.db.profile.moments.groups[1].size ~= 112 then fail(scenario, "500 was kept as " .. tostring(ns.db.profile.moments.groups[1].size)) end
	end
end)

case("onerow: at your left and right the row stands upright, over and under you it lies", function(scenario)
	local ns = ready(scenario)
	if ns then
		local Groups = ns.Moments.Groups
		local slots = arm(ns, 4)
		if #slots < 4 then fail(scenario, "SKIPPED -- fewer than four cards") return end
		for _, place in ipairs({ "left", "right", "over", "under" }) do
			Groups.SavePlace(1, place)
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

case("onerow: whole on the screen, no card on another or on the buff prompt, wherever it is", function(scenario)
	local tried = 0
	for _, screen in ipairs({ { 1365, 768 }, { 1024, 768 }, { 2000, 1125 }, { 2133, 1200 } }) do
		local sw, sh = screen[1], screen[2]
		local ns, at = ready(scenario, sw, sh)
		if not ns then return end
		local Groups = ns.Moments.Groups
		for _, n in ipairs({ 1, 6, 7, 16 }) do
			for _, spot in ipairs({ { 0.5, 0.42 }, { 0.5, 0.3 }, { 0.5, 0.05 }, { 0.12, 0.5 }, { 0.85, 0.6 } }) do
				at[1], at[2] = math.floor(sw * spot[1]), math.floor(sh * spot[2])
				for _, place in ipairs({ "under", "over", "left", "right" }) do
					for _, words in ipairs({ true, false }) do
						local m = ns.db.profile.moments
						m.row.words = words
						if m.groups then m.groups[1].place = place end
						local slots = arm(ns, n)
						if #slots < n and n < 16 then fail(scenario, "SKIPPED -- fewer cards than asked") return end
						local where = ("%d cards %s, words %s, the prompt at %d %d on %d x %d"):format(#slots, place, tostring(words),
							at[1], at[2], sw, sh)
						tried = tried + 1
						local p = Groups.placed[1]
						if p.place ~= place then fail(scenario, "SKIPPED -- the row is at " .. tostring(p.place) .. ": " .. where) return end
						if p.box[1] < -sw / 2 - 0.6 or p.box[2] > sw / 2 + 0.6 or p.box[3] < -sh / 2 - 0.6 or p.box[4] > sh / 2 + 0.6 then
							fail(scenario, "off the screen: " .. where)
							return
						end
						for i, slot in ipairs(slots) do
							local a, half = slot.placedAt, slot.placedSize[1] / 2
							if math.abs(a[1]) + half > p.x + p.w / 2 + math.abs(p.x) * 2 + 1 then fail(scenario, "a card out of its row: " .. where) return end
							for name, b in pairs({ ["the buff prompt"] = { at[1], at[2], 110, 22 } }) do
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
	if tried < 600 then fail(scenario, "SKIPPED -- only " .. tried .. " places tried") end
end)

case("onerow: on a small screen the cards are drawn smaller rather than off it", function(scenario)
	local ns = ready(scenario, 420, 320, 210, 40)
	if ns then
		arm(ns, 12)
		ns.db.profile.moments.groups[1].size = 80
		local slots = arm(ns, 12)
		if #slots < 12 then fail(scenario, "SKIPPED -- fewer than twelve cards") return end
		local p = ns.Moments.Groups.placed[1]
		if p.size >= 80 or p.w > 420 or p.h > 320 then fail(scenario, ("icons of %d, %d x %d"):format(p.size, p.w, p.h)) end
		-- At your right there is less room still: whole on the screen all the same.
		for _, place in ipairs({ "right", "left", "over" }) do
			ns.Moments.Groups.SavePlace(1, place)
			p = ns.Moments.Groups.placed[1]
			if p.box[1] < -210 or p.box[2] > 210 or p.box[3] < -160 or p.box[4] > 160 then fail(scenario, place .. " leaves the screen") end
		end
		if ns.db.profile.moments.groups[1].size ~= 80 then fail(scenario, "the size the player chose was changed") end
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
		local p = ns.Moments.Groups.placed[1]
		if not p.onto or math.abs(p.y + 134) < p.h / 2 + 22 and math.abs(p.x) < p.w / 2 + 110 then
			fail(scenario, ("a buff prompt dropped on the row left it there: %d, %d"):format(p.x, p.y))
		end
		if ns.db.profile.moments.groups[1].place ~= "under" then fail(scenario, "being pushed aside changed the place chosen") end
	end
end)

case("onerow: the order is the player's, a new card joins at the right end, one switched off keeps its position", function(scenario)
	local ns = ready(scenario)
	if ns then
		local m, list = ns.db.profile.moments, ns.caps.moments.list
		local a, b, c = list[1].row.key, list[2].row.key, list[3].row.key
		m.row.ordered = true
		m[c], m[a] = true, false
		ns.Moments:Refresh()
		m[a] = true
		ns.Moments:Refresh()
		m[b] = true
		ns.Moments:Refresh()
		local got = keys(arm(ns, 3))
		if got ~= c .. " " .. a .. " " .. b then fail(scenario, "switched on one by one they stand: " .. got) end
		m.groups[1].keys = { b, "not-known-now", c, a }
		got = keys(arm(ns, 3))
		if got ~= b .. " " .. c .. " " .. a then fail(scenario, "the saved order is not kept: " .. got) end
		m[c] = false
		ns.Moments:Refresh()
		m[c] = true
		ns.Moments:Refresh()
		got = keys(arm(ns, 3))
		if got ~= b .. " " .. c .. " " .. a then fail(scenario, "switched off and on again it lost its position: " .. got) end
		if table.concat(m.groups[1].keys, " ") ~= table.concat({ b, "not-known-now", c, a }, " ") then
			fail(scenario, "a key not known now lost its position: " .. table.concat(m.groups[1].keys, " "))
		end
	end
end)

case("onerow: moved, the row stays to the point and as one, and Reset puts it back", function(scenario)
	local ns = ready(scenario)
	if ns then
		local Groups = ns.Moments.Groups
		local slots = arm(ns, 3)
		local gap = slots[2].placedAt[1] - slots[1].placedAt[1]
		local ok = Groups.Move(1, 250.24, 150)
		local g = ns.db.profile.moments.groups[1]
		if not ok or g.place or g.x ~= 250.2 or g.y ~= 150 then
			fail(scenario, ("dropped at 250.24, 150 it is kept %s at %s, %s"):format(tostring(g.place), tostring(g.x), tostring(g.y)))
		end
		if slots[2].placedAt[1] ~= 250.2 or slots[2].placedAt[1] - slots[1].placedAt[1] ~= gap then fail(scenario, "the cards did not move as one") end
		-- On the buff prompt too: the player put it there.
		Groups.Move(1, 0, -62)
		ns.Moments:Take()
		if g.y ~= -62 or slots[2].placedAt[2] ~= -62 then fail(scenario, "dropped on the buff prompt it was moved off it") end
		-- Upright it stays upright where it is dragged.
		Groups.SavePlace(1, "left")
		Groups.Move(1, 300, 100)
		if slots[1].placedAt[1] ~= slots[3].placedAt[1] then fail(scenario, "an upright row lay down as it was dragged") end
		ns.Moments:ResetPosition()
		g = ns.db.profile.moments.groups[1]
		if g.place ~= "under" or g.x or g.y or g.upright or g.size then fail(scenario, "Reset did not put the row back") end
		Mock.inCombat = true
		if Groups.Move(1, 10, 10) or Groups.Resize(1, 60) or Groups.SavePlace(1, "over") then fail(scenario, "the row was changed in a fight") end
		Mock.inCombat = false
	end
end)

case("onerow: settings gone wrong are mended", function(scenario)
	local ns = ready(scenario)
	if ns then
		local Groups = ns.Moments.Groups
		local m = { row = { frame = "tin", words = "yes", version = 2 }, groups = {
			{ place = "sideways", x = 0 / 0, y = 3, size = 999, gap = -4, perLine = 0.2, upright = 1, keys = { "a", 4, "a", "b" }, sizes = { a = 3, c = 40, b = "x" } },
			7, { x = 5, y = 6, keys = {} }, { place = "over", x = 3, y = 4, keys = { "b", "d" } }, { x = 1, y = 2, keys = { "a" } }, { keys = { "e" } } } }
		local row = Groups.Repair(m)
		if row.frame ~= "plain" or row.words ~= true or row.version ~= 2 then fail(scenario, "a look nobody can pick was kept") end
		if #m.groups ~= 3 then fail(scenario, #m.groups .. " groups of the three that hold a card") return end
		local a, b, c = m.groups[1], m.groups[2], m.groups[3]
		if a.place ~= "under" or a.x or a.size ~= 112 or a.gap ~= 0 or a.perLine ~= 1 or a.upright or table.concat(a.keys, " ") ~= "a b"
			or a.sizes.a ~= 32 or a.sizes.b or a.sizes.c then
			fail(scenario, "a value nobody can pick was kept in a group")
		end
		-- A card in two groups is the first one's; a usual place needs no other.
		if table.concat(b.keys, " ") ~= "d" or b.place ~= "over" or b.x then fail(scenario, "the second group holds " .. table.concat(b.keys, " ")) end
		if c.place ~= "left" then fail(scenario, "a group with no place has " .. tostring(c.place)) end
		m = { row = { version = 2 }, groups = { "x" } }
		Groups.Repair(m)
		if #m.groups ~= 1 or m.groups[1].place ~= "under" or #m.groups[1].keys ~= 0 then fail(scenario, "no group at all did not become the empty row") end
		m = { row = 7 }
		Groups.Repair(m)
		if m.groups ~= nil or type(m.row) ~= "table" then fail(scenario, "a profile still to be carried over was given a row") end
		if Groups.SavePlace(1, "tin") or Groups.Resize(1, "big") or Groups.Move(1, 0 / 0, 3) then fail(scenario, "a value nobody can pick was taken") end
	end
end)

case("onerow: a settings string carries the cards' look, groups and order, never a place, and an older string is carried over", function(scenario)
	local ns = ready(scenario)
	if ns then
		local Groups = ns.Moments.Groups
		arm(ns, 3)
		local m = ns.db.profile.moments
		local keys = m.groups[1].keys
		local a, b, c = keys[1], keys[2], keys[3]
		Groups.Reorder({ b, a, c })
		m.row.frame, m.row.words = "steel", false
		Groups.Pull(c, 250, 150)
		Groups.Resize(1, 64)
		Groups.ResizeCard(b, 40)
		Groups.SetGap(1, 20)
		Groups.SetShape(1, true, 2)
		local text = ns.ExportSettings()
		if not text:find("moments.row.version=2", 1, true) or not text:find("moments.row.frame=steel", 1, true)
			or not text:find("moments.groups=64/20/2/u:" .. b .. "~40:" .. a, 1, true) then
			fail(scenario, "the cards are not in the string: " .. text)
		end
		if text:find("250", 1, true) or text:find("under", 1, true) then fail(scenario, "a place on this screen is in the string: " .. text) end
		-- On a profile with one row over its head, and nothing said of the second group.
		m.groups = { { place = "over", keys = { a, b, c } } }
		m.row.frame, m.row.words = "plain", true
		if not ns.ImportSettings(text) then fail(scenario, "its own string is refused") return end
		m = ns.db.profile.moments
		local g, h = m.groups[1], m.groups[2]
		if m.row.frame ~= "steel" or m.row.words ~= false or not h or g.size ~= 64 or g.gap ~= 20 or g.perLine ~= 2 or not g.upright
			or g.sizes[b] ~= 40 or table.concat(g.keys, " ") ~= b .. " " .. a or table.concat(h.keys, " ") ~= c then
			fail(scenario, "read back it is " .. ns.ExportSettings())
			return
		end
		if g.place ~= "over" then fail(scenario, "a string moved the row to " .. tostring(g.place)) end
		if h.x or h.place ~= "under" then fail(scenario, "a group new here is at " .. tostring(h.place)) end
		ns.UndoImport()
		m = ns.db.profile.moments
		if #m.groups ~= 1 or m.groups[1].size or #m.groups[1].keys ~= 3 or m.row.frame ~= "plain" then fail(scenario, "undoing it did not bring the row back") end
		for _, bad in ipairs({ "x", "0/-/0/-b", "0/-/0/-:", "0/-/0/-:a~", "0/-/0" }) do
			local body = "MNR1:moments.row.version=2;moments.groups=" .. bad
			local h2 = 0
			for i = 1, #body do h2 = (h2 * 31 + body:byte(i)) % 16777213 end
			if ns.ImportSettings(("%s:%06x"):format(body, h2)) then fail(scenario, "a damaged list of groups was read: " .. bad) end
		end
		-- One from before the groups: signed as any other.
		local function signed(body)
			local h2 = 0
			body = "MNR1:" .. body
			for i = 1, #body do h2 = (h2 * 31 + body:byte(i)) % 16777213 end
			return ("%s:%06x"):format(body, h2)
		end
		-- With a card on, and the old place of a profile carried over long ago still in it.
		m.promptX, m.promptY = 300, 200
		Groups.Pull(c, 250, 150)
		local ok, said = ns.ImportSettings(signed("moments." .. a .. "=1;moments.cardSize=180;moments.look=dragon;moments.neonText=1;moments.gap=12;moments.perLine=3"))
		m = ns.db.profile.moments
		if not ok then fail(scenario, "an older string is refused: " .. tostring(said)) return end
		if m.row.version ~= 2 or m.row.frame ~= "dragon" or m.row.words ~= true or m.groups[1].size ~= 67 then
			fail(scenario, ("an older string became %s, words %s, size %s"):format(tostring(m.row.frame), tostring(m.row.words), tostring(m.groups[1].size)))
		end
		if m.groups[1].place ~= "over" or #m.groups ~= 2 or m.groups[2].x ~= 250 then fail(scenario, "an older string moved a group") end
		-- 100 there was chosen: on a profile it may be the slider's first start.
		ns.ImportSettings(signed("moments.cardSize=100"))
		if ns.db.profile.moments.groups[1].size ~= 32 then fail(scenario, "a size of 100 sent on purpose came over as " .. tostring(ns.db.profile.moments.groups[1].size)) end
		-- A string that says nothing of the cards: their places stay, their sizes are the usual.
		ns.ImportSettings(signed("moments.row.version=2;moments.health=35"))
		m = ns.db.profile.moments
		if #m.groups ~= 2 or m.groups[2].x ~= 250 or m.groups[1].size then fail(scenario, "a string silent on the cards: " .. ns.ExportSettings()) end
		ns.UndoImport()
		if ns.db.profile.moments.groups[1].size ~= 32 then fail(scenario, "undoing that did not bring the size back") end
		ns = ready(scenario)
		ns.Moments:Refresh()
		if ns.ExportSettings():find("moments.row", 1, true) or ns.ExportSettings():find("moments.groups", 1, true) then
			fail(scenario, "the usual row is in a string: " .. ns.ExportSettings())
		end
	end
end)
