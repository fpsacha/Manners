-- Buffs I give as it was put in order, and the ways out of an empty prompt: the
-- Right now line and what is done about somebody who already has the buff, a
-- paladin's blessing for each class over the order it steps out of, Group buffs
-- with the one press that turns on the switch they follow, a reset that is this
-- page's alone, the fix button for every state that has one (the same on Home's
-- card and in Diagnostics), Mark this moment beside its key, and the words a
-- player searches for.
--
-- Called by scenarios.lua with the addon directory and its helpers. Every
-- scenario name starts with "menu-give:" so a mutation can name one.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- One session as `class`, every spell known, `page` open, everything put back.
local function with(scenario, class, page, body, view)
	Mock.reset()
	Mock.class = class or "MAGE"
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = view or "full"
		ns.db.profile.firstRun = "answered"
		ns.OpenOptions(page, true)
		ns.Prompt:ExitTest()
		ns.RefreshOptionsDisplay()
		body(ns, ns.WindowUI)
		ns.Prompt:ExitTest()
		noErrors(scenario, ns)
		ns.CloseOptions()
		ns.Prompt:ExitTest()
	end)
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function press(button)
	local onClick = button and button:GetScript("OnClick")
	if onClick then onClick(button, "LeftButton", false) end
end

local function text(fs) return fs and fs.GetText and fs:GetText() or nil end

local function nameOf(ns, path)
	return ns.WindowBind.Text(ns.WindowBind.Item(path), "name") or ""
end

-- The section of `page` with `key` in the layout, and its place.
local function section(ns, page, key)
	for i, sec in ipairs(ns.WindowLayout.pages[page].sections) do
		if sec.key == key then return sec, i end
	end
end

-- Nobody on the prompt, and the launcher in `kind`; nil reads as it stands.
local function state(ns, kind)
	local real = ns.LauncherState
	ns.LauncherState = function()
		local watching, line = real()
		if kind == "passersheld" then watching, line = true, "passers-by are left alone out here" end
		if kind == "ownoff" then watching, line = false, "your own buffs are switched off" end
		return watching, line, 1, 1, 1, true, nil, kind
	end
	return function() ns.LauncherState = real end
end

local function emptyPrompt(ns)
	ns.Prompt:ApplyTarget(nil)
	ns.Prompt:GetButton():Hide()
end

-- ------------------------------------------------------------------ 1
do
	local scenario = "menu-give: Buffs I give opens with who the prompt is on and says what is done about somebody who has the buff"
	with(scenario, "MAGE", "who", function(ns, UI)
		local L = ns.L
		local _, now = section(ns, "who", "who.now")
		if now ~= 1 then fail(scenario, "the page does not open with the Right now line") end
		emptyPrompt(ns)
		ns.RefreshOptionsDisplay()
		if not UI.RowShown("who.rightNow") then fail(scenario, "the Right now line is not drawn") end
		-- The choice itself, as it stands, and how early under it: no pointer to a page.
		for choice, want in pairs({ skip = L["Skip them (default)"], refresh = L["Offer a top-up when it runs low"],
			always = L["Always offer (costs a lot of mana)"] }) do
			ns.db.profile.filters.whenBuffed = choice
			ns.RefreshOptionsDisplay()
			if not UI.RowShown("when.whenBuffed") then
				fail(scenario, "the choice is not drawn")
			else
				local says = tostring(text(UI.RowFor("when.whenBuffed").value))
				if not says:find(want, 1, true) then fail(scenario, choice .. " reads " .. says) end
			end
			if UI.RowShown("when.refreshUnder") ~= (choice == "refresh") then
				fail(scenario, "how early is " .. (choice == "refresh" and "not drawn" or "drawn") .. " with " .. choice)
			end
		end
		local at = UI.Where("when.whenBuffed")
		if not (at and at.page == "who" and at.sec.key == "who.topUps") then fail(scenario, "the choice is not under Top-ups") end
		if UI.RowShown("who.topUpHint") then fail(scenario, "the page points at itself") end
	end)
	with(scenario, "MAGE", "who", function(_, UI)
		if not UI.RowShown("when.whenBuffed") then fail(scenario, "the choice is not in the simple view") end
	end, "simple")
	with(scenario, "MAGE", "people", function(_, UI)
		if UI.RowShown("who.groupBuffsUse") then fail(scenario, "the simple view draws the group buffs") end
	end, "simple")
