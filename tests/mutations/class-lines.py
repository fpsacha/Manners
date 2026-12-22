# {class} in the lines the player writes (Speech.lua, WithClass):
# tests/scenarios/class-lines.lua.

S = "runscenarios.py"
SAID = "class-lines: a line said with a buff names their class"
UNKNOWN = "class-lines: a line that needs a class not known is left unsaid"
MIXED = "class-lines: a line mixed in with In character names their class"
THANKS = "class-lines: my own thank-you names their class"
TRIED = "class-lines: Try a few lines shows a line with a class in it"

mutate("Speech.lua",
       "\t\t\tlocal clean = WithClass(SanitizePhrase(line), entry)\n",
       "\t\t\tlocal clean = SanitizePhrase(line)\n",
       "class-lines: {class} said as written with a buff",
       expect=SAID, script=S)

mutate("Speech.lua",
       "\t\treturn class and ns.Swap(text, \"{class}\", class) or nil\n",
       "\t\treturn ns.Swap(text, \"{class}\", class or \"\")\n",
       "class-lines: a gap said where the class is not known",
       expect=UNKNOWN, script=S)

mutate("Speech.lua",
       "\t\t\tlocal clean = WithClass(SanitizePhrase(raw), entry)\n",
       "\t\t\tlocal clean = SanitizePhrase(raw)\n",
       "class-lines: {class} said as written in a line mixed in",
       expect=MIXED, script=S)

mutate("Speech.lua",
       "\t\t\trow = WithClass(row:gsub(\"|\", \"\"):match(\"^[ \\t]*(.-)[ \\t]*$\"), seen) or \"\"\n",
       "\t\t\trow = row:gsub(\"|\", \"\"):match(\"^[ \\t]*(.-)[ \\t]*$\")\n",
       "class-lines: {class} said as written in a thank-you",
       expect=THANKS, script=S)

mutate("Options/Say.lua",
       "\t\t\t\t\t\tsampleClass = ns.caps and ns.caps.class,\n",
       "",
       "class-lines: Try a few lines leaves a line with a class out",
       expect=TRIED, script=S)

mutate("Phrases.lua",
       "\t\t\t\tsampleClass = ns.caps and ns.caps.class,\n",
       "",
       "class-lines: In character's samples leave a line with a class out",
       expect=TRIED, script=S)

mutate("Speech.lua",
       "\t\tlocal class = ns.ClassName(who.class or who.sampleClass)\n",
       "\t\tlocal class = who.class or who.sampleClass\n",
       "class-lines: the class said as the token, not the client's word",
       expect=SAID, script=S)
