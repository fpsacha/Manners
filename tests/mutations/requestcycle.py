def fault(old, new, label, scenario):
    mutate("Requests.lua", old, new, "requestcycle: " + label,
           expect="requestcycle: " + scenario, script="runscenarios.py")


fault("if ns.caps.unitNameIsSurname and called[at + 1] then", "if false then",
      "the first word takes a full address", "a public request addressed to a namesake stays with them")
fault("not item and wanted and Called(wanted)", "wanted and Called(wanted)",
      "a polite line asks for a linked item", "a linked item is no buff even in a polite line")
fault('if sender:find("-", 1, true) then sender = ns.FiledSender(sender) end', "",
      "the home realm remains in chat", "a matching home realm still replaces a paired request")
fault("if short == first and short ~= sender and not ns.caps.unitNameIsSurname then", "if false then",
      "the player's name swallows another realm", "a foreign namesake is not the player")
fault("if not ns.caps.unitNameIsSurname or Qualified(request.name) and Qualified(name) then",
      "if Qualified(request.name) and Qualified(name) then",
      "a local unit takes a foreign request", "a foreign request waits for the right nameplate")
fault("if not ns.caps.unitNameIsSurname or Qualified(request.name) and Qualified(name) then",
      "if Qualified(request.name) then",
      "a foreign unit takes a local request", "an unqualified request does not move to another realm")
REPEAT = "a repeated first name replaces the request after a unit matched"
fault("if chat and SameName(request.name, name) then return true end", "",
      "a short repeat leaves the first message standing", REPEAT)
fault("full = previous.full", "full = nil", "a short repeat forgets the matched surname", REPEAT)
fault("guid = guid or previous.guid", "guid = guid", "a short repeat loses the sender identity", REPEAT)
fault("if match then return end", "", "a repeat wipes another person's request",
      "an ambiguous repeat cannot erase two separate requests")
