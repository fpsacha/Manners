# Mutations for the move editor (Prompt/Move.lua, Prompt/MoveBar.lua, Modules/Combat/
# Placement.lua, Layout.lua and Moments.lua's attached frames, Modules/MyBuffs/
# Supplies.lua): Save and close, Close without saving and the question Escape asks,
# Undo and Redo, the grid's brightness and the lit lines, Shift and the screen's edges,
# attaching a frame beside the buff prompt, the place panel, the name only on a picked
# frame, H, the list of frames and the fight. Each names the scenario in
# tests/scenarios/move-editor.lua (or supplies.lua) that has to catch it.

S = "runscenarios.py"
N = "move-editor: "
SAVE = N + "Close without saving puts everything back, Save and close keeps it, and Escape asks once something moved"
UNDO = N + "Undo and Redo step back and forward through every change, by button and by Ctrl Z and Ctrl Y"
GRID = N + "Grid goes dim, bright, off and the lines round the pointer light up"
SHIFT = N + "Shift drags one way only, and the screen's edges and middle are snapped to in words"
ATTACH = N + "a card dropped in the slot beside the buff prompt attaches to it, glows the prompt, and moves with it"
PANEL = N + "the place panel sets where the prompt sits, its scale, and centres it across the screen"
LABEL = N + "a frame's name shows only while it is picked or under the pointer, and H puts the bar away"
LIST = N + "every frame of the move is listed, a frame that is off saying why"
FIGHT = N + "nothing is written and no key is taken in a fight"
BUTTON = N + "a fight button attached beside the buff prompt keeps its side when the prompt moves"
SUPPLIES = "supplies: attached beside the buff prompt it hangs on the prompt's spot, lets go where it sits, and Undo brings it back"
M = "Prompt/Move.lua"
B = "Prompt/MoveBar.lua"

# Save, discard and the question
mutate(M,
       "\t\telseif Mover.Dirty() then\n\t\t\tMover.Ask(true)\n",
       "\t\telseif false then\n\t\t\tMover.Ask(true)\n",
       "move-editor: Escape does not ask once something moved",
       expect=SAVE, script=S)
mutate(M,
       "\tif Mover.Dirty() then Mover.Revert() end\n",
       "\tif false then Mover.Revert() end\n",
       "move-editor: Close without saving keeps what was moved",
       expect=SAVE, script=S)
mutate(M,
       "\tundo, redo, lastStep = {}, {}, nil\n\tRestore(base)\n",
       "\tundo, redo, lastStep = {}, {}, nil\n",
       "move-editor: Revert puts nothing back",
       expect=SAVE, script=S)
mutate(M,
       "\t\tundo, redo, lastStep, base = {}, {}, nil, Mover.Snapshot()\n",
       "\t\tundo, redo, lastStep, base = {}, {}, nil, nil\n",
       "move-editor: the start of the move is not remembered",
       expect=SAVE, script=S)
mutate(B,
       "\tbar.done:SetOff(false)\n",
       "\tbar.done:SetOff(true)\n",
       "move-editor: with nothing moved there is no way out but Escape",
       expect=SAVE, script=S)
mutate(B,
       "\tbar.discard:SetText(L[\"Close without saving\"])\n",
       "\tbar.discard:SetText(L[\"Close\"])\n",
       "move-editor: Close does not say it closes without saving",
       expect=SAVE, script=S)

# Undo and Redo
mutate(M,
       "\tRestore(table.remove(undo))\n",
       "\ttable.remove(undo)\n",
       "move-editor: Undo puts nothing back",
       expect=UNDO, script=S)
mutate(M,
       "\tRestore(table.remove(redo))\n",
       "\ttable.remove(redo)\n",
       "move-editor: Redo does nothing again",
       expect=UNDO, script=S)
mutate(M,
       "\tlastStep = run and now or nil\n\tMover.Push(Mover.Snapshot())\n",
       "\tlastStep = run and now or nil\n",
       "move-editor: a change is no step of undo",
       expect=SAVE, script=S)
mutate(M,
       "\tredo = {}\n\tif Mover.PaintBar and open then Mover.PaintBar() end\n",
       "\tif Mover.PaintBar and open then Mover.PaintBar() end\n",
       "move-editor: a new change leaves what was undone to redo",
       expect=UNDO, script=S)
mutate(M,
       "\tif #undo == 0 or InCombatLockdown() then return false end\n",
       "\tif #undo == 0 then return false end\n",
       "move-editor: Undo works in a fight",
       expect=UNDO, script=S)
