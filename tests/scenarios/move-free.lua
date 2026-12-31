-- What a player may do in the move screen beyond one drag at a time (Prompt/Move.lua, MoveArt.lua,
-- MoveBar.lua, MoveTools.lua and Modules/Combat/Placement.lua, Groups.lua): several groups
-- together, made one and taken apart; numbers that are typed; shapes that keep clear; what is
-- shown before it is done; and that no change of theirs is ever taken back behind them.
--
-- Every scenario name starts with "move-free: ".

local dir, H = ...
local run = dofile(dir .. "/tests/move_run.lua")(dir, H, "move-free: ")

local function near(a, b, by) return a ~= nil and b ~= nil and math.abs(a - b) <= (by or 0.11) end
local function over(a, b) return math.min(a[2], b[2]) - math.max(a[1], b[1]) > 0.01 and math.min(a[4], b[4]) - math.max(a[3], b[3]) > 0.01 end

-- A column of three on the right, two cards alone left of it, one far off: the owner's own.
local function own(k)
	return { { x = 300, y = 0, size = 37, gap = 30, upright = true, keys = { k[1], k[2], k[3], k[4] } }, { x = 160, y = 48, size = 37, keys = { k[5] } },
		{ x = 160, y = -48, size = 50, keys = { k[6] } } }
end
local OWN = { n = 6, groups = own }
local function with(more)
	local o = { n = 6, groups = own }
	for name, value in pairs(more) do o[name] = value end
	return o
end

local function places(w)
	local out = {}
	for key, at in pairs(w.G.at) do out[key] = { at.x, at.y, at.size, at.group } end
	return out
end
local function same(a, b)
	for key, at in pairs(a) do
		local c = b[key]
		if not c or not (near(at[1], c[1]) and near(at[2], c[2]) and at[3] == c[3]) then return false end
	end
	return true
end
local function enter(b) b:GetScript("OnEnter")(b) end
local function leave(b) b:GetScript("OnLeave")(b) end
-- A number clicked and typed over.
local function typed(w, key, text, how)
	local field = w.M.BarPart(key).field
	field:GetScript("OnClick")(field)
	local box = w.M.Typing()
	if not box then return false end
	box:SetText(text)
	box:GetScript(how or "OnEnterPressed")(box)
	return true
end

---------------------------------------------------------------------------
-- a run of steps never takes another change back
---------------------------------------------------------------------------

run("All cards goes on from what is there, never from before a shape, a side or another profile", { groups = function(k)
	return { { x = 0, y = 100, size = 50, keys = { k[1], k[2], k[3], k[4] } }, { x = -400, y = 0, size = 40, keys = { k[5] } } }
end }, function(w, bad)
	for _, shape in ipairs({ "column", "block" }) do
		w.press("allMore")
		w.click(w.card(w.k[1]))
		w.press(shape)
		local across = w.M.Chosen().across
		w.press("allMore")
		if w.M.Find("g:" .. w.k[1]).across ~= across then bad("after " .. shape .. " All cards turned the group back") end
		w.press("row")
		w.click(500, 300)
	end
	w.press("allMore")
	w.click(w.card(w.k[1]))
	local x, y = w.side("g:" .. w.k[1], "bottom")
	w.drag(x, y, x, y - 70)
	local across = w.M.Find("g:" .. w.k[1]).across
	if across == 4 then bad("SKIPPED -- the side did nothing") end
	w.press("allLess")
	if w.M.Find("g:" .. w.k[1]).across ~= across then bad("All cards took back what a side had done") end
	-- A card that is off has its place among the others all the same.
	w.press("allMore")
	table.insert(w.m.groups[2].keys, 1, "one of another day")
	w.press("allMore")
	if w.m.groups[2].keys[1] ~= "one of another day" then bad("a card that is off lost its place") end
	-- The page's slider the same way.
	w.ns.PromptMove.Finish()
	w.G.Spread(44)
	w.G.SetShape(1, true)
	w.G.Spread(46)
	if not w.G.placed[1].upright then bad("the page's slider turned a column back") end
end)

---------------------------------------------------------------------------
-- the toolbar on its way out, and at the edge
---------------------------------------------------------------------------

run("the toolbar takes no click as it fades, and none of its buttons fails", OWN, function(w, bad)
	w.click(w.card(w.k[1]))
	w.settle()
	local before, parts = places(w), {}
	for _, key in ipairs({ "column", "block", "row", "same", "ungroup", "more", "less", "wider" }) do parts[key] = w.M.BarPart(key) end
	if not (parts.same and parts.ungroup) then bad("SKIPPED -- a button is missing") end
	w.key("ESCAPE")
	w.tick(1 / 60)
	if not w.M.Tools():IsShown() then return bad("SKIPPED -- it is gone at once") end
	if w.M.Tools():IsMouseEnabled() or parts.row:IsMouseEnabled() then bad("as it fades it takes the mouse still") end
	for _, b in pairs(parts) do
		b:GetScript("OnClick")(b)
		b:Do(true)
	end
	if not same(before, places(w)) or w.M.CanUndo() then bad("a button that fades does something") end
	w.settle()
	w.click(w.card(w.k[1]))
	w.settle()
	if not w.M.Tools():IsMouseEnabled() or not parts.row:IsMouseEnabled() then bad("back again it takes no click") end
	w.press("row")
	if w.M.Chosen().shape ~= "row" then bad("back again its buttons do nothing") end
end)

