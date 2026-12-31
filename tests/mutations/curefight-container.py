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

_KEY = "curefight-container: forever: the card the game draws says the key that casts, as it is bound now"
mutate("Modules/Combat/CureNeed.lua", 'do card.key:SetText(key or "") end', 'do card.key:SetText("") end',
       "curefight-container: a card of the game's says no key", expect=_KEY, script="runscenarios.py")
mutate("Modules/Combat/CureFight.lua", "\t\t\tSetMouse(slot, slot.list ~= nil)\n\t\t\tShowKey(slot)\n", "\t\t\tSetMouse(slot, slot.list ~= nil)\n",
       "curefight-container: a key bound since is not on the game's card at the pull", expect=_KEY, script="runscenarios.py")
