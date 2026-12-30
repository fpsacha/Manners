# Mutations for the row of fight cards: where it stands (tests/scenarios/onerow.lua) and
# how a card is seen (tests/scenarios/onerow-card.lua).
#
# Run by tests/selftest.py with mutate() in scope.

ROW = "Modules/Combat/Row.lua"
CARD = "Modules/Combat/MomentsCard.lua"
MOMENTS = "Modules/Combat/Moments.lua"
SENSE = "Modules/Combat/MomentsSense.lua"


def _t(file, old, new, label, expect):
    mutate(file, old, new, "onerow: " + label, expect="onerow" + expect, script="runscenarios.py")


# ------------------------------------------------ the shape
_LINES = ": one to six cards are one centred line, seven and more two or more, eight a line at most"
_t(ROW, "ONE_LINE, LINE_MAX = 6, 8", "ONE_LINE, LINE_MAX = 7, 8", "seven cards on one line", _LINES)
_t(ROW, "math.ceil(n / LINE_MAX)", "math.ceil(n / 10)", "ten cards on a line", _LINES)
_t(ROW, "+ (i <= n % lines and 1 or 0) end", "end", "a card left out of every line", _LINES)
_t(ROW, "row and row.size or (n > ONE_LINE and MANY or USUAL)", "row and row.size or USUAL", "many cards at the usual size", _LINES)
_t(ROW, "local UNDER, OVER, ASIDE = 284,", "local UNDER, OVER, ASIDE = 340,", "the row up on the buff prompt's place", _LINES)
_t(ROW, "{ -(count - 1) * pitch / 2 + (k - 1) * pitch, h", "{ -w / 2 + cell / 2 + (k - 1) * pitch, h",
   "a short line is not centred", _LINES)
_SIDES = ": at your left and right the row stands upright, over and under you it lies"
_t(ROW, '	if row.place == "left" or row.place == "right" then return row.place end\n', "", "at your left it lies down", _SIDES)
_t(CARD, '	elseif side == "left" then\n		word:SetPoint("RIGHT", owner, "LEFT"', '	elseif side == "right" then\n		word:SetPoint("RIGHT", owner, "LEFT"',
   "the words of an upright row on the inner side", _SIDES)

# ------------------------------------------------ the place
_CLEAR = ": whole on the screen, no card on another, on the buff prompt or on a fight button, wherever they are"
_t(ROW, "	if not onto then return x, y, nil, fits end\n", "	do return x, y, onto, fits end\n", "the row stays on what it sits on", _CLEAR)
_t(ROW, "	x, y = In(x, y)\n", "", "the row runs off the screen", _CLEAR)
_t(ROW, "	if free and free.Applies() then Button(free:Button()) end\n", "", "the row covers break free", _CLEAR)
_t(ROW, "	local step = words and cell + word + WORD_GAP or pitch\n", "	local step = pitch / 2\n", "the second line over the first", _CLEAR)
_SMALL = ": on a small screen the cards are drawn smaller rather than off it"
_t(ROW, "		if clear or size <= LEAST then break end\n", "		do break end\n", "a big row on a small screen", _SMALL)
_PROMPT = ": moving the buff prompt moves no card, but one put on the row pushes it clear"
_t(MOMENTS, "	-- Once more clear of whatever moved since, and whole on the screen.\n	Place()\n", "", "the place is not looked at before a pull", _PROMPT)
_ORDER = ": the order is the player's, a new card joins at the right end, one switched off keeps its position"
_t(ROW, "		row.order[#row.order + 1] = slot.row.key\n		at[slot.row.key] = #row.order\n",
   "		table.insert(row.order, 1, slot.row.key)\n		at[slot.row.key] = 0\n", "a new card pushes in at the left", _ORDER)
_t(ROW, "	Row.Order(slots)\n", "	Row.ByReason(slots)\n", "the saved order is not read", _ORDER)
_SAVE = ": a place dragged is kept, the row moved as one, and put back by Reset"
_t(ROW, "		row.x, row.y, onto = Row.placed.x, Row.placed.y, Row.placed.onto\n", "", "a place on the prompt is kept as asked", _SAVE)
_t(ROW, "		row.upright = Row.placed and Row.placed.upright or nil\n", "", "an upright row lies down as it is dragged", _SAVE)
_t(ROW, "	if InCombatLockdown() or not row then return false end\n	change(row)", "	if not row then return false end\n	change(row)",
   "the row is changed in a fight", _SAVE)
