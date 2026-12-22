-- The third pass's "own" package: the core, your own buffs and the tables
-- (December 2026). Every name starts "third-own:" so that a mutation in
-- tests/mutations/third-own.py can name exactly one.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- ------------------------------------------------------ modules and profiles
do
	-- One character's folders at the game's own level: what is on, and a press.
	local function folders(states)
		return {
			GetAddOnEnableState = function(folder) return states[folder] or 0 end,
			EnableAddOn = function(folder) states[folder] = 2 end,
			DisableAddOn = function(folder) states[folder] = 0 end,
		}
	end
	local function away(scenario, other, check)
		Mock.reset()
		Mock.class = "MAGE"
		local states = { Manners_MyBuffs = 0, Manners_Services = 0, Manners_Combat = 0 }
		local realDB, realC = rawget(_G, "MannersDB"), rawget(_G, "C_AddOns")
		Mock.sv.profile = { optionalModulesMigrated = true, optionalCombatMigrated = true,
			optionalModulesMigratedCharacters = { ["Alice - Mockrealm"] = true },
			optionalCombatMigratedCharacters = { ["Alice - Mockrealm"] = true } }
		Mock.playerName = { "Alice", "Mockrealm" }
		Mock.sv.profiles = { Raid = other }
		rawset(_G, "MannersDB", { profiles = Mock.sv.profiles })
		rawset(_G, "C_AddOns", folders(states))
		local ns = load(scenario, true)
		if ns then
			drive(scenario, ns)
			ns.db.keys = { char = "Alice - Mockrealm" }
			ns.db.GetCurrentProfile = function() return Mock.sv.profileName or "Default" end
			ns.db:SetProfile("Raid")
			check(states, ns)
		end
		rawset(_G, "MannersDB", realDB)
		rawset(_G, "C_AddOns", realC)
		Mock.reset()
	end

	local kept = "third-own: a profile another character carried over leaves this one's modules as they are"
	away(kept, {
		optionalModulesMigrated = true, optionalCombatMigrated = true,
		optionalModulesMigratedCharacters = { ["Ann - Mockrealm"] = true },
		optionalCombatMigratedCharacters = { ["Ann - Mockrealm"] = true },
		sources = { self = true, asked = true, courtesyRefresh = true },
		prompt = { breakFree = true },
	}, function(states, ns)
		for folder, state in pairs(states) do
			if state ~= 0 then fail(kept, folder .. " was switched back on by a change of profile") end
		end
		-- Noted all the same: the next login on this profile must not do it either.
		local done = ns.db.profile.optionalModulesMigratedCharacters or {}
		if done["Alice - Mockrealm"] ~= true then fail(kept, "the character was not noted on the profile") end
	end)

	local old = "third-own: a profile from before the modules is still carried over when it is switched to"
	away(old, {
		sources = { self = true, asked = true, courtesyRefresh = true },
		prompt = { breakFree = true },
	}, function(states)
		for folder, state in pairs(states) do
			if state ~= 2 then fail(old, folder .. " stayed off for a profile that used it") end
		end
	end)
end

-- --------------------------------------------------------- the first login
do
	-- A new player's login in the client's order: the module chooser's window a
	-- second in, the greeting at two.
	local function login(scenario, setup)
		Mock.reset()
		Mock.sv = {}
		Mock.class = "MAGE"
		if setup then setup() end
		local ns = load(scenario)
		if not ns then return nil end
		drive(scenario, ns)
		ns.KeyNudge = nil
		Mock.frameEvent("PLAYER_ENTERING_WORLD", true, false)
		Mock.printed = {}
		H.withEmptyPrompt(function() Mock.runTimers(1) Mock.runTimers(1) end)
		return ns, table.concat(Mock.printed, "\n")
	end

	local function lines(text)
		return select(2, text:gsub("\n", "\n")) + 1
	end

	local short = "third-own: the first login says two lines while the window it opened is over the prompt"
	local ns, said = login(short)
	if ns and not ns.OptionsOpen() then
		fail(short, "SKIPPED -- the chooser's window did not open")
	elseif ns then
		if lines(said) ~= 2 or not said:find("one click buffs them back", 1, true)
			or not said:find("Close the window to see where the prompt will be", 1, true) then
			fail(short, "it said: " .. said)
		end
		-- And the second line is true: the sample waits behind the window, for as long
		-- as it is open, and is there once it is shut.
		Mock.advance(300)
		H.withEmptyPrompt(function() ns.addon:Tick() end)
		ns.CloseOptions()
		Mock.advance(10)
		H.withEmptyPrompt(function() ns.addon:Tick() end)
		if not (ns.Prompt:InTest() and ns.Prompt:GetButton():IsShown()) then
			fail(short, "nothing stands where the prompt will be once the window is shut")
		end
		-- It goes by itself, and nobody asked for it: not a word.
		Mock.printed = {}
		Mock.advance(20)
		H.withEmptyPrompt(function() ns.addon:Tick() end)
		if ns.Prompt:InTest() then fail(short, "the sample never went") end
		if #Mock.printed > 0 then
			fail(short, "the end of a sample nobody asked for was said: " .. table.concat(Mock.printed, " | "))
		end
	end

	-- The whole of it is one command away, and the command's own preview says when
	-- it starts and stops.
	local full = "third-own: /manners welcome still tells the whole of it"
	ns = login(full)
	if ns then
		Mock.printed = {}
		H.withEmptyPrompt(function() ns.addon:HandleSlash("welcome") end)
		said = table.concat(Mock.printed, "\n")
		if not (said:find("/manners macro", 1, true) and said:find("pretend name", 1, true)) then
			fail(full, "it said: " .. said)
		end
		ns.CloseOptions()
		Mock.printed = {}
		H.withEmptyPrompt(function() ns.addon:HandleSlash("test") end)
		if not table.concat(Mock.printed, "\n"):find("preview off", 1, true) then
			fail(full, "/manners test put the sample away without a word")
		end
		Mock.printed = {}
		H.withEmptyPrompt(function() ns.addon:HandleSlash("test") end)
		if not table.concat(Mock.printed, "\n"):find("preview on", 1, true) then
			fail(full, "/manners test did not say what it put up")
		end
		ns.Prompt:ExitTest(nil, true)
	end

	-- The login after it: the one line it always was, and the greeting no more.
	local later = "third-own: the login line is back on the login after the greeting"
	ns = login(later, function() Mock.sv.char = { welcomed = true } end)
	if ns then
		said = table.concat(Mock.printed, "\n")
		if not said:find("watching for buffs", 1, true) or said:find("one click buffs", 1, true) then
			fail(later, "it said: " .. said)
		end
	end

	-- A character with nothing learned: what is missing, as a sentence.
	local none = "third-own: a character with nothing learned is told so in a sentence"
	ns = login(none, function()
		Mock.class = "PRIEST"
		Mock.knownSpells = {}
		Mock.sv.char = { welcomed = true }
	end)
	if ns then
		said = table.concat(Mock.printed, "\n")
		if not said:find("nothing to offer for now: you have not learned a buff yet.", 1, true) then
			fail(none, "it said: " .. said)
		end
	end
	Mock.reset()
end
