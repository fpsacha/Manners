# Search results and profile changes while a dropdown is open.
S = "runscenarios.py"

mutate("Options/Window/WindowChrome.lua",
       "header.snooze:IsShown() and not ns.GamepadActive() then SnoozeClicked(header.snooze)",
       "header.snooze:IsShown() then SnoozeClicked(header.snooze)",
       "tidy-search: a gamepad search toggles Snooze",
       expect="gamepad: finding Snooze leaves starting and stopping it to the player", script=S)

mutate("Options/Window/WindowSearch.lua",
       "function UI.Choose(ref)\n\tUI.LeaveSearch()\n",
       "function UI.Choose(ref)\n\tUI.CloseResults()\n\tif search.box then search.box:ClearFocus() end\n",
       "tidy-search: the pending search runs after choosing a result",
       expect="third-window: clicking a result cancels a search still waiting for typing to settle", script=S)

mutate("Options/Window/WidgetsChoice.lua",
       '\tchoicesRevision = choicesRevision + 1\n\tW.CloseList()\n',
       "\tchoicesRevision = choicesRevision + 1\n",
       "tidy-search: the open list carries over to another profile",
       expect="gamepad: changing profile puts away the open list", script=S)

mutate("Options/Window/WidgetsChoice.lua",
       'if revision == choicesRevision then ns.Guard("options menu", Pick, row, key) end',
       'ns.Guard("options menu", Pick, row, key)',
       "tidy-search: an old client menu writes to the next profile",
       expect="gamepad: a client menu opened before a profile switch cannot edit the new profile", script=S)
