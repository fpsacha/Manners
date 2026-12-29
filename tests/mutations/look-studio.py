# The prompt look studio (Options/Window/WidgetsStage.lua, Layout.lua's
# appearance page, WidgetsChoice.lua's Font list): eight tabs, the stage over
# them, the look worn and tried on, the four moments, the alert tried on the
# sample, the map, the colours. Each fault put back is caught by the scenario
# in tests/scenarios/look-studio.lua that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "look-studio: "
STAGE = "Options/Window/WidgetsStage.lua"
LAYOUT = "Options/Window/Layout.lua"
CHROME = "Options/Window/WindowChrome.lua"
CHOICE = "Options/Window/WidgetsChoice.lua"

# --- the tabs
mutate(LAYOUT, "{ \"appearance.hover\", title = L[\"Tooltip\"] },",
       "{ \"appearance.hover\", title = L[\"Hover\"] },",
       "look-studio: the last tab is not called Tooltip",
       expect=P + "eight tabs, each with its own controls, in the mock-up's order", script=S)

mutate(LAYOUT,
       "\t\t\t\t{ \"appearance.colour\", \"appearance.panel\", title = L[\"Colour\"] },\n"
       "\t\t\t\t{ \"appearance.text\", \"appearance.wording\", title = L[\"Text on the prompt\"] },\n",
       "\t\t\t\t{ \"appearance.colour\", title = L[\"Colour\"] },\n"
       "\t\t\t\t{ \"appearance.text\", \"appearance.wording\", \"appearance.panel\", title = L[\"Text on the prompt\"] },\n",
       "look-studio: the panel colour is on the Text tab",
       expect=P + "eight tabs, each with its own controls, in the mock-up's order", script=S)

# --- the stage over the tabs
mutate(CHROME, "\telseif stage then\n\t\tstage.Hide()\n",
       "\telseif stage then\n\t\t-- kept\n",
       "look-studio: the stage stays over the other pages",
       expect=P + "the stage is pinned over the page and its parts are in the short list, on Prompt look alone", script=S)

mutate(CHROME, "\t\tlocal x, y = BAR_LEFT, BAR_PAD + pre\n",
       "\t\tlocal x, y = BAR_LEFT, BAR_PAD\n",
       "look-studio: the tabs start under the top of the stage",
       expect=P + "the stage is pinned over the page and its parts are in the short list, on Prompt look alone", script=S)

# --- the sample
mutate(STAGE, "\tlocal showSub = p.showSub ~= false\n",
       "\tlocal showSub = true\n",
       "look-studio: the sample ignores Show a second line",
       expect=P + "the sample wears the look and says what the prompt says", script=S)

mutate(STAGE, "\t\tif p.showIcon == false then\n\t\t\t-- A painting",
       "\t\tif false then\n\t\t\t-- A painting",
       "look-studio: the sample ignores Show spell icon",
       expect=P + "the sample wears the look and says what the prompt says", script=S)

mutate(STAGE, "\ts.pic:SetAlpha(Clamp(tonumber(p.alpha) or 1, 0.1, 1))\n",
       "\ts.pic:SetAlpha(1)\n",
       "look-studio: the sample ignores Opacity",
       expect=P + "the sample wears the look and says what the prompt says", script=S)

mutate(STAGE, "\tlocal wanted = ZOOM * scale\n",
       "\tlocal wanted = ZOOM\n",
       "look-studio: the sample ignores Scale",
       expect=P + "the sample wears the look and says what the prompt says", script=S)

mutate(STAGE, "\tlocal stripe = kind == nil and (mode == \"stripe\" or mode == \"both\")\n",
       "\tlocal stripe = kind == nil and (mode == \"icon\" or mode == \"both\")\n",
       "look-studio: the stripe is drawn for a ring",
       expect=P + "the sample wears the look and says what the prompt says", script=S)

# --- the name's line, choosing and trying on
# Was "the left arrow steps forward": the arrows are gone, and Wearing and the
# name share one line.
mutate(STAGE, "\ts.name:SetPoint(\"BOTTOMLEFT\", s.eyebrow, \"BOTTOMRIGHT\", 6, 0)\n",
       "\ts.name:SetPoint(\"TOPLEFT\", s.eyebrow, \"BOTTOMLEFT\", 0, -2)\n",
       "look-studio: the name goes back under Wearing",
       expect=P + "the sample wears the look and says what the prompt says", script=S)

mutate(STAGE, "local SAMPLE_W, SAMPLE_MIN = 300, 120\n",
       "local SAMPLE_W, SAMPLE_MIN = 260, 120\n",
       "look-studio: a card's picture is drawn at the old width",
       expect=P + "the sample wears the look and says what the prompt says", script=S)

mutate("Options/Window/WidgetsTheme.lua", "\tW.Apply(row, card.key)\nend\n", "end\n",
       "look-studio: a click in the gallery wears nothing",
       expect=P + "no arrows on the stage; a gallery click commits", script=S)

mutate(CHROME, "\t\t\t\tsplit:Show()\n", "",
       "look-studio: no hairline after the first tab",
       expect=P + "the stage is pinned over the page and its parts are in the short list, on Prompt look alone", script=S)

