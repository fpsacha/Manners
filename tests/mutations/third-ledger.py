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
       "\tUntoday(s, \"casts\", undo.castAt)\n",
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
       "\t\t\t\tns.LedgerBox.Set(ns.db.profile.givenBox ~= true)\n\t\t\t\tns.RepaintOptions()\n",
       "\t\t\t\tns.LedgerBox.Set(ns.db.profile.givenBox ~= true)\n",
       "third-ledger: the box's switch on Home stays as it was",
       expect="third-ledger: the box switched on from the minimap menu repaints the options", script=S)

# ------------------------------------------------ the keyboard, at a pull
mutate("Core.lua",
       "\tns.Guard(\"keyboard at fight start\", ns.LetGoOfKeyboard)\n",
       "",
       "third-ledger: the keys of a fight go into a text box",
       expect="third-ledger: a fight that starts gives back the keyboard from Copy names", script=S)
mutate("Core.lua",
       "\t\tif type(name) == \"string\" and name:find(\"^Manners\") then return box:ClearFocus() end\n",
       "\t\tif true then return box:ClearFocus() end\n",
       "third-ledger: a fight takes the keyboard from the chat box too",
       expect="third-ledger: a fight that starts leaves a box that is not Manners' alone", script=S)
