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

_m("Leather", "self.brandLit = cx, up, up\n", "self.brandLit = cx, up, false\n",
   "nothing rises off the arrowhead when somebody else waits", "leather keeps its landing")

# ------------------------------------------------ the first paint after a verdict
mutate("Prompt/Paint.lua", "\tself:OutcomeLive()\n\n\tSetLine(R.nameText, self:RenderPrimary(entry, extra))\n",
       "\n\tSetLine(R.nameText, self:RenderPrimary(entry, extra))\n",
       T + "the count jumps into the key's place as a verdict ends",
       expect=T + "frost has its key and its count back in place", script=S)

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

# ------------------------------------------------ the words' room on the painting
for _file in _TEN:
    _look = _file.lower()
    # (Warchief's painting of December 2026 has room for the name beside either tag.)
    if _file != "Warchief":
        _m(_file, "\t\t\tif ns.Looks.Painted.On(self) then least, pad = 1.2, 8 end\n", "",
           _look + "'s count is a wide tag again", _look + " says how many wait")
    _m(_file, "\tif glyph and not kit.fit.drawn[fs] and (kit.TextWidth(fs) or 0) > room + 0.5 then\n", "\tif false then\n",
       _look + "'s mark cuts the reason of a refusal", _look + " says why a buff was refused")
    _m(_file, "\tself.glyphOn, self.markless = kind ~= \"sent\", nil\n", "\tself.glyphOn = kind ~= \"sent\"\n",
       _look + "'s mark stays away after one long reason", _look + " says why a buff was refused")
    _m(_file, "\tif ns.Looks.Painted.On(self) and self.paintedArt.keyFits == false then return nil end\n", "",
       _look + "'s key stays where its keycap stepped aside", _look + " gives the name the keycap's place")
for _file in ("Ebon", "Fel", "Frost", "Gearworks", "Lightbringer", "Stormcaller", "Warchief", "Wild"):
    _look = _file.lower()
    if _file != "Warchief":
        _m(_file, "\tif ns.Looks.Painted.On(self) then base = math.max(7, math.floor(base * 0.8 + 0.5)) end\n", "",
           _look + "'s count gives way to a name that would fit beside it", _look + " says how many wait")
    _m(_file, "-(self.chipRight or self.chipInset), self.chipDy or ", "-self.chipInset, self.chipDy or ",
       _look + "'s count stands left of an empty place", _look + " gives an empty keycap's place")
    _m(_file, "\tlocal inset = math.max(right, self.lineFloor or self.chipInset or 18)\n",
       "\tlocal inset = math.max(right, self.chipInset or 18)\n",
       _look + "'s words stop at an empty place", _look + " gives an empty keycap's place")
_m("Forge", "-self.chipRight, self.chipDy)\n", "-self.chipInset, 0)\n",
   "the forge's count stands left of an empty place", "forge gives an empty keycap's place")
_m("Archmage", "Painted.On(self) and -3 or 3\n", "Painted.On(self) and 9 or 3\n",
   "archmage's count beside its key asks too much of the name", "archmage says how many wait")
_m("Forge", "\t\tkeyUp = (ns.Looks.Painted.On(self) and not self.keyWide) or self:NameFits(self.keyRoom)\n",
   "\t\tkeyUp = self:NameFits(self.keyRoom)\n",
   "a long name takes the letter off the forge's keycap", "forge never shows an empty keycap")
_m("Forge", "\tself.keyAside = key ~= nil and not keyUp\n", "",
   "the forge's keycap stands blank where its label found no room", "forge never shows an empty keycap")

# ------------------------------------------------ the refusal's red
for _file, _what in (("Gearworks", "dialHot"), ("Lightbringer", "raysHot"), ("Warchief", "brandHot")):
    _m(_file, "\tif not self.gutterAnim:IsPlaying() then Colour(self.%s, fr, fg, fb) end\n" % _what,
       "\tColour(self.%s, fr, fg, fb)\n" % _what,
       _file.lower() + "'s refusal blinks in the next person's colour", _file.lower() + " flashes red for a refusal")
    _m(_file, "\tif f then Colour(self.%s, f[1], f[2], f[3]) end\n" % _what, "",
       _file.lower() + " lands in the red of the refusal before it", _file.lower() + " flashes red for a refusal")