run("at the screen's edge the toolbar has room for what its own buttons bring", { n = 3, groups = function(k)
	return { { x = 690, y = 100, size = 50, keys = { k[1], k[2] } }, { x = 0, y = 0, size = 50, keys = { k[3] } } }
end }, function(w, bad)
	w.click(w.card(w.k[1]))
	w.settle()
	local b = w.M.ToolsBox()
	w.to(b[1] + 40, (b[3] + b[4]) / 2)
	w.press("more")
	w.tick()
	if not w.M.BarPart("same") then bad("SKIPPED -- nothing came") end
	if w.M.ToolsBox()[1] ~= b[1] then bad("it runs from the hand") end
	if w.M.ToolsBox()[2] > 800 then bad("it goes on to " .. w.M.ToolsBox()[2] .. ", past the edge") end
	-- Left of the thing it grows towards it: what is new waits for the hand to be gone.
	w.M.Undo()
	w.ns.PromptMove.Leave()
	w.m.groups = { { x = 600, y = 0, size = 50, gap = 0, upright = true, keys = { w.k[1], w.k[2] } }, { x = 600, y = -330, size = 50, keys = { w.k[3] } } }
	w.p.x, w.p.y = 600, 200
	w.retick()
	w.ns.PromptMove.Begin()
	w.click(w.tag(w.k[1]))
	w.to(-700, 300)
	w.settle()
	b = w.M.ToolsBox()
	if b[2] > w.G.at[w.k[1]].x then return bad("SKIPPED -- it is not at the left") end
	w.to(b[1] + 40, (b[3] + b[4]) / 2)
	w.press("more")
	w.tick()
	if w.M.BarPart("same") then bad("what is new lies on the card") end
	w.to(-700, 300)
	w.settle()
	if not w.M.BarPart("same") then bad("what is new never comes") end
end)

---------------------------------------------------------------------------
-- a shape keeps clear, and is seen before it is made
---------------------------------------------------------------------------

run("a shape a button makes stands clear of the others, near by, and back in the old one it is back", OWN, function(w, bad)
	w.click(w.card(w.k[1]))
	w.settle()
	local before = places(w)
	local row = w.M.BarPart("row")
	enter(row)
	w.tick()
	local seen = w.M.Previewed()
	if not seen or w.M.Drawn().landings ~= 4 then return bad("pointed at, the four cards are not shown where they would be") end
	leave(row)
	w.press("row")
	for i, icon in ipairs(seen[1].icons) do
		if not near((icon[1] + icon[2]) / 2, w.G.at[w.k[i]].x) or not near((icon[3] + icon[4]) / 2, w.G.at[w.k[i]].y) then bad("card " .. i .. " is not where it was shown") end
	end
	local p = w.G.placed[1]
	for _, i in ipairs({ 2, 3 }) do
		local q = w.G.placed[i]
		if over(p.box, q.box) then bad("the row lies on another card or its word") end
		if not near(q.x, before[w.k[i + 3]][1]) then bad("another card stepped aside") end
	end
	if math.abs(p.x - 300) + math.abs(p.y) < 1 then bad("SKIPPED -- it did not have to move") end
	if math.max(math.abs(p.x - 300), math.abs(p.y)) > p.w then bad("it went further than it is long") end
	w.press("column")
	if not same(before, places(w)) then bad("a column again, it is not where it was") end
	w.M.Undo()
	w.M.Undo()
	if w.M.CanUndo() or not same(before, places(w)) then bad("a shape is more than one step") end
	-- A word is as much in the way as an icon.
	w.ns.PromptMove.Leave()
	w.m.groups[2].x, w.m.groups[2].y, w.m.groups[3].x = 440, 52, -600
	w.retick()
	w.ns.PromptMove.Begin()
	w.click(w.card(w.k[1]))
	w.press("row")
	local word, top = w.G.at[w.k[5]].word, w.G.at[w.k[5]].y - w.G.at[w.k[5]].cell / 2
	if 45 / 2 > top then bad("SKIPPED -- the icon is in the way itself") end
	if w.G.placed[2].words ~= "under" then bad("the other's word had to go elsewhere") end
	for i = 1, 4 do
		local c = w.G.at[w.k[i]]
		if over(word, { c.x - c.cell / 2, c.x + c.cell / 2, c.y - c.cell / 2, c.y + c.cell / 2 }) then bad("the row lies on another card's word") end
	end
	w.M.Undo()
	-- What the player had it over already does not push it, nor does a side the hand draws.
	w.ns.PromptMove.Leave()
	w.m.groups[2].x, w.m.groups[2].y, w.m.groups[3].x = 300, 0, 600
	w.retick()
	w.ns.PromptMove.Begin()
	w.click(w.G.at[w.k[1]].x, w.G.at[w.k[1]].y)
	w.press("row")
	if not near(w.G.placed[1].x, 300) or not near(w.G.placed[1].y, 0) then bad("a card it lay on before pushed it") end
end)

