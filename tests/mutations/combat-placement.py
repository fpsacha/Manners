# Mutations for moving the row of fight cards (Modules/Combat/Placement.lua, Row.lua): the
# snap and its guide lines, the grid, nudges and their keys, a typed place, the move's end
# on Escape and at a fight's start. Each names the scenario in
# tests/scenarios/combat-placement.lua that has to catch it.

S = "runscenarios.py"
N = "combat-placement: "
SNAP = N + "snapping lines a card up with the others, the buff prompt, the middle and the grid"
DRAG = N + "the row is dragged as one box, snaps with a guide line, and is kept where it lands"
NUDGE = N + "the arrow keys nudge the row, Shift ten, over the buff prompt too, and never in a fight"
TYPED = N + "a typed place lands there, on the buff prompt too, and the row can be put back and sized"
END = N + "Escape or a fight's start ends the move, lets the keys go and keeps the place"
OLD = N + "places saved before are read as they were, and a scaled buff prompt places true"
TOOLS = N + "the grid and snap switches are in the options and on the bar"
TIMER = N + "a look shown goes by itself, the move stays until Done"

mutate("Prompt/Move.lua",
       "\t\tif d <= SNAP and (not bestD or d < bestD) then best, bestD, line, why = t - o, d, shown, label end\n",
       "\t\tif d <= SNAP and not bestD then best, bestD, line, why = t - o, d, shown, label end\n",
       "combat-placement: the first line in reach wins over a nearer one",
       expect=SNAP, script=S)
mutate("Prompt/Move.lua",
       "\t\tTry(-half, c + h + GAP, c + h + GAP, name and (i == 1 and L[\"Beside %s\"] or L[\"Just above %s\"]):format(name) or nil)\n",
       "",
       "combat-placement: no snap a gap beside another card",
       expect=SNAP, script=S)
mutate("Prompt/Move.lua",
       "\t\tTry(0, centre, centre, L[\"Middle of the screen\"])\n",
       "",
       "combat-placement: no snap to the middle of the screen",
       expect=SNAP, script=S)
mutate("Prompt/Move.lua",
       "\tif gridOn and centre then\n",
       "\tif centre then\n",
       "combat-placement: the grid snaps while it is off",
       expect=SNAP, script=S)
mutate("Prompt/Move.lua",
       "\tif best then return best, nil end\n",
       "\tif best then return v, nil end\n",
       "combat-placement: the grid snaps nothing",
       expect=SNAP, script=S)
mutate("Prompt/Move.lua",
       "\tGuides(gx, gy, d.px, d.py, wx, wy, side, d)\n",
       "\tGuides(nil, nil, d.px, d.py, wx, wy, side, d)\n",
       "combat-placement: no guide line while dragging",
       expect=DRAG, script=S)
mutate("Prompt/Move.lua",
       "\tlocal snapped = Mover.SnapOn() and not (IsAltKeyDown and IsAltKeyDown())\n",
       "\tlocal snapped = Mover.SnapOn()\n",
       "combat-placement: Alt does not drag freely",
       expect=DRAG, script=S)
mutate("Prompt/Move.lua",
       "function Mover.SnapOn() return Saved().moveSnap ~= false end\n",
       "function Mover.SnapOn() return true end\n",
       "combat-placement: Snap off still snaps",
       expect=DRAG, script=S)
mutate("Prompt/Move.lua",
       "\tlocal _, onto = d.spec.save(d.x, d.y)\n",
       "\tlocal _, onto = d.spec.save(d.x + 1, d.y)\n",
       "combat-placement: the drop is kept off where it snapped",
       expect=DRAG, script=S)
mutate("Prompt/Move.lua",
       "\tif onto ~= nil then\n\t\tFlash(frame)\n",
       "\tif true then\n\t\tFlash(frame)\n",
       "combat-placement: a nudge onto the buff prompt is refused",
       expect=NUDGE, script=S)
