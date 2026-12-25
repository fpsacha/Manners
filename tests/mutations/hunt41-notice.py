# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-notice.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Favours.lua',
       ('\t\t\t\tif plain(UnitIsVisible and UnitIsVisible(unit)) == false then\n'
        '\t\t\t\t\tlocal far'),
       ('\t\t\t\tif false then\n'
        '\t\t\t\t\tlocal far'),
       'hunt41-notice: a member in another zone could have cast it',
       expect="hunt41-notice: a group member the game says is out of sight is not named for a stranger's buff", script=S)

mutate('Favours.lua',
       ('\t\telseif primed and (doubt or blind) and AurasHidden() then\n'
        '\t\t\tmissedInFight = MISSED_TRIES\n'),
       "",
       'hunt41-notice: a walk refused after the fight is not made again',
       expect="hunt41-notice: a favour from the fight's last moment is looked for again once the client lets go of your auras", script=S)

mutate('Core.lua',
       ('\tif ns.NoteHeldTarget then ns.NoteHeldTarget(now) end\n'),
       "",
       'hunt41-notice: a target held long is forgotten when let go',
       expect='hunt41-notice: somebody you had targeted for a while still counts as seen just after you let go', script=S)

mutate('Favours.lua',
       ('not claim.used and not Spent(claim) and'),
       ('not claim.used and'),
       'hunt41-notice: a message names its sender twice',
       expect="hunt41-notice: a caster's Manners message is spent on the landing their own aura already named", script=S)
