# Mutations for what a player may do in the move screen beyond one drag at a time
# (tests/scenarios/move-free.lua). Each names the scenario that has to catch it.
#
# Run by selftest.py with mutate() in scope.

M, A, B = "Prompt/Move.lua", "Prompt/MoveArt.lua", "Prompt/MoveBar.lua"
T, S = "Prompt/MoveTools.lua", "Prompt/MoveStyle.lua"
P, G = "Modules/Combat/Placement.lua", "Modules/Combat/Groups.lua"


def _m(file, old, new, label, expect):
    mutate(file, old, new, "move-free: " + label, expect="move-free: " + expect, script="runscenarios.py")


_RUN = "All cards goes on from what is there, never from before a shape, a side or another profile"
_m(G, "return run ~= nil and run.of == Kept() and Equal(run.now, Groups.List()) end", "return run ~= nil and Said(run.now) == Said(Groups.List()) end", "All cards turns a group back", _RUN)
_m(G, "	if not GoesOn(pulled) or now - pulled.at > 2 then", "	if not pulled or now - pulled.at > 2 then", "the page's slider turns a group back", _RUN)
_FADE = "the toolbar takes no click as it fades, and none of its buttons fails"
_m(T, "		Takes(false)\n", "", "the toolbar takes the mouse as it fades", _FADE)
_m(T, "		if leaving or not Chosen() then return end\n		Mover.Do(function(...)\n			local p = Chosen()\n			if p then fn(p, ...) end\n", "		Mover.Do(function(...)\n			local p = Chosen()\n			fn(p, ...)\n",
   "a button that fades fails", _FADE)
_m(T, "		Takes(true)\n", "", "the toolbar comes back dead", _FADE)
_EDGE = "at the screen's edge the toolbar has room for what its own buttons bring"
_m(T, "math.min(sw - 2 * EDGE, w + Later(p, keys))", "w", "the toolbar grows off the screen", _EDGE)
_m(T, "	if stays and place.side == \"left\" and #keys > last then\n", "	if false then\n", "the toolbar grows over the card", _EDGE)

_CLEAR = "a shape a button makes stands clear of the others, near by, and back in the old one it is back"
_m(G, "	if clear and not was.place then x, y = Aside(", "	if false then x, y = Aside(", "a row lands on the next card", _CLEAR)
_m(G, "		if not Cross(was.box, b) then out[#out + 1] =", "		if true then out[#out + 1] =", "a shape is pushed off what it lay on", _CLEAR)
_m(G, "			local word = WordBox(p, spot)\n			if word then Add(word) end\n", "", "a row lands on a word", _CLEAR)
_m(G, "	if clear and slid and slid.key == g.keys[1] and g.x == slid.tox and g.y == slid.toy then g.x, g.y = slid.x, slid.y end\n", "", "a group wanders with every shape", _CLEAR)
_m(P, "	local after = across and Shape(p, across, Groups.WouldShape, true)\n", "	local after = across and Shape(p, across, Groups.WouldShape)\n", "a shape is shown where it will not be", _CLEAR)
_NONE = "where there is no free place near by a shape stays, and what it covers is red"
_m(G, "if free and math.max(math.abs(nx - x), math.abs(ny - y)) <= math.max(w, h) then return nx, ny end", "if free then return nx, ny end", "a shape goes across the screen for a place", _NONE)
_m(A, "				if q.id then _, on = Red(q) end\n", "", "the picture of a shape hides what it covers", _NONE)
_NEAR = "the picture that is nearest is white, a row is as long as the screen, a block the squarest"
_m(P, "shape == \"block\" and Squarely(p.n) or Longest(p.placed)", "shape == \"block\" and Squarely(p.n) or math.min(p.n, COLUMNS)", "a row of twelve is two lines", _NEAR)
_m(P, "	if p.upright then return \"column\" end\n", "	if p.upright and p.lines == 1 then return \"column\" end\n", "a column on two lines is none", _NEAR)
_m(P, "(p.upright or across == p.across) then return nil end", "false then return nil end", "the shape it is in is shown as another", _NEAR)
_ALL = "One row and Tidy up are shown before they are done, and Tidy up leaves every size alone"
_m(G, "	if own or size ~= a.size then\n", "	if false then\n", "a card that joins by Tidy up loses its size", _ALL)
_m(P, "		out[#out + 1] = moves and seen or { still = true }\n", "		out[#out + 1] = seen\n", "what stays is drawn as if it went", _ALL)
_m(B, "		Mover.Foresees(parts[key], function() return Mover.Cards() and Mover.Cards().WouldAll(what) end)\n", "", "Tidy up is a leap in the dark", _ALL)

