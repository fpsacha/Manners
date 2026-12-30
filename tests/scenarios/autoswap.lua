-- A loading screen can end during a rename, a move or a colour edit. A
-- deferred arrival must also survive a reload while the switch is waiting.
local _, H = ...

local function session(s, body)
	local was = rawget(_G, "IsInInstance")
	local oldFocus = rawget(_G, "GetCurrentKeyBoardFocus")
	rawset(_G, "GetCurrentKeyBoardFocus", function() return Mock.focus end)
	local place = "none"
	rawset(_G, "IsInInstance", function() return place ~= "none", place end)
	local function login(sv)
		Mock.reset()
		Mock.class = "MAGE"
		Mock.sv = sv or { global = { setupSeen = true } }
		local ns = H.load(s)
		if not ns then return end
		H.freshPrompt(ns, s)
		local db = ns.db
		db.sv = Mock.sv
		db.GetCurrentProfile = function() return Mock.sv.profileName or "Default" end
		db.GetProfiles = function(_, names)
			for name in pairs(Mock.sv.profiles) do names[#names + 1] = name end
			return names
		end
		-- Only the active profile's rename needs these two library calls.
		db.CopyProfile = function(_, name)
			local source = Mock.sv.profiles[name]
			for key, value in pairs(source) do db.profile[key] = value end
			ns.addon:RefreshConfig("OnProfileCopied", db, name)
		end
		db.DeleteProfile = function(_, name)
			Mock.sv.profiles[name] = nil
			ns.addon:ProfileDeleted("OnProfileDeleted", db, name)
		end
		Mock.runTimers(5)
		return ns
	end
	local function arrive(where, seconds)
		place = where
		Mock.frameEvent("PLAYER_ENTERING_WORLD")
		Mock.runTimers(seconds or 2)
	end
	local function check(ns, wanted, reason)
		if ns.Profiles.Current() ~= wanted then
			H.fail(s, reason .. " left " .. tostring(ns.Profiles.Current()) .. " in use, wanted " .. wanted)
		end
		for _, e in ipairs(ns.errors or {}) do H.fail(s, tostring(e.where) .. ": " .. tostring(e.err)) end
	end
	local ok, err = pcall(function()
		local ns = login()
		if not ns then return end
		ns.db:SetProfile("Raid")
		ns.db:SetProfile("Mine")
		ns.db:SetProfile("Default")
		local controls = ns.optionsTable.args.profiles.args
		controls.autoEnabled.set(nil, true)
		controls.auto_raid.set(nil, "Raid")
		body(ns, arrive, check, login)
	end)
	rawset(_G, "IsInInstance", was)
	rawset(_G, "GetCurrentKeyBoardFocus", oldFocus)
	Mock.reset()
	if not ok then H.fail(s, tostring(err)) end
end

session("autoswap: a reload during a held switch retries the arrival", function(ns, arrive, check, login)
	Mock.inCombat = true
	arrive("raid")
	check(ns, "Default", "the fight")
	ns = login(Mock.sv)
	if not ns then return end
	arrive("raid")
	check(ns, "Raid", "the login")
end)

session("autoswap: a manual choice ends a held arrival across reload", function(ns, arrive, check, login)
	ns.pendingClick = {}
	arrive("raid")
	check(ns, "Default", "the unsettled press")
	ns.pendingClick = nil
	assert(ns.Profiles.Use("Mine"))
	ns = login(Mock.sv)
	if not ns then return end
	arrive("raid")
	check(ns, "Mine", "the manual choice")
	arrive("none")
	arrive("raid")
	check(ns, "Raid", "the next visit")
end)

session("autoswap: a rename during the settle does not cancel an arrival", function(ns, arrive, check)
	arrive("raid", 0.5)
	assert(ns.Profiles.Rename("Home"))
	check(ns, "Home", "the rename")
	Mock.runTimers(2)
	check(ns, "Raid", "the settle")
end)

session("autoswap: a rename leaves a held switch pending", function(ns, arrive, check)
	ns.OpenOptions("profiles", true)
	local ui = ns.WindowUI
	ui.Reveal("profiles.name")
	local box = ui.RowFor("profiles.name").box
	box:SetFocus()
	arrive("raid")
	check(ns, "Default", "typing")
	box:ClearFocus()
	assert(ns.Profiles.Rename("Home"))
	Mock.runTimers(1.1)
	check(ns, "Raid", "the pending switch")
end)

session("autoswap: reloading after a rename still retries the held arrival", function(ns, arrive, check, login)
	ns.pendingClick = {}
	arrive("raid")
	assert(ns.Profiles.Rename("Home"))
	ns = login(Mock.sv)
	if not ns then return end
	arrive("raid")
	check(ns, "Raid", "a rename followed by a reload")
end)

session("autoswap: moving the prompt holds the switch until lock", function(ns, arrive, check)
	assert(ns.PromptMove.Begin())
	arrive("raid")
	check(ns, "Default", "moving")
	ns.addon:HandleSlash("lock")
	Mock.runTimers(1.1)
	check(ns, "Raid", "done moving")
	-- A second rule for the same visit must wait for a new arrival.
	ns.optionsTable.args.profiles.args.auto_raid.set(nil, "Mine")
	arrive("raid")
	check(ns, "Raid", "another event after a settled switch")
end)

session("autoswap: a colour edit stays on the original profile", function(ns, arrive, check)
	ns.SetMenuView("full")
	ns.OpenOptions("appearance", true)
	ns.WindowUI.Reveal("appearance.fontColor")
	ns.WindowUI.RowFor("appearance.fontColor").hit:Click()
	assert(ns.WindowWidgets.PickerUp())
	arrive("raid")
	check(ns, "Default", "the colour picker")
	if ColorPickerFrame:IsShown() then Mock.closeColour(false) end
	Mock.runTimers(1.1)
	check(ns, "Raid", "closing the picker")
end)
