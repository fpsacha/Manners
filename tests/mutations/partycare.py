# #163. Fixed party buttons share a spell, never a unit or a health reading.
CARD = "Modules/Combat/Moments.lua"
SENSE = "Modules/Combat/MomentsSense.lua"
OPT = "Modules/Combat/Options.lua"
LOW = "only a chosen heal lights for each injured party member"
VALID = "each card checks its own eligibility even with an enemy target"
CAST = "a party heal and a target heal keep their own presses"
SLOW = "one slow heal answers one press even after a second click"
PRIVATE = "a private heal choice stays out of imports and comes off with the module"
FORGOT = "turn all off forgets an unlearned party heal"
EMPTY = "empty party slots leave the world clickable for the fight"


def fault(path, old, new, label, case):
    mutate(path, old, new, "partycare: " + label, expect="partycare: " + case, script="runscenarios.py")


fault("Core.lua", 'partyHeal = "off", partyHealth = 50,', 'partyHeal = "combat-target_heal-flash-heal", partyHealth = 50,',
      "a heal is picked by default", LOW)
fault("Commands.lua", '["moments.partyHeal"] = true,', "", "a paste selects a party spell", PRIVATE)
fault(CARD, '["flash-heal"] = true,', '["power-word-shield"] = true,', "a shield instead of Flash Heal", LOW)
fault(CARD, '["holy-light"] = true,', "", "Holy Light is missing", "other healing classes can pick their own learned spell")
fault(CARD, "for i = 1, 68 do", "for i = 1, 64 do", "the driver skips the party", LOW)
fault(CARD, 'slot.button:SetAttribute("unit", slot.row.partyUnit)', 'slot.button:SetAttribute("unit", "target")',
      "casts on the current target", LOW)
fault(CARD, 'slot.button:SetAttribute("type1", "spell")', "", "the heal has no action", LOW)
fault(CARD, 'slot.row and slot.row.partyIndex and tostring(slot.row.partyIndex) or ""', '""',
      "icon cards lose their number", LOW)
fault("Modules/Combat/MomentsCard.lua", "if slot.row.partyUnit then", "if false then", "no recipient name", LOW)
fault(CARD, 'Darken("partyfriend", "party changed")', "", "a replacement inherits a clickable name", LOW)
fault(CARD, "if slot.partyAbsent then on = false end", "", "an empty place blocks the world", EMPTY)
fault(CARD, 'or type(IsInRaid) == "function" and plain(IsInRaid()) ~= false)', ')',
      "the party catches raid clicks", "raid fights leave no party buttons over the world")
fault(SENSE, "slot.partyAbsent or plain(UnitExists(unit))", "plain(UnitExists(unit))", "a new seat lights too early", EMPTY)
fault(SENSE, "slot.partyAbsent or plain(UnitExists(unit)) ~= true", "slot.partyAbsent", "a departed friend keeps a card", VALID)
fault(SENSE, 'if type(IsInRaid) == "function" and plain(IsInRaid()) ~= false then return "no", "in a raid" end',
      "", "the party follows into a raid", VALID)
fault(SENSE, 'if plain(UnitCanAssist("player", unit)) ~= true then return "no", "not friendly" end',
      "", "a hostile party member gets a card", VALID)
fault(SENSE, 'if plain(UnitIsDeadOrGhost(unit)) ~= false then return "no", "dead or unknown" end',
      "", "a corpse gets a card", VALID)
fault(SENSE, 'if plain(UnitIsConnected(unit)) ~= true then return "no", "offline or unknown" end',
      "", "a disconnected friend gets a card", VALID)
fault(SENSE, 'local unit = slot.row and slot.row.partyUnit or "target"', 'local unit = "target"',
      "range follows the enemy", VALID)
fault(SENSE, "_G.IsSpellInRange(slot.name, unit)", "_G.IsSpellInRange(slot.id, unit)", "legacy range takes an id", VALID)
fault(SENSE, "own = tonumber(moments and moments.partyHealth) or 50", "own = 50", "threshold stuck at half", VALID)
fault(SENSE, 'slot.row and slot.row.partyUnit or "target", "health"', '"target", "health"',
      "the curve reads the target", "hidden health goes through the game curve for the correct party slot")
fault(CARD, "if slot.armedSpell then", "if false then", "preview still casts", "turn all off clears party spells and the preview cannot cast")
fault(CARD, "and not entry.row.partyUnit then", "then", "the party replaces the target spell index", CAST)
fault(CARD, "healed = Went(recentHeal)", "", "a direct press is lost", CAST)
fault(CARD, "castTime = ns.CastMs(slot.id) / 1000", "castTime = 0", "a slow heal is called silent", SLOW)
fault(CARD, "recentHeal.healCast = cast", "", "a later click steals the earlier heal", SLOW)
fault(OPT, 'ns.db.profile.moments.partyHeal = "off"', "", "the old spell returns", FORGOT)
fault(OPT, 'if ns.db.profile.moments.partyHeal ~= "off" and not PartyChoice() then waiting = waiting + 1 end',
      "", "no way to clear a lost heal", FORGOT)
