# Report a bug, the full check-up, the launch checks' answer in chat and the Profiles
# page: the third pass of December 2026. Every fault put back has to be caught by the
# scenario that names it, in tests/scenarios/third-tools-pages.lua unless said.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "third-tools-pages: "
BR = "Options/BugReport.lua"
DIAG = "Options/Diagnostics.lua"

# ------------------------------------------------ names in a report
OWN = P + "your own name, realm and guild are in no full check-up"
mutate(BR,
       "\tfor name, to in pairs(mine) do names[#names + 1] = { name, to } end\n",
       "",
       "third-tools-pages: a report holds your own name",
       expect=OWN, script=S)
mutate(DIAG,
       "\t\tif mine[name] then return mine[name] end\n",
       "",
       "third-tools-pages: you are one of the Persons of your own report",
       expect=OWN, script=S)
mutate(BR,
       "\t\t\tlocal to = mine[name] and Add(full) or Add(name, alias[full])\n",
       "\t\t\tlocal to = Add(name, alias[full])\n",
       "third-tools-pages: somebody with your first name is taken for you",
       expect=OWN, script=S)
mutate(BR,
       "\twords = tostring(words or \"\")\n",
       "\twords = BR.Scrub(words or \"\", nil)\n",
       "third-tools-pages: your first name is taken out of somebody else's in the words",
       expect=OWN, script=S)
MARKS = P + "a name ends at a Chinese mark, not at an accented letter"
mutate(DIAG,
       "\treturn b >= 195 and b <= 225\n",
       "\treturn b >= 128\n",
       "third-tools-pages: a full-width mark is part of the name beside it",
       expect=P + "zhCN: a report after a favour names nobody", script=S)
mutate(DIAG,
       "\twhile before and b and b >= 128 and b <= 191 do\n",
       "\twhile false do\n",
       "third-tools-pages: the character before a name judged by its last byte",
       expect=MARKS, script=S)
mutate(DIAG,
       "\treturn b >= 195 and b <= 225\n",
       "\treturn false\n",
       "third-tools-pages: an accented letter ends a name",
       expect=MARKS, script=S)

# ------------------------------------------------ the window
FIGHT = P + "a report asked for in a fight comes when it ends"
mutate(BR,
       "\t\t\tif window and window.waiting and window:IsShown() and C_Timer",
       "\t\t\tif false and C_Timer",
       "third-tools-pages: the report never comes after the fight",
       expect=FIGHT, script=S)
mutate(BR,
       "\twindow.made, window.waiting = { key = window.chosen, words = words }, nil\n",
       "\twindow.made = { key = window.chosen, words = words }\n",
       "third-tools-pages: the short summary is swapped when the fight ends",
       expect=FIGHT, script=S)
mutate(BR,
       "\t\tif window.waiting and not InCombatLockdown() then BR.Make() end\n",
       "",
       "third-tools-pages: opened after the fight, the window still waits",
       expect=FIGHT, script=S)
STALE = P + "a report goes away once its reason or its words are changed"
mutate(BR,
       "\t\tif window.made and window.made.key ~= key then Stale() end\n",
       "",
       "third-tools-pages: another reason leaves the old link",
       expect=STALE, script=S)
mutate(BR,
       "\t\tif window.made and window.made.words ~= (self:GetText() or \"\") then ns.Guard(\"report a bug\", Stale) end\n",
       "",
       "third-tools-pages: other words leave the old link",
       expect=STALE, script=S)
mutate(BR,
       "\t\twindow:SetHeight(SHORT)\n",
       "",
       "third-tools-pages: the window stays tall with nothing in it",
       expect=STALE, script=S)
CLEAN = P + "Report a bug opens clean after a report, and keeps one not made yet"
mutate(BR,
       "\t\tif window.made then StartOver() end\n",
       "",
       "third-tools-pages: Report a bug opens with the last bug's report",
       expect=CLEAN, script=S)
mutate(BR,
       "\t\tif window.made then StartOver() end\n",
       "\t\tStartOver()\n",
       "third-tools-pages: a report half filled in is lost on closing",
       expect=CLEAN, script=S)
COPIED = P + "Copied takes the place of the hint it stands on"
mutate(BR,
       "\tlocal mine = note.at\n\tbox.hint:Hide()\n",
       "\tlocal mine = note.at\n",
       "third-tools-pages: Copied is printed over the hint",
       expect=COPIED, script=S)
mutate("Options/Links.lua",
       "\t\t\tcopied:Hide()\n",
       "",
       "third-tools-pages: the hint is printed over Copied",
       expect=COPIED, script=S)
mutate("Options/Links.lua",
       "https://discord.gg/JHc8YSDvur",
       "https://discord.gg/bdrDXGXkzA",
       "third-tools-pages: another Discord invite in the game than on the page",
       expect=P + "the Discord link in the game is the one on the project's page", script=S)

# ------------------------------------------------ what happened lately
KEPT = P + "a report cut to fit keeps the moments the player marked"
mutate(DIAG,
       "\t\t\tif i > skip or t.kind == \"MARK\" then\n",
       "\t\t\tif i > skip then\n",
       "third-tools-pages: the marked moment is cut first",
       expect=KEPT, script=S)
