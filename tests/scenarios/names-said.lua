-- Say names of (speech.nameWho, "all"; Speech.lua, ns.SaysNameOf and
-- ns.WithoutName), asked for on CurseForge by a roleplayer: a character at a
-- campfire does not know the names of the strangers round it, and does know her
-- friends' and her guild's. For somebody whose name is not said the line goes
-- without it, and a line that is nothing without it is not said.
--
-- Every scenario name starts with "names-said:" so the mutations in
-- tests/mutations/names-said.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive, findOption = H.fail, H.load, H.drive, H.findOption

-- The name as the client gives it: a surname is WoW Forever's alone.
Mock.reset()
local WHO = Mock.surnames and "Munin Hugins" or "Munin"

-- A session with speech on in /say, somebody on nameplate1, and `known` for what
-- the client says of them: "friend", "guild" or nil.
local function session(scenario, known, body)
	Mock.reset()
	local restore = H.strangers({ nameplate1 = { "Munin", "Hugins" } })
	local saved = { list = rawget(_G, "C_FriendList"), guild = rawget(_G, "UnitIsInMyGuild"), bnet = rawget(_G, "C_BattleNet") }
	rawset(_G, "C_FriendList", { IsFriend = function() return known == "friend" end, GetNumFriends = function() return 0 end })
	rawset(_G, "UnitIsInMyGuild", function() return known == "guild" end)
	rawset(_G, "C_BattleNet", nil)
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Prompt:ExitTest()
		local speech = ns.db.profile.speech
		speech.enabled, speech.onlyWhenReturning, speech.channel = true, false, "SAY"
		speech.presetChoice, speech.phrases = "polite", "Safe travels, {name}. The roads are not kind."
		body(ns, speech, { name = WHO, short = WHO, reason = "nearby", unit = "nameplate1",
			buff = ns.ResolveBuff(true) or ns.FindBuff("MAGE", "intellect") })
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	rawset(_G, "C_FriendList", saved.list)
	rawset(_G, "UnitIsInMyGuild", saved.guild)
	rawset(_G, "C_BattleNet", saved.bnet)
	restore()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local NAMED = "/say Safe travels, " .. WHO .. ". The roads are not kind."
local BARE = "/say Safe travels. The roads are not kind."

do
	local scenario = "names-said: how a line goes without its name"
	session(scenario, nil, function(ns)
		for text, want in pairs({
			["Safe travels, {name}. The roads are not kind."] = "Safe travels. The roads are not kind.",
			["Here, {name}, some {buff} to help you along."] = "Here, some {buff} to help you along.",
			["Cheers, {name}!"] = "Cheers!",
			["Take this, {name}"] = "Take this",
			["{name}, you look like you need this."] = "You look like you need this.",
			["No name in this one."] = "No name in this one.",
			["\195\128 bient\195\180t, {name} !"] = "\195\128 bient\195\180t !",
			["\230\139\191\231\157\128\239\188\140{name}\227\128\130"] = "\230\139\191\231\157\128\227\128\130",
			["\235\176\155\236\149\132\236\154\148, {name}\235\139\152."] = "\235\176\155\236\149\132\236\154\148.",
			["bows to {name}."] = false, ["{name}."] = false, ["{name} \\o"] = false,
			["With you, {name} and I win."] = false, ["Yes, Sergeant {name}!"] = false,
			["{name}, meet {name}."] = false, [", {name}."] = false,
		}) do
			local got = ns.WithoutName(text)
			if (got or false) ~= want then fail(scenario, ("%q goes as %s, not %s"):format(text, tostring(got), tostring(want))) end
		end
	end)
end

do
	local scenario = "names-said: Nobody, Everyone, and friends and guildmates"
	for _, case in ipairs({
		{ nil, "all", NAMED }, { nil, "none", BARE }, { nil, "known", BARE },
		{ "friend", "known", NAMED }, { "guild", "known", NAMED }, { "friend", "none", BARE },
	}) do
		session(scenario, case[1], function(ns, speech, entry)
			speech.nameWho = case[2]
			local line = ns.PickPhrase(entry, 250)
			if line ~= case[3] then
				fail(scenario, ("%s, for %s: %s"):format(case[2], case[1] or "a stranger", tostring(line)))
			end
			-- With no token there is nobody to know.
			if case[2] == "known" then
				entry.name, entry.short = "Other", "Other"
				if ns.PickPhrase(entry, 250) ~= BARE then fail(scenario, "a recycled nameplate names a stranger") end
				entry.name, entry.short = WHO, WHO
				entry.unit = nil
				if ns.PickPhrase(entry, 250) ~= BARE then fail(scenario, "somebody no token holds is named") end
			end
		end)
	end
end

do
	local scenario = "names-said: a friendship changes while the same buff is offered"
	session(scenario, "friend", function(ns, speech, entry)
		speech.nameWho, entry.ranged, entry.targetName = "known", true, WHO
		local function check(line)
			ns.Prompt:ApplyTarget(entry)
			local macro = ns.Prompt:GetButton():GetAttribute("macrotext1") or ""
			if not macro:find(line, 1, true) or ns.Prompt.state.phraseText ~= line then
				fail(scenario, "expected " .. line .. " in the prompt and macro, got " .. macro)
			end
		end
		check(NAMED)
		C_FriendList.IsFriend = function() return false end
		Mock.advance(11)
		check(BARE)
		C_FriendList.IsFriend = function() return true end
		Mock.advance(11)
		check(NAMED)
	end)
