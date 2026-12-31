# Mutations for The prompt's and Fight's settings and the switch toggle: the switch's knob and
# its amber following its value (Widgets.lua). Caught by tests/scenarios/options-tabs.lua.

S = "runscenarios.py"



mutate("Options/Window/Widgets.lua",
       '\tif box.isOn then\n\t\tbox.knob:SetPoint("RIGHT"',
       '\tif not box.isOn then\n\t\tbox.knob:SetPoint("RIGHT"',
       "options-tabs: the knob sits on the wrong side",
       expect="options-tabs: a toggle draws as a switch whose knob side follows its value", script=S)

mutate("Options/Window/Widgets.lua",
       '\tbox.onFace:SetAlpha(p)\n',
       '\tbox.onFace:SetAlpha(0)\n',
       "options-tabs: the switch's track is never amber",
       expect="options-tabs: a toggle draws as a switch whose knob side follows its value", script=S)