mutate(DIAG,
       "\t\t\tif trail[i].kind ~= \"MARK\" then out = out + 1 end\n",
       "\t\t\tout = out + 1\n",
       "third-tools-pages: a kept mark is counted as left out",
       expect=KEPT, script=S)
mutate(DIAG,
       "\t\t\t\tif on ~= day then\n",
       "\t\t\t\tif false then\n",
       "third-tools-pages: weeks of play read as one day",
       expect=P + "what happened lately says which day", script=S)

# ------------------------------------------------ the self-test in chat
QUIET = P + "the launch checks answer in chat with every message hidden"
mutate("Selftest.lua",
       "\t\taddon:Reply(L[\"launch checks: %d passed",
       "\t\taddon:Print(L[\"launch checks: %d passed",
       "third-tools-pages: the launch checks' count is hidden with the messages",
       expect=QUIET, script=S)
mutate("Selftest.lua",
       "\tfor line in text:gmatch(\"[^\\n]+\") do addon:Reply(line) end\n",
       "\tfor line in text:gmatch(\"[^\\n]+\") do addon:Print(line) end\n",
       "third-tools-pages: the report itself is hidden with the messages",
       expect=QUIET, script=S)
mutate("Selftest.lua",
       " .. \" > \" .. L[\"Tools\"]))\n",
       " .. \" > \" .. L[\"The report\"]))\n",
       "third-tools-pages: chat sends the player to the wrong tab",
       expect=QUIET, script=S)
mutate("SelftestLaunch.lua",
       " or who:find(\"^Manners_\")) then return end\n",
       ") then return end\n",
       "third-tools-pages: a module's refusal reads as a clean session",
       expect="par-trust: the launch report lists what the game refused Manners", script=S)
mutate("SelftestLaunch.lua",
       "\t\tlocal handled = known and okC == true and Plain(secure) == true\n",
       "\t\tlocal handled = known\n",
       "third-tools-pages: a hand-back command with no handler passes",
       expect="a hand-back command the client does not run as a secure one reads CHECK", script=S)
mutate("SelftestLaunch.lua",
       "\t\tlocal handled = known and okC == true and Plain(secure) == true\n",
       "\t\tlocal handled = known and _G.SlashCmdList[(name:gsub(\"^SLASH_\", \"\"):gsub(\"%d+$\", \"\"))] ~= nil\n",
       "third-tools-pages: the hand-back's handlers looked for where no client has them",
       expect="nothing targeted reads as the /cleartarget hand-back", script=S)

# ------------------------------------------------ the page's reset
mutate("Options/Advanced.lua",
       "\t\tif not (list.keep and list.keep(path)) then return true end\n",
       "\t\treturn true\n",
       "third-tools-pages: a reset that puts nothing back is offered",
       expect=P + "a page whose module is off offers no reset", script=S)

# ------------------------------------------------ Profiles
A = "AutoProfile.lua"
MADE = P + "a new profile's name typed lights the button that makes it"
mutate("Options/Window/WidgetsEntry.lua",
       "\tif typed then typed(box:GetText() or \"\") end\n",
       "",
       "third-tools-pages: a new profile's name never reaches its button",
       expect=MADE, script=S)
mutate("Options/Window/WidgetsEntry.lua",
       " and (text == \"\" or not TypingOnly(row)) then return true end\n",
       " then return true end\n",
       "third-tools-pages: Enter makes no profile",
       expect=MADE, script=S)
mutate(A,
       "\tpage.newName = \"\"\n",
       "",
       "third-tools-pages: the name stays in the box once the profile is made",
       expect=MADE, script=S)
mutate("Options/Window/WidgetsEntry.lua",
       "\t\tif Kept(row) and box:HasFocus() and",
       "\t\tif false and",
       "third-tools-pages: a name used by the button stays in the box that holds the focus",
       expect=P + "a name used by Duplicate leaves its box", script=S)
mutate("Options/Window/WidgetsEntry.lua",
       "\treturn LIVE[row.item.path] or TYPED[row.item.path] ~= nil\n",
       "\treturn TYPED[row.item.path] ~= nil\n",
       "third-tools-pages: a name used by Duplicate stays in its box",
       expect=P + "a name used by Duplicate leaves its box", script=S)
mutate(A,
       "\t\tif why and st.rules[st.chose.at] == name then why = nil end\n",
       "",
       "third-tools-pages: where a profile is used is said twice",
       expect=P + "the profile in use says where it is used once", script=S)
mutate(A,
       "\t\tif why and st.rules[st.chose.at] == name then why = nil end\n",
       "\t\twhy = nil\n",
       "third-tools-pages: why a profile is in use is never said",
       expect=P + "the profile in use says where it is used once", script=S)
mutate(A,
       "\targs.delete.hidden = InUse\n",
       "",
       "third-tools-pages: Delete is drawn dead for the profile in use",
       expect="profiles-qol: the window draws the manager", script=S)
