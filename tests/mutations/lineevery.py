# Mutations for How often I say a line (speech.lineEvery; Speech.lua, ns.LineTurn; Prompt/
# Macro.lua, Arm; Prompt/Press.lua, OnPostClick; Clicks.lua, Snapshot): a line
# with every buff, or with one buff in two, three or five. Each undoes one rule
# and is caught by the scenario in tests/scenarios/lineevery.lua it names.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"

mutate("Core.lua",
       "\t\t\tlineEvery = 1,\n",
       "\t\t\tlineEvery = 2,\n",
       "lineevery: a new profile says a line one buff in two",
       expect="a new profile has", script=S)

mutate("Speech.lua",
       "\tfunction ns.LineTurn() return wanted % ns.LineEvery() == 0 end\n",
       "\tfunction ns.LineTurn() return true end\n",
       "lineevery: every press is a turn",
       expect="said the line", script=S)

mutate("Prompt/Press.lua",
       "\tif (S.phraseArmed or S.phraseHeld) and not ns.tryMacro then ns.NoteLineTurn() end\n",
       "",
       "lineevery: a press never moves the count",
       expect="said the line", script=S)

mutate("Prompt/Press.lua",
       "\tif (S.phraseArmed or S.phraseHeld) and not ns.tryMacro then ns.NoteLineTurn() end\n",
       "\tif not ns.tryMacro then ns.NoteLineTurn() end\n",
       "lineevery: every press moves the count",
       expect="moved the count", script=S)

mutate("Prompt/Press.lua",
       "\tif (S.phraseArmed or S.phraseHeld) and not ns.tryMacro then ns.NoteLineTurn() end\n",
       "\tif S.phraseArmed and not ns.tryMacro then ns.NoteLineTurn() end\n",
       "lineevery: a held press does not move the count",
       expect="left the line out", script=S)

mutate("Prompt/Macro.lua",
       "\tlocal phrase = speak and turn and S.phraseText or nil\n",
       "\tlocal phrase = speak and S.phraseText or nil\n",
       "lineevery: the arming says a line on a held turn",
       expect="said the line", script=S)

mutate("Prompt/Macro.lua",
       "\t\ttostring(turn),\n",
       "",
       "lineevery: the turn is not in the macro's key",
       expect="lineevery: the tooltip quotes no line on a held press", script=S)

mutate("Clicks.lua",
       "\t\t\tB.phraseHeld = S.barHeld == true or nil\n",
       "\t\t\tB.phraseHeld = nil\n",
       "lineevery: a bar press does not move the count",
       expect="a bar press did not move the count", script=S)

mutate("Core.lua",
       "\t\tif every ~= 1 and every ~= 2 and every ~= 3 and every ~= 5 then\n",
       "\t\tif false then\n",
       "lineevery: an unknown value is left",
       expect="an unknown value was left", script=S)

mutate("Options/Window/Layout.lua",
       "\t\t\t\t\t{ \"click.lineEvery\", indent = true },\n",
       "",
       "lineevery: the choice is not placed on What I say",
       expect="click.lineEvery is not placed", script=S)

mutate("Options/Advanced.lua",
       "\"speech.mixedShare\", \"speech.lineEvery\",\n",
       "\"speech.mixedShare\",\n",
       "lineevery: the choice is not in the reset list",
       expect="speech.lineEvery", script=S)

mutate("Clicks.lua",
       "\t\t\t\tSnapshot(want)\n",
       "",
       "player reports: the silent bar copy never advances the count",
       expect="no line after a change of range", script=S)

mutate("Core.lua",
       "P.state.phraseArmed ~= true and P.state.phraseHeld ~= true",
       "P.state.phraseArmed ~= true",
       "player reports: targeting loses a silent turn",
       expect="no line after a change of target", script=S)
