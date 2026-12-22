# Mutations for the icons beside the options window's section titles:
# tests/scenarios/section-icons.lua, and validate.py's list of known icon names.
#
# Run by tests/selftest.py with mutate() in scope. Each undoes one part and
# names the scenario that objects.

S = "runscenarios.py"
N = "section-icons: "
PAGE = "Options/Window/WindowPage.lua"
DRAWN = N + "an icon sits beside an open title and on a fold's head"
NONE = N + "a section with no icon, or whose function gives none"
CUT = N + "a game icon loses its border by path or by file id"
DIM = N + "the icon dims while every control of its section is greyed out"

# ------------------------------------------------------------------ drawing
mutate(PAGE,
       "\tb.icon:SetShown(sec.iconTex ~= nil)\n",
       "\tb.icon:SetShown(false)\n",
       "section-icons: a fold's head shows no icon", expect=DRAWN, script=S)

mutate(PAGE,
       '\tb.label:SetPoint("LEFT", b, "LEFT", FOLD_IN + shift, 0)\n',
       '\tb.label:SetPoint("LEFT", b, "LEFT", FOLD_IN, 0)\n',
       "section-icons: a fold's title is drawn over its icon", expect=DRAWN, script=S)

mutate(PAGE,
       'child, "TOPLEFT", ox + PAD_LEFT + shift, -(oy + sec.y))',
       'child, "TOPLEFT", ox + PAD_LEFT, -(oy + sec.y))',
       "section-icons: an open title is drawn over its icon", expect=DRAWN, script=S)

mutate(PAGE,
       "\tsec.title:SetWidth(COLUMN_W - ((sec.icon and sec.iconTex) and TITLE_ICON_SHIFT or 0))\n",
       "\tsec.title:SetWidth(COLUMN_W)\n",
       "section-icons: a title moved over runs past its column", expect=DRAWN, script=S)

mutate(PAGE,
       "\tlocal shift = sec.iconTex and TITLE_ICON_SHIFT or 0\n",
       "\tlocal shift = TITLE_ICON_SHIFT\n",
       "section-icons: a fold without an icon keeps a gap for one", expect=NONE, script=S)

mutate(PAGE,
       "\t\tlocal ok, got = pcall(icon)\n\t\ticon = ok and ns.plain(got) or nil\n",
       "\t\ticon = ns.plain(icon())\n",
       "section-icons: an icon's function that throws takes the page with it", expect=NONE, script=S)

mutate(PAGE,
       "\tsec.iconDim = sec.iconTex ~= nil and SectionOff(sec)\n",
       "\tsec.iconDim = false\n",
       "section-icons: the icon stays bright over greyed rows", expect=DIM, script=S)

mutate(PAGE,
       "\t\t\tif not UI.Disabled(e.item) then return false end\n\t\t\tany = true\n",
       "\t\t\tif UI.Disabled(e.item) then return true end\n\t\t\tany = false\n",
       "section-icons: one greyed row dims the section's icon", expect=DIM, script=S)

mutate(PAGE,
       "\t\tif sec.icon then sec.icon:Hide() end\n",
       "",
       "section-icons: the icon stays after its section is put away",
       expect=N + "an icon goes with its section, and with its page", script=S)

mutate(PAGE,
       '\tif type(icon) == "string" and icon:find("^Interface\\\\AddOns\\\\") then\n',
       "\tif false then\n",
       "section-icons: the addon's own art is cropped like a game icon", expect=CUT, script=S)

mutate(PAGE,
       '\tif type(icon) == "string" and icon:find("^Interface\\\\AddOns\\\\") then\n',
       '\tif not (type(icon) == "string" and icon:find("^Interface\\\\Icons\\\\")) then\n',
       "section-icons: a live spell's icon keeps its border", expect=CUT, script=S)

# ------------------------------------------------------------------ the layout
mutate("Options/Window/Layout.lua",
       "\t\t\t\tsection.icon = live[key] or SECTION_ICONS[key]\n",
       "\t\t\t\tsection.icon = live[key]\n",
       "section-icons: the sections are given none",
       expect=N + "every section that is to wear an icon has one", script=S)

