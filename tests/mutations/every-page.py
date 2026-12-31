"""Every page is there for every character from the first level (every-page.lua): the menu
went by whether there was something to cast that day."""

S = "runscenarios.py"
P = "every-page: "
ALL = P + "a character who knows nothing yet has every page and its controls"
NOPROMPT = "function() return not ns.OptionsPage.HasPrompt() end"

mutate("Options/Look.lua",
       "\t\t-- spell or an item in the bags is a page nobody finds again.\n",
       "\t\t-- spell or an item in the bags is a page nobody finds again.\n\t\thidden = " + NOPROMPT + ",\n",
       "every-page: Prompt look goes from a character with nothing to cast",
       expect=ALL, script=S)
mutate("Options/When.lua",
       "\t\tname = TAB.when,\n\t\torder = 3,\n",
       "\t\tname = TAB.when,\n\t\torder = 3,\n\t\thidden = " + NOPROMPT + ",\n",
       "every-page: When I hold back goes from a character with nothing to cast",
       expect=ALL, script=S)
mutate("Options/Shared.lua",
       "\t\thidden = function() return also ~= nil and not also() end,\n",
       "\t\thidden = " + NOPROMPT + ",\n",
       "every-page: no Move for a character with nothing to cast",
       expect=ALL, script=S)
mutate("Modules/Combat/Options.lua",
       "\t\tdisabled = function() return InCombatLockdown() or not ns.Moments.AnyArmed() end,\n\t\thidden = Off,\n",
       "\t\tdisabled = function() return InCombatLockdown() or not ns.Moments.AnyArmed() end,\n\t\thidden = function() return Off() or #Learned() == 0 end,\n",
       "every-page: where the cards sit is hidden until an action is learned",
       expect=ALL, script=S)
mutate("Options/Shared.lua",
       "\tfor _, row in ipairs(ns.MOMENTS and ns.MOMENTS[ns.caps.class] or {}) do\n\t\t-- (One this client hides what it waits for lights for nobody.)\n\t\tif m[row.key] == true and usual[row.key] ~= true and ns.Moments.CanLight(row) then\n",
       "\tfor key, v in pairs(m) do\n\t\tif v == true and usual[key] ~= true then on = on + 1 end\n\t\tlocal row = { key = \"none\" }\n\t\tif false then\n",
       "every-page: what is kept beside the cards is counted as one",
       expect=P + "what is kept beside the cards, or another class's, is not counted as a card", script=S)
LATER = P + "an action not learned yet is switched on ahead, and has its own tile once learned"
mutate("Modules/Combat/Options.lua",
       "\t\t\tlater.hidden = function() return Off() or not ns.Moments.Later(row.key) end\n",
       "\t\t\tlater.hidden = Off\n",
       "every-page: a learned action stays under Not learned yet",
       expect=LATER, script=S)
mutate("Modules/Combat/Options.lua",
       "\t\t\tfor _, name in ipairs({ \"On\", \"Status\" }) do layout.simple.items[\"appearance.combatAction\" .. name] = true end\n",
       "",
       "every-page: the simple view of a new character has nothing to pick",
       expect=LATER, script=S)
mutate("Options/Window/Widgets.lua",
       '\tb.label:SetShadowColor(0, 0, 0, gold and 0 or 0.8)\n',
       '\tb.label:SetShadowColor(0, 0, 0, 0.8)\n',
       "every-page: dark words on gold are doubled by their shadow",
       expect=P + "dark words on a gold button have no black shadow behind them", script=S)
mutate("Options/Start.lua",
       "\t\t\t\thidden = function() return P().locked end,\n",
       "",
       "every-page: Lock it over a locked prompt",
       expect="the unlocked warning is up over a locked prompt", script=S)
TAUGHT = P + "only what the class is taught is to be learned, each spell once"
mutate("Modules/Combat/Moments.lua",
       " and (row.category == nil or row.later ~= nil)\n",
       "\n",
       "every-page: a rune's or a creature's spell is promised to a class",
       expect=TAUGHT, script=S)
mutate("Modules/Combat/Moments.lua",
       "return not seen[name] and not (mine and mine.byName[name]) end\n",
       "return not (mine and mine.byName[name]) end\n",
       "every-page: one spell twice under Not learned yet",
       expect=TAUGHT, script=S)
mutate("Modules/Combat/Moments.lua",
       "\t\tif row.key == key or name and row.later ~= nil and Moments.NameOf(row.key) == name then\n",
       "\t\tif row.key == key then\n",
       "every-page: a heal's twin stays off when it is the one learned",
       expect=TAUGHT, script=S)
mutate("Core.lua",
       "\tif #castable == 0 and caps.anyKnown ~= true then castable = ns.GetClassBuffs(playerClass) or {} end\n",
       "",
       "every-page: a new warrior is asked about passers-by",
       expect=P + "a new warrior is not asked about passers-by", script=S)
mutate("Options/Window/WindowRail.lua",
       "\t\tif id ~= UI.page and UI.PageListed(id) then return UI.ShowPage(id) end\n",
       "\t\tif id == UI.page then return end\n",
       "every-page: Simple view keeps a page it empties",
       expect=P + "Simple view leaves a page it empties, for one that has something", script=S)
STATE = P + "a line under a page's name says only what is on the page"
mutate("Options/Window/Layout.lua",
       "\"when.hideFishing\", \"when.hideCrafting\", \"when.hideInFight\" }) do\n\t\t\t\tlocal item = ns.WindowBind.Item(path)\n\t\t\t\tif item and not ns.WindowBind.Hidden(item) and ns.WindowBind.Value(item) == true then",
       "\"when.hideFishing\", \"when.hideCrafting\", \"when.hideInFight\" }) do\n\t\t\t\tlocal item = ns.WindowBind.Item(path)\n\t\t\t\tif item and ns.WindowBind.Value(item) == true then",
       "every-page: rules nobody can see are counted",
       expect=STATE, script=S)
mutate("Options/Window/Layout.lua",
       "\t\t\tif not ns.OptionsPage.HasClassBuffs() then return nil end\n\t\t\tlocal sources, on",
       "\t\t\tlocal sources, on",
       "every-page: People says what a hunter's page does not have",
       expect=STATE, script=S)
mutate("Options/Window/Layout.lua",
       "\t\t\treturn OwnClass() ~= \"HUNTER\" and ns.ModuleActive(\"pets\") == true and (not small or ns.WindowUI.Hidden(small))\n",
       "\t\t\treturn false\n",
       "every-page: Pets is there for a class with none and no journal",
       expect=ALL, script=S)

mutate("Prompt/Refresh.lua", " and icon ~= QUESTION and not", " and not",
       "every-page: a sample wears the red question mark",
       expect=P + "the sample is a spell this client has a picture for", script=S)
