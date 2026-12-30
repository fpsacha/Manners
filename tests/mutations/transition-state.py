S = "runscenarios.py"
A = "autoprofile: a guided setup or a slider drag stays on one profile"
# Setup placement now also opens the standalone mover. Both checks protect
# this interval, so simulate overlooking placement in both of them.
mutate("AutoProfile.lua", 'setup and (setup.dragging or setup.IsOpen()) then return "window" end\n'
       '\tif ns.PromptMove and ns.PromptMove.Active() then return "window" end',
       'setup and setup.IsOpen() then return "window" end',
       "transition-state: switch profiles during setup.dragging", expect=A, script=S)
mutate("AutoProfile.lua", "setup and (setup.dragging or setup.IsOpen())", "setup and setup.dragging",
       "transition-state: switch profiles during setup.IsOpen()", expect=A, script=S)
mutate("AutoProfile.lua", 'if type(IsMouseButtonDown) == "function" and IsMouseButtonDown("LeftButton") then return "window" end',
       "", "transition-state: switch profiles during a drag", expect=A, script=S)
mutate("Options/Window/Window.lua", "local function FightStarting()\n\tlocal W = ns.WindowWidgets\n\tReleaseKeyboard()",
       "local function FightStarting()\n\tlocal W = ns.WindowWidgets\n\tW.StopCapture()",
       "transition-state: a box swallows combat keys",
       expect="window: combat releases the settings box but leaves chat alone", script=S)
mutate("Modules/MyBuffs/Supplies.lua", "\tArm(fresh)\n", "",
       "transition-state: a press uses a replacement trinket",
       expect="owntoys: a separate button follows the trinket to its new slot at the press", script=S)
mutate("Queue.lua", "if sweep.manaProfile ~= db or sweep.manaFloor ~= floor then",
       "if sweep.manaFloor ~= floor then", "transition-state: keep a different profile's mana margin",
       expect="mana floor: a changed threshold starts from the current reading", script=S)
mutate("Queue.lua", "if sweep.manaProfile ~= db or sweep.manaFloor ~= floor then",
       "if sweep.manaProfile ~= db then", "transition-state: the margin follows a lower floor",
       expect="third-mock: lowering the floor below a spell cost releases the group", script=S)
