# The call to turn on friendly nameplates: Who to buff's red dot and red note,
# and Start here's note and button under step 1 (tests/scenarios/plates-cta.lua).
# Each fault is caught by the scenario that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"

# Who to buff's dot blind to the nameplates.
mutate("Options/Shared.lua",
       "\t\treturn NoSources() or (Page.PlatesWanted ~= nil and Page.PlatesWanted())\n",
       "\t\treturn NoSources()\n",
       "plates-cta: no red dot for the nameplates",
       expect="Who to buff has no red dot", script=S)

# ...and lit with passers-by off.
mutate("Options/Who.lua",
       "function Page.PlatesWanted()\n\treturn not PlatesHidden()\n",
       "function Page.PlatesWanted()\n\treturn ns.FriendlyPlatesOff()\n",
       "plates-cta: the call made with passers-by off",
       expect="passers-by are off and Who to buff has a red dot", script=S)

# The note under the red dot back to grey.
mutate("Options/Who.lua",
       "\t\t\t\t\treturn \"|cffff8080\"\n"
       "\t\t\t\t\t\t.. ns.PlatesNote(",
       "\t\t\t\t\treturn \"|cff888888\"\n"
       "\t\t\t\t\t\t.. ns.PlatesNote(",
       "plates-cta: the note under the dot is grey",
       expect="the note under the red dot is not red", script=S)

# Start here never asks.
mutate("Options/Start.lua",
       "\t\t\t\thidden = platesHidden,\n"
       "\t\t\t\tname = function()\n\t\t\t\t\treturn \"|cffff8080\"",
       "\t\t\t\thidden = true,\n"
       "\t\t\t\tname = function()\n\t\t\t\t\treturn \"|cffff8080\"",
       "plates-cta: Start here's note never shown",
       expect="Start here asks for the nameplates under step 1", script=S)

# ...or hides it while Quick setup asks, when a new player first opens the
# page (before tests/scenarios/par.lua it was hidden then, on purpose).
mutate("Options/Start.lua",
       "\t\treturn Quick.Asking() and not Quick.FirstPassersBy()\n",
       "\t\treturn Quick.Asking()\n",
       "plates-cta: Start here hides the call while Quick setup asks",
       expect="hidden while Quick setup asks", script=S)

# Start here's button does nothing.
mutate("Options/Start.lua",
       "\t\t\t\tfunc = function()\n"
       "\t\t\t\t\tif ns.ShowFriendlyPlates() then ns.RefreshOptionsDisplay() end\n"
       "\t\t\t\tend,\n"
       "\t\t\t},\n"
       "\n"
       "\t\t\t-- Step 2.",
       "\t\t\t\tfunc = function() end,\n"
       "\t\t\t},\n"
       "\n"
       "\t\t\t-- Step 2.",
       "plates-cta: Start here's button sets nothing",
       expect="the click made 0 changes", script=S)

# Always Show Nameplates off: the friendly ones are on, and show only in a fight
# (CurseForge: "even after I turn them on, it still doesn't work").
F = "plates-cta: nameplates only in a fight: "

mutate("Speech.lua",
       "\t\tif value ~= nil and not InCombatLockdown() and ns.PlatesOnlyInFights() then return \"fights\" end\n",
       "",
       "plates-cta: nameplates only in a fight read as on",
       expect=F + "Start here says so", script=S)
mutate("Speech.lua",
       "\t\tif value ~= nil and not InCombatLockdown() and ns.PlatesOnlyInFights() then return \"fights\" end\n",
       "\t\tif value ~= nil and ns.PlatesOnlyInFights() then return \"fights\" end\n",
       "plates-cta: nameplates that show in this fight called off",
       expect=F + "Start here says so", script=S)
mutate("Speech.lua",
       "\t\tif ns.PlatesOnlyInFights() then ok = pcall(set, ns.PLATES_ALWAYS_CVAR, \"1\") and ok end\n",
       "",
       "plates-cta: the button leaves nameplates to fights",
       expect=F + "one click turns on both", script=S)
mutate("Speech.lua",
       "\t\tif off == true then ok = pcall(set, (ns.FriendlyPlatesCVar()), \"1\") end\n",
       "\t\tok = pcall(set, (ns.FriendlyPlatesCVar()), \"1\")\n",
       "plates-cta: the button writes a setting that is on",
       expect=F + "Start here says so", script=S)
mutate("Speech.lua",
       "\t\treturn ns.FriendlyPlatesOff() == \"fights\" and L[\"Always show nameplates\"] or L[\"Show friendly nameplates\"]\n",
       "\t\treturn L[\"Show friendly nameplates\"]\n",
       "plates-cta: the button offers what is on already",
       expect=F + "Start here says so", script=S)
mutate("Speech.lua",
       "\t\treturn ns.FriendlyPlatesOff() == \"fights\"\n\t\t\tand L[\"Your nameplates only show in a fight. ",
       "\t\treturn false\n\t\t\tand L[\"Your nameplates only show in a fight. ",
       "plates-cta: the note asks for nameplates that are on",
       expect=F + "Start here says so", script=S)
mutate("Speech.lua",
       "\t\treturn ns.PlatesOnlyInFights()\n\t\t\tand L[\"This turns on",
       "\t\treturn false\n\t\t\tand L[\"This turns on",
       "plates-cta: the tooltip leaves out the enemy nameplates",
       expect=F + "one click turns on both", script=S)
mutate("Commands.lua",
       "\t\t\taddon:Print((plates == \"fights\"\n",
       "\t\t\taddon:Print((false\n",
       "plates-cta: the greeting calls them off",
       expect=F + "every line says so", script=S)
mutate("Options/Launcher.lua",
       "\t\tlocal line = ns.FriendlyPlatesOff() == \"fights\"\n",
       "\t\tlocal line = false\n",
       "plates-cta: the launcher calls them off",
       expect=F + "every line says so", script=S)
mutate("Prompt/Press.lua",
       "\t\t\tlocal plates = ns.FriendlyPlatesOff() == \"fights\"\n",
       "\t\t\tlocal plates = false\n",
       "plates-cta: an empty press calls them off",
       expect=F + "every line says so", script=S)
mutate("Speech.lua",
       "\t\tlocal line = off == \"fights\"\n",
       "\t\tlocal line = false\n",
       "plates-cta: the held line calls them off",
       expect=F + "every line says so", script=S)
mutate("Options/Diagnostics.lua",
       "plates == \"fights\" and L[\"on, but only in a fight\"] or plates and L[\"off\"]",
       "plates and L[\"off\"]",
       "plates-cta: the client facts call them off",
       expect=F + "every line says so", script=S)
mutate("Options/Diagnostics.lua",
       "\t\treturn ns.PlatesButton(), function() B.Run(item) end\n",
       "\t\treturn L[\"Show friendly nameplates\"], function() B.Run(item) end\n",
       "plates-cta: the fix button offers what is on already",
       expect=F + "every line says so", script=S)
mutate("Options/Window/WindowChrome.lua",
       "\tif platesName ~= strip.platesName then\n",
       "\tif false then\n",
       "plates-cta: the strip's button keeps its first name",
       expect=F + "the strip's button changes its name", script=S)
