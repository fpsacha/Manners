# The options window's frame, its search, its controls and Diagnostics in the
# third pass of December 2026: every fault put back has to be caught by the
# scenario of tests/scenarios/third-window.lua that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "third-window: "

CHROME = "Options/Window/WindowChrome.lua"
SEARCH = "Options/Window/WindowSearch.lua"
MATCH = "Options/Window/Search.lua"
LAYOUT = "Options/Window/Layout.lua"
WIDGETS = "Options/Window/Widgets.lua"
CHOICE = "Options/Window/WidgetsChoice.lua"
ENTRY = "Options/Window/WidgetsEntry.lua"
STAGE = "Options/Window/WidgetsStage.lua"
WINDOW = "Options/Window/Window.lua"

# ------------------------------------------------------------------ the sidebar
RELOAD = P + "a module waiting for its reload says Reload under its name, not across it"
mutate(CHROME,
       "\t\twaits:ClearAllPoints()\n\t\twaits:SetPoint(\"TOPLEFT\", b.name, \"BOTTOMLEFT\", 0, 0)\n",
       "",
       "third-window: Reload is written across the page's name",
       expect=RELOAD, script=S)
mutate(CHROME,
       "\tif waits then height = math.max(height, lines + (compact and 6 or 8)) end\n",
       "",
       "third-window: the row of a waiting module has no room for its second line",
       expect=RELOAD, script=S)
mutate(CHROME,
       "\tW.TipsWhileOff(sw)\n",
       "",
       "third-window: a greyed module switch has no tooltip",
       expect=P + "in a fight a greyed module switch says why under the mouse", script=S)
mutate(CHROME,
       "\tlocal open = type(util) == \"table\" and util.OpenChat or _G.ChatFrame_OpenChat\n",
       "\tlocal open = _G.ChatFrame_OpenChat\n",
       "third-window: the author's whisper rests on the client's retired name",
       expect=P + "a click on the author's name opens the whisper without the client's retired names", script=S)
mutate(LAYOUT,
       "{ \"diagnostics.now\", \"diagnostics.see\", title = L[\"Check-up\"] },",
       "{ \"diagnostics.now\", \"diagnostics.see\" },",
       "third-window: a tab with no title and no titled section",
       expect=P + "every tab over a page has a name", script=S)

# ------------------------------------------------------------------ the search
mutate(SEARCH,
       "\tif hit.first then where = L[\"Turn on %s first\"]:format(UI.Plain(hit.first)) end\n",
       "\tif hit.first then where = where .. \" -- \" .. L[\"Turn on %s first\"]:format(UI.Plain(hit.first)) end\n",
       "third-window: the way there pushes the switch's name out of the line",
       expect=P + "a result behind a switch names the switch, not the way there", script=S)
WALK = P + "the arrow keys walk the results, and Enter takes the one marked"
mutate(SEARCH,
       "\tbox:SetScript(\"OnArrowPressed\", UI.Guarded(Walked))\n",
       "\tbox:SetScript(\"OnArrowPressed\", function() end)\n",
       "third-window: the arrow keys do nothing in the list",
       expect=WALK, script=S)
mutate(SEARCH,
       "\tlocal b = search.buttons[search.at]\n",
       "\tlocal b = search.buttons[1]\n",
       "third-window: Enter takes the first whatever is marked",
       expect=WALK, script=S)
mutate(SEARCH,
       "\tb:SetScript(\"OnEnter\", function(self) self:SetScript(\"OnUpdate\", PointerOn) end)\n",
       "\tb:SetScript(\"OnEnter\", function(self) self.hover:Show() end)\n",
       "third-window: the pointer leaves the mark where the keys had it",
       expect=WALK, script=S)
mutate(SEARCH,
       "\tif x ~= search.x or y ~= search.y then PointAt(b.number) end\n",
       "\tif x or y then PointAt(b.number) end\n",
       "third-window: a list opened under a resting pointer gives Enter that result",
       expect=WALK, script=S)
mutate(SEARCH,
       "\tsearch.x, search.y = Cursor()\n",
       "",
       "third-window: where the pointer was when the mark moved is not kept",
       expect=WALK, script=S)
