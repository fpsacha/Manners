# The text a player is still editing when another control repaints the page.
F = "Options/Window/WidgetsEntry.lua"
S = "runscenarios.py"

mutate(F,
       "not row.error and not row.pasteProfile then",
       "not row.error then",
       "entrypass: typing the profile name erases the pasted settings",
       expect="linesbox: a profile can be named after pasting its settings", script=S)

mutate(F,
       '\t\t\trow.frame:SetScript("OnHide", function() ns.Guard("options box", MultiEscape, box) end)\n',
       "",
       "entrypass: a refused paste stays after leaving the page",
       expect="the refused paste followed the player back to the page", script=S)

mutate(F,
       "\t\tif row.pasteProfile and row.pasteProfile ~= ns.db.profile then MultiEscape(box) end\n",
       "",
       "entrypass: a paste follows a switch to another profile",
       expect="the unaccepted list crossed profiles", script=S)

mutate(F,
       "Clamp((typed or Number(Bind().Value(row.item))) + by)",
       "Clamp(Number(Bind().Value(row.item)) + by)",
       "entrypass: nudging ignores the typed position",
       expect="Up ignored the typed position", script=S)

mutate(F,
       "if on and row.slider and row.box:HasFocus() then Leave(row) end",
       "if on and row.box:HasFocus() then Leave(row) end",
       "entrypass: pressing the nudge arrow forgets the draft",
       expect="Shift-click ignored the typed position", script=S)

mutate(F,
       "if not Untouched(row) then typed = NumberParse",
       "if true then typed = NumberParse",
       "entrypass: nudging an untouched box loses a newer position",
       expect="the untouched box overrode a newer position", script=S)