end

-- ------------------------------------------------------------------ 2
do
	local scenario = "menu-give: a blessing for each class stands open over the order it steps out of"
	with(scenario, "PALADIN", "who", function(ns, UI)
		local class, at = section(ns, "who", "who.orderClass")
		local _, order = section(ns, "who", "who.order")
		if class.fold then fail(scenario, "A blessing for each class is shut in a fold") end
		if at > order then fail(scenario, "Buff order is over the blessing that overrides it") end
		-- Retail's paladin has no blessing to give, and nothing to choose.
		local blessings = ns.EXCLUSIVE_BUFFS.PALADIN == true
		if not blessings and UI.RowShown("who.classPick") then
			fail(scenario, "a paladin with no blessing to choose is asked for one a class")
		elseif blessings and not UI.RowShown("who.classPick") then fail(scenario, "a paladin's classes are not drawn on the open page") end
	end)
	with(scenario, "MAGE", "who", function(ns, UI)
		if UI.RowShown("who.classPick") then fail(scenario, "a mage is asked for blessings") end
	end)
end

-- ------------------------------------------------------------------ 3
do
	local scenario = "menu-give: Group buffs turn on My party and raid in one press while it is off"
	with(scenario, "MAGE", "people", function(ns, UI)
		local s = ns.db.profile.sources
		-- Beside the switch they follow, under a key of their own and no switch.
		local sec, at = section(ns, "people", "people.groupBuffs")
		local _, group = section(ns, "people", "people.group")
		if not sec or section(ns, "who", "who.groupBuffs") then
			fail(scenario, "Group buffs are not on People alone")
			return
		end
		if at ~= group + 1 or sec.under then fail(scenario, "Group buffs do not stand by themselves after My party and raid") end
		for _, old in ipairs({ "who.group", "who.groupBuffs" }) do
			if ns.WindowLayout.renamedFolds[old] ~= "people.groupBuffs" then fail(scenario, "the old key " .. old .. " is forgotten") end
		end
		if UI.RowShown("who.groupBuffsFix") then fail(scenario, "the button shows with My party and raid on") end
		s.group = false
		ns.RefreshOptionsDisplay()
		-- Mists and retail have no group version, and none of its controls.
		if not ns.FindBuff("MAGE", "intellect").groupCast then
			if UI.RowShown("who.groupBuffsFix") or UI.RowShown("who.groupBuffsUse") then
				fail(scenario, "a mage with no group version is shown its controls")
			end
			return
		end
		if not UI.RowShown("who.groupBuffsFix") then fail(scenario, "no button with My party and raid off") return end
		local item = ns.WindowBind.Item("who.groupBuffsFix")
		if not nameOf(ns, "who.groupBuffsFix"):find(ns.L["My party and raid"], 1, true) then
			fail(scenario, "the button reads " .. nameOf(ns, "who.groupBuffsFix"))
		end
		ns.WindowBind.Run(item)
		ns.RefreshOptionsDisplay()
		if s.group ~= true then fail(scenario, "the press did not turn My party and raid on") end
		if UI.RowShown("who.groupBuffsFix") then fail(scenario, "the button stays once it is on") end
		if ns.WindowBind.Disabled(ns.WindowBind.Item("who.groupBuffsUse")) then fail(scenario, "Use group buffs stays greyed") end
	end)
end

