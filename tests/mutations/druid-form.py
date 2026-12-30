# Leave my form to buff (tests/scenarios/druid-form.lua).
M = "Prompt/Macro.lua"
S = "runscenarios.py"
FIRST = "druid-form: a press leaves the form first, only when it must"

mutate(M, "\tif LeavesForm(entry) then table.insert(lines, 1, \"/cancelform\") end\n", "",
       "druid-form: the press never leaves the form", expect=FIRST, script=S)
mutate(M, "\tif Prompt.armedForFight == true or not (entry and entry.buff)", "\tif not (entry and entry.buff)",
       "druid-form: a bear is dropped out of the form in a fight",
       expect="the macro armed for a fight leaves the form", script=S)
mutate(M, "ns.plain(_G.IsFlying()) == true then return false end", "false then return false end",
       "druid-form: the form is left in the air", expect="in the air the press leaves the form", script=S)
mutate(M, " and ns.plain(noMana) ~= true\n", "\n",
       "druid-form: the form is left with no mana", expect="out of mana the press leaves the form", script=S)
mutate(M, "\t\ttostring(LeavesForm(entry)),\n", "",
       "druid-form: a change of form does not write the macro again", expect=FIRST, script=S)
mutate("Core.lua", "\t\t\tleaveForm = false,\n", "\t\t\tleaveForm = true,\n",
       "druid-form: on from the start", expect="the switch is not off on a new profile", script=S)
mutate("Prompt/Press.lua", " and not ns.LeavesForm(entry) then return true end", " then return true end",
       "druid-form: the line is held with the form left", expect="holds its line", script=S)
mutate("Clicks.lua", "\t\tif command == \"cancelform\" and arg == \"\" and rest[i + 1] ~= nil then\n", "\t\tif false then\n",
       "druid-form: the bar macro is no longer Manners' own", expect="out of the form the bar macro reads", script=S)
