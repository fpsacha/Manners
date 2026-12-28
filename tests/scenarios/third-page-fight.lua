-- In a fight and My own buffs as a player reads and uses them: a link shift-clicked
-- into the box, the simple view's switches, what the page says when nothing is
-- picked, the tabs, the lists that hide what cannot matter, and the sliders' words.
--
-- Every scenario name starts with "third-page-fight:" so the mutations in
-- tests/mutations/third-page-fight.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive, findOption = H.fail, H.load, H.drive, H.findOption

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local function has(text, part) return tostring(text):find(part, 1, true) ~= nil end

local function say(def, field)
	local v = def and def[field]
	if type(v) == "function" then v = v({}) end
	return v
end

-- opts.class (default MAGE), opts.flavour (default Forever), opts.known (spell ids; none:
-- every spell of the class), opts.held (keys of the class's own families with their
-- first item in the bags), opts.view ("simple", or
-- the full one), opts.before(ns) (before the window opens), opts.globals (put in place
-- before the files load, put back after).
local function with(scenario, opts, body)
	Mock.reset()
	Mock.setFlavour(opts.flavour or "camelot")
	FT.install()
	Mock.class = opts.class or "MAGE"
	local saved = { C_Item = rawget(_G, "C_Item") }
	for name, value in pairs(opts.globals or {}) do
		saved[name] = rawget(_G, name) or false
		rawset(_G, name, value)
	end
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		local set = {}
		for _, id in ipairs(opts.known or {}) do set[id] = true end
		Mock.knownSpells = opts.known and set or setmetatable({}, { __index = function() return true end })
		if opts.held then
			local bags, real = {}, C_Item
			for _, key in ipairs(opts.held) do
				local family = ns.FindOwnFamily(key)
				local item = family and family.spells[1].item
				if not item then error("no item for " .. key) end
				bags[item] = 3
			end
			rawset(_G, "C_Item", nil)
			rawset(_G, "C_Item", setmetatable({ GetItemCount = function(id) return bags[id] or 0 end }, { __index = real or {} }))
		end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		if ns.ForgetScrolls then ns.ForgetScrolls() end
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = opts.view or "full"
		if opts.before then opts.before(ns) end
		body(ns, ns.WindowUI)
		ns.Prompt:ExitTest()
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	for name, value in pairs(saved) do rawset(_G, name, value or nil) end
	FT.uninstall()
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- A row on the page as it stands, whichever of its tabs holds it.
local function drawn(UI, path)
	local w = UI.Where(path)
	if not w then return false end
	if w.sec.sub then UI.ShowSub(w.page, w.sec.sub.key) end
	return UI.RowShown(path)
end

