# Automatic switching and the one character's saved visit across a reload.
A = "AutoProfile.lua"
S = "runscenarios.py"
MOVE = "autoswap: moving the prompt holds the switch until lock"

mutate(A, "\tif held then st.at = nil end\n", "",
       "autoswap: a held arrival counts as complete on reload",
       expect="autoswap: a reload during a held switch retries the arrival", script=S)
mutate(A, "\t\t\tif st and auto.pending then st.at = auto.pending end\n", "",
       "autoswap: a picked profile outlasts a hold but not a reload",
       expect="autoswap: a manual choice ends a held arrival across reload", script=S)
mutate(A, "auto.look, auto.pending = look, pending", "auto.pending = pending",
       "autoswap: a rename counts as a manual pick during the settle",
       expect="autoswap: a rename during the settle does not cancel an arrival", script=S)
mutate(A, "auto.look, auto.pending = look, pending", "auto.look = look",
       "autoswap: a rename cancels a held arrival",
       expect="autoswap: a rename leaves a held switch pending", script=S)
mutate(A, "\t\tif st then st.at = at end\n", "",
       "autoswap: a rename marks an unfinished visit complete",
       expect="autoswap: reloading after a rename still retries the held arrival", script=S)
mutate(A, '\tif ns.PromptMove and ns.PromptMove.Active() then return "window" end\n', "",
       "autoswap: a switch interrupts moving the prompt", expect=MOVE, script=S)
mutate(A, "\tst.at = at\n\tlocal name, current = st.rules[at], P.Current()",
       "\tlocal name, current = st.rules[at], P.Current()",
       "autoswap: another event repeats a settled switch", expect=MOVE, script=S)
mutate(A, '\tif W and W.PickerUp and W.PickerUp() then return "window" end\n', "",
       "autoswap: a switch interrupts an open colour picker",
       expect="autoswap: a colour edit stays on the original profile", script=S)
