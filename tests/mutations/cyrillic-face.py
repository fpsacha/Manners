# A name in Cyrillic on a client that writes in Latin letters (Prompt/Text.lua,
# CYRILLIC_FACE, FaceFor and FitLine): each fault is caught by the scenario in
# tests/scenarios/cyrillic-face.lua that names it.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "cyrillic-face: "

# The line is never read for Cyrillic: every name keeps the Latin face.
mutate("Prompt/Text.lua",
       "\tlocal path = FaceFor(fit.paths[fs] or fit.path, ReadableText(fs, text))\n",
       "\tlocal path = fit.paths[fs] or fit.path\n",
       "cyrillic-face: a Cyrillic name keeps a face with no Cyrillic",
       expect=P + "a Cyrillic name on the prompt is drawn in Friz Quadrata's Cyrillic cut, and a Latin one goes back",
       script=S)

# The face is set only when the size changes: a Cyrillic name after a Latin
# one of the same size stays in the Latin face.
mutate("Prompt/Text.lua",
       "\tif fit.size[fs] ~= base or fit.face[fs] ~= path then\n",
       "\tif fit.size[fs] ~= base then\n",
       "cyrillic-face: the face is set only when the size changes",
       expect=P + "a Cyrillic name on the prompt is drawn in Friz Quadrata's Cyrillic cut, and a Latin one goes back",
       script=S)

# A remembered fit puts the size back but not the face.
mutate("Prompt/Text.lua",
       "\t\tif fit.size[fs] ~= memo.size or fit.face[fs] ~= path then\n",
       "\t\tif fit.size[fs] ~= memo.size then\n",
       "cyrillic-face: a remembered fit leaves the face as it is",
       expect=P + "a Cyrillic name on the prompt is drawn in Friz Quadrata's Cyrillic cut, and a Latin one goes back",
       script=S)

# A caller that does not pass the text is not read from the line.
mutate("Prompt/Text.lua",
       "\tif text == nil then text = fs:GetText() end\n",
       "",
       "cyrillic-face: a fit without the text does not read the line",
       expect=P + "a Cyrillic name on the prompt is drawn in Friz Quadrata's Cyrillic cut, and a Latin one goes back",
       script=S)

# Manners' own fonts are taken as having Cyrillic.
mutate("Prompt/Text.lua",
       "\t[\"interface\\\\addons\\\\manners\\\\fonts\\\\cinzel.ttf\"] = CYRILLIC_FRIZ,\n",
       "",
       "cyrillic-face: Cinzel keeps a Cyrillic name",
       expect=P + "Manners' own fonts give way to Friz Quadrata's cut, Arial Narrow is kept",
       script=S)

# Every line is taken as Cyrillic.
mutate("Prompt/Text.lua",
       "\tif type(path) ~= \"string\" or not HasCyrillic(text) then return path end\n",
       "\tif type(path) ~= \"string\" then return path end\n",
       "cyrillic-face: a Latin line is put in the Cyrillic cut",
       expect=P + "FaceFor gives the Cyrillic cut only to a line that needs it",
       script=S)

# A secret line is read for its letters.
mutate("Prompt/Text.lua",
       "\tif type(text) ~= \"string\" or (issecretvalue and issecretvalue(text)) then return nil end\n\treturn text\nend\n",
       "\tif type(text) ~= \"string\" then return nil end\n\treturn text\nend\n",
       "cyrillic-face: a secret line is read for its letters",
       expect=P + "a secret name keeps the face and does not throw",
       script=S)
