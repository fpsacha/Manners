# The edge hunt of 2026-12-16 (tests/scenarios/edges-fixes.lua): each fix put
# back has to be caught by the scenario that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"

# A shout armed at the pull made a rota of one again: the first press of the
# fight takes the macro off the button.
mutate("Prompt/Fight.lua",
       "\tif top.buff.selfCast then return end\n",
       "",
       "edges-fix: a shout at the pull is a rota of one",
       expect="edges-fix: a shout on the prompt at the pull is cast by every press of the fight",
       script=S)

# Edit Mode closing locks only the profile active then, not the one it unlocked.
mutate("Prompt/Button.lua",
       "\t\tif was and was ~= p then was.locked = true end\n",
       "",
       "edges-fix: Edit Mode closing forgets the profile it unlocked",
       expect="edges-fix: Edit Mode closing locks the profile it unlocked, after a profile switch inside it",
       script=S)

# The battleground's lines decided from C_Secrets merely being there.
mutate("Battle.lua",
       "ns.caps and ns.caps.secretRestrictions == true and type(f) == \"table\"",
       "ns.caps and ns.caps.hasSecrets and type(f) == \"table\"",
       "edges-fix: the battleground's lines say the game hides buffs wherever C_Secrets exists",
       expect="edges-fix: a battleground's lines do not say the game hides the team's buffs where it hides nothing",
       script=S)

# A recast over a buff still worn dropped at the subevent compare.
mutate("Favours.lua",
       "\t\tif subevent ~= \"SPELL_AURA_APPLIED\" and subevent ~= \"SPELL_AURA_REFRESH\" then return end\n",
       "\t\tif subevent ~= \"SPELL_AURA_APPLIED\" then return end\n",
       "edges-fix: the combat log reads only a first landing, not a recast",
       expect="edges-fix: a buff cast again over one you wear is read off the combat log",
       script=S)
