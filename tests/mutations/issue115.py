# Mutations for GitHub issue 115: in a battleground on Forever the game hides
# the team's buffs for the whole match, so *Don't offer when the game hides
# their buffs* holds the whole team back, and Battle.Lines (/manners debug, the
# check-up) must say so. Caught by tests/scenarios/issue115.lua.

S = "runscenarios.py"

mutate("Battle.lua",
       "\tif Battle.HidesTeam(now) then\n",
       "\tif false then\n",
       "issue115: the battleground's lines leave out the switch that holds the team back",
       expect="nothing in the battleground's lines says the team is held back", script=S)

mutate("Battle.lua",
       " and f.verifiedOnly == true and f.whenBuffed ~= \"always\"\n",
       " and f.whenBuffed ~= \"always\"\n",
       "issue115: the battleground's lines name the switch while it is off",
       expect="the line names the switch while it is off", script=S)
