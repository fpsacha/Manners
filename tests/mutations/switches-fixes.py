# The raid thank switch and the login line switch.

S = "runscenarios.py"

mutate("Favours.lua",
       "if p and p.thankNotInRaid == true and not ns.InBattleground()\n",
       "if false and not ns.InBattleground()\n",
       "switches-fix: thanks go in a raid with the raid switch on",
       expect="switches-fix: no thank in a raid with the raid switch on", script=S)

mutate("Core.lua",
       "if not off and (greeted or self.db.profile.loginLine == false) then\n",
       "if not off and greeted then\n",
       "switches-fix: the login line is said with its switch off",
       expect="switches-fix: unticked, no line is said at login", script=S)
