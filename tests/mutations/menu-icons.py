# Mutations for the spell icons in the options window (Widgets.lua, W.SpellIcon).

S = "runscenarios.py"
ICON = "menu-icons: a switch naming your spell wears its icon, one naming none wears nothing"

mutate("Options/Window/Widgets.lua",
       "\tif def and value == nil then return W.SpellIcon(W.Name(row)) end\n",
       "",
       "menu-icons: a switch naming a spell wears no icon",
       expect=ICON, script=S)
mutate("Options/Window/Widgets.lua",
       "\t\tif text:find(name, 1, true) then return names[name] end\n",
       "\t\treturn names[name]\n",
       "menu-icons: any words wear the first spell's icon",
       expect=ICON, script=S)
mutate("Options/Window/Widgets.lua",
       "\tif not icon then return text end\n",
       "\tif not icon then return \"|T0:16|t \" .. text end\n",
       "menu-icons: a dropdown naming no spell leads with an icon",
       expect=ICON, script=S)


mutate('Options/Window/WindowChrome.lua',
       '\tlocal middle, x = m.foot / 2 + 1, m.x\n',
       '\tlocal middle, x = m.foot / 2 + 1, m.x + 36\n',
       'window: the foot keeps room for a button that is not there',
       expect="window: the reset button is hidden on Profiles and Diagnostics", script=S)

FREE = "combat-actions: enabling a learned action exposes its option and one secure button"

mutate("Modules/Combat/Options.lua",
       "\t\thidden = function() return Off() or #Learned() == 0 or not Moved() end,\n",
       "\t\thidden = function() return Off() or #Learned() == 0 end,\n",
       "combat-actions: Reset position shows with nothing moved",
       expect=FREE, script=S)

RESET = "window: the reset button is hidden on Profiles and Diagnostics"
mutate('Options/Window/WidgetsDiag.lua',
       'Pressed(function() ns.Links.Show() end)',
       'Pressed(function() end)',
       "window: Links opens nothing",
       expect=RESET, script=S)
mutate("Options/Links.lua",
       "\t\tif userInput and self.fixed ~= nil then\n",
       "\t\tif false then\n",
       "window: a link's box keeps what is typed over it",
       expect=RESET, script=S)

VOICE = "start here: step 4 picks what is said, and says what it came to"
mutate("Options/Start.lua",
       "\t\t\t\thidden = function() return not HasClassBuffs() end,\n\t\t\t\tname = function()\n\t\t\t\t\treturn grey(L[\"A shortcut:",
       "\t\t\t\thidden = function() return true end,\n\t\t\t\tname = function()\n\t\t\t\t\treturn grey(L[\"A shortcut:",
       "options: the quick choice never says it is a shortcut",
       expect=VOICE, script=S)
