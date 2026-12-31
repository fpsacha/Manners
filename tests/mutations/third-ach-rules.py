# Mutations for what Modules/Achievements counts, for whom, and what a week asks:
# tests/scenarios/third-ach-rules.lua, where each fault of the pass of 22 December
# 2026 has its scenario.
#
# Run by tests/selftest.py with mutate() in scenario scope. Each puts one fault
# back and names the scenario that objects.

DIR = "Modules/Achievements/"
RULES, WEEKLY, DEFS = DIR + "Rules.lua", DIR + "Weekly.lua", DIR + "Defs.lua"
BOARD, STANDING = DIR + "Board.lua", DIR + "Standing.lua"
T = "third-ach-rules: "


def _t(file, old, new, label, expect):
    mutate(file, old, new, T + label, expect=expect, script="runscenarios.py")


# ------------------------------------------------ starting up
_ALT = T + "a second character's past counts, though the account has a file already"
_t(RULES, "\tC_Timer.After(0, function()\n\t\tif not Active() then return end\n\t\tapi:Guard(\"achievements past\", Past)\n",
   "\tapi:Guard(\"achievements past\", Past)\n\tC_Timer.After(0, function()\n\t\tif not Active() then return end\n",
   "the record is read before the client has put the saved file back", _ALT)
_PAST = T + "a character never given its past takes what its record lacks, and nothing twice"
_t(RULES, "\tif last then st.score, st.lastDay = nil, nil end\n", "\tif last then st.lastDay = nil end\n",
   "the day under way is judged in the middle of it", _PAST)
_t(RULES, "\tst.lastDay, st.daysLast, st.firstGift, st.score = last, last, gift, score\n", "",
   "the last day goes back to one the ledger remembers", _PAST)
_t(RULES, "\tst.metrics.bestStreak = math.max(st.metrics.bestStreak or 0, run)\n", "",
   "the days before the record are no part of its run", _PAST)
_t(RULES, "\tst.metrics.bestWeeks = math.max(st.metrics.bestWeeks or 0, weekRun)\n", "",
   "the weeks before the record are no part of its run", _PAST)
_t(RULES, "last = not ready and old and old.last and old.last > day and old.last or day }", "last = day }",
   "the last day with somebody goes back", _PAST)
_t(RULES, "\t\t\tif log[j].at >= log[j - 1].at then break end\n", "\t\t\tif true then break end\n",
   "a day long past is the newest line of the journal", _PAST)
_t(RULES, "\tif Credit(st, \"strangers\", name, 1, at) then\n", "\tCredit(st, \"strangers\", name, 1, at)\n\tif true then\n",
   "a passer-by buffed twice on an old day counts for two days", _PAST)
_t(RULES, "\tif Credit(st, \"res\", name, 1, at) then DayWith(", "\tCredit(st, \"res\", name, 1, at)\n\tif true then DayWith(",
   "somebody resurrected twice on an old day counts for two days", _PAST)
_t(RULES, "\t\tif last then st.unsettled = nil\n\t\telse Recheck(st, false, one.row.doneAt or one.row.at) end\n",
   "\t\tRecheck(st, false, one.row.doneAt or one.row.at)\n",
   "a goal two pasts reach together is dated by the older one", _PAST)

_YESTER = T + "the day just before a record's last one is a day of its own"
_t(RULES, "\tif last then st.score, st.lastDay = nil, nil end\n", "\tif last then st.score = nil end\n",
   "the day before the record is taken for another time zone's", _YESTER)
_HALVES = T + "the day the module was switched on is one day, whole, however it is found out"
_t(RULES, "\n\t\t\tand not (at and (own[score.day] or 0) >= CLEAN_RETURNS) then", " then",
   "one clean day is counted by the record and by its past", _HALVES)
_t(RULES, "returns = at and own[day] or 0, expired = 0", "returns = 0, expired = 0",
   "a day's two halves are never one clean day", _HALVES)
_UNDER = T + "the day under way at the login keeps both its halves, and the best day stays the best"
_t(RULES, "\t\tscore.before = math.max(score.before or 0, st.metrics.differentDaily or 0)\n", "",
   "the best day of the past is forgotten at the next favour returned", _UNDER)
