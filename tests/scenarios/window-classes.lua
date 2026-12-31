-- The options window class by class: the class table as checks (which pages
-- each class has, and what changes on them), the note rule that keeps a
-- section on screen, the sidebar's red dots, and every page built in English
-- and German for six classes without an error.
--
-- None of it is special-cased in the window: every line follows from the
-- visibility rules (Options/Window/WindowPage.lua), which is what these hold
-- it to.
--
-- Every scenario name starts with "window:".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local TOUCHED = { "IsSpellKnown", "IsPlayerSpell" }

local HAWK, MONKEY = 13165, 13163
local CALL_PET, REVIVE_PET = 883, 982

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- What each class knows: its buffs by key (every rank), or spell ids.
local CLASSES = {
	MAGE = {},
	PRIEST = { buffs = { "fortitude", "spirit", "shadow" } },
	PALADIN = { buffs = { "wisdom", "might", "kings", "salvation", "light" } },
	WARRIOR = { buffs = { "battleshout" } },
	HUNTER = { known = { HAWK, MONKEY, CALL_PET, REVIVE_PET } },
	ROGUE = {},
}

-- `coreOnly`: without the optional modules, My Buffs among them.
local function with(scenario, class, locale, body, coreOnly)
	Mock.reset()
	Mock.class, Mock.locale = class, locale
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local ok, err = pcall(function()
		local ns = load(scenario, coreOnly)
		if not ns then return end
		local spec = CLASSES[class] or {}
		if spec.buffs or spec.known then
			local set = {}
			for _, id in ipairs(spec.known or {}) do set[id] = true end
			for _, key in ipairs(spec.buffs or {}) do
				local buff = ns.FindBuff(class, key)
				for _, id in ipairs(buff and buff.ranks or {}) do set[id] = true end
			end
			IsSpellKnown = function(id) return set[id] == true end
			IsPlayerSpell = IsSpellKnown
		end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI)
		ns.Prompt:ExitTest()
		noErrors(scenario, ns)
	end)
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function shown(frame) return frame ~= nil and frame:IsShown() == true end

