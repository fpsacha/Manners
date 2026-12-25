# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-clicks.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Queue.lua',
       ('if r and (at == nil or r.last <= at) then refusals[name] = nil end'),
       ('if r then refusals[name] = nil end'),
       'hunt41-clicks: a landing wipes a newer refusal',
       expect='hunt41-clicks: a cast that landed does not wipe a refusal that came after it', script=S)

mutate('Clicks.lua',
       ('\t\tif not slot.ours then\n'),
       ('\t\tif false then\n'),
       "hunt41-clicks: the player's own macro is given Manners' spell",
       expect="hunt41-clicks: the slot of a macro that is the player's is left alone: one of their own", script=S)

mutate('Clicks.lua',
       ('\t\tif pending.answered and not ours then\n'),
       ('\t\tif false then\n'),
       "hunt41-clicks: the game's reason is written over",
       expect="hunt41-clicks: a refused press keeps the game's reason when you cast something else", script=S)

mutate('Clicks.lua',
       ('\tdo\n'
        '\t\tlocal late, lateKey = Uns'),
       ('\tif not ns.pendingClick then\n'
        '\t\tlocal late, lateKey = Uns'),
       'hunt41-clicks: a late refusal unheard while a press waits',
       expect='hunt41-clicks: a late refusal is heard while the next press waits', script=S)

mutate('Favours.lua',
       ('\t\t\tif last and last.fate == "returned"'),
       ('\t\t\tif false and last.fate == "returned"'),
       'hunt41-clicks: a refused return stays returned',
       expect='hunt41-clicks: a refused cast puts the last favour back to owed', script=S)

mutate('Prompt/Press.lua',
       ('\t\tif not ready then ns.barHeldAt = now end\n'
        '\t\tpressStale = nil\n'),
       ('\t\tpressStale = nil\n'),
       'hunt41-clicks: a held press in a fight is reported',
       expect='hunt41-clicks: a prompt press the cooldown held back in a fight is quiet', script=S)
