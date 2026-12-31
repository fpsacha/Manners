-- How the move screen moves, sounds and answers (Prompt/MoveMotion.lua, and what MoveArt.lua,
-- MoveBar.lua, MoveTools.lua and Modules/Combat/Placement.lua make of it): nothing lags behind
-- the hand, nothing runs on, a fight ends all of it at once, and a new player is told once.
--
-- Every scenario name starts with "move-motion: ".

local dir, H = ...
local run = dofile(dir .. "/tests/move_run.lua")(dir, H, "move-motion: ")

local function near(a, b, by) return a ~= nil and b ~= nil and math.abs(a - b) <= (by or 0.11) end

local FRAME = 1 / 60

-- A line of three at 0, 100, a line of two at -400, 0 and one alone at 300, -200.
local function three(k)
	return { { x = 0, y = 100, size = 50, keys = { k[1], k[2], k[3] } }, { x = -400, y = 0, size = 40, gap = 20, keys = { k[4], k[5] } },
		{ x = 300, y = -200, size = 40, keys = { k[6] } } }
end
local THREE = { n = 6, groups = three }

-- With more in the options than THREE has.
local function with(more)
	local o = { n = 6, groups = three }
	for name, value in pairs(more) do o[name] = value end
	return o
end

-- Where a card is drawn, from the middle of the screen: its group's frame and its own place.
local function drawn(w, key)
	local at = w.G.at[key]
	local f, b = w.G.Frame(at.group), w.G.Button(key)
	return f.points[1][4] + b.points[1][4], f.points[1][5] + b.points[1][5]
end
local function frames(w, seconds)
	for _ = 1, math.floor(seconds / FRAME + 0.5) do w.tick(FRAME) end
end
-- From where it is pressed to another point, in frames, and still held.
local function carry(w, x, y, tox, toy)
	w.down(x, y)
	for i = 1, 10 do w.to(x + (tox - x) * i / 10, y + (toy - y) * i / 10, FRAME) end
end

run("with nothing on its way nothing is drawn and nothing runs", THREE, function(w, bad)
	w.settle()
	if w.M.Motions() ~= 0 then bad(w.M.Motions() .. " motions never end after the opening") end
	local painted, paint = 0, w.M.PaintArt
	w.M.PaintArt = function(...)
		painted = painted + 1
		return paint(...)
	end
	frames(w, 0.5)
	if painted ~= 0 then bad("with the hand still it is drawn " .. painted .. " times") end
	-- After anything the hand does it is still again within a third of a second (the toolbar
	-- and the bars wait a moment before they come).
	w.click(w.card(w.k[2]))
	w.press("wider")
	w.drag(0, 100, 60, 60)
	frames(w, 0.45)
	if w.M.Motions() ~= 0 then bad(w.M.Motions() .. " motions go on after a drop") end
	painted = 0
	frames(w, 0.2)
	if painted ~= 0 then bad("after a drop it goes on being drawn") end
	w.M.PaintArt = paint
end)

run("what the hand holds is where the pointer is, in the same frame", { n = 6, groups = three, snap = false }, function(w, bad)
	-- A group: from the first frame.
	local x, y = w.card(w.k[2])
	w.down(x, y)
	for _, to in ipairs({ { 5, 0 }, { 90, -33 }, { 240, -160 }, { 30, 12 } }) do
		w.to(x + to[1], y + to[2], FRAME)
		local gx, gy = drawn(w, w.k[2])
		if not near(gx, x + to[1]) or not near(gy, y + to[2]) then return bad(("the hand is at %d, %d, the card at %d, %d"):format(x + to[1], y + to[2], gx, gy)) end
		local o = w.M.Drawn().drawn[1].points[1]
		if not near(o[4], x + to[1] - (x - 0), 40) then bad("the outline is behind the hand") end
	end
	w.key("ESCAPE")
	w.up()
	w.settle()
	-- One card slides under the hand in a tenth of a second, and is at the hand from then on.
	local tx, ty = w.tag(w.k[4])
	w.down(tx, ty)
	w.to(tx - 100, ty - 100, FRAME)
	local copy = w.ns.Moments.Move.Copied
	if not copy() then return bad("nothing is held") end
	local small = copy():GetWidth()
	frames(w, 0.12)
	local dx, dy = copy().points[1][4] - w.x, copy().points[1][5] - w.y
	if copy():GetWidth() <= small or not near(copy():GetWidth(), w.G.at[w.k[4]].cell * 1.12, 0.01) then bad("it does not grow as it is picked up") end
	for _, to in ipairs({ { 200, -300 }, { -650, 120 }, { 10, 10 } }) do
		w.to(to[1], to[2], FRAME)
		if not near(copy().points[1][4], to[1] + dx) or not near(copy().points[1][5], to[2] + dy) then bad("the held card is behind the hand") end
	end
	w.up()
end)

