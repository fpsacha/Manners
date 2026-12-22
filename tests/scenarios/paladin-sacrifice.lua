-- A paladin's Blessing of Sacrifice and Divine Intervention as combat cards
-- (MomentsData.lua rows "sacrifice", slot 12, order 3.4, and "intervention",
-- slot 13, order 3.6, both for a member of the group alone; Sense.notself,
-- Sense.ingroup): off until ticked, learned where the spells exist, lit on a
-- friendly member low on health, and ranked after Lay on Hands.
--
-- Every scenario name starts with "paladin-sacrifice:" so the mutations in
-- tests/mutations/paladin-sacrifice.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local SAC, INT, LOH = "sacrifice", "intervention", "combat-target_heal-lay-on-hands"
local SAC_ID, INT_ID, LOH_ID = 6940, 19752, 633

local GLOBALS = { "UnitExists", "UnitCanAssist", "UnitIsDeadOrGhost", "UnitHealth", "UnitHealthMax", "UnitIsUnit",
	"UnitInParty", "UnitInRaid" }

-- One paladin knowing all three spells on `flavour`; the target under the
-- scenario's control (ctx.low, ctx.self, ctx.group). body(ns, ctx).
local function run(scenario, flavour, body)
	Mock.reset()
	Mock.setFlavour(flavour)
	Mock.class = "PALADIN"
	Mock.knownSpells = { [SAC_ID] = true, [INT_ID] = true, [LOH_ID] = true, [20729] = true, [27148] = true,
		[27147] = true, [471195] = true }
	Mock.secureActions = true
	local ns = load(scenario)
	if not ns then return end
	drive(scenario, ns)
	local saved = {}
	for _, name in ipairs(GLOBALS) do saved[name] = rawget(_G, name) end
	local ctx = { low = true, self = false, group = true }
	-- The mock names every spell alike, which would make one row of the three.
	local savedName = ns.SpellNameFor
	ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
	local ok, err = pcall(function()
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		rawset(_G, "UnitExists", function() return true end)
		rawset(_G, "UnitCanAssist", function() return true end)
		rawset(_G, "UnitIsDeadOrGhost", function() return false end)
		rawset(_G, "UnitHealth", function(unit)
			if unit ~= "target" then return 100 end
			return ctx.hp or (ctx.low and 10 or 100)
		end)
		rawset(_G, "UnitHealthMax", function() return 100 end)
		rawset(_G, "UnitIsUnit", function(a, b) return ctx.self and a == "target" and b == "player" end)
		rawset(_G, "UnitInParty", function() return ctx.group end)
		rawset(_G, "UnitInRaid", function() return nil end)
		ctx.entry = function(key) return ns.caps.moments and ns.caps.moments.byKey[key] end
		ctx.slot = function(key) local e = ctx.entry(key) return e and ns.Moments:Slot(e.row.slot) end
		ctx.pull = function()
			Mock.eventSink = ns.addon
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_DISABLED()
			Mock.inCombat = true
			Mock.frameEvent("PLAYER_REGEN_DISABLED")
			Mock.advance(0.2)
			Mock.runTimers(0)
		end
		ctx.release = function()
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_ENABLED()
		end
		body(ns, ctx)
	end)
	Mock.inCombat = false
	ns.SpellNameFor = savedName
	for _, name in ipairs(GLOBALS) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

do
	local scenario = "paladin-sacrifice: off by default"
	run(scenario, "camelot", function(ns, ctx)
		for _, key in ipairs({ SAC, INT }) do
			if ns.MOMENT_DEFAULTS[key] ~= false then fail(scenario, key .. " is on by default in MOMENT_DEFAULTS") end
			if ns.db.profile.moments[key] == true then fail(scenario, key .. " is on in a new profile") end
			local slot = ctx.entry(key) and ns.Moments:Button(ctx.entry(key).row.slot)
			if slot then fail(scenario, key .. " made a button while off") end
		end
	end)
end

for _, flavour in ipairs({ "camelot", "vanilla", "tbc" }) do
	local scenario = "paladin-sacrifice: learned by a paladin who knows the spells (" .. flavour .. ")"
	run(scenario, flavour, function(ns, ctx)
		local sac, int = ctx.entry(SAC), ctx.entry(INT)
		if not (sac and int) then fail(scenario, "not learned: sacrifice " .. tostring(sac) .. ", intervention " .. tostring(int)) return end
		if sac.row.slot ~= 12 or int.row.slot ~= 13 then fail(scenario, "slots " .. sac.row.slot .. "/" .. int.row.slot) end
		if sac.row.order ~= 3.4 or int.row.order ~= 3.6 then fail(scenario, "orders " .. tostring(sac.row.order) .. "/" .. tostring(int.row.order)) end
		local want = flavour == "tbc" and 30 or 0
		if (sac.row.cooldown or 0) ~= want then fail(scenario, "Sacrifice's cooldown is " .. tostring(sac.row.cooldown)) end
		local needs = {}
		for _, name in ipairs(int.row.needs) do needs[name] = true end
		if not needs.ingroup or not needs.notself then fail(scenario, "Intervention does not need a member of the group") end
		needs = {}
		for _, name in ipairs(sac.row.needs) do needs[name] = true end
		if not needs.ingroup or not needs.notself then fail(scenario, "Sacrifice needs the wrong things") end
	end)