run("where there is no free place near by a shape stays, and what it covers is red", { n = 4, groups = function(k)
	return { { x = 0, y = 0, size = 50, upright = true, keys = { k[1], k[2], k[3] } }, { x = -100, y = 0, size = 112, keys = { k[4] } } }
end }, function(w, bad)
	w.click(w.card(w.k[1]))
	w.tick()
	if over(w.G.placed[1].box, w.G.placed[2].box) then return bad("SKIPPED -- the card lies on it already") end
	local real = w.G.Settle
	w.G.Settle = function(x, y) return x, y, "all of it", false end
	enter(w.M.BarPart("row"))
	w.tick()
	local red = false
	for _, o in ipairs(w.M.Drawn().outlines) do red = red or o.red == true end
	if not red or w.M.Drawn().patches == 0 then bad("the picture of it is not red") end
	leave(w.M.BarPart("row"))
	w.press("row")
	if not near(w.G.placed[1].x, 0) then bad("it went somewhere all the same") end
	-- None but far away is as good as none.
	w.press("column")
	w.G.Settle = function(x, y, _, _, around) return #around > 0 and x + 700 or x, y, "all of it", true end
	w.press("row")
	w.G.Settle = real
	if w.G.placed[1].x > 400 then bad("it went across the screen for a free place") end
end)

run("the picture that is nearest is white, a row is as long as the screen, a block the squarest", { n = 12, sh = 600 }, function(w, bad)
	w.click(w.card(w.k[1]))
	local function lit()
		for _, shape in ipairs({ "column", "block", "row" }) do if w.M.BarPart(shape).on then return shape end end
		return "none"
	end
	if lit() ~= "block" then bad("two lines of six are " .. lit()) end
	w.press("block")
	if w.M.Chosen().across ~= 4 or lit() ~= "block" then bad("the squarest of twelve is " .. w.M.Chosen().across .. " across") end
	w.press("row")
	if w.M.Chosen().down ~= 1 or lit() ~= "row" then bad("twelve on a wide screen are " .. w.M.Chosen().down .. " lines") end
	w.press("column")
	if lit() ~= "column" then bad("a column on two lines is " .. lit()) end
	if w.M.Chosen().across ~= 2 then bad("SKIPPED -- it is on " .. w.M.Chosen().across .. " lines") end
	enter(w.M.BarPart("column"))
	if w.M.Previewed() then bad("the shape it is in is shown as another") end
	leave(w.M.BarPart("column"))
	local n = #w.M.Steps().undo
	w.press("column")
	if #w.M.Steps().undo ~= n then bad("the shape it is in is a step") end
end)

run("One row and Tidy up are shown before they are done, and Tidy up leaves every size alone", { n = 6, groups = function(k)
	return { { x = 0, y = 100, size = 50, gap = 30, sizes = { [k[2]] = 80 }, keys = { k[1], k[2] } }, { x = 180, y = 100, size = 40, keys = { k[3] } }, { x = -400, y = -100, size = 64, keys = { k[4] } },
		{ x = -400, y = 200, size = 37, keys = { k[5], k[6] } } }
end }, function(w, bad)
	local before = places(w)
	for _, name in ipairs({ "oneRow", "tidy" }) do
		local b = w.M.BarPart(name)
		enter(b)
		w.tick()
		local icons = {}
		for _, p in ipairs(w.M.Previewed() or {}) do for _, icon in ipairs(p.icons or {}) do icons[icon.key] = icon end end
		if next(icons) == nil or w.M.Drawn().landings == 0 then return bad(name .. " shows nothing") end
		if not same(before, places(w)) or w.M.CanUndo() then bad(name .. " does something when it is pointed at") end
		-- What stays as it is is not drawn twice, nor faint.
		local shade = w.ns.Moments.Move.ShadeOf
		w.settle()
		if name == "tidy" and (icons[w.k[4]] or shade(w.k[4]) ~= 0 or shade(w.k[1]) < 0.6) then bad("a card that stays is drawn as if it went, or one that goes is not faint") end
		leave(b)
		w.press(name)
		for key, icon in pairs(icons) do
			if not near((icon[1] + icon[2]) / 2, w.G.at[key].x) then bad(name .. ": " .. key .. " is not where it was shown") end
		end
		if name == "tidy" then
			for key, was in pairs(before) do if w.G.at[key].size ~= was[3] then bad("Tidy up made " .. key .. " " .. w.G.at[key].size) end end
			if w.G.Of(w.k[3]) ~= w.G.Of(w.k[1]) then bad("the neighbour did not join") end
			if w.G.CanTidy() then bad("Tidy up is offered again") end
		end
		if w.M.Previewed() then bad("done, it is shown still") end
		w.M.Undo()
		if w.M.CanUndo() or not same(before, places(w)) then bad(name .. " is not one step") end
	end
end)

---------------------------------------------------------------------------
-- several together
---------------------------------------------------------------------------

