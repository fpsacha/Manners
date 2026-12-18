# Mutations for the My own buffs and My pet pages: tests/scenarios/menupass-self.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one rule back and
# names the scenario that objects.

S = "runscenarios.py"

mutate("Options/Advanced.lua",
       "\"groupBuffs.use\", \"groupBuffs.atLeast\",",
       "\"ownBuffs.pick\", \"groupBuffs.use\", \"groupBuffs.atLeast\",",
       "menupass-self: Who to buff's reset wipes the own-buff picks again",
       expect="menupass-self: Who to buff's reset leaves", script=S)

mutate("Modules/MyBuffs/Layout.lua",
       "\t\t\t\t\t{ \"who.ownApartKey\", indent = true },\n",
       "",
       "menupass-self: the consumables button's key is not placed",
       expect="menupass-self: the consumables button's key", script=S)

mutate("Modules/Pets/Options.lua",
       "local CARE = { \"who.beastCall\", \"who.beastRevive\", \"who.beastFeed\", \"who.beastMend\", \"who.beastMendFight\" }\n",
       "local CARE = { \"who.beastCall\", \"who.beastRevive\", \"who.beastFeed\", \"who.beastMendFight\", \"who.beastMend\" }\n",
       "menupass-self: the Mend Pet fight switch is moved away from Mend Pet",
       expect="menupass-self: Mend Pet's two switches", script=S)

mutate("Modules/Pets/Options.lua",
       "coreLayout.renamedFolds[\"who.myselfPetMoments\"] = \"pet.moments\"",
       "coreLayout.renamedFolds[\"who.myselfPetMoments\"] = nil",
       "menupass-self: a fold's saved state is lost when it moves page",
       expect="menupass-self: an open pet fold stays open", script=S)
