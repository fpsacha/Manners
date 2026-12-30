def fault(old, new, label, case):
    mutate("Modules/MyBuffs/Supplies.lua", old, new, "supplypass: " + label,
           expect="supplypass: " + case, script="runscenarios.py")


OTHER = "another use of the same oil leaves our cast alone"
REFUSED = "our own refusal counts even when a new cast has started"
fault('\twatch:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")\n', "",
      "the consumables button misses the send", OTHER)
fault("if p and not p.sent and ns.plain(spellId)", "if p and ns.plain(spellId)",
      "a second send takes over the pending cast", OTHER)
fault("if p and not p.sent and ns.plain(spellId)", "if p and not p.guid and ns.plain(spellId)",
      "a later send takes over an unnumbered use", "a later send cannot claim a cast with no number")
fault("if p and not p.sent and ns.plain(spellId) == p.spell.ranks[1] then",
      "if p and not p.sent then", "another spell claims the oil", REFUSED)
fault("if p.guid ~= guid then return end", "",
      "an unrelated cast releases the hand", OTHER)
fault('if not identified and event == "UNIT_SPELLCAST_FAILED"',
      'if event == "UNIT_SPELLCAST_FAILED"', "a matching refusal is ignored mid-cast", REFUSED)
fault("if identified then\n\t\tif p.guid", "if identified and ns.plain(spellId) then\n\t\tif p.guid",
      "a matching cast needs a spell number", "a known cast still settles with a missing spell number")
fault("local identified = p.guid ~= nil and guid ~= nil", "local identified = p.guid ~= nil",
      "a hidden number rules out the matching spell", "a hidden cast number falls back to the item's spell")
fault('\tbutton:HookScript("OnHide", OnLeave)\n', "",
      "a skipped item keeps its tooltip", "the tooltip closes with the item")
fault("if tip and tip:IsOwned(button) then tip:Hide() end", "if tip then tip:Hide() end",
      "a late exit closes the new tooltip", "a late mouse exit leaves someone else's tooltip alone")
fault("\tjoined = true\n\tOnLeave()\n", "\tjoined = true\n",
      "the mover offers the previous item", "the tooltip changes when the item turns into a mover")
fault("or fresh.buff.key ~= current.buff.key then\n\t\tWithdraw()",
      "or fresh.buff.key ~= current.buff.key then\n\t\tDisarm()",
      "a stale press leaves the item on screen", "a stale press withdraws the button and its tooltip")
