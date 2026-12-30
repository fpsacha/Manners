# The favour ledger, Copy names, the box of buffs given and What's new, third pass
# (December 2026): every fault put back has to be caught by the scenario in
# tests/scenarios/third-ledger.lua written for it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"

# ------------------------------------------------ names in Cyrillic
CYRILLIC = "third-ledger: a Cyrillic name is drawn in the font's Cyrillic cut, on its row and in Copy names"
mutate("Ledger.lua",
       "\tSetName(row.name, e.name, Coloured(e.name, e.class))\n",
       "\trow.name:SetText(Coloured(e.name, e.class))\n",
       "third-ledger: a Cyrillic name's row is empty boxes",
       expect=CYRILLIC, script=S)
mutate("LedgerCopy.lua",
       "\t\tbox:SetFont(lib.FaceFor(ns.WindowWidgets.FontPath(), text), size, flags or \"\")\n",
       "",
       "third-ledger: Copy names is empty boxes for a Cyrillic name",
       expect=CYRILLIC, script=S)

# ------------------------------------------------ what is counted
COVERED = "third-ledger: three buffs in one landing from somebody who has your buff are one row"
mutate("Ledger.lua",
       "\tlocal last = why == \"covered\" and s.entries[n] == e and s.entries[n - 1]\n",
       "\tlocal last = nil\n",
       "third-ledger: three rows for a priest's three buffs",
       expect=COVERED, script=S)
mutate("Ledger.lua",
       "\t\tand e.at - last.at <= FOLD_SECONDS then\n\t\tlast.times = last.times + e.times\n",
       "\t\tand true then\n\t\tlast.times = last.times + e.times\n",
       "third-ledger: a buff a minute later joins the same row",
       expect=COVERED, script=S)
SHOUT = "third-ledger: a shout that repays three counts the same today and in all"
mutate("Ledger.lua",
       "\ttoday.casts = today.casts + 1\n",
       "\tif type(pending) == \"table\" and pending.name then today.casts = today.casts + 1 end\n",
       "third-ledger: today counts only the one a shout was aimed at",
       expect=SHOUT, script=S)
mutate("Ledger.lua",
       "\tUntoday(s, \"casts\", undo.castAt, undo.today)\n",
       "",
       "third-ledger: a refused shout stays in today's box",
       expect=SHOUT, script=S)

# ------------------------------------------------ the class of a name
CLASS = "third-ledger: a name keeps its class when a group cast is filed under it"
mutate("Ledger.lua",
       "\tclass = unit and CleanClass(select(2, UnitClass(unit)))\n",
       "",
       "third-ledger: a group member new to the ledger has no class",
       expect=CLASS, script=S)
mutate("Ledger.lua",
       "\t\tclass = e.name == name and e.class or nil\n",
       "",
       "third-ledger: somebody met before loses their class",
       expect=CLASS, script=S)
mutate("LedgerCopy.lua",
       "\t\tlocal at, class = seen[name], ClassName(e.class)\n",
       "\t\tlocal at, class = seen[name], seen[name] == #lines and ClassName(e.class)\n",
       "third-ledger: Copy names reads the newest row's class alone",
       expect=CLASS, script=S)

# ------------------------------------------------ where the list and the boxes stand
mutate("Ledger.lua",
       "\t\t\t\toffset = i - 1\n",
       "",
       "third-ledger: the rows slide down under somebody reading them",
       expect="third-ledger: a new buff does not move the rows under somebody reading further down", script=S)
mutate("LedgerCopy.lua",
       "\twindow.scroll:SetVerticalScroll(0)\n",
       "",
       "third-ledger: Copy names keeps a longer list's scroll",
       expect="third-ledger: Copy names opens at the first name after a longer list was scrolled", script=S)
mutate("Options/BugReport.lua",
       "\tif box.scroll then box.scroll:SetVerticalScroll(0) end\n",
       "",
       "third-ledger: a new report keeps the older one's scroll",
       expect="third-ledger: a new report is shown from its first line after an older one was scrolled", script=S)
mutate("Options/Launcher.lua",
       "\t\t\t\t\tns.LedgerBox.Set(ns.db.profile.givenBox ~= true)\n\t\t\t\t\tns.RepaintOptions()\n",
       "\t\t\t\t\tns.LedgerBox.Set(ns.db.profile.givenBox ~= true)\n",
       "third-ledger: the box's switch on Home stays as it was",
       expect="third-ledger: the box switched on from the minimap menu repaints the options", script=S)

# ------------------------------------------------ the keyboard, at a pull
mutate("Core.lua",
       "\tns.Guard(\"keyboard at fight start\", ns.LetGoOfKeyboard)\n",
       "",
       "third-ledger: the keys of a fight go into a text box",
       expect="third-ledger: a fight that starts gives back the keyboard from Copy names", script=S)
