# Mutations for the scan's memory: the answers it keeps between two ticks to
# stop doing the same work two and a half times a second, each put back the way
# it would break -- an answer kept past the moment it stopped being true. Each
# is caught by the scenario in tests/scenarios/perf.lua that names it.

# The never-offer list checked against its copy by size alone, so a name
# swapped for another, which leaves the size alone, is not noticed.
mutate("Queue.lua",
       "\t\t\tif copy[key] ~= flag then fresh = false break end\n",
       "",
       "never-list answers kept over a swapped name",
       expect="the never-offer list edited behind the queue is honoured at once",
       script="runscenarios.py")

# ...and entry by entry alone, so a name taken off it is not noticed.
mutate("Queue.lua",
       "\t\tif size ~= neverSeen.size then fresh = false end\n",
       "",
       "never-list answers kept over a removed name",
       expect="the never-offer list edited behind the queue is honoured at once",
       script="runscenarios.py")

# The answers served under a case-folding compare they were not worked out
# with.
mutate("Queue.lua",
       "\tlocal fresh = neverSeen.list == never and neverSeen.fold == fold\n",
       "\tlocal fresh = neverSeen.list == never\n",
       "never-list answers kept over a new compare",
       expect="a different name compare throws the never-offer answers away",
       script="runscenarios.py")

# The scan's answers left with ns.IsNeverOffered after the walk, for whoever
# asks next -- straight after an edit, among them.
mutate("Queue.lua",
       "\tneverSeen.scan = nil\n",
       "",
       "never-list answers outlive the scan",
       expect="the never-offer list asked between scans reads the list",
       script="runscenarios.py")

# The walk unprotected, so a scan that throws never withdraws them.
mutate("Queue.lua",
       "\tlocal walked, walkError = pcall(IterateUnits, visit, db.sources.pets == true and db.sources.group == true, opts.strays)\n",
       "\tIterateUnits(visit, db.sources.pets == true and db.sources.group == true, opts.strays)\n\tlocal walked, walkError = true\n",
       "never-list answers outlive a scan that threw",
       expect="the never-offer list asked between scans reads the list",
       script="runscenarios.py")

# The empty-table shortcut backwards: no block is ever read.
mutate("Queue.lua",
       "\t\tif next(tried) == nil then return false end\n",
       "\t\tif next(tried) ~= nil then return false end\n",
       "blocks not read at all",
       expect="a block is read the moment it is written, buff by buff",
       script="runscenarios.py")

# One kept key per person rather than one per buff, so the first buff asked
# about answers for all of them.
mutate("Queue.lua",
       "\t\tlocal key = keys[buffKey]\n"
       "\t\tif not key then\n"
       "\t\t\tkey = name .. \"\\0\" .. buffKey\n"
       "\t\t\tkeys[buffKey] = key\n",
       "\t\tlocal key = keys[1]\n"
       "\t\tif not key then\n"
       "\t\t\tkey = name .. \"\\0\" .. buffKey\n"
       "\t\t\tkeys[1] = key\n",
       "one block key answers for every buff",
       expect="a block is read the moment it is written, buff by buff",
       script="runscenarios.py")

# The shared options written only when set, so a favour owed to one person
# is carried to whoever the walk reaches next.
mutate("Queue.lua",
       "\t\topts.offerAnyway = isOwed\n",
       "\t\tif isOwed then opts.offerAnyway = true end\n",
       "one person's favour carried to the next",
       expect="one person's favour is not carried to the next person",
       script="runscenarios.py")

# The favours out of sight all judged on the class nobody wrote.
mutate("Queue.lua",
       "\t\t\t\ttokenless.hasMana = hasMana\n",
       "",
       "a favour out of sight judged without its class",
       expect="each favour out of sight is judged on its own class",
       script="runscenarios.py")

# A stale aura reading rewritten with its new time and its old answer.
mutate("Core.lua",
       "\t\t\tcached.at, cached.has, cached.expires, cached.mine = now, has, expires, mine\n",
       "\t\t\tcached.at = now\n",
       "an old aura reading kept under a new time",
       expect="an old reading of somebody's buffs is replaced by a new one",
       script="runscenarios.py")

# The PvP flags read through safecall again, as they were before the protection
# policy: two pcalls for every person on every scan, 80 more per raid scan,
# which the raid's pcall budget (tests/scenarios/perf-budget.lua) is there to
# catch. The baseline before the refactor would fail it at 161.
mutate("Queue.lua",
       "\tif type(isPvP) == \"function\" then pvp = plain(isPvP(unit)) end\n"
       "\tif type(isFFA) == \"function\" then ffa = plain(isFFA(unit)) end\n",
       "\tpvp = safecall(isPvP, unit)\n"
       "\tffa = safecall(isFFA, unit)\n",
       "the PvP flags back on safecall",
       expect="perf-budget: a scan stays inside its pcall budget on every client",
       script="runscenarios.py")

# Peak at 195 active locals in a block before the first declaration.
# Its locals go out of scope before the rest of Core.lua, so growth
# elsewhere cannot turn the headroom check into a syntax error.
_start = "local ns = select(2, ...)\n"
mutate("Core.lua",
       _start,
       "do local " + ", ".join(["_"] * 195) + " end\n" + _start,
       "Core.lua's main chunk filled to five free",
       expect="free, want 10 -- put helpers",
       script="validate.py")
