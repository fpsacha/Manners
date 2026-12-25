# Mutations for the checks nothing had (audit 41, 25 December 2026):
# tests/scenarios/gaps41-queue.lua. Each is a fault that went unnoticed before.
#
# Run by tests/selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "gaps41-queue: "

mutate('Queue.lua',
       'if reason == "group" and not db.sources.group and not curing then',
       'if not db.sources.group and not curing then',
       P + "My group off drops everybody",
       expect=P + "a switch for one kind of person", script=S)

mutate('Queue.lua',
       'if reason == "nearby" and not pointed and ns.NearEnough(unit) == false then',
       'if not pointed and ns.NearEnough(unit) == false then',
       P + "the passers-by distance holds for the group",
       expect=P + "a switch for one kind of person", script=S)

mutate('Queue.lua',
       'if unit == "target" and db.priority.target\n\t\t\tand checked and has == false then',
       'if unit == "target" and db.priority.target\n\t\t\tand checked then',
       P + "a target running low passes everybody",
       expect=P + "a target whose buff only runs low", script=S)

mutate('Queue.lua',
       'if reason == "nearby" and f.passersPicked == true and not pointed and not curing then',
       'if reason == "nearby" and f.passersPicked == true and not pointed then',
       P + "a cure waits for a target",
       expect=P + "a cure for a passer-by is offered (only", script=S)

mutate('Queue.lua',
       'if reason == "nearby" and #candidates == 0 and not curing then return end',
       'if reason == "nearby" and #candidates == 0 then return end',
       P + "no cure without a buff to give",
       expect=P + "a cure for a passer-by is offered (nothing", script=S)

mutate('Queue.lua',
       'if reason == "nearby" and groupOnly and not curing then return end',
       'if reason == "nearby" and groupOnly then return end',
       P + "no cure with group buffs alone",
       expect=P + "a cure for a passer-by is offered (buffs", script=S)

mutate('Queue.lua',
       'if memo.buff.meleeOnly and not named and db and db.buff.skipCasters == true',
       'if memo.buff.meleeOnly and not named and db',
       P + "a mage remembered loses Might with the switch off",
       expect=P + "Might and a mage who has walked on", script=S)

mutate('Queue.lua',
       'tokenless.casterOnly = skipCasters and ns.CASTER_CLASSES[entry.class] or nil',
       'tokenless.casterOnly = nil',
       P + "Might for a mage owed and out of sight",
       expect=P + "Might and a mage who has walked on", script=S)

mutate('Queue.lua',
       'opts.groupHeld = db.buff.groupHeld\n',
       'opts.groupHeld = nil\n',
       P + "asking for any buff lifts My group",
       expect=P + "a buff held to my group", script=S)

mutate('Queue.lua',
       'if type(craft) == "table" and type(craft.IsShown) == "function" and craft:IsShown() == true then return true end',
       'if type(craft) == "table" and type(craft.IsShown) == "function" then return true end',
       P + "a closed Craft window hides the prompt",
       expect=P + "the prompt hides while the classic Craft", script=S)

mutate('Queue.lua',
       'if type(craft) == "table" and type(craft.IsShown) == "function" and craft:IsShown() == true then return true end',
       '',
       P + "an open Craft window is not seen",
       expect=P + "the prompt hides while the classic Craft", script=S)

mutate('Core.lua',
       'if opts.whenBuffed == "refresh" and remaining then\n\t\t\t\t\t\t\tseconds = Length(buff, seconds)\n\t\t\t\t\t\t\tlocal lead, kind = ns.LeadFor(opts, seconds)\n\t\t\t\t\t\t\tif remaining <= lead',
       'if remaining then\n\t\t\t\t\t\t\tseconds = Length(buff, seconds)\n\t\t\t\t\t\t\tlocal lead, kind = ns.LeadFor(opts, seconds)\n\t\t\t\t\t\t\tif remaining <= lead',
       P + "a paladin tops up when told to skip",
       expect=P + "a paladin's blessing on somebody", script=S)

mutate('Core.lua',
       'elseif not theirs and not over then',
       'elseif not over then',
       P + "the last of the blessings over another paladin's",
       expect=P + "a paladin's blessing on somebody", script=S)

mutate('Core.lua',
       'if held ~= false then allRead = false end\n\t\t\t\t\t\tif Blocked(opts, buff) then',
       'if held ~= false then allRead = false end\n\t\t\t\t\t\tif false then',
       P + "a blessing just skipped is offered",
       expect=P + "a paladin's blessing on somebody", script=S)

mutate('Core.lua',
       'local topUps = ctx.whenBuffed == "refresh"\n',
       'local topUps = true\n',
       P + "your own buff topped up when told not to",
       expect=P + "your Inner Fire", script=S)

mutate('Core.lua',
       'if family.form and not up and ActiveForm() ~= nil then',
       'if not up and ActiveForm() ~= nil then',
       P + "a form holds back every buff of yours",
       expect=P + "your Inner Fire", script=S)

mutate('Queue.lua',
       'if OwnBuffsUnread(now) then return nil end',
       '',
       P + "your own buffs offered as a loading screen ends",
       expect=P + "your Inner Fire", script=S)

mutate('Core.lua',
       'if left and (not least or left < least) then least = left end',
       'if left then least = left end',
       P + "the last elixir read says when",
       expect=P + "of two elixirs kept up", script=S)

