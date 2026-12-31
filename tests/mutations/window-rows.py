# Mutations for how a page of the options window lies (Options/Window/WindowFlow.lua and the
# row of Widgets.lua). Caught by tests/scenarios/window-rows.lua and widgets.lua.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "window-rows: "
FLOW = "Options/Window/WindowFlow.lua"
PAGE = "Options/Window/WindowPage.lua"
CHOICE = "Options/Window/WidgetsChoice.lua"
WIDGETS = "Options/Window/Widgets.lua"


def _m(file, old, new, label, expect):
    mutate(file, old, new, P + label, expect=P + expect, script=S)


# ------------------------------------------------ shared rows
SHARED = "a row at the left and the one beside it are equally high and stand at one height"
_m(FLOW, "\t\t\tPut(e, x + dx, y, w - dx, row:Layout(w - dx))\n", "\t\t\trow.fill = nil\n\t\t\tPut(e, x + dx, y, w - dx, row:Layout(w - dx))\n",
   "a row is as high as its own words", SHARED)
LIES = "no part of a page lies on another, nor leaves the page's width"
_m(FLOW, "\t\t\t\trow.h = math.max(row.h, cell.h / spans)\n", "\t\t\t\trow.h = cell.h / spans\n",
   "the half laid last says how high a row is", LIES)
_m(FLOW, "\treturn math.ceil(cell.h / W.LINE)\n", "\treturn 1\n",
   "a tall thing makes the row beside it as tall", "a tall thing stands beside several rows, which keep their own height")

# ------------------------------------------------ a section alone
ALONE = "a section alone deals its rows over both halves, and no choice is parted from its switch"
_m(FLOW, "\tlocal cut = UI.ColumnBreaks(heights, 2)[2] or #blocks + 1\n", "\tlocal cut = #blocks + 1\n",
   "a section alone keeps to the left half", ALONE)
_m(FLOW, "unit.level <= least and unit.kind ~= \"description\" then", "unit.kind ~= \"description\" then",
   "a choice is parted from its switch", ALONE)

# ------------------------------------------------ the page fills
FILLS = "what the window has over goes to the rows, then the room over the headings, and the rest stays at the foot"
_m(FLOW, "\tFill(room - top - PANEL_FOOT)\n", "", "the rows never grow", FILLS)
_m(FLOW, "math.min(1, room / want), 0\n", "1, 0\n", "the rows grow past the window's foot", FILLS)
_m(FLOW, "local ORDER = { \"row\", \"card\", \"gap\" }\n", "local ORDER = { \"row\", \"card\" }\n",
   "the headings never get more room", FILLS)
_m("Options/Window/Window.lua", "\tUI.PaintPage(\"reflow\")\nend\n", "\tUI.SetContentHeight(UI.view.content)\nend\n",
   "a page whose links went does not fill their room", FILLS)
CARDS = "picture cards grow after the rows, to their most"
_m("Options/Window/WidgetsCards.lua", "\tMost = function(row) return (row.item.layout or {}).most or MOST end,\n", "", "the cards never grow", CARDS)
_m("Options/Window/WidgetsCards.lua", "Most = function(row) return (row.item.layout or {}).most or MOST end,", "Most = function(row) return ((row.item.layout or {}).most or MOST) + 100 end,", "the cards grow without end", CARDS)

# ------------------------------------------------ folds
FOLDS = "folds stand two by two under one heading, and one that is opened takes the page's width"
_m(FLOW, "\t\t\tif waiting then\n", "\t\t\tif false then\n", "the folds stand one under the other", FOLDS)
_m(FLOW, "\t\t\tBand(In(p, Of(sec, { FoldCell(sec, wide - 2 * PAD, p) })))\n", "\t\t\tBand(In(p, Of(sec, { FoldCell(sec, half - 2 * PAD, p) })))\n", "an open fold is half a page wide", FOLDS)
_m(FLOW, "\t\tBand({ TitleCell(caption, wide) })\n", "", "the folds have no heading", FOLDS)
RIBBON = "a shut fold with changes has one ribbon that counts them, and none once it is open"
_m(FLOW, "b.dot:SetShown(b.count > 0 and not UI.SectionOpen(sec))", "b.dot:SetShown(b.count > 0)", "an open fold keeps its ribbon", RIBBON)
_m(PAGE, "\t\tsec.changes = UI.SectionChanges(sec)\n", "", "a fold does not know what was changed in it", RIBBON)

