# Mutations for the options menu's structure (1.15.19, phase 1):
# tests/scenarios/menu-structure.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one rule back and
# names the scenario that objects.

S = "runscenarios.py"

mutate("Options/Window/Layout.lua",
       "\t\t{ \"who\", \"people\", \"quiet\" },\n",
       "\t\t{ \"people\", \"who\", \"quiet\" },\n",
       "menu-structure: People comes before Buffs I give",
       expect="menu-structure: the sidebar's groups", script=S)

mutate("Options/Window/Layout.lua",
       "pageAliases = { skip = \"people\", modules = \"general\", fight = \"combat\", when = \"who\" },",
       "pageAliases = { modules = \"general\", fight = \"combat\", when = \"who\" },",
       "menu-structure: the old Who to skip id opens nothing",
       expect="menu-structure: a page that went", script=S)

mutate("Options/Window/Search.lua",
       " or Has(entry.aliases, query) then return 3 end",
       " then return 3 end",
       "menu-structure: the old page names are not search words",
       expect="menu-structure: the old page names", script=S)

mutate("Modules.lua",
       "return not InCombatLockdown() or loaded[id] == nil",
       "return true",
       "menu-structure: a loaded module's switch is live in a fight",
       expect="menu-structure: a loaded module's switch", script=S)

mutate("Options/Window/WindowChrome.lua",
       "sw.pending = api ~= nil and api:ModulePending(sw.module) == true",
       "sw.pending = false",
       "menu-structure: the row never says Reload pending",
       expect="menu-structure: a module's switch asks", script=S)

mutate("Options/Window/WindowChrome.lua",
       "\t\tUI.Refresh()\n\tend))\n\tsw:SetScript(\"OnEnter\"",
       "\t\tUI.Refresh()\n\t\tReloadUI()\n\tend))\n\tsw:SetScript(\"OnEnter\"",
       "menu-structure: the module's switch reloads by itself",
       expect="menu-structure: a module's switch asks", script=S)

mutate("Options/Window/WindowRail.lua",
       '\t\t\tif sec.foot then\n',
       '\t\t\tif false then\n',
       'menu-structure: Help follows the list',
       expect='menu-structure: Help stands at the foot of the rail', script=S)