-- ------------------------------------------------------------------ a link into the box
do
	local scenario = "third-page-fight: a shift-clicked item or spell goes into the box it was meant for, and into no other"
	local link = "|cffffffff|Hitem:19022::::::::60:::::|h[Nat Pagle's Extreme Angler FC-5000]|h|r"
	local spell = "|cff71d5ff|Hspell:1459:0|h[Arcane Intellect]|h|r"
	local took = {}
	local split = { shown = false }
	function split:IsShown() return self.shown end
	function split:Hide() self.shown = false end
	with(scenario, { globals = {
		ChatFrameUtil = { InsertLink = function(text) took[#took + 1] = text return false end },
		hooksecurefunc = function(t, name, after)
			local real = t[name]
			t[name] = function(...)
				local answer = real(...)
				after(...)
				return answer
			end
		end,
		StackSplitFrame = split,
	} }, function(ns, UI)
		ns.OpenOptions("self")
		if not drawn(UI, "who.ownSpellAdd") then fail(scenario, "SKIPPED -- no box to add a spell") return end
		local box = UI.RowFor("who.ownSpellAdd").box
		-- Nobody is typing in it: the link is not its own.
		ChatFrameUtil.InsertLink(link)
		if box:GetText() ~= "" then fail(scenario, "a link went into a box nobody was typing in") end
		box:SetFocus()
		if box.scripts and box.scripts.OnEditFocusGained then box.scripts.OnEditFocusGained(box) end
		-- The bag goes on to split the stack, as nothing of its own took the link.
		ChatFrameUtil.InsertLink(link)
		split.shown = true
		Mock.runTimers(0)
		if box:GetText() ~= link then fail(scenario, "a shift-clicked item left the box at: " .. tostring(box:GetText())) end
		if split.shown then fail(scenario, "the split-stack box stayed open over it") end
		ChatFrameUtil.InsertLink(spell)
		if box:GetText() ~= spell then fail(scenario, "a shift-clicked spell left the box at: " .. tostring(box:GetText())) end
		-- Not a spell and not an item: a quest, a player's name.
		ChatFrameUtil.InsertLink("|Hquest:5:10|h[A quest]|h")
		if box:GetText() ~= spell then fail(scenario, "a quest went into the box") end
		-- The search box has the keyboard now.
		box:ClearFocus()
		box:SetText("")
		ChatFrameUtil.InsertLink(link)
		if box:GetText() ~= "" then fail(scenario, "a link went into the box after it was left") end
		if #took ~= 5 then fail(scenario, "the client's own function was called " .. #took .. " times, not 5") end
	end)
end

-- ------------------------------------------------------------------ nothing picked yet
do
	local scenario = "third-page-fight: with the reminders on and none picked, the line says to pick one, not that they are off"
	local L
	with(scenario, { class = "ROGUE", known = {}, held = { "poisonmain" } }, function(ns)
		L = ns.L
		local function state()
			local _, line, _, _, _, _, _, kind = ns.LauncherState()
			return line, kind, ns.OptionsPage.DiagState().head
		end
		local line, kind, head = state()
		if kind ~= "ownoff" then fail(scenario, "SKIPPED -- the launcher says " .. tostring(kind)) return end
		if ns.db.profile.sources.self ~= true then fail(scenario, "SKIPPED -- the reminders are off") return end
		if line ~= L["Nothing to remind you of: pick your reminders under %s."]:format(L["My own buffs"]) then
			fail(scenario, "with the switch on it says: " .. tostring(line))
		end
		if head ~= L["No reminder picked"] then fail(scenario, "with the switch on Diagnostics says: " .. tostring(head)) end
		ns.db.profile.sources.self = false
		line, kind, head = state()
		if kind ~= "ownoff" or line ~= L["Nothing to do: your own buffs are switched off under %s."]:format(L["My own buffs"]) then
			fail(scenario, "with the switch off it says: " .. tostring(line))
		end
		if head ~= L["Your own buffs are switched off"] then fail(scenario, "with the switch off Diagnostics says: " .. tostring(head)) end
	end)
end

do
	local scenario = "third-page-fight: Right now lists the reminders that are on, and goes with the last of them"
	with(scenario, { class = "MAGE" }, function(ns)
		local own = ns.db.profile.ownBuffs
		local box = findOption(ns.optionsTable, "ownDiag")
		own.pick.manashield, own.pick.armor = "off", "auto"
		local text = say(box, "name")
		if box.hidden() then fail(scenario, "nothing is said with Armor on") end
		if not has(text, ns.OwnFamilyLabel(ns.FindOwnFamily("armor"))) then fail(scenario, "Armor, on, is not in: " .. tostring(text)) end
		if has(text, "switched off") then fail(scenario, "it repeats what is switched off: " .. tostring(text)) end
		-- /manners debug and the bug report keep every line.
		if not has(table.concat(ns.MyselfLines(GetTime()), "\n"), "switched off") then
			fail(scenario, "/manners debug no longer says what is switched off")
		end
		for _, family in ipairs(ns.KnownOwnFamilies()) do own.pick[family.key] = "off" end
		own.scrolls = false
		ns.db.profile.sources.self = true
		for _, line in ipairs(ns.MyselfLines(GetTime(), true)) do
			if has(line, "switched off") then fail(scenario, "with every reminder off it says: " .. line) end
		end
	end)
end

-- ------------------------------------------------------------------ what the page shows
do
	local scenario = "third-page-fight: the simple view shows the reminders a character could have, a switch each"
	with(scenario, { class = "ROGUE", known = {}, held = { "poisonmain" }, view = "simple" }, function(ns, UI)
		ns.OpenOptions("self")
		for _, path in ipairs({ "who.self", "who.own_poisonmain" }) do
			if not drawn(UI, path) then fail(scenario, "a rogue with a poison in his bags is not shown " .. path) end
		end
	end)
	with(scenario, { class = "MAGE", view = "simple" }, function(ns, UI)
		ns.OpenOptions("self")
		if not drawn(UI, "who.own_armor") then fail(scenario, "a mage is not shown her armor's reminder") end
		-- The finer points of a reminder stay in the full view.
		if UI.Hidden(UI.Item("who.own_leave")) then fail(scenario, "SKIPPED -- a mage has nothing to leave out") end
		for _, path in ipairs({ "who.own_leave", "who.ownItemsLast" }) do
			if drawn(UI, path) then fail(scenario, path .. " is on the short list") end
		end
	end)
	with(scenario, { class = "WARRIOR", view = "simple" }, function(ns, UI)
		ns.OpenOptions("self")
		if not drawn(UI, "who.ownShout") then fail(scenario, "a warrior is not shown his shout's reminder") end
	end)
end

do
	local scenario = "third-page-fight: Firestone or Spellstone is there while making one is on, stone or none"
	with(scenario, { class = "WARLOCK" }, function(ns)
		local pick = ns.db.profile.ownBuffs.pick
		local make, stone = ns.FindOwnFamily("makestone"), ns.FindOwnFamily("warlockstone")
		if not (make and stone) then return end
		local control = findOption(ns.optionsTable, "own_warlockstone")
		pick.makestone = "off"
		if not control.hidden() then fail(scenario, "SKIPPED -- it is there with no stone held and none made") return end
		pick.makestone = "auto"
		if control.hidden() then fail(scenario, "told to make a stone, the warlock has no switch to be told to put it on") end
		if not has(say(findOption(ns.optionsTable, "own_makestone"), "desc"), ns.OwnFamilyLabel(stone)) then
			fail(scenario, "the tooltip does not name the switch that puts it on")
		end
	end)
end

do
	local scenario = "third-page-fight: Weapon imbues before the shield is a shaman's switch alone"
	with(scenario, { class = "MAGE", held = { "imbue" } }, function(ns)
		if findOption(ns.optionsTable, "own_imbue").hidden() then fail(scenario, "SKIPPED -- no imbue of a mage's own on the page") return end
		if not findOption(ns.optionsTable, "ownImbueFirst").hidden() then fail(scenario, "a mage with a scroll in her bags is shown it") end
	end)
	with(scenario, { class = "SHAMAN" }, function(ns)
		if findOption(ns.optionsTable, "ownImbueFirst").hidden() then fail(scenario, "a shaman who knows an imbue is not shown it") end
	end)
end

do
	local scenario = "third-page-fight: the reminders' words start at one place, behind an icon each, and what stands under one has none"
	-- Named as the switches under it name it, which is how a row finds a spell's icon.
	local spells, dampen = C_Spell, {}
	for _, id in ipairs({ 33944, 10174, 10173, 8451, 8450, 604 }) do dampen[id] = true end
	with(scenario, { class = "MAGE", held = { "imbue", "flask" }, globals = { C_Spell = setmetatable({
		GetSpellName = function(id) return dampen[id] and "Dampen Magic" or spells.GetSpellName(id) end,
	}, { __index = spells }) }, before = function(ns)
		ns.db.profile.ownBuffs.pick.magicmod = "auto"
		C_Item.GetItemIconByID = function(id) return 7000000 + id end
	end }, function(ns, UI)
		ns.OpenOptions("self")
		local seen = {}
		for _, path in ipairs({ "who.own_armor", "who.own_magicmod", "who.own_manashield", "who.own_makemanagem", "who.own_flask" }) do
			if UI.Item(path) and drawn(UI, path) then
				local row = UI.RowFor(path)
				seen[#seen + 1] = path
				if not row.icon:IsShown() then fail(scenario, path .. " has no icon") end
				if row.textX ~= UI.RowFor("who.own_armor").textX or row.textX == 0 then
					fail(scenario, path .. " starts its words at " .. tostring(row.textX))
				end
			end
		end
		if #seen < 4 then fail(scenario, "SKIPPED -- only " .. #seen .. " reminders drawn") end
		-- A spell kept to by name is the one its icon shows.
		local armor = ns.FindOwnFamily("armor")
		for _, spell in ipairs(armor.spells) do
			local info = ns.BuffInfo(spell)
			if info then info.icon = "icon of " .. spell.key end
		end
		for _, spell in ipairs(armor.spells) do
			ns.db.profile.ownBuffs.pick.armor = spell.key
			if ns.OwnPick(armor) == spell.key and findOption(ns.optionsTable, "own_armor").icon() ~= "icon of " .. spell.key then
				fail(scenario, "with " .. spell.key .. " picked, the row wears another icon")
			end
		end
		if not drawn(UI, "who.ownDampenAlone") then fail(scenario, "SKIPPED -- Dampen Magic's own switch is not drawn") return end
		local under = UI.RowFor("who.ownDampenAlone")
		if ns.WindowWidgets and not ns.WindowWidgets.SpellIcon(ns.L["Dampen Magic only when I'm alone"]) then
			fail(scenario, "SKIPPED -- the row's words name no spell of hers")
		end
		if under.icon:IsShown() or under.textX ~= 0 then fail(scenario, "Dampen Magic only when I'm alone wears the icon of the row over it") end
	end)
end

do
	local scenario = "third-page-fight: the switches under a reminder that is off are found by search, behind it"
	with(scenario, { class = "MAGE" }, function(ns, UI)
		ns.OpenOptions("self")
		local pick = ns.db.profile.ownBuffs.pick
		if not ns.FindOwnFamily("magicmod") then return end
		local function first(path, words)
			UI.search.box:SetText(words)
			UI.RunSearch()
			for _, hit in ipairs(UI.search.found) do
				if hit.ref and (hit.ref.via == path or hit.ref.path == path) then return hit.first or "itself" end
			end
			return nil
		end
		local words = ns.L["Dampen Magic only when I'm alone"]
		pick.magicmod = "off"
		if first("who.ownDampenAlone", words) ~= ns.L["Dampen or Amplify Magic"] then
			fail(scenario, "off, it is found behind " .. tostring(first("who.ownDampenAlone", words)))
		end
		pick.magicmod = "auto"
		if first("who.ownDampenAlone", words) ~= "itself" then fail(scenario, "on, it is not found by itself") end
		-- Kept to Amplify Magic by name, turning the reminder on would not show it.
		pick.magicmod = "amplifymagic"
		if first("who.ownDampenAlone", words) then fail(scenario, "with Amplify Magic kept to, Dampen Magic's switch is promised") end
	end)
end

do
	local scenario = "third-page-fight: the ends of a slider say whole numbers whole"
	with(scenario, { class = "MAGE" }, function(ns, UI)
		ns.OpenOptions("self")
		if not drawn(UI, "when.selfLead") then fail(scenario, "SKIPPED -- the slider is not drawn") return end
		local row, L = UI.RowFor("when.selfLead"), ns.L
		if row.high:GetText() ~= L["%s min"]:format("10") then fail(scenario, "its far end reads " .. tostring(row.high:GetText())) end
		ns.db.profile.filters.selfLead = 2
		ns.RefreshOptionsDisplay()
		if row.box:GetText() ~= L["%s min"]:format("2.0") then fail(scenario, "its box reads " .. tostring(row.box:GetText())) end
	end)
end

-- ------------------------------------------------------------------ In a fight
-- Every spell under a name of its own: the mock gives them all one.
local function named()
	local spells = C_Spell
	return { C_Spell = setmetatable({ GetSpellName = function(id) return "Spell " .. tostring(id) end }, { __index = spells }) }
end

do
	local scenario = "third-page-fight: the simple view of In a fight has a switch for each action, and the health it waits for once one is on"
	with(scenario, { class = "PALADIN", view = "simple", globals = named() }, function(ns, UI)
		ns.OpenOptions("combat")
		local shield = "appearance.momentCombat_self_defense_divine_shield"
		if not UI.Item(shield) or UI.Hidden(UI.Item(shield)) then fail(scenario, "SKIPPED -- Divine Shield has no switch") return end
		if not drawn(UI, shield) then fail(scenario, "a paladin can turn on every action or none, and not Divine Shield") end
		if drawn(UI, "appearance.combatActionHealth") then fail(scenario, "the health line is there with nothing on to read it") end
		UI.Item(shield).def.set(nil, true)
		ns.RefreshOptionsDisplay()
		if not drawn(UI, "appearance.combatActionHealth") then fail(scenario, "Divine Shield on, its health line is not there") end
	end)
end

-- Life Tap is paid for in health: under the shared line its card stays dark, so with
-- it alone on, the line is there and its tooltip says so.
do
	local scenario = "third-page-fight: Life Tap alone on shows the health line it waits on, and says it"
	with(scenario, { class = "WARLOCK", flavour = "mists", globals = named() }, function(ns, UI)
		ns.OpenOptions("combat")
		local tap = "appearance.momentCombat_self_resource_life_tap"
		if not UI.Item(tap) or UI.Hidden(UI.Item(tap)) then fail(scenario, "SKIPPED -- Life Tap has no switch") return end
		UI.Item(tap).def.set(nil, true)
		ns.db.profile.moments.health = 90
		ns.RefreshOptionsDisplay()
		if not drawn(UI, "appearance.combatActionHealth") then fail(scenario, "the health line that keeps its card dark is not on the page") end
		local text = say(UI.Item(tap).def, "desc")
		if not has(text, "90%") or not has(text, ns.L["When an action is needed"]) then
			fail(scenario, "its tooltip does not say which health it waits on: " .. tostring(text))
		end
	end)
end

do
	local scenario = "third-page-fight: search finds the actions by their old boxes, and the shared lines with nothing on"
	local shield = "appearance.momentCombat_self_defense_divine_shield"
	local function finder(ns, UI)
		return function(words, path)
			UI.search.box:SetText(words)
			UI.RunSearch()
			for _, hit in ipairs(UI.search.found) do
				if hit.ref and hit.ref.path == path then return true end
			end
			return false
		end
	end
	with(scenario, { class = "PALADIN", globals = named() }, function(ns, UI)
		ns.OpenOptions("combat")
		if not UI.Item(shield) or UI.Hidden(UI.Item(shield)) then fail(scenario, "SKIPPED -- Divine Shield has no switch") return end
		local finds, L = finder(ns, UI), ns.L
		if not finds(L["Defensive actions"], shield) then fail(scenario, "Defensive actions does not find Divine Shield") end
		local racial
		for _, row in ipairs(ns.MOMENTS.PALADIN) do
			if row.race and ns.Moments.Has(row.key) then racial = racial or "appearance.moment" .. row.key:sub(1, 1):upper() .. row.key:sub(2) end
		end
		if not racial then fail(scenario, "SKIPPED -- no racial learned") return end
		if not finds(L["Racial abilities"], racial) then fail(scenario, "Racial abilities does not find " .. racial) end
		-- Nothing on: the line is hidden, and found through an action that brings it up.
		local health = "appearance.combatActionHealth"
		if not finds(L["Health below"], shield) then fail(scenario, "with nothing on, Health below leads nowhere") end
		UI.Item(shield).def.set(nil, true)
		ns.RefreshOptionsDisplay()
		if not finds(L["Health below"], health) then fail(scenario, "Health below does not find the line, on the page") end
		if finds(L["Health below"], shield) then fail(scenario, "with the line on the page, Health below lists the actions too") end
	end)
	with(scenario, { class = "WARLOCK", flavour = "mists", globals = named() }, function(ns, UI)
		ns.OpenOptions("combat")
		local finds, tap = finder(ns, UI), "appearance.momentCombat_self_resource_life_tap"
		if not finds(ns.L["Resource below"], tap) then fail(scenario, "with nothing on, Resource below leads nowhere") end
		UI.Item(tap).def.set(nil, true)
		ns.RefreshOptionsDisplay()
		if not finds(ns.L["Resource below"], "appearance.combatActionResource") then fail(scenario, "Resource below does not find the line, on the page") end
	end)
end

do
	local scenario = "third-page-fight: In a fight says where its key is set, and goes there"
	with(scenario, { class = "PRIEST", globals = named() }, function(ns, UI)
		ns.OpenOptions("combat")
		local key = "appearance.combatActionKeyOpen"
		if not (drawn(UI, "appearance.combatActionKeyNote") and drawn(UI, key)) then fail(scenario, "nothing about a key beside the actions") return end
		local control, choice = UI.Item(key).def, UI.Item("appearance.fightKeySpell").def
		if control.name() ~= ns.L["Choose a spell for my key"] then fail(scenario, "with none picked the button reads " .. tostring(control.name())) end
		control.func()
		if not UI.RowShown("appearance.fightKeySpell") then fail(scenario, "the button does not lead to the key's spell") end
		local pick
		for _, value in ipairs(choice.sorting()) do if value ~= "none" and not pick then pick = value end end
		choice.set(nil, pick)
		if control.name() ~= ns.L["My key casts %s"]:format(choice.values()[pick]) then
			fail(scenario, "with a spell picked the button reads " .. tostring(control.name()))
		end
	end)
	-- A rogue has no prompt, so no key of its own to point at.
	with(scenario, { class = "ROGUE", known = { 1766 } }, function(ns)
		if not findOption(ns.optionsTable, "combatActionKeyOpen").hidden() then fail(scenario, "a rogue with no prompt is sent to a key he has not") end
	end)
end

do
	local scenario = "third-page-fight: an action's tooltip is written for a player, and warns only where the game hides the need"
	local HIDES = "Where the game hides this from addons in a fight"
	local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
	for _, flavour in ipairs({ "camelot", "vanilla", "mists" }) do
		for _, class in ipairs(CLASSES) do
			with(scenario, { class = class, flavour = flavour }, function(ns)
				for _, row in ipairs(ns.MOMENTS and ns.MOMENTS[class] or {}) do
					local toggle = "moment" .. (row.key:sub(1, 1):upper() .. row.key:sub(2)):gsub("[^%w_]", "_")
					local control = not row.calm and findOption(ns.optionsTable, toggle)
					local text = control and say(control, "desc") or nil
					if text then
						for _, word in ipairs({ "client", "Detected", "Secret", "threshold", "report" }) do
							if has(text, word) then fail(scenario, row.key .. ": " .. text) break end
						end
						local read = {}
						for _, need in ipairs(row.needs or {}) do read[need] = true end
						local hidden = read.removable or read.stealable or read.impaired or read.selfcleanse or read.selfimpaired
							or read.partylowhealth
						local warns = flavour == "camelot" and hidden and true or false
						if has(text, HIDES) ~= warns then
							fail(scenario, ("%s (%s) %s: %s"):format(row.key, flavour, warns and "never says it stays dark" or "says it stays dark", text))
						end
						if read.lowmana and has(text, "rage") then fail(scenario, row.key .. " reads mana alone and says: " .. text) end
						if row.key == "slowfall" and not has(text, "falling") then fail(scenario, "Slow Fall says: " .. text) end
					end
				end
			end)
		end
	end
end

do
	local scenario = "third-page-fight: Cards per line at 0 says what 0 is"
	with(scenario, { class = "MAGE" }, function(ns, UI)
		ns.OpenOptions("combat")
		if not drawn(UI, "appearance.combatActionPerLine") then fail(scenario, "SKIPPED -- Cards per line is not drawn") return end
		local row = UI.RowFor("appearance.combatActionPerLine")
		if row.box:GetText() ~= ns.L["As many as fit"] then fail(scenario, "its box reads " .. tostring(row.box:GetText())) end
		ns.db.profile.moments.perLine = 4
		ns.RefreshOptionsDisplay()
		if row.box:GetText() ~= "4" then fail(scenario, "at 4 its box reads " .. tostring(row.box:GetText())) end
	end)
end

do
	-- A priest had the Dispel Magic card on and waited for it to light for the group.
	local scenario = "third-page-fight: a card that strips an enemy's buff says so, with the way to the cure for friends"
	local note, open = "appearance.combatActionCureNote", "appearance.combatActionCureOpen"
	for _, view in ipairs({ "full", "simple" }) do
		with(scenario, { class = "PRIEST", globals = named(), view = view }, function(ns, UI)
			ns.OpenOptions("combat")
			if not (drawn(UI, note) and drawn(UI, open)) then fail(scenario, view .. ": nothing beside the card") return end
			local tip = say(UI.Item("appearance.momentDispel").def, "desc")
			if not has(tip, "For enemies") then fail(scenario, "the card's tooltip reads " .. tostring(tip)) end
			local control = UI.Item(open).def
			ns.db.profile.prompt.cureFight = false
			if not has(control.name(), ns.L["Off"]) then fail(scenario, "off, the button reads " .. control.name()) end
			ns.db.profile.prompt.cureFight = true
			if not has(control.name(), ns.L["On"]) then fail(scenario, "on, the button reads " .. control.name()) end
			if not has(say(control, "desc"), ns.L["Show my cure on a button in a fight, only while somebody needs it"]) then
				fail(scenario, "its tooltip does not name the switch")
			end
			control.func()
			if not UI.RowShown("appearance.cureFight") then fail(scenario, view .. ": the button does not lead to the cure's switch") end
		end)
	end
	-- A hunter strips an enemy's buff and cures nobody; a druid cures and strips nothing.
	for _, class in ipairs({ "HUNTER", "DRUID" }) do
		with(scenario, { class = class, globals = named() }, function(ns)
			if not findOption(ns.optionsTable, "combatActionCureOpen").hidden() then fail(scenario, class .. " is shown it") end
		end)
	end
end
