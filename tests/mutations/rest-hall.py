# The last pages of the hall, the motion and the gamepad (tests/scenarios/rest-hall.lua): every
# fault put back has to be caught by the scenario that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "rest-hall: "
PROFILES = "Options/Window/WidgetsProfiles.lua"
LAYOUT = "Options/Window/Layout.lua"
SEARCH = "Options/Window/WindowSearch.lua"
SETUP = "Options/Window/FirstSetup.lua"
PLATES = "Options/Window/WidgetsPlates.lua"
WIDGETS = "Options/Window/Widgets.lua"
HOME = "Options/Window/WidgetsHome.lua"
WINDOW = "Options/Window/Window.lua"
DIAG = "Options/Window/WidgetsDiag.lua"
STAGE = "Options/Window/WidgetsStage.lua"
PAD = "Options/Window/WindowPad.lua"
AUTO = "AutoProfile.lua"
HALL = "Options/Window/WindowHall.lua"

CARDS = P + "every profile is a card"
PLACES = P + "switching by place is off until its switch is on"
FOUND = P + "what was found fills the page"
NOTHING = P + "nothing found has the unlit candle"
GOLD = P + "no page has two gold buttons"
FIRST = P + "the first setup stands in the hall"
MOVES = P + "a new page comes from clear"
RETURNED = P + "a favour returned while Home is open has its icon take its colour"
LENT = P + "the pad's buttons are lent while the window is open"
MASKS = P + "the first setup opens from its first step to its last"
SWITCHED = P + "a gamepad switched on while the window is open"
WALK = P + "every control of every page can be walked to with the pad"
STANDS = P + "the pad stands on a control with an ivory line"
LIST = P + "an open list has the pad to itself"