mutate(M,
       "\tif ctrl and (key == \"Z\" or key == \"Y\") then\n",
       "\tif false then\n",
       "move-editor: Ctrl Z and Ctrl Y do nothing",
       expect=UNDO, script=S)

# Grid and the lit lines
mutate(M,
       "\telse\n\t\tm.moveGridBright = true\n\tend\n",
       "\telse\n\t\tm.moveGridBright = nil\n\tend\n",
       "move-editor: Grid never goes bright",
       expect=GRID, script=S)
mutate(M,
       "\treturn middle and (bright and 0.5 or 0.3) or (bright and 0.2 or 0.08)\n",
       "\treturn middle and 0.3 or 0.08\n",
       "move-editor: the bright grid is as dim as the dim one",
       expect=GRID, script=S)
mutate(M,
       "\tif open and Mover.GridMode() ~= \"off\" then cx, cy = Cursor() end\n",
       "\tif open then cx, cy = Cursor() end\n",
       "move-editor: the lines round the pointer light with the grid off",
       expect=GRID, script=S)
mutate(M,
       "\t\tif at >= 0 and at <= sw then Seg(true, at, cx) end\n",
       "",
       "move-editor: no vertical line lights round the pointer",
       expect=GRID, script=S)

# Shift and the screen's edges
mutate(M,
       "\t\tif IsShiftKeyDown and IsShiftKeyDown() then\n\t\t\td.lock = ",
       "\t\tif false then\n\t\t\td.lock = ",
       "move-editor: Shift does not hold a drag to one way",
       expect=SHIFT, script=S)
mutate(M,
       "\t\tTry(-half, lo + EDGE, lo + EDGE, i == 1 and L[\"Near the left edge\"] or L[\"Near the bottom edge\"])\n",
       "",
       "move-editor: a drag does not snap to the screen's near edge",
       expect=SHIFT, script=S)
mutate(M,
       "\t\tTry(0, centre, centre, L[\"Middle of the screen\"])\n",
       "\t\tTry(0, centre, centre)\n",
       "move-editor: the middle of the screen is snapped to without a word",
       expect=SHIFT, script=S)

# Attach
mutate(M,
       "\t\tif math.abs(x - at[1]) <= 2 and math.abs(y - at[2]) <= 2 then return side end\n",
       "",
       "move-editor: no slot beside the buff prompt attaches",
       expect=ATTACH, script=S)
mutate(M,
       "\t\th.glow = on or nil\n",
       "\t\th.glow = nil\n",
       "move-editor: the buff prompt does not glow over the slot",
       expect=ATTACH, script=S)
mutate(M,
       "\tif d.attach then\n\t\td.spec.attachSet(d.attach)\n",
       "\tif false then\n\t\td.spec.attachSet(d.attach)\n",
       "move-editor: a drop in the slot attaches nothing",
       expect=ATTACH, script=S)
mutate(M,
       "\tif d.was then Mover.Detach(self, d.x, d.y) end\n",
       "",
       "move-editor: a dragged frame stays attached",
       expect=ATTACH, script=S)
mutate(M,
       "\t\t\t\tif at == side and id ~= notId then return id end\n",
       "\t\t\t\tif false then return id end\n",
       "move-editor: a side taken is not said to be taken",
       expect=ATTACH, script=S)
mutate("Modules/Combat/Moments.lua",
       "\t\t\t\tif x then own[slot.row.key] = { x = Round(x), y = Round(y) } end\n",
       "",
       "move-editor: an attached card is not put in its slot",
       expect=ATTACH, script=S)
mutate("Modules/Combat/Placement.lua",
       "\t\tm.promptX, m.promptY, m.places, m.attach = d.promptX, d.promptY, CopyPlaces(d.places), CopyFlat(d.attach)\n",
       "\t\tm.promptX, m.promptY, m.places = d.promptX, d.promptY, CopyPlaces(d.places)\n",
       "move-editor: Undo leaves a card attached",
       expect=ATTACH, script=S)
mutate(B,
       "\t\tspec.attachSet(side)\n\t\tMover.Say(Mover.AttachedText(side))\n",
       "\t\tMover.Say(Mover.AttachedText(side))\n",
       "move-editor: the panel's side attaches nothing",
       expect=ATTACH, script=S)
