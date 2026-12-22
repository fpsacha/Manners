# Mutations for what the core tells the achievements from its own places: tests/scenarios/achievements-live.lua
# (Modules/Achievements/Rules.lua).
#
# Run by tests/selftest.py with mutate() in scenario scope. Each puts one rule
# back and names the scenario that objects.

RULES = "Modules/Achievements/Rules.lua"
X = "achievements-live: "


def _m(file, old, new, label, expect):
    mutate(file, old, new, "achievements-live: " + label, expect=expect, script="runscenarios.py")


_m("Favours.lua", 'if #ns.CastableBuffs() == 0 then return ns.TellModules("Favour.Received", seen, true) end',
   "if #ns.CastableBuffs() == 0 then return end", "a rogue is never told he was buffed",
   X + "a rogue asks, is buffed and says thank you")
_LIVE = X + "a passer-by buffed first buffs you back, is thanked, and minds her manners too"
_m(RULES, 'api:RegisterCallback("Thanked.Echo", OnEcho, A)\n', "", "a word back is not heard", _LIVE)
_m(RULES, 'api:RegisterCallback("Share.Heard", OnHeard, A)\n', "", "another Manners user is not heard", _LIVE)
_m(RULES, 'if back then Credit(st, "twoway", name) end', "", "a buff back is not counted", _LIVE)
_m(RULES, 'api:RegisterCallback("Ask.Sent", OnAsked, A)\n', "", "a polite ask is not heard",
   X + "a rogue asks, is buffed and says thank you")
_m("Ledger.lua", "		row.key = buff and buff.key\n", "", "the ledger's row does not say which buff it was",
   "achievements-module: the ledger's rows are counted oldest first, each as what it was and on its own day")
_PRESS = X + "a real press moves the week, the pinned goals and the banner"
_m(RULES, "if ready and not at then A.WeekCount(st, metric, name) end", "", "this week's three count nothing", _PRESS)
_m(RULES, "if A.PaintStrip then api:Guard(\"pinned goals\", A.PaintStrip) end", "", "the pinned goals are never painted again", _PRESS)
_m(RULES, "if announce and A.Announce then A.Announce(def, tier, before) end", "", "a goal reached is told to nobody", _PRESS)