-- ------------------------------------------------------------------ 4
do
	local scenario = "menu-give: Buffs I give's reset leaves whom you buff and the fight alone"
	with(scenario, "MAGE", "who", function(ns)
		local p, d = ns.db.profile, ns.defaults.profile
		p.sources.strangers = not d.sources.strangers
		p.priority.target = not d.priority.target
		p.filters.restingOnly = not d.filters.restingOnly
		p.prompt.cureFight = not d.prompt.cureFight
		p.groupBuffs.use = not d.groupBuffs.use
		p.sources.res = not d.sources.res
		p.filters.whenBuffed = "always"
		p.timing.retryCooldown = d.timing.retryCooldown + 1
		if ns.OptionsPage.ResetPage("who") ~= true then fail(scenario, "the reset did not run") return end
		if p.sources.strangers == d.sources.strangers or p.priority.target == d.priority.target
			or p.filters.restingOnly == d.filters.restingOnly or p.groupBuffs.use == d.groupBuffs.use then
			fail(scenario, "the reset put back a setting of People")
		end
		if p.prompt.cureFight == d.prompt.cureFight then fail(scenario, "the reset put back a setting of In a fight") end
		if p.sources.res ~= d.sources.res or p.filters.whenBuffed ~= d.filters.whenBuffed
			or p.timing.retryCooldown ~= d.timing.retryCooldown then
			fail(scenario, "the reset left a setting of its own page")
		end
		if ns.OptionsPage.ResetPage("people") ~= true or p.groupBuffs.use ~= d.groupBuffs.use then
			fail(scenario, "People's reset left its Group buffs")
		end
	end)
end

-- ------------------------------------------------------------------ 5
-- The fix in both places: Home's card and the Diagnostics hero, for one state.
local function bothFixes(scenario, ns, UI, want)
	ns.OpenOptions("general", true)
	ns.Prompt:ExitTest()
	emptyPrompt(ns)
	ns.RefreshOptionsDisplay()
	local row = UI.RowFor("general.promptNow")
	if text(row.action.label) ~= want then fail(scenario, "Home's card offers " .. tostring(text(row.action.label)) .. ", not " .. want) end
	ns.OpenOptions("diagnostics", true)
	ns.Prompt:ExitTest()
	emptyPrompt(ns)
	ns.RefreshOptionsDisplay()
	local hero = UI.RowFor("diagnostics.holdDiag")
	if not hero.fix:IsShown() or text(hero.fix.label) ~= want then
		fail(scenario, "Diagnostics offers " .. tostring(text(hero.fix.label)) .. ", not " .. want)
	end
	return row, hero
end

do
	local scenario = "menu-give: every buff switched off, the fix opens the switch that did it"
	with(scenario, "PRIEST", "general", function(ns, UI)
		-- Retail's priest has one buff, with no switch of its own: the next one.
		if #ns.GetClassBuffs("PRIEST") < 2 then return end
		-- My own buffs apart, or the prompt would still watch those.
		ns.db.profile.sources.self = false
		for _, buff in ipairs(ns.GetClassBuffs("PRIEST")) do ns.db.profile.buff.skip[buff.key] = true end
		if select(8, ns.LauncherState()) ~= "blocked" then
			fail(scenario, "SKIPPED -- the launcher says " .. tostring(select(8, ns.LauncherState())))
			return
		end
		local row, hero = bothFixes(scenario, ns, UI, ns.L["Open the setting"])
		if (text(row.hint) or "") ~= "" then fail(scenario, "Home's card adds " .. tostring(text(row.hint))) end
		local asked
		local choose = UI.Choose
		UI.Choose = function(ref) asked = ref.path return choose(ref) end
		press(hero.fix)
		local first
		for _, buff in ipairs(ns.GetClassBuffs("PRIEST")) do
			if not first and ns.IsBuffKnown(buff) then first = buff.key end
		end
		if asked ~= "who.offer_" .. tostring(first) or UI.page ~= "who" or not UI.RowShown(asked) then
			fail(scenario, "the fix went to " .. tostring(asked) .. " on " .. tostring(UI.page))
		end
		-- Automatic never reaching for the one left on: the dropdown.
		ns.db.profile.buff.skip = {}
		for _, buff in ipairs(ns.GetClassBuffs("PRIEST")) do buff.wasAuto, buff.neverAuto = buff.neverAuto, true end
		local _, run = ns.OptionsPage.FixOf("blocked")
		run()
		for _, buff in ipairs(ns.GetClassBuffs("PRIEST")) do buff.neverAuto, buff.wasAuto = buff.wasAuto, nil end
		UI.Choose = choose
		if asked ~= "who.choice" then fail(scenario, "with a buff Automatic never offers the fix opens " .. tostring(asked)) end
	end)
