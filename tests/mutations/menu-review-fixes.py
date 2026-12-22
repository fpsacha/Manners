# Mutations for the menu review's bugs that need no layout move:
# tests/scenarios/menu-review-fixes.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one bug back and
# names the scenario that objects.

S = "runscenarios.py"
N = "menu-review-fixes: "

# Bug 2: a control with a getter of its own is never compared with its default.
mutate("Options/Window/WindowPage.lua",
       "\t\t\tif DIFFERS[path] then return nil end\n\t\t\treturn OwnGetter(path, item)\n",
       "\t\t\tif DIFFERS[path] then return nil end\n\t\t\treturn nil\n",
       "menu-review-fixes: a control with its own getter is never marked",
       expect=N + "a changed control with its own getter is marked, dotted and listed", script=S)

# The profile left as the copy of the defaults after the comparison.
mutate("Options/Window/WindowPage.lua",
       "\t\tlocal ok, a, b, c, d = pcall(Value, item)\n\t\tdb.profile = real\n",
       "\t\tlocal ok, a, b, c, d = pcall(Value, item)\n",
       "menu-review-fixes: the defaults stay in the profile's place",
       expect=N + "the mark puts a switch with its own getter back", script=S)

# A switch whose default is false read as having none.
mutate("Options/Window/WindowPage.lua",
       "\t\tlocal want\n\t\tif ok and ownGet.read then want = Packed(item.def, a, b, c, d) end\n",
       "\t\tlocal want = ok and ownGet.read and Packed(item.def, a, b, c, d) or nil\n",
       "menu-review-fixes: a switch off by default has no default",
       expect=N + "a changed control with its own getter is marked, dotted and listed", script=S)

# Bug 3: Only me and Tanks and me offered with My Buffs off.
mutate("Options/Who.lua",
       "\tif OwnModuleOn() or B().meOnly[buff.key] then values.me = L[\"Only me\"] end\n",
       "\tvalues.me = L[\"Only me\"]\n",
       "menu-review-fixes: Only me offered with My Buffs off",
       expect=N + "no Only me or Tanks and me with My Buffs off", script=S)

mutate("Options/Who.lua",
       "\tlocal own, b = OwnModuleOn(), B()\n",
       "\tlocal own, b = true, B()\n",
       "menu-review-fixes: Tanks and me offered with My Buffs off",
       expect=N + "no Only me or Tanks and me with My Buffs off", script=S)

# A saved Only me no longer listed, so the box cannot read it.
mutate("Options/Who.lua",
       "\tif OwnModuleOn() or B().meOnly[buff.key] then values.me = L[\"Only me\"] end\n",
       "\tif OwnModuleOn() then values.me = L[\"Only me\"] end\n",
       "menu-review-fixes: a saved Only me drops out of the box",
       expect=N + "no Only me or Tanks and me with My Buffs off", script=S)

# Bug 4: the tooltips.
mutate("Options/Who.lua",
       "\tif not OwnModuleOn() then\n\t\tif not B().meOnly[key] then return \"\" end\n",
       "\tif false then\n\t\tif not B().meOnly[key] then return \"\" end\n",
       "menu-review-fixes: Only me explained with My Buffs off",
       expect=N + "no Only me or Tanks and me with My Buffs off", script=S)

mutate("Options/Who.lua",
       "\t\t\t\t\tif not OwnModuleOn() then return text end\n",
       "",
       "menu-review-fixes: the towns tooltip points at a switch My Buffs takes away",
       expect=N + "tooltips name the controls where they are now", script=S)

mutate("Options/Say.lua",
       ":format(Page.RefTo(L[\"Only class buffs count as favours\"], \"advanced.owedClassBuffsOnly\"))",
       ":format(Page.Ref(L[\"Only class buffs count as favours\"], \"Advanced\"))",
       "menu-review-fixes: Look puzzled names the Advanced tab",
       expect=N + "tooltips name the controls where they are now", script=S)

mutate("Options/Start.lua",
       ":format(RefTo(L[\"Show what Manners is doing in my chat window\"], \"general.verbose\"))",
       ":format(\"\")",
       "menu-review-fixes: the chat switch's tooltip does not name the one it is stronger than",
       expect=N + "tooltips name the controls where they are now", script=S)

mutate("Options/Start.lua",
       "\t\t\t\t\t.. \"\\n\\n\" .. L[\"What your character says or whispers to other players still goes out.\"],\n",
       "\t\t\t\t\t,\n",
       "menu-review-fixes: the chat switch's tooltip does not say that the whisper still goes out",
       expect=N + "tooltips name the controls where they are now", script=S)