run("cards step aside on the way of a held one, and a press takes one where it is seen", THREE, function(w, bad)
	local c = w.k[3]
	local home = w.G.at[c].x
	local x, y = w.card(w.k[6])
	carry(w, x, y, w.G.at[w.k[2]].x + 10, 100)
	frames(w, 0.10)
	-- The gap begins to open.
	local from = drawn(w, c)
	frames(w, 0.05)
	local mid = drawn(w, c)
	frames(w, 0.2)
	local to = drawn(w, c)
	if not (mid > home and mid < to and from <= mid) then bad(("it went %s, %s, %s from %s"):format(from, mid, to, home)) end
	w.key("ESCAPE")
	w.up()
	w.settle()
	if not near(drawn(w, c), home) then bad("it does not close up again") end
	-- Undo sends the cards back; one is taken in the middle of its way.
	w.drag(0, 100, 0, -100)
	w.settle()
	w.M.Undo()
	w.tick(FRAME)
	frames(w, 0.05)
	local sx, sy = drawn(w, c)
	if near(sy, 100, 1) or near(sy, -100, 1) then return bad("SKIPPED -- it is not on its way, at " .. sy) end
	w.x, w.y = sx, sy
	w.M.Glass():GetScript("OnMouseDown")(w.M.Glass(), "LeftButton")
	if (w.M.over or {}).key ~= c then bad("a press where a card is seen on its way does not take it") end
	w.up()
end)

run("undo, a shape and a size send all cards together, and the outline goes with them", THREE, function(w, bad)
	w.click(w.card(w.k[1]))
	w.settle()
	local before = {}
	for i = 1, 3 do before[i] = { drawn(w, w.k[i]) } end
	w.press("column")
	frames(w, 0.10)
	local far = {}
	for i = 1, 3, 2 do
		local x = drawn(w, w.k[i])
		far[i] = (x - before[i][1]) / (w.G.at[w.k[i]].x - before[i][1])
		if far[i] <= 0.1 or far[i] >= 0.9 then bad("half way through card " .. i .. " is " .. far[i] .. " of the way") end
	end
	if not near(far[1], far[3], 0.01) then bad("they do not travel together") end
	local o, last = w.M.Drawn().drawn[1], w.M.Outline(w.M.Chosen())
	if near(o:GetHeight(), last[4] - last[3], 2) then bad("the outline is there before the cards") end
	frames(w, 0.15)
	if not near(o:GetHeight(), last[4] - last[3]) then bad("the outline does not arrive") end
	if not near(drawn(w, w.k[1]), w.G.at[w.k[1]].x) then bad("the cards do not arrive") end
	w.M.Undo()
	w.tick(FRAME)
	if near(drawn(w, w.k[1]), before[1][1], 1) then bad("undo is a jump") end
	frames(w, 0.25)
	if not near(drawn(w, w.k[1]), before[1][1]) then bad("undo does not arrive") end
end)

run("let go in a place it flies there and is crossed by one light, let go alone by none", THREE, function(w, bad)
	local key, Move = w.k[6], w.ns.Moments.Move
	local slot = w.G.Slot(key)
	local x, y = w.card(key)
	carry(w, x, y, w.G.at[w.k[2]].x + 14, 88)
	frames(w, 0.2)
	local land = w.M.Drawn().landing
	if not land then return bad("SKIPPED -- it lands nowhere") end
	w.up()
	w.tick(FRAME)
	local copy = Move.Copied()
	if not copy or slot.face:GetAlpha() ~= 0 then return bad("it is there at once") end
	local at = w.G.at[key]
	if near(copy.points[1][4], at.x) then bad("it does not fly") end
	if not near(land.points[1][4], at.x) then bad("SKIPPED -- it landed elsewhere") end
	local most, shone = 0, false
	for _ = 1, 40 do
		w.tick(FRAME)
		local n = w.M.Drawn().shines
		if n > 0 and Move.Copied() then bad("the light is there before the card") end
		shone, most = shone or n > 0, math.max(most, n)
	end
	-- The card and its group, once.
	if most ~= 2 then bad(most .. " lights cross it") end
	if Move.Copied() or slot.face:GetAlpha() ~= 1 or w.M.Drawn().shines ~= 0 then bad("something of it stays") end
	w.M.Undo()
	w.settle()
	x, y = w.card(key)
	carry(w, x, y, x - 60, y - 60)
	w.up()
	for _ = 1, 40 do
		w.tick(FRAME)
		if w.M.Drawn().shines > 0 then return bad("one let go alone has a light too") end
	end
	if Move.Copied() then bad("the copy stays") end
end)

run("Escape sends what is held back from where the hand has it", { n = 6, groups = three, snap = false }, function(w, bad)
	local x, y = w.card(w.k[1])
	carry(w, x, y, x + 200, y + 150)
	w.key("ESCAPE")
	w.tick(FRAME)
	local gx = drawn(w, w.k[1])
	if gx < x + 120 or gx > x + 200 then bad("a group begins its way back at " .. gx) end
	w.up()
	frames(w, 0.25)
	if not near(drawn(w, w.k[1]), x) or w.M.CanUndo() then bad("it is not back") end
	x, y = w.tag(w.k[4])
	local home = w.card(w.k[4])
	carry(w, x, y, x + 200, y - 150)
	frames(w, 0.1)
	w.key("ESCAPE")
	w.tick(FRAME)
	local copy = w.ns.Moments.Move.Copied()
	if not copy or copy.points[1][4] < home + 120 then bad("one card does not fly back from the hand") end
	w.up()
	frames(w, 0.25)
	if w.ns.Moments.Move.Copied() or w.G.Slot(w.k[4]).face:GetAlpha() ~= 1 then bad("it does not arrive") end
end)