end

for _, flavour in ipairs({ "mists", "mainline" }) do
	local scenario = "paladin-sacrifice: not offered on " .. flavour
	run(scenario, flavour, function(ns, ctx)
		if ctx.entry(SAC) or ctx.entry(INT) then fail(scenario, "a client without the spells offers a card") end
		for _, row in ipairs(ns.MOMENTS.PALADIN or {}) do
			if row.key == SAC or row.key == INT then fail(scenario, row.key .. " is in this client's rows") end
		end
	end)
end

do
	local scenario = "paladin-sacrifice: lit on a friendly party member at low health"
	run(scenario, "camelot", function(ns, ctx)
		ns.db.profile.moments[SAC], ns.db.profile.moments[INT] = true, true
		ns.Moments:Refresh()
		ctx.pull()
		local sac, int = ctx.slot(SAC), ctx.slot(INT)
		if not (sac and int) then fail(scenario, "no slots") return end
		if sac.state ~= "lit" then fail(scenario, "Sacrifice is " .. tostring(sac.state) .. ": " .. tostring(sac.why)) end
		if int.state ~= "lit" then fail(scenario, "Intervention is " .. tostring(int.state) .. ": " .. tostring(int.why)) end
		-- Not low: dark.
		ctx.release()
		ctx.low = false
		ctx.pull()
		if sac.state ~= "dark" or int.state ~= "dark" then fail(scenario, "a healthy target lit a card") end
		ctx.release()
	end)
end

do
	local scenario = "paladin-sacrifice: dark when targeting yourself"
	run(scenario, "camelot", function(ns, ctx)
		ns.db.profile.moments[SAC], ns.db.profile.moments[INT] = true, true
		ns.Moments:Refresh()
		ctx.self = true
		ctx.pull()
		local sac, int = ctx.slot(SAC), ctx.slot(INT)
		if sac.state ~= "dark" then fail(scenario, "Sacrifice lit on yourself") end
		if int.state ~= "dark" then fail(scenario, "Intervention lit on yourself") end
		if ns.Sense.notself() ~= "no" then fail(scenario, "notself said yes of yourself") end
		ctx.self = false
		if ns.Sense.notself() ~= "yes" then fail(scenario, "notself said no of somebody else") end
		ctx.release()
	end)
end

do
	-- Both spells take a member of the party or raid alone (SpellEffect target 57).
	local scenario = "paladin-sacrifice: Intervention is dark for a friendly target outside the group"
	run(scenario, "camelot", function(ns, ctx)
		ns.db.profile.moments[SAC], ns.db.profile.moments[INT] = true, true
		ns.Moments:Refresh()
		ctx.group = false
		ctx.pull()
		local sac, int = ctx.slot(SAC), ctx.slot(INT)
		if int.state ~= "dark" then fail(scenario, "Intervention lit on a stranger") end
		if sac.state ~= "dark" then fail(scenario, "Sacrifice lit on a stranger, who cannot have it") end
		if ns.Sense.ingroup() ~= "no" then fail(scenario, "ingroup said yes of a stranger") end
		ctx.group = true
		if ns.Sense.ingroup() ~= "yes" then fail(scenario, "ingroup said no of a party member") end
		ctx.release()
	end)
end