_t(RULES, "\t\tscore.returns = math.max(score.returns or 0, whole.returns or 0)\n", "",
   "the day under way loses what the ledger adds to it", _UNDER)
_t(RULES, "\t\tscore.expired = math.max(score.expired or 0, whole.expired or 0)\n", "",
   "one run out before the record began spoils nothing", _UNDER)
_t(RULES, " and row.why == \"expired\" and A.CanDo(\"open\") then", " and row.why == \"expired\" then",
   "a passer-by a shout never reached spoils a day of a warrior's past",
   T + "a favour run out before a warrior's past was read spoils no clean day")

# ------------------------------------------------ whose record it is
_NAMED = T + "on a client with no realms a character is kept under its name, surname and all"
_t(RULES, 'type(realm) ~= "string" then return nil end', 'type(realm) ~= "string" or realm == "" then return nil end',
   "with no realm the characters go by their class", _NAMED)
_t(RULES, 'type(realm) ~= "string" then return nil end', 'false then return nil end\n\trealm = realm or ""',
   "a withheld realm is taken for none", _NAMED)

# ------------------------------------------------ what a week asks
_WEEK = T + "a week asks for nothing switched off or not learned, while there are three others"
_t(WEEKLY, "local list = A.CanDoNow(t, learned) and able or other", "local list = able",
   "a week asks for what the class could do", _WEEK)
_t(DEFS, "(one.gate == nil or learned[one.gate] == true) and SwitchOff", "SwitchOff",
   "a priest of level 1 is asked to resurrect", _WEEK)
_t(DEFS, " and SwitchOff(one, learned.gift) == nil\n", "\n", "a week asks for what is switched off", _WEEK)
_t(DEFS, " and not one.shout and one.groupKnown then", " and not one.shout then",
   "a week asks for a group buff nobody has learned", _WEEK)
_t("Modules.lua", "return true, res.Info() ~= nil\n", "return true, true\n",
   "a resurrection is told learned at level 1", _WEEK)
_ROUND = T + "every goal a class can do comes up within half a year"
_t(WEEKLY, "\t\tif #list % THREE == 0 then start = start + math.floor(start / math.max(1, #list)) end\n", "",
   "a list threes go into gives the same few weeks for ever", _ROUND)

# ------------------------------------------------ what a goal waits for
_WAITS = T + "a goal that waits for a switch says which, on its card and in the week"
_t(BOARD, "\tif waits then GameTooltip:AddLine(waits, 1, 1, 1, true) end\n", "", "a card never says what it waits for", _WAITS)
_t("Modules/Achievements/Goals.lua", "\t\tif not waits then return false end\n\t\tGameTooltip:AddLine(waits, 1, 1, 1, true)\n", "\t\treturn false\n",
   "the week never says what it waits for", _WAITS)
_t(DEFS, "on = on or type(section) == \"table\" and section[switch[i][2]] == true", "on = false",
   "a switch that is on is still waited for", _WAITS)
_t(DEFS, 'local function Answering(gift) return { gift and "answer" or "thank" } end', 'local function Answering() return { "answer" } end',
   "a rogue is sent to the switch for returning buffs", _WAITS)
_t("Modules/Achievements/Goals.lua", "A.CanDo(\"gift\") and L[\"Nothing earned yet. Return a favour to begin.\"]", 'L["Nothing earned yet. Return a favour to begin."]',
   "a rogue is told to return a favour", _WAITS)

_SERVE = T + "a goal that waits for a service sends you to the page of the services"
_t(DEFS, 'serve = { "who.servicesAsked",', 'serve = { "who.asked",',
   "a shaman's service waits for nothing he is told of", _SERVE)

# ------------------------------------------------ a buff that lands on the whole party
_WIDE = T + "a press on yourself that buffs the whole party is one buff given to all of them"
_t("Clicks.lua", "\t\tif givenAs then\n\t\t\tTellLedger(", "\t\tif false then\n\t\t\tTellLedger(",
   "a press on yourself that buffs the party counts for nothing", _WIDE)
_t("Clicks.lua", "members = members, givenAs = givenAs }\n\tRememberSettled(record)", "members = members }\n\tRememberSettled(record)",
   "a refused cast on yourself stays counted for the party", _WIDE)
_t("Clicks.lua", "if not givenAs and not record.owed then givenAs", "if not givenAs then givenAs",
   "a favour returned is filed as a buff given too", _WIDE)