end

-- A class's only buff has no switch on Buffs I give, and a settings string can
-- have it off: nothing there to open, so the press puts it back on.
do
	local scenario = "menu-give: a class's only buff switched off, which has no switch, the fix turns it on again"
	with(scenario, "MAGE", "general", function(ns, UI)
		local p = ns.db.profile
		p.sources.self = false
		p.buff.skip.intellect = true
		if select(8, ns.LauncherState()) ~= "blocked" or ns.WindowBind.Item("who.offer_intellect", {}) then
			fail(scenario, "SKIPPED -- the launcher says " .. tostring(select(8, ns.LauncherState())))
			return
		end
		local _, hero = bothFixes(scenario, ns, UI,
			ns.L["Turn on %s"]:format(ns.BuffName(ns.FindBuff("MAGE", "intellect"))))
		press(hero.fix)
		if p.buff.skip.intellect ~= nil or select(8, ns.LauncherState()) == "blocked" then
			fail(scenario, "after the press the launcher says " .. tostring(select(2, ns.LauncherState())))
		end
		if text(hero.fix.label) == ns.L["Turn on %s"]:format(ns.BuffName(ns.FindBuff("MAGE", "intellect")))
			and hero.fix:IsShown() then
			fail(scenario, "the button stays once it is on")
		end
	end)
end

do
	local scenario = "menu-give: passers-by left alone out here, the fix shows their rules on People"
	with(scenario, "MAGE", "general", function(ns, UI)
		ns.db.profile.sources.strangers = true
		ns.db.profile.filters.restingOnly = true
		local back = state(ns, "passersheld")
		local ok, err = pcall(function()
			local row = bothFixes(scenario, ns, UI, ns.L["Open the setting"])
			if not tostring(text(row.hint)):find("left alone", 1, true) then
				fail(scenario, "Home's card does not say why: " .. tostring(text(row.hint)))
			end
			ns.OpenOptions("general", true)
			ns.RefreshOptionsDisplay()
			press(UI.RowFor("general.promptNow").action)
			if UI.page ~= "people" or not UI.RowShown("who.restingOnly") then
				fail(scenario, "the fix went to " .. tostring(UI.page))
			end
			-- In a fight nobody new comes on, whatever the rule.
			Mock.inCombat = true
			if ns.OptionsPage.PromptNow().action ~= nil then fail(scenario, "in a fight the card still sends to People") end
			Mock.inCombat = false
		end)
		back()
		if not ok then error(err, 0) end
	end)
end

