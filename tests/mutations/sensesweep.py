# One armed card, no other card to wake the combat checks for it.
S = "runscenarios.py"
M = "Modules/Combat/Moments.lua"
F = "Modules/Combat/MomentsSense.lua"
P = "sensesweep: "
ROSTER = P + "a group spell follows the same target out of the group and back"
ONLINE = P + "a friendly target goes offline and reconnects"
PARTY = P + "a party heal wakes when a wounded member reconnects"
ALIVE = P + "the caster dies and returns during the fight"
CAST = P + "the interrupt check sees a replacement cast before its event"

mutate(M, '\t\t\tif needs.ingroup then Register("GROUP_ROSTER_UPDATE") end\n', "",
       P + "group spells miss the roster change", expect=ROSTER, script=S)
mutate(M, '\t\t\t\tRegister("UNIT_CONNECTION")\n', "",
       P + "friendly spells miss the reconnect", expect=ONLINE, script=S)
mutate(M, '\t\tRegister("GROUP_ROSTER_UPDATE")\n\t\tRegister("UNIT_CONNECTION")',
       '\t\tRegister("GROUP_ROSTER_UPDATE")',
       P + "party heals miss the reconnect", expect=PARTY, script=S)
mutate(F, '\tif plain(UnitIsConnected("target")) == false then return "no", "your target is offline" end\n', "",
       P + "the target is eligible offline", expect=ONLINE, script=S)
mutate(F, 'function Sense.fight()\n\tif plain(UnitIsDeadOrGhost("player")) == true then return "no", "you are dead" end',
       'function Sense.fight()', P + "cards light while dead", expect=ALIVE, script=S)
for event in ("PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST"):
    mutate(M, '\tRegister("' + event + '")\n', "",
           P + "cards miss " + event, expect=ALIVE, script=S)

mutate(F, '\tif channel ~= try.channel then return end',
       '\tif channel == nil then return end',
       P + "a new channel counts as the same cast", expect=CAST, script=S)
for field in ("start", "id", "name"):
    mutate(F, f"\tif {field} and try.{field} and {field} ~= try.{field} then return end\n", "",
           P + "misses a change of cast " + field, expect=CAST, script=S)
mutate(F, 'return channel, plain(rawStart), plain(rawId), plain(rawName)',
       'if Secret(rawStart) then return nil end\n\treturn channel, plain(rawStart), plain(rawId), plain(rawName)',
       P + "forgets a cast with hidden details", expect=CAST, script=S)
