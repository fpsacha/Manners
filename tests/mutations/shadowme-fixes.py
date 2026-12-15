# Shadow Protection held to the player (meChoice).

S = "runscenarios.py"

mutate("Core.lua",
       "if opts.meOnly and (buff.tankChoice or buff.meChoice) and opts.meOnly[buff.key] and not freed then return false end",
       "if opts.meOnly and buff.tankChoice and opts.meOnly[buff.key] and not freed then return false end",
       "shadowme-fix: Only me does not hold the party back",
       expect="shadowme-fix: held to me, nobody else is offered Shadow Protection", script=S)
