# Round 10, area "thankpet" (tests/scenarios/thankpet10-fixes.lua): the thank
# echo counting each thank's own echoes, and both echo watches reading only
# the player's own emotes and the right one.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
F = "thankpet10-fixes.lua"

# Every echo counted to the newest watch.
mutate("Favours.lua",
       "\t\t\tif Names(text, open[i].name) then mine = open[i] break end\n",
       "",
       "thankpet10-fix: an echo counted to the newest thank, not the one it names",
       expect="thankpet10-fix: two thanks close together each count their own echo", script=S)

# A name that only begins with yours taken for you (thank echo).
mutate("Favours.lua",
       "\t\tif type(me) ~= \"string\" or not mine then return end\n",
       "\t\tif type(me) ~= \"string\" then return end\n",
       "thankpet10-fix: a stranger whose name begins with yours counted by the thank echo",
       expect="thankpet10-fix: a stranger whose name begins with yours is no echo of your thank", script=S)

# The same for the companion's echo.
mutate("Modules/Pets/Companion.lua",
       "\tif type(me) ~= \"string\" or not (sender == me or sender == ns.UnitFullName(\"player\") or sender:sub(1, #me + 1) == me .. \"-\") then return end\n",
       "\tif type(me) ~= \"string\" or sender:find(me, 1, true) ~= 1 then return end\n",
       "thankpet10-fix: a stranger whose name begins with yours read as the companion echo",
       expect="thankpet10-fix: a stranger whose name begins with yours is no echo of the companion emote", script=S)

# An emote of yours at somebody else taken as the companion's.
mutate("Modules/Pets/Companion.lua",
       "\tif not text:find(aim.name, 1, true) and (text:match(\"^You%s+(.*)\") or \"\"):find(\"%u\") then return end\n",
       "",
       "thankpet10-fix: your own emote at somebody else read as the companion echo",
       expect="thankpet10-fix: your own thank to somebody else is no echo of the companion emote", script=S)
