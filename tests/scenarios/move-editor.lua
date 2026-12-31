-- The hand in the move screen (Prompt/Move.lua, MoveArt.lua, MoveBar.lua and Modules/Combat/
-- Placement.lua): the white outline is what will move. A group by any of its cards, one card
-- by its tag, corners, sides, joining, the bar, snap, undo, the keys and overlaps.
--
-- Every scenario name starts with "move-editor: ".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive
local Hand = dofile(dir .. "/tests/hand.lua")

local WHO = {
	mage = { class = "MAGE", race = "Scourge" },
	priest = { class = "PRIEST", race = "Scourge" },
	hunter = { class = "HUNTER", race = "Scourge" },
}

-- An undead mage (or `o.who`) with `o.n` cards, break free and the cure off unless `o.others`,
-- the groups of `o.groups(keys)`, and the move screen up.
local function run(name, o, body)
	local scenario = "move-editor: " .. name
	local who = WHO[o.who or "mage"]
	Mock.reset()
	Mock.setFlavour(o.flavour or "vanilla")
	Mock.class, Mock.playerRace = who.class, who.race
	Mock.knownSpells = setmetatable({}, { __index = function(_, id) return id ~= 155228 end })
	Mock.screenWidth, Mock.screenHeight = o.sw or 1600, o.sh or 900
	local exists, scale, saved = UnitExists, UIParent:GetScale(), {}
	for _, each in ipairs({ "UnitHealth", "UnitHealthMax", "UnitPower", "UnitPowerMax", "UnitIsDead" }) do
		saved[each] = { rawget(_G, each) }
		rawset(_G, each, function() return each ~= "UnitIsDead" and 100 end)
	end
	if o.scale then UIParent:SetScale(o.scale) end
	local w
	local ok, err = pcall(function()
		if who.class == "HUNTER" then rawset(_G, "UnitExists", function(unit) return unit == "pet" or exists(unit) end) end
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		local prompt, p = ns.Prompt:GetButton(), ns.db.profile.prompt
		prompt:SetSize(220, 44)
		-- The prompt out of the way, low in a corner, until it is moved.
		p.point, p.relPoint, p.x, p.y = "CENTER", "CENTER", -600, -400
		prompt.GetCenter = function()
			local s = p.scale or 1
			return ((o.sw or 1600) / 2 + p.x) / s, ((o.sh or 900) / 2 + p.y) / s
		end
		local named = ns.SpellNameFor
		ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.SpellNameFor = named
		p.breakFree, p.cureFight, p.cureFightEach, p.reactiveWards = o.others == true, o.others == true, o.others == true, o.others == true
		ns.db.profile.beast.fightMend = o.others == true
		local m, keys = ns.db.profile.moments, {}
		for i, entry in ipairs(ns.caps.moments.list) do
			m[entry.row.key] = i <= (o.n or 5)
			if i <= (o.n or 5) then keys[i] = entry.row.key end
		end
		local function tick()
			ns.Moments:Refresh()
			for _, each in ipairs({ "BreakFree", "MendPet", "CureFight", "ReactiveWards" }) do ns[each]:Refresh() end
		end
		tick()
		if o.groups then m.groups = o.groups(keys) end
		if o.snap ~= nil then m.moveSnap = o.snap end
		tick()
		ns.PromptMove.Begin()
		w = Hand(ns)
		w.ns, w.G, w.m, w.k, w.M, w.p = ns, ns.Moments.Groups, m, keys, ns.Mover, p
		w.retick = tick
		body(w, function(text) fail(scenario, text) end)
		for _, e in ipairs(ns.errors or {}) do fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err)) end
	end)
	if w then w.done() end
	Mock.inCombat = false
	UIParent:SetScale(scale)
	rawset(_G, "UnitExists", exists)
	for each, was in pairs(saved) do rawset(_G, each, was[1]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function near(a, b, by) return a ~= nil and b ~= nil and math.abs(a - b) <= (by or 0.11) end

-- A line of three at 0, 100 and a line of two at -400, 0.
local function lines(k)
	return { { x = 0, y = 100, size = 50, keys = { k[1], k[2], k[3] } }, { x = -400, y = 0, size = 40, gap = 20, keys = { k[4], k[5] } } }
end
local function alone(k)
	return { { x = 0, y = 100, size = 50, keys = { k[1], k[2], k[3] } }, { x = -400, y = 0, size = 40, keys = { k[4] } }, { x = 300, y = -200, size = 64, keys = { k[5] } } }
end

-- Every card's place, to compare.
local function places(w)
	local out = {}
	for key, at in pairs(w.G.at) do out[key] = { at.x, at.y, at.size } end
	return out
end
local function same(a, b)
	for key, at in pairs(a) do
		if not b[key] or not (near(at[1], b[key][1]) and near(at[2], b[key][2]) and at[3] == b[key][3]) then return false, key end
	end
	return true
end

run("a card dragged moves its whole group and nothing else", { groups = lines, snap = false }, function(w, bad)
	local before = places(w)
	local x, y = w.card(w.k[2])
	-- Pointed at, the outline is round the group; it is what moves.
	w.to(x, y)
	if #w.M.Drawn().outlines ~= 1 or w.M.Pointed().id ~= "g:" .. w.k[1] then bad("the outline is not round the group") end
	w.hold(x + 5, y, x + 205, y - 40)
	if w.M.Drawn().holes ~= 3 then bad("while it is held " .. w.M.Drawn().holes .. " empty places stand where it was") end
	local f = w.G.Frame(1)
	if not near(f.points[1][4], 200) then bad("the group does not follow the hand: " .. tostring(f.points[1][4])) end
	if w.G.at[w.k[1]].x ~= before[w.k[1]][1] then bad("it is written before it is let go") end
	w.up()
	for i = 1, 5 do
		local at, was = w.G.at[w.k[i]], before[w.k[i]]
		local dx, dy = i <= 3 and 200 or 0, i <= 3 and -40 or 0
		if not (near(at.x, was[1] + dx) and near(at.y, was[2] + dy)) then bad(("card %d went to %s, %s"):format(i, at.x, at.y)) end
	end
	if w.M.Drawn().holes ~= 0 then bad("the empty places stay after the drop") end
	-- The space between two cards is the group too.
	local cell = w.ns.MomentCard.Cell(50)
	local gx = w.G.at[w.k[1]].x + cell / 2 + 4
	w.drag(gx, w.G.at[w.k[1]].y, gx - 30, w.G.at[w.k[1]].y)
	if not near(w.G.at[w.k[1]].x, before[w.k[1]][1] + 170) then bad("the space between two cards does not drag the group") end
end)

run("a press moves nothing, and a drag starts after four points", { groups = lines }, function(w, bad)
	local before = places(w)
	local x, y = w.card(w.k[1])
	w.click(x, y)
	if not same(before, places(w)) or w.M.CanUndo() then bad("a click moved something") end
	w.drag(x, y, x + 3, y + 3)
	if not same(before, places(w)) or w.M.CanUndo() then bad("three points are a drag") end
	w.drag(x, y, x + 60, y)
	if not w.M.CanUndo() or near(w.card(w.k[1]), x) then bad("sixty points are none") end
end)

run("the tag takes one card out of its group, and the longer side stands still", { groups = lines }, function(w, bad)
	local a, b, c = w.k[1], w.k[2], w.k[3]
	w.to(w.card(b))
	if not w.M.Drawn().tag or w.M.Drawn().tag.text:GetText() ~= "Only this" then bad("no tag on the card under the pointer") end
	local slot = w.G.Slot(b)
	if slot.word:IsShown() then bad("the tag stands on the card's word") end
	-- On the tag the outline is that card's, the rest of its group faint.
	local tx, ty = w.tag(b)
	w.to(tx, ty)
	local drawn = w.M.Drawn()
	if #drawn.outlines ~= 1 or w.M.Pointed().id ~= "c:" .. b or not drawn.tag.on then bad("on the tag the outline does not jump to the one card") end
	if w.G.Slot(a).face:GetAlpha() ~= 0.35 or slot.face:GetAlpha() ~= 1 then bad("the rest of the group does not fade") end
	-- Held it is by itself, its place open.
	local ax, cx = w.card(a), w.card(c)
	w.hold(tx, ty, tx + 40, ty - 200)
	if w.M.Drawn().holes ~= 1 then bad("its place does not stay open") end
	if not near(w.G.at[a].x, ax) or not near(w.G.at[c].x, cx) then bad("the others move before it is let go") end
	if slot.word:IsShown() then bad("a held card wears its word") end
	w.up()
	if #w.m.groups ~= 3 or w.G.Of(b) == w.G.Of(a) then bad("it is still in its group") end
	if w.G.at[b].size ~= 50 then bad("out of its group it is not as big as it was") end
	-- One on each side of it: the first stays, the last closes up.
	if not near(w.G.at[a].x, ax) then bad("the longer side moved") end
	if near(w.G.at[c].x, cx) then bad("the shorter side did not close up") end
	if w.M.Chosen().id ~= "g:" .. b then bad("the card let go of is not chosen") end
	w.M.Undo()
	if w.G.Of(b) ~= w.G.Of(a) or not near(w.G.at[a].x, ax) then bad("Undo does not put it back") end
end)

run("Shift takes the card under the pointer as its tag does", { groups = lines }, function(w, bad)
	local b = w.k[2]
	local x, y = w.card(b)
	Mock.modifiers.shift = true
	w.to(x, y)
	if w.M.Pointed().id ~= "c:" .. b then bad("with Shift the outline is not the one card's") end
	w.drag(x, y, x, y - 200)
	if w.G.Of(b) == w.G.Of(w.k[1]) or not near(w.G.at[b].y, y - 200) then bad("Shift and drag did not take it out") end
end)

run("a click chooses, a click on nothing lets go, and a second click has the piece beneath", { groups = function(k)
	return { { x = 0, y = 100, size = 50, keys = { k[1], k[2] } }, { x = 400, y = 0, size = 50, keys = { k[3] } }, { x = 410, y = 0, size = 50, keys = { k[4] } } }
end, n = 4 }, function(w, bad)
	local a, b = w.k[1], w.k[2]
	if w.M.Chosen() then bad("something is chosen as it opens") end
	w.click(w.card(a))
	if (w.M.Chosen() or {}).id ~= "g:" .. a then bad("a click on a card does not choose its group") end
	w.click(w.tag(b))
	if (w.M.Chosen() or {}).id ~= "c:" .. b then bad("a click on the tag does not choose the one card") end
	-- Dragged now, only it moves.
	local x, y = w.card(b)
	w.drag(x, y, x, y - 100)
	if w.G.Of(a) == w.G.Of(b) then bad("the chosen card took its group along") end
	w.M.Undo()
	w.click(w.tag(b))
	w.click(w.card(a))
	if (w.M.Chosen() or {}).id ~= "g:" .. a then bad("another card of the group does not choose the group again") end
	w.click(0, -300)
	if w.M.Chosen() then bad("a click on nothing leaves it chosen") end
	w.click(405, 0)
	local first = (w.M.Chosen() or {}).id
	w.click(405, 0)
	local second = (w.M.Chosen() or {}).id
	if not first or not second or first == second then bad("a second click has not the piece beneath: " .. tostring(first) .. ", " .. tostring(second)) end
	-- The chosen one is the one that is dragged, though the other is over it.
	local key = second:match(":(.*)$")
	w.drag(405, 0, 405, 150)
	if not near(w.G.at[key].y, 150) then bad("the drag took the one on top, not the chosen one") end
end)

run("the outline goes a moment after the pointer left, and shows as the screen opens", { groups = lines }, function(w, bad)
	if #w.M.Drawn().outlines ~= 0 then w.tick() end
	-- Until the pointer comes onto something, the biggest group.
	w.to(500, -300)
	if (w.M.Pointed() or {}).id ~= "g:" .. w.k[1] then bad("nothing is outlined as it opens") end
	w.to(w.card(w.k[4]))
	if w.M.Pointed().id ~= "g:" .. w.k[4] then bad("the outline does not follow the pointer") end
	w.to(500, -300, 0.05)
	if not w.M.Pointed() then bad("it goes at once") end
	w.tick(0.05)
	w.tick(0.25)
	if w.M.Pointed() then bad("it stays with the pointer gone") end
end)

run("a held card joins the group the hand is in, where the gap opens", { groups = lines }, function(w, bad)
	local a, b, d = w.k[1], w.k[2], w.k[4]
	local tx, ty = w.tag(d)
	local x, y = w.card(b)
	local before = w.G.at[b].x
	w.down(tx, ty)
	w.to(x + 10, y, 0.05)
	if w.M.Drawn().landings ~= 0 then bad("the gap opens before a tenth of a second") end
	w.tick(0.15)
	w.tick(0.15)
	if w.M.Drawn().landings ~= 1 then bad("no place is shown where it would land") end
	local button = w.G.Button(w.k[3])
	local at = button.points[1]
	if near(w.G.placed[1].x + at[4], w.G.at[w.k[3]].x) then bad("the cards make no room") end
	-- Away again: closed.
	w.to(x, y - 300)
	w.tick()
	w.tick()
	if w.M.Drawn().landings ~= 0 or not near(w.G.placed[1].x + button.points[1][4], w.G.at[w.k[3]].x) then bad("the gap stays open") end
	w.to(x + 10, y)
	w.tick()
	w.up()
	local g = w.m.groups[w.G.Of(a)]
	if table.concat(g.keys, " ") ~= table.concat({ a, b, d, w.k[3] }, " ") then bad("it landed as " .. table.concat(g.keys, " ")) end
	if w.G.at[d].size ~= 50 then bad("it did not take the group's size: " .. w.G.at[d].size) end
	if not near(w.G.at[b].x, before) then bad("the longer side moved") end
	w.M.Undo()
	if w.G.at[d].size ~= 40 or w.G.Of(d) == w.G.Of(a) then bad("one Undo does not take it out again, with its own size") end
end)

run("a held piece near a group's end joins it there, and Alt or Snap off leaves it alone", { groups = alone }, function(w, bad)
	local a, c, e = w.k[1], w.k[3], w.k[5]
	local cell = w.ns.MomentCard.Cell(50)
	-- The next place at the right end of the line, its piece 20 off, the hand outside the outline.
	local x, y = w.G.at[c].x + cell + 8 + 20, w.G.at[c].y - 18
	local ex, ey = w.card(e)
	local function carry()
		w.hold(ex + 25, ey - 25, x + 25, y - 25)
		local open = w.M.Drawn().landings
		w.up()
		local joined = w.G.Of(e) == w.G.Of(a)
		w.M.Undo()
		return joined, open
	end
	local joined, open = carry()
	if not joined or open ~= 1 then bad("20 from the end of the line it did not join") end
	Mock.modifiers.alt = true
	if carry() then bad("with Alt held it joined") end
	Mock.modifiers.alt = nil
	w.m.moveSnap = false
	if carry() then bad("with Snap off it joined from outside") end
	-- With the hand inside it joins all the same, but not with Alt.
	local function inside()
		w.hold(ex, ey, w.G.at[a].x, w.G.at[a].y)
		w.up()
		local in_ = w.G.Of(e) == w.G.Of(a)
		w.M.Undo()
		return in_
	end
	if not inside() then bad("with Snap off a hand inside the group did not join it") end
	Mock.modifiers.alt = true
	if inside() then bad("with Alt a hand inside the group joined it") end
end)

run("beside a card alone it makes a row, over or under it a column, and a group goes in whole", { groups = alone }, function(w, bad)
	local d, e = w.k[4], w.k[5]
	local dx, dy = w.card(d)
	for _, case in ipairs({ { 14, 2, false, { d, e } }, { -14, 2, false, { e, d } }, { 2, 14, true, { e, d } }, { 2, -14, true, { d, e } } }) do
		local ex, ey = w.card(e)
		w.drag(ex, ey, dx + case[1], dy + case[2])
		local g = w.m.groups[w.G.Of(d)]
		local p = w.G.placed[w.G.Of(d)]
		if table.concat(g.keys, " ") ~= table.concat(case[4], " ") or p.upright ~= case[3] then
			bad(("dropped %d, %d of it: %s, %s"):format(case[1], case[2], table.concat(g.keys, " "), p.upright and "a column" or "a row"))
		end
		if not near(w.G.at[d].x, dx) or not near(w.G.at[d].y, dy) then bad("the card it joined moved") end
		w.M.Undo()
	end
	-- The line of three into the lone card, whole and in its order.
	local x, y = w.card(w.k[2])
	w.drag(x, y, dx + 14, dy + 2)
	local g = w.m.groups[w.G.Of(d)]
	if table.concat(g.keys, " ") ~= table.concat({ d, w.k[1], w.k[2], w.k[3] }, " ") then bad("the group went in as " .. table.concat(g.keys, " ")) end
	if w.G.at[w.k[1]].size ~= 40 then bad("the group did not take the size of the one it joined") end
end)

run("a card dropped in another gap of its own group changes the order, in its own nothing", { groups = lines }, function(w, bad)
	local a, b, c = w.k[1], w.k[2], w.k[3]
	local tx, ty = w.tag(a)
	local x, y = w.card(c)
	w.drag(tx, ty, x + 10, y)
	if table.concat(w.m.groups[1].keys, " ") ~= table.concat({ b, c, a }, " ") then bad("the order is " .. table.concat(w.m.groups[1].keys, " ")) end
	if #w.m.groups ~= 2 then bad("it left its group") end
	w.M.Undo()
	if w.M.CanUndo() then bad("more than one step") end
	tx, ty = w.tag(a)
	local before = places(w)
	w.drag(tx, ty, tx + 6, ty)
	if not same(before, places(w)) or w.M.CanUndo() then bad("dropped in its own place it changed something") end
end)

run("a corner sizes a piece round its middle, which does not move, 32 to 112", { groups = lines }, function(w, bad)
	local id = "g:" .. w.k[1]
	w.to(w.card(w.k[1]))
	local x, y = w.corner(id, 1, 1)
	w.hold(x, y, x + 60, y + 20)
	local size = w.G.placed[1].size
	local p = w.G.placed[1]
	if not (size > 60 and size < 90) then bad("drawn out by 60 the icons are " .. size) end
	if p.x ~= 0 or p.y ~= 100 then bad(("the middle went to %s, %s"):format(p.x, p.y)) end
	-- The corner is where the hand is.
	local o = w.M.Outline(w.M.Find(id))
	if not near(o[2], x + 60, 5) then bad(("the corner is at %s, the hand at %s"):format(o[2], x + 60)) end
	if w.M.Drawn().number ~= tostring(size) then bad("the number reads " .. tostring(w.M.Drawn().number)) end
	w.to(x + 900, y + 900)
	if w.G.placed[1].size ~= 112 then bad("drawn far out the icons are " .. w.G.placed[1].size) end
	w.to(0, 100)
	if w.G.placed[1].size ~= 32 then bad("drawn far in the icons are " .. w.G.placed[1].size) end
	w.up()
	if w.M.Drawn().number then bad("the number stays") end
	w.M.Undo()
	if w.G.placed[1].size ~= 50 or w.M.CanUndo() then bad("the drag of a corner is not one step") end
	-- Held at the size the other group has.
	x, y = w.corner(id, 1, 1)
	w.down(x, y)
	local held = 0
	for step = 0, 60 do
		w.to(x - step, y - step / 3)
		if w.G.placed[1].size == 40 then held = held + 1 end
	end
	w.up()
	-- Its word grows with it, so the corner runs a little ahead of the icons.
	if held < 5 then bad("it does not hold at the size of the other group: " .. held) end
end)

run("a corner stops at the largest that fits the screen, and says so", { groups = function(k)
	return { { x = 0, y = 400, size = 50, keys = { k[1], k[2] } } }
end, n = 2 }, function(w, bad)
	local x, y = w.corner("g:" .. w.k[1], 1, -1)
	w.hold(x, y, x + 300, y - 300)
	local p = w.G.placed[1]
	if p.box[4] > 450 or p.size >= 112 or p.size < 70 then bad(("icons of %d reach %s"):format(p.size, p.box[4])) end
	if w.M.Drawn().number ~= "Largest that fits" then bad("the number reads " .. tostring(w.M.Drawn().number)) end
end)

run("two clicks on a corner are the usual size again, own sizes with it", { groups = function(k)
	return { { x = 0, y = 100, size = 80, sizes = { [k[2]] = 40 }, keys = { k[1], k[2] } } }
end, n = 2 }, function(w, bad)
	local x, y = w.corner("g:" .. w.k[1], -1, 1)
	w.click(x, y)
	if w.G.at[w.k[1]].size ~= 80 then bad("one click changed the size") end
	w.down(x, y)
	w.up()
	if w.G.at[w.k[1]].size ~= 56 or w.G.at[w.k[2]].size ~= 56 then bad("the sizes are " .. w.G.at[w.k[1]].size .. " and " .. w.G.at[w.k[2]].size) end
	w.M.Undo()
	if w.G.at[w.k[2]].size ~= 40 then bad("one Undo does not bring the sizes back") end
end)

run("a row at its usual place sized by a corner keeps its middle, by the bar its place", {}, function(w, bad)
	local p = w.G.placed[1]
	local mx, my = p.x, p.y
	local x, y = w.corner("g:" .. p.keys[1], 1, 1)
	w.drag(x, y, x - 40, y - 14)
	if w.G.placed[1].size >= 56 or w.G.placed[1].x ~= mx or w.G.placed[1].y ~= my then bad("the middle moved, or nothing did") end
	w.M.Undo()
	if w.m.groups[1].place ~= "under" then bad("Undo does not bring the usual place back") end
	w.click(w.card(w.k[1]))
	w.press("more")
	if w.m.groups[1].place ~= "under" or w.G.placed[1].size ~= 58 then bad("a size from the bar took it from its place") end
end)

-- The owner: every icon can be sized by itself or with its group.
for _, who in ipairs({ "mage", "priest", "hunter" }) do
	run("every kind of card has its own corners, wheel, keys and bar (" .. who .. ")", { who = who, others = true, n = 2 }, function(w, bad)
		local kinds = {}
		for key in pairs(w.G.at) do kinds[#kinds + 1] = key end
		table.sort(kinds)
		if #kinds < 4 then return bad("SKIPPED -- only " .. #kinds .. " cards") end
		w.m.groups = { { x = 0, y = 0, size = 50, keys = { unpack(kinds) } } }
		w.ns.Moments.Place()
		w.click(500, 300)
		for _, lone in ipairs({ false, true }) do
			for _, key in ipairs(kinds) do
				if lone then
					w.m.groups = { { x = -300, y = 0, size = 50, keys = { key } }, { x = 300, y = 0, size = 50, keys = {} } }
					for _, other in ipairs(kinds) do if other ~= key then table.insert(w.m.groups[2].keys, other) end end
					w.ns.Moments.Place()
					w.click(500, 300)
					w.click(w.card(key))
				else
					w.click(w.tag(key))
				end
				local other = kinds[1] == key and kinds[2] or kinds[1]
				local id = w.M.Chosen().id
				local function is(size, how)
					if w.G.at[key].size ~= size then bad(("%s %s, by %s: %s, not %s"):format(key, lone and "alone" or "in the group", how, w.G.at[key].size, size)) end
					if w.G.at[other].size ~= 50 then bad(("%s by %s: another card is %s"):format(key, how, w.G.at[other].size)) end
				end
				w.press("more")
				is(52, "the bar")
				w.key("-")
				is(50, "the key")
				w.wheel(w.G.at[key].x, w.G.at[key].y, 2)
				is(54, "the wheel")
				local x, y = w.corner(id, 1, -1)
				w.drag(x, y, x + 500, y - 500)
				is(112, "a corner")
				if not near(w.G.at[key].x, lone and -300 or w.G.at[key].x) then bad(key .. " left its place") end
				for _ = 1, 8 do if w.M.CanUndo() then w.M.Undo() end end
				w.click(500, 300)
			end
		end
	end)
end

run("a card with a size of its own keeps its share as its group is sized", { groups = function(k)
	return { { x = 0, y = 100, size = 40, sizes = { [k[2]] = 60 }, keys = { k[1], k[2], k[3] } } }
end, n = 3 }, function(w, bad)
	w.click(w.card(w.k[1]))
	for _ = 1, 10 do w.press("more") end
	if w.G.at[w.k[1]].size ~= 60 or w.G.at[w.k[2]].size ~= 90 then bad("they are " .. w.G.at[w.k[1]].size .. " and " .. w.G.at[w.k[2]].size) end
	local cell = w.ns.MomentCard.Cell
	local gap = w.G.at[w.k[2]].x - w.G.at[w.k[1]].x - (cell(90) + cell(60)) / 2
	if not near(gap, 8) then bad("the gap beside a big card is " .. gap) end
	-- By a corner out past the limit and back, all in one hold: as it was.
	while w.M.CanUndo() do w.M.Undo() end
	local x, y = w.corner("g:" .. w.k[1], 1, 1)
	w.hold(x, y, x + 900, y + 300)
	if w.G.at[w.k[1]].size ~= 112 then bad("SKIPPED -- far out it is " .. w.G.at[w.k[1]].size) end
	w.to(x + 12, y + 4)
	local one, two = w.G.at[w.k[1]].size, w.G.at[w.k[2]].size
	if one <= 40 or one >= 60 or math.abs(two - one * 1.5) > 1 then bad("far out and near again they are " .. one .. " and " .. two) end
	w.to(x, y)
	w.up()
	if w.G.at[w.k[1]].size ~= 40 or w.G.at[w.k[2]].size ~= 60 or w.M.CanUndo() then bad("out and back they are " .. w.G.at[w.k[1]].size .. " and " .. w.G.at[w.k[2]].size) end
end)

run("the side of a column makes it two, three and a row, and the foot of a row a column again", { groups = function(k)
	return { { x = 0, y = 0, size = 50, upright = true, keys = { k[1], k[2], k[3], k[4], k[5] } } }
end }, function(w, bad)
	local cell = w.ns.MomentCard.Cell(50) + 8
	local id = "g:" .. w.k[1]
	w.to(w.card(w.k[1]))
	local p = w.M.Find(id)
	if not p.sides.right or p.sides.bottom then bad("a column is not shaped by its right side alone") end
	local x, y = w.side(id, "right")
	w.down(x, y)
	for _, case in ipairs({ { 1, 2, 3 }, { 2, 3, 2 }, { 4, 5, 1 }, { 0, 1, 5 }, { 9, 5, 1 } }) do
		w.to(x + case[1] * cell, y)
		p = w.M.Find(id)
		if p.across ~= case[2] or p.down ~= case[3] then bad(("%d cards further out it is %d by %d"):format(case[1], p.across, p.down)) end
		if p.x ~= 0 or p.y ~= 0 then bad("its middle moved") end
		if table.concat(w.m.groups[1].keys) ~= table.concat(w.k) then bad("the order changed") end
	end
	w.up()
	w.M.Undo()
	if w.M.CanUndo() or not w.G.placed[1].upright then bad("the side is not one step") end
	w.click(w.card(w.k[1]))
	w.press("turn")
	p = w.M.Find(id)
	if not p.sides.bottom or p.sides.right or p.upright then bad("Row does not make it a row, shaped by its foot") end
	x, y = w.side(id, "bottom")
	w.drag(x, y, x, y - 4 * cell)
	if not w.G.placed[1].upright or w.G.placed[1].lines ~= 1 then bad("four cards down it is no column") end
	if w.G.placed[1].x ~= 0 or w.G.placed[1].y ~= 0 then bad("its middle moved") end
end)

run("sixteen cards are two lines, one to eight a line by their side", { n = 12, others = true }, function(w, bad)
	local n = w.G.placed[1].n
	if n ~= 16 then return bad("SKIPPED -- there are " .. n .. " cards") end
	local id = "g:" .. w.G.placed[1].keys[1]
	local p = w.M.Find(id)
	if w.G.placed[1].size ~= 48 or p.down ~= 2 then bad("they stand " .. p.across .. " by " .. p.down .. " at " .. w.G.placed[1].size) end
	local x, y = w.side(id, "right")
	w.down(x, y)
	w.to(x + 900, y)
	if w.M.Find(id).across ~= 8 then bad("far out there are " .. w.M.Find(id).across .. " a line") end
	w.to(x - 900, y)
	-- One column of sixteen is longer than the screen: two, whole on it.
	p = w.G.placed[1]
	if not p.upright or p.lines ~= 2 or p.box[3] < -450 or p.box[4] > 450 then bad(("far in they stand on %d lines, from %d to %d"):format(p.lines, p.box[3], p.box[4])) end
	w.up()
end)

run("the bar has what applies and nothing else", { groups = lines }, function(w, bad)
	local function is(want, when)
		if w.bar() ~= want then bad(when .. ": " .. w.bar()) end
	end
	is("all less sizeIs more oneRow tidy snap try done", "nothing chosen")
	if w.M.BarPart("sizeIs"):GetText() ~= "40-50" then bad("the sizes read " .. tostring(w.M.BarPart("sizeIs"):GetText())) end
	w.click(w.card(w.k[4]))
	is("size less sizeIs more gap nearer gapIs wider turn same done", "a group")
	if w.M.BarPart("sizeIs"):GetText() ~= "40" or w.M.BarPart("gapIs"):GetText() ~= "20" or w.M.BarPart("turn").label:GetText() ~= "Column" then bad("a group's size, gap or shape is wrong") end
	w.click(w.tag(w.k[4]))
	is("size less sizeIs more same done", "one card")
	w.press("same")
	if not w.G.AllOf(40) then bad("Same size for all did not") end
	is("size less sizeIs more undo cancel done", "all of one size, after a change")
	w.click(w.M.Find("prompt").x, w.M.Find("prompt").y)
	is("size less sizeIs more home undo cancel done", "the prompt")
	if w.M.BarPart("sizeIs"):GetText() ~= "100%" then bad("the prompt's size reads " .. tostring(w.M.BarPart("sizeIs"):GetText())) end
	w.press("home")
	if w.p.point ~= w.ns.defaults.profile.prompt.point or w.p.y ~= w.ns.defaults.profile.prompt.y then bad("Usual place left the prompt where it was") end
	w.press("undo")
	w.press("undo")
	w.click(500, 300)
	if w.G.AllOf(40) then bad("Undo did not bring the sizes back") end
	w.press("oneRow")
	is("all less sizeIs more snap undo cancel try done", "one row")
	w.press("undo")
	is("all less sizeIs more oneRow tidy snap try done", "all of it undone")
end)

run("One row and Tidy up are one step each, and Tidy up goes once all is tidy", { groups = function(k)
	return { { x = 0, y = 100, size = 50, gap = 11, keys = { k[1], k[2] } }, { x = 140, y = 101, size = 50, keys = { k[3] } }, { x = -400, y = 0, size = 44, keys = { k[4], k[5] } } }
end }, function(w, bad)
	local before = places(w)
	w.press("tidy")
	if w.G.Of(w.k[3]) ~= w.G.Of(w.k[1]) or not w.G.AllOf(50) then bad("Tidy up did not even them") end
	if w.M.BarPart("tidy") then bad("Tidy up stays with nothing to tidy") end
	w.press("undo")
	if not same(before, places(w)) or w.M.CanUndo() then bad("Tidy up is not one step") end
	w.press("oneRow")
	if #w.m.groups ~= 1 or w.m.groups[1].place ~= "under" or w.G.at[w.k[4]].x > w.G.at[w.k[1]].x then bad("One row is not one row, left to right") end
	if w.M.BarPart("oneRow") then bad("One row stays with one row") end
	w.press("undo")
	if not same(before, places(w)) or w.M.CanUndo() then bad("One row is not one step") end
end)

run("the bar's steps: all cards by two, a gap from nothing to forty, a run of them one step", { groups = lines }, function(w, bad)
	w.press("more")
	w.press("more")
	if w.G.at[w.k[1]].size ~= 54 or w.G.at[w.k[4]].size ~= 44 then bad("all cards are " .. w.G.at[w.k[1]].size .. " and " .. w.G.at[w.k[4]].size) end
	w.press("undo")
	if w.M.CanUndo() or w.G.at[w.k[1]].size ~= 50 then bad("two presses are not one step") end
	w.click(w.card(w.k[1]))
	for _ = 1, 30 do w.press("wider") end
	if w.m.groups[1].gap ~= 40 then bad("the largest gap is " .. tostring(w.m.groups[1].gap)) end
	for _ = 1, 30 do w.press("nearer") end
	if w.m.groups[1].gap ~= 0 then bad("the smallest gap is " .. tostring(w.m.groups[1].gap)) end
	-- One brought from an old layout is kept, and its first step is forty.
	w.m.groups[1].gap = 90
	w.ns.Moments.Place()
	w.press("nearer")
	if w.m.groups[1].gap ~= 40 then bad("from 90 the first step is " .. tostring(w.m.groups[1].gap)) end
	-- Steps apart in time, or of something else, are steps of their own.
	while w.M.CanUndo() do w.M.Undo() end
	w.click(w.card(w.k[1]))
	w.press("more")
	Mock.advance(1)
	w.press("more")
	w.press("wider")
	local n = 0
	while w.M.CanUndo() do w.M.Undo() n = n + 1 end
	if n ~= 3 then bad("three things were " .. n .. " steps") end
end)

run("the bar fades and lets the mouse through while something is moved, and stands at the foot where a piece is under it", { groups = function(k)
	return { { x = 0, y = 425, size = 40, keys = { k[1] } }, { x = 0, y = 0, size = 50, keys = { k[2] } } }
end, n = 2 }, function(w, bad)
	local bar = w.M.Bar()
	if bar.points[1][1] ~= "BOTTOMRIGHT" then bad("it lies over a card at the top") end
	local right = bar.points[1][4]
	if right ~= 280 then bad("Done is at " .. tostring(right)) end
	w.hold(0, 425, 0, 200)
	if bar:GetAlpha() ~= 0.22 or bar:IsMouseEnabled() then bad("it does not fade while a card is moved") end
	if bar.points[1][1] ~= "BOTTOMRIGHT" then bad("it goes to the other end under the hand") end
	w.up()
	if bar.points[1][1] ~= "TOPRIGHT" or bar:GetAlpha() ~= 1 or not bar:IsMouseEnabled() then bad("it is not back at the top once nothing is under it") end
	w.click(0, 0)
	local x, y = w.corner("g:" .. w.k[2], 1, 1)
	w.hold(x, y, x + 10, y + 10)
	if bar:GetAlpha() ~= 1 or w.M.BarPart("sizeIs"):GetText() ~= tostring(w.G.at[w.k[2]].size) then bad("while sizing its number does not run along") end
	w.up()
end)

run("the keys: arrows, Shift, plus and minus, undo, and every other key is the game's", { groups = lines }, function(w, bad)
	local a = w.k[1]
	local x, y = w.card(a)
	w.to(x, y)
	if not w.key("RIGHT") or not near(w.G.at[a].x, x + 1) then bad("an arrow does not nudge what is pointed at") end
	w.click(w.card(w.k[4]))
	local dx = w.card(w.k[4])
	Mock.modifiers.shift = true
	w.key("DOWN")
	Mock.modifiers.shift = nil
	if not near(w.G.at[w.k[4]].y, -10) or not near(w.G.at[w.k[4]].x, dx) then bad("Shift does not nudge ten, or not the chosen one") end
	if w.G.at[a].x ~= x + 1 then bad("a nudge moved another group") end
	w.key("+")
	if w.G.at[w.k[4]].size ~= 42 then bad("+ makes it " .. w.G.at[w.k[4]].size) end
	Mock.modifiers.ctrl = true
	if not w.key("Z") or w.G.at[w.k[4]].size ~= 40 then bad("Ctrl Z does not undo") end
	if not w.key("Y") or w.G.at[w.k[4]].size ~= 42 then bad("Ctrl Y does not redo") end
	Mock.modifiers.ctrl = nil
	for _, key in ipairs({ "W", "1", "Z", "H", "SPACE", "TAB" }) do
		if w.key(key) then bad("it keeps " .. key .. " from the game") end
	end
	w.click(500, 300)
	if w.key("LEFT") then bad("with nothing chosen it keeps the arrows") end
	-- With nothing chosen, Shift over a group is ten for the group, not that card alone.
	while w.M.CanUndo() do w.M.Undo() end
	w.click(500, 300)
	local before = places(w)
	Mock.modifiers.shift = true
	w.to(w.card(w.k[2]))
	w.key("UP")
	Mock.modifiers.shift = nil
	for i = 1, 3 do
		if not near(w.G.at[w.k[i]].y, before[w.k[i]][2] + 10) or not near(w.G.at[w.k[i]].x, before[w.k[i]][1]) then bad("Shift and an arrow over a group do not move all of it by ten") break end
	end
	w.M.Undo()
	-- One card of a row changes places with its neighbour, and never covers one.
	w.click(w.tag(w.k[2]))
	w.key("UP")
	if not same(before, places(w)) or w.M.CanUndo() then bad("an arrow across the row did something to its card") end
	w.key("RIGHT")
	if table.concat(w.m.groups[1].keys, " ") ~= table.concat({ a, w.k[3], w.k[2] }, " ") or w.G.at[w.k[2]].x ~= before[w.k[3]][1] then
		bad("an arrow does not take a chosen card one along: " .. table.concat(w.m.groups[1].keys, " "))
	end
	if not w.M.Chosen() or w.M.Chosen().key ~= w.k[2] then bad("it is not chosen any more") end
	w.key("RIGHT")
	w.key("LEFT")
	w.key("LEFT")
	if w.m.groups[1].keys[1] ~= w.k[2] or #w.m.groups[1].keys ~= 3 then bad("two back it is not the first") end
	w.M.Undo()
	if w.M.CanUndo() or not same(before, places(w)) then bad("a run of arrows is more than one step") end
	w.click(w.card(a))
	if not w.key("ENTER") or w.M.IsOpen() then bad("Enter is not Done") end
end)

run("Escape puts back what is held, then chooses nothing, then asks, and Stay stays", { groups = lines }, function(w, bad)
	local before = places(w)
	local x, y = w.card(w.k[1])
	w.hold(x, y, x + 100, y)
	w.key("ESCAPE")
	if w.M.Held() or not same(before, places(w)) or w.M.CanUndo() then bad("in a drag it does not put the thing back") end
	w.up()
	x, y = w.corner("g:" .. w.k[1], 1, 1)
	w.hold(x, y, x + 40, y + 10)
	w.key("ESCAPE")
	w.up()
	if not same(before, places(w)) then bad("in a drag of a corner it does not put the size back") end
	w.drag(0, 100, 50, 100)
	w.key("ESCAPE")
	if w.M.Chosen() or not w.M.IsOpen() then bad("the second thing it does is not to choose nothing") end
	w.key("ESCAPE")
	if w.bar() ~= "ask keep drop stay" then bad("with changes it does not ask: " .. w.bar()) end
	w.press("stay")
	if not w.M.IsOpen() or w.M.BarPart("ask") then bad("Stay does not stay") end
	w.key("ESCAPE")
	w.press("drop")
	if w.M.IsOpen() or not same(before, places(w)) then bad("Drop kept something, or the screen") end
	-- Pressed until everything is shut, as players do, it shuts and keeps; Enter is Keep.
	for _, last in ipairs({ "ESCAPE", "ENTER" }) do
		w.ns.PromptMove.Begin()
		w.drag(w.card(w.k[1]), 100, 50, 100)
		local moved = places(w)
		w.key("ESCAPE")
		w.key("ESCAPE")
		if not w.M.BarPart("ask") then bad("SKIPPED -- it does not ask") end
		if not w.key(last) or w.M.IsOpen() or not same(moved, places(w)) then bad(last .. " at the question does not keep and close") end
		w.m.groups = lines(w.k)
		w.retick()
	end
	-- With nothing changed it closes at once.
	w.ns.PromptMove.Begin()
	w.key("ESCAPE")
	if w.M.IsOpen() then bad("with nothing changed it stays open") end
	w.ns.PromptMove.Begin()
	w.drag(0, 100, 50, 100)
	w.key("ESCAPE")
	w.key("ESCAPE")
	w.press("keep")
	if w.M.IsOpen() or same(before, places(w)) then bad("Keep did not keep, or not close") end
end)

run("Cancel puts back everything there was, sizes and shapes too", { groups = lines }, function(w, bad)
	local before = places(w)
	w.drag(0, 100, 50, 60)
	w.click(w.card(w.k[4]))
	w.press("more")
	w.press("turn")
	w.press("same")
	w.drag(-600, -400, -500, -300)
	w.M.ToggleSnap()
	if not w.M.BarPart("cancel") then return bad("no Cancel after a change") end
	w.press("cancel")
	if w.M.IsOpen() then bad("it stays open") end
	if not same(before, places(w)) or w.p.x ~= -600 or w.p.y ~= -400 then bad("something is not as it was") end
end)

run("undo and redo go through every change of the hand", { groups = lines }, function(w, bad)
	local steps = { places(w) }
	local function step(change)
		change()
		steps[#steps + 1] = places(w)
		if same(steps[#steps - 1], steps[#steps]) then bad("change " .. #steps - 1 .. " changed nothing") end
	end
	step(function() w.drag(0, 100, 60, 90) end)
	step(function() local x, y = w.tag(w.k[1]) w.drag(x, y, x, y - 250) end)
	step(function() local x, y = w.corner("g:" .. w.k[2], -1, -1) w.click(w.card(w.k[2])) w.drag(x, y, x - 40, y - 14) end)
	step(function() w.click(w.card(w.k[4])) w.press("turn") end)
	step(function() w.wheel(w.G.at[w.k[4]].x, w.G.at[w.k[4]].y, 1) end)
	for i = #steps - 1, 1, -1 do
		w.M.Undo()
		if not same(steps[i], places(w)) then bad("Undo to step " .. i .. " is not what was there") end
	end
	if w.M.CanUndo() then bad("more steps than changes") end
	for i = 2, #steps do
		w.M.Redo()
		if not same(steps[i], places(w)) then bad("Redo to step " .. i .. " is not what was there") end
	end
	w.M.Undo()
	w.press("snap")
	w.click(w.card(w.k[2]))
	w.press("more")
	if w.M.CanRedo() then bad("a new change leaves what was undone to redo") end
end)

run("the wheel sizes what is under the pointer by two, and says it for a moment", { groups = lines }, function(w, bad)
	w.wheel(-200, -300, 1)
	if not w.G.at[w.k[1]] or w.G.at[w.k[1]].size ~= 50 or w.M.CanUndo() then bad("over nothing it sized something") end
	w.wheel(w.G.at[w.k[4]].x, w.G.at[w.k[4]].y, 1)
	w.wheel(w.G.at[w.k[4]].x, w.G.at[w.k[4]].y, 1)
	if w.G.at[w.k[4]].size ~= 44 or w.G.at[w.k[1]].size ~= 50 then bad("two notches make " .. w.G.at[w.k[4]].size) end
	if w.M.Drawn().number ~= "44" then bad("the number reads " .. tostring(w.M.Drawn().number)) end
	w.tick(1)
	if w.M.Drawn().number then bad("the number stays") end
	-- A notch before the next frame: what is under the pointer now, not a frame ago.
	w.x, w.y = -200, -300
	w.M.Glass():GetScript("OnMouseWheel")(w.M.Glass(), 1)
	if w.G.at[w.k[4]].size ~= 44 then bad("a notch over nothing sized what was pointed at before") end
	w.M.Undo()
	if w.M.CanUndo() then bad("two notches are two steps") end
end)

run("snapping lines up to the nearest of the middle, the others, their usual gap and the edge", {}, function(w, bad)
	local Snap, screen = w.M.Snap, { -800, 800, -450, 450 }
	local function is(x, want, line, boxes, what)
		local got, _, gx = Snap(x, 200, 60, 40, boxes or {}, screen)
		if got ~= want or gx ~= line then bad(("%s: from %d to %s, line %s"):format(what, x, tostring(got), tostring(gx))) end
	end
	local box = { { 300, 0, 50, 20 } }
	is(6, 0, 0, nil, "the middle of the screen")
	is(9, 9, nil, nil, "nine away")
	is(-765, -762, -792, nil, "eight in from the edge")
	is(304, 300, 300, box, "the middle of another")
	is(276, 280, 250, box, "the edge of another")
	is(385, 388, 358, box, "the usual gap beside another")
	is(214, 212, 242, box, "the usual gap at its other side")
	-- Two within reach: the nearer.
	is(284, 280, 250, { { 291, 0, 100, 20 }, { 300, 0, 50, 20 } }, "the nearer of two")
	local x, y, gx, gy = Snap(3, -4, 60, 40, {}, screen)
	if x ~= 0 or y ~= 0 or gx ~= 0 or gy ~= 0 then bad("not both ways at once") end
end)

run("a drag lines up with a guide line, and with Alt or Snap off it stays to the point", { groups = alone }, function(w, bad)
	local e = w.k[5]
	local x, y = w.card(e)
	w.hold(x, y, 5, y + 0.3)
	if not w.M.Drawn().gx then bad("no guide line at the middle of the screen") end
	w.up()
	if w.G.at[e].x ~= 0 or w.M.Drawn().gx then bad("dropped 5 off the middle it is at " .. w.G.at[e].x .. ", or the line stays") end
	local function exactly(how)
		x, y = w.card(e)
		w.hold(x, y, 5.3, -200.7)
		if w.M.Drawn().gx then bad(how .. " there is a guide line") end
		w.up()
		if not (near(w.G.at[e].x, 5.3, 0.01) and near(w.G.at[e].y, -200.7, 0.01)) then bad(("%s it is at %s, %s"):format(how, w.G.at[e].x, w.G.at[e].y)) end
	end
	Mock.modifiers.alt = true
	exactly("with Alt")
	Mock.modifiers.alt = nil
	w.press("undo")
	w.click(500, 300)
	w.press("snap")
	if w.m.moveSnap ~= false then bad("the pill is not kept") end
	exactly("with Snap off")
	-- The same after a login's repair, a pull and an undo of something else.
	w.ns.Moments.Groups.Repair(w.m)
	w.retick()
	if not near(w.G.at[e].x, 5.3, 0.01) then bad("a refresh moved it") end
end)

run("overlapping pieces stay, outlined red, and the line says what it means", { groups = alone }, function(w, bad)
	local d, e = w.k[4], w.k[5]
	local before = places(w)
	Mock.modifiers.alt = true
	local x, y = w.card(e)
	w.hold(x, y, -380, 10)
	if not w.M.Drawn().outlines[1].red or not w.M.Drawn().outlines[2].red then bad("while it is held over another both are not red") end
	w.up()
	Mock.modifiers.alt = nil
	w.tick()
	if not near(w.G.at[e].x, -380) or not near(w.G.at[d].x, before[d][1]) then bad("one of them was pushed away") end
	local drawn = w.M.Drawn()
	local red = 0
	for _, o in ipairs(drawn.outlines) do if o.red then red = red + 1 end end
	if red ~= 2 or drawn.line ~= "The one on top takes the click" then bad("chosen: " .. red .. " red, " .. tostring(drawn.line)) end
	-- The most urgent has its click.
	local top = w.G.at[d].level > w.G.at[e].level and d or e
	if w.ns.Moments.Priority(w.G.Slot(top)) > w.ns.Moments.Priority(w.G.Slot(top == d and e or d)) then bad("the less urgent card is on top") end
	-- With Click casts off nothing takes a click, so nothing is said.
	w.m.clickThrough = true
	w.M.Stale()
	w.M.Repaint()
	drawn = w.M.Drawn()
	if drawn.line or drawn.outlines[1].red then bad("with Click casts off it is red all the same") end
end)

run("a card over an action button says so, and a hidden bar nothing", { groups = alone, n = 5 }, function(w, bad)
	local b = CreateFrame("CheckButton", nil, UIParent)
	b.IsVisible = function() return b.seen ~= false end
	b.GetLeft, b.GetRight, b.GetBottom, b.GetTop = function() return 1090 end, function() return 1130 end, function() return 230 end, function() return 270 end
	rawset(_G, "MultiBarBottomLeftButton3", b)
	w.ns.PromptMove.Finish()
	w.ns.PromptMove.Begin()
	w.click(w.card(w.k[5]))
	w.tick()
	if w.M.Drawn().line ~= "Clicks here will not reach your bar" or not w.M.Drawn().outlines[1].red then bad("nothing is said over an action button: " .. tostring(w.M.Drawn().line)) end
	b.seen = false
	w.ns.PromptMove.Finish()
	w.ns.PromptMove.Begin()
	w.click(w.card(w.k[5]))
	w.tick()
	if w.M.Drawn().line then bad("a hidden bar is spoken of") end
	rawset(_G, "MultiBarBottomLeftButton3", nil)
end)

run("what is dropped onto the row at its usual place moves no card of it", { groups = function(k)
	return { { place = "under", keys = { k[1], k[2], k[3] } }, { x = 300, y = 200, size = 50, keys = { k[4] } } }
end, n = 4 }, function(w, bad)
	local before = places(w)
	Mock.modifiers.alt = true
	w.drag(300, 200, w.G.at[w.k[2]].x + 20, w.G.at[w.k[2]].y + 20)
	for i = 1, 3 do
		local at = w.G.at[w.k[i]]
		if at.x ~= before[w.k[i]][1] or at.y ~= before[w.k[i]][2] then return bad("card " .. i .. " stepped aside") end
	end
	w.M.Undo()
	if w.m.groups[1].place ~= "under" then bad("Undo does not bring the usual place back") end
	-- Nor the prompt, dropped there.
	local p = w.M.Find("prompt")
	w.drag(p.x, p.y, w.G.at[w.k[2]].x, w.G.at[w.k[2]].y)
	w.ns.addon:Tick()
	for i = 1, 3 do
		if not near(w.G.at[w.k[i]].y, before[w.k[i]][2]) then return bad("the prompt pushed card " .. i) end
	end
	-- One pulled out: the row centres itself again and stays a usual one.
	w.M.Undo()
	Mock.modifiers.alt = nil
	local x, y = w.tag(w.k[1])
	w.drag(x, y, x, y + 300)
	if w.m.groups[1].place ~= "under" or w.G.placed[1].x ~= 0 or w.G.placed[1].n ~= 2 then bad("the row does not centre itself again") end
end)

run("one card alone has corners and a size, and no tag, side, gap or row", { n = 1 }, function(w, bad)
	w.to(w.card(w.k[1]))
	local p = w.M.Pointed()
	if w.M.Drawn().tag or p.sides or not w.M.Drawn().outlines[1].grips then bad("a tag, a side or no corners") end
	if w.bar() ~= "all less sizeIs more snap try done" then bad("the bar has " .. w.bar()) end
	w.click(w.card(w.k[1]))
	if w.bar() ~= "size less sizeIs more done" then bad("chosen, the bar has " .. w.bar()) end
	local x, y = w.card(w.k[1])
	w.drag(x, y, 200, 200)
	if not near(w.G.at[w.k[1]].x, 200) then bad("it cannot be dragged") end
end)

run("with no card on there is the prompt, Snap and Done", { n = 0 }, function(w, bad)
	if w.bar() ~= "snap done" then bad("the bar has " .. w.bar()) end
	if (w.M.Pointed() or {}).id ~= "prompt" then bad("the prompt is not pointed at") end
	w.drag(-600, -400, 4, 100)
	if w.p.x ~= 0 or w.p.y ~= 100 or w.p.point ~= "CENTER" then bad(("the prompt is kept at %s, %s"):format(tostring(w.p.x), tostring(w.p.y))) end
	-- Anchored to the foot of the screen, as a new player's is.
	w.p.point, w.p.relPoint = "BOTTOM", "BOTTOM"
	local x, y = w.corner("prompt", 1, 1)
	w.drag(x, y, x + 110, y + 22)
	if w.p.point ~= "CENTER" then bad("sized by a corner it grows out of its anchor") end
	if not near(w.p.scale, 2, 0.06) or w.p.x ~= 0 or w.p.y ~= 100 then bad("drawn out by half its width its scale is " .. tostring(w.p.scale)) end
	w.press("undo")
	if w.p.scale ~= 1 then bad("Undo leaves the scale at " .. tostring(w.p.scale)) end
	w.wheel(0, 100, 1)
	if not near(w.p.scale, 1.05, 0.001) or w.M.Drawn().number ~= "105%" then bad("a notch makes it " .. tostring(w.p.scale) .. ", " .. tostring(w.M.Drawn().number)) end
end)

run("Try it plays in place and any click or key ends it", { groups = lines }, function(w, bad)
	w.press("try")
	if w.bar() ~= "stop" or #w.M.Drawn().outlines ~= 0 then bad("the bar or an outline is in the way: " .. w.bar()) end
	local function lit()
		local n = 0
		for _, key in ipairs(w.k) do if w.G.Slot(key).button:IsShown() then n = n + 1 end end
		return n
	end
	Mock.advance(1.7)
	Mock.runTimers(1.7)
	if lit() ~= 1 then bad(lit() .. " cards are lit where one is needed") end
	w.key("W")
	if w.M.Trying() or lit() ~= 5 or not w.M.IsOpen() then bad("a key does not end it, with every card back") end
	w.press("try")
	w.click(0, 0)
	if w.M.Trying() or w.M.Chosen() then bad("a click does not end it, or does more") end
	w.press("try")
	for _ = 1, 40 do Mock.advance(0.5) Mock.runTimers(0.5) end
	if w.M.Trying() or lit() ~= 5 then bad("it does not end by itself") end
	w.drag(0, 100, 30, 100)
	if not near(w.G.placed[1].x, 30) then bad("after it nothing can be dragged") end
end)

for _, scale in ipairs({ 0.64, 1 }) do
	run("at UI scale " .. scale .. " the hand and the pieces meet", { groups = lines, scale = scale, snap = false }, function(w, bad)
		local x, y = w.card(w.k[1])
		w.drag(x, y, x + 77, y - 33)
		if not near(w.G.placed[1].x, 77) or not near(w.G.placed[1].y, 67) then bad(("moved by 77, -33 it is at %s, %s"):format(w.G.placed[1].x, w.G.placed[1].y)) end
	end)
end

for _, flavour in ipairs({ "camelot", "tbc", "mists", "mainline" }) do
	run("a group, one card and a corner on " .. flavour, { flavour = flavour, n = 3, groups = function(k)
		return { { x = 0, y = 100, size = 50, keys = k } }
	end }, function(w, bad)
		if #w.k < 3 then return bad("SKIPPED -- only " .. #w.k .. " cards") end
		w.drag(0, 100, 50, 100)
		if not near(w.G.placed[1].x, 50) then bad("the group did not move") end
		local x, y = w.tag(w.k[2])
		w.drag(x, y, x, y - 200)
		if #w.m.groups ~= 2 then bad("the card did not come out") end
		x, y = w.corner("g:" .. w.k[2], 1, 1)
		w.drag(x, y, x + 20, y + 20)
		if w.G.at[w.k[2]].size <= 50 then bad("the corner did nothing") end
	end)
end

run("a press that changes nothing is no step", { groups = function(k)
	return { { x = 0, y = 100, size = 112, gap = 0, keys = { k[1], k[2] } }, { x = 738, y = 0, size = 100, keys = { k[3] } } }
end, n = 3 }, function(w, bad)
	w.click(w.card(w.k[1]))
	for _ = 1, 6 do
		w.press("nearer")
		w.press("more")
		w.tick(1)
	end
	if w.M.CanUndo() then bad("a gap at nothing or a size at its most is a step") end
	-- Beside the edge of the screen there is no room for more.
	w.click(w.card(w.k[3]))
	for _ = 1, 40 do
		w.press("more")
		w.tick(1)
	end
	local size, n = w.G.at[w.k[3]].size, 0
	if size >= 112 then bad("SKIPPED -- the screen did not stop it") end
	while w.M.CanUndo() do
		w.M.Undo()
		n = n + 1
		if w.G.at[w.k[3]].size == size then bad("an undo that undoes nothing") return end
	end
	if n == 0 or w.G.at[w.k[3]].size ~= 100 then bad(n .. " steps back it is " .. w.G.at[w.k[3]].size) end
	-- Of no size chosen, where the screen allows no more than the usual one.
	w.ns.PromptMove.Leave()
	w.m.groups = { { x = 766, y = 0, keys = { w.k[1] } }, { x = 0, y = 0, size = 112, keys = { w.k[2], w.k[3] } } }
	w.retick()
	w.ns.PromptMove.Begin()
	w.click(w.card(w.k[1]))
	w.press("more")
	if w.G.at[w.k[1]].size ~= 56 then bad("SKIPPED -- there is room for " .. w.G.at[w.k[1]].size) end
	if w.M.CanUndo() then bad("a usual size stopped by the screen is a step") end
	w.click(500, -300)
	w.tick(1)
	w.press("more")
	if w.M.CanUndo() then bad("all the cards at their most is a step") end
end)

run("the one row has a way back to its usual place", { n = 3 }, function(w, bad)
	local before = places(w)
	w.click(w.card(w.k[1]))
	if w.M.BarPart("home") then bad("at its usual place it is offered") end
	local x, y = w.card(w.k[1])
	w.drag(x, y, x - 296, y + 200)
	if not w.M.BarPart("home") then return bad("dragged away, the bar has " .. w.bar()) end
	w.press("home")
	if w.m.groups[1].place ~= "under" or not same(before, places(w)) then bad("it did not go back") end
	if w.M.BarPart("home") then bad("back there it is offered still") end
	w.M.Undo()
	if w.m.groups[1].place then bad("it is no step of undo") end
end)

for _, n in ipairs({ 5, 8, 12 }) do
	run("a row or column turned, or drawn by its side, stays whole on the screen, and clear of the prompt where it was at a usual place (" .. n .. ")",
		{ n = n, sw = 1365, sh = 768 }, function(w, bad)
		local function again(groups)
			w.ns.PromptMove.Leave()
			if groups then w.m.groups = groups end
			w.retick()
			w.ns.PromptMove.Begin()
		end
		w.p.x, w.p.y = 0, -62
		w.ns.Prompt:ApplyStyle()
		again()
		local function whole(what)
			local p = w.G.placed[1]
			if p.n ~= n then bad(what .. ": SKIPPED -- " .. p.n .. " cards") end
			if p.box[1] < -682.6 or p.box[2] > 682.6 or p.box[3] < -384.1 or p.box[4] > 384.1 then
				bad(("%s: it reaches %d to %d, %d to %d"):format(what, p.box[1], p.box[2], p.box[3], p.box[4]))
			end
			return p
		end
		local function clear(what)
			local p = whole(what)
			if p.box[1] < 110 and p.box[2] > -110 and p.box[3] < -40 and p.box[4] > -84 then bad(("%s: it lies on the buff prompt: %d to %d, %d to %d"):format(what, p.box[1], p.box[2], p.box[3], p.box[4])) end
			return p
		end
		w.click(w.card(w.k[1]))
		w.press("turn")
		local p = clear("turned into a column")
		if not p.upright then bad("it does not stand") end
		if n == 12 and p.lines ~= 2 then bad("twelve cards stand on " .. p.lines .. " lines") end
		w.press("turn")
		whole("and back")
		w.M.Undo()
		w.M.Undo()
		local x, y = w.side("g:" .. w.G.placed[1].keys[1], "bottom")
		w.drag(x, y, x, y - 700)
		if not clear("drawn by its foot").upright then bad("drawn far down it is no column") end
		-- One of the player's own beside the edge, laid down.
		again({ { x = n == 5 and 560 or 500, y = 0, upright = true, keys = { unpack(w.k) } } })
		w.click(w.card(w.k[1]))
		if whole("SKIPPED").upright then w.press("turn") end
		if whole("a column at the edge laid down").upright then bad("it still stands") end
		-- Put half off the screen, it is where the player wants it.
		if n > 5 then return end
		again({ { x = 690, y = 0, upright = true, size = 40, keys = { unpack(w.k, 1, 3) } } })
		w.click(w.G.at[w.k[1]].x - 10, w.G.at[w.k[1]].y)
		w.press("turn")
		if w.G.placed[w.G.at[w.k[1]].group].x ~= 690 then bad("one put half off the screen was pulled in") end
	end)
end