mutate(STAGE, "\treturn t ~= nil and t.p == p and t.key == (p and p.style) and not t.own\n",
       "\treturn false\n",
       "look-studio: a look tried on is called Wearing",
       expect=P + "a look tried on is named as Trying on, and goes back", script=S)

mutate("Options/Window/WidgetsTheme.lua",
       "\tif ns.Prompt and not InCombatLockdown() then ns.Prompt:ApplyStyle() end\n\t-- The sample over the tabs wears what the prompt now wears.\n\tif ns.WindowStage then ns.WindowStage.Touch() end\n",
       "\tif ns.Prompt and not InCombatLockdown() then ns.Prompt:ApplyStyle() end\n",
       "look-studio: the sample does not follow a look tried on",
       expect=P + "a look tried on is named as Trying on, and goes back", script=S)

# --- the four moments
mutate(STAGE, "\tstate.situation = b.id\n",
       "\tstate.situation = \"owed\"\n",
       "look-studio: every moment shows Buffed me",
       expect=P + "the four moments change the sample's words and its waiting list", script=S)

mutate(STAGE, "\tlocal n = Clamp(math.floor(tonumber(p.queueRows) or 3), 1, 5)\n",
       "\tlocal n = 3\n",
       "look-studio: the waiting list ignores How many names",
       expect=P + "the four moments change the sample's words and its waiting list", script=S)

mutate(STAGE, "\tlocal shown = state.situation == \"queue\" and p.showQueue == true\n",
       "\tlocal shown = state.situation == \"queue\"\n",
       "look-studio: the waiting list is drawn with List the next few below off",
       expect=P + "the four moments change the sample's words and its waiting list", script=S)

# --- the two buttons
mutate(STAGE, "\ts.show = Chip(s, function() Press(\"general.previewStart\") end)\n",
       "\ts.show = Chip(s, function() end)\n",
       "look-studio: Show a sample does nothing",
       expect=P + "Show a sample and Move are the window's own buttons, by Home's own names", script=S)

mutate(STAGE, "\ts.move:SetEnabled(moveItem ~= nil and not UI().Disabled(moveItem))\n",
       "\ts.move:SetEnabled(moveItem ~= nil)\n",
       "look-studio: Move is live in a fight",
       expect=P + "Show a sample and Move are the window's own buttons, by Home's own names", script=S)

# --- never the secure prompt, never the keyboard
mutate(STAGE, "\tlocal pic = CreateFrame(\"Frame\", nil, parent)\n",
       "\tlocal pic = CreateFrame(\"Button\", nil, parent, \"SecureActionButtonTemplate\")\n",
       "look-studio: the sample is a secure button",
       expect=P + "the sample is never the secure prompt and holds no keyboard", script=S)

mutate(STAGE, "\ts.pic:EnableMouse(true)\n",
       "\ts.pic:EnableMouse(true)\n\ts.pic:EnableKeyboard(true)\n",
       "look-studio: the sample holds the keyboard",
       expect=P + "the sample is never the secure prompt and holds no keyboard", script=S)

# --- the alert
mutate(STAGE, "\tif not (snd and snd.enabled) then\n",
       "\tif not snd then\n",
       "look-studio: the alert plays with Play a sound off",
       expect=P + "Try it on the preview flashes the sample and plays the sound the settings give", script=S)

mutate(STAGE, "\telseif snd.owedOnly and state.situation ~= \"owed\" and state.situation ~= \"queue\" then\n",
       "\telseif false then\n",
       "look-studio: the alert plays for a group member with Only for people who buff me",
       expect=P + "Try it on the preview flashes the sample and plays the sound the settings give", script=S)

mutate(STAGE, "\tif t >= total then\n",
       "\tif false then\n",
       "look-studio: the flash never ends",
       expect=P + "Try it on the preview flashes the sample and plays the sound the settings give", script=S)

# --- the map
mutate(STAGE, "\tif item and not UI().Disabled(item) then Bind().Commit(item, b.key) end\n",
       "\tif item and not UI().Disabled(item) then Bind().Commit(item, \"bars\") end\n",
       "look-studio: every spot on the map picks the bars",
       expect=P + "the map of the screen puts the prompt where it sits and a click picks a place", script=S)

mutate(STAGE, "\t\tlocal l, t, bw, bh = Box(p.point or \"BOTTOM\", p.relPoint or \"BOTTOM\", p.x, p.y, pw, ph, scale)\n",
       "\t\tlocal l, t, bw, bh = Box(\"CENTER\", \"CENTER\", 0, 0, pw, ph, scale)\n",
       "look-studio: the prompt is always in the middle of the map",
       expect=P + "the map of the screen puts the prompt where it sits and a click picks a place", script=S)

# --- the colours
mutate(STAGE, "\t\t\tlocal rr, gg, bb = ns.Prompt:AccentColor(def[1])\n",
       "\t\t\tlocal rr, gg, bb = 1, 1, 1\n",
       "look-studio: every colour is white",
       expect=P + "the colours list the five reasons as the palette has them", script=S)

# --- the fonts
mutate(CHOICE, "\t\t\tif IsFontPick(row) then\n",
       "\t\t\tif false then\n",
       "look-studio: the Font list is in the window's own face",
       expect=P + "the Font list shows each font in its own face", script=S)