end

do
	local scenario = "names-said: a line that needs the name is not said, and the others still are"
	session(scenario, nil, function(ns, speech, entry)
		speech.nameWho = "none"
		speech.phrases = "Hail to {name}!\nWell met, {name}."
		for _ = 1, 20 do
			local line = ns.PickPhrase(entry, 250)
			if line ~= "/say Well met." then fail(scenario, "said " .. tostring(line)) break end
		end
		speech.phrases = "Hail to {name}!"
		local line = ns.PickPhrase(entry, 250)
		if line ~= nil then fail(scenario, "with nothing else to say it said " .. tostring(line)) end
	end)
end

do
	local scenario = "names-said: In character, the lines mixed in and the whispered thank-you leave a stranger's name out"
	session(scenario, nil, function(ns, speech, entry)
		local preset = findOption(ns.optionsTable, "preset")
		preset.set({ "preset" }, "incharacter")
		if not ns.InCharacter.Active(speech) then fail(scenario, "SKIPPED -- In character is not the set") return end
		speech.nameWho = "none"
		local said = 0
		for _ = 1, 60 do
			local line = ns.PickPhrase(entry, 250)
			if line then
				said = said + 1
				if line:find("Munin", 1, true) or line:find("{", 1, true) or line:find(",[.!?,]") or line:find(" ,", 1, true) then
					fail(scenario, "In character said " .. line)
					break
				end
			end
		end
		if said < 60 then fail(scenario, "only " .. said .. " presses of sixty said a line") end
		speech.mixedLines, speech.mixedShare = "Well met, {name}!", "always"
		local line = ns.PickPhrase(entry, 250)
		if line ~= "/say Well met!" then fail(scenario, "a line mixed in was said as " .. tostring(line)) end
		local sent, real = {}, rawget(_G, "SendChatMessage")
		rawset(_G, "SendChatMessage", function(text, _, _, to) sent[#sent + 1] = { text = text, to = to } end)
		speech.thankOwn = "Thank you, {name}!"
		ns.ThankWhisper({ name = WHO, inGroup = false }, "nameplate1")
		speech.thankOwn = ""
		ns.ThankWhisper({ name = WHO, inGroup = false }, "nameplate1")
		rawset(_G, "SendChatMessage", real)
		if #sent ~= 2 then fail(scenario, "SKIPPED -- " .. #sent .. " thank-yous went, not two") return end
		if sent[1].text ~= "Thank you!" then fail(scenario, "your own thank-you said " .. sent[1].text) end
		if sent[2].text:find("Munin", 1, true) then fail(scenario, "the thank-you said " .. sent[2].text) end
		if sent[1].to ~= WHO or sent[2].to ~= WHO then fail(scenario, "a thank-you went to " .. tostring(sent[1].to) .. " and " .. tostring(sent[2].to)) end
	end)
end

do
	local scenario = "names-said: a friend is named in your own whispered thank-you"
	session(scenario, "friend", function(ns, speech)
		speech.nameWho, speech.thankOwn = "known", "Thank you, {name}!"
		if ns.OwnThankLine({ name = WHO }, "nameplate1") ~= "Thank you, " .. WHO .. "!" then
			fail(scenario, "said " .. tostring(ns.OwnThankLine({ name = WHO }, "nameplate1")))
		end
	end)
end

do
	local scenario = "names-said: the choice is on Words and emotes, Everyone by default, repaired and told"
	session(scenario, nil, function(ns, speech)
		if ns.defaults.profile.speech.nameWho ~= "all" then fail(scenario, "a new profile has " .. tostring(ns.defaults.profile.speech.nameWho)) end
		speech.nameWho = "somebody"
		ns.ClampSettings()
		if speech.nameWho ~= "all" then fail(scenario, "a damaged value was left as " .. tostring(speech.nameWho)) end
		local option = findOption(ns.optionsTable, "nameWho")
		if not option then fail(scenario, "no choice in the model") return end
		if not H.placedOn(ns, "click.nameWho", "click") then fail(scenario, "it is not placed on Words and emotes") end
		speech.enabled, ns.db.profile.prompt.thankWhisper = false, false
		if not option.disabled() then fail(scenario, "live with nothing said at all") end
		ns.db.profile.prompt.thankWhisper = true
		if option.disabled() then fail(scenario, "greyed with the whispered thank-you on") end
		speech.enabled = true
		option.set({ "nameWho" }, "known")
		if speech.nameWho ~= "known" then fail(scenario, "choosing it wrote " .. tostring(speech.nameWho)) end
		Mock.printed = {}
		ns.addon:HandleSlash("debug")
		if not table.concat(Mock.printed, "\n"):find("Say names of: Friends and guildmates", 1, true) then
			fail(scenario, "/manners debug does not say it")
		end
	end)
end
