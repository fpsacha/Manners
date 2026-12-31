# The fight cards of an older profile carried over into groups (Modules/Combat/Carry.lua):
# every fault is caught by the scenario of tests/scenarios/carry.lua that names it.
#
# Run by tests/selftest.py with mutate() in scope.

CARRY = "Modules/Combat/Carry.lua"
OLD = "Modules/Combat/CarryOld.lua"
CARD = "Modules/Combat/MomentsCard.lua"
MOMENTS = "Modules/Combat/Moments.lua"


def _t(file, old, new, label, expect):
    mutate(file, old, new, "carry: " + label, expect="carry: " + expect, script="runscenarios.py")


_NEVER = "a profile that never moved a card gets the one row, its switches and words, one reason together"
_t(CARRY, "	row.version = 2\n	if version == 1", "	if version == 1", "a profile is carried over at every refresh", _NEVER)
_t("Modules/Combat/Groups.lua", "		if fa ~= fb then return fa < fb end\n", "", "cards with one reason stand apart", _NEVER)
_t(CARRY, "	if home and #cards > 0 then row.news = true end\n", "", "nobody hears that the cards became a row", _NEVER)
_t(CARRY, "sizes = sizes, keys = InRow(keys, beside) }", "sizes = sizes, keys = keys }", "break free and the cure at the end of the row", _NEVER)

_OWNER = "the owner's layout comes through where it stands, as its five groups and the two by themselves"
_t(CARRY, "		card.x, card.y = card.wasX + card.ix, card.wasY + card.iy\n", "		card.x, card.y = card.wasX, card.wasY\n",
   "a card stands in the middle of its old bar, not where its icon was", _OWNER)
_t(CARRY, "local NEAR, APART = 3, 1.5\n", "local NEAR, APART = 3, 0.5\n", "two a card apart are strangers", _OWNER)
_t(CARRY, "local NEAR, APART = 3, 1.5\n", "local NEAR, APART = 0.2, 1.5\n", "a column a hair out of line falls apart", _OWNER)
_t(CARRY, "		if count[a] ~= count[b] then return count[a] > count[b] end\n", "		if count[a] ~= count[b] then return count[a] < count[b] end\n",
   "a lone card is the first group", _OWNER)

_MOVED = "a row that was moved keeps its middle, its order, its size and its frame"
_t(CARRY, "	g.x, g.y = Tenth((l + r) / 2), Tenth((t + d) / 2)\n", "	g.x, g.y = Tenth(list[1].x), Tenth(list[1].y)\n", "the row begins at its old middle", _MOVED)
_t(CARRY, '	row.frame = Card.IsFrame(look) and look or "plain"\n', '	row.frame = "plain"\n', "a frame chosen is lost", _MOVED)
_t(CARRY, '	row.words = row.frame == "plain" or Old.Value(m, "neonText")\n', "	row.words = true\n", "an icon alone gets words", _MOVED)
_t(CARRY, "sizes = {}, gap = not closes and Tenth(math.max(0, gap)) or nil }", "sizes = {} }", "cards that stood apart close up", _MOVED)

_ONE = "cards dragged one by one stay to the point, together only where that moves none"
_t(CARRY, "		if card.size ~= size or math.abs(at - card[along]) > NEAR then fits = false end\n",
   "		if math.abs(at - card[along]) > NEAR then fits = false end\n", "a card of another size is drawn into a group", _ONE)
_t(CARRY, "		if card.size ~= size or math.abs(at - card[along]) > NEAR then fits = false end\n",
   "		if card.size ~= size then fits = false end\n", "a card is moved to make a group even", _ONE)
_t(OLD, '	if Value(m, "layout") == "stack" or m.placesMigrated ~= true and m.layout ~= "free" then return {} end\n', '	if Value(m, "layout") == "stack" then return {} end\n',
   "a place nothing read moves the row", _ONE)
_t(OLD, "		if side then\n			card.x, card.y = Old.Beside", "		if false then\n			card.x, card.y = Old.Beside", "a card beside the prompt counts as never placed", _ONE)
_t(CARRY, "moved and Common(cards) or size or Groups.USUAL)", "size or 30)", "the cure stays small beside the cards", _ONE)

