# Mutations for the options window's look (.agents/context/DESIGN.md): the
# palette and sizes in Window.lua and Widgets.lua, the header, rail, folds and
# switch in WindowChrome.lua, WindowPage.lua and Widgets.lua, Ctrl F in
# WindowSearch.lua, what a reset names in Advanced.lua. Caught by
# tests/scenarios/window-style.lua.

S = "runscenarios.py"
COLOURS = "window-style: the window wears the design's colours, gold only for selection"
FRAME = "window-style: the frame is 1100 x 720 with a 54 header, a 216 rail and 28 insets"
TYPE = "window-style: a page title is 24, a section 18, a label 14 and an explanation 13"
SWITCH = "window-style: a switch row is 34 high at least, its words left and its track right"
HEADER = "window-style: the header says the class and the profile, and has Snooze, the switch and Close"
RAIL = "window-style: every rail row is 29 high at least, and a module's switch says Reload while it waits"
FOLD = "window-style: a fold has a caret, its title in ink and a summary at the right"
CTRLF = "window-style: Ctrl F puts the cursor in Find a setting and no other key is taken"
RESET = "window-style: a page's reset names what it puts back"
RESULT = "window-style: a search result naming a spell of yours wears its icon"
GREYS = "window-style: the model's quiet grey and yellow are the window's lighter grey and ink"

mutate("Options/Window/Window.lua",
       "\twin = { 0.129, 0.122, 0.102, 1 },\n",
       "\twin = { 0.059, 0.059, 0.075, 0.97 },\n",
       "window-style: the old blue-black ground",
       expect=COLOURS, script=S)

mutate("Options/Window/Widgets.lua",
       "\tgold = { 0.937, 0.776, 0.424 },\n\tgoldSoft",
       "\tgold = { 1, 0.82, 0 },\n\tgoldSoft",
       "window-style: the widgets' gold is Blizzard yellow again",
       expect=COLOURS, script=S)

mutate("Options/Window/Window.lua",
       "UI.ICON = \"Interface\\\\AddOns\\\\Manners\\\\Textures\\\\Manners64\"\n",
       "UI.ICON = \"Interface\\\\AddOns\\\\Manners\\\\Textures\\\\Manners64\"\nUI.Dress = {}\n",
       "window-style: the gilt decoration comes back",
       expect=COLOURS, script=S)

mutate("Options/Window/Window.lua",
       "UI.HEADER, UI.FOOTER, UI.SIDEBAR = 54, 34, 216\n",
       "UI.HEADER, UI.FOOTER, UI.SIDEBAR = 44, 34, 216\n",
       "window-style: the header is 44 high",
       expect=FRAME, script=S)

mutate("Options/Window/Window.lua",
       "UI.HEADER, UI.FOOTER, UI.SIDEBAR = 54, 34, 216\n",
       "UI.HEADER, UI.FOOTER, UI.SIDEBAR = 54, 34, 176\n",
       "window-style: the rail is 176 wide",
       expect=FRAME, script=S)

mutate("Options/Window/WindowPage.lua",
       "local PAD_LEFT, PAD_RIGHT, PAD_TOP, PAD_BOTTOM = 28, 28, 18, 28\n",
       "local PAD_LEFT, PAD_RIGHT, PAD_TOP, PAD_BOTTOM = 18, 28, 18, 28\n",
       "window-style: the page's left inset is 18",
       expect=FRAME, script=S)

mutate("Options/Window/WindowPage.lua",
       "\tm.title = UI.Text(child, 24, C.ink)\n",
       "\tm.title = UI.Text(child, 20, C.ink)\n",
       "window-style: the page title is 20",
       expect=TYPE, script=S)

mutate("Options/Window/WindowPage.lua",
       "\tsec.title = UI.Text(child, GameFontNormalLarge, C.ink)\n",
       "\tsec.title = UI.Text(child, GameFontNormal, C.ink)\n",
       "window-style: a section title is 14",
       expect=TYPE, script=S)

