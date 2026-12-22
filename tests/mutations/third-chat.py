# The third pass over people who ask in chat (Requests.lua) and over asking politely
# (Ask.lua), December 2026: every fault put back has to be caught by the scenario that
# names it (tests/scenarios/third-chat.lua).
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
N = "third-chat: "

# ------------------------------------------------ politeness, and two at once
POLITE = N + "a hello, a thank-you and a face beside a request are small talk"
mutate("Requests.lua",
       "\t\twhile words[first + 1] and Among(ASK.greeting, words[first]) do first = first + 1 end\n",
       "",
       "third-chat: a hello hides the opener behind it",
       expect=POLITE, script=S)
mutate("Requests.lua",
       "\t\t\tif not (Among(ASK.greeting, word) or Among(ASK.thanks, word)) then length = length + 1 end\n",
       "\t\t\tlength = length + 1\n",
       "third-chat: a hello and a thank-you make a request too long",
       expect=POLITE, script=S)
mutate("Requests.lua",
       "\t\tif length > ASK_MOST_WORDS then return nil end\n",
       "",
       "third-chat: a request may be twelve words long",
       expect=POLITE, script=S)
mutate("Requests.lua",
       "\t\t\t:gsub(\"[:;=]%-?[dpo3]%f[^a-z0-9\\128-\\255]\", \" \"):gsub(\"<3+\", \" \")\n",
       "",
       "third-chat: a face beside a nickname is a word",
       expect=POLITE, script=S)
mutate("Requests.lua",
       "\t\t\tor (small and words[first] == \"would\" and words[first + 1] == \"you\")\n",
       "\t\t\tor (words[first] == \"would\" and words[first + 1] == \"you\")\n",
       "third-chat: would you like it asks for it",
       expect=POLITE, script=S)
ME = N + "a request for me, not a word about the interrupt"
mutate("Requests.lua",
       "\t\tfor _, phrase in ipairs(ASK.asidePhrases) do Mark(words, phrase, beside) end\n",
       "",
       "third-chat: int on me pls is not heard",
       expect=ME, script=S)
mutate("Requests.lua",
       "\t\taside = Set({ \"get\", ",
       "\t\taside = Set({ \"on\", \"up\", \"get\", ",
       "third-chat: you on int? asks for Intellect",
       expect=ME, script=S)
TWO = N + "two buffs asked for at once are both heard"
mutate("Requests.lua",
       "\t\t\t\t\tor (ASK.joiner[word] and before\n"
       "\t\t\t\t\t\tand (covered[i - 1] or NICKNAMES[before] or ASK.classes[before] or Among(ASK.please, before)))) then\n",
       "\t\t\t\t\t) then\n",
       "third-chat: the and between two buffs hides them",
       expect=TWO, script=S)
mutate("Requests.lua",
       "\t\t\t\t\tor (ASK.joiner[word] and before\n"
       "\t\t\t\t\t\tand (covered[i - 1] or NICKNAMES[before] or ASK.classes[before] or Among(ASK.please, before)))) then\n",
       "\t\t\t\t\tor ASK.joiner[word]) then\n",
       "third-chat: an and that joins nothing is small",
       expect=TWO, script=S)
mutate("Requests.lua",
       "\t\t\t\t\tor ((pleased or opens) and NICKNAMES[word])\n",
       "",
       "third-chat: another class's buff in the same breath hides yours",
       expect=TWO, script=S)

# ---------------------------------------- the lines Manners itself asks with
OWN = N + "Manners' own polite lines are understood"
mutate("Requests.lua",
       "\t\tlocal wanted, whom = ns.AskLineBuff(text)\n",
       "\t\tlocal wanted, whom = nil, nil\n",
       "third-chat: Manners does not know its own lines",
       expect=OWN + " (enUS)", script=S)
mutate("Ask.lua",
       "\t\tfor _, text in ipairs(Ask.POOL) do lines[text] = true end\n\t\tfor english",
       "\t\tfor english",
       "third-chat: the In character asks are not known",
       expect=OWN + " (frFR)", script=S)
mutate("Ask.lua",
       "\t\t\tif lines[text] then lines[english] = true end\n",
       "",
       "third-chat: an English line is not known on a German client",
       expect=N + "an English Manners is understood on a German client", script=S)
mutate("Ask.lua",
       "\t\t\t\tif line[2] then return two, one end\n",
       "",
       "third-chat: the name taken for the buff",
       expect=OWN + " (enUS)", script=S)
ALOUD = N + "a polite line said aloud asks the one it names"
mutate("Requests.lua",
       "\t\t\tif name == nil or SameName(name, plain(UnitName(\"player\")))\n",
       "\t\t\tif true or SameName(name, plain(UnitName(\"player\")))\n",
       "third-chat: a line to somebody else asks you",
       expect=ALOUD, script=S)
