# The task-based options hierarchy and the modules' own pages.

S = "runscenarios.py"
N = "menu-overhaul: "

mutate("Options/Window/Layout.lua",
       'pages = { "people", "who", "quiet" } }',
       'pages = { "people", "who" } }',
       'menu-overhaul: a page of Buffing falls among the extras',
       expect='menu-overhaul: sidebar categories group pages by task', script=S)

mutate("Options/Window/Layout.lua",
       "\t\t\tkeep[\"general.modules\" .. name .. suffix] = true\n",
       "",
       "menu-overhaul: the module pages disappear from Simple view",
       expect=N + "the module pages stay available in Simple view", script=S)

mutate("Options/Window/Layout.lua",
       '\t\t{ "extras", "self", "combat", "services", "pet", "achievements" },\n',
       '',
       'menu-overhaul: the modules have no sidebar group',
       expect='menu-overhaul: sidebar categories group pages by task', script=S)

mutate("Modules.lua",
       "\t\ttable.insert(layout.sections, 1, lead)\n",
       "",
       "menu-overhaul: loaded module pages join Support",
       expect=N + "a module's state, Cancel change and Reload now lead its own page", script=S)

mutate('Options/Window/WindowChrome.lua',
       '\tif #UI.SectionPages(sec) == 1 then return sec.title end\n',
       '\tif #UI.SectionPages(sec) == 1 then return page.title end\n',
       'menu-overhaul: a page is not named as the rail names it',
       expect='menu-overhaul: a page is named as it is in the rail, one under a section with the section before it', script=S)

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

mutate('Options/Window/WindowRail.lua',
       '\treturn #listed > 1 and listed or {}\n',
       '\treturn listed\n',
       'menu-overhaul: a section of one page has a row under it',
       expect='menu-overhaul: a page is named as it is in the rail, one under a section with the section before it', script=S)
