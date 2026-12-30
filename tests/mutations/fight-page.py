# The Fight page (Modules/Combat/FightPage.lua, TryIt.lua and Options.lua;
# tests/scenarios/fight-page.lua): every fault put back has to be caught by the scenario
# that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "fight-page: "
DRAWN = "Modules/Combat/FightPage.lua"
OPTIONS = "Modules/Combat/Options.lua"
ROW = "Modules/Combat/Groups.lua"
TRY = "Modules/Combat/TryIt.lua"
PAGE = "Options/Window/WindowPage.lua"

WHOLE = P + "the cards take the whole width under a head of their own"
mutate("Options/Window/WindowRail.lua",
       "\tif UI.WholePart(UI.page) then return false end\n",
       "",
       P + "the short list stands beside the cards",
       expect=WHOLE, script=S)
mutate(PAGE,
       "\treturn sub == nil or sub.key == page.whole\n",
       "\treturn true\n",
       P + "the other parts have no list to lead back",
       expect=WHOLE, script=S)
SWITCH = P + "the switch at the top turns it all off"
mutate(PAGE,
       "if not (page and page.whole) or UI.ModuleOff(id) then return false end",
       "if not (page and page.whole) then return false end",
       P + "turned off, the page has no list with the module's switch",
       expect=SWITCH, script=S)
mutate(DRAWN,
       "\t\t\tif not W.Off(self.part) then W.Apply(self.part, not (Bind().Value(self.part.item) == true)) end\n",
       "",
       P + "a switch of the page does nothing",
       expect=SWITCH, script=S)

TILE = P + "a tile is its action's switch, its box the health it waits for"
mutate(DRAWN,
       "\tW.Apply(tile, not (Bind().Value(tile.item) == true))\n",
       "",
       P + "a click on a tile does nothing",
       expect=TILE, script=S)
mutate(OPTIONS,
       "\t\t\t\tm[field][row.key] = tonumber(value)\n",
       "\t\t\t\tm.health = tonumber(value)\n",
       P + "one action's limit is every action's",
       expect=TILE, script=S)
mutate(DRAWN,
       "\treturn out, later\n",
       "\ttable.sort(out, function(a, b) return Bind().Value(a.item) and not Bind().Value(b.item) end)\n\treturn out, later\n",
       P + "a tile moves as it is switched",
       expect=TILE, script=S)
mutate(DRAWN,
       "\tscreen:SetScript(\"OnClick\", CloseOver)\n",
       "",
       P + "the panel of a limit cannot be closed beside it",
       expect=TILE, script=S)

DRAG = P + "the row's cards are dragged into another order"
mutate(DRAWN,
       "\tGroups.Reorder(row.keys)\n",
       "",
       P + "a card dropped goes back",
       expect=DRAG, script=S)
mutate(ROW,
       "\t\t\t\tif mine[key] then\n",
       "\t\t\t\tif true then\n",
       P + "a drag forgets the cards this character does not know",
       expect=DRAG, script=S)
mutate(DRAWN,
       "\tif #row.keys < 2 or W.Off(row.pick) then return end\n\tGameTooltip:Hide()\n",
       "\tGameTooltip:Hide()\n",
       P + "a card is picked up in a fight",
       expect=DRAG, script=S)
ARROWS = P + "without a drag, a card clicked is moved by the two arrows"
mutate(OPTIONS,
       "\t\t\t\tchosen = keys[at]\n",
       "",
       P + "the second step moves another card",
       expect=ARROWS, script=S)
mutate(DRAWN,
       "\tif row.picked then W.Commit(row.pick, b.key) end\n",
       "",
       P + "the arrows move the first card, whichever was clicked",
       expect=ARROWS, script=S)

SCREEN = P + "the small screen, the size, and Move and Try it do what they say"
mutate(DRAWN,
       "\t\t\t\tif not W.Off(row.place) then W.Apply(row.place, self.key) end\n",
       "",
       P + "a place on the small screen cannot be clicked",
       expect=SCREEN, script=S)
mutate(DRAWN,
       "\trow.own:SetShown(at ~= nil)\n",
       "\trow.own:Hide()\n",
       P + "a row that was moved is not on the small screen",
       expect=SCREEN, script=S)

SHOW = P + "Try it shows the cards calm, one, three and pressed"
mutate(TRY,
       "\tif back then ns.CloseOptions() end\n",
       "",
       P + "the window stays over the cards tried",
       expect=SHOW, script=S)
mutate(TRY,
       "\tif not step or not Moments.Previewing() then return Try.Stop() end\n",
       "\tif not step then return end\n",
       P + "Try it never ends",
       expect=SHOW, script=S)
mutate(TRY,
       "table.insert(_G.UISpecialFrames, \"MannersTryCards\")",
       "local _ = nil",
       P + "Escape does not end Try it",
       expect=SHOW, script=S)
mutate(TRY,
       "\tframe:SetScript(\"OnEvent\", function()\n\t\tback = false\n",
       "\tframe:SetScript(\"OnEvent\", function()\n",
       P + "the window opens over the start of a fight",
       expect=SHOW, script=S)

mutate(DRAWN,
       "\t\t\t\tns.Guard(\"options card frame\", W.Apply, part, self.key)\n",
       "",
       P + "a frame clicked is not worn",
       expect=P + "the frames are chosen by their pictures", script=S)
mutate(DRAWN,
       "\t\tfor _, entry in ipairs(later) do Show(entry, true) end\n",
       "",
       P + "nothing says what is still to be learned",
       expect=P + "what is still to be learned stands after the others", script=S)
FITS = P + "sixteen tiles stand on the page without scrolling"
mutate(DRAWN,
       "math.ceil(n / cols) > LINES and TILE_LOW or TILE_H",
       "TILE_H",
       P + "sixteen tiles run off the page",
       expect=FITS, script=S)
mutate(OPTIONS,
       "key = \"combat.line\", foot = true,",
       "key = \"combat.line\",",
       P + "the last line hangs in the middle of the page",
       expect=FITS, script=S)
mutate("Options/Window/WindowSearch.lua",
       "row.Flash(row, ref.path) end",
       "row.Flash(row) end",
       P + "a search lights the whole page up",
       expect=P + "the search lands on the tile it found", script=S)
mutate(DRAWN,
       "\t\t\tif settings then settings.news = nil end\n",
       "",
       P + "the news of the row is said every time",
       expect=P + "the news of the one row is said on the first visit alone", script=S)
RESET = P + "seven cards are not a changed size, and the reset puts back the order with the switches"
mutate(PAGE,
       "function()\n\t\tfor _, g in ipairs(Profile().moments.groups or {}) do\n",
       "function()\n\t\tif true then return true end\n\t\tfor _, g in ipairs(Profile().moments.groups or {}) do\n",
       P + "What I changed lists a size nobody chose",
       expect=RESET, script=S)
mutate("Options/Advanced.lua",
       "\t\tdefault, into, name = default[inner], into[inner], own\n",
       "",
       P + "the reset leaves everything about the row",
       expect=RESET, script=S)
