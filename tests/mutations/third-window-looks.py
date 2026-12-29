# The options window's looks, third pass (22 December 2026): each fault put back has to
# be caught by the scenario that names it (tests/scenarios/third-window-looks.lua, and
# window-style.lua for the greys).
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "third-window-looks: "
WINDOW, CHROME, PAGE = "Options/Window/Window.lua", "Options/Window/WindowChrome.lua", "Options/Window/WindowPage.lua"
WIDGETS, CHOICE, ENTRY = "Options/Window/Widgets.lua", "Options/Window/WidgetsChoice.lua", "Options/Window/WidgetsEntry.lua"

# ------------------------------------------------ the screen
FIT = P + "the window is whole on a screen smaller than itself"
mutate(WINDOW, "\tif sw < 200 or sh < 200 then return 1 end\n", "\tif true then return 1 end\n",
       P + "the window stays larger than a small screen", expect=FIT, script=S)
mutate(WINDOW, "(tonumber(w) or 0) / UI.scale, (tonumber(h) or 0) / UI.scale\n", "tonumber(w) or 0, tonumber(h) or 0\n",
       P + "the grip's limit forgets the window's scale",
       expect=P + "the window follows the game's Text Size", script=S)
TEXT = P + "the window follows the game's Text Size"
mutate(WINDOW, "tonumber(GetCVar(\"userFontScale\")) or 1\n", "1 or 1\n",
       P + "the game's Text Size is ignored", expect=TEXT, script=S)
mutate(WINDOW, "math.min(math.max(1, math.min(TEXT_MOST, text)),", "math.min(math.min(TEXT_MOST, text),",
       P + "a small Text Size makes the window smaller", expect=TEXT, script=S)
SCALE = P + "a new UI scale fits the open window and Report a bug to the screen"
mutate("Core.lua", "\tns.Guard(\"options window\", ns.WindowUI.Refit)\n", "",
       P + "a new UI scale leaves the open window as it was", expect=SCALE, script=S)
mutate("Core.lua", "\tns.Guard(\"report a bug\", ns.BugReport.Fit)\n", "",
       P + "a new UI scale leaves Report a bug as it was", expect=SCALE, script=S)
mutate(WINDOW, "s.x * k, s.y * k)\n", "s.x, s.y)\n",
       P + "a new scale moves the window", expect=SCALE, script=S)

# ------------------------------------------------ the menu
MENU = P + "a dropdown's list and Snooze's open under their button"
mutate(CHOICE, "\tW.OpenMenu(field, function(_, root)\n", "\tMenuUtil.CreateContextMenu(field, function(_, root)\n",
       P + "a dropdown's list opens at the pointer", expect=MENU, script=S)
mutate(CHROME, "\tns.WindowWidgets.OpenMenu(button,", "\tMenuUtil.CreateContextMenu(button,",
       P + "Snooze's list opens at the pointer", expect=MENU, script=S)
mutate(CHOICE, "owner:GetWidth() * owner:GetEffectiveScale() / UIParent:GetEffectiveScale()", "owner:GetWidth()",
       P + "the list is wider than a field drawn smaller", expect=MENU, script=S)
mutate(CHOICE, "\t\tand type(AnchorUtil) == \"table\" and AnchorUtil.CreateAnchor) then\n", "\t\t) then\n",
       P + "a client without the pieces has no menu", expect=MENU, script=S)

# ------------------------------------------------ the grip
mutate(WINDOW, "\t\tif UI.Shown() then\n\t\t\tsizedAt = now\n\t\t\tUI.Refresh()\n\t\tend\n",
       "\t\tsizedAt = now\n\t\tif UI.Shown() then UI.Refresh() end\n",
       P + "the size taken while hidden uses up the first paint of a drag",
       expect=P + "the first pull at the grip after opening paints the window in full", script=S)

