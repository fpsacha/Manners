# Mutations for the one move mode (Prompt/Move.lua's PromptMove, Modules/Combat/
# Placement.lua, Modules/Combat/Moments.lua's Pin, Layout.lua's spots,
# Modules/MyBuffs/Supplies.lua). Each names the scenario in
# tests/scenarios/move-mode.lua that has to catch it.

S = "runscenarios.py"
N = "move-mode: "
CARDS = N + "dragging the buff prompt moves none of the combat cards"
ONE = N + "the one mode is opened by every Move and Done brings the options back on that page"
FIGHT = N + "a fight's start ends the mode cleanly and nothing opens after it"
BUTTONS = N + "break free and the cure are in the move, each moved alone and kept"
M = "Prompt/Move.lua"
P = "Modules/Combat/Placement.lua"

mutate(M,
       "\tfor _, f in ipairs(followers) do ns.Guard(\"prompt move followers\", f.pin, dx, dy) end\n",
       "",
       "move-mode: a drop of the prompt does not keep the fight buttons where they stand",
       expect=BUTTONS, script=S)
mutate(M,
       "\tif not anchor or (held and not first) or (InCombatLockdown() and not first) then return end\n",
       "\tif not anchor or (InCombatLockdown() and not first) then return end\n",
       "move-mode: the cards' spot follows the prompt while it is dragged",
       expect=CARDS, script=S)
mutate(P,
       "at.x, at.y = at.x - dx, at.y - dy end\n",
       "at.x, at.y = at.x + dx, at.y + dy end\n",
       "move-mode: a fight button's place is pinned the wrong way",
       expect=BUTTONS, script=S)
mutate("Modules/Combat/Row.lua",
       "\tf:SetPoint(\"CENTER\", UIParent, \"CENTER\", x, y)\n",
       "\tf:SetPoint(\"CENTER\", ns.Prompt.regions.button, \"CENTER\", x, y)\n",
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
mutate(P,
       "\t\tif not SetSpot(def.key, x, y) then\n",
       "\t\tif false then\n",
       "move-mode: a dropped fight button's place is not kept",
       expect=BUTTONS, script=S)
mutate("Modules/Combat/Layout.lua",
       "\t\tbutton:SetPoint(\"CENTER\", ns.PromptMove.Anchor(), \"CENTER\", x, y)\n",
       "\t\tbutton:SetPoint(\"LEFT\", relative, \"RIGHT\", GAP, 0)\n",
       "move-mode: a fight button ignores the place it was dragged to",
       expect=BUTTONS, script=S)
# --- review fixes: the mode's lifetime is PromptMove's, fight buttons with no card armed,
# --- fight buttons kept on screen, saved layouts kept, Move over a preview, no stale page
NOCARD = N + "with no combat card armed the fight buttons are in the move, and a prompt drop keeps it up"
RESET = N + "Reset all keeps the buff prompt in the move"
STAND = N + "a prompt drop leaves both fight buttons where they stand, as their frames say"
SAVED = N + "saved layouts stay exactly as they were on the upgrade, once"
AFTER = N + "Move after a setting's preview opens the mode"
STALE = N + "a lock by any road but Done leaves no page to come back to"
INIT = "Modules/Combat/Init.lua"

mutate(P,
       "\tfor _, seed in ipairs(seeds) do SetSpot(seed[1], seed[2], seed[3]) end\n\tReplaceFight()\n",
       "\tfor _, seed in ipairs(seeds) do SetSpot(seed[1], seed[2], seed[3]) end\n\tif #seeds > 0 then ReplaceFight() end\n",
       "move-mode: a button with a place already is not put again after the prompt moved",
       expect=STAND, script=S)
mutate(P,
       "\t\t\tif x then seeds[#seeds + 1] = { def.key, Round(x - dx), Round(y - dy) } end\n",
       "\t\t\tif x then SetSpot(def.key, Round(x - dx), Round(y - dy)) module.Replace() end\n",
       "move-mode: the cure is read after break free was put again",
       expect=STAND, script=S)
mutate(P,
       "\t\t\tlocal before = Mover.Snapshot()\n\t\t\tif Moments:ResetPosition() then\n\t\t\t\tMover.Push(before)\n\t\t\t\tReplaceFight()\n",
       "\t\t\tif Moments:ResetPosition() then\n\t\t\t\tReplaceFight()\n",
       "move-mode: Reset all forgets the places but leaves the buttons where they were dragged",
       expect="move-mode: Reset all is one undoable step and Discard restores every place", script=S)
mutate(P,
       "\tstart = function()\n\t\tjoined = true\n\t\tMoments.Preview(true)\n\t\tShowFight()\n\tend,\n",
       "\tstart = function()\n\t\tjoined = true\n\t\tMoments.Preview(true)\n\tend,\n",
       "move-mode: the fight buttons wait for a combat card",
       expect=NOCARD, script=S)
mutate(M,
       "\t\treturnPage = nil\n\t\tif Mover.IsOpen(HOST) then Mover.Close() end\n",
       "\t\tif Mover.IsOpen(HOST) then Mover.Close() end\n",
       "move-mode: a stale page waits for the next Done",
       expect=STALE, script=S)

# A fight button's handle keeps a size of its own, and wears the combat card look's face.
KEEP = N + "a click or a drag keeps break free and the cure on screen, their own size"
FACE = N + "break free and the cure wear the cards' frame with the spell's icon and name, only in the move"
mutate(P,
       "\thandle:SetSize(button:GetWidth(), button:GetHeight())\n",
       "",
       "move-mode: a fight handle has no size of its own",
       expect=KEEP, script=S)
mutate(P,
       "\thandle:SetPoint(\"CENTER\", button, \"CENTER\", 0, 0)\n",
       "\thandle:SetAllPoints(button)\n",
       "move-mode: a fight handle sized only by its anchors",
       expect=KEEP, script=S)
mutate(P,
       "\t\t\tspec.restore()\n\t\t\treturn false\n",
       "\t\t\treturn false\n",
       "move-mode: a refused drop leaves the button on its handle",
       expect=KEEP, script=S)
mutate(P,
       "h.face.frame:Show()",
       "",
       "move-mode: the fight buttons show no face",
       expect=FACE, script=S)
mutate(P,
       "\t\th.moverArt:Hide()\n\t\tif h.face then h.face.frame:Hide() end\n",
       "\t\th.moverArt:Hide()\n",
       "move-mode: a fight button's face outlives the move",
       expect=FACE, script=S)
mutate("Modules/Combat/MomentsCard.lua",
       "\t\tshot:SetTexture(sq.file)\n",
       "",
       "move-mode: the fight face ignores Neon",
       expect=FACE, script=S)
mutate(P,
       "h.moverArt.name:SetText(\"\")",
       "h.moverArt.name:SetText(def.label())",
       "move-mode: the fight buttons keep the overlapping top label",
       expect=FACE, script=S)
