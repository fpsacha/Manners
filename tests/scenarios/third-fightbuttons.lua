-- The third pass over the fight buttons (Modules/Combat/): the cure button and its
-- party buttons, break free, Mend Pet and the wards. What each scenario holds is in its
-- name; the mutations are tests/mutations/third-fightbuttons.py.
--
-- One session for all of them: a class, what it knows, who is in the party and what
-- they carry. The auras are the scenario's (world.debuffs); with env.throws every read
-- of one throws in a fight, as WoW Forever 1.60.1's does, and with env.container the
-- game's own aura display is there (tests/mockwidgets.lua).
--
-- Every name starts with "third-fightbuttons:".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive
local strangers, freshPrompt = H.strangers, H.freshPrompt

local P = "third-fightbuttons: "
local MOTW, CURE_POISON, REMOVE_CURSE = 1126, 8946, 2782
local WOTF, MEND = 7744, 136
local DRUID = { MOTW, CURE_POISON, REMOVE_CURSE }
local NAMES = { [1126] = "Mark of the Wild", [8946] = "Cure Poison", [2782] = "Remove Curse",
	[527] = "Dispel Magic", [4987] = "Cleanse", [WOTF] = "Will of the Forsaken", [MEND] = "Mend Pet",
	[883] = "Call Pet", [982] = "Revive Pet" }
local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "UnitInParty", "C_UnitAuras", "C_Spell", "UnitIsUnit",
	"UnitGUID", "UnitCanAssist", "UnitExists", "UnitIsDead", "UnitHealth", "UnitHealthMax", "CreateFrame" }
local REFUSED = "Auras cannot be accessed when secret while tainted by *** ForceTaint_Strong ***"

