-- Every page is there for every character, from the first level: a hunter with no aspect
-- yet had no Prompt look, no Move, no Snooze and an empty page under Fight, for the menu
-- went by whether there was something to cast that day. What the class can still learn for
-- a fight is on the page, to be switched on ahead.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local P = "every-page: "

local function with(scenario, class, known, body)
	Mock.reset()
	Mock.class = class
	Mock.knownSpells = known
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = "full"
		ns.OpenOptions("general")
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
		ns.CloseOptions()
		ns.Prompt:ExitTest()
	end)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function listed(UI, id)
	for _, page in ipairs(UI.SectionListed(UI.SectionOf(id))) do
		if page == id then return true end
	end
	return false
end

for _, class in ipairs({ "HUNTER", "ROGUE", "SHAMAN", "WARRIOR", "MAGE" }) do
	local scenario = P .. "a character who knows nothing yet has every page and its controls (" .. class .. ")"
	with(scenario, class, {}, function(ns, UI)
		for _, id in ipairs({ "general", "people", "when", "quiet", "appearance", "click", "self", "combat", "pet",
			"achievements", "profiles", "diagnostics" }) do
			if not listed(UI, id) then fail(scenario, id .. " is not in the menu") end
		end
		-- What they came for: the looks, the place, the key, the snooze.
		for page, paths in pairs({ appearance = { "appearance.style" }, quiet = { "when.hideMounted" },
			general = { "general.bindKey", "general.previewStart", "general.moveToggle" },
			combat = { "appearance.hideInFight", "appearance.combatActionLookSame", "appearance.combatActionMove" } }) do
			ns.OpenOptions(page)
			for _, path in ipairs(paths) do
				local item = UI.Item(path)
				if not item or ns.WindowBind.Hidden(item) then fail(scenario, path .. " is not there") end
			end
		end
		if not UI.header.snooze:IsShown() then fail(scenario, "no Snooze in the title bar") end
		if ns.OptionsPage.CardsOn() ~= 0 then fail(scenario, "the menu counts " .. ns.OptionsPage.CardsOn() .. " cards on") end
	end)
end

do
	local scenario = P .. "what is kept beside the cards, or another class's, is not counted as a card"
	with(scenario, "HUNTER", {}, function(ns)
		ns.db.profile.moments.placesMigrated = true
		ns.db.profile.moments.counterspell = true
		if ns.OptionsPage.CardsOn() ~= 0 then fail(scenario, "Cards on: " .. ns.OptionsPage.CardsOn()) end
	end)
end

do
	local scenario = P .. "an action not learned yet is switched on ahead, and leaves the list once learned"
	local known = {}
	with(scenario, "ROGUE", known, function(ns, UI)
		local early, item
		for _, row in ipairs(ns.MOMENTS.ROGUE or {}) do
			if ns.Moments.Later(row.key) then
				early = row
				break
			end
		end
		if not early then return fail(scenario, "SKIPPED -- a rogue has nothing to learn here") end
		local name = "appearance.moment" .. (early.key:sub(1, 1):upper() .. early.key:sub(2)):gsub("[^%w_]", "_")
		ns.OpenOptions("combat")
		item = UI.Item(name .. "Later")
		if not UI.RowShown(name .. "Later") then return fail(scenario, name .. " is not under Not learned yet") end
		if UI.RowShown(name) then fail(scenario, name .. " is also among the learned ones") end
		-- The short list has it while there is nothing else to pick.
		ns.db.profile.menuView = "simple"
		if UI.HiddenBySimple(name .. "Later") then fail(scenario, "the simple view leaves a new character's page empty") end
		ns.db.profile.menuView = "full"
		ns.WindowBind.Commit(item, true)
		if ns.db.profile.moments[early.key] ~= true then fail(scenario, "the switch did not turn " .. early.key .. " on") end
		if ns.OptionsPage.CardsOn() ~= 1 then fail(scenario, "it is not counted as on") end
		for _, rank in ipairs(early.ranks) do known[rank] = true end
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.RefreshOptionsDisplay()
		if not ns.Moments.Has(early.key) then return fail(scenario, "SKIPPED -- " .. early.key .. " was not learned") end
		if UI.RowShown(name .. "Later") then fail(scenario, "learned, it is still under Not learned yet") end
		if not UI.RowShown(name) then fail(scenario, "learned, it is not among the actions") end
		if ns.WindowBind.Value(UI.Item(name)) ~= true then fail(scenario, "learned, it is off again") end
		ns.db.profile.menuView = "simple"
		local rest = 0
		for _, row in ipairs(ns.MOMENTS.ROGUE) do
			if ns.Moments.Later(row.key) then
				rest = rest + 1
				local path = "appearance.moment" .. (row.key:sub(1, 1):upper() .. row.key:sub(2)):gsub("[^%w_]", "_") .. "Later"
				if not UI.HiddenBySimple(path) then fail(scenario, "the simple view keeps " .. path .. " for somebody with actions") end
			end
		end
		if rest == 0 then fail(scenario, "SKIPPED -- nothing else to learn") end
	end)
end

do
	local scenario = P .. "dark words on a gold button have no black shadow behind them"
	with(scenario, "MAGE", {}, function(ns)
		local W = ns.WindowWidgets
		local b = W.Button(UIParent, "Next", function() end)
		local said
		b.label.SetShadowColor = function(_, _, _, _, a) said = a end
		b.primary = true
		W.ButtonLook(b)
		if said ~= 0 then fail(scenario, "the shadow is " .. tostring(said) .. " strong under dark words") end
		b.primary = nil
		W.ButtonLook(b)
		if said ~= 1 then fail(scenario, "light words lost their shadow") end
	end)
end
