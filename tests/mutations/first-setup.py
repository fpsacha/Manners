# Mutations for the guided first setup: tests/scenarios/first-setup.lua.
#
# Run by tests/selftest.py with mutate() in scenario scope.

S = "runscenarios.py"
F = "Options/Window/FirstSetup.lua"
P = "first-setup: "
NEW = P + "a new install opens it, and one with settings of its own never does"
KEPT = P + "a pick is kept when the window is closed on it, and /manners goes on there"
SHUT = P + "the last page shut is the setup done, and it says so nowhere else"
PLACE = P + "the button stands in its place while the place is picked, and goes with the step"
ALONE = P + "a class with no buff to give is asked what else it wants"
KEY = P + "a key Manners lets go of does again what it did"
STEPS = P + "Home has the next step that is not done, and leaves out what a class cannot do"
MAGE = P + "A mage's self buff and only services that answer requests are steps done"

mutate("Options/Window/WidgetsHome.lua", "ns.OptionsPage.HasClassBuffs() and Prof().speech.enabled", "Prof().speech.enabled",
       "statuspass: a rogue gets a tick for buff lines", expect=STEPS, script=S)
mutate("Options/Window/WidgetsHome.lua", "return ns.OffersSelf() or", "return ns.OwnBuffsLive() or",
       "statuspass: Home misses the mage's own group buff", expect=MAGE, script=S)
mutate("Options/Window/WidgetsHome.lua", "and ns.Courtesy.PickedServices() > 0", "and true",
       "statuspass: listening without a service ticks Home", expect=MAGE, script=S)
mutate("Options/Window/WidgetsHome.lua", "ns.db.profile.sources.asked == true and ns.Courtesy", "ns.Courtesy",
       "statuspass: a waiting service gets a tick", expect=MAGE, script=S)

mutate(F, "\t\t\tif name ~= current and next(saved) ~= nil then return false end\n", "",
       "first-setup: it opens over a profile somebody made", expect=NEW, script=S)

mutate(F, 'or store.setupSeen == true then return false end', 'then return false end',
       "first-setup: it opens at every login", expect=NEW, script=S)

mutate(F, "\tQuick().Apply(list, key)\n\tif type(Store().setupChose)", "\tif type(Store().setupChose)",
       "first-setup: a pick waits for Next to be kept", expect=KEPT, script=S)

mutate(F, '\t\tif steps[at].key == "ready" then return Finish(false) end\n', "",
       "first-setup: shutting the last page leaves it unfinished", expect=SHUT, script=S)

mutate(F, '\tif step.key ~= "place" then FS.EndPreview() end\n', "",
       "first-setup: the sample stays after the place step", expect=PLACE, script=S)

mutate("Prompt/Refresh.lua", " or ns.FirstSetup and ns.FirstSetup.Placing()\n", "\n",
       "first-setup: the sample times out while it is placed", expect=PLACE, script=S)

# Retired: "first-setup: a card comes up under the pointer": none of the cards' own rules asks another's switch any more.

mutate(F, "\t\tif not AnyOn() then ns.WindowBind.Commit(", "\t\tif false then ns.WindowBind.Commit(",
       "first-setup: the button that turns the thanks on does not", expect=ALONE, script=S)

mutate("Options/Start.lua", "if old ~= key and tookFrom[old] then SetBinding(old, tookFrom[old]) elseif", "if",
       "first-setup: a key let go of does nothing any more", expect=KEY, script=S)

mutate("Options/Window/WidgetsHome.lua", " or ns.db.profile.prompt.thankWhisper == true", "",
       "first-setup: a whispered thanks does not count", expect=STEPS, script=S)

# Retired: "first-setup: a class with no prompt is told to put it on a key": every page is there for every character now (every-page.py).
mutate("Options/Window/FirstSetup.lua",
       "\t\t\t\tW.SwitchLook(card.switch, card.picked)\n",
       "\t\t\t\tW.SwitchLook(card.switch, true)\n",
       "first-setup: the setup's switch says On whatever its card is",
       expect=ALONE, script=S)
mutate("Options/Window/WidgetsHome.lua", "\t\tif (not step.shown or step.shown() == true) and not step.done() then return step end\n", "\t\tif not step.done() then return step end\n",
       "first-setup: the next step is one this class cannot take", expect=STEPS, script=S)
mutate("Options/Window/WidgetsHome.lua", "\t\t\tns.db.global.nextSteps = false\n", "\t\t\tns.db.global.nextSteps = nil\n",
       "first-setup: a next step put away comes back", expect=STEPS, script=S)