-- env: flavour (Classic Era), class (a druid), race, known, size (3 in the party), names,
-- container, throws, pet, off (the cure's switch left off), setup(ns) before the first scan.
-- body(ns, world, scenario).
local function with(name, env, body)
	local scenario = P .. name
	Mock.reset()
	Mock.setFlavour(env.flavour or "vanilla")
	Mock.class = env.class or "DRUID"
	if env.race then Mock.playerRace = env.race end
	Mock.groupSize = env.size or 3
	Mock.held = { [MOTW] = true }
	Mock.auraContainer = env.container or nil
	local names = env.names or { party1 = { "Gwen", "Hale" }, party2 = { "Hugo", "Holt" } }
	local restore = strangers(names)
	local saved = {}
	for _, key in ipairs(TOUCHED) do saved[key] = rawget(_G, key) end
	local world = { debuffs = {}, known = {}, names = names, asked = 0, health = 100,
		pulses = {} }
	for _, id in ipairs(env.known or DRUID) do world.known[id] = true end
	local ok, err = pcall(function()
		local function knows(id) world.asked = world.asked + 1 return world.known[id] == true end
		rawset(_G, "IsSpellKnown", knows)
		rawset(_G, "IsPlayerSpell", knows)
		rawset(_G, "UnitInParty", function(unit) return type(unit) == "string" and unit:find("^party%d+$") ~= nil end)
		local baseAuras, baseSpell = C_UnitAuras, C_Spell
		local stub = {
			GetAuraDataByIndex = function(unit, index, filter)
				if filter ~= "HARMFUL" then return baseAuras.GetAuraDataByIndex(unit, index, filter) end
				if env.throws and Mock.inCombat then error(REFUSED) end
				local d = world.debuffs[unit] and world.debuffs[unit][index]
				if not d then return nil end
				return { name = "Bad thing", spellId = d.id or 90000, dispelName = d.kind,
					expirationTime = Mock.now + (d.left or 30), duration = 60, canActivePlayerDispel = true,
					isHarmful = true, auraInstanceID = 9000 + index }
			end,
		}
		if env.throws then
			stub.GetUnitAuraInstanceIDs = function()
				if Mock.inCombat then error(REFUSED) end
				return {}
			end
		end
		rawset(_G, "C_UnitAuras", setmetatable(stub, { __index = baseAuras }))
		rawset(_G, "C_Spell", setmetatable({
			GetSpellName = function(id) return NAMES[id] or baseSpell.GetSpellName(id) end,
			IsSpellUsable = function() return true, false end,
			IsSpellInRange = function(id, unit)
				if unit == "pet" then return true end
				return baseSpell.IsSpellInRange and baseSpell.IsSpellInRange(id, unit)
			end,
		}, { __index = baseSpell }))
		rawset(_G, "UnitGUID", function(unit) return "G-" .. tostring(unit) end)
		if env.pet then
			local exists = saved.UnitExists or UnitExists
			rawset(_G, "UnitExists", function(u) if u == "pet" then return not world.petGone end return exists(u) end)
			rawset(_G, "UnitIsDead", function() return false end)
			rawset(_G, "UnitHealth", function(u)
				if u ~= "pet" then return 100 end
				return world.secretHealth and Mock.SECRET or world.health
			end)
			rawset(_G, "UnitHealthMax", function() return 100 end)
		end
		Mock.hiddenFor = function(unit) return world.debuffs[unit] end
		-- The pulse of each fight button, by its name: how often its loop was started,
		-- and whether it runs.
		local make = saved.CreateFrame or CreateFrame
		rawset(_G, "CreateFrame", function(kind, frameName, ...)
			local frame = make(kind, frameName, ...)
			if type(frameName) == "string" and frameName:find("^Manners") and kind == "Button" then
				local texture = frame.CreateTexture
				frame.CreateTexture = function(self, ...)
					local tex = texture(self, ...)
					local group = tex.CreateAnimationGroup
					tex.CreateAnimationGroup = function(this, ...)
						local g = group(this, ...)
						local pulse = { runs = false }
						world.pulses[frameName] = pulse
						g.Play = function() pulse.runs = true end
						g.Stop = function() pulse.runs = false end
						g.IsPlaying = function() return pulse.runs end
						return g
					end
					return tex
				end
			end
			return frame
		end)
		local ns = load(scenario)
		if not ns then return end
		ns.KeyNudge = nil
		freshPrompt(ns, scenario)
		Mock.timers = {}
		Mock.printed = {}
		Mock.secureActions = true
		Mock.eventSink = ns.addon
		local p = ns.db.profile.prompt
		p.cureFight, p.breakFree = not env.off, true
		ns.db.profile.beast.fightMend = true
		if env.setup then env.setup(ns, p) end
		ns.Guard("probe", ns.ProbeCapabilities)
		Mock.bindings = Mock.bindings or {}
		ns.addon:Tick()
		Mock.runTimers(0)
		body(ns, world, scenario)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	Mock.inCombat = false
	Mock.modifiers = {}
	restore()
	for _, key in ipairs(TOUCHED) do rawset(_G, key, saved[key]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local HUNTER = { class = "HUNTER", known = { MEND, 883, 982 }, pet = true }
local UNDEAD = { class = "MAGE", race = "Scourge", known = { WOTF } }

local function pull(ns)
	Mock.inCombat = false
	ns.addon:PLAYER_REGEN_DISABLED()
	Mock.inCombat = true
	Mock.frameEvent("PLAYER_REGEN_DISABLED")
	Mock.runTimers(0)
end

local function release(ns)
	Mock.inCombat = false
	ns.addon:PLAYER_REGEN_ENABLED()
	Mock.frameEvent("PLAYER_REGEN_ENABLED")
	Mock.runTimers(0)
end

local function drain()
	for _ = 1, 6 do Mock.runTimers(0.11) end
end

-- A debuff of `kind` lands on `unit`, or every one of theirs goes.
local function lands(world, unit, kind, id)
	world.debuffs[unit] = { { kind = kind, id = id } }
	Mock.frameEvent("UNIT_AURA", unit, { addedAuras = { { isHarmful = true, dispelName = kind } } })
	drain()
end
local function goes(world, unit)
	world.debuffs[unit] = nil
	Mock.frameEvent("UNIT_AURA", unit, { isFullUpdate = true })
	drain()
end

local function lose()
	Mock.lossOfControl = { { locType = "FEAR", spellID = 5782 } }
	Mock.frameEvent("PLAYER_CONTROL_LOST")
	Mock.frameEvent("LOSS_OF_CONTROL_ADDED", "player", 1)
end
local function regain()
	Mock.lossOfControl = {}
	Mock.frameEvent("LOSS_OF_CONTROL_UPDATE")
	Mock.frameEvent("PLAYER_CONTROL_GAINED")
end

local function health(ns, world, percent)
	world.health = percent
	ns.MendPet.Changed()
	Mock.runTimers(0.2)
end

local function casts()
	local n = 0
	for _, e in ipairs(Mock.castLog or {}) do
		if e.spell and not e.refused then n = n + 1 end
	end
	return n
end

local function person(slot, n) return Mock.namedFrames["MannersCureWho" .. slot .. "_" .. n] end

---------------------------------------------------------------------------
-- WoW Forever: only the game knows who needs a cure
---------------------------------------------------------------------------

local FOREVER = { flavour = "camelot", container = true, throws = true }

-- Every line of text under a frame that is up now, one after another.
local function words(frame, out)
	out = out or {}
	for _, kid in ipairs(frame._kids or {}) do
		-- Asked of the mock itself: the game refuses the question for its own frames in a fight.
		if kid._shown ~= false then
			if type(kid._text) == "string" and kid._text ~= "" then out[#out + 1] = kid._text end
			words(kid, out)
		end
	end
	return out
end

with("forever: the first of two clicks says to click again", FOREVER, function(ns, world, scenario)
	world.debuffs.party1 = { { kind = "Curse" } }
	local button = ns.CureFight:Button()
	pull(ns)
	drain()
	-- The game's display of this button: the frame the boxes stand in.
	local holder
	for _, box in ipairs(Mock.auraBoxes or {}) do
		local up = box._parentFrame and box._parentFrame._parentFrame
		if up and up.points[1] and up.points[1][2] == button then holder = up end
	end
	if not holder then fail(scenario, "SKIPPED -- no display of the game's under the button") return end
	local function says() return table.concat(words(holder), " | ") end
	if says():find("Click again", 1, true) then fail(scenario, "it asks for a second click before the first") end
	Mock.clickAt(button)
	if casts() ~= 0 then fail(scenario, "SKIPPED -- one click cast") end
	if not says():find("Click again to cure", 1, true) then fail(scenario, "after the first click it says: " .. says()) end
	Mock.runTimers(1.6)
	if says():find("Click again", 1, true) then fail(scenario, "it still asks once the moment is over") end
	release(ns)
	-- The settings and the self-test say it too, there and nowhere else.
	local function told(tns)
		local desc = H.findOption(tns.optionsTable, "cureFight").desc
		local rows = {}
		for _, r in ipairs(tns.Selftest.Run()) do
			if r.id == "fight.cure" then rows[#rows + 1] = tostring(r.value) end
		end
		return tostring(type(desc) == "function" and desc() or desc), table.concat(rows, " | ")
	end
	local desc, rows = told(ns)
	if not desc:find("second one", 1, true) then fail(scenario, "the switch's tooltip does not say it takes two clicks") end
	if not rows:find("no key: two clicks cast", 1, true) then fail(scenario, "the self-test says: " .. rows) end
end)

with("classic era: one click casts, and nothing speaks of two", {}, function(ns, _, scenario)
	local desc = H.findOption(ns.optionsTable, "cureFight").desc
	if tostring(desc()):find("second one", 1, true) then fail(scenario, "the switch's tooltip speaks of a second click") end
	for _, r in ipairs(ns.Selftest.Run()) do
		if r.id == "fight.cure" and tostring(r.value):find("two clicks", 1, true) then fail(scenario, "the self-test speaks of two clicks") end
	end
end)

do
	-- The buttons of the people in the party that are on the screen in a fight.
	local function people()
		local n = 0
		for slot = 1, 2 do
			for i = 1, 5 do
				local b = person(slot, i)
				if b and b:IsShown() then n = n + 1 end
			end
		end
		return n
	end
	with("forever: no unseen button of a party member takes clicks where nobody can be read", FOREVER, function(ns, world, scenario)
		pull(ns)
		lands(world, "party1", "Curse")
		if ns.CureFight:Look().alpha ~= 0 then fail(scenario, "SKIPPED -- a debuff was read there") end
		if people() ~= 0 then fail(scenario, people() .. " buttons of party members are there, none of them ever lit") end
		release(ns)
		if ns.CureFight:Wanted() then fail(scenario, "every idle scan arms the buttons again") end
		if ns.db.profile.prompt.cureFightPeople ~= true then fail(scenario, "the player's choice was changed") end
		if H.findOption(ns.optionsTable, "cureFightPeople").hidden() ~= true then fail(scenario, "the switch is offered where it does nothing") end
		if ns.WindowLayout.parentsIf["appearance.cureFightPeople"]() then fail(scenario, "the search box promises it once the cure is switched on") end
	end)
	with("classic era: a party member's button is there and lights", {}, function(ns, world, scenario)
		pull(ns)
		lands(world, "party1", "Curse")
		if people() ~= 6 then fail(scenario, people() .. " buttons of party members are there, not six") end
		if person(1, 2):GetAlpha() ~= 1 then fail(scenario, "Gwen's button is not lit") end
		if H.findOption(ns.optionsTable, "cureFightPeople").hidden() == true then fail(scenario, "the switch is not offered") end
		if not ns.WindowLayout.parentsIf["appearance.cureFightPeople"]() then fail(scenario, "the search box never says how to get it") end
		release(ns)
	end)
end

with("forever: reads that all throw are not made again in the same fight", FOREVER, function(ns, _, scenario)
	local reads = 0
	local real = C_UnitAuras.GetUnitAuraInstanceIDs
	C_UnitAuras.GetUnitAuraInstanceIDs = function(...) reads = reads + 1 return real(...) end
	for fight = 1, 2 do
		reads = 0
		pull(ns)
		drain()
		if reads == 0 then fail(scenario, "SKIPPED -- fight " .. fight .. " never asked") return end
		reads = 0
		if ns.CureFight.frame._events.UNIT_AURA then fail(scenario, "every aura in the raid is still heard") end
		for _ = 1, 5 do
			Mock.frameEvent("UNIT_AURA", Mock.SECRET, Mock.SECRET)
			Mock.frameEvent("PLAYER_TARGET_CHANGED")
			Mock.frameEvent("GROUP_ROSTER_UPDATE")
			drain()
		end
		if reads ~= 0 then fail(scenario, reads .. " more reads of auras nobody may have") end
		local line = table.concat(ns.CureFightLines(), " / ")
		if not line:find("stopped reading", 1, true) then fail(scenario, "/manners debug does not say it stopped: " .. line) end
		release(ns)
	end
end)

---------------------------------------------------------------------------
-- a button nobody can see takes no click
---------------------------------------------------------------------------

with("no key: a click on an unseen Will of the Forsaken casts nothing", UNDEAD, function(ns, _, scenario)
	local button = ns.BreakFree:Button()
	if not button then fail(scenario, "no button") return end
	pull(ns)
	if ns.BreakFree:Look().alpha ~= 0 then fail(scenario, "SKIPPED -- it is in sight at the pull") end
	if Mock.clickAt(button) == button or casts() ~= 0 then fail(scenario, "a click on empty ground cast it") end
	lose()
	if Mock.clickAt(button) ~= button or casts() ~= 1 then fail(scenario, "lit, a click does not cast it") end
	regain()
	if Mock.clickAt(button) == button then fail(scenario, "gone again, it takes the click") end
	-- A loss still being read never costs the press.
	Mock.lossOfControl = {}
	Mock.frameEvent("LOSS_OF_CONTROL_ADDED", "player", 1)
	if ns.BreakFree:Look().alpha == 0 and Mock.clickAt(button) ~= button then fail(scenario, "a loss still being read, and it refuses the click") end
	regain()
	release(ns)
	-- All fight it is in sight, and with a key the click goes to the world.
	ns.db.profile.prompt.fightButtons = "always"
	ns.BreakFree:Refresh()
	pull(ns)
	if Mock.clickAt(button) ~= button then fail(scenario, "All fight, the dim button refuses the click") end
	release(ns)
	ns.db.profile.prompt.fightButtons = "needed"
	Mock.bindings.F = ns.BreakFree.COMMAND
	ns.BreakFree:Refresh()
	pull(ns)
	if Mock.clickAt(button) ~= "world" then fail(scenario, "with a key bound a click beside the prompt does not reach the world") end
	release(ns)
	-- All fight at the pull, Only when needed in the middle of it: the mouse is as the pull left it.
	ns.db.profile.prompt.fightButtons = "always"
	ns.BreakFree:Refresh()
	pull(ns)
	ns.db.profile.prompt.fightButtons = "needed"
	lose()
	regain()
	local before = casts()
	if ns.BreakFree:Look().alpha ~= 0 then fail(scenario, "SKIPPED -- it stays in sight after the change") end
	if Mock.clickAt(button) == button or casts() ~= before then fail(scenario, "put out of sight in the middle of a fight, a click on empty ground cast it") end
	release(ns)
end)

with("no key: a click on an unseen Mend Pet button casts nothing", HUNTER, function(ns, world, scenario)
	local button = ns.MendPet:Button()
	if not button then fail(scenario, "no button") return end
	pull(ns)
	if ns.MendPet:Look().alpha ~= 0 then fail(scenario, "SKIPPED -- it is in sight at the pull") end
	if Mock.clickAt(button) == button or casts() ~= 0 then fail(scenario, "a click on empty ground cast it") end
	health(ns, world, 40)
	if Mock.clickAt(button) ~= button or casts() ~= 1 then fail(scenario, "lit, a click does not cast it") end
	health(ns, world, 100)
	if Mock.clickAt(button) == button then fail(scenario, "gone again, it takes the click") end
	release(ns)
	ns.db.profile.prompt.fightButtons = "always"
	ns.MendPet:Refresh()
	pull(ns)
	if Mock.clickAt(button) ~= button then fail(scenario, "All fight, the dim button refuses the click") end
	release(ns)
	ns.db.profile.prompt.fightButtons = "needed"
	Mock.bindings.F = ns.MendPet.COMMAND
	ns.MendPet:Refresh()
	pull(ns)
	if Mock.clickAt(button) ~= "world" then fail(scenario, "with a key bound a click beside the prompt does not reach the world") end
	release(ns)
	ns.db.profile.prompt.fightButtons = "always"
	ns.MendPet:Refresh()
	pull(ns)
	ns.db.profile.prompt.fightButtons = "needed"
	health(ns, world, 90)
	local before = casts()
	if ns.MendPet:Look().alpha ~= 0 then fail(scenario, "SKIPPED -- it stays in sight after the change") end
	if Mock.clickAt(button) == button or casts() ~= before then fail(scenario, "put out of sight in the middle of a fight, a click on empty ground cast it") end
	release(ns)
end)

---------------------------------------------------------------------------
-- where the buttons stand
---------------------------------------------------------------------------

-- A frame's box from the middle of the screen: a card's by the groups, a party member's
-- button by the group's frame it hangs on.
local function Box(ns, frame)
	local pt = frame.points[#frame.points]
	local group = pt and ns.Moments.Groups.placed[pt[2] and pt[2].group or 0]
	if not group or pt[1] ~= "CENTER" or pt[3] ~= "CENTER" then return nil end
	local x, y, half = group.x + pt[4], group.y + pt[5], frame._width / 2
	return { x - half, y - half, x + half, y + half }
end

local function meets(a, b)
	return a[1] < b[3] - 0.01 and a[3] > b[1] + 0.01 and a[2] < b[4] - 0.01 and a[4] > b[2] + 0.01
end

do
	-- What of the cure lies on the prompt, on a card or on another of its own buttons, or
	-- off the screen where there is room on it.
	local function trouble(ns)
		local p = ns.db.profile.prompt
		local prompt, all = ns.PromptMove.Box(), {}
		for index = 1, 2 do
			if index == 1 or p.cureFightEach then
				local b = ns.CureFight:Button(index)
				all[#all + 1] = { "cure " .. index, b and Box(ns, b), true }
				for n = 1, p.cureFightPeople and 5 or 0 do all[#all + 1] = { "person " .. index .. "_" .. n, Box(ns, person(index, n)) } end
			end
		end
		local ground = { prompt[1] - prompt[3], prompt[2] - prompt[4], prompt[1] + prompt[3], prompt[2] + prompt[4] }
		local sw, sh = ns.Moments.Groups.Screen()
		for i, one in ipairs(all) do
			if not one[2] then return one[1] .. " hangs on no group" end
			if not one[3] and meets(one[2], ground) then return one[1] .. " lies on the prompt" end
			if one[2][1] < -sw / 2 or one[2][3] > sw / 2 or one[2][2] < -sh / 2 or one[2][4] > sh / 2 then return one[1] .. " is off the screen" end
			for j = 1, i - 1 do
				if meets(one[2], all[j][2]) then return one[1] .. " lies on " .. all[j][1] end
			end
		end
		return nil
	end
	with("wherever the cure is put, its party buttons lie on no card and not on the prompt", { size = 5, race = "Scourge",
		known = { MOTW, CURE_POISON, REMOVE_CURSE, WOTF } }, function(ns, _, scenario)
		local m, p = ns.db.profile.moments, ns.db.profile.prompt
		for _, at in ipairs({ { "under" }, { "over" }, { "left" }, { "right" }, { 0, -10 }, { -560, 250 }, { 560, -260 }, { 0, 300 },
			{ -300, 0, true }, { 300, 0, true } }) do
			for _, each in ipairs({ true, false }) do
				for _, people in ipairs({ false, true }) do
					m.groups = { { place = type(at[1]) == "string" and at[1] or nil, x = at[2] and at[1], y = at[2], upright = at[3], keys = { "@cure", "@cure2" } } }
					-- As the two switches do it: a Refresh, and nothing put again by hand.
					p.cureFightEach, p.cureFightPeople = each, people
					ns.CureFight:Refresh()
					local wrong = trouble(ns)
					if wrong then
						fail(scenario, ("%s %s, %s, %s: %s"):format(tostring(at[1]), tostring(at[2] or ""), each and "two cures" or "one",
							people and "party buttons" or "none", wrong))
					end
					if ns.CureFight:Wanted() then fail(scenario, tostring(at[1]) .. ": an idle scan places it again") end
				end
			end
		end
		-- A card where the first row would stand: the row goes elsewhere.
		p.breakFree, p.cureFightEach, p.cureFightPeople = true, false, true
		m.groups = { { x = 0, y = -100, keys = { "@cure" } }, { x = 0, y = -30, keys = { "@breakfree" } } }
		ns.CureFight:Refresh()
		ns.BreakFree:Refresh()
		local bf = Box(ns, ns.BreakFree:Button())
		for n = 1, 5 do if meets(Box(ns, person(1, n)), bf) then fail(scenario, "party button " .. n .. " lies on another card") end end
		-- As big as the cure's own icon, and under every card.
		m.groups[1].size = 80
		ns.CureFight:Refresh()
		if person(1, 1):GetWidth() ~= 80 then fail(scenario, "a party button is " .. person(1, 1):GetWidth() .. " wide beside an icon of 80") end
		for _, kid in ipairs(person(1, 1)._kids or {}) do
			if kid._mouse == true and kid:GetFrameLevel() >= ns.CureFight:Button():GetFrameLevel() then fail(scenario, "a party button's cover is over a card") end
		end
	end)
	with("a prompt brought onto them moves the cure's party buttons by the next pull", { size = 5 }, function(ns, _, name)
		local prompt = ns.Prompt.regions.button
		prompt:SetSize(220, 44)
		ns.db.profile.moments.groups = { { x = 0, y = -100, keys = { "@cure", "@cure2" } } }
		prompt.GetCenter = function() return 200, 700 end
		ns.CureFight:Refresh()
		if trouble(ns) then fail(name, "SKIPPED -- in trouble before: " .. trouble(ns)) end
		-- A place picked from the list, or the game's own Edit Mode: nothing of the cure is told.
		local b = person(1, 1)
		local group = ns.Moments.Groups.placed[1]
		local sw, sh = ns.Moments.Groups.Screen()
		local x, y = group.x + b.points[#b.points][4] + sw / 2, group.y + b.points[#b.points][5] + sh / 2
		prompt.GetCenter = function() return x, y end
		if not trouble(ns) then fail(name, "SKIPPED -- the new place asks for no change") end
		pull(ns)
		local wrong = trouble(ns)
		if wrong then fail(name, wrong) end
		release(ns)
	end)
end

do
	local PRIEST = { class = "PRIEST", race = "Scourge", known = { WOTF, 527, 528 } }
	-- The player let the two lie on one another: dark or lit, the cure is under break free.
	for _, row in ipairs({ { "forever", FOREVER }, { "classic era", { size = 5 } } }) do
		local env = {}
		for k, v in pairs(PRIEST) do env[k] = v end
		for k, v in pairs(row[2]) do env[k] = v end
		with(row[1] .. ": will of the forsaken lit is above every cover of the cure", env, function(ns, _, scenario)
			ns.db.profile.moments.groups = { { x = -200, y = 83, keys = { "@cure", "@cure2" } }, { x = -200, y = 83, keys = { "@breakfree" } } }
			ns.BreakFree:Refresh()
			ns.CureFight:Refresh()
			local bf, button, top = Box(ns, ns.BreakFree:Button()), ns.BreakFree:Button(), 0
			pull(ns)
			lose()
			for index = 1, 2 do
				for n = 0, 5 do
					local b = n == 0 and ns.CureFight:Button(index) or person(index, n)
					if b and Box(ns, b) and meets(Box(ns, b), bf) then
						for _, kid in ipairs(b._kids or {}) do if kid._mouse == true then top = math.max(top, kid:GetFrameLevel()) end end
					end
				end
			end
			if top == 0 then fail(scenario, "SKIPPED -- no cover of the cure there") return end
			if ns.BreakFree:Look().alpha ~= 1 then fail(scenario, "SKIPPED -- not lit") return end
			if button:GetFrameLevel() <= top then
				fail(scenario, ("a cover at %d over its %d: the click is swallowed"):format(top, button:GetFrameLevel()))
			end
			if Mock.clickAt(button) ~= button or casts() ~= 1 then fail(scenario, "a click on it does not cast it") end
			regain()
			release(ns)
		end)
	end
end

with("a profile's places count from its first fight", { class = "MAGE", race = "Scourge", known = { WOTF, 475 } }, function(ns, _, scenario)
	local db = ns.db.profile
	if not (ns.BreakFree:Button() and ns.CureFight:Button()) then fail(scenario, "SKIPPED -- not both buttons") return end
	for turn = 1, 2 do
		db.moments.groups = turn == 1 and { { x = -300, y = 100, keys = { "@breakfree" } }, { x = -300, y = 200, keys = { "@cure" } } }
			or { { place = "over", keys = { "@breakfree", "@cure" } } }
		ns.addon:RefreshConfig("OnProfileChanged")
		-- At once: whatever is moved next is moved from there.
		if turn == 1 and (ns.Moments.Groups.at["@breakfree"] or {}).x ~= -300 then fail(scenario, "the new profile's places wait for something else") end
		for _ = 1, 3 do ns.addon:Tick() end
		pull(ns)
		local bf, cure = ns.Moments.Groups.at["@breakfree"], ns.Moments.Groups.at["@cure"]
		if turn == 1 and not (bf.x == -300 and bf.y == 100 and cure.y == 200) or turn == 2 and not (bf.y == cure.y and bf.x < cure.x and bf.y > 100) then
			fail(scenario, ("turn %d: Will of the Forsaken is at %d, %d and the cure at %d, %d"):format(turn, bf.x, bf.y, cure.x, cure.y))
		end
		if Box(ns, ns.CureFight:Button())[1] ~= cure.x - cure.cell / 2 then fail(scenario, "the button is not where its card is") end
		release(ns)
	end
end)

---------------------------------------------------------------------------
-- switched off in a fight: it counts from the next one
---------------------------------------------------------------------------

with("the cure switched off in a fight goes on till its end", {}, function(ns, world, scenario)
	local p = ns.db.profile.prompt
	pull(ns)
	lands(world, "party1", "Curse")
	if ns.CureFight:Look().alpha ~= 1 then fail(scenario, "SKIPPED -- not lit") return end
	p.cureFight = false
	goes(world, "party1")
	if ns.CureFight:Look().alpha ~= 0 then fail(scenario, "the curse is gone and it says still: " .. tostring((tostring(ns.CureFight:Look().says or ""):match("^([^\n]*)") or ""))) end
	if person(1, 2):GetAlpha() ~= 0 then fail(scenario, "Gwen's button stays lit") end
	lands(world, "party2", "Curse")
	if ns.CureFight:Look().alpha ~= 1 then fail(scenario, "a new curse in the same fight shows nothing") end
	release(ns)
	pull(ns)
	lands(world, "party1", "Curse")
	if ns.CureFight:Button():IsShown() then fail(scenario, "it is still there in the next fight") end
	release(ns)
end)

with("mend pet switched off in a fight goes on till its end", HUNTER, function(ns, world, scenario)
	pull(ns)
	health(ns, world, 40)
	if ns.MendPet:Look().alpha ~= 1 then fail(scenario, "SKIPPED -- not lit") return end
	ns.db.profile.beast.fightMend = false
	health(ns, world, 100)
	if ns.MendPet:Look().alpha ~= 0 then fail(scenario, "the pet is well and the button stays lit") end
	release(ns)
	pull(ns)
	if ns.MendPet:Button():IsShown() then fail(scenario, "it is still there in the next fight") end
	release(ns)
end)

---------------------------------------------------------------------------
-- other people's casts
---------------------------------------------------------------------------

-- The client hands the unit of anybody's cast over hidden (WoW Forever and retail): the
-- three buttons hear the player's own casts alone, so there is nothing to compare.
do
	local function own(ns, frame, scenario, what)
		local units = frame.unitEvents and frame.unitEvents.UNIT_SPELLCAST_SUCCEEDED
		if frame._events and frame._events.UNIT_SPELLCAST_SUCCEEDED then fail(scenario, what .. " hears everybody's casts") end
		if not (units and #units == 1 and units[1] == "player") then fail(scenario, what .. " does not hear your own casts") end
	end
	with("forever: only your own casts are heard (the cure)", FOREVER, function(ns, _, scenario)
		pull(ns)
		own(ns, ns.CureFight.frame, scenario, "the cure button")
		release(ns)
		if ns.CureFight.frame.unitEvents.UNIT_SPELLCAST_SUCCEEDED then fail(scenario, "it listens after the fight") end
	end)
	with("forever: only your own casts are heard (Mend Pet)", { flavour = "camelot", class = "HUNTER", known = HUNTER.known, pet = true },
		function(ns, _, scenario) own(ns, ns.MendPet.frame, scenario, "the Mend Pet button") end)
	with("forever: only your own casts are heard (break free)", { flavour = "camelot", class = "MAGE", race = "Scourge", known = { WOTF } },
		function(ns, _, scenario)
			pull(ns)
			lose()
			Mock.clickAt(ns.BreakFree:Button())
			own(ns, ns.BreakFree.frame, scenario, "Will of the Forsaken")
			release(ns)
		end)
end

---------------------------------------------------------------------------
-- the wards
---------------------------------------------------------------------------

with("a class with no ward pays nothing for the ward switch", { class = "WARRIOR", known = { 6673 },
	setup = function(_, p) p.reactiveWards = true end }, function(ns, world, scenario)
	ns.addon:Tick()
	world.asked = 0
	ns.addon:Tick()
	local on = world.asked
	if ns.ReactiveWards:Wanted() then fail(scenario, "every idle scan has work to do") end
	ns.db.profile.prompt.reactiveWards = false
	ns.addon:Tick()
	world.asked = 0
	ns.addon:Tick()
	if on ~= world.asked then fail(scenario, ("an idle scan asks for %d spells more than with the switch off"):format(on - world.asked)) end
	-- A ward learned with the switch on is heard of.
	ns.db.profile.prompt.reactiveWards = true
	ns.addon:Tick()
	world.known[543] = true
	Mock.frameEvent("SPELLS_CHANGED")
	if not ns.ReactiveWards.Knows() then fail(scenario, "a ward just learned is not known") end
end)

---------------------------------------------------------------------------
-- what is never to be cured
---------------------------------------------------------------------------

for _, row in ipairs({
	{ "tbc", { 43522, 34438, 34439, 35183 }, "Magic" },
	{ "tbc", { 45032, 45034 }, "Curse" },
	{ "mists", { 43522, 34438, 34439, 35183, 65812, 89421, 89435, 133597, 138609, 139822 }, "Magic" },
	{ "mists", { 45032, 45034 }, "Curse" },
}) do
	local flavour, ids, kind = row[1], row[2], row[3]
	local env = { flavour = flavour, class = "PRIEST", known = { 527 } }
	if kind == "Curse" then env.class, env.known = "MAGE", { 475 } end
	with(("%s: a debuff that hurts when it is cured lights no button (%s)"):format(flavour, kind), env, function(ns, world, scenario)
		pull(ns)
		lands(world, "party1", kind)
		if ns.CureFight:Look().alpha ~= 1 then fail(scenario, "SKIPPED -- a plain debuff is not offered") return end
		goes(world, "party1")
		for _, id in ipairs(ids) do
			lands(world, "party1", kind, id)
			if ns.CureFight:Look().alpha ~= 0 then fail(scenario, id .. " is offered") end
			goes(world, "party1")
		end
		release(ns)
	end)
end

---------------------------------------------------------------------------
-- what it says, and how it moves
---------------------------------------------------------------------------

with("the cure's first line is who needs it, in their class colour", {}, function(ns, world, scenario)
	pull(ns)
	lands(world, "party1", "Curse")
	local look = ns.CureFight:Look()
	local function lines()
		local says = ns.CureFight:Look().says or ""
		return says:match("^([^\n]*)") or "", says:match("\n(.*)$") or ""
	end
	local class = select(2, UnitClass("party1"))
	local colour = RAID_CLASS_COLORS[class] and RAID_CLASS_COLORS[class].colorStr
	local name, key = lines()
	if not colour then fail(scenario, "SKIPPED -- no class colour in the mock") return end
	if name ~= "|c" .. colour .. "Gwen|r" then fail(scenario, "with one in need it reads: " .. name) end
	if not (key:find("^Cursed") and key:find("click", 1, true)) then fail(scenario, "under it: " .. key) end
	if look.word:GetText() ~= "Cursed" then fail(scenario, "its word is " .. tostring(look.word:GetText())) end
	lands(world, "party2", "Curse")
	name = lines()
	if not name:find("+1", 1, true) then fail(scenario, "with two in need it reads: " .. name) end
	goes(world, "party1")
	goes(world, "party2")
	lands(world, "player", "Curse")
	name = lines()
	if not name:find("You", 1, true) then fail(scenario, "for yourself it reads: " .. name) end
	release(ns)
end)

-- Lit, such a card stands still, whatever Animations says: it looks like any other card.
for _, row in ipairs({
	{ "Will of the Forsaken", UNDEAD, "BreakFree", "MannersBreakFree", function() lose() end, "Feared" },
	{ "Mend Pet", HUNTER, "MendPet", "MannersMendPet", function(ns, world) health(ns, world, 40) end, "Pet low" },
	{ "the cure", {}, "CureFight", "MannersCureFight", function(_, world) lands(world, "party1", "Curse") end, "Cursed" },
}) do
	local what, env, module, frameName, need, word = row[1], row[2], row[3], row[4], row[5], row[6]
	with(("%s lit has a card's gold edge and its word, and nothing on it moves"):format(what), env, function(ns, world, scenario)
		pull(ns)
		need(ns, world)
		local look = ns[module]:Look()
		if look.alpha ~= 1 then fail(scenario, "SKIPPED -- not lit") return end
		if world.pulses[frameName] then fail(scenario, "it has an animation of its own") end
		if not look.art.gold:IsShown() or not look.word:IsShown() or look.word:GetText() ~= word then
			fail(scenario, "its word is " .. tostring(look.word:GetText()))
		end
		if look.icon:GetWidth() ~= 56 or ns[module]:Button():GetWidth() ~= 68 then
			fail(scenario, ("an icon of %s on a card of %s"):format(look.icon:GetWidth(), ns[module]:Button():GetWidth()))
		end
		release(ns)
	end)
end

do
	local scenario = P .. "calm animations: the achievement banner fades and neither slides nor shines"
	Mock.reset()
	Mock.class = "PRIEST"
	local savedDB = rawget(_G, "MannersAchievementsDB")
	MannersAchievementsDB = nil
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		Mock.runTimers(60)
		local A = ns.Achievements
		H.findOption(ns.optionsTable, "achievementNotification").set(nil, "banner")
		for _, effects in ipairs({ "full", "calm" }) do
			ns.db.profile.prompt.effects = effects
			A.Announce(A.BY_ID.returns, 1)
			Mock.runTimers(0)
			local b = A.BannerPlace.frame()
			if not b:IsShown() then fail(scenario, "SKIPPED -- no banner, " .. effects) return end
			local slid, shone, faded = false, false, b.art:GetAlpha() < 0.01
			for _ = 1, 45 do
				local pt = b.art.points[#b.art.points]
				if (pt[5] or 0) ~= 0 then slid = true end
				if b.glint:IsShown() or b.glow:IsShown() then shone = true end
				local step = b:GetScript("OnUpdate")
				if step then step(b, 0.1) end
			end
			if not faded then fail(scenario, effects .. ": it is there at once") end
			if effects == "full" and not (slid and shone) then fail(scenario, "full animations, and it does not slide or shine") end
			if effects == "calm" and slid then fail(scenario, "calm, and it slides in") end
			if effects == "calm" and shone then fail(scenario, "calm, and a light crosses its shield") end
			if b:IsShown() then fail(scenario, "SKIPPED -- it never went") end
		end
		for _, e in ipairs(ns.errors or {}) do
			if not e.expected then fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err)) end
		end
	end)
	MannersAchievementsDB = savedDB
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end
