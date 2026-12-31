# The hall round the options window's pages: tests/scenarios/window-hall.lua. Run by
# tests/selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "window-hall: "
HALL = "Options/Window/WindowHall.lua"
RAIL = "Options/Window/WindowRail.lua"
CHROME = "Options/Window/WindowChrome.lua"
PAGE = "Options/Window/WindowPage.lua"
SEARCH = "Options/Window/WindowSearch.lua"
WIDGETS = "Options/Window/Widgets.lua"
PLATES = "Options/Window/WidgetsPlates.lua"


def _m(file, old, new, label, expect):
    mutate(file, old, new, P + label, expect=P + expect, script=S)


MEASURES = "two sets of measures and none between, and the page stops at 1160"
_m(HALL, "UI.HEIGHT >= 860 and UI.WIDTH >= 1200 and TALL", "UI.HEIGHT >= 860 and TALL",
   "a high narrow window has the tall measures", MEASURES)
_m(HALL, "\treturn math.min(UI.PAGE_MOST, UI.WIDTH - m.rail - m.x - m.right)\n",
   "\treturn UI.WIDTH - m.rail - m.x - m.right\n",
   "the page goes on as wide as the window", MEASURES)

EDGE = "the name, its line, the headings, the folds and the rows of a page start at one edge"
_m(PAGE, "\t\tsec.title:SetPoint(\"LEFT\", child, \"TOPLEFT\", ox + PAD_LEFT, middle)\n",
   "\t\tsec.title:SetPoint(\"LEFT\", child, \"TOPLEFT\", ox + PAD_LEFT + 4, middle)\n",
   "a heading starts four in", EDGE)
_m(CHROME, "\tline:SetPoint(\"TOPLEFT\", header.frame, \"TOPLEFT\", m.x + 1,",
   "\tline:SetPoint(\"TOPLEFT\", header.frame, \"TOPLEFT\", m.x + 6,",
   "the line under the name starts six in", EDGE)

RAILED = "the pages of the open section stand under it, the one in view in gold, and nothing moves but them"
_m(RAIL, "\tlocal c = id == UI.page and C.gold or C.nav\n", "\tlocal c = C.nav\n",
   "the page in view is not marked in the rail", RAILED)
_m(RAIL, "\t\t\tmost = math.max(most, high)\n",
   "\t\t\tif sec == UI.SectionOf(UI.page) then most = high end\n",
   "the rail stands another way under every section", RAILED)

WORD = "a live word that has no room gives way to a shorter one, and is never cut"
_m(RAIL, "\t\tif UI.TextWidth(b.sub) > room and less then ns.WindowWidgets.SetName(b.sub, less) end\n", "",
   "the shorter word is never said", WORD)
_m(RAIL, "\t\tb.sub:SetShown(UI.TextWidth(b.sub) <= room)\n", "",
   "a word with no room is cut", WORD)

LINKS = "a page that scrolls has a link to each of its headings, Home and a page that fits have none"
_m(CHROME, "\tif UI.page == \"general\" or UI.Searching()", "\tif UI.Searching()",
   "Home has links", LINKS)
_m(CHROME, "\t\tlocal fits = i >= jumps.at and not more and x + b:GetWidth() <= room\n",
   "\t\tlocal fits = i >= jumps.at and not more and x <= room\n",
   "the last link runs into the caret", LINKS)
_m("Options/Window/Window.lua", "\tif not UI.JumpsStale() then return end\n", "\tif true then return end\n",
   "the links are the page's before it was laid", LINKS)

LED = "a link scrolls to its heading, opens its fold and washes it, and hides nothing"
_m(PAGE, "\tUI.ScrollTo((sec.y or sec.top or 0) - 6)\n", "",
   "a link scrolls nowhere", LED)
_m(PAGE, "\tif sec.fold and not UI.SectionOpen(sec) then\n\t\tUI.State().open[sec.key] = true\n",
   "\tif sec.fold and not UI.SectionOpen(sec) then\n",
   "a link leaves its fold shut", LED)
