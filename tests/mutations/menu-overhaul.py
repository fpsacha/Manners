# The task-based options hierarchy and the modules' own pages.

S = "runscenarios.py"
N = "menu-overhaul: "

mutate("Options/Window/Layout.lua",
       '\t\t[2] = L["Buffing"],\n',
       "",
       "menu-overhaul: the sidebar has no Buffing category",
       expect=N + "sidebar categories group pages by task", script=S)

mutate("Options/Window/Layout.lua",
       "\t\t\tkeep[\"general.modules\" .. name .. suffix] = true\n",
       "",
       "menu-overhaul: the module pages disappear from Simple view",
       expect=N + "the module pages stay available in Simple view", script=S)

mutate("Options/Window/Layout.lua",
       "\t\t{ \"self\", \"combat\", \"services\", \"pet\", \"achievements\" },\n",
       "",
       "menu-overhaul: the modules have no sidebar group",
       expect=N + "sidebar categories group pages by task", script=S)

mutate("Modules.lua",
       "\t\ttable.insert(layout.sections, 1, lead)\n",
       "",
       "menu-overhaul: loaded module pages join Support",
       expect=N + "a module's state, Cancel change and Reload now lead its own page", script=S)

mutate("Options/Window/WindowChrome.lua",
       "\tif label then\n\t\tlabel:SetText((layout.groupLabels or {})[gi] or \"\")\n",
       "\tif label then\n\t\tlabel:SetText(\"\")\n",
       "menu-overhaul: category labels are built but never named",
       expect=N + "sidebar category labels paint above their groups", script=S)

mutate("Options/Window/Layout.lua",
       '\tlocal items = { base }\n',
       '\tlocal items = {}\n',
       "menu-overhaul: module switches move back to Home",
       expect=N + "module switches live on their own page", script=S)

mutate("Options/Start.lua",
       'return api ~= nil and api:ModuleState(id) == "on"',
       "return true",
       "menu-overhaul: a disabled module loses its description",
       expect=N + "disabled modules keep their descriptions visible", script=S)

mutate("Options/Window/Layout.lua",
       '\tif not SAID_BY_BLURB[page] then items[#items + 1] = base .. "Help" end\n\titems[#items + 1] = base .. "State"\n',
       '\titems[#items + 1] = base .. "State"\n\tif not SAID_BY_BLURB[page] then items[#items + 1] = base .. "Help" end\n',
       "menu-overhaul: what a module does comes after how it stands",
       expect=N + "a module's state, Cancel change and Reload now lead its own page", script=S)

mutate(
    "Options/Window/Layout.lua",
    '\t\t[4] = L["Optional modules"],\n',
    "",
    "menu-overhaul: the modules' pages fall in whatever order they load",
    expect="menu-overhaul: sidebar categories group pages by task",
    script="runscenarios.py",
)
