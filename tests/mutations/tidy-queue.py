# Conflicting answers on two tokens for the same character, in either order.
S = "runscenarios.py"
DEATH = "res-review: a death rules out a buff through another token"
mutate("Core.lua", "if ns.deadSeen then ns.deadSeen[#ns.deadSeen + 1] = unit end\n\t\treturn false, true, true",
       "if ns.deadSeen then ns.deadSeen[#ns.deadSeen + 1] = unit end\n\t\treturn false, true",
       "tidy-queue: death is an ordinary rejection", expect=DEATH, script=S)
mutate("Queue.lua", "if dead and bad and not owner and (seen[bad] or opts.folding) then",
       "if false then", "tidy-queue: keep the earlier buff after a death", expect=DEATH, script=S)
mutate("Queue.lua", "if person and (dead or watch or next(owed) or next(passing)) then",
       "if person and (watch or next(owed) or next(passing)) then",
       "tidy-queue: forget the earlier death before a buff", expect=DEATH, script=S)

REQUEST = "offergroup: a favour must not hide an explicit request for a group buff"
mutate("Queue.lua", "if not buff and isOwed and not unasked then", "if not buff and blessingFirst then",
       "tidy-queue: a favour hides a named request for a stacking buff", expect=REQUEST, script=S)
mutate("Queue.lua", "if wished and byName then", "if wished then",
       "tidy-queue: a generic request overrides the group restriction", expect=REQUEST, script=S)
