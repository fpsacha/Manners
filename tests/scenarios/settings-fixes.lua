-- Round 30, the settings: four faults, each held here by what the player
-- would see.
--
--   * The raid groups switched off on Who to buff (filters.skipRaidGroups)
--     never travelled in /manners export, and an import, which replaces the
--     profile's settings and puts everything it does not name back to its
--     default, left them as they were. ShareFields walks the defaults and
--     knew only buff.skip as a set; the groups' default is an empty table, so
--     the walk found nothing in it. They travel now as group numbers. The
--     never-offer list, empty by default too, stays out on purpose: it is
--     real players' names, and a paste keeps it.
--   * "Give this character its own settings" went to an own profile that was
--     only visited instead of copying the shared settings into it. The repair
--     (ClampSettings) stamps every profile it meets with keys that have no
--     default, AceDB keeps them, and an own profile picked once on the
--     Profiles tab and left without a change was never empty again.
--   * A string the same version made on another game client was said to come
--     "from a newer version of Manners": each client has its own own-buff
--     families (ownBuffs.pick.<key>), and every name Parse did not know was
--     counted as a later version's.
--   * ClampSettings let NaN (a hand-edited 0/0) through every number it
--     bounds: NaN is below and above nothing, so no group cast was ever
--     offered with atLeast at NaN.
--
-- Every scenario name starts with "settings-fix:" so the mutations in
-- tests/mutations/settings-fixes.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive
local optionText = H.optionText

local function said() return table.concat(Mock.printed or {}, "\n") end

-- The settings string's own checksum, written out again here.
local function signed(body)
	local head = "MNR1:" .. body
	local h = 0
	for i = 1, #head do h = (h * 31 + head:byte(i)) % 16777213 end
	return head .. ":" .. ("%06x"):format(h)
end

-- One driven session with body(ns) run, the mock reset after it whatever
-- happens.
local function session(scenario, body)
	Mock.reset()
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		ns.Prompt:ExitTest()
		local ok, err = pcall(body, ns)
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end
	Mock.reset()
end

-- ------------------------------------------------------------------ raid groups

-- Backup and restore: exported, the profile lost, the string read back.
do
	local scenario = "settings-fix: an export carries the raid groups switched off"
	session(scenario, function(ns)
		local p = ns.db.profile
		p.filters.skipRaidGroups[3] = true
		p.filters.skipRaidGroups[7] = true
		p.prompt.width = 260
		local text = ns.ExportSettings()
		if not text:find("filters.skipRaidGroups=3,7", 1, true) then
			fail(scenario, "the export does not name groups 3 and 7: " .. text)
		end

		p.filters.skipRaidGroups[3] = nil
		p.filters.skipRaidGroups[7] = nil
		p.prompt.width = 220
		local ok, message = ns.ImportSettings(text)
		if not ok then
			fail(scenario, "SKIPPED -- its own export was refused: " .. tostring(message))
		elseif p.prompt.width ~= 260 then
			fail(scenario, "SKIPPED -- the width did not come back either")
		elseif p.filters.skipRaidGroups[3] ~= true or p.filters.skipRaidGroups[7] ~= true then
			fail(scenario, ("restoring an export lost the raid groups switched off: group 3 %s, group 7 %s (string: %s)")
				:format(tostring(p.filters.skipRaidGroups[3]), tostring(p.filters.skipRaidGroups[7]), text))
		end
	end)
end

-- Somebody else's string, which offers every group: the importer's own group
-- switched off goes back on, and the undo switches it off again.
do
	local scenario = "settings-fix: an import puts the raid groups it does not name back on"
	session(scenario, function(ns)
		local p = ns.db.profile
		p.prompt.width = 300
		local theirs = ns.ExportSettings()
		p.prompt.width = 220
		p.filters.skipRaidGroups[5] = true
		local ok = ns.ImportSettings(theirs)
		p = ns.db.profile
		if not ok then
			fail(scenario, "SKIPPED -- the string was refused")
		elseif p.prompt.width ~= 300 then
			fail(scenario, "SKIPPED -- the import did not apply")
		elseif p.filters.skipRaidGroups[5] ~= nil then
			fail(scenario, "an import that replaces this profile's settings left raid group 5 switched off")
		else
			ns.UndoImport()
			if p.filters.skipRaidGroups[5] ~= true then
				fail(scenario, "the undo did not switch raid group 5 off again")
			end
		end
	end)
end

