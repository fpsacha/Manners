-- Asking a class rather than a person, and asking by emote (Ask.lua; Meta1337
-- on CurseForge, 21 December: a {class} token, "to not target someone
-- specifically when asking for buffs in /say", and /e for asks).
--
-- Every scenario name starts with "ask-emote:" so the mutations in
-- tests/mutations/ask-emote.py can name the one that has to catch them.

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt, findOption, pressButton = H.strangers, H.freshPrompt, H.findOption, H.pressButton

local TOUCHED = { "IsResting", "UnitAffectingCombat", "LOCALIZED_CLASS_NAMES_MALE" }

-- As the queue files her: two names on Forever, one off it.
local function anna() return Mock.surnames and "Anna Aim" or "Anna" end

local function with(scenario, body)
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	rawset(_G, "IsResting", function() return false end)
	rawset(_G, "UnitAffectingCombat", function() return false end)
	Mock.reset()
	Mock.class = "WARRIOR"
	Mock.unitClass = "PRIEST"
	Mock.playerHeld = {}
	local undo = strangers({ nameplate1 = { "Anna", "Aim" } })
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		ns.db.profile.sources.ask = true
		ns.Ask.ARRIVE_SECONDS = 0
		body(ns, ns.db.profile.ask, ns.SpellNameFor(ns.FindBuff("PRIEST", "fortitude").ranks[1]))
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	undo()
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function asking(ns)
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.ask then return entry end
	end
	return nil
end

local function macroFor(ns)
	local entry = asking(ns)
	return entry and (ns.Ask.MacroFor(entry, {})) or nil
end

local function same(scenario, what, got, want)
	if got ~= want then fail(scenario, what .. " is |" .. tostring(got) .. "|, not |" .. tostring(want) .. "|") end
end

local function inCharacter(ns)
	ns.db.profile.speech.presetChoice = "incharacter"
	ns.db.profile.speech.phrases = ns.PhraseSetText("incharacter")
	return ns.InCharacter.Active(ns.db.profile.speech)
end

do
	local s = "ask-emote: a paste cannot change an active request between plain and In character"
	with(s, function(ns, ask)
		local db, speech = ns.db.profile, ns.db.profile.speech
		speech.enabled, ask.channel = false, "SAY"
		local entry = asking(ns)
		if not entry then fail(s, "no request before the paste") return end
		local simple = ns.ExportSettings()
		local plain = ns.Ask.MacroFor(entry, {})
		if not inCharacter(ns) then fail(s, "no In character set") return end
		local roleplay = ns.ExportSettings()
		local ok, message = ns.ImportSettings(simple)
		local _, _, source = ns.Ask.MacroFor(entry, {})
		if not ok or not source or not ns.InCharacter.Active(speech) then fail(s, "the paste replaced an In character request") end
		if not tostring(message):find("How you ask for a buff", 1, true) then fail(s, "the protected choice went unmentioned") end
		speech.presetChoice, speech.phrases = nil, ns.PhraseSetText("roleplay")
		if not ns.ImportSettings(roleplay) then fail(s, "could not read the second paste") end
		same(s, "the plain request", ns.Ask.MacroFor(entry, {}), plain)
		db.sources.ask = false
		if not ns.ImportSettings(roleplay) or not ns.InCharacter.Active(speech) then fail(s, "an unused set no longer travels") end
		if not ns.UndoImport() or ns.InCharacter.Active(speech) then fail(s, "undo left the imported set") end
	end)
end

do
	local s = "ask-emote: editing the examples changes a cached request without changing the dropdown"
	with(s, function(ns, ask)
		ask.channel = "SAY"
		local entry, state = asking(ns), {}
		if not entry or not inCharacter(ns) then fail(s, "no In character request") return end
		local _, _, source = ns.Ask.MacroFor(entry, state)
		if not source then fail(s, "the original line was plain") return end
		ns.db.profile.speech.phrases = "Safe travels, {name}."
		same(s, "the revised request", ns.Ask.MacroFor(entry, state), ns.Ask.MacroFor(entry, {}))
		local _, _, plain = ns.Ask.MacroFor(entry, state)
		if plain then fail(s, "an edited set kept the cached In character line") end
		inCharacter(ns)
		local _, _, restored = ns.Ask.MacroFor(entry, state)
		if not restored then fail(s, "the plain line survived restoring the set") end
	end)
end

do
	local s = "ask-emote: Ask now keeps its own wording through a paste even with regular asking off"
	with(s, function(ns, ask)
		local db = ns.db.profile
		db.sources.ask = false
		ask.channel, ask.line, ask.own = "SAY", "own", "Another player's request"
		local other = ns.ExportSettings()
		ask.channel, ask.own = "WHISPER", "My request for {buff}."
		ns.Ask.Now()
		local before = macroFor(ns)
		if not before or not before:find("^/w ") then fail(s, "no whispered request to start") return end
		if not ns.ImportSettings(other) then fail(s, "paste failed") end
		same(s, "the request in the open minute", macroFor(ns), before)
		if db.sources.ask ~= false then fail(s, "the switch changed") end
		Mock.advance(ns.Ask.NOW_SECONDS + 1)
		if not ns.ImportSettings(other) or ask.channel ~= "SAY" then fail(s, "expired requests still blocked a paste") end
	end)
end

do
	local s = "ask-emote: a different profile never inherits the previous Ask now"
	with(s, function(ns)
		ns.db.profile.sources.ask = false
		ns.Ask.ARRIVE_SECONDS = 30
		ns.Ask.Now()
		if not asking(ns) then fail(s, "no request on the first profile") return end
		Mock.advance(32)
		ns.db.profile.sources.ask = true
		ns.addon:RefreshConfig("OnProfileChanged")
		if ns.Ask.NowOpen() or asking(ns) then fail(s, "the old request or arrival followed a profile switch") end
		Mock.advance(32)
		if not asking(ns) then fail(s, "ordinary requests did not resume on the new profile") end
	end)
end

-- ------------------------------------------------------------------ 1
do
	local scenario = "ask-emote: the line to any of a class names the class and nobody"
	with(scenario, function(ns, ask, spell)
		ask.line, ask.channel = "any", "SAY"
		ns.AskClamp(ns.db.profile)
		same(scenario, "the choice after the repair", ask.line, "any")
		local want = "/say Could any Priest here spare me " .. spell .. "? Thank you."
		same(scenario, "the ask", macroFor(ns), want)
		-- Every line in character names the person: the one that does not stands.
		if not inCharacter(ns) then fail(scenario, "SKIPPED -- the In character set is not what speaks") end
		same(scenario, "the ask with In character on", macroFor(ns), want)
		local line = findOption(ns.optionsTable, "askLine")
		local values = line and line.values()
		if not (values and values.any == ns.Ask.LINES.any) then fail(scenario, "What the ask says does not offer it") end
		local listed = false
		for _, key in ipairs(line and line.sorting() or {}) do listed = listed or key == "any" end
		if not listed then fail(scenario, "What the ask says leaves it out of its order") end
	end)
end

-- ------------------------------------------------------------------ 2
do
	local scenario = "ask-emote: {class} in my own words is their class, as the client names it"
	with(scenario, function(ns, ask, spell)
		ask.line, ask.channel = "own", "SAY"
		ask.own = "Any {class} about with {buff}?"
		same(scenario, "the ask", macroFor(ns), "/say Any Priest about with " .. spell .. "?")
		rawset(_G, "LOCALIZED_CLASS_NAMES_MALE", { PRIEST = "Priester" })
		same(scenario, "the ask on a German client", macroFor(ns), "/say Any Priester about with " .. spell .. "?")
		for _, text in ipairs({ "[class]", "(Class)", "{ CLASS }", "<class>", "{class]" }) do
			same(scenario, text .. " cleaned", ns.Ask.CleanOwn(text), "{class}")
		end
		same(scenario, "a bare word cleaned", ns.Ask.CleanOwn("a class act"), "a class act")
	end)
end

-- ------------------------------------------------------------------ 3
do
	local scenario = "ask-emote: an emote quotes the addon's lines and says my own words as typed"
	with(scenario, function(ns, ask, spell)
		if ns.defaults.profile.ask.channel ~= "WHISPER" then
			fail(scenario, "asks go out in " .. tostring(ns.defaults.profile.ask.channel) .. " out of the box")
		end
		ask.channel = "EMOTE"
		ns.AskClamp(ns.db.profile)
		same(scenario, "the channel after the repair", ask.channel, "EMOTE")
		for _, key in ipairs(ns.Ask.LINE_ORDER) do
			ask.line = key
			local text = ns.Ask.LINES[key]:gsub("{name}", anna()):gsub("{class}", "Priest"):gsub("{buff}", spell)
			same(scenario, "the line " .. key, macroFor(ns), '/emote asks, "' .. text .. '"')
		end
		ask.line, ask.own = "own", "looks around for a {class} with {buff}."
		same(scenario, "my own words", macroFor(ns), "/emote looks around for a Priest with " .. spell .. ".")
		-- None written: the first line, quoted.
		ask.own = ""
		local first = ns.Ask.LINES.moment:gsub("{name}", anna()):gsub("{buff}", spell)
		same(scenario, "no words of my own", macroFor(ns), '/emote asks, "' .. first .. '"')
		-- And the In character lines, which are speech too.
		ask.line = "moment"
		if not inCharacter(ns) then fail(scenario, "SKIPPED -- the In character set is not what speaks") end
		local spoken = {}
		for _, text in ipairs(ns.Ask.POOL) do
			spoken['/emote asks, "' .. text:gsub("{name}", anna()):gsub("{buff}", spell) .. '"'] = true
		end
		local got = macroFor(ns)
		if not spoken[got] then fail(scenario, "in character the emote is |" .. tostring(got) .. "|") end
	end)
end

-- ------------------------------------------------------------------ 4
do
	local scenario = "ask-emote: the quotes count against the macro's room"
	with(scenario, function(ns, ask)
		ask.channel = "EMOTE"
		local whole = macroFor(ns)
		if type(whole) ~= "string" then fail(scenario, "no ask by emote at all") return end
		local limit = ns.MACRO_LIMIT
		ns.MACRO_LIMIT = #whole
		local fits = macroFor(ns)
		ns.MACRO_LIMIT = #whole - 1
		local over = macroFor(ns)
		ns.MACRO_LIMIT = limit
		same(scenario, "the ask with just enough room", fits, whole)
		if over ~= nil then fail(scenario, "a line one letter too long is armed: |" .. tostring(over) .. "|") end
	end)
end

-- ------------------------------------------------------------------ 5
do
	local scenario = "ask-emote: the press runs the emote, and the tooltip says so"
	with(scenario, function(ns, ask, spell)
		local where = findOption(ns.optionsTable, "askChannel")
		if not (where and where.values.EMOTE) then fail(scenario, "Ask in has no emote") return end
		local listed = false
		for _, key in ipairs(where.sorting) do listed = listed or key == "EMOTE" end
		if not listed then fail(scenario, "Ask in leaves the emote out of its order") end
		where.set(nil, "EMOTE")
		ns.Prompt:Refresh()
		local text = ns.Ask.LINES.moment:gsub("{name}", anna()):gsub("{buff}", spell)
		local want = '/emote asks, "' .. text .. '"'
		local entry = asking(ns)
		if not entry then fail(scenario, "nobody to ask") return end
		local summary = table.concat(ns.Ask.Summary(entry, {}), "\n")
		if not summary:find('Emote: |cffffffffasks, "' .. text .. '"|r', 1, true) then
			fail(scenario, "the tooltip says |" .. summary .. "|")
		end
		same(scenario, "the press", pressButton(ns), want)
		if asking(ns) then fail(scenario, "asked again right after the press") end
	end)
end

-- ------------------------------------------------------------------ 6
-- Said aloud and naming nobody, it was heard by every priest there: the next one
-- is not asked the same thing by the same words two minutes later.
do
	local scenario = "ask-emote: an ask of the whole class is not made again of the next one of it"
	local function two(ask, set, want, overlap)
		with(scenario, function(ns)
			local told
			MannersAPI:RegisterCallback("Ask.Sent", function(_, _, class) told = class end)
			local undo = strangers({ nameplate1 = { overlap and "Pri" or "Anna", "Aim" },
				nameplate2 = { overlap and "Tha" or "Bess", "Bow" } })
			if overlap then ns.db.profile.speech.firstNameOnly = true end
			for key, value in pairs(set) do ns.db.profile.ask[key] = value end
			ns.nameplateUnits.nameplate2 = true
			ns.Prompt:Refresh()
			local first = asking(ns)
			if not first then fail(scenario, "SKIPPED -- nobody to ask") undo() return end
			pressButton(ns)
			if told ~= (not want and "PRIEST" or nil) then
				fail(scenario, ask .. ": the modules hear it was asked of the class " .. tostring(told))
			end
			Mock.advance(ns.db.profile.ask.rest + 5)
			ns.Prompt:Refresh()
			local second = asking(ns)
			if (second ~= nil) ~= want then
				fail(scenario, ask .. ": the next priest is " .. (second and "" or "not ") .. "asked")
			end
			-- After the ten minutes each ask holds, anybody may be asked again.
			Mock.advance(ns.Ask.PERSON_SECONDS)
			ns.Prompt:Refresh()
			if not asking(ns) then fail(scenario, ask .. ": nobody is asked again once the ten minutes are up") end
			undo()
		end)
	end
	two("the line to any of the class, in /say", { line = "any", channel = "SAY" }, false)
	two("the line to any of the class, by emote", { line = "any", channel = "EMOTE" }, false)
	two("my own words with no name, in /say", { line = "own", own = "Any {class} about with {buff}?", channel = "SAY" }, false)
	two("a line with her name, in /say", { line = "moment", channel = "SAY" }, true)
	-- Her name is in every whisper but one of the player's own words: still one person asked.
	two("a whisper", { line = "own", own = "Any {class} about with {buff}?", channel = "WHISPER" }, true)
	-- Pri and Tha also occur inside Priest and Thank. Neither one was addressed.
	two("a name inside a word", { line = "any", channel = "SAY" }, false, true)
	two("a name inside my own words", { line = "own", own = "Any {class}? Thank you.", channel = "EMOTE" }, false, true)
	two("my own words address a person", { line = "own", own = "Thank you, {name}!", channel = "SAY" }, true, true)
	two("empty words use the named fallback", { line = "own", own = "", channel = "SAY" }, true, true)
	with(scenario, function(ns, ask)
		local told
		MannersAPI:RegisterCallback("Ask.Sent", function(_, _, class) told = class end)
		local undo = strangers({ nameplate1 = { "Priest", "Aim" } })
		ns.db.profile.speech.firstNameOnly = true
		ask.line, ask.channel, ask.own = "own", "SAY", "{name}, please?"
		ns.Prompt:Refresh()
		local S = ns.Prompt.state
		local before = S.askMacro
		ask.own = "{class}, please?"
		ns.Prompt:Refresh()
		if not before or S.askMacro ~= before then
			fail(scenario, "different lines: " .. tostring(before) .. " / " .. tostring(S.askMacro))
		else
			ns.AskPressed(S, S.askMacro)
			if told ~= "PRIEST" then fail(scenario, "identical macro kept the old audience") end
		end
		undo()
	end)
end

do
	local scenario = "ask-emote: somebody you target is asked at once after an ask of their whole class"
	with(scenario, function(ns, ask)
		local undo = strangers({ nameplate1 = { "Anna", "Aim" } })
		ask.line, ask.channel, ask.targetNow = "any", "SAY", true
		ns.Prompt:Refresh()
		pressButton(ns)
		undo()
		undo = strangers({ target = { "Bess", "Bow" } })
		Mock.advance(5)
		ns.Prompt:Refresh()
		if not asking(ns) then fail(scenario, "the person you target is not asked") end
		undo()
	end)
end

do
	local scenario = "ask-emote: /manners debug names the wait you set, not two minutes"
	with(scenario, function(ns, ask)
		ask.rest = 600
		ns.Prompt:Refresh()
		pressButton(ns)
		Mock.advance(60)
		local text = table.concat(ns.AskLines(GetTime()), "\n")
		if text:find("two minutes", 1, true) or not text:find("nobody else is asked for another " .. ns.TimeText(540), 1, true) then
			fail(scenario, "with a wait of ten minutes it says |" .. text .. "|")
		end
		local switch = findOption(ns.optionsTable, "ask")
		local desc = switch and (type(switch.desc) == "function" and switch.desc() or switch.desc)
		if type(desc) ~= "string" or desc:find("two minutes", 1, true) then
			fail(scenario, "the switch still promises two minutes: |" .. tostring(desc) .. "|")
		end
	end)
end
