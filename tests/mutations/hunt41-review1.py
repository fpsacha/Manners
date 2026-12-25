# Mutations for hunt 41 (25 December 2026): tests/scenarios/hunt41-review1.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one of its bugs back.

S = "runscenarios.py"

mutate('Queue.lua',
       ('owed[full].pick = not ns.EXCLUSIVE_BUFFS[caps.class] and ns.UnpaidGap(opts, ReadAura)'),
       ('owed[full].pick = false'),
       'hunt41-review1: a favour kept for want of mana is never offered',
       expect='hunt41-review1: a favour whose ', script=S)

mutate('Core.lua',
       ('\t\t\t\t\t\tlocal held, _, mine, _, _, caster = has(buff, opts)\n'
        '\t\t\t\t\t\tif held == true and mine ~= false or caster == true then return nil, true end\n'
        '\t\t\t\t\tend\n'
        '\t\t\t\tend\n'
        '\t\t\tend\n'
        '\t\t\t-- The same for a melee'),
       ('\t\t\t\t\t\tlocal held, _, mine = has(buff, opts)\n'
        '\t\t\t\t\t\tif held == true and mine ~= false then return nil, true end\n'
        '\t\t\t\t\tend\n'
        '\t\t\t\tend\n'
        '\t\t\tend\n'
        '\t\t\t-- The same for a melee'),
       'hunt41-review1: an unticked lower rank is replaced',
       expect='hunt41-review1: your own lower rank of Wisdom is not replaced with Wisdom unticked', script=S)

mutate('Core.lua',
       ('if held == true and mine ~= false or caster == true then return nil, true end\n'
        '\t\t\t\tend\n'
        '\t\t\tend\n'
        '\t\t\t-- A blessing on'),
       ('if held == true and mine ~= false then return nil, true end\n'
        '\t\t\t\tend\n'
        '\t\t\tend\n'
        '\t\t\t-- A blessing on'),
       'hunt41-review1: a lower rank you cannot pay for is replaced',
       expect='hunt41-review1: your own lower rank of Wisdom is not replaced', script=S)
