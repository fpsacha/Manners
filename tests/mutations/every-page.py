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
       "every-page: Top-ups and When I hold back go from a character with nothing to cast",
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
       "\tfor _, row in ipairs(ns.MOMENTS and ns.MOMENTS[ns.caps.class] or {}) do\n\t\tif m[row.key] == true and usual[row.key] ~= true then on = on + 1 end\n",
       "\tfor key, v in pairs(m) do\n\t\tif v == true and usual[key] ~= true then on = on + 1 end\n",
       "every-page: what is kept beside the cards is counted as one",
       expect=P + "what is kept beside the cards, or another class's, is not counted as a card", script=S)
LATER = P + "an action not learned yet is switched on ahead, and leaves the list once learned"
mutate("Modules/Combat/Options.lua",
       "\t\t\tlater.hidden = function() return Off() or not ns.Moments.Later(row.key) end\n",
       "\t\t\tlater.hidden = Off\n",
       "every-page: a learned action stays under Not learned yet",
       expect=LATER, script=S)
mutate("Modules/Combat/Options.lua",
       "\t\tif section.key == \"combat.later\" then\n",
       "\t\tif section.key == \"combat.later\" and #Learned() > 0 then\n",
       "every-page: a new character is not told what is coming",
       expect=LATER, script=S)
mutate("Modules/Combat/Options.lua",
       "= function() return #Learned() == 0 end end\n",
       "= true end\n",
       "every-page: the simple view keeps the whole list of what is to be learned",
       expect=LATER, script=S)
mutate("Options/Window/Widgets.lua",
       "\tb.label:SetShadowColor(0, 0, 0, gold and 0 or 1)\n",
       "\tb.label:SetShadowColor(0, 0, 0, 1)\n",
       "every-page: dark words on gold are doubled by their shadow",
       expect=P + "dark words on a gold button have no black shadow behind them", script=S)
mutate("Options/Start.lua",
       "\t\t\t\thidden = function() return P().locked end,\n",
       "",
       "every-page: Lock it over a locked prompt",
       expect="the unlocked warning is up over a locked prompt", script=S)
