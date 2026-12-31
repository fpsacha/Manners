# The third pass over Words and emotes, When I hold back and Top-ups and favours
# (tests/scenarios/third-page-hold.lua): each fault put back has to be caught by the
# scenario that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
N = "third-page-hold: "
LAYOUT = "Options/Window/Layout.lua"
SAY = "Options/Say.lua"
WHEN = "Options/When.lua"

mutate(LAYOUT,
       "{ \"click.firstNameOnly\", needs = { \"click.enabled\", \"click.thankWhisper\", \"who.ask\" } }",
       "\"click.firstNameOnly\"",
       "third-page-hold: First name only stays greyed with nothing said",
       expect=N + "First name only is there while", script=S)

mutate("Options/Window/WindowPage.lua",
       "\t\t\t\tif not SwitchedOff(on.item) then return nil end\n\t\t\t\tfirst = first or on\n",
       "\t\t\t\tif SwitchedOff(on.item) then return on end\n",
       "third-page-hold: one switch off of the two takes a shared row away",
       expect="menupass-quiet: what the two thanks share is not drawn with both off", script=S)

GROUPED = N + "Say it while grouped reads and writes the two old switches"
mutate(SAY,
       "return party and raid and \"group\" or party and \"party\" or raid and \"raid\" or \"always\"",
       "return party and \"group\" or raid and \"raid\" or \"always\"",
       "third-page-hold: silent in a party alone reads as silent in a raid too",
       expect=GROUPED, script=S)
mutate(SAY,
       "\t\t\t\t\tSP().quietInRaid = v == \"raid\" or v == \"group\"\n",
       "",
       "third-page-hold: the choice leaves the raid's switch as it was",
       expect=GROUPED, script=S)

mutate("Options/Window/WidgetsEntry.lua",
       "\t\treturn math.max(fit[1], math.min(fit[2], held + 2))\n",
       "\t\treturn fit[2]\n",
       "third-page-hold: a box of one line as tall as one of twenty-six",
       expect=N + "a box of lines is as tall as what it holds", script=S)

OWN = N + "In character's button and box are said to be its own"
mutate(SAY,
       "\t\t\t\t-- Another set has no line of In character's to leave out.\n"
       "\t\t\t\thidden = function() return speechOff() or not inCharacter() end,\n",
       "\t\t\t\t-- Another set has no line of In character's to leave out.\n"
       "\t\t\t\thidden = speechOff,\n",
       "third-page-hold: a dead button under every ordinary set",
       expect=OWN, script=S)
mutate(SAY,
       "return inCharacter() and L[\"A few of its lines (typing here turns In character off)\"] or L[\"Your lines\"]",
       "return L[\"Your lines\"]",
       "third-page-hold: In character's examples called your lines",
       expect=OWN, script=S)

EMOTES = N + "the other emotes are a field that says how many, counted as one change"
mutate("Options/Window/WindowPage.lua",
       "\t[\"click.thankEmoteMore\"] = function() return next(Profile().prompt.thankEmoteMore or {}) ~= nil end,\n",
       "",
       "third-page-hold: the other emotes are no change",
       expect=EMOTES, script=S)
mutate(SAY,
       "if token ~= P().thankEmoteToken then values[token]",
       "if true then values[token]",
       "third-page-hold: the emote picked counted among the others",
       expect=EMOTES, script=S)

ROGUE = N + "a rogue has First name only with the thanks"
mutate(SAY,
       "THANKS_ONLY.thankFirstName = true\n",
       "THANKS_ONLY.firstNameOnly = true\n",
       "third-page-hold: a rogue's card about a line he never says",
       expect=ROGUE, script=S)
mutate(SAY,
       "set = function(_, v) spSet({ \"firstNameOnly\" }, v) end,",
       "set = function(_, v) spSet({ \"thankFirstName\" }, v) end,",
       "third-page-hold: a rogue's First name only writes a field nobody reads",
       expect=ROGUE, script=S)

ASK = N + "asking says when In character speaks instead"
mutate("Options/Who.lua",
       "\t\t\treturn off() or line == \"any\" or line == \"own\"\n",
       "\t\t\treturn off()\n",
       "third-page-hold: In character said to speak over your own words",
       expect=ASK, script=S)
mutate(LAYOUT,
       "\t\t[\"who.askMinLevel\"] = { kind = \"number\", zero = L[\"Anybody\"] },\n",
       "",
       "third-page-hold: the lowest level to ask reads a bare 0",
       expect=ASK, script=S)

PLATES = N + "Show friendly nameplates is on the page once"
mutate(SAY,
       "\t\t\t\t\t\tor (windowShown() and ns.WindowUI.StripHasPlates())\n",
       "",
       "third-page-hold: the strip's button again on the card",
       expect=PLATES, script=S)
mutate("Options/Window/WindowChrome.lua",
       "\treturn kind == \"plates\" and (strip.lockItem == nil or UI.Hidden(strip.lockItem))\n",
       "\treturn (strip.lockItem == nil or UI.Hidden(strip.lockItem))\n",
       "third-page-hold: the card leaves the button to a strip that has none",
       expect=PLATES, script=S)

