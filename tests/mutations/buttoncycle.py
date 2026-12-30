# Combat buttons across changes in pet range, casts, bindings and spellbook.
MP = "Modules/Combat/MendPet.lua"
BF = "Modules/Combat/BreakFree.lua"
W = "Modules/Combat/Wards.lua"


def fault(file, old, new, label, scenario):
    mutate(file, old, new, "buttoncycle: " + label,
           expect="buttoncycle: " + scenario, script="runscenarios.py")


HUNTER = "a hunter dies and revives with a hurt pet"
DEAD = 'plain(UnitIsDeadOrGhost("player")) == true'
fault(MP, DEAD, "false", "a dead hunter still sees Mend Pet", HUNTER)
fault(MP, 'or event == "PLAYER_UNGHOST" then', "then", "Mend Pet waits for a health event after revival", HUNTER)
fault(BF, DEAD, "false", "a dead player is still told to break free", "death ends a break free reminder")
fault(BF, '\t\tframe:RegisterEvent("PLAYER_DEAD")\n', "",
      "break free waits for a timer on death", "death ends a break free reminder")
WARD = "death drops active and pending wards"
fault(W, DEAD, "false", "a late hit lights a dead mage's ward", WARD)
fault(W, 'elseif event == "PLAYER_DEAD" then', "elseif false then", "a hit survives death", WARD)

PET = "a pet moving in and out of reach"
fault(MP, "\tif health <= 0 then return false, true end\n", "",
      "a zero-health pet lights Mend Pet", PET)
fault(MP, "if watch and fightOn and not checkingRange", "if false and fightOn and not checkingRange",
      "movement alone never changes Mend Pet", PET)
fault(MP, "if watch and fightOn and not checkingRange", "if watch and fightOn",
      "each pet event starts another range check", PET)
fault(MP, 'if fightOn and Active() then ns.Guard("mend pet", Paint) end',
      'if Active() then ns.Guard("mend pet", Paint) end',
      "Mend Pet checks reach after the fight", PET)
for path, label in ((MP, "Mend Pet"), (BF, "Break Free")):
    fault(path, "\tif not armedMacro then return end\n", "",
          "a disarmed " + label + " key steals a press", "a disarmed key leaves the prompt alone")

fault(W, "if looking and looking <= wake then return end", "if looking then return end",
      "a longer cast holds a new ward back", "a new ward need can come due sooner")
SPENT = "a delayed callback cannot revive a spent hit"
fault(W, "\tif worth < 0 then due = nil return end\n", "",
      "a delayed callback shows an expired hit", SPENT)
fault(W, "if (active or due) and type(id)", "if active and type(id)",
      "a ward cast during a wait comes up again", SPENT)
fault(W, "dirty, settledOn = true, false", "dirty = true",
      "a lost ward remains armed", "a spellbook change takes effect at the next pull")
TIP = "a disappearing ward closes only its tooltip"
fault(W, "\tif not slot.visible then Layout.HideTip(slot.button) end\n", "", "the ward leaves a floating tooltip", TIP)
fault("Modules/Combat/Layout.lua", "if tip and tip:IsOwned(button) then", "if tip then",
      "leaving a ward hides another tooltip", TIP)