do
	local scenario = "menu-give: your own buffs off with their module, the fix turns Manners: My Buffs on and then reloads"
	with(scenario, "MAGE", "general", function(ns, UI)
		local api = _G.MannersAPI
		local L = ns.L
		local realActive, realState, realSet = api.ModuleActive, api.ModuleState, api.SetModuleEnabled
		local state_, asked = "off", nil
		api.ModuleActive = function(self, id) if id == "mybuffs" then return false end return realActive(self, id) end
		api.ModuleState = function(self, id) if id == "mybuffs" then return state_ end return realState(self, id) end
		api.SetModuleEnabled = function(_, id, on) asked = id .. "=" .. tostring(on) state_ = "enabling" end
		local back = state(ns, "ownoff")
		local ok, err = pcall(function()
			local row = bothFixes(scenario, ns, UI, L["Turn on %s"]:format(L["Manners: My Buffs"]))
			press(row.action)
			if asked ~= "mybuffs=true" then fail(scenario, "the press did " .. tostring(asked)) end
			local again, hero = bothFixes(scenario, ns, UI, L["Reload now"])
			local line = L["Reload pending: this module turns on at the next Reload UI."]
			if text(again.hint) ~= line then fail(scenario, "Home's card says " .. tostring(text(again.hint))) end
			if text(hero.line) ~= line then fail(scenario, "Diagnostics says " .. tostring(text(hero.line))) end
			-- Turned off this session, its reload still to come: on again at once.
			state_ = "disabling"
			local label = ns.OptionsPage.FixOf("ownoff")
			if label ~= L["Turn on %s"]:format(L["Manners: My Buffs"]) then fail(scenario, "turned off just now, it offers " .. tostring(label)) end
			-- ...but not in a fight, where the press would do nothing.
			Mock.inCombat = true
			local held = ns.OptionsPage.FixOf("ownoff")
			Mock.inCombat = false
			if held then fail(scenario, "in a fight it offers " .. tostring(held) .. ", which would do nothing") end
		end)
		back()
		api.ModuleActive, api.ModuleState, api.SetModuleEnabled = realActive, realState, realSet
		if not ok then error(err, 0) end
		-- The module on and its reminders off: their switch.
		local asking
		local choose = UI.Choose
		UI.Choose = function(ref) asking = ref.path return true end
		ns.db.profile.sources.self = false
		local _, run = ns.OptionsPage.FixOf("ownoff")
		run()
		UI.Choose = choose
		if api:ModuleActive("mybuffs") and asking ~= "who.self" then fail(scenario, "with the module on the fix opens " .. tostring(asking)) end
	end)
end

do
	local scenario = "menu-give: the reminders on and every own buff off, the fix opens the first of them"
	with(scenario, "HUNTER", "general", function(ns, UI)
		-- Retail's hunter has no aspect to be reminded of.
		if not ns.FindOwnFamily("aspect") then return end
		local own = ns.db.profile.ownBuffs
		for _, family in ipairs(ns.KnownOwnFamilies()) do own.pick[family.key] = "off" end
		if ns.db.profile.sources.self ~= true or select(8, ns.LauncherState()) ~= "ownoff" then
			fail(scenario, "SKIPPED -- the launcher says " .. tostring(select(8, ns.LauncherState())))
			return
		end
		local _, hero = bothFixes(scenario, ns, UI, ns.L["Open the setting"])
		local asked
		local choose = UI.Choose
		UI.Choose = function(ref) asked = ref.path return choose(ref) end
		press(hero.fix)
		if asked ~= "who.own_aspect" or UI.page ~= "self" or not UI.RowShown(asked) then
			fail(scenario, "the fix went to " .. tostring(asked) .. " on " .. tostring(UI.page))
		end
		-- On, and every spell of it ticked to leave out: those ticks.
		local aspect = ns.FindOwnFamily("aspect")
		own.pick.aspect = nil
		for _, spell in ipairs(aspect.spells) do own.leave[spell.key] = true end
		if select(8, ns.LauncherState()) ~= "ownoff" then fail(scenario, "SKIPPED -- the aspects left out still remind") end
		local _, run = ns.OptionsPage.FixOf("ownoff")
		run()
		UI.Choose = choose
		if asked ~= "who.own_leave" or not UI.RowShown(asked) then
			fail(scenario, "with every aspect left out the fix opens " .. tostring(asked))
		end
	end)
end

-- ------------------------------------------------------------------ 6
do
	local scenario = "menu-give: Diagnostics marks this moment with a press, under the key for it"
	with(scenario, "MAGE", "diagnostics", function(ns, UI)
		local hero = UI.RowFor("diagnostics.holdDiag")
		if not (hero and hero.markNow and hero.markNow:IsShown()) then fail(scenario, "no button in the hero") return end
		if text(hero.markNow.label) ~= ns.L["Mark this moment"] then fail(scenario, "it reads " .. tostring(text(hero.markNow.label))) end
		local real, marked = ns.MarkMoment, 0
		ns.MarkMoment = function() marked = marked + 1 end
		press(hero.markNow)
		ns.MarkMoment = real
		if marked ~= 1 then fail(scenario, "the press marked " .. marked .. " moments") end
	end)
