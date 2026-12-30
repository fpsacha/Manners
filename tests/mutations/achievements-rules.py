# Mutations for how the achievements are counted: tests/scenarios/achievements-rules.lua
# (Modules/Achievements/Rules.lua).
#
# Run by tests/selftest.py with mutate() in scenario scope. Each puts one rule
# back and names the scenario that objects.

RULES = "Modules/Achievements/Rules.lua"
U = "achievements-rules: "


def _m(file, old, new, label, expect):
    mutate(file, old, new, "achievements-rules: " + label, expect=expect, script="runscenarios.py")


_ONCE = U + "twenty of the same thing in a day count once"
_m(RULES, "	if caps[key] then return false end\n", "", "the same thing counts again and again", _ONCE)
_FRIENDS = U + "old friends, two days in a row and a fortnight away go by the days with each person"
_m(RULES, 'if gap == 1 then Happened(st, "tomorrow") end', 'if gap >= 1 then Happened(st, "tomorrow") end',
   "any later day is the day after", _FRIENDS)
_m(RULES, "FRIEND_DAYS, AWAY_DAYS, YEAR_DAYS = 3, 3, 14, 365", "FRIEND_DAYS, AWAY_DAYS, YEAR_DAYS = 3, 3, 13, 365",
   "thirteen days are a fortnight", _FRIENDS)
_m(RULES, "if last ~= day and n == FRIEND_DAYS then", "if last ~= day and n >= FRIEND_DAYS then",
   "one old friend counts every day", _FRIENDS)
_m(RULES, "	if not st.givers[name] then return end\n	Collect(st, \"liked\"", "	Collect(st, \"liked\"",
   "a thank-you to nobody who buffed you is an answer", U + "being buffed counts once it is answered, by a thank-you or a buff")
_FIRST = U + "the first buff of the day counts when it is a passer-by's, unasked"
_m(RULES, 'local unasked = not debt and pending.reason ~= "asked" and not inGroup', "local unasked = not debt and not inGroup",
   "a request is a passer-by buffed unasked", _FIRST)
_m(RULES, "		if st.firstGift == day then st.firstGift = before end\n", "",
   "a refused cast was the day's first", _FIRST)
_FORWARD = U + "a passer-by's buff passed on to another within a minute"
_m(RULES, "if other ~= name and heard.passer and", "if heard.passer and", "the buff goes back to who gave it", _FORWARD)
_m(RULES, "passer = api:Plain(seen.inGroup) == false", "passer = true", "a party member is a passer-by", _FORWARD)
_m(RULES, "now - heard.at <= FORWARD_SECONDS", "true", "passed on at any time", _FORWARD)
_BLESS = U + "a paladin's blessings are told by their kind, and three blessed at once are Greater Still"
_m(RULES, 'if has.about[key] then Collect(st, "gifts", key, "gifts") end', 'Collect(st, "gifts", key, "gifts")',
   "a service is one of the class's buffs", _BLESS)
_m(RULES, 'if size >= 3 and not (group and group.class) then', "if size >= 3 then", "a class is a whole group", _BLESS)
_WIDE = U + "one cast's width, and a whole group of three or more once a day"
_m(RULES, "if Named(name) and not Mine(name) and not pets[name] then", "if Named(name) and not pets[name] then",
   "you are one of those you reached", _WIDE)
_m(RULES, "if st.metrics[metric] == value then st.metrics[metric] = before end", "local _ = before",
   "a refused cast stays the widest", _WIDE)
_m(RULES, "if reached >= math.max(1, tonumber(pending.wideWants) or n - 1) then size = n end", "size = n", "a party partly reached is a full house",
   U + "a buff that lands on the whole party is a full house when everybody was reached")
_WIPE = U + "three brought back within five minutes, and one who then buffs you"
_m(RULES, "if now - when <= WIPE_SECONDS then people = people + 1 end", "people = people + 1",
   "three at any time are a wipe", _WIPE)
_m(RULES, 'if Lately(raised, name, now) then Happened(st, "secondwind") end', 'if next(raised) then Happened(st, "secondwind") end',
   "anybody's buff after a resurrection is a Second Wind", _WIPE)
_DAYS = U + "the same person cured, resurrected or thanked on three days, each on its own"
_m(RULES, '"cure\\0" .. name, Day(), "cureDays"', 'name, Day(), "cureDays"', "a cure is a favour returned on that day", _DAYS)
_m(RULES, "if Kind(key) == Kind(name) then most = math.max(most, kept.n) end", "most = math.max(most, kept.n + 1)",
   "a refused cure leaves its day", _DAYS)
_READY = U + "a ready check counts once a day for the group, and not for a passer-by or the revived"
_m(RULES, 'if inGroup and pending.sweep == "readycheck" then', "if inGroup and pending.sweep then",
   "the revived count as a ready check", _READY)
_m(RULES, 'if since and now - since <= PROMPT_SECONDS then', "if since then", "any answer is prompt",
   U + "a request answered within thirty seconds")
_PLEASE = U + "asked politely, given within ten minutes and thanked"
_m(RULES, "if request and now - request.at <= RECENT_SECONDS then", "request = request or { name = name }\n\tif true then",
   "a buff nobody asked for is one asked for politely", _PLEASE)