mutate("Prompt/Move.lua",
       "\t\tlocal step = (IsShiftKeyDown and IsShiftKeyDown()) and BIG or STEP\n",
       "\t\tlocal step = STEP\n",
       "combat-placement: Shift does not nudge ten",
       expect=NUDGE, script=S)
mutate("Prompt/Move.lua",
       "\tself:SetPropagateKeyboardInput(true)\nend\nMover.KeyDown = KeyDown\n",
       "\tself:SetPropagateKeyboardInput(false)\nend\nMover.KeyDown = KeyDown\n",
       "combat-placement: the move keeps every key from the game",
       expect=NUDGE, script=S)
mutate("Prompt/Move.lua",
       "local function KeyDown(self, key)\n\tif InCombatLockdown() then return end\n",
       "local function KeyDown(self, key)\n",
       "combat-placement: the move's keys work in a fight",
       expect=NUDGE, script=S)
mutate("Prompt/Move.lua",
       "\t\tif button == \"LeftButton\" and open then Select(self) end\n",
       "",
       "combat-placement: a click does not pick the row",
       expect=NUDGE, script=S)
mutate("Prompt/Move.lua",
       "\t\tif open then ns.Guard(GUARD, Mover.OpenPanel, self) end\n",
       "",
       "combat-placement: a right-click opens no typed place",
       expect=TYPED, script=S)
mutate("Prompt/Move.lua",
       "\t\telseif host and host.done then\n\t\t\tns.Guard(host.guard or GUARD, host.done)\n",
       "\t\telseif false then\n\t\t\tns.Guard(host.guard or GUARD, host.done)\n",
       "combat-placement: Escape does not end the move",
       expect=END, script=S)
mutate("Prompt/Move.lua",
       "\t\t\tkeys:EnableKeyboard(false)\n",
       "",
       "combat-placement: the keys stay taken after the move",
       expect=END, script=S)
mutate("Prompt/Move.lua",
       "function Mover.Cancel()\n\tlocal d = drag\n\tdrag = nil\n",
       "function Mover.Cancel()\n\tlocal d = drag\n",
       "combat-placement: a fight's start leaves the drag going",
       expect="a fight's start did not end the move", script=S)
mutate("Prompt/Move.lua",
       "\tif Mover.GridOn() then\n\t\tDrawGrid()\n",
       "\tif true then\n\t\tDrawGrid()\n",
       "combat-placement: Grid off still draws the grid",
       expect=TOOLS, script=S)
mutate("Prompt/Move.lua",
       "\tdb.moments[field] = db.moments[field] == false\n",
       "\tdb.moments[field] = db.moments[field] ~= false\n",
       "combat-placement: the bar's switches do nothing",
       expect=TOOLS, script=S)

LAYOUT = N + "Each where I drag it on the bar seeds every card where it sits and goes back to the layout before"

mutate("Modules/Combat/Placement.lua",
       "\tfunction spec.back() Groups.SavePlace(i, \"under\") end\n",
       "\tfunction spec.back() end\n",
       "combat-placement: Reset position leaves the row where it is",
       expect=TYPED, script=S)
mutate("Modules/Combat/Placement.lua",
       "\tfunction spec.scaleSet(value) return Groups.Resize(i, value * Groups.USUAL) end\n",
       "\tfunction spec.scaleSet() end\n",
       "combat-placement: the wheel sizes nothing",
       expect=TYPED, script=S)
mutate("Modules/Combat/Placement.lua",
       "\tfunction spec.restore() Moments.Place() end\n",
       "\tfunction spec.restore() end\n",
       "combat-placement: a drag given up leaves the row where it was held",
       expect=DRAG, script=S)
mutate("Modules/Combat/Placement.lua",
       "\tMover.Mouse(frame, false)\n",
       "",
       "combat-placement: the row's box takes the mouse after the move",
       expect=DRAG, script=S)