_BOX = "a box drawn on empty ground chooses what it touches, to be moved and sized together"
_m(M, "				rope = { pressed.x, pressed.y,", "				pressed = { pressed.x, pressed.y,", "a drag on empty ground does nothing", _BOX)
_m(P, "Groups.MoveAll(p.which, x - p.x, y - p.y)", "Groups.Move(p.which[1], x, y)", "only one of several moves", _BOX)
_m(G, "			g.x, g.y = Tenth(from.x + (g.x - from.x) * share), Tenth(from.y + (g.y - from.y) * share)\n", "", "several sized together run into each other", _BOX)
_m(G, "	if not GoesOn(bundle) or table.concat(", "	if true or table.concat(", "several wear off as they are stepped", _BOX)
_m(M, "	local set = exact and p.by.Exactly or p.by.SetSize\n", "	local set = p.by.SetSize\n", "a number typed for several is only the largest's", _BOX)
_CTRL = "Ctrl and a click adds a group and takes it away, and a box adds with Ctrl"
_m(M, "	if at.key and Ctrl() and Mover.Cards() then\n", "	if false then\n", "Ctrl and a click chooses one", _CTRL)
_m(P, "		if Groups.at[each].group == at.group then gone = true else", "		if false then gone = true else", "one of several cannot be taken away", _CTRL)
_m(M, "with = Ctrl() and Find(chosen) or nil }", "with = nil }", "a box with Ctrl begins anew", _CTRL)
_m(M, "		chosen, rope, pressed, dirty = rope.was, nil, nil, true\n", "		rope, pressed, dirty = nil, nil, true\n", "Escape in a box keeps what it had chosen", _CTRL)
_ONE = "several are made one group as they stand, every card as big as it was, and a group is taken apart in place"
_m(G, "local upright, mine, parts, most = all.h > all.w,", "local upright, mine, parts, most = false,", "cards over each other are made a row", _ONE)
_m(G, "		for _, key in ipairs(g.keys) do if not shown[key] then table.insert(list[i].keys, key) end end\n", "", "a card that is off is lost as its group is taken apart", _ONE)
_m(G, "size = spot.size, gap = g.gap, keys = { key }", "gap = g.gap, keys = { key }", "a card taken out of its group changes size", _ONE)
_m(T, "			Mover.Choose(id)\n", "", "what a group was made of is not chosen", _ONE)
_WAR = "a fight in the middle of a box or of several keeps everything"
_m(M, "	pressed, rope = nil, nil\nend\n", "	pressed = nil\nend\n", "a box goes on into the fight", _WAR)

_TYPE = "a number is typed: Enter sets it, Escape and a press elsewhere leave it"
_m(S, "				if value and done then Mover.Do(done.set, value) end\n", "", "a number typed does nothing", _TYPE)
_m(M, "	if not open or button ~= \"LeftButton\" or InCombatLockdown() then return end\n	Mover.EndField()\n", "	if not open or button ~= \"LeftButton\" or InCombatLockdown() then return end\n", "a press elsewhere leaves the field", _TYPE)
_m(T, "typed / (percent and 100 or 1)", "typed", "the prompt's size is typed in hundreds", _TYPE)
_m(M, "	if Mover.Typing() then return nil end\n", "", "Enter in a field closes the screen", _TYPE)
_EVEN = "the steps land on even numbers, and with Shift go by one"
_m(M, "	if steps > 0 then return (math.floor(v / 2 + 1e-6) + steps) * 2 end\n	return (math.ceil(v / 2 - 1e-6) + steps) * 2\n", "	return v + 2 * steps\n", "an odd size stays odd", _EVEN)
_m(P, "Groups.Step(one and steps or 2 * steps, not one)", "Groups.Step(2 * steps, true)", "Shift does nothing for all cards", _EVEN)