for _file, _old, _new, _what, _expect in (
    # ------------------------------------------------ Profiles
    (PROFILES, "\t\t\tcard.face:SetShown(it.inUse)\n", "\t\t\tcard.face:SetShown(true)\n", "every profile has your face", CARDS),
    (PROFILES, "\t\t\tcard:Dress(card.picked)\n", "\t\t\tcard:Dress(it.inUse)\n", "the cloth is the one in use's, not the picked one's", CARDS),
    (PROFILES, "W.Apply(row, self.key)", "ns.Profiles.Use(self.key)", "a click on a card changes the profile", CARDS),
    (PROFILES, "\t\tif cols > 2 and row.count <= 2 then cols, gap = 2, ns.WindowUI.Measures().columns end\n",
     "\t\tif cols > 2 and row.count <= 2 then cols = 1 end\n", "two profiles stand one under the other", CARDS),
    (AUTO, "inUse = name == current, who", "inUse = true, who", "every profile is in use", CARDS),
    (LAYOUT, "{ \"profiles.autoEnabled\", head = true }", "\"profiles.autoEnabled\"", "the switch of switching by place is a row", PLACES),
    ("Options/Window/WindowFlow.lua", "\t\th = math.max(h, OFF_H + math.ceil(W.TextHeight(f.says)) + 14 + (press and T.button or 0))\n", "",
     "a long sentence of an off part stands on its picture", PLACES),
    # ------------------------------------------------ search, what I changed
    (SEARCH, "\tsearch.rows = math.max(FEWEST, math.min(MOST, math.floor(room / RESULT_H)))\n", "\tsearch.rows = FEWEST\n",
     "a tall window shows eight results", FOUND),
    (SEARCH, "local room = UI.HEIGHT - m.head - UI.FOOTER - TOP - UNDER", "local room = UI.HEIGHT - m.head - TOP",
     "the last results stand under the foot", FOUND),
    (SEARCH, "ns.WindowWidgets.SpellIcon(UI.Plain(hit.label)) or rail and rail.icon or nil", "ns.WindowWidgets.SpellIcon(UI.Plain(hit.label))",
     "a result has no sign of its page", FOUND),
    (SEARCH, "\tUI.header.line:SetText(UI.SearchLine())\n", "", "the head keeps the count of the words before", NOTHING),
    (SEARCH, "#UI.SectionPages(rail) == 1 and rail.title or hit.page", "hit.page", "the way to a setting names the page another way than the rail", FOUND),
    (SEARCH, "\tb.ribbon:SetShown(search.changed ~= nil)\n", "\tb.ribbon:SetShown(false)\n", "What I changed has no ribbons", NOTHING),
    (SEARCH, "\t\tsearch.empty:Hide()\n", "", "the candle of nothing found stays over a list", NOTHING),
    # ------------------------------------------------ one gold thing
    (DIAG, "row.bug.primary = Page().DiagState().run == nil\n", "row.bug.primary = true\n", "Help has two gold buttons while something holds the prompt back", GOLD),
    (STAGE, "\ts.move.primary = true\n", "", "Move is not the gold button of The prompt", GOLD),
    # ------------------------------------------------ the first setup
    (SETUP, "\tcard:Dress(on)\n", "\tcard:Dress(true)\n", "every card of the first setup is cloth", FIRST),
    (SETUP, "\tif not step.head and page.title then head = math.max(", "\tif false then head = math.max(",
     "a question of two lines runs over the hem", FIRST),
    (SETUP, "\tsmall = 322,\n", "\tsmall = 220,\n", "a button of the place step is under the foot", FIRST),
    (SETUP, "local head, page = step.head or HEAD, step.page\n", "local head, page = HEAD, step.page\n", "the first step's cloth is no deeper than the others'", FIRST),
    # ------------------------------------------------ motion
    (WINDOW, "\t\tns.WindowWidgets.FadeIn(UI.view.child, 0.12)\n", "", "a new page is there at once", MOVES),
    (PLATES, "\ton = on == true and not W.Calm()\n", "\ton = on == true\n", "a candle breathes with calm animations", MOVES),
    (PLATES, "\t\tif not on then self:Breathe(false) end\n", "", "a candle put away goes on breathing", MOVES),
    (WIDGETS, "box.track:IsVisible() and not W.Calm() then", "box.track:IsVisible() then", "a switch slides with calm animations", MOVES),
    (HOME, "\tif back and mine then W.FadeIn(r.icons[2], 0.3, 0.35) end\n", "", "a favour returned has its colour at once", RETURNED),
    (HOME, "local back = r.owed == true and not owed and", "local back = not owed and", "every repaint of Home fades a returned favour again", RETURNED),
    (HALL, "\t\t\tif i == 1 then Trim(t, \"TL\", \"BL\") else Trim(t, \"TR\", \"BR\") end\n", "\t\t\tTrim(t, \"TL\", \"TR\", \"BL\", \"BR\")\n",
     "a texture of the first setup has four masks", MASKS),
    (SETUP, "\tlocal window = CreateFrame(\"Frame\", \"MannersFirstSetup\", UIParent)\n", "\twindow = CreateFrame(\"Frame\", \"MannersFirstSetup\", UIParent)\n\twindow:Show()\n",
     "a first setup whose build failed counts as open", MASKS),
    # ------------------------------------------------ the gamepad
    (PAD, "\"GAME_PAD_ACTIVE_CHANGED\", \"GAME_PAD_CONNECTED\", ", "", "a pad switched on under the open window gets nothing", SWITCHED),
    (PAD, "\t\tif event ~= \"PLAYER_REGEN_DISABLED\" and ns.GamepadActive() then\n", "\t\tif event ~= \"PLAYER_REGEN_DISABLED\" then\n",
     "a pad switched off keeps its buttons", SWITCHED),
    (PAD, "if InCombatLockdown() or not (f:IsVisible() and ns.GamepadActive()) then return end", "if InCombatLockdown() or not f:IsVisible() then return end",
     "the pad's buttons are taken with no gamepad on", LENT),
    (PAD, "\tfights:RegisterEvent(\"PLAYER_REGEN_DISABLED\")\n", "", "the pad's buttons are kept into a fight", LENT),
    (PAD, "\tfights:RegisterEvent(\"PLAYER_REGEN_ENABLED\")\n", "", "the pad is dead after a fight", LENT),
    (PAD, "if not InCombatLockdown() and keys then ClearOverrideBindings(keys) end", "", "the pad's buttons are kept once the window is shut", LENT),
    (PAD, "(dx ~= 0 and aside > 0 and 10000 or 3 * aside) + aside", "3 * aside", "the foot's last link cannot be reached", WALK),
    (PAD, "\t\tif mark then mark:Click(\"LeftButton\") end\n", "", "the top button puts nothing back", STANDS),
    (PAD, "\t\tSlide(at, what == \"right\" and 1 or -1)\n", "\t\tSlide(at, 1)\n", "left moves a slider to the right", STANDS),
    (PAD, "\tShow(f)\n\tif not line then", "\tif not line then", "the page does not follow what the pad stands on", STANDS),
    (PAD, "\tif W.ListOpen() then W.CloseList()\n\telseif", "\tif", "back shuts the window under an open list", LIST),
    (PAD, "\tlocal over = W.ListPanel()\n\tif over then return over end\n", "", "the pad walks about under an open list", LIST),
):
    mutate(_file, _old, _new, P + _what, expect=_expect, script=S)
