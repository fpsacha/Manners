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
	local shade = w.ns.Moments.Move.ShadeOf
	if not near(shade(a), 0.45, 0.001) or shade(b) ~= 0 or not near(w.G.Slot(a).word:GetAlpha(), 0.55, 0.001) then bad("the rest of the group does not fade") end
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
	if not (size > 60 and size < 95) then bad("drawn out by 60 the icons are " .. size) end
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
	-- Its word grows with it and the tag has its room, so the corner runs ahead of the icons.
	if held < 4 then bad("it does not hold at the size of the other group: " .. held) end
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
	-- Only pointed at it shows no side, and its line is no handle.
	w.drag(x, y, x + cell, y)
	if w.M.CanUndo() and w.M.Find(id).across ~= 1 then bad("the side of a group that is not chosen shapes it") end
	while w.M.CanUndo() do w.M.Undo() end
	w.click(w.card(w.k[1]))
	x, y = w.side(id, "right")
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
	w.press("row")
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
	w.click(w.card(w.G.placed[1].keys[1]))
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

run("the bar is the same from opening to end, and the toolbar has what the chosen thing can do", { groups = lines }, function(w, bad)
	local USUAL = "all allLess allIs allMore snap try done"
	local where = {}
	local function is(bar, tools, when)
		if w.bar() ~= bar then bad(when .. ", the bar: " .. w.bar()) end
		if w.tools() ~= tools then bad(when .. ", the toolbar: " .. w.tools()) end
		-- Nothing of it ever moves.
		for _, key in ipairs({ "all", "allLess", "allIs", "allMore", "snap", "try", "done" }) do
			local x = w.M.BarPart(key).points[1][4]
			where[key] = where[key] or x
			if where[key] ~= x then bad(when .. ": " .. key .. " went from " .. where[key] .. " to " .. x) end
		end
		where.bar = where.bar or w.M.Bar():GetWidth()
		if where.bar ~= w.M.Bar():GetWidth() or w.M.Bar().points[1][4] ~= 0 then bad(when .. ": the bar itself is another") end
	end
	is(USUAL .. " oneRow tidy", "", "nothing chosen")
	if w.M.BarPart("allIs"):GetText() ~= "40\226\128\14750" then bad("the sizes read " .. tostring(w.M.BarPart("allIs"):GetText())) end
	w.click(w.card(w.k[4]))
	is(USUAL .. " oneRow tidy", "size less sizeIs more gap nearer gapIs wider column row same", "a group of two")
	if w.M.BarPart("sizeIs"):GetText() ~= "40" or w.M.BarPart("gapIs"):GetText() ~= "20" or not w.M.BarPart("row").on or w.M.BarPart("column").on then
		bad("a group's size, gap or shape is wrong")
	end
	w.click(w.tag(w.k[4]))
	is(USUAL .. " oneRow tidy", "size less sizeIs more same", "one card")
	w.press("same")
	if not w.G.AllOf(40) then bad("Same size for all did not") end
	is("undo cancel " .. USUAL .. " oneRow tidy", "size less sizeIs more", "all of one size, after a change")
	w.click(w.M.Find("prompt").x, w.M.Find("prompt").y)
	is("undo cancel " .. USUAL .. " oneRow tidy", "size less sizeIs more home", "the prompt")
	if w.M.BarPart("sizeIs"):GetText() ~= "100%" then bad("the prompt's size reads " .. tostring(w.M.BarPart("sizeIs"):GetText())) end
	w.press("home")
	if w.p.point ~= w.ns.defaults.profile.prompt.point or w.p.y ~= w.ns.defaults.profile.prompt.y then bad("Usual place left the prompt where it was") end
	w.press("undo")
	w.press("undo")
	w.click(500, 300)
	if w.G.AllOf(40) then bad("Undo did not bring the sizes back") end
	w.press("oneRow")
	is("undo cancel " .. USUAL, "", "one row")
	w.press("undo")
	is(USUAL .. " oneRow tidy", "", "all of it undone")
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
	w.press("allMore")
	w.press("allMore")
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

run("the bars leave while something is moved, the top one stays while it is sized, and stands at the foot where a piece is under it", { groups = function(k)
	return { { x = 0, y = 405, size = 40, keys = { k[1] } }, { x = 0, y = 0, size = 50, keys = { k[2] } } }
end, n = 2 }, function(w, bad)
	local bar = w.M.Bar()
	if bar.points[1][1] ~= "BOTTOM" then bad("it lies over a card at the top") end
	w.hold(0, 405, 0, 200)
	if bar:IsShown() or w.tools() ~= "" then bad("something of the bars is there while a card is moved") end
	w.up()
	if bar.points[1][1] ~= "TOP" or not bar:IsShown() then bad("it is not back at the top once nothing is under it") end
	if w.tools() == "" then bad("the toolbar is not back") end
	w.click(0, 0)
	local x, y = w.corner("g:" .. w.k[2], 1, 1)
	w.hold(x, y, x + 10, y + 10)
	local low, high = w.G.Sizes()
	if low == high or not bar:IsShown() or w.M.BarPart("allIs"):GetText() ~= low .. "\226\128\147" .. high then bad("while sizing its number does not run along") end
	if w.tools() ~= "" or w.M.Tools():IsShown() then bad("the toolbar is there while a corner is held") end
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
	w.press("column")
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
	step(function() w.click(w.card(w.k[4])) w.press("column") end)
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
	if w.bar() ~= "all allLess allIs allMore snap try done" then bad("the bar has " .. w.bar()) end
	w.click(w.card(w.k[1]))
	if w.tools() ~= "size less sizeIs more" then bad("chosen, the toolbar has " .. w.tools()) end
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
	w.press("allMore")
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
		w.press("column")
		local p = clear("turned into a column")
		if not p.upright then bad("it does not stand") end
		if n == 12 and p.lines ~= 2 then bad("twelve cards stand on " .. p.lines .. " lines") end
		w.press("row")
		whole("and back")
		w.M.Undo()
		w.M.Undo()
		local x, y = w.side("g:" .. w.G.placed[1].keys[1], "bottom")
		w.drag(x, y, x, y - 700)
		if not clear("drawn by its foot").upright then bad("drawn far down it is no column") end
		-- One of the player's own beside the edge, laid down.
		again({ { x = n == 5 and 560 or 500, y = 0, upright = true, keys = { unpack(w.k) } } })
		w.click(w.card(w.k[1]))
		if whole("SKIPPED").upright then w.press("row") end
		if whole("a column at the edge laid down").upright then bad("it still stands") end
		-- Put half off the screen, it is where the player wants it.
		if n > 5 then return end
		again({ { x = 690, y = 0, upright = true, size = 40, keys = { unpack(w.k, 1, 3) } } })
		w.click(w.G.at[w.k[1]].x - 10, w.G.at[w.k[1]].y)
		w.press("row")
		if w.G.placed[w.G.at[w.k[1]].group].x ~= 690 then bad("one put half off the screen was pulled in") end
	end)
end

---------------------------------------------------------------------------
-- the look: one light, the toolbar beside the thing, what is held (MoveStyle.lua,
-- MoveArt.lua, MoveTools.lua)
---------------------------------------------------------------------------

local function column(k)
	return { { x = 300, y = 0, size = 37, gap = 30, upright = true, keys = { k[1], k[2], k[3], k[4] } }, { x = -400, y = 0, size = 40, keys = { k[5] } } }
end
local function over(a, b) return math.min(a[2], b[2]) - math.max(a[1], b[1]) > 0.01 and math.min(a[4], b[4]) - math.max(a[3], b[3]) > 0.01 end
-- Where a part of the toolbar is on the screen, from its plate's place and its own.
local function partAt(w, key)
	local b, part = w.M.ToolsBox(), w.M.BarPart(key)
	return b[1] + part.points[1][4] + part:GetWidth() / 2, (b[3] + b[4]) / 2
end

run("the toolbar stays under a hand that is on it, and only then goes to where it belongs", { groups = column }, function(w, bad)
	w.click(w.card(w.k[2]))
	for _, key in ipairs({ "wider", "column", "row", "column" }) do
		local x, y = partAt(w, key)
		w.to(x, y)
		for i = 1, key == "wider" and 20 or 1 do
			local gap, shape = w.G.placed[1].gap, w.M.Chosen().shape
			local nx, ny = partAt(w, key)
			if nx ~= x or ny ~= y then return bad(("press %d of %s: it went from %d, %d to %d, %d"):format(i, key, x, y, nx, ny)) end
			w.press(key)
			if key == "wider" and gap < 40 and w.G.placed[1].gap <= gap then return bad("press " .. i .. " did not land") end
			if key ~= "wider" and (key == shape) ~= (w.M.Chosen().shape == shape) then return bad(key .. " did not land") end
			w.tick(0.05)
		end
	end
	local before = w.M.ToolsBox()
	w.to(-700, 300, 0.1)
	if w.M.ToolsBox()[3] ~= before[3] then bad("it goes as soon as the hand has left") end
	w.tick(0.35)
	w.tick(0.05)
	local o, b = w.M.Outline(w.M.Chosen()), w.M.ToolsBox()
	if over(o, b) then bad("with the hand gone it lies on the group") end
end)

run("the toolbar is whole on the screen and covers no piece where a side is free", { groups = column, sw = 1024, sh = 768 }, function(w, bad)
	local function clear(what)
		local b = w.M.ToolsBox()
		if not b then return bad(what .. ": there is none") end
		if b[1] < -512 or b[2] > 512 or b[3] < -384 or b[4] > 384 then bad(("%s: it stands at %d to %d, %d to %d"):format(what, b[1], b[2], b[3], b[4])) end
		for _, p in ipairs(w.M.Pieces()) do if over(b, p.box) then bad(what .. ": it lies on " .. p.id) end end
		local bar = w.M.BarBox()
		if bar and over(b, bar) then bad(what .. ": it lies on the top bar") end
	end
	for _, at in ipairs({ { 0, 0 }, { 440, 150 }, { -400, 150 }, { 440, -150 }, { -400, -180 } }) do
		w.m.groups[1].x, w.m.groups[1].y = at[1], at[2]
		w.m.groups[2].x, w.m.groups[2].y = at[1] == 0 and -300 or 0, -at[2]
		w.ns.Moments.Place()
		w.click(500, -380)
		w.click(w.card(w.k[2]))
		w.to(500, 380)
		w.tick(0.4)
		w.tick(0.05)
		clear("a column at " .. at[1] .. ", " .. at[2])
		-- Under it where there is room, slid along to stay on the screen.
		if at[2] > 0 and w.M.ToolsBox()[4] > w.M.Outline(w.M.Chosen())[3] then bad("it is not under a column at " .. at[1] .. ", " .. at[2]) end
		-- One card of it: beside the group, never on a card of it.
		w.click(w.tag(w.k[2]))
		w.to(500, 380)
		w.tick(0.4)
		w.tick(0.05)
		if not w.M.Chosen().key then bad("SKIPPED -- no one card is chosen") end
		clear("one card of a column at " .. at[1] .. ", " .. at[2])
	end
	-- One card of a tight row.
	w.m.groups[1] = { x = 0, y = 0, size = 56, keys = { w.k[1], w.k[2], w.k[3], w.k[4] } }
	w.ns.Moments.Place()
	w.click(500, -380)
	w.click(w.tag(w.k[2]))
	clear("one card of a row")
end)

run("there is one light, on what will move, and the dark round it has no seam", { groups = column }, function(w, bad)
	local function rect(t)
		local p = t.points[1]
		return { p[4] - t:GetWidth() / 2, p[4] + t:GetWidth() / 2, p[5] - t:GetHeight() / 2, p[5] + t:GetHeight() / 2 }
	end
	local function whole(what)
		local dark = w.M.Drawn().dark
		local parts, area = { rect(dark.hole) }, 0
		for _, t in ipairs(dark.rects) do if t:IsShown() then parts[#parts + 1] = rect(t) end end
		for i, a in ipairs(parts) do
			for k = i + 1, #parts do if over(a, parts[k]) then bad(what .. ": two parts of the dark lie on each other") end end
			area = area + math.max(0, math.min(a[2], 800) - math.max(a[1], -800)) * math.max(0, math.min(a[4], 450) - math.max(a[3], -450))
		end
		if math.abs(area - 1600 * 900) > 1 then bad(what .. ": the dark leaves " .. 1600 * 900 - area) end
	end
	local function on(x, what)
		local l = w.M.Drawn().light
		if not near(l[1], x, 40) then bad(("%s: the light is at %d"):format(what, l[1])) end
		whole(what)
	end
	on(330, "as it opens")
	w.to(w.card(w.k[5]))
	on(-400, "a card pointed at")
	w.to(0, -300)
	w.tick(0.3)
	on(-400, "nothing pointed at")
	w.click(w.card(w.k[1]))
	w.to(w.card(w.k[5]))
	on(330, "another pointed at, this one chosen")
	local list = w.M.Drawn().outlines
	if #list ~= 2 or not list[1].grips or list[2].grips or list[2].fill or list[2].glow then bad("what is only pointed at has more than a thin line") end
	-- What has no corners has no handle either.
	local x, y = w.corner("g:" .. w.k[5], 1, 1)
	w.drag(x, y, x + 30, y + 30)
	if w.G.at[w.k[5]].size ~= 40 then bad("a corner that is not drawn sizes a card") end
	while w.M.CanUndo() do w.M.Undo() end
	w.click(w.card(w.k[5]))
	for _, to in ipairs({ { 780, 430 }, { -780, 430 }, { 780, -430 }, { -780, -430 } }) do
		w.hold(w.G.at[w.k[5]].x, w.G.at[w.k[5]].y, to[1], to[2])
		on(to[1], "a card in the corner")
		w.key("ESCAPE")
		w.up()
	end
end)

run("the outline has room for the tag of any card, and goes close round one card alone", { groups = column }, function(w, bad)
	local o = w.M.Outline(w.M.Find("g:" .. w.k[1]))
	for i = 1, 4 do
		w.to(w.card(w.k[i]))
		local t = w.M.TagBox(w.k[i])
		if t[1] < o[1] or t[2] > o[2] or t[3] < o[3] or t[4] > o[4] then bad("the tag of card " .. i .. " sticks out") end
	end
	w.click(w.tag(w.k[2]))
	local at = w.G.at[w.k[2]]
	o = w.M.Outline(w.M.Chosen())
	if not near(o[2] - at.x, at.cell / 2 + 6) or not near(at.y - o[3], at.cell / 2 + 6) then bad("one card's outline is not six round its icon") end
	w.to(-700, 400)
	w.tick(0.3)
	if not (w.M.Drawn().tag and w.M.Drawn().tag.on) then bad("a chosen card has not its white tag") end
	if w.G.Slot(w.k[2]).word:IsShown() then bad("the tag stands on its word") end
end)

for _, case in ipairs({ { 0, 32 }, { 0, 37 }, { 8, 32 }, { 8, 37 } }) do
	run(("in a tight group a neighbour's icon stays the neighbour's (gap %d, size %d)"):format(case[1], case[2]), { groups = function(k)
		return { { x = 0, y = 0, gap = case[1], size = case[2], keys = { k[1], k[2], k[3] } } }
	end, n = 3 }, function(w, bad)
		w.click(w.tag(w.k[2]))
		local a, at, c = w.G.at[w.k[1]], w.G.at[w.k[2]], w.G.at[w.k[3]]
		local half = at.cell / 2
		local function over_(x, y)
			w.to(x, y)
			return w.M.over or {}
		end
		for dy = -half + 1, half - 1, 3 do
			if over_(c.x - half + 1, dy).part ~= "piece" or w.M.over.key ~= w.k[3] then return bad("the edge of the card at its right is a corner of this one") end
			if over_(a.x + half - 1, dy).part ~= "piece" or w.M.over.key ~= w.k[1] then return bad("the edge of the card at its left is a corner of this one") end
		end
		-- And the corner is still sixteen deep on its own side.
		local deep = 0
		for dx = 0, half * 2 do if over_(at.x + half - dx, at.y - half - 5).part == "corner" and w.M.over.dir[1] == 1 then deep = deep + 1 end end
		if deep < 12 then bad("a corner is " .. deep .. " deep over its own card") end
		if over_(at.x + half + 3, at.y - half - 5).part ~= "corner" then bad("where the corner is drawn it is none") end
		if over_(at.x, at.y).part ~= "piece" then bad("the middle of the card is a corner") end
	end)
end

run("what is not concerned stands back, and nothing of it is left once the screen is closed", { groups = column }, function(w, bad)
	local shade = w.ns.Moments.Move.ShadeOf
	local prompt = w.ns.Prompt:GetButton()
	-- A thing of a module, which nothing else gives its alpha back.
	local thing = 1
	w.M.AddThing({ id = "@a thing", up = function() return true end, where = function() return 600, 380 end, size = function() return 60, 30 end,
		fade = function(share) thing = share end })
	w.M.Stale()
	w.tick()
	local full = w.p.alpha or 1
	if not near(shade(w.k[5]), 0.15, 0.001) or shade(w.k[1]) ~= 0 or not near(prompt:GetAlpha(), 0.85 * full, 0.001) then bad("as it opens the outlined group does not lead") end
	w.to(w.card(w.k[1]))
	if shade(w.k[5]) ~= 0 or prompt:GetAlpha() ~= full then bad("after the first pointing the others stay back") end
	w.click(w.card(w.k[1]))
	if not near(shade(w.k[5]), 0.30, 0.001) or shade(w.k[2]) ~= 0 or not near(prompt:GetAlpha(), 0.70 * full, 0.001) then bad("with a group chosen the others do not stand back") end
	w.click(w.tag(w.k[2]))
	local x, y = w.corner("c:" .. w.k[2], 1, -1)
	w.hold(x, y, x + 20, y - 20)
	if not near(shade(w.k[1]), 0.30, 0.001) or shade(w.k[2]) ~= 0 then bad("while one card is sized its group does not stand back by as much as the rest") end
	w.up()
	if not near(thing, 0.70, 0.001) then bad("a module's thing does not stand back") end
	w.ns.PromptMove.Finish()
	if shade(w.k[1]) ~= 0 or thing ~= 1 or prompt:GetAlpha() ~= full or w.G.Slot(w.k[1]).word:GetAlpha() ~= 1 then bad("something stays faint after Done") end
end)

run("a held card is a larger copy, its own face out of sight, and every way out puts it back", { groups = column }, function(w, bad)
	local Move, key = w.ns.Moments.Move, w.k[5]
	local slot = w.G.Slot(key)
	local x, y = w.card(key)
	local function back(how)
		if Move.Copied() or slot.face:GetAlpha() ~= 1 then bad(how .. ": the copy stays, or the card is not back") end
		if w.G.at[key].size ~= 40 then bad(how .. ": its size is " .. w.G.at[key].size) end
	end
	w.hold(x, y, x + 60, y - 100)
	local copy = Move.Copied()
	if not copy or not near(copy:GetWidth(), w.G.at[key].cell * 1.12, 0.01) or slot.face:GetAlpha() ~= 0 then bad("it is not a larger copy") end
	if (slot.button._scale or 1) ~= 1 or slot.button:GetWidth() ~= w.G.at[key].cell then bad("the real button is larger") end
	if not near(copy.points[1][4], x + 60) or not near(copy.points[1][5], y - 100) then bad("it is not under the hand") end
	w.up()
	w.tick()
	back("let go")
	w.hold(w.G.at[key].x, w.G.at[key].y, 0, 0)
	w.key("ESCAPE")
	w.tick()
	back("Escape")
	w.up()
	w.hold(w.G.at[key].x, w.G.at[key].y, 0, 0)
	w.ns.PromptMove.FightStarted()
	if Move.Copied() then bad("the copy is there in the fight") end
	if w.G.at[key].size ~= 40 then bad("in the fight its size is " .. w.G.at[key].size) end
	w.ns.PromptMove.FightEnded()
end)

run("the landing place has the held card's icon, and is where the card goes", { groups = column }, function(w, bad)
	local key = w.k[5]
	local x, y = w.card(key)
	local tx, ty = w.card(w.k[2])
	w.hold(x, y, tx + 4, ty - 6)
	w.tick()
	local d = w.M.Drawn()
	if d.landings ~= 1 then return bad("no landing place") end
	if d.landing.icon._texture and d.landing.icon._texture ~= w.G.Slot(key).iconFile then bad("it has another icon") end
	if w.ns.Moments.Move and not w.M.Cards().Icon(key) then bad("the card has no icon to show") end
	local px, py = d.landing.points[1][4], d.landing.points[1][5]
	w.up()
	if not near(w.G.at[key].x, px, 0.01) or not near(w.G.at[key].y, py, 0.01) then bad(("shown at %s, %s it landed at %s, %s"):format(px, py, w.G.at[key].x, w.G.at[key].y)) end
end)

run("a guide goes from the held thing to the nearest it lines up with, and says how far that is", { groups = function(k)
	return { { x = -300, y = 200, size = 40, keys = { k[1] } }, { x = -300, y = 0, size = 40, keys = { k[2] } }, { x = 200, y = -300, size = 40, keys = { k[3] } } }
end, n = 3 }, function(w, bad)
	local x, y = w.card(w.k[3])
	w.hold(x, y, -297, -250)
	local g = w.M.Drawn().gx
	if not g then return bad("no guide") end
	local held, there = w.M.Held(), w.M.Find("g:" .. w.k[2]).box
	local top = held.y + (w.M.Find("g:" .. w.k[3]).box[4] - y)
	if not g.way[1] or not near(g.way[3], top) or not near(g.way[4], there[3]) then bad(("it goes from %s to %s, not from %s to %s"):format(tostring(g.way[3]), tostring(g.way[4]), top, there[3])) end
	if g.chip.text:GetText() ~= tostring(math.floor(there[3] - top + 0.5)) then bad("it says " .. tostring(g.chip.text:GetText())) end
	-- Beside the prompt, which a card never joins: across the gap, the usual eight.
	w.to(w.M.Find("prompt").box[2] + 8 + held.piece.x - held.piece.box[1] + 2, -390)
	g = w.M.Drawn().gx
	if not g or g.way[1] or g.way[5] ~= 8 then bad("beside another it does not go across the gap of eight") end
	w.up()
	w.M.Undo()
	-- The middle of the screen: to its edge.
	w.hold(x, y, 3, -200)
	g = w.M.Drawn().gx
	if not g or g.way[2] ~= 0 or not (near(g.way[3], -450) or near(g.way[4], 450)) then bad("at the middle of the screen it does not go to the edge") end
	w.up()
end)

run("the size is large where the card's word stands, for a group beside its corner", { groups = column }, function(w, bad)
	w.click(w.tag(w.k[2]))
	local x, y = w.corner("c:" .. w.k[2], 1, -1)
	w.hold(x, y, x + 12, y - 12)
	local at, n = w.G.at[w.k[2]], w.M.Drawn().numberAt
	if not n:IsShown() or n.points[1][4] <= at.x or not near(n.points[1][5], at.y) then bad("one card's number is not at its word's place") end
	if w.G.Slot(w.k[2]).word:IsShown() then bad("it stands on the word") end
	w.up()
	w.click(w.card(w.k[1]))
	x, y = w.corner("g:" .. w.k[1], -1, 1)
	w.hold(x, y, x - 6, y + 20)
	local o = w.M.Outline(w.M.Find("g:" .. w.k[1]))
	n = w.M.Drawn().numberAt
	if not n:IsShown() or n.points[1][4] >= o[1] or not near(n.points[1][5], o[4]) then bad("a group's number is not beside its corner") end
	w.up()
end)

run("a stepper held down goes on, and Undo held is back at the start within two seconds", { groups = column }, function(w, bad)
	local b = w.M.BarPart("allMore")
	b:GetScript("OnMouseDown")(b, "LeftButton")
	w.tick(0.3)
	if w.G.at[w.k[1]].size ~= 37 then bad("it goes on before a third of a second") end
	for _ = 1, 10 do w.tick(0.05) end
	local size = w.G.at[w.k[1]].size
	if size < 41 or size > 53 then bad("half a second on they are " .. size) end
	b:GetScript("OnMouseUp")(b, "LeftButton")
	b:GetScript("OnClick")(b, "LeftButton")
	w.tick(0.5)
	if w.G.at[w.k[1]].size ~= size then bad("let go it goes on, or does it once more") end
	if #w.M.Steps().undo ~= 1 then bad("held down it is " .. #w.M.Steps().undo .. " steps of undo") end
	for i = 1, 120 do
		w.M.Checkpoint()
		w.m.groups[2].x = -400 + i
	end
	w.ns.Moments.Place()
	w.tick(0.05)
	b = w.M.BarPart("undo")
	b:GetScript("OnMouseDown")(b, "LeftButton")
	for _ = 1, 40 do w.tick(0.05) end
	if w.M.CanUndo() then bad("two seconds on there are " .. #w.M.Steps().undo .. " steps left") end
	if w.m.groups[2].x ~= -400 or w.G.at[w.k[1]].size ~= 37 then bad("it is not at the start") end
	if w.M.BarPart("undo") or w.M.BarPart("cancel") then bad("Undo or Cancel stays with nothing to undo") end
end)

run("a stepper at its end is faint, and the shape a group is in is the white one", { groups = function(k)
	return { { x = 0, y = 0, size = 112, gap = 0, keys = { k[1], k[2], k[3], k[4] } } }
end, n = 4 }, function(w, bad)
	w.click(w.card(w.k[1]))
	if not w.M.BarPart("more").off or w.M.BarPart("less").off or not w.M.BarPart("nearer").off or w.M.BarPart("wider").off then bad("a stepper at its end is not faint") end
	if w.M.BarPart("more"):GetAlpha() >= 0.5 then bad("it does not look so") end
	for _, shape in ipairs({ "block", "column", "row" }) do
		w.press(shape)
		for _, each in ipairs({ "column", "block", "row" }) do
			if w.M.BarPart(each).on ~= (each == shape) then bad("as a " .. shape .. " " .. each .. " is wrong") end
		end
	end
	w.press("block")
	if w.M.Find("g:" .. w.k[1]).across ~= 2 then bad("four cards are no two by two") end
end)

run("a bar with no room for its words keeps the pictures, and a toolbar with none leaves out the gap", { groups = column, sw = 540, sh = 500 }, function(w, bad)
	if w.M.Bar():GetWidth() > 540 - 72 then bad("the bar is " .. w.M.Bar():GetWidth() .. " wide") end
	if w.M.BarPart("snap").label:IsShown() or w.M.BarPart("snap").tip ~= "Snap" then bad("Snap keeps its word, or says it nowhere") end
	w.m.groups[1].size, w.m.groups[1].sizes = 48, { [w.k[1]] = 60 }
	w.ns.Moments.Place()
	w.click(w.card(w.k[2]))
	local b = w.M.ToolsBox()
	if not b or b[1] < -270 or b[2] > 270 then bad("the toolbar leaves the screen") end
	if not w.M.BarPart("more") then bad("it lost the size") end
end)

run("every colour of the move screen is in the one table", {}, function(w, bad)
	for _, name in ipairs({ "Move", "MoveArt", "MoveBar", "MoveTools" }) do
		local f = assert(io.open(dir .. "/Prompt/" .. name .. ".lua", "rb"))
		local text = f:read("*a")
		f:close()
		for call, args in text:gmatch("(Set%a*Colo?r%a*)(%b())") do
			if args:find("%d%.%d") then bad(name .. ".lua: " .. call .. args) end
		end
		if text:find("{ 0%.%d+, 0%.%d+, 0%.%d+") then bad(name .. ".lua has a colour of its own") end
	end
	for _, key in ipairs({ "panel", "raised", "pressed", "golden", "bright", "chip" }) do
		if type(w.M.STYLE[key]) ~= "table" then bad("the table has no " .. key) end
	end
end)
