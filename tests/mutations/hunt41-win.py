# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-win.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Options/Window/WidgetsEntry.lua',
       ('\tif Untouched(row) or Submit(row) then\n'
        '\t\tW.Settle(row)\n'),
       ('\tif Submit(row) then\n'
        '\t\tW.Settle(row)\n'),
       'hunt41-win: a box of lines writes its old text over a line set',
       expect='hunt41-win: a line set picked with the cursor in the box of lines is the one kept', script=S)

mutate('Options/Window/WidgetsEntry.lua',
       ('\tif not row.leaving and not Untouched(row) and not W.Off(row) then\n'),
       ('\tif not row.leaving and not W.Off(row) then\n'),
       'hunt41-win: a number box writes its old value over a reset',
       expect='hunt41-win: a number put back to its default stays there when its box lets go', script=S)

mutate('Options/Window/WidgetsTheme.lua',
       ('\tlocal now = p and p.style or ns.defaults.profile.prompt.style\n'),
       ('\tlocal now = p and p.style\n'),
       'hunt41-win: the default look tried is kept',
       expect="hunt41-win: logging out with the pointer on the default look's card keeps the chosen look", script=S)

mutate('Options/Window/WindowPage.lua',
       ('\t\tif ns.WindowWidgets.PickerUp() then _G.ColorPickerFrame:Hide() end\n'
        '\tend) end'),
       ('\tend) end'),
       'hunt41-win: a colour picker outlives its profile',
       expect='hunt41-win: Cancel in a colour picker left up over a profile switch leaves the new profile alone', script=S)

mutate('Options/Window/WidgetsChoice.lua',
       ('for n = 4, 31 do'),
       ('for n = 4, 5 do'),
       'hunt41-win: a sixth mouse button ends the wait',
       expect='hunt41-win: a mouse button past the fifth is taken as the key', script=S)

mutate('Options/Window/Window.lua',
       ('\tReleaseKeyboard()\n'
        '\tLetGrip()\n'),
       ('\tReleaseKeyboard()\n'),
       'hunt41-win: a window shut by its grip keeps its old scale',
       expect='hunt41-win: a window shut while its grip is held fits the screen when it opens again', script=S)
