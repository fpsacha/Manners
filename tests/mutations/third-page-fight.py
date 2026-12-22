# In a fight and My own buffs, the third pass (tests/scenarios/third-page-fight.lua):
# every fault put back has to be caught by the scenario that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"

# ------------------------------------------------ a link into the box
LINK = "third-page-fight: a shift-clicked item or spell goes into the box it was meant for"
mutate("Options/Window/WidgetsEntry.lua",
       "\tHideError(row)\n\trow.box:SetText(text)\n",
       "\tHideError(row)\n",
       "third-page-fight: a shift-clicked item never reaches the box",
       expect=LINK, script=S)
mutate("Options/Window/WidgetsEntry.lua",
       "\tif not row or not row.box:HasFocus() or W.Off(row)",
       "\tif not row or W.Off(row)",
       "third-page-fight: a link goes into the box after it was left",
       expect=LINK, script=S)
mutate("Options/Window/WidgetsEntry.lua",
       "\tif not (text:find(\"|Hitem:\", 1, true) or text:find(\"|Hspell:\", 1, true)) then return end\n",
       "",
       "third-page-fight: a quest's link goes into the box",
       expect=LINK, script=S)
mutate("Options/Window/WidgetsEntry.lua",
       " and split.IsShown and split:IsShown() then split:Hide() end\n",
       " and split.IsShown and split:IsShown() then return end\n",
       "third-page-fight: the split-stack box stays open over the link",
       expect=LINK, script=S)

# ------------------------------------------------ nothing picked yet
PICK = "third-page-fight: with the reminders on and none picked, the line says to pick one"
mutate("Options/Launcher.lua",
       "\t\tlocal line = ns.db.profile.sources.self == true and L[",
       "\t\tlocal line = false and L[",
       "third-page-fight: a rogue with nothing picked is told his own buffs are switched off",
       expect=PICK, script=S)
mutate("Options/Diagnostics.lua",
       "\t\townoff = { 2, \"warn\", ns.db.profile.sources.self == true and L[",
       "\t\townoff = { 2, \"warn\", false and L[",
       "third-page-fight: Diagnostics says the own buffs are switched off with their switch on",
       expect=PICK, script=S)
NOW = "third-page-fight: Right now lists the reminders that are on"
mutate("Options/Diagnostics.lua",
       ".. table.concat(ns.MyselfLines(GetTime(), true), ",
       ".. table.concat(ns.MyselfLines(GetTime()), ",
       "third-page-fight: Right now repeats every reminder that is off",
       expect=NOW, script=S)
mutate("Commands.lua",
       "\t\t\tfamilies, scrollsOff = on, false\n",
       "\t\t\tfamilies = on\n",
       "third-page-fight: Right now says the scrolls are off, as their switch does",
       expect=NOW, script=S)
