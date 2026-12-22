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
