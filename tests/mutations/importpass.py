# Settings kept for an active request, and the cached line shown on the prompt.
C = "Commands.lua"
A = "Ask.lua"
S = "runscenarios.py"
VOICE = "ask-emote: a paste cannot change an active request between plain and In character"

mutate(C, "local asking = ns.AskWanted()", "local asking = ns.AskLive()",
       "importpass: a paste makes Ask now public",
       expect="ask-emote: Ask now keeps its own wording through a paste even with regular asking off", script=S)
mutate(C, "or keepVoice\n", "or false\n",
       "importpass: active requests inherit the imported speaking set", expect=VOICE, script=S)
mutate(C, "if not own and asking and not speaking and ns.InCharacter then",
       "if not own and not speaking and ns.InCharacter then",
       "importpass: inactive requests prevent importing the speaking set", expect=VOICE, script=S)
mutate(A, "tostring(inCharacter), tostring(db.speech", "tostring(db.speech.presetChoice), tostring(db.speech",
       "importpass: an edited set leaves an old request in the tooltip",
       expect="ask-emote: editing the examples changes a cached request without changing the dropdown", script=S)
mutate("Core.lua", "\t\tns.Ask.nowUntil = nil\n", "",
       "importpass: a profile switch keeps the manual request open",
       expect="ask-emote: a different profile never inherits the previous Ask now", script=S)
mutate("Core.lua", "\t\tns.Ask.ForgetNear()\n", "",
       "importpass: another profile inherits the previous arrival time",
       expect="ask-emote: a different profile never inherits the previous Ask now", script=S)

CLOCK = "core2: the snooze end stays put between realm clock ticks"
mutate(C, "snoozeRealmEnd = snoozeRealmEnd or (h", "snoozeRealmEnd = (h",
       "importpass: a realm clock tick shifts the end of a snooze", expect=CLOCK, script=S)
mutate(C, "\tsnoozeRealmEnd = nil\n", "",
       "importpass: the next snooze shows the previous end time", expect=CLOCK, script=S)
