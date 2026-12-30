# Profile-owned notices, changes during dispatch and interrupted migrations.
def fault(old, new, label, case):
    mutate("Modules.lua", old, new, "modcycle: " + label,
           expect="modcycle: " + case, script="runscenarios.py")


fault("if moduleWelcomeToken and not CurrentToken(moduleWelcomeToken) then", "if false then",
      "a seen profile inherits a chooser", "a seen profile never inherits the open chooser")
fault("\t\tif token.presented and CurrentToken(token) then return true end\n", "",
      "the login timer closes a retried chooser", "a retry never dismisses an already visible chooser")
fault("callbacks[event] = #kept > 0 and kept or nil",
      "for i = 1, #list do list[i] = kept[i] end",
      "removal shifts the next callback out of reach", "a listener can leave while a module event is being delivered")
fault("if not one.removed then", "if true then",
      "a pending call still runs after removal", "a removed listener is skipped without losing the next one")
for module, flag in (("mybuffs", "ownDone"), ("services", "servicesDone")):
    case = "a missing folder never re-enables " + module
    fault("if not " + flag + " and Legacy", "if Legacy",
          "retry changes " + module + " a second time", case)
    fault('\t\tprofile[marker]["' + module + ':" .. character] = nil\n', "",
          "the temporary mark for " + module + " outlives the migration", case)