mutate("Options/Window/Widgets.lua",
       "\t\tGameFontNormalLarge = 18, GameFontNormal = 14, GameFontHighlight = 14, GameFontDisable = 14,\n",
       "\t\tGameFontNormalLarge = 18, GameFontNormal = 14, GameFontHighlight = 12, GameFontDisable = 14,\n",
       "window-style: a label is 12",
       expect=TYPE, script=S)

mutate("Options/Window/Widgets.lua",
       "\t\tlocal h = math.max(row.compact and 28 or ROW_MIN, textH + 14)\n",
       "\t\tlocal h = math.max(row.compact and 28 or 24, textH + 4)\n",
       "window-style: a switch row is 24 high",
       expect=SWITCH, script=S)

mutate("Options/Window/Widgets.lua",
       "\tbox.word:SetText(on and ns.L[\"On\"] or ns.L[\"Off\"])\n",
       "\tbox.word:SetText(\"\")\n",
       "window-style: a switch says neither On nor Off",
       expect=SWITCH, script=S)

mutate("Options/Window/Widgets.lua",
       "\t\trow.box = W.Switch(hit)\n\t\trow.box:SetPoint(\"RIGHT\", hit, \"RIGHT\", 0, 0)\n",
       "\t\trow.box = W.Switch(hit)\n\t\trow.box:SetPoint(\"LEFT\", hit, \"LEFT\", 0, 0)\n",
       "window-style: a switch's track at the left of its words",
       expect=SWITCH, script=S)

mutate("Options/Window/WindowChrome.lua",
       "(name .. \" \\194\\183 \")",
       "(name .. \" - \")",
       "window-style: the class and the profile parted by a dash",
       expect=HEADER, script=S)

mutate("Options/Window/Widgets.lua",
       "\t\trow.box.word:SetShown(not row.wordless)\n",
       "\t\trow.box.word:SetShown(true)\n",
       "window-style: the master switch says On twice",
       expect=HEADER, script=S)

mutate("Options/Window/WindowChrome.lua",
       "\tlocal height = math.max(compact and 29 or RAIL_ROW, text + (compact and 6 or 10))\n",
       "\tlocal height = math.max(compact and 20 or 22, text + (compact and 4 or 4))\n",
       "window-style: a rail row is 22 high",
       expect=RAIL, script=S)

mutate("Options/Window/WindowPage.lua",
       "\tb.summary:SetText(FoldSummary(sec))\n",
       "\tb.summary:SetText(\"\")\n",
       "window-style: a fold says nothing at its right",
       expect=FOLD, script=S)

mutate("Options/Window/WindowPage.lua",
       "\tb.label = UI.Text(b, GameFontNormal, C.ink)\n",
       "\tb.label = UI.Text(b, GameFontNormal, C.gold)\n",
       "window-style: a fold's title in gold",
       expect=FOLD, script=S)

mutate("Options/Window/WindowSearch.lua",
       "\t\tif take then UI.FocusSearch() elseif shut then UI.CloseResults() end\n",
       "\t\tif shut then UI.CloseResults() end\n",
       "window-style: Ctrl F does nothing",
       expect=CTRLF, script=S)

mutate("Options/Window/WindowSearch.lua",
       "\t\tif self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(not (take or shut)) end\n",
       "\t\tif self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(false) end\n",
       "window-style: every key the window hears is held back from the game",
       expect=CTRLF, script=S)

mutate("Options/Window/Window.lua",
       "\tif UI.frame then UI.frame:EnableKeyboard(false) end\n",
       "",
       "window-style: the shut window keeps the keyboard",
       expect=CTRLF, script=S)

mutate("Options/Advanced.lua",
       "\t\t\t\t\tif not scope then return true end\n",
       "\t\t\t\t\tif scope then return true end\n",
       "window-style: a reset names nothing",
       expect=RESET, script=S)

