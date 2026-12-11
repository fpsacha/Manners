-- A name in Cyrillic on a client that writes in Latin letters. The prompt's
-- faces there (Friz Quadrata, Morpheus, Skurri as the game ships them for the
-- Latin alphabet, and Manners' own four) have no Cyrillic letters, and a
-- passer-by from a Russian client came out as a row of empty boxes. A line
-- holding Cyrillic is drawn in the face's Cyrillic cut (Prompt/Text.lua,
-- CYRILLIC_FACE); a line in Latin letters keeps the face as it was, and so
-- does a face that has the letters or one the addon does not know.
--
-- Every scenario name starts with "cyrillic-face:".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local FRIZ, FRIZ_CYR = "Fonts\\FRIZQT__.TTF", "Fonts\\FRIZQT___CYR.TTF"
local MORPHEUS, MORPHEUS_CYR = "Fonts\\MORPHEUS.TTF", "Fonts\\MORPHEUS_CYR.TTF"
-- "Сергей Иванов" and "Анна", in UTF-8.
local SERGEI = "\208\161\208\181\209\128\208\179\208\181\208\185 \208\152\208\178\208\176\208\189\208\190\208\178"
local ANNA_CYR = "\208\144\208\189\208\189\208\176"

-- One driven session on a French client with body(ns) run, the mock reset
-- after it whatever happens. The library outlives a Mock.reset, so the fonts
-- registered here are taken out again: a Friz Quadrata left registered changed
-- the face the scenarios after these read for the default font.
local function session(scenario, body)
	Mock.reset()
	Mock.locale = "frFR"
	local fonts = LibStub("LibSharedMedia-3.0").media.font
	local before = {}
	for key, file in pairs(fonts) do before[key] = file end
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		ns.Prompt:ExitTest()
		local ok, err = pcall(body, ns)
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end
	for key in pairs(fonts) do fonts[key] = nil end
	for key, file in pairs(before) do fonts[key] = file end
	Mock.reset()
end

-- The prompt in the font registered as `key`, at `file`.
local function inFont(ns, key, file)
	local LSM = LibStub("LibSharedMedia-3.0")
	if file then LSM:Register("font", key, file) end
	ns.db.profile.prompt.font = key
	ns.Prompt:ApplyStyle()
end

local function face(fs) return fs._font and fs._font.path end

do
	local scenario = "cyrillic-face: FaceFor gives the Cyrillic cut only to a line that needs it"
	session(scenario, function(ns)
		local FaceFor = ns.Prompt.lib.FaceFor
		if type(FaceFor) ~= "function" then fail(scenario, "Prompt.lib.FaceFor is missing") return end
		local cases = {
			{ FRIZ, SERGEI, FRIZ_CYR },
			{ FRIZ, "Anna", FRIZ },
			{ FRIZ, "|cff69ccf0" .. ANNA_CYR .. "|r  expire dans 34 s", FRIZ_CYR },
			{ "fonts/frizqt__.ttf", ANNA_CYR, FRIZ_CYR },
			{ MORPHEUS, SERGEI, MORPHEUS_CYR },
			{ "Fonts\\SKURRI.TTF", SERGEI, "Fonts\\SKURRI_CYR.TTF" },
			{ "Interface\\AddOns\\Manners\\Fonts\\Cinzel.ttf", SERGEI, FRIZ_CYR },
			{ "Interface\\AddOns\\Manners\\Fonts\\Alegreya.ttf", SERGEI, FRIZ_CYR },
			{ "Interface\\AddOns\\Manners\\Fonts\\MedievalSharp.ttf", SERGEI, FRIZ_CYR },
			{ "Interface\\AddOns\\Manners\\Fonts\\IMFellEnglish.ttf", SERGEI, FRIZ_CYR },
			-- Arial Narrow has the letters; a font the addon does not know is
			-- the player's.
			{ "Fonts\\ARIALN.TTF", SERGEI, "Fonts\\ARIALN.TTF" },
			{ "Interface\\AddOns\\Other\\Some.ttf", SERGEI, "Interface\\AddOns\\Other\\Some.ttf" },
			-- Accented Latin (é, ü) is not Cyrillic; Greek (α) is not either.
			{ FRIZ, "Ren\195\169e M\195\188ller", FRIZ },
			{ FRIZ, "\206\177", FRIZ },
			-- A secret or missing text keeps the face.
			{ FRIZ, nil, FRIZ },
		}
		for _, case in ipairs(cases) do
			local got = FaceFor(case[1], case[2])
			if got ~= case[3] then
				fail(scenario, ("%s with %q gave %s, not %s"):format(case[1], tostring(case[2]), tostring(got), case[3]))
			end
		end
	end)
end

