# The third bug pass of 21 December 2026, the prompt itself (Prompt/Refresh.lua,
# Paint.lua, Button.lua, Panel.lua, List.lua, Rows.lua, Text.lua): every fault put
# back has to be caught by the scenario that names it
# (tests/scenarios/third-prompt.lua).
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
REFRESH = "Prompt/Refresh.lua"
BUTTON = "Prompt/Button.lua"

# ------------------------------------------------ as a fight starts
mutate(REFRESH,
       "\t\tif self:OutcomeLive() and not ArmingForFight() then\n",
       "\t\tif self:OutcomeLive() then\n",
       "third-prompt: the last verdict keeps the panel up for the fight",
       expect="third-prompt: a fight that starts under the last buff's verdict takes the prompt down", script=S)
mutate(REFRESH,
       "\tif S.testMode and ArmingForFight() then self:ExitTest(nil, true) end\n",
       "",
       "third-prompt: a preview is carried into the fight",
       expect="third-prompt: a preview gives way to the people waiting as a fight starts", script=S)
mutate(REFRESH,
       "\tif S.testMode and ArmingForFight() then self:ExitTest(nil, true) end\n",
       "\tif S.testMode and ArmingForFight() and #ns.BuildQueue() > 0 then self:ExitTest(nil, true) end\n",
       "third-prompt: a preview with nobody waiting is left up for the fight",
       expect="third-prompt: a preview with nobody waiting is not left up for a fight", script=S)

# ------------------------------------------------ the fight's lines
mutate(REFRESH,
       "\t\t\t\t\t\tor at and L[\"in a fight -- one press left\"]\n",
       "",
       "third-prompt: a round of one reads as if every press cast",
       expect="third-prompt: in a fight with one person left the prompt says one press is left", script=S)
mutate(REFRESH,
       "\t\t\t\t\t\tor at and L[\"in a fight -- one press left\"]\n\t\t\t\t\t\tor L[\"in a fight -- every press casts it\"]) .. \"|r\")\n",
       "\t\t\t\t\t\tor L[\"in a fight -- one press left\"]) .. \"|r\")\n",
       "third-prompt: with no round the prompt promises one press",
       expect="third-prompt: with no round to go, the prompt says every press casts it", script=S)
mutate("Prompt/Paint.lua",
       "\tif R.subText:IsShown() then SetLine(R.subText, \"|cffb0b0b0\" .. why .. \"|r\") end\n",
       "",
       "third-prompt: a held prompt keeps the last person's second line",
       expect="third-prompt: switched off in a fight, the prompt says in one breath that a press still casts", script=S)

# ------------------------------------------------ what locks it again
mutate(BUTTON,
       "\treturn editUnlocked and L[\"It locks when Edit Mode closes\"] or L[\"Save and close locks it\"]\n",
       "\treturn L[\"Save and close locks it\"]\n",
       "third-prompt: in Edit Mode the prompt names a button that is not there",
       expect="third-prompt: an unlocked prompt names what locks it, in Edit Mode too", script=S)

# ------------------------------------------------ the tooltip
mutate(BUTTON,
       "\t\tif entry.ask then return L[\"Click to ask them.\"] end\n",
       "",
       "third-prompt: a click that asks is said to cast",
       expect="third-prompt: the full tooltip of somebody to ask says a click asks", script=S)
mutate(BUTTON,
       "\t\tif entry.courtesy and entry.courtesy.stage == \"trade\" then return L[\"Click to open the trade.\"] end\n",
       "",
       "third-prompt: a click that opens a trade is said to cast",
       expect="third-prompt: the full tooltip says what a click does, over a trade they asked for", script=S)
mutate(BUTTON,
       "AddDoubleLine(ClickWords(S.current) or L[\"Click to cast.\"], L[\"Hold Shift for more\"],",
       "AddDoubleLine(L[\"Hold Shift for more\"], \"\",",
       "third-prompt: the short tooltip never says that a click casts",
       expect="third-prompt: the short tooltip says what a click does, over a buff", script=S)

# ------------------------------------------------ what a press came to
mutate("Clicks.lua",
       "how and how.sub or wasOwed and L[\"favour returned\"] or SpellLabel(spellId), pending.buffKey)",
       "how and how.sub or SpellLabel(spellId), pending.buffKey)",
       "third-prompt: a favour returned is not called one",
       expect="third-prompt: a buff the game confirms says what it was, for a favour", script=S)
mutate("Clicks.lua",
       "how and how.sub or wasOwed and L[\"favour returned\"] or SpellLabel(spellId), pending.buffKey)",
       "how and how.sub or L[\"favour returned\"], pending.buffKey)",
       "third-prompt: a buff nobody was owed is called a favour returned",
       expect="third-prompt: a buff the game confirms says what it was, for a passer-by", script=S)

# ------------------------------------------------ what went wrong, read
HOLD = "third-prompt: a refusal with nobody left is up long enough to be read (full)"
mutate(REFRESH,
       "\t\tself:HoldRefusal()\n",
       "",
       "third-prompt: a refusal is gone in six tenths of a second",
       expect=HOLD, script=S)
mutate("Prompt/Effects.lua",
       "S.outcomeAt + (S.outcomeHold or OUTCOME_SECONDS) - OUTRO_SECONDS - GetTime())",
       "S.outcomeAt + OUTCOME_SECONDS - OUTRO_SECONDS - GetTime())",
       "third-prompt: a refusal held to be read fades at once",
       expect=HOLD, script=S)
mutate("Prompt/Paint.lua",
       "\t\tC_Timer.After(math.max(0, S.outcomeAt + REFUSAL_SECONDS - GetTime()) + 0.05, function()\n",
       "\t\tC_Timer.After(math.max(0, S.outcomeAt + REFUSAL_SECONDS - GetTime()) + 9.05, function()\n",
       "third-prompt: a refusal waits for a scan to take it down",
       expect="third-prompt: a refusal with nobody left is up long enough to be read (calm)", script=S)
mutate(REFRESH,
       "\tS.outcomeHold = nil\n",
       "",
       "third-prompt: a held refusal stands over the next person",
       expect="third-prompt: somebody turning up ends a refusal held to be read", script=S)
mutate("Prompt/Paint.lua",
       "\tif S.outcomeKind ~= \"failed\" or S.outcomeHold then return end\n",
       "\tif not S.outcomeKind or S.outcomeHold then return end\n",
       "third-prompt: a landing is held as long as a refusal",
       expect="third-prompt: a buff that landed is off the screen as soon as ever", script=S)