local function sidebar(ns)
	local UI, out = ns.WindowUI, {}
	for _, group in ipairs(ns.WindowLayout.groups) do
		for _, id in ipairs(group) do
			if (UI.visiblePages or {})[id] then out[#out + 1] = id end
		end
	end
	return table.concat(out, " ")
end

-- Opens the fold a path is in, so its rows are drawn.
local function unfold(ns, path)
	local UI = ns.WindowUI
	local w = UI.Where(path)
	if w and w.sec.fold then UI.State().open[w.sec.key] = true end
	-- Look and Combat are tabs: the one holding the path comes up.
	UI.Reveal(path)
	ns.RefreshOptionsDisplay()
end

local ALL = "general who people quiet click appearance extras self combat services pet achievements profiles diagnostics"

-- ------------------------------------------------------------ class table
local TABLE = {
	{ "MAGE", ALL, function(scenario, ns, UI)
		ns.OpenOptions("who")
		if UI.Where("who.offer_fortitude") then fail(scenario, "a mage has per-spell switches") end
		if not UI.RowShown("who.relevantOnly") then fail(scenario, "a mage has no Skip players it does nothing for") end
		if not UI.RowShown("who.autoNote") then fail(scenario, "a mage is not told what she offers") end
		for page, path in pairs({ who = "advanced.retryCooldown", general = "advanced.restoreTarget" }) do
			ns.OpenOptions(page)
			unfold(ns, path)
			if not UI.RowShown(path) then fail(scenario, path .. " is not on " .. page .. " for a mage") end
		end
	end },
	{ "PRIEST", ALL, function(scenario, ns, UI)
		ns.OpenOptions("who")
		for _, key in ipairs({ "fortitude", "spirit", "shadow" }) do
			if not UI.RowShown("who.offer_" .. key) then fail(scenario, "a priest has no switch for " .. key) end
		end
	end },
	{ "PALADIN", ALL, function(scenario, ns, UI)
		ns.OpenOptions("who")
		for _, key in ipairs({ "wisdom", "might", "kings", "salvation", "light" }) do
			-- Forever deleted Salvation and Light in build 1.60.1.70790: no switch
			-- for a spell the game does not have.
			local gone = ns.Flavour.flavour == "camelot" and (key == "salvation" or key == "light")
			if gone then
				if UI.Where("who.offer_" .. key) then fail(scenario, "a Forever paladin has a switch for " .. key) end
			elseif not UI.RowShown("who.offer_" .. key) then
				fail(scenario, "a paladin has no switch for " .. key)
			end
		end
	end },
	{ "WARRIOR", ALL, function(scenario, ns, UI)
		ns.OpenOptions("who")
		-- The note stands in: What to cast is the sentence alone.
		if not UI.RowShown("who.autoNote") then fail(scenario, "a warrior's What to cast is gone") end
		if UI.RowShown("who.choice") then fail(scenario, "a warrior with one buff is offered a choice") end
		ns.OpenOptions("people")
		if UI.RowShown("who.strangers") or not UI.RowShown("who.strangersNote") then
			fail(scenario, "a warrior has the passer-by rows instead of the note")
		end
		-- The switch xor the note, in Home's Key fold.
		ns.OpenOptions("general")
		unfold(ns, "advanced.noTargetNote")
		if UI.RowShown("advanced.restoreTarget") or not UI.RowShown("advanced.noTargetNote") then
			fail(scenario, "a warrior's Key fold does not hold the note in place of the switch")
		end
	end },
	-- A hunter and a rogue have What I say for the /thank alone (Options/Say.lua,
	-- THANKS_ONLY): somebody buffing them is thanked like anybody.
	{ "HUNTER", "general quiet click appearance extras self combat services pet achievements profiles diagnostics", function(scenario, ns, UI)
		-- Nothing for others: his own switch is asked on My own buffs, never who to buff,
		-- and what he has of People and Buffs I give is there with it.
		ns.OpenOptions("self")
		if UI.RowShown("general.quickWho") or not UI.RowShown("who.self") then
			fail(scenario, "a hunter's My own buffs does not lead with his own switch")
		end
		local favours = UI.Where("advanced.reciprocateWindow")
		if favours and UI.EntryShown(favours.e) then fail(scenario, "a hunter has Favours") end
		for _, path in ipairs({ "when.refreshUnder", "advanced.skipSeconds" }) do
			if not UI.RowShown(path) then fail(scenario, "a hunter's My own buffs lacks " .. path) end
		end
		local targeting = UI.Where("advanced.restoreTarget")
		if targeting and UI.EntryShown(targeting.e) then fail(scenario, "a hunter has Hand my target back") end
		unfold(ns, "advanced.retryCooldown")
		if not UI.RowShown("advanced.retryCooldown") then fail(scenario, "a hunter has no Timing") end
		ns.OpenOptions("general")
		if not (UI.RowShown("general.previewStart") and shown(UI.header.snooze)) then
			fail(scenario, "a hunter lacks Home's preview or the header's Snooze")
		end
	end },
	{ "ROGUE", "general quiet click appearance extras self combat services pet achievements profiles diagnostics", function(scenario, ns, UI)
		ns.OpenOptions("general")
		if not UI.RowShown("general.noBuffs") then fail(scenario, "a rogue's Start here does not lead with noBuffs") end
		if not (UI.RowShown("general.previewStart") and shown(UI.header.snooze)) then fail(scenario, "a rogue lacks the sample or Snooze") end
		if not shown(UI.header.enabled and UI.header.enabled.frame) then fail(scenario, "a rogue has no master switch") end
		if (UI.strip.height or 0) > 0 then fail(scenario, "a rogue carries a strip: " .. tostring(UI.strip.line)) end
		-- (Home's chat lines and minimap button are hers to put back too.)
		for _, id in ipairs({ "profiles", "diagnostics" }) do
			ns.OpenOptions(id)
			if shown(UI.footer.reset) then fail(scenario, "a rogue has a reset button on " .. id) end
		end
		UI.ShowPart("diagnostics", "diagnostics.see")
		if not UI.RowShown("diagnostics.noDiag") then fail(scenario, "a rogue's Diagnostics does not show noDiag") end
		-- The thanks while grouped and in a battleground are the /thank's, so a
		-- rogue has them with it, and asking, which every class can do.
		ns.db.profile.prompt.thankEmote = true
		ns.OpenOptions("click")
		for _, path in ipairs({ "click.thankGrouped", "click.battleThank", "who.ask", "who.askNow" }) do
			if not UI.RowShown(path) then fail(scenario, "a rogue's Words and emotes lacks " .. path) end
		end
		for _, path in ipairs({ "click.lineGrouped", "when.battleSpeak", "who.askChannel" }) do
			if UI.RowShown(path) then fail(scenario, "a rogue is shown " .. path) end
		end
	end },
}

for _, case in ipairs(TABLE) do
	local class, want, more = case[1], case[2], case[3]
	local scenario = "window: the class table (" .. class .. ")"
	with(scenario, class, nil, function(ns, UI)
		ns.OpenOptions()
		local has = sidebar(ns)
		if has ~= want then fail(scenario, "the sidebar is " .. has .. ", not " .. want) end
		more(scenario, ns, UI)
	end)
end

-- ------------------------------------------------------------------ note rule
-- Attached notes never keep a section, or a page, by themselves.
do
	local scenario = "window: a note keeps its section only when it stands in or the section has no controls"
	with(scenario, "HUNTER", nil, function(ns, UI)
		ns.OpenOptions("general")
		-- Start here's lead holds no controls, so its notes keep it. How long a
		-- right-click skips is on My own buffs for a hunter, and People, whose PvP
		-- lines and own-buff sentence are notes, is kept by none of them.
		if (UI.visiblePages or {}).people ~= nil then fail(scenario, "a hunter's sidebar has People") end
		ns.OpenOptions("self")
		local lengths = UI.Where("advanced.skipSeconds")
		if not (lengths and lengths.sec.visible and lengths.sec.key == "self.when") then
			fail(scenario, "a hunter's My own buffs does not show how long a right-click skips")
		end
		ns.OpenOptions("general")
		local w = UI.Where("general.howItWorks")
		if w and UI.EntryShown(w.e) and not w.sec.visible then
			fail(scenario, "Start here's lead, which holds no controls, is gone with its sentence shown")
		end
		ns.OpenOptions("diagnostics")
		local see = UI.Where("diagnostics.diag")
		if see and not see.sec.visible then fail(scenario, "What Manners can see is gone though it holds only notes") end
		-- Myself is on My own buffs, and no other section there is kept on
		-- screen by a note attached to controls the hunter does not have.
		ns.OpenOptions("self")
		local mine = UI.Where("who.self")
		if not (mine and mine.sec.visible) then fail(scenario, "a hunter's Myself is gone") end
		for _, sec in ipairs(UI.Model("self").sections) do
			-- Myself's own groups (food, weapons, when they come up, topping up).
			if sec.visible and not tostring(sec.key):find("^self%.") then
				fail(scenario, "a hunter's My own buffs shows " .. sec.key)
			end
		end
		-- Who to buff has nothing a hunter can use: no page in the sidebar, and
		-- Asking for a buff, which every class has, is on What I say.
		ns.OpenOptions("click")
		if (UI.visiblePages or {}).who ~= nil then fail(scenario, "a hunter's sidebar has Who to buff") end
		local asking = UI.Where("who.ask")
		if not (asking and asking.sec.visible and asking.sec.key == "click.asking") then
			fail(scenario, "a hunter's What I say does not show Asking for a buff")
		end
	end)
	-- Without My Buffs that slider stays on People, whose PvP lines are attached: the
	-- page is After a right-click alone, and no section of it is kept by a note.
	with(scenario, "HUNTER", nil, function(ns, UI)
		ns.OpenOptions("people")
		if UI.page ~= "people" then fail(scenario, "without My Buffs a hunter has no People") return end
		for _, sec in ipairs(UI.Model("people").sections) do
			if sec.visible and sec.key ~= "people.sources" then
				fail(scenario, "a hunter's People is kept by " .. tostring(sec.key))
			end
		end
		local lengths = UI.Where("advanced.skipSeconds")
		if not (lengths and lengths.sec.visible and lengths.sec.key == "people.sources" and UI.SectionText(lengths.sec) == ns.L["After a right-click"]) then
			fail(scenario, "a hunter's People does not show After a right-click")
		end
	end, true)
end

-- A page made up for the purpose, so each rule is met head on: an attached
-- note beside a hidden control, a note standing in for one, a section of
-- notes alone, two short switches, and an indented row.
do
	local scenario = "window: sections follow the note rule, every setting has a row of its own, indents step in"
	with(scenario, "MAGE", nil, function(ns, UI)
		local function toggle(name, hidden)
			return { type = "toggle", name = name, hidden = hidden and function() return true end or nil,
				get = function() return true end, set = function() end }
		end
		ns.optionsTable.args.zz = { type = "group", name = "zz", args = {
			ctl = toggle("Gone", true), note = { type = "description", name = "Attached to Gone." },
			ctl2 = toggle("Also gone", true), stand = { type = "description", name = "Standing in." },
			alone = { type = "description", name = "A note in a section of notes." },
			live = toggle("Live"), live2 = toggle("Live too"), deep = toggle("Deep"), deeper = toggle("Deeper"),
		} }
		ns.WindowLayout.pages.zz = { title = "Zz", sections = {
			{ key = "zz.one", title = "One", items = { "zz.ctl", "zz.note" } },
			{ key = "zz.two", title = "Two", items = { "zz.ctl2", { "zz.stand", standIn = true } } },
			{ key = "zz.three", title = "Three", items = { "zz.alone" } },
			{ key = "zz.four", title = "Four", items = { "zz.live", "zz.live2", { "zz.deep", indent = true }, { "zz.deeper", indent = 2 } } },
		} }
		local groups = ns.WindowLayout.groups
		groups[#groups][#groups[#groups] + 1] = "zz"
		ns.OpenOptions("zz")
		if ns.OptionsTab() ~= "zz" then
			fail(scenario, "SKIPPED -- the made-up page did not open")
			return
		end
		if UI.RowShown("zz.note") then fail(scenario, "an attached note kept a section whose control is hidden") end
		if not UI.RowShown("zz.stand") then fail(scenario, "a note standing in for a hidden control lost its section") end
		if not UI.RowShown("zz.alone") then fail(scenario, "a section of notes alone is gone") end
		local live, live2, deep = UI.Where("zz.live").e, UI.Where("zz.live2").e, UI.Where("zz.deep").e
		if live.x ~= live2.x or live2.y < live.y + live.h then fail(scenario, "two short switches share a row") end
		if deep.x ~= live.x + 16 then fail(scenario, ("an indented row starts at %s, not %s"):format(tostring(deep.x), tostring(live.x + 16))) end
		-- Two steps in: a choice under a switch that is itself in.
		local deeper = UI.Where("zz.deeper").e
		if deeper.x ~= live.x + 32 then fail(scenario, ("a row two steps in starts at %s, not %s"):format(tostring(deeper.x), tostring(live.x + 32))) end
		ns.CloseOptions()
		table.remove(groups[#groups])
		ns.WindowLayout.pages.zz, ns.optionsTable.args.zz = nil, nil
	end)
end

-- ------------------------------------------------------------------ notes
-- The layout's grey notes are grey (a colour code in the text still wins),
-- and a plain note is in the secondary ink; none has a box round it.
do
	local scenario = "window: grey notes are grey, and no note has a box round it"
	with(scenario, "MAGE", nil, function(ns, UI)
		local T = ns.WindowWidgets.Theme
		UI.State().open["appearance.key"] = true
		ns.OpenOptions("appearance")
		ns.OpenOptions("who")
		ns.OpenOptions("self")
		ns.OpenOptions("skip")
		local function colour(path)
			local row = UI.RowFor(path)
			return row and row.text and row.text._textColor
		end
		local function is(c, want) return c and math.abs(c[1] - want[1]) < 1e-6 and math.abs(c[2] - want[2]) < 1e-6 end
		for _, path in ipairs({ "who.autoNote", "diagnostics.ownDiag", "diagnostics.pvpDiag" }) do
			if not UI.RowFor(path) then
				fail(scenario, "SKIPPED -- no row for " .. path)
			elseif not is(colour(path), T.hint) then
				fail(scenario, path .. " is not grey")
			end
		end
		if not is(colour("general.howItWorks"), T.inkSoft) then fail(scenario, "what the prompt is, over its key, is not in the secondary ink") end
		for path, look in pairs(ns.WindowLayout.notes) do
			if look.block then fail(scenario, path .. " asks for a box round it") end
		end
	end)
end

-- ------------------------------------------------------------------ red dots
do
	local scenario = "window: a page's red dot follows its warning, and a warning that throws is named"
	with(scenario, "MAGE", nil, function(ns, UI)
		local Page = ns.OptionsPage
		local real = Page.Warn
		ns.OpenOptions("who")
		-- Buffs I give under its section, in the rail.
		local function who()
			for _, b in ipairs(UI.rail.kids) do if b:IsShown() and b.id == "who" then return b.dot end end
		end
		-- With the model's own: no key and no macro is Start here's warning.
		if real and real.general then
			if not shown(UI.rail.buttons.home.dot) then fail(scenario, "no key and no macro, and Start here has no red dot") end
		end
		local on = { who = true }
		Page.Warn = {}
		for _, id in ipairs({ "general", "who", "quiet", "appearance", "diagnostics" }) do
			Page.Warn[id] = function() return on[id] end
		end
		ns.RefreshOptionsDisplay()
		if not shown(who()) or shown(UI.rail.buttons.home.dot) then fail(scenario, "the red dots do not follow Page.Warn") end
		on.who, on.general = nil, true
		ns.RefreshOptionsDisplay()
		if shown(who()) or not shown(UI.rail.buttons.home.dot) then fail(scenario, "the red dots did not move with the warnings") end
		Page.Warn.quiet = function() error("warning broke", 0) end
		local ok = pcall(ns.RefreshOptionsDisplay)
		Page.Warn = real
		if not ok then fail(scenario, "a warning that throws took the repaint down") end
		local named = false
		for i = #ns.errors, 1, -1 do
			if tostring(ns.errors[i].where):find("red dot", 1, true) then
				named = true
				table.remove(ns.errors, i)
			end
		end
		if not named then fail(scenario, "a warning that throws was not named in /manners errors") end
	end)
end

-- ------------------------------------------------------------------ builds
-- Every page and every fold, opened and painted, with a search run over
-- them: nothing may throw or be caught by the guard.
for _, locale in ipairs({ "enUS", "deDE" }) do
	for _, class in ipairs({ "MAGE", "PRIEST", "PALADIN", "WARRIOR", "HUNTER", "ROGUE" }) do
		local scenario = ("window: every page builds (%s, %s)"):format(locale, class)
		with(scenario, class, locale, function(ns, UI)
			ns.OpenOptions()
			local pages = 0
			for _, group in ipairs(ns.WindowLayout.groups) do
				for _, id in ipairs(group) do
					if (UI.visiblePages or {})[id] then
						ns.OpenOptions(id)
						for _, sec in ipairs(UI.Model(id).sections) do
							if sec.fold then UI.State().open[sec.key] = true end
						end
						ns.RefreshOptionsDisplay()
						pages = pages + 1
						local drawn = false
						for _, sec in ipairs(UI.Model(id).sections) do
							for _, e in ipairs(sec.entries) do
								-- The Extras cards are a second drawing: their rows are not what a path leads to.
								drawn = drawn or UI.RowShown(e.path) or (e.layout.again and sec.visible and e.row.frame:IsShown())
							end
						end
						if not drawn then fail(scenario, id .. " is in the sidebar and draws no row") end
					end
				end
			end
			if pages < 3 then fail(scenario, ("only %d pages opened"):format(pages)) end
			local found = ns.WindowSearch.Find("e", UI.SearchEntries(), 8)
			if #found == 0 then fail(scenario, "a search for \"e\" found nothing") end
			ns.CloseOptions()
		end)
	end
end
