# Mutations for how the move screen moves, sounds and answers (tests/scenarios/move-motion.lua).
# Each names the scenario that has to catch it.
#
# Run by selftest.py with mutate() in scope.

M, A, B = "Prompt/Move.lua", "Prompt/MoveArt.lua", "Prompt/MoveBar.lua"
T, S, N = "Prompt/MoveTools.lua", "Prompt/MoveStyle.lua", "Prompt/MoveMotion.lua"
P = "Modules/Combat/Placement.lua"


def _m(file, old, new, label, expect):
    mutate(file, old, new, "move-motion: " + label, expect="move-motion: " + expect, script="runscenarios.py")


_REST = "with nothing on its way nothing is drawn and nothing runs"
_m(N, "	if not running then return false end\n", "	if not running then return true end\n", "it is drawn anew every frame", _REST)
_m(N, "then motions[key] = nil else any = true end\n", "then m.at = 0 any = true else any = true end\n", "a motion begins again at its end", _REST)
_HAND = "what the hand holds is where the pointer is, in the same frame"
_m(M, "	d.piece.by.Put(d.piece, d.x, d.y)\n", "	d.piece.by.Put(d.piece, (d.x + (d.ex or d.x)) / 2, d.y)\n	d.ex = d.x\n", "what is held lags behind the hand", _HAND)
_m(P, "		if coming[c.key] and not sliding[c.key] then Stand(c.key, Groups.at[c.key].x, Groups.at[c.key].y) end\n", "", "taken in the first frame it hangs lower than the hand", _HAND)
_m(P, "	local large = 1 + (Mover.STYLE.lift - 1) * lifted\n", "	local large = Mover.STYLE.lift\n", "a card is large in one frame", _HAND)
_ASIDE = "cards step aside on the way of a held one, and a press takes one where it is seen"
_m(P, "	Mover.Glide(\"card \" .. key, 0, 1, seconds or SLIDE, ease)\n", "", "cards jump aside", _ASIDE)
_m(M, "			if c.key and cards then sx, sy = cards.Now(c.key) end\n", "", "a card on its way cannot be taken where it is seen", _ASIDE)
_ALL = "undo, a shape and a size send all cards together, and the outline goes with them"
_m(M, "	slide = slide or cards and cards.Slide or function(change) change() end\n", "	slide = function(change) change() end\n", "undo is a jump", _ALL)
_m(P, "	if any then Mover.Together(seconds or SLIDE, ease or \"out\") end\n", "", "the outline is there before the cards", _ALL)
_LAND = "let go in a place it flies there and is crossed by one light, let go alone by none"
_m(P, "		Land(p.first, x, y, size, seconds, ease)\n", "", "it is in its place at once", _LAND)
_m(A, "	Mover.Glide(\"shine\", 0, 1, 0.25, \"both\", 0.14)\n", "	Mover.Glide(\"shine\", 0, 1, 0.25, \"both\", 0.02)\n", "the light does not wait for the card", _LAND)
_m(M, "			Mover.Shine(d.into.land, d.into.out)\n", "", "no light on what has landed", _LAND)
_BACK = "Escape sends what is held back from where the hand has it"
_m(P, "offset[c.key] = not p.single and { c[1] + x - p.x, c[2] + y - p.y } or nil", "offset[c.key] = nil", "a group is back at once", _BACK)
_m(M, "return cards.Back(p, d.x, d.y, change)", "return cards.Back(p, p.x, p.y, change)", "one card begins its way back at its end", _BACK)
_CALM = "with calm effects chosen nothing travels, and nothing is lost"
_m(N, "	return db ~= nil and db.prompt.effects == \"calm\"\n", "	return false\n", "calm effects travel all the same", _CALM)
_BARS = "the bars leave as a drag begins and are back a moment after the drop, the bar from the edge"
_m(B, "			Mover.Glide(\"bar\", 1, 0, 0.12, \"in\", 0, true)\n", "", "the bar vanishes", _BARS)
_m(B, "		Mover.Glide(\"bar\", 0, 1, 0.16, \"out\", 0.15, true)\n", "", "the bar is back at once", _BARS)
_m(T, "		Mover.Glide(\"tools\", v, 0, 0.12, \"in\", 0, true)\n", "", "the toolbar vanishes", _BARS)
_TOOLS = "the toolbar comes after the choice, glides where it belongs, and stops under a hand that comes onto it"
_m(T, "		Mover.Glide(\"tools\", 0, 1, 0.16, \"out\", 0.10, true)\n", "", "the toolbar is there at once", _TOOLS)
_m(T, "			place.left, place.y = at[1], at[2]\n", "", "the toolbar slips from under a hand that has just come onto it", _TOOLS)
_LINE = "the light rests, then travels, and the outline from one thing to the next"
_m(A, "box, much = Mover.Seen(\"lead\", p.id, box, LINE), Fresh(\"lead\")", "much = Fresh(\"lead\")", "the outline jumps from one thing to the next", _LINE)
_m(A, "			Mover.Glide(\"gone\", 1, 0, 0.10, \"in\", 0, true)\n", "", "the outline vanishes", _LINE)
_UP = "the cards are up within a third of a second, however many, and any can be taken at once (%d)"
_m(P, "	local apart = math.min(0.02, (whole - each) / math.max(1, #keys - 1))\n", "	local apart = 0.02\n", "sixteen cards take half a second", _UP % 16)
_m(A, "	if cards then cards.Come(first and 0.05 or 0, first and 0.30 or 0.25) end\n", "", "the cards are there at once", _UP % 5)
_FIRST = "a new player is told once that it can be dragged, until the first drag"
_m(A, "	known.moveSeen, first = true, nil\n", "", "a new player is told again after the first drag", _FIRST)
_m(A, "	local p = showing and not held and", "	local p = showing and", "it is said while something is held", _FIRST)
_m(A, "known.moveSeen = (tonumber(known.moveSeen) or 0) + 1 end", "known.moveSeen = 0 end", "it is said at every visit without a drag", "the first line goes for good when the screen was ended twice without a drag")
_m(A, "			for _, q in ipairs(Mover.Pieces()) do free = free and not Shared(q.box, try) end\n", "", "what a new player is told lies on another card",
   "the line to a new player covers no piece, whatever stands over the group")