_MEND = ": settings gone wrong are mended"
_t(ROW, '		if row.place == "free" then row.place = "under" end\n', "", "a free row with no place", _MEND)
_t(ROW, '	if row.frame ~= "plain" and not Card.IsFrame(row.frame) then row.frame = "plain" end\n', "", "a frame nobody painted", _MEND)

# ------------------------------------------------ a profile from before
_NEVER = ": an old profile that never moved a card gets the usual place, its switches and words, one reason together"
_t(ROW, "	if row.version == 1 then return false end\n", "", "a profile is carried over at every refresh", _NEVER)
_t(ROW, "		if fa ~= fb then return fa < fb end\n", "", "cards with one reason stand apart", _NEVER)
_t(ROW, "	if #cards > 0 then row.news = true end\n", "", "nobody hears that the cards became a row", _NEVER)
_MOVED = ": an old row that was moved keeps its middle, its order, its size and its frame"
_t(ROW, "			x, y = (math.min(unpack(xs)) + math.max(unpack(xs))) / 2,", "			x, y = xs[1],", "the row begins at its old middle", _MOVED)
_t(ROW, '	row.frame = Card.IsFrame(look) and look or "plain"\n', '	row.frame = "plain"\n', "a frame chosen is lost", _MOVED)
_t(ROW, "	if OldPercent(moments) ~= OLD.cardSize or", "	if false or", "a size chosen is lost", _MOVED)
_t(ROW, '	row.words = row.frame == "plain" or Old(moments, "neonText")\n', "	row.words = true\n", "an icon alone gets words", _MOVED)
_APART = ": old cards dragged one by one become a row at their middle, read as they stood"
_t(ROW, "	local upright = high - low > right - left\n", "	local upright = false\n", "stacked cards become a lying row", _APART)
_t(ROW, '	if stack or m.placesMigrated ~= true and m.layout ~= "free" then spots = {} end\n', "	if stack then spots = {} end\n",
   "a place nothing read moves the row", _APART)
_t(ROW, "			x, y = PromptMove.AttachOffset(side, w, h)\n", "			x, y = nil, nil\n", "a card beside the prompt counts as never placed", _APART)
_READY = ": nothing is carried over in a fight, nor before the buff prompt stands"
_t(ROW, "		and ns.Prompt.state.styleSerial ~= nil and not InCombatLockdown()\n", "		and ns.Prompt.state.styleSerial ~= nil\n",
   "a profile is carried over in a fight", _READY)
_SHARE = ": a settings string carries the row's look and order, never its place, and an older string is carried over"
_t("Commands.lua", '		["moments.row.place"] = true,\n', "", "a string carries where the row stands", _SHARE)
_t("Commands.lua", "	local SHARE_OLD_CARDS = { cardSize = 150, look = \"same\", neonText = false }\n", "	local SHARE_OLD_CARDS = {}\n",
   "an older string's look is lost", _SHARE)
_t(ROW, "	if pasted then return true end\n", "", "an older string moves the row", _SHARE)
mutate("Commands.lua", "		if version and said == 1 then table.remove(parts, version) end\n", "",
       "onerow: the usual settings make a string that says something",
       expect="onerow" + _SHARE, script="runscenarios.py")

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
_t(CARD, "	return math.min(size, math.floor((size + 20) * sq.icon / sq.box))\n", "	return size\n", "a wide frame lies on the next card", _FRAMES)
_t(CARD, "	art.gold:SetShown(sq == nil)\n", "	art.gold:Show()\n", "a frame over the gold edge", _FRAMES)
_WORDS = _C + "every action of every class has one or two words, and never only that it is needed"
_t(CARD, 'self_buff = L["Buff gone"]', 'self_buff = L["Needed"]', "a buff gone says only that it is needed", _WORDS)
_FIT = _C + "the word follows what the fight says, and is drawn smaller rather than on the next card"
_t(CARD, "		high = high - 1\n", "		break\n", "a long word runs into the next card's", _FIT)
_t(CARD, '	if STUNS[kind] then return L["Stunned"] end\n', "", "a stun is called something else", _FIT)
_t(CARD, "	slot.word:SetShown(slot.worded == true)\n", "	slot.word:Show()\n", "Word under card off is forgotten by a press", _FIT)
_HOVER = _C + "a bar that hovers at its limit does not make its card flicker, and each action may have its own limit"
_t(SENSE, "threshold + (slot.state == \"lit\" and HYSTERESIS or 0)", "threshold", "a card flickers at its limit", _HOVER)
mutate("Modules/Combat/Layout.lua", "	return x * k, y * k\nend\n", "	return x, y\nend\n",
       "onerow: a scaled buff prompt's centre is read unconverted",
       expect="card-places: a scaled buff prompt is measured in the screen's own units", script="runscenarios.py")
