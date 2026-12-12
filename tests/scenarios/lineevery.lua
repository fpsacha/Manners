-- How often I say a line (speech.lineEvery; Speech.lua, ns.LineTurn): a line with every
-- buff as before, or with one buff in two, three or five; the others are cast
-- without a word. The count moves only on presses that would have spoken
-- (Prompt/Press.lua, OnPostClick), is per session, and never touches an ask,
-- a thank-you press, the whispered thanks or /thank (issue 109).
--
-- Every scenario name starts with "lineevery:" so the mutations in
-- tests/mutations/lineevery.py can name the one that has to catch them.

local dir, H = ...
local fail, load = H.fail, H.load
local findOption = H.findOption

local MUNIN = "Munin Hugins"
local GCD = 61304

local function guarded(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

local function macro(ns)
	return ns.Prompt:GetButton():GetAttribute("macrotext1")
end

local function speaks(text)
	return text ~= nil and text:find("\n/say ", 1, true) ~= nil
end

local function flat(text)
	return (tostring(text):gsub("\n", " / "))
end

-- A session with Munin on a nameplate, owed a favour (an owed entry is not held
-- back by the minute's rest), and a line to say that always fits.
local function session(scenario, every)
	Mock.reset()
	local restore = H.strangers({ nameplate1 = { "Munin", "Hugins" } })
	local ns = load(scenario)
	if not ns then
		restore()
		return nil
	end
	H.freshPrompt(ns, scenario)
	local speech = ns.db.profile.speech
	speech.enabled = true
	speech.onlyWhenReturning = false
	speech.channel = "SAY"
	speech.phrases = "Thanks, {name}."
	if every then speech.lineEvery = every end
	ns.db.profile.filters.requireInRange = false
	H.owe(ns, MUNIN)
	ns.Prompt:InvalidateMacro()
	ns.addon:Tick()
	return ns, restore
end

-- One press, as the client delivers it, then everything a real pause between
-- two presses does: the parked press gone, Munin owed again, a scan.
local function press(ns)
	local ran = H.pressButton(ns)
	Mock.advance(1)
	H.clearClicks(ns)
	H.owe(ns, MUNIN)
	ns.addon:Tick()
	return ran
end

-- Presses `pattern` long: which of them carried a line, as a string of y and n.
local function walk(ns, count)
	local out = {}
	for i = 1, count do
		local ran = press(ns)
		out[i] = (ran and speaks(ran)) and "y" or "n"
		if not (ran and ran:find("/cast", 1, true)) then out[i] = "x" end
	end
	return table.concat(out)
end

-- ------------------------------------------------------------------- 1
do
	local scenario = "lineevery: a new profile says a line with every buff"
	local ns, restore = session(scenario)
	if ns then
		local has = ns.db.profile.speech.lineEvery
		if has ~= 1 then
			fail(scenario, "a new profile has " .. tostring(has) .. ", not 1")
		else
			for i = 1, 3 do
				local ran = press(ns)
				if not speaks(ran) then fail(scenario, ("press %d left the line out: %s"):format(i, flat(ran))) end
			end
		end
		guarded(scenario, ns)
		restore()
	end
end

-- ------------------------------------------------------------------- 2
do
	local scenario = "lineevery: one buff in two speaks on every other press"
	local ns, restore = session(scenario, 2)
	if ns then
		local want = { true, false, true, false, true }
		for i = 1, 5 do
			local ran = press(ns)
			if not (ran and ran:find("/cast", 1, true)) then
				fail(scenario, ("press %d cast nothing: %s"):format(i, flat(ran)))
			elseif speaks(ran) and not want[i] then
				fail(scenario, ("press %d said the line: %s"):format(i, flat(ran)))
			elseif not speaks(ran) and want[i] then
				fail(scenario, ("press %d left the line out: %s"):format(i, flat(ran)))
			end
		end
		guarded(scenario, ns)
		restore()
	end
end

-- ------------------------------------------------------------------- 3
do
	local scenario = "lineevery: one in three and one in five"
	for _, case in ipairs({ { 3, "ynnyn" }, { 5, "ynnnny" } }) do
		local ns, restore = session(scenario, case[1])
		if ns then
			local got = walk(ns, #case[2])
			if got ~= case[2] then
				fail(scenario, ("one in %d: the presses said %s, not %s (said the line / left it out)"):format(case[1], got, case[2]))
			end
			guarded(scenario, ns)
			restore()
		end
	end
end

-- ------------------------------------------------------------------- 4
do
	local scenario = "lineevery: a press with no line to say does not move the count"
	local ns, restore = session(scenario, 2)
	if ns then
		local first = press(ns)
		if not speaks(first) then
			fail(scenario, "SKIPPED -- the first press did not speak: " .. flat(first))
		else
			-- Out of reach: the cast goes, the line is not armed, nothing counts.
			Mock.inRange = false
			ns.addon:Tick()
			local out = press(ns)
			if speaks(out) then fail(scenario, "SKIPPED -- the press out of range spoke: " .. flat(out)) end
			Mock.inRange = true
			ns.addon:Tick()
			local held = press(ns)
			local turn = press(ns)
			if speaks(held) and not speaks(turn) then
				fail(scenario, "a press with no line to say moved the count: " .. flat(held))
			elseif speaks(held) or not speaks(turn) then
				fail(scenario, "after the press out of range the next was " .. (speaks(held) and "said" or "held")
					.. " and the one after " .. (speaks(turn) and "said" or "held"))
			end
		end
		guarded(scenario, ns)
		restore()
	end
end

-- ------------------------------------------------------------------- 5
do
	local scenario = "lineevery: a press the cooldown turned away does not move the count"
	local ns, restore = session(scenario, 2)
	if ns then
		local first = press(ns)
		if not speaks(first) then
			fail(scenario, "SKIPPED -- the first press did not speak: " .. flat(first))
		else
			-- The next press falls in the global cooldown: turned away, not filed.
			Mock.spellCooldowns = { [GCD] = { startTime = Mock.now, duration = 1.5, isActive = true } }
			ns.addon:SPELL_UPDATE_COOLDOWN()
			Mock.gcdOnCast = 1.5
			H.pressButton(ns)
			if ns.pendingClick then
				fail(scenario, "SKIPPED -- the press in the cooldown was filed")
			else
				Mock.spellCooldowns = nil
				Mock.gcdOnCast = nil
				Mock.advance(3)
				H.clearClicks(ns)
				ns.addon:SPELL_UPDATE_COOLDOWN()
				H.owe(ns, MUNIN)
				ns.addon:Tick()
				local held = press(ns)
				local turn = press(ns)
				if speaks(held) or not speaks(turn) then
					fail(scenario, "a press the cooldown turned away moved the count: the next presses were "
						.. (speaks(held) and "said" or "held") .. " then " .. (speaks(turn) and "said" or "held"))
				end
			end
		end
		guarded(scenario, ns)
		restore()
	end
end

-- ------------------------------------------------------------------- 6
do
	local scenario = "lineevery: the tooltip quotes no line on a held press"
	local ns, restore = session(scenario, 2)
	if ns then
		local function quoted()
			local entry = ns.Prompt.state.current
			return entry and table.concat(ns.Prompt:ClickSummary(entry), " / ") or ""
		end
		if not speaks(macro(ns)) then
			fail(scenario, "SKIPPED -- the turn did not speak: " .. flat(macro(ns)))
		elseif not quoted():find("Says:", 1, true) then
			fail(scenario, "the tooltip quotes no line on the turn: " .. quoted())
		else
			press(ns)
			if speaks(macro(ns)) then
				fail(scenario, "SKIPPED -- the held turn spoke: " .. flat(macro(ns)))
			elseif quoted():find("Says:", 1, true) then
				fail(scenario, "the tooltip quotes a line on a held press: " .. quoted())
			end
		end
		guarded(scenario, ns)
		restore()
	end
end

-- ------------------------------------------------------------------- 7
do
	local scenario = "lineevery: the bar macro's copy follows the turn"
	local ns, restore = session(scenario, 2)
	if ns then
		Mock.secureActions = true
		Mock.eventSink = ns.addon
		local S = ns.Prompt.state
		if not (S.barText and S.barText:find("\n/say ", 1, true)) then
			fail(scenario, "SKIPPED -- the bar copy does not speak on the turn: " .. flat(S.barText))
		else
			press(ns)
			if not S.barText then
				fail(scenario, "SKIPPED -- the held turn wrote no bar copy")
			elseif S.barText:find("/say", 1, true) then
				fail(scenario, "after a speaking press the bar copy still has the line: " .. flat(S.barText))
			else
				ns.CreateClickMacro()
				if not Mock.dropOnBar(2) then
					fail(scenario, "SKIPPED -- no macro on the bar")
				else
					Mock.pressBar(2)
					Mock.advance(1)
					H.clearClicks(ns)
					H.owe(ns, MUNIN)
					ns.addon:Tick()
					if not (S.barText and S.barText:find("\n/say ", 1, true)) then
						fail(scenario, "a bar press did not move the count: the next bar copy is "
							.. flat(S.barText))
					end
				end
			end
		end
		guarded(scenario, ns)
		restore()
	end
end

for _, change in ipairs({ "range", "target" }) do
	local scenario = "lineevery: In character on the bar follows a change of " .. change
	local ns, restore = session(scenario, 2)
	if ns then
		Mock.secureActions = true
		Mock.eventSink = ns.addon
		local speech = ns.db.profile.speech
		speech.presetChoice, speech.phrases = "incharacter", ns.PhraseSetText("incharacter")
		-- Let the setup press finish before writing the bar's copy.
		Mock.runTimers(0)
		ns.NoteLineTurn()
		ns.Prompt:InvalidateMacro()
		Mock.inRange = change ~= "range"
		ns.addon:Tick()
		ns.CreateClickMacro()
		if not Mock.dropOnBar(2) then fail(scenario, "no macro on the bar") end
		if change == "range" then
			Mock.advance(1)
			Mock.inRange = true
			ns.addon:Tick()
		else
			ns.addon:PLAYER_TARGET_CHANGED()
		end
		if speaks(ns.BarBodyNow()) then fail(scenario, "the silent turn spoke") end
		if not ns.Prompt.state.barHeld then fail(scenario, "the prompt missed the eligible turn") end
		Mock.pressBar(2)
		if not ns.LineTurn() then fail(scenario, "the bar skipped the count after a change of " .. change) end
		Mock.advance(1)
		H.clearClicks(ns)
		H.owe(ns, MUNIN)
		ns.addon:Tick()
		if not speaks(ns.BarBodyNow()) then fail(scenario, "no line after a change of " .. change) end
		guarded(scenario, ns)
		restore()
	end
end

-- ------------------------------------------------------------------- 8
do
	local scenario = "lineevery: the whispered thank-you and an ask are never held back"
	local ns, restore = session(scenario, 5)
	if ns then
		ns.NoteLineTurn()
		if ns.LineTurn() then fail(scenario, "SKIPPED -- the count is on a turn") end
		local sent, real = {}, rawget(_G, "SendChatMessage")
		rawset(_G, "SendChatMessage", function(text, kind, _, to)
			sent[#sent + 1] = { text = text, kind = kind, to = to }
		end)
		local a = ns.ThankWhisper({ name = MUNIN, inGroup = false }, nil)
		local b = ns.ThankWhisper({ name = MUNIN, inGroup = false }, nil)
		rawset(_G, "SendChatMessage", real)
		if not (a == true and b == true) then
			fail(scenario, "a whispered thank-you was held back: " .. tostring(a) .. ", " .. tostring(b))
		end
		guarded(scenario, ns)
		restore()
	end
	-- The ask, on a client with nothing to give, in the quiet world ask.lua uses.
	local QUIET = { IsResting = function() return false end,
		UnitAffectingCombat = function() return false end,
		UnitInRange = function() return true, true end,
		UnitIsVisible = function() return true end }
	local was = {}
	for name, value in pairs(QUIET) do was[name] = rawget(_G, name); rawset(_G, name, value) end
	Mock.reset()
	Mock.class = "WARRIOR"
	Mock.unitClass = "PRIEST"
	Mock.playerHeld = {}
	local restoreUnits = H.strangers({ nameplate1 = { "Anna", "Aim" } })
	local ns2 = load(scenario)
	if ns2 then
		H.freshPrompt(ns2, scenario)
		ns2.db.profile.sources.ask = true
		ns2.Ask.ARRIVE_SECONDS = 0
		ns2.db.profile.speech.lineEvery = 5
		ns2.NoteLineTurn()
		local seen = {}
		for i = 1, 1 do
			ns2.Prompt:Refresh()
			local ran = H.pressButton(ns2)
			seen[i] = ran
			Mock.advance(1)
			H.clearClicks(ns2)
			ns2.addon:Tick()
		end
		for i = 1, 1 do
			if not (type(seen[i]) == "string" and seen[i]:find("^/w Anna Aim ")) then
				fail(scenario, ("ask %d lost its line: %s"):format(i, flat(seen[i])))
			end
		end
		guarded(scenario, ns2)
	end
	for name in pairs(QUIET) do rawset(_G, name, was[name]) end
	restoreUnits()
end

-- ------------------------------------------------------------------- 9
do
	local scenario = "lineevery: an unknown value is repaired"
	local ns, restore = session(scenario)
	if ns then
		for _, bad in ipairs({ 4, "two", 0, 1.5 }) do
			ns.db.profile.speech.lineEvery = bad
			ns.ClampSettings()
			if ns.db.profile.speech.lineEvery ~= 1 then
				fail(scenario, "an unknown value was left as " .. tostring(ns.db.profile.speech.lineEvery)
					.. " (was " .. tostring(bad) .. ")")
			end
		end
		for _, good in ipairs({ 2, 3, 5 }) do
			ns.db.profile.speech.lineEvery = good
			ns.ClampSettings()
			if ns.db.profile.speech.lineEvery ~= good then
				fail(scenario, "a good value " .. good .. " was repaired to " .. tostring(ns.db.profile.speech.lineEvery))
			end
		end
		guarded(scenario, ns)
		restore()
	end
end

-- ------------------------------------------------------------------- 10
do
	local scenario = "lineevery: the choice on What I say"
	local ns, restore = session(scenario)
	if ns then
		local option = findOption(ns.optionsTable, "lineEvery")
		if not option then
			fail(scenario, "there is no lineEvery option")
		else
			for _, key in ipairs({ "1", "2", "3", "5" }) do
				if not option.values[key] then fail(scenario, "the choice has no value " .. key) end
			end
			option.set({ "lineEvery" }, "3")
			if ns.db.profile.speech.lineEvery ~= 3 then
				fail(scenario, "choosing 3 wrote " .. tostring(ns.db.profile.speech.lineEvery))
			end
			if option.get({ "lineEvery" }) ~= "3" then
				fail(scenario, "the choice reads " .. tostring(option.get({ "lineEvery" })) .. ", not 3")
			end
		end
		local found = nil
		for _, section in ipairs(ns.WindowLayout.pages.click.sections) do
			for _, item in ipairs(section.items) do
				if (type(item) == "table" and item[1] or item) == "click.lineEvery" then found = section.key end
			end
		end
		if found ~= "click.lines" then
			fail(scenario, "click.lineEvery is not placed in click.lines on What I say (found in " .. tostring(found) .. ")")
		end
		local parent = ns.WindowLayout.parents and ns.WindowLayout.parents["click.lineEvery"]
		if parent ~= "click.enabled" then
			fail(scenario, "the layout's parent for click.lineEvery is " .. tostring(parent))
		end
		guarded(scenario, ns)
		restore()
	end
end
