# The third pass over the combat prompt, 22 December 2026: every fault put back has to be
# caught by the scenario that names it (tests/scenarios/third-moments.lua).
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
N = "third-moments: "
MOMENTS = "Modules/Combat/Moments.lua"
SENSE = "Modules/Combat/MomentsSense.lua"
CARD = "Modules/Combat/MomentsCard.lua"
DATA = "Modules/Combat/MomentsData.lua"

# ------------------------------------------------ the alert's sound
mutate(MOMENTS,
       "\t\t\t\tif slot.state == \"lit\" and slot.rang ~= true and",
       "\t\t\t\tif slot.rang ~= true and",
       "third-moments: a card only the game may show rings at the pull",
       expect=N + "a card only the game may show rings nothing at the pull", script=S)
mutate(MOMENTS,
       "\tif ring and Sense.fighting and",
       "\tif ring and ring == best and Sense.fighting and",
       "third-moments: only the topmost card may ring",
       expect=N + "a need plainly seen rings once, under a card only the game may show", script=S)
mutate(MOMENTS,
       "\t\t\tslot.rang = shown and slot.state == \"lit\"\n",
       "\t\t\tslot.rang = shown and slot.state == \"lit\" and slot == best\n",
       "third-moments: a card lit all along rings as the one above it goes",
       expect=N + "a card already lit does not ring again when a more urgent one goes", script=S)
mutate(MOMENTS,
       "_G.PlaySound, ALERT_SOUND, ALERT_CHANNEL)\n\tend\nend\nMoments.Route = Route\n",
       "_G.PlaySound, ALERT_SOUND)\n\tend\nend\nMoments.Route = Route\n",
       "third-moments: the combat sound goes with the game's sound effects",
       expect=N + "the combat sound and its sample play on the prompt's channel", script=S)
mutate(MOMENTS,
       "\t\tns.Guard(\"combat alert sound\", _G.PlaySound, ALERT_SOUND, ALERT_CHANNEL)\n\tend\nend\n\n----",
       "\t\tns.Guard(\"combat alert sound\", _G.PlaySound, ALERT_SOUND)\n\tend\nend\n\n----",
       "third-moments: the sound's sample goes with the game's sound effects",
       expect=N + "the combat sound and its sample play on the prompt's channel", script=S)

mutate("Modules/Achievements/Banner.lua",
       "pcall(PlaySound, kit, \"Master\")",
       "pcall(PlaySound, kit)",
       "third-moments: the achievements' sound goes with the game's sound effects",
       expect=N + "the combat sound and its sample play on the prompt's channel", script=S)

# ------------------------------------------------ Slow Fall and the row's order
mutate(MOMENTS,
       "\t\t\tand (slot.row.peace == true or Sense.fighting) then",
       "\t\t\tand Sense.fighting then",
       "third-moments: Slow Fall is not drawn out of a fight, and its cover takes the clicks",
       expect=N + "Slow Fall shows while you fall out of a fight, and takes the click", script=S)
ROW = N + "a ward and Slow Fall come before the reminder of your own buff"
mutate(MOMENTS,
       "\tif needs.falling then return 2 end\n",
       "",
       "third-moments: Slow Fall sits last in the row",
       expect=ROW, script=S)
mutate(MOMENTS,
       "\t\tor row and row.school then return 4 end\n",
       "\t\tthen return 4 end\n",
       "third-moments: a ward sits last in the row",
       expect=ROW, script=S)

# ------------------------------------------------ what a card says
SAYS = N + "each of the mage's cards says what it saw"
mutate(CARD,
       "\treturn Pair(ByNeed(slot))\n",
       "\treturn Pair(L[\"combat need detected\"])\n",
       "third-moments: a row written by hand says only that a need was detected",
       expect=SAYS, script=S)
mutate(CARD,
       "\t\tif STUNS[slot.lossKind] then return L[\"you are stunned\"] end\n",
       "",
       "third-moments: Blink never says you are stunned",
       expect=SAYS, script=S)
mutate(CARD,
       "\t\treturn slot.wardRoute == \"hit\" and L[\"fire or frost just hit you\"] or L[\"your target is casting\"]\n",
       "\t\treturn L[\"your target is casting\"]\n",
       "third-moments: a ward for the hit you took says your target is casting",
       expect=SAYS, script=S)
mutate(CARD,
       "\tif needs.removable or needs.stealable then return L[\"your target has a removable buff\"] end\n",
       "",
       "third-moments: Purge says only that a need was detected",
       expect=N + "the cards that strip a buff say so, whatever the class", script=S)
