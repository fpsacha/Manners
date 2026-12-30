-- Optional folders are chosen per character. Profile switches and callbacks
-- can happen while a chooser, a migration or another callback is outstanding.
local _, H = ...

local function check(name, body)
	local scenario = "modcycle: " .. name
	Mock.reset()
	local original = rawget(_G, "C_AddOns")
	local ns = H.load(scenario, true)
	if not ns then return end
	H.drive(scenario, ns)
	local function fail(why) H.fail(scenario, why) end
	local ok, err = pcall(body, ns, MannersAPI, fail)
	rawset(_G, "C_AddOns", original)
	if not ok then fail(tostring(err)) end
	for _, e in ipairs(ns.errors or {}) do fail("guarded " .. tostring(e.where) .. " " .. tostring(e.err)) end
	Mock.reset()
end

check("a seen profile never inherits the open chooser", function(ns, api, fail)
	local db = ns.db
	db.global.setupSeen = true
	db.profile.moduleWelcome1125 = true
	db:SetProfile("New")
	ns.OpenOptions = function() end
	Mock.runTimers(1.1)
	if not api:ModuleWelcomeOpen() then fail("the new profile had no chooser") return end
	db:SetProfile("Default")
	if api:ModuleWelcomeOpen() then fail("the old chooser is on the new profile with no working Done button") end
	if api:DismissModuleWelcome() then fail("Done acted on someone else's notice") end
	db:SetProfile("New")
	if api:ModuleWelcomeOpen() then fail("returning to a profile reopened its notice") end
end)

check("a retry never dismisses an already visible chooser", function(ns, api, fail)
	ns.db.global.setupSeen = true
	local opened = 0
	ns.OpenOptions = function() opened = opened + 1 end
	Mock.frameEvent("PLAYER_ENTERING_WORLD", true, false)
	-- The fight ends before the login timer. The retry presents it first.
	Mock.frameEvent("PLAYER_REGEN_ENABLED")
	if not api:ModuleWelcomeOpen() then fail("the retry never opened the notice") return end
	Mock.runTimers(1.1)
	if opened ~= 1 or not api:ModuleWelcomeOpen() then fail("the login timer displaced the notice") end
	Mock.frameEvent("PLAYER_ENTERING_WORLD", false, false)
	if not api:DismissModuleWelcome() then fail("Done no longer works after a zone change") end
	if api:ModuleWelcomeOpen() or api:DismissModuleWelcome() then fail("the notice was not dismissed exactly once") end
end)

check("a listener can leave while a module event is being delivered", function(ns, api, fail)
	local owner, log = {}, {}
	local function later() log[#log + 1] = "later" end
	local function once(self)
		log[#log + 1] = "once"
		api:UnregisterCallback("modcycle", once, self)
		api:RegisterCallback("modcycle", later)
	end
	local function nextOne() log[#log + 1] = "next" end
	api:RegisterCallback("modcycle", once, owner)
	api:RegisterCallback("modcycle", nextOne)
	api:Fire("modcycle")
	if table.concat(log, ",") ~= "once,next" then fail("the first event went to " .. table.concat(log, ",")) end
	api:Fire("modcycle")
	if table.concat(log, ",") ~= "once,next,next,later" then fail("two events went to " .. table.concat(log, ",")) end
	api:UnregisterCallback("modcycle", later)
	api:UnregisterCallback("modcycle", nextOne)
	if api:Listening("modcycle") then fail("the last listener never left") end
end)

check("a removed listener is skipped without losing the next one", function(ns, api, fail)
	local called = 0
	local function gone() fail("called the removed listener") end
	api:RegisterCallback("modcycle", function() api:UnregisterCallback("modcycle", gone) end)
	api:RegisterCallback("modcycle", gone)
	api:RegisterCallback("modcycle", function() called = called + 1 end)
	api:Fire("modcycle")
	if called ~= 1 then fail("missed the remaining listener") end
end)

for _, pair in ipairs({ { "mybuffs", "MyBuffs", "Services" }, { "services", "Services", "MyBuffs" } }) do
	check("a missing folder never re-enables " .. pair[1], function(ns, api, fail)
		local ready, absent = "Manners_" .. pair[2], "Manners_" .. pair[3]
		local missing, states = absent, {}
		rawset(_G, "C_AddOns", {
			DoesAddOnExist = function(folder) return folder ~= missing end,
			GetAddOnEnableState = function(folder) return states[folder] or 0 end,
			EnableAddOn = function(folder) states[folder] = 2 end,
			DisableAddOn = function(folder) states[folder] = 0 end,
		})
		local p = ns.db.profile
		ns.db.keys = { char = "Anna - Home" }
		p.sources.self, p.sources.asked, p.sources.courtesyRefresh = true, true, true
		api:MigrateOptionalModules(true)
		if states[ready] ~= 2 or states[absent] then fail("the first migration chose the wrong folders") return end
		if not api:CancelModuleChange(pair[1]) or states[ready] ~= 0 then fail("could not cancel the enabled folder") return end
		api:MigrateOptionalModules(true)
		if states[ready] ~= 0 then fail("a second pass undid the cancellation while a folder was missing") end
		missing = nil
		api:MigrateOptionalModules(true)
		if states[ready] ~= 0 or states[absent] ~= 2 then fail("installing the missing folder changed the other choice") end
		if p.optionalModulesMigratedCharacters["Anna - Home"] ~= true then fail("the completed migration was not noted") end
		if p.optionalModulesMigratedCharacters[pair[1] .. ":Anna - Home"] then fail("the temporary mark outlived the missing folder") end
		ns.db.keys.char = "Beth - Home"
		api:MigrateOptionalModules(true)
		if states[ready] ~= 2 then fail("the first character's choice leaked into another character") end
	end)
end