run("with calm effects chosen nothing travels, and nothing is lost", with({ before = function(ns) ns.db.profile.prompt.effects = "calm" end }), function(w, bad)
	w.tick(FRAME)
	local x, y = drawn(w, w.k[1])
	if not near(x, w.G.at[w.k[1]].x) or not near(y, w.G.at[w.k[1]].y) then bad("the cards come up from below") end
	frames(w, 0.1)
	if w.M.Motions() ~= 0 then bad("the opening goes on after a fade") end
	w.click(w.card(w.k[1]))
	w.press("column")
	w.tick(FRAME)
	if not near(drawn(w, w.k[1]), w.G.at[w.k[1]].x) then bad("a shape travels") end
	local o, want = w.M.Drawn().drawn[1], w.M.Outline(w.M.Chosen())
	if not near(o:GetHeight(), want[4] - want[3]) then bad("the outline travels") end
	w.press("undo")
	x, y = w.card(w.k[6])
	carry(w, x, y, w.G.at[w.k[2]].x + 14, 88)
	frames(w, 0.2)
	if not near(w.ns.Moments.Move.Copied():GetWidth(), w.G.at[w.k[6]].cell * 1.12, 0.01) then bad("it is not seen to be held") end
	w.up()
	w.tick(FRAME)
	if w.ns.Moments.Move.Copied() then bad("it flies") end
	for _ = 1, 30 do
		w.tick(FRAME)
		if w.M.Drawn().shines > 0 then return bad("a light crosses it") end
	end
	if w.G.Of(w.k[6]) ~= w.G.Of(w.k[1]) then bad("SKIPPED -- it did not land") end
end)

run("the bars leave as a drag begins and are back a moment after the drop, the bar from the edge", THREE, function(w, bad)
	w.settle()
	w.click(w.card(w.k[1]))
	w.settle()
	local bar, tools = w.M.Bar(), w.M.Tools()
	if bar:GetAlpha() ~= 1 or tools:GetAlpha() ~= 1 then bad("they are not all there") end
	local place = bar.points[1][5]
	w.down(0, 100)
	w.to(20, 100, FRAME)
	w.to(60, 100, 0.05)
	if not (bar:IsShown() and bar:GetAlpha() < 1 and bar.points[1][5] > place) or not (tools:GetAlpha() < 1) then bad("they do not leave, they vanish") end
	w.to(90, 100, 0.08)
	if bar:IsShown() or tools:IsShown() then bad("they are there still") end
	w.up()
	w.tick(0.1)
	if bar:GetAlpha() ~= 0 then bad("the bar is back before a sixth of a second") end
	w.tick(0.1)
	if bar:GetAlpha() <= 0 or bar:GetAlpha() >= 1 or bar.points[1][5] <= place then bad("it does not come back from the edge") end
	w.settle()
	if bar:GetAlpha() ~= 1 or bar.points[1][5] ~= place or tools:GetAlpha() ~= 1 then bad("they do not come back") end
end)

run("the toolbar comes after the choice, glides where it belongs, and stops under a hand that comes onto it", THREE, function(w, bad)
	w.settle()
	w.click(w.card(w.k[1]))
	w.tick(0.05)
	local tools = w.M.Tools()
	if tools:GetAlpha() ~= 0 then bad("it is there at once") end
	w.settle()
	local under = w.M.ToolsBox()
	-- The group goes up by the arrows, and the toolbar after it.
	for _ = 1, 60 do w.key("UP") end
	w.tick(FRAME)
	w.tick(0.05)
	local y = tools.points[1][5]
	local want = w.M.ToolsBox()
	want = (want[3] + want[4]) / 2
	if near(y, want, 1) or near(y, (under[3] + under[4]) / 2, 0.5) then bad("it does not glide: " .. y .. " of " .. want) end
	-- The pointer comes onto it on its way.
	w.to((under[1] + under[2]) / 2, y, FRAME)
	local there = tools.points[1][5]
	if not near(there, y, 6) then bad("it jumps from under the hand, from " .. y .. " to " .. there) end
	for _ = 1, 10 do w.tick(FRAME) end
	if not near(tools.points[1][5], there, 0.01) then bad("it slips from under the hand") end
	w.to(700, 400, 0.31)
	w.settle()
	if not near(tools.points[1][5], want, 0.5) then bad("it does not go where it belongs in the end") end
end)

