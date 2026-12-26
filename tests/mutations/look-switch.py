# Mutations for the looks put on after one another: tests/scenarios/look-switch.lua.
#
# Run by tests/selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "look-switch: every look draws the same after any other, and as it did before each moment"

mutate("Prompt/Panel.lua",
       "	if S.activeLook and S.activeLook ~= look then S.activeLook:Hide() end\n",
       "",
       "look-switch: the look before stays drawn under the new one",
       expect=P, script=S)
mutate("Looks/Fel.lua",
       "\tself:Rest()\n\tfor _, x in ipairs(self.own) do x:Hide() end\n",
       "\tself:Rest()\n",
       "look-switch: a look's own pieces stay when it is taken off",
       expect=P, script=S)
