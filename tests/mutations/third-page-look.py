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
_m(PAINT, "math.min(asked, most) / math.min(30, most)", "asked / 30",
   "an icon held down by a small prompt drawn small in its socket", ICON)

# ------------------------------------------------ the cards' pictures
mutate("tools/make_look_previews.py", "    if painted_reach(snap):\n        height, dx, dy = painted_frame(snap) or (VIEW[1], 0, 0)\n    else:\n",
       "    if snap.get(\"look\") not in FRAMES and painted_reach(snap):\n        height, dx, dy = painted_frame(snap) or (VIEW[1], 0, 0)\n    else:\n",
       P + "a painted look's picture cut by the view its earlier art had",
       expect="theme-picker: the pictures were drawn from the looks as they are now", script=S)

# ------------------------------------------------ what a look says of itself
LOOKS = "Looks/Looks.lua"
LOOK = "Options/Look.lua"
LAYOUT = "Options/Window/Layout.lua"
STAGE = "Options/Window/WidgetsStage.lua"
WPAGE = "Options/Window/WindowPage.lua"
CURE = "Modules/Combat/CureFight.lua"
TAKES = "the looks said to take the panel colour are the ones that draw it"
_m(LOOKS, "leather = true, forge = true, ribbon = \"list\" }", "leather = true, forge = true, ribbon = \"list\", toast = true }",
   "Toast is said to take the panel colour", TAKES)
_m(LOOKS, "\tif tints == \"list\" then return p.showQueue == true end\n", "\tif tints == \"list\" then return true end\n",
   "Ribbon is said to take the panel colour with no list to wear it", TAKES)
AWAY = "Framed takes the panel colour and draws no key where its painting does not fit"
_m(LOOKS, "\tif Looks.EarlierShown(key) or Looks.PutAway(key) then return true end\n", "\tif Looks.EarlierShown(key) then return true end\n",
   "Panel colour is greyed on a Framed prompt that draws it", AWAY)
_m(LOOKS, "\t\tor not (Looks.EarlierShown(key) or Looks.PutAway(key))) then return true end\n", "\t\tor not Looks.EarlierShown(key)) then return true end\n",
   "a key is offered where the painting that has its keycap is put away", AWAY)
ONE = "a look with one place for the reason's colour is said to have one"
_m(LOOKS, "local ONE_ACCENT = { toast = \"ring\", forge = \"line\" }\n", "local ONE_ACCENT = { forge = \"line\" }\n",
   "Toast is offered a stripe it never draws", ONE)
_m(LOOKS, "not Looks.EarlierShown(key) and ONE_PAINTED[look.key] or nil\n", "ONE_PAINTED[look.key] or nil\n",
   "Leather's earlier art is said to have one place", ONE)
_m(LOOKS, "Looks.NEW = {}\n", "Looks.NEW = { firemage = true }\n",
   "Fire Mage is marked New in a later release", "New marks only looks the newest notes name")

# ------------------------------------------------ the page
GREY = "a colour the look does not take is greyed, with why, and never lost"
_m(LOOK, "\t\t\t\tdisabled = function() return not ns.Looks.TakesPanelColour(P().style, P()) end,\n",
   "\t\t\t\tdisabled = function() return P().style == \"minimal\" end,\n",
   "Panel colour is live where nothing takes it", GREY)
_m(LAYOUT, "\t\t\tif key == \"minimal\" or not ns.Looks.HasEarlierArt(key) or", "\t\t\tif key == \"minimal\" or",
   "a look with no earlier art points at Earlier art", GREY)
PLACE = "Put the colour on offers a look's one place and None, and keeps what was picked"
_m(LOOK, "\t\t\t\t\tif ns.Looks.AccentKind(P().style) then return { \"icon\", \"off\" } end\n", "",
   "Priest is offered a stripe", PLACE)
_m(LOOK, "\t\t\t\t\tif value == \"icon\" and ns.Looks.AccentKind(P().style) and P().accentMode ~= \"off\" then return end\n", "",
   "picking the one place writes over the stripe picked for another look", PLACE)
_m(STAGE, "\t\tif kind then mode = kind == \"line\" and \"line\" or \"icon\" end\n", "",
   "the page says a stripe that is not there", PLACE)
_m(STAGE, "\t\t\t\tlocal share = p.accentMode == \"off\" and 0 or REASON_SHARE\n", "\t\t\t\tlocal share = 0\n",
   "the preview's words never take the reason's colour", PLACE)
RING = "the preview draws a round ring round a round icon, and four lines round a square one"
_m(STAGE, "\t\tMarks(pic, key, box.round == true, size, r, gr, b)\n", "\t\tMarks(pic, key, false, size, r, gr, b)\n",
   "a square is drawn round a round icon", RING)
_m(STAGE, "\t\tpic.ringRound:SetSize(size / RING_AT, size / RING_AT)\n", "\t\tpic.ringRound:SetSize(size, size)\n",
   "the ring's line lies inside the icon", RING)
SIZE = "the preview follows Width, Height, Icon size and the key, as the prompt does"
_m(STAGE, "\tlocal g = Painted.Layout(d, W0 * k, H0 * k, size * k)\n", "\tlocal g = Painted.Layout(d, CARD_W * k, CARD_H * k, size * k)\n",
   "the preview ignores Width and Height", SIZE)
