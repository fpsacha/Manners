# What round 10's cure fixes pinned (tests/scenarios/cure10-fixes.lua): the
# person line only for a shown button, the modifier in the line and tooltip,
# and the row of buttons kept off the prompt when the cure sits under it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
CF = "Modules/Combat/CureFight.lua"

mutate(CF,
       " and header and tonumber(unit:sub(6)) + 1 <= (header:GetAttribute(\"manners-party\") or 0) then\n\t\tlocal line",
       " then\n\t\tlocal line",
       "cure10-fix: the line sends the player to a button not shown",
       expect="cure10-fix: somebody who joined mid-fight has no button shown, so the line says target them", script=S)

mutate(CF,
       "\t\treturn ctrl and L[\"Ctrl-%s\"]:format(line) or shift and L[\"Shift-%s\"]:format(line) or line\n",
       "\t\treturn line\n",
       "cure10-fix: the person line leaves out the modifier",
       expect="cure10-fix: the person line says shift-click when the cure they need is the Shift one", script=S)

mutate(CF,
       "person.mod == \"ctrl\" and L[\"Ctrl-%s\"]:format(line) or person.mod == \"shift\" and L[\"Shift-%s\"]:format(line) or line,",
       "line,",
       "cure10-fix: the tooltip leaves out the modifier",
       expect="cure10-fix: the person line says shift-click when the cure they need is the Shift one", script=S)

mutate(CF,
       "\t\tif clear then return shape end\n",
       "\t\tif clear and shape ~= \"low\" then return shape end\n",
       "cure10-fix: the row stands over the prompt when attached under",
       expect="cure10-fix: attached under the prompt, the person buttons do not stand over it", script=S)

mutate("Modules/Combat/CureFight.lua",
       "local peopleKey = size .. \":\" .. shape .. \":\" .. tostring(two)",
       "local peopleKey = size .. \":\" .. shape",
       "audit December: a second cure overlaps party buttons",
       expect="the row did not follow", script="runscenarios.py")
