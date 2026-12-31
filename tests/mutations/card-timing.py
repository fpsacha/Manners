# When a fight card lights, goes and is heard (tests/scenarios/card-timing.lua), the cards
# the game draws itself (tests/scenarios/need-box.lua) and a calm tile with nothing to pay
# for it (tests/scenarios/own-tile.lua).
#
# Run by tests/selftest.py with mutate() in scope.

SENSE = "Modules/Combat/MomentsSense.lua"
MOMENTS = "Modules/Combat/Moments.lua"
BOX = "Modules/Combat/NeedBox.lua"
TILE = "Modules/Combat/OwnTile.lua"


def _t(file, old, new, label, expect):
    mutate(file, old, new, "card-timing: " + label, expect=expect, script="runscenarios.py")


# ------------------------------------------------ the interrupt
_FLAG = "card-timing: a hidden flag is handed to the game, which paints the interrupt away"
_t(SENSE, '		if shape == "boolean" and CanPaint("not") then\n', "		if false then\n",
   "a cast nobody can stop asks for an interrupt", _FLAG)
_t(MOMENTS, '	return slot.state == "lit" or slot.state == "game" and slot.needs.interruptible == true\n',
   '	return slot.state == "lit"\n', "a cast whose flag is hidden is silent", _FLAG)
_t(MOMENTS, '					if slot.state == "lit" and (not ring', "					if (not ring",
   "a ring round what may not be there", _FLAG)
_t(MOMENTS, "				if slot.needs.casting then slot.rang, slot.newCast = nil, true end\n", "",
   "a second cast is not heard", _FLAG)
_NONE = "card-timing: no flag, or one the game will not paint, leaves the interrupt lit"
_t(MOMENTS, "				Apply(slot, again)\n", "", "the first cast after a refused paint has no card", _NONE)

# ------------------------------------------------ the sound
_SOON = "card-timing: a more urgent card is heard soon after another, a lesser one is not"
_t(MOMENTS, "soundRank and rank < soundRank", "false", "a more urgent card is not heard", _SOON)
_t(MOMENTS, "soundRank and rank < soundRank", "soundRank", "a lesser card is heard at once", _SOON)

# ------------------------------------------------ a spell shut out
_SHUT = "card-timing: a spell a stun or a silence shuts out is not asked for until it is over"
_t(SENSE, '	if ShutOut(slot) then return "no", "you cannot cast it now" end\n	local cooling', "	local cooling",
   "a card asks for a spell you cannot cast", _SHUT)
_t(MOMENTS, "			if needs.ready or needs.usable or needs.itemready or needs.packup or needs.stuck and", "			if needs.stuck and", "a silence is seen only when something else is", _SHUT)
_t(MOMENTS, '		JudgeAll()\n		return Schedule()\n	end\n	if event == "PLAYER_TARGET_CHANGED"',
   '		JudgeAll("stuck")\n		return Schedule()\n	end\n	if event == "PLAYER_TARGET_CHANGED"', "the card goes a moment late", _SHUT)
_t(MOMENTS, '	["you cannot cast it now"] = true,', "	", "the card stays dark after the silence", _SHUT)
_t(MOMENTS, '"LOSS_OF_CONTROL_ADDED" and controlOn then', '"LOSS_OF_CONTROL_ADDED" then', "a loss of control is held for nobody", _SHUT)
_t(SENSE, "	return plain(rec.isActive)\nend\n", "	Sense.lockProven = true\n	return plain(rec.isActive)\nend\n",
   "another card's lock is read as Blink's", _SHUT)

_SHUT2 = "card-timing: your own buff, the Pack warning, Slow Fall and the mana gem are shut out by a stun too"
_t(SENSE, "	if not (slot.needs and slot.needs.ready) and ShutOut(slot)", "	if false", "a stun leaves your own buff's card lit", _SHUT2)
_t(SENSE, '	if ShutOut(slot) then return "no", "you cannot cast it now" end\n	if slot.ownRoute', "	if slot.ownRoute",
   "a stun leaves the Pack warning lit", _SHUT2)
_t(SENSE, "			if spell and LockRead(spell) == true then shut = true", "			if false then shut = true", "a stun leaves the mana gem lit", _SHUT2)
_t(SENSE, 'shut and "you cannot cast it now" or', "", "the gem's card stays dark after the stun", _SHUT2)
_t(MOMENTS, "needs.ready or needs.usable or needs.itemready or needs.packup or", "needs.ready or",
   "your own buff's card goes only at the next look", _SHUT2)

