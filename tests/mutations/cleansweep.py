# Combat cures across deaths, roster churn and consecutive fights.
CF = "Modules/Combat/CureFight.lua"
S = "runscenarios.py"

mutate(CF, "waitUntil, cured = nil, nil", "",
       "cleansweep: keep an interrupted press for the next fight",
       expect="cleansweep: no credit from a press in the last fight", script=S)

mutate(CF, "bothKnown and guid == rec.guid", "bothKnown and token == unit",
       "cleansweep: trust a reused token over a different GUID",
       expect="cleansweep: a party replacement does not inherit a curse", script=S)

mutate(CF, "not bothKnown and token == unit and rec.name == name", "not bothKnown and token == unit",
       "cleansweep: accept a different name when the GUID is hidden",
       expect="cleansweep: a withheld GUID still requires the same name", script=S)

mutate(CF, "rec.spell == nil or rec.ends > now", "true",
       "cleansweep: give credit for an old curse",
       expect="cleansweep: an expired curse gives no credit between reads", script=S)

mutate(CF, 'elseif event == "UNIT_FLAGS" then', 'elseif false then',
       "cleansweep: ignore a revived party member",
       expect="cleansweep: a party member revived during combat gets a fresh read", script=S)

mutate(CF, 'elseif event == "PLAYER_DEAD" then', 'elseif false then',
       "cleansweep: keep the cures up when the caster dies",
       expect="cleansweep: death hides all cures until a fresh read on revival", script=S)

mutate(CF, 'if not playerDead or plain(UnitIsDeadOrGhost("player")) == true then return end',
       'if not playerDead then return end',
       "cleansweep: resume cures while still a ghost",
       expect="cleansweep: a ghost at the pull must come back to life before cures resume", script=S)

mutate(CF, 'playerDead = plain(UnitIsDeadOrGhost("player")) == true', 'playerDead = false',
       "cleansweep: offer cures on a dead pull",
       expect="cleansweep: a ghost at the pull must come back to life before cures resume", script=S)
