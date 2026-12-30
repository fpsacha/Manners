# A late check must not undo a confirmed cast or summon.
F = "Modules/MyBuffs/OwnSpells.lua"
P = "Modules/MyBuffs/Companion.lua"
S = "runscenarios.py"

for event in ("PLAYER_DEAD", "PLAYER_LEAVING_WORLD", "PLAYER_REGEN_DISABLED"):
    mutate(F, '\t\tinterruptions:RegisterEvent("' + event + '")\n', "",
           "owncycle: check crosses " + event,
           expect="removed after " + event, script=S)

mutate(F, 'if id == "mybuffs" and not active then Interrupt() end',
       "if false then Interrupt() end",
       "owncycle: suspension leaves the old check running",
       expect="removed after suspend", script=S)

mutate(F, '\tif entry.seen then verdict.said = "seen on you" return end\n', "",
       "owncycle: two casts take away a confirmed buff",
       expect="second timer removed a confirmed buff", script=S)

mutate(F, "verdict.said = up == nil", "lastVerdict.said = up == nil",
       "owncycle: the latest cast gets another spell's result",
       expect="the outcome overwrote the next spell's check-up", script=S)

mutate(F, 'if not entry.item and entry.id == linked', 'if entry.item == linked',
       "owncycle: a spell link removes an item with that number",
       expect="the spell link removed the bottle", script=S)

mutate(F, "elseif number and entry.item == number then", "elseif entry.item == id then",
       "owncycle: a spell name is read as an item number",
       expect="an absent spell name removed the bottle", script=S)

mutate(P, "\tif session.judging then session.judging, session.failures = nil, 0 end\n", "",
       "owncycle: successful journal summons count against the refusal limit",
       expect="journal stopped at", script=S)

mutate(P, "\tif session.asked and session.asked.guid == guid and not session.asked.standing then session.asked = nil end\n", "",
       "owncycle: a manual summon counts as putting the pet away",
       expect="a successful summon was mistaken for dismissal", script=S)

mutate(P, " and not session.asked.standing then session.asked = nil end", " then session.asked = nil end",
       "owncycle: a pet still standing as it is put away is brought back",
       expect="brought back the pet just put away", script=S)
