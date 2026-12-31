# Lists with icons and the pages made of them (tests/scenarios/lists-hall.lua): every fault put
# back has to be caught by the scenario that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "lists-hall: "
WIDGETS = "Options/Window/Widgets.lua"
PAGE = "Options/Window/WindowPage.lua"
FLOW = "Options/Window/WindowFlow.lua"
CARDS = "Options/Window/WidgetsCards.lua"
PICTURES = "Options/Window/WidgetsPictures.lua"
FIGURE = "Options/Window/WidgetsFigure.lua"
LAYOUT = "Options/Window/Layout.lua"
SERVICES = "Modules/Services/Options.lua"
GOALS = "Modules/Achievements/Goals.lua"
PAGE_F = "Modules/Combat/FightPage.lua"

ALIVE = P + "Extras shows what is alive in the modules that are on"
SAME = P + "a service on Extras is the one on Services"
FOLD = P + "a fold with a switch on it"
CHOICES = P + "a buff's own choices are folded into its row"
FIRST = P + "Myself has the reminders that are on first"
ACROSS = P + "one card over the page's width"
SHOWN = P + "the card of Achievements shows goals by their icons"
PLACES = P + "the places to hold back are cards"
BEHIND = P + "the character on Fight stands with its back to you"
PICK = P + "a fight card that is on is a pick"
LINK = P + "the heading beside the small screen is a tab of the page"

for _file, _old, _new, _what, _expect in (
    # ------------------------------------------------ Extras
    (SERVICES, "shows = function() return api:ModuleActive(\"services\") == true and", "shows = function() return",
     "what you offer stays on Extras with Services off", ALIVE),
    (GOALS, "n = n + (goal.done and 1 or 0) end\n\treturn L[", "n = n + 1 end\n\treturn L[",
     "every goal of the week counts as done", ALIVE),
    (SERVICES, "aside = function() return L[\"Open Services\"], function() ns.WindowLayout.ask.show(\"services\") end end",
     "aside = function() return L[\"Open Services\"] end", "Open Services leads nowhere", ALIVE),
    (GOALS, "function() return L[\"All goals\"], function() A.Open() end end", "function() return L[\"All goals\"] end",
     "All goals leads nowhere", ALIVE),
    (WIDGETS, "\t\t\tif leads then return leads() end\n", "", "the sign of a service leads nowhere", SAME),
    (WIDGETS, "\tlocal on = value ~= false and value ~= \"off\" and not row.off\n", "\tlocal on = true\n",
     "a row that is off keeps the colour of its icon", SAME),
    (WIDGETS, "\trow.icon:SetShown(image ~= nil)\n\tif not image", "\trow.icon:SetShown(false)\n\tif not image",
     "a list with icons has none", SAME),
    # ------------------------------------------------ folds with a switch
    (FLOW, "\t\t\tPut(head, x, y, w - CARET, head.row:Layout(w - CARET))\n", "\t\t\tPut(head, x, y, w, head.row:Layout(w))\n",
     "the switch of a fold lies on its caret", FOLD),
    (FLOW, "- CARET - (sec.head and Usable(sec.head) and W.SWITCH_W + 14 or 0)", "- CARET",
     "the name of a fold runs under its switch", FOLD),
    (PAGE, "\t\tif why then sec.says, sec.saysShort = why, nil end\n", "", "a fold's switch is greyed without a word", FOLD),
    # ------------------------------------------------ rows with choices folded into them
    (WIDGETS, "\t\trow.inside, row.right = nil, (opens ~= nil or leads) and CARET or 0\n",
     "\t\trow.inside, row.right = nil, (opens or leads) and CARET or 0\n", "the switches of a list do not line up", CHOICES),
    (WIDGETS, "\t\t\trow.inside = not open and changed or nil\n", "", "nothing says a folded choice was changed", CHOICES),
    (LAYOUT, "if whom then items[mine].says = ChoiceOf(whom .. tostring(buff.key)) end", "",
     "a buff does not say who is offered it", CHOICES),
    # ------------------------------------------------ Myself
    (PAGE, "\tfor _, e in ipairs(off) do on[#on + 1] = e end\n\tsec.entries = on\n", "", "the reminders that are off stand among the others", FIRST),
    (PAGE, "\tif not m.sorted then\n", "\tif true then\n", "a reminder jumps as it is switched", FIRST),
    (PAGE, "\tm.sorted, m.roomFor = nil, nil\n", "\tm.roomFor = nil\n", "the list is never put in order again", FIRST),
    (FLOW, "\t\troom = width - far - sec.beside:GetWidth() - 16\n", "\t\tfar, room = 0, width - sec.beside:GetWidth() - 16\n",
     "the count of a heading lies on its switch", FIRST),
    # ------------------------------------------------ cards and pictures
    (CARDS, "\tif self.across then return self:LayAcross(w, h) end\n", "", "a card over the page is laid as a small one", ACROSS),
    (PICTURES, "i < #GOALS and \"lit\" or \"none\")", "\"lit\")", "every goal of the card is reached", SHOWN),
    (PICTURES, "\tfor i, icon in ipairs(GOALS) do\n", "\tkit:Candle(20, 60, 12, 36, true, true)\n\tfor i, icon in ipairs(GOALS) do\n", "a candle is back on the card", SHOWN),
    (PICTURES, "\t\tif card.on then kit:Mark(false, x + s + 66", "\t\tif false then kit:Mark(false, x + s + 66",
     "nothing on the picture says the buff is kept back", PLACES),
    # ------------------------------------------------ Fight
    (FIGURE, "local at = behind and BEHIND or Camera()", "local at = Camera()", "the character on Fight looks at you", BEHIND),
    (FIGURE, "\tif f.shade then f.shade:SetShown(not on) end\n", "", "the dark figure never gives way to the character", BEHIND),
    (PAGE_F, "\t\t\tStage.Rest(row.stage)\n", "", "the character stays when the page is left", BEHIND),
    (PAGE, "\tif path:find(\"^appearance%.moment\") and item.def.type == \"toggle\" then return false end\n", "",
     "every card that is on counts as a changed setting", PICK),
    (PAGE_F, "if box then part.mark:SetPoint(\"RIGHT\", b.box, \"LEFT\", -1, 0) else part.mark:SetPoint(\"LEFT\", b, \"LEFT\", -15, 0) end",
     "part.mark:SetPoint(\"LEFT\", b, \"LEFT\", -15, 0)", "a changed limit has its ribbon by the icon", PICK),
    (FLOW, "sec.title ~= nil and not sec.def.drawn and not UI.AsFold(sec)", "sec.title ~= nil and not UI.AsFold(sec)",
     "the heading beside the small screen is drawn twice", LINK),
):
    mutate(_file, _old, _new, P + _what, expect=_expect, script=S)
