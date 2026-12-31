# Mutations for the row of fight cards: where it stands (tests/scenarios/onerow.lua) and
# how a card is seen (tests/scenarios/onerow-card.lua).
#
# Run by tests/selftest.py with mutate() in scope.

ROW = "Modules/Combat/Groups.lua"
CARRY = "Modules/Combat/Carry.lua"
CARD = "Modules/Combat/MomentsCard.lua"
WORDS = "Modules/Combat/CardWords.lua"
MOMENTS = "Modules/Combat/Moments.lua"
SENSE = "Modules/Combat/MomentsSense.lua"


def _t(file, old, new, label, expect):
    mutate(file, old, new, "onerow: " + label, expect="onerow" + expect, script="runscenarios.py")


# ------------------------------------------------ the shape
_LINES = ": one to six cards are one centred line, seven and more two or more, eight a line at most"
_t(ROW, "ONE_LINE, LINE_MAX, PER_LINE_MAX = 6, 8,", "ONE_LINE, LINE_MAX, PER_LINE_MAX = 7, 8,", "seven cards on one line", _LINES)
_t(ROW, "math.ceil(n / (perLine or LINE_MAX))", "math.ceil(n / (perLine or 10))", "ten cards on a line", _LINES)
_t(ROW, "+ (i <= n % lines and 1 or 0) end", "end", "a card left out of every line", _LINES)
_t(ROW, "return n > ONE_LINE and MANY or USUAL end", "return USUAL end", "many cards at the usual size", _LINES)
_t(ROW, "local UNDER, OVER, ASIDE = 284,", "local UNDER, OVER, ASIDE = 340,", "the row up on the buff prompt's place", _LINES)
_t(ROW, "		local along = -length / 2\n", "		local along = -longest / 2\n", "a short line is not centred", _LINES)
_SIDES = ": at your left and right the row stands upright, over and under you it lies"
_t(ROW, 'g.place == "right" then side = g.place\n', 'g.place == "right" then side = "under"\n', "at your left it lies down", _SIDES)
_t(CARD, '	elseif side == "left" then\n		word:SetPoint("RIGHT", owner, "LEFT"', '	elseif side == "right" then\n		word:SetPoint("RIGHT", owner, "LEFT"',
   "the words of an upright row on the inner side", _SIDES)

# ------------------------------------------------ the place
_CLEAR = ": whole on the screen, no card on another or on the buff prompt, wherever it is"
_t(ROW, "	if not onto then return x, y, nil, fits end\n", "	do return x, y, onto, fits end\n", "the row stays on what it sits on", _CLEAR)
_t(ROW, "	x, y = In(x, y)\n", "", "the row runs off the screen", ": on a small screen the cards are drawn smaller rather than off it")
_t(ROW, "		local middle = i == 1 and 0 or next_ + gap + before\n", "		local middle = i == 1 and 0 or next_ - before\n", "the second line over the first", _CLEAR)
_SMALL = ": on a small screen the cards are drawn smaller rather than off it"
_t(ROW, "				if clear or size <= LEAST then break end\n", "				do break end\n", "a big row on a small screen", _SMALL)
_PROMPT = ": moving the buff prompt moves no card, but one put on the row pushes it clear"
_t(MOMENTS, "	-- Once more clear of whatever moved since, and whole on the screen.\n	Place()\n", "", "the place is not looked at before a pull", _PROMPT)
_ORDER = ": the order is the player's, a new card joins at the right end, one switched off keeps its position"
_t(ROW, "k and k + 1 or #g.keys + 1, key)", "k and k + 1 or 1, key)", "a new card pushes in at the left", _ORDER)
_SAVE = ": moved, the row stays to the point and as one, and Reset puts it back"
_t(ROW, "			g.upright = p.upright or nil\n			KeepGap(g, p)\n", "			KeepGap(g, p)\n", "an upright row lies down as it is dragged", _SAVE)
_t(ROW, '	if InCombatLockdown() or not moments or type(moments.groups) ~= "table" then return false end\n', '	if not moments or type(moments.groups) ~= "table" then return false end\n',
   "the row is changed in a fight", _SAVE)
