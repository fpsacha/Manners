-- Friendly nameplates off with passers-by on: Manners finds almost nobody
-- outside the group, and a player who never opens Who to buff never learned
-- it (a check-up from WoW Forever, 1.11.12). So the call to it is loud: Who to
-- buff's note is red and the page has a red dot (Options/Shared.lua,
-- Page.Warn), and Start here says the same under step 1 with the same button
-- (Options/Start.lua, startPlatesNote and startShowPlates), all from one
-- answer (Options/Who.lua, Page.PlatesWanted).
--
-- The setting is nameplateShowFriendlyPlayers on WoW Forever and
-- nameplateShowFriends on the Classic clients, so each scenario runs as both.
--
-- Called by scenarios.lua with the addon directory and its helpers. Every
-- scenario name starts with "plates-cta:" so the mutations in
-- tests/mutations/plates-cta.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local CASES = {
	{ label = "Forever", flavour = nil, cvar = "nameplateShowFriendlyPlayers" },
	{ label = "vanilla", flavour = "vanilla", cvar = "nameplateShowFriends" },
}

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- The client's settings as GetCVar and SetCVar see them, every SetCVar
-- written down; the client answers only the names in `values`.
local function cvars(values)
	local realGet, realSet = rawget(_G, "GetCVar"), rawget(_G, "SetCVar")
	local box = { values = values or {}, sets = {} }
	rawset(_G, "GetCVar", function(name) return box.values[name] end)
	rawset(_G, "SetCVar", function(name, value)
		box.sets[#box.sets + 1] = { name, value }
		box.values[name] = tostring(value)
	end)
	return box, function()
		rawset(_G, "GetCVar", realGet)
		rawset(_G, "SetCVar", realSet)
	end
end

local function session(scenario, case, plates, body)
	local box, restore = cvars({ [case.cvar] = plates })
	Mock.reset()
	if case.flavour then Mock.setFlavour(case.flavour) end
	local ns
	local ok, err = pcall(function()
		ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		-- Set up already: Quick setup's questions are not asking.
		ns.db.profile.firstRun = "answered"
		ns.db.profile.sources.strangers = true
		body(ns, box)
	end)
	if ns then pcall(ns.CloseOptions) end
	restore()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
	if ns then noErrors(scenario, ns) end
end

local function control(ns, tab, key)
	local t = ns.optionsTable and ns.optionsTable.args and ns.optionsTable.args[tab]
	return t and t.args and t.args[key]
end

local function shown(c)
	if not c then return "missing" end
	local hidden = c.hidden
	if type(hidden) == "function" then hidden = hidden({}) end
	return not hidden
end

local function text(c)
	local name = c and c.name
	if type(name) == "function" then name = name({}) end
	return tostring(name)
end

local function warn(ns)
	local fn = ns.OptionsPage.Warn and ns.OptionsPage.Warn.people
	if type(fn) ~= "function" then return "missing" end
	return fn()
end

-- ------------------------------------------------------------- Who to buff
for _, case in ipairs(CASES) do
	local scenario = "plates-cta: " .. case.label .. ": Who to buff has a red dot and a red note while the nameplates are off"
	session(scenario, case, "0", function(ns, box)
		if warn(ns) ~= true then fail(scenario, "passers-by on, nameplates off, and Who to buff has no red dot") end
		local note = control(ns, "who", "strangersPlatesNote")
		if shown(note) ~= true then fail(scenario, "the note under the passers-by switch is hidden") end
		if not text(note):find("|cffff8080", 1, true) then
			fail(scenario, "the note under the red dot is not red: " .. text(note))
		end
		box.values[case.cvar] = "1"
		if warn(ns) ~= false then fail(scenario, "the nameplates are on and Who to buff still has a red dot") end
		box.values[case.cvar] = "0"
		ns.db.profile.sources.strangers = false
		if warn(ns) ~= false then fail(scenario, "passers-by are off and Who to buff has a red dot for the nameplates") end
		if #box.sets > 0 then fail(scenario, "the setting was changed without a click") end
	end)
end

-- ------------------------------------------------------------- Start here
for _, case in ipairs(CASES) do
	local scenario = "plates-cta: " .. case.label .. ": Start here asks for the nameplates under step 1"
	session(scenario, case, "0", function(ns, box)
		local note = control(ns, "general", "startPlatesNote")
		local button = control(ns, "general", "startShowPlates")
		if shown(note) ~= true or shown(button) ~= true then
			fail(scenario, ("the note is %s and the button %s"):format(tostring(shown(note)), tostring(shown(button))))
			return
		end
		if not text(note):find("Turn on friendly nameplates so Manners can see passers-by", 1, true) then
			fail(scenario, "the note says " .. text(note))
		end
		if text(button) ~= "Show friendly nameplates" then fail(scenario, "the button reads " .. text(button)) end
		-- Drawn under step 1, in its section.
		local page, section = H.placedOn(ns, "general.startPlatesNote")
		local _, buttonSection = H.placedOn(ns, "general.startShowPlates")
		if page ~= "general" or not section or section.key ~= "general.lead" or buttonSection ~= section then
			fail(scenario, "the note and the button are not drawn in Home's opening section")
		end
		-- While Quick setup asks too, when a new player first opens the page,
		-- for a pick that offers to passers-by (tests/scenarios/par.lua).
		ns.db.profile.firstRun = "pending"
		ns.QuickSetup.SetFirstPick(ns.QuickSetup.WHO, "nearby")
		if shown(note) ~= true or shown(button) ~= true then fail(scenario, "hidden while Quick setup asks") end
		ns.db.profile.firstRun = "answered"
		-- The click: refused in a fight, the setting turned on out of one.
		Mock.inCombat = true
		button.func({})
		if #box.sets > 0 then fail(scenario, "the setting was changed in a fight") end
		Mock.inCombat = false
		button.func({})
		if #box.sets ~= 1 or box.sets[1][1] ~= case.cvar or tostring(box.sets[1][2]) ~= "1" then
			fail(scenario, ("the click made %d changes"):format(#box.sets))
		end
		if shown(note) ~= false or shown(button) ~= false then fail(scenario, "still asking with the nameplates on") end
		if warn(ns) ~= false then fail(scenario, "the red dot stayed with the nameplates on") end
	end)
end

-- Passers-by off: nothing to ask for.
do
	local scenario = "plates-cta: Start here says nothing with passers-by off"
	session(scenario, CASES[1], "0", function(ns)
		ns.db.profile.sources.strangers = false
		if shown(control(ns, "general", "startPlatesNote")) ~= false
			or shown(control(ns, "general", "startShowPlates")) ~= false then
			fail(scenario, "Start here asks for the nameplates with passers-by off")
		end
	end)
end

-- ------------------------------------------- Always Show Nameplates off
-- The game's second setting, nameplateShowAll, off from the start on retail:
-- the friendly nameplates are on, and show only in a fight, so out of one a
-- stranger still has no token (CurseForge, 21 December: "even after I turn
-- them on, it still doesn't work"). Every line says that instead of "off", and
-- the one button turns it on.
local ALWAYS = "nameplateShowAll"

local function sets(box)
	local out = {}
	for _, s in ipairs(box.sets) do out[#out + 1] = s[1] .. "=" .. tostring(s[2]) end
	table.sort(out)
	return table.concat(out, " ")
end

local function called(value)
	if type(value) == "function" then value = value({}) end
	return tostring(value)
end

for _, case in ipairs(CASES) do
	local scenario = "plates-cta: nameplates only in a fight: Start here says so (" .. case.label .. ")"
	session(scenario, case, "1", function(ns, box)
		local note = control(ns, "general", "startPlatesNote")
		local button = control(ns, "general", "startShowPlates")
		if shown(note) ~= false then fail(scenario, "SKIPPED -- the note shows before the setting is off") return end
		box.values[ALWAYS] = "0"
		if shown(note) ~= true or shown(button) ~= true or warn(ns) ~= true then
			fail(scenario, "nothing asks for them")
			return
		end
		for _, c in ipairs({ { "general", "startPlatesNote" }, { "who", "strangersPlatesNote" }, { "click", "platesNote" } }) do
			if not text(control(ns, c[1], c[2])):find("Your nameplates only show in a fight", 1, true) then
				fail(scenario, c[2] .. " says " .. text(control(ns, c[1], c[2])))
			end
		end
		for _, c in ipairs({ { "general", "startShowPlates" }, { "who", "strangersShowPlates" }, { "click", "showPlates" } }) do
			if text(control(ns, c[1], c[2])) ~= "Always show nameplates" then
				fail(scenario, c[2] .. " reads " .. text(control(ns, c[1], c[2])))
			end
		end
		-- In a fight they show, so there is nothing to ask for.
		Mock.inCombat = true
		if shown(note) ~= false then fail(scenario, "asked for in a fight, where they show") end
		button.func({})
		if #box.sets > 0 then fail(scenario, "changed in a fight: " .. sets(box)) end
		Mock.inCombat = false
		button.func({})
		if sets(box) ~= ALWAYS .. "=1" then fail(scenario, "the click set " .. sets(box)) end
		if shown(note) ~= false or shown(button) ~= false or warn(ns) ~= false then fail(scenario, "still asking after the click") end
	end)
end

for _, case in ipairs(CASES) do
	local scenario = "plates-cta: nameplates only in a fight: one click turns on both (" .. case.label .. ")"
	session(scenario, case, "0", function(ns, box)
		local button = control(ns, "general", "startShowPlates")
		if called(button.desc):find("enemy nameplates", 1, true) then fail(scenario, "the tooltip speaks of enemies with one setting off") end
		box.values[ALWAYS] = "0"
		if text(button) ~= "Show friendly nameplates" then fail(scenario, "the button reads " .. text(button)) end
		if not called(button.desc):find("enemy nameplates", 1, true) then
			fail(scenario, "the tooltip leaves out the enemy nameplates: " .. called(button.desc))
		end
		button.func({})
		if sets(box) ~= ALWAYS .. "=1 " .. case.cvar .. "=1" then fail(scenario, "the click set " .. sets(box)) end
		if ns.FriendlyPlatesOff() then fail(scenario, "still read as off after the click") end
	end)
end

do
	local scenario = "plates-cta: nameplates only in a fight: every line says so"
	local WORDS, BUTTON = "nameplates only show in a fight", "Always show nameplates"
	local function check(what, line)
		line = tostring(line)
		if not line:find(WORDS, 1, true) then fail(scenario, what .. " says " .. line) return end
		if not line:find(BUTTON, 1, true) then fail(scenario, what .. " does not name the button: " .. line) end
		if line:find("nameplates are off", 1, true) then fail(scenario, what .. " calls them off: " .. line) end
	end
	local function printed(needle)
		for _, line in ipairs(Mock.printed or {}) do
			if tostring(line):find(needle, 1, true) then return line end
		end
	end
	local restoreUnits = H.strangers({})
	session(scenario, CASES[1], "1", function(ns, box)
		box.values[ALWAYS] = "0"
		ns.db.profile.verbose = true
		local _, line = ns.LauncherState()
		if not tostring(line):find(WORDS, 1, true) then fail(scenario, "the launcher says " .. tostring(line)) end
		local tip = {}
		Mock.broker.OnTooltipShow({ AddLine = function(_, one) tip[#tip + 1] = tostring(one) end })
		check("the launcher's tooltip", table.concat(tip, "\n"))
		if ns.OptionsPage.FixOf("plates") ~= BUTTON then
			fail(scenario, "the fix button reads " .. tostring((ns.OptionsPage.FixOf("plates"))))
		end
		local facts = ns.OptionsPage.ClientFacts()
		local found
		for _, fact in ipairs(facts) do if fact[1] == "Friendly nameplates" then found = fact[2] end end
		if found ~= "on, but only in a fight" then fail(scenario, "the client facts say " .. tostring(found)) end
		-- A press on an empty prompt.
		ns.Prompt:ExitTest()
		H.clearClicks(ns)
		if ns.Prompt:GetButton():IsShown() then fail(scenario, "SKIPPED -- the prompt is up with nobody to offer") return end
		Mock.printed = {}
		H.pressButton(ns)
		check("an empty press", printed("nobody to buff right now"))
		-- A line held back from a stranger no token reaches.
		ns.db.profile.speech.enabled = true
		ns.db.profile.speech.onlyWhenReturning = false
		ns.db.profile.speech.channel = "SAY"
		Mock.printed = {}
		ns.NoteTokenlessHold({ name = "Munin Hugins", reason = "owed" })
		check("a held line", printed("a line was left out"))
		-- The greeting.
		Mock.printed = {}
		ns.addon:HandleSlash("welcome")
		check("the greeting", printed("cannot see who passes by"))
	end)
	restoreUnits()
end

do
	local scenario = "plates-cta: nameplates only in a fight: the strip's button changes its name"
	session(scenario, CASES[1], "0", function(ns, box)
		ns.OpenOptions("when")
		local button = ns.WindowUI.strip.plates
		if not (button and button:IsShown()) then fail(scenario, "SKIPPED -- no button on the strip") return end
		if button.label:GetText() ~= "Show friendly nameplates" then fail(scenario, "it first reads " .. tostring(button.label:GetText())) end
		box.values[CASES[1].cvar], box.values[ALWAYS] = "1", "0"
		ns.RefreshOptionsDisplay()
		if not button:IsShown() then fail(scenario, "the button went with nameplates only in a fight") return end
		if button.label:GetText() ~= "Always show nameplates" then fail(scenario, "it reads " .. tostring(button.label:GetText())) end
		button:GetScript("OnClick")(button, "LeftButton")
		if sets(box) ~= ALWAYS .. "=1" then fail(scenario, "the click set " .. sets(box)) end
	end)
end
Mock.reset()
