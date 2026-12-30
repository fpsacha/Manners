# An older gift cannot discharge a new favour after a witnessed death.
S = "runscenarios.py"
gift = "prompt157: a witnessed death ends only the earlier gift"
mutate("Queue.lua",
       "if (not died or at > died) and length > 0 and at + length - leadOf(length)",
       "if length > 0 and at + length - leadOf(length)",
       "prompt157: a gift lasts beyond death", expect=gift, script=S)

mutate("Queue.lua",
       "if (not died or at > died) and length > 0 and at + length - leadOf(length)",
       "if not died and length > 0 and at + length - leadOf(length)",
       "prompt157: a gift after revival is lost", expect=gift, script=S)

# A quiet rule applies to a giver who lost their unit, even under the cursor.
hold = "prompt157: holding favours back ends the hold on a missing giver"
mutate("Queue.lua",
       "if not seen[full] and not passing[full] and not (cures and cures(full)) then rejected[full] = true end",
       "",
       "prompt157: a held favour stays clickable", expect=hold, script=S)

mutate("Queue.lua",
       "if not seen[full] and not passing[full] and not (cures and cures(full)) then rejected[full] = true end",
       "if not passing[full] and not (cures and cures(full)) then rejected[full] = true end",
       "prompt157: a deliberate target is rejected too", expect=hold, script=S)

mutate("Queue.lua",
       "if not seen[full] and not passing[full] and not (cures and cures(full)) then rejected[full] = true end",
       "if not seen[full] and not (cures and cures(full)) then rejected[full] = true end",
       "prompt157: disabling favours cancels an independent passer-by",
       expect="prompt157: turning off favours leaves a remembered passer-by alone", script=S)
