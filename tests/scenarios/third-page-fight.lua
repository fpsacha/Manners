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
	if opts.flavour then Mock.setFlavour(opts.flavour) end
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
