# Mutations for Myself first (Who comes first, priority.self, off; asked for on
# CurseForge). Each is caught by the scenario in tests/scenarios/selffirst.lua
# that names it.

S = "runscenarios.py"

mutate("Queue.lua",
       "\t\tentry.priority = PRIORITY.selfFirst\n",
       "",
       "selffirst: the switch moves nothing",
       expect="selffirst: on, your missing buff comes before everybody but your target", script=S)

mutate("Queue.lua",
       "\tif db.priority.self == true and has ~= true and entry.priority ~= PRIORITY.selfLast\n",
       "\tif has ~= true and entry.priority ~= PRIORITY.selfLast\n",
       "selffirst: yourself first with the switch off",
       expect="selffirst: off by default, your missing buff waits behind favours", script=S)

mutate("Core.lua",
       "\t\t\tself = false,\n\t\t\t-- Off: a cure waits",
       "\t\t\tself = true,\n\t\t\t-- Off: a cure waits",
       "selffirst: on by default",
       expect="selffirst: off by default, your missing buff waits behind favours", script=S)

mutate("Queue.lua",
       "PRIORITY.selfFirst = 0.25\n",
       "PRIORITY.selfFirst = 1.25\n",
       "selffirst: behind favours even with the switch on",
       expect="selffirst: on, your missing buff comes before everybody but your target", script=S)

mutate("Options/Window/Layout.lua",
       "\t\t\t\t\t\"who.selfFirst\",\n",
       "",
       "selffirst: the switch not placed",
       expect="selffirst: the switch is under Who comes first", script=S)
