-- The third pass over the suites themselves: what the shared helpers of
-- tests/scenarios.lua promise the files that lean on them, and what a report
-- says of the combat prompt.
--
-- Every name starts with "third-suite:" so the mutations in
-- tests/mutations/third-suite.py can name exactly one.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- H.looks() is what a file loops over to hold every look to something: a look
-- it left out would be in no check at all, and nothing would say so.
do
	local scenario = "third-suite: every look the picker offers is on the list the checks share"
	Mock.reset()
	local ns = load(scenario)
	if ns then
		local listed, n = {}, 0
		for _, key in ipairs(H.looks()) do
			if listed[key] then fail(scenario, key .. " is listed twice") end
			listed[key] = true
		end
		for key in pairs((ns.Looks.Choices())) do
			n = n + 1
			if not listed[key] then fail(scenario, key .. " is not on it") end
			listed[key] = nil
		end
		for key in pairs(listed) do fail(scenario, key .. " is on it and is no look the picker offers") end
		if n < 3 then fail(scenario, "SKIPPED -- the picker offers no looks") end
	end
	Mock.reset()
end

-- The combat prompt is what players report most: Mark this moment, the line a
-- fight ends with and /manners selftest each speak of it. The three functions
-- were there with nobody calling them.
do
	local FIRE, KEY = 588, "own_innerfire"
	-- One priest who knows Inner Fire, its card switched on or not.
	local function with(scenario, on, body)
		Mock.reset()
		Mock.setFlavour("camelot")
		Mock.class = "PRIEST"
		Mock.knownSpells = { [FIRE] = true }
		Mock.secureActions = true
		local ns = load(scenario)
		if ns then
			drive(scenario, ns)
			ns.Guard("probe combat actions", ns.ProbeCapabilities)
			if not (ns.caps.moments and ns.caps.moments.byKey[KEY]) then
				fail(scenario, "SKIPPED -- a priest who knows Inner Fire is not offered its card")
			else
				ns.db.profile.moments[KEY] = on
				ns.Moments:Refresh()
				local ok, err = pcall(body, ns)
				if not ok then fail(scenario, "threw: " .. tostring(err)) end
				for _, e in ipairs(ns.errors or {}) do
					fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
				end
			end
		end
		Mock.inCombat = false
		Mock.reset()
	end
	local function trail(ns, kind)
		local out = {}
		for _, t in ipairs(ns.db.char.trail or {}) do
			if t.kind == kind then out[#out + 1] = t.text end
		end
		return table.concat(out, "\n")
	end
	local function fight(ns)
		ns.addon:PLAYER_REGEN_DISABLED()
		Mock.inCombat = true
		Mock.frameEvent("PLAYER_REGEN_DISABLED")
		Mock.advance(0.2)
		Mock.runTimers(0)
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
		Mock.frameEvent("PLAYER_REGEN_ENABLED")
	end
	local function check(ns)
		local out = {}
		for _, r in ipairs(ns.Selftest.Run()) do
			if r.id == "fight.moments" then out[#out + 1] = r.status .. " " .. tostring(r.value) end
		end
		return table.concat(out, "\n")
	end

	local scenario = "third-suite: a mark says of each combat button whether it is lit"
	with(scenario, true, function(ns)
		ns.MarkMoment()
		if not trail(ns, "MARK"):find("moment " .. KEY .. " ", 1, true) then
			fail(scenario, "the mark says nothing of it: " .. trail(ns, "MARK"))
		end
	end)

	scenario = "third-suite: a fight's end says what each combat button saw"
	with(scenario, true, function(ns)
		fight(ns)
		if not trail(ns, "fight"):find("fight summary, combat prompt: " .. KEY, 1, true) then
			fail(scenario, "the summary says nothing of it: " .. trail(ns, "fight"))
		end
	end)
	with(scenario, false, function(ns)
		fight(ns)
		if trail(ns, "fight"):find("combat prompt:", 1, true) then
			fail(scenario, "with none switched on it still writes a line: " .. trail(ns, "fight"))
		end
	end)

	scenario = "third-suite: the self-test goes over the combat prompt's buttons"
	with(scenario, true, function(ns)
		local said = check(ns)
		if not said:find("PASS " .. KEY .. ": button made, header peace", 1, true) then
			fail(scenario, "nothing of the button switched on: " .. said)
		end
		if not said:find("%d not learned or switched off") then fail(scenario, "the rest are not counted: " .. said) end
		if said:find(": not learned", 1, true) or said:find(": switched off", 1, true) then
			fail(scenario, "the rows there is nothing to say of are listed: " .. said)
		end
	end)
	with(scenario, false, function(ns)
		local said = check(ns)
		if said:find(KEY, 1, true) or said:find("WARN", 1, true) then fail(scenario, "a button switched off is listed: " .. said) end
	end)
end

-- H.full() writes a person as the client does: with "Anna Aim" on Classic Era a
-- scenario about anybody at all was red for the name alone, and written down so.
do
	local scenario = "third-suite: a person has one name off WoW Forever"
	local ns = load(scenario)
	for flavour, want in pairs({ camelot = "Anna Aim", vanilla = "Anna", tbc = "Anna", mists = "Anna", mainline = "Anna" }) do
		Mock.reset()
		Mock.setFlavour(flavour)
		if ns and H.full("Anna Aim") ~= want then
			fail(scenario, ("%s on %s, not %s"):format(tostring(H.full("Anna Aim")), flavour, want))
		end
	end
	Mock.reset()
end
