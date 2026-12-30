# Your own buff's card where the client hides your auras in a fight: the game's own tile
# over the lit card (tests/scenarios/own-tile.lua), and the short bar of the row's move
# (tests/scenarios/move-mode.lua).
#
# Run by tests/selftest.py with mutate() in scope.

TILE = "Modules/Combat/OwnTile.lua"
CARD = "Modules/Combat/MomentsCard.lua"
MOMENTS = "Modules/Combat/Moments.lua"
SENSE = "Modules/Combat/MomentsSense.lua"
PLACE = "Modules/Combat/Placement.lua"
BAR = "Prompt/MoveBar.lua"


def _t(file, old, new, label, expect):
    mutate(file, old, new, "own-tile: " + label, expect=expect, script="runscenarios.py")


_GONE = "own-tile: on WoW Forever a buff gone in the fight lights its card, whatever took it"
_t(SENSE, '		slot.game = { "own" }\n		return "game", "your own buff"\n', '		return "no", "your own buff"\n',
   "the card waits for the record", _GONE)
_t(TILE, "for _, id in ipairs(ranks) do ids[id] = true end", "ids[ranks[1]] = true",
   "only the best rank covers the card", _GONE)
_t(TILE, "{ includeSpellIDs = ids }", "{}", "any buff covers the card", _GONE)
_ALONE = "own-tile: a card only the game knows of has no ring, no sound and no fade that would let it through"
_t(MOMENTS, "	if slot.tiled then return Still(slot, 1) end\n", "", "the card fades in through its tile", _ALONE)
_t(MOMENTS, '~= "dark" and not (slot.tiled or slot.boxed) then left', '~= "dark" then left', "the card fades out through its tile", _ALONE)
_t(MOMENTS, "slot.tile.holder:SetFrameLevel(level + 5)", "slot.tile.holder:SetFrameLevel(level + 2)", "the tile lies under the card", _ALONE)
_BIG = "own-tile: the tile is as big as all the card draws, its word and its frame with it"
_t(TILE, "local whole = square and room or ns.MomentCard.Cell(size)", "local whole = ns.MomentCard.Cell(size)", "a frame of light shows round the tile", _BIG)
_t(CARD, '		word:SetPoint("BOTTOM", slot.inner, "BOTTOM", 0, (Card.Rim(size)))\n',
   '		word:SetPoint("TOP", slot.inner, "BOTTOM", 0, 0)\n', "the word is under the card, past the tile", _BIG)
_t(TILE, "		ns.MomentCard.Picture(art, key, size, room)\n", '		ns.MomentCard.Picture(art, "plain", size, room)\n',
   "the tile wears no frame", _BIG)
_t(MOMENTS, "		ns.OwnTile.Show(slot, false)\n", "", "the tile covers a card shown out of a fight",
   "own-tile: the cards shown out of a fight have no tile on them")
_t(TILE, "	OwnTile.Show(slot, true)\n", "", "no tile after the cards were shown once",
   "own-tile: the cards shown out of a fight have no tile on them")
_t(SENSE, '	if shown then route = route .. "; " .. shown end\n', "", "the check-up does not say who shows the buff",
   "own-tile: where the client refuses its display the record answers, and the check-up says which")
_t(TILE, '		if row.own and slot.ownRoute == "watch" then\n', "		if row.own then\n", "a tile where the buff is read plainly",
   "own-tile: where the buff is read plainly the card shows only once it is gone")

_BAR = "move-mode: Move on screen on the Fight page has its own short bar: size, Put back and Done"
_t(MOMENTS, "PromptMove.Begin(nil, Moments.Move.Focus())", "PromptMove.Begin()", "the row's move has the whole bar", _BAR)
_t(BAR, "		focus.sizeSet(Round(value))\n", "", "the bar's size does nothing", _BAR)
_t(BAR, "		focus.back()\n", "", "Put back does nothing", _BAR)
_t(BAR, "		wide = on ~= true\n", "", "H does nothing on the short bar", _BAR)
_t("Prompt/Move.lua", "	HOST.focus = nil\n	-- A fight", "	-- A fight", "the short bar stays for every later move", _BAR)
