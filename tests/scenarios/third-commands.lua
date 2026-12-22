-- The third pass of 21 to 23 December over the slash commands, the greeting,
-- the settings strings (Commands.lua), the profiles (AutoProfile.lua) and the
-- module host (Modules.lua). Every scenario name starts with "third-commands:"
-- so the mutations in tests/mutations/third-commands.py can name the one that
-- has to catch them.

local dir, H = ...
local fail, load = H.fail, H.load

local function said() return table.concat(Mock.printed or {}, "\n") end

-- `body` with some globals swapped for the time of it, nil taking one away.
local GONE = {}
local function swapped(scenario, globals, body)
	local saved = {}
	for name, value in pairs(globals) do
		saved[name] = rawget(_G, name)
		if saved[name] == nil then saved[name] = GONE end
		rawset(_G, name, value ~= GONE and value or nil)
	end
	local ok, err = pcall(body)
	for name, value in pairs(saved) do rawset(_G, name, value ~= GONE and value or nil) end
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

---------------------------------------------------------------------------
-- profiles
---------------------------------------------------------------------------

-- The library's calls the mock's database lacks, as far as these scenarios go:
-- the names, who uses what, a copy into the profile in use, a delete and a
-- reset.
local ME = Mock.character .. " - Mockrealm"
local function account(ns, scenario)
	H.freshPrompt(ns, scenario)
	local db, sv = ns.db, Mock.sv
	local function copy(from)
		local out = {}
		for k, v in pairs(from) do out[k] = type(v) == "table" and copy(v) or v end
		return out
	end
	local function current() return sv.profileName or "Default" end
	sv.profiles, sv.profileKeys = sv.profiles or {}, { [ME] = current() }
	sv.global = sv.global or {}
	db.sv, db.keys, db.global = sv, { char = ME }, db.global or sv.global
	db.GetCurrentProfile = function() return current() end
	db.GetProfiles = function(_, out)
		for name in pairs(sv.profiles) do out[#out + 1] = name end
		return out, #out
	end
	local set = db.SetProfile
	db.SetProfile = function(self, name)
		set(self, name)
		sv.profileKeys[ME] = name
	end
	local defaults = copy(ns.defaults.profile)
	local function fire(event)
		local cb = Mock.dbCallbacks[event]
		if cb then cb.target[cb.method](cb.target, event, db) end
	end
	-- Both empty the profile first, as the library does.
	db.CopyProfile = function(self, name)
		local from = copy(sv.profiles[name])
		for k in pairs(self.profile) do self.profile[k] = nil end
		for k, v in pairs(copy(defaults)) do self.profile[k] = v end
		for k, v in pairs(from) do self.profile[k] = v end
		fire("OnProfileCopied")
	end
	db.ResetProfile = function(self)
		for k in pairs(self.profile) do self.profile[k] = nil end
		for k, v in pairs(copy(defaults)) do self.profile[k] = v end
		fire("OnProfileReset")
	end
	db.DeleteProfile = function(_, name)
		sv.profiles[name] = nil
		for key, profile in pairs(sv.profileKeys) do
			if profile == name then sv.profileKeys[key] = nil end
		end
	end
	return sv
end

do
	local scenario = "third-commands: a profile one other character is on says '1 character', not '1 characters'"
	swapped(scenario, {}, function()
		local ns = load(scenario)
		if not ns then return end
		local sv = account(ns, scenario)
		ns.db:SetProfile("Raid")
		ns.db:SetProfile("Default")
		sv.profileKeys["Bob - Mockrealm"] = "Raid"
		local text = ns.Profiles.Overview()
		if not text:find("1 character: Bob.", 1, true) then fail(scenario, "the overview reads: " .. text) end
	end)
end

do
	local scenario = "third-commands: deleting Default says its characters start again, and never that they go to Default"
	swapped(scenario, {}, function()
		local ns = load(scenario)
		if not ns then return end
		local sv = account(ns, scenario)
		ns.db:SetProfile("Raid")
		sv.profiles.Default = sv.profiles.Default or {}
		sv.profileKeys["Cy - Mockrealm"] = "Default"
		local ask = ns.Profiles.DeleteQuestion("Default")
		if ask:find("go to the Default", 1, true) or not (ask:find("every setting at its default", 1, true) and ask:find("Cy", 1, true)) then
			fail(scenario, "the question reads: " .. ask)
		end
		sv.profileKeys["Bob - Mockrealm"] = "Raid"
		if not ns.Profiles.DeleteQuestion("Raid"):find("go to the Default profile: ", 1, true) then
			fail(scenario, "the question for another profile lost its own words")
		end
	end)
end

do
	local scenario = "third-commands: Default renamed is still the profile new characters start on"
	swapped(scenario, {}, function()
		local ns = load(scenario)
		if not ns then return end
		account(ns, scenario)
		local P = ns.Profiles
		if P.StartProfile() ~= "Default" then fail(scenario, "SETUP: new characters do not start on Default") end
		if not P.Rename("Main") then fail(scenario, "SETUP: Default was not renamed") end
		if P.StartProfile() ~= "Main" then
			fail(scenario, "after the rename new characters start on " .. tostring(P.StartProfile()))
		end
		if not P.Overview():find("New characters start here.", 1, true) then fail(scenario, "the overview does not say so") end
		if not P.Undo() then fail(scenario, "SETUP: the rename was not taken back") end
		if P.StartProfile() ~= "Default" or ns.db.global.newCharacters ~= nil then
			fail(scenario, "Undo left new characters on " .. tostring(ns.db.global.newCharacters))
		end
		-- Another profile renamed leaves them where they are.
		ns.db:SetProfile("Raid")
		ns.db:SetProfile("Default")
		P.Rename("Raiding", "Raid")
		if ns.db.global.newCharacters ~= nil then fail(scenario, "a rename of another profile moved where new characters start") end
	end)
end

-- WoW Forever: the library keys a character "Name Surname", and its realm has
-- no name.
do
	local scenario = "third-commands: on a client of regional names a first login starts on the chosen profile, under the library's key"
	local function login(sv)
		swapped(scenario, {
			MannersDB = sv,
			RegionalUniqueNamesEnabled = function() return true end,
			UnitNameUnmodified = function() return "Anna", "Aster" end,
			GetRealmName = function() return "" end,
		}, function()
			local ns = load(scenario)
			if not ns then return end
			ns.addon:OnInitialize()
			for _, e in ipairs(ns.errors or {}) do fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err)) end
		end)
		return sv.profileKeys
	end
	local function file(keys, char)
		return { profileKeys = keys, char = char, profiles = { Default = {}, Healer = { verbose = false } },
			global = { newCharacters = "Healer" } }
	end
	local keys = login(file({ ["Bea Birch"] = "Default" }))
	if keys["Anna Aster"] ~= "Healer" then fail(scenario, "a new character starts on " .. tostring(keys["Anna Aster"])) end
	if keys["Anna - "] ~= nil then fail(scenario, "a character that does not exist was written into the file") end
	if keys["Bea Birch"] ~= "Default" then fail(scenario, "another character was moved") end
	-- One that has played keeps its profile, and what earlier versions wrote
	-- goes, but for a key with settings of its own.
	keys = login(file({ ["Anna Aster"] = "Default", ["Anna - "] = "Healer", ["Bea - "] = "Healer", ["Cy - "] = "Healer" },
		{ ["Cy - "] = { welcomed = true }, ["Anna Aster"] = {} }))
	if keys["Anna Aster"] ~= "Default" then fail(scenario, "a character that logged in before was moved to " .. tostring(keys["Anna Aster"])) end
	if keys["Anna - "] ~= nil or keys["Bea - "] ~= nil then fail(scenario, "the characters that never were are still in the file") end
	if keys["Cy - "] ~= "Healer" then fail(scenario, "a key with settings of its own was taken away") end
