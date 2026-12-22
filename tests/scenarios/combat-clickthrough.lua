-- Let my clicks through the cards (moments.clickThrough, off;
-- Moments.lua SetMouse, Pull, Refresh; Modules/Combat/Options.lua
-- combatActionClickThrough): off, an armed card takes the mouse in a fight; on, it
-- takes none from the pull on and its cover stays down; out of a fight it takes
-- the mouse whatever the switch says.
--
-- Every scenario name starts with "combat-clickthrough:" so the mutations in
-- tests/mutations/combat-clickthrough.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local KEY = "combat-interrupt-pummel"

-- One warrior with Pummel on; body(ns, slot, pull, release) runs inside.
local function run(scenario, body)
	Mock.reset()
	Mock.setFlavour("camelot")
	Mock.class = "WARRIOR"
	Mock.knownSpells = { [6552] = true }
	Mock.secureActions = true
	local ns = load(scenario)
	if not ns then return end
	drive(scenario, ns)
	local ok, err = pcall(function()
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		local entry = ns.caps.moments and ns.caps.moments.byKey[KEY]
		if not entry then fail(scenario, "Pummel was not learned") return end
		ns.db.profile.moments[KEY] = true
		ns.Moments:Refresh()
		local slot = ns.Moments:Slot(entry.row.slot)
		Mock.eventSink = ns.addon
		local function pull()
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_DISABLED()
			Mock.inCombat = true
			Mock.frameEvent("PLAYER_REGEN_DISABLED")
			Mock.advance(0.2)
			Mock.runTimers(0)
		end
		local function release()
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_ENABLED()
			Mock.advance(0.2)
			Mock.runTimers(0)
		end
		body(ns, slot, pull, release)
	end)
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

do
	local scenario = "combat-clickthrough: off by default, an armed card takes the mouse in a fight"
	run(scenario, function(ns, slot, pull, release)
		if ns.db.profile.moments.clickThrough ~= false then
			fail(scenario, "the switch is not off in a new profile: " .. tostring(ns.db.profile.moments.clickThrough))
		end
		if not slot.button:IsMouseEnabled() then fail(scenario, "an armed card takes no click out of a fight") end
		pull()
		if not slot.button:IsMouseEnabled() then fail(scenario, "with the switch off the card took no click in the fight") end
		if not slot.cover:IsShown() then fail(scenario, "with the switch off a dark card has no cover at the pull") end
		release()
		if not slot.button:IsMouseEnabled() then fail(scenario, "the card lost the mouse after the fight") end
	end)
end

do
	local scenario = "combat-clickthrough: on, the card takes no click from the pull and the cover stays down"
	run(scenario, function(ns, slot, pull, release)
		ns.db.profile.moments.clickThrough = true
		-- Out of a fight nothing changes until the pull.
		ns.Moments:Refresh()
		if not slot.button:IsMouseEnabled() then fail(scenario, "the switch took the mouse out of a fight") end
		pull()
		if slot.button:IsMouseEnabled() then fail(scenario, "with the switch on the card still took the mouse at the pull") end
		if slot.cover:IsShown() then fail(scenario, "with the switch on the cover is up, catching clicks meant for the world") end
		-- A cast lights it, and it still takes no click and gets no cover.
		Mock.deliver(ns.Moments:Frame(), "UNIT_SPELLCAST_START", "target")
		Mock.advance(0.2)
		Mock.runTimers(0)
		if slot.button:IsMouseEnabled() or slot.cover:IsShown() then
			fail(scenario, "a card that lit in the fight took the mouse or put its cover up")
		end
		release()
		ns.Moments:Refresh()
		if not slot.button:IsMouseEnabled() then fail(scenario, "after the fight the card did not take the mouse again") end
	end)
end

do
	local scenario = "combat-clickthrough: out of a fight the card takes the mouse whatever the switch"
	run(scenario, function(ns, slot, pull, release)
		for _, value in ipairs({ true, false }) do
			ns.db.profile.moments.clickThrough = value
			ns.Moments:Refresh()
			if not slot.button:IsMouseEnabled() or slot.mouseOn ~= true then
				fail(scenario, "with the switch " .. tostring(value) .. " the card takes no click out of a fight")
			end
		end
		-- Switched on mid-fight: the client allows no change, so nothing moves.
		ns.db.profile.moments.clickThrough = false
		pull()
		ns.db.profile.moments.clickThrough = true
		ns.Moments:Refresh()
		if not slot.button:IsMouseEnabled() then fail(scenario, "the switch changed a card's mouse under the lockdown") end
		release()
	end)
end

do
	local scenario = "combat-clickthrough: the option is on the Combat page and in the reset list"
	run(scenario, function(ns, slot)
		local option = H.findOption(ns.optionsTable, "combatActionClickThrough")
		if not option then fail(scenario, "no combatActionClickThrough option") return end
		if ns.WindowUI.PageOf("appearance.combatActionClickThrough") ~= "combat" then
			fail(scenario, "the switch is not on the Combat page: " .. tostring(ns.WindowUI.PageOf("appearance.combatActionClickThrough")))
		end
		if option.get() ~= false then fail(scenario, "the option reads on in a new profile") end
		option.set({ "appearance", "combatActionClickThrough" }, true)
		if ns.db.profile.moments.clickThrough ~= true or option.get() ~= true then
			fail(scenario, "the option does not write moments.clickThrough")
		end
		local listed = {}
		for _, path in ipairs(ns.OptionsPage.RESET.combat or {}) do listed[path] = true end
		if not listed["moments.clickThrough"] then fail(scenario, "Reset this page on Combat leaves the switch alone") end
		local pages = ns.WindowLayout and ns.WindowLayout.pages or {}
		local found = false
		for _, section in ipairs(pages.combat and pages.combat.sections or {}) do
			for _, item in ipairs(section.items or {}) do
				if item == "appearance.combatActionClickThrough" then found = true end
			end
		end
		if not found then fail(scenario, "the Combat page layout does not list the switch") end
	end)
end
