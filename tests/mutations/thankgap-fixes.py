# Issue 124: a thank held by the ten-second gap is asked again once it is over.

S = "runscenarios.py"

mutate("Favours.lua",
       "if why == L[\"thanked somebody a moment ago\"] and not seen.gapRetry and lastAt\n",
       "if false and why == L[\"thanked somebody a moment ago\"] and not seen.gapRetry and lastAt\n",
       "thankgap-fix: a thank held by the gap is dropped",
       expect="thankgap-fix: a second buffer inside the gap is thanked once the gap is over", script=S)

mutate("Favours.lua",
       "if why == L[\"thanked somebody a moment ago\"] and not seen.gapRetry and lastAt\n",
       "if why == L[\"thanked somebody a moment ago\"] and lastAt\n",
       "thankgap-fix: a thank held by the gap is asked again every time",
       expect="thankgap-fix: a thank held by the gap is asked again once, not over and over", script=S)

mutate("Favours.lua",
       "\t\t\t\t\tif not (ns.db and ns.db.profile and ns.db.profile.enabled) then return end\n",
       "",
       "audit December: a retry sends while disabled",
       expect="thankgap-fix: turning Manners off", script="runscenarios.py")