mutate(CARD,
       "\tif needs.lowhealth then return L[\"your health is low\"] end\n",
       "",
       "third-moments: Ice Block says only that a need was detected",
       expect=N + "no card of any class says only that a need was detected", script=S)
mutate(MOMENTS,
       "\ttip:AddLine(Card.Reason(slot, \"lit\"), 0.75, 0.75, 0.75, true)\n",
       "\ttip:AddLine(Why(slot), 0.75, 0.75, 0.75, true)\n",
       "third-moments: a lit card's tooltip lists the log's own checks, in English",
       expect=N + "a lit card's tooltip says the reason on the card, not the log's words", script=S)

# ------------------------------------------------ waits
mutate(SENSE,
       "\tif running == false then return false end\n",
       "\tif running ~= true then return false end\n",
       "third-moments: a wand's shot takes the card down on Classic Era",
       expect=N + "a wand's shot takes no card down where the client has no global cooldown spell", script=S)
SHORT = N + "retail's Blink and Counterspell stay dark for the whole of their wait"
mutate(DATA,
       "guard = \"twice\", blind = \"weak\", cooldown = 25,\n",
       "guard = \"twice\", blind = \"weak\", cooldown = 24,\n",
       "third-moments: retail's Counterspell counts Burning Crusade's 24 seconds",
       expect=SHORT, script=S)
mutate(DATA,
       "ranks = { 1953 }, stop = true, cooldown = 20,\n",
       "ranks = { 1953 }, stop = true, cooldown = 15,\n",
       "third-moments: retail's Blink counts 15 seconds",
       expect=SHORT, script=S)
GLYPH = N + "Mists' Shield Slam is asked for a buff only with its glyph"
mutate(DATA,
       "\t\tneeds = { \"fight\", \"ready\", \"usable\", \"enemy\", \"inrange\", \"glyphed\", \"removable\" } }) })\n",
       "\t\tneeds = { \"fight\", \"ready\", \"usable\", \"enemy\", \"inrange\", \"removable\" } }) })\n",
       "third-moments: Mists' Shield Slam lights for a buff it does not remove",
       expect=GLYPH, script=S)
mutate(SENSE,
       "\tif type(count) ~= \"function\" or type(socket) ~= \"function\" then return \"yes\" end\n",
       "\tif type(count) ~= \"function\" or type(socket) ~= \"function\" then return \"no\", \"its glyph is not on\" end\n",
       "third-moments: a client with no list of glyphs takes Shield Slam's card away",
       expect=GLYPH, script=S)

# ------------------------------------------------ what forbids a spell for a while
FORBID = N + "after Divine Shield no spell Forbearance forbids lights for a minute"
SOUL = N + "Power Word: Shield stays dark while Weakened Soul is on your target"
ACTIONS = "Modules/Combat/ActionsData.lua"
mutate(SENSE,
       "\t\t\tfor _, id in ipairs(row.ranks or {}) do lockCasts[id] = { lock = lock } end\n",
       "",
       "third-moments: your own Divine Shield brings no Forbearance",
       expect=FORBID, script=S)
mutate(SENSE,
       "\tlocal whom = lock.on ~= \"target\" or OnYou() or plain(UnitGUID(\"target\"))\n",
       "\tlocal whom = true\n",
       "third-moments: your own Forbearance is taken for everybody's",
       expect=FORBID, script=S)
mutate(SENSE,
       "\tlocal ends = now + lock.seconds\n",
       "\tlocal ends = now + 3600\n",
       "third-moments: Forbearance never ends",
       expect=FORBID, script=S)
mutate(SENSE,
       "\t\tlocal ok, found = ns.safecallok(auras.GetUnitAuraBySpellID, \"target\", lock.aura)\n"
       "\t\tif ok then aura = plain(found) end\n",
       "",
       "third-moments: Weakened Soul on the target is never read",
       expect=SOUL, script=S)
mutate(SENSE,
       "\tlocal ends = at and whom and (whom == true and at.mine or at.on[whom])\n",
       "\tlocal ends = at and whom and (whom == true and at.mine or select(2, next(at.on)))\n",
       "third-moments: one friend's Weakened Soul forbids the next friend's shield",
       expect=SOUL, script=S)
mutate(MOMENTS,
       "\t\tSense.targets = Sense.targets + 1\n",
       "\t\tSense.targets = Sense.targets + 1\n\t\tSense.locks = {}\n",
       "third-moments: Weakened Soul is forgotten as you look at another friend",
       expect=SOUL, script=S)