# ------------------------------------------------ one line
LINE = P + "every control ends at the right edge of its row"
mutate(ENTRY, "\t\tlocal line = W.PlaceLine(row, width, fw, row.box)\n", "\t\tlocal line = nil\n",
       P + "a slider is two rows tall at the left", expect=LINE, script=S)
mutate(ENTRY, "\t\tlocal line = W.PlaceLine(row, width, NUMBER_W + ARROW_W)\n", "\t\tlocal line = nil\n",
       P + "a number's box stands under its words", expect=LINE, script=S)
mutate(ENTRY, "\t\tlocal h = not row.parentRow and W.PlaceLine(", "\t\tlocal h = false and W.PlaceLine(",
       P + "a name's box stands under its words", expect=LINE, script=S)
mutate(CHOICE, "\t\tlocal line = W.PlaceLine(row, width, bw, b)\n", "\t\tlocal line = nil\n",
       P + "the key's box stands under its words", expect=LINE, script=S)
mutate(CHOICE, "\t\tswatch:SetPoint(\"RIGHT\", hit, \"RIGHT\", 0, 0)\n", "\t\tswatch:SetPoint(\"LEFT\", hit, \"LEFT\", 0, 0)\n",
       P + "a colour's swatch is at the left", expect=LINE, script=S)
mutate(WIDGETS, "\tlocal base = math.max(width, row.column or 0)\n", "\tlocal base = width\n",
       P + "an indented field starts a step to the right", expect=LINE, script=S)
COLUMN = P + "in a narrow column a slider and a dropdown start at one place"
mutate(PAGE, "math.max(widest[tag] or 0, e.row.fieldNeed or 0)", "math.max(widest[tag] or 0, e.kind ~= \"range\" and e.row.fieldNeed or 0)",
       P + "the dropdowns are not told what a slider needs", expect=COLUMN, script=S)
mutate("Modules/Combat/Options.lua", "\"appearance.combatActionAlert\", \"appearance.combatActionGlow\"",
       "{ \"appearance.combatActionAlert\", match = \"combatPrompt\" }, \"appearance.combatActionGlow\"",
       P + "How a lit card glows keeps a width of its own", expect=COLUMN, script=S)
mutate(ENTRY, "\t\trow.low:SetShown(line == nil)\n", "\t\trow.low:SetShown(true)\n",
       P + "the rail's ends are written over the row under it",
       expect=P + "words too long for one line stand over their control", script=S)
mutate(WIDGETS, "\trow.lined = x + words + 24 + fw <= width\n", "\trow.lined = true\n",
       P + "long words run into their control",
       expect=P + "words too long for one line stand over their control", script=S)
mutate(ENTRY, " + (row.lined and 7 or 0)\n", "\n",
       P + "a refusal lies on the hairline",
       expect=P + "a refused name says why under its box", script=S)

ROWS = P + "rows stand against each other with one hairline between"
mutate(PAGE, "\treturn lined and y or y + ROW_GAP, lined\n", "\treturn y + ROW_GAP, lined\n",
       P + "a gap after every hairline", expect=ROWS, script=S)
mutate(PAGE, "\treturn above and not lined and y + LINE_GAP or y\n", "\treturn y\n",
       P + "a note against the row over it", expect=ROWS, script=S)
mutate(PAGE, "\t\t\te.row.divides = lines[e.y + e.h] == true\n", "\t\t\te.row.divides = true\n",
       P + "a hairline between a row and its own note", expect=ROWS, script=S)

# ------------------------------------------------ heads
HEAD = P + "a fold's head is the head of any other section"
mutate(PAGE, "\tb.label = UI.Text(b, GameFontNormalLarge, C.ink)\n", "\tb.label = UI.Text(b, GameFontNormal, C.ink)\n",
       P + "a fold's title is smaller than another section's", expect=HEAD, script=S)
mutate(PAGE, "\tb.chevron:SetPoint(\"RIGHT\", b, \"RIGHT\", -8, 0)\n", "\tb.chevron:SetPoint(\"LEFT\", b, \"LEFT\", 6, 0)\n",
       P + "a fold's arrow lies on its icon", expect=HEAD, script=S)