do
	local scenario = "paladin-sacrifice: with the heals lit, Lay on Hands is chosen over Sacrifice and Intervention"
	run(scenario, "camelot", function(ns, ctx)
		if not ctx.entry(LOH) then fail(scenario, "Lay on Hands was not learned") return end
		ns.db.profile.moments[SAC], ns.db.profile.moments[INT], ns.db.profile.moments[LOH] = true, true, true
		ns.Moments:Refresh()
		ctx.pull()
		local loh, sac, int = ctx.slot(LOH), ctx.slot(SAC), ctx.slot(INT)
		if loh.state ~= "lit" or sac.state ~= "lit" or int.state ~= "lit" then
			fail(scenario, "not all three lit: " .. tostring(loh.state) .. ", " .. tostring(sac.state) .. ", " .. tostring(int.state))
			return
		end
		if ns.Moments.selected ~= loh then
			fail(scenario, "the card chosen is not Lay on Hands: " .. tostring(ns.Moments.selected and ns.Moments.selected.row.key))
		end
		ctx.release()
		-- Without it, Sacrifice goes ahead of Intervention.
		ns.db.profile.moments[LOH] = false
		ns.Moments:Refresh()
		ctx.pull()
		sac, int = ctx.slot(SAC), ctx.slot(INT)
		if ns.Moments.selected ~= sac then
			fail(scenario, "Sacrifice is not chosen before Intervention: " .. tostring(ns.Moments.selected and ns.Moments.selected.row.key))
		end
		ctx.release()
	end)
end

-- Each action a health line of its own (a CurseForge request: Protection at
-- 25, Lay on Hands at 20, Intervention at 10), set under When an action is
-- needed (moments.healthBy; MomentsSense.lua, LowAt). Unset, the shared line.
do
	local scenario = "paladin-sacrifice: an action's own health line decides when it lights"
	run(scenario, "camelot", function(ns, ctx)
		local m = ns.db.profile.moments
		m[SAC], m[INT], m.health = true, true, 20
		ns.Moments:Refresh()
		ctx.hp, m.healthBy[INT] = 15, 10
		ctx.pull()
		local sac, int = ctx.slot(SAC), ctx.slot(INT)
		if not (sac and int) then fail(scenario, "no slots") return end
		if sac.state ~= "lit" then fail(scenario, "at 15% Sacrifice, on the shared line's 20, is " .. tostring(sac.state)) end
		if int.state ~= "dark" then fail(scenario, "at 15% Intervention, on its own line of 10, is " .. tostring(int.state)) end
		ctx.release()
		ctx.hp, m.healthBy[SAC] = 30, 40
		ctx.pull()
		if sac.state ~= "lit" then fail(scenario, "at 30% Sacrifice, on its own line of 40, is " .. tostring(sac.state)) end
		if int.state ~= "dark" then fail(scenario, "at 30% Intervention is " .. tostring(int.state)) end
		ctx.release()
		ctx.hp, m.healthBy[SAC], m.healthBy[INT] = 15, nil, nil
		ctx.pull()
		if int.state ~= "lit" then fail(scenario, "back on the shared line, Intervention at 15% is " .. tostring(int.state)) end
		ctx.release()
	end)
end

do
	local scenario = "paladin-sacrifice: an action that is on offers a health line of its own on the Combat page"
	run(scenario, "camelot", function(ns, ctx)
		local path = "appearance.momentSacrificeHealth"
		local option = H.findOption(ns.optionsTable, "momentSacrificeHealth")
		if not option then fail(scenario, "Sacrifice has no health line of its own") return end
		if not option.hidden() then fail(scenario, "the choice shows while Sacrifice is off") end
		ns.db.profile.moments[SAC] = true
		if option.hidden() then fail(scenario, "the choice is hidden while Sacrifice is on") end
		if option.get() ~= "shared" then fail(scenario, "a new profile's choice is " .. tostring(option.get())) end
		local values = type(option.values) == "function" and option.values() or option.values or {}
		if not tostring(values.shared):find("20%", 1, true) then fail(scenario, "the first choice reads " .. tostring(values.shared)) end
		option.set(nil, "25")
		if ns.db.profile.moments.healthBy[SAC] ~= 25 then
			fail(scenario, "25% was kept as " .. tostring(ns.db.profile.moments.healthBy[SAC]))
		end
		if option.get() ~= "25" then fail(scenario, "after 25% the choice reads " .. tostring(option.get())) end
		option.set(nil, "shared")
		if ns.db.profile.moments.healthBy[SAC] ~= nil then fail(scenario, "the shared line kept a line of its own") end
		if ns.WindowUI.PageOf(path) ~= "combat" then fail(scenario, "the choice is not on the Combat page") end
		local placed = false
		for _, section in ipairs(ns.WindowLayout.pages.combat.sections) do
			if section.key == "combat.thresholds" then
				for _, item in ipairs(section.items) do
					if (type(item) == "table" and item[1] or item) == path then placed = true end
				end
			end
		end
		if not placed then fail(scenario, "the choice is not under When an action is needed") end
		local reset, listed = ns.OptionsPage.RESET and ns.OptionsPage.RESET.combat or {}, false
		for _, key in ipairs(reset) do if key == "moments.healthBy" then listed = true end end
		if not listed then fail(scenario, "Reset this page on Combat keeps the lines of their own") end
	end)
end
