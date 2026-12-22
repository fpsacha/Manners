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
