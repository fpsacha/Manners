# Mutations for the hand in the move screen (tests/scenarios/move-editor.lua).
# Each names the scenario that has to catch it.
#
# Run by selftest.py with mutate() in scope.

M, A, B = "Prompt/Move.lua", "Prompt/MoveArt.lua", "Prompt/MoveBar.lua"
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
_m(P, "			slot.face:SetAlpha(faint and FAINT or 1)\n", "", "the rest of the group does not fade", _T)
_m(P, "		local worded = at.text ~= nil and key ~= state.tag and", "		local worded = at.text ~= nil and", "the tag stands on the word", _T)
_m(M, "	if at and at.part == \"piece\" and at.key and Shift() then\n", "	if false then\n", "Shift takes the whole group", "Shift takes the card under the pointer as its tag does")
_C = "a click chooses, a click on nothing lets go, and a second click has the piece beneath"
_m(M, "	if again and again.id == chosen and under and #under > 1 then id = under[2].p.id end\n", "", "a second click has the same piece", _C)
_m(M, "		if a.first ~= b.first then return a.first end\n", "", "the drag takes the one on top, not the chosen one", _C)
_O = "the outline goes a moment after the pointer left, and shows as the screen opens"
_m(M, "		if now - awayAt >= LINGER then", "		if true then", "the outline goes at once", _O)
_m(M, "	shown, dirty = pointed, true\n", "	pointed, dirty = nil, true\n", "nothing is outlined as it opens", _O)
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
_m(M, "		if math.abs(want - size) <= 1.5 then want = size end\n", "", "a corner does not hold at another group's size", _S)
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
_m(P, "		Groups.From(base)\n		Groups.Own(p.group, p.placed)\n		return Shape(p, across)\n", "		return Shape(p, 2)\n", "a side makes two columns and no more", _L)
_m(P, "sides = p.n > 1 and { right = down > 1, bottom = across > 1 } or nil", "sides = p.n > 1 and { right = true, bottom = true } or nil", "a column has a side at its foot", _L)
_m(P, "	across = math.max(1, math.min(p.n, COLUMNS, across))\n", "	across = math.max(1, math.min(p.n, across))\n", "sixteen cards go on one line", "sixteen cards are two lines, one to eight a line by their side")
_B = "the bar has what applies and nothing else"
_m(B, "			if not cards.IsOneRow() then Put(\"oneRow\") end\n", "			Put(\"oneRow\")\n", "One row stays with one row", _B)
_m(B, "		if p.group and not cards.AllOf(size) then Put(\"same\") end\n", "		if p.group then Put(\"same\") end\n", "Same size for all stays with one size", _B)
_m(B, "	if Mover.Dirty() then\n		if", "	if true then\n		if", "Cancel is there with nothing changed", _B)
_m(B, "Mover.Steady(p.thing.back)", "", "Usual place does nothing", _B)
_m(B, "			if cards.CanTidy() then Put(\"tidy\") end\n", "			Put(\"tidy\")\n", "Tidy up stays with nothing to tidy", "One row and Tidy up are one step each, and Tidy up goes once all is tidy")
_R = "the bar's steps: all cards by two, a gap from nothing to forty, a run of them one step"
_m(M, "	local before = not (run == lastRun and now - lastStep < RUN) and", "	local before =", "every press is a step", _R)
_m(M, "	local before = not (run == lastRun and now - lastStep < RUN) and", "	local before = not (lastRun and now - lastStep < RUN) and", "a size and a gap are one step", _R)
_m(P, "	if by < 0 and p.gap > Groups.GAP_MAX then gap = Groups.GAP_MAX end\n", "", "a large gap comes down by two", _R)
_F = "the bar fades and lets the mouse through while something is moved, and stands at the foot where a piece is under it"
_m(B, "	bar:EnableMouse(not away)\n", "", "the faded bar takes the mouse", _F)
_m(B, "	atFoot = top > 0 and Covered(-sh / 2, HIGH - sh / 2) < top\n", "", "the bar lies over a piece at the top", _F)
_m(B, "UIParent, atFoot and \"BOTTOM\" or \"TOP\", right, 0)", "UIParent, atFoot and \"BOTTOM\" or \"TOP\", right + w / 2, 0)", "Done moves as the bar grows", _F)
_E = "the keys: arrows, Shift, plus and minus, undo, and every other key is the game's"
_m(M, "	self:SetPropagateKeyboardInput(does == nil)\n", "	self:SetPropagateKeyboardInput(false)\n", "every key is kept from the game", _E)
_m(M, "		local far = Shift() and BIG or STEP\n", "		local far = STEP\n", "Shift nudges one", _E)
_m(M, "	if p.key then\n		Mover.Stepped(", "	if false then\n		Mover.Stepped(", "an arrow pulls a card out of its group", _E)
_m(M, "		if far == BIG and target ~= chosen then", "	if false then", "Shift and an arrow pull out the card under the pointer", _E)
_m(M, "	if key == \"ENTER\" then return host and host.done end\n", "", "Enter does nothing", _E)
_X = "Escape puts back what is held, then chooses nothing, then asks, and Stay stays"
_m(M, "	if not InCombatLockdown() then Restore(d.snap) end\n	Mover.Stale()\nend\n", "	Mover.Stale()\nend\n", "Escape leaves a held thing where it is", _X)
_m(M, "	elseif Mover.Dirty() and not asking then\n		Mover.Ask(true)\n", "", "Escape does not ask", _X)
_m(M, "	if Mover.Dirty() then Mover.Revert() end\n", "", "Drop keeps the changes", _X)
_m(M, "	undo, redo, lastRun = {}, {}, nil\n	Restore(base)\n", "	undo, redo, lastRun = {}, {}, nil\n", "Cancel puts nothing back", "Cancel puts back everything there was, sizes and shapes too")
_U = "undo and redo go through every change of the hand"
_m(M, "	Restore(table.remove(from))\n", "	table.remove(from)\n", "Undo puts nothing back", _U)
_m(M, "	redo = {}\n	dirty = true\n", "	dirty = true\n", "a new change leaves what was undone to redo", _U)
_W = "the wheel sizes what is under the pointer by two, and says it for a moment"
_m(M, "	if x then Point(x, y) end\n	if Mover.over then", "	if Mover.over or chosen then", "the wheel sizes what was last pointed at", _W)
_m(A, "	note = { id = id, size = size, limited = limited, left = NOTE }\n", "	note = { id = id, size = size, limited = limited, left = 60 }\n", "the number stays", _W)
_Z = "snapping lines up to the nearest of the middle, the others, their usual gap and the edge"
_m(M, "if d <= SNAP and (not bestD or d < bestD) then", "if d <= SNAP and not bestD then", "the first in reach wins over a nearer one", _Z)
_m(M, "		Try(-low, (box and box[2 * i] or c + h) + GAP)\n", "", "no usual gap beside another", _Z)
_m(M, "		Try(-low, lo + EDGE)\n", "", "no snap to the near edge", _Z)
_m(M, "		Try(0, (lo + hi) / 2)\n", "", "no snap to the middle of the screen", _Z)
_D = "a drag lines up with a guide line, and with Alt or Snap off it stays to the point"
_m(M, "	d.whole = Mover.SnapOn() and not free\n", "	d.whole = Mover.SnapOn()\n", "Alt lines up all the same", _D)
_m(M, "	d.whole = Mover.SnapOn() and not free\n", "	d.whole = not free\n", "Snap off lines up all the same", _D)
_m(M, "			if d.whole then x, y = Round(x), Round(y) else", "			if true then x, y = Round(x), Round(y) else", "a free place is rounded to a point", _D)
_m(A, "	guides[1]:SetShown(gx ~= nil)\n", "	guides[1]:SetShown(false)\n", "no guide line", _D)
_V = "overlapping pieces stay, outlined red, and the line says what it means"
_m(A, "	Colour(f.white, o.red and RED or WHITE)\n	f.red = o.red == true\n", "	f.red = false\n	o.red = nil\n", "an overlap is white", _V)
_m(P, "	return slot.keyLabel == nil and ns.db.profile.moments.clickThrough ~= true\n", "	return true\n", "with Click casts off it is red all the same", _V)
_m(A, "	return out, OnBar(p)\n", "	return out, false\n", "a card over the action bar says nothing", "a card over an action button says so, and a hidden bar nothing")
_m(A, "b.IsVisible and ns.plain(b:IsVisible()) == true then", "b.IsVisible then", "a hidden action bar is spoken of", "a card over an action button says so, and a hidden bar nothing")
_Y = "what is dropped onto the row at its usual place moves no card of it"
_m(G, "	if moved then Moments.Place() end\n	return a, b\n", "	if moved then Groups.List()[1].place = \"under\" Moments.Place() end\n	return a, b\n", "the row steps aside for what is dropped on it", _Y)
_m(M, "	Mover.Steady(function() p.thing.save(x, y) end)\n", "	p.thing.save(x, y)\n", "the row steps aside for the prompt", _Y)
_m(B, "	if not p and any then Put(\"try\") end\n", "	if not p then Put(\"try\") end\n", "Try it with no card to try", "with no card on there is the prompt, Snap and Done")
_m(M, "		if middle then t.save(p.x, p.y) end\n", "", "the prompt slides as a corner is drawn", "with no card on there is the prompt, Snap and Done")
_Q = "Try it plays in place and any click or key ends it"
_m(M, "	if trying then return Mover.EndTry end\n", "", "a key does not end Try it", _Q)
_m(M, "	if trying then return Mover.EndTry() end\n	local x, y = Pointer()\n", "	local x, y = Pointer()\n", "a click does not end Try it", _Q)
_m("Modules/Combat/TryIt.lua", "		if over then return over() end\n", "", "Try it never ends in the move screen", _Q)
_m(M, "	return x / s - sw / 2, y / s - sh / 2\n", "	return x - sw / 2, y - sh / 2\n", "at a small UI scale the hand is elsewhere", "at UI scale 0.64 the hand and the pieces meet")
_m(M, "	elseif chosen and not asking then\n", "	elseif asking then\n		Mover.Ask(false)\n	elseif chosen then\n", "Escape goes round in a ring", _X)
_m(M, '	if key == "ENTER" and asking then return host and host.done end\n', "", "Enter at the question opens the chat", _X)
_I = "a press that changes nothing is no step"
_m(M, "	elseif not Same(before, Mover.Snapshot()) then\n", "	else\n", "a gap already at nothing is a step", _I)
_m(G, "if not list[i] or fits < want and fits == SizeOf(list[i]) then return false end", "if not list[i] then return false end",
   "a size the screen stopped is a step", _I)
_H = "the one row has a way back to its usual place"
_m(P, "away = g.place == nil and Groups.Count() == 1 or nil,", "", "a row dragged away has no way back", _H)
_K2 = "a row or column turned, or drawn by its side, stays whole on the screen, and clear of the prompt where it was at a usual place"
_m(G, "		if not g.place and p then KeepWhole(g, i, was or p) end\n", "", "a column hangs below the screen", _K2)
_m(G, "	local prompt = was.place and PromptMove.Box()\n", "	local prompt = nil\n", "a column runs through the buff prompt", _K2)
_m(G, "		g.perLine = Groups.Lines(#keys, g.perLine)[1] - 1\n", "		break\n", "twelve cards are one column too long for the screen", _K2)
_m(G, "	if b[1] < -sw / 2 or b[2] > sw / 2 or b[3] < -sh / 2 or b[4] > sh / 2 then return end\n", "", "a group put half off the screen is pulled in by its turn", _K2)
