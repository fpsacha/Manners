# Round 11, area "thank" (tests/scenarios/thank11-fixes.lua): the thank echo
# keeping an outside emote that comes inside a watch, and both the echo watch
# and ns.ThankedOutside reading a name as a whole word.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"

# An echo naming no open thank kept only when no watch is open.
mutate("Favours.lua",
       "\t\t\theard[#heard + 1] = { text = text, at = GetTime() }\n",
       "\t\t\tif #open == 0 then heard[#heard + 1] = { text = text, at = GetTime() } end\n",
       "thank11-fix: an outside thank inside a watch is not kept",
       expect="thank11-fix: an outside thank inside Manners' watch still counts", script=S)

# ThankedOutside matching the name anywhere in the text.
mutate("Favours.lua",
       "\t\t\tif now - one.at < HEARD_SECONDS and Names(one.text, name) then return true end\n",
       "\t\t\tif now - one.at < HEARD_SECONDS and one.text:find(ns.FirstName(name) or name, 1, true) then return true end\n",
       "thank11-fix: an emote at Annabelle read as one at Anna",
       expect="thank11-fix: an emote at a longer name is no thank to the shorter one", script=S)

# The echo watch matching the name anywhere in the text.
mutate("Favours.lua",
       "\t\t\tif Names(text, open[i].name) then mine = open[i] break end\n",
       "\t\t\tif text:find(ns.FirstName(open[i].name) or open[i].name, 1, true) then mine = open[i] break end\n",
       "thank11-fix: Annabelle's echo counted on Anna's thank",
       expect="thank11-fix: an echo for Annabelle is not counted on Anna's thank", script=S)

mutate("Favours.lua",
       "\t\t\t\tif not qualified and not capitalBefore(s) then return true end\n",
       "\t\t\t\tif short then return true end\n",
       "thank11-fix: other surnames and realms count as the giver",
       expect="an explicit namesake does not suppress", script=S)
