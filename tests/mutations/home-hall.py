# Mutations for Home as the hall has it (Options/Window/WindowHome.lua, WidgetsHomeHead.lua,
# WidgetsHome.lua, WidgetsFigure.lua, and the ledger's faces). Caught by
# tests/scenarios/home-hall.lua.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "home-hall: "
CLOTH = "Options/Window/WindowHome.lua"
HEAD = "Options/Window/WidgetsHomeHead.lua"
HOME = "Options/Window/WidgetsHome.lua"
FIGURE = "Options/Window/WidgetsFigure.lua"
FLOW = "Options/Window/WindowFlow.lua"
PAGE = "Options/Window/WindowPage.lua"
CHROME = "Options/Window/WindowChrome.lua"
LEDGER = "Ledger.lua"


def _m(file, old, new, label, expect):
    mutate(file, old, new, P + label, expect=P + expect, script=S)


# ------------------------------------------------ the character
STANDS = "the character stands before the cloth, bows once a session, follows a new shape and is let go with the window"
_m(CLOTH, "\t\thero.greeted = true\n", "", "the character bows at every opening", STANDS)
_m(FIGURE, "\tself:RegisterUnitEvent(\"UNIT_MODEL_CHANGED\", \"player\")\n", "", "a new shape is not heard of", STANDS)
_m(FIGURE, "\tself:UnregisterAllEvents()\n", "", "put away, the character still listens", STANDS)
_m("Options/Window/Window.lua", "\tUI.HideHero()\n", "", "the character is kept with the window shut", STANDS)
_m(FIGURE, "function() Tell(model, \"SetAnimation\", STAND) end", "function() end", "after the bow it does not stand again", STANDS)
_m(FIGURE, "\t\tTell(model, \"SetPortraitZoom\", at.zoom)\n", "", "the camera is left as it was", STANDS)
FAILS = "where the character cannot be drawn its portrait stands there, and nothing asks for a bow it has not got"
_m(FIGURE, "\t\tf.gaveUp = true\n", "", "a character that never loads leaves nothing", FAILS)
_m(FIGURE, "\tif not f.model then return f.portrait:Show_(\"player\") end\n", "", "a client with no 3D frame breaks Home", FAILS)
_m(FIGURE, "Tell(model, \"HasAnimation\", BOW) ~= true then return false end", "false then return false end",
   "a character with no bow is told to", FAILS)
_m(HOME, "\t\t\tif returned and row.sum.returned > returned then UI().HeroBow() end\n", "", "a favour returned gets no bow",
   "a favour returned while Home is open has the character bow")

# ------------------------------------------------ faces
FACE = "a face is somebody's own while a unit is them, then their race's, then their class's"
_m(FIGURE, "who == \"player\" and who or who.unit or who.name and ns.UnitFor and ns.UnitFor(who.name)", "who == \"player\" and who",
   "somebody in sight is drawn as anybody", FACE)
_m(FIGURE, "\tif DRAWN[who.race] and", "\tif who.race and", "a portrait some client has no file for", FACE)
_m(FIGURE, "(who.sex == 3 and \"Female-\" or \"Male-\")", "\"Male-\"", "every woman is drawn as a man", FACE)
KEPT = "the ledger keeps the race and the sex of whoever it can see, and nothing else in their place"
_m(LEDGER, "\t\tAddSpell(e, spell)\n\t\tLook(e)\n\t\tif useless", "\t\tAddSpell(e, spell)\n\t\tif useless", "a favour keeps no face", KEPT)
_m(LEDGER, "\tif Secret(race) or type(race) ~= \"string\" or #race > 20 or not race:find(\"^%a+$\") then return nil end\n",
   "\tif type(race) ~= \"string\" then return nil end\n", "a damaged file gives any race", KEPT)
_m(LEDGER, "local out = { kind = \"given\", name = name, class = class, race = race, sex = sex, at = at,", "local out = { kind = \"given\", name = name, class = class, at = at,",
   "a reload forgets what they look like", KEPT)

# ------------------------------------------------ the prompt and its key
KEY = "Set a key waits for one and says so under it, with the two other ways; Escape and another page end the wait"
_m(HEAD, "\t\tif row.key then LayPopover(row) end\n", "", "nothing says that a key is waited for", KEY)
_m(CLOTH, "\t\t\tW.StopCapture()\n", "", "on another page a key is still waited for", KEY)
_m("Options/Shared.lua", ", tostring(ns.Setup.Key()) }, \"|\")", " }, \"|\")", "a key set elsewhere is not seen on Home", KEY)
_m(HEAD, "\t\t\tlocal shown = not Bind().Hidden(b.item)\n", "\t\t\tlocal shown = false\n", "the other ways to a key are not offered", KEY)
PRESS = "a press on the drawing lights the real prompt, and casts nothing"
_m(HEAD, "\tif not InCombatLockdown() and ns.Prompt:Showing() then", "\tif ns.Prompt:Showing() then", "in a fight a press touches the real prompt", PRESS)
_m(HEAD, "\tif not InCombatLockdown() and ns.Prompt:Showing() then", "\tif false then", "a press on the drawing does nothing", PRESS)
NOBODY = "nobody on the prompt, the drawing names nobody and is dim; a new player's press is practice, and is thanked for"
_m(HEAD, "\t\tlocal entry = false\n", "\t\tlocal entry\n", "with nobody on it the drawing names somebody", NOBODY)
_m(HEAD, "row.box:SetAlpha((row.empty or row.thanked) and 0.45 or 1)", "row.box:SetAlpha(1)", "an empty prompt is as bright as ever", NOBODY)
_m(HEAD, "\t\trow.thanked = true\n", "", "Anna does not answer", NOBODY)
_m(HEAD, "row.keyed = not row.practice and not", "row.keyed = not", "practice and the key at once", NOBODY)

