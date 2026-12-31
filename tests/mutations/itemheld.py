# Mutations for a consumable the game will not take (tests/scenarios/itemheld.lua):
# the refusals the consumables button hears (Modules/MyBuffs/Supplies.lua,
# Queue.lua ns.NoteItemRefusal and ns.HeldOffYou) and the elixirs a stronger one
# of their kind covers (Buffs.lua ns.ElixirCoverers, Core.lua ns.CoveredBy). Each
# is caught by the scenario of the name it expects.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"


def P(name, client="camelot"):
    return "itemheld: %s: %s" % (client, name)


mutate("Modules/MyBuffs/Supplies.lua",
       "\t\t\tns.NoteItemRefusal(p.spell, nil, p.at)\n",
       "",
       "itemheld: the consumables button hears no refusal",
       expect=P("the button hears a stronger one is on, the reason before"), script=S)

mutate("Queue.lua",
       "\t\tLateItemReason(message, now)\n",
       "",
       "itemheld: a reason after the refusal is lost",
       expect=P("the button hears a stronger one is on, the reason after"), script=S)

mutate("Queue.lua",
       "\t\tif lifts <= now then held[key] = now + THIS_BUFF_SECONDS end\n\t\treturn true\n",
       "\t\treturn lifts > now\n",
       "itemheld: asked again every ten minutes under the same buff",
       expect=P("the button hears a stronger one is on, the reason before", "vanilla"), script=S)

mutate("Favours.lua",
       "\t\tns.YourAurasChanged()\n",
       "",
       "itemheld: a buff that went lifts nothing",
       expect=P("the button hears a stronger one is on, the reason before"), script=S)

mutate("Queue.lua",
       "\t\tlocal held = run.n >= 2\n",
       "\t\tlocal held = run.n >= 1\n",
       "itemheld: held off at the first silent refusal",
       expect=P("two uses that come to nothing hold it"), script=S)

mutate("Queue.lua",
       "\t\tlocal run = itemRuns[spell.key]\n",
       "\t\tfor key in pairs(itemRuns) do if key ~= spell.key then itemRuns[key] = nil end end\n"
       "\t\tlocal run = itemRuns[spell.key]\n",
       "itemheld: another item between two refusals starts the count again",
       expect=P("two uses that come to nothing hold it"), script=S)

mutate("Queue.lua",
       "\t\tif AboutTheCaster(why) then return end\n\t\tlocal run",
       "\t\tlocal run",
       "itemheld: moving counts against the item",
       expect=P("your own state is no refusal of the item"), script=S)

mutate("Queue.lua",
       "\t\telseif AboutTheCaster(message) then\n\t\t\t-- Your own state after all",
       "\t\telseif false then\n\t\t\t-- Your own state after all",
       "itemheld: moving, said late, counts against the item",
       expect=P("your own state is no refusal of the item"), script=S)

mutate("Modules/MyBuffs/Supplies.lua",
       "\t\tlanded = { spell = p.spell, at = p.at }\n",
       "",
       "itemheld: a use that left no aura passes for a good one",
       expect=P("a use the game took that left no aura counts"), script=S)

mutate("Modules/MyBuffs/Supplies.lua",
       "\tif on == true then\n\t\tns.NoteItemLanded(spell)\n",
       "\tif on == true then\n",
       "itemheld: one that came on leaves the count standing",
       expect=P("a use the game took that left no aura counts"), script=S)

mutate("Modules/MyBuffs/Supplies.lua",
       "now - pressed.at >= ANSWER_WAIT then\n",
       "false then\n",
       "itemheld: a press with no word is forgotten",
       expect=P("a use the game took that left no aura counts"), script=S)

mutate("Modules/MyBuffs/Supplies.lua",
       "\telseif on == false then\n",
       "\telse\n",
       "itemheld: an unread aura counts as none",
       expect=P("a use whose aura cannot be read counts for nothing"), script=S)

mutate("Queue.lua",
       "\t\tif on == nil then\n\t\t\thold.askAt = now + 5\n\t\t\treturn true\n\t\tend\n",
       "\t\tif on == nil then\n\t\t\tDropYourHold(key)\n\t\t\treturn false\n\t\tend\n",
       "itemheld: a hidden reading lifts the hold",
       expect=P("a hold outlives a hidden reading"), script=S)

mutate("Core.lua",
       "\tns.LiftYourHolds()\n",
       "",
       "itemheld: a death lifts nothing",
       expect=P("a hold outlives a hidden reading"), script=S)

mutate("Core.lua",
       "\t\t\t\t\t\twhy = ns.PassedOver(spell, GetTime())\n",
       "\t\t\t\t\t\twhy = nil\n",
       "itemheld: with no ticks the refused one is offered again",
       expect=P("with no ticks the next in line is offered"), script=S)

mutate("Core.lua",
       "\t\t\tif over then return nil, up, nil, over, spell end\n",
       "",
       "itemheld: one named by the player is asked for again",
       expect=P("one you named yourself waits too"), script=S)

mutate("Core.lua",
       "\t\treturn LeftOut(spell) or ns.HeldOffYou(spell.key, GetTime())\n",
       "\t\treturn LeftOut(spell)\n",
       "itemheld: the weakest food is asked for again",
       expect=P("food passes over what is held off you"), script=S)

mutate("Core.lua",
       "\t\tif by then return \"covered\", by end\n",
       "",
       "itemheld: a weaker elixir is offered under a stronger",
       expect=P("a weaker elixir under a stronger of its kind is not offered"), script=S)

mutate("Buffs.lua",
       "has[kind] ~= nil and has[kind] >= points\n",
       "(has[kind] == nil or has[kind] >= points)\n",
       "itemheld: one that gives more is taken as covered",
       expect=P("an elixir that gives anything more is still offered"), script=S)

mutate("Buffs.lua",
       "has[kind] ~= nil and has[kind] >= points\n",
       "has[kind] ~= nil\n",
       "itemheld: a stronger elixir is covered by a weaker",
       expect=P("a weaker elixir under a stronger of its kind is not offered", "vanilla"), script=S)

mutate("Core.lua",
       "\t\t\tif not (issecretvalue and issecretvalue(aura)) and type(aura) == \"table\" then return spell end\n",
       "\t\t\tif aura ~= nil then return spell end\n",
       "itemheld: a hidden aura covers",
       expect=P("an aura nobody can read covers nothing"), script=S)

mutate("Commands.lua",
       "\t\t\t\tif over then out[#out + 1] = PassedLine(label, spell, over) end\n",
       "",
       "itemheld: the covered one is not named",
       expect=P("a covered one is named beside the one to use"), script=S)

mutate("Buffs.lua",
       "\t\t\t\tif elixir and guardian then family.mates[2] = guardian end\n",
       "\t\t\t\tif elixir and guardian then family.mates[2] = guardian end\n"
       "\t\t\t\tfor _, scroll in ipairs(SCROLLS) do family.mates[#family.mates + 1] = scrolls[scroll[1]] end\n",
       "itemheld: a scroll covers an elixir, which no data says",
       expect=P("a scroll and Divine Spirit wait"), script=S)