BACK = P + "back in the box its words are chosen and its list is there again"
mutate(SEARCH,
       "\tbox:HighlightText()\n\tif (box",
       "\tif (box",
       "third-window: new words join the old ones",
       expect=BACK, script=S)
mutate(SEARCH,
       ":find(\"[^ \\t\\r\\n]\") then UI.RunSearch() end\n",
       ":find(\"[^ \\t\\r\\n]\") then return end\n",
       "third-window: the box is dead after one search",
       expect=BACK, script=S)
AWAY = P + "What I changed is put away by a second press, a click on the page and Escape"
mutate(CHROME,
       "\t\tif UI.search.changed and UI.search.results:IsShown() then UI.CloseResults() else UI.ShowChanged() end\n",
       "\t\tUI.ShowChanged()\n",
       "third-window: a second press of What I changed opens it again",
       expect=AWAY, script=S)
mutate(SEARCH,
       "\tsearch.found = found\n\tsearch.changed = nil\n",
       "\tsearch.found = found\n",
       "third-window: over a typed search What I changed only shuts the list",
       expect=AWAY, script=S)
mutate(SEARCH,
       "\tpanel:SetScript(\"OnShow\", function() cover:Show() end)\n",
       "",
       "third-window: a click on the page does not close the list",
       expect=AWAY, script=S)
mutate(SEARCH,
       "\t\tlocal shut = key == \"ESCAPE\" and (drop or search.results:IsShown()) and not InputBusy()\n",
       "\t\tlocal shut = false\n",
       "third-window: Escape shuts the window from under the list",
       expect=AWAY, script=S)
PAGES = P + "every search result can be reached and revisited"
mutate(SEARCH, "local first = search.first + by * MAX_RESULTS", "local first = search.first",
       "result pages: the buttons cannot change page", expect=PAGES, script=S)
mutate(SEARCH, "TurnPage(delta > 0 and -1 or 1)", "TurnPage(0)",
       "result pages: the wheel leaves the same matches", expect=PAGES, script=S)
mutate(SEARCH, "if index < search.first or index >= search.first + MAX_RESULTS then\n\t\tShowPage(index)",
       "if index < search.first or index >= search.first + MAX_RESULTS then\n\t\treturn",
       "result pages: the arrows stop after eight", expect=PAGES, script=S)
mutate(SEARCH, "search.resume = Destination(b.ref)", "search.resume = nil",
       "result pages: the last choice is lost", expect=PAGES, script=S)
mutate(SEARCH, "search.previous:SetShown(first > 1)", "search.previous:SetShown(first > 1 and not search.changed)",
       "result pages: no way back through changes", expect="menupass-changed: What I changed lists", script=S)
mutate(SEARCH, "return W.Asking() or W.Capturing() or W.PickerUp()", "return W.Capturing() or W.PickerUp()",
       "result pages: find types behind a confirmation",
       expect=P + "a confirmation keeps search from taking the keyboard", script=S)
mutate(SEARCH, "if shut and drop then ns.WindowWidgets.CloseList() return end", "",
       "result pages: Escape leaves the dropdown",
       expect="gamepad: Escape and Find close only the dropdown", script=S)
mutate(SEARCH, "ns.WindowWidgets.CloseList()\n\tbox:SetFocus()", "box:SetFocus()",
       "result pages: find stays behind the dropdown",
       expect="gamepad: Escape and Find close only the dropdown", script=S)
NAMES = P + "modules finds the modules, simple view its switch, and move no arrow of a list"
mutate(LAYOUT,
       "\t\twords[\"general.modules\" .. name] = L[\"Optional modules\"] .. \" \" .. L[\"Choose modules\"]\n",
       "",
       "third-window: modules finds no module",
       expect=NAMES, script=S)
mutate(LAYOUT,
       "\t\tgeneral = { L[\"Start here\"] },\n",
       "\t\tgeneral = { L[\"Start here\"], L[\"Choose modules\"] },\n",
       "third-window: modules finds everything on Home",
       expect=NAMES, script=S)
mutate(SEARCH,
       "\tif item and not UI.Hidden(item) then Put(Ask(B.Text, item, \"name\"), Ask(B.Text, item, \"desc\"), nil, \"simple\") end\n",
       "",
       "third-window: simple view finds nothing",
       expect=NAMES, script=S)