mutate('Core.lua',
       'if refused then return nil, nil, a, b end\n\t\tif not counted',
       'if not counted',
       P + "an elixir the client hides is a missing one",
       expect=P + "of two elixirs kept up", script=S)

mutate('Queue.lua',
       'and entry.priority ~= ns.Battle.EXTRAS and entry.priority > PRIORITY.selfFirst then',
       'and entry.priority > PRIORITY.selfFirst then',
       P + "Myself first puts food ahead of the team",
       expect=P + "a battleground, my own", script=S)

mutate('Battle.lua',
       'elseif spell and not low then',
       'elseif spell then',
       P + "the last running low in a battleground",
       expect=P + "a battleground, my own", script=S)

mutate('Battle.lua',
       'if (pass == 2) == Extra(family) and not (apart and ns.ItemFamily(family)) then',
       'if (pass == 2) == Extra(family) then',
       P + "food on the button and the prompt in a battleground",
       expect=P + "a battleground, my own", script=S)

mutate('Battle.lua',
       ' and not Battle.On("thank") then',
       ' then',
       P + "the report says nobody is thanked",
       expect=P + "a battleground, my own", script=S)

mutate('Battle.lua',
       'if db.ownBuffs and db.ownBuffs.itemsInDungeons == true and not Battle.On("items") then',
       'if db.ownBuffs and db.ownBuffs.itemsInDungeons == true then',
       P + "the report says consumables wait",
       expect=P + "a battleground, my own", script=S)

for key, old in (
    ("the first line", 'if not ns.UsableFormat(p.format) then p.format = ns.defaults.profile.prompt.format end'),
    ("the fight buttons", 'oneOf(p, "fightButtons", { needed = true, always = true }, "needed")'),
    ("the courtesy amount", 'oneOf(profile.sources, "courtesyAmount", { fill = true, one = true }, "fill")'),
    ("the share of own lines", 'oneOf(profile.speech, "mixedShare", { third = true, half = true, twothirds = true, always = true }, "third")'),
    ("the pet picked", 'oneOf(profile.ownBuffs, "petChoice", { last = true, favourite = true, random = true }, "last")'),
    ("the options' view", 'oneOf(profile, "menuView", { simple = true, full = true }, "full")'),
):
    mutate('Core.lua', old, 'do end', P + "not put right: " + key,
           expect=P + "a value the settings do not know", script=S)

mutate('Core.lua',
       'if not offset(p.x) or not offset(p.y) then',
       'if not offset(p.y) then',
       P + "a place with no x",
       expect=P + "a value the settings do not know", script=S)

mutate('Core.lua',
       'and preset.x == p.x and preset.y == p.y then',
       'and preset.x == p.x then',
       P + "a prompt moved up is still on its place",
       expect=P + "a prompt moved off one of the places", script=S)

mutate('Core.lua',
       'if preset.point == p.point and preset.relPoint == p.relPoint\n',
       'if preset.point == p.point\n',
       P + "a prompt on another anchor is still on its place",
       expect=P + "a prompt moved off one of the places", script=S)

mutate('Core.lua',
       'if buff.recipientMelee and opts.shoutCombatInstances and not',
       'if opts.shoutCombatInstances and not',
       P + "every shout waits for a fight",
       expect=P + "only Battle Shout waits", script=S)

mutate('Share.lua',
       'if result == nil or result == true or result == 0 then',
       'if result == true or result == 0 then',
       P + "a hello with no answer is said again",
       expect=P + "a hello the client answers with nothing", script=S)

mutate('Share.lua',
       'if plan.bySub[sub] == me then share[#share + 1] = tostring(sub) end',
       'share[#share + 1] = tostring(sub)',
       P + "every raid group reported yours",
       expect=P + "in a raid the report names", script=S)

mutate('GroupBuffs.lua',
       'if (a.ranged == true) ~= (b.ranged == true) then return a.ranged == true end',
       '',
       P + "a group cast aimed out of reach",
       expect=P + "a group cast is aimed at somebody", script=S)

mutate('GroupBuffs.lua',
       'if waived or (have and have > 0 and Usable(info.groupRank)) then',
       'if have and have > 0 and Usable(info.groupRank) then',
       P + "a free group cast wants its reagent",
       expect=P + "a group cast the client asks no reagent for", script=S)

mutate('Core.lua',
       'if buff.lowLevel and opts.targetLevel and opts.targetLevel + 10 < buff.lowLevel then return false end',
       '',
       P + "Kings for somebody too low",
       expect=P + "Kings is not offered to somebody too low", script=S)

mutate('Core.lua',
       'if spell.solo and addon.db.profile.ownBuffs[spell.solo] ~= false\n',
       'if spell.solo\n',
       P + "Dampen Magic waits with its switch off",
       expect=P + "Dampen Magic in a group", script=S)

mutate('Core.lua',
       '\tns.SayAnchorCarried()\n\t\t-- The macro an older version made',
       '\t\t-- The macro an older version made',
       P + "a moved prompt is not told about",
       expect=P + "a prompt carried back to the middle", script=S)

mutate('Core.lua',
       'self:RegisterChatCommand("mnr", "HandleSlash")',
       '',
       P + "/mnr does nothing",
       expect=P + "a prompt carried back to the middle", script=S)