# ------------------------------------------------ kindness, lately
SAYS = "each kindness says who, what, how long ago and how it stands, with what came and what went back"
_m(HOME, "\tlocal got, gave = not given and (e.spells[1] or 0) or nil, given and e.spell or e.gave\n",
   "\tlocal got, gave = e.spells[1] or 0, given and e.spell or e.gave\n", "a gift of yours came from them", SAYS)
_m(HOME, "\tIconAt(r.icons[2], mine, owed)\n", "\tIconAt(r.icons[2], mine)\n", "what is owed looks returned", SAYS)
_m(HOME, "\t\tif n > 0 then parts[#parts + 1]", "\t\tif n >= 0 then parts[#parts + 1]", "a count of nothing is written out", SAYS)
_m(HOME, "\t\tif n == 0 then\n", "\t\tif false then\n", "an empty ledger says nothing", SAYS)
_m(HOME, "\tr.ago = ns.Ledger.Ago(now - e.at)\n", "\tr.ago = ns.Ledger.Ago(e.at)\n", "every kindness is as old as the clock", SAYS)
_m(HOME, "\t\tif row.stamp ~= stamp or row.store ~= ns.db.char.ledger then\n", "\t\tif true then\n", "the whole ledger is read at every repaint",
   "ten thousand entries are read once, and again only when one is added")
_m(LEDGER, "\tstamp = stamp + 1\n", "", "a new gift is not seen", "ten thousand entries are read once, and again only when one is added")

# ------------------------------------------------ how the page lies
LIES = "the list and the switches share their rows, and the fold ends the right half, or the page in a low window"
_m(HOME, "\t\tlocal spans = n > 0 and k.says and n or math.max(1, beside)\n", "\t\tlocal spans = 1\n", "the list is one row beside the switches", LIES)
_m(PAGE, "\t\tif sec.def.beside and short then after", "\t\tif false then after", "in a low window the fold comes before the candles", LIES)
_m(FLOW, "\t\tAlone(sec, p)\n\t\tsec.under = p.sec\n", "\t\tsec.under = p.sec\n", "the fold opens on nothing", LIES)
_m(FLOW, "\tlocal first = math.floor((wide - between) * split)\n", "\tlocal first = half\n", "Home's halves are equal", LIES)
_m(FLOW, "\tif cell.spans then return cell.spans end\n", "", "a list of rows is as high as one", LIES)
GIVES = "the cloth gives way to the search and to the changed settings alone, and comes back"
_m(CLOTH, "and not UI.Searching() and UI.changedOnly ~= UI.page", "and not UI.Searching()", "the changed settings stand under the whole scene", GIVES)
_m(CHROME, "math.max(0, math.ceil(m.titleY + m.title + 7 + tall + 8 - m.hero.bar[2]))", "0", "a long line runs into the prompt", GIVES)

# ------------------------------------------------ what is on
ON = "a switch on Home is its own page's: it says the same, writes the same, waits and greys with it"
_m("Options/Advanced.lua", "\t\t\"prompt.thankEmote\", \"givenBox\",\n", "\t\t\"givenBox\",\n", "Home's reset leaves a change it counts", ON)
_m(HOME, "\t\tlocal waits = one.page and UI().ModuleWaits(one.page)\n", "\t\tlocal waits = false\n", "a module that waits does not say so", ON)
_m(HOME, "\t\trow.says = row.off and W.OffNote(row) or says", "\t\trow.says = says", "greyed for a fight, a switch does not say why", ON)
_m(HOME, "\tif module and ns.ModuleMissing(module.id) then return false end\n", "", "a module with no folder keeps its place",
   "a module this client has no folder for leaves its place to the next")
mutate("Options/Shared.lua", "elseif type(raw) == \"table\" and not raw.again then", "elseif type(raw) == \"table\" then",
       P + "a sentence sends to Home for a switch of Words", expect="thank-everyone: a rogue's Start here points at the /thank", script=S)

# ------------------------------------------------ the next goal
LIT = "one slim row says the nearest goal with its bar and leads to it and to all of them, no candle on the page; without the module the next step is there"
_m(HOME, "\t\trow.all:SetShown(A ~= nil)\n", "\t\trow.all:SetShown(true)\n", "without achievements the row leads to them", LIT)
_m(HOME, "A.NextUp(st, 1)[1] or nil", "A.NextUp(st, 2)[2] or nil", "the goal on Home is not the nearest", LIT)
_m(HOME, "or store.nextSteps == nil and store.setupSeen == true then", "then", "the steps somebody put away are back", LIT)
mutate(FLOW, "\tif sec.def.aside then says, press, less = sec.def.aside() end\n", "", "achievements-weekly: a heading has no count at its end",
       expect="achievements-weekly: eight weeks kept of a season earn its seal", script=S)

# ------------------------------------------------ what steps aside
ASIDE = "a setting of Home that is looked for is shown while the first questions wait, which come back after"
_m(PAGE, "\tif gone and not gone() then UI.askedPast = true end\n", "", "the search leads to nothing on a first Home", ASIDE)
_m("Options/Window/Window.lua", "\tUI.askedPast = nil\n", "", "the first questions do not come back", ASIDE)
_m(CHROME, "\tif key ~= \"simple\" and UI.Asking() then\n", "\tif false then\n", "Snooze is found where it is not shown", ASIDE)
