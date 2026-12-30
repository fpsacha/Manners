-- Detected combat actions: every class gets a learned, opt-in action on each
-- client, and none is active before the player enables it.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- A learned action that is not the interrupt, whatever this client calls it.
local function otherThanPummel(ns)
	-- Every rank this client's warrior rows name, known: the ids differ by client.
	for _, row in ipairs(ns.MOMENTS and ns.MOMENTS.WARRIOR or {}) do
		for _, id in ipairs(row.ranks or {}) do Mock.knownSpells[id] = true end
	end
	ns.Guard("probe combat actions", ns.ProbeCapabilities)
	for _, entry in ipairs(ns.caps.moments and ns.caps.moments.list or {}) do
		if entry.row and entry.row.key ~= "combat-interrupt-pummel" and not entry.row.calm then return entry end
	end
	return nil
end

local ALL = {
	[ "camelot" ] = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" },
	vanilla = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" },
	tbc = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" },
	mists = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK",
		"DRUID", "MONK" },
	mainline = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN", "MAGE", "WARLOCK",
		"DRUID", "MONK", "DEMONHUNTER", "EVOKER" },
}

do
	-- The defensives a class reaches for when low: each on the list once, as
	-- Forever's spell book names it.
	local scenario = "combat-actions: Forever lists every class's emergency defensives once"
	Mock.reset()
	local ns = load(scenario)
	if ns then
		local want = {
			WARRIOR = "combat-self_defense-shield-wall", MAGE = "combat-self_defense-mana-shield",
			HUNTER = "combat-self_defense-feign-death", ROGUE = "combat-self_defense-vanish",
			PRIEST = "combat-target_heal-power-word-shield", PALADIN = "combat-target_heal-blessing-of-protection",
			DRUID = "combat-self_defense-barkskin",
		}
		for class, rows in pairs(ns.MOMENT_SETS and ns.MOMENT_SETS.camelot or {}) do
			local keys, names = {}, {}
			for _, row in ipairs(rows) do
				keys[row.key] = true
				local name = row.key:gsub("^combat%-[%w_]+%-", "")
				if row.key:find("^combat%-") then
					if names[name] then fail(scenario, class .. " lists " .. name .. " twice") end
					names[name] = true
				end
			end
			if want[class] and not keys[want[class]] then fail(scenario, class .. " has no " .. want[class]) end
		end
	end
end

do
	local scenario = "combat-actions: a priest with base Flash Heal keeps the target-heal action"
	for _, flavour in ipairs({ "tbc", "mists", "mainline" }) do
		Mock.reset()
		Mock.setFlavour(flavour)
		Mock.class = "PRIEST"
		Mock.knownSpells = { [2061] = true }
		local ns = load(scenario)
		if ns then
			drive(scenario, ns)
			ns.Guard("probe combat actions", ns.ProbeCapabilities)
			local found = false
			for _, entry in ipairs(ns.caps.moments and ns.caps.moments.list or {}) do
				local row = entry.row
				if row and row.category == "target_heal" and row.key:find("flash%-heal") then
					found = true
				end
			end
			if not found then fail(scenario, flavour .. " lost the target-heal row for spell 2061") end
		end
		Mock.reset()
	end
end

