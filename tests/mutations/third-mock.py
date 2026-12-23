# The mock held to the game (22 December 2026): the faults it showed in the addon, put
# back, and the mock's own new rules taken away again. Each is caught by the scenario it
# names, most of them in tests/scenarios/third-mock.lua.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
T = "third-mock: "

# ------------------------------------------------ the mana floor on hidden mana
FLOOR = T + "camelot: the mana floor holds back where the game hides your mana"
mutate("Queue.lua",
       "\t\tlocal under, at = sweep.UnderByCost(limit, most)\n",
       "\t\tlocal under, at = nil, nil\n",
       "third-mock: the mana floor holds nothing where your mana is hidden",
       expect=FLOOR, script=S)
mutate("Queue.lua",
       "\t\t\tif one.cost * 100 <= limit * most then\n\t\t\t\tlocal usable",
       "\t\t\tif true then\n\t\t\t\tlocal usable",
       "third-mock: the floor judged by a buff dearer than itself",
       expect=FLOOR, script=S)
mutate("Queue.lua",
       "\t\t\tif a.cost ~= b.cost then return a.cost > b.cost end\n",
       "\t\t\tif a.cost ~= b.cost then return a.cost < b.cost end\n",
       "third-mock: the floor judged by the cheapest buff",
       expect=FLOOR, script=S)
mutate("Queue.lua",
       "\t\tif under ~= nil then sweep.saving, sweep.resume",
       "\t\tif true then sweep.saving, sweep.resume",
       "third-mock: a form lets the floor go",
       expect=T + "the floor stays as it was while no spell can tell your mana", script=S)
mutate("Queue.lua",
       "\t\t\t\tif plain(usable) == true then return false, one.cost * 100 / most end\n",
       "\t\t\t\tif plain(usable) == true then return false, one.cost * 100 / most end\n\t\t\t\treturn nil\n",
       "third-mock: a spell with no reagent holds everybody back for good",
       expect=T + "the floor stays as it was while no spell can tell your mana", script=S)
SAYS = T + "the line under the slider says where the floor really stops"
mutate("Options/When.lua",
       "\t\t\t\t\tlocal at = floor > 0 and ns.ManaFloorByCost(floor) or nil\n",
       "\t\t\t\t\tlocal at = nil\n",
       "third-mock: the note promises a floor the game hides",
       expect=SAYS, script=S)
mutate("Options/When.lua",
       "\t\t\t\t\treturn not (floor > 0) or ns.ManaFloorByCost(floor) == 0\n",
       "\t\t\t\t\treturn not (floor > 0)\n",
       "third-mock: who is still offered live under a floor that holds nothing",
       expect=SAYS, script=S)

mutate("Queue.lua",
       "\t\t\t\tif plain(usable) == true or plain(noMana) == true then return at end\n",
       "\t\t\t\tif true then return at end\n",
       "third-mock: the note names a group buff with no reagent",
       expect=SAYS, script=S)
mutate("Queue.lua",
       "\t\treturn dearest or 0\n",
       "\t\treturn 0\n",
       "third-mock: in a form the note says nothing is held back",
       expect=SAYS, script=S)

# ------------------------------------------------ two units the game does not compare
mutate("Resurrect.lua",
       "\tlocal chosen = unit == \"target\" or unit == \"focus\"\n\t\tor plain",
       "\tlocal chosen = plain",
       "third-mock: your dead focus is asked whether it is your focus",
       expect=T + "your dead focus is still offered a resurrection where nothing else is", script=S)
mutate("Core.lua",
       "buff.pet and source == \"pet\" then mine = true end\n",
       "buff.pet and plain(UnitIsUnit(source, \"pet\")) == true then mine = true end\n",
       "third-mock: your imp's Fire Shield is somebody else's",
       expect="fireshield: the tank wearing it from your imp is covered", script=S)

# ------------------------------------------------ chat the game holds back
HIDES = T + "camelot: the switches for asking in chat say where chat is hidden"
mutate("Options/Who.lua",
       "\t\t\t\t\tif ns.caps.family ~= \"modern\" then return text end\n\t\t\t\t\treturn text .. \" \" .. L[\"In dungeons",
       "\t\t\t\t\tif true then return text end\n\t\t\t\t\treturn text .. \" \" .. L[\"In dungeons",
       "third-mock: nothing says a dungeon hides chat",
       expect=HIDES, script=S)
mutate("Modules/Services/Options.lua",
       "\t\t\tif ns.caps.family ~= \"modern\" then return text end\n",
       "\t\t\tif true then return text end\n",
       "third-mock: Requests I accept keeps quiet about dungeons",
       expect=HIDES, script=S)

# ------------------------------------------------ what the client hides, looked at
mutate("Modules/Combat/Moments.lua",
       "\tif whose ~= nil and whose ~= \"target\" then return end\n",
       "\tif unit ~= \"target\" then return end\n",
       "third-mock: the hidden token of your target's cast is compared",
       expect="interrupt-data: Frostbolt with a hidden flag still lights at once", script=S)

# ------------------------------------------------ a protected frame in a fight
mutate("Prompt/Rows.lua",
       "\tlocal combat = InCombatLockdown()\n\tlocal pulling",
       "\tlocal combat = false\n\tlocal pulling",
       "third-mock: a name's button moved and shown in a fight",
       expect=T + "the names in the list are painted in a fight without touching their buttons", script=S)