_m(RULES, "return list[name] ~= nil and now - list[name] <= RECENT_SECONDS", "return list[name] ~= nil",
   "what was asked for an hour ago counts", _PLEASE)
_KIN = U + "somebody else with Manners heard this session, and a buff between you"
_m(RULES, "	if not met[name] then return end\n", "", "anybody who buffed you is kin", _KIN)
_m(RULES, "for _, caps in pairs(st.capped) do\n		if caps[\"received", "for _, caps in pairs({ st.capped[Day()] }) do\n		if caps[\"received",
   "who buffed you before midnight is no kin after it", _KIN)
_m(RULES, "	Counted(function(st) Kindred(st, name) end)\n", "", "who buffed you before they were heard is no kin", _KIN)
_m(RULES, 'if kind == "portal" or kind == "summon" then Collect', 'if kind then Collect',
   "water is a way home", U + "a portal and a summon are a way home, food is not")
_WEEKS = U + "weeks in a row go by the calendar, months are counted once, and a year after the first day"
_m(RULES, "return math.floor((DayNumber(day) + 3) / 7)", "return math.floor(DayNumber(day) / 7)",
   "a week begins on a Thursday", _WEEKS)
_m(RULES, "weeks.last == week - 1 and (weeks.run or 0) + 1 or 1", "(weeks.run or 0) + 1", "a week left out breaks no run", _WEEKS)
_m(RULES, "		if st.lastDay ~= day or Shown(st, day) then return end\n", "		if true then return end\n",
   "a refused cast keeps its day", _WEEKS)
_m(RULES, "api:Plain(GetRealZoneText()) or nil", "GetRealZoneText() or nil", "a withheld zone is a zone",
   U + "zones are counted by name, and one the client withholds is none")
_MEDAL = U + "Well Mannered waits for every module, and is dated with the goal that made it up"
_m(RULES, 'if mine and (ready or def.metric ~= "medals") then', "if mine then",
   "Well Mannered is settled before the modules load", _MEDAL)
_m(RULES, 'now or def.metric == "medals" and newest or nil', "now", "Well Mannered found met has no date", _MEDAL)
_BEST = U + "what each day added, its best, and the journal of what was reached"
_m(RULES, "else st.best[metric] = { n = best.was, day = best.wasDay } end", "end",
   "a refused cast stays in the best day", _BEST)
_m(RULES, "if now then Log(st, { at = now, rank = stand.rank }) end", "", "a rank is not in the journal", _BEST)
_m(RULES, "	if not Active() or not Named(name) then return end\n	pending = ", "	pending = ",
   "a buff counts with the module switched off", U + "nothing is counted once the module is switched off")

_AIR = U + "a cast the server refuses earns no goal, no rank and no week"
_m(RULES, "local REFUSAL_SECONDS = 2.5", "local REFUSAL_SECONDS = 0", "a goal is settled while the server may still refuse the cast", _AIR)
_m(RULES, "	body(st)\n	st.unsettled = time()\n	Settle(st)\n", "	body(st)\n	st.unsettled = time()\n	Recheck(st, true)\n",
   "a buff received settles a cast still in the air", _AIR)
_m(RULES, 'if hour >= 5 and hour < 8 then Happened(st, "early") end', "if hour >= 5 and hour < 8 then m.early = 1 end",
   "a refused cast is an early riser's", _AIR)
_m(RULES, "		return Recheck(st, true, at)\n", "		return Recheck(st, true)\n", "a goal is dated when it was settled", _AIR)
_RELOAD = U + "what was counted just before a reload is settled at the next login, with its own time"
_m(RULES, "	Recheck(st, at ~= nil, at)\n", "	Recheck(st, false)\n", "a goal a reload cut short has no date", _RELOAD)
_m(RULES, "	if not st.unsettled then Recheck(st, false) end\n", "	Recheck(st, false)\n", "a goal a reload cut short is found with no time", _RELOAD)
_CLOCK = U + "a clock that was wrong for an evening stops no count, and no day counts twice"
_m(RULES, "if gap == 0 or gap == -1 then return end", "if gap and gap <= 0 then return end", "a clock put ahead stops the days", _CLOCK)
_m(RULES, "if gap == 0 or gap == -1 then return end", "if gap == 0 then return end", "a day back in another time zone is a day more", _CLOCK)
_m(RULES, "	if not counted then m.activeDays = ", "	if true then m.activeDays = ", "a day counts again once the clock is right", _CLOCK)
_m(RULES, "local run, weekRun = Runs(st, day)", "local run, weekRun = 1, 1", "a clock put right starts the run of days over", _CLOCK)
_TOLD = U + "a clean day and the rank it brings are told, at the next count or the next login"
_m(RULES, "Meet(st, BY_ID.week, at == nil, score.at)", "Meet(st, BY_ID.week, false, score.at)", "a clean day is told to nobody", _TOLD)
_m(RULES, "	if select(2, ScoreDay(st)) then Recheck(st, true) end\n", "", "a clean day waits for the next count to be told", _TOLD)
_m(RULES, "if select(2, ScoreDay(st)) then Recheck(st, true) end", "if select(2, ScoreDay(st)) then Recheck(st, false) end",
   "the rank a clean day brings at the login is told to nobody", _TOLD)
