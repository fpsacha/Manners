# The third pass over the spoken lines (December 2026): each fix undone has to turn the
# scenario that names it red. Most sit in tests/scenarios/third-phrases.lua; how often two
# people have met, and two of a class, in rp.lua.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
T = "third-phrases: "

# ------------------------------------------------ a thank-you that gives nothing
WHISPERED = T + "a whispered thank-you never says something is given back"
mutate("Speech.lua",
       "reason = \"owed\", unit = unit, nothingBack = true,\n",
       "reason = \"owed\", unit = unit,\n",
       "third-phrases: the whispered thanks claim a buff went back",
       expect=WHISPERED, script=S)
mutate("Phrases.lua",
       "\t\tlocal back = nothingBack and RP.BACK or NONE\n",
       "\t\tlocal back = NONE\n",
       "third-phrases: the marks of a return never read",
       expect=WHISPERED, script=S)
mutate("Phrases.lua",
       "\t\t\tif nothingBack and not THANKS[tag] then return end\n",
       "",
       "third-phrases: a whispered thank-you draws from the pools of gifts",
       expect=WHISPERED, script=S)
mutate("Phrases.lua",
       "\t\tlocal nothingBack = entry.nothingBack == true\n",
       "\t\tlocal nothingBack = kind == \"thanks\"\n",
       "third-phrases: a press that returns a buff never says so",
       expect=T + "a press that returns a buff may say so", script=S)

# ------------------------------------------------ one visit is one meeting
MET = "rp: meeting the same person again"
mutate("Phrases.lua",
       " and not SameVisit(name) then n = n + 1 end\n",
       " then n = n + 1 end\n",
       "third-phrases: a second buff in a row reads as a meeting again",
       expect=MET, script=S)
mutate("Phrases.lua",
       "\t\t\tif SameVisit(name) and (kind ~= \"thanks\" or lastSettle[name]) then return nil end\n",
       "",
       "third-phrases: the second buff of a later visit says Back already",
       expect=MET, script=S)
mutate("Phrases.lua",
       " and (kind ~= \"thanks\" or lastSettle[name]) then return nil end\n",
       " and kind ~= \"thanks\" then return nil end\n",
       "third-phrases: a second return in one visit says Back already",
       expect=MET, script=S)
mutate("Phrases.lua",
       " and (kind ~= \"thanks\" or lastSettle[name]) then return nil end\n",
       " then return nil end\n",
       "third-phrases: a favour that begins a visit is no meeting again",
       expect=MET, script=S)
mutate("Phrases.lua",
       "\t\t\tif not SameVisit(name) then lastSettle[name] = nil end\n",
       "",
       "third-phrases: what was given last visit silences this one's return",
       expect=MET, script=S)
mutate("Phrases.lua",
       "\t\t\tif not waiting[name] and not SameVisit(name) then Count(name, 1) end\n",
       "\t\t\tif not waiting[name] then Count(name, 1) end\n",
       "third-phrases: a buff back at once counts as another meeting",
       expect=MET, script=S)
mutate("Phrases.lua",
       "\t\t\tlocal counted = (gift or not waiting[a]) and not SameVisit(a)\n",
       "\t\t\tlocal counted = gift or not waiting[a]\n",
       "third-phrases: every gift of one visit counted",
       expect=MET, script=S)
mutate("Phrases.lua",
       "\t\t\tif not undo.gift then waiting[a] = true elseif undo.counted then Count(a, -1) end\n",
       "\t\t\tif not undo.gift then waiting[a] = true else Count(a, -1) end\n",
       "third-phrases: a refusal takes back a gift that was never counted",
       expect=MET, script=S)
mutate("Phrases.lua",
       "\t\t\tseen[a] = undo.before\n",
       "",
       "third-phrases: a refused gift leaves its visit behind",
       expect=T + "a gift refused and given again at once is one meeting", script=S)

# ------------------------------------------------ lines true of some moments
mutate("Phrases.lua",
       "\t\t\tAbout(\"skyfury\", L[\"The sky has a little fury to spare, {name}. Take some.\"]),\n",
       "\t\t\tL[\"The sky has a little fury to spare, {name}. Take some.\"],\n",
       "third-phrases: a storm over a shield of earth",
       expect=T + "a shaman speaks of storms over Skyfury alone", script=S)
mutate("Phrases.lua",
       "\t\tlocal mana = class and not ns.MANA_CLASSES[class] and RP.MANA or NONE\n",
       "\t\tlocal mana = NONE\n",
       "third-phrases: a warrior thanks for his mana",
       expect=T + "somebody without mana never thanks for it", script=S)
