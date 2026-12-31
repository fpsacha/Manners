# Mutations for the hand in the move screen (tests/scenarios/move-editor.lua).
# Each names the scenario that has to catch it.
#
# Run by selftest.py with mutate() in scope.

M, A, B = "Prompt/Move.lua", "Prompt/MoveArt.lua", "Prompt/MoveBar.lua"
T, S = "Prompt/MoveTools.lua", "Prompt/MoveStyle.lua"
P, G = "Modules/Combat/Placement.lua", "Modules/Combat/Groups.lua"


def _m(file, old, new, label, expect):
    mutate(file, old, new, "move-editor: " + label, expect="move-editor: " + expect, script="runscenarios.py")


_G = "a card dragged moves its whole group and nothing else"
_m(P, "			return Groups.Move(p.group, x, y)\n", "			return Groups.Move(1, x, y + 1)\n", "a group lands off where it was let go", _G)
_m(A, "				if not (into and into.own) then holes_[i] = { c[1] - c[3], c[1] + c[3], c[2] - c[4], c[2] + c[4] } end\n", "", "no empty places stand where it was", _G)
_m(M, "		if p and Inside(Mover.Outline(p), x, y) then return { part = \"piece\", id = p.id, space = true } end\n	end\n	for _, p in ipairs(Mover.Pieces()) do\n		if Inside(p.box, x, y) then return { part = \"piece\", id = p.id, space = true } end\n	end\n",
   "	end\n", "the space between two cards is nothing", _G)
_m(M, "math.abs(x - pressed.x) >= START or math.abs(y - pressed.y) >= START", "true", "a drag starts at once", "a press moves nothing, and a drag starts after four points")
_T = "the tag takes one card out of its group, and the longer side stands still"
_m(M, "	if box and Inside(box, x, y) then return { part = \"tag\", id = \"c:\" .. tag, key = tag } end\n", "", "the tag takes the group", _T)
_m(P, "			share = FAINT\n", "", "the rest of the group does not fade", _T)
_m(P, "		local worded = at.text ~= nil and key ~= state.tag and", "		local worded = at.text ~= nil and", "the tag stands on the word", "the outline has room for the tag of any card, and goes close round one card alone")
_m(M, "	if at and at.part == \"piece\" and at.key and Shift() then\n", "	if false then\n", "Shift takes the whole group", "Shift takes the card under the pointer as its tag does")
_C = "a click chooses, a click on nothing lets go, and a second click has the piece beneath"
_m(M, "		id = under[2].p.id\n", "", "a second click has the same piece", _C)
_m(M, "		if a.first ~= b.first then return a.first end\n", "", "the drag takes the one on top, not the chosen one", _C)
_O = "the outline goes a moment after the pointer left, and shows as the screen opens"
_m(M, "		if now - awayAt >= LINGER then", "		if true then", "the outline goes at once", _O)
_m(M, "	shown, rested, dirty = pointed, pointed, true\n", "	pointed, dirty = nil, true\n", "nothing is outlined as it opens", _O)
_J = "a held card joins the group the hand is in, where the gap opens"
_m(M, "	if into and not d.into and GetTime() - d.intoAt >= JOIN_AFTER then\n", "	if into and not d.into then\n", "the gap opens at once", _J)
_m(P, "		if not mine[key] then Slide(key, into.after.x + spot[1], into.after.y + spot[2]) end\n", "", "the cards make no room", _J)
_m(M, "		if d.into then c.Close() end\n", "", "the gap stays open", _J)
_N = "a held piece near a group's end joins it there, and Alt or Snap off leaves it alone"
_m(M, "	local into = c and not free and c.Over(", "	local into = c and c.Over(", "Alt joins all the same", _N)
_m(M, "Mover.SnapOn() and NEAR or nil) or nil", "NEAR) or nil", "Snap off joins from outside", _N)
_m(P, "				if far and far <= near and (not bestFar or far < bestFar) then best, bestFar = into, far end\n", "", "only the hand inside a group joins it", _N)
_m(P, "			return Would(p, i, dy > 0 and 1 or 2, true)\n", "			return Would(p, i, dy > 0 and 1 or 2, false)\n", "over a card alone makes a row",
   "beside a card alone it makes a row, over or under it a column, and a group goes in whole")