mutate("Options/Window/Layout.lua",
       '\t["when.timing"] = "Interface\\\\Icons\\\\INV_Misc_PocketWatch_01",\n',
       '\t["when.timing"] = "Interface\\\\Icons\\\\INV_Misc_Coin_01",\n',
       "section-icons: timing wears the favours' coin",
       expect=N + "every section that is to wear an icon has one", script=S)

mutate("Modules/Combat/Options.lua",
       '\t\t\t\ticon = moved["combat.buttons"].icon, items',
       "\t\t\t\titems",
       "section-icons: the fight buttons lose their icon with the module on",
       expect=N + "every section that is to wear an icon has one", script=S)

mutate("Modules/Pets/Options.lua",
       '\t["pet.care"] = "Interface\\\\Icons\\\\Ability_Hunter_MendPet",\n',
       "",
       "section-icons: Looking after my pet has none",
       expect=N + "a hunter's pet page wears its icons", script=S)

# ------------------------------------------------------------------ live icons
mutate("Options/Window/Layout.lua",
       "\tlocal buff = ns.PinnedBuff and ns.PinnedBuff()\n",
       "\tlocal buff\n",
       "section-icons: What to cast does not follow the pinned buff",
       expect=N + "What to cast wears the buff it casts", script=S)

mutate("Modules/Services/Options.lua",
       "\t\treturn icon or SECTION_ICONS[key]\n",
       "\t\treturn icon\n",
       "section-icons: a service without a texture has no icon",
       expect=N + "a service wears its own spell's icon", script=S)

mutate("Modules/Services/Options.lua",
       "\t\tif ns.caps.class then ns.caps.serviceIcons = found end\n",
       "",
       "section-icons: the spellbook is read at every repaint",
       expect=N + "a service's spell is looked up once for each probe", script=S)

mutate("Modules/Services/Options.lua",
       "\t\t\tor ns.safecall(_G.GetSpellTexture, spell))\n",
       "\t\t\tor nil)\n",
       "section-icons: a service asks C_Spell alone for its icon",
       expect=N + "a service's icon comes from the older call", script=S)

mutate("Modules/Services/Options.lua",
       'local SERVICE_OF = { ["services.portals"] = "portal", ',
       "local SERVICE_OF = { ",
       "section-icons: the portals' spell is looked for under the section's name",
       expect=N + "a service wears its own spell's icon", script=S)

mutate("Modules/Combat/Options.lua",
       "(GROUPS[ActionGroup(row)] or GROUPS.other).key == key and ns.Moments.Has(row.key) then",
       "(GROUPS[ActionGroup(row)] or GROUPS.other).key == key then",
       "section-icons: a kind of action wears one this character has not learned",
       expect=N + "a kind of fight action wears the first one learned", script=S)

# ------------------------------------------------------------------ the names
mutate("Options/Window/Layout.lua",
       '\t["people.never"] = "Interface\\\\Icons\\\\Spell_Holy_DispelMagic",\n',
       '\t["people.never"] = "Interface\\\\Icons\\\\INV_Misc_Book_07",\n',
       "section-icons: a section names an icon nobody looked up",
       expect="SECTION ICON NOT KNOWN  INV_Misc_Book_07", script="validate.py")

mutate("Options/Window/Layout.lua",
       '\t["people.never"] = "Interface\\\\Icons\\\\Spell_Holy_DispelMagic",\n',
       '\t["people.never"] = "Interface\\\\Icons\\\\Trade_Archaeology",\n',
       "section-icons: an icon whose name begins another way is not read",
       expect="SECTION ICON NOT KNOWN  Trade_Archaeology", script="validate.py")

# A path written with single backslashes: Lua drops them, and the client looks
# for a file of that whole name.
mutate("Options/Window/Widgets.lua",
       '"Interface\\\\ChatFrame\\\\ChatFrameExpandArrow"',
       '"Interface\\ChatFrame\\ChatFrameExpandArrow"',
       "section-icons: a texture's path loses its backslashes",
       expect="BACKSLASH DROPPED  Options/Window/Widgets.lua", script="validate.py")