_GAPS = "a card catches as far from its neighbour as the next two are, and in the middle between two"
_m(M, "			Try(b[i] + b[i + 2] + to - from + half, \"after\", a, b)\n", "", "nothing helps to an even line", _GAPS)
_m(M, "			if to - from > 2 * half then Try((from + to) / 2, \"between\", a, b) end\n", "", "nothing helps to the middle between two", _GAPS)
_m(A, "		Guide(i + 2, pair)\n", "", "the way it is as long as is not shown", _GAPS)
_m(A, "	g.mark:SetShown(mark ~= nil)\n", "	g.mark:SetShown(false)\n", "the edge it lined up with is not marked", _GAPS)
_WORD = "a covered word is marked, with nothing said, and only the covered card is outlined red"
_m(A, "					Word(b.word, here)\n", "", "a covered word is silent", _WORD)
_m(A, "local function RedOf(c) return { box = Mover.Grown(Mover.CellBox(c), 5), red = true } end", "local function RedOf(c) return { box = Mover.Outline(Mover.Find(\"g:\" .. c.key)), red = true } end", "the whole group is red for one card", _WORD)
_m(A, "				if patch then bad = bad + (patch[2] - patch[1]) * (patch[4] - patch[3]) end\n", "", "the line lies on a card", _WORD)
_m(P, "			and Clicks(key) and Clicks(other) then return at.level end\n", "			and false then return at.level end\n", "the chosen card is drawn over the one that takes the click", _WORD)
_UP = "what is chosen lies over what stands back, and is on its own level again after"
_m(P, "	return at.level + RAISED\n", "	return at.level\n", "a faint card lies over a chosen one", _UP)
_m(G, " elseif word and Cross(b, word) then crossed = true end\n", " end\n", "words turn onto others' words", "a column's words go to the side where they can be read, others' words counted")

_ASK = "while it is asked whether to keep the changes nothing can be taken hold of, and Keep is where Done was"
_m(M, "	if #undo > 1 and not asking then return Mover.Ask(true) end\n", "", "one press throws a visit's work away", _ASK)
_m(A, "grips = first and not asking and p.by.Size(p) ~= nil, sides = not asking and chosen and", "grips = first and p.by.Size(p) ~= nil, sides = chosen and", "corners stay while it asks", _ASK)
_m(B, "	aside = keys == ASK and stood and (stood - wide) / 2 or 0\n", "	aside = 0\n", "Keep is elsewhere than Done was in long words", _ASK)
_TAG = "the tag has the card's word and a grip, and says what it is for once the pointer rests on it"
_m(A, "		tag.text:SetText(worded and cards.Card(tagged).name or \"\")\n", "", "the tag hides which card it is", _TAG)
_m(A, "and w > cell then\n", "and false then\n", "in a row the tag lies over the neighbours' words", _TAG)
_m(A, "since >= TOLD and since - (elapsed or 0) < TOLD then Mover.Stale() end", "false then Mover.Stale() end", "the grip never says what it is for", _TAG)
_CORNER = "the first corner pointed at says that it sizes, once ever, and arrows show which way"
_m(A, "		Told().moveCorner, corner, cornerUp = true, false, false\n", "		cornerUp = false\n", "every corner says that it sizes", _CORNER)
_m(A, "	arrows:SetShown(dir ~= nil)\n", "	arrows:Hide()\n", "no arrows by the pointer", _CORNER)
_SNOW = "every word has a dark ground, so it is read over snow"
_m(A, "	Squares(blots, words, under, 4, Sliced(S.shadowWord[3]), Fit)\n", "", "a word has no ground", _SNOW)
_m(S, "shadowWord = { 12, 0, 0.62 }", "shadowWord = { 12, 0, 0.10 }", "a word is lost over snow", _SNOW)
_m("Modules/Combat/MomentsCard.lua", "math.max(3, math.min(4, math.floor(size / 14 + 0.5)))", "math.max(3, math.floor(size / 14 + 0.5))", "a large card has a thick gold band", "the gold edge of a card is as thick at every size, to a point")
_m(B, "sw < 1400 and S.barMost or math.max(S.barMost, 0.45 * sw)", "S.barMost", "a long word is left out on a wide screen", "on a wide screen the bar keeps every word, however long")
