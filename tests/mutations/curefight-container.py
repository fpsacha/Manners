# The Combat module's client-owned aura display on secret-aura clients.

S = "runscenarios.py"
N = "curefight-container: "

mutate("Modules/Combat/CureFight.lua",
       "\t\t\tif slot.button and CureNeed and CureNeed.Attach(index, slot.button) then CureNeed.SetKinds(index, kinds) end\n",
       "",
       "curefight-container: Forever never gets the game's aura display",
       expect=N + "forever: the game shows the debuff", script=S)

mutate("Modules/Combat/CureFight.lua",
       "if not plainSpell.kinds[kind] and not shiftSpell.kinds[kind] then",
       "if true then",
       "audit December: Ctrl duplicates a poison hint on a curse button",
       expect="curefight-container: a second poison cure", script=S)

mutate("Modules/Combat/CureNeed.lua",
       "local FILTER = \"HARMFUL\"\n",
       "local FILTER = \"HARMFUL|RAID\"\n",
       "curefight-container: the client's count of your cures decides again",
       expect="curefight-container: forever: a curse the client does not count as yours to remove still shows", script="runscenarios.py")
