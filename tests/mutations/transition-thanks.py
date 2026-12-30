S = "runscenarios.py"
F = "Favours.lua"
PAUSE = "thank-unseen: zoning cancels pauses and leaves the next thank free"
mutate(F, "if zone ~= thankZone then return end", "",
       "transition-thanks: a gap retry crosses a zone", expect="thank-unseen: zoning cancels the gap retry", script=S)
mutate(F, "if waiting ~= mine then return end\n\t\t\twaiting = nil\n\t\t\tif ns.thankLog.waiting == mine",
       "waiting = nil\n\t\t\tif ns.thankLog.waiting == mine",
       "transition-thanks: a named thank outlives its zone", expect=PAUSE, script=S)
mutate(F, "timer.After(pause, function()\n\t\t\tif waiting ~= mine then return end",
       "timer.After(pause, function()", "transition-thanks: an unseen thank outlives its zone", expect=PAUSE, script=S)
mutate(F, "if Expired(mine, GetTime()) then return end", "",
       "transition-thanks: the last half second extends the deadline",
       expect="thank-unseen: a target cleared at the deadline cannot extend it", script=S)
mutate(F, "if seen.name ~= mine.name then return end", "if seen.name ~= nil then return end",
       "transition-thanks: knowing a vanished caster drops the thank",
       expect="third-favours: clearing a target thanks a caster who went out of sight", script=S)
mutate(F, "for key in pairs(keys) do unseenAt[key] = now end", "",
       "transition-thanks: a combined press only thanks the newest spell",
       expect="thankpress: one press thanks both unseen spells", script=S)