run("a box drawn on empty ground chooses what it touches, to be moved and sized together", OWN, function(w, bad)
	local a, b = w.k[5], w.k[6]
	local before = places(w)
	w.down(90, 110)
	w.to(150, 40)
	if not w.M.Rope() or (w.M.Chosen() or {}).id ~= "g:" .. a then bad("half way it does not hold the first card") end
	if w.tools() ~= "" then bad("the toolbar is there while a box is drawn") end
	w.to(200, -100)
	w.tick()
	w.up()
	w.tick()
	local p = w.M.Chosen()
	if not p or not p.set or #p.which ~= 2 or w.M.Rope() then return bad("the two are not chosen together") end
	if not same(before, places(w)) or w.M.CanUndo() then bad("choosing them is a step") end
	if w.tools() ~= "size less sizeIs more group" or w.M.BarPart("sizeIs"):GetText() ~= "37\226\128\14750" then bad("the toolbar has " .. w.tools() .. ", " .. w.M.BarPart("sizeIs"):GetText()) end
	if #w.M.Drawn().outlines ~= 3 or not w.M.Drawn().outlines[1].grips then bad("not one outline with corners, and a line round each") end
	-- By either of them, and the two alone.
	w.hold(w.G.at[a].x, w.G.at[a].y, w.G.at[a].x - 300, w.G.at[a].y - 200)
	if w.M.Drawn().holes ~= 2 then bad("the two empty places are not there") end
	w.up()
	w.tick()
	if not near(w.G.at[a].x - before[a][1], w.G.at[b].x - before[b][1]) or not near(w.G.at[a].y - w.G.at[b].y, 96) or near(w.G.at[a].x, before[a][1], 50) then bad("they did not go together") end
	if w.G.at[w.k[1]].x ~= before[w.k[1]][1] or w.G.Of(a) == w.G.Of(b) then bad("another moved, or they were joined") end
	if not (w.M.Chosen() or {}).set then bad("let go of, they are not chosen any more") end
	w.M.Undo()
	if w.M.CanUndo() or not same(before, places(w)) then bad("moving them is not one step") end
	-- A corner: both by one share, the way between them too, round the middle of both.
	local x, y = w.corner(w.M.Chosen().id, 1, 1)
	w.drag(x, y, x + 45, y + 60)
	local k = w.G.at[b].size / 50
	if k < 1.1 or not near(w.G.at[a].size, 37 * k, 1) or not near(w.G.at[a].y - w.G.at[b].y, 96 * k, 2) then bad(("sized together they are %d and %d, %s apart"):format(w.G.at[a].size, w.G.at[b].size, w.G.at[a].y - w.G.at[b].y)) end
	w.M.Undo()
	if w.M.CanUndo() or not same(before, places(w)) then bad("sizing them is not one step") end
	-- By the buttons there and back: nothing wears off.
	for _ = 1, 25 do w.press("more") end
	if w.G.at[b].size ~= 100 or w.G.at[a].size ~= 74 then bad("25 presses make them " .. w.G.at[b].size .. " and " .. w.G.at[a].size) end
	for _ = 1, 25 do w.press("less") end
	if not same(before, places(w)) then bad("25 up and 25 down are not where they began") end
	-- A number typed is the size of each.
	typed(w, "sizeIs", "44")
	if w.G.at[a].size ~= 44 or w.G.at[b].size ~= 44 or w.G.at[w.k[1]].size ~= 37 then bad("44 typed makes them " .. w.G.at[a].size .. " and " .. w.G.at[b].size) end
	-- An arrow moves them, and Escape in a drag puts both back.
	local there = places(w)
	w.key("LEFT")
	if not near(w.G.at[a].x, there[a][1] - 1) or not near(w.G.at[b].x, there[b][1] - 1) then bad("an arrow does not move both") end
	there = places(w)
	w.hold(w.G.at[b].x, w.G.at[b].y, 0, 300)
	w.key("ESCAPE")
	w.up()
	w.settle()
	if not same(there, places(w)) then bad("Escape does not put both back") end
end)