end

---------------------------------------------------------------------------
-- the module host
---------------------------------------------------------------------------

do
	local scenario = "third-commands: a profile reset or copied into leaves the modules of its other characters as they are"
	local on = {}
	swapped(scenario, {
		C_AddOns = {
			GetAddOnEnableState = function(folder) return on[folder] and 2 or 0 end,
			EnableAddOn = function(folder) on[folder] = true end,
			DisableAddOn = function(folder) on[folder] = nil end,
		},
	}, function()
		local ns = load(scenario, true)
		if not ns then return end
		local sv = account(ns, scenario)
		local P = ns.Profiles
		-- Beth's login on this profile, which was here before.
		local function beth(when)
			on = {}
			ns.db.keys = { char = "Beth - Mockrealm" }
			MannersAPI:MigrateOptionalModules(true)
			if on.Manners_MyBuffs then fail(scenario, when .. " Beth's login switched My own buffs on") end
			ns.db.keys = { char = ME }
		end
		sv.profileKeys["Beth - Mockrealm"] = "Default"
		on = {}
		ns.db.keys = { char = "Beth - Mockrealm" }
		MannersAPI:MigrateOptionalModules(true)
		if not on.Manners_MyBuffs then fail(scenario, "SETUP: Beth was never carried over") end
		ns.db.keys = { char = ME }
		if not P.Reset() then fail(scenario, "SETUP: the profile was not reset") end
		beth("after a reset")
		ns.db:SetProfile("Raid")
		ns.db:SetProfile("Default")
		if not P.CopyFrom("Raid") then fail(scenario, "SETUP: nothing was copied") end
		beth("after a copy into the profile")
	end)