_OWN = "a card dropped in another gap of its own group changes the order, in its own nothing"
_m(M, "			if not (d.into.same) then Mover.Push(d.snap) end\n", "			Mover.Push(d.snap)\n", "put back where it was it is a step", _OWN)
_S = "a corner sizes a piece round its middle, which does not move, 32 to 112"
_m(M, "		if math.abs(want - size) <= 1.5 then want, caught = size, true end\n", "", "a corner does not hold at another group's size", _S)
_m(M, "		held.ox, held.oy = x - at.x, y - at.y\n", "		held.ox, held.oy = 40, 40\n", "the corner is not where the hand is", _S)
_m(P, "		if base then Groups.From(base) end\n", "", "own sizes wear off as a corner is drawn", "a card with a size of its own keeps its share as its group is sized")
_m(A, "held.limited and L[\"Largest that fits\"] or", "", "a corner that stopped says a number", "a corner stops at the largest that fits the screen, and says so")
_m(M, "		p.by.Usual(p)\n", "", "two clicks on a corner do nothing", "two clicks on a corner are the usual size again, own sizes with it")
_m(P, "		if middle then Groups.Own(p.group, p.placed) end\n", "", "a row at its usual place slides as a corner is drawn", "a row at its usual place sized by a corner keeps its middle, by the bar its place")
_K = "every kind of card has its own corners, wheel, keys and bar (%s)"
_m(P, "		if p.key then fits, limited = Groups.ResizeCard(p.key, size) else fits, limited = Groups.Resize(p.group, size) end\n",
   "		fits, limited = Groups.Resize(p.group, size)\n", "one card's corner sizes its group", _K % "priest")
_m(P, "	local at = Groups.at[key]\n	local p = at and Groups.placed[at.group]\n	if not p then return nil end\n	if p.n == 1",
   "	local at = Groups.Slot(key) and Groups.at[key]\n	local p = at and Groups.placed[at.group]\n	if not p then return nil end\n	if p.n == 1", "Mend Pet has no size of its own", _K % "hunter")