run("Ctrl and a click adds a group and takes it away, and a box adds with Ctrl", OWN, function(w, bad)
	local function chosen()
		local p = w.M.Chosen()
		return p and (p.set and #p.which or 1) or 0
	end
	w.click(w.card(w.k[5]))
	Mock.modifiers.ctrl = true
	w.click(w.card(w.k[6]))
	if chosen() ~= 2 then bad("a second is not added") end
	w.click(w.card(w.k[2]))
	if chosen() ~= 3 then bad("a group is not added whole") end
	w.click(w.card(w.k[5]))
	if chosen() ~= 2 then bad("one of them is not taken away") end
	w.down(90, 110)
	w.to(200, 20)
	w.up()
	if chosen() ~= 3 then bad("a box with Ctrl does not add") end
	Mock.modifiers.ctrl = nil
	-- Without it one of them clicked is chosen by itself, and Escape in a box is as before.
	w.click(w.card(w.k[6]))
	if (w.M.Chosen() or {}).id ~= "g:" .. w.k[6] then bad("one of several clicked is not chosen alone") end
	w.down(90, 110)
	w.to(200, 20)
	w.key("ESCAPE")
	if w.M.Rope() or (w.M.Chosen() or {}).id ~= "g:" .. w.k[6] then bad("Escape in a box does not go back to what was chosen") end
	w.up()
	w.click(-600, 300)
	if chosen() ~= 0 then bad("a click on nothing does not let go") end
	if w.M.CanUndo() then bad("something of it is a step") end
end)

run("several are made one group as they stand, every card as big as it was, and a group is taken apart in place", OWN, function(w, bad)
	local a, b = w.k[5], w.k[6]
	w.click(w.card(a))
	Mock.modifiers.ctrl = true
	w.click(w.card(b))
	Mock.modifiers.ctrl = nil
	local before = places(w)
	w.press("group")
	local i = w.G.Of(a)
	if i ~= w.G.Of(b) or not w.G.placed[i].upright or table.concat(w.m.groups[i].keys, " ") ~= a .. " " .. b then return bad("the two over each other are no column") end
	if w.G.at[a].size ~= 37 or w.G.at[b].size ~= 50 then bad("a size was lost: " .. w.G.at[a].size .. ", " .. w.G.at[b].size) end
	if (w.M.Chosen() or {}).group ~= i or not w.tools():find("ungroup") then bad("the new group is not chosen") end
	w.M.Undo()
	if w.M.CanUndo() or not same(before, places(w)) or w.G.Of(a) == w.G.Of(b) then bad("it is not one step") end
	-- The column taken apart: nothing moves, and they are chosen, to be made one again.
	w.click(-600, 300)
	w.click(w.card(w.k[1]))
	w.press("ungroup")
	if not same(before, places(w)) then bad("taken apart a card moved") end
	if #w.m.groups ~= 6 or not (w.M.Chosen() or {}).set or #w.M.Chosen().which ~= 4 then return bad("the four are not each by itself, and chosen") end
	w.press("group")
	if #w.m.groups ~= 3 or not w.M.Chosen().upright or w.M.Chosen().n ~= 4 then bad("made one again they are no column") end
	w.M.Undo()
	w.M.Undo()
	if w.M.CanUndo() or #w.m.groups ~= 3 then bad("taking it apart is not one step") end
	-- A card this character has not on now is not lost.
	table.insert(w.m.groups[1].keys, "one of another day")
	w.click(-600, 300)
	w.click(w.card(w.k[1]))
	w.press("ungroup")
	if not w.G.Of("one of another day") then bad("a card that is off was lost") end
	-- Then side by side, at their usual place and moved: a row.
	w.ns.PromptMove.Leave()
	w.m.groups = { { place = "under", keys = { w.k[1], w.k[2] } }, { x = 300, y = -200, size = 40, keys = { w.k[3] } } }
	w.retick()
	w.ns.PromptMove.Begin()
	w.click(w.card(w.k[1]))
	Mock.modifiers.ctrl = true
	w.click(w.card(w.k[3]))
	Mock.modifiers.ctrl = nil
	w.press("group")
	if #w.m.groups ~= 1 or w.G.placed[1].upright or w.G.at[w.k[3]].size ~= 40 or w.G.at[w.k[1]].size ~= 56 then bad("side by side they are no row, or changed size") end
end)

run("a fight in the middle of a box or of several keeps everything", { n = 6, groups = own }, function(w, bad)
	local before = places(w)
	w.down(90, 110)
	w.to(200, -100)
	w.ns.PromptMove.FightStarted()
	if w.M.IsOpen() or w.M.Rope() or not same(before, places(w)) then bad("a box goes on into the fight") end
	for key, at in pairs(w.G.at) do if w.G.Slot(key) and w.G.Slot(key).button:GetFrameLevel() ~= at.level then bad(key .. " goes into the fight on another level") end end
	w.ns.PromptMove.FightEnded()
	Mock.advance(1)
	Mock.runTimers(1)
	w.up()
	if not w.M.IsOpen() or not (w.M.Chosen() or {}).set then bad("they are not chosen again after the fight") return end
	w.hold(w.G.at[w.k[5]].x, w.G.at[w.k[5]].y, -200, 200)
	w.ns.PromptMove.FightStarted()
	if not near(w.G.at[w.k[5]].x, -200, 1) or not near(w.G.at[w.k[6]].x, -200, 1) then bad("held as a fight began they are not where the hand had them") end
	w.ns.PromptMove.FightEnded()
end)

---------------------------------------------------------------------------
-- numbers
---------------------------------------------------------------------------

run("a number is typed: Enter sets it, Escape and a press elsewhere leave it", OWN, function(w, bad)
	typed(w, "allIs", "48")
	if not w.G.AllOf(48) then bad("48 typed for all did not") end
	w.M.Undo()
	if w.M.CanUndo() then bad("it is not one step") end
	w.click(w.card(w.k[1]))
	typed(w, "sizeIs", "41")
	if w.G.at[w.k[1]].size ~= 41 then bad("41 typed is " .. w.G.at[w.k[1]].size) end
	typed(w, "gapIs", "13")
	if w.G.placed[1].gap ~= 13 then bad("a gap of 13 is " .. w.G.placed[1].gap) end
	typed(w, "sizeIs", "900")
	if w.G.at[w.k[1]].size > 112 or w.G.at[w.k[1]].size < 60 then bad("900 typed is " .. w.G.at[w.k[1]].size) end
	typed(w, "sizeIs", "41")
	local before, n = places(w), #w.M.Steps().undo
	for _, text in ipairs({ "", "60" }) do typed(w, "sizeIs", text, text == "60" and "OnEscapePressed" or nil) end
	local field = w.M.BarPart("sizeIs").field
	field:GetScript("OnClick")(field)
	if w.M.BarPart("sizeIs"):GetAlpha() ~= 0 then bad("the number is under the field") end
	if w.key("ENTER") or w.key("ESCAPE") or w.key("-") or not w.M.IsOpen() then bad("a key typed in the field does something on the screen") end
	w.M.Typing():SetText("70")
	w.down(w.card(w.k[1]))
	if w.M.Typing() then bad("a press elsewhere leaves the field") end
	w.up()
	if w.M.Typing() or not same(before, places(w)) or #w.M.Steps().undo ~= n then bad("left by Escape, by a press or empty it did something") end
	if w.M.BarPart("sizeIs"):GetAlpha() ~= 1 then bad("the number does not come back") end
	-- The prompt's in hundredths, and a fight takes the field away.
	w.click(w.M.Find("prompt").x, w.M.Find("prompt").y)
	typed(w, "sizeIs", "130")
	if not near(w.p.scale, 1.3, 0.001) then bad("130 typed is " .. tostring(w.p.scale)) end
	field = w.M.BarPart("sizeIs").field
	field:GetScript("OnClick")(field)
	w.ns.PromptMove.FightStarted()
	if w.M.Typing() or Mock.focus then bad("the field takes the keys in the fight") end
	w.ns.PromptMove.FightEnded()
end)

run("the steps land on even numbers, and with Shift go by one", OWN, function(w, bad)
	w.click(w.card(w.k[1]))
	for _, case in ipairs({ { "more", 38 }, { "more", 40 }, { "less", 38 } }) do
		w.press(case[1])
		if w.G.at[w.k[1]].size ~= case[2] then bad(case[1] .. " makes " .. w.G.at[w.k[1]].size .. ", not " .. case[2]) end
	end
	Mock.modifiers.shift = true
	w.press("more")
	w.press("wider")
	if w.G.at[w.k[1]].size ~= 39 or w.G.placed[1].gap ~= 31 then bad("with Shift they are " .. w.G.at[w.k[1]].size .. ", " .. w.G.placed[1].gap) end
	w.press("allLess")
	w.press("allLess")
	if w.G.at[w.k[1]].size ~= 37 then bad("with Shift all cards go by more than one: " .. w.G.at[w.k[1]].size) end
	Mock.modifiers.shift = nil
	w.press("less")
	w.press("less")
	if w.G.at[w.k[1]].size ~= 34 then bad("from 37 two down are " .. w.G.at[w.k[1]].size) end
	w.press("wider")
	if w.G.placed[1].gap ~= 32 then bad("from 31 the gap goes to " .. w.G.placed[1].gap) end
end)

---------------------------------------------------------------------------
-- lining up, covering, and what is said
---------------------------------------------------------------------------

run("a card catches as far from its neighbour as the next two are, and in the middle between two", { n = 3, groups = function(k)
	return { { x = -300, y = 260, size = 40, keys = { k[1] } }, { x = -300, y = 140, size = 40, keys = { k[2] } }, { x = 200, y = -300, size = 40, keys = { k[3] } } }
end }, function(w, bad)
	local x, y = w.card(w.k[3])
	local function at(ty, want, what)
		w.hold(x, y, -297, ty)
		local d = w.M.Drawn()
		if not near(w.M.Held().y, want) or not near(w.M.Held().x, -300) then bad(what .. ": it is at " .. w.M.Held().y) end
		if not (d.gy and d.evenY) or d.gy.chip.text:GetText() ~= d.evenY.chip.text:GetText() or d.gy.way[1] ~= true then bad(what .. ": the two ways are not both shown, with one number") end
		w.key("ESCAPE")
		w.up()
		w.settle()
	end
	at(24, 20, "under them")
	at(377, 380, "over them")
	w.ns.PromptMove.Leave()
	w.m.groups[1].y, w.m.groups[2].y = 300, 0
	w.retick()
	w.ns.PromptMove.Begin()
	at(145, 150, "between them")
	-- Lined up with an edge, that edge is marked.
	w.hold(x, y, -100, 4)
	w.up()
	w.ns.PromptMove.Leave()
	w.m.groups[1].size = 80
	w.retick()
	w.ns.PromptMove.Begin()
	local half = (w.G.at[w.k[1]].cell - w.G.at[w.k[3]].cell) / 2
	x, y = w.card(w.k[3])
	w.hold(x, y, 100, 300 + half + 2)
	local g = w.M.Drawn().gy
	if not g or not g.mark:IsShown() or g.mark.points[1][4] > w.G.at[w.k[1]].x + 50 then bad("the edge it lined up with is not marked") end
	w.up()
end)

run("a covered word is marked, with nothing said, and only the covered card is outlined red", OWN, function(w, bad)
	-- The card alone over a word of the column, on no icon.
	local b = w.G.at[w.k[2]].word
	Mock.modifiers.alt = true
	w.hold(w.G.at[w.k[6]].x, w.G.at[w.k[6]].y, b[1] + w.G.at[w.k[6]].cell / 2 + 1, (b[3] + b[4]) / 2)
	local d = w.M.Drawn()
	if d.patches == 0 or d.line or d.outlines[1].red then bad(("%d patches, %s, %s"):format(d.patches, tostring(d.line), tostring(d.outlines[1].red))) end
	w.up()
	w.settle()
	-- On an icon: that card, not its group.
	w.drag(w.G.at[w.k[6]].x, w.G.at[w.k[6]].y, w.G.at[w.k[2]].x + 20, w.G.at[w.k[2]].y + 6)
	Mock.modifiers.alt = nil
	w.settle()
	d = w.M.Drawn()
	local red
	for _, o in ipairs(d.outlines) do if o.red and not o.grips then red = o.box end end
	if not red or red[4] - red[3] > w.G.at[w.k[2]].cell + 20 then bad("the whole column is red, or nothing of it") end
	if d.line ~= "The one on top takes the click" then return bad("nothing is said") end
	local l = d.lineAt
	local box = { l.points[1][4] - l:GetWidth() / 2, l.points[1][4] + l:GetWidth() / 2, l.points[1][5] - l:GetHeight() / 2, l.points[1][5] + l:GetHeight() / 2 }
	for key, at in pairs(w.G.at) do
		if over(box, { at.x - at.cell / 2, at.x + at.cell / 2, at.y - at.cell / 2, at.y + at.cell / 2 }) then bad("the line lies on " .. key) end
	end
	if over(box, w.M.ToolsBox()) then bad("the line lies on the toolbar") end
	-- Whoever takes the click is on top, chosen or not.
	local a, c = w.k[6], w.k[2]
	local function level(key) return w.G.Slot(key).button:GetFrameLevel() end
	for _, key in ipairs({ a, w.k[1] }) do
		w.click(-600, 300)
		w.click(w.card(key))
		w.tick()
		if (level(a) > level(c)) ~= (w.G.at[a].level > w.G.at[c].level) then bad("the chosen one is drawn over the one that takes the click") end
	end
end)

run("what is chosen lies over what stands back, and is on its own level again after", OWN, function(w, bad)
	local function level(key) return w.G.Slot(key).button:GetFrameLevel() end
	for _, key in ipairs({ w.k[1], w.k[5], w.k[6] }) do
		w.click(-600, 300)
		w.click(w.card(key))
		w.tick()
		for other, at in pairs(w.G.at) do
			if at.group ~= w.G.at[key].group and level(other) >= level(key) then bad(other .. " lies over " .. key .. ", which is chosen") end
		end
	end
	w.click(-600, 300)
	w.tick()
	for key, at in pairs(w.G.at) do if level(key) ~= at.level then bad(key .. " stays raised") end end
	w.click(w.card(w.k[1]))
	w.tick()
	w.ns.PromptMove.Finish()
	for key, at in pairs(w.G.at) do if level(key) ~= at.level then bad(key .. " is raised after Done") end end
end)

run("a column's words go to the side where they can be read, others' words counted", { n = 4, groups = function(k)
	return { { x = 300, y = 0, size = 40, upright = true, keys = { k[1], k[2] } }, { x = 150, y = 0, size = 40, upright = true, keys = { k[3], k[4] } } }
end }, function(w, bad)
	-- The left one's words, on its right, are clear of the right one's icons.
	for i, p in pairs(w.G.placed) do if p.words ~= "right" then return bad("SKIPPED -- the words of " .. i .. " are " .. tostring(p.words)) end end
	-- The right one so near the edge that its words turn: they would lie on the others' words.
	w.m.groups[1].x, w.m.groups[2].x = 765, 765 - 130
	w.ns.Moments.Place()
	local a, b = w.G.placed[w.G.Of(w.k[1])], w.G.placed[w.G.Of(w.k[3])]
	for i, key in ipairs({ w.k[1], w.k[2] }) do
		for _, other in ipairs({ w.k[3], w.k[4] }) do
			local mine, its = w.G.at[key].word, w.G.at[other].word
			if mine and its and over(mine, its) then return bad(("%s and %s: word %d lies on another's"):format(a.words, b.words, i)) end
		end
		if w.G.at[key].word[2] > 800 then bad("a word is past the edge") end
	end
end)

-- In the words as they are, and far longer.
for _, long in ipairs({ 1, 1.6 }) do
run("while it is asked whether to keep the changes nothing can be taken hold of, and Keep is where Done was" .. (long > 1 and ", in long words too" or ""), with({ sw = 2124, before = function(ns)
	local wide = ns.Mover.Wide
	ns.Mover.Wide = function(fs) return math.floor(wide(fs) * long) end
end }), function(w, bad)
	w.click(w.card(w.k[1]))
	w.press("more")
	w.press("wider")
	w.settle()
	local done = w.M.BarPart("done")
	local bar = w.M.Bar()
	local function on(part) return bar.points[1][4] - bar:GetWidth() / 2 + part.points[1][4], part:GetWidth() end
	local x, wide = on(done)
	w.press("cancel")
	w.settle()
	if not w.M.Asking() or not w.M.IsOpen() then return bad("two changes are thrown away at one press") end
	local kx, kwide = on(w.M.BarPart("keep"))
	if not near(kx, x) or not near(kwide, wide) then bad(("Done was at %s, %s wide, Keep is at %s, %s"):format(x, wide, kx, kwide)) end
	if w.M.Drawn().tag or w.tools() ~= "" then bad("the tag or the toolbar is there still") end
	for _, o in ipairs(w.M.Drawn().outlines) do if o.grips or o.sides then bad("a corner or a side invites the hand") end end
	w.press("stay")
	w.settle()
	if w.M.Asking() or w.tools() == "" then bad("Go on editing does not") end
end)
end

run("the tag has the card's word and a grip, and says what it is for once the pointer rests on it", OWN, function(w, bad)
	w.ns.db.global.moveOne, w.ns.db.global.moveSeen = true, true
	w.ns.PromptMove.Finish()
	w.ns.PromptMove.Begin()
	w.to(w.card(w.k[2]))
	local d = w.M.Drawn()
	if not d.tag or d.tag.text:GetText() ~= w.G.Slot(w.k[2]).word:GetText() then bad("by a column the tag has not the card's word") end
	if w.G.Slot(w.k[2]).word:IsShown() then bad("the word is there twice") end
	for visit = 1, 2 do
		w.to(w.tag(w.k[2]))
		w.tick(0.2)
		if w.M.Drawn().pill then bad("it speaks at once") end
		w.tick(0.2)
		w.tick(0.2)
		if w.M.Drawn().pill ~= "Drag this for one card" then bad("rested on, time " .. visit .. ", it says " .. tostring(w.M.Drawn().pill)) end
		w.to(-600, 300)
		w.settle()
		if w.M.Drawn().pill then bad("it goes on speaking") end
	end
	-- In a row it is no wider than its card, and every word is to be read.
	w.ns.PromptMove.Leave()
	w.m.groups = { { x = 0, y = 0, size = 37, keys = { unpack(w.k) } } }
	w.retick()
	w.ns.PromptMove.Begin()
	for _, key in ipairs(w.k) do
		w.to(w.card(key))
		local t, at = w.M.TagBox(key), w.G.at[key]
		if t[2] - t[1] > at.cell then bad("the tag of " .. key .. " is wider than its card") end
		for _, other in ipairs(w.k) do if not w.G.Slot(other).word:IsShown() then bad("the word of " .. other .. " is away") end end
	end
end)

run("the first corner pointed at says that it sizes, once ever, and arrows show which way", OWN, function(w, bad)
	w.ns.db.global.moveSeen, w.ns.db.global.moveCorner = true, nil
	w.ns.PromptMove.Finish()
	w.ns.PromptMove.Begin()
	w.to(w.card(w.k[1]))
	if w.M.Drawn().arrows then bad("arrows over a card") end
	for visit = 1, 2 do
		local x, y = w.corner("g:" .. w.k[1], 1, -1)
		w.to(x, y)
		w.tick()
		local d = w.M.Drawn()
		if (d.pill == "Drag to resize") ~= (visit == 1) then bad("time " .. visit .. " it says " .. tostring(d.pill)) end
		if type(d.arrows) ~= "table" or d.arrows[1] ~= 1 or d.arrows[2] ~= -1 then bad("no arrows by the pointer") end
		w.to(-600, 300)
		w.tick()
	end
	if w.M.Drawn().arrows or w.ns.db.global.moveCorner ~= true then bad("the arrows stay, or it is not kept") end
end)

run("every word has a dark ground, so it is read over snow", OWN, function(w, bad)
	w.to(-600, 300)
	w.settle()
	if w.M.Drawn().words ~= 6 then bad(w.M.Drawn().words .. " of six words have a ground") end
	-- White at 85% and more over white: what is left of the light in the middle, the inside of
	-- the outline and the ground under a word. 4.5 to 1.
	local S = w.M.STYLE
	local function lit(v) return v <= 0.04045 and v / 12.92 or ((v + 0.055) / 1.055) ^ 2.4 end
	local ground = 1 - S.dark[4] * 0.49
	ground = math.min(1, ground + S.pool[4]) * (1 - S.shadowWord[3])
	if (1 + 0.05) / (lit(ground) + 0.05) < 4.5 then bad("over white a name has " .. (1 + 0.05) / (lit(ground) + 0.05)) end
	if S.inside[1] > 0.2 then bad("the inside of the outline is no dark") end
end)

run("the gold edge of a card is as thick at every size, to a point", { n = 1 }, function(w, bad)
	local Rim = w.ns.MomentCard.Rim
	for size = 32, 112 do
		local all, black = Rim(size)
		if all - black < 3 or all - black > 4 or black > 2 then return bad(("at %d the gold is %d, the black %d"):format(size, all - black, black)) end
	end
end)

run("on a wide screen the bar keeps every word, however long", { n = 5, sw = 2124, sh = 1164, groups = own, before = function(ns)
	local wide = ns.Mover.Wide
	ns.Mover.Wide = function(fs) return math.floor(wide(fs) * 2) end
end }, function(w, bad)
	w.settle()
	if w.M.Bar():GetWidth() <= 640 then bad("SKIPPED -- the words have room in 640") end
	if not w.M.BarPart("snap").label:IsShown() or not w.M.BarPart("try").label:IsShown() then bad("a word is left out with room for it") end
end)
