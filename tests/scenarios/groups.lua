-- The fight cards in groups of the player's own (Modules/Combat/Groups.lua): any card
-- anywhere, as big as they like, in any mix; what each change moves and what it leaves; the
-- cure, break free, Mend Pet and the wards cards like the others; which card is on top.
--
-- Every scenario name starts with "groups: ".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local WHO = {
	-- An undead mage: every card of a mage, break free, a cure and, on Classic Era, two wards.
	mage = { class = "MAGE", race = "Scourge" },
	-- An undead priest, whose two cures are two cards, and a hunter's Mend Pet.
	priest = { class = "PRIEST", race = "Scourge" },
	hunter = { class = "HUNTER", race = "Scourge" },
}

local function run(scenario, o, body)
	local who = WHO[o.who or "mage"]
	Mock.reset()
	Mock.setFlavour(o.flavour or "vanilla")
	Mock.class, Mock.playerRace = who.class, who.race
	-- Everything but Lone Wolf, with which a hunter has no pet to mend.
	Mock.knownSpells = setmetatable({}, { __index = function(_, id) return id ~= 155228 end })
	Mock.screenWidth, Mock.screenHeight = o.sw or 1600, o.sh or 900
	Mock.secureActions = true
	local exists = UnitExists
	local saved = {}
	for _, name in ipairs({ "UnitHealth", "UnitHealthMax", "UnitPower", "UnitPowerMax", "UnitIsDead" }) do
		saved[name] = { rawget(_G, name) }
		rawset(_G, name, function() return name ~= "UnitIsDead" and 100 end)
	end
	local ok, err = pcall(function()
		if who.class == "HUNTER" then rawset(_G, "UnitExists", function(unit) return unit == "pet" or exists(unit) end) end
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		local prompt = ns.Prompt:GetButton()
		prompt:SetSize(220, 44)
		Mock.eventSink = ns.addon
		local w = { at = { 800, 60 } }
		prompt.GetCenter = function() return w.at[1], w.at[2] end
		local named = ns.SpellNameFor
		ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.SpellNameFor = named
		local p = ns.db.profile.prompt
		p.breakFree, p.cureFight, p.cureFightEach, p.reactiveWards = true, o.cure ~= false, true, true
		ns.db.profile.beast.fightMend = true
		w.ns, w.G, w.m = ns, ns.Moments.Groups, ns.db.profile.moments
		w.list = {}
		for i, entry in ipairs(ns.caps.moments.list) do
			if i <= (o.n or 5) then
				w.list[i] = entry.row.key
				w.m[entry.row.key] = true
			end
		end
		function w.tick()
			ns.Moments:Refresh()
			for _, name in ipairs({ "BreakFree", "MendPet", "CureFight", "ReactiveWards" }) do ns[name]:Refresh() end
		end
		function w.groups(list)
			w.m.groups = list
			w.tick()
		end
		function w.x(key) return w.G.at[key] and w.G.at[key].x end
		function w.y(key) return w.G.at[key] and w.G.at[key].y end
		function w.size(key) return w.G.at[key] and w.G.at[key].size end
		function w.pull()
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_DISABLED()
			Mock.inCombat = true
			Mock.frameEvent("PLAYER_REGEN_DISABLED")
			-- The state drivers show what they show.
			Mock.runTimers(0)
		end
		function w.release()
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_ENABLED()
			Mock.frameEvent("PLAYER_REGEN_ENABLED")
		end
		w.tick()
		body(ns, w)
		for _, e in ipairs(ns.errors or {}) do fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err)) end
	end)
	Mock.inCombat = false
	rawset(_G, "UnitExists", exists)
	for name, was in pairs(saved) do rawset(_G, name, was[1]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function near(a, b, by) return a ~= nil and b ~= nil and math.abs(a - b) <= (by or 0.11) end

-- The first five cards of `list` in one moved group, and break free and the cure by themselves.
local function spread(w)
	local a, b, c, d, e = unpack(w.list)
	w.groups({ { x = 0, y = 100, size = 50, keys = { a, b, c, d, e } }, { x = -400, y = 0, size = 50, keys = { "@breakfree" } },
		{ x = 400, y = 0, size = 50, keys = { "@cure", "@cure2", "@fireward", "@frostward" } } })
	return a, b, c, d, e
end

do
	local scenario = "groups: a line, lines or a column, any gap, round a middle that stays"
	run(scenario, {}, function(ns, w)
		local a, b, c, d, e = spread(w)
		local cell = ns.MomentCard.Cell(50)
		local function check(what, spots)
			for i, key in ipairs({ a, b, c, d, e }) do
				if not near(w.x(key), spots[i][1]) or not near(w.y(key), spots[i][2]) then
					fail(scenario, ("%s: card %d is at %s, %s, not %s, %s"):format(what, i, w.x(key), w.y(key), spots[i][1], spots[i][2]))
				end
			end
		end
		local step = cell + 8
		check("a line", { { -2 * step, 100 }, { -step, 100 }, { 0, 100 }, { step, 100 }, { 2 * step, 100 } })
		w.G.SetGap(1, 0)
		check("no gap", { { -2 * cell, 100 }, { -cell, 100 }, { 0, 100 }, { cell, 100 }, { 2 * cell, 100 } })
		w.G.SetGap(1, 300)
		if w.m.groups[1].gap ~= 40 then fail(scenario, "a gap of 300 is kept as " .. tostring(w.m.groups[1].gap)) end
		w.m.groups[1].gap = 90
		w.G.SetGap(1, 88)
		if w.m.groups[1].gap ~= 88 then fail(scenario, "a larger gap brought along cannot be made a little smaller") end
		w.m.groups[1].gap = nil
		w.G.SetShape(1, true)
		check("a column", { { 0, 100 + 2 * step }, { 0, 100 + step }, { 0, 100 }, { 0, 100 - step }, { 0, 100 - 2 * step } })
		w.G.SetShape(1, false, 1)
		if w.x(a) ~= 0 or w.x(e) ~= 0 or w.y(e) >= w.y(a) then fail(scenario, "one card a line is no column") end
		w.G.SetShape(1, false, 3)
		-- Three and two: the second line under the words of the first, in its middle.
		if not (near(w.x(a), -step) and near(w.x(d), -step / 2) and w.y(a) == w.y(c) and w.y(d) == w.y(e)) then fail(scenario, "three a line do not stand 3 and 2") end
		local tall = math.max(w.G.at[a].text.tall, w.G.at[b].text.tall, w.G.at[c].text.tall)
		if not near((w.y(a) + w.y(e)) / 2, 100) or not near(w.y(a) - w.y(e), cell + ns.MomentCard.WORD_GAP + tall + 8) then
			fail(scenario, ("the lines are at %s and %s"):format(w.y(a), w.y(e)))
		end
		w.G.SetShape(1, false)
		check("a line again", { { -2 * step, 100 }, { -step, 100 }, { 0, 100 }, { step, 100 }, { 2 * step, 100 } })
		-- One at a usual place that is given another shape goes on from where it stands.
		w.G.SavePlace(1, "left")
		local x = (w.x(a) + w.x(e)) / 2
		if not w.G.placed[1].upright then fail(scenario, "at your left it does not stand") end
		w.G.SetShape(1, false)
		if w.m.groups[1].place or not near((w.x(a) + w.x(e)) / 2, x) or w.y(a) ~= w.y(e) then fail(scenario, "laid down at your left it went elsewhere") end
	end)
end

do
	local scenario = "groups: cards of different sizes stand on their middles, the gap is between their edges, none on another"
	run(scenario, {}, function(ns, w)
		local a, b, c, d, e = spread(w)
		local Cell = ns.MomentCard.Cell
		for _, upright in ipairs({ false, true }) do
			w.G.SetShape(1, upright)
			w.G.ResizeCard(b, 100)
			w.G.ResizeCard(d, 32)
			local along, across = upright and w.y or w.x, upright and w.x or w.y
			local keys = { a, b, c, d, e }
			for i = 1, 4 do
				local one, two = w.G.at[keys[i]], w.G.at[keys[i + 1]]
				local gap = math.abs(along(keys[i]) - along(keys[i + 1])) - (one.cell + two.cell) / 2
				if not near(gap, 8) then fail(scenario, ("%d points between card %d and the next"):format(gap, i)) end
				if across(keys[i]) ~= across(keys[1]) then fail(scenario, "card " .. i .. " is off the middle of the line") end
			end
			if w.G.at[b].cell ~= Cell(100) or w.ns.Moments:Slot(ns.caps.moments.byKey[b].row.slot).button:GetWidth() ~= Cell(100) then
				fail(scenario, "the button is not as big as its card")
			end
			w.G.UsualSize(1)
			if w.size(b) ~= 56 or w.m.groups[1].sizes then fail(scenario, "the usual size leaves a card its own") end
		end
	end)
end

-- Every kind of card there is, alone and in a group.
for _, who in ipairs({ "mage", "priest", "hunter" }) do
	local scenario = "groups: every card can be made bigger or smaller by itself, alone or in its group, and keeps it (" .. who .. ")"
	run(scenario, { who = who, n = 2 }, function(ns, w)
		local want = { mage = { "@breakfree", "@cure", "@fireward", "@frostward" }, priest = { "@breakfree", "@cure", "@cure2" },
			hunter = { "@breakfree", "@mendpet" } }
		local keys = { w.list[1], w.list[2] }
		for _, key in ipairs(want[who]) do keys[#keys + 1] = key end
		for _, key in ipairs(keys) do if not w.G.at[key] then fail(scenario, "SKIPPED -- " .. key .. " is not on") return end end
		local buttons = { ["@breakfree"] = ns.BreakFree:Button(), ["@cure"] = ns.CureFight:Button(), ["@cure2"] = ns.CureFight:Button(2),
			["@mendpet"] = ns.MendPet:Button(), ["@fireward"] = ns.ReactiveWards:Button("fire"), ["@frostward"] = ns.ReactiveWards:Button("frost") }
		w.groups({ { x = 10, y = 50, size = 50, keys = keys } })
		for i, key in ipairs(keys) do
			local x, y = w.x(key), w.y(key)
			local got = w.G.ResizeCard(key, 80)
			if got ~= 80 or w.size(key) ~= 80 then fail(scenario, key .. " in its group is " .. tostring(w.size(key))) end
			if not near(w.x(key), x) or not near(w.y(key), y) then fail(scenario, key .. " moved as it grew") end
			local other = keys[i == 1 and 2 or 1]
			if w.size(other) ~= 50 then fail(scenario, other .. " grew along with " .. key) end
			local button = buttons[key]
			if button and (button:GetWidth() ~= ns.MomentCard.Cell(80) or button.points[1][2] ~= w.G.Frame(1)) then fail(scenario, key .. "'s button did not follow") end
			-- The whole group twice as small, and back: it keeps its share of it.
			w.G.Resize(1, 40)
			if w.size(key) ~= 64 or w.size(other) ~= 40 then fail(scenario, ("a group of 40 has %s at %s"):format(key, tostring(w.size(key)))) end
			for size = 41, 50 do w.G.Resize(1, size) end
			if w.size(key) ~= 80 then fail(scenario, key .. " came back as " .. tostring(w.size(key))) end
			-- Through a pull, a fight's end, a login and another profile and back.
			w.pull()
			w.release()
			w.tick()
			local mine, other2 = w.m.groups, w.G.Copy()
			w.m.groups = { { place = "over", keys = { keys[1] } } }
			ns.addon:RefreshConfig()
			w.m.groups = mine
			ns.addon:RefreshConfig()
			if w.size(key) ~= 80 or not near(w.x(key), x) then fail(scenario, key .. " lost its size on the way") end
			-- Alone: as big as it was, and its own size is the group's.
			local n = w.G.Pull(key, -300, -200)
			if w.size(key) ~= 80 or w.x(key) ~= -300 then fail(scenario, key .. " pulled out is " .. tostring(w.size(key))) end
			w.G.ResizeCard(key, 32)
			if w.size(key) ~= 32 or w.m.groups[n].size ~= 32 or w.x(key) ~= -300 then fail(scenario, key .. " alone is " .. tostring(w.size(key))) end
			-- Back in it keeps the size the hand gave it; one never sized by hand has the group's.
			w.G.Join(key, 1, i)
			if w.size(key) ~= 32 or w.size(other) ~= 50 then fail(scenario, key .. " joined again is " .. tostring(w.size(key))) end
			w.G.ResizeCard(key, 50)
			n = w.G.Pull(key, -300, -200)
			w.G.Resize(1, 60)
			w.G.Join(key, 1, i)
			if w.size(key) ~= 60 then fail(scenario, key .. ", never sized by hand, joined at " .. tostring(w.size(key))) end
			-- One step of undo gives it back.
			w.G.Restore({ groups = other2 })
			if w.size(key) ~= 80 or #w.m.groups ~= 1 then fail(scenario, "undo did not give " .. key .. " its size back") end
			w.G.ResizeCard(key, 50)
			if w.m.groups[1].sizes then fail(scenario, "a size like the group's is kept as its own") end
			w.groups({ { x = 10, y = 50, size = 50, keys = { unpack(keys) } } })
		end
	end)
end

do
	local scenario = "groups: a card pulled out leaves the longer side of its group where it stands"
	run(scenario, {}, function(_, w)
		for at = 1, 5 do
			local keys = { spread(w) }
			local x = {}
			for i, key in ipairs(keys) do x[i] = w.x(key) end
			local n = w.G.Pull(keys[at], 300, -200)
			if n ~= 4 or w.x(keys[at]) ~= 300 or w.y(keys[at]) ~= -200 or w.size(keys[at]) ~= 50 then fail(scenario, "card " .. at .. " is not alone where it was dropped") end
			local low, high = 1, at - 1
			if at < 3 then low, high = at + 1, 5 end
			for i = low, high do if not near(w.x(keys[i]), x[i]) then fail(scenario, ("card %d out, card %d went from %s to %s"):format(at, i, x[i], w.x(keys[i]))) end end
			local other = at < 3 and 1 or 5
			if other ~= at and not near(math.abs(w.x(keys[other]) - x[other]), w.G.at[keys[other]].cell + 8) then fail(scenario, "the shorter side did not close up") end
			-- Dropped back in the same gap it is all as it was.
			w.G.Join(keys[at], 1, at)
			for i, key in ipairs(keys) do if not near(w.x(key), x[i]) then fail(scenario, ("card %d back in, card %d is at %s, not %s"):format(at, i, w.x(key), x[i])) end end
			if #w.m.groups ~= 3 then fail(scenario, "an empty group is left behind") end
		end
		-- The usual row closes round its middle.
		w.groups({ { place = "over", keys = { w.list[1], w.list[2], w.list[3] } } })
		w.G.Pull(w.list[1], 300, -200)
		if not near(w.x(w.list[2]) + w.x(w.list[3]), 0) and w.G.placed[1].n == 2 then fail(scenario, "a row at a usual place is not in its middle any more") end
	end)
end

do
	local scenario = "groups: a card or a whole group joins another where it is dropped, and takes its size and gap"
	run(scenario, {}, function(_, w)
		local a, b, c, d, e = unpack(w.list)
		local function start()
			w.groups({ { x = 0, y = 100, size = 50, gap = 20, keys = { a, b } }, { x = 0, y = -100, size = 80, keys = { c, d }, sizes = { d = 40 } },
				{ x = 500, y = 0, size = 64, keys = { e } }, { x = -500, y = 0, keys = { "@breakfree", "@cure", "@cure2", "@fireward", "@frostward" } } })
		end
		local function said(i) return table.concat(w.m.groups[i].keys, " ") end
		start()
		local x = w.x(a)
		if w.G.Join(2, 1, 2) ~= 1 then fail(scenario, "the group did not join") end
		if said(1) ~= table.concat({ a, c, d, b }, " ") or #w.m.groups ~= 3 then fail(scenario, "it stands " .. said(1)) end
		if w.size(c) ~= 50 or w.size(d) ~= 50 or not near(w.x(c) - w.x(a), w.G.at[a].cell + 20) then fail(scenario, "what joined kept its own size or gap") end
		if not near(w.x(a), x) then fail(scenario, "the card before the gap moved") end
		start()
		x = w.x(b)
		w.G.Join(e, 1, 1)
		if said(1) ~= table.concat({ e, a, b }, " ") or not near(w.x(b), x) then fail(scenario, "joined in front, the others moved: " .. said(1)) end
		-- Beside a card alone: a row left or right, a column over or under.
		start()
		w.G.Join(a, 3, 2, true)
		if w.x(a) ~= w.x(e) or w.y(a) >= w.y(e) or not near(w.y(e), 0) or w.size(a) ~= 64 then fail(scenario, "under a card alone it makes no column") end
		start()
		w.G.Join(a, 3, 1, false)
		if w.y(a) ~= w.y(e) or w.x(a) >= w.x(e) or not near(w.x(e), 500) then fail(scenario, "left of a card alone it makes no row") end
		-- To another place in its own group: the group stays.
		w.groups({ { x = 0, y = 100, size = 50, keys = { a, "gone", b, c } } })
		w.G.Order(a, 3)
		if said(1):sub(1, #("gone " .. b .. " " .. c .. " " .. a)) ~= "gone " .. b .. " " .. c .. " " .. a then fail(scenario, "reordered it is " .. said(1)) end
		w.G.Join(a, 1, 2)
		if w.x(b) >= w.x(a) or w.x(a) >= w.x(c) then fail(scenario, "dropped in another gap of its own group it is " .. said(1)) end
		w.G.Join(b, 1, 3)
		if w.x(a) >= w.x(b) or w.x(b) >= w.x(c) then fail(scenario, "dropped one gap further along it is " .. said(1)) end
		if w.G.Join(1, 1, 1) or w.G.Join("none", 1, 1) or w.G.Join(9, 1, 1) or w.G.Pull("none", 1, 2) then fail(scenario, "what is not there was moved") end
	end)
end

do
	local scenario = "groups: where the player puts a card it stays, on another, on the buff prompt, partly off the screen; wholly off, it is in reach"
	run(scenario, { n = 3 }, function(ns, w)
		local a, b, c = unpack(w.list)
		local spots = { [a] = { 3.4, 100 }, [b] = { 10, 110 }, ["@breakfree"] = { 0, -390 }, ["@cure"] = { 815, 0 }, [c] = { 2000, -100 } }
		local list = {}
		for key, at in pairs(spots) do list[#list + 1] = { x = at[1], y = at[2], size = 60, keys = { key } } end
		table.insert(list, 1, { x = -400, y = 200, size = 60, keys = { "@cure2", "@fireward", "@frostward" } })
		w.groups(list)
		local function look(when)
			for key, at in pairs(spots) do
				if key ~= c and (w.x(key) ~= at[1] or w.y(key) ~= at[2]) then fail(scenario, ("%s: %s is at %s, %s"):format(when, key, w.x(key), w.y(key))) end
				local i = w.G.Of(key)
				if w.m.groups[i].x ~= at[1] then fail(scenario, when .. ": another place is kept for " .. key) end
			end
			-- Another monitor's place: drawn whole on this one, as near as can be, and kept as it was.
			if not near(w.x(c), 800 - w.G.at[c].cell / 2, 20) or w.y(c) ~= -100 then fail(scenario, ("%s: the card off the screen is at %s, %s"):format(when, w.x(c), w.y(c))) end
		end
		look("at login")
		-- Nor does the client push it: a button held whole on the screen leaves its place.
		for key, button in pairs({ ["@breakfree"] = ns.BreakFree:Button(), ["@cure"] = ns.CureFight:Button() }) do
			if button._clamped then fail(scenario, key .. " is kept whole on the screen by the client") end
		end
		w.pull()
		look("in a fight")
		w.release()
		look("after it")
		w.G.Resize(w.G.Of(a), 62)
		w.G.Restore(w.G.Keep())
		w.G.Resize(w.G.Of(a), 60)
		look("after undo")
		-- A wider screen: there after all, with nobody asking.
		Mock.screenWidth = 5000
		Mock.deliver(w.G.watch, "UI_SCALE_CHANGED")
		if w.x(c) ~= 2000 then fail(scenario, "on a wide screen it is not back where it was put: " .. tostring(w.x(c))) end
	end)
	run(scenario, {}, function(_, w)
		-- A place Manners picks keeps clear of the prompt and of what the player put there.
		local a, b = unpack(w.list)
		w.groups({ { place = "under", keys = { a } }, { x = 0, y = -200, size = 60, keys = { b } }, { place = "under", keys = { "@breakfree", "@cure" } },
			{ x = 600, y = 300, keys = { "@cure2", "@fireward", "@frostward", w.list[3], w.list[4], w.list[5] } } })
		for i, p in pairs(w.G.placed) do
			for j, q in pairs(w.G.placed) do
				if i < j and p.box[1] < q.box[2] and p.box[2] > q.box[1] and p.box[3] < q.box[4] and p.box[4] > q.box[3] then
					fail(scenario, ("group %d is on group %d"):format(i, j))
				end
			end
		end
		if w.y(b) ~= -200 then fail(scenario, "the player's own was pushed aside") end
	end)
end

do
	local scenario = "groups: a group grows as far as the screen allows, and never past 112 or under 32"
	run(scenario, {}, function(ns, w)
		local a = spread(w)
		local got, limited = w.G.Resize(1, 500)
		if got ~= 112 or limited then fail(scenario, "with room it stopped at " .. tostring(got)) end
		if w.G.Resize(1, 3) ~= 32 then fail(scenario, "it went under 32") end
		w.G.Move(1, 550, 100)
		got, limited = w.G.Resize(1, 112)
		local box = w.G.placed[1].box
		if not limited or box[2] > 800 or got < 60 then fail(scenario, ("near the edge it is %s, its right at %s"):format(tostring(got), box[2])) end
		if not near(w.G.placed[1].x, 550) then fail(scenario, "its middle moved") end
		local size = w.size(a)
		w.G.Resize(1, size + 1)
		if w.size(a) ~= size then fail(scenario, "it grew past what fits") end
		-- One that is past the right edge already still grows on the others.
		w.G.Move(1, 700, 100)
		if w.G.Resize(1, size + 10) ~= size + 10 then fail(scenario, "partly off the screen it cannot grow") end
		-- Every card by one share, all of them no further than where the first is at its limit.
		spread(w)
		w.G.ResizeCard(a, 111)
		w.G.Step(2)
		if w.size(a) ~= 112 or w.size(w.list[2]) ~= 50 or w.size("@breakfree") ~= 50 then fail(scenario, "a step made them " .. w.size(a) .. ", " .. w.size(w.list[2])) end
		w.G.Step(-2)
		if w.size(w.list[2]) ~= 48 or w.size(a) ~= 108 then fail(scenario, "a step back made them " .. w.size(a) .. ", " .. w.size(w.list[2])) end
		-- A run of them wears no card's share off.
		for _ = 1, 8 do w.G.Step(-1) end
		for _ = 1, 8 do w.G.Step(1) end
		local kept = w.G.Copy()
		w.groups({ { x = 0, y = 0, size = 50, keys = { w.list[2], w.list[3] } }, { x = 0, y = 200, size = 44, keys = { a } } })
		for _ = 1, 8 do w.G.Step(-1) end
		if w.size(a) ~= 37 then fail(scenario, "eight steps down from 50 and 44 the smaller is " .. w.size(a)) end
		w.groups(kept)
		if w.size(w.list[2]) ~= 48 or w.size(a) ~= 108 then fail(scenario, "down and up again they are " .. w.size(a) .. ", " .. w.size(w.list[2])) end
	end)
end

do
	local scenario = "groups: a card just switched on joins the end of the first group, where nothing else moves"
	run(scenario, { n = 7 }, function(ns, w)
		local keys = w.list
		for i = 4, 7 do w.m[keys[i]] = false end
		w.groups({ { x = 100, y = 100, keys = { keys[1], "gone", keys[2], keys[3] } }, { x = -500, y = 0, keys = { "@breakfree", "@cure", "@fireward" } } })
		local x1, x3, size = w.x(keys[1]), w.x(keys[3]), w.size(keys[1])
		for i = 4, 7 do
			w.m[keys[i]] = true
			ns.Moments:Refresh()
			if w.G.at[keys[i]].group ~= 1 then fail(scenario, "card " .. i .. " joined another group") end
			if not near(w.x(keys[1]), x1) or not near(w.x(keys[3]), x3) or w.size(keys[1]) ~= size or w.size(keys[i]) ~= size then
				fail(scenario, ("card %d in: the first went from %s to %s, icons of %s"):format(i, x1, w.x(keys[1]), w.size(keys[1])))
			end
			if w.y(keys[i]) ~= w.y(keys[1]) or w.x(keys[i]) <= w.x(keys[i - 1]) then fail(scenario, "card " .. i .. " is not at the end of the line") end
		end
		if w.m.groups[1].keys[2] ~= "gone" then fail(scenario, "a key not known now lost its position") end
		-- Switched off and on again on the page: its own place, and the others where they are.
		local function switch(i, value)
			local row = ns.caps.moments.byKey[keys[i]].row
			H.findOption(ns.optionsTable, "moment" .. row.key:sub(1, 1):upper() .. row.key:sub(2)).set(nil, value)
		end
		for _, i in ipairs({ 7, 1, 4 }) do
			local still = i == 1 and keys[7] or keys[1]
			local x, own = w.x(still), w.x(keys[i])
			switch(i, false)
			if w.G.at[keys[i]] or not near(w.x(still), x) then fail(scenario, ("card %d off, another went from %s to %s"):format(i, x, w.x(still))) end
			switch(i, true)
			if not near(w.x(still), x) or not near(w.x(keys[i]), own) then fail(scenario, ("card %d on again is at %s, not %s"):format(i, w.x(keys[i]), own)) end
		end
		-- The second ward stands by the first, and the second cure by the first, wherever that is.
		if w.G.at["@frostward"].group ~= 2 or w.x("@frostward") - w.x("@fireward") ~= w.G.at["@fireward"].cell + 8 then
			fail(scenario, "Frost Ward is not beside Fire Ward")
		end
	end)
	run(scenario, { who = "priest", n = 1 }, function(ns, w)
		w.groups({ { place = "under", keys = { w.list[1] } }, { x = 300, y = 0, size = 60, keys = { "@cure", "@breakfree" } } })
		if w.G.at["@cure2"].group ~= 2 or w.m.groups[2].keys[2] ~= "@cure2" or not near(w.x("@cure2") - w.x("@cure"), w.G.at["@cure"].cell + 8) then
			fail(scenario, "the second cure is not beside the first")
		end
		-- Switched off and on again it has its place back, and the others close up meanwhile.
		ns.db.profile.prompt.cureFightEach = false
		ns.CureFight:Refresh()
		if w.G.at["@cure2"] or w.G.placed[2].n ~= 2 then fail(scenario, "a place is kept for a cure switched off") end
		ns.db.profile.prompt.cureFightEach = true
		ns.CureFight:Refresh()
		if w.m.groups[2].keys[2] ~= "@cure2" or not w.G.at["@cure2"] then fail(scenario, "it did not come back to its place") end
	end)
end

do
	local scenario = "groups: where two overlap the more urgent is on top and break free over all, dark or lit, and no click casts what is not shown"
	run(scenario, { who = "priest", n = 6 }, function(ns, w)
		local list = {}
		for i, key in ipairs({ w.list[1], w.list[2], w.list[3], w.list[4], w.list[5], w.list[6], "@breakfree", "@cure", "@cure2" }) do
			list[i] = { x = i, y = 0, keys = { key } }
		end
		w.groups(list)
		local frames, order = {}, {}
		for _, key in ipairs(w.list) do
			local slot = ns.Moments:Slot(ns.caps.moments.byKey[key].row.slot)
			frames[#frames + 1] = { key = key, button = slot.button, cover = slot.cover, rank = ns.Moments.Priority(slot), top = slot.cover:GetFrameLevel(),
				all = { slot.face, slot.inner, slot.mark } }
		end
		frames[#frames + 1] = { key = "@breakfree", button = ns.BreakFree:Button(), rank = -1 }
		for index = 1, 2 do frames[#frames + 1] = { key = "cure", button = ns.CureFight:Button(index), rank = 3.5, cover = ns.CureFight:Cover(index) } end
		table.sort(frames, function(p, q) return p.button:GetFrameLevel() < q.button:GetFrameLevel() end)
		for i, f in ipairs(frames) do
			local below = frames[i - 1]
			if below and f.rank > below.rank then fail(scenario, f.key .. " is over the more urgent " .. below.key) end
			local top = below and below.cover and below.cover:GetFrameLevel()
			if top and f.button:GetFrameLevel() <= top then fail(scenario, below.key .. "'s cover is over " .. f.key) end
			for _, one in ipairs(f.all or {}) do
				if one:GetFrameLevel() <= f.button:GetFrameLevel() or one:GetFrameLevel() >= f.cover:GetFrameLevel() then fail(scenario, f.key .. " has a frame out of its band") end
			end
		end
		if frames[#frames].key ~= "@breakfree" then fail(scenario, frames[#frames].key .. " is over break free") end
		-- In a fight, all of them in one place: whatever has the click there, a dark card's
		-- cover takes it and nothing is cast; feared, break free has it.
		w.pull()
		local function hit()
			local best, level
			local function look(f)
				if f._mouse == true and f:IsVisible() and (not level or f:GetFrameLevel() >= level) then best, level = f, f:GetFrameLevel() end
			end
			for _, f in ipairs(frames) do
				look(f.button)
				for _, kid in ipairs(f.button._kids or {}) do if kid._frameType ~= "Texture" and kid._frameType ~= "FontString" then look(kid) end end
			end
			return best
		end
		local dark = hit()
		if not dark then fail(scenario, "SKIPPED -- nothing takes the click there") return end
		for _, f in ipairs(frames) do if dark == f.button then fail(scenario, "with nothing needed a click casts " .. f.key) end end
		Mock.lossOfControl = { { locType = "FEAR", spellID = 5782 } }
		Mock.frameEvent("PLAYER_CONTROL_LOST")
		Mock.frameEvent("LOSS_OF_CONTROL_ADDED", "player", 1)
		if ns.BreakFree:Look().alpha ~= 1 then fail(scenario, "SKIPPED -- break free is not lit") return end
		if hit() ~= ns.BreakFree:Button() then fail(scenario, "feared, the click on break free is another card's") end
		Mock.lossOfControl = {}
		w.release()
	end)
end

do
	local scenario = "groups: One row, Tidy up and Same size are one step of undo each, and absent where they would change nothing"
	run(scenario, {}, function(ns, w)
		local a, b, c, d, e = unpack(w.list)
		local Mover = ns.Mover
		-- Two in a column that are lined up and a card apart, one far off, one bigger.
		w.groups({ { x = 300, y = 200, size = 50, keys = { a } }, { x = 304, y = 90, size = 50, keys = { b, "gone" } }, { x = -500, y = 100, size = 50, gap = 30, keys = { c, d } },
			{ x = 0, y = -100, size = 80, keys = { e } }, { x = 500, y = -200, size = 50, keys = { "@breakfree", "@cure", "@cure2", "@fireward", "@frostward" } } })
		ns.PromptMove.Begin()
		local function said()
			local out = {}
			for i, g in ipairs(w.m.groups) do out[i] = table.concat({ tostring(g.place), tostring(g.x), tostring(g.y), tostring(g.size), tostring(g.gap), table.concat(g.keys, " ") }, ":") end
			return table.concat(out, "|")
		end
		local before = said()
		if w.G.IsOneRow() or not w.G.CanTidy() then fail(scenario, "One row or Tidy up is not offered") end
		if not w.G.Tidy() then fail(scenario, "Tidy up did nothing") end
		if #w.m.groups ~= 4 or w.G.at[a].group ~= w.G.at[b].group or w.x(a) ~= w.x(b) or not near(w.y(a) - w.y(b), w.G.at[a].cell + 8) then
			fail(scenario, "the two lined up are no group: " .. said())
		end
		if not near((w.y(a) + w.y(b)) / 2, 145) or not near(w.x(a), 302) then fail(scenario, ("their middle went to %s, %s"):format(w.x(a), (w.y(a) + w.y(b)) / 2)) end
		if w.size(e) ~= 80 or w.size(a) ~= 50 or w.x(e) ~= 0 or not near(w.x(d) - w.x(c), w.G.at[c].cell + 8) or not near(w.x(c) + w.x(d), -1000) then fail(scenario, "a size, a gap or a middle is not tidy: " .. said()) end
		if w.G.CanTidy() or w.G.Tidy() then fail(scenario, "Tidy up is offered again") end
		Mover.Undo()
		if said() ~= before then fail(scenario, "one undo after Tidy up: " .. said()) end
		w.G.SameSize(64)
		for _, key in ipairs({ a, b, c, d, e, "@breakfree", "@cure" }) do if w.size(key) ~= 64 then fail(scenario, key .. " is " .. w.size(key)) end end
		if w.G.SameSize(64) then fail(scenario, "the same size again is another step") end
		Mover.Undo()
		if said() ~= before or Mover.CanUndo() then fail(scenario, "one undo after Same size: " .. said()) end
		w.G.OneRow()
		local g = w.m.groups[1]
		if #w.m.groups ~= 1 or g.place ~= "under" or g.size or g.gap or table.concat(g.keys, " ", 1, 6) ~= table.concat({ c, d, e, a, b, "gone" }, " ") then
			fail(scenario, "One row made " .. said())
		end
		if not w.G.IsOneRow() or w.G.OneRow() then fail(scenario, "One row is offered for one row") end
		Mover.Undo()
		if said() ~= before or Mover.CanUndo() then fail(scenario, "one undo after One row: " .. said()) end
		ns.PromptMove.Finish()
		w.groups({ { x = 0, y = 0, size = 50, gap = 30, keys = { a, b, c, d, e, "@breakfree", "@cure", "@cure2", "@fireward", "@frostward" }, perLine = 5 } })
		if not w.G.CanTidy() or not w.G.Tidy() or w.m.groups[1].gap or w.m.groups[1].perLine ~= 5 then fail(scenario, "one group with a wide gap is not made tidy, or loses its shape") end
		w.groups({ { place = "under", keys = {} } })
		if w.G.CanTidy() or not w.G.IsOneRow() or w.G.Moved() then fail(scenario, "a new player's row is not tidy") end
	end)
end

do
	local scenario = "groups: nothing of the cards is written in a fight, whoever asks"
	run(scenario, {}, function(_, w)
		local a = spread(w)
		w.pull()
		if #Mock.protectedCalls ~= 0 then fail(scenario, "SKIPPED -- refused calls before: " .. table.concat(Mock.protectedCalls, ", ")) end
		local G, copy = w.G, w.G.Copy()
		for name, ask in pairs({ Move = function() return G.Move(1, 5, 5) end, SavePlace = function() return G.SavePlace(1, "over") end,
			Resize = function() return G.Resize(1, 90) end, ResizeCard = function() return G.ResizeCard(a, 90) end, Step = function() return G.Step(2) end,
			SetGap = function() return G.SetGap(1, 3) end, SetShape = function() return G.SetShape(1, true) end, Pull = function() return G.Pull(a, 1, 1) end,
			Join = function() return G.Join(a, 2, 1) end, Order = function() return G.Order(a, 3) end, OneRow = G.OneRow, Tidy = G.Tidy, Reset = G.Reset,
			SameSize = function() return G.SameSize(33) end, Restore = function() return G.Restore({ groups = {} }) end, Reorder = function() return G.Reorder({ a }) end,
			UsualSize = function() return G.UsualSize(1) end, ResetLook = G.ResetLook }) do
			if ask() then fail(scenario, name .. " changed the cards in a fight") end
		end
		w.ns.Moments.Place()
		if #Mock.protectedCalls ~= 0 then fail(scenario, "a protected call: " .. table.concat(Mock.protectedCalls, ", ")) end
		if w.m.groups[1].x ~= copy[1].x or w.size(a) ~= 50 then fail(scenario, "a setting changed") end
		w.release()
	end)
end

for _, flavour in ipairs({ "camelot", "vanilla", "tbc", "mists", "mainline" }) do
	local scenario = "groups: one card to sixteen, on small screens and large, all of it in one row on no other (" .. flavour .. ")"
	for _, screen in ipairs({ { 1365, 768 }, { 2133, 1200 }, { 1024, 768 } }) do
		run(scenario, { flavour = flavour, who = flavour == "mainline" and "hunter" or "priest", n = 16, sw = screen[1], sh = screen[2] }, function(ns, w)
			w.at = { screen[1] / 2, 322 }
			for _, n in ipairs({ 1, 2, 7, 16 }) do
				for i, key in ipairs(w.list) do w.m[key] = i <= n end
				w.groups({ { place = "under", keys = {} } })
				local p = w.G.placed[1]
				if not p or p.n < math.min(n, #w.list) then fail(scenario, "SKIPPED -- no row of " .. n) return end
				if p.box[1] < -screen[1] / 2 or p.box[2] > screen[1] / 2 or p.box[3] < -screen[2] / 2 or p.box[4] > screen[2] / 2 then fail(scenario, n .. " cards leave the screen") end
				for a, one in pairs(w.G.at) do
					for b, two in pairs(w.G.at) do
						if a < b and math.abs(one.x - two.x) < (one.cell + two.cell) / 2 - 0.1 and math.abs(one.y - two.y) < (one.cell + two.cell) / 2 - 0.1 then
							fail(scenario, a .. " is on " .. b)
							return
						end
					end
				end
			end
		end)
	end
end

do
	local scenario = "groups: a cure new to a moved row, with no action card made ready, neither sizes nor shifts it"
	run(scenario, { n = 8, cure = false }, function(ns, w)
		local p = ns.db.profile.prompt
		p.breakFree, p.reactiveWards = false, false
		local function row() return { { x = 0, y = 100, keys = { unpack(w.list) } } } end
		w.groups(row())
		local x, y = w.x(w.list[1]), w.y(w.list[1])
		if w.size(w.list[1]) ~= 48 or #w.G.placed[1].keys ~= 8 then fail(scenario, "SKIPPED -- the row has icons of " .. tostring(w.size(w.list[1]))) return end
		local function same(what)
			if not w.G.at["@cure"] or w.G.at["@cure"].group ~= 1 then fail(scenario, what .. ": the cure is not in the row") end
			for _, key in ipairs({ w.list[1], "@cure" }) do
				if w.size(key) ~= 48 then fail(scenario, ("%s: %s has icons of %s, not 48"):format(what, key, tostring(w.size(key)))) end
			end
			if not near(w.x(w.list[1]), x) or not near(w.y(w.list[1]), y) then
				fail(scenario, ("%s: the first card went from %s, %s to %s, %s"):format(what, x, y, tostring(w.x(w.list[1])), tostring(w.y(w.list[1]))))
			end
		end
		-- A login: the cure asks for its place before the actions are gone through.
		local m = {}
		for k, v in pairs(w.m) do m[k] = v end
		m.groups = row()
		ns.db.profile.moments, w.m = m, m
		p.cureFight = true
		ns.CureFight:Refresh()
		if not ns.Moments:Wanted() then fail(scenario, "the scan does not look at the cards after it") end
		ns.Moments:Refresh()
		same("at a login")
		-- Fight cards on, off: the cure goes on, and the cards come back round it.
		p.cureFight = false
		ns.CureFight:Refresh()
		w.groups(row())
		m.cardsOff = true
		w.tick()
		p.cureFight = true
		w.tick()
		m.cardsOff = false
		w.tick()
		same("with Fight cards on off")
	end)
end