MANA = N + "nothing is drawn under a mana floor that is off"
mutate(WHEN,
       "\t\treturn ns.OptionsWindow ~= nil and ns.OptionsWindow:IsShown() and (tonumber(F().manaFloor) or 0) <= 0\n",
       "\t\treturn false\n",
       "third-page-hold: a dead choice under Save mana below at Off",
       expect=MANA, script=S)
mutate(LAYOUT,
       "\t\t[\"when.manaFloorKeeps\"] = \"when.manaFloor\",\n",
       "",
       "third-page-hold: search loses what is still offered on low mana",
       expect=MANA, script=S)

HUNTER = N + "a hunter's Top-ups has what moves his own"
mutate(WHEN,
       "\t\t\t\thidden = function() return nobodysBuffs() or not HasClassBuffs() and F().selfTopUp ~= false end,\n",
       "",
       "third-page-hold: a hunter's choice about other people",
       expect=HUNTER, script=S)
mutate(WHEN,
       "\t\tif not HasClassBuffs() then when = ns.SelfWhenBuffed(F()) end\n",
       "",
       "third-page-hold: a hunter's sliders behind a choice he does not have",
       expect=HUNTER, script=S)
mutate(WHEN,
       "return nobodysBuffs() or not HasClassBuffs() and F().selfTopUp ~= false end,",
       "return not HasClassBuffs() end,",
       "third-page-hold: a hunter with no way out of top-ups chosen before",
       expect=HUNTER, script=S)

NOBODY = N + "a hunter with My Buffs off has no Top-ups card at all"
mutate(WHEN,
       "\t\tif nobodysBuffs() then return true end\n",
       "",
       "third-page-hold: two sliders that move nothing with My Buffs off",
       expect=NOBODY, script=S)
mutate(WHEN,
       "return nobodysBuffs() or not HasClassBuffs() and F().selfTopUp ~= false end,",
       "return not HasClassBuffs() and F().selfTopUp ~= false end,",
       "third-page-hold: a choice that decides nothing with My Buffs off",
       expect=NOBODY, script=S)
mutate(WHEN,
       "\t\t\t\thidden = nobodysBuffs,\n",
       "",
       "third-page-hold: a heading over nothing with My Buffs off",
       expect=NOBODY, script=S)

mutate(LAYOUT,
       "\t\t\t\t\t-- What counts, then how long it is kept.\n\t\t\t\t\t\"advanced.owedClassBuffsOnly\",\n",
       "\t\t\t\t\t-- What counts, then how long it is kept.\n",
       "third-page-hold: what counts as a favour gone from the page",
       expect=N + "Top-ups and favours is read in one go", script=S)

ALONE = N + "a weapon stone is said to wait until it is gone for somebody playing alone"
mutate("Commands.lua",
       "\t\t\t\t\telseif WaitsForTheEnd(family) then\n\t\t\t\t\t\tout[#out + 1]",
       "\t\t\t\t\telseif false then\n\t\t\t\t\t\tout[#out + 1]",
       "third-page-hold: a stone's top-up promised to somebody alone",
       expect=ALONE, script=S)
mutate("Commands.lua",
       "\t\t\t\t\telseif WaitsForTheEnd(family) then\n\t\t\t\t\t\trow.never",
       "\t\t\t\t\telseif false then\n\t\t\t\t\t\trow.never",
       "third-page-hold: the table gives a stone's top-up to somebody alone",
       expect=ALONE, script=S)
mutate("Commands.lua",
       "\t\t\t\t\telseif WaitsForTheEnd(family) then\n\t\t\t\t\t\tout[#out + 1]",
       "\t\t\t\t\telseif seconds and WaitsForTheEnd(family) then\n\t\t\t\t\t\tout[#out + 1]",
       "third-page-hold: an oil of unknown length promised a top-up to somebody alone",
       expect=ALONE, script=S)
mutate("Commands.lua",
       "\t\t\t\t\telseif WaitsForTheEnd(family) then\n\t\t\t\t\t\trow.never",
       "\t\t\t\t\telseif seconds and WaitsForTheEnd(family) then\n\t\t\t\t\t\trow.never",
       "third-page-hold: the table gives an oil of unknown length a top-up alone",
       expect=ALONE, script=S)
mutate("Options/Window/WidgetsDiag.lua",
       " or d.unknown and L[\"Unknown\"] or L[\"No timer\"]",
       " or L[\"No timer\"]",
       "third-page-hold: an oil of unknown length said to have no timer",
       expect=ALONE, script=S)

mutate("Commands.lua",
       "\t\tlocal both = db.speech.quietInParty == true and db.speech.quietInRaid == true\n",
       "\t\tlocal both = false\n",
       "third-page-hold: /manners debug gives half of what Say it while grouped is set to",
       expect="quiet-groups: the thank-you whisper still goes, and debug says why no line", script=S)

ROWS = N + "a slider's label clears the row over it"
mutate("Options/Window/Widgets.lua",
       'ROW_AIR, WORDS_LEAST = 20, 12, 110',
       'ROW_AIR, WORDS_LEAST = 20, 0, 110',
       "third-page-hold: a slider's label against the hairline over it",
       expect=ROWS, script=S)
mutate("Options/Window/Widgets.lua",
       '\tlocal tall = words + (why > 0 and why + W.UNDER or 0)\n',
       '\tlocal tall = words\n',
       "third-page-hold: the hairline through a greyed switch's reason",
       expect=ROWS, script=S)