mutate(SEARCH,
       "\t\t\t\t\t\t\t\tif sub.def.type ~= \"description\" and not DRAWN_AS_ARROWS[sub.path] then\n",
       "\t\t\t\t\t\t\t\tif sub.def.type ~= \"description\" then\n",
       "third-window: move finds the arrows of the order list",
       expect=NAMES, script=S)
EVERYDAY = P + "an everyday word finds the setting it means"
for _path, _what in (("appearance.alpha", "transparency"), ("general.moveToggle", "unlock"),
                     ("appearance.soundFile", "volume"), ("click.preset", "role play"),
                     ("diagnostics.fullReport", "error"), ("general.welcomeAgain", "what's new")):
    _text = {"appearance.alpha": "transparency transparent alpha see through",
             "general.moveToggle": "unlock lock drag position place",
             "appearance.soundFile": "volume alert noise",
             "click.preset": "role play roleplay character",
             "diagnostics.fullReport": "error errors broken problem lua",
             "general.welcomeAgain": "what's new changelog version update release notes"}[_path]
    mutate(LAYOUT, '\t\t["%s"] = L["%s"],\n' % (_path, _text), "",
           "third-window: %s finds nothing" % _what, expect=EVERYDAY, script=S)
mutate(LAYOUT,
       " .. \" \" .. L[\"gamepad controller\"],\n",
       ",\n",
       "third-window: gamepad finds nothing",
       expect=EVERYDAY, script=S)
mutate(SEARCH,
       "\tif item and not UI.OwnHidden(item) then\n",
       "\tif item then\n",
       "third-window: the search finds a reset the page does not have",
       expect=EVERYDAY, script=S)
mutate(SEARCH,
       "\tPut(foot.links.tip, nil, L[\"discord curseforge github link\"], \"links\", below)\n",
       "",
       "third-window: discord finds nothing",
       expect=EVERYDAY, script=S)
mutate(CHROME,
       "\t\tor key == \"simple\" and UI.side.view or key == \"reset\" and UI.footer.reset\n",
       "\t\tor key == \"simple\" and UI.side.view\n",
       "third-window: the reset found is not lit",
       expect=EVERYDAY, script=S)
FOLD = P + "a second search folds no label again, until the search is over"
mutate(MATCH,
       "\tif known then return known end\n",
       "",
       "third-window: every search folds every text again",
       expect=FOLD, script=S)
mutate(SEARCH,
       "\tns.WindowSearch.Forget()\n",
       "",
       "third-window: the folded texts outlive the search",
       expect=FOLD, script=S)
mutate(WINDOW,
       "\tns.WindowSearch.Forget()\n",
       "",
       "third-window: the folded texts outlive the window",
       expect=FOLD, script=S)

# ------------------------------------------------------------------ the controls
mutate(WIDGETS,
       "\t\trow.label:SetHeight(0)\n",
       "",
       "third-window: a switch's name stays cut at one line",
       expect=P + "a switch's name is whole after the window is made wider", script=S)
KEYBOX = P + "a box for a key says it waits for one, through a repaint, and how to clear it"
mutate(CHOICE,
       "\tif capturing == row then\n\t\tfs:SetText(ns.L[\"Press a key...\"])\n",
       "\tif false then\n\t\tfs:SetText(ns.L[\"Press a key...\"])\n",
       "third-window: a box waiting for a key says Not Bound",
       expect=KEYBOX, script=S)
mutate(CHOICE,
       "\t\tKeyWords(row)\n\t\trow.button:SetEnabled(not row.off)\n",
       "\t\trow.button.text:SetText(KeyText(Bind().Value(row.item)) or NOT_BOUND or \"\")\n\t\trow.button:SetEnabled(not row.off)\n",
       "third-window: a repaint takes Press a key away",
       expect=KEYBOX, script=S)
mutate(WIDGETS,
       "\tif row.kind == \"keybinding\" then\n",
       "\tif false then\n",
       "third-window: how to clear a key is said nowhere",
       expect=KEYBOX, script=S)
