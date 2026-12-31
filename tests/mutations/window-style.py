# Mutations for the options window's look (.agents/context/DESIGN.md): the
# palette and sizes in Window.lua and Widgets.lua, the header, rail, folds and
# switch in WindowChrome.lua, WindowPage.lua and Widgets.lua, Ctrl F in
# WindowSearch.lua, what a reset names in Advanced.lua. Caught by
# tests/scenarios/window-style.lua.

S = "runscenarios.py"
COLOURS = "window-style: the window wears the design's colours, gold only for selection"
FRAME = "window-style: the frame is 1100 x 720 with a 54 header, an 86 rail, a 204 list and 28 insets"
TYPE = "window-style: a page title is 32, a section 18, a label 14 and an explanation 13"
SWITCH = "window-style: a switch row is 36 high at least, its words left and its track right"
HEADER = "window-style: the header says the class and the profile, and has Snooze, the switch and Close"
RAIL = "window-style: every rail row is 29 high at least, and a module's switch says Reload while it waits"
FOLD = "window-style: a fold has a caret, its title in ink and a summary at the right"
CTRLF = "window-style: Ctrl F puts the cursor in Find a setting and no other key is taken"
RESET = "window-style: a page's reset names what it puts back"
RESULT = "window-style: a search result naming a spell of yours wears its icon"
GREYS = "window-style: the model's quiet grey and yellow are the window's lighter grey and ink"

mutate('Options/Window/Widgets.lua',
       '\tpanel = { 0.141, 0.102, 0.114, 1 },',
       '\tpanel = { 0.055, 0.078, 0.133, 1 },',
       "window-style: the old blue-black ground",
       expect="window-style: the window wears the design's colours: warm timber, one gold, a dull amber for on", script=S)

mutate("Options/Window/Widgets.lua",
       '\tgold = { 0.925, 0.741, 0.471 },\n\tgoldSoft',
       '\tgold = { 1, 0.82, 0 },\n\tgoldSoft',
       "window-style: the widgets' gold is Blizzard yellow again",
       expect="window-style: the window wears the design's colours: warm timber, one gold, a dull amber for on", script=S)


mutate('Options/Window/WindowHall.lua',
       'rail = 208, head = 102,',
       'rail = 208, head = 92,',
       'window-style: the head is 92 high',
       expect='window-style: the frame is 1100 x 720 with a rail of 208', script=S)

mutate('Options/Window/WindowHall.lua',
       'rail = 208, head = 102,',
       'rail = 176, head = 102,',
       'window-style: the rail is 176 wide',
       expect='window-style: the frame is 1100 x 720 with a rail of 208', script=S)

mutate('Options/Window/WindowHall.lua',
       'foot = 42, x = 24,',
       'foot = 42, x = 18,',
       "window-style: the page's left inset is 18",
       expect='window-style: the frame is 1100 x 720 with a rail of 208', script=S)

mutate('Options/Window/WindowHall.lua',
       '\ttitle = 36,',
       '\ttitle = 20,',
       "window-style: the page title is 20",
       expect='window-style: a page is named in 36, a heading 23, a label 17 and an explanation 16', script=S)

mutate('Options/Window/Widgets.lua',
       'GameFontNormalLarge = 23,',
       'GameFontNormalLarge = 17,',
       'window-style: a heading is 17',
       expect='window-style: a page is named in 36, a heading 23, a label 17 and an explanation 16', script=S)

mutate("Options/Window/Widgets.lua",
       'GameFontNormal = 17, GameFontHighlight = 17,',
       'GameFontNormal = 17, GameFontHighlight = 14,',
       "window-style: a label is 12",
       expect='window-style: a page is named in 36, a heading 23, a label 17 and an explanation 16', script=S)

mutate('Options/Window/WindowHall.lua',
       'row = 36, rowMost = 40,',
       'row = 24, rowMost = 40,',
       "window-style: a switch row is 24 high",
       expect='window-style: a switch row is 36 high at least, its words left and its track right', script=S)


mutate("Options/Window/Widgets.lua",
       "\t\trow.box = W.Switch(hit)\n\t\trow.box:SetPoint(\"RIGHT\", hit, \"RIGHT\", 0, 0)\n",
       "\t\trow.box = W.Switch(hit)\n\t\trow.box:SetPoint(\"LEFT\", hit, \"LEFT\", 0, 0)\n",
       "window-style: a switch's track at the left of its words",
       expect=SWITCH, script=S)


mutate('Options/Window/WindowChrome.lua',
       '\t\t\tright = right - w - 18\n\t\tend\n\tend\n\n\tlocal anySnooze',
       '\t\tend\n\tend\n\n\tlocal anySnooze',
       'window-style: Snooze lies on the master switch',
       expect='window-style: the head has Snooze, the master switch and the cross at its right', script=S)

mutate('Options/Window/WindowHall.lua',
       'nav = 180,\n\ticon = 36, kid = 24,',
       'nav = 180,\n\ticon = 36, kid = 20,',
       'window-style: a page in the rail is 20 high',
       expect='window-style: every row of the rail is a target 24 high at least', script=S)

mutate('Options/Window/WindowFlow.lua',
       '\tb.summary:SetText(says)\n',
       '\tb.summary:SetText("")\n',
       "window-style: a fold says nothing at its right",
       expect=FOLD, script=S)

mutate('Options/Window/WindowFlow.lua',
       '\tb.label = W.Text(b, T.fonts.label, T.ink)\n',
       '\tb.label = W.Text(b, T.fonts.label, T.gold)\n',
       "window-style: a fold's title in gold",
       expect=FOLD, script=S)

mutate("Options/Window/WindowSearch.lua",
       '\t\tif take then UI.FocusSearch() elseif shut and',
       '\t\tif shut and',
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
       "[\"808080\"] = HINT, ",
       "",
       "window-style: the dark grey stays 4.2:1",
       expect=GREYS, script=S)

mutate("Options/Window/Bind.lua",
       "\tffd100 = INK, e6c45e",
       "\te6c45e",
       "window-style: Blizzard yellow stays in a label",
       expect=GREYS, script=S)

CLASSES = "window-style: a choice that is a class wears that class's icon"

mutate("Options/Window/WidgetsChoice.lua",
       '\t\t\thit.icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])\n',
       '\t\t\thit.icon:SetTexCoord(0, 1, 0, 1)\n',
       "window-style: a class wears the whole class sheet",
       expect=CLASSES, script=S)

mutate("Options/Window/WidgetsChoice.lua",
       'coords and "Interface\\\\GLUES\\\\CHARACTERCREATE\\\\UI-CharacterCreate-Classes" or W.SpellIcon(name)',
       'W.SpellIcon(name)',
       "window-style: a class wears no icon",
       expect=CLASSES, script=S)

mutate('Options/Window/WindowFlow.lua',
       '\t\tif tag and e.row then e.row.matchField = widest[tag] end\n',
       '\t\tif e.layout.match and e.row then e.row.matchField = widest[tag] end\n',
       "window-style: a dropdown is as wide as its own choices only",
       expect="window-style: the dropdowns of one section share a width, so their left edges line up", script=S)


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

mutate("Options/Window/Bind.lua",
       "e6c45e = INK, ",
       "",
       "window-style: the state of the buff order in yellow",
       expect="window-style: the model's quiet grey and yellow are the window's lighter grey and ink", script=S)