mutate("Requests.lua",
       "\t\t\t\treturn asked\n\t\t\tend\n\t\t\treturn nil\n",
       "\t\t\t\treturn asked\n\t\t\tend\n",
       "third-chat: a line to somebody else is read by its words",
       expect=N + "a polite line said aloud is for the one it names (enUS)", script=S)
CALLED = N + "a polite line that calls you by your class, or by nothing, is yours"
mutate("Requests.lua",
       "\t\t\twhile called[at] and Among(ASK.greeting, called[at]) do at = at + 1 end\n",
       "",
       "third-chat: a hello in the name's place is somebody else",
       expect=CALLED, script=S)
mutate("Requests.lua",
       "\t\t\t\tor ASK.classes[name] == ns.PlayerClass() or YourClass(name) then\n",
       "\t\t\t\tthen\n",
       "third-chat: your class in the name's place is somebody else",
       expect=CALLED, script=S)

# ------------------------------------------------------- words for other things
GROUP = N + "wisdom, might and spirit asked for in your group are heard"
mutate("Requests.lua",
       "\t\t\t\tcounts = small and (pleased or forYou or (only and not ASK.group[channel]))\n",
       "\t\t\t\tcounts = small and (pleased or only) and not ASK.group[channel]\n",
       "third-chat: wisdom pls is not heard in a party",
       expect=GROUP, script=S)
mutate("Requests.lua",
       "\t\t\t\tcounts = small and (pleased or forYou or (only and not ASK.group[channel]))\n",
       "\t\t\t\tcounts = small and (pleased or opens or only)\n",
       "third-chat: someone might asks for Might",
       expect=GROUP, script=S)
mutate("Requests.lua",
       "\t\t\t\tif not strict[i] and words[i + 1] ~= \"need\" then alone = true break end\n",
       "\t\t\t\tif not strict[i] then alone = true break end\n",
       "third-chat: I might need asks for Might",
       expect=GROUP, script=S)
BOW = N + "a dropped bow in group chat is no blessing"
mutate("Requests.lua",
       "\t\t\t\t\tif ASK.prize[word] then counts = false end\n",
       "",
       "third-chat: need bow asks for Wisdom",
       expect=BOW, script=S)
mutate("Requests.lua",
       "\t\t\telseif strength == \"short\" or (strength == \"loot\" and not ASK.group[channel]) then\n",
       "\t\t\telseif strength == \"short\" or strength == \"loot\" then\n",
       "third-chat: bow? in a party asks for Wisdom",
       expect=BOW, script=S)
mutate("Requests.lua",
       "\"prayer of shadow protection\", \"!shadow\" },\n",
       "\"prayer of shadow protection\", \"~shadow\" },\n",
       "third-chat: need shadow priest asks for Shadow Protection",
       expect=N + "a priest's shadow and a druid's mark stay tactics in a group", script=S)
OFFER = N + "need said of those it is said to offers a buff"
mutate("Requests.lua",
       "\t\t\tif word == \"need\" and (who == \"you\" or who == \"u\") then\n",
       "\t\t\tif false then\n",
       "third-chat: you need buffs? asks for them",
       expect=OFFER, script=S)
mutate("Requests.lua",
       "\t\t\tlocal who = words[i - 1] == \"guys\" and words[i - 2] or words[i - 1]\n",
       "\t\t\tlocal who = words[i - 1]\n",
       "third-chat: you guys need buffs? asks for them",
       expect=OFFER, script=S)
mutate("Requests.lua",
       "\t\tlocal questioned = marked and not offers and",
       "\t\tlocal questioned = marked and",
       "third-chat: you need int? asks for Intellect",
       expect=OFFER, script=S)

# ------------------------------------------------------------ other languages
ARTICLE = N + "a buff asked for with its article "
mutate("Requests.lua",
       "\t\t\t\"ein\", \"eine\", \"einen\", \"der\", \"die\", \"das\", \"den\", \"mir\", \"mich\", \"uns\", \"haben\", \"bekommen\",\n",
       "",
       "third-chat: ein buff bitte is not heard",
       expect=ARTICLE + "(deDE)", script=S)
mutate("Requests.lua",
       "\t\t\t\tif at[first] then opens, forYou = true, true end\n",
       "",
       "third-chat: the openers of the other languages open nothing",
       expect=ARTICLE + "(frFR)", script=S)
mutate("Requests.lua",
       "\t\t\t\tlocal rest = found:sub(1, 2) ~= \"j'\" and found:match(",
       "\t\t\t\tlocal rest = found:match(",
       "third-chat: j'ai ? asks for Intellect",
       expect=ARTICLE + "(frFR)", script=S)