_m("Archmage", "\tif not self.refusal[1]:IsPlaying() then\n", "\tif true then\n",
   "archmage's refusal blinks in the next person's colour", "archmage flashes red for a refusal")
_m("Archmage", "\tif f then\n\t\tfor _, t in ipairs(self.sparks)", "\tif false then\n\t\tfor _, t in ipairs(self.sparks)",
   "archmage lands in the red of the refusal before it", "archmage flashes red for a refusal")

# ------------------------------------------------ the lists, and Gearworks' window
_m("Ebon", "\tself.rowX = math.max(g.textX, self.listX0 + self.bead + 9)\n", "\tself.rowX = math.max(g.textX, self.listX0 + self.bead + 5)\n",
   "ebon's lozenges on the plate's edge", "ebon keeps its list's marks off the frame")
_m("Frost", "self.listX0 + 9 + (self.sub + 2) / 2 + 6)\n", "self.listX0 + 17)\n",
   "frost's crystals on the sheet's icy rim", "frost keeps its list's marks off the frame")
_m("Lightbringer", "self.listX0 + 9 + (self.sub + 3) / 2 + ListRim(full))\n", "self.listX0 + 17)\n",
   "lightbringer's gems on the silver rim", "lightbringer keeps its list's marks off the frame (over")
_m("Lightbringer", "\tif ns.Looks.Painted.On(self) then depth = depth + math.max(0, ListRim(depth) - 3) end\n", "",
   "lightbringer's last gem on the gold line", "lightbringer keeps its list's marks off the frame (under")
_m("Fel", "local LIST_FLOW = 0.3\n", "local LIST_FLOW = 0.7\n",
   "fel's fire runs bright through the list's names", "fel keeps its fire low")
_m("Gearworks", "\tself.nameY = self.block / 2 - p.fontSize / 2 + dy\n", "\tself.nameY = self.nameY + dy\n",
   "gearworks writes the name on the brass", "gearworks writes in its window")

# ------------------------------------------------ the Hunter's painted tag
# Retired: "the hunter's painting does not hang for the words": the new painting's well is long enough as it is.
_m("Leather", "\t\tif ns.Looks.Painted.On(self) then fit.least[kit.name] = math.max(7, math.floor(p.fontSize * 0.8 + 0.5)) end\n", "",
   "the hunter's serif stops shrinking at its own size", "leather writes a name with a surname whole")
_m("Leather", "self.ringInset, self.baseInset, self.chipRight = inset, inset, inset\n", "self.ringInset, self.baseInset, self.chipRight = inset, inset, 0\n",
   "the hunter's count lies on the keycap", "leather keeps its count in the well")
_m("Leather", "cx, up = g.right - PAINT.headX * u, true\n", "cx, up = g.right - PAINT.headX * u, self.countMode == nil\n",
   "the arrowhead goes cold beside the count", "leather keeps its count in the well")
# The plus is Prompt's, for every look (Prompt/Paint.lua).
mutate("Prompt/Paint.lua", "\tR.countText:SetText(showCount and \"+\" .. extra or \"\")\n",
       "\tR.countText:SetText(showCount and tostring(extra) or \"\")\n",
       T + "the hunter's count is a bare number", expect=T + "leather keeps its count in the well", script=S)
_m("Leather", "\tif out then\n\t\tlocal ink = kit.ink\n", "\tif false then\n\t\tlocal ink = kit.ink\n",
   "the hunter's verdicts are all in the reason's cream", "leather writes each verdict")
_m("Leather", "\tself.keyText:SetAlpha((on and not ns.Looks.Painted.On(self)) and TEXT_COMBAT or 1)\n",
   "\tself.keyText:SetAlpha(on and TEXT_COMBAT or 1)\n",
   "the hunter's key fades in a fight", "leather keeps the key's letter clear")
