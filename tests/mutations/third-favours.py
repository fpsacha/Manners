# The third pass over noticing favours and thanking for them (Favours.lua, Hints.lua,
# Queue.lua; December 2026): every fault put back has to be caught by the scenario that
# names it (tests/scenarios/third-favours.lua, unless the scenario is an older one).
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
N = "third-favours: "

# ------------------------------------------------ already on you after a loading screen
CARRIED = N + "a buff already on you after a loading screen is no favour"
mutate("Favours.lua",
       "\t\t\t\t\t\tlocal judged = watching and spellId and not Carried(aura, expires)\n",
       "\t\t\t\t\t\tlocal judged = watching and spellId\n",
       "third-favours: a buff from before the loading screen is a favour",
       expect=CARRIED, script=S)
mutate("Favours.lua",
       "\t\t\tand ends > 0 and length > 0 and ends - length < cw.since - 1\n",
       "\t\t\tand ends > 0 and length > 0\n",
       "third-favours: every buff with a timer reads as carried over",
       expect=N + "a buff that lands just after a loading screen still counts", script=S)

# ------------------------------------------------------ a buff that landed in a fight
FIGHT = N + "a buff given to you in a fight is noticed as the fight ends"
mutate("Favours.lua",
       "\t\t\tif doubt or blind then missedInFight = MISSED_TRIES end\n",
       "",
       "third-favours: a fight that hid your buffs is never looked at again",
       expect=FIGHT, script=S)
mutate("Favours.lua",
       "\t\t\tif doubt or blind then missedInFight = MISSED_TRIES end\n",
       "\t\t\tif doubt then missedInFight = MISSED_TRIES end\n",
       "third-favours: a buff read with its spell withheld counts as read",
       expect=FIGHT + " (its spell withheld)", script=S)
mutate("Favours.lua",
       "\t\tif fighting or AurasHidden() then return end\n",
       "\t\tif fighting then return end\n",
       "third-favours: your buffs walked every tick while the client withholds them",
       expect=N + "your buffs still withheld after the fight are read once the client lets go", script=S)
mutate("Favours.lua",
       "\t\telseif missedInFight > 0 then\n",
       "\t\telseif false then\n",
       "third-favours: a favour from a hidden fight is thanked after it",
       expect=N + "a change to your buffs right after a hidden fight thanks nobody for the fight's", script=S)
mutate("Favours.lua",
       "\t\telseif primed and (not doubt or doubt == \"empty\")",
       "\t\telseif (not doubt or doubt == \"empty\")",
       "third-favours: one reading after a long fight is taken for a settled baseline",
       expect=N + "the first buff after a /reload in a long fight is noticed", script=S)
mutate("Favours.lua",
       "\t\tmissedInFight = missedInFight - 1\n",
       "",
       "third-favours: a refused list walked every tick for good",
       expect=N + "a list refused after a fight is asked for a while and then left alone", script=S)