_L = "the side of a column makes it two, three and a row, and the foot of a row a column again"
_m(P, "			Groups.From(base)\n			Groups.Own(p.group, p.placed)\n			return Shape(p, across)\n", "			return Shape(p, 2)\n", "a side makes two columns and no more", _L)
_m(P, "sides = p.n > 1 and { right = down > 1, bottom = across > 1 } or nil", "sides = p.n > 1 and { right = true, bottom = true } or nil", "a column has a side at its foot", _L)
_m(P, "	across = math.max(1, math.min(p.n, COLUMNS, across))\n", "	across = math.max(1, math.min(p.n, across))\n", "sixteen cards go on one line", "sixteen cards are two lines, one to eight a line by their side")
_B = "the bar is the same from opening to end, and the toolbar has what the chosen thing can do"
_m(B, "if cards and cards.Any() and not cards.IsOneRow() then after", "if cards and cards.Any() then after", "One row stays with one row", _B)
_m(T, "	if p.group and size and not cards.AllOf(size) then Put(\"same\") end\n", "	if p.group then Put(\"same\") end\n", "Same size for all stays with one size", _B)
_m(B, "		if Mover.CanUndo() or Mover.CanRedo() then before =", "		if true then before =", "Cancel is there with nothing changed", _B)
_m(T, "Mover.Steady(p.thing.back)", "", "Usual place does nothing", _B)
_m(B, "		if cards and cards.CanTidy() then after", "		if cards then after", "Tidy up stays with nothing to tidy", "One row and Tidy up are one step each, and Tidy up goes once all is tidy")
_R = "the bar's steps: all cards by two, a gap from nothing to forty, a run of them one step"
_m(M, "	local before = not (run == lastRun and now - lastStep < RUN) and", "	local before =", "every press is a step", _R)
_m(M, "	local before = not (run == lastRun and now - lastStep < RUN) and", "	local before = not (lastRun and now - lastStep < RUN) and", "a size and a gap are one step", _R)
_m(P, "	if not exact and by < 0 and p.gap > Groups.GAP_MAX then gap = Groups.GAP_MAX end\n", "", "a large gap comes down by two", _R)
_F = "the bars leave while something is moved, the top one stays while it is sized, and stands at the foot where a piece is under it"
_m(B, "		if v <= 0 then return Mover.HideBar() end\n		return Stand(v)\n", "", "the bar stays while a card is moved", _F)
_m(T, "not (Mover.Held() or Mover.Rope() or Mover.Trying()", "not (Mover.Rope() or Mover.Trying()", "the toolbar stays while a corner is held", _F)
_m(B, "	atFoot = top > 0 and Covered(-sh / 2, TOP + S.barHigh - sh / 2) < top\n", "", "the bar lies over a piece at the top", _F)
_m(B, "	bar:SetPoint(point, UIParent, point, aside, atFoot and -y or y)\n", "	bar:SetPoint(point, UIParent, point, Mover.CanUndo() and 40 or 0, y)\n", "the bar moves as Undo comes", _B)
_m(B, "	local wide = keys == USUAL and Measure(sw) or nil\n", "	local wide = nil\n", "the bar is as wide as its words are now", "a bar with no room for its words keeps the pictures, and a toolbar with none leaves out the gap")
_E = "the keys: arrows, Shift, plus and minus, undo, and every other key is the game's"
_m(M, "	self:SetPropagateKeyboardInput(does == nil)\n", "	self:SetPropagateKeyboardInput(false)\n", "every key is kept from the game", _E)
_m(M, "		local far = Shift() and BIG or STEP\n", "		local far = STEP\n", "Shift nudges one", _E)
_m(M, "	if p.key then\n		-- Across its group", "	if false then\n		-- Across its group", "an arrow pulls a card out of its group", _E)
_m(M, "		if far == BIG and target ~= chosen then", "	if false then", "Shift and an arrow pull out the card under the pointer", _E)
_m(M, "	if key == \"ENTER\" then return host and host.done end\n", "", "Enter does nothing", _E)
_X = "Escape puts back what is held, then chooses nothing, then asks, and takes the question back"
_m(M, "	if not InCombatLockdown() then Restore(d.snap, cards", "	if false then Restore(d.snap, cards", "Escape leaves a held thing where it is", _X)
_m(M, "	elseif Mover.Dirty() then\n		Mover.Ask(true)\n", "", "Escape does not ask", _X)
_m(M, "	if Mover.Dirty() then Mover.Revert() end\n", "", "Discard keeps the changes", _X)
_m(M, "	undo, redo, lastRun = {}, {}, nil\n	Restore(base)\n", "	undo, redo, lastRun = {}, {}, nil\n", "Cancel puts nothing back", "Cancel puts back everything there was, sizes and shapes too")
_U = "undo and redo go through every change of the hand"
_m(M, "	Restore(table.remove(from))\n", "	table.remove(from)\n", "Undo puts nothing back", _U)
_m(M, "	redo = {}\n	dirty = true\n", "	dirty = true\n", "a new change leaves what was undone to redo", _U)
_W = "the wheel sizes what is under the pointer by two, and says it for a moment"
_m(M, "	if x then Point(x, y) end\n	if Mover.over then", "	if Mover.over or chosen then", "the wheel sizes what was last pointed at", _W)
_m(A, "	note = { id = id, size = size, limited = limited, left = NOTE }\n", "	note = { id = id, size = size, limited = limited, left = 60 }\n", "the number stays", _W)
_Z = "snapping lines up to the nearest of the middle, the others, their usual gap and the edge"
_m(M, "(not bestD or d < bestD or d == bestD and far < nearest)", "not bestD", "the first in reach wins over a nearer one", _Z)
_m(M, "		Try(-low, (box and box[2 * i] or c + h) + GAP, what, far)\n", "", "no usual gap beside another", _Z)
_m(M, "		Try(-low, lo + EDGE, \"low\")\n", "", "no snap to the near edge", _Z)
_m(M, "		Try(0, (lo + hi) / 2, \"middle\")\n", "", "no snap to the middle of the screen", _Z)
_D = "a drag lines up with a guide line, and with Alt or Snap off it stays to the point"
_m(M, "	d.whole = Mover.SnapOn() and not free\n", "	d.whole = Mover.SnapOn()\n", "Alt lines up all the same", _D)
_m(M, "	d.whole = Mover.SnapOn() and not free\n", "	d.whole = not free\n", "Snap off lines up all the same", _D)
_m(M, "			if d.whole then x, y = Round(x), Round(y) else", "			if true then x, y = Round(x), Round(y) else", "a free place is rounded to a point", _D)
_m(A, "	g:SetShown(much > 0)\n", "	g:SetShown(false)\n", "no guide line", _D)
_V = "overlapping pieces stay, outlined red, and the line says what it means"
_m(A, "	f.red = o.red == true\n", "	f.red = false\n	o.red = nil\n", "an overlap is white", _V)
_m(P, "	return slot.keyLabel == nil and ns.db.profile.moments.clickThrough ~= true\n", "	return true\n", "with Click casts off it is red all the same", _V)
_m(A, "	return out, OnBar(p, patches), patches, words\n", "	return out, false, patches, words\n", "a card over the action bar says nothing", "a card over an action button says so, and a hidden bar nothing")
_m(A, "b.IsVisible and ns.plain(b:IsVisible()) == true then", "b.IsVisible then", "a hidden action bar is spoken of", "a card over an action button says so, and a hidden bar nothing")
_Y = "what is dropped onto the row at its usual place moves no card of it"
_m(G, "	if moved then Moments.Place() end\n	return a, b\n", "	if moved then Groups.List()[1].place = \"under\" Moments.Place() end\n	return a, b\n", "the row steps aside for what is dropped on it", _Y)
_m(M, "	Mover.Steady(function() p.thing.save(x, y) end)\n", "	p.thing.save(x, y)\n", "the row steps aside for the prompt", _Y)
_m(B, "{ \"snap\", \"done\" }", "{ \"snap\", \"try\", \"done\" }", "Try it with no card to try", "with no card on there is the prompt, Snap and Done")
_m(M, "		if middle then t.save(p.x, p.y) end\n", "", "the prompt slides as a corner is drawn", "with no card on there is the prompt, Snap and Done")
_Q = "Try it plays in place and any click or key ends it"
_m(M, "	if trying then return Mover.EndTry end\n", "", "a key does not end Try it", _Q)
_m(M, "	if trying then return Mover.EndTry() end\n	local x, y = Pointer()\n", "	local x, y = Pointer()\n", "a click does not end Try it", _Q)
_m("Modules/Combat/TryIt.lua", "		if over then return over() end\n", "", "Try it never ends in the move screen", _Q)
_m(M, "	return x / s - sw / 2, y / s - sh / 2\n", "	return x - sw / 2, y - sh / 2\n", "at a small UI scale the hand is elsewhere", "at UI scale 0.64 the hand and the pieces meet")
_m(M, "	elseif asking then\n		Mover.Ask(false)\n	elseif chosen then\n", "	elseif asking then\n		return host.done()\n	elseif chosen then\n", "Escape at the question keeps and closes", _X)
_m(M, '	if key == "ENTER" and asking then return host and host.done end\n', "", "Enter at the question opens the chat", _X)
_I = "a press that changes nothing is no step"
_m(M, "	elseif not Same(before, Mover.Snapshot()) then\n", "	else\n", "a gap already at nothing is a step", _I)
_m(G, "if not list[i] or fits < want and fits == SizeOf(list[i]) then return false end", "if not list[i] then return false end",
   "a size the screen stopped is a step", _I)
