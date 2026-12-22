# The third pass's "own" package: the core, your own buffs and the tables. Every
# fault put back has to be caught by the scenario that names it
# (tests/scenarios/third-own.lua).
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"

# ------------------------------------------------ modules and profiles
mutate("Core.lua",
       "event == \"OnProfileChanged\" and not carried\n",
       "event == \"OnProfileChanged\"\n",
       "third-own: a change of profile switches a module back on",
       expect="third-own: a profile another character carried over leaves this one's modules as they are", script=S)
mutate("Core.lua",
       "event == \"OnProfileChanged\" and not carried\n",
       "event == \"OnProfileLost\" and not carried\n",
       "third-own: an old profile switched to is never carried over",
       expect="third-own: a profile from before the modules is still carried over when it is switched to", script=S)
