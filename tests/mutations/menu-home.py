# Mutations for Home, People and Top-ups and favours as put together again:
# tests/scenarios/menu-home.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one fault back and
# names the scenario that objects.

S = "runscenarios.py"
N = "menu-home: "
LAYOUT = "Options/Window/Layout.lua"

CHOOSER = N + "the modules' chooser stands open on Home while it waits, and only then"
HELD = N + "a place rule that holds everybody back is what the card and the Right now line say"
UNDER = N + "passers-by and the raid groups stand under their own switches and go with them"
RESET = N + "Reset on Chat and minimap's head shows with its dot and puts back that fold alone"
QUIET = N + "every chat line greys under Hide all Manners messages and says why"
RETRY = N + "Offer held-back buffs again comes up on Home as a buff is held"
ROGUE = N + "a rogue's note is grey, and the box of buffs given is there only to put away"

# The chooser in a shut fold, where nobody saw it.
mutate(LAYOUT,
       "{ key = \"general.moduleChooser\", title = L[\"Optional modules\"], items = {\n",
       "{ key = \"general.moduleChooser\", title = L[\"Optional modules\"], fold = true, items = {\n",
       "menu-home: the modules' chooser shut in a fold",
       expect=CHOOSER, script=S)

mutate(LAYOUT,
       "[\"general.modulesWelcome\"] = true, [\"general.modulesWelcomeDone\"] = true, ",
       "",
       "menu-home: the modules' chooser left out of the simple view",
       expect=CHOOSER, script=S)

# The card and the line say nobody is about under a place rule.
mutate("Options/Shared.lua",
       "local HOLDS = { placeheld = true, shortheld = true, teamhidden = true, mana = true }\n",
       "local HOLDS = { teamhidden = true, mana = true }\n",
       "menu-home: a place rule said as an empty crowd",
       expect=HELD, script=S)

mutate("Options/Shared.lua",
       "L[\"Right now: %s\"]:format((card.reason:gsub(\"|r\", \"|r|cff888888\")))",
       "L[\"Right now: %s\"]:format(card.reason)",
       "menu-home: the Right now line white after a name in gold",
       expect=HELD, script=S)

# The strip and the line under it, one sentence twice; and the line gone for
# the nameplates, which hold nobody back.
ONCE = N + "snoozed, People says it once, and the line is back with the snooze over"
mutate("Options/Shared.lua",
       "\t\t\treturn held == true and ns.WindowUI.StripSays()\n",
       "\t\t\treturn false\n",
       "menu-home: the strip's sentence said again by the Right now line",
       expect=ONCE, script=S)

mutate("Options/Shared.lua",
       "\t\t\treturn held == true and ns.WindowUI.StripSays()\n",
       "\t\t\treturn true\n",
       "menu-home: no Right now line in the window",
       expect=ONCE, script=S)

mutate("Options/Window/WindowChrome.lua",
       "\treturn line ~= nil and kind ~= \"plates\"\n",
       "\treturn line ~= nil\n",
       "menu-home: the nameplates' line counted as holding offers back",
       expect=ONCE, script=S)

mutate("Options/Advanced.lua",
       ":format(Page.RefTo(L[\"A right-click skips someone for\"], \"advanced.skipSeconds\"))",
       ":format(L[\"A right-click skips someone for\"])",
       "menu-home: the length for my own buffs names no page",
       expect=N + "the skip length for my own buffs names the page of the one it follows", script=S)

mutate("Options/Window/Window.lua",
       "who = true, people = true, when = true, quiet = true, diagnostics = true }\n",
       "who = true, when = true, quiet = true, diagnostics = true }\n",
       "menu-home: People's Right now line painted once and left",
       expect=N + "the Right now line on People follows the prompt", script=S)

# A note between the switch and its rows, which then take it for their parent
# and stay, greyed, with passers-by off.
mutate(LAYOUT,
       "\t\t\t\t\t{ \"who.strangersNote\", standIn = true },\n\t\t\t\t\t\"who.strangers\",\n",
       "\t\t\t\t\t\"who.strangers\",\n\t\t\t\t\t{ \"who.strangersNote\", standIn = true },\n",
       "menu-home: a note between Passers-by and its own rows",
       expect=UNDER, script=S)

mutate(LAYOUT,
       "\t\t\t\t\t{ \"who.skipRaidGroups\", indent = true, columns = 4 },\n",
       "\t\t\t\t\t{ \"who.skipRaidGroups\", columns = 4 },\n",
       "menu-home: the raid groups level with My party and raid",
       expect=UNDER, script=S)