-- Read as group numbers, and only the eight a raid has.
do
	local scenario = "settings-fix: a string's raid groups are read as group numbers"
	session(scenario, function(ns)
		local p = ns.db.profile
		local ok, message = ns.ImportSettings(signed("filters.skipRaidGroups=2,8;prompt.width=250"))
		if not ok then
			fail(scenario, "a string with raid groups was refused: " .. tostring(message))
		elseif p.filters.skipRaidGroups[2] ~= true or p.filters.skipRaidGroups[8] ~= true
			or p.filters.skipRaidGroups["2"] ~= nil then
			fail(scenario, ("groups 2 and 8 were not switched off by number: 2 %s, 8 %s, \"2\" %s")
				:format(tostring(p.filters.skipRaidGroups[2]), tostring(p.filters.skipRaidGroups[8]),
					tostring(p.filters.skipRaidGroups["2"])))
		end
		p.prompt.width = 220
		ok = ns.ImportSettings(signed("filters.skipRaidGroups=3,9;prompt.width=250"))
		if ok or p.prompt.width ~= 220 then
			fail(scenario, "a string switching off a raid group 9 was read")
		end
	end)
end

-- The never-offer list: names put there by hand, never written into a line
-- handed to somebody, and kept through a paste as the page's reset keeps it.
-- A guard on a decision, not on a fault: no mutation undoes it in one place.
do
	local scenario = "settings-fix: the never-offer list stays out of a string and through a paste"
	session(scenario, function(ns)
		local p = ns.db.profile
		p.never["Griefer Grim"] = true
		local text = ns.ExportSettings()
		if text:find("Griefer", 1, true) then
			fail(scenario, "the export carries a name off the never-offer list: " .. text)
		end
		local ok, message = ns.ImportSettings(signed("prompt.width=250;never.Somebody=1"))
		if not ok then
			fail(scenario, "SKIPPED -- the string was refused: " .. tostring(message))
		else
			if not ns.db.profile.never["Griefer Grim"] then
				fail(scenario, "a paste emptied the never-offer list")
			end
			if tostring(message):find("newer version", 1, true) then
				fail(scenario, "a never-offer name in a string was called a newer version's setting: " .. message)
			end
		end
	end)
end

-- ------------------------------------------------------------------ own profile

local ME, ALT = "Mort Defrette - Realm", "Bob Barley - Realm"

-- AceDB's record of who is on which profile, its keys and its CopyProfile, as
-- hunt13-fix3.lua adds them to the mock's AceDB (which switches profiles the
-- library's way, defaults stripped on the way out).
local function accountOf(ns, others)
	local db, sv = ns.db, Mock.sv
	local calls = { copy = 0 }
	sv.profileKeys = { [ME] = sv.profileName or "Default" }
	for char, profile in pairs(others) do sv.profileKeys[char] = profile end
	db.sv, db.keys = sv, { char = ME }
	db.GetCurrentProfile = function() return sv.profileName or "Default" end
	local realSet = db.SetProfile
	db.SetProfile = function(self, name)
		realSet(self, name)
		sv.profileKeys[ME] = name
	end
	local function fill(dest, src)
		for k, v in pairs(src) do
			if type(v) == "table" then
				if type(dest[k]) ~= "table" then dest[k] = {} end
				fill(dest[k], v)
			else
				dest[k] = v
			end
		end
	end
	db.CopyProfile = function(self, name)
		calls.copy = calls.copy + 1
		local source = sv.profiles[name]
		if type(source) ~= "table" then error("Cannot copy profile '" .. tostring(name) .. "'. It does not exist.") end
		wipe(self.profile)
		fill(self.profile, ns.defaults.profile)
		fill(self.profile, source)
		local copied = Mock.dbCallbacks["OnProfileCopied"]
		if copied then copied.target[copied.method](copied.target, "OnProfileCopied", self, name) end
	end
	return calls, function()
		db.SetProfile, db.CopyProfile, db.GetCurrentProfile = realSet, nil, nil
		db.sv, db.keys = nil, nil
	end
end

local function ownSession(scenario, body)
	Mock.reset()
	Mock.sv = {}
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		ns.Prompt:ExitTest()
		local own = ns.optionsTable.args.general.args.ownProfile
		local calls, undo = accountOf(ns, { [ALT] = "Default" })
		local ok, err = pcall(body, ns, own, calls)
		undo()
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
	end
	Mock.reset()
end