mutate(PAGE, "\ty = y + UI.TextHeight(m.title, 24) + 8\n",
       "\tif m.id == \"profiles\" then m.title:SetPoint(\"TOPLEFT\", UI.view.child, \"TOPLEFT\", PAD_LEFT, -y - 16) end\n"
       "\ty = y + UI.TextHeight(m.title, 24) + 8\n",
       P + "a title jumps from page to page", expect=P + "the title stands at one height on every page", script=S)

# ------------------------------------------------ round the page
RAIL = P + "the sidebar has one inset and one right edge"
mutate(CHROME, "local ICON_X, NAME_X = UI.RAIL_IN - UI.RAIL_ROW_IN, 36\n", "local ICON_X, NAME_X = 10, 36\n",
       P + "the icons stand two in from everything else", expect=RAIL, script=S)
mutate(CHROME, "\tside.title:SetPoint(\"TOPLEFT\", side.frame, \"TOPLEFT\", UI.RAIL_IN,", "\tside.title:SetPoint(\"TOPLEFT\", side.frame, \"TOPLEFT\", UI.RAIL_IN + 2,",
       P + "the section's name is two off the pages", expect=RAIL, script=S)
mutate(CHROME, "\tif bottom and bottom > room then\n", "\tif bottom then\n",
       P + "the usual window's sidebar is squeezed", expect=RAIL, script=S)
mutate(CHROME, "\tmid:SetPoint(\"TOPLEFT\", footer.reset, \"TOPRIGHT\", FOOT_GAP, 0)\n",
       "\tmid:SetPoint(\"TOPLEFT\", footer.links, \"TOPRIGHT\", FOOT_GAP, 0)\n",
       P + "the footer's line is laid over the reset",
       expect=P + "the footer's line stands after the reset", script=S)
EDGE = P + "the tabs' bar reaches the window's edge"
mutate(CHROME, "\"TOPRIGHT\", -1, -top)\n\t\tbar:SetHeight(height)\n", "\"TOPRIGHT\", -12, -top)\n\t\tbar:SetHeight(height)\n",
       P + "a notch at the end of the tabs", expect=EDGE, script=S)
mutate(WINDOW, "view.range or 0 end, UI.ScrollTo, 6, 4)\n", "view.range or 0 end, UI.ScrollTo)\n",
       P + "the scroll bar is six pixels to the mouse", expect=EDGE, script=S)
mutate(WIDGETS, "\tColour(bar._thumb, (bar._hot or bar._grab) and T.inkSoft or T.barThumb)\n",
       "\tColour(bar._thumb, bar._hot and T.inkSoft or T.barThumb)\n",
       P + "a thumb held goes dark", expect=EDGE, script=S)

# ------------------------------------------------ buttons
HIGH = P + "a button is 28 high on a page and 32 in the title bar"
mutate(WIDGETS, "\tb:SetSize(w, b.height or T.control)\n", "\tb:SetSize(w, b.height or 30)\n",
       P + "a button of a height of its own", expect=HIGH, script=S)
mutate(CHROME, "\tclose:SetSize(HEAD_H, HEAD_H)\n", "\tclose:SetSize(34, 34)\n",
       P + "the X is higher than Snooze", expect=HIGH, script=S)
HALF = P + "the half of the report in view is outlined"
mutate("Options/Window/WidgetsDiag.lua", "\t\tW.ChipWash(row.full, 2)\n", "\t\trow.full.primary = true\n\t\trow.full.wash = nil\n",
       P + "Full check-up is a gold button that does nothing", expect=HALF, script=S)

# ------------------------------------------------ the greys
mutate("Options/Window/Bind.lua", "[\"888888\"] = HINT, ", "",
       P + "a page's notes in a grey of their own",
       expect="window-style: the model's quiet grey and yellow are the window's lighter grey and ink", script=S)