_H = "the one row has a way back to its usual place"
_m(P, "away = g.place == nil and Groups.Count() == 1 or nil,", "", "a row dragged away has no way back", _H)
_K2 = "a row or column turned, or drawn by its side, stays whole on the screen, and clear of the prompt where it was at a usual place"
_m(G, "	if not g.place and p then KeepWhole(g, i, was or p, clear) end\n", "", "a column hangs below the screen", _K2)
_m(G, "	local prompt = was.place and PromptMove.Box()\n", "	local prompt = nil\n", "a column runs through the buff prompt", _K2)
_m(G, "		g.perLine = Groups.Lines(#keys, g.perLine)[1] - 1\n", "		break\n", "twelve cards are one column too long for the screen", _K2)
_m(G, "	if b[1] < -sw / 2 or b[2] > sw / 2 or b[3] < -sh / 2 or b[4] > sh / 2 then return end\n", "", "a group put half off the screen is pulled in by its turn", _K2)

# The look: the light, the toolbar beside the thing, what is held.
_FR = "the toolbar stays under a hand that is on it, and only then goes to where it belongs"
_m(T, "	if not stays then place = Find(", "	if true then place = Find(", "the toolbar runs from the hand", _FR)
_m(T, "GetTime() - touched >= STAYS then", "true then", "the toolbar goes as the hand leaves it", _FR)
_PL = "the toolbar is whole on the screen and covers no piece where a side is free"
_m(T, "		for _, q in ipairs(inTheWay) do bad = bad + Over(b, q) end\n", "", "the toolbar lies over a piece", _PL)
_m(T, "	local whole = p.key and Mover.Find(\"g:\" .. p.key) or p\n", "	local whole = p\n", "one card's toolbar stands inside its group", _PL)
_m(T, "Clamp(x - w / 2, EDGE - sw / 2, sw / 2 - EDGE - most)", "x - w / 2", "the toolbar leaves the screen", _PL)
_LI = "there is one light, on what will move, and the dark round it has no seam"
_m(A, "		local on_ = chosen or Mover.Rested()\n", "		local on_ = Mover.Rested() or chosen\n", "the light leaves what is chosen", _LI)
_m(A, "	Put(light.rects[3], -sw / 2, x - rx, low, top)\n", "	Put(light.rects[3], -sw / 2, x - rx + 2, low, top)\n", "the dark has a seam", _LI)
_m(M, "	return mine, other.id ~= mine.id and other or nil\n", "	return other, mine\n", "what is pointed at takes the corners from what is chosen", _LI)
_OU = "the outline has room for the tag of any card, and goes close round one card alone"
_m(P, "		if t then b = { math.min(b[1], t[1])", "		if false then b = { math.min(b[1], t[1])", "the tag sticks out of the outline", _OU)
_m(M, "	if p.icon then return Mover.Grown(p.icon, CLOSE) end\n", "", "one card's outline goes round its word", _OU)
_m(A, "	if not tagged and chosen and chosen.key then tagged = chosen.key end\n", "", "a chosen card loses its tag", _OU)
_m(M, "		if c.key ~= p.key and Mover.Inside(Mover.CellBox(c), x, y) then return false end\n", "", "a corner takes the neighbour's icon", "in a tight group a neighbour's icon stays the neighbour's (gap 0, size 37)")
_m(M, "	return math.max(CORNER / 2 - CLOSE, LEAST - out)\n", "	return CORNER / 2 - CLOSE\n", "a corner in a tight group is a sliver", "in a tight group a neighbour's icon stays the neighbour's (gap 0, size 37)")
_m(M, "	if sides.right and", "	if p.sides and p.sides.right and", "a group only pointed at is shaped by its side", _L)
_BA = "what is not concerned stands back, and nothing of it is left once the screen is closed"
_m(A, "elseif Mover.Opening() then share = S.first end", "end", "nothing leads as it opens", _BA)
_m(A, "		for t in pairs(faded) do t.fade(1) end\n", "", "a module's thing stays faint after Done", _BA)
_m(P, "		if slot then slot.word:SetAlpha(1) end\n", "", "a word stays faint after Done", _BA)
_HE = "a held card is a larger copy, its own face out of sight, and every way out puts it back"
_m(P, "	if single then Copy(new.held.first, new.x, new.y, Mover.Value(\"lift\", 1)) else", "	if single then else", "no copy of what is held", _HE)
_m(P, "	Faces(false)\n	Copy(nil)\n", "	Faces(false)\n", "the copy stays into the fight", _HE)
_m(P, "		if single then\n			share = 0\n", "		if false then\n			share = 0\n", "the card is seen under its copy", _HE)
_LA = "the landing place has the held card's icon, and is where the card goes"
_m(P, "	if slot then return slot.iconFile end\n", "", "the landing place has no picture", _LA)
_GU = "a guide goes from the held thing to the nearest it lines up with, and says how far that is"
_m(M, " or d == bestD and far < nearest", "", "a guide goes to the first in line, past a nearer one", _GU)
_m(A, "	if with[lo] >= b[hi] then return Marked(Line(true, at, b[hi], with[lo])) end\n", "", "a guide to what is above says nothing", _GU)
_NU = "the size is large where the card's word stands, for a group beside its corner"
_m(P, " and key ~= state.sized", "", "the number stands on the word", _NU)
_m(A, "	local card = p.single and p.group and", "	local card = false and", "one card's number is by its corner", _NU)
_ST = "a stepper held down goes on, and Undo held is back at the start within two seconds"
_m(S, "		if b.ran then\n			b.ran = nil\n			return\n		end\n", "", "a held button does it once more as it is let go", _ST)
_m(S, "		if not stays[key] then part:Hide() end\n", "		part:Hide()\n", "a held button is let go of as the bar is drawn", _ST)
_m(B, "math.ceil(#Mover.Steps()[key] / 15)", "1", "Undo held takes a step at a time", _ST)
_SH = "a stepper at its end is faint, and the shape a group is in is the white one"
_m(T, "		parts.less.off, parts.more.off = size <= low, size >= high\n", "", "a stepper at its end looks like any other", _SH)
_m(P, "	return (down == 1 or across >= Longest(p)) and \"row\" or \"block\"\n", "	return down == 1 and \"row\" or nil\n", "a block is not seen to be one", _SH)
_NA = "a bar with no room for its words keeps the pictures, and a toolbar with none leaves out the gap"
_m(B, "	if Long(USUAL) > most then parts.snap:Short(true) end\n", "", "Snap keeps its word with no room for it", _NA)
_m(T, "	if Long(keys) > sw - 2 * EDGE then keys = Without(keys, \"gapRule\", \"gap\", \"nearer\", \"gapIs\", \"wider\") end\n	if Long(keys) > sw - 2 * EDGE then keys = Without(keys, \"groupRule\", \"group\", \"ungroup\") end\n	if Long(keys) > sw - 2 * EDGE then keys = Without(keys, \"shapeRule\", \"column\", \"block\", \"row\") end\n", "", "a toolbar wider than the screen", _NA)
_m(T, "Mover.Solid(b, \"ARTWORK\", S.white)\n			t:SetSize(6, 6)", "Mover.Solid(b, \"ARTWORK\", { 0.9, 0.9, 0.95 })\n			t:SetSize(6, 6)", "the toolbar has a colour of its own", "every colour of the move screen is in the one table")
