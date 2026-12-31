# Mutations for the line that says who makes Manners (Options/Diagnostics.lua,
# Clicks.lua): it names the author's character and asks for nothing. Caught by
# tests/scenarios/about.lua.

S = "runscenarios.py"

mutate("Options/Diagnostics.lua",
       "\t\t\t\t\treturn L[\"Manners is made by %s, who plays on the NA RP-PvP server of WoW Forever.\"]\n\t\t\t\t\t\t:format(\"|cffffd100\" .. tostring(ns.AUTHOR) .. \"|r\")\n",
       "\t\t\t\t\treturn L[\"Manners is made by %s, who plays on the NA RP-PvP server of WoW Forever.\"]\n\t\t\t\t\t\t:format(\"|cffffd100\" .. \"somebody\" .. \"|r\")\n",
       "about: the line names nobody",
       expect="the line does not name the author's character", script=S)

mutate("Options/Window/WidgetsDiag.lua",
       "\t\trow.words:SetText(((about and Bind().Text(about, \"name\", true) or \"\"):gsub(",
       "\t\trow.words:SetText((((false) and Bind().Text(about, \"name\", true) or \"\"):gsub(",
       "about: the line on no page",
       expect="Help does not say who makes Manners", script=S)

mutate("Options/Window/WidgetsDiag.lua",
       "\t\t\thit:SetShown(at ~= nil and before + wide <= width)\n",
       "\t\t\thit:SetShown(at ~= nil)\n",
       "about: a name over two lines takes a click beside itself",
       expect="a name broken over two lines still takes a click", script=S)

mutate("Options/Window/WidgetsDiag.lua",
       "\t\tlocal y = math.ceil(W.TextHeight(row.words)) + 6\n",
       "\t\tlocal y = 23\n",
       "about: a long line runs into the build",
       expect="a long line is not given a second one", script=S)

mutate("Options/Diagnostics.lua",
       "\t\t\t\t\t\t:format(\"|cffffd100\" .. tostring(ns.AUTHOR) .. \"|r\")\n",
       "\t\t\t\t\t\t:format(\"|cffffffff\" .. tostring(ns.AUTHOR) .. \"|r\")\n",
       "about: the name not in gold",
       expect="the name is not in gold", script=S)

mutate("Locales/deDE.lua",
       "L[\"Manners is made by %s, who plays on the NA RP-PvP server of WoW Forever.\"] = \"Manners stammt von %s,",
       "L[\"Manners is made by %s, who plays on the NA RP-PvP server of WoW Forever.\"] = \"Manners stammt von fpsacha, als %s,",
       "about: a language names the account again",
       expect="the line names the account as well as the character", script=S)