mutate("Modules/Combat/Layout.lua",
       "\t\tlocal ox, oy = ns.PromptMove.AttachOffset(side, size, size)\n",
       "\t\tlocal ox, oy = nil, nil\n",
       "move-editor: an attached fight button has no slot",
       expect=BUTTON, script=S)
mutate("Modules/Combat/Placement.lua",
       "\t\t\tLayout.AttachSet(def.key, side)\n\t\t\tSetSpot(def.key, nil)\n",
       "\t\t\tSetSpot(def.key, nil)\n",
       "move-editor: a fight button is not kept attached",
       expect=BUTTON, script=S)
mutate("Modules/MyBuffs/Supplies.lua",
       "\t\tbutton:SetPoint(\"CENTER\", PromptMove.Anchor(), \"CENTER\", ax, ay)\n",
       "\t\tbutton:SetPoint(\"CENTER\", UIParent, \"CENTER\", ax, ay)\n",
       "move-editor: an attached consumables button is not hung on the prompt's spot",
       expect=SUPPLIES, script=S)
mutate("Modules/MyBuffs/Supplies.lua",
       "\t\ts.point, s.relPoint, s.x, s.y, s.attach = d.point, d.relPoint, d.x, d.y, d.attach\n",
       "\t\ts.point, s.relPoint, s.x, s.y = d.point, d.relPoint, d.x, d.y\n",
       "move-editor: Undo leaves the consumables button attached",
       expect=SUPPLIES, script=S)

# The place panel
mutate(B,
       "\tspec.save(centre[1], at[2])\n",
       "\tspec.save(centre[1] + 5, at[2])\n",
       "move-editor: Centre across the screen is off the middle",
       expect=PANEL, script=S)
mutate(B,
       "\t\t\tif ns.ApplyPositionPreset then ns.ApplyPositionPreset(preset.key) end\n",
       "",
       "move-editor: a place under Where it sits is not applied",
       expect=PANEL, script=S)
mutate(M,
       "\tp.scale = value\n\tPrompt:ApplyStyle()\n",
       "\tPrompt:ApplyStyle()\n",
       "move-editor: the panel's scale sets nothing",
       expect=PANEL, script=S)
mutate(M,
       "\t\tp.point, p.relPoint, p.x, p.y, p.scale = d.point, d.relPoint, d.x, d.y, d.scale\n",
       "\t\tp.point, p.relPoint, p.x, p.y = d.point, d.relPoint, d.x, d.y\n",
       "move-editor: Undo leaves the scale as it was set",
       expect=PANEL, script=S)

# Names, H, the list
mutate(M,
       "\tart.name:SetShown(lit and true or false)\n",
       "\tart.name:SetShown(true)\n",
       "move-editor: every frame wears its name all the time",
       expect=LABEL, script=S)
mutate(M,
       "\t\tif Mover.ToggleBar then Mover.ToggleBar() end\n",
       "",
       "move-editor: H does not put the bar away",
       expect=LABEL, script=S)
mutate("Modules/MyBuffs/Supplies.lua",
       "\t\t\twhy = L[\"Turn on %s, in %s.\"]:format(L[\"Put consumables on a button of their own\"], L[\"My own buffs\"])\n",
       "\t\t\twhy = nil\n",
       "move-editor: a frame that is off gives no reason",
       expect=LIST, script=S)

# A fight
mutate(B,
       "\t\tif InCombatLockdown() then return end\n\t\tAsk():Show()\n",
       "\t\tAsk():Show()\n",
       "move-editor: the question is put in a fight",
       expect=FIGHT, script=S)

# In one spot
SPOT = N + "in one spot the spot's box attaches beside the buff prompt and the row starts there"
mutate("Modules/Combat/Moments.lua",
       "\t\t\tax, ay = Round(rx), Round(ry)\n",
       "",
       "move-editor: an attached spot does not start the row",
       expect=SPOT, script=S)
mutate("Modules/Combat/Moments.lua",
       "\tif not Layout.AttachGet(\"@row\") then\n\t\tm.promptX = Round((tonumber(m.promptX) or 0) - dx)\n",
       "\tif true then\n\t\tm.promptX = Round((tonumber(m.promptX) or 0) - dx)\n",
       "move-editor: moving the prompt pins an attached spot",
       expect=SPOT, script=S)
mutate("Modules/Combat/Moments.lua",
       "\tdb.moments.attach = nil\n\tMoments.rowAt = nil\n",
       "\tMoments.rowAt = nil\n",
       "move-editor: Reset all keeps what is attached",
       expect=SPOT, script=S)
