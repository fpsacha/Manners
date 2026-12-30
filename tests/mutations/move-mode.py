# Mutations for the one move mode (Prompt/Move.lua's PromptMove, Modules/Combat/
# Placement.lua, Modules/Combat/Moments.lua's Pin, Layout.lua's spots,
# Modules/MyBuffs/Supplies.lua). Each names the scenario in
# tests/scenarios/move-mode.lua that has to catch it.

S = "runscenarios.py"
N = "move-mode: "
CARDS = N + "dragging the buff prompt moves none of the combat cards"
ONE = N + "the one mode is opened by every Move and Done brings the options back on that page"
FIGHT = N + "a fight's start ends the mode cleanly and nothing opens after it"
ALONE = N + "break free alone in its group is moved alone, on the screen's own places, and stays when the prompt moves"
M = "Prompt/Move.lua"
P = "Modules/Combat/Placement.lua"

mutate(M,
       "\tif not anchor or (held and not first) or (InCombatLockdown() and not first) then return end\n",
       "\tif not anchor or (InCombatLockdown() and not first) then return end\n",
       "move-mode: the cards' spot follows the prompt while it is dragged",
       expect=CARDS, script=S)
mutate("Modules/Combat/Groups.lua",
       "\t\tf:SetPoint(\"CENTER\", UIParent, \"CENTER\", p.x, p.y)\n",
       "\t\tf:SetPoint(\"CENTER\", ns.Prompt.regions.button, \"CENTER\", p.x, p.y)\n",
       "move-mode: the cards hang on the prompt itself",
       expect=CARDS, script=S)
mutate(M,
       "\treturnPage = open and page or nil\n",
       "\treturnPage = nil\n",
       "move-mode: Done does not come back to the page the move began on",
       expect=ONE, script=S)
mutate(M,
       "\tif open and ns.CloseOptions and db.enabled then ns.Guard(\"options close\", ns.CloseOptions) end\n",
       "",
       "move-mode: the options window stays over the move",
       expect=ONE, script=S)
mutate("Options/Shared.lua",
       "\t\t\tif ns.PromptMove then ns.PromptMove.Begin() end\n",
       "\t\t\tns.addon:HandleSlash(\"unlock\")\n",
       "move-mode: Look's Move opens a mode of its own, with no way back",
       expect=ONE, script=S)
mutate(M,
       "\tlocal db = ns.db and ns.db.profile\n\tif was and db and db.prompt.locked == false and not (Prompt.EditUnlocked and Prompt:EditUnlocked()) then\n\t\tdb.prompt.locked = true\n\tend\n",
       "",
       "move-mode: a fight leaves the prompt unlocked, so the move comes back after it",
       expect=FIGHT, script=S)
# --- review fixes: the mode's lifetime is PromptMove's, fight buttons with no card armed,
# --- fight buttons kept on screen, saved layouts kept, Move over a preview, no stale page
NOCARD = N + "with no combat card armed the fight buttons are in the move, and a prompt drop keeps it up"
RESET = N + "Reset all keeps the buff prompt in the move"
SAVED = N + "saved layouts stay exactly as they were on the upgrade, once"
AFTER = N + "Move after a setting's preview opens the mode"
STALE = N + "a lock by any road but Done leaves no page to come back to"
INIT = "Modules/Combat/Init.lua"

mutate(P,
       "\t\t\tif Moments:ResetPosition() then Mover.Push(before) end\n",
       "",
       "move-mode: Reset all resets nothing",
       expect="move-mode: Reset all is one undoable step and Discard restores every place", script=S)
mutate(P,
       "\tstart = function()\n\t\tjoined = true\n\t\tMoments.Preview(true)\n\tend,\n",
       "\tstart = function()\n\t\tjoined = true\n\t\tif Moments.Selected then Moments.Preview(true) end\n\tend,\n",
       "move-mode: the fight buttons wait for a combat card",
       expect=NOCARD, script=S)
mutate(M,
       "\t\treturnPage = nil\n\t\tif Mover.IsOpen(HOST) then Mover.Close() end\n",
       "\t\tif Mover.IsOpen(HOST) then Mover.Close() end\n",
       "move-mode: a stale page waits for the next Done",
       expect=STALE, script=S)

# Break free's picture in the move, and its place.
mutate(P,
       "\t\tif f then f:SetShown(at ~= nil and at ~= false) end\n",
       "",
       "move-mode: a fight button's picture outlives the move",
       expect=ALONE, script=S)
mutate(P,
       "\tfunction spec.save(x, y) return Groups.Move(i, x, y) end\n",
       "\tfunction spec.save(x, y) return Groups.Move(1, x, y) end\n",
       "move-mode: a drop moves the first group, whichever was dragged",
       expect=ALONE, script=S)
mutate("Modules/Combat/MomentsCard.lua",
       "\t\tshot:SetTexture(sq.file)\n\t\tshot:SetBlendMode",
       "\t\tshot:Hide()\n\t\tshot:SetBlendMode",
       "move-mode: the fight face ignores Neon",
       expect=ALONE, script=S)