mutate("Core.lua",
       "\t\tif type(name) == \"string\" and name:find(\"^Manners\") then return (box.PutBack or box.ClearFocus)(box) end\n",
       "\t\tif true then return (box.PutBack or box.ClearFocus)(box) end\n",
       "third-ledger: a fight takes the keyboard from the chat box too",
       expect="third-ledger: a fight that starts leaves a box that is not Manners' alone", script=S)
mutate("Options/Window/WidgetsEntry.lua",
       "\tbox.PutBack = ValueEscape\n",
       "",
       "third-ledger: half of a number is saved when a fight starts",
       expect="third-ledger: a fight that starts puts a half-typed number back under a slider", script=S)
mutate("Core.lua",
       "return (box.PutBack or box.ClearFocus)(box) end\n",
       "return (box.PutBack or box:GetScript(\"OnEscapePressed\") or box.ClearFocus)(box) end\n",
       "third-ledger: a fight throws away the words being typed",
       expect="third-ledger: a fight that starts keeps the words typed in the options window", script=S)

# ------------------------------------------------ how the windows are drawn
PLACE = "third-ledger: the ledger opens where it was dragged to, whatever its scale"
mutate("Ledger.lua",
       "w.relPoint, w.x / scale, w.y / scale)\n",
       "w.relPoint, w.x, w.y)\n",
       "third-ledger: a saved place drifts by the window's scale",
       expect=PLACE, script=S)
mutate("Ledger.lua",
       "x = x * scale, y = y * scale }\n",
       "x = x, y = y }\n",
       "third-ledger: a dragged place is kept in the window's own units",
       expect=PLACE, script=S)
mutate("Ledger.lua",
       "\tif window:GetScale() ~= Scale() then Place() end\n",
       "",
       "third-ledger: another screen leaves the window's scale",
       expect=PLACE, script=S)
mutate("Ledger.lua",
       "\treturn math.max(1, math.min(LARGER, (screen / 2 - 110 - DEFAULT_X) / WIDTH))\n",
       "\treturn LARGER\n",
       "third-ledger: on a 4:3 screen the ledger opens over the prompt",
       expect="the ledger opens clear of the prompt", script=S)
mutate("Ledger.lua",
       "local LARGER = 1.25\n",
       "local LARGER = 1\n",
       "third-ledger: the ledger written in ten point letters",
       expect="ledgerui: no letter is smaller than the options window's smallest", script=S)
WHOLE = "ledgerui: the place in the list and the headline are never cut"
mutate("Ledger.lua",
       "\tclear:SetWidth(clear.idle)\n\tclear.tip",
       "\tclear.idle = clear.asking\n\tclear:SetWidth(clear.idle)\n\tclear.tip",
       "third-ledger: Clear keeps the width of its question at rest",
       expect=WHOLE, script=S)
mutate("Ledger.lua",
       "\tuntil size < least or TextWidth(fs) <= room\n",
       "\tuntil true\n",
       "third-ledger: the headline is cut in German",
       expect=WHOLE, script=S)
CORNER = "ledgerui: Clear and Copy names take the corner while the list does not scroll"
mutate("Ledger.lua",
       "\tlocal x = -PAD - (scrolls and 52 or 0)\n",
       "\tlocal x = -PAD - 52\n",
       "third-ledger: the footer's buttons float beside an empty corner",
       expect=CORNER, script=S)
mutate("Ledger.lua",
       "\t\twindow.copy:SetPoint(\"BOTTOMRIGHT\", window, \"BOTTOMRIGHT\", x, 8)\n",
       "\t\twindow.copy:SetPoint(\"BOTTOMRIGHT\", window.clear, \"BOTTOMLEFT\", -8, 0)\n",
       "third-ledger: Copy names stands beside a Clear that is not there",
       expect=CORNER, script=S)
mutate("Ledger.lua",
       "\t\twindow.barHot, window.barGrab = nil, nil\n\t\tThumbLook()\n",
       "\t\twindow.barHot, window.barGrab = nil, nil\n",
       "third-ledger: the thumb stays wide after the window is closed under the mouse",
       expect="third-ledger: closed with the mouse on the scroll bar, the ledger opens with the thumb at rest", script=S)
COLOURS = "third-ledger: the ledger wears the colour set chosen for the prompt"
mutate("Ledger.lua",
       "\t\tReadColours()\n",
       "",
       "third-ledger: the ledger keeps the standard colours",
       expect=COLOURS, script=S)
mutate("Ledger.lua",
       "\tCOLOUR.returned = friendly and SETTLED_PALE or STANDARD.returned\n",
       "",
       "third-ledger: Returned stays green beside the colour-blind orange",
       expect=COLOURS, script=S)
mutate("LedgerBox.lua",
       "\t\tbox:SetPoint(\"TOP\", UIParent, \"TOP\", 0, -88)\n",
       "\t\tbox:SetPoint(\"TOP\", UIParent, \"TOP\", 0, -120)\n",
       "third-ledger: the box of buffs given lies under the error lines",
       expect="third-ledger: the box of buffs given starts clear of the game's error lines", script=S)