_t(ROW, "			x, y = InReach(x, y, shape)\n", "			x, y, onto, clear = Groups.Settle(x, y, shape.w, shape.h, around)\n", "a row dropped on the prompt is pushed off it", _SAVE)
_MEND = ": settings gone wrong are mended"
_t(ROW, "		if not g.place and not g.x then\n", "		if false then\n", "a group with no place", _MEND)
_t(ROW, '	if row.frame ~= "plain" and not Card.IsFrame(row.frame) then row.frame = "plain" end\n', "", "a frame nobody painted", _MEND)
_t(ROW, '		if type(key) == "string" and not seen[key] then\n', '		if type(key) == "string" then\n', "a card in two groups at once", _MEND)
_t(ROW, "g.size = Number(g.size) and Clamp(g.size) or nil", "g.size = Number(g.size) and g.size or nil", "a size nobody can pick", _MEND)

# ------------------------------------------------ a settings string
_SHARE = ": a settings string carries the cards' look, groups and order, never a place, and an older string is carried over"
_t("Commands.lua", "			g.place, g.x, g.y, g.own = at.place, at.x, at.y, CopyValue(at.own)\n", "", "a string moves the row", _SHARE)
_t("Commands.lua", "	local SHARE_OLD_CARDS = { cardSize = 150, look = \"same\", neonText = false }\n", "	local SHARE_OLD_CARDS = {}\n",
   "an older string's look is lost", _SHARE)
_t("Commands.lua", "		for k, inner in pairs(v) do out[k] = CopyValue(inner) end\n", "		for k, inner in pairs(v) do out[k] = inner end\n",
   "undoing an import finds the groups changed", _SHARE)
_t("Commands.lua", 'Finite(own) and key .. "~" .. NumberText(own) or key', "key", "a card's own size is not in the string", _SHARE)
_t(CARRY, "	if pasted then\n", "	if false then\n", "an older string moves the row", _SHARE)
_t("Commands.lua", "		if version and said == 1 then table.remove(parts, version) end\n", "",
   "the usual settings make a string that says something", _SHARE)

# ------------------------------------------------ the card
_C = "-card: "
_COMES = _C + "a needed card is there in a tenth of a second and then stands still, its word under it"
_t(MOMENTS, "local FADE_IN, FADE_OUT, FADE_END = 0.1,", "local FADE_IN, FADE_OUT, FADE_END = 0.4,", "a card takes its time", _COMES)
_t(MOMENTS, "		Card.Ring(ring)\n", "", "no ring round a card just lit", _COMES)
_t(MOMENTS, "	if slot.fadeTo == 1 then return end\n	Card.Rest(slot)\n", "	Card.Rest(slot)\n	Still(slot, 0)\n", "a lit card comes again at every look", _COMES)
_GAME = _C + "a card only the game knows of looks as any other, with no ring and no sound of its own"
_t(CARD, "	slot.card = Card.Art(inner)\n", "	slot.card = Card.Art(mark)\n", "the edge stays while the game hides the card", _GAME)
_t(CARD, '	slot.word = inner:CreateFontString(nil, "OVERLAY", "GameFontHighlight")\n', '	slot.word = mark:CreateFontString(nil, "OVERLAY", "GameFontHighlight")\n',
   "the word stays while the game hides the card", _GAME)
_TWO = _C + "two lit together have one ring, none with Animations on Calm, and one sound in a second and a half"
_t(MOMENTS, "	if ring and (not rangAt or now - rangAt > RING_APART) then\n", "	if ring then\n", "a ring for each of two", _TWO)
_t(MOMENTS, " and (not soundAt or now - soundAt >= apart) then\n", " then\n", "a sound for each of two", _TWO)
_t(CARD, "	if not (lib and lib.FullEffects and lib.FullEffects()) then return end\n", "", "a ring with Animations on Calm", _TWO)
_PRESS = _C + "a press flashes white, also on the game's card, and the word comes back only if it is still needed"
_t(MOMENTS, "			Card.Press(slot)\n", "", "a press shows nothing", _PRESS)
_t(MOMENTS, "				if slot.pressSerial == serial then Card.Rest(slot) end\n", "", "the word is gone for good after a press", _PRESS)
_t(CARD, "	Card.Edge(slot.card, WHITE)\n	slot.wash:Show()\n	slot.word:Hide()\n", "	Card.Edge(slot.card, WHITE)\n	slot.wash:Show()\n",
   "the word stays through a press", _PRESS)
