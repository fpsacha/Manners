S = "runscenarios.py"
ROW = "tooltip: a hovered name follows the reason and expiry"
mutate("Prompt/Button.lua", "tostring(group.missing), tostring(group.low), ", "",
       "transition-tips: an open tooltip keeps the previous group count",
       expect="tooltip: a hovered group cast follows changing counts", script=S)
mutate("Prompt/Rows.lua", 'tostring(entry.reason) .. "\\1" .. lib.TooltipDetails(entry)',
       "lib.TooltipDetails(entry)", "transition-tips: a row keeps the previous reason", expect=ROW, script=S)
mutate("Prompt/Button.lua", 'RemainingText(entry.remaining) or "",', '"",',
       "transition-tips: an expiry never changes", expect=ROW, script=S)
mutate("Prompt/Button.lua", "\n\t\tself.tooltipFor = nil\n", "\n",
       "transition-tips: the last hover hides a group count change",
       expect="tooltip: a hovered group cast follows changing counts", script=S)
mutate("Prompt/Button.lua", "\t\trow.tooltipDetails = nil\n", "",
       "transition-tips: the last hover hides an expiry change", expect=ROW, script=S)