# Reset on a fold's head: always there; on a click that is the whole page's;
# and a minimap button that does not follow.
mutate("Options/Window/WindowPage.lua",
       "\t\tb.reset:SetShown(changed)\n",
       "\t\tb.reset:SetShown(true)\n",
       "menu-home: Reset offered with nothing changed",
       expect=RESET, script=S)

mutate("Options/Window/WindowPage.lua",
       "ns.OptionsPage.ResetFields(sec.page, sec.def.reset)",
       "ns.OptionsPage.ResetPage(sec.page)",
       "menu-home: a fold's Reset puts back the page",
       expect=RESET, script=S)

mutate("Options/Advanced.lua",
       "\tif ns.RefreshMinimapButton then ns.Guard(\"minimap button\", ns.RefreshMinimapButton) end\n",
       "",
       "menu-home: the minimap button does not follow Reset",
       expect=RESET, script=S)

mutate(LAYOUT,
       "reset = { \"silentChat\", \"verbose\", \"loginLine\", \"keyReminder\",",
       "reset = { \"silentChat\", \"verbose\", \"loginLine\",",
       "menu-home: Reset forgets the key's reminder",
       expect=RESET, script=S)

# The reminder live while its line could not be said.
mutate("Options/Start.lua",
       "\t\t\t\t-- (Setup.ReminderHeld).\n\t\t\t\tdisabled = function() return ns.db.profile.silentChat == true end,\n",
       "\t\t\t\t-- (Setup.ReminderHeld).\n",
       "menu-home: the key's reminder live with every chat line hidden",
       expect=QUIET, script=S)

mutate(LAYOUT,
       "\t\t[\"general.keyReminder\"] = function() return L[\"Off while %s is on.\"]:format(NameOf(\"general.silentChat\")) end,\n",
       "",
       "menu-home: the key's reminder greyed with no word of why",
       expect=QUIET, script=S)

# Home not painted again as a buff starts or stops being held.
mutate("Options/Shared.lua",
       "\t\ttostring(ns.AnyHeldOff ~= nil and ns.AnyHeldOff()) }, \"|\")\n",
       "\t\t\"\" }, \"|\")\n",
       "menu-home: Offer held-back buffs again waits for a click",
       expect=RETRY, script=S)

mutate("Options/Who.lua",
       "\t\t\t\thidden = function() return not ns.AnyHeldOff() end,\n",
       "",
       "menu-home: Offer held-back buffs again with nothing held",
       expect=RETRY, script=S)

mutate(LAYOUT,
       "[\"when.targeting\"] = \"general.key\",",
       "",
       "menu-home: an open fold forgotten as it moved to Home",
       expect=N + "a fold of When to offer left open is open where its switch went", script=S)

mutate("Options/Start.lua",
       "not (HasClassBuffs() or ns.db.profile.givenBox == true)",
       "not HasClassBuffs()",
       "menu-home: no way to put another character's box away",
       expect=ROGUE, script=S)

mutate("Options/Start.lua",
       "\t\t\t\t\t\treturn L[\"Your class has no buff to give other players,",
       "\t\t\t\t\t\treturn \"|cffff8080\" .. L[\"Your class has no buff to give other players,",
       "menu-home: a rogue's class is shown as a fault",
       expect=ROGUE, script=S)

# My own buffs' skip put back from People while My own buffs draws it, and not
# put back when People does.
mutate("Options/Advanced.lua",
       "\t\tif not ModuleActive(\"mybuffs\") then\n\t\t\tResetField(\"timing.ownSkipMinutes\")\n",
       "\t\tif true then\n\t\t\tResetField(\"timing.ownSkipMinutes\")\n",
       "menu-home: People's reset reaches My own buffs",
       expect=N + "People's reset puts your own buffs' skip back only while its page draws it", script=S)

# The two rows left on People with My Buffs loaded: placed twice.
mutate("Modules/MyBuffs/Layout.lua",
       "\t\t\tif mine[section.items[i]] then table.remove(section.items, i) end\n",
       "",
       "menu-home: your own buffs' skip drawn on two pages",
       expect="every control has one place in the options window", script=S)

# In a fight, People says nothing of a change that waits.
mutate(LAYOUT,
       "people = \"who.combatNoticePeople\",\n",
       "\n",
       "menu-home: People quiet about a change made in a fight",
       expect="window: in a fight the controls the game refuses grey out, and the strip says why", script=S)