_m(STAGE, "ns.Looks.Painted.IconSize(p, g, fill, look and look.IconSize ~= nil,\n\t\t\t\tlook and look.paintedIconMost)\n", "2 * g.socketR * fill\n",
   "the preview ignores Icon size", SIZE)
_m(STAGE, "\tbar.keycap:SetShown(text ~= nil)\n", "\tbar.keycap:SetShown(true)\n",
   "the preview draws a keycap with no key bound", SIZE)
_m(STAGE, "\tlocal any = math.min(math.max(wanted, SAMPLE_MIN / W), TALL / (H * REACH))\n", "\tlocal any = math.max(wanted, SAMPLE_MIN / W)\n",
   "a tall prompt's preview takes the page", SIZE)
_m(STAGE, "\treturn k, any, k < scale - 0.01\n", "\treturn k, any, k < wanted - 0.01\n",
   "a sample larger than the prompt is said to be drawn smaller", SIZE)
FITS = "the preview shows the earlier art where the prompt puts the painting away"
_m(STAGE, "\tif ns.Looks.EarlierShown(key) or ns.Looks.PutAway(key) then return nil end\n", "\tif ns.Looks.EarlierShown(key) then return nil end\n",
   "the preview keeps a painting the prompt has put away", FITS)
_m(STAGE, "\tif ns.Looks.PutAway(key) then file, at, spec = ns.Looks.PreviewEarlier(key) end\n", "",
   "the preview wears the painting's own card where the prompt draws the earlier art", FITS)
_m(STAGE, "\tlocal card = p.classicArt == true or ns.Looks.PutAway(\"framed\") or ns.Looks.PutAway(\"minimal\")\n",
   "\tlocal card = p.classicArt == true\n",
   "a small prompt's earlier picture hangs out of the room kept for it", FITS)
for _locale in ("enUS", "deDE"):
    TIP = "the tooltip tab's sample stays in its box and its well (%s)" % _locale
    _m(STAGE, "\t\tfs:SetWidth(width - 12)\n", "\t\tfs:SetWidth(width + 40)\n",
       "the tooltip's words run out of its box, " + _locale, TIP)
_m(STAGE, "(listH > 0 and listH + 6 or 0), PaintTip(s, room, pw)) + 2 * PAD\n", "(listH > 0 and listH + 6 or 0), PaintTip(s, room, pw) * 0) + 2 * PAD\n",
   "a tall tooltip hangs out of the well", "the tooltip tab's sample stays in its box and its well (enUS)")
QUEUE = "the Waiting list tab opens with others waiting, in the order they are offered"
_m(STAGE, "\t\tstate.before, state.situation = state.situation, \"queue\"\n", "\t\tstate.before = nil\n",
   "the Waiting list tab opens on nobody waiting", QUEUE)
_m(STAGE, "\t-- Picked, so it stays when the Waiting list tab is left.\n\tstate.before = nil\n", "",
   "a moment picked on the Waiting list tab goes back", QUEUE)
_m(STAGE, "\t{ \"Lysa Fen\", \"PRIEST\", \"asked\" },\n\t{ \"Gwen Hollow\", \"PALADIN\", \"group\" },\n\t{ \"Brannoc Vale\", \"WARRIOR\", \"nearby\" },\n",
   "\t{ \"Gwen Hollow\", \"PALADIN\", \"group\" },\n\t{ \"Brannoc Vale\", \"WARRIOR\", \"nearby\" },\n\t{ \"Lysa Fen\", \"PRIEST\", \"asked\" },\n",
   "a passer-by is listed over somebody who asked", QUEUE)
TWICE = "a tab of one card does not say its name twice"
_m(WPAGE, "\treturn sub ~= nil and UI.Plain(UI.SubLabel(sub)) == UI.Plain(SectionText(sec))\n", "\treturn false\n",
   "the tab's name again on its one card", TWICE)
_m(WPAGE, "\treturn sub ~= nil and UI.Plain(UI.SubLabel(sub)) == UI.Plain(SectionText(sec))\n", "\treturn sub ~= nil\n",
   "every card on the page loses its title", TWICE)
FRAME = "Frame round the icon is greyed on Minimal's painting, and live where it draws one"
_m(LOOK, "\t\t\t\t\treturn dress and dress.Wanted ~= nil and dress:Wanted(p) or false\n", "\t\t\t\t\treturn false\n",
   "Frame round the icon is live on the painted Minimal", FRAME)
_m(LAYOUT, "\t\t[\"appearance.gryphons\"] = function() return ns.db.profile.prompt.style == \"glass\" end,\n", "",
   "search offers the gryphons on every look", "search says to switch Earlier art on for the gryphons, on Glass alone")

# ------------------------------------------------ the cure's two buttons
PALADIN = "a paladin's second cure button has its switch and its key on the page"
_m(LOOK, "\t\treturn (select(2, ns.CureFight.Pair()))\n", "\t\tlocal l = ns.CureFightSpells() return l and l[2] or nil\n",
   "the second button's controls go by the kinds of debuff, not by the cures picked", PALADIN)
KEYS = "the cure's key names the spell it casts, and there is no second key with Shift set to Nothing"
_m(CURE, "\tlocal first = index == 2 and b or a or b or c\n", "\tlocal first = ns.CureFightSpells()[1]\n",
   "the cure's key names the class's first cure, not the one picked", KEYS)
_m(CURE, "\treturn a, a ~= nil and b ~= a and b or nil\n", "\treturn a, ns.CureFightSpells()[2]\n",
   "a second key for a button that is not there", KEYS)