_ONCE = "after the first drag of a group one line says that the tag takes one card, once ever"
_m(A, "	if oneUp then Told().moveOne, one, oneUp = true, false, false end\n", "", "the line by the tag never goes", _ONCE)
_AGAIN = "a click on a card of the chosen group chooses that card, between the cards the group"
_m(M, "		id = one and one.id or id\n", "", "a click on a card of the chosen group chooses the group", _AGAIN)
_WHEEL = "the wheel over a number is its two buttons, and over the rest of a bar nothing"
_m(S, "	return less:IsShown() and more:IsShown() and x >= less.from and x <= more.from + S.step\n", "	return true\n", "the wheel over any part of a bar sizes", _WHEEL)
_m(S, "		f:EnableMouseWheel(true)\n		f:SetScript(\"OnMouseWheel\", function(self, delta)", "		f:SetScript(\"OnMouseWheel\", function(self, delta) if true then return end", "the wheel over a number does nothing", _WHEEL)
_WOULD = "a shape pointed at draws the outline the group would have, and makes it so"
_m(T, "		preview = box and { p.id, box } or nil\n", "", "a shape pointed at shows nothing", _WOULD)
_m(T, "			preview = nil\n			if shape", "			if shape", "what it would be stays once it is", _WOULD)
_NO = "what can go no further says so, and is no step"
_m(B, " else Mover.Refuse(\"all\") end\n", " end\n", "all cards at their most say nothing", _NO)
_m(M, "	if want == now or limited then Mover.Refuse(\"size\") end\n", "", "a size at its most says nothing", _NO)
_m(T, " else Mover.Refuse(\"gap\") end\n", " end\n", "a gap at nothing says nothing", _NO)
_m(M, " then Mover.Refuse(\"line\") end\n", " then return true end\n", "an arrow with nowhere to go says nothing", _NO)
_HEARD = "each thing done is heard once, pointing never, and a client without the sound is silent"
_m(N, "		if caught and GetTime() - caught < 0.1 - 1e-6 then return end\n", "", "a held button rattles", _HEARD)
_m(N, "	if Mover.Trying() or _G.InCombatLockdown() or ns.PromptMove.Fighting() then return end\n", "", "a fight begins with a click of the move screen", _HEARD)
_m(M, "		if not still then Mover.Sound(\"drop\") end\n", "", "letting go is silent", _HEARD)
_m(N, "		if type(kits[each]) == \"number\" then return play(kits[each], \"SFX\") end\n", "		return play(kits[each], \"SFX\")\n", "a sound the client has not is asked of it",
   "where a client has no sound of that name the next is taken, or none")
_CROSS = "the pointer is arrows while something is dragged, and the client's own again on every way out"
_m(M, "	held, pressed = nil, nil\n	Mover.Cursor(false)\n", "	held, pressed = nil, nil\n", "Escape leaves the arrows", _CROSS)
_m(M, "	held = nil\n	Mover.Cursor(false)\n	if InCombatLockdown() then return end\n", "	held = nil\n	if InCombatLockdown() then return end\n", "letting go leaves the arrows", _CROSS)
_FIGHT = "a fight in the middle of %s finds everything at its end"
_m(A, "	if not on and not gently then\n", "	if false then\n", "the dark fades on into a fight", _FIGHT % "a drag")
_m(M, "		Mover.ShowArt(false)\n		return\n", "		return\n", "a screen just closed fades on into a fight", _FIGHT % "the end")
_m(M, "	Mover.ForgetMotion()\n	local was = host\n", "	local was = host\n", "motions go on once it is closed", _FIGHT % "a flight")
_DONE = "Done lets it fade and ends its own script, and what fades takes no click"
_m(S, "		if not Mover.IsOpen() then return end\n		onClick(b)\n", "		onClick(b)\n", "a bar that fades away still does things", _DONE)
_m(A, "		if leaving <= 0 then Gone() else", "		if leaving > 0 then", "the glass stays after Done", _DONE)
_m(A, "		if a == 0 then self:Hide() end\n", "", "the dark stays after Done", _DONE)
_m(A, "		if leaving then Gone() end\n", "", "opened again at once it goes on fading", _DONE)
_m(A, "thick = math.max(1, 768 / high / scale / 1.5) end\n", "end\n", "a line is under a pixel", "on a screen 768 high at UI scale 0.64 the outline is a pixel at least")
_m(A, "	glass:SetScript(\"OnEvent\", function() ns.Guard(\"move screen\", Mover.Rescaled) end)\n", "	glass:SetScript(\"OnEvent\", function() end)\n", "another UI scale is not measured",
   "another UI scale with the screen up is measured again, and nothing is lost")
_m(B, "math.max(sw - 2 * (beside + BESIDE + 8), Mover.Wide(parts.all) + 340))\n", "sw)\n", "in long words a plate leaves a small screen", "in the longest words every plate of the bar is whole on a small screen")