-- What a profile left behind holds, for the failure line.
local function holds(t)
	local keys = {}
	for k, v in pairs(t or {}) do
		if type(v) == "table" then
			for k2 in pairs(v) do keys[#keys + 1] = k .. "." .. tostring(k2) end
		else
			keys[#keys + 1] = k
		end
	end
	table.sort(keys)
	return table.concat(keys, ", ")
end

-- The character's own name picked under Existing Profiles, looked at, and
-- left without a change: it holds only what the repair stamped on it.
do
	local scenario = "settings-fix: an own profile only visited is filled from the shared one"
	ownSession(scenario, function(ns, own, calls)
		ns.db.profile.prompt.width = 400
		ns.db.profile.sources.strangers = false
		ns.db:SetProfile(ME)
		ns.db:SetProfile("Default")
		if type(Mock.sv.profiles[ME]) ~= "table" or next(Mock.sv.profiles[ME]) == nil then
			fail(scenario, "SKIPPED -- the visit left nothing behind, so this is hunt13-fix3's empty profile")
		end
		if optionText(own.name) ~= "Give this character its own settings" then
			fail(scenario, ("an own profile nobody changed counts as one to go back to (%s); it holds only %s")
				:format(optionText(own.name), holds(Mock.sv.profiles[ME])))
		end
		own.func()
		local p = ns.db.profile
		if ns.db:GetCurrentProfile() ~= ME then
			fail(scenario, "SKIPPED -- the press did not switch to " .. ME)
		elseif calls.copy ~= 1 or p.prompt.width ~= 400 or p.sources.strangers ~= false then
			fail(scenario, ("the press landed on a profile of defaults, not the shared settings: %d copies, width %s, passers-by %s, firstRun %s")
				:format(calls.copy, tostring(p.prompt.width), tostring(p.sources.strangers), tostring(p.firstRun)))
		end
	end)
end

-- Lines of the player's own typed into it on the visit: set up, so gone back
-- to and never copied over.
do
	local scenario = "settings-fix: an own profile with lines typed on it is gone back to"
	ownSession(scenario, function(ns, own, calls)
		ns.db:SetProfile(ME)
		ns.db.profile.speech.phrases = "Mine, {name}."
		ns.db:SetProfile("Default")
		if optionText(own.name) ~= "Go back to this character's own settings" then
			fail(scenario, ("an own profile holding lines the player typed counts as untouched (%s); it holds %s")
				:format(optionText(own.name), holds(Mock.sv.profiles[ME])))
		end
		own.func()
		if calls.copy ~= 0 or ns.db.profile.speech.phrases ~= "Mine, {name}." then
			fail(scenario, "going back copied the shared settings over the lines typed on it: "
				.. tostring(ns.db.profile.speech.phrases))
		end
		if not said():find("back on its own settings", 1, true) then
			fail(scenario, "going back said: " .. said())
		end
	end)
end

-- ------------------------------------------------------------------ other clients

local CASES = {
	-- Made on Forever by a mage who switched an own buff's reminder on (off by
	-- default since 1.12), read on Burning Crusade and on retail.
	{ from = "camelot", class = "MAGE", family = "imbue", value = "auto", into = "tbc" },
	{ from = "camelot", class = "MAGE", family = "familiar", value = "auto", into = "mainline" },
	-- Made on Burning Crusade by a druid who switched Omen of Clarity off, read
	-- on Forever, which has no Omen family.
	{ from = "tbc", class = "DRUID", family = "omen", value = "off", into = "camelot" },
}

for _, case in ipairs(CASES) do
	local scenario = ("settings-fix: a %s string read on %s is not called newer (%s)")
		:format(case.from, case.into, case.family)
	local text
	Mock.reset()
	Mock.setFlavour(case.from)
	Mock.class = case.class
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		ns.Prompt:ExitTest()
		if not ns.FindOwnFamily(case.family) then
			fail(scenario, "SKIPPED -- " .. case.from .. " has no " .. case.family .. " family")
		else
			ns.db.profile.ownBuffs.pick[case.family] = case.value
			ns.db.profile.prompt.width = 260
			text = ns.ExportSettings()
			if not tostring(text):find("ownBuffs.pick." .. case.family .. "=", 1, true) then
				fail(scenario, "SKIPPED -- the export does not carry the pick: " .. tostring(text))
				text = nil
			end
		end
	end
	Mock.reset()

	if text then
		Mock.reset()
		Mock.setFlavour(case.into)
		Mock.class = case.class
		local other = load(scenario)
		if other then
			drive(scenario, other)
			other.Prompt:ExitTest()
			Mock.printed = {}
			local ok, message = other.ImportSettings(text)
			if not ok then
				fail(scenario, "SKIPPED -- the string was refused: " .. tostring(message))
			elseif other.db.profile.prompt.width ~= 260 then
				fail(scenario, "SKIPPED -- the import did not apply")
			elseif tostring(message):find("newer version", 1, true) then
				fail(scenario, ("a string the same version made on %s is said to come from a newer Manners: %s")
					:format(case.from, tostring(message)))
			end
		end
		Mock.reset()
	end
end

-- An own buff no client of this version has is still a later version's.
do
	local scenario = "settings-fix: an own buff no client has is still called newer"
	session(scenario, function(ns)
		local ok, message = ns.ImportSettings(signed("prompt.width=250;ownBuffs.pick.notafamily=off"))
		if not (ok and tostring(message):find("newer version", 1, true)) then
			fail(scenario, "an own buff no client has was skipped without a word: " .. tostring(message))
		end
	end)
end

-- ------------------------------------------------------------------ NaN

do
	local scenario = "settings-fix: a NaN in a saved number is put back to its default"
	session(scenario, function(ns)
		local p = ns.db.profile
		local d = ns.defaults.profile
		local nan = 0 / 0
		p.groupBuffs.atLeast = nan
		p.timing.scanInterval = nan
		p.prompt.scale = nan
		p.filters.manaFloor = nan
		ns.ClampSettings()
		for _, f in ipairs({
			{ "groupBuffs.atLeast", p.groupBuffs.atLeast, d.groupBuffs.atLeast },
			{ "timing.scanInterval", p.timing.scanInterval, d.timing.scanInterval },
			{ "prompt.scale", p.prompt.scale, d.prompt.scale },
			{ "filters.manaFloor", p.filters.manaFloor, d.filters.manaFloor },
		}) do
			if f[2] ~= f[3] then
				fail(scenario, ("%s is %s after the repair, not its default %s")
					:format(f[1], tostring(f[2]), tostring(f[3])))
			end
		end
	end)
end

-- ------------------------------------------------------------------ rows
-- How many to list is a count of rows: an imported or hand-edited 2.5 listed
-- two in the preview and three on the prompt, and hung a list above the
-- prompt half a row off. The repair makes it whole.
do
	local scenario = "settings-fix: a fractional list length is a whole number of rows"
	session(scenario, function(ns)
		local p = ns.db.profile
		p.prompt.queueRows = 2.5
		ns.ClampSettings()
		if p.prompt.queueRows ~= 2 then
			fail(scenario, "How many to list is " .. tostring(p.prompt.queueRows) .. " after the repair, not 2")
		end
	end)
end

-- ====================================================================
-- Hunt 1216, the settings: what a page's reset leaves behind, and rows
-- drawn for a module that is not there. Red on the unfixed tree.
-- ====================================================================

local MODULE_TOC = {
	combat = "Modules/Combat/Manners_Combat.toc",
	achievements = "Modules/Achievements/Manners_Achievements.toc",
	pets = "Modules/Pets/Manners_Pets.toc",
	mybuffs = "Modules/MyBuffs/Manners_MyBuffs.toc",
	services = "Modules/Services/Manners_Services.toc",
}

-- One driven session as `class` on `flavour`; `modules` nil loads every
-- optional module, a list loads the core and only those. `known`, a set of
-- spell ids, is all the character knows when given.
local function hunt(scenario, flavour, class, modules, body, known)
	Mock.reset()
	Mock.sv = {}
	if flavour then Mock.setFlavour(flavour) end
	if class then Mock.class = class end
	local wasKnown, wasPlayer = rawget(_G, "IsSpellKnown"), rawget(_G, "IsPlayerSpell")
	if known then
		rawset(_G, "IsSpellKnown", function(id) return known[id] == true end)
		rawset(_G, "IsPlayerSpell", function(id) return known[id] == true end)
	end
	local ok, err = pcall(function()
		local ns = load(scenario, modules ~= nil)
		if not ns then return end
		for _, id in ipairs(modules or {}) do
			if not H.loadModule(scenario, MODULE_TOC[id]) then return end
		end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI)
		if ns.CloseOptions then ns.CloseOptions() end
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	rawset(_G, "IsSpellKnown", wasKnown)
	rawset(_G, "IsPlayerSpell", wasPlayer)
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- Whether the window draws `path` on the page it is placed on, opened now.
local function drawn(ns, UI, path)
	local page = H.placedOn(ns, path)
	if not page then return false, "unplaced" end
	ns.OpenOptions(page)
	ns.RefreshOptionsDisplay()
	local w = UI.Where(path)
	if not (w and w.e and w.e.row and w.e.visible and w.sec.visible) then return false, page end
	-- One card of several, for a class it means nothing to.
	if UI.Hidden(UI.Item(path)) then return false, page end
	return true, page, w.e.row
end

local function active(id) return MannersAPI and MannersAPI:ModuleActive(id) == true end

local ALL = { "camelot", "vanilla", "tbc", "mists", "mainline" }

-- 1. Buffs I give's reset and the two Battle Shout switches beside the third.
for _, flavour in ipairs(ALL) do
	local scenario = "settings-fix: " .. flavour .. ": Buffs I give's reset puts the Battle Shout switches back"
	hunt(scenario, flavour, "WARRIOR", nil, function(ns, UI)
		local b = ns.db.profile.buff
		local shout = ns.FindBuff("WARRIOR", "battleshout")
		if not (shout and shout.recipientMelee) then return end
		for _, key in ipairs({ "shoutMelee", "shoutCombatInstances" }) do
			if H.placedOn(ns, "who." .. key) ~= "who" then
				fail(scenario, "SKIPPED -- who." .. key .. " is not on Buffs I give")
				return
			end
			if ns.defaults.profile.buff[key] ~= false then
				fail(scenario, "SKIPPED -- buff." .. key .. " does not default to false")
				return
			end
		end
		b.shoutMelee, b.shoutCombatInstances, b.shoutOffFight = true, true, not ns.defaults.profile.buff.shoutOffFight
		if ns.OptionsPage.ResetPage("who") ~= true then fail(scenario, "SKIPPED -- the reset did not run") return end
		if b.shoutOffFight ~= ns.defaults.profile.buff.shoutOffFight then
			fail(scenario, "SKIPPED -- the reset did not put buff.shoutOffFight back either")
		end
		for _, key in ipairs({ "shoutMelee", "shoutCombatInstances" }) do
			if b[key] ~= false then fail(scenario, "Reset this page left buff." .. key .. " at " .. tostring(b[key])) end
		end
	end)
end

-- 2. A rogue's Words and emotes: First name only is drawn, so it resets.
for _, flavour in ipairs(ALL) do
	local scenario = "settings-fix: " .. flavour .. ": a rogue's reset puts First name only back"
	hunt(scenario, flavour, "ROGUE", nil, function(ns, UI)
		local p = ns.db.profile
		p.prompt.thankWhisper = true
		local is, page = drawn(ns, UI, "click.thankFirstName")
		if not is then
			fail(scenario, "SKIPPED -- First name only is not drawn for a rogue (" .. tostring(page) .. ")")
			return
		end
		if ns.defaults.profile.speech.firstNameOnly ~= false then
			fail(scenario, "SKIPPED -- speech.firstNameOnly does not default to false")
			return
		end
		p.speech.firstNameOnly = true
		if ns.OptionsPage.ResetPage(page) ~= true then fail(scenario, "SKIPPED -- the reset did not run") return end
		if p.prompt.thankWhisper ~= ns.defaults.profile.prompt.thankWhisper then
			fail(scenario, "SKIPPED -- the reset did not put the whispered thank-you back")
		end
		if p.speech.firstNameOnly ~= false then
			fail(scenario, "the page drew First name only for a rogue and its reset left it ticked")
		end
	end)
end

-- 3. Services' reset and the switch that leads the page.
do
	local scenario = "settings-fix: Services' reset puts People who ask me in chat back"
	hunt(scenario, nil, "MAGE", nil, function(ns, UI)
		if not active("services") then fail(scenario, "SKIPPED -- Services is not active") return end
		local s = ns.db.profile.sources
		if ns.defaults.profile.sources.asked ~= false then
			fail(scenario, "SKIPPED -- sources.asked does not default to false")
			return
		end
		local is, page = drawn(ns, UI, "who.servicesAsked")
		if not is or page ~= "services" then
			fail(scenario, "SKIPPED -- who.servicesAsked is not drawn on Services (" .. tostring(page) .. ")")
			return
		end
		s.asked = true
		s.courtesyTarget = not ns.defaults.profile.sources.courtesyTarget
		if ns.OptionsPage.ResetPage("services") ~= true then fail(scenario, "SKIPPED -- the reset did not run") return end
		if s.courtesyTarget ~= ns.defaults.profile.sources.courtesyTarget then
			fail(scenario, "SKIPPED -- the reset did not put sources.courtesyTarget back")
		end
		if s.asked ~= false then
			fail(scenario, "Services' reset left its lead switch, People who ask me in chat, on")
		end
	end)
end

-- 4. Prompt look's reset and Move it in Edit Mode.
do
	local scenario = "settings-fix: Prompt look's reset puts Move it in Edit Mode back"
	hunt(scenario, nil, "MAGE", nil, function(ns, UI)
		local p = ns.db.profile.prompt
		if ns.defaults.profile.prompt.moveInEditMode ~= true then
			fail(scenario, "SKIPPED -- prompt.moveInEditMode does not default to true")
			return
		end
		local page = H.placedOn(ns, "appearance.moveInEditMode")
		if page ~= "appearance" then fail(scenario, "SKIPPED -- the switch is on " .. tostring(page)) return end
		p.moveInEditMode = false
		p.scale = 1.4
		if ns.OptionsPage.ResetPage("appearance") ~= true then fail(scenario, "SKIPPED -- the reset did not run") return end
		if p.scale ~= ns.defaults.profile.prompt.scale then fail(scenario, "SKIPPED -- the scale was not put back") end
		if p.moveInEditMode ~= true then
			fail(scenario, "Prompt look's reset left Move it in Edit Mode off")
		end
	end)
end

-- 5. Consumables there too, with no My Buffs module.
do
	local scenario = "settings-fix: Consumables there too is not drawn without My Buffs"
	hunt(scenario, nil, "MAGE", {}, function(ns, UI)
		if active("mybuffs") then fail(scenario, "SKIPPED -- My Buffs is active") return end
		local is, page, row = drawn(ns, UI, "when.battleItems")
		if is then
			local note = row and ns.WindowWidgets.OffNote(row) or ""
			fail(scenario, ("drawn on %s with My Buffs off, greyed=%s, reason %q"):format(tostring(page), tostring(row and row.off), note))
		end
		-- No page places it then; the fallback dialog would still draw it.
		if not ns.WindowBind.Hidden(ns.WindowBind.Item("when.battleItems")) then
			fail(scenario, "shown by its own rule, with nothing loaded that it could widen")
		end
	end)
end

-- 6. The three own-buff knobs, with no My Buffs and no Combat module.
do
	local scenario = "settings-fix: the own-buff skip and wording are not drawn without My Buffs"
	hunt(scenario, nil, "MAGE", {}, function(ns, UI)
		if active("mybuffs") or active("combat") then fail(scenario, "SKIPPED -- a module is active") return end
		for _, path in ipairs({ "advanced.ownSkipMinutes", "advanced.ownSkipChoices", "advanced.reasonSelf" }) do
			local is, page, row = drawn(ns, UI, path)
			if is then
				fail(scenario, ("%s is drawn on %s (greyed=%s) with no module that offers an own buff"):format(path, tostring(page), tostring(row and row.off)))
			end
		end
	end)
end

-- 6b. With Combat alone a cure for yourself is still offered, skipped by a
-- right-click and worded by For my own buff: the three stay.
do
	local scenario = "settings-fix: the own-buff skip and wording stay with Combat alone"
	hunt(scenario, nil, "MAGE", { "combat" }, function(ns, UI)
		if active("mybuffs") or not active("combat") then fail(scenario, "SKIPPED -- the modules are not Combat alone") return end
		for _, path in ipairs({ "advanced.ownSkipMinutes", "advanced.ownSkipChoices", "advanced.reasonSelf" }) do
			local is, page = drawn(ns, UI, path)
			if not is then
				fail(scenario, ("%s is not drawn (%s) with Combat on, which offers a cure for yourself"):format(path, tostring(page)))
			end
		end
	end)
end

-- 7. A warrior's People page: nothing for passers-by, so no passer-by filters.
for _, flavour in ipairs(ALL) do
	local scenario = "settings-fix: " .. flavour .. ": a warrior is not drawn the passer-by filters"
	hunt(scenario, flavour, "WARRIOR", nil, function(ns, UI)
		if not ns.OnlyReachesGroup() then
			fail(scenario, "SKIPPED -- this warrior reaches more than the group")
			return
		end
		if drawn(ns, UI, "who.strangers") then
			fail(scenario, "SKIPPED -- the Passers-by switch is drawn")
			return
		end
		for _, path in ipairs({ "who.skipHigherPassers", "who.lowRankPassers", "who.skipNearbyClasses" }) do
			local is, page, row = drawn(ns, UI, path)
			if is then
				fail(scenario, ("%s is drawn on %s (greyed=%s) for a class with nothing for passers-by"):format(path, tostring(page), tostring(row and row.off)))
			end
		end
	end, { [6673] = true })
end

-- 8. Mend Pet in a fight, greyed by a master the Pets module owns.
do
	local scenario = "settings-fix: Mend Pet in a fight is not held by a Pets master with Pets off"
	hunt(scenario, nil, "HUNTER", { "combat" }, function(ns, UI)
		if active("pets") or not active("combat") then fail(scenario, "SKIPPED -- the modules are not Combat alone") return end
		if not (ns.MendPet and ns.MendPet.KnowsMend()) then fail(scenario, "SKIPPED -- no Mend Pet known") return end
		ns.db.profile.beast.all = false
		local is, page, row = drawn(ns, UI, "appearance.mendInFight")
		if not is then fail(scenario, "SKIPPED -- the switch is not drawn (" .. tostring(page) .. ")") return end
		local note = ns.WindowWidgets.OffNote(row)
		if row.off and not note then
			fail(scenario, "greyed with no reason under it, by a master (beast.all) no page draws with Pets off")
		end
		ns.OptionsPage.ResetPage(page)
		if ns.db.profile.beast.all == false and ns.WindowUI.Disabled(ns.WindowUI.Item("appearance.mendInFight")) then
			fail(scenario, "the page's reset cannot bring the Mend Pet switch back either")
		end
		-- The switch and the button agree: ticked and live, the button is armed
		-- for a hunter who has had a pet, and /manners debug says the same.
		local beast = ns.db.profile.beast
		beast.all, beast.fightMend = false, true
		ns.db.char.beastLast = "Humar"
		if not ns.WindowUI.Disabled(ns.WindowUI.Item("appearance.mendInFight")) then
			local line = (ns.MendPetLines() or {})[1] or ""
			if ns.MendPet.Applies() ~= true then
				fail(scenario, "the switch is live and ticked, and the button still counts the master: " .. line)
			elseif not line:find("switch on", 1, true) then
				fail(scenario, "the debug line reads the master the button no longer does: " .. line)
			end
		end
	end, { [883] = true, [982] = true, [136] = true })
end

-- 9. My own buffs: the reasons under the place rows with the reminders off.
-- Food outside is under Consumables only, greyed itself: not drawn then.
do
	local scenario = "settings-fix: Places says which switch greys the consumables rows"
	hunt(scenario, nil, "MAGE", nil, function(ns, UI)
		if not active("mybuffs") then fail(scenario, "SKIPPED -- My Buffs is not active") return end
		local p = ns.db.profile
		p.ownBuffs.itemsInDungeons = true
		p.sources.self = false
		local B, W = ns.WindowBind, ns.WindowWidgets
		local selfName = B.Text(B.Item("who.self"), "name")
		for _, path in ipairs({ "who.ownFoodOutside", "when.battleItems" }) do
			if drawn(ns, UI, path) and not UI.Disabled(UI.Item("who.ownDungeons")) then
				fail(scenario, path .. " is drawn under a switch that is greyed")
			end
		end
		-- And neither is live: both widen reminders that are off.
		for _, path in ipairs({ "who.ownFoodOutside", "when.battleItems" }) do
			if not UI.Disabled(UI.Item(path)) then fail(scenario, path .. " is live with the reminders off") end
		end
		for _, path in ipairs({ "who.ownDungeons", "who.ownCities" }) do
			local is, page, row = drawn(ns, UI, path)
			if not is then
				fail(scenario, "SKIPPED -- " .. path .. " is not drawn (" .. tostring(page) .. ")")
			elseif not row.off then
				fail(scenario, "SKIPPED -- " .. path .. " is not greyed")
			else
				local note = W.OffNote(row) or ""
				if not note:find(selfName, 1, true) then
					fail(scenario, ("%s is greyed by %q being off and says %q"):format(path, selfName, note))
				end
			end
		end
	end)
end

-- 10. The consumables button's size, with no My Buffs module.
do
	local scenario = "settings-fix: the consumables button's size is not drawn without My Buffs"
	hunt(scenario, nil, "MAGE", {}, function(ns, UI)
		if active("mybuffs") then fail(scenario, "SKIPPED -- My Buffs is active") return end
		ns.db.profile.ownBuffs.apart = true
		local is, page = drawn(ns, UI, "appearance.suppliesSize")
		if is then
			fail(scenario, ("drawn on %s with ns.Supplies %s: a slider for a button that cannot appear"):format(tostring(page), tostring(ns.Supplies)))
		end
	end)
end

-- 11. Search and the consumables button's own settings behind their switch.
do
	local scenario = "settings-fix: search finds the consumables button's settings behind its switch"
	hunt(scenario, nil, "MAGE", nil, function(ns, UI)
		if not active("mybuffs") then fail(scenario, "SKIPPED -- My Buffs is not active") return end
		ns.db.profile.ownBuffs.apart = false
		ns.OpenOptions("self")
		local paths = { "who.ownApartName", "who.ownApartMove", "who.ownApartKey", "appearance.suppliesSize" }
		local function listed()
			local seen = {}
			for _, entry in ipairs(UI.SearchEntries()) do
				local ref = entry.ref or {}
				if ref.via then seen[ref.via] = ref.path end
				if ref.path then seen[ref.path] = seen[ref.path] or true end
			end
			return seen
		end
		local off = listed()
		ns.db.profile.ownBuffs.apart = true
		ns.RefreshOptionsDisplay()
		local on = listed()
		for _, path in ipairs(paths) do
			if not on[path] then
				fail(scenario, "SKIPPED -- " .. path .. " is not listed even with the switch on")
			elseif not off[path] then
				fail(scenario, path .. " is not found by search while Put consumables on a button of their own is off")
			end
		end
	end)
end

-- ------------------------------------------ choices kept in a table of their own
-- An action's own health or mana line, the cures of Shift and Ctrl and the fight
-- key's spells start empty, so the walk over the defaults found nothing in them:
-- they were lost on the way, and a paste left the player's own standing.
do
	local scenario = "settings-fix: a settings string carries the fight's own choices"
	local WANT = {
		healthBy = { racial_naaru = 35, ["combat-self_defense-shield-wall"] = 20 },
		manaBy = { racial_leyline = 70 },
		cureFightMods = { DRUID = { plain = 2782, ctrl = 0 }, PRIEST = { shift = 552 } },
		fightKeyPicks = { PRIEST = { plain = "shield", shift = "name:Flash Heal: a, b=c+d" } },
		fightKeyWho = { PRIEST = { plain = "target" } },
	}
	local function holder(ns, key)
		return (key == "healthBy" or key == "manaBy") and ns.db.profile.moments or ns.db.profile.prompt
	end
	local function flat(value)
		if type(value) ~= "table" then return tostring(value) end
		local out = {}
		for k, v in pairs(value) do out[#out + 1] = tostring(k) .. "=" .. flat(v) end
		table.sort(out)
		return "{" .. table.concat(out, ",") .. "}"
	end
	local text, plainText
	Mock.reset()
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		plainText = ns.ExportSettings()
		for key, value in pairs(WANT) do holder(ns, key)[key] = value end
		text = ns.ExportSettings()
	end
	Mock.reset()
	if text then
		local other = load(scenario)
		if other then
			drive(scenario, other)
			-- The player's own, which a paste replaces and the undo gives back.
			other.db.profile.moments.healthBy = { racial_naaru = 60 }
			local ok, message = other.ImportSettings(text)
			if not ok then fail(scenario, "the string was refused: " .. tostring(message)) end
			if tostring(message):find("newer version", 1, true) then fail(scenario, "called a newer version's: " .. tostring(message)) end
			for key, value in pairs(WANT) do
				local got = flat(holder(other, key)[key])
				if got ~= flat(value) then fail(scenario, key .. " came over as " .. got .. ", not " .. flat(value)) end
			end
			other.UndoImport()
			if flat(other.db.profile.moments.healthBy) ~= "{racial_naaru=60}" then
				fail(scenario, "the undo gave back " .. flat(other.db.profile.moments.healthBy))
			end
			other.ImportSettings(plainText)
			if next(other.db.profile.moments.healthBy) ~= nil then fail(scenario, "a string without them left the player's own") end
		end
		Mock.reset()
	end
end

do
	local scenario = "settings-fix: a damaged fight choice in a string is refused, and changes nothing"
	Mock.reset()
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		for _, pair in ipairs({ "moments.healthBy=racial_naaru=200", "moments.manaBy=racial_leyline=x",
			"moments.healthBy=a=20,a=30", "prompt.cureFightMods=DRUID=plain:abc", "prompt.cureFightMods=DRUID=up:1",
			"prompt.fightKeyPicks=PRIEST=plain", "prompt.fightKeyPicks=PRIEST=plain:a:plain:b", "prompt.fightKeyWho=priest=plain:me" }) do
			local ok = ns.ImportSettings(signed("prompt.width=250;" .. pair))
			if ok then fail(scenario, pair .. " was taken") end
			if ns.db.profile.prompt.width == 250 then fail(scenario, pair .. " changed the profile") end
		end
	end
	Mock.reset()
end

-- [second pass, 2]
-- An action in a fight is filed under a key with hyphens in it (Combat's generated
-- ActionsData.lua): the string that carries one is read back, by its own maker too.
do
	local scenario = "settings-fix: a settings string carries the actions switched on in a fight"
	local KICK = "combat-interrupt-pummel"
	local text
	Mock.reset()
	Mock.class = "WARRIOR"
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		-- Combat's folder loads after the profile is there (its Init.lua, Refresh).
		ns.addon:RefreshConfig()
		ns.db.profile.moments[KICK] = true
		ns.db.profile.moments.groups, ns.db.profile.moments.row.version = { { place = "under", size = 64, keys = { KICK } } }, 2
		text = ns.ExportSettings()
		if not tostring(text):find("moments." .. KICK .. "=1", 1, true) then
			fail(scenario, "SKIPPED -- the export does not carry it: " .. tostring(text):sub(1, 300))
			text = nil
		else
			local ok, message = ns.ImportSettings(text)
			if not ok then fail(scenario, "its own maker cannot read it: " .. tostring(message)) end
		end
	end
	Mock.reset()
	if text then
		Mock.class = "WARRIOR"
		local other = load(scenario)
		if other then
			drive(scenario, other)
			other.addon:RefreshConfig()
			local ok, message = other.ImportSettings(text)
			if not ok then fail(scenario, "refused: " .. tostring(message)) end
			if other.db.profile.moments[KICK] ~= true then fail(scenario, "Pummel did not come over") end
			if tostring(message):find("newer version", 1, true) then fail(scenario, "called a newer version's: " .. message) end
			-- The cards' size as it was sent.
			if other.db.profile.moments.groups[1].size ~= 64 then
				fail(scenario, "the cards' size of 64 came over as " .. tostring(other.db.profile.moments.groups[1].size))
			end
		end
		-- With Manners: Combat off its switches do not exist: nothing newer is to blame.
		Mock.reset()
		Mock.class = "WARRIOR"
		local core = load(scenario, true)
		if core then
			drive(scenario, core)
			local ok, message = core.ImportSettings(text)
			if not ok then fail(scenario, "refused without Combat: " .. tostring(message)) end
			if tostring(message):find("newer version", 1, true) then fail(scenario, "without Combat it is called a newer version's: " .. message) end
		end
	end
	Mock.reset()
end