FITS = P + "a slider's box fits every value it can show"
mutate(ENTRY,
       "\tlocal forms = { unit.zero or \"\", RangeText(row, hi) }\n",
       "\tlocal forms = { \"\", RangeText(row, hi) }\n",
       "third-window: a slider's box is too narrow for its word for none",
       expect=FITS, script=S)
mutate(ENTRY,
       "\t\tforms[3] = UnitText(unit, (hi % 60 == 0 and unitsOf60 - 1 or unitsOf60) * 60 + 55, step)\n",
       "",
       "third-window: a slider's box is too narrow for minutes and seconds",
       expect=FITS, script=S)
mutate(WIDGETS,
       '\t\trow.chevron:SetTexture("Interface\\\\ChatFrame\\\\ChatFrameExpandArrow")\n',
       '\t\trow.chevron:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")\n',
       "third-window: the folding rows' arrow is a file that does not exist",
       expect=P + "a row that folds switches has the game's arrow, by its whole path", script=S)
MARK = P + "the mark of a changed setting is level with its words, clear of the panel's edge"
mutate(WIDGETS,
       "\t\trow.markY = h / 2\n",
       "",
       "third-window: a switch's mark stands above its words",
       expect=MARK, script=S)
mutate(WIDGETS,
       "local MARK_X, MARK_Y = -5, 9\n",
       "local MARK_X, MARK_Y = -10, 9\n",
       "third-window: the mark lies on the panel's edge",
       expect=MARK, script=S)
mutate(WIDGETS,
       "\tTextColour(b.label, on and T.ink or T.btnOffInk)\n",
       "\tTextColour(b.label, on and (b.hovered and T.ink or T.gold) or T.btnOffInk)\n",
       "third-window: Move is yellow until the mouse has been over it",
       expect=P + "Move is drawn in the window's ink from the first paint", script=S)
NOTE = P + "the note under the sample goes once the sound it speaks of is changed"
mutate(STAGE,
       "\t\tand Stage.noteKey == NoteKey() then note = Stage.note end\n",
       "\t\tthen note = Stage.note end\n",
       "third-window: the sample says the sound is off once it is on",
       expect=NOTE, script=S)
mutate(STAGE,
       "\t\tstage:Hide()\n\tend\n\tStage.note = nil\n",
       "\t\tstage:Hide()\n\tend\n",
       "third-window: the page opened again tells of a try long over",
       expect=NOTE, script=S)
ANSWER = P + "a question's button says what it does, and the other says Cancel"
mutate("Options/Window/Bind.lua",
       "\tend, yes, no)\n",
       "\tend)\n",
       "third-window: every question is answered Yes",
       expect=ANSWER, script=S)
mutate(WIDGETS,
       "local function NoLabel() return CANCEL or NO end\n",
       "local function NoLabel() return NO end\n",
       "third-window: the other button says No",
       expect=ANSWER, script=S)
mutate(LAYOUT,
       "\t\t[\"profiles.copyfrom\"] = L[\"Replace\"],\n",
       "\t\t[\"profiles.copyFrom\"] = L[\"Replace\"],\n",
       "third-window: a word for a question nobody asks",
       expect=P + "every question with a word of its own is a control that asks", script=S)

# ------------------------------------------------------------------ a fight
PICKER = P + "a fight that starts closes the game's colour picker and the list, the colour kept"
mutate(WINDOW,
       "\tif W and W.PickerUp and W.PickerUp() then _G.ColorPickerFrame:Hide() end\n",
       "",
       "third-window: the colour picker keeps the keyboard in a fight",
       expect=PICKER, script=S)
mutate(WINDOW,
       "\tif W and W.CloseList then W.CloseList() end\n",
       "",
       "third-window: our list keeps the screen in a fight",
       expect=PICKER, script=S)
mutate("Options/Register.lua",
       "\tif HideUIPanel and SettingsPanel and not InCombatLockdown() then",
       "\tif HideUIPanel and SettingsPanel then",
       "third-window: the game complains of an addon in chat",
       expect=P + "Options in the game's Settings hides no panel of the game's in a fight", script=S)

# ------------------------------------------------------------------ names in Cyrillic
CYRILLIC = P + "a name in Cyrillic is written in letters wherever the window writes a name"
mutate(ENTRY,
       "\t\t\tW.SetName(line.text, v[2])\n",
       "\t\t\tline.text:SetText(v[2])\n",
       "third-window: the never-offer list draws empty boxes",
       expect=CYRILLIC, script=S)
