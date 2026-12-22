# Mutations for the line said once when resting holds your own buffs back
# (Hints.lua). Caught by tests/scenarios/resting-hint.lua.

S = "runscenarios.py"

mutate("Hints.lua",
       "return profile ~= nil and ns.MyselfHeldBack(profile, now) == \"resting\" and SomethingOfYours",
       "return profile ~= nil and SomethingOfYours",
       "resting-hint: said wherever you are",
       expect="said out in the world, where nothing is held back", script=S)

mutate("Hints.lua",
       "return profile ~= nil and ns.MyselfHeldBack(profile, now) == \"resting\" and SomethingOfYours",
       "return profile ~= nil and ns.MyselfHeldBack(profile, now) ~= nil and SomethingOfYours",
       "resting-hint: said for any hold, Myself off included",
       expect="said with Myself switched off", script=S)

mutate("Hints.lua",
       " == \"resting\" and SomethingOfYours(profile, now)\n",
       " == \"resting\"\n",
       "resting-hint: said with nothing of yours missing",
       expect="said with nothing of yours missing", script=S)

mutate("Hints.lua",
       "\tif type(hints) == \"table\" and hints.resting then return false end\n",
       "",
       "resting-hint: said at every login",
       expect="said a second time to the same character", script=S)

mutate("Hints.lua",
       "\thints.resting = true\n\tns.addon:Print",
       "\tns.addon:Print",
       "resting-hint: the once never written down",
       expect="said a second time to the same character", script=S)

mutate("Hints.lua",
       "\t\t\"|cffffd100\" .. L[\"Remind me of my own buffs in cities and inns\"] .. \"|r\", \"|cffffd100\" .. ns.TabName(\"who.ownCities\") .. \"|r\"))\n",
       "\t\t\"|cffffd100\" .. L[\"Remind me of my own buffs in cities and inns\"] .. \"|r\", \"\"))\n",
       "resting-hint: the page not named",
       expect="the line does not say which page the switch is on", script=S)

mutate("Hints.lua",
       "\t\tif ns.OwnVerdict(family, ctx) then return true end\n",
       "\t\tif ns.OwnVerdict(family, ctx) == nil then return true end\n",
       "resting-hint: missing read the wrong way round",
       expect="resting with tracking off, the line was not said", script=S)