_PET = T + "a pet the same cast reaches is nobody buffed"
_t("Prompt/Press.lua", "\t\t\t\tif entry.pet then\n", "\t\t\t\tif false then\n",
   "the press does not say which of the party are pets", _PET)
_t("Clicks.lua", "\t\t\tif not pets[record.name] then\n", "\t\t\tif true then\n",
   "a press on yourself is a buff given to somebody's imp", _PET)
_t(RULES, "and not Mine(name) and not pets[name] then", "and not Mine(name) then",
   "an imp makes a full house without the one left out", _PET)
_MANA = T + "nobody is left out of a full house for having no mana"
_t("GroupBuffs.lua", "\t\t\tand not (buff.manaOnly and ns.UnitHasMana(unit) == false) then", "\t\t\tthen",
   "a warrior in the party makes no full house", _MANA)
_t("Clicks.lua", "wideMembers = others, wideWants = pending.wideWants,", "wideMembers = others,",
   "a press on yourself does not say whom the buff is any use to", _MANA)
_t(RULES, "math.max(1, tonumber(pending.wideWants) or n - 1)", "1",
   "somebody left out makes a full house", _MANA)

# ------------------------------------------------ what others do for you
_t("Favours.lua", "\t\telseif owe then ns.TellModules(\"Favour.Received\", seen, true) end\n", "\t\tend\n",
   "with People who buff me off a thank-you answers nobody",
   ", with nothing to be owed")
_t(RULES, "\tif Named(name) and beyond[name] then\n", "\tif false then\n",
   "a passer-by a shout never reached spoils a warrior's day", "a passer-by a shout never reaches spoils no clean day")
_t("Favours.lua", "\t\t\tnil, ns.CouldOffer(hasMana, inParty, inGroup, seen.tank, seen.class) == nil)\n", "\t\t\tnil, true)\n",
   "nobody a warrior leaves unanswered spoils the day", "a passer-by a shout never reaches spoils no clean day")
_ALOUD = T + "asked aloud of a whole class, the first of it who answers is the one to thank"
_t(RULES, "if asked[request.name] == request then asked[request.name] = nil end", "asked[name] = nil",
   "the original target can answer a public request twice", _ALOUD)
_t(RULES, "if class then askedClass[class] = request end",
   "if class then if askedClass[class] then asked[askedClass[class].name] = nil end askedClass[class] = request end",
   "a second request erases the first", _ALOUD)
_t(RULES, "then request = askedClass[class] end", "then request = nil end",
   "an ask said aloud counts for nobody but the one it was aimed at", _ALOUD)
_t(RULES, "if request.class and askedClass[request.class] == request then askedClass[request.class] = nil end", "",
   "one ask is answered by every mage who comes by", _ALOUD)
_t("Ask.lua", "\t\tofClass = entry.class\n", "", "the modules are not told a whole class was asked",
   "ask-emote: an ask of the whole class is not made again of the next one of it")

# ------------------------------------------------ what there is to earn
_RACE = T + "a priest who can never learn Fear Ward is not asked for it"
_t(DEFS, "def.calling == has.calling and not (needs and needs.otherRace)", "def.calling == has.calling",
   "an undead priest hunts for Fearless Friend", _RACE)
_t(DEFS, "if not (one.talent or one.otherRace) then", "if not one.talent then",
   "Varied Gifts asks an undead priest for Fear Ward", _RACE)
_t("Modules.lua", "\n\t\t\t\t\tand not learned[buff.key],\n", ",\n",
   "a priest who has Fear Ward is told his race cannot", _RACE)
_t("Buffs.lua", "\t\t\t\tentry.onlyRace = nil\n", "", "Forever keeps Fear Ward for dwarves", _RACE)
_WALKS = T + "All Walks of Life asks for no more classes than can be buffed back"
_t(DEFS, "has.manaOnly and GIVING_MANA[has.client] or GIVING_CLASSES[has.client] or 6", "GIVING_CLASSES[has.client] or 6",
   "a mage is asked for a class he is never owed by", _WALKS)
_t(DEFS, 'if one.reach ~= "one" and not one.mana then has.manaOnly = false end\n', "\n",
   "a priest's goal leaves the warrior out", _WALKS)
