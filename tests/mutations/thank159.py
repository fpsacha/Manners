def fault(old, new, why, label, file="Favours.lua"):
    mutate(file, old, new, "thank159: " + why, expect="thank159: " + label, script="runscenarios.py")


fault("\t\tif not db.sources.owed then return false end\n", "",
      "the old debt counts while returns are off", "a debt from before returns were switched off cannot silence whispers")
fallback = "if seen.fromMessage and seen.unseen and not seen.unit and not seen.byName and not seen.thankedNobody then"
fault(fallback, "if false then",
      "an early message cancels the emote", "a caster named out of sight before the aura still gets one emote")
fault("if seen.nobodyWaiting and seen.unit then", "if seen.nobodyWaiting then",
      "a name without a unit cancels a delayed emote", "a caster named out of sight during the delay still gets one emote")
fault("if seen.nobodyWaiting and seen.unit then", "if false then",
      "a unit now in sight is thanked as unseen", "a visible giver still receives a directed thank")
fault("if seen.nobodyWaiting then seen.nobodyCancelled = true end", "",
      "the old emote wins over the whisper", "a pending emote gives way to a whisper by name")
fault("\t\t\tkept.name = seen.name\n", "",
      "the old name stays on a kept thank", "a caster named out of sight with a target still gets one emote")
fault("if kept and kept.seen == seen then", "if false then",
      "the message skips the target wait", "a message cannot shorten the wait for a clear target")
fault("kept.name = seen.name", "kept.name, kept.till = seen.name, GetTime() + KEEP",
      "the name restarts the deadline", "a message cannot extend the deadline for clearing a target")
TEAM = "a former teammate cannot block the next thank or keep a card"
fault("local byTeam = #pending > 1 and ns.InBattleground()", "local byTeam = false",
      "the first player decides for everyone", TEAM, "ThankPress.lua")
fault("if byTeam and thankNow and thankNow.Held(item.seen) then", "if false then",
      "a former teammate still gets a prompt", TEAM, "ThankPress.lua")