_HUNG = "what hung at the right of the buff prompt stays there, on nothing, the size of the cards"
_t(CARRY, "	if #beside > 0 then\n", "	if false then\n", "break free leaves the prompt for the cards", _HUNG)
_t(CARRY, "prompt[1] + prompt[3] + 10 + wide / 2", "prompt[1] + prompt[3] + 10", "break free on the buff prompt", _HUNG)

_ROW = "the one row of a branch build keeps its place, its size and its order"
_t(CARRY, "		elseif row.words ~= false then y = y + (Card.WORD_GAP + Card.WordHeight(size)) / 2 end\n", "		end\n", "a row goes down by its words", _ROW)
_t(CARRY, "	if version == 1 and type(m.groups) ~= \"table\" then\n", "	if false then\n", "the row's place is read as an older one", _ROW)

_READY = "nothing is carried over in a fight, nor before the buff prompt stands"
_t(CARRY, "state.styled == true and not InCombatLockdown()\n", "state.styled == true\n",
   "a profile is carried over in a fight", _READY)
_t(CARRY, "		and state.styled == true and", "		and",
   "a profile is carried over from a prompt that stands nowhere yet", _READY)

_WRAP = "a row that wrapped, or stepped over something, is where it stood"
_t(OLD, "	while per < n and not OffScreen(x + per * dx, y + per * dy, W, H, room.screen) do per = per + 1 end\n", "	per = n\n",
   "a row runs on past the edge of the screen", _WRAP)
_t(OLD, "	if math.abs(x) < room.hw + w / 2 and math.abs(y) < room.hh + h / 2 then return false end\n", "",
   "a row runs across the buff prompt", _WRAP)
_t(OLD, "	if not Hits(x, y, w, h, held) then return x, y end\n", "	if true then return x, y end\n",
   "two attached at one side lie on each other", _WRAP)
_t(CARRY, "			if #run > 1 then out[#out + 1] =", "			if false then out[#out + 1] =", "the neighbours of a broken row fall apart", _WRAP)
_t(CARRY, "	if line.even then\n", "	if true then\n", "a row that stepped aside is put back in line", _WRAP)

_BIG = "a card bigger than the others stays so, in a row that was moved and in one that never was"
_t(CARRY, "		if card.size ~= size then g.sizes[card.key] = card.size end\n	end\n	g.x", "	end\n	g.x", "a big card in a moved row is made like the others", _BIG)
_t(CARRY, "				if card.size ~= size then sizes[card.key] = card.size end\n", "", "a big card in the usual row is made like the others", _BIG)

_STRING = "an older string brings its one size, whatever sizes were left behind in the profile"
_t(CARRY, "		for _, g in ipairs(m.groups) do g.size, g.sizes = size, nil end\n", "		for _, g in ipairs(m.groups) do g.size, g.sizes = size, m.sizes end\n",
   "a size nobody can see any more comes back", _STRING)

_SECOND = "a second character on the profile finds its own cards where it had put them"
_t(CARRY, "	if row.version == 2 then return Late(m, row.was) end\n", "	if row.version == 2 then return false end\n",
   "the second character's cards join the first one's", _SECOND)
_t(CARRY, "	local groups, row = Carried(m, was, cards, was, list)\n", "	local groups, row = Carried(m, ns.db.profile.prompt, cards, PromptMove.Box(), list)\n",
   "a second character's places are counted from where the prompt is now", _SECOND)
_t(CARRY, "	if not was or Layout.Card(key) or not Old.HasPlace(m, key) then return nil end\n", "	if true then return nil end\n",
   "a spell learned later forgets where it was dragged", _SECOND)
_t("Modules/Combat/Groups.lua", "Groups.Look().ordered, Groups.Look().was = true, nil\n", "Groups.Look().ordered = true\n", "One row leaves old places to come back", _SECOND)
_t("Modules/Combat/Groups.lua", "		moments.row.was, moments.row.ordered = kept.was, kept.ordered\n", "", "undo of One row forgets the old places", _SECOND)

_OTHER = "another profile is carried over from its own buff prompt, not from the last one's"
_t("Core.lua", "	ns.Prompt.state.styled = nil\n", "", "settings that change the prompt are read before it wears them", _OTHER)
