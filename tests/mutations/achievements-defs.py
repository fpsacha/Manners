# Mutations for what there is to earn and who can earn it: tests/scenarios/achievements-defs.lua
# (Modules/Achievements/Defs.lua).
#
# Run by tests/selftest.py with mutate() in scenario scope. Each puts one rule
# back and names the scenario that objects.

DEFS = "Modules/Achievements/Defs.lua"
RULES = "Modules/Achievements/Rules.lua"
D = "achievements-defs: "


def _m(file, old, new, label, expect):
    mutate(file, old, new, "achievements-defs: " + label, expect=expect, script="runscenarios.py")


_LIST = D + "every class has its own list, its pair and a ladder it can climb ("
_m(DEFS, 'if one.reach ~= "one" then has.gift = true end', "has.gift = true",
   "a buff for one target at a time is a buff for everybody", _LIST + "mainline)")
_m(DEFS, 'if one.reach == "anyone" then has.open = true end', "has.open = true",
   "a warrior is asked to buff passers-by", _LIST + "camelot)")
_m(DEFS, "cure = function(has) return has.cure end,", "cure = function() return true end,",
   "everybody is asked to cure", _LIST + "camelot)")
_m(DEFS, "for _, key in ipairs(keys) do\n		if not about[key] then return \"guest\" end\n	end\n", "",
   "a class has its pair without the buffs it is about", D + "the goals go by what the class has (mainline PRIEST call_guest)")
_m(DEFS, "vanilla = 6, tbc = 7", "vanilla = 7, tbc = 7", "Classic Era asks for a class the faction has not",
   _LIST + "vanilla)")
_m(DEFS, "if not (one.talent or one.otherRace) then\n", "if not one.otherRace then\n", "a collection asks for a talent's buff",
   D + "the goals go by what the class has (vanilla PALADIN call_paladin)")
_m(DEFS, 'return has.families > 1 and has.calling ~= "paladin" end', "return has.families > 1 end",
   "a paladin is paid twice for his blessings", D + "the goals go by what the class has (camelot PALADIN gifts)")
_m(DEFS, 'return has.wide == "raid" and { 3, 5, 10 } or { 2, 4 } end', "return { 3, 5, 10 } end",
   "a party's cast is asked to reach ten", D + "the goals go by what the class has (vanilla PRIEST banner)")
_m(DEFS, "math.max(at, FIRST_RANK, out[i - 1].at + RANK_STEP)", "math.max(at, out[i - 1].at + RANK_STEP)",
   "the second rank of a small list is a few points away", _LIST + "camelot)")
_m(DEFS, "for i = 1, tier do points = points + row[i + 3 - goals] end", "for i = 1, tier do points = points + row[i] end",
   "two goals are worth the first two", _LIST + "camelot)")
_m(DEFS, "math.max(0, math.min(tonumber(st.earned[def.id]) or 0, #def.goals))", "tonumber(st.earned[def.id]) or 0",
   "a goal past the last is read", D + "what was earned stays on the board when its module is gone")
_m(DEFS, "return TierOf(st, def) > 0 or def.applies == true", "return def.applies == true",
   "what was earned leaves the board with its module", D + "what was earned stays on the board when its module is gone")
_m(RULES, "out.rank = math.max(out.rank, math.min(tonumber(st.bestRank) or 1, #out.ladder))\n", "",
   "a module that comes takes the rank down",
   D + "a module that comes adds its achievements, and the rank never drops for it")
_m(RULES, 'api:RegisterCallback("ModuleLoaded", OnModule, A)\n', "", "a module that comes adds nothing to earn",
   D + "a module that comes adds its achievements, and the rank never drops for it")
