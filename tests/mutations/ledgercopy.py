# The ledger's Copy names button (LedgerCopy.lua, Ledger.lua BuildFooter),
# each load-bearing part put back wrong and required to be caught by the
# scenario in tests/scenarios/ledgercopy.lua written for it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
TEXT = "ledgercopy: each name once, newest first, with its class"
BUTTON = "ledgercopy: the button opens the tab's names, selected and read-only"

mutate("LedgerCopy.lua",
       "\t\tif type(name) == \"string\" and name ~= \"\" and not seen[name] then\n",
       "\t\tif type(name) == \"string\" and name ~= \"\" then\n",
       "ledgercopy: a name is listed once for every row it has",
       expect=TEXT, script=S)
mutate("LedgerCopy.lua",
       "\t\t\tlines[#lines + 1] = class and (\"%s (%s)\"):format(name, class) or name\n",
       "\t\t\tlines[#lines + 1] = name\n",
       "ledgercopy: the class is left out",
       expect=TEXT, script=S)
mutate("LedgerCopy.lua",
       "\tfor _, e in ipairs(ns.Ledger.Entries(filter)) do\n",
       "\tfor _, e in ipairs(ns.Ledger.Entries(\"all\")) do\n",
       "ledgercopy: every tab copies the whole list",
       expect=TEXT, script=S)
mutate("Ledger.lua",
       "\twindow.copy:SetShown(#list > 0)\n",
       "\twindow.copy:SetShown(true)\n",
       "ledgercopy: the button shows on an empty list",
       expect=BUTTON, script=S)
mutate("Ledger.lua",
       "\tcopy:SetScript(\"OnClick\", function() ns.Guard(\"ledger copy\", ns.LedgerCopy.Show, filter) end)\n",
       "\tcopy:SetScript(\"OnClick\", function() ns.Guard(\"ledger copy\", ns.LedgerCopy.Show, \"all\") end)\n",
       "ledgercopy: the button copies the whole list whatever the tab",
       expect=BUTTON, script=S)
mutate("LedgerCopy.lua",
       "\t\tif userInput and self.fixed ~= nil then\n",
       "\t\tif false then\n",
       "ledgercopy: the box can be typed over",
       expect=BUTTON, script=S)
mutate("LedgerCopy.lua",
       "\t\tif key == \"C\" and (IsControlKeyDown() or (IsMetaKeyDown and IsMetaKeyDown())) then\n",
       "\t\tif key == \"C\" then\n",
       "ledgercopy: Copied shows for a plain C",
       expect=BUTTON, script=S)