end

---------------------------------------------------------------------------
-- the slash commands
---------------------------------------------------------------------------

do
	local scenario = "third-commands: on and off after quiet, verbose, restore and clicks mean what they say"
	swapped(scenario, {}, function()
		local ns = load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		local p = ns.db.profile
		for _, case in ipairs({
			{ "quiet", function() return p.silentChat == true end },
			{ "verbose", function() return p.verbose == true end },
			{ "restore", function() return p.filters.restoreTarget == true end },
			{ "clicks", function() return p.debugClicks == true end },
		}) do
			local word, now = case[1], case[2]
			for _, step in ipairs({ { "on", true }, { "ON", true }, { "off", false }, { "off", false }, { "", true }, { "", false } }) do
				ns.addon:HandleSlash(word .. " " .. step[1])
				if now() ~= step[2] then
					fail(scenario, ("/manners %s %s left it %s"):format(word, step[1], now() and "on" or "off"))
				end
			end
		end
	end)
end

do
	local scenario = "third-commands: /manners debug says what holds the prompt for a class with nothing for others too"
	swapped(scenario, { IsMounted = function() return true end }, function()
		Mock.class = "ROGUE"
		local ns = load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		local p = ns.db.profile
		p.filters.hideMounted = true
		p.prompt.locked = false
		ns.StartSnooze(30)
		ns.tryMacro = "/dance"
		Mock.printed = {}
		ns.addon:HandleSlash("debug")
		local text = said()
		if ns.caps.hasClassBuffs or not text:find(ns.NO_CLASS_BUFFS, 1, true) then fail(scenario, "SETUP: the rogue has buffs for others") end
		for _, part in ipairs({ "prompt is UNLOCKED", "snoozed", "mounted|r", "/manners try is armed" }) do
			if not text:find(part, 1, true) then fail(scenario, ("it never says %q"):format(part)) end
		end
	end)
end

do
	local scenario = "third-commands: /manners debug says of the last thank what the game showed for it, not the call's own answer"
	for _, case in ipairs({
		{ "nothing in chat", nil, "nothing showed in the game's chat" },
		{ "a line kept from addons", "secret", "the game has not said whether it went out" },
	}) do
		swapped(scenario, {}, function()
			local ns = load(scenario)
			if not ns then return end
			H.freshPrompt(ns, scenario)
			ns.thankLog.thanked = { name = "Bo", at = GetTime(), echo = ns.WatchThankEcho("Bo", "THANK") }
			if case[2] then Mock.frameEvent("CHAT_MSG_TEXT_EMOTE", Mock.SECRET, Mock.SECRET) end
			Mock.runTimers(3.5)
			Mock.printed = {}
			ns.addon:HandleSlash("debug")
			if not said():find(case[3], 1, true) then fail(scenario, case[1] .. ": " .. (said():match("last thanked[^\n]*") or "no line")) end
		end)
	end
end