run("the light rests, then travels, and the outline from one thing to the next", THREE, function(w, bad)
	w.settle()
	w.to(w.card(w.k[2]))
	w.settle()
	w.x, w.y = w.card(w.k[4])
	w.tick(0.05)
	w.tick(0.05)
	local o = w.M.Drawn().drawn[1]
	local x = o.points[1][4]
	if x < -380 or x > -20 then bad("the outline is there at once, or not on its way: " .. x) end
	w.settle()
	if not near(o.points[1][4], (w.M.Outline(w.M.Pointed())[1] + w.M.Outline(w.M.Pointed())[2]) / 2) then bad("it does not arrive") end
	-- Nothing pointed at: it fades where it stood.
	w.to(500, 300, 0.05)
	w.tick(0.2)
	w.tick(FRAME)
	if #w.M.Drawn().outlines ~= 0 then bad("SKIPPED -- something is outlined") end
	if not o:IsShown() or o:GetAlpha() >= 1 then bad("the outline vanishes") end
	w.settle()
	if o:IsShown() then bad("the outline stays") end
end)

-- As it opens.
for _, n in ipairs({ 1, 5, 16 }) do
	run("the cards are up within a third of a second, however many, and any can be taken at once (" .. n .. ")",
		{ n = math.min(n, 12), others = n == 16, before = function() end }, function(w, bad)
		local keys = {}
		for key in pairs(w.G.at) do keys[#keys + 1] = key end
		if #keys ~= n then return bad("SKIPPED -- there are " .. #keys) end
		local function face(key) return w.G.Slot(key) and w.G.Slot(key).face or w.ns.Moments.Move.FaceOf(key) end
		w.x, w.y = 700, -400
		w.tick(FRAME)
		local low = 0
		for _, key in ipairs(keys) do if face(key):GetAlpha() < 1 then low = low + 1 end end
		if low ~= n then bad("only " .. low .. " of them come") end
		frames(w, 0.35)
		for _, key in ipairs(keys) do
			if face(key):GetAlpha() ~= 1 then bad(key .. " is not up yet") end
			if w.G.Slot(key) and not near(select(2, drawn(w, key)), w.G.at[key].y) then bad(key .. " is not at its place") end
		end
		w.ns.PromptMove.Finish()
		w.ns.PromptMove.Begin()
		-- Taken in the first frame.
		local x, y = w.card(w.k[1])
		w.x, w.y = x, y
		w.M.Glass():GetScript("OnMouseDown")(w.M.Glass(), "LeftButton")
		w.to(x + 40, y + 200, FRAME)
		w.to(x + 40, y + 200, FRAME)
		if not w.M.Held() then bad("in the first frame nothing can be taken") end
		w.up()
		w.settle()
		for _, key in ipairs(keys) do
			if face(key):GetAlpha() ~= 1 then bad(key .. " stays faint") end
			if w.G.Slot(key) and not near(select(2, drawn(w, key)), w.G.at[key].y) then bad(key .. " stays low") end
		end
	end)
end

run("a new player is told once that it can be dragged, until the first drag", THREE, function(w, bad)
	local known = w.ns.db.global
	w.settle()
	if w.M.Drawn().pill ~= "Drag it anywhere" then bad("nothing is said on the first visit: " .. tostring(w.M.Drawn().pill)) end
	w.click(w.card(w.k[4]))
	w.settle()
	if w.M.CanUndo() or w.M.Drawn().pill ~= "Drag it anywhere" then bad("a click ends it, or is a step") end
	w.click(w.card(w.k[1]))
	local cx, cy = w.corner("g:" .. w.k[1], 1, 1)
	w.hold(cx, cy, cx + 8, cy + 3)
	if w.M.Drawn().pill then bad("it is there while a corner is held") end
	w.key("ESCAPE")
	w.up()
	w.down(0, 100)
	w.to(80, 100)
	if w.M.Drawn().pill then bad("it is there while something is held") end
	w.up()
	w.settle()
	if w.M.Drawn().pill == "Drag it anywhere" or known.moveSeen ~= true then bad("it is there after the first drag") end
	w.ns.PromptMove.Finish()
	w.ns.PromptMove.Begin()
	w.to(700, -400)
	w.settle()
	if w.M.Drawn().pill then bad("the next visit says it again") end
end)

run("the line to a new player covers no piece, whatever stands over the group", with({ groups = function(k)
	return { { x = 0, y = 100, size = 50, keys = { k[1], k[2], k[3] } }, { x = 0, y = 190, size = 40, keys = { k[4], k[5] } }, { x = 300, y = -200, size = 40, keys = { k[6] } } }
end }), function(w, bad)
	w.settle()
	local n = w.M.Drawn().pillAt
	local b = { n.points[1][4] - n:GetWidth() / 2, n.points[1][4] + n:GetWidth() / 2, n.points[1][5] - n:GetHeight() / 2, n.points[1][5] + n:GetHeight() / 2 }
	if not n:IsShown() then return bad("SKIPPED -- nothing is said") end
	for _, p in ipairs(w.M.Pieces()) do
		if p.box[1] < b[2] and p.box[2] > b[1] and p.box[3] < b[4] and p.box[4] > b[3] then bad("it lies on " .. p.id) end
	end
end)

run("the first line goes for good when the screen was ended twice without a drag", THREE, function(w, bad)
	for visit = 1, 3 do
		w.settle()
		local said = w.M.Drawn().pill ~= nil
		if said ~= (visit < 3) then bad("visit " .. visit .. ": " .. tostring(said)) end
		w.ns.PromptMove.Finish()
		w.ns.PromptMove.Begin()
	end
end)

run("after the first drag of a group one line says that the tag takes one card, once ever", THREE, function(w, bad)
	w.settle()
	w.drag(0, 100, 80, 100)
	w.to(w.card(w.k[2]))
	w.settle()
	if w.M.Drawn().pill ~= "Drag this for one card" then bad("nothing is said by the tag: " .. tostring(w.M.Drawn().pill)) end
	w.click(500, 300)
	w.to(w.card(w.k[2]))
	w.settle()
	if w.M.Drawn().pill then bad("it is said again after a press") end
	w.drag(80, 100, 0, 100)
	w.to(w.card(w.k[2]))
	w.settle()
	if w.M.Drawn().pill or w.ns.db.global.moveOne ~= true then bad("it is said again after the next drag") end
end)

run("a click on a card of the chosen group chooses that card, between the cards the group", THREE, function(w, bad)
	local b = w.k[2]
	w.click(w.card(b))
	if (w.M.Chosen() or {}).id ~= "g:" .. w.k[1] then bad("the first click does not choose the group") end
	w.click(w.card(b))
	if (w.M.Chosen() or {}).id ~= "c:" .. b then bad("the second does not choose the card: " .. tostring((w.M.Chosen() or {}).id)) end
	w.press("more")
	if w.G.at[b].size ~= 52 or w.G.at[w.k[1]].size ~= 50 then bad("it is not that card that is sized") end
	local x, y = w.card(b)
	w.drag(x, y, x, y - 200)
	if w.G.Of(b) == w.G.Of(w.k[1]) or w.G.at[b].size ~= 52 then bad("its drag does not take it out as big as it is") end
	w.M.Undo()
	-- Sized by hand, it takes that along into another group, and is shown as big where it lands.
	w.settle()
	x, y = w.tag(b)
	carry(w, x, y, w.G.at[w.k[4]].x + 20, 4)
	frames(w, 0.3)
	local land = w.M.Drawn().landing
	if not land or not near(land:GetWidth(), w.G.at[b].cell) then bad("its landing place is as big as another card") end
	w.up()
	if w.G.at[b].size ~= 52 or w.G.Of(b) ~= w.G.Of(w.k[4]) then bad("in the other group it is " .. w.G.at[b].size) end
	w.M.Undo()
	w.click(500, 300)
	w.click(w.card(w.k[1]))
	w.click(w.card(w.k[1]))
	w.click((w.G.at[w.k[2]].x + w.G.at[w.k[3]].x) / 2, w.G.at[w.k[1]].y)
	if (w.M.Chosen() or {}).id ~= "g:" .. w.k[1] then bad("between the cards it is not the group again: " .. tostring((w.M.Chosen() or {}).id)) end
end)

run("the wheel over a number is its two buttons, and over the rest of a bar nothing", THREE, function(w, bad)
	w.click(w.card(w.k[1]))
	w.settle()
	local function wheel(f, x, by)
		w.x, w.y = x, 0
		f:GetScript("OnMouseWheel")(f, by)
	end
	local bar, tools = w.M.Bar(), w.M.Tools()
	local left = -bar:GetWidth() / 2
	wheel(bar, left + w.M.BarPart("allIs").from + 20, 1)
	if w.G.at[w.k[1]].size ~= 52 then bad("over the number of the bar all cards are " .. w.G.at[w.k[1]].size) end
	wheel(bar, left + w.M.BarPart("done").from + 20, 1)
	if w.G.at[w.k[1]].size ~= 52 then bad("over Done it sizes the cards") end
	local from = w.M.ToolsBox()[1]
	wheel(tools, from + w.M.BarPart("gapIs").from + 10, 1)
	if w.G.placed[1].gap ~= 10 then bad("over the gap it is " .. w.G.placed[1].gap) end
	wheel(tools, from + w.M.BarPart("sizeIs").from + 10, -1)
	if w.G.at[w.k[1]].size ~= 50 then bad("over the size it is " .. w.G.at[w.k[1]].size) end
	wheel(tools, from + 4, 1)
	if w.G.at[w.k[1]].size ~= 50 or w.G.placed[1].gap ~= 10 then bad("over a word it does something") end
end)

run("a shape pointed at draws the outline the group would have, and makes it so", THREE, function(w, bad)
	w.click(w.card(w.k[1]))
	w.settle()
	local b, n = w.M.BarPart("column"), #w.M.Drawn().outlines
	local function shown()
		local c = 0
		for _, o in ipairs(w.M.Drawn().drawn) do if o:IsShown() then c = c + 1 end end
		return c
	end
	b:GetScript("OnEnter")(b)
	w.tick()
	if shown() ~= n + 1 then return bad("no outline of what it would be") end
	local o = w.M.Drawn().drawn[n + 1]
	local want = { o:GetWidth(), o:GetHeight() }
	if want[2] <= want[1] then bad("it is not a column's") end
	w.press("column")
	w.settle()
	if shown() ~= n then bad("it stays once the group is a column") end
	local now = w.M.Outline(w.M.Chosen())
	if not near(now[2] - now[1], want[1], 1) or not near(now[4] - now[3], want[2], 1) then bad("the group is not as it was drawn") end
	b = w.M.BarPart("row")
	b:GetScript("OnEnter")(b)
	b:GetScript("OnLeave")(b)
	w.tick()
	if shown() ~= n then bad("it stays with the pointer gone") end
end)

run("what can go no further says so, and is no step", with({ groups = function(k)
	return { { x = 0, y = 100, size = 112, gap = 0, keys = { k[1], k[2], k[3] } }, { x = -400, y = 0, size = 112, keys = { k[4], k[5], k[6] } } }
end }), function(w, bad)
	w.click(w.card(w.k[1]))
	w.settle()
	for _, case in ipairs({ { "more", "sizeIs" }, { "nearer", "gapIs" }, { "allMore", "allIs" } }) do
		local part = w.M.BarPart(case[2])
		local rest, far = part.points[1][4], 0
		w.press(case[1])
		for _ = 1, 20 do
			w.tick(FRAME)
			far = math.max(far, math.abs(part.points[1][4] - rest))
		end
		if far < 1 or far > 3.1 then bad(case[1] .. " at its end moves its number by " .. far) end
		if part.points[1][4] ~= rest then bad(case[2] .. " does not come to rest") end
	end
	if w.M.CanUndo() then bad("one of them is a step") end
	-- A chosen card with no neighbour that way.
	w.click(w.card(w.k[2]))
	w.settle()
	local o = w.M.Drawn().drawn[1]
	local rest, far = o.points[1][4], 0
	w.key("UP")
	for _ = 1, 20 do
		w.tick(FRAME)
		far = math.max(far, math.abs(o.points[1][4] - rest))
	end
	if far < 1 or w.M.CanUndo() then bad("an arrow with nowhere to go says nothing") end
	-- And one that does something is answered by its number.
	local size = w.M.BarPart("sizeIs")
	w.press("less")
	w.tick(FRAME)
	if size._fontSize and size._fontSize <= w.M.STYLE.number[1] then bad("a number that changed is not seen to") end
end)

-- What the client was asked to play, and to draw at the pointer.
local heard, cursors, was
local NAMES = { "IG_MAINMENU_OPEN", "IG_MAINMENU_CLOSE", "UI_CURSOR_PICKUP_OBJECT", "IG_ABILITY_ICON_DROP", "U_CHAT_SCROLL_BUTTON",
	"IG_MAINMENU_OPTION_CHECKBOX_ON", "IG_MAINMENU_OPTION_CHECKBOX_OFF" }
local function listen(without)
	return function()
		heard, cursors, was = {}, {}, {}
		for _, name in ipairs({ "PlaySound", "SOUNDKIT", "SetCursor", "ResetCursor" }) do was[name] = rawget(_G, name) or false end
		local kits = {}
		for i, name in ipairs(NAMES) do if name ~= without then kits[name] = i end end
		rawset(_G, "SOUNDKIT", without ~= "all" and kits or nil)
		rawset(_G, "PlaySound", function(id, channel) heard[#heard + 1] = tostring(NAMES[id]) .. " " .. tostring(channel) end)
		rawset(_G, "SetCursor", function(file) cursors[#cursors + 1] = file end)
		rawset(_G, "ResetCursor", function() cursors[#cursors + 1] = "reset" end)
	end
end
local function quiet() for name, value in pairs(was or {}) do rawset(_G, name, value or nil) end end
local function sounds()
	local out = table.concat(heard, ", "):gsub(" SFX", "")
	heard = {}
	return out
end

run("each thing done is heard once, pointing never, and a client without the sound is silent", with({ before = listen(), after = quiet, snap = false }), function(w, bad)
	local function is(want, what)
		local got = sounds()
		if got ~= want then bad(what .. " sounds: " .. got) end
	end
	is("IG_MAINMENU_OPEN", "opening")
	w.to(w.card(w.k[1]))
	w.to(w.card(w.k[4]))
	w.settle()
	is("", "pointing")
	w.drag(0, 100, 60, 160)
	is("UI_CURSOR_PICKUP_OBJECT, IG_ABILITY_ICON_DROP", "a drag")
	w.press("snap")
	w.press("snap")
	is("IG_MAINMENU_OPTION_CHECKBOX_ON, IG_MAINMENU_OPTION_CHECKBOX_OFF", "Snap")
	w.click(w.card(w.k[2]))
	w.press("more")
	w.press("more")
	is("U_CHAT_SCROLL_BUTTON", "two presses within a tenth of a second")
	Mock.advance(0.2)
	w.press("more")
	is("U_CHAT_SCROLL_BUTTON", "a press after that")
	w.press("try")
	w.click(0, 0)
	is("", "Try it")
	w.ns.PromptMove.Finish()
	is("IG_MAINMENU_CLOSE", "Done")
	w.ns.PromptMove.Begin()
	sounds()
	w.ns.PromptMove.FightStarted()
	Mock.inCombat = true
	w.M.Sound("drop")
	Mock.inCombat = false
	is("", "a fight")
	w.ns.PromptMove.FightEnded()
end)

run("where a client has no sound of that name the next is taken, or none", with({ before = listen("UI_CURSOR_PICKUP_OBJECT"), after = quiet, snap = false }), function(w, bad)
	sounds()
	w.hold(0, 100, 60, 160)
	if sounds() ~= "IG_MAINMENU_OPTION_CHECKBOX_ON" then bad("picking up has no other sound") end
	w.up()
	rawset(_G, "SOUNDKIT", nil)
	sounds()
	w.drag(60, 160, 0, 100)
	if sounds() ~= "" then bad("it plays something no client named") end
end)

run("the pointer is arrows while something is dragged, and the client's own again on every way out", with({ before = listen(), after = quiet }), function(w, bad)
	local function over(how, out)
		w.settle()
		cursors = {}
		w.hold(w.G.at[w.k[1]].x, w.G.at[w.k[1]].y, w.G.at[w.k[1]].x + 70, 200)
		if #cursors ~= 1 or not cursors[1]:find("Move") then bad(how .. ": SKIPPED -- " .. table.concat(cursors, ", ")) end
		out()
		if cursors[#cursors] ~= "reset" or #cursors ~= 2 then bad(how .. " leaves the arrows: " .. table.concat(cursors, ", ")) end
	end
	over("letting go", function() w.up() end)
	over("Escape", function() w.key("ESCAPE") w.up() end)
	over("Done", function() w.ns.PromptMove.Finish() end)
	w.ns.PromptMove.Begin()
	over("a fight", function() w.ns.PromptMove.FightStarted() end)
	w.ns.PromptMove.FightEnded()
end)

-- A fight at the worst moment of each motion: before its lockdown everything is at its end.
local MOMENTS = {
	["the opening"] = function(w)
		w.ns.PromptMove.Finish()
		w.ns.PromptMove.Begin()
		w.tick(0.1)
	end,
	["a drag"] = function(w) carry(w, 0, 100, 60, 160) end,
	["one card pulled out"] = function(w)
		local x, y = w.tag(w.k[2])
		w.down(x, y)
		w.to(x + 30, y - 90, FRAME)
	end,
	["a gap opening"] = function(w)
		local x, y = w.card(w.k[6])
		carry(w, x, y, w.G.at[w.k[2]].x + 10, 100)
		frames(w, 0.12)
	end,
	["a flight"] = function(w)
		local x, y = w.card(w.k[6])
		carry(w, x, y, w.G.at[w.k[2]].x + 10, 100)
		frames(w, 0.3)
		w.up()
		w.tick(0.05)
	end,
	["the light over it"] = function(w)
		local x, y = w.card(w.k[6])
		carry(w, x, y, w.G.at[w.k[2]].x + 10, 100)
		frames(w, 0.3)
		w.up()
		w.tick(0.1)
		w.tick(0.1)
		w.tick(0.05)
	end,
	["a shape"] = function(w)
		w.click(w.card(w.k[1]))
		w.press("column")
		w.tick(0.05)
	end,
	["Try it"] = function(w)
		w.press("try")
		w.tick(0.1)
	end,
	["the end"] = function(w)
		w.ns.PromptMove.Finish()
		w.M.Dim():GetScript("OnUpdate")(w.M.Dim(), 0.05)
	end,
}
for name, start in pairs(MOMENTS) do
	run("a fight in the middle of " .. name .. " finds everything at its end", THREE, function(w, bad)
		start(w)
		w.ns.PromptMove.FightStarted()
		local closed = name == "the end"
		if w.M.Motions() ~= 0 then bad("something is on its way") end
		if w.ns.Moments.Move.Copied() then bad("a copy stays") end
		if w.M.Glass():IsShown() then bad("the glass stays") end
		if w.M.Dim():IsShown() or w.M.Dim():GetScript("OnUpdate") then bad("the dark stays, or its script runs") end
		if w.M.Bar():IsVisible() then bad("the bar stays") end
		for key, at in pairs(w.G.at) do
			local slot = w.G.Slot(key)
			local x, y = drawn(w, key)
			if not near(x, at.x) or not near(y, at.y) then bad(("%s is at %d, %d, not at %d, %d"):format(key, x, y, at.x, at.y)) end
			if slot and w.ns.Moments.Move.ShadeOf(key) ~= 0 then bad(key .. " is dimmed") end
		end
		-- Under the lockdown a frame more does nothing, and nothing threw.
		Mock.inCombat = true
		w.M.Tick(FRAME)
		Mock.inCombat = false
		w.ns.PromptMove.FightEnded()
		if closed then return end
		Mock.advance(0.6)
		Mock.runTimers(0.6)
		if not w.M.IsOpen() then bad("it does not come back") end
		w.settle()
		if w.M.Bar():GetAlpha() ~= 1 then bad("back, the bar is faint") end
	end)
end

run("Done lets it fade and ends its own script, and what fades takes no click", THREE, function(w, bad)
	w.settle()
	w.click(w.card(w.k[1]))
	w.settle()
	local snap = w.M.BarPart("snap")
	w.ns.PromptMove.Finish()
	local dim, glass = w.M.Dim(), w.M.Glass()
	if glass:IsMouseEnabled() then bad("the glass still takes the mouse") end
	local kept = w.m.moveSnap
	snap:GetScript("OnClick")(snap)
	if w.m.moveSnap ~= kept then bad("a bar that fades away still does things") end
	local frames_ = 0
	while dim:GetScript("OnUpdate") and frames_ < 60 do
		dim:GetScript("OnUpdate")(dim, FRAME)
		frames_ = frames_ + 1
		if frames_ == 3 and not (glass:GetAlpha() < 1 and glass:IsShown()) then bad("it does not fade") end
	end
	if frames_ > 17 then bad("it takes " .. frames_ .. " frames") end
	if dim:IsShown() or glass:IsShown() then bad("something of it stays") end
	-- Opened again in the middle of that: all there.
	w.ns.PromptMove.Begin()
	w.ns.PromptMove.Finish()
	dim:GetScript("OnUpdate")(dim, FRAME)
	w.ns.PromptMove.Begin()
	w.settle()
	if glass:GetAlpha() ~= 1 or not glass:IsShown() or not glass:IsMouseEnabled() or w.M.Bar():GetAlpha() ~= 1 then bad("opened again at once it is not all there") end
end)

-- The line is never under a pixel.
for _, case in ipairs({ { 1080, 0.64, 1 }, { 768, 0.64, 768 / 768 / 0.64 / 1.5 }, { 720, 0.71, 768 / 720 / 0.71 / 1.5 }, { 1440, 0.53, 1 } }) do
	run(("on a screen %d high at UI scale %s the outline is a pixel at least"):format(case[1], case[2]), with({ scale = case[2], before = function()
		rawset(_G, "GetPhysicalScreenSize", function() return case[1] * 16 / 9, case[1] end)
	end, after = function() rawset(_G, "GetPhysicalScreenSize", nil) end }), function(w, bad)
		if not near(w.M.Drawn().thick, case[3], 0.001) then bad("it is drawn " .. tostring(w.M.Drawn().thick) .. " times as thick") end
	end)
end

run("another UI scale with the screen up is measured again, and nothing is lost", THREE, function(w, bad)
	w.click(w.card(w.k[1]))
	w.settle()
	local glass = w.M.Glass()
	rawset(_G, "GetPhysicalScreenSize", function() return 700, 400 end)
	glass:GetScript("OnEvent")(glass, "UI_SCALE_CHANGED")
	w.settle()
	rawset(_G, "GetPhysicalScreenSize", nil)
	if w.M.Drawn().thick <= 1 then bad("the line is not measured again") end
	if not w.M.Chosen() or w.M.Bar():GetAlpha() ~= 1 or w.tools() == "" then bad("something is gone") end
end)

-- One card and sixteen, on a small screen and at both ends of the UI's scale: whole, and quick
-- to its rest.
for _, n in ipairs({ 1, 16 }) do
	for _, scale in ipairs({ 0.64, 1 }) do
		run(("%d card(s) on a small screen at UI scale %s"):format(n, scale), { n = math.min(n, 12), others = n == 16, scale = scale, sw = 1024, sh = 768 }, function(w, bad)
			w.settle()
			local bar = w.M.BarBox()
			if bar[1] < -512 or bar[2] > 512 then bad("the bar leaves the screen") end
			local key = w.G.placed[1].keys[1]
			w.click(w.card(key))
			w.press("less")
			w.settle()
			local b = w.M.ToolsBox()
			bar = w.M.BarBox()
			if b[1] < -512 or b[2] > 512 or b[3] < -384 or b[4] > 384 then bad("the toolbar leaves the screen") end
			if bar[1] < -512 or bar[2] > 512 then bad(("with Undo and Cancel the bar goes from %d to %d"):format(bar[1], bar[2])) end
			local x, y = w.card(key)
			w.drag(x, y, x, y + 100)
			frames(w, 0.45)
			if w.M.Motions() ~= 0 then bad("something goes on") end
		end)
	end
end

-- Undo and Cancel left of the bar, One row and Tidy up right of it, in words far longer.
run("in the longest words every plate of the bar is whole on a small screen", { n = 5, sw = 1024, sh = 768, groups = function(k)
	return { { x = 0, y = 0, size = 50, keys = { k[1], k[2], k[3] } }, { x = 100, y = 200, gap = 13, keys = { k[4], k[5] } } }
end, before = function(ns)
	local wide = ns.Mover.Wide
	ns.Mover.Wide = function(fs) return math.floor(wide(fs) * 1.5) end
end }, function(w, bad)
	w.press("allMore")
	w.settle()
	if not (w.M.BarPart("tidy") and w.M.BarPart("oneRow") and w.M.BarPart("cancel")) then bad("SKIPPED -- a plate is not there") end
	local bar = w.M.BarBox()
	if bar[1] < -512 or bar[2] > 512 then bad(("it goes from %d to %d"):format(bar[1], bar[2])) end
	if w.M.BarPart("snap").label:IsShown() then bad("SKIPPED -- the words are not long") end
end)
