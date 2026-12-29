-- Sweep 42, the options window's words and questions: a button that replaced
-- hand-written lines with no question, Home's Report a bug that opened a page
-- where every other one opens the window, chat-line settings left live while
-- every Manners line is hidden, a Clear that wiped every class's blessing
-- unasked, the chat lines drawn as parts of the switch that hides them, a
-- module's switch no everyday word found, and the cards' gallery speaking of
-- the prompt.
--
-- Every scenario name starts with "sweep42-ux:" so the mutations in
-- tests/mutations/sweep42-ux.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local function with(scenario, class, page, body)
	Mock.reset()
	Mock.class = class
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.SetMenuView("full")
		ns.OpenOptions(page, true)
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI, ns.WindowWidgets)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function rowOf(scenario, UI, path)
	UI.Reveal(path)
	local row = UI.RowFor(path)
	if not (row and UI.RowShown(path)) then
		fail(scenario, "SKIPPED -- " .. path .. " is not on its page")
		return nil
	end
	return row
end

-- The reason drawn under a greyed row, or "".
local function noteOf(row)
	return row and row.offNote and row.offNote:IsShown() and row.offNote:GetText() or ""
end

-- ------------------------------------------------------------------ 1
do
	local scenario = "sweep42-ux: Go back to In character asks before it replaces the lines"
	with(scenario, "MAGE", "click", function(ns, UI, W)
		local L, SP = ns.L, ns.db.profile.speech
		local mine = "My own, {name}."
		SP.enabled, SP.presetChoice, SP.phrases = true, "incharacter", mine
		ns.RefreshOptionsDisplay()
		local row = rowOf(scenario, UI, "click.backToInCharacter")
		if not row then return end
		W.Run(row)
		local m = W.Asking()
		if not m then
			fail(scenario, "the button replaced the lines with no question: " .. tostring(SP.phrases))
			return
		end
		local want = L["Replace everything in the box below with this line set: %s?"]:format(ns.PHRASE_SETS.incharacter.label)
		if m.text:GetText() ~= want then fail(scenario, "the question reads " .. tostring(m.text:GetText())) end
		if m.yes.label:GetText() ~= L["Replace"] then fail(scenario, "the answer reads " .. tostring(m.yes.label:GetText())) end
		m.no:Click()
		if SP.phrases ~= mine then fail(scenario, "Cancel still replaced the lines") end
		W.Run(row)
		m = W.Asking()
		if m then m.yes:Click() end
		if SP.phrases == mine then fail(scenario, "Replace left the hand-written lines") end
	end)
end

-- ------------------------------------------------------------------ 3
do
	local scenario = "sweep42-ux: Home's Report a bug opens the window, as the label does everywhere"
	with(scenario, "MAGE", "general", function(ns, UI, W)
		local row = rowOf(scenario, UI, "general.reportJump")
		if not row then return end
		W.Run(row)
		local window = ns.BugReport.Window()
		if not (window and window:IsShown()) then fail(scenario, "the Report a bug window did not open") end
		if UI.page ~= "general" then fail(scenario, "the button went to the page " .. tostring(UI.page)) end
		local B = ns.WindowBind
		local there = B.Item("diagnostics.reportBug", {})
		if not there then
			fail(scenario, "SKIPPED -- Diagnostics has no Report a bug")
		elseif B.Text(row.item, "desc") ~= B.Text(there, "desc") then
			fail(scenario, "Home's button and Diagnostics' say two things: " .. tostring(B.Text(row.item, "desc")))
		end
		if window then window:Hide() end
	end)
end

