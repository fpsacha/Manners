# Mutations for the combat prompt's preview: only a move drags, a trial's end
# puts its preview away, a restyle keeps a move going.

S = "runscenarios.py"
TRY = "combat-preview: a setting changed shows the cards still, and only the move drags"

mutate("Modules/Combat/Moments.lua",
       "\tlocal dragging = previewing == true and moving == true\n",
       "\tlocal dragging = previewing == true\n",
       "combat-preview: any preview lets the cards be dragged",
       expect=TRY, script=S)
mutate("Modules/Combat/Moments.lua",
       "\tif look and not wasMoving then return true end\n",
       "",
       "combat-preview: a look tried puts the cards on the screen",
       expect="pointing at a look puts the cards on the screen", script=S)
mutate("Modules/Combat/Moments.lua",
       "\t\t\t\tif moving then slot.button:SetFrameStrata(MOVE_STRATA) end\n",
       "\t\t\t\tslot.button:SetFrameStrata(MOVE_STRATA)\n",
       "combat-preview: a setting's preview stands over the options window",
       expect="a setting's preview is drawn over the options window", script=S)
mutate("Modules/Combat/Moments.lua",
       "\tif Moments.Sample then Moments.Sample.Touch() end\n",
       "",
       "combat-preview: a look tried is not on the sample",
       expect="leaves the sample in", script=S)
mutate("Modules/Combat/Sample.lua",
       "local k = math.min(1, TALLEST / h)",
       "local k = 1",
       "combat-preview: a big card runs out of the sample",
       expect="does not fit the sample", script=S)
mutate("Modules/Combat/Sample.lua",
       "\tif #on > 0 then return on end\n",
       "",
       "combat-preview: the sample shows cards that are off",
       expect="combat-preview: the sample shows the actions that are on", script=S)
mutate("Options/Window/WindowChrome.lua",
       "\t\t\tstrip.Hide()\n",
       "",
       "combat-preview: the sample stays over other pages",
       expect="the sample stays over another page", script=S)
mutate("Modules/Combat/Moments.lua",
       "\tMoments.Preview(true, wasMoving)\n",
       "\tMoments.Preview(true)\n",
       "combat-preview: a restyle ends a move",
       expect=TRY, script=S)
mutate("Modules/Combat/Moments.lua",
       "\tlocal dragging = previewing == true and moving == true\n",
       "\tlocal dragging = previewing == true and (moving == true or Moments.tried == nil)\n",
       "combat-preview: a setting changed lets the cards be dragged",
       expect=TRY, script=S)

# --- a look or a setting only shows: it goes with the options window and its page, and the
# --- grid is behind it
mutate("Modules/Combat/Moments.lua",
       "\tif previewing and not moving then EndPreview() end\n",
       "",
       "combat-preview: the preview outlives the options window",
       expect="shutting the options window left the preview up", script=S)
mutate("Options/Window/Window.lua",
       "\tif was and was ~= id and ns.PromptMove then ns.PromptMove.OptionsLeft() end\n",
       "",
       "combat-preview: the preview outlives the page",
       expect="leaving the page left the preview up", script=S)
mutate("Modules/Combat/Placement.lua",
       "\t\tMover.ShowGrid(Moments.Previewing())\n",
       "\t\tMover.ShowGrid(false)\n",
       "combat-preview: a setting changed shows no grid",
       expect="a setting changed shows no grid", script=S)
mutate("Options/Window/WindowPage.lua",
       "\tif m.page.noHead or part and part.def.noHead then\n",
       "\tif m.page.noHead then\n",
       "combat-preview: the page's title stands under the sample",
       expect="the page's title stands under the sample", script=S)
mutate("Options/Window/WidgetsTheme.lua",
       "\treturn row.dense or type(layout) == \"table\" and layout.brief == true\n",
       "\treturn row.dense\n",
       "combat-preview: the cards' looks are described under each",
       expect="the looks are described under each", script=S)
