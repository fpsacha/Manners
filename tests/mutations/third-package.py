# What the package is made of, third pass (December 2026): the tocs, the archive a
# release opens before it is uploaded, the pinned libraries, the textures' grain and
# an install that lacks a folder. Every fault put back has to be caught by the
# scenario in tests/scenarios/third-package.lua, or the check of
# tests/release-gates.py, written for it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
G = "release-gates.py"

# ------------------------------------------------ the tocs
TONGUES = "third-package: every toc gives each translation to the clients its file answers for"
mutate("Manners.toc",
       "Locales\\esES.lua [AllowLoadTextLocale esES, esMX]\n",
       "Locales\\esES.lua [AllowLoadTextLocale esES]\n",
       "third-package: Latin America reads English",
       expect=TONGUES, script=S)
mutate("Manners.toc",
       "Locales\\koKR.lua [AllowLoadTextLocale koKR]\n",
       "Locales\\koKR.lua\n",
       "third-package: everybody compiles the Korean",
       expect=TONGUES, script=S)
mutate("Modules/Pets/Manners_Pets.toc",
       "## IconTexture: Interface\\AddOns\\Manners\\Textures\\Manners64\n",
       "",
       "third-package: Manners: Pets has a question mark in the AddOns list",
       expect="third-package: the five modules wear the logo in the AddOns list", script=S)
mutate("Modules/Combat/Manners_Combat.toc",
       "50504, 120107\n",
       "50504, 120105\n",
       "third-package: a module left behind at the last client patch",
       expect="third-package: the modules' tocs are for the same clients as the addon's own", script=S)

# ------------------------------------------------ a folder that was not copied
MISSING = "third-package: a module whose folder is missing names it, and asks for no reload"
mutate("Modules.lua",
       "not MODULE_FOLDERS[id] or ns.ModuleMissing(id) then return false end\n",
       "not MODULE_FOLDERS[id] then return false end\n",
       "third-package: a missing module is turned on at every next reload",
       expect=MISSING, script=S)
mutate("Options/Start.lua",
       "\tif missing then return missing end\n",
       "",
       "third-package: a missing module's page says it is only off",
       expect=MISSING, script=S)
mutate("Commands.lua",
       "\t\t\tif missing then self:Print(\"  |cffff4040\" .. missing .. \"|r\") end\n",
       "",
       "third-package: a report from half an install does not say so",
       expect=MISSING, script=S)
mutate("Options/Window/Layout.lua",
       "\treturn function() return not ns.ModuleMissing(id) and L[\"Available after the fight.\"] or nil end\n",
       "\treturn function() return L[\"Available after the fight.\"] end\n",
       "third-package: a missing module's switch comes back after the fight",
       expect=MISSING, script=S)

# ------------------------------------------------ the archive before it is uploaded
mutate("tools/install_package.py",
       "        validate_tree(stage, layout, True)\n        packed",
       "        packed",
       "third-package: a zip without a library is uploaded",
       expect="release-gates: a release archive was let through: a library is missing", script=G)
mutate("tools/install_package.py",
       "                  if path.suffix.lower() in STRAY_PICTURES]\n",
       "                  if False]\n",
       "third-package: a stray picture ships",
       expect="release-gates: a release archive was let through: a stray picture", script=G)
mutate("tools/install_package.py",
       "    if size > budget:\n",
       "    if False:\n",
       "third-package: the download grows without anybody deciding it",
       expect="release-gates: a release archive was let through: too large", script=G)
mutate("tools/install_package.py",
       "        reference = re.sub(r\"\\s+\\[.*$\", \"\", reference)\n",
       "",
       "third-package: a translation's condition reads as part of its file's name",
       expect="release-gates: a whole release archive was refused", script=G)
mutate("tools/install_package.py",
       "tag: (?!latest\\b)\\S+",
       "tag: \\S+",
       "third-package: a library pinned to its latest counts as pinned",
       expect="release-gates: a release archive was let through: a library at its latest", script=G)
mutate(".pkgmeta",
       "    url: https://github.com/WoWUIDev/Ace3/AceDB-3.0\n    commit: 10daff5768c546e95b19fbfad8e966ce02fd96b2\n",
       "    url: https://github.com/WoWUIDev/Ace3/AceDB-3.0\n",
       "third-package: every player's settings in whatever AceDB is that day",
       expect="release-gates: Libs/AceDB-3.0 has no tag and no commit", script=G)
mutate(".github/workflows/release.yml",
       "        run: python tools/install_package.py --check-zip \"${{ runner.temp }}\"/trial/Manners-*.zip\n",
       "        run: ls \"${{ runner.temp }}\"/trial\n",
       "third-package: the zip is uploaded unopened",
       expect="release-gates: release.yml publishes a zip nobody opened", script=G)
