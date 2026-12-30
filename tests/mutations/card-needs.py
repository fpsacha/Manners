# Whether a fight card's need is really there (tests/scenarios/card-needs.lua).
#
# Run by tests/selftest.py with mutate() in scope.

SENSE = "Modules/Combat/MomentsSense.lua"
MOMENTS = "Modules/Combat/Moments.lua"
TILE = "Modules/Combat/OwnTile.lua"
DATA = "Modules/Combat/MomentsData.lua"
ACTIONS = "Modules/Combat/ActionsData.lua"


def _n(file, old, new, label, expect):
    mutate(file, old, new, "card-needs: " + label, expect="card-needs: " + expect, script="runscenarios.py")


# ------------------------------------------------ a defence already on you
_CALM = "Mana Shield up is the game's calm tile, and broken the bare card"
_n(TILE, "slot.row.own and slot.face or slot.inner)", "slot.face)", "the calm tile stands while your health is fine", _CALM)
_n(TILE, "		elseif row.tile and not", "		elseif false and not", "Mana Shield has no tile", _CALM)
_n(TILE, "		elseif row.tile and not", "		elseif row.category == \"self_defense\" and not",
   "every defence has a tile", _CALM)
_n(SENSE, "Sense.TILE_SECONDS = 1\n", "Sense.TILE_SECONDS = 30\n", "a shield broken at once is not asked for", _CALM)
_n(SENSE, "Sense.TILE_SECONDS = 1\n", "Sense.TILE_SECONDS = 0\n", "a shield is asked for before it has landed", _CALM)
_n(SENSE, "	if slot.tiled and Sense.MaybeHidden(slot.id) then\n", "	if false then\n",
   "a shield broken in the first half minute stays unasked", _CALM)
_n(TILE, "	if slot.row.tile and refused and", "	if false and refused and", "the check-up does not say the tile was refused", _CALM)

# ------------------------------------------------ Slow Fall
_FALL = "Slow Fall given to a friend leaves your own Falling card alone"
_n(MOMENTS, "		if not slot.row.self or Sense.CastOnYou(cast, pressed) then slot.castAt = now end\n", "		slot.castAt = now\n",
   "a friend's Slow Fall keeps your card dark", _FALL)
_n(SENSE, "not (lockCasts[id] or heard[id]) then return end", "not lockCasts[id] then return end",
   "nobody notes whom Slow Fall went to", _FALL)
_n(SENSE, 'if name == nil or name == "" then return pressed or OnYou() end', 'if name == nil or name == "" then return true end',
   "a cast that names nobody is always yours", _FALL)
_n(SENSE, '	if Worn("player", slot.row.ranks) then return "no", "it is on you" end\n', "", "a Slow Fall somebody gave you is asked for again", _FALL)

# ------------------------------------------------ Blink
_LOST = "Blink looks again while the game has not said what took your control"
_n(MOMENTS, '	["a loss of control not read yet"] = true,', "	", "Blink looks once and no more", _LOST)
_n(SENSE, "a loss of control not read yet\", 1\n", "a loss of control not read yet\", 0\n",
   "control still read as yours ends the question at once", _LOST)
_n(SENSE, 'if lostAt and now - lostAt <= UNSURE_SECONDS then return "no", NOT_READ end', 'do return "no", NOT_READ end',
   "a loss of control never explained is looked at for good", _LOST)
_n(SENSE, "now - lostAt > (full == true and LAG_SECONDS or UNSURE_SECONDS)", "now - lostAt > 600",
   "in control all along, the look goes on", _LOST)

# ------------------------------------------------ Spell Lock
_LOCK = "the pet's Spell Lock leaves your own cast alone"
_n(MOMENTS, "row.stop and not (slot.entry and slot.entry.pets) and", "row.stop and", "Spell Lock stops your own cast", _LOCK)
_n(MOMENTS, 'local pets = not InBook(id, "Player", 0) and InBook(id, "Pet", 1)', 'local pets = not known and InBook(id, "Pet", 1)',
   "the pet's book is asked only when nobody else knows the spell", _LOCK)

