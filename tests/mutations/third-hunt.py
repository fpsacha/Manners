# The hunt over the whole "fix everything" pass: each fault it found, put back.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"

mutate("Modules/Combat/BreakFree.lua",
       "\t\tif full == false or age <= UNSURE_SECONDS then\n",
       "\t\tif age <= UNSURE_SECONDS then\n",
       "third-hunt: a long fear loses the button after ten seconds",
       expect="wotfneed: a withheld fear keeps the button while control is plainly gone", script=S)
LATE = "third-pets: a companion back late from a loading screen still gets its cuddle"
mutate("Modules/Pets/Companion.lua",
       "\tif guid and clock.seen and was == nil and not returned then",
       "\tif guid and clock.seen and was == nil then",
       "third-hunt: a companion the game put back is greeted as one called out",
       expect=LATE, script=S)
mutate("Modules/Pets/Companion.lua",
       "\t\t\tif not Out() then After(C.BACK,",
       "\t\t\tif false then After(C.BACK,",
       "third-hunt: a companion back late gets nothing",
       expect=LATE, script=S)
mutate("Requests.lua",
       "\t\t\tif (verb or not phrase.verb) and Mark(words, phrase, at) then\n",
       "\t\t\tif Mark(words, phrase, at) then\n",
       "third-hunt: a German taking the interrupt is heard as asking for Intellect",
       expect="third-chat: a buff asked for with its article (deDE)", script=S)
mutate("Commands.lua",
       "\t\t\telseif not ofServices and field.path[1] == \"services\" then\n",
       "\t\t\telseif false then\n",
       "third-hunt: an older settings string takes the Services choices away",
       expect="third-commands: a string that says nothing of Services leaves what was chosen there", script=S)
mutate("Commands.lua",
       "\t\t\t\t\tif byName[now] and raw == \"1\" and values[now] == nil then\n",
       "\t\t\t\t\tif false then\n",
       "third-hunt: an action's old name in a settings string is dropped",
       expect="third-moments: an action's old name in a settings string switches the action on", script=S)
mutate("Options/Window/WindowPage.lua",
       "for _, key in ipairs({ \"bgColor\", \"accentByReason\", \"accentColor\" }) do\n",
       "for _, key in ipairs({ \"bgColor\", \"accentByReason\", \"accentMode\", \"accentColor\" }) do\n",
       "third-hunt: a mark that no click clears beside Put the colour on",
       expect="third-window: Put the colour on has no mark while its box shows the default", script=S)
mutate("Phrases.lua",
       "\t\tif mended and ENGLISH[mended] then return mended end\n",
       "",
       "third-hunt: a left-out line is said again once its translation is mended",
       expect="third-hunt: a left-out line stays out when its translation is mended, deDE", script=S)
