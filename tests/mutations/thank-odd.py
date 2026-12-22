# Look puzzled at a buff that does nothing for me (prompt.thankOdd).
S = "runscenarios.py"
P = "thank-odd: "
OFF = P + "off by default, the normal thanks go to a mage given Might"
MIGHT = P + "a mage thanked for Blessing of Might looks puzzled and whispers nothing"
INTEL = P + "a warrior thanked for Arcane Intellect looks puzzled and whispers nothing"
MAGEINT = P + "a mage thanked for Arcane Intellect gets the normal thanks"
MISTS = P + "on Mists, Might and Brilliance are never odd"
CLASS = P + "the switch is shown to a warrior and a mage, never a paladin"
TIP = P + "the held thank-you's tooltip names the puzzled look"
SCROLL = P + "a Scroll is odd for the right class"

mutate("Core.lua",
       "\t\t\tthankOdd = false,",
       "\t\t\tthankOdd = true,",
       "thank-odd: on by default",
       expect=OFF, script=S)
mutate("Favours.lua",
       "local odd = emote and prompt0 and prompt0.thankOdd == true and ns.OddGift(seen.key)",
       "local odd = emote and prompt0 and ns.OddGift(seen.key)",
       "thank-odd: the look ignores the switch",
       expect=OFF, script=S)
mutate("Favours.lua",
       "if odd then whisper = false end",
       "",
       "thank-odd: the look is whispered over",
       expect=MIGHT, script=S)
mutate("Favours.lua",
       "\t\t\t\ttoken = ns.ODD_EMOTES[math.random(#ns.ODD_EMOTES)]",
       "\t\t\t\ttoken = token",
       "thank-odd: a puzzled buff is thanked as usual",
       expect=MIGHT, script=S)
mutate("Favours.lua",
       "return PHYSICAL_IDS[spellId] == true or (buff ~= nil and buff.meleeOnly == true)",
       "return PHYSICAL_IDS[spellId] == true",
       "thank-odd: Might is not odd for a caster",
       expect=MIGHT, script=S)
mutate("Favours.lua",
       "return MANA_IDS[spellId] == true or (buff ~= nil and buff.manaOnly == true)",
       "return MANA_IDS[spellId] == true",
       "thank-odd: mana buffs are not odd for a class without mana",
       expect=INTEL, script=S)
mutate("Favours.lua",
       "return PHYSICAL_IDS[spellId] == true or (buff ~= nil and buff.meleeOnly == true)",
       "return true",
       "thank-odd: everything is odd for a caster",
       expect=MAGEINT, script=S)
mutate("Buffs.lua",
       "		{ key = \"might\", ranks = { 19740 }, alike = { 116956 } },",
       "		{ key = \"might\", ranks = { 19740 }, alike = { 116956 }, meleeOnly = true },",
       "thank-odd: Might is melee only on Mists",
       expect=MISTS, script=S)
mutate("Favours.lua",
       "return (ns.CASTER_CLASSES and ns.CASTER_CLASSES[class]) == true\n\t\t\tor (type(ns.MANA_CLASSES) == \"table\" and not ns.MANA_CLASSES[class])",
       "return true",
       "thank-odd: every class sees the switch",
       expect=CLASS, script=S)
mutate("ThankPress.lua",
       "local odd = emote and not item.unseen and p.thankOdd == true and ns.OddGift and ns.OddGift(item.seen.key)",
       "local odd = false",
       "thank-odd: the tooltip never names the look",
       expect=TIP, script=S)
mutate("Favours.lua",
       "local PHYSICAL_IDS = { [8118] = true, [8119] = true, [8120] = true, [12179] = true }",
       "local PHYSICAL_IDS = {}",
       "thank-odd: a Scroll of Strength is not odd",
       expect=SCROLL, script=S)
mutate("Favours.lua",
       "local MANA_IDS = { [8096] = true, [8097] = true, [8098] = true, [12176] = true,",
       "local MANA_IDS = { [12176] = true,",
       "thank-odd: a Scroll of Intellect is not odd",
       expect=SCROLL, script=S)