mutate("Requests.lua",
       "\t\tfiller = Set({ \"me\", ",
       "\t\tfiller = Set({ \"der\", \"el\", \"le\", \"me\", ",
       "third-chat: an article of another language asks by itself",
       expect=ARTICLE + "(deDE)", script=S)
CHINESE = N + "a Chinese player asking for a buff is heard"
mutate("Requests.lua",
       "\t\t\t:gsub(\"([\\228-\\237][\\128-\\191][\\128-\\191])([A-Za-z0-9])\", \"%1 %2\")\n",
       "",
       "third-chat: buff stuck to a Chinese please is not heard",
       expect=CHINESE, script=S)
mutate("Requests.lua",
       "\t\t\tif whole then beside[i], generic = true, generic or buff end\n",
       "\t\t\tif whole then generic = generic or buff end\n",
       "third-chat: the Chinese words around a buff are no small ones",
       expect=CHINESE, script=S)
mutate("Requests.lua",
       "\t\treturn word == \"\", begs, buff\n",
       "\t\treturn true, begs, buff\n",
       "third-chat: any Chinese word is a small one",
       expect=CHINESE, script=S)
mutate("Requests.lua",
       "\t\t\tif begs and not lowered:find(\"了\", 1, true) then pleased = true end\n",
       "\t\t\tif begs then pleased = true end\n",
       "third-chat: a Chinese thank-you for a buff asks for it",
       expect=CHINESE, script=S)
KOREAN = N + "a Korean player asking for a buff is heard"
mutate("Requests.lua",
       "\t\tgeneric = Set({ \"buff\", \"buffs\", \"버프\", \"버프좀\", \"增益\" }),\n",
       "\t\tgeneric = Set({ \"buff\", \"buffs\", \"增益\" }),\n",
       "third-chat: the Korean word for a buff is not known",
       expect=KOREAN, script=S)
mutate("Requests.lua",
       "\t\t\t:gsub(\"([A-Za-z0-9])([\\228-\\237])\", \"%1 %2\")\n",
       "",
       "third-chat: buff stuck to a Korean word is not heard",
       expect=KOREAN, script=S)

# ------------------------------------------ what players make of a spell's name
mutate("Requests.lua",
       "\t\tif rest and #rest >= 6 then known.nicknames[1] = Spelled(rest) end\n",
       "",
       "third-chat: Seelenstaerke alone is not heard",
       expect=N + "the part of a name after its colon is asked for by itself (deDE)", script=S)
mutate("Requests.lua",
       "\t\t\tknown.nicknames[#known.nicknames + 1] = Spelled(initials)\n",
       "",
       "third-chat: mdw is not heard",
       expect=N + "the initials of a name are asked for (deDE)", script=S)
mutate("Requests.lua",
       "\t\tif #known >= 3 and NICKNAMES[initials] == nil and not (ASK.question[initials] or",
       "\t\tif #known >= 3 and NICKNAMES[initials] == nil and not (",
       "third-chat: how? asks for Horn of Winter",
       expect=N + "initials that spell a word are no name", script=S)
mutate("Requests.lua",
       "\t\tif #known >= 3 and NICKNAMES[initials] == nil and not (",
       "\t\tif #known >= 3 and not (",
       "third-chat: the initials of Blessing of Wisdom pass the bow's rule",
       expect=BOW, script=S)
ACCENTS = N + "names typed without their accents "
mutate("Requests.lua",
       "\t\treturn SameWord(word, name[j]) or (name.fold ~= nil and fold == name.fold[j])\n",
       "\t\treturn SameWord(word, name[j])\n",
       "third-chat: a missing accent hides the name",
       expect=ACCENTS + "(frFR)", script=S)
mutate("Requests.lua",
       "\t\t\tor (name.umlaut ~= nil and word == name.umlaut[j])\n",
       "",
       "third-chat: an umlaut typed as two letters hides the name",
       expect=ACCENTS + "(deDE)", script=S)
mutate("Requests.lua",
       "\t\tlocal split = text:gsub(\"\\194[\\160\\161\\171\\187\\191]\", \" \"):gsub(",
       "\t\tlocal split = text:gsub(\"\\194[\\161\\171\\187\\191]\", \" \"):gsub(",
       "third-chat: a no-break space sticks to the word",
       expect=N + "a no-break space in a name does not hide it (frFR)", script=S)

# ------------------------------------------------- asked of somebody else, or for something else
CLASS = N + "a buff asked of another class is not asked of you"
mutate("Requests.lua",
       "\t\tif not keys and generic and small and asking and (yours or not called) then keys = ASK.ANY end\n",
       "\t\tif not keys and generic and small and asking then keys = ASK.ANY end\n",
       "third-chat: priest buff pls asks a mage",
       expect=CLASS, script=S)
