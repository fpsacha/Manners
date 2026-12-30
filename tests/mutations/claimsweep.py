# Naming a giver from recent sightings and the caster's own messages.
F = "Favours.lua"
S = "runscenarios.py"
N = "hunt41-notice: "

mutate(F,
       "or (n.name == seen.name and SameBuff(n.key, seen.key)) then",
       "or n.name == seen.name then",
       "claimsweep: Spirit frees the same priest's Fortitude message",
       expect=N + "another buff from the same priest leaves the first message spent", script=S)

mutate(F,
       "if Spent(claim) then return true end\n\t\t\tclaims[#claims + 1] = claim",
       "claims[#claims + 1] = claim\n\t\t\tif Spent(claim) then return true end",
       "claimsweep: a spent message waits to be used after its landing expires",
       expect=N + "a discarded message stays spent", script=S)

mutate(F,
       "not seen.decided and not seen.claimAmbiguous and math.abs",
       "not seen.decided and math.abs",
       "claimsweep: a repeated message wins a tie",
       expect=N + "a repeat message cannot break a tie", script=S)

mutate(F,
       "if other and (not guid or not other.guid) and plain(UnitIsUnit(unit, other.unit)) == true then",
       "if false then",
       "claimsweep: a caster with one GUID withheld counts twice",
       expect=N + "a target and plate known to be one person count once", script=S)

mutate(F,
       "if dead == true or connected == false then return RuleOut(unit, seenGuid) end",
       "if dead == true or connected == false then return end",
       "claimsweep: a remembered player comes back after being ruled out",
       expect=N + "a remembered player ruled out in person", script=S)

mutate(F,
       "if dead == true or connected == false then return RuleOut(unit) end",
       "if dead == true or connected == false then return end",
       "claimsweep: losing a dead target revives a remembered player",
       expect=N + "a second sighting rules out an old caster", script=S)

mutate(F,
       "if dead == true or connected == false then return RuleOut(unit, seenGuid) end",
       "if (dead == true or connected == false) and plain(select(2, UnitClass(unit))) then return RuleOut(unit, seenGuid) end",
       "claimsweep: a dead player with no class hides a living giver",
       expect=N + "an unreadable class on a dead player", script=S)
