# Mutations for When I hold back and the rules it gave Words and emotes: tests/scenarios/menupass-quiet.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one rule back and
# names the scenario that objects.

S = "runscenarios.py"

mutate("Options/Window/Layout.lua",
       "\t\t\tlocal thanks = p and (p.thankEmote or p.thankWhisper)\n",
       "\t\t\tlocal thanks = p\n",
       "menupass-quiet: with both thanks off the pause names Ask me and not what to tick",
       expect="menupass-quiet: greyed thank switches", script=S)

# The same words under each of the five rows that grey together.
mutate("Options/Window/Layout.lua",
       "\t\t[\"click.thankDelay\"] = function()\n",
       "\t\t[\"click.battleThank\"] = function() return L[\"Turn on %s or %s first\"]:format(NameOf(\"click.thankEmote\"), NameOf(\"click.thankWhisper\")) end,\n"
       "\t\t[\"click.thankDelay\"] = function()\n",
       "menupass-quiet: the note repeated under a second greyed row",
       expect="menupass-quiet: greyed thank switches", script=S)

mutate("Options/Window/Layout.lua",
       "\t\t\t\t\t\"click.thankDelay\",\n",
       "\t\t\t\t\t{ \"click.thankDelay\", indent = true },\n",
       "menupass-quiet: the pause sits under one thank switch",
       expect="menupass-quiet: with only the whisper on", script=S)

mutate("Options/Advanced.lua",
       "\t\t\tif path == \"speech.firstNameOnly\" then return false end\n",
       "\t\t\tif path:find(\"^speech%.\") then return false end\n",
       "menupass-quiet: Quiet times' reset puts back a rogue's speech",
       expect="menupass-quiet: each page's reset", script=S)
