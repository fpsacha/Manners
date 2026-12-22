# Mutations for When I hold back and the rules it gave Words and emotes: tests/scenarios/menupass-quiet.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one rule back and
# names the scenario that objects.

S = "runscenarios.py"

SHARED = "menupass-quiet: what the two thanks share is not drawn with both off"
# One of the five rows left behind, greyed, with both thanks off.
mutate("Options/Window/Layout.lua",
       "\t\t\t\t\t{ \"click.battleThank\", indent = true, needs = THANKS },\n",
       "\t\t\t\t\t{ \"click.battleThank\", indent = true },\n",
       "menupass-quiet: a row of the thanks stays greyed with both off",
       expect=SHARED, script=S)

mutate("Options/Window/WindowPage.lua",
       "\t\tif first then return first end\n",
       "",
       "menupass-quiet: what two switches share is drawn greyed with both off",
       expect=SHARED, script=S)

mutate("Options/Window/Layout.lua",
       "\t\t\t\t\t{ \"click.thankDelay\", needs = THANKS },\n",
       "\t\t\t\t\t{ \"click.thankDelay\", indent = true },\n",
       "menupass-quiet: the pause sits under one thank switch",
       expect="menupass-quiet: with only the whisper on", script=S)

mutate("Options/Advanced.lua",
       "\t\t\tif path == \"speech.firstNameOnly\" then return false end\n",
       "\t\t\tif path:find(\"^speech%.\") then return false end\n",
       "menupass-quiet: Quiet times' reset puts back a rogue's speech",
       expect="menupass-quiet: each page's reset", script=S)