-- ------------------------------------------------------------------ 4
do
	local scenario = "sweep42-ux: the reagent lines grey while every Manners message is hidden, and say why"
	with(scenario, "MAGE", "who", function(ns, UI)
		local p = ns.db.profile
		p.sources.group, p.groupBuffs.use = true, true
		-- A client whose mage has no group buff to spend a reagent on has no such lines.
		if not ns.ClassHasGroupBuffs() then
			if Mock.flavour ~= "mainline" and Mock.flavour ~= "mists" then fail(scenario, "SKIPPED -- no group buffs") end
			return
		end
		local name = ns.L["Hide all Manners messages in my chat window"]
		for _, path in ipairs({ "who.groupBuffsLowStock", "who.groupBuffsRestNote" }) do
			p.silentChat = false
			ns.RefreshOptionsDisplay()
			local row = rowOf(scenario, UI, path)
			if not row then return end
			if row.off then fail(scenario, "SKIPPED -- " .. path .. " is greyed with the chat lines shown") end
			p.silentChat = true
			ns.RefreshOptionsDisplay()
			row = UI.RowFor(path)
			if not (row.off and noteOf(row):find(name, 1, true)) then
				fail(scenario, path .. " prints nothing now and is not greyed with the reason under it: " .. noteOf(row))
			end
			-- Greyed by the group's buffs being off as well: the hidden chat is not what to undo.
			p.groupBuffs.use = false
			ns.RefreshOptionsDisplay()
			row = UI.RowFor(path)
			row:Layout(row.width)
			if row and row.off and noteOf(row):find(name, 1, true) then
				fail(scenario, path .. " blames the hidden chat while the group's buffs are off: " .. noteOf(row))
			end
			p.groupBuffs.use = true
		end
	end)
end

do
	local scenario = "sweep42-ux: a hunter's chat hints grey while every Manners message is hidden, and say why"
	with(scenario, "HUNTER", "pet", function(ns, UI)
		local p = ns.db.profile
		local name = ns.L["Hide all Manners messages in my chat window"]
		local seen = 0
		for _, path in ipairs({ "who.beastLeaveFood", "who.beastGrowl", "who.beastTraining" }) do
			p.silentChat = false
			ns.RefreshOptionsDisplay()
			UI.Reveal(path)
			local row = UI.RowFor(path)
			if row and UI.RowShown(path) then
				seen = seen + 1
				if row.off then fail(scenario, "SKIPPED -- " .. path .. " is greyed with the chat lines shown") end
				p.silentChat = true
				ns.RefreshOptionsDisplay()
				row = UI.RowFor(path)
				if not (row.off and noteOf(row):find(name, 1, true)) then
					fail(scenario, path .. " prints nothing now and is not greyed with the reason under it: " .. noteOf(row))
				end
			end
		end
		if seen == 0 then fail(scenario, "SKIPPED -- no hint is on the page") end
	end)
end

-- ------------------------------------------------------------------ 9
do
	local scenario = "sweep42-ux: Clear every class's blessing asks first"
	with(scenario, "PALADIN", "who", function(ns, UI, W)
		local L, B = ns.L, ns.db.profile.buff
		-- A client whose paladin has no two blessings to choose from has no such list.
		if #ns.ClassBlessings() < 2 then
			if Mock.flavour ~= "mainline" then fail(scenario, "SKIPPED -- no blessings to choose from") end
			return
		end
		B.forClass = { MAGE = "wisdom", ROGUE = "might" }
		ns.RefreshOptionsDisplay()
		local row = rowOf(scenario, UI, "who.classReset")
		if not row then return end
		W.Run(row)
		local m = W.Asking()
		if not m then
			fail(scenario, "every class's blessing was cleared with no question")
			return
		end
		if m.text:GetText() ~= L["Clear the blessing picked for every class?"] then
			fail(scenario, "the question reads " .. tostring(m.text:GetText()))
		end
		if m.yes.label:GetText() ~= L["Clear"] then fail(scenario, "the answer reads " .. tostring(m.yes.label:GetText())) end
		m.no:Click()
		if B.forClass.MAGE ~= "wisdom" then fail(scenario, "Cancel still cleared the blessings") end
		W.Run(row)
		m = W.Asking()
		if m then m.yes:Click() end
		if next(B.forClass) ~= nil then fail(scenario, "Clear left a class's blessing") end
	end)