# Bug 6: Quick setup writes sources.self with My Buffs off.
mutate("Options/Start.lua",
       "\t\t\t\tif not (ownOff and path == \"sources.self\") then Quick.Set(path, value) end\n",
       "\t\t\t\tQuick.Set(path, value)\n",
       "menu-review-fixes: Quick setup writes Myself with My Buffs off",
       expect=N + "Quick setup leaves sources.self alone with My Buffs off", script=S)

# Bug 8: a page registered late leaves the page map as it was.
mutate("Modules.lua",
       "\t-- must find them on it, not keep the map made without them.\n"
       "\tif ns.OptionsPage and ns.OptionsPage.ForgetPageMap then ns.OptionsPage.ForgetPageMap() end\n",
       "\t-- must find them on it, not keep the map made without them.\n",
       "menu-review-fixes: a registered page keeps the old page map",
       expect=N + "a module page registered late is found by the page map", script=S)

# Review of slice 1, point 1: text boxes and first-run pickers marked.
mutate("Options/Window/WindowPage.lua",
       "\tKINDS = { toggle = true, select = true, range = true, color = true },\n",
       "\tKINDS = { toggle = true, select = true, range = true, color = true, input = true },\n",
       "menu-review-fixes: the share box and the bug report compared with their defaults",
       expect=N + "the share box, the bug report and the pickers carry no mark", script=S)

mutate("Options/Window/WindowPage.lua",
       "\tSKIP = { [\"general.firstWho\"] = true, [\"general.firstVoice\"] = true },\n",
       "\tSKIP = {},\n",
       "menu-review-fixes: the first-run pickers compared with their defaults",
       expect=N + "the share box, the bug report and the pickers carry no mark", script=S)

# A getter that never reads the profile keeps the value it had when asked.
mutate("Options/Window/WindowPage.lua",
       "\t\tif ok and ownGet.read then want = Packed(item.def, a, b, c, d) end\n",
       "\t\tif ok then want = Packed(item.def, a, b, c, d) end\n",
       "menu-review-fixes: a choice outside the profile given a default",
       expect=N + "the share box, the bug report and the pickers carry no mark", script=S)

# Point 2: the defaults asked again at every repaint, or never forgotten.
mutate("Options/Window/WindowPage.lua",
       "\tlocal known = ownGet.defaults[path]\n",
       "\tlocal known = nil\n",
       "menu-review-fixes: every repaint asks the getters of the defaults",
       expect=N + "a repaint asks no getter of the defaults again", script=S)

mutate("Options/Window/WindowPage.lua",
       "api:RegisterCallback(\"ProfileChanged\", function() UI.ForgetDefaults() end)",
       "api:RegisterCallback(\"ProfileChanged\", function() end)",
       "menu-review-fixes: a profile change keeps the defaults asked before",
       expect=N + "a repaint asks no getter of the defaults again", script=S)

mutate("Options/Shared.lua",
       "\tif UI and UI.ForgetDefaults then UI.ForgetDefaults() end\n",
       "",
       "menu-review-fixes: a page map rebuilt keeps the defaults asked before",
       expect=N + "a repaint asks no getter of the defaults again", script=S)

# Point 3: a saved Only me or Tanks and me, My Buffs off, left unexplained.
mutate("Options/Who.lua",
       "\t\treturn \"\\n\" .. L[\"Only me: offered to nobody until %s is on.\"]:format(ModuleRef())\n",
       "\t\treturn \"\"\n",
       "menu-review-fixes: a saved Only me unexplained with My Buffs off",
       expect=N + "no Only me or Tanks and me with My Buffs off", script=S)

mutate("Options/Who.lua",
       "\treturn \"\\n\" .. L[\"Tanks and me: offered to the tanks alone until %s is on.\"]:format(ModuleRef())\n",
       "\treturn \"\"\n",
       "menu-review-fixes: a saved Tanks and me unexplained with My Buffs off",
       expect=N + "no Only me or Tanks and me with My Buffs off", script=S)

# Point 4: the no-buffs note names the own-buff switch without its page.
mutate("Options/Start.lua",
       ":format(RefTo(L[\"Remind me when my own buff is missing\"], \"who.self\"))\n\t\t\t\t\t\tend\n",
       ":format(\"|cffffd100\" .. L[\"Remind me when my own buff is missing\"] .. \"|r\")\n\t\t\t\t\t\tend\n",
       "menu-review-fixes: the no-buffs note names the switch without its page",
       expect="window-fixes38: a retail death knight reaches the flask switch", script=S)
