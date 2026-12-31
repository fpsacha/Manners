# The words of the fight cards (Modules/Combat/CardWords.lua): every fault is caught by the
# scenario of tests/scenarios/card-words.lua that names it.
#
# Run by tests/selftest.py with mutate() in scope.

W = "Modules/Combat/CardWords.lua"
G = "Modules/Combat/Groups.lua"
CARD = "Modules/Combat/MomentsCard.lua"
LAYOUT = "Modules/Combat/Layout.lua"
PLACE = "Modules/Combat/Placement.lua"
MOVE = "Prompt/Move.lua"


def _t(file, old, new, label, expect):
    mutate(file, old, new, "card-words: " + label, expect="card-words: " + expect, script="runscenarios.py")


_USUAL = "every word is whole and beside no icon but its own, 32 to 112, in eight languages (usual letters)"
_WIDE = "every word is whole and beside no icon but its own, 32 to 112, in eight languages (wide letters)"
_t(W, "	Card.HangWord(word, owner, side, text.dx)\n", "	Card.HangWord(word, owner, side, text.dx)\n	word:SetWidth(70)\n",
   "the client is given a width to cut at", _USUAL)
_t(W, "	Words.SetFont(ruler, path, high)\n", "	Words.SetFont(ruler, STANDARD_TEXT_FONT, high)\n",
   "a word is measured in other letters than it is drawn in", _WIDE)
_t(W, "local LEAST, APART, OUTLINE = 11,", "local LEAST, APART, OUTLINE = 8,", "letters too small to read", _WIDE)
_t(G, "(stands and text[k].wide or text[k].tall)", "(stands and sizes[k] or text[k].tall)", "a long word lies on the next column", _USUAL)
_t(G, "		spread = g.place and not g.gap and GAP_MAX - GAP or nil }\n", "		}\n", "a row makes no room for its words", _USUAL)
_t(W, "			tall = math.max(way.lines * high, size", "			tall = math.max(high, size", "the second line of a word lies on the cards under it", _USUAL)

_TURN = "a row's words give way in turn: two lines, then smaller letters, then all of them or none"
_t(W, "	if not All(false) and not All(true) then\n", "	if not All(false) then\n", "no word breaks", _TURN)
_t(W, "				if Touch(i) and card and card.short and", "				if false and card.short and", "a long name takes the words of the whole row", _TURN)
_t(W, "(ways[i].wide + ways[i + 1].wide) / 2 + APART > apart[i]", "math.max(ways[i].wide, ways[i + 1].wide) + APART > apart[i]",
   "a short word keeps the room it does not need", _TURN)
_t(G, "local function KeepGap(g, p) if not g.gap and p.gap ~= GAP then g.gap = p.gap end end\n", "local function KeepGap() end\n",
   "a row that made room closes up as it is dragged", _TURN)

_ONE = "one size of letters for one size of icon, whichever group and whatever kind of card"
_t(W, "				again = true\n", "				again = false\n				highs[i] = low\n				fits[i] = Fit(entry, math.max(entry.least or LEAST, Card.WordHeight(entry.cards[1].size)))\n",
   "every group has letters of its own", _ONE)

_TILE = "a card under the game's tile writes its word where the others do, and one that is true with the buff up"
_t(CARD, "	return slot.tiled == true and slot.row.own ~= nil and", "	return slot.row.own == nil and", "the word says gone while the buff is up", _TILE)

_NAME = "a person's name on the cure is whole or gives way to the ailment"
_t(LAYOUT, "	if not wide or wide > text.room then look.word:SetText(text.said[other] or other) end\n", "", "a long name runs into the next word", _NAME)
_t(LAYOUT, "	Layout.Say(look, look.says or \"\", look.other)\n", "	look.word:SetText(\"\")\n", "a card drawn anew says nothing", _NAME)

_EDGE = "at the screen's edge and by another group's card the words go where they can be read"
_t(G, "local bad, crossed = b[1] < -sw / 2 or b[2] > sw / 2 or b[3] < -sh / 2 or b[4] > sh / 2, false\n", "local bad, crossed = false, false\n", "a word past the screen's edge stays there", _EDGE)
_t(G, "				if Cross(b, IconBox(q, s)) then bad = true elseif word and Cross(b, word) then crossed = true end\n", "", "a word on another group's card stays there", _EDGE)
_t(G, "				own.dx = (text.dx or 0) - over * way\n", "				own.dx = 0\n", "a word under a card at the edge is half off it", _EDGE)

_SNAP = "snapping and the outline of a card go by how wide its word is"
_t(MOVE, "		Try(high, hi - EDGE, \"high\")\n", "		Try(half, hi - EDGE, \"high\")\n", "a card snaps to the edge with its word over it", _SNAP)
_t(MOVE, "		Try(high, (box and box[2 * i - 1] or c - h) - GAP, what, far)\n", "		Try(half, c - h - GAP, what, far)\n", "a card snaps onto another's word", _SNAP)
_t(PLACE, "	if not word then return b end\n", "	if word then return b end\n", "the outline of one card leaves its word out", _SNAP)
