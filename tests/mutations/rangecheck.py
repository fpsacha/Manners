# Keep the rules the player chose when the cursor leaves a unit.
def fault(path, old, new, label, check):
    mutate(path, old, new, "rangecheck: " + label, expect="rangecheck: " + check, script="runscenarios.py")


Q = "Queue.lua"
fault(Q, "\t\tif not unit then return nil end\n\t\tlocal name\n", "\t\tlocal name\n",
      "a guild cache miss queries a missing unit", "only my target drops the passer-by the cursor just left")
fault(Q, "\t\t\tor (nearby and db.filters.passersPicked == true)\n", "",
      "the target-only rule misses an old offer", "only my target drops the passer-by the cursor just left")
fault(Q, "\t\t\tor (memo.level and memo.level < (db.filters.minLevel or 1))\n", "",
      "a low passer-by slips through", "the minimum level applies to a remembered level")
DEBT = "a favour remembered at a known level obeys the minimum"
fault(Q, "elseif entry.level and entry.level < (f.minLevel or 1) then", "elseif false then",
      "a known level does not count for a favour", DEBT)
fault(Q, "-- A known level also ends a hold under the cursor.\n\t\t\t\t\trejected[full] = true",
      "rejected[full] = nil", "a low-level favour stays under the cursor", DEBT)
CLASS = "a remembered class uses the rank they can give themselves"
fault(Q, "db.filters.skipSameClass and memo.class == caps.class", "false",
      "a mage who can buff themselves stays on the prompt", CLASS)
fault(Q, "and CanSelfServe(memo.buff, memo.level)", "",
      "a lower-level mage loses the better rank", CLASS)
GUILD = "a guild read for filtering still counts with its label hidden"
fault(Q, "entry.guild or GuildOf(nil, entry.name, now)", "entry.guild",
      "a hidden guild is never filtered", GUILD)
fault(Q, "if db.prompt.showGuild and memo.guild then", "if memo.guild then",
      "filtering puts a hidden guild on the card", GUILD)
CITY = "an unreadable parent map is retried in the same place"
fault("Range.lua", 'if type(maps.GetMapInfo) ~= "function" then return nil end',
      'if type(maps.GetMapInfo) ~= "function" then break end',
      "a missing map service means an inn", CITY)
fault("Range.lua", 'if type(parent) ~= "number" then return nil end',
      'if type(parent) ~= "number" then break end',
      "one unreadable parent map means an inn forever", CITY)