mutate("Phrases.lua",
       "\t\tMana(L[\"Thank you, {name}. My next spell gets three extra syllables, just to show off.\"]),\n",
       "\t\tL[\"Thank you, {name}. My next spell gets three extra syllables, just to show off.\"],\n",
       "third-phrases: a warrior's next spell",
       expect=T + "somebody without mana never thanks for it", script=S)
mutate("Phrases.lua",
       "\t\tlocal mana = class and not ns.MANA_CLASSES[class] and RP.MANA or NONE\n",
       "\t\tlocal mana = RP.MANA\n",
       "third-phrases: nobody thanks for mana any more",
       expect=T + "somebody without mana never thanks for it", script=S)
mutate("Phrases.lua",
       "\t\tlocal swing = ns.CASTER_CLASSES[helped == \"sameclass\" and class or helped] and RP.SWING or NONE\n",
       "\t\tlocal swing = NONE\n",
       "third-phrases: a priest told to swing",
       expect=T + "nobody who casts is told to swing", script=S)
mutate("Phrases.lua",
       "\t\tlocal swing = ns.CASTER_CLASSES[helped == \"sameclass\" and class or helped] and RP.SWING or NONE\n",
       "\t\tlocal swing = RP.SWING\n",
       "third-phrases: nobody told to swing any more",
       expect=T + "nobody who casts is told to swing", script=S)
mutate("Phrases.lua",
       "\t\tlocal never = RP.NOT_SAID_BY[people] or NONE\n",
       "\t\tlocal never = NONE\n",
       "third-phrases: an Earthen speaks of his mother",
       expect=T + "an allied race leaves out its parent people's life story", script=S)
mutate("Phrases.lua",
       "\t\tif helped == \"sameclass\" then them = Both(RP.SAME[class], them) end\n",
       "\t\tif helped == \"sameclass\" then them = RP.SAME[class] or them end\n",
       "third-phrases: the lines for any two of a trade never heard",
       expect="rp: lines for the class being helped", script=S)

# ------------------------------------------------ lines left out
LEFT = T + "a line left out stays out under its mended words"
mutate("Core.lua",
       "\t\t\t\t\tif ns.InCharacter then text = ns.InCharacter.Now(text) end\n",
       "",
       "third-phrases: a line left out comes back with its words mended",
       expect=LEFT, script=S)
mutate("Phrases.lua",
       "\t\tlocal now = RP.RESPELLED[text] or text:gsub(\"^The \", \"Da \"):gsub(\" ([Tt])he \", function(t)\n",
       "\t\tlocal now = RP.RESPELLED[text] or text:gsub(\" ([Tt])he \", function(t)\n",
       "third-phrases: a troll's line left out comes back",
       expect=LEFT, script=S)
mutate("Phrases.lua",
       "\t\treturn ENGLISH[now] == now and now or text\n",
       "\t\treturn now\n",
       "third-phrases: a row of the player's own respelled",
       expect=LEFT, script=S)

# ------------------------------------------------ the fixed sets
POLITE = T + "Polite thanks nobody who gave nothing"
mutate("Speech.lua",
       "RETURN_FIRST[raw] and thanks or fits\n",
       "RETURN_FIRST[raw] and fits or fits\n",
       "third-phrases: Cheers said to somebody who gave nothing",
       expect=POLITE, script=S)
mutate("Speech.lua",
       "\t\tif #fits == 0 then fits = thanks end\n",
       "",
       "third-phrases: a box of one thank-you falls silent",
       expect=POLITE, script=S)
mutate("Speech.lua",
       "\t\tif #fits == 0 then fits = thanks end\n",
       "\t\tif #pool == 1 then fits = thanks end\n",
       "third-phrases: a thank-you beside a line too long falls silent",
       expect=POLITE, script=S)
OLD = T + "a box of the old Polite or Azeroth lines takes the new ones"
mutate("Speech.lua",
       "\t\tfor _, former in ipairs(FORMER[key] or {}) do\n\t\t\tif Holds(",
       "\t\tfor _, former in ipairs({ FORMER[key] and FORMER[key][1] }) do\n\t\t\tif Holds(",
       "third-phrases: only a set's first former lines known",
       expect=OLD, script=S)
mutate("Speech.lua",
       "\t\t\t\t\t\"Least I could do, {name}.\",\n",
       "\t\t\t\t\t\"Least I could do, {name}!\",\n",
       "third-phrases: the English copy of the old Polite drifts",
       expect=OLD, script=S)
