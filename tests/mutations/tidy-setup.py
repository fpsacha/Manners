# Guided setup regressions in tests/scenarios/first-setup.lua.
F = "Options/Window/FirstSetup.lua"
M = "Prompt/Move.lua"
S = "runscenarios.py"

mutate(M, "\tif ns.FirstSetup then ns.FirstSetup.dragging = nil end\n", "",
       "tidy-setup: an interruption leaves later moves in guided mode",
       expect="a move interrupted by a pull or a lock leaves the next move independent", script=S)

mutate(M, "\tlocal setup, page = FromSetup(), returnPage\n", "\tlocal setup, page = nil, returnPage\n",
       "tidy-setup: Done forgets which window started the move",
       expect="Done on a guided move comes back to the place step", script=S)

mutate(F, '\tnext = function() return ns.Setup.Key() and L["Next"] or L["I will click it"] end,',
       '\tLeave = function() if ns.Setup.Key() then Prof().prompt.keycap = "show" end end,',
       "tidy-setup: walking past an existing binding overrides the look",
       expect="replaying setup with a key keeps the chosen look's keycap", script=S)

mutate(F, 'and key == ns.Setup.Key() and p.keycap == "look" then', 'and key == ns.Setup.Key() then',
       "tidy-setup: a chosen key overrides an explicit Hide",
       expect="a new key shows unless the player chose to hide it", script=S)

mutate(F, 'not chord or key == chord', 'not chord or key == chord or name == chord',
       "tidy-setup: a bare key counts as a modified binding",
       expect="practice checks modifiers and consumes only the exact bindings", script=S)

mutate(F, 'self:SetPropagateKeyboardInput(not matched)', 'self:SetPropagateKeyboardInput(true)',
       "tidy-setup: the practice key reaches the real prompt",
       expect="practice checks modifiers and consumes only the exact bindings", script=S)

mutate(F, 'window:SetScript("OnShow", function() ns.Guard("first setup", FS.Paint) end)',
       'window:SetScript("OnShow", function() if steps[at].key ~= "ready" then FS.Paint() end end)',
       "tidy-setup: restoring the game UI forgets the practice key",
       expect="practice resumes when the UI returns unless a fight began while hidden", script=S)

mutate(F, 'if fighting or InCombatLockdown() or not window.SetPropagateKeyboardInput then return end',
       'if not window.SetPropagateKeyboardInput then return end',
       "tidy-setup: the keyboard stays on through a pull",
       expect="practice offers only a click during combat or with a mouse binding", script=S)