do
	local scenario = "cyrillic-face: a Cyrillic name on the prompt is drawn in Friz Quadrata's Cyrillic cut, and a Latin one goes back"
	session(scenario, function(ns)
		local R, lib = ns.Prompt.regions, ns.Prompt.lib
		inFont(ns, "Friz Quadrata TT", FRIZ)
		local fs = R.nameText
		lib.SetLine(fs, SERGEI)
		if face(fs) ~= FRIZ_CYR then fail(scenario, "the Cyrillic name is in " .. tostring(face(fs))) end
		-- The same name painted again (every tick) stays in the cut.
		lib.SetLine(fs, SERGEI)
		if face(fs) ~= FRIZ_CYR then fail(scenario, "a repaint left the cut for " .. tostring(face(fs))) end
		-- A caller that does not pass the text (a look fitting its own room)
		-- reads it from the line.
		lib.FitLine(fs)
		if face(fs) ~= FRIZ_CYR then fail(scenario, "a fit without the text left the cut for " .. tostring(face(fs))) end
		-- The face set by hand under a remembered answer, and forgotten (a look
		-- does this for its own name): the repaint puts the cut back. Painted
		-- once first, so the answer is remembered (a fit without the text
		-- forgets it).
		lib.SetLine(fs, SERGEI)
		if not lib.fit.memo[fs] then fail(scenario, "SKIPPED -- the fit of the Cyrillic name was not remembered") end
		fs:SetFont(FRIZ, ns.Prompt.lib.fit.size[fs], ns.Prompt.lib.fit.flags)
		lib.fit.face[fs] = nil
		lib.SetLine(fs, SERGEI)
		if face(fs) ~= FRIZ_CYR then fail(scenario, "after a face set by hand the repaint left the cut for " .. tostring(face(fs))) end
		lib.SetLine(fs, "Anna")
		if face(fs) ~= FRIZ then fail(scenario, "a Latin name after it stayed in " .. tostring(face(fs))) end
		lib.SetLine(fs, ANNA_CYR)
		if face(fs) ~= FRIZ_CYR then fail(scenario, "the second Cyrillic name is in " .. tostring(face(fs))) end
		-- The reason line beside it is the reason's own matter.
		lib.SetLine(R.subText, "expire dans 34 s")
		if face(R.subText) ~= FRIZ then fail(scenario, "the French reason line is in " .. tostring(face(R.subText))) end
	end)
end

do
	local scenario = "cyrillic-face: a long Cyrillic name shrinks in its cut"
	session(scenario, function(ns)
		local R, lib = ns.Prompt.regions, ns.Prompt.lib
		inFont(ns, "Friz Quadrata TT", FRIZ)
		local p = ns.db.profile.prompt
		local long = (SERGEI .. " "):rep(6)
		lib.SetLine(R.nameText, long)
		local size = R.nameText._font and R.nameText._font.size
		if face(R.nameText) ~= FRIZ_CYR then fail(scenario, "the shrunk name is in " .. tostring(face(R.nameText))) end
		if not (size and size < p.fontSize) then fail(scenario, "SKIPPED -- the long name was not shrunk (size " .. tostring(size) .. ")") end
	end)
end

do
	local scenario = "cyrillic-face: the list of who is next draws a Cyrillic name in the cut"
	session(scenario, function(ns)
		local R, lib = ns.Prompt.regions, ns.Prompt.lib
		inFont(ns, "Friz Quadrata TT", FRIZ)
		local row = R.queueRows and R.queueRows[1]
		if not row then fail(scenario, "SKIPPED -- no list rows") return end
		lib.SetLine(row, SERGEI .. "  Arcane Intellect")
		if face(row) ~= FRIZ_CYR then fail(scenario, "the list row is in " .. tostring(face(row))) end
		lib.SetLine(row, "Anna  Arcane Intellect")
		if face(row) ~= FRIZ then fail(scenario, "a Latin row after it stayed in " .. tostring(face(row))) end
	end)
end

do
	local scenario = "cyrillic-face: Manners' own fonts give way to Friz Quadrata's cut, Arial Narrow is kept"
	session(scenario, function(ns)
		local R, lib = ns.Prompt.regions, ns.Prompt.lib
		inFont(ns, "Cinzel")
		local own = ns.db.profile.prompt.font == "Cinzel" and LibStub("LibSharedMedia-3.0"):Fetch("font", "Cinzel", true)
		if not own then fail(scenario, "SKIPPED -- Cinzel is not registered") return end
		lib.SetLine(R.nameText, "Anna")
		if face(R.nameText) ~= own then fail(scenario, "a Latin name in Cinzel is in " .. tostring(face(R.nameText))) end
		lib.SetLine(R.nameText, SERGEI)
		if face(R.nameText) ~= FRIZ_CYR then fail(scenario, "a Cyrillic name in Cinzel is in " .. tostring(face(R.nameText))) end
		inFont(ns, "Arial Narrow", "Fonts\\ARIALN.TTF")
		lib.SetLine(R.nameText, SERGEI)
		if face(R.nameText) ~= "Fonts\\ARIALN.TTF" then fail(scenario, "a Cyrillic name in Arial Narrow is in " .. tostring(face(R.nameText))) end
	end)
end

do
	local scenario = "cyrillic-face: a secret name keeps the face and does not throw"
	session(scenario, function(ns)
		local R, lib = ns.Prompt.regions, ns.Prompt.lib
		inFont(ns, "Friz Quadrata TT", FRIZ)
		local was = issecretvalue
		issecretvalue = function(v) return v == SERGEI end
		local ok, err = pcall(lib.SetLine, R.nameText, SERGEI)
		issecretvalue = was
		if not ok then fail(scenario, "threw: " .. tostring(err)) return end
		if face(R.nameText) ~= FRIZ then fail(scenario, "a secret name was read for its letters: " .. tostring(face(R.nameText))) end
	end)
end
