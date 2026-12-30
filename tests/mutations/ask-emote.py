# Asking a class rather than a person, and asking by emote (Ask.lua):
# tests/scenarios/ask-emote.lua.

S = "runscenarios.py"
ANY = "ask-emote: the line to any of a class names the class and nobody"
CLASS = "ask-emote: {class} in my own words is their class"
QUOTED = "ask-emote: an emote quotes the addon's lines"
ROOM = "ask-emote: the quotes count against the macro's room"
PRESS = "ask-emote: the press runs the emote"

mutate("Ask.lua",
       "\tlocal rp = key ~= \"any\" and ns.InCharacter\n",
       "\tlocal rp = ns.InCharacter\n",
       "ask-emote: In character talks over the line to a class",
       expect=ANY, script=S)

mutate("Ask.lua",
       "Ask.CHOICE_ORDER = { \"moment\", \"may\", \"mind\", \"any\", \"own\" }\n",
       "Ask.CHOICE_ORDER = { \"moment\", \"may\", \"mind\", \"own\" }\n",
       "ask-emote: the line to a class not offered",
       expect=ANY, script=S)

mutate("Ask.lua",
       "\t\ttext = ns.Swap(text, \"{class}\", ns.ClassName(entry.class))\n",
       "",
       "ask-emote: {class} said as written",
       expect=CLASS, script=S)

mutate("Ask.lua",
       "\t\ttext = ns.Swap(text, \"{class}\", ns.ClassName(entry.class))\n",
       "\t\ttext = ns.Swap(text, \"{class}\", \"Priest\")\n",
       "ask-emote: the class not named as the client names it",
       expect=CLASS, script=S)

mutate("Speech.lua",
       "\t\t{ \"[%{%[%(<] *[cC][lL][aA][sS][sS] *[%}%]%)>]\", \"{class}\" },\n",
       "",
       "ask-emote: a loose class token said as written",
       expect=CLASS, script=S)

mutate("Ask.lua",
       "Ask.CHANNELS = { WHISPER = true, SAY = true, EMOTE = true }\n",
       "Ask.CHANNELS = { WHISPER = true, SAY = true }\n",
       "ask-emote: the repair takes the emote for damage",
       expect=QUOTED, script=S)

mutate("Ask.lua",
       "\t\tif text and quote and not asTyped then text = quote:format(text) end\n",
       "",
       "ask-emote: the addon's own lines not quoted",
       expect=QUOTED, script=S)

mutate("Ask.lua",
       "\t\tif text and quote and not asTyped then text = quote:format(text) end\n",
       "\t\tif text and quote then text = quote:format(text) end\n",
       "ask-emote: my own words quoted",
       expect=QUOTED, script=S)

mutate("Core.lua",
       "\t\task = {\n\t\t\tchannel = \"WHISPER\",\n",
       "\t\task = {\n\t\t\tchannel = \"EMOTE\",\n",
       "ask-emote: asks by emote out of the box",
       expect=QUOTED, script=S)

# The quotes put on after the line was measured.
mutate("Ask.lua",
       "\tlocal text = Fill(template)\n"
       "\tif text and #text <= room then return text, nil, template end\n",
       "\tlocal text = Fill(template, true)\n"
       "\tif text and #text <= room then return quote and quote:format(text) or text, nil, template end\n",
       "ask-emote: the quotes not counted",
       expect=ROOM, script=S)

mutate("Ask.lua",
       "\telseif db.ask.channel == \"EMOTE\" then\n"
       "\t\tout[#out + 1] = L[\"Emote: |cffffffff%s|r\"]:format(line)\n",
       "",
       "ask-emote: the tooltip says it whispers",
       expect=PRESS, script=S)

mutate("Options/Who.lua",
       "\t\tsorting = { \"WHISPER\", \"SAY\", \"EMOTE\" },\n",
       "\t\tsorting = { \"WHISPER\", \"SAY\" },\n",
       "ask-emote: the emote not offered",
       expect=PRESS, script=S)

WHOLE = "ask-emote: an ask of the whole class is not made again of the next one of it"
mutate("Ask.lua", 'not template:find("{name}", 1, true)', 'not line:find(ns.SaidName(entry.short or entry.name), 1, true)',
       "ask-emote: a name inside another word makes the request personal",
       expect=WHOLE + ": a name inside a word", script=S)
mutate("Ask.lua", "S.askPublic, S.askWritten = public, source",
       "if applied ~= S.appliedKey then S.askPublic, S.askWritten = public, source end",
       "ask-emote: the same macro keeps the old audience", expect=WHOLE + ": identical macro", script=S)
mutate("Ask.lua",
       "\t\taskedAll[entry.class .. \"\\0\" .. wanted.key] = now\n",
       "",
       "ask-emote: an ask of the whole class counts for one of them",
       expect=WHOLE, script=S)
mutate("Ask.lua",
       'local public = channel ~= "WHISPER" and not template:find("{name}", 1, true)',
       'local public = channel ~= "WHISPER"',
       "ask-emote: an ask that names her counts for the whole class",
       expect=WHOLE + ": a line with her name", script=S)
mutate("Ask.lua",
       'local public = channel ~= "WHISPER" and not template:find',
       'local public = not template:find',
       "ask-emote: a whisper counts for the whole class",
       expect=WHOLE + ": a whisper", script=S)
mutate("Ask.lua",
       "\tlocal all = not bypass and askedAll",
       "\tlocal all = askedAll",
       "ask-emote: your target waits for an ask of the whole class",
       expect="ask-emote: somebody you target is asked at once after an ask of their whole class", script=S)
mutate("Ask.lua",
       "ns.TimeText(Ask.Rest(db) - (now - Ask.lastAt))",
       "ns.TimeText(Ask.REST_SECONDS)",
       "ask-emote: the debug line names a wait the player did not set",
       expect="ask-emote: /manners debug names the wait you set, not two minutes", script=S)