mutate(MOMENTS,
       "\t[\"Forbearance\"] = true, [\"Weakened Soul\"] = true, [\"Hypothermia\"] = true }\n",
       "}\n",
       "third-moments: nobody looks again as Weakened Soul runs out",
       expect=SOUL, script=S)
mutate(MOMENTS,
       "\t\t\tSense.TakeLock(slot, GetTime())\n",
       "",
       "third-moments: Weakened Soul is not read at the pull",
       expect=N + "a Weakened Soul read at the pull is kept through the fight", script=S)
mutate(MOMENTS,
       "\t\t\tSense.TakeLock(slot, GetTime())\n",
       "\t\t\tSense.locks = {}\n\t\t\tSense.TakeLock(slot, GetTime())\n",
       "third-moments: a shield given before the pull is forgotten at it",
       expect=N + "a shield given before the pull is remembered for the one who got it", script=S)

ELSEWHERE = N + "a cast that may have gone elsewhere forbids nothing for your target"
mutate(SENSE,
       "\t\treturn pressed and (OnYou() or plain(UnitGUID(\"target\"))) or nil\n",
       "\t\treturn OnYou() or plain(UnitGUID(\"target\"))\n",
       "third-moments: a cast aimed elsewhere by a macro forbids the target's",
       expect=ELSEWHERE, script=S)
mutate(SENSE,
       "\tfor i = 0, #GROUP_UNITS do\n\t\tlocal unit = GROUP_UNITS[i] or \"target\"\n",
       "\tfor i = 0, 0 do\n\t\tlocal unit = GROUP_UNITS[i] or \"target\"\n",
       "third-moments: a spell on somebody who is not your target marks nobody",
       expect=ELSEWHERE, script=S)
GIVEN = N + "a blessing you give somebody else leaves your own Divine Shield alone"
mutate(SENSE,
       "whom = CastWentTo(cast and sentTo[cast], pressed) end\n",
       "whom = OnYou() or plain(UnitGUID(\"target\")) end\n",
       "third-moments: a blessing on a friend, a mob targeted, takes your Divine Shield away",
       expect=GIVEN, script=S)
mutate(MOMENTS,
       "\t\tif Sense.accepted.UNIT_SPELLCAST_SENT then ev:RegisterUnitEvent(\"UNIT_SPELLCAST_SENT\", \"player\") end\n",
       "",
       "third-moments: nobody hears who a spell was sent at",
       expect=GIVEN, script=S)
mutate(SENSE,
       "\t\tif plain(UnitName(unit)) == name or ns.UnitFullName(unit) == name then\n",
       "\t\tif plain(UnitName(unit)) == name then\n",
       "third-moments: a spell sent at a whole name marks nobody",
       expect=GIVEN, script=S)

THROUGH = N + "a talent that lets a spell through its lockout keeps the card"
mutate(SENSE,
       "\tif lock.buff and mine and type(plain(mine(lock.buff))) == \"table\" then return \"yes\" end\n",
       "",
       "third-moments: Divine Insight does not bring Power Word: Shield back",
       expect=THROUGH, script=S)
mutate(SENSE,
       "\tslot.unbound = lock.free ~= nil and ns.SpellKnown(lock.free)\n",
       "",
       "third-moments: Divine Shield goes dark under Forbearance with Light's Revocation",
       expect=THROUGH, script=S)
mutate(ACTIONS,
       "ranks = {642}, needs = {\"fight\", \"ready\", \"usable\", \"nolockout\", \"lowhealth\"}, cooldown = 300, "
       "fast = true, guard = \"twice\", later = true, lockout = { aura = 25771, free = 146956,",
       "ranks = {642}, needs = {\"fight\", \"ready\", \"usable\", \"nolockout\", \"lowhealth\"}, cooldown = 300, "
       "fast = true, guard = \"twice\", later = true, lockout = { aura = 25771, free = 642,",
       "third-moments: Divine Shield is offered under Forbearance without the talent",
       expect=THROUGH, script=S)
SHORTER = N + "a lockout your own talents and heals cut short ends when it does"
mutate(SENSE,
       "\t\tif ns.SpellKnown(talent) then ends = ends - seconds end\n",
       "",
       "third-moments: Forbearance lasts its whole minute with Sacred Duty",
       expect=SHORTER, script=S)
mutate(SENSE,
       "\t\tif ns.SpellKnown(talent) then ends = ends - seconds end\n",
       "\t\tends = ends - seconds\n",
       "third-moments: Forbearance is cut short by a talent you do not have",
       expect=SHORTER, script=S)
