# Mutations for the Diagnostics page: tests/scenarios/diagnostics-page.lua
# (Options/Window/WidgetsDiag.lua, Options/Diagnostics.lua's Page.DiagState,
# Layout.lua's diagnostics page, Range.lua's ruler, Commands.lua's LeadRows).
#
# Run by tests/selftest.py with mutate() in scenario scope. Each puts one rule
# back and names the scenario that objects.

S = "runscenarios.py"
P = "diagnostics-page: "

LAYOUT = "Options/Window/Layout.lua"
DIAG = "Options/Diagnostics.lua"
WIDGET = "Options/Window/WidgetsDiag.lua"

TABS = P + "four tabs in the mock-up's order, the hero over every one"
COUNT = P + "the Errors tab says how many have happened"
OK = P + "working: a lit candle, all five steps passed, no fix"
OFF = P + "switched off: step 1 stops it, in red, and Turn Manners on turns it on"
HELD = P + "snoozed and unlocked hold the prompt in amber, each with its own fix"
MOUNT = P + "mounted stops step 3, and Open the setting goes to the switch that does it"
PLATES = P + "nameplates off stops step 4 and Show friendly nameplates is the fix"
FIGHT = P + "a fight holds step 3; a failing scan is red and its fix is Report a bug, with An error message picked"
AGAIN = P + "the hero is painted again when the state changes under it"
STEPS = P + "two steps to a report: the key and Report a bug, and the key waits for nothing"
SEES = P + "the client in one line and a table of every buff"
ROGUE = P + "a class with nothing to give still has its tab, with the reason"
RULER = P + "how far a passer-by can be, as a ruler with the setting and what really measures"
ERRORS = P + "errors are listed with their count, the oldest first, or the page says there are none"
REPORT = P + "the report: Full check-up until it is run, Short summary on a press, and Select all"

# --- the tabs
mutate(LAYOUT, 'key = "diagnostics.report", title = L["The report"]',
       'key = "diagnostics.report", title = L["Report"]',
       'diagnostics-page: the report is not called The report',
       expect='diagnostics-page: the five things and the steps first, then the errors and the report, the rest folded, on one page', script=S)


mutate(LAYOUT, "return n > 0 and (L[\"Errors\"] .. \" \" .. n) or L[\"Errors\"]",
       "return L[\"Errors\"]",
       "diagnostics-page: the errors' heading does not count",
       expect="diagnostics-page: the errors' heading says how many have happened", script=S)

# --- the lamp, the five steps and the fix
mutate(DIAG, "off = { 1, \"bad\", L[\"Switched off\"], L[\"Off\"] },",
       "off = { 2, \"bad\", L[\"Switched off\"], L[\"Off\"] },",
       "diagnostics-page: switched off stops the second step",
       expect=OFF, script=S)

mutate(DIAG, "return L[\"Turn Manners on\"], function() B.Commit(item, true) end",
       "return L[\"Turn Manners on\"], function() B.Commit(item, false) end",
       "diagnostics-page: Turn Manners on does not turn it on",
       expect=OFF, script=S)

mutate(DIAG, "off = { 1, \"bad\", L[\"Switched off\"], L[\"Off\"] },",
       "off = { 1, \"ok\", L[\"Switched off\"], L[\"Off\"] },",
       "diagnostics-page: switched off ticks the first step",
       expect=OFF, script=S)

mutate(DIAG, "\t\treturn Press(\"general.snoozeStop\", L[\"Stop snoozing\"])\n",
       "\t\treturn Press(\"general.lockNow\", L[\"Stop snoozing\"])\n",
       "diagnostics-page: the snooze's fix does not end it",
       expect=HELD, script=S)

mutate(DIAG, "unlocked = { 1, \"warn\", L[\"Unlocked to be moved\"], L[\"Unlocked\"] },",
       "unlocked = { 1, \"bad\", L[\"Unlocked to be moved\"], L[\"Unlocked\"] },",
       "diagnostics-page: unlocked is red",
       expect=HELD, script=S)

mutate(DIAG, "mounted = { 3, \"warn\", L[\"Kept away while you are mounted\"], L[\"Mounted\"] },",
       "mounted = { 4, \"warn\", L[\"Kept away while you are mounted\"], L[\"Mounted\"] },",
       "diagnostics-page: mounted stops the fourth step",
       expect=MOUNT, script=S)

mutate(DIAG, "\t\treturn Setting(\"when.hideMounted\")\n",
       "\t\treturn Setting(\"when.hideFishing\")\n",
       "diagnostics-page: the mounted fix opens the fishing switch",
       expect=MOUNT, script=S)

mutate(DIAG, "plates = { 4, \"warn\", L[\"Watching your group only\"], L[\"Group only\"] },",
       "plates = { 3, \"warn\", L[\"Watching your group only\"], L[\"Group only\"] },",
       "diagnostics-page: nameplates off stops the third step",
       expect=PLATES, script=S)

mutate(DIAG, "\telseif InCombatLockdown() then\n\t\tS.stop, S.tone, S.head, S.short = 3,",
       "\telseif false then\n\t\tS.stop, S.tone, S.head, S.short = 3,",
       "diagnostics-page: a fight holds nothing",
       expect=FIGHT, script=S)

mutate(DIAG, "function() ns.BugReport.Show(\"error\") end\n",
       "function() ns.BugReport.Show() end\n",
       "diagnostics-page: the failing scan's fix leaves what went wrong unpicked",
       expect=FIGHT, script=S)

