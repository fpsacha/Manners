# Mutations for hunt 38's finds in the code the looks share:
# tests/scenarios/hunt38-shared.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts back the mistake
# the hunt fixed and names the scenario that has to object.


def _m(file, old, new, label, **kw):
    kw.setdefault("script", "runscenarios.py")
    mutate(file, old, new, "hunt38-shared: " + label, **kw)


# --- a look on a ground of its own says so ----------------------------------

# Twice over: the ground it writes for the shared text code as it is styled, and
# inkOnDark, which counts only where a look has not written one. Undone together,
# on the earlier art (the painting writes its own ground after it).
_m("Looks/Ribbon.lua",
   "\tkit.ink.light = true\n\tkit.ink.lo, kit.ink.hi = CLOTH_LUM, CLOTH_LUM\n",
   "\tself.inkOnDark = nil\n",
   "Ribbon leaves its name and its list to a pale panel colour's legibility",
   expect="hunt38-shared: ribbon writes the same ink")

# --- a toggle that does nothing is greyed ------------------------------------

_m("Looks/Looks.lua",
   "Looks.roundAlways = { toast = true, ribbon = true, letter = true, archmage = true, lightbringer = true, fel = true, wild = true, frost = true, warchief = true, gearworks = true, ebon = true }",
   "Looks.roundAlways = { letter = true, archmage = true, lightbringer = true, fel = true, wild = true, frost = true, warchief = true, gearworks = true, ebon = true }",
   "the round icon toggle live on the Ribbon's medallion",
   expect="hunt38-shared: the round icon toggle is off where the icon is always round")

# --- the chip is judged by the room this count needs ---------------------------

_m("Prompt/Text.lua",
   "\tif S.activeLook then on = S.activeLook:Chip(on) and true or false end\n"
   "\t-- No chip over a name with no room left beside it, on any look.\n"
   "\tif on and fit.width - fit.textX - fit.chipRoom < MIN_ROOM then\n"
   "\t\ton = false\n"
   "\t\tR.countText:SetText(\"\")\n"
   "\t\tif S.activeLook then S.activeLook:Chip(false) end\n"
   "\tend\n"
   "\tif not S.activeLook then R.countChip:SetShown(on) end\n",
   "\t-- No chip over a name with no room left beside it, on any look.\n"
   "\tif on and fit.width - fit.textX - fit.chipRoom < MIN_ROOM then\n"
   "\t\ton = false\n"
   "\t\tR.countText:SetText(\"\")\n"
   "\tend\n"
   "\tif S.activeLook then\n"
   "\t\ton = S.activeLook:Chip(on) and true or false\n"
   "\telse\n"
   "\t\tR.countChip:SetShown(on)\n"
   "\tend\n",
   "the room check reads the last count's room before the look has worked out this one's",
   expect="hunt38-shared: a one-digit count has its chip after a three-digit one")

# The shared line setter holds a line to the ground the look wrote (ink) and not
# to the panel's colour, for the name and the list (Leather's own mutation holds
# the name; this holds the list, and Ribbon's, as well). The flag it asks first
# doubles that, so both go: every line judged by the panel's colour again.
_m("Prompt/Text.lua",
   "\tif not ink.light and look and (look.inkOnDark or (fs == R.subText and look.subOnDark)) then\n",
   "\tif look and look.inkOnDark then\n"
   "\t\tink.lo = Luminance(unpackColor(ns.db.profile.prompt.bgColor, { 0.04, 0.04, 0.06, 1 }))\n"
   "\t\tink.hi, ink.light, ink.codes = ink.lo, ink.lo < 0.18, {}\n"
   "\tend\n"
   "\tif not ink.light and look and (fs == R.subText and look.subOnDark) then\n",
   "the line setter ignores a look's own dark ground for the name and the list",
   expect="hunt38-shared: leather writes the same ink")
