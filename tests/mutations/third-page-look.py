# The third pass over Prompt look: every fault put back has to be caught by the
# scenario of tests/scenarios/third-page-look.lua that names it (or, where it says so,
# by the older scenario that has held that thing all along).
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "third-page-look: "
PANEL = "Prompt/Panel.lua"
TEXT = "Prompt/Text.lua"
PAINT = "Looks/Painted.lua"


def _m(file, old, new, label, expect):
    mutate(file, old, new, P + label, expect=P + expect, script=S)


# ------------------------------------------------ the prompt itself
LINES = "a taller prompt keeps its two lines together in its middle"
_m(TEXT, "\tfit.lineInset = math.max(8, math.floor(", "\tfit.lineInset = math.min(8, math.floor(",
   "the lines held to the prompt's edges at any height", LINES)
_m(TEXT, "\t\tR.subText:SetPoint(\"BOTTOMLEFT\", left, fit.lineInset + (fit.lineBottom or 0))\n",
   "\t\tR.subText:SetPoint(\"BOTTOMLEFT\", left, 8 + (fit.lineBottom or 0))\n",
   "the reason line left at the foot of a tall prompt", LINES)
ICON = "Icon size sizes the icon on Framed and Minimal, and a small prompt still fills its socket"
_m(PANEL, "\t\tfunction Framed:Socket(p, g)\n\t\t\tlocal size = Painted.IconSize(p, g, ICON_FILL)\n",
   "\t\tfunction Framed:Socket(p, g)\n\t\t\tlocal size = 2 * g.socketR * ICON_FILL\n",
   "Icon size does nothing on Framed", ICON)
_m(PANEL, "\t\tfunction Minimal:Socket(p, g)\n\t\t\tlocal size = Painted.IconSize(p, g, ICON_FILL)\n",
   "\t\tfunction Minimal:Socket(p, g)\n\t\t\tlocal size = 2 * g.socketR * ICON_FILL\n",
   "Icon size does nothing on Minimal", ICON)
_m(PAINT, "asked / math.min(30, ns.IconCeiling(p))", "asked / 30",
   "an icon held down by a small prompt drawn small in its socket", ICON)

# ------------------------------------------------ the cards' pictures
mutate("tools/make_look_previews.py", "    if painted_reach(snap):\n        height, dx, dy = painted_frame(snap) or (VIEW[1], 0, 0)\n    else:\n",
       "    if snap.get(\"look\") not in FRAMES and painted_reach(snap):\n        height, dx, dy = painted_frame(snap) or (VIEW[1], 0, 0)\n    else:\n",
       P + "a painted look's picture cut by the view its earlier art had",
       expect="theme-picker: the pictures were drawn from the looks as they are now", script=S)
