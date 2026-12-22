# Let my clicks through the cards (moments.clickThrough).
S = "runscenarios.py"
P = "combat-clickthrough: "
OFF = P + "off by default, an armed card takes the mouse in a fight"
ON = P + "on, the card takes no click from the pull and the cover stays down"
OUT = P + "out of a fight the card takes the mouse whatever the switch"
OPT = P + "the option is on the Combat page and in the reset list"

mutate("Core.lua",
       "\t\t\tclickThrough = false,",
       "\t\t\tclickThrough = true,",
       "combat-clickthrough: on by default",
       expect=OFF, script=S)
mutate("Modules/Combat/Moments.lua",
       "not (fight and type(m) == \"table\" and m.clickThrough == true)",
       "not (type(m) == \"table\" and m.clickThrough == true)",
       "combat-clickthrough: the switch also holds the mouse out of a fight",
       expect=OUT, script=S)
mutate("Modules/Combat/Moments.lua",
       "not (fight and type(m) == \"table\" and m.clickThrough == true)",
       "true",
       "combat-clickthrough: the switch is ignored",
       expect=ON, script=S)
mutate("Modules/Combat/Options.lua",
       "\t\t\tns.db.profile.moments.clickThrough = value == true",
       "\t\t\tns.db.profile.moments.clickThrough = false",
       "combat-clickthrough: the option writes nothing",
       expect=OPT, script=S)
mutate("Modules/Combat/Options.lua",
       "\"moments.alertSound\", \"moments.clickThrough\",",
       "\"moments.alertSound\",",
       "combat-clickthrough: not in the reset list",
       expect=OPT, script=S)
mutate("Modules/Combat/Options.lua",
       "\"appearance.combatActionSound\", \"appearance.combatActionClickThrough\",",
       "\"appearance.combatActionSound\",",
       "combat-clickthrough: not on the Combat page",
       expect=OPT, script=S)
