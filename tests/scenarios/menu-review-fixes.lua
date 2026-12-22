-- The menu review's bugs that need no layout move: a control with a getter
-- of its own (a thank switch, battle.*, ask.*, the group buffs, Kings first,
-- silentChat) lights its gold mark, its fold's dot and What I changed like any
-- other; Only me and Tanks and me are not offered while Manners: My Buffs is
-- off; Quick setup leaves "Myself" alone then; tooltips name the controls as
-- they are now; and a module page registered late is found by the page map.
-- Read-only boxes, first-run pickers and choices outside the profile carry no
-- mark, and a repaint asks no getter of the defaults twice.
--
-- Called by scenarios.lua with the addon directory and its helpers. Every
-- scenario name starts with "menu-review-fixes:" so a mutation can name one.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- One session as `class`, every spell known, the options window open on Home
-- in the full view, everything put back.
local function with(scenario, class, body)
	Mock.reset()
	Mock.class = class or "MAGE"
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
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
		ns.Prompt:ExitTest()
		noErrors(scenario, ns)
		ns.CloseOptions()
		ns.Prompt:ExitTest()
	end)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- My Buffs off for the length of `body`, as a player who never enabled it.
local function ownOff(ns, body)
	local real = ns.ModuleActive
	ns.ModuleActive = function(id)
		if id == "mybuffs" then return false end
		return real(id)
	end
	local ok, err = pcall(body)
	ns.ModuleActive = real
	if not ok then error(err, 0) end
end

local function listed(list, path)
	for _, hit in ipairs(list) do
		if (hit.ref.via or hit.ref.path) == path then return true end
	end
	return false
end

local function keys(values)
	local out = {}
	for _, pair in ipairs(values) do out[pair[1]] = true end
	return out
end

local function descOf(ns, path)
	local item = ns.WindowBind.Item(path)
	return item and ns.WindowBind.Text(item, "desc", true) or ""
end

-- ------------------------------------------------------------------ 1
-- Each changed by hand, the way its own setter would store it.
local OWN_GETTERS = {
	{ "MAGE", "click.thankWhisper", function(p, d) p.prompt.thankWhisper = not d.prompt.thankWhisper end },
	{ "MAGE", "when.battleSpeak", function(p, d) p.battle.speak = not d.battle.speak end },
	{ "MAGE", "who.askRest", function(p, d) p.ask.rest = d.ask.rest + 30 end },
	{ "PRIEST", "who.groupBuffsUse", function(p, d) p.groupBuffs.use = not d.groupBuffs.use end },
	{ "PALADIN", "who.kingsFirst", function(p, d) p.buff.kingsFirst = not d.buff.kingsFirst end },
	{ "MAGE", "general.silentChat", function(p, d) p.silentChat = not d.silentChat end },
}

local scenario = "menu-review-fixes: a changed control with its own getter is marked, dotted and listed"
for _, case in ipairs(OWN_GETTERS) do
	local class, path, change = case[1], case[2], case[3]
	with(scenario, class, function(ns, UI)
		local item = UI.Item(path)
		if not item then
			fail(scenario, class .. ": " .. path .. " is not in the model")
			return
		end
		-- The group versions and Kings beside another blessing are the vanilla
		-- content's: a client whose spells have neither hides the control, and
		-- What I changed lists nothing hidden.
		if (path == "who.groupBuffsUse" or path == "who.kingsFirst") and ns.WindowBind.Hidden(item) then
			if Mock.flavour == nil or Mock.flavour == "camelot" then
				fail(scenario, class .. ": " .. path .. " is hidden, so nothing below means anything")
			end
			return
		end
		if UI.IsChanged(path, item) or UI.Differs(path, item) then
			fail(scenario, class .. ": " .. path .. " reads as changed on a fresh profile")
		end
		if listed(UI.ShowChanged(), path) then fail(scenario, class .. ": What I changed lists " .. path .. " on a fresh profile") end
		change(ns.db.profile, ns.defaults.profile)
		ns.RefreshOptionsDisplay()
		if not UI.IsChanged(path, item) then fail(scenario, class .. ": " .. path .. " carries no gold mark once changed") end
		if not UI.Differs(path, item) then fail(scenario, class .. ": " .. path .. " does not light its fold's dot once changed") end
		if UI.DefaultOf(path, item) == nil then fail(scenario, class .. ": " .. path .. " has no default to go back to") end
		local at = UI.Where(path)
		if at and at.sec.fold then
			UI.State().open[at.sec.key] = true
			UI.ShowPage(UI.PageOf(path))
			ns.RefreshOptionsDisplay()
			if not UI.FoldChanged(at.sec) then fail(scenario, class .. ": " .. at.sec.key .. "'s dot stays dark with " .. path .. " changed") end
		end
		if not listed(UI.ShowChanged(), path) then fail(scenario, class .. ": What I changed leaves out " .. path) end
	end)
