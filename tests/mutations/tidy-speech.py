# Either cache can keep a name after the relationship changes.
for field, cache in (("tostring(turn),", "macro"), ("tostring(entry.reason),", "phrase")):
    mutate("Prompt/Macro.lua", field + "\n\t\ttostring(nameAllowed),\n", field + "\n",
           "tidy-speech: a former friend is still named by the " + cache,
           expect="names-said: a friendship changes while the same buff is offered",
           script="runscenarios.py")