# ------------------------------------------------ the wards
_WARD = "a ward lights for the hit whoever is targeted, and a friend's cast lights none"
_n(DATA, '			needs = { "fight", "ready", "usable", "schoolhit" } },\n		Row { key = "frostward", slot = 10, ranks = { 28609',
   '			needs = { "fight", "ready", "usable", "enemy", "schoolhit" } },\n		Row { key = "frostward", slot = 10, ranks = { 28609',
   "Fire Ward wants an enemy targeted", _WARD)
_n(SENSE, 'if slot.castOn == false or Sense.enemy() ~= "yes" then return false end', "if slot.castOn == false then return false end",
   "a friend's cast lights a ward", _WARD)
_n(MOMENTS, " or needs.removable or needs.schoolhit then\n", " or needs.removable then\n", "a new target already casting lights no ward", _WARD)

# ------------------------------------------------ a friend
_REACH = "a group heal is not asked for by somebody out of reach, until they walk in"
_n(SENSE, "				if not FarOff(unit) then return \"yes\" end\n", "				do return \"yes\" end\n", "somebody out of reach lights a group heal", _REACH)
_n(MOMENTS, '["whoever is low is out of reach"] = true,', "", "whoever walks in is not seen", _REACH)
_n(SENSE, ' or unit == "player" or plain(_G.UnitIsUnit(unit, "player")) == true then return false end', " then return false end",
   "you are measured out of your own reach", _REACH)
_EARTH = "Earth Shield is not asked for by somebody who has it"
_n(ACTIONS, 'ranks = {408514}, needs = {"fight", "ready", "usable", "friendly", "friendlowhealth", "inrange", "missingon"}',
   'ranks = {408514}, needs = {"fight", "ready", "usable", "friendly", "friendlowhealth", "inrange"}',
   "Earth Shield is asked for again and again", _EARTH)
_n(SENSE, '	if Worn("target", slot.row.ranks) then return "no", "it is on them already" end\n', "", "a shield seen on them is not counted", _EARTH)
_n(SENSE, 'slot.laidOn == plain(UnitGUID("target"))', "slot.laidOn ~= nil", "a shield on one friend counts for all", _EARTH)
_n(SENSE, "		and (Sense.MaybeHidden(slot.id) or since < LOCK_LANDS) then\n", "		and Sense.MaybeHidden(slot.id) then\n",
   "a shield just cast is asked for before it lands", _EARTH)
_n(MOMENTS, '	["you cast it on them a moment ago"] = true,', "	", "a shield is not asked for again half a minute on", _EARTH)
_n(MOMENTS, "needs.impaired or needs.missingon then auraTarget = true end", "needs.impaired then auraTarget = true end",
   "a shield used up is not heard", _EARTH)

# ------------------------------------------------ Life Tap and Cold Snap
_TAP = "Life Tap keeps to its own health limit, with a little slack while lit"
_n(SENSE, "	local threshold = Sense.HealthLine(slot.row)\n	if type(cur)", "	local threshold = 20\n	if type(cur)",
   "Life Tap goes by the shared limit", _TAP)
_n(SENSE, '		local line = threshold - (slot.state == "lit" and HYSTERESIS or 0)\n', "		local line = threshold\n",
   "Life Tap blinks at its limit", _TAP)
_SNAP = "Cold Snap waits for the Ice Block you are in to end"
_n(SENSE, "	local lasts = partner.row.lasts\n", "	local lasts = nil\n", "Cold Snap is asked for in the block", _SNAP)
_n(SENSE, "since < lasts and (Sense.MaybeHidden(partner.id) or since < LOCK_LANDS)", "since < lasts",
   "a block clicked off keeps Cold Snap dark", _SNAP)
_n(SENSE, "since < lasts and (Sense.MaybeHidden(partner.id) or since < LOCK_LANDS)", "false",
   "a block nobody can read is taken for over", _SNAP)
_n(MOMENTS, ', ["what it brings back is still on you"] = true }', " }", "nobody looks again as the block ends", _SNAP)
