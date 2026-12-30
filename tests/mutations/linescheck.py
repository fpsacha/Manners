mutate("Speech.lua", "not returning and not match and RETURN_FIRST[raw]",
       "not returning and RETURN_FIRST[raw]",
       "linescheck: the matching line loses priority",
       expect="linescheck: the tagged Cheers keeps its half of the picks", script="runscenarios.py")
mutate("Speech.lua", "quote and not match and SHIPPED[raw]", "quote and SHIPPED[raw]",
       "linescheck: the matching emote gains quotes",
       expect="linescheck: the tagged emote fits its exact budget", script="runscenarios.py")
