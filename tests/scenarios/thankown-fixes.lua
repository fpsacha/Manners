-- My own thank-you lines (speech.thankOwn; Speech.lua, ns.OwnThankLine and
-- ns.ThankWhisper; GitHub issue 129): the whispered thank-you says one of the
-- player's own lines, with {name} and {buff}, instead of an In character line.
--
-- Every scenario name starts with "thankown-fix:" so a mutation can name the
-- one that has to catch it.

local dir, H = ...
local fail, load = H.fail, H.load
local strangers, freshPrompt = H.strangers, H.freshPrompt

local PEOPLE = { nameplate1 = { "Anna", "Aim" } }
local FORTITUDE = 10938

local function with(scenario, body)
	Mock.reset()
	Mock.nameplates = { "nameplate1" }
	local undo = strangers(PEOPLE)
	local sent = {}
	local real = rawget(_G, "SendChatMessage")
	rawset(_G, "SendChatMessage", function(text, kind, _, to) sent[#sent + 1] = { text, kind, to } end)
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		body(ns, sent)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	rawset(_G, "SendChatMessage", real)
	undo()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

do
	local scenario = "thankown-fix: nothing of its own is empty out of the box and says nothing"
	with(scenario, function(ns)
		if ns.defaults.profile.speech.thankOwn ~= "" then fail(scenario, "not empty by default") end
		if ns.OwnThankLine({ name = "Anna", key = FORTITUDE }) ~= nil then fail(scenario, "a line from nothing") end
	end)
end

do
	local scenario = "thankown-fix: a line takes their first name and the spell"
	with(scenario, function(ns)
		ns.db.profile.speech.thankOwn = "Thank you, {name}, for {buff}!"
		local line = ns.OwnThankLine({ name = "Anna-Realm", key = FORTITUDE })
		local spell = ns.SpellNameFor(FORTITUDE)
		if line ~= "Thank you, " .. ns.ShortName("Anna-Realm") .. ", for " .. tostring(spell) .. "!" then
			fail(scenario, "the line read " .. tostring(line))
		end
	end)
end

do
	local scenario = "thankown-fix: a line that needs the spell is left unsaid where it is not known"
	with(scenario, function(ns)
		ns.db.profile.speech.thankOwn = "Thanks for {buff}\nThanks, {name}"
		for _ = 1, 12 do
			local line = ns.OwnThankLine({ name = "Anna", key = "unknown" })
			if line == nil or line:find("{buff}", 1, true) or line:find("Thanks for", 1, true) then
				fail(scenario, "said " .. tostring(line))
				return
			end
		end
	end)
end

do
	local scenario = "thankown-fix: two lines never repeat back to back"
	with(scenario, function(ns)
		ns.db.profile.speech.thankOwn = "One\nTwo"
		local last
		for _ = 1, 20 do
			local line = ns.OwnThankLine({ name = "Anna", key = FORTITUDE })
			if line == last then fail(scenario, "said " .. tostring(line) .. " twice") return end
			last = line
		end
	end)
end

do
	local scenario = "thankown-fix: the whispered thank-you says the player's line to the giver"
	with(scenario, function(ns, sent)
		ns.db.profile.speech.thankOwn = "Bless you, {name}."
		local ok = ns.ThankWhisper({ name = "Anna Aim", key = FORTITUDE, inGroup = false }, nil)
		local got = sent[1]
		if not (ok == true and got and got[2] == "WHISPER" and got[1] == "Bless you, " .. ns.ShortName("Anna Aim") .. ".") then
			fail(scenario, "sent " .. (got and (tostring(got[2]) .. ": " .. tostring(got[1])) or "nothing") .. " (returned " .. tostring(ok) .. ")")
		end
	end)
end

do
	local scenario = "thankown-fix: a settings paste cannot replace active custom thanks"
	with(scenario, function(ns)
		local db = ns.db.profile
		db.prompt.thankWhisper = true
		db.speech.thankOwn = "Their line"
		local pasted = ns.ExportSettings()
		db.speech.thankOwn = "My line"
		local ok = ns.ImportSettings(pasted)
		if not ok or db.speech.thankOwn ~= "My line" then
			fail(scenario, "the pasted line replaced the active custom thanks with " .. tostring(db.speech.thankOwn))
		end
	end)
end

-- [second pass, 2]
do
	local scenario = "thankown-fix: a paste that keeps the thank-you lines says that, not that speaking is on"
	with(scenario, function(ns)
		local db = ns.db.profile
		db.prompt.thankWhisper = true
		db.speech.enabled = false
		db.speech.thankOwn = "Their line"
		local pasted = ns.ExportSettings()
		db.speech.thankOwn = "My line"
		local ok, message = ns.ImportSettings(pasted)
		message = tostring(message)
		if not ok then fail(scenario, "refused: " .. message) end
		if message:find("What you say when you buff", 1, true) then fail(scenario, "with speaking off it says " .. message) end
		if not message:find("thank-you lines you wrote stay", 1, true) then fail(scenario, "it does not say what was kept: " .. message) end
	end)
end
