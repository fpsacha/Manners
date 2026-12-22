# Offer to under every buff (issue 148): My group (buff.groupHeld) and Only me
# on a buff with no rule of its own for who it goes to (Buffs.lua, meChoice).

S = "runscenarios.py"

GATE = "\t\tif opts.groupHeld and buff.meChoice and opts.groupHeld[buff.key] and not (opts.inGroup or opts.inParty) then return false end\n"

mutate("Core.lua", GATE, "",
       "offergroup: My group holds nothing back",
       expect="offergroup: held to my group, the party is offered it and a passer-by is not", script=S)

mutate("Core.lua", GATE,
       "\t\tif opts.groupHeld and buff.meChoice and opts.groupHeld[buff.key] then return false end\n",
       "offergroup: My group holds the group too",
       expect="offergroup: held to my group, the party is offered it and a passer-by is not", script=S)

mutate("Queue.lua",
       "\t\topts.groupHeld = not asked and db.buff.groupHeld or nil\n",
       "\t\topts.groupHeld = db.buff.groupHeld\n",
       "offergroup: a request by name is held to the group",
       expect="offergroup: held to my group, a passer-by who asks for it by name is offered it", script=S)

mutate("Queue.lua",
       "\tif memo.buff.meChoice and db and db.buff.groupHeld and db.buff.groupHeld[key] and not named then return false end\n",
       "",
       "offergroup: a remembered passer-by keeps a buff held to the group",
       expect="offergroup: My group holds a passer-by remembered before it was set", script=S)

mutate("Queue.lua",
       "\t\t\tgroupHeld = db.buff.groupHeld,\n",
       "",
       "offergroup: a favour out of sight is offered a buff held to the group",
       expect="offergroup: My group holds a favour owed to somebody out of sight", script=S)

mutate("Buffs.lua",
       "\t\t\tif not (buff.tankChoice or buff.returnOnly or buff.membersOnly or buff.partyOnly\n",
       "\t\t\tif not (buff.returnOnly or buff.membersOnly or buff.partyOnly\n",
       "offergroup: a buff held to tanks gets the plain choice too",
       expect="offergroup: the choice is under a buff for anybody, and not under one with a rule of its own", script=S)

mutate("Buffs.lua",
       "\t\t\t\tbuff.meChoice = true\n\t\t\tend\n",
       "\t\t\tend\n",
       "offergroup: no buff but Shadow Protection has the choice",
       expect="offergroup: the choice is under a buff for anybody, and not under one with a rule of its own", script=S)

mutate("Options/Who.lua",
       "\t\t\t\t\tB().groupHeld[buff.key] = value == \"group\" and true or nil\n",
       "",
       "offergroup: My group on the page writes nothing",
       expect="offergroup: My group on Who to buff writes the group's set, and one of the three is kept", script=S)

mutate("Options/Who.lua",
       "\t\t\t\t\treturn not ns.IsBuffKnown(buff) or ns.BuffOff(buff, B())\n",
       "\t\t\t\t\treturn false\n",
       "offergroup: the choice is drawn under a buff switched off",
       expect="offergroup: the choice is drawn only under a buff that is learned and ticked", script=S)

mutate("Options/Advanced.lua",
       "\t\t\"buff.groupHeld\",\n",
       "",
       "offergroup: the page's reset leaves My group",
       expect="model: the reset puts who back", script=S)

mutate("Options/Window/WindowPage.lua",
       "\tif held then return (p.buff.groupHeld or {})[held] == true or (p.buff.meOnly or {})[held] == true end\n",
       "\tif held then return false end\n",
       "offergroup: a held buff does not light the dot",
       expect="offergroup: a choice other than Everyone lights the fold's dot", script=S)

# The chat line names the row by the words on it ("Offer it to").
mutate("Favours.lua",
       '-- \\"Offer it to\\" on %s keeps',
       '-- \\"Offer to\\" on %s keeps',
       "offergroup: the favour's line names a row the page does not have",
       expect="offergroup: a passer-by's favour with the buff offered to Only me", script="runscenarios.py")