end

-- ------------------------------------------------------------------ 2
scenario = "menu-review-fixes: the mark puts a switch with its own getter back"
with(scenario, "MAGE", function(ns, UI)
	local path = "general.silentChat"
	local real = ns.db.profile
	-- Asked of its getter afresh, so the swap happens in this paint.
	UI.ForgetDefaults()
	ns.db.profile.silentChat = true
	UI.ShowPage(UI.PageOf(path))
	local at = UI.Where(path)
	if at and at.sec.fold then UI.State().open[at.sec.key] = true end
	UI.Reveal(path)
	ns.RefreshOptionsDisplay()
	if ns.db.profile ~= real then
		fail(scenario, "the profile was left as the defaults' stand-in after a paint")
		return
	end
	local row = UI.RowFor(path)
	if not (row and row.mark and row.mark:IsShown()) then
		fail(scenario, "no mark beside " .. path .. " with it on")
		return
	end
	local click = row.mark:GetScript("OnClick")
	if click then click(row.mark, "LeftButton") end
	if ns.db.profile.silentChat ~= false then fail(scenario, "silentChat is " .. tostring(ns.db.profile.silentChat) .. " after the click") end
	if row.mark:IsShown() then fail(scenario, "the mark stays after the switch is back") end
	-- The profile is the real one again, not the copy of the defaults.
	if ns.db.profile ~= real or real.silentChat ~= false then fail(scenario, "the profile was left swapped") end
end)

-- ------------------------------------------------------------------ 3
scenario = "menu-review-fixes: no Only me or Tanks and me with My Buffs off"
with(scenario, "DRUID", function(ns)
	local B = ns.WindowBind
	local me, tank = B.Item("who.me_motw"), B.Item("who.tank_thorns")
	if not (me and tank) then
		-- A client whose druid has no Thorns to give has no such choice.
		local thorns
		for _, buff in ipairs(ns.BUFFS.DRUID or {}) do thorns = thorns or buff.tankChoice == true end
		if thorns then fail(scenario, "SKIPPED -- no Offer to under Mark of the Wild and Thorns") end
		return
	end
	local on = keys(B.Values(me))
	if not on.me then fail(scenario, "Only me is not offered with My Buffs on") end
	if not keys(B.Values(tank)).tanksme then fail(scenario, "Tanks and me is not offered with My Buffs on") end
	ownOff(ns, function()
		local values = keys(B.Values(me))
		if values.me then fail(scenario, "Only me is offered under Mark of the Wild with My Buffs off") end
		if not (values.all and values.group) then fail(scenario, "Everyone or My group went with Only me") end
		local tanks = keys(B.Values(tank))
		if tanks.me or tanks.tanksme then fail(scenario, "Only me or Tanks and me is offered under Thorns with My Buffs off") end
		if not (tanks.all and tanks.tanks and tanks.outside) then fail(scenario, "the other tank choices went too") end
		if descOf(ns, "who.me_motw"):find(ns.L["Only me"], 1, true) then
			fail(scenario, "the tooltip still explains Only me with My Buffs off")
		end
		-- A choice saved before stays listed and read as it is.
		local buff = ns.db.profile.buff
		buff.meOnly.motw = true
		if not keys(B.Values(me)).me or B.Value(me) ~= "me" then fail(scenario, "a saved Only me is not read back") end
		buff.tanksOnly.thorns, buff.tanksMe.thorns = true, true
		if not keys(B.Values(tank)).tanksme or B.Value(tank) ~= "tanksme" then
			fail(scenario, "a saved Tanks and me is not read back")
		end
		if keys(B.Values(tank)).me then fail(scenario, "Only me comes back with Tanks and me saved") end
		-- A saved choice the module would give says what it does without it.
		local module = ns.L["Manners: My Buffs"]
		if not descOf(ns, "who.me_motw"):find(module, 1, true) then
			fail(scenario, "a saved Only me with My Buffs off is not explained: " .. descOf(ns, "who.me_motw"))
		end
		if not descOf(ns, "who.tank_thorns"):find(module, 1, true) then
			fail(scenario, "a saved Tanks and me with My Buffs off is not explained: " .. descOf(ns, "who.tank_thorns"))
		end
		buff.meOnly.motw, buff.tanksOnly.thorns, buff.tanksMe.thorns = nil, nil, nil
		if descOf(ns, "who.me_motw"):find(module, 1, true) or descOf(ns, "who.tank_thorns"):find(module, 1, true) then
			fail(scenario, "a tooltip names My Buffs with no choice of it saved")
		end
	end)
	-- With it on, the tooltip names the switch Only me needs while that one is off,
	-- and never Myself.
	local sources = ns.db.profile.sources
	local was = sources.self
	sources.self = true
	if descOf(ns, "who.me_motw"):find(ns.L["Remind me when my own buff is missing"], 1, true) then
		fail(scenario, "the tooltip of Offer to names a switch that is on already")
	end
	sources.self = false
	local desc = descOf(ns, "who.me_motw")
	sources.self = was
	if not desc:find(ns.L["Remind me when my own buff is missing"], 1, true) or desc:find("Myself", 1, true) then
		fail(scenario, "the tooltip of Offer to says: " .. desc)
	end
end)