_m(PAGE, "\t\t\tif i == 12 then wash:Hide() end\n", "",
   "the wash of a heading stays", LED)

COUNT = "the foot counts the ribbons, shows those settings alone, and gives the page back"
_m(PAGE, "\treturn UI.IsChanged(path, item) or UI.Differs(path, item)\n", "\treturn UI.Differs(path, item) and item.def.type ~= \"toggle\"\n",
   "a changed switch is no changed setting", COUNT)
_m(PAGE, "\t\te.visible = e.shown and (not UI.changedOnly or UI.changedOnly ~= sec.page or UI.EntryChanged(e))\n",
   "\t\te.visible = e.shown\n",
   "the button shows the whole page", COUNT)
_m(CHROME, "UI.ShowChangedHere(UI.changedOnly ~= UI.page)", "UI.ShowChangedHere(true)",
   "a second press does not give the page back", COUNT)

RESET = "a changed row offers Reset under the pointer, says what it was, and puts back that setting alone"
_m(WIDGETS, "\t\tb:SetPoint(\"RIGHT\", row.frame, \"TOPRIGHT\", -((row.controlW or 32) + 8), -(row.markY or MARK_Y))\n",
   "\t\tb:SetPoint(\"RIGHT\", row.frame, \"TOPRIGHT\", 0, -(row.markY or MARK_Y))\n",
   "Reset lies on the control", RESET)
_m(WIDGETS, "\t\tif row.reset then row.reset:Hide() end\n", "",
   "Reset stays once the setting is back", RESET)
_m(WIDGETS, "said = want == true and ns.L[\"on\"] or ns.L[\"off\"]", "said = want == true and ns.L[\"off\"] or ns.L[\"on\"]",
   "the tooltip says what it is, not what it was", RESET)

ALL = "What I changed lists what every page counts, and a new profile's own answers are not in it"
_m(PAGE, "or SETS_OTHERS[path] then return false end", "then return false end",
   "a choice that sets others is counted with them", ALL)
_m(SEARCH, "\tsearch.changed = { list = UI.AllChanged() }\n", "\tsearch.changed = { list = {} }\n",
   "What I changed is empty", ALL)

NEWS = "what is new is gold on Home until it was opened once, and leads to it"
_m(CHROME, "\t\tUI.State().newsSeen = Newest()\n", "",
   "what is new is gold for good", NEWS)
_m(CHROME, "local fresh = UI.page == \"general\" and ", "local fresh = ",
   "what is new is gold on every page", NEWS)

STRIP = "what holds the prompt back is said at the foot, with its button, and the page ends over it"
_m("Options/Window/Window.lua", "\tUI.FOOTER = m.foot + UI.PaintStrip()\n", "\tUI.PaintStrip()\n\tUI.FOOTER = m.foot\n",
   "the foot has no room for what holds the prompt", STRIP)

NAMES = "a class's colour is lifted until its people's names can be read, on the timber and on the cloth"
_m(PLATES, "\t\tif W.Contrast(out, ground) >= 4.5 then break end\n", "\t\tif step > 1 then break end\n",
   "a death knight's name is too dark to read", NAMES)
_m(PLATES, "\tground = ground or T.panel\n", "\tground = T.panel\n",
   "a name on the cloth is measured against the timber", NAMES)

REACH = "every setting drawn can be led to, in either view, and is in view then"
_m(PAGE, "\tif w.sec.fold then UI.State().open[w.sec.key] = true end\n", "",
   "the search leaves the fold it leads to shut", REACH)
_m(PAGE, "\tUI.ScrollTo(e.y + (down or 0) - 30)\n", "",
   "the search does not scroll to what it found", REACH)

mutate("Options/Window/Window.lua", "view.range > 0 and not UI.Searching())", "view.range > 0)",
       P + "the page's scroll bar stays beside the results",
       expect="window: search results take the page, the first marked", script=S)
_m(RAIL, "\treturn room, two and m.kid + 18 or m.kid\n", "\treturn room, m.kid\n",
   "a long name of a page has one line for two",
   "a page's name too long for the rail has two lines, and what is under it moves down")
