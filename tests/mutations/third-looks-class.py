# The third pass of 22 December 2026, the eleven class looks: every fault put back has
# to be caught by the scenario that names it (tests/scenarios/third-looks-class.lua).
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
T = "third-looks-class: "


def _m(file, old, new, label, expect, **kw):
    mutate("Looks/" + file + ".lua", old, new, T + label, expect=T + expect, script=S, **kw)


_VERDICT = " and not (self.outcomeOn or self.kit.OutcomeLive())"
_TEN = ("Archmage", "Ebon", "Fel", "Forge", "Frost", "Gearworks", "Lightbringer", "Stormcaller", "Warchief", "Wild")

# ------------------------------------------------ the arrival and a verdict
_m("Frost", "\t\tif full and self.rimeOK" + _VERDICT, "\t\tif full and self.rimeOK",
   "frost puts its landing out for the next favour", "frost keeps its landing")
_m("Wild", "\t\tif full and self.vineOK" + _VERDICT, "\t\tif full and self.vineOK",
   "wild puts its landing out for the next favour", "wild keeps its landing")
_m("Forge", "\t\tif full" + _VERDICT + " then PlayAll(self.arrive) end\n", "\t\tif full then PlayAll(self.arrive) end\n",
   "the forge's heat rises over its landing", "forge keeps its landing")
_m("Leather", "\t\tif not (self.outcomeOn or self.kit.OutcomeLive()) then\n", "\t\tif not self.outcomeOn then\n",
   "the tag swings in over its landing", "leather keeps its landing")
_m("Frost", "\tif was and self.shedded and self.owed then\n", "\tif false then\n",
   "the next one owed has a rime without its snowflakes", "frost has its flakes back")
_m("Wild", "\tif was and self.shedded and self.owed then\n", "\tif false then\n",
   "the next one owed has a vine without its blossoms", "wild has its blossoms back")

# ------------------------------------------------ the light held after a verdict
for _file in _TEN:
    _m(_file, "\t\telseif not self.calm[1]:IsPlaying() then\n", "\t\telseif false then\n",
       _file.lower() + " stays dark on Calm after a verdict", _file.lower() + " on Calm lights up again")
    if _file not in ("Stormcaller", "Warchief"):
        _m(_file, "\tStopAll(self.calm)\n\tStopAll(self.once)\n\tself:HoldPulse()\n",
           "\tself:HoldPulse()\n\tStopAll(self.calm)\n\tStopAll(self.once)\n",
           _file.lower() + "'s fade, cut short by a verdict, leaves its light on", _file.lower() + " on Calm lights up again")
_m("Stormcaller", "\tif self.pulseSpent then\n\t\tself:HoldPulse(true)\n",
   "\tif self.pulseSpent then\n\t\tif self.pulse[1]:IsPlaying() then self:HoldPulse(true) end\n",
   "the storm stays dim on Full after a cast nobody confirmed", "stormcaller on Full holds its light again")

# ------------------------------------------------ the greeting and a verdict
for _file in _TEN:
    _m(_file, "\tif self.kit.OutcomeLive() then return end\n\tself.greeted = name\n", "\tself.greeted = name\n",
       _file.lower() + " greets the next face over the verdict", _file.lower() + " greets the next face after the verdict")

# ------------------------------------------------ the breath behind a refusal
for _file in ("Ebon", "Fel", "Frost", "Stormcaller", "Wild"):
    _m(_file, "\tif isNew then self.pulseSpent, self.calmLit = nil, nil end\n",
       "\tif isNew and not self.refused then self.pulseSpent, self.calmLit = nil, nil end\n",
       _file.lower() + " holds its breath for the next favour behind a refusal", _file.lower() + " breathes for the next person owed")

# ------------------------------------------------ the prompt down
for _file in ("Archmage", "Forge", "Lightbringer"):
    _m(_file, "self.kit.FullEffects() and self.kit.button:IsShown()\n", "self.kit.FullEffects()\n",
       _file.lower() + " runs on under a prompt that is down", _file.lower() + " runs nothing under a prompt that is down")
    _m(_file, "\tif self.active then self:Idle() end\nend\n", "end\n",
       _file.lower() + " never hears the prompt go down", _file.lower() + " runs nothing under a prompt that is down")