local scenario = "combat-actions: every client and class has an off-by-default detected action"
Mock.reset()
local ns = load(scenario)
if ns then
	drive(scenario, ns)
	if not (ns.MOMENTS and ns.MOMENT_SETS and ns.MOMENT_DEFAULTS) then
		fail(scenario, "Manners: Combat did not expose its action catalog")
	else
		for flavour, classes in pairs(ALL) do
			local set = ns.MOMENT_SETS[flavour]
			if not set then
				fail(scenario, flavour .. " has no combat-action set")
			else
				for _, class in ipairs(classes) do
					local rows = set[class]
					if not (rows and #rows > 0) then
						fail(scenario, flavour .. " " .. class .. " has no detected combat action")
					else
						local seen = {}
						local seenRanks = {}
						for _, row in ipairs(rows) do
							local category = row.category
							local valid = category == nil or category == "interrupt" or category == "enemy_dispel"
								or category == "self_heal" or category == "target_heal" or category == "party_heal"
								or category == "self_defense" or category == "enemy_self_heal" or category == "self_resource"
								or category == "target_freedom" or category == "self_buff" or category == "self_warning"
							if not valid then fail(scenario, flavour .. " " .. class .. " has unsupported " .. tostring(category)) end
							if not (row.slot >= 1 and row.slot <= 64) then
								fail(scenario, flavour .. " " .. class .. " " .. row.key .. " uses slot " .. tostring(row.slot))
							end
							for _, need in ipairs(row.needs or {}) do
								if type(ns.Sense[need]) ~= "function" then
									fail(scenario, row.key .. " asks for an unimplemented signal " .. need)
								end
							end
							if ns.MOMENT_DEFAULTS[row.key] ~= false then
								fail(scenario, flavour .. " " .. class .. " " .. row.key .. " is on by default")
							end
							if seen[row.slot] then
								fail(scenario, flavour .. " " .. class .. " uses action slot " .. row.slot .. " twice")
							end
							seen[row.slot] = true
							for _, rank in ipairs((row.own or row.watch) and {} or row.ranks or {}) do
								if seenRanks[rank] then
									fail(scenario, flavour .. " " .. class .. " lists spell " .. rank .. " in more than one action")
								end
								seenRanks[rank] = true
							end
						end
					end
				end
			end
		end
		for key, value in pairs(ns.MOMENT_DEFAULTS) do
			if value ~= false and key ~= "health" and key ~= "mana" then
				fail(scenario, key .. " has default " .. tostring(value))
			end
		end
		for slot = 1, 64 do
			if ns.Moments:Button(slot) then fail(scenario, "action slot " .. slot .. " was made while everything is off") end
		end
	end
end
Mock.reset()

do
	scenario = "combat-actions: enabling a learned action exposes its option and one secure button"
	Mock.reset()
	Mock.setFlavour("camelot")
	Mock.class = "WARRIOR"
	Mock.knownSpells = { [6552] = true }
	Mock.secureActions = true
	ns = load(scenario)
	if ns then
		drive(scenario, ns)
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		local key = "combat-interrupt-pummel"
		if not ns.Moments.Has(key) then
			local rows = ns.MOMENTS.WARRIOR or {}
			local listed = {}
			for _, row in ipairs(rows) do listed[#listed + 1] = row.key end
			fail(scenario, "the learned warrior interrupt was not discovered: " .. table.concat(listed, ", "))
		end
		local option = H.findOption(ns.optionsTable, "momentCombat_interrupt_pummel")
		if ns.WindowUI.PageOf("appearance.momentCombat_interrupt_pummel") ~= "combat" then
			fail(scenario, "the generated action is not on the Combat page")
		end
		if ns.WindowUI.PageOf("appearance.combatActionHealth") ~= "combat"
			or ns.WindowUI.PageOf("appearance.combatActionMove") ~= "combat" then
			fail(scenario, "the one combat prompt controls are not on the Combat page")
		end
		if H.findOption(ns.optionsTable, "momentCombat_interrupt_pummelKey") then
			fail(scenario, "the one combat prompt still exposes a per-action key")
		end
		if not option or (option.hidden and option.hidden()) then
			fail(scenario, "the learned Pummel action has no visible option")
		else
			option.set({ "appearance", "momentCombat_interrupt_pummel" }, true)
			Mock.runTimers(0)
			local entry = ns.caps.moments and ns.caps.moments.byKey[key]
			local button = entry and ns.Moments:Button(entry.row.slot)
			if not button then
				local errors = {}
				for _, err in ipairs(ns.errors or {}) do errors[#errors + 1] = tostring(err.where) .. ": " .. tostring(err.err) end
				fail(scenario, "enabling Pummel did not make its secure button (" .. table.concat(errors, " / ") .. ")")
			else
				local macro = button:GetAttribute("macrotext1")
				local name = ns.Moments.NameOf(key)
				if not (type(macro) == "string" and macro:find("/cast " .. tostring(name), 1, true)) then
					fail(scenario, "Pummel button macro is " .. tostring(macro))
				end
				if button._width ~= 68 or button._height ~= 68 then
					fail(scenario, "one card is not 68 a side: " .. tostring(button._width))
				end
				local hit = button._hitRect
				if not button:IsMouseEnabled() or not (hit and hit[1] == 0 and hit[2] == 0
					and hit[3] == 0 and hit[4] == 0) then
					fail(scenario, "the combat prompt did not keep the whole panel clickable")
				end
			end
			local frame = H.findOption(ns.optionsTable, "combatActionFrame")
			local words = H.findOption(ns.optionsTable, "combatActionWords")
			local size = H.findOption(ns.optionsTable, "combatActionSize")
			local place = H.findOption(ns.optionsTable, "combatActionPlace")
			local sound = H.findOption(ns.optionsTable, "combatActionSound")
			if not (frame and words and size and place and sound) then
				fail(scenario, "the frame, word, size, place or sound of the cards has no control")
			end
			local dressed = ns.Moments:Slot(ns.caps.moments.byKey[key].row.slot)
			local listed = 0
			for _ in pairs(frame.values) do listed = listed + 1 end
			if listed ~= 19 or frame.sorting[1] ~= "plain" or #frame.sorting ~= 19 then
				fail(scenario, "the frames on offer are not Plain gold and the eighteen: " .. listed)
			end
			frame.set(nil, "frostbite")
			if not dressed.card.shot:IsShown() or dressed.card.gold:IsShown() then fail(scenario, "a frame picked is not worn at once") end
			frame.set(nil, "plain")
			if dressed.card.shot:IsShown() then fail(scenario, "Plain gold did not come back") end
			words.set(nil, false)
			if dressed.word:IsShown() then fail(scenario, "Word under card off left the word") end
			words.set(nil, true)
			if size.get() ~= 56 then fail(scenario, "the size on show is " .. tostring(size.get())) end
			size.set(nil, 70)
			if dressed.button._width ~= 82 then fail(scenario, "a size picked is not worn at once") end
			place.set(nil, "left")
			if dressed.placedAt[1] > -200 then fail(scenario, "Left did not put the card at your left") end
			local reset = H.findOption(ns.optionsTable, "combatActionReset")
			if reset.hidden() then fail(scenario, "Reset position is hidden after the row was moved") end
			reset.func()
			if ns.db.profile.moments.row.place ~= "under" or ns.db.profile.moments.row.size then fail(scenario, "Reset position did not put the row back") end
			if not reset.hidden() then fail(scenario, "Reset position shows with nothing moved") end
			sound.set(nil, true)
			if ns.db.profile.moments.alertSound ~= true then fail(scenario, "the sound was not kept") end
			local strata = {}
			local liftedButton = ns.Moments:Button(ns.caps.moments.byKey[key].row.slot)
			if liftedButton then
				local realStrata = liftedButton.SetFrameStrata
				liftedButton.SetFrameStrata = function(self, s, ...)
					strata[#strata + 1] = s
					if realStrata then return realStrata(self, s, ...) end
				end
			end
			local rowFrame = ns.Moments.Row.Frame()
			ns.Moments.ToggleMove()
			if not (ns.Moments.Moving() and rowFrame:IsMouseEnabled()) then
				fail(scenario, "the row could not be dragged in the move")
			end
			if strata[#strata] ~= "FULLSCREEN_DIALOG" then
				fail(scenario, "the preview is drawn under the options window: " .. tostring(strata[#strata]))
			end
			local move = H.findOption(ns.optionsTable, "combatActionMove")
			if not move or move.name() ~= "Done moving" then
				fail(scenario, "the move button does not offer Done moving while the preview is up")
			end
			Mock.runTimers(10)
			if not ns.Moments.Previewing() then
				fail(scenario, "the preview closed on its own before the player finished moving it")
			end
			frame.set(nil, "frostbite")
			if not ns.Moments.Previewing() then
				fail(scenario, "changing the frame ended the move")
			end
			frame.set(nil, "plain")
			move.func()
			if ns.Moments.Previewing() or move.name() ~= "Move" then
				fail(scenario, "Done moving did not end the preview")
			end
			if strata[#strata] ~= "MEDIUM" then
				fail(scenario, "the prompt stayed over every window after the preview: " .. tostring(strata[#strata]))
			end
			-- Shown to be tried, not moved: nothing in it takes a drag, and nothing casts.
			if not ns.Moments.Preview() then fail(scenario, "SKIPPED -- nothing to show") end
			if rowFrame:IsMouseEnabled() then fail(scenario, "cards only shown can be dragged") end
			if liftedButton:GetAttribute("type1") or not dressed.cover:IsShown() then fail(scenario, "a card only shown can cast") end
			ns.Moments.Pose({ [dressed] = true })
			if dressed.face:GetAlpha() ~= 1 or not dressed.button:IsShown() then fail(scenario, "a card posed lit is not there") end
			ns.Moments.Pose({})
			if dressed.button:IsShown() then fail(scenario, "a card posed dark is there") end
			ns.Moments.EndPreview()
			if not liftedButton:GetAttribute("type1") then fail(scenario, "the card casts nothing after it was shown") end
			local allOff = H.findOption(ns.optionsTable, "combatActionAllOff")
			local status = H.findOption(ns.optionsTable, "combatActionStatus")
			if not (allOff and status) then
				fail(scenario, "the Combat page has no status line or Turn all off")
			elseif not status.name():find("1 of 1", 1, true) then
				fail(scenario, "the status line does not count what is on: " .. tostring(status.name()))
			end
			local reset = ns.OptionsPage.RESET.combat
			local listed = {}
			for _, path in ipairs(reset or {}) do listed[path] = true end
			if not (listed["moments." .. key] and listed["moments.row.frame"]) or listed["moments.row.place"] then
				fail(scenario, "Reset this page on Combat does not put back the actions and the frame, or moves the row")
			end
			local pages = ns.WindowLayout and ns.WindowLayout.pages or {}
			local function onPage(page, path)
				for _, section in ipairs(page and page.sections or {}) do
					for _, item in ipairs(section.items or {}) do
						if item == path or (type(item) == "table" and item[1] == path) then return true end
					end
				end
			end
			for _, path in ipairs({ "appearance.fightRota", "appearance.breakFree" }) do
				if onPage(pages.fight, path) or not onPage(pages.combat, path) then
					fail(scenario, path .. " is not on the Combat page alone")
				end
			end
			-- Each kind of action's switches two to a row, as a compact list.
			for _, section in ipairs(pages.combat and pages.combat.sections or {}) do
				if section.home then
					for _, item in ipairs(section.items) do
						-- The note under the strip cards and its button are rows of their own.
						local own = item == "appearance.combatActionCureNote" or item == "appearance.combatActionCureOpen"
						if not own and (type(item) ~= "table" or item.columns ~= 2) then
							fail(scenario, section.key .. " lists an action one to a row")
							break
						end
					end
				end
			end
			ns.db.profile.moments[key] = false
			ns.Moments:Refresh()
			if ns.Moments.Previewing() or rowFrame:IsMouseEnabled() then
				fail(scenario, "turning off the last action left the drag frame over the prompt")
			end
			local shield = H.findOption(ns.optionsTable, "momentCombat_interrupt_shield_bash")
			if shield and not shield.hidden() then fail(scenario, "an unlearned Shield Bash is shown in the menu") end
		end
	end
	Mock.reset()
end

do
	scenario = "combat-actions: a generated interrupt uses a plain target-cast signal without secure writes"
	Mock.reset()
	Mock.setFlavour("camelot")
	Mock.class = "WARRIOR"
	Mock.knownSpells = { [6552] = true }
	Mock.secureActions = true
	ns = load(scenario)
	if ns then
		drive(scenario, ns)
		local savedAttack, savedCast, savedChannel, savedSound =
			rawget(_G, "UnitCanAttack"), rawget(_G, "UnitCastingInfo"), rawget(_G, "UnitChannelInfo"),
			rawget(_G, "PlaySound")
		local ok, err = pcall(function()
			ns.Guard("probe combat actions", ns.ProbeCapabilities)
			local key = "combat-interrupt-pummel"
			local entry = ns.caps.moments and ns.caps.moments.byKey[key]
			if not entry then fail(scenario, "Pummel was not learned") return end
			ns.db.profile.moments[key] = true
			ns.db.profile.moments.alertSound = true
			ns.Guard("combat action", ns.Moments.Refresh, ns.Moments)
			local button = ns.Moments:Button(entry.row.slot)
			if not button then fail(scenario, "Pummel made no button") return end
			local slotBefore = ns.Moments:Slot(entry.row.slot)
			slotBefore.inner.SetAlphaFromBoolean = function(self, value, off, on)
				self._hiddenAlpha = (value == Mock.SECRET and off) or on
				return self
			end
			ns.Sense.Probe(slotBefore.inner)
			Mock.protect(button)
			Mock.protectedCalls = {}
			Mock.eventSink = ns.addon
			local casting, sounds = false, 0
			rawset(_G, "PlaySound", function() sounds = sounds + 1 end)
			rawset(_G, "UnitCanAttack", function() return true end)
			rawset(_G, "UnitCastingInfo", function()
				if casting then return "Dangerous Cast", "", 0, 0, 2000, false, nil, Mock.SECRET end
			end)
			rawset(_G, "UnitChannelInfo", function() return nil end)
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_DISABLED()
			Mock.inCombat = true
			Mock.frameEvent("PLAYER_REGEN_DISABLED")
			Mock.advance(0.2)
			Mock.runTimers(0)
			Mock.timers = {}
			local units = ns.Moments:Frame().unitEvents["UNIT_SPELLCAST_START"]
			if not (units and units[1] == "target") then
				fail(scenario, "Pummel did not register target-cast events for target")
			end
			casting = true
			local heard = Mock.deliver(ns.Moments:Frame(), "UNIT_SPELLCAST_START", "target")
			if not heard then fail(scenario, "the Pummel action did not register the target cast event") end
			Mock.advance(0.2)
			local slot = ns.Moments:Slot(entry.row.slot)
			if not slot or slot.state ~= "lit" then
				fail(scenario, "Pummel did not light for a target cast with secret interruptibility: " .. tostring(slot and slot.why))
			end
			if slot.cover:IsShown() or not button:IsMouseEnabled() then
				fail(scenario, "the interrupt still needed a first reveal click instead of casting at once")
			end
			if sounds ~= 1 then
				fail(scenario, "a newly selected combat need did not play exactly one alert sound")
			end
			if #Mock.protectedCalls > 0 then
				fail(scenario, "combat changed protected attributes: " .. table.concat(Mock.protectedCalls, ", "))
			end
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_ENABLED()
		end)
		Mock.inCombat = false
		rawset(_G, "UnitCanAttack", savedAttack)
		rawset(_G, "UnitCastingInfo", savedCast)
		rawset(_G, "UnitChannelInfo", savedChannel)
		rawset(_G, "PlaySound", savedSound)
		Mock.reset()
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end
	Mock.reset()
end

do
	scenario = "combat-actions: generated friend, group, resource and own-aura signals read plain state"
	Mock.reset()
	Mock.class = "PRIEST"
	ns = load(scenario)
	if ns then
		drive(scenario, ns)
		local saved, names = {}, { "UnitExists", "UnitCanAssist", "UnitIsDeadOrGhost", "UnitHealth", "UnitHealthMax",
			"UnitPower", "UnitPowerMax", "UnitPowerType", "UnitPowerPercent", "GetNumGroupMembers", "IsInRaid",
			"UnitGUID", "C_UnitAuras" }
		for _, name in ipairs(names) do
			saved[name] = rawget(_G, name)
		end
		local ok, err = pcall(function()
			rawset(_G, "UnitExists", function() return true end)
			rawset(_G, "UnitCanAssist", function() return true end)
			rawset(_G, "UnitIsDeadOrGhost", function() return false end)
			rawset(_G, "UnitHealth", function(unit) return unit == "party1" and 5 or 100 end)
			rawset(_G, "UnitHealthMax", function() return 100 end)
			local power = 10
			rawset(_G, "UnitPower", function() return power end)
			rawset(_G, "UnitPowerMax", function() return 100 end)
			rawset(_G, "UnitPowerType", function() return 0 end)
			rawset(_G, "UnitPowerPercent", nil)
			rawset(_G, "GetNumGroupMembers", function() return 2 end)
			rawset(_G, "IsInRaid", function() return false end)
			rawset(_G, "UnitGUID", function(unit) return "Player-" .. unit end)
			local aura = nil
			rawset(_G, "C_UnitAuras", { GetUnitAuraBySpellID = function() return aura end })
			local slot = { row = { ranks = { 17 } } }
			if ns.Sense.friendly(slot) ~= "yes" then fail(scenario, "a friendly target was not accepted") end
			if ns.Sense.friendlowhealth(slot) ~= "no" then fail(scenario, "a healthy friendly target was called low") end
			if ns.Sense.partylowhealth(slot) ~= "yes" then fail(scenario, "a low-health group member was missed") end
			if ns.Sense.lowpower(slot) ~= "yes" then fail(scenario, "low primary resource was missed") end
			power = 30
			ns.db.profile.moments.mana = 40
			if ns.Sense.lowpower(slot) ~= "yes" then
				fail(scenario, "the Resource below setting was ignored for primary resource")
			end
			if ns.Sense.missingown(slot) ~= "yes" then fail(scenario, "a missing own protection was missed") end
			aura = { spellId = 17 }
			if ns.Sense.missingown(slot) ~= "no" then fail(scenario, "an active own protection was called missing") end
			-- Hidden, an aura is answered with nothing (Blizzard's SecretPredicatesDocumentation:
			-- RequiresNonSecretAura): just cast, it is taken to be on you, for half a minute.
			aura = nil
			local secrets, hides = rawget(_G, "C_Secrets"), true
			rawset(_G, "C_Secrets", { ShouldSpellAuraBeSecret = function() return hides end })
			slot.id, slot.castAt = 17, GetTime()
			if ns.Sense.missingown(slot) ~= "no" then fail(scenario, "a shield just cast is asked for again where the game hides it") end
			hides = false
			if ns.Sense.missingown(slot) ~= "yes" then fail(scenario, "one the game plainly says is off is taken to be on") end
			hides = true
			Mock.advance(31)
			if ns.Sense.missingown(slot) ~= "yes" then fail(scenario, "half a minute on it is never asked for again") end
			rawset(_G, "C_Secrets", secrets)
			slot.id, slot.castAt = nil, nil
			rawset(_G, "C_UnitAuras", {
				GetUnitAuraBySpellID = function() error("aura read refused") end,
			})
			if ns.Sense.missingown(slot) ~= "blind" then
				fail(scenario, "a refused own-aura read was treated as no protection")
			end
		end)
		for _, name in ipairs(names) do rawset(_G, name, saved[name]) end
		Mock.reset()
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end
	Mock.reset()
end

do
	scenario = "combat-actions: simultaneous needs each show in their own place, with no secure frame raised in a fight"
	Mock.reset()
	Mock.setFlavour("camelot")
	Mock.class = "WARRIOR"
	Mock.knownSpells = { [6552] = true, [72] = true }
	Mock.secureActions = true
	ns = load(scenario)
	if ns then
		drive(scenario, ns)
		local savedAttack, savedCast, savedChannel =
			rawget(_G, "UnitCanAttack"), rawget(_G, "UnitCastingInfo"), rawget(_G, "UnitChannelInfo")
		local ok, err = pcall(function()
			ns.Guard("probe combat actions", ns.ProbeCapabilities)
			local pummel = ns.caps.moments and ns.caps.moments.byKey["combat-interrupt-pummel"]
			local bash = ns.caps.moments and ns.caps.moments.byKey["combat-interrupt-shield-bash"]
			if not (pummel and bash) then fail(scenario, "both warrior interrupts were not learned") return end
			ns.db.profile.moments[pummel.row.key] = true
			ns.db.profile.moments[bash.row.key] = true
			ns.Moments:Refresh()
			local first, second = ns.Moments:Button(pummel.row.slot), ns.Moments:Button(bash.row.slot)
			local firstSlot, secondSlot = ns.Moments:Slot(pummel.row.slot), ns.Moments:Slot(bash.row.slot)
			Mock.protect(first)
			Mock.protect(second)
			Mock.protectedCalls = {}
			Mock.eventSink = ns.addon
			local casting = true
			rawset(_G, "UnitCanAttack", function() return true end)
			rawset(_G, "UnitCastingInfo", function()
				if casting then return "Dangerous Cast", "", 0, 0, 2000, false, nil, false end
			end)
			rawset(_G, "UnitChannelInfo", function() return nil end)
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_DISABLED()
			Mock.inCombat = true
			Mock.frameEvent("PLAYER_REGEN_DISABLED")
			Mock.advance(0.2)
			Mock.runTimers(0)
			Mock.advance(0.3)
			ns.Moments:Fader().scripts.OnUpdate(ns.Moments:Fader(), 0.3)
			local chosen = ns.Moments.selected
			if not chosen or chosen.row.key ~= pummel.row.key then
				fail(scenario, "the priority action was not the one combat prompt")
			end
			if firstSlot.face:GetAlpha() ~= 1 or secondSlot.face:GetAlpha() ~= 1 then
				fail(scenario, "two needed actions did not both show")
			end
			if firstSlot.cover:IsShown() or secondSlot.cover:IsShown() then
				fail(scenario, "a card that shows keeps its cover, so its click does nothing")
			end
			local pummelPoint, bashPoint = first.points[1], second.points[1]
			if not (pummelPoint and bashPoint and pummelPoint[2] == ns.Moments.Row.Frame()
				and bashPoint[2] == ns.Moments.Row.Frame() and pummelPoint[4] ~= bashPoint[4]) then
				fail(scenario, "two actions share one place, so only the one on top could take a click")
			end
			if #Mock.protectedCalls > 0 then
				fail(scenario, "routing changed a protected action in combat: " .. table.concat(Mock.protectedCalls, ", "))
			end
			casting = false
			if not Mock.deliver(ns.Moments:Frame(), "UNIT_SPELLCAST_STOP", "target") then
				fail(scenario, "the stop event was no longer registered on the target")
			end
			Mock.advance(0.2)
			Mock.runTimers(0)
			Mock.advance(0.3)
			ns.Moments:Fader().scripts.OnUpdate(ns.Moments:Fader(), 0.3)
			if ns.Moments.selected or firstSlot.face:GetAlpha() ~= 0
				or secondSlot.face:GetAlpha() ~= 0 then
				fail(scenario, ("the combat prompt stayed visible without a detected need: selected %s, levels %s/%s, alpha %s/%s")
					:format(tostring(ns.Moments.selected and ns.Moments.selected.row.key) .. " state "
						.. tostring(firstSlot.state) .. "/" .. tostring(secondSlot.state),
						tostring(first:GetFrameLevel()), tostring(second:GetFrameLevel()),
						tostring(firstSlot.face:GetAlpha()), tostring(secondSlot.face:GetAlpha())))
			end
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_ENABLED()
		end)
		Mock.inCombat = false
		rawset(_G, "UnitCanAttack", savedAttack)
		rawset(_G, "UnitCastingInfo", savedCast)
		rawset(_G, "UnitChannelInfo", savedChannel)
		Mock.reset()
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end
	Mock.reset()
end

do
	-- 1.16.1 hung a secure marker under a plain frame on each card and showed or
	-- hid that frame on every repaint of a fight. The client counts a frame that
	-- holds or anchors a protected one as protected itself, so each repaint was
	-- refused (ADDON_ACTION_BLOCKED in Moments.lua's Route, reported on CurseForge).
	scenario = "combat-actions: a fight's repaints touch no frame the client counts as protected"
	Mock.reset()
	Mock.setFlavour("camelot")
	Mock.class = "WARRIOR"
	Mock.knownSpells = { [6552] = true, [72] = true }
	Mock.secureActions = true
	ns = load(scenario)
	if ns then
		drive(scenario, ns)
		local savedAttack, savedCast, savedChannel =
			rawget(_G, "UnitCanAttack"), rawget(_G, "UnitCastingInfo"), rawget(_G, "UnitChannelInfo")
		local ok, err = pcall(function()
			ns.Guard("probe combat actions", ns.ProbeCapabilities)
			local pummel = ns.caps.moments and ns.caps.moments.byKey["combat-interrupt-pummel"]
			local bash = ns.caps.moments and ns.caps.moments.byKey["combat-interrupt-shield-bash"]
			if not (pummel and bash) then fail(scenario, "both warrior interrupts were not learned") return end
			ns.db.profile.moments[pummel.row.key] = true
			ns.db.profile.moments[bash.row.key] = true
			ns.Moments:Refresh()
			Mock.protectSecure = true
			local painted = {}
			for _, slot in ipairs({ ns.Moments:Slot(pummel.row.slot), ns.Moments:Slot(bash.row.slot) }) do
				for _, field in ipairs({ "face", "cover", "hint", "inner", "mark" }) do
					if slot[field] then painted[#painted + 1] = { slot = slot, field = field } end
				end
			end
			for _, it in ipairs(painted) do
				if Mock.isProtected(it.slot[it.field]) then
					fail(scenario, ("the card's %s holds a secure frame, so the client refuses every change to it in a fight")
						:format(it.field))
				end
			end
			Mock.protectedCalls = {}
			Mock.eventSink = ns.addon
			local casting = true
			rawset(_G, "UnitCanAttack", function() return true end)
			rawset(_G, "UnitCastingInfo", function()
				if casting then return "Dangerous Cast", "", 0, 0, 2000, false, nil, false end
			end)
			rawset(_G, "UnitChannelInfo", function() return nil end)
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_DISABLED()
			Mock.inCombat = true
			Mock.frameEvent("PLAYER_REGEN_DISABLED")
			Mock.advance(0.2)
			Mock.runTimers(0)
			if not ns.Moments.selected then fail(scenario, "no card lit for the cast, so nothing was repainted") end
			casting = false
			Mock.deliver(ns.Moments:Frame(), "UNIT_SPELLCAST_STOP", "target")
			Mock.advance(0.2)
			Mock.runTimers(0)
			casting = true
			Mock.deliver(ns.Moments:Frame(), "UNIT_SPELLCAST_START", "target")
			Mock.advance(0.2)
			Mock.runTimers(0)
			if #Mock.protectedCalls > 0 then
				fail(scenario, "Lua changed a frame the client counts as protected in a fight: "
					.. table.concat(Mock.protectedCalls, ", "))
			end
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_ENABLED()
		end)
		Mock.inCombat = false
		rawset(_G, "UnitCanAttack", savedAttack)
		rawset(_G, "UnitCastingInfo", savedCast)
		rawset(_G, "UnitChannelInfo", savedChannel)
		Mock.reset()
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end
	Mock.reset()
end

do
	scenario = "combat-actions: suspending and restoring Combat restores the pull listener"
	Mock.reset()
	Mock.class = "WARRIOR"
	Mock.knownSpells = { [6552] = true }
	ns = load(scenario)
	if ns then
		drive(scenario, ns)
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		ns.db.profile.moments["combat-interrupt-pummel"] = true
		ns.Moments:Refresh()
		local function listens()
			local events = ns.Moments:Frame() and ns.Moments:Frame().events
			return events ~= nil and events.PLAYER_REGEN_DISABLED ~= nil
		end
		-- The game's own switches for an addon: without them the module cannot
		-- be switched off at all, and nothing below would have been restored.
		local states, realC = {}, rawget(_G, "C_AddOns")
		rawset(_G, "C_AddOns", {
			GetAddOnEnableState = function(folder) return states[folder] or 2 end,
			EnableAddOn = function(folder) states[folder] = 2 end,
			DisableAddOn = function(folder) states[folder] = 0 end,
		})
		if not listens() then fail(scenario, "the combat action frame never had PLAYER_REGEN_DISABLED") end
		MannersAPI:SetModuleEnabled("combat", false)
		if listens() then fail(scenario, "switched off, the combat action frame still listens for the pull") end
		MannersAPI:SetModuleEnabled("combat", true)
		if not listens() then
			fail(scenario, "the combat action frame did not regain PLAYER_REGEN_DISABLED")
		end
		rawset(_G, "C_AddOns", realC)
	end
	Mock.reset()
end

do
	scenario = "combat-actions: generated categories keep dangerous and pet-owned spells correct"
	Mock.reset()
	Mock.setFlavour("mists")
	Mock.class = "WARLOCK"
	Mock.knownSpells = {}
	ns = load(scenario)
	if ns then
		drive(scenario, ns)
		local life
		for _, row in ipairs(ns.MOMENT_SETS.mists.WARLOCK or {}) do
			if row.key == "combat-self_resource-life-tap" then life = row end
			if row.key == "combat-self_defense-life-tap" then fail(scenario, "Life Tap became a low-health defense") end
		end
		if not life or not table.concat(life.needs, ","):find("healthabove", 1, true) then
			fail(scenario, "Life Tap has no health guard")
		end
		local book = rawget(_G, "C_SpellBook")
		rawset(_G, "C_SpellBook", {
			IsSpellKnown = function(id, bank) return id == 132409 and bank == 1 end,
			IsSpellInSpellBook = function(id, bank) return id == 132409 and bank == 1 end,
		})
		ns.Guard("probe pet combat actions", ns.ProbeCapabilities)
		rawset(_G, "C_SpellBook", book)
		if not ns.Moments.Has("combat-interrupt-spell-lock") then
			fail(scenario, "Spell Lock was not learned from the pet spellbook")
		else
			local entry = ns.caps.moments.byKey["combat-interrupt-spell-lock"]
			ns.db.profile.moments[entry.row.key] = true
			ns.Moments:Refresh()
			local units = ns.Moments:Frame().unitEvents["UNIT_SPELLCAST_SUCCEEDED"]
			local player, pet = false, false
			for _, unit in ipairs(units or {}) do
				player = player or unit == "player"
				pet = pet or unit == "pet"
			end
			if not (player and pet) then fail(scenario, "pet successful casts are not registered") end
			local now = GetTime()
			Mock.deliver(ns.Moments:Frame(), "UNIT_SPELLCAST_SUCCEEDED", "pet", "cast-guid", entry.id)
			if (ns.Moments:Slot(entry.row.slot).readyAt or 0) <= now then
				fail(scenario, "a pet cast did not start Spell Lock's own cooldown")
			end
		end
		local hunter
		for _, row in ipairs(ns.MOMENT_SETS.mainline.HUNTER or {}) do
			if row.key == "combat-self_heal-exhilaration" then
				hunter = row.ranks[1] == 109304
			end
		end
		if not hunter then fail(scenario, "the learned Exhilaration self-heal rank was merged into another trigger") end
		for _, row in ipairs(ns.MOMENT_SETS.mainline.WARLOCK or {}) do
			for _, rank in ipairs(row.ranks or {}) do
				if rank == 1233448 then
					fail(scenario, "a pet-targeted resource spell was made into a self cast")
				end
			end
		end
		local dawn
		for _, row in ipairs(ns.MOMENT_SETS.mists.PALADIN or {}) do
			if row.ranks[1] == 85222 then dawn = row end
		end
		if not dawn or dawn.partyOnly == true then
			fail(scenario, "Light of Dawn was incorrectly restricted to one raid subgroup")
		end
	end
	Mock.reset()
end

do
	scenario = "combat-actions: one click casts where only the game knows; a dark card swallows it"
	Mock.reset()
	Mock.class = "WARRIOR"
	Mock.knownSpells = { [6552] = true, [2565] = true }
	ns = load(scenario)
	if ns then
		drive(scenario, ns)
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		local defense = otherThanPummel(ns)
		if not defense then fail(scenario, "the action was not learned") return end
		ns.db.profile.moments[defense.row.key] = true
		ns.Moments:Refresh()
		local slot = ns.Moments:Slot(defense.row.slot)
		ns.Sense.fighting = true
		slot.state, slot.mouseOn = "game", true
		ns.Moments.Route()
		if ns.Moments.CoverWanted(slot) or slot.cover:IsShown() then
			fail(scenario, "a cover stands over a card the game shows, so a click does nothing")
		end
		slot.state = "dark"
		if not ns.Moments.CoverWanted(slot) then
			fail(scenario, "no cover over a dark card, so a click there would cast")
		end
		local interrupt = ns.caps.moments.byKey["combat-interrupt-pummel"]
		if interrupt then
			ns.db.profile.moments[interrupt.row.key] = true
			ns.Moments:Refresh()
			local urgent = ns.Moments:Slot(interrupt.row.slot)
			slot.state, urgent.state = "lit", "lit"
			ns.Moments.Route()
			if ns.Moments.selected ~= urgent then
				fail(scenario, "with two actions lit, the less urgent one took the prompt")
			end
		else
			fail(scenario, "Pummel was not learned")
		end
		ns.Sense.fighting = false
	end
	Mock.reset()
end

do
	scenario = "combat-actions: a party heal does not light for another raid subgroup"
	Mock.reset()
	Mock.class = "PRIEST"
	ns = load(scenario)
	if ns then
		drive(scenario, ns)
		local saved = {}
		for _, name in ipairs({ "IsInRaid", "GetNumGroupMembers", "GetRaidRosterInfo", "UnitIsUnit",
			"UnitExists", "UnitIsDeadOrGhost", "UnitHealth", "UnitHealthMax", "UnitGUID" }) do
			saved[name] = rawget(_G, name)
		end
		rawset(_G, "IsInRaid", function() return true end)
		rawset(_G, "GetNumGroupMembers", function() return 6 end)
		rawset(_G, "GetRaidRosterInfo", function(index)
			return "Raider " .. index, "CLASS", index == 6 and 2 or 1
		end)
		rawset(_G, "UnitIsUnit", function(unit) return unit == "raid1" or unit == "player" end)
		rawset(_G, "UnitExists", function() return true end)
		rawset(_G, "UnitIsDeadOrGhost", function() return false end)
		rawset(_G, "UnitHealth", function(unit) return unit == "raid6" and 5 or 100 end)
		rawset(_G, "UnitHealthMax", function() return 100 end)
		rawset(_G, "UnitGUID", function(unit) return "guid-" .. unit end)
		local partyOnly = { row = { partyOnly = true } }
		local anyGroup = { row = {} }
		if ns.Sense.partylowhealth(partyOnly) ~= "no" then
			fail(scenario, "another raid subgroup lit a party-only heal")
		end
		if ns.Sense.partylowhealth(anyGroup) ~= "yes" then
			fail(scenario, "raid-wide fallback no longer reaches a low raid member")
		end
		for name, value in pairs(saved) do rawset(_G, name, value) end
	end
	Mock.reset()
end

do
	scenario = "combat-actions: moving the prompt puts the settings away and brings them back"
	Mock.reset()
	Mock.setFlavour("camelot")
	Mock.class = "WARRIOR"
	Mock.knownSpells = { [6552] = true }
	Mock.secureActions = true
	ns = load(scenario)
	if ns then
		drive(scenario, ns)
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		local key = "combat-interrupt-pummel"
		ns.db.profile.moments[key] = true
		ns.Moments:Refresh()
		ns.OpenOptions("combat")
		local move = H.findOption(ns.optionsTable, "combatActionMove")
		if not (move and ns.OptionsOpen()) then
			fail(scenario, "SKIPPED -- no move button or no settings window")
		else
			move.func()
			local bar = ns.Mover.Bar(true)
			if not ns.Moments.Previewing() then fail(scenario, "the move did not show the prompt") end
			if ns.OptionsOpen() then fail(scenario, "the settings stayed open over the prompt being moved") end
			if not (bar and bar:IsShown()) then fail(scenario, "no bar says how to move the prompt and finish") end
			if bar and bar.done then bar.done:GetScript("OnClick")(bar.done) end
			if ns.Moments.Previewing() then fail(scenario, "Done on the bar did not finish the move") end
			if not ns.OptionsOpen() or ns.OptionsTab() ~= "combat" then
				fail(scenario, "the settings did not come back on the Combat page: " .. tostring(ns.OptionsTab()))
			end
		end
	end
	Mock.reset()
end

do
	-- A switch that names a spell wears its icon in the window, between the box
	-- and the name, so the name moves right to make room. The window finds a
	-- spell of yours in a switch's words by itself (Widgets.lua, W.SpellIcon),
	-- so Pummel has its icon twice over; a mana gem is an item, which only the
	-- switch's own `image` knows the picture of. Every spell and item has a
	-- picture of its own here (the mock gives them all one).
	local scenario = "combat-actions: a combat action's switch wears its spell's icon"
	local function build(flavour, class, spells, bags, key)
		Mock.reset()
		if flavour then Mock.setFlavour(flavour) end
		Mock.class = class
		Mock.knownSpells = spells
		local realSpell, realItem = C_Spell, C_Item
		rawset(_G, "C_Spell", setmetatable({
			GetSpellTexture = function(id) return 1000000 + id end,
		}, { __index = realSpell }))
		rawset(_G, "C_Item", setmetatable({
			GetItemCount = function(id) return bags[id] and 1 or 0 end,
			GetItemNameByID = function(id) return bags[id] end,
			GetItemIconByID = function(id) return 7000000 + id end,
		}, { __index = realItem }))
		local ns = load(scenario)
		if not ns then return nil end
		drive(scenario, ns)
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		local entry = ns.caps.moments and ns.caps.moments.byKey[key]
		if not entry then fail(scenario, key .. " was not learned") return nil end
		local ctx = { changes = {}, holds = {}, pages = {}, relayouts = 0 }
		ctx.Window = CreateFrame("Frame", "MannersOptionsIconTest", UIParent)
		ctx.Window:SetSize(1100, 720)
		ctx.OnChange = function() end
		ctx.OnHold = function() end
		ctx.ScrollPage = function() end
		ctx.Relayout = function(row) row:Layout(row.width) end
		local suffix = entry.row.key:sub(1, 1):upper() .. entry.row.key:sub(2)
		local item = ns.WindowBind.Item("appearance.moment" .. suffix:gsub("[^%w_]", "_"), {}, ctx)
		if not item then fail(scenario, "the model has no switch for " .. key) return nil end
		local row = ns.WindowWidgets.Build("toggle", ctx.Window, item)
		row:Refresh()
		row:Layout(560)
		return ns, row
	end
	local spellTable, itemTable = rawget(_G, "C_Spell"), rawget(_G, "C_Item")
	local ns, row = build(nil, "WARRIOR", { [6552] = true, [2565] = true }, {}, "combat-interrupt-pummel")
	if row then
		if not row.icon:IsShown() or ns.WindowWidgets.Image(row) ~= 1006552 then
			fail(scenario, "the switch shows no Pummel icon: " .. tostring(ns.WindowWidgets.Image(row)))
		end
		local point = row.label.points and row.label.points[#row.label.points]
		local x = point and point[4]
		-- The icon is 24 wide at the row's left edge: the name starts clear of it.
		if not (x and x >= 24) then fail(scenario, "the name sits over the icon (x=" .. tostring(x) .. ")") end
	end
	-- On Forever: not every client has this gem.
	ns, row = build("camelot", "MAGE", { [10054] = true }, { [8008] = "Mana Ruby" }, "managem")
	if row and (not row.icon:IsShown() or ns.WindowWidgets.Image(row) ~= 7008008) then
		fail(scenario, "the mana gem's switch does not show the gem: " .. tostring(ns.WindowWidgets.Image(row)))
	end
	rawset(_G, "C_Spell", spellTable)
	rawset(_G, "C_Item", itemTable)
	Mock.reset()
end

do
	-- A self row on Forever targets you by name, as the buff prompt does.
	local scenario = "combat-actions: a self row has a macro that lands on you"
	Mock.reset()
	Mock.class = "MAGE"
	Mock.knownSpells = {}
	local ns2 = load(scenario)
	if ns2 then
		drive(scenario, ns2)
		for _, row in ipairs(ns2.MOMENTS.MAGE or {}) do
			if row.self then for _, id in ipairs(row.ranks or {}) do Mock.knownSpells[id] = true end end
		end
		ns2.Guard("probe combat actions", ns2.ProbeCapabilities)
		-- Slow Fall: the one that could land on a friend. A spell that lands on nobody
		-- but you is a bare /cast (third-moments.lua).
		local picked
		for _, entry in ipairs(ns2.caps.moments.list or {}) do
			if entry.row.self and not entry.row.calm and not entry.row.items then picked = entry break end
		end
		if not picked then fail(scenario, "SKIPPED -- no self row for a mage") Mock.reset() return end
		ns2.db.profile.moments[picked.row.key] = true
		ns2.Moments:Refresh()
		local macro = ns2.Moments:Button(picked.row.slot):GetAttribute("macrotext1") or ""
		if not (macro:find("^/target") and macro:find("/cast ", 1, true)
			and macro:find("/targetlasttarget", 1, true)) then
			fail(scenario, "a self row on Forever has no macro: |" .. macro .. "|")
		end
		-- And one that must go out at once stops the cast under way first.
		picked.row.stop = true
		ns2.Moments:Refresh()
		macro = ns2.Moments:Button(picked.row.slot):GetAttribute("macrotext1") or ""
		if not (macro:find("^/stopcasting\n/target") and macro:find("/cast ", 1, true)
			and macro:find("/targetlasttarget", 1, true)) then
			fail(scenario, "a self row on Forever has no macro: |" .. macro .. "|")
		end
	end
	Mock.reset()
end

do
	-- A priest's Silence is one of the interrupts on every client that has
	-- priests: found when learned, off until ticked, with an option on the
	-- Combat page and the same needs as the other interrupts; not offered to a
	-- priest who has not learned it.
	local key = "combat-interrupt-silence"
	for _, flavour in ipairs({ "camelot", "vanilla", "tbc", "mists", "mainline" }) do
		local scenario = "combat-actions: a priest's Silence is an interrupt (" .. flavour .. ")"
		Mock.reset()
		Mock.setFlavour(flavour)
		Mock.class = "PRIEST"
		Mock.knownSpells = {}
		Mock.secureActions = true
		ns = load(scenario)
		if ns then
			drive(scenario, ns)
			ns.Guard("probe combat actions", ns.ProbeCapabilities)
			if ns.Moments.Has(key) then fail(scenario, "Silence is offered to a priest who has not learned it") end
			Mock.knownSpells = { [15487] = true }
			ns.Guard("probe combat actions", ns.ProbeCapabilities)
			if not ns.Moments.Has(key) then
				fail(scenario, "the learned Silence (15487) was not discovered")
			else
				local row = ns.caps.moments.byKey[key].row
				if row.category ~= "interrupt" then fail(scenario, "Silence is a " .. tostring(row.category)) end
				if row.cooldown ~= 45 then fail(scenario, "Silence cools down " .. tostring(row.cooldown) .. " seconds") end
				local needs = {}
				for _, need in ipairs(row.needs or {}) do needs[need] = true end
				for _, need in ipairs({ "fight", "ready", "enemy", "casting", "interruptible", "inrange", "usable" }) do
					if not needs[need] then fail(scenario, "Silence does not need " .. need) end
				end
				if ns.MOMENT_DEFAULTS[key] ~= false then fail(scenario, "Silence is on by default") end
				if ns.db.profile.moments[key] == true then fail(scenario, "Silence is ticked in a new profile") end
				local option = H.findOption(ns.optionsTable, "momentCombat_interrupt_silence")
				if not option or (option.hidden and option.hidden()) then
					fail(scenario, "the learned Silence has no visible option")
				elseif ns.WindowUI.PageOf("appearance.momentCombat_interrupt_silence") ~= "combat" then
					fail(scenario, "Silence is not on the Combat page")
				end
			end
		end
		Mock.reset()
	end
end

do
	-- The owner's Blink lit at the pull with nothing on him, "you are stunned or
	-- rooted; passed over: a loss of control" (29 November): the loss-of-control
	-- reader was never handed to Blink, and a need nobody read was passed over.
	-- Blink lights on a plain stun or root; where the game withholds the kind,
	-- only on what the game itself says: control lost, and Blink left free under it.
	local scenario = "combat-actions: Blink lights only on a stun it breaks, never on a loss of control nobody read"
	Mock.reset()
	Mock.setFlavour("camelot")
	Mock.class = "MAGE"
	Mock.knownSpells = { [1953] = true }
	Mock.secureActions = true
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		local savedFull, savedSpell = rawget(_G, "HasFullControl"), rawget(_G, "C_Spell")
		local realSpell = _G.C_Spell
		local full, lock = true, nil
		local ok, err = pcall(function()
			rawset(_G, "HasFullControl", function() return full end)
			rawset(_G, "C_Spell", setmetatable({ GetSpellLossOfControlCooldownInfo = function()
				if lock == nil then return nil end
				return { isActive = lock, startTime = 0, duration = 0, modRate = 1, shouldReplaceNormalCooldown = false }
			end }, { __index = realSpell }))
			ns.Guard("probe combat actions", ns.ProbeCapabilities)
			local entry = ns.caps.moments and ns.caps.moments.byKey.blink
			if not entry then fail(scenario, "Blink was not learned") return end
			ns.db.profile.moments.blink = true
			ns.Moments:Refresh()
			local slot = ns.Moments:Slot(entry.row.slot)
			Mock.eventSink = ns.addon
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_DISABLED()
			Mock.inCombat = true
			Mock.frameEvent("PLAYER_REGEN_DISABLED")
			Mock.advance(0.2)
			Mock.runTimers(0)
			if slot.state ~= "dark" then
				fail(scenario, "Blink lit at the pull with nothing on you (" .. tostring(slot.state) .. ", passed over: "
					.. tostring(slot.note) .. ")")
			end
			local S = Mock.SECRET
			local cases = {
				{ { { locType = S } }, true, false, "dark", "a loss of control of a kind withheld that leaves you in control (a root, a disarm, a school lockout)" },
				{ { { locType = S } }, nil, nil, "dark", "a loss of control of a kind withheld, with nothing else readable" },
				{ { { locType = S } }, false, true, "dark", "a loss of control the game locks Blink under (a fear, a sheep)",
					"the game locks it under this loss of control" },
				{ { { locType = S } }, false, nil, "dark", "control lost, with no word from the game on Blink" },
				{ { { locType = S } }, false, false, "lit", "control lost, and the game leaves Blink free (a stun)" },
				{ { { locType = "STUN" } }, false, nil, "lit", "a plain stun" },
				{ { { locType = "ROOT" } }, true, nil, "lit", "a plain root" },
				{ { { locType = "STUN" } }, false, true, "dark", "a plain stun the game locks Blink under" },
				{ { { locType = "FEAR" } }, false, nil, "dark", "a plain fear" },
			}
			for _, case in ipairs(cases) do
				Mock.lossOfControl, full, lock = case[1], case[2], case[3]
				local got, why, passed = ns.Sense.Evaluate(slot, GetTime())
				if got ~= case[4] then
					fail(scenario, ("Blink was %s for %s, not %s (%s; passed over: %s)"):format(tostring(got), case[5], case[4],
						tostring(why), tostring(passed)))
				elseif case[6] and why ~= case[6] then
					-- The check-up must say the game locks it, not that nothing could be read.
					fail(scenario, ("Blink's reason for %s is %s, not %s"):format(case[5], tostring(why), case[6]))
				end
			end
			-- Lit on the game's own word, the card takes the click and casts Blink.
			Mock.lossOfControl, full, lock = { { locType = S } }, false, false
			Mock.deliver(ns.Moments:Frame(), "LOSS_OF_CONTROL_ADDED", "player")
			Mock.advance(0.2)
			Mock.runTimers(0)
			local macro = ns.Moments:Button(entry.row.slot):GetAttribute("macrotext1") or ""
			if slot.state ~= "lit" or slot.cover:IsShown() or not macro:find("/cast " .. tostring(slot.name), 1, true) then
				fail(scenario, ("a stun Blink breaks left a card that does not cast: %s, cover %s, macro |%s|"):format(
					tostring(slot.state), tostring(slot.cover:IsShown()), macro))
			end
			Mock.lossOfControl = nil
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_ENABLED()
		end)
		Mock.inCombat = false
		rawset(_G, "HasFullControl", savedFull)
		rawset(_G, "C_Spell", savedSpell)
		Mock.reset()
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end
	Mock.reset()
end

do
	-- A button the pull leaves with no macro (no gem to use or conjure, a macro
	-- over the limit) is shown for the fight but casts nothing: its card must
	-- never light, or the player clicks a card that does nothing.
	local scenario = "combat-actions: a card with no macro on it never lights"
	Mock.reset()
	Mock.setFlavour("camelot")
	Mock.class = "WARRIOR"
	Mock.knownSpells = { [6552] = true }
	Mock.secureActions = true
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		local savedAttack, savedCast, savedChannel =
			rawget(_G, "UnitCanAttack"), rawget(_G, "UnitCastingInfo"), rawget(_G, "UnitChannelInfo")
		local ok, err = pcall(function()
			ns.Guard("probe combat actions", ns.ProbeCapabilities)
			local key = "combat-interrupt-pummel"
			local entry = ns.caps.moments and ns.caps.moments.byKey[key]
			if not entry then fail(scenario, "Pummel was not learned") return end
			ns.db.profile.moments[key] = true
			ns.Moments:Refresh()
			local slot = ns.Moments:Slot(entry.row.slot)
			-- What Arm leaves when it has nothing to put on the button.
			slot.button:SetAttribute("macrotext1", nil)
			slot.button:SetAttribute("type1", nil)
			slot.armedMacro = nil
			Mock.eventSink = ns.addon
			rawset(_G, "UnitCanAttack", function() return true end)
			rawset(_G, "UnitCastingInfo", function() return "Dangerous Cast", "", 0, 0, 2000, false, nil, false end)
			rawset(_G, "UnitChannelInfo", function() return nil end)
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_DISABLED()
			Mock.inCombat = true
			Mock.frameEvent("PLAYER_REGEN_DISABLED")
			Mock.advance(0.2)
			Mock.runTimers(0)
			Mock.deliver(ns.Moments:Frame(), "UNIT_SPELLCAST_START", "target")
			Mock.advance(0.2)
			Mock.runTimers(0)
			if slot.state ~= "dark" or ns.Moments.selected == slot then
				fail(scenario, "a card with no macro lit for a cast, so its click would do nothing: " .. tostring(slot.state))
			end
			if not slot.cover:IsShown() then fail(scenario, "a card with no macro has no cover over it") end
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_ENABLED()
		end)
		Mock.inCombat = false
		rawset(_G, "UnitCanAttack", savedAttack)
		rawset(_G, "UnitCastingInfo", savedCast)
		rawset(_G, "UnitChannelInfo", savedChannel)
		Mock.reset()
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end
	Mock.reset()
end