# ------------------------------------------------ an off part
OFF = "a part that is off shows what it would do, with its switch in its heading"
_m(PAGE, "\tsec.isOff = sec.visible and", "\tsec.isOff = false and", "an off part shows nothing", OFF)
_m(FLOW, "\tlocal room = head and width - math.max(W.SWITCH_W, head.row.link and head.row:NaturalWidth() or 0) - 16 or width\n", "\tlocal room = width\n",
   "the hairline runs through the switch in a heading", OFF)
_m(FLOW, "f.says:SetWidth(math.min(W.NOTE_W, w - left - (beside and bw + 24 or 0)))", "f.says:SetWidth(w - left)",
   "the sentence of an off part runs into its button", OFF)
_m(WIDGETS, "\t\tfs:SetShown(not row.bare)\n", "", "a switch in a heading says its name beside it", OFF)

# ------------------------------------------------ a warning
WARN = "a warning has the game's sign, and the button that mends it at the end of its words"
_m(FLOW, "\t\t\tlocal mended = e.layout.warn and", "\t\t\tlocal mended = false and", "a warning's button stands under it", WARN)
_m("Options/Window/Layout.lua", "[\"who.strangersPlatesNote\"] = { warn = true }, ", "", "a warning reads as any other note", WARN)

# ------------------------------------------------ the pointer
POINT = "the pointer anywhere on a row washes it, and a changed one offers its Reset before the control"
_m(CHOICE, "\t\trow.textX = 0\n\t\tW.RowTarget(row)\n", "\t\trow.textX = 0\n", "only a dropdown's field answers the pointer", POINT)
_m(WIDGETS, "-((row.controlW or 32) + 8)", "-8", "Reset lies on the control", POINT)
_m(CHOICE, "\treturn list ~= nil and list.screen:IsShown() or cover ~= nil and cover:IsShown()\n",
   "\treturn list ~= nil and list.screen:IsShown()\n",
   "Escape goes past an open list of ticks", "Escape puts an open list of ticks away and leaves the window")

HELD = "a switch another setting holds off is drawn off whatever is saved, with the reason under its words; a fight changes nothing of how it looks"
_m(WIDGETS, "== true and not held, row.off)", "== true, row.off)", "a switch held off is drawn as it is saved", HELD)
_m(WIDGETS, "row.off and not InCombatLockdown() and W.OffNote(row) ~= nil", "row.off and W.OffNote(row) ~= nil",
   "a fight draws every switch off", HELD)

# ------------------------------------------------ lists of ticks
TICKS = "widgets: a longer list of ticks is behind a field that says how many, and stays open for the next"
mutate(CHOICE, "\tif chosen == row.count then return ns.L[\"All %d\"]:format(chosen) end\n", "",
       P + "a list with all of it ticked only counts", expect=TICKS, script=S)
mutate(CHOICE, "TICK_AIR + math.floor((i - 1) / rows) * w,", "TICK_AIR,",
       P + "the columns of a list of ticks lie on each other", expect=TICKS, script=S)
mutate(CHOICE, "\tif ticking then ticking.ticks:Hide() end\n", "",
       P + "a list of ticks is never put away", expect=TICKS, script=S)
mutate(CHOICE, "-(n - i) * PILL_STEP, -row.controlY)", "-(n - i) * PILL_W, -row.controlY)",
       P + "the pills touch each other", expect="widgets: a row of pills ticks and unticks one group", script=S)
