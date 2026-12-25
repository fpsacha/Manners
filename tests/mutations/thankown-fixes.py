# My own thank-you lines (issue 129).

S = "runscenarios.py"

mutate("Speech.lua",
       "if row ~= \"\" and not (row:find(\"{buff}\", 1, true) and not spell) then\n",
       "if row ~= \"\" then\n",
       "thankown-fix: a line with the spell is said where the spell is not known",
       expect="thankown-fix: a line that needs the spell is left unsaid where it is not known", script=S)

mutate("Speech.lua",
       "if #choices > 1 and pick == lastOwnThank then\n",
       "if false then\n",
       "thankown-fix: the same line twice in a row",
       expect="thankown-fix: two lines never repeat back to back", script=S)

mutate("Speech.lua",
       "		local own, unsaid = ns.OwnThankLine(seen, unit)\n		if unsaid then return false end\n		if own then\n",
       "		local own = nil\n		if own then\n",
       "thankown-fix: the player's line is never whispered",
       expect="thankown-fix: the whispered thank-you says the player's line to the giver", script=S)