mutate("Options/Advanced.lua",
       "\treturn page and page.title or nil\n",
       "\tif pageId == \"who\" then return L[\"Buffs I give\"] .. \", \" .. L[\"People\"] end\n"
       "\treturn page and page.title or nil\n",
       "window-style: Buffs I give's reset says it puts People back",
       expect=RESET, script=S)

mutate("Options/Window/WindowSearch.lua",
       "\tb.icon:SetShown(icon ~= nil)\n",
       "\tb.icon:SetShown(false)\n",
       "window-style: a result naming a spell has no icon",
       expect=RESULT, script=S)

mutate("Options/Window/Bind.lua",
       "return (value:gsub(\"|cff808080\", \"|cffb3aa99\"):gsub(\"|cffffd100\", \"|cfff3ede1\"))",
       "return (value:gsub(\"|cffffd100\", \"|cfff3ede1\"))",
       "window-style: the dark grey stays 4.2:1",
       expect=GREYS, script=S)

mutate("Options/Window/Bind.lua",
       "return (value:gsub(\"|cff808080\", \"|cffb3aa99\"):gsub(\"|cffffd100\", \"|cfff3ede1\"))",
       "return (value:gsub(\"|cff808080\", \"|cffb3aa99\"))",
       "window-style: Blizzard yellow stays in a label",
       expect=GREYS, script=S)

CLASSES = "window-style: a choice that is a class wears that class's icon"

mutate("Options/Window/WidgetsChoice.lua",
       "\t\t\t\t\thit.icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])\n",
       "\t\t\t\t\thit.icon:SetTexCoord(0, 1, 0, 1)\n",
       "window-style: a class wears the whole class sheet",
       expect=CLASSES, script=S)

mutate("Options/Window/WidgetsChoice.lua",
       "\t\t\tlocal icon = coords and \"Interface\\\\GLUES\\\\CHARACTERCREATE\\\\UI-CharacterCreate-Classes\" or W.SpellIcon(v[2])\n",
       "\t\t\tlocal icon = W.SpellIcon(v[2])\n",
       "window-style: a class wears no icon",
       expect=CLASSES, script=S)

mutate("Options/Window/WindowPage.lua",
       "\treturn e.layout.match or (e.kind == \"select\" and \"section\") or nil\n",
       "\treturn e.layout.match\n",
       "window-style: a dropdown is as wide as its own choices only",
       expect="window-style: the dropdowns of one section share a width, so their left edges line up", script=S)

mutate("Options/Window/WindowPage.lua",
       "\t\tcard.face:SetPoint(\"TOPLEFT\", card, \"TOPLEFT\", 0, -FOLD_H)\n\t\tcard:Show()\n",
       "\t\tcard.face:SetPoint(\"TOPLEFT\", card, \"TOPLEFT\", 0, -FOLD_H)\n",
       "window-style: a fold's panel is never shown",
       expect="window-style: a fold stands on a panel from its row to under its last row", script=S)

mutate("Options/Window/Widgets.lua",
       "\tif painted and was ~= on and box.track:IsVisible() then\n",
       "\tif false then\n",
       "window-style: a switch never slides",
       expect="window-style: a clicked switch slides to its new side and rests there", script=S)

mutate("Options/Window/Window.lua",
       "\tif view.scrollY ~= from and view.scroll:IsVisible() then\n",
       "\tif false then\n",
       "window-style: the wheel never glides",
       expect="window-style: the wheel takes the page there at once and what is drawn glides after it", script=S)

mutate("Options/Window/WindowSearch.lua",
       "if InCombatLockdown() or not f:IsShown() then return end",
       "if not f:IsShown() then return end",
       "player reports: opening the options writes protected keyboard propagation",
       expect="window-style: opening options in a fight", script=S)

mutate("Options/Window/WindowSearch.lua",
       "local function Keys(self, key)\n\t\tif InCombatLockdown() then return end",
       "local function Keys(self, key)",
       "player reports: Ctrl F writes protected keyboard propagation",
       expect="window-style: opening options in a fight", script=S)
