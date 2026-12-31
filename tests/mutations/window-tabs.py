# Tabs, panels and small icons of the options window: tests/scenarios/window-tabs.lua. Run by
# tests/selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "window-tabs: "
FLOW = "Options/Window/WindowFlow.lua"
CHROME = "Options/Window/WindowChrome.lua"
PAGE = "Options/Window/WindowPage.lua"
HALL = "Options/Window/WindowHall.lua"
WIDGETS = "Options/Window/Widgets.lua"
DIAG = "Options/Window/WidgetsDiag.lua"


def _m(file, old, new, label, expect):
    mutate(file, old, new, P + label, expect=P + expect, script=S)


ONE = "a page of several parts has a tab for each and shows one at a time, a page of one has none"
_m(PAGE, "sec.away = sec.tab ~= nil and sec.tab ~= m.tab or nil", "sec.away = nil", "every part stays on the page", ONE)
_m(PAGE, "m.page.whole or m.page.hero or alone or m.fits or #list < 2", "m.page.hero or alone or m.fits or #list < 1", "a page of one part has a tab", ONE)
_m(CHROME, "\t\tb.part, b.on = part, part == chosen\n", "\t\tb.part, b.on = part, i == 1\n", "the first tab always looks chosen", ONE)
_m("Options/Window/Window.lua", "\tif not UI.TabsStale() then return false end\n", "\tif true then return false end\n",
   "the tabs are the page's before it was laid", ONE)

FITS = "a page that stands in the window whole has no tabs, and none come under the hand until the window is another size"
_m(PAGE, "\tm.fits = spare + UI.HEADER - UI.header.base >= 0\n", "\tm.fits = false\n", "a page has tabs whatever room there is", FITS)
_m(PAGE, "\tif m.fitFor == size or m.page.whole", "\tif m.page.whole", "a page turns into tabs under the pointer", FITS)
_m("Options/Window/Window.lua", "\tif was ~= id or not UI.Shown() then UI.Model(id).fitFor = nil end\n", "", "a page opened again is as it was measured first", FITS)
FEET = "two panels side by side end on one line, and a page that fits never scrolls"
_m(FLOW, "\t\t\tif last and last.panel then last.panel.foot = #rows end\n", "", "the shorter of two panels ends where its rows do", FEET)
_m(FLOW, "\treturn top + (rows.least or 0) + PANEL_FOOT\n", "\treturn top + (rows.least or 0) - 90\n", "a page a little too long is said to fit", FEET)
_m(FLOW, "local STRETCH = 170\n", "local STRETCH = 1700\n", "a panel is stretched however little is in it", FEET)
USUAL = "a new player's window opens at a size most pages stand in, and at less on a small screen"
_m("Options/Window/Window.lua", "UI.USUAL = { 1240, 980, 0.86 }\n", "UI.USUAL = { 1100, 720, 0.86 }\n", "a new window is at its least", USUAL)
_m("Options/Window/Window.lua", "/ UI.scale * UI.USUAL[3])))", "/ UI.scale)))", "a new window covers a small screen", USUAL)
BOX = "what the cards on Fight are set to is a panel with its name in the bar, as high as the picture beside it"
_m("Modules/Combat/FightPage.lua", "\t\trow.panel:SetSize(width - wide - s.gap, high)\n", "\t\trow.panel:SetSize(width - wide - s.gap, high - 90)\n", "the panel on Fight ends over its buttons", BOX)
_m("Modules/Combat/FightPage.lua", "\tMost = function() local s = Measures().stage return s.high + s.more end,\n", "", "the picture on Fight never grows", BOX)
_m("Modules/Combat/FightPage.lua", "\t\tif more > 0 then foot, at = LayPanel(more) end\n", "\t\tif row.fill then foot, at = LayPanel(14) high = math.max(high, foot) end\n", "the rows beside the picture grow past its foot", BOX)
CHAT = "Chat and minimap is opened on Home where there is room, and painted again"
_m(FLOW, "\t\tsec.under = sec.under or {}\n", "\t\tsec.under = { box = sec.under }\n", "an opened fold of Home throws at the second paint", CHAT)

