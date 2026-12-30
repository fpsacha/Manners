# A delayed trade must still be for the person, request and service on offer.
F = "Modules/Services/Courtesy.lua"
S = "runscenarios.py"

mutate(F,
       "return ns.RequestMadeBy(request, nil, full, ShortName(full), FirstName(full))",
       "return SameName(request.short, ShortName(full))",
       "tradescan: a namesake receives the offer",
       expect="tradescan: only the realm or surname that asked", script=S)

mutate(F,
       "elseif ns.RequestMadeBy(request, other.guid, other.name, other.short, FirstName(other.name)) then",
       "elseif SameName(other.short, request.short) then",
       "tradescan: a second realm prevents a cancelled request returning",
       expect="a namesake erased the cancelled request", script=S)

mutate(F,
       "\t\tif StillWanted(press, now, db) then\n",
       "\t\tif true then\n",
       "tradescan: a delayed water trade ignores a replacement request",
       expect="tradescan: food requested while a water trade opens", script=S)

mutate(F,
       "if not (db and db.enabled) or ns.SnoozeLeft(now) or (db.prompt and db.prompt.locked == false) then return end",
       "if not (db and db.enabled) or not press and ns.SnoozeLeft(now) or (db.prompt and db.prompt.locked == false) then return end",
       "tradescan: a press before snooze fills the trade",
       expect="water was traded during snooze", script=S)

mutate(F,
       "if request.targeted then return db.sources.courtesyTarget == true end",
       "if request.targeted then return true end",
       "tradescan: the target service keeps filling after being disabled",
       expect="a chat service supplied the cancelled target trade", script=S)

mutate(F,
       'return not Policy(press.key:match("^courtesy:(%a+)"), MySet(), State(request))',
       "return true",
       "tradescan: a stone goes into the trade after switching off",
       expect="the disabled stone went in", script=S)

mutate(F,
       "\t\tfirst = one or item\n",
       "\t\tfirst = one or item\n\t\tif count == 0 and not request.targeted then Serve(request, key) end\n",
       "tradescan: a failed water trade still consumes the request",
       expect="no water went in but the request was lost", script=S)

for old, new, label in (
        ("if not full or ns.IsBlocked(full, nil, now) or ns.IsNeverOffered(full) then return end",
         "if not full or ns.IsNeverOffered(full) then return end", "skip"),
        ("if not full or ns.IsBlocked(full, nil, now) or ns.IsNeverOffered(full) then return end",
         "if not full or ns.IsBlocked(full, nil, now) then return end", "never"),
        ('if not State(request).pointed and ns.MuteListed(full, "NPC", now) then return end',
         "", "muted"),
        ('if (request.targeted or not grouped) and ns.Ignored("NPC", plain(UnitGUID("NPC"))) then return end',
         "", "ignored")):
    mutate(F, old, new, "tradescan: a delayed trade ignores a new block for " + label,
           expect=label + " failed with press=", script=S)