mutate("Speech.lua",
       "\t\t\t\t\t\"Careful by the shore, {name}. Where there's one murloc, there are nine.\",\n",
       "\t\t\t\t\t\"Careful by the shore, {name}. Where there's one murloc there are nine.\",\n",
       "third-phrases: the English copy of the old Azeroth drifts",
       expect=OLD, script=S)
mutate("Speech.lua",
       "\t\t\tL[\"Least I could do, {name}.\"],\n\t\t\tL[\"Cheers, {name}!\"],\n"
       "\t\t\tL[\"One good buff deserves another, {name}.\"],\n",
       "\t\t\tL[\"Cheers, {name}!\"],\n\t\t\tL[\"One good buff deserves another, {name}.\"],\n"
       "\t\t\tL[\"Least I could do, {name}.\"],\n",
       "third-phrases: the new Polite lines come back at every login",
       expect=T + "the new lines of a set taken out of the box stay out", script=S)
mutate("Speech.lua",
       "(Holds(now, set.lines) or HoldsFormer(now, key)) then return key end\n",
       "Holds(now, set.lines) then return key end\n",
       "third-phrases: a former set in another language stays as it is",
       expect=OLD, script=S)
mutate("Phrases.lua",
       "\t\t[\"Ley lines run under all of Azeroth, {name}. Today a little runs your way.\"] = { \"Le linee arcane",
       "\t\t[\"Ley lines run under all of Azeroth, {name}. Today a little runs your way.\"] = { \"Le lunghe linee arcane",
       "third-phrases: the earlier Italian Azeroth line mistyped",
       expect=T + "a set's lines as an earlier release translated them are known", script=S)

# ------------------------------------------------ the player's own words
mutate("Speech.lua",
       "\t\ttext = text and ns.ReadTokens(text)\n",
       "",
       "third-phrases: [name] said as typed",
       expect=T + "a token written loosely is read in every line of your own", script=S)

# ------------------------------------------------ asking
ANY = T + "a whisper never asks one person whether any of the class is here"
mutate("Ask.lua",
       "\tif key == \"any\" and (db.ask.channel == \"WHISPER\" or not Ask.CHANNELS[db.ask.channel]) then\n",
       "\tif false then\n",
       "third-phrases: the line for a crowd whispered to one",
       expect=ANY, script=S)
mutate("Ask.lua",
       "\tif key == \"any\" and (db.ask.channel == \"WHISPER\" or not Ask.CHANNELS[db.ask.channel]) then\n",
       "\tif key == \"any\" then\n",
       "third-phrases: the line for a crowd never said",
       expect=ANY, script=S)
mutate("Options/Say.lua",
       "\t\t\t\tdisabled = function() return speechOff() and not P().thankWhisper and not ns.AskLive() end,\n",
       "\t\t\t\tdisabled = function() return speechOff() and not P().thankWhisper end,\n",
       "third-phrases: First name only greyed for somebody who only asks",
       expect=T + "First name only is live for somebody who only asks", script=S)

# ------------------------------------------------ a thank-you to somebody unseen
HUG = T + "a thank-you to nobody in particular never asks for a hug"
mutate("Favours.lua",
       "pcall(EmoteCall(), ns.ThankEmoteToken(prompt, true))\n",
       "pcall(EmoteCall(), ns.ThankEmoteToken(prompt))\n",
       "third-phrases: a hug for nobody",
       expect=HUG, script=S)
mutate("Favours.lua",
       "\t\tif aimed and aimed[first] then first = \"THANK\" end\n",
       "",
       "third-phrases: the one emote picked goes to nobody whatever it says",
       expect=HUG, script=S)
mutate("Favours.lua",
       " and token ~= first and not (aimed and aimed[token]) then pool",
       " and token ~= first then pool",
       "third-phrases: a ticked hug for nobody",
       expect=HUG, script=S)
mutate("ThankPress.lua",
       "\t\tif aimed and aimed[first] then first = \"THANK\" end\n",
       "",
       "third-phrases: the prompt promises a hug it will not give",
       expect=HUG, script=S)
mutate("ThankPress.lua",
       " and ns.THANK_EMOTE_SET[token] and not (aimed and aimed[token]) then\n",
       " and ns.THANK_EMOTE_SET[token] then\n",
       "third-phrases: the prompt counts a ticked hug it will not give",
       expect=HUG, script=S)

# ------------------------------------------------ the words
mutate("Phrases.lua",
       "\t\tL[\"No reason, {name}. It just felt like a day for {buff}.\"],\n",
       "\t\tL[\"No reason, {name}. It just felt like a {buff} sort of day.\"],\n",
       "third-phrases: a Arcane Intellect sort of day",
       expect="rp: the lines are short and safe in a macro", script=S)