end

-- ------------------------------------------------------------------ 12
do
	local scenario = "sweep42-ux: the chat lines stand on their own, under the switch that hides them all"
	with(scenario, "MAGE", "general", function(ns, UI)
		UI.State().open["general.minimap"] = true
		ns.RefreshOptionsDisplay()
		local silent = UI.Where("general.silentChat")
		if not silent then fail(scenario, "SKIPPED -- the switch is not placed") return end
		local at = {}
		for i, e in ipairs(silent.sec.entries) do at[e] = i end
		for _, path in ipairs({ "general.verbose", "general.loginLine", "general.keyReminder", "general.chatFrame" }) do
			local w = UI.Where(path)
			if not w or w.sec ~= silent.sec then
				fail(scenario, path .. " is not in the fold")
			else
				if w.e.parent ~= nil then fail(scenario, path .. " is drawn as a part of another switch") end
				if (w.e.layout.indent or false) ~= false then fail(scenario, path .. " is indented") end
				if at[w.e] < at[silent.e] then fail(scenario, path .. " comes before the switch that hides it") end
			end
		end
	end)
end

-- ------------------------------------------------------------------ 13
do
	local scenario = "sweep42-ux: what a module does finds its switch"
	with(scenario, "MAGE", "general", function(ns, UI)
		for words, want in pairs({ dispel = "general.modulesCombat", flask = "general.modulesMyBuffs",
			healthstone = "general.modulesServices", growl = "general.modulesPets" }) do
			local found, seen = false, {}
			for i, hit in ipairs(ns.WindowSearch.Find(words, UI.SearchEntries(), 50)) do
				local got = hit.ref.header or hit.ref.via or hit.ref.path
				if got == want or hit.ref.path == want then found = true end
				seen[i] = tostring(got)
			end
			if not found then
				fail(scenario, ("%q does not find %s (found %s)"):format(words, want, table.concat(seen, ", ")))
			end
		end
	end)
end

-- ------------------------------------------------------------------ 21
do
	local scenario = "sweep42-ux: the cards' gallery says its looks go on the cards"
	with(scenario, "WARRIOR", "combat", function(ns, UI)
		local L = ns.L
		if not (ns.Moments and ns.WindowLayout.trials and ns.WindowLayout.trials["appearance.combatActionLook"]) then
			fail(scenario, "SKIPPED -- the cards have no gallery of their own")
			return
		end
		ns.db.profile.moments.look = "frost"
		ns.RefreshOptionsDisplay()
		local row = rowOf(scenario, UI, "appearance.combatActionLook")
		if not row then return end
		local hint = row.hint and row.hint:GetText() or ""
		if hint ~= L["Point at a look to try it on the cards; click to keep it."] then
			fail(scenario, "the line under the cards' gallery reads: " .. hint)
		end
		-- With one look a class, the prompt's own gallery says so; the cards' does not.
		ns.db.profile.prompt.classLook = true
		ns.RefreshOptionsDisplay()
		row = UI.RowFor("appearance.combatActionLook")
		hint = row.hint and row.hint:GetText() or ""
		if hint:find("prompt", 1, true) then fail(scenario, "with a look a class on, the cards' gallery speaks of the prompt: " .. hint) end
		ns.db.profile.prompt.classLook = false
		-- The prompt's own gallery keeps its words.
		ns.OpenOptions("appearance", true)
		local own = rowOf(scenario, UI, "appearance.style")
		if own and not (own.hint and own.hint:GetText() or ""):find(L["Point at a look to try it on the prompt; click to keep it."], 1, true) then
			fail(scenario, "the prompt's gallery no longer speaks of the prompt: " .. tostring(own.hint and own.hint:GetText()))
		end
	end)
end
