# Mutations for Say names of (speech.nameWho; Speech.lua, ns.SaysNameOf and
# ns.WithoutName; Phrases.lua, RP.Pick; Core.lua's default and repair;
# Options/Say.lua; Commands.lua). Caught by tests/scenarios/names-said.lua.

S = "runscenarios.py"
HOW = "names-said: how a line goes without its name"
WHOSE = "names-said: Nobody, Everyone, and friends and guildmates"
NEEDS = "names-said: a line that needs the name is not said, and the others still are"
ELSE = "names-said: In character, the lines mixed in and the whispered thank-you leave a stranger's name out"
CHOICE = "names-said: the choice is on Words and emotes, Everyone by default, repaired and told"

mutate("Speech.lua", "\t\tif rest ~= \"\" and not OneOfStart(rest, CLOSES) then return nil end\n", "",
       "names-said: a name in the middle of a clause cut out", expect=HOW, script=S)
mutate("Speech.lua", "\t\t\treturn (said:gsub(\"^[a-z]\", string.upper))\n", "\t\t\treturn said\n",
       "names-said: a line opened on the name starts small", expect=HOW, script=S)
mutate("Speech.lua", "\t\tif after:sub(1, #HONORIFIC) == HONORIFIC then after = after:sub(#HONORIFIC + 1) end\n", "",
       "names-said: the Korean honorific left alone", expect=HOW, script=S)
mutate("Speech.lua", "\t\tif whose == \"none\" then return false end\n", "",
       "names-said: Nobody still names", expect=WHOSE, script=S)
mutate("Speech.lua", "\t\treturn ns.Closeness(who.unit, who.name, GetTime()) ~= nil\n", "\t\treturn false\n",
       "names-said: a friend is a stranger", expect=WHOSE, script=S)
mutate("Speech.lua", "\t\t\tlocal phrase = named and raw or ns.WithoutName(raw)\n", "\t\t\tlocal phrase = named and raw or ns.WithoutName(raw) or raw\n",
       "names-said: a line that needs the name said with it", expect=NEEDS, script=S)
mutate("Speech.lua", "\t\t\tif clean and not named then clean = ns.WithoutName(clean) end\n", "",
       "names-said: a line mixed in names a stranger", expect=ELSE, script=S)
mutate("Speech.lua", "\t\t\tif not named then row = ns.WithoutName(row) or \"\" end\n", "",
       "names-said: your own thank-you names a stranger", expect=ELSE, script=S)
mutate("Speech.lua", "ns.SaysNameOf({ name = seen.name, unit = unit })\n", "ns.SaysNameOf({ name = seen.name })\n",
       "names-said: your own thank-you never names a friend", expect="names-said: a friend is named in your own whispered thank-you", script=S)
mutate("Phrases.lua", "\t\tlocal named = ns.SaysNameOf(entry)\n", "\t\tlocal named = true\n",
       "names-said: In character names a stranger", expect=ELSE, script=S)
mutate("Core.lua", "\t\t\tnameWho = \"all\",\n", "\t\t\tnameWho = \"none\",\n",
       "names-said: Nobody by default", expect=CHOICE, script=S)
mutate("Core.lua", "\toneOf(profile.speech, \"nameWho\", { all = true, known = true, none = true }, \"all\")\n", "",
       "names-said: a damaged choice kept", expect=CHOICE, script=S)
mutate("Commands.lua", "\t\tif db.speech.nameWho ~= \"all\" then\n", "\t\tif false then\n",
       "names-said: debug silent", expect=CHOICE, script=S)