KEPT = "the tab chosen is remembered for the session, and a press on another shows that part from its top"
_m(PAGE, "\tUI.session.tabs[UI.page] = key\n\tUI.view.scrollY = 0\n", "\tUI.session.tabs[UI.page] = key\n", "another tab is opened half way down", KEPT)
_m("Options/Window/Window.lua", "\tif was and was ~= id then UI.HidePage(was) end\n\t-- ...and ends", "\tif was and was ~= id then UI.HidePage(was) UI.session.tabs = {} end\n\t-- ...and ends",
   "a page left forgets its tab", KEPT)

LEADS = "what leads to a setting or a part opens its tab, and the changed settings alone have none"
_m(PAGE, "\tUI.Model(w.page).want = w.sec\n", "", "the search finds a setting and leaves it under its tab", LEADS)
_m(PAGE, "m.page.whole or m.page.hero or alone or", "m.page.whole or m.page.hero or", "the changed settings are parted by tabs", LEADS)

_m("Options/Window/Window.lua", "\tUI.PaintPage(\"reflow\")\nend\n", "end\n", "a page goes by the room its head left before", LEADS)

PART = "words that lead to a part choose its tab, open its fold and wash its heading, which is itself again in a moment"
_m(PAGE, "\tm.want = sec\n", "", "words that lead to a part leave its tab shut", PART)
_m(PAGE, "\tif sec.fold and not UI.SectionOpen(sec) then UI.State().open[sec.key] = true end\n\tUI.view.scrollY = 0\n", "\tUI.State().open[sec.key] = sec.fold and false\n\tUI.view.scrollY = 0\n",
   "words that lead to a fold leave it shut", PART)
_m(PAGE, "\t\t\tif i == 12 then wash:Hide() end\n", "", "the wash of a heading stays", PART)

ALL = "every setting a page has is shown under one of its tabs, for every class, in the full view and the simple"
_m(PAGE, "\tif finer then list[#list + 1] = finer end\n", "", "the folds of a page have no tab", ALL)

WIDE = "too many tabs for the width go sideways, none is cut, and the chosen one is in view"
_m(CHROME, "\twhile not tabs.list[now].fits and tabs.at ~= now do\n", "\twhile false do\n", "the chosen tab is out of view", WIDE)
_m(CHROME, "\t\tlocal fits = i >= tabs.at and not more and x + b:GetWidth() <= room\n", "\t\tlocal fits = i >= tabs.at and not more and x <= room\n",
   "the last tab runs off the page", WIDE)

PANEL = "a section is a panel round its rows with its name in a bar, and what belongs to a setting hangs on a line"
_m(FLOW, "\t\tLayBox(p)\n", "", "the sections have no panels", PANEL)
_m(FLOW, "\tif p then p.bar = tall end\n", "", "the panels have no bar", PANEL)
_m(FLOW, "math.min(p.top or y, y), math.max(p.bottom or 0, at[cell.to + 1])", "math.min(p.top or y, y), p.bottom or at[cell.to + 1]", "a panel ends after its first row", PANEL)
_m(FLOW, "\t\t\tThread(e, Level(e), 0, high)\n", "", "what belongs to a setting hangs on no line", PANEL)

SMALL = "icons are small, and a choice stands at the right end of its label on the same line"
_m(HALL, "row = 38, rowMost = 48, fold = 44, foldMost = 58, foldIcon = 26,", "row = 38, rowMost = 48, fold = 44, foldMost = 58, foldIcon = 46,", "the icons of a list are large", SMALL)
_m(HALL, "icon = 30, kid = 24, footRow = 36,", "icon = 46, kid = 24, footRow = 36,", "the icons of the rail are large", SMALL)
_m(WIDGETS, "or words > one * 3 + 6)", "or words > one + 4)", "two lines of words push the choice under them", SMALL)

NOW = "Right now is a block of its own, a line for each thing with its name in one column"
_m(DIAG, "\t\t\tlocal x = r.named and names + NOW_GAP or 0\n", "\t\t\tlocal x = r.named and math.ceil(W.Measure(r.name)) + NOW_GAP or 0\n", "what they say does not line up", NOW)
