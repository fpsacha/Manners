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
       "\t\t\tand (slot.row.peace == true or (Sense.fighting",
       "\t\t\tand ((Sense.fighting",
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