-- ------------------------------------------------------------------ 4
scenario = "menu-review-fixes: Quick setup leaves sources.self alone with My Buffs off"
with(scenario, "MAGE", function(ns)
	local Quick, s = ns.QuickSetup, ns.db.profile.sources
	s.self = true
	ownOff(ns, function() Quick.Apply(Quick.WHO, "favours") end)
	if s.self ~= true then fail(scenario, "Only people who buff me wrote sources.self with My Buffs off") end
	if s.owed ~= true or s.group ~= false then fail(scenario, "the rest of the choice was not written") end
	s.self = false
	ownOff(ns, function() Quick.Apply(Quick.WHO, "group") end)
	if s.self ~= false then fail(scenario, "My group wrote sources.self with My Buffs off") end
	-- With it on, the choices write it as before.
	Quick.Apply(Quick.WHO, "nearby")
	if s.self ~= true then fail(scenario, "Everyone near me does not turn sources.self on with My Buffs on") end
end)

-- ------------------------------------------------------------------ 5
scenario = "menu-review-fixes: tooltips name the controls where they are now"
with(scenario, "MAGE", function(ns)
	local L, Page = ns.L, ns.OptionsPage
	local odd = descOf(ns, "click.thankOdd")
	local page = Page.TabOf("advanced.owedClassBuffsOnly")
	if odd ~= "" and (odd:find("(Advanced)", 1, true) or not (page and odd:find(page, 1, true))) then
		fail(scenario, "Look puzzled names its switch's page as: " .. odd)
	end
	local whisper = descOf(ns, "click.thankWhisper")
	if not whisper:find(L["Hide all Manners messages in my chat window"], 1, true) then
		fail(scenario, "the whispered thank-you does not name the chat switch: " .. whisper)
	end
	local silent = descOf(ns, "general.silentChat")
	-- What it leaves alone, in a sentence that needs no other switch's name.
	if not silent:find(L["What your character says or whispers to other players still goes out."], 1, true) then
		fail(scenario, "Hide all Manners messages does not say that the character's own words still go out: " .. silent)
	end
	local towns = descOf(ns, "who.quietInTowns")
	if not towns:find(L["Remind me of my own buffs in cities and inns"], 1, true) then
		fail(scenario, "Offer nothing in cities and inns does not name the own-buff switch with My Buffs on")
	end
	ownOff(ns, function()
		if descOf(ns, "who.quietInTowns"):find(L["Remind me of my own buffs in cities and inns"], 1, true) then
			fail(scenario, "Offer nothing in cities and inns points at a switch My Buffs takes away")
		end
	end)
end)

-- ------------------------------------------------------------------ 6
scenario = "menu-review-fixes: a module page registered late is found by the page map"
with(scenario, "MAGE", function(ns)
	local api, Page = _G.MannersAPI, ns.OptionsPage
	if not (api and api.RegisterOptionsPage) then
		fail(scenario, "SKIPPED -- no module API")
		return
	end
	-- The map made first, without the page.
	Page.TabOf("who.strangers")
	if Page.TabOf("who.reviewProbe") ~= nil then fail(scenario, "a control placed nowhere has a page") end
	local build = function() return { type = "group", name = "Probe", args = {} } end
	local layout = { title = "Review probe", sections = { { key = "reviewprobe.only", items = { "who.reviewProbe" } } } }
	-- Registered as a module loading before the options are installed does:
	-- nothing rebuilt (a rebuild of the Combat page would forget the map
	-- by itself and hide the fault).
	local refresh = ns.RefreshModuleOptions
	ns.RefreshModuleOptions = function() end
	local ok, accepted = pcall(api.RegisterOptionsPage, api, "reviewprobe", build, layout, "modules")
	ns.RefreshModuleOptions = refresh
	if not (ok and accepted) then
		fail(scenario, "the page was refused: " .. tostring(accepted))
		return
	end
	if Page.TabOf("who.reviewProbe") ~= "Review probe" then
		fail(scenario, "a control on the new page is said to be on " .. tostring(Page.TabOf("who.reviewProbe")))
	end
end)

