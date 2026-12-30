# The fight cards of an older profile carried over into groups (Modules/Combat/Carry.lua):
# every fault is caught by the scenario of tests/scenarios/carry.lua that names it.
#
# Run by tests/selftest.py with mutate() in scope.

CARRY = "Modules/Combat/Carry.lua"
CARD = "Modules/Combat/MomentsCard.lua"
MOMENTS = "Modules/Combat/Moments.lua"


def _t(file, old, new, label, expect):
    mutate(file, old, new, "carry: " + label, expect="carry: " + expect, script="runscenarios.py")


_NEVER = "a profile that never moved a card gets the one row, its switches and words, one reason together"
_t(CARRY, "	if row.version == 2 then return false end\n", "", "a profile is carried over at every refresh", _NEVER)
_t("Modules/Combat/Groups.lua", "		if fa ~= fb then return fa < fb end\n", "", "cards with one reason stand apart", _NEVER)
_t(CARRY, "		if #cards > 0 then row.news = true end\n", "", "nobody hears that the cards became a row", _NEVER)
_t(CARRY, "keys = InRow(keys, beside) } }", "keys = keys } }", "break free and the cure at the end of the row", _NEVER)

_OWNER = "the owner's layout comes through where it stands, as its five groups and the two by themselves"
_t(CARRY, "		card.x, card.y = card.wasX + card.ix, card.wasY + card.iy\n", "		card.x, card.y = card.wasX, card.wasY\n",
   "a card stands in the middle of its old bar, not where its icon was", _OWNER)
_t(CARRY, "local NEAR, APART = 3, 1.5\n", "local NEAR, APART = 3, 0.5\n", "two a card apart are strangers", _OWNER)
_t(CARRY, "local NEAR, APART = 3, 1.5\n", "local NEAR, APART = 0.2, 1.5\n", "a column a hair out of line falls apart", _OWNER)
_t(CARRY, "			if count[a] ~= count[b] then return count[a] > count[b] end\n", "			if count[a] ~= count[b] then return count[a] < count[b] end\n",
   "a lone card is the first group", _OWNER)

_MOVED = "a row that was moved keeps its middle, its order, its size and its frame"
_t(CARRY, "		x = Tenth((math.min(unpack(xs)) + math.max(unpack(xs))) / 2),", "		x = Tenth(xs[1]),", "the row begins at its old middle", _MOVED)
_t(CARRY, '	row.frame = Card.IsFrame(look) and look or "plain"\n', '	row.frame = "plain"\n', "a frame chosen is lost", _MOVED)
_t(CARRY, '	row.words = row.frame == "plain" or Old(m, "neonText")\n', "	row.words = true\n", "an icon alone gets words", _MOVED)
_t(CARRY, "gap = not closes and Tenth(math.max(0, gap)) or nil,", "", "cards that stood apart close up", _MOVED)

_ONE = "cards dragged one by one stay to the point, together only where that moves none"
_t(CARRY, "		if card.size ~= size or math.abs(at - card[along]) > NEAR then fits = false end\n",
   "		if math.abs(at - card[along]) > NEAR then fits = false end\n", "a card of another size is drawn into a group", _ONE)
_t(CARRY, "		if card.size ~= size or math.abs(at - card[along]) > NEAR then fits = false end\n",
   "		if card.size ~= size then fits = false end\n", "a card is moved to make a group even", _ONE)
_t(CARRY, '	if stack or m.placesMigrated ~= true and m.layout ~= "free" then spots = {} end\n', "	if stack then spots = {} end\n",
   "a place nothing read moves the row", _ONE)
_t(CARRY, "			x, y = PromptMove.AttachOffset(side, w, h)\n", "			x, y = nil, nil\n", "a card beside the prompt counts as never placed", _ONE)
_t(CARRY, "moved and Common(cards) or size or Groups.USUAL)", "size or 30)", "the cure stays small beside the cards", _ONE)

_HUNG = "what hung at the right of the buff prompt stays there, on nothing, the size of the cards"
_t(CARRY, "		if #beside > 0 then\n", "		if false then\n", "break free leaves the prompt for the cards", _HUNG)
_t(CARRY, "prompt[1] + prompt[3] + 10 + wide / 2", "prompt[1] + prompt[3] + 10", "break free on the buff prompt", _HUNG)

_ROW = "the one row of a branch build keeps its place, its size and its order"
_t(CARRY, "		elseif row.words ~= false then y = y + (Card.WORD_GAP + Card.WordHeight(size)) / 2 end\n", "		end\n", "a row goes down by its words", _ROW)
_t(CARRY, "	if version == 1 and type(m.groups) ~= \"table\" then\n", "	if false then\n", "the row's place is read as an older one", _ROW)

_READY = "nothing is carried over in a fight, nor before the buff prompt stands"
_t(CARRY, "		and ns.Prompt.state.styleSerial ~= nil and not InCombatLockdown()\n", "		and ns.Prompt.state.styleSerial ~= nil\n",
   "a profile is carried over in a fight", _READY)
_t(CARRY, "		and ns.Prompt.state.styleSerial ~= nil and not InCombatLockdown()\n", "		and not InCombatLockdown()\n",
   "a profile is carried over from a prompt that stands nowhere yet", _READY)
