-- {class} in the lines the player writes (Speech.lua, WithClass; Meta1337 on
-- CurseForge, 21 December): the line said with a buff, one's own lines mixed
-- in with In character, and one's own whispered thank-yous. The asking lines
-- are in ask-emote.lua.
--
-- Every scenario name starts with "class-lines:" so the mutations in
-- tests/mutations/class-lines.py can name the one that has to catch them.

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, findOption, pressButton = H.strangers, H.freshPrompt, H.findOption, H.pressButton

local FORTITUDE = 10938

-- A mage, speaking in /say, with a priest missing the buff beside them.
local function with(scenario, body)
	local names = rawget(_G, "LOCALIZED_CLASS_NAMES_MALE")
	local random = math.random
	Mock.reset()
	Mock.class = "MAGE"
	Mock.unitClass = "PRIEST"
	Mock.nameplates = { "nameplate1" }
	local undo = strangers({ nameplate1 = { "Anna", "Aim" } })
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		local speech = ns.db.profile.speech
		speech.enabled, speech.onlyWhenReturning, speech.channel = true, false, "SAY"
		speech.presetChoice = "custom"
		body(ns, speech)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	math.random = random
	undo()
	rawset(_G, "LOCALIZED_CLASS_NAMES_MALE", names)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function same(scenario, what, got, want)
	if got ~= want then fail(scenario, what .. " is |" .. tostring(got) .. "|, not |" .. tostring(want) .. "|") end
end

local function person(ns, class)
	return { name = "Bram", short = "Bram", reason = "nearby", class = class, buff = ns.FindBuff("MAGE", "intellect") }
end

-- What Try a few lines prints, on either of the ways it takes.
local function tried(ns)
	local out = {}
	local reply, print = ns.addon.Reply, ns.addon.Print
	ns.addon.Reply = function(_, text) out[#out + 1] = tostring(text) end
	ns.addon.Print = ns.addon.Reply
	local ok, err = pcall(findOption(ns.optionsTable, "roll").func)
	ns.addon.Reply, ns.addon.Print = reply, print
	if not ok then error(err, 0) end
	return out
end

-- ------------------------------------------------------------------ 1
do
	local scenario = "class-lines: a line said with a buff names their class"
	with(scenario, function(ns, speech)
		speech.phrases = "For a fine {class}: {buff}."
		local spell = ns.BuffName(ns.FindBuff("MAGE", "intellect"))
		same(scenario, "the line", ns.PickPhrase(person(ns, "PRIEST"), 250), "/say For a fine Priest: " .. spell .. ".")
		-- On the button itself, for the priest on the nameplate, owed a favour.
		ns.db.profile.filters.requireInRange = false
		H.owe(ns, Mock.surnames and "Anna Aim" or "Anna")
		ns.Prompt:InvalidateMacro()
		ns.addon:Tick()
		local ran = tostring(pressButton(ns))
		if not ran:find("/say For a fine Priest: ", 1, true) then fail(scenario, "the press ran |" .. ran .. "|") end
		-- As the client names it.
		rawset(_G, "LOCALIZED_CLASS_NAMES_MALE", { PRIEST = "Priester" })
		same(scenario, "the line on a German client", ns.PickPhrase(person(ns, "PRIEST"), 250),
			"/say For a fine Priester: " .. spell .. ".")
	end)
end

-- ------------------------------------------------------------------ 2
do
	local scenario = "class-lines: a line that needs a class not known is left unsaid"
	with(scenario, function(ns, speech)
		speech.phrases = "Hail, {class}!\nHail, {name}!"
		for _ = 1, 12 do
			same(scenario, "the line", ns.PickPhrase(person(ns, nil), 250), "/say Hail, Bram!")
		end
		speech.phrases = "Hail, {class}!"
		same(scenario, "the only line", ns.PickPhrase(person(ns, nil), 250), nil)
	end)
end

-- ------------------------------------------------------------------ 3
do
	local scenario = "class-lines: a line mixed in with In character names their class"
	with(scenario, function(ns, speech)
		speech.presetChoice, speech.phrases = "incharacter", ns.PhraseSetText("incharacter")
		if not ns.InCharacter.Active(speech) then fail(scenario, "SKIPPED -- In character is not the set") return end
		speech.mixedShare, speech.mixedLines = "always", "Well met, {class}!"
		same(scenario, "the line", ns.PickPhrase(person(ns, "PRIEST"), 250), "/say Well met, Priest!")
		-- Not known: In character speaks instead.
		local line = tostring(ns.PickPhrase(person(ns, nil), 250))
		if line:find("Well met, !", 1, true) or line:find("{class}", 1, true) then
			fail(scenario, "with no class known the line is |" .. line .. "|")
		end
	end)
end

-- ------------------------------------------------------------------ 4
do
	local scenario = "class-lines: my own thank-you names their class"
	with(scenario, function(ns, speech)
		speech.thankOwn = "Bless you, good {class}!"
		same(scenario, "the thank-you", ns.OwnThankLine({ name = "Anna", key = FORTITUDE, class = "PRIEST" }),
			"Bless you, good Priest!")
		same(scenario, "with no class known", ns.OwnThankLine({ name = "Anna", key = FORTITUDE }), nil)
		speech.thankOwn = "Bless you, good {class}!\nBless you, {name}!"
		for _ = 1, 12 do
			same(scenario, "the other line", ns.OwnThankLine({ name = "Anna", key = FORTITUDE }), "Bless you, Anna!")
		end
	end)
end

-- ------------------------------------------------------------------ 5
do
	local scenario = "class-lines: Try a few lines shows a line with a class in it"
	with(scenario, function(ns, speech)
		speech.phrases = "Hail, {class}!"
		local lines = tried(ns)
		if #lines == 0 then fail(scenario, "nothing was printed") end
		for _, line in ipairs(lines) do
			if not line:find("Hail, Mage!", 1, true) then fail(scenario, "a set of my own printed |" .. line .. "|") end
		end
		speech.presetChoice, speech.phrases = "incharacter", ns.PhraseSetText("incharacter")
		speech.mixedShare, speech.mixedLines = "always", "Well met, {class}!"
		lines = tried(ns)
		if #lines == 0 then fail(scenario, "In character printed nothing") end
		for _, line in ipairs(lines) do
			if not line:find("Well met, Mage!", 1, true) then fail(scenario, "In character printed |" .. line .. "|") end
		end
	end)
end
