B = "Battle.lua"
S = "runscenarios.py"
ARRIVAL = "zonecycle: a fast arrival applies the new speech and team rules immediately"
TEAM = "zonecycle: a delayed thank needs a current teammate"

mutate(B, 'zones:RegisterEvent("PLAYER_ENTERING_WORLD")', '',
       "zonecycle: the old map survives a short loading screen", expect=ARRIVAL, script=S)
mutate(B, 'zones:RegisterEvent("ZONE_CHANGED_NEW_AREA")', '',
       "zonecycle: a zone change keeps the last map", expect=ARRIVAL, script=S)
mutate(B, "where.at, prep.at = nil, nil", "where.at = nil",
       "zonecycle: the gates keep the last match's reading",
       expect="zonecycle: the new arena has its own Preparation reading", script=S)
mutate(B, "where.known and now > at", "now > at",
       "zonecycle: a missing answer lasts two seconds",
       expect="zonecycle: an unreadable arrival does not hide a match on the next scan", script=S)
mutate(B, "seen.inGroup == true and StillOnTeam(seen)", "seen.inGroup == true",
       "zonecycle: a former teammate is thanked", expect=TEAM, script=S)
mutate(B, "ns.UnitFor(seen.name, seen.unit)", "seen.unit",
       "zonecycle: a reused party slot grants a thank", expect=TEAM, script=S)
mutate(B, " or plain(UnitInRaid and UnitInRaid(unit))", "",
       "zonecycle: a different subgroup is a different team", expect=TEAM, script=S)
