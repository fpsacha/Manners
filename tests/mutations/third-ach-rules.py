# Mutations for what Modules/Achievements counts, for whom, and what a week asks:
# tests/scenarios/third-ach-rules.lua, where each fault of the pass of 22 December
# 2026 has its scenario.
#
# Run by tests/selftest.py with mutate() in scenario scope. Each puts one fault
# back and names the scenario that objects.

DIR = "Modules/Achievements/"
RULES, WEEKLY, DEFS = DIR + "Rules.lua", DIR + "Weekly.lua", DIR + "Defs.lua"
T = "third-ach-rules: "


def _t(file, old, new, label, expect):
    mutate(file, old, new, T + label, expect=expect, script="runscenarios.py")


# ------------------------------------------------ starting up
_ALT = T + "a second character's past counts, though the account has a file already"
_t(RULES, "\tC_Timer.After(0, function()\n\t\tif not Active() then return end\n\t\tapi:Guard(\"achievements ready\", Start)\n\t\tBump()\n\tend)\n",
   "\tapi:Guard(\"achievements ready\", Start)\n",
   "the record is read before the client has put the saved file back", _ALT)
_PAST = T + "a character never given its past takes what its record lacks, and nothing twice"
_t(RULES, "\tif last then st.score = nil end\n", "", "the day under way is judged in the middle of it", _PAST)
_t(RULES, "\tst.lastDay, st.daysLast, st.firstGift, st.score = last, last, gift, score\n", "",
   "the last day goes back to one the ledger remembers", _PAST)
_t(RULES, "\tst.metrics.bestStreak = math.max(st.metrics.bestStreak or 0, run)\n", "",
   "the days before the record are no part of its run", _PAST)
_t(RULES, "\tst.metrics.bestWeeks = math.max(st.metrics.bestWeeks or 0, weekRun)\n", "",
   "the weeks before the record are no part of its run", _PAST)
_t(RULES, "last = old and old.last and old.last > day and old.last or day }", "last = day }",
   "the last day with somebody goes back", _PAST)
_t(RULES, "\tif Credit(st, \"strangers\", name, 1, at) then\n", "\tCredit(st, \"strangers\", name, 1, at)\n\tif true then\n",
   "a passer-by buffed twice on an old day counts for two days", _PAST)
_t(RULES, "\tif Credit(st, \"res\", name, 1, at) then DayWith(", "\tCredit(st, \"res\", name, 1, at)\n\tif true then DayWith(",
   "somebody resurrected twice on an old day counts for two days", _PAST)
_t(RULES, "\t\tif last then st.unsettled = nil\n\t\telse Recheck(st, false, one.row.doneAt or one.row.at) end\n",
   "\t\tRecheck(st, false, one.row.doneAt or one.row.at)\n",
   "a goal two pasts reach together is dated by the older one", _PAST)