-- ------------------------------------------------------------------ 7
-- Getters that are not a value to go back to: text built from the whole
-- profile, a first-run picker matching it to a preset, and choices that never
-- read the profile at all (the profile pages' own, the class picked to set a
-- blessing for).
scenario = "menu-review-fixes: the share box, the bug report and the pickers carry no mark"
with(scenario, "PALADIN", function(ns, UI)
	local Page, B, Quick = ns.OptionsPage, ns.WindowBind, ns.QuickSetup
	local function unmarked(path, why)
		local item = UI.Item(path)
		if not item then return end
		if UI.IsChanged(path, item) then fail(scenario, path .. " carries a gold mark " .. why) end
		if UI.DefaultOf(path, item) ~= nil then fail(scenario, path .. " has a default to go back to " .. why) end
		if listed(UI.ShowChanged(), path) then fail(scenario, "What I changed lists " .. path .. " " .. why) end
	end
	-- One setting changed, a quick pick made, both boxes open.
	ns.db.profile.silentChat = true
	Quick.Apply(Quick.WHO, "favours")
	Page.shareOpen, Page.reportOpen = true, true
	for _, id in ipairs({ "profiles", "diagnostics", "general", "who" }) do
		UI.ShowPage(id)
		ns.RefreshOptionsDisplay()
	end
	for _, path in ipairs({ "profiles.shareText", "diagnostics.report", "general.firstWho", "general.firstVoice" }) do
		unmarked(path, "with one setting changed")
	end
	if not listed(UI.ShowChanged(), "general.silentChat") then fail(scenario, "What I changed leaves out the setting changed") end
	-- Asked once, then changed: a choice outside the profile keeps no default.
	local into = B.Item("profiles.pasteInto")
	if into then
		B.Commit(into, "new")
		ns.RefreshOptionsDisplay()
		unmarked("profiles.pasteInto", "once A new profile is picked")
		B.Commit(into, "mine")
	end
	local pick = B.Item("who.classPick")
	if pick then
		B.Commit(pick, "WARRIOR")
		ns.RefreshOptionsDisplay()
		unmarked("who.classPick", "once another class is picked")
	end
	Page.shareOpen, Page.reportOpen = nil, nil
end)

-- ------------------------------------------------------------------ 8
-- A repaint reads the value only: the defaults are asked of a getter once,
-- and again only after a profile change or a page map rebuilt.
scenario = "menu-review-fixes: a repaint asks no getter of the defaults again"
with(scenario, "MAGE", function(ns, UI)
	local B, Page = ns.WindowBind, ns.OptionsPage
	local path = "general.silentChat"
	UI.ShowPage(UI.PageOf(path))
	local at = UI.Where(path)
	if at and at.sec.fold then UI.State().open[at.sec.key] = true end
	UI.Reveal(path)
	ns.RefreshOptionsDisplay()
	local real, value, swapped = ns.db.profile, B.Value, 0
	B.Value = function(item, ...)
		if ns.db.profile ~= real then swapped = swapped + 1 end
		return value(item, ...)
	end
	local ok, err = pcall(function()
		ns.RefreshOptionsDisplay()
		ns.RefreshOptionsDisplay()
		UI.IsChanged(path, UI.Item(path))
		if swapped ~= 0 then fail(scenario, "a repaint asked " .. swapped .. " getter(s) of the defaults again") end
		Page.ForgetPageMap()
		ns.RefreshOptionsDisplay()
		if swapped == 0 then fail(scenario, "a page map rebuilt kept the defaults asked before") end
		swapped = 0
		ns.addon:RefreshConfig("OnProfileChanged")
		real = ns.db.profile
		ns.RefreshOptionsDisplay()
		if swapped == 0 then fail(scenario, "a profile change kept the defaults asked before") end
	end)
	B.Value = value
	if not ok then error(err, 0) end
end)