mutate(DATA,
       "seconds = 30, shorter = { [1250315] = 10 } },\n",
       "seconds = 30 },\n",
       "third-moments: Hypothermia lasts its whole half minute with Frost Conditioning",
       expect=SHORTER, script=S)
mutate(SENSE,
       "\t\t\tKeepLock(lock.aura, whom, ends - ease.seconds, now)\n",
       "",
       "third-moments: Weakened Soul outlives Divine Grace",
       expect=SHORTER, script=S)
mutate(SENSE,
       "\t\tif ends and (ease.known == nil or ns.SpellKnown(ease.known)) then\n",
       "\t\tif ends then\n",
       "third-moments: any Flash Heal shortens Weakened Soul",
       expect=SHORTER, script=S)
mutate(ACTIONS,
       "10965, 25314, 402174, 1240720,",
       "10965, 25314, 1240720,",
       "third-moments: Penance leaves Weakened Soul its whole time with Renewed Hope",
       expect=SHORTER, script=S)
SHARED = N + "a spell that shares its wait with the one just cast stays dark"
mutate(MOMENTS,
       "\t\tif wait then other.readyAt = now + wait end\n",
       "",
       "third-moments: Earth Shock lights just after Flame Shock",
       expect=SHARED, script=S)
mutate(MOMENTS,
       "\t\t\t\t\tfor _, id in ipairs(entry.row.ranks or {}) do byId[id] = byId[id] or slot end\n",
       "",
       "third-moments: Earth Shock lights just after its own first rank",
       expect=SHARED, script=S)
mutate(ACTIONS,
       "\t\t\t\t\tused[id].with = used[id].with or row.with\n",
       "",
       "third-moments: a row written by hand knows nothing of a shared wait",
       expect=SHARED, script=S)
BLOCK = N + "Shield Block is asked for again once it has run out"
mutate(SENSE,
       "GetTime() - slot.castAt < (slot.row.lasts or Sense.HELD_SECONDS)",
       "GetTime() - slot.castAt < Sense.HELD_SECONDS",
       "third-moments: Shield Block is held for half a minute",
       expect=BLOCK, script=S)
STRANGER = N + "a shield for the group alone is dark for a stranger"
mutate(ACTIONS,
       "\"friendly\", \"nolockout\", \"ingroup\", \"friendlowhealth\", \"inrange\"}, cooldown = 4,",
       "\"friendly\", \"nolockout\", \"friendlowhealth\", \"inrange\"}, cooldown = 4,",
       "third-moments: Power Word: Shield lights for a stranger",
       expect=STRANGER, script=S)
mutate(SENSE,
       "\tif type(UnitIsUnit) == \"function\" and plain(UnitIsUnit(\"target\", \"player\")) == true then return \"yes\" end\n"
       "\tif plain(UnitInParty",
       "\tif plain(UnitInParty",
       "third-moments: your own shield goes dark while you are alone",
       expect=STRANGER, script=S)
mutate(SENSE,
       "\tif type(inParty) == \"function\" and plain(inParty(\"target\")) == true\n"
       "\t\tor type(inRaid) == \"function\" and plain(inRaid(\"target\")) == true then return \"yes\" end\n",
       "",
       "third-moments: a party member's pet is nobody's",
       expect=STRANGER, script=S)

mutate(SENSE,
       "\tif slot and slot.row.players then return \"no\", \"your target is not in your group\" end\n",
       "",
       "third-moments: Divine Intervention gives the paladin's life for a pet",
       expect=N + "Divine Intervention is never offered for a pet", script=S)

PLAIN = N + "a plain client is believed on Forbearance, a second after the cast"
mutate(SENSE,
       "(Sense.MaybeHidden(lock.aura) or now - (at.cast or 0) < LOCK_LANDS) then\n",
       "Sense.MaybeHidden(lock.aura) then\n",
       "third-moments: a refused blessing flashes before Forbearance lands",
       expect=PLAIN, script=S)
mutate(SENSE,
       "(Sense.MaybeHidden(lock.aura) or now - (at.cast or 0) < LOCK_LANDS) then\n",
       "true then\n",
       "third-moments: Forbearance outlives you where the client says it is gone",
       expect=PLAIN, script=S)

# ------------------------------------------------ the generated list
PRAYER = N + "Prayer of Healing follows its client, and its switch is kept"
mutate(DATA,
       "local SETS = { camelot = OLD, vanilla = ERA,",
       "local SETS = { camelot = OLD, vanilla = OLD,",
       "third-moments: Forever and Classic Era share one list, and one Prayer of Healing",
       expect=PRAYER, script=S)
