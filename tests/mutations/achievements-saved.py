# Mutations for what MannersAchievementsDB holds, and older saves read again: tests/scenarios/achievements-saved.lua
# (Modules/Achievements/Rules.lua).
#
# Run by tests/selftest.py with mutate() in scenario scope. Each puts one rule
# back and names the scenario that objects.

RULES = "Modules/Achievements/Rules.lua"
V = "achievements-saved: "


def _m(file, old, new, label, expect):
    mutate(file, old, new, "achievements-saved: " + label, expect=expect, script="runscenarios.py")


_V2 = V + "a version 2 save keeps every goal, count and date"
_V1 = V + "a version 1 save keeps every goal and count, and finds the days it was used on"
_m(RULES, "	st.earned, st.reached = kept, Copy(kept)\n", "	st.earned, st.reached = {}, {}\n", "the goals of an older save are worked out again", _V2)
_m(RULES, "if not times[kept[id]] then times[kept[id]] = when end", "", "an older save's dates are lost", _V2)
_m(RULES, 'st[field][name] = type(kept) == "table" and Folded(kept) or nil', "st[field][name] = nil",
   "the days with each person are lost", _V2)
_m(RULES, "if was == 2 then st.bestRank = math.max(tonumber(st.bestRank) or 1, OldRank(st.earned)) end", "",
   "the new points take an old rank down", _V2)
_m(RULES, "st.lastDay, m.streak = days[#days], math.max(run, tonumber(m.streak) or 0)", "st.lastDay = days[#days]\n			m.streak = 0",
   "the run of days starts over", _V2)
_m(RULES, "	if kinds.trade then\n", "	if false then\n", "a trade stays a kind of its own", _V2)
_m(RULES, "			if type(caps) == \"table\" and next(caps) ~= nil then\n".replace("			if type(caps)", "			if IsDay(day) and type(caps)"),
   "			if false then\n", "version 1's days are not found", _V1)
_m(RULES, "Recheck(st, false, nil, true)", "Recheck(st, false)", "counts of a module not loaded reach nothing", _V1)
_m(RULES, "			n = n + 1\n			if not last or day > last then last = day end", "			if not last or day > last then last = day end",
   "a day an older version added is lost", V + "a save an older version wrote over is read again with nothing lost")
_m(RULES, "capped = 2, week = WEEK_KEPT, days = DAYS_KEPT", "capped = 2, week = WEEK_KEPT",
   "the days are kept for ever", V + "a login forgets the days that answer for nothing, and keeps their totals")
_m(RULES, "	while #log > LOG_KEPT do table.remove(log, 1) end\n", "", "the journal grows for ever",
   V + "a login forgets the days that answer for nothing, and keeps their totals")
_OVER = V + "a save an older version wrote over is read again with nothing lost"
_m(RULES, "math.max(tonumber(st.earned[id]) or 0, tonumber(st.reached[id]) or 0)", "tonumber(st.earned[id]) or 0",
   "a goal with no date is lost to an older version", _OVER)
_m(RULES, "	atLeast(\"activeDays\", (tonumber(st.daysTotal) or 0) + since)\n", "", "an older version takes the days no longer listed", _OVER)
_m(RULES, "if st.daysLast and day > st.daysLast then since = since + 1 end", "", "a day an older version counted is none", _OVER)
_LESS = V + "a module switched off makes no rank and no goal of Well Mannered cheaper"
_m(RULES, "math.max(out.max, math.min(tonumber(st.most.points) or 0, A.HighestLadder(out.max)))", "out.max",
   "a module switched off makes the ranks cheaper", _LESS)
_m(RULES, "math.min(tonumber(st.most.points) or 0, A.HighestLadder(out.max))", "tonumber(st.most.points) or 0",
   "a module switched off puts the last rank out of reach", _LESS)
_m(RULES, "	A.Hold(tonumber(st.most.goals) or 0)\n", "", "a module switched off makes Well Mannered cheaper", _LESS)
_m("Modules/Achievements/Achievements.lua", "			if old and type(old.most) == \"table\" then fresh.most = A.Copy(old.most) end\n", "",
   "starting over makes the ranks cheaper", _LESS)
