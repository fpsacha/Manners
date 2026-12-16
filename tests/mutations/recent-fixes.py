# The hunt of 16 December 2026 over the recent work: the lowest rank for
# passers-by and my own thank-you lines.

S = "runscenarios.py"

mutate("Queue.lua",
       "if has == false and opts.lowRank and ns.ReadingSource(opts.guid, buff.key, opts.now) == \"below\" then",
       "if false then",
       "recent-fix: a passer-by wearing the lowest rank is read as lacking the buff",
       expect="recent-fix: a passer-by given the lowest rank is not offered it again", script=S)

mutate("Core.lua",
       "	if has == false and found then src = \"below\" end\n",
       "",
       "recent-fix: a worn rank below the landing one leaves no word of itself",
       expect="recent-fix: a passer-by wearing a middle rank is not cast the lowest under it", script=S)

mutate("Speech.lua",
       "local first = ns.SaidName(ns.ShortName(seen.name))",
       "local first = ns.ShortName(seen.name)",
       "recent-fix: my own thank-you line says the whole name whatever the switch",
       expect="recent-fix: my own thank-you line says the first name only when that switch is on", script=S)

mutate("Speech.lua",
       "while cut > 0 and row:byte(cut + 1) >= 128 and row:byte(cut + 1) <= 191 do cut = cut - 1 end",
       "",
       "recent-fix: my own thank-you line is cut at the byte, inside a character",
       expect="recent-fix: my own thank-you line is never cut inside a character", script=S)