_t(MOMENTS, '	return slot.mouseOn == true and slot.state == "dark"\n', "	return false\n", "a dark card has no cover, so a click casts anyway", _PRESS)
mutate(MOMENTS, '	return slot.mouseOn == true and slot.state == "dark"\n', '	return slot.mouseOn == true and slot.state ~= "lit"\n',
       "onerow: a card the game shows keeps its cover, so a click does nothing",
       expect="combat-actions: one click casts where only the game knows; a dark card swallows it", script="runscenarios.py")
_END = _C + "what is lit as the fight ends goes softly, and takes no click while it does"
_t(MOMENTS, "			slot.leaving = true\n			slot.button:Show()\n", "			slot.leaving = true\n", "a lit card is gone as the fight ends", _END)
_t(MOMENTS, "			slot.button:Show()\n			slot.cover:Show()\n", "			slot.button:Show()\n			slot.cover:Hide()\n",
   "a click on a card going casts it out of a fight", _END)
_t(MOMENTS, "					if not InCombatLockdown() then slot.button:Hide() end\n", "", "an unseen button stays up after the fight", _END)
_PEEK = _C + "the pointer on a place only the game judges shows what a click there casts, faint and under the card"
_t(MOMENTS, '	if slot.state == "game" then slot.peek:Show() end\n', "", "a click casts what was never shown", _PEEK)
_t(MOMENTS, "	if was ~= \"game\" and slot.mouseOn and slot.button:IsMouseOver() then slot.peek:Show() end\n", "",
   "a pointer already there finds nothing", _PEEK)
_t(CARD, '	slot.peek = slot.face:CreateTexture(nil, "ARTWORK")\n', '	slot.peek = inner:CreateTexture(nil, "ARTWORK")\n',
   "the faint icon is hidden with the card", _PEEK)
_THROUGH = _C + "Click casts off lets every click through from the pull, and nothing shows under the pointer"
_t(MOMENTS, "	if was ~= \"game\" and slot.mouseOn and slot.button:IsMouseOver()", "	if was ~= \"game\" and slot.button:IsMouseOver()",
   "a reminder says a click casts", _THROUGH)
_FRAMES = _C + "every frame leaves the card's place and size as they are, its picture never on the next card"
_t(CARD, "	return math.min(size, math.floor((Card.Cell(size) + 8) * sq.icon / sq.box))\n", "	return size\n", "a wide frame lies on the next card", _FRAMES)
_t(CARD, "	art.gold:SetShown(sq == nil)\n", "	art.gold:Show()\n", "a frame over the gold edge", _FRAMES)
_WORDS = _C + "every action of every class has one or two words, and never only that it is needed"
_t(CARD, 'self_buff = L["Buff gone"]', 'self_buff = L["Needed"]', "a buff gone says only that it is needed", _WORDS)
_FIT = _C + "the word follows what the fight says, and is gone with Word under card off"
mutate(WORDS, "			if Touch(i) then return nil end\n", "", "onerow: a long word runs into the next card's",
       expect="card-words: a row's words give way in turn: two lines, then smaller letters, then all of them or none", script="runscenarios.py")
_t(CARD, '	if STUNS[kind] then return L["Stunned"] end\n', "", "a stun is called something else", _FIT)
_t(CARD, "	slot.word:SetShown(slot.worded == true)\n", "	slot.word:Show()\n", "Word under card off is forgotten by a press", _FIT)
_HOVER = _C + "a bar that hovers at its limit does not make its card flicker, and each action may have its own limit"
_t(SENSE, "threshold + (slot.state == \"lit\" and HYSTERESIS or 0)", "threshold", "a card flickers at its limit", _HOVER)
mutate("Prompt/Move.lua", "	return x * k - sw / 2, y * k - sh / 2\nend\n", "	return x - sw / 2, y - sh / 2\nend\n",
       "onerow: a scaled buff prompt's centre is read unconverted",
       expect="card-places: a scaled buff prompt is measured in the screen's own units", script="runscenarios.py")