do
	local scenario = "third-commands: the help writes every | of a command so that chat shows it"
	swapped(scenario, {}, function()
		local ns = load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		for _, word in ipairs({ "help", "dev" }) do
			Mock.printed = {}
			ns.addon:HandleSlash(word)
			-- With the colours and the doubled ones out, a | left is an escape.
			local bare = said():gsub("||", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r  ", "")
			for line in bare:gmatch("[^\n]*/manners[^\n]*") do
				if line:match("^%s*/manners [^|]*|") then fail(scenario, word .. ": " .. line) end
			end
		end
	end)
end

---------------------------------------------------------------------------
-- settings strings
---------------------------------------------------------------------------

-- A string as another version of Manners would sign it.
local function signed(body)
	local h, text = 0, "MNR1:" .. body
	for i = 1, #text do h = (h * 31 + text:byte(i)) % 16777213 end
	return ("%s:%06x"):format(text, h)
end

-- What a table holds, sorted, as one line; an empty table inside it is left out.
local function flat(t, path)
	local out = {}
	for k, v in pairs(type(t) == "table" and t or {}) do
		local at = (path or "") .. tostring(k)
		if type(v) ~= "table" then
			out[#out + 1] = at .. "=" .. tostring(v)
		elseif next(v) == nil and k == "scopes" then
			out[#out + 1] = at .. "={}"
		else
			local inner = flat(v, at .. ".")
			if inner ~= "" then out[#out + 1] = inner end
		end
	end
	table.sort(out)
	return table.concat(out, " ")
end

do
	local scenario = "third-commands: a settings string carries what was chosen on Services, and its undo puts it back"
	swapped(scenario, {}, function()
		local ns = load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		local p = ns.db.profile
		local plain = ns.ExportSettings()
		if plain:find("services", 1, true) then fail(scenario, "an untouched profile names Services: " .. plain) end
		p.services = {
			water = { enabled = true, combat = "ignore", where = "outside", matching = "strict" },
			portal = { enabled = false, destinations = { [11417] = false, [32266] = false }, scopes = { group = true } },
			-- All three boxes taken away: nobody may ask.
			healthstone = { scopes = {} },
		}
		local chosen = flat(p.services)
		local text = ns.ExportSettings()
		p.services = { food = { enabled = true } }
		local old = flat(p.services)
		local ok, message = ns.ImportSettings(text)
		if not ok then fail(scenario, "the string was refused: " .. tostring(message)) return end
		if flat(p.services) ~= chosen then
			fail(scenario, ("%s arrived as %s"):format(chosen, flat(p.services)))
		end
		if type(p.services.portal.scopes) ~= "table" or p.services.water.scopes ~= nil then
			fail(scenario, "who may ask arrived changed")
		end
		ns.UndoImport()
		if flat(p.services) ~= old then fail(scenario, ("undo left %s, not %s"):format(flat(p.services), old)) end
		-- A string of an untouched profile takes them away, making no table.
		p.services = nil
		ns.ImportSettings(plain)
		if p.services ~= nil then fail(scenario, "a string that names no service made a table for them") end
		-- A word that is none of the choices is refused, as a wrong value is.
		if ns.ParseSettings(signed("services.water.combat=sideways")) then fail(scenario, "a choice there is not was taken") end
		if ns.ParseSettings(signed("services.portal.destinations=11417,x")) then fail(scenario, "a destination that is no number was taken") end
	end)
end

do
	local scenario = "third-commands: a string from an older release says nothing of a newer one, and its enemy switch is carried over"
	swapped(scenario, {}, function()
		local ns = load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		for _, name in ipairs({ "prompt.hideInCombat", "prompt.dimInCombat", "prompt.fightKeyOn", "prompt.fightKeySpell",
			"milestones.enabled", "milestones.toast", "milestones.sound", "buff.swimOnly", "ownBuffs.leave.food12217",
			"ownBuffs.foeOnly" }) do
			local parsed = ns.ParseSettings(signed(name .. "=1"))
			if not parsed or parsed.unknown ~= 0 or parsed.count ~= 0 then
				fail(scenario, name .. (parsed and " reads as a newer version's setting" or " is refused"))
			end
		end
		local own = ns.db.profile.ownBuffs
		local ok, message = ns.ImportSettings(signed("ownBuffs.foeOnly=0"))
		if not ok or own.dampenFoe ~= false or own.amplifyFoe ~= false or own.barrierFoe ~= false then
			fail(scenario, "Only when an enemy is near, off in the string, is on: " .. tostring(message))
		end
		if tostring(message):find("newer version", 1, true) then fail(scenario, "it says: " .. message) end
		-- One that is really newer is still told.
		local parsed = ns.ParseSettings(signed("prompt.fromNextYear=1"))
		if not parsed or parsed.unknown ~= 1 then fail(scenario, "a newer version's setting is not counted") end
	end)
end