mutate("Options/Window/WidgetsTheme.lua",
       "\tif lib and lib.FaceFor then path = lib.FaceFor(path, text) end\n",
       "",
       "third-window: Home's card draws empty boxes for the name",
       expect=CYRILLIC, script=S)
mutate(WIDGETS,
       "\t\tW.SetName(row.text, W.Trim(W.Name(row)))\n",
       "\t\trow.text:SetText(W.Trim(W.Name(row)))\n",
       "third-window: a page's line draws empty boxes",
       expect=CYRILLIC, script=S)
mutate(CHROME,
       "\tns.WindowWidgets.SetName(header.who, text)\n",
       "\theader.who:SetText(text)\n",
       "third-window: the top of the window draws empty boxes for the profile",
       expect=CYRILLIC, script=S)
mutate(CHROME,
       "\t\tif not alone or b.lead then y = y",
       "\t\tif true then y = y",
       "third-window: the sidebar has a row for the one page of Profiles",
       expect=CYRILLIC, script=S)
mutate(CHOICE,
       "\t\tW.SetName(row.value, W.WithIcon(ChoiceLabel(row)))\n",
       "\t\trow.value:SetText(W.WithIcon(ChoiceLabel(row)))\n",
       "third-window: a dropdown draws empty boxes for the profile",
       expect=CYRILLIC, script=S)
mutate(CHOICE,
       "\t\t\tW.SetName(button.text, v[2])\n",
       "\t\t\tbutton.text:SetText(v[2])\n",
       "third-window: the list that opens under a dropdown draws empty boxes for the profile",
       expect=CYRILLIC, script=S)
mutate(WIDGETS,
       "\tW.SetName(m.text, text or \"\")\n",
       "\tm.text:SetText(text or \"\")\n",
       "third-window: a question draws empty boxes for the profile",
       expect=CYRILLIC, script=S)
mutate(WIDGETS,
       "\tfs.nameBase = fs.nameBase or path\n",
       "\tfs.nameBase = path\n",
       "third-window: a Latin name keeps the Cyrillic cut",
       expect=CYRILLIC, script=S)

# ------------------------------------------------------------------ a new character
NEW = P + "a character with nothing learned yet has no red dot and no red line"
mutate("Options/Shared.lua",
       "\treturn ns.caps.anyKnown == true and ns.PinnedBuff() == nil and #ns.CastableBuffs() == 0\n",
       "\treturn ns.PinnedBuff() == nil and #ns.CastableBuffs() == 0\n",
       "third-window: a red dot for being level 1",
       expect=NEW, script=S)
mutate("Options/Who.lua",
       "\tif ns.caps.anyKnown ~= true and not (ns.AskLive and ns.AskLive()) then return true end\n",
       "",
       "third-window: People asks a new character for nameplates",
       expect=NEW, script=S)
mutate("Options/Who.lua",
       "\t\t\tlocal learn = ns.FirstBuffToLearn()\n\t\t\treturn \"|cff888888\"\n",
       "\t\t\tlocal learn = ns.FirstBuffToLearn()\n\t\t\treturn \"|cffff8080\"\n",
       "third-window: the line a new character reads is red",
       expect=NEW, script=S)

# ------------------------------------------------------------------ Diagnostics
mutate(LAYOUT,
       "\t\t\t[\"diagnostics.report\"] = true, [\"diagnostics.reportHint\"] = true,\n",
       "",
       "third-window: the check-up turns the simple view off",
       expect=P + "Run a full check-up leaves the simple view as it is, and its report is there", script=S)
TWICE = P + "Diagnostics' panel alone has Lock it, not the strip over it too"
mutate(CHROME,
       "\t\tand UI.page ~= \"diagnostics\"\n",
       "",
       "third-window: Lock it stands twice on Diagnostics",
       expect=TWICE, script=S)
mutate(CHROME,
       "\tif UI.page == \"diagnostics\" then return nil end\n",
       "",
       "third-window: Diagnostics says what is wrong twice",
       expect=TWICE, script=S)