end

-- ------------------------------------------------------------------ 7
do
	local scenario = "menu-give: search finds a control by a player's own words"
	with(scenario, "MAGE", "general", function(ns, UI)
		local p = ns.db.profile
		p.speech.enabled, p.prompt.thankWhisper, p.sources.ask = true, true, true
		ns.RefreshOptionsDisplay()
		for _, case in ipairs({ { "gift", "who.groupBuffsUse" }, { "rota", "appearance.fightRota" },
			{ "combat fight", "appearance.hideInFight" }, { "yell", "click.channel" }, { "mute", "click.lineGrouped" },
			{ "say nothing in a raid", "click.lineGrouped" }, { "stranger", "click.thankWhisper" }, { "beg", "who.ask" } }) do
			local hit = false
			for _, entry in ipairs(ns.WindowSearch.Find(case[1], UI.SearchEntries(), 60)) do
				hit = hit or entry.ref.path == case[2]
			end
			-- Found where it is drawn: no group version, no control for it.
			local there = case[2] ~= "who.groupBuffsUse" or ns.FindBuff("MAGE", "intellect").groupCast ~= nil
			if hit and not there then fail(scenario, ("%q finds %s, which is not drawn"):format(case[1], case[2])) end
			if there and not hit then fail(scenario, ("%q does not find %s"):format(case[1], case[2])) end
		end
	end)
end

-- ------------------------------------------------------------------ 8
do
	local scenario = "menu-give: the simple view of Services is its switches, the full view the rest"
	with(scenario, "MAGE", "services", function(ns, UI)
		if not (_G.MannersAPI and _G.MannersAPI:ModuleActive("services")) then
			fail(scenario, "SKIPPED -- Services is not active")
			return
		end
		ns.db.profile.sources.asked = true
		ns.RefreshOptionsDisplay()
		for _, path in ipairs({ "who.servicesAsked", "who.courtesyWater", "who.courtesyFood" }) do
			if UI.HiddenBySimple(path) then fail(scenario, path .. " is left out of the simple view") end
		end
		for _, path in ipairs({ "who.courtesyWaterScope", "who.courtesyPortals" }) do
			if not UI.HiddenBySimple(path) then fail(scenario, path .. " is in the simple view") end
		end
		-- One switch a service: on the page, with no fold to open for it.
		local water = UI.Where("who.courtesyWater")
		if not (water and UI.RowShown("who.courtesyWater") and water.e.row.frame:IsShown()) then
			fail(scenario, "Conjured water's switch is behind a fold")
			return
		end
		if water.sec.button:IsShown() or not water.sec.title:IsShown() then fail(scenario, "Conjured water is drawn as a fold") end
		ns.SetMenuView("full")
		ns.RefreshOptionsDisplay()
		if not water.sec.button:IsShown() or water.e.row.frame:IsShown() then
			fail(scenario, "the full view draws Conjured water open")
		end
	end, "simple")
end

-- ------------------------------------------------------------------ 9
do
	local scenario = "menu-give: labels that stood for two things say which"
	with(scenario, "HUNTER", "general", function(ns)
		local L = ns.L
		for path, want in pairs({
			["who.beastPace"] = L["How often moments come with my pet"],
			["who.beastCompanionPace"] = L["How often moments come with my companion"],
			["achievements.achievementSound"] = L["Sound for an achievement"],
		}) do
			if nameOf(ns, path) ~= want then fail(scenario, path .. " reads " .. nameOf(ns, path)) end
		end
		local seen
		for _, sec in ipairs(ns.WindowLayout.pages.combat.sections) do
			if sec.key == "combat.rota" then seen = sec.title end
		end
		if seen ~= L["The buff prompt in a fight"] then fail(scenario, "In a fight's prompt is headed " .. tostring(seen)) end
	end)
end
