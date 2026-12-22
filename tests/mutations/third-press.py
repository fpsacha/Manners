# The third bug pass of 21 December 2026, the press (Clicks.lua, Prompt/Press.lua,
# Prompt/Fight.lua): every fault put back has to be caught by the scenario that
# names it (tests/scenarios/third-press.lua).
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
FIGHT = "Prompt/Fight.lua"

# ------------------------------------------------ the fight's round
mutate(FIGHT,
       "\tS.heldEntry = entry\n",
       "",
       "third-press: the panel's name for a right-click stays on whoever the pull had",
       expect="third-press: in a fight a right-click is about the person the panel names now", script=S)
mutate(FIGHT,
       "\t\tS.heldEntry = nil\n",
       "",
       "third-press: a right-click after the round is about the last one pressed for",
       expect="third-press: with the fight's round over a right-click is about nobody", script=S)
QUICK = "third-press: quick presses in a fight spend nobody else's turn"
mutate(FIGHT,
       "\t\tcontrol:SetAttribute(\"manners-rest\", %d)\n",
       "\t\tcontrol:SetAttribute(\"manners-rest\", %d * 0)\n",
       "third-press: a step rests for no time at all",
       expect=QUICK, script=S)
mutate(FIGHT,
       "\t\tcontrol:SetAttribute(\"manners-held\", held)\n\t\treturn false\n",
       "\t\tcontrol:SetAttribute(\"manners-held\", held)\n\t\treturn nil, \"step\"\n",
       "third-press: a press in the rest steps all the same",
       expect=QUICK, script=S)
mutate(FIGHT,
       "\tif left > 0 then self:SetAttribute(\"state-mannersbeat\", 0) end\n",
       "",
       "third-press: the clock beats once and the rest never ends",
       expect=QUICK, script=S)
mutate(FIGHT,
       " and held <= %d then\n",
       " and held > %d - 100 then\n",
       "third-press: a round whose clock stands still keeps the key dead",
       expect="third-press: a round whose clock never runs still gives the key back", script=S)
mutate("Prompt/Press.lua",
       "\t\tand Prompt:FightPressHeld() then\n",
       "\t\tand false then\n",
       "third-press: a press held back is filed as one that went out",
       expect="third-press: a press held back in a fight files nothing", script=S)
mutate(FIGHT,
       "\tS.clickAt = nil\n",
       "",
       "third-press: a quick press of the round is taken for the first one's echo",
       expect="third-press: a quick second press in a fight is filed on the person it cast at", script=S)
RAID = "third-press: in a raid the fight's round holds everybody, the tanks first"
mutate(FIGHT,
       "local ROTA_MAX = 40\n",
       "local ROTA_MAX = 12\n",
       "third-press: the round stops at twelve",
       expect=RAID, script=S)
mutate(FIGHT,
       "\tfor _, entry in ipairs(TanksFirst(queue)) do\n",
       "\tfor _, entry in ipairs(queue) do\n",
       "third-press: the tanks wait their turn by the alphabet",
       expect=RAID, script=S)
mutate(FIGHT,
       " and entry.ranged ~= false and ns.IsTankUnit(entry.unit)\n",
       " and ns.IsTankUnit(entry.unit)\n",
       "third-press: a tank out of reach is given the first press",
       expect=RAID, script=S)
SPENT = "third-press: with the round over the prompt steps back and lets clicks through"
mutate(FIGHT,
       "\tif i > n then self:EnableMouse(false) end\n",
       "",
       "third-press: a spent prompt goes on taking the clicks",
       expect=SPENT, script=S)
mutate(FIGHT,
       "\tR.button:EnableMouse(true)\n",
       "",
       "third-press: the mouse is not given back after the fight",
       expect=SPENT, script=S)
mutate("Prompt/Effects.lua",
       "\tif Prompt:FightRotaDone() and not S.outcomeKind then return SPENT_ALPHA end\n",
       "",
       "third-press: a spent prompt stays bright",
       expect=SPENT, script=S)
mutate("Prompt/Effects.lua",
       "\tif Prompt:FightRotaDone() and not S.outcomeKind then return SPENT_ALPHA end\n",
       "\tif Prompt:FightRotaDone() then return SPENT_ALPHA end\n",
       "third-press: the last verdict is drawn faint",
       expect=SPENT, script=S)
mutate("Prompt/Refresh.lua",
       "\t\tif self:FightRotaDone() then self:ReapplyCombatDim() end\n",
       "",
       "third-press: the spent prompt's step back is never drawn",
       expect=SPENT, script=S)
mutate(FIGHT,
       "\tif header.hideDriven then header:SetAttribute(\"state-\" .. STATE, \"peace\") end\n",
       "",
       "third-press: a prompt to hide stays up when the driver had read the fight already",
       expect="third-press: hidden for the fight though the driver already read it", script=S)
