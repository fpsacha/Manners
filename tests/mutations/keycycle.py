# Keys that first become usable after the pull, and the hints that follow them.
C = "Clicks.lua"
K = "Modules/Combat/FightKey.lua"
R = "Modules/Combat/CureFight.lua"
S = "runscenarios.py"
PAGE = "fightkey: bar key: finding the macro after the pull takes its picks with it"
SHIFT = "fightkey: bar key: an explicit Shift binding wins only on its own page"
CURE = "curefight-promptkey: bar key: the label follows the macro to another button"

mutate(C, "ns.PromptKeys(header ~= nil)", "ns.PromptKeys(false)",
       "keycycle: ignore a page first visited in combat", expect=PAGE, script=S)
mutate(C, 'if pages:find("," .. initial .. ",", 1, true) then', "if true then",
       "keycycle: take a hidden button at the pull", expect=PAGE, script=S)
mutate(C, 'BarValue("HasVehicleActionBar") == true', "false",
       "keycycle: take a vehicle key before the driver runs",
       expect="fightkey: bar key: a vehicle already up at the pull keeps its key immediately", script=S)
mutate(K, "and taken and owner:First() then return taken", "and taken then return taken",
       "keycycle: report a spell while its binding is on a form bar", expect=PAGE, script=S)
mutate(K, "and paged[combo] then", "and false then",
       "keycycle: lose the Shift pick on pages with no explicit binding", expect=SHIFT, script=S)
mutate(C, "and not except:find(tag, 1, true) then", "then",
       "keycycle: override an explicit Shift binding with a generated pick", expect=SHIFT, script=S)
mutate(C, "for _, key in ipairs(order) do", "for _, key in ipairs({ order[1] }) do",
       "keycycle: ignore the remaining active side bar key",
       expect="curefight-promptkey: bar key: a side bar keeps a usable shortcut on the label", script=S)
mutate(R, "local routed = RoutedKey(first)", "local routed = first.keyLabel",
       "keycycle: omit the new shortcut from cure diagnostics", expect=CURE, script=S)
mutate(R, "if shift ~= first.shiftKey or ctrl ~= first.ctrlKey then", "if false then",
       "keycycle: leave the old modifier clause after moving the macro",
       expect="curefight-promptkey: bar key: moving the macro to a Shift key before the pull changes the cure", script=S)