mutate("Requests.lua",
       "\t\t\tif class and words[i - 1] ~= \"for\" and words[i - 2] ~= \"for\" and class",
       "\t\t\tif class and class",
       "third-chat: a buff for the warrior asks a warrior",
       expect=CLASS, script=S)
mutate("Requests.lua",
       " and class ~= ClassOf(guid) then\n",
       " then\n",
       "third-chat: a warrior asking for a buff calls for a warrior's",
       expect=N + "somebody who names their own class asks for themselves", script=S)
mutate("Requests.lua",
       " and not ASK.classes[word] and not YourClass(word) then\n",
       " and not ASK.classes[word] then\n",
       "third-chat: your class in the client's language is no small word",
       expect=N + "your class called by its name on this client", script=S)
POTION = N + "a potion, a scroll or a book is not the buff"
mutate("Requests.lua",
       "\t\t\tif Among(ASK.thing, word) then return nil end\n",
       "",
       "third-chat: a shadow protection potion asks for Shadow Protection",
       expect=POTION, script=S)
mutate("Requests.lua",
       "\t\tlocal item = text:find(\"|Hitem:\", 1, true) ~= nil\n",
       "\t\tlocal item = false\n",
       "third-chat: a linked ring asks for Thorns",
       expect=N + "a linked item with a buff's name is not the buff", script=S)
mutate("Requests.lua",
       "\t\tfor _, inside in ipairs(ASK.thingInside) do\n",
       "\t\tfor _, inside in ipairs({}) do\n",
       "third-chat: a Chinese potion asks for the buff",
       expect=N + "a potion with a buff's name in it is not the buff (zhCN)", script=S)
mutate("Requests.lua",
       "\t\tlocal opens = Among(ASK.opener, words[first]) or (words[first] == \"got\" and marked)\n",
       "\t\tlocal opens = Among(ASK.opener, words[first]) or words[first] == \"got\"\n",
       "third-chat: got int, ty asks for Intellect",
       expect=N + "a buff somebody says they got is not asked for", script=S)
EVERYDAY = N + "a nickname that is an everyday word asks for nothing alone "
mutate("Requests.lua",
       "\t\t\t\t\tor (everyday and everyday[entry] and \"everyday\") or \"short\"\n",
       "\t\t\t\t\tor \"short\"\n",
       "third-chat: fort in French asks for Fortitude",
       expect=EVERYDAY + "(frFR)", script=S)
mutate("Requests.lua",
       "\t\t\t\tcounts = small and (pleased or opens or (questioned and ns.LOCALE ~= \"ptBR\"))\n",
       "\t\t\t\tcounts = small and (pleased or opens or questioned)\n",
       "third-chat: bom? in Portuguese asks for Might",
       expect=EVERYDAY + "(ptBR)", script=S)

mutate("Requests.lua",
       "\t\tlocal only, small = not everyday, true\n",
       "\t\tlocal only, small = true, true\n",
       "third-chat: bom buff! asks for a buff",
       expect=EVERYDAY + "(ptBR)", script=S)
mutate("Requests.lua",
       "\t\tif english then known.fold = nil end\n",
       "",
       "third-chat: a Portuguese there is Arcane Intellect",
       expect=N + "a Portuguese word for there is no Arcane Intellect", script=S)
mutate("Requests.lua",
       "\"também\", \"tambem\", \"aí\", ",
       "\"também\", \"tambem\", ",
       "third-chat: a Portuguese there hides the buff beside it",
       expect=N + "a Portuguese word for there is a small word", script=S)

# ---------------------------------------------------- the half minute near you
STAYED = N + "whoever stayed near is asked as the wait ends "
mutate("Ask.lua",
       "\t\tif settled or held or (resting and not pointed) then\n"
       "\t\t\tif watching or not resting then Consider(unit, grouped, pointed, taken, db, now, true) end\n",
       "\t\tif settled or held or (resting and not pointed) then\n"
       "\t\t\tif watching then Consider(unit, grouped, pointed, taken, db, now, true) end\n",
       "third-chat: the walk notes nobody behind the one it asks",
       expect=STAYED + "(0)", script=S)
mutate("Ask.lua",
       "\tif held and not watching then\n",
       "\tif held then\n",
       "third-chat: nobody is noted while the wait runs",
       expect=STAYED + "(120)", script=S)
mutate("Ask.lua",
       "\t\tif held ~= \"fight\" then wipe(nearSince) end\n",
       "",
       "third-chat: an old meeting counts as stayed near",
       expect=N + "somebody met again outside an inn has half a minute first", script=S)
mutate("Ask.lua",
       "\t\tif held ~= \"fight\" then wipe(nearSince) end\n",
       "\t\twipe(nearSince)\n",
       "third-chat: every fight starts the half minute again",
       expect=N + "a fight does not start the half minute again", script=S)