mutate(DIAG, "\t\tS.idle = now.kind == \"empty\"\n",
       "\t\tS.idle = false\n",
       "diagnostics-page: nobody waiting reads as someone waiting",
       expect=OK, script=S)

mutate("Options/Window/Window.lua", "local RIGHT_NOW_PAGES = { general = true, who = true, people = true, when = true, quiet = true, diagnostics = true }",
       "local RIGHT_NOW_PAGES = { general = true }",
       "diagnostics-page: the hero is painted once and left",
       expect=AGAIN, script=S)

mutate(DIAG, "\t\ttostring(#ns.errors), tostring(ns.errorCount), tostring(S.label), tostring(S.note) }, \"|\")",
       "\t\ttostring(S.label), tostring(S.note) }, \"|\")",
       "diagnostics-page: an error does not repaint the hero",
       expect=AGAIN, script=S)

# --- the two steps
mutate(WIDGET, "\t\t\t\tclick(b, \"LeftButton\")\n",
       "",
       "diagnostics-page: Set key waits for no key",
       expect=STEPS, script=S)

mutate(WIDGET, "\t\t\tif parts.reportBug then Bind().Run(parts.reportBug) end\n",
       "",
       "diagnostics-page: Report a bug opens nothing",
       expect=STEPS, script=S)

mutate(WIDGET, "\t\t\tif item then Bind().Run(item) end\n",
       "",
       "diagnostics-page: The report's check-up runs nothing",
       expect=REPORT, script=S)

# --- What Manners sees
mutate("Commands.lua", "\t\t\trow.out = Lead(seconds, KIND.stranger, ceiling)\n", "",
       "diagnostics-page: no top-up lead outside the group",
       expect=SEES, script=S)

mutate(WIDGET, "\t\tif #give > 0 then row.list[#row.list + 1] = { caption = L[\"Buffs you give\"] } end\n", "",
       "diagnostics-page: the buffs you give have no group",
       expect=SEES, script=S)

mutate(LAYOUT, "{ \"diagnostics.facts\", widget = \"diagfacts\", standIn = true },\n\t\t\t\t\t{ \"diagnostics.noDiag\", standIn = true },",
       "{ \"diagnostics.facts\", widget = \"diagfacts\" },\n\t\t\t\t\t\"diagnostics.noDiag\",",
       'diagnostics-page: a class with nothing to give loses its part',
       expect='diagnostics-page: a class with nothing to give still has its part, with the reason', script=S)

mutate("Range.lua", "if not (tier and tier.yards) or InCombatLockdown() then return nil end",
       "if not (tier and tier.yards) then return nil end",
       "diagnostics-page: the ruler measures in a fight",
       expect=RULER, script=S)

mutate(WIDGET, "row.readText:SetText(L[\"Read up to %d yd\"]:format(d.real))",
       "row.readText:SetText(L[\"Read up to %d yd\"]:format(d.set))",
       "diagnostics-page: the ruler's reach is the setting",
       expect=RULER, script=S)

# --- Errors
mutate(WIDGET, "\t\t\tg.n = g.n + 1\n", "\t\t\tg.n = 1\n",
       "diagnostics-page: every error happened once",
       expect=ERRORS, script=S)

mutate(DIAG, "\t\t\t\thidden = function() return #ns.errors == 0 end,\n\t\t\t\tfunc = function() ns.addon:HandleSlash(\"errors all\") end,",
       "\t\t\t\thidden = function() return false end,\n\t\t\t\tfunc = function() ns.addon:HandleSlash(\"errors all\") end,",
       "diagnostics-page: Show every error with no errors",
       expect=ERRORS, script=S)

# --- The report
mutate(DIAG, "\t\t\t\t\treturn Page.fullText or BugReport()\n",
       "\t\t\t\t\treturn BugReport()\n",
       "diagnostics-page: the box always holds the short summary",
       expect=REPORT, script=S)

mutate(DIAG, "hidden = function() return not Page.reportOpen and Page.fullText == nil end,",
       "hidden = function() return false end,",
       "diagnostics-page: a box before any report was asked for",
       expect=REPORT, script=S)

mutate(WIDGET, "\t\t\t\tr:Focus()\n\t\t\t\tr.box:HighlightText()\n", "\t\t\t\tr.box:HighlightText()\n",
       "diagnostics-page: Select all leaves the cursor out of the box",
       expect=REPORT, script=S)

mutate(WIDGET, "\t\t\tPage().reportOpen = true\n\t\t\tShowAgain()\n", "\t\t\tShowAgain()\n",
       "diagnostics-page: Short summary does not choose the summary",
       expect=REPORT, script=S)

mutate("Options/Window/Window.lua", "\tns.OptionsPage.fullText = nil\n", "",
       "diagnostics-page: the shut window keeps the check-up",
       expect=REPORT, script=S)

mutate(DIAG, "\t\t\t\t\tif Page.reportOpen or Page.fullText ~= nil then\n",
       "\t\t\t\t\tif false then\n",
       "diagnostics-page: the hint under a report still asks for one",
       expect=REPORT, script=S)

mutate(LAYOUT, "candle = function() return ns.OptionsPage.DiagState().stop == 0 end", "candle = function() return true end",
       "diagnostics-page: the candle burns whatever holds the prompt back", expect=OFF, script=S)
