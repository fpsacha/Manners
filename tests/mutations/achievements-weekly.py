# Mutations for this week's three and the seasons' seals:
# tests/scenarios/achievements-weekly.lua (Modules/Achievements/Weekly.lua, and
# where Standing.lua and Records.lua draw them).
#
# Run by tests/selftest.py with mutate() in scenario scope. Each puts one rule
# back and names the scenario that objects.

DIR = "Modules/Achievements/"
WEEKLY, RULES, RECORDS = DIR + "Weekly.lua", DIR + "Rules.lua", DIR + "Records.lua"
Y = "achievements-weekly: "


def _y(file, old, new, label, expect):
    mutate(file, old, new, Y + label, expect=expect, script="runscenarios.py")


_DRAW = Y + "every week has three goals this character can do, no two about one thing, and they come round"
_y(WEEKLY, "\t\tif A.CanDo(t.gate) then\n\t\t\tlocal list", "\t\tif true then\n\t\t\tlocal list", "a rogue is asked to resurrect", _DRAW)
_y(WEEKLY, "and (pass == 2 or not about[t.about]) then", "then", "two goals of a week are about the same thing", _DRAW)
_y(WEEKLY, "list[(start + i) % #list + 1]", "list[i + 1]", "every week asks for the same three", _DRAW)

_KEPT = Y + "a person counts once a week, a day once, and all three done keep the week"
_y(WEEKLY, 'local key = t.by == "who" and who or t.by == "day" and day or day .. "\\0" .. who', 'local key = day .. "\\0" .. who',
   "one person counts every day", _KEPT)
_y(WEEKLY, "\t\t\tA.Undo(function()\n\t\t\t\tseen[key] = (seen[key] or 0) > 1 and seen[key] - 1 or nil\n\t\t\tend)\n", "",
   "a refused cast stays in the week", _KEPT)
_y(WEEKLY, "if not all or #now.ids < THREE then return end", "if #now.ids < THREE then return end", "one goal of three keeps the week", _KEPT)
_y(WEEKLY, "\tif st.weeksKept[now.n] then return end\n", "", "a kept week is kept again at every count", _KEPT)
_y(WEEKLY, "now.done[id], now.seen[id] = true, nil", "now.done[id] = true", "the week's names are kept for good", _KEPT)
_y(WEEKLY, "if now.n ~= n or type(now.ids)", "if type(now.ids)", "a week never ends", _KEPT)
_y(WEEKLY, "function A.WeekCount(st, metric, who)\n\tif not Wanted() then return end\n", "function A.WeekCount(st, metric, who)\n",
   "switched off, the week goes on counting", _KEPT)

_MONDAY = Y + "a week finished just before it ends is kept once its last cast is settled"
_y(WEEKLY, "if st.unsettled then st.pendingWeek = now else Judge(st, now) end", "Judge(st, now)",
   "reading the page grants an unsettled week", _MONDAY)
_y(WEEKLY, "if CompleteRecord(st.pendingWeek) then Judge(st, st.pendingWeek) end", "",
   "reading the page drops the previous week", _MONDAY)
_y(WEEKLY, 'st.pendingWeek = now else Judge(st, now) end', 'st.pendingWeek = now end',
   "a week whose last cast settles after midnight is lost", _MONDAY)

_DAYS = Y + "days of good manners and zones are told by what was done, not by how often"
_y(WEEKLY, "if A.DayNumber(day) and A.WeekNumber(day) == now.n then n = n + 1 end", "n = n + 1",
   "days long past count for this week", _DAYS)
_y(WEEKLY, "seen[key] = (seen[key] or 0) > 1 and seen[key] - 1 or nil", "seen[key] = nil",
   "one refused cast takes a zone back from another", _DAYS)
_y(RULES, 'if Named(zone) then A.WeekCount(st, "zones", zone) end', "", "a week's zones are never counted", _DAYS)

_TAKEN = Y + "a goal a module took away is drawn again, and the ones that stand stay as they are"
_y(WEEKLY, "if #keep < #now.ids then now.ids = Draw(n, keep) end", "", "a goal nobody can do stays in the week", _TAKEN)
_y(WEEKLY, "now.ids = Draw(n, keep)", "now.ids = Draw(n)", "a module gone draws the whole week again", _TAKEN)

_SEASON = Y + "the seasons are the calendar's, and follow one another with no week in two or in none"
_y(WEEKLY, "local year, month = MonthOf(week * 7)", "local year, month = MonthOf(week * 7 + 3)",
   "a week is in the season its Sunday is in", _SEASON)
_y(WEEKLY, "return year * 4 + math.floor(month / 3)", "return year * 4 + math.floor(month / 4)", "a season is four months long", _SEASON)

_SEAL = Y + "eight weeks kept of a season earn its seal, and the page tells of it"
_y(WEEKLY, "one.sealed = one.kept >= SEAL_WEEKS", "one.sealed = one.kept >= #one.weeks", "a missed week costs the seal", _SEAL)
_y(WEEKLY, "\t\tA.Log(st, { at = at, seal = season.season })\n", "", "the seal is not in the journal", _SEAL)
_y(RECORDS, 'if at and (type(entry.week) == "number" or type(entry.seal) == "number") then', "if false then",
   "the journal passes the weeks kept over", _SEAL)
_y(RECORDS, "cell.fill:SetShown(cell.kept)", "cell.fill:SetShown(true)", "every week of a season looks kept", _SEAL)
_y(RECORDS, "local seasons = A.Database().weekly and A.Seasons(st) or {}", "local seasons = A.Seasons(st)",
   "switched off, the weeks stay among the statistics", _SEAL)
mutate("Options/Window/WindowFlow.lua", "\tif sec.def.aside then says, press, less = sec.def.aside() end\n", "",
       "achievements-weekly: a heading has no count at its end",
       expect="achievements-weekly: eight weeks kept of a season earn its seal", script="runscenarios.py")