mutate("Modules/Combat/Init.lua",
       "\t\tCarryMoved(moments)\n",
       "",
       "third-moments: Forever's Prayer of Healing switch is lost",
       expect=PRAYER, script=S)
mutate("Modules/Combat/Init.lua",
       "\t\tif here[new] and not here[old] then\n",
       "\t\tif true then\n",
       "third-moments: Classic Era's Prayer of Healing switch is carried off",
       expect=PRAYER, script=S)
MOVES = N + "every action that moved takes all of its settings along"
INIT = "Modules/Combat/Init.lua"
for line, what in ((
        "\t[\"combat-self_heal-binding-heal\"] = \"combat-target_heal-binding-heal\",\n", "Binding Heal"), (
        "\t[\"combat-self_resource-vanish\"] = \"combat-self_defense-vanish\",\n", "Vanish"), (
        "\t[\"combat-self_resource-feint\"] = \"combat-self_defense-feint\",\n", "Feint")):
    mutate(INIT, line, "", "third-moments: %s loses its switch as it moves" % what, expect=MOVES, script=S)
mutate(INIT,
       "{ \"healthBy\", \"places\", \"attach\", \"sizes\" }",
       "{ \"healthBy\", \"places\", \"sizes\" }",
       "third-moments: a card beside the prompt comes loose as its action moves",
       expect=MOVES, script=S)
mutate(ACTIONS,
       "key = \"combat-self_defense-vanish\"",
       "key = \"combat-self_resource-vanish\"",
       "third-moments: Forever's Vanish is offered for low energy",
       expect=N + "a rogue is offered Vanish on every client, for low health", script=S)
TARGET = N + "a defence of your own takes no target away"
mutate(ACTIONS,
       "ranks = {871, 29061}, needs = {\"fight\", \"ready\", \"usable\", \"lowhealth\", \"missingown\"},",
       "ranks = {871, 29061}, self = true, needs = {\"fight\", \"ready\", \"usable\", \"lowhealth\", \"missingown\"},",
       "third-moments: Shield Wall takes your target away and hands it back",
       expect=TARGET, script=S)
mutate(ACTIONS,
       "key = \"combat-target_heal-power-word-shield\", category = \"target_heal\", ranks = {25218,",
       "key = \"combat-target_heal-power-word-shield\", category = \"target_heal\", ranks = {44291}, was = {25218,",
       "third-moments: Burning Crusade's Power Word: Shield is a spell nobody learns",
       expect=N + "a priest is offered Power Word: Shield on every client", script=S)
LENT = N + "Forever and Classic Era each keep the cards the other's data shows"
mutate(ACTIONS,
       "key = \"combat-target_heal-riptide\", category = \"target_heal\", ranks = {408521}",
       "key = \"combat-target_heal-riptide\", category = \"target_heal\", ranks = {1}",
       "third-moments: Forever's shaman loses Riptide",
       expect=LENT, script=S)
BAR = N + "a low bar is answered by spells that fill it, and low health by defences"
mutate(ACTIONS,
       "key = \"combat-self_defense-feint\", category = \"self_defense\", ranks = {1966}, needs = {\"fight\", \"ready\", \"usable\", \"lowhealth\", \"missingown\"}, cooldown = 15,",
       "key = \"combat-self_resource-feint\", category = \"self_resource\", ranks = {1966}, needs = {\"fight\", \"ready\", \"usable\", \"lowpower\"}, cooldown = 15,",
       "third-moments: a rogue low on energy is told to spend it on Feint",
       expect=BAR, script=S)

# ------------------------------------------------ memory
OWN = N + "the game keeps its own client's lists and no other's"
mutate(ACTIONS,
       "if ns.KeepOwnClient then ns.KeepOwnClient(ns.MOMENT_SETS) end\n",
       "",
       "third-moments: the fight's spells of four other clients stay in memory",
       expect=OWN, script=S)
mutate("Buffs.lua",
       "ns.CONSUMABLES or {} }) do ns.KeepOwnClient(byClient) end\n",
       "ns.CONSUMABLES or {} }) do local _ = byClient end\n",
       "third-moments: the foods and elixirs of four other clients stay in memory",
       expect=OWN, script=S)
mutate("Modules/Pets/HunterPet.lua",
       "ns.KeepOwnClient(ns.BEAST_FOODS)\n",
       "",
       "third-moments: the pet foods of the other clients stay in memory",
       expect=OWN, script=S)
mutate("Flavour.lua",
       "\t\tif client ~= decided.flavour then byClient[client] = nil end\n",
       "\t\tbyClient[client] = nil\n",
       "third-moments: the player's own client's lists go too",
       expect=OWN, script=S)