# ------------------------------------------------ the slope at the line
_LINE = "card-timing: a hidden bar is painted whole at its line and fades over four points"
_t(SENSE, "local SLOPE = 4\n", "local SLOPE = 0.1\n", "a hidden bar at its line blinks", _LINE)
_t(SENSE, "steep and t or math.min(Sense.scale, t + SLOPE / 100 * Sense.scale)", "steep and t or t + SLOPE / 100 * Sense.scale",
   "a line of 98 has a point past the end", _LINE)
_t(SENSE, "Sense.Curve(which, threshold, slot.tiled == true)", "Sense.Curve(which, threshold)", "a card under a calm tile fades", _LINE)
_t(SENSE, '	if value >= 0.999 then return "yes" end\n', '	if value >= 0.5 then return "yes" end\n', "a plain answer moves the line", _LINE)

# ------------------------------------------------ the game's own card
_ASKED = "need-box: the game is asked for the right auras of the right unit, and draws the whole card"
_t(SENSE, '	if verdict ~= "blind" or not slot.boxed then return verdict, why end\n', "	do return verdict, why end\n",
   "a buff nobody can read leaves the card dark", _ASKED)
_t(BOX, "for kind in pairs(slot.row.kinds or {}) do pass.includeDispelTypes[kind] = true end", "pass.includeDispelTypes.Magic = true",
   "every card asks for magic", _ASKED)
_t(BOX, "	local pass = { isStealable = true }\n", "	local pass = {}\n", "Spellsteal lights for any buff", _ASKED)
_t(BOX, "		word:SetText(slot.text.said[Card.Word(slot)] or Card.Word(slot))\n", "", "the game's card has no word", _ASKED)
_t(BOX, "		art.icon:SetTexture(slot.iconFile)\n", "", "the game's card has no icon", _ASKED)
_t(SENSE, "		inner:SetAlpha(0)\n", "		inner:SetAlpha(1)\n", "Lua's own card stands lit for what it does not know", _ASKED)
_ONLY = "need-box: the game's card is up only while everything Lua can read is met"
_t(MOMENTS, "		slot.cover:SetShown(CoverWanted(slot))\n		ns.NeedBox.Show(slot, false)\n", "		slot.cover:SetShown(CoverWanted(slot))\n",
   "the game's card outlives the rest of the need", _ONLY)
_t(MOMENTS, "				ns.NeedBox.Show(slot, false)\n			end\n		end\n		JudgeAll()\n", "			end\n		end\n		JudgeAll()\n",
   "the last target's buffs light the card for the next", "need-box: a new target is looked at anew")
_PLAIN = "need-box: refused, the card is dark as before; read plainly, it is Lua's own"
_t(BOX, "	if not need or caps.secretRestrictions ~= true then return end\n", "	if not need then return end\n", "a box is tried where auras are plain", _PLAIN)
_t(BOX, "		local ok, made = pcall(Make, slot, ASKS[need])\n", "		local ok, made = true, Make(slot, ASKS[need])\n", "a refused box throws", _PLAIN)

_t(BOX, "caps.secretRestrictions == true and refused[need] == nil", "caps.secretRestrictions == true",
   "a switch does not say its card stays dark", _PLAIN)

# ------------------------------------------------ the calm tile at rest
_REST = "own-tile: with nothing to pay for it the calm tile stands, and nothing else does"
_t(TILE, '	return verdict == "game"\n', "	return false\n", "the calm tile blinks with your mana", _REST)
_t(TILE, '	return verdict == "game"\n', "	return true\n", "a buff known gone keeps an empty card up", _REST)
_t(MOMENTS, "			slot.inner:SetAlpha(0)\n			return Still(slot, 1)\n", "			return Still(slot, 1)\n",
   "a card that cannot be paid for is lit under its tile", _REST)
_t(MOMENTS, "			elseif not slot.resting then\n", "			else\n", "the tile is taken down by the next look", _REST)

_AGAIN = "need-box: refused while the auras are hidden, it is asked again a little later"
mutate("Modules/Combat/CureNeed.lua", '	if n >= TRIES or type(ask) ~= "function" or plain(ask()) ~= true then return true end\n', "	if true then return true end\n",
       "need-box: one refusal at a fight's end lasts until the next login", expect=_AGAIN, script="runscenarios.py")
mutate("Modules/Combat/CureNeed.lua", 'if n >= TRIES or type(ask) ~= "function"', 'if type(ask) ~= "function"',
       "need-box: the client is asked for ever", expect=_AGAIN, script="runscenarios.py")
mutate("Modules/Combat/CureNeed.lua", "			ns.Moments.LookAgain()\n", "",
       "need-box: nobody asks again after a refusal", expect=_AGAIN, script="runscenarios.py")
