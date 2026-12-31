-- Home as its third pass left it (December 2026): the two setup questions first and
-- each with what its answer does, an empty prompt card that looks for no fault where
-- there is none, one gold button at a time, a sample that is the character's own
-- spell, and the minimap button's tooltip and menu saying what the prompt will do.
-- The rest of it sits with its subject: home.lua (the card), issue115.lua (a match
-- that hides the team's buffs), resting-hint.lua (your own buffs in a city),
-- raidsplit.lua (a group shared with another Manners user).
--
-- Every scenario name starts with "third-page-home:" so the mutations in
-- tests/mutations/third-page-home.py can name the one that has to catch them.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load = H.fail, H.load

local P = "third-page-home: "
-- Arcane Intellect's icon, the one a sample without a spell falls back to.
local INTELLECT_ICON = 135932

local function text(fs) return fs and fs.GetText and fs:GetText() or nil end

local function press(button)
	local onClick = button and button:GetScript("OnClick")
	if onClick then onClick(button, "LeftButton", false) end
end

local realKnown, realPlayer, realCVar = rawget(_G, "IsSpellKnown"), rawget(_G, "IsPlayerSpell"), rawget(_G, "GetCVar")
local realResting, realSpell, realItem = rawget(_G, "IsResting"), rawget(_G, "C_Spell"), rawget(_G, "C_Item")

-- One session with the window open on Home: `opts.class`, `opts.known` (spell ids
-- known, nothing else is), `opts.asking` for a profile never set up, `opts.plates`
-- "0" for the friendly nameplates off, `opts.people` for H.strangers.
local function with(scenario, opts, body)
	Mock.reset()
	Mock.class = opts.class or "MAGE"
	if opts.known then
		rawset(_G, "IsSpellKnown", function(id) return opts.known[id] == true end)
		rawset(_G, "IsPlayerSpell", function(id) return opts.known[id] == true end)
	end
	if opts.plates then
		rawset(_G, "GetCVar", function(name)
			if name == "nameplateShowFriendlyPlayers" then return opts.plates end
			return realCVar and realCVar(name)
		end)
	end
	-- The mock gives every spell one icon, Intellect's: here each has its own, from
	-- before the first preview (an icon read once is kept).
	if opts.icons then
		rawset(_G, "C_Spell", setmetatable({
			GetSpellTexture = function(id) return 900000 + (tonumber(id) or 0) end,
		}, { __index = _G.C_Spell }))
		rawset(_G, "C_Item", setmetatable({
			GetItemIconByID = function(id) return 800000 + (tonumber(id) or 0) end,
		}, { __index = _G.C_Item }))
	end
	local restore = H.strangers(opts.people or {})
	local ns = load(scenario)
	local ok, err = true, nil
	if ns then
		ok, err = pcall(function()
			H.freshPrompt(ns, scenario)
			ns.Guard("probe", ns.ProbeCapabilities)
			if not opts.asking then ns.db.profile.firstRun = "answered" end
			ns.OpenOptions("general", true)
			ns.Prompt:ExitTest()
			Mock.printed = {}
			body(ns, ns.WindowUI)
			for _, e in ipairs(ns.errors or {}) do
				fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
			end
		end)
		Mock.inCombat = false
		pcall(ns.StopSnooze, true)
		pcall(ns.CloseOptions)
	end
	restore()
	rawset(_G, "C_Spell", realSpell)
	rawset(_G, "C_Item", realItem)
	rawset(_G, "IsSpellKnown", realKnown)
	rawset(_G, "IsPlayerSpell", realPlayer)
	rawset(_G, "GetCVar", realCVar)
	rawset(_G, "IsResting", realResting)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- The prompt with nobody on it, and Home painted so; false when it would not empty.
local function empty(ns)
	ns.Prompt:ApplyTarget(nil)
	ns.Prompt:GetButton():Hide()
	ns.RefreshOptionsDisplay()
	return ns.Prompt:Showing() == nil
end

local function tooltip()
	local lines = {}
	Mock.broker.OnTooltipShow({ AddLine = function(_, line) lines[#lines + 1] = tostring(line) end })
	return table.concat(lines, "\n")
end

local function said() return table.concat(Mock.printed or {}, "\n") end

-- ------------------------------------------------------------ the first run
do
	local scenario = P .. "each answer of Quick setup says what it does before it is used"
	with(scenario, { asking = true }, function(ns, UI)
		local L, quick = ns.L, ns.QuickSetup
		if not quick.Asking() then fail(scenario, "SKIPPED -- a new profile is not asked") return end
		-- The view a new profile starts on.
		ns.SetMenuView("simple")
		local function note(path)
			if not UI.RowShown(path) then return "nothing" end
			return tostring(text(UI.RowFor(path).text))
		end
		local notes, count = {}, 0
		for _, ask in ipairs({ { quick.WHO, "general.firstWhoNote" }, { quick.VOICE, "general.firstVoiceNote" } }) do
			for _, key in ipairs(quick.FirstOrder(ask[1])) do
				quick.SetFirstPick(ask[1], key)
				ns.RefreshOptionsDisplay()
				local line = note(ask[2])
				if line == "nothing" or line == "" then fail(scenario, key .. " says nothing of what it does") end
				if notes[line] then fail(scenario, key .. " and " .. notes[line] .. " say the same: " .. line) end
				notes[line], count = key, count + 1
				-- A line said aloud is said to be, with one to read.
				if (key == "polite" or key == "incharacter") and not line:find("/say", 1, true) then
					fail(scenario, key .. " does not say that it is said aloud: " .. line)
				end
				if key == "polite" and (line:find("{name}", 1, true) or not line:find(L["Somebody"], 1, true)) then
					fail(scenario, "the sample line is not filled in: " .. line)
				end
			end
		end
		if count ~= 8 then fail(scenario, "SKIPPED -- " .. count .. " answers judged, not eight") end
		-- The one that ends your own reminders says so, and does.
		quick.SetFirstPick(quick.WHO, "favours")
		ns.RefreshOptionsDisplay()
		if note("general.firstWhoNote") ~= L["Nobody else is offered, and you are not reminded of your own buffs."] then
			fail(scenario, "Only people who buff me reads " .. note("general.firstWhoNote"))
		end
		quick.FinishFirstRun(true)
		if ns.db.profile.sources.self ~= false then fail(scenario, "SKIPPED -- your own reminders are still on") end
		if note("general.firstWhoNote") ~= "nothing" then fail(scenario, "the note stays once the questions are answered") end
	end)
end

do
	local scenario = P .. "Not now says that nothing changed and where the choices are"
	with(scenario, { asking = true }, function(ns, UI)
		press(UI.RowFor("general.firstSkip").button)
		local people, words = ns.OptionsPage.TabOf("who.owed"), ns.OptionsPage.TabOf("click.enabled")
		if not (said():find(tostring(people), 1, true) and said():find(tostring(words), 1, true)) then
			fail(scenario, "Not now says " .. (said() == "" and "nothing" or said()))
		end
	end)
end

do
	local scenario = P .. "one gold button at a time: Use these while Quick setup asks, never Hide the sample or Why is it empty?"
	with(scenario, { asking = true, people = { nameplate1 = { "Anna", "Aim" } } }, function(ns, UI)
		local L = ns.L
		local function gold(path) return UI.RowFor(path).button.primary == true end
		ns.Prompt:ToggleTest(true)
		ns.RefreshOptionsDisplay()
		if text(UI.RowFor("general.previewStart").button.label) ~= L["Hide the sample"] then
			fail(scenario, "SKIPPED -- no preview is up")
		end
		if not gold("general.firstDone") then fail(scenario, "asking, Use these is plain") end
		if gold("general.previewStart") then fail(scenario, "asking, the button that puts the preview away is gold") end
		ns.QuickSetup.FinishFirstRun(false)
		ns.RefreshOptionsDisplay()
		if gold("general.previewStart") then fail(scenario, "Hide the sample is gold") end
		ns.Prompt:ExitTest()
		-- Nobody on it: a look at why is no more than that.
		if not empty(ns) then fail(scenario, "SKIPPED -- the prompt would not empty") return end
		local row = UI.RowFor("general.promptNow")
		if text(row.action.label) ~= L["Why is it empty?"] or not row.action:IsShown() then
			fail(scenario, "SKIPPED -- the empty card's button reads " .. tostring(text(row.action.label)))
		end
		if row.action.primary or gold("general.previewStart") then fail(scenario, "with nothing wrong the empty card has a gold button") end
		-- Off: the press that turns it on is the one that matters.
		ns.db.profile.enabled = false
		ns.Prompt:Refresh()
		ns.RefreshOptionsDisplay()
		if not row.action.primary then fail(scenario, "switched off, Turn Manners on is plain") end
	end)
end

-- ------------------------------------------------------------ the empty card
do
	local scenario = P .. "an empty card looks for a fault only where there is one"
	local HUNTER = { class = "HUNTER", known = { [13165] = true } }
	with(scenario, {}, function(ns, UI)
		local L = ns.L
		if not empty(ns) then fail(scenario, "SKIPPED -- the prompt would not empty") return end
		local row = UI.RowFor("general.promptNow")
		local _, _, _, _, _, _, _, kind = ns.LauncherState()
		if kind ~= "watching" then fail(scenario, "SKIPPED -- a mage's launcher says " .. tostring(kind)) return end
		if text(row.reason) ~= L["Nobody near you needs a buff from you right now."]
			or text(row.hint) ~= L["The prompt comes up by itself when there is something to do."] then
			fail(scenario, "with nobody about the card reads " .. tostring(text(row.reason)) .. " / " .. tostring(text(row.hint)))
		end
		-- In a fight it says so, and has nothing to press.
		Mock.inCombat = true
		ns.RefreshOptionsDisplay()
		if text(row.reason) ~= L["Nobody new comes on the prompt until this fight ends."] or row.hint:IsShown() or row.action:IsShown() then
			fail(scenario, ("in a fight the card reads %s, its hint %s and its button %s"):format(tostring(text(row.reason)),
				row.hint:IsShown() and "shown" or "gone", row.action:IsShown() and "shown" or "gone"))
		end
		Mock.inCombat = false
	end)
	with(scenario, HUNTER, function(ns, UI)
		if not empty(ns) then fail(scenario, "SKIPPED -- the hunter's prompt would not empty") return end
		local _, line, _, _, _, _, _, kind = ns.LauncherState()
		if kind ~= "ownwatch" then fail(scenario, "SKIPPED -- a hunter's launcher says " .. tostring(kind)) return end
		local row = UI.RowFor("general.promptNow")
		if text(row.reason) ~= line then fail(scenario, "a hunter, who gives nobody anything, reads " .. tostring(text(row.reason))) end
	end)
	with(scenario, { class = "PALADIN", known = {} }, function(ns, UI)
		if not empty(ns) then fail(scenario, "SKIPPED -- the paladin's prompt would not empty") return end
		local kind = select(8, ns.LauncherState())
		if kind ~= "unlearned" then fail(scenario, "SKIPPED -- a new paladin's launcher says " .. tostring(kind)) return end
		local row = UI.RowFor("general.promptNow")
		if text(row.hint) ~= ns.L["The prompt starts by itself once you learn your first buff."] then
			fail(scenario, "a paladin with nothing learned is told " .. tostring(text(row.hint)))
		end
	end)
end

do
	local scenario = P .. "the sample is the character's own spell, never a mage's icon with no name"
	for _, case in ipairs({
		{ class = "HUNTER", known = { [13165] = true }, reason = "self", icons = true },
		-- What he has, not the first of what he will learn.
		{ class = "HUNTER", known = { [19506] = true }, reason = "self", icons = true, buff = 19506 },
		{ class = "PALADIN", known = {}, reason = "owed", icons = true },
		{ class = "MAGE", reason = "owed", icons = true },
		-- A rogue has nothing to give: he asks for theirs, and the sample does.
		{ class = "ROGUE", known = {}, reason = "ask", icons = true, ask = true },
		-- A class here for something else (a retail monk's resurrection).
		{ class = "ROGUE", known = {}, reason = "self", icons = true },
	}) do
		with(scenario, case, function(ns, UI)
			ns.db.profile.sources.ask = case.ask == true
			ns.Prompt:ToggleTest(true)
			ns.RefreshOptionsDisplay()
			if not ns.Prompt:InTest() then fail(scenario, "SKIPPED -- " .. case.class .. ": no preview") return end
			local card = ns.OptionsPage.PromptNow()
			local row = UI.RowFor("general.promptNow")
			-- (The card is on Home for whoever has a prompt; the prompt's preview is anybody's.)
			local spell = ns.OptionsPage.HasPrompt() and text(row.spell) or card.spell
			if (spell or "") == "" then fail(scenario, case.class .. ": the sample has no spell under Preview") end
			if card.icon == INTELLECT_ICON then fail(scenario, case.class .. ": the sample wears Arcane Intellect's icon") end
			-- The prompt's own preview is the same spell, for the same reason.
			local buff, reason = ns.SampleBuff()
			if reason ~= case.reason then fail(scenario, case.class .. ": the sample is up for " .. tostring(reason)) end
			local has = false
			for _, family in ipairs(ns.KnownOwnFamilies()) do has = has or not ns.ItemFamily(family) end
			if case.buff and has and not (buff and ns.OwnSpellKnown(buff)) then
				fail(scenario, case.class .. ": the sample is " .. tostring(buff and buff.key) .. ", which is not learned")
			end
			local shown = text(ns.Prompt:Regions().sub) or ""
			if case.reason ~= "owed" and not shown:find(ns.BuffName(buff), 1, true) then
				fail(scenario, case.class .. ": the preview's second line reads " .. shown)
			end
			if case.ask and shown ~= ns.L["ask for %s"]:format(ns.BuffName(buff)) then
				fail(scenario, "a rogue who asks for buffs is shown giving one: " .. shown)
			end
			-- The game's name for it, never the table's own word.
			if case.class == "ROGUE" and card.spell == "fortitude" then fail(scenario, "the sample is named by its key") end
		end)
	end
end

do
	local scenario = P .. "a class with nothing for passers-by is not told to turn the nameplates on"
	local function shown(ns, key)
		local hidden = ns.optionsTable.args.general.args[key].hidden
		return not hidden({})
	end
	with(scenario, { plates = "0" }, function(ns)
		if not (shown(ns, "startPlatesNote") and shown(ns, "startShowPlates")) then
			fail(scenario, "SKIPPED -- a mage with the nameplates off is told nothing")
		end
	end)
	with(scenario, { class = "HUNTER", known = { [13165] = true }, plates = "0" }, function(ns)
		if not ns.OptionsPage.HasPrompt() then fail(scenario, "SKIPPED -- the hunter has no prompt") return end
		if shown(ns, "startPlatesNote") or shown(ns, "startShowPlates") then
			fail(scenario, "a hunter is told in red to turn on the nameplates for people he can do nothing for")
		end
		-- Asking them for theirs is a reason to see them.
		ns.db.profile.sources.ask = true
		if not ns.AskLive() then fail(scenario, "SKIPPED -- asking is not live") return end
		if not shown(ns, "startPlatesNote") then fail(scenario, "with asking on the hunter is not told that he sees nobody") end
	end)
end

do
	local scenario = P .. "without a key the card leaves the name the room of the key"
	with(scenario, { people = { nameplate1 = { "Anna", "Aim" } } }, function(ns, UI)
		H.owe(ns, "Anna Aim")
		ns.addon:Tick()
		if not ns.Prompt:Showing() then fail(scenario, "SKIPPED -- nobody is on the prompt") return end
		ns.RefreshOptionsDisplay()
		local row = UI.RowFor("general.promptNow")
		if ns.Setup.Key() then fail(scenario, "SKIPPED -- a key is set") return end
		local lines, key = row.box.lines, row.box.bar.keycap
		if key:IsShown() then fail(scenario, "with no key the card shows a key") end
		local function ends() return lines.name.points[2][4] end
		local wide = ends()
		ns.Setup.SetKey("F")
		ns.RefreshOptionsDisplay()
		ns.db.profile.prompt.keycap = "show"
		ns.RefreshOptionsDisplay()
		if not key:IsShown() then fail(scenario, "with a key set the card does not show it") end
		if ends() >= wide then fail(scenario, "the name has no more room without the key than with it") end
		ns.Setup.SetKey(nil)
	end)
end

do
	local scenario = P .. "the line under the card is there only while somebody waits behind the one on it"
	with(scenario, { people = { nameplate1 = { "Anna", "Aim" } } }, function(ns, UI)
		H.owe(ns, "Anna Aim")
		ns.addon:Tick()
		local showing = ns.Prompt:Showing()
		if not showing then fail(scenario, "SKIPPED -- nobody is on the prompt") return end
		ns.Prompt.state.pickedFrom = { showing }
		ns.RefreshOptionsDisplay()
		if UI.RowShown("general.nextNote") then
			fail(scenario, "with nobody behind the line reads " .. tostring(text(UI.RowFor("general.nextNote").text)))
		end
		ns.Prompt.state.pickedFrom = { showing, { name = "Bo Bell", reason = "group" } }
		ns.RefreshOptionsDisplay()
		if not UI.RowShown("general.nextNote") then fail(scenario, "with somebody behind there is no line") end
	end)
end

do
	local scenario = P .. "a class with no prompt yet has the page headed as anybody's, with no line under it"
	with(scenario, { class = "ROGUE", known = {} }, function(ns, UI)
		if ns.OptionsPage.HasPrompt() then fail(scenario, "SKIPPED -- the rogue has a prompt") return end
		local head = UI.header
		if text(head.title) ~= ns.L["Your prompt"] then fail(scenario, "the page is headed " .. tostring(text(head.title))) end
		if (text(head.line) or "") ~= "" then fail(scenario, "the line under the title reads " .. tostring(text(head.line))) end
	end)
end

-- ------------------------------------------------------------ your own reminders
do
	local scenario = P .. "reminders switched off by somebody who has picks of his own are named where the prompt is empty"
	with(scenario, {}, function(ns, UI)
		local L, profile = ns.L, ns.db.profile
		local switch = L["Remind me when my own buff is missing"]
		profile.sources.self = false
		if not empty(ns) then fail(scenario, "SKIPPED -- the prompt would not empty") return end
		local row = UI.RowFor("general.promptNow")
		-- Off with the picks as they ship (Automatic for his class's own): off on
		-- purpose, as Only people who buff me leaves it, and no word of it.
		if tostring(text(row.hint)):find(switch, 1, true) or tooltip():find(switch, 1, true) or #ns.OptionsPage.HoldLines() > 0 then
			fail(scenario, "with no picks the switch is named all the same")
		end
		profile.ownBuffs.pick.food = "auto"
		ns.RefreshOptionsDisplay()
		if not tostring(text(row.hint)):find(switch, 1, true) then fail(scenario, "Home's card reads " .. tostring(text(row.hint))) end
		if not tooltip():find(switch, 1, true) then fail(scenario, "the minimap button's tooltip does not name the switch: " .. tooltip()) end
		if not table.concat(ns.OptionsPage.HoldLines(), " "):find(switch, 1, true) then fail(scenario, "Diagnostics does not name the switch") end
		if not tostring(ns.OptionsPage.DiagState().note):find(switch, 1, true) then fail(scenario, "Why is it empty? does not name the switch") end
		-- The button goes to it.
		press(row.action)
		if UI.page ~= "self" or not UI.RowShown("who.self") then fail(scenario, "the button went to " .. tostring(UI.page)) end
	end)
end

-- ------------------------------------------------------------ the modules
do
	local scenario = P .. "the reload Home asks for names the modules it is for"
	with(scenario, {}, function(ns, UI)
		local api = _G.MannersAPI
		local pending, any = api.ModulePending, api.ModuleReloadPending
		api.ModulePending = function(_, id) return id == "services" or id == "achievements" end
		api.ModuleReloadPending = function() return true end
		local ok, err = pcall(function()
			ns.RefreshOptionsDisplay()
			local pages = ns.WindowLayout.pages
			local want = ns.L["Waiting for a reload: %s."]:format(pages.services.title .. ", " .. pages.achievements.title)
			if not UI.RowShown("general.modulesPendingNote") then
				fail(scenario, "Reload now stands alone")
			elseif text(UI.RowFor("general.modulesPendingNote").text) ~= want then
				fail(scenario, "over Reload now: " .. tostring(text(UI.RowFor("general.modulesPendingNote").text)))
			end
		end)
		api.ModulePending, api.ModuleReloadPending = pending, any
		if not ok then error(err, 0) end
		ns.RefreshOptionsDisplay()
		if UI.RowShown("general.modulesPendingNote") then fail(scenario, "the line stays with nothing waiting") end
	end)
end

-- ------------------------------------------------------------ the status strip
do
	local scenario = P .. "the strip's words are the window's, and only a fault has a colour"
	with(scenario, {}, function(ns, UI)
		local C, line1 = UI.C, UI.strip.frame and UI.strip.line1 or UI.strip.line1
		local function colour() return line1._textColor end
		local function is(c, want) return c and math.abs(c[1] - want[1]) < 0.01 and math.abs(c[2] - want[2]) < 0.01 and math.abs(c[3] - want[3]) < 0.01 end
		ns.db.profile.prompt.locked = false
		ns.Prompt:Refresh()
		ns.OpenOptions("who", true)
		if not UI.strip.line then fail(scenario, "SKIPPED -- unlocked, the strip says nothing") return end
		if not is(colour(), C.nav) then fail(scenario, "unlocked, the line is not in the window's softer ink") end
		if not tostring(text(line1)):find("|cfff4eadb" .. ns.L["Lock it"], 1, true) then
			fail(scenario, "the button it names does not stand out: " .. tostring(text(line1)))
		end
		ns.db.profile.prompt.locked = true
		ns.db.profile.enabled = false
		ns.Prompt:Refresh()
		ns.RefreshOptionsDisplay()
		if not is(colour(), C.red) then fail(scenario, "switched off, the line has no colour of its own") end
	end)
end

-- ------------------------------------------------------------ the minimap button
do
	local scenario = P .. "in a fight the tooltip goes by the prompt's round, not by the queue"
	local people = { nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Bob", "Bright" }, nameplate3 = { "Cara", "Cole" } }
	with(scenario, { people = people }, function(ns)
		local L = ns.L
		ns.CloseOptions()
		Mock.timers = {}
		Mock.secureActions = true
		Mock.eventSink = ns.addon
		ns.Prompt:ApplyStyle()
		for _, name in ipairs({ "Anna Aim", "Bob Bright", "Cara Cole" }) do H.owe(ns, name) end
		ns.addon:Tick()
		Mock.runTimers(0)
		ns.addon:PLAYER_REGEN_DISABLED()
		Mock.inCombat = true
		Mock.frameEvent("PLAYER_REGEN_DISABLED")
		Mock.runTimers(0)
		local at, of = ns.Prompt:FightRotaAt()
		if at ~= 1 or of ~= 3 then fail(scenario, ("SKIPPED -- the round is at %s of %s"):format(tostring(at), tostring(of))) return end
		local tip = tooltip()
		if tip:find("Held in combat", 1, true) or not tip:find(L["in a fight -- %d of %d, a press moves on"]:format(1, 3), 1, true) then
			fail(scenario, "with a round to go the tooltip reads " .. tip)
		end
		local entries = ns.Prompt.state.rota.entries
		for i = 2, 3 do
			if not tip:find("Next: |cffffffff" .. entries[i].name, 1, true) then fail(scenario, "the tooltip does not list " .. entries[i].name .. ": " .. tip) end
		end
		-- The round over: the prompt casts at nobody, whatever the queue holds.
		for _ = 1, 3 do
			Mock.advance(2)
			Mock.bindings["F"] = "CLICK MannersPrompt:LeftButton"
			Mock.pressBinding("CLICK MannersPrompt:LeftButton")
		end
		Mock.advance(10)
		ns.addon:Tick()
		if ns.Prompt:Showing() then fail(scenario, "SKIPPED -- the prompt still names somebody") return end
		tip = tooltip()
		if tip:find(L["Watching for people to buff."], 1, true) or not tip:find(L["Nobody new comes on the prompt until this fight ends."], 1, true) then
			fail(scenario, "with the round over the tooltip reads " .. tip)
		end
		if tip:find("Next: ", 1, true) then fail(scenario, "with the round over the tooltip lists who will not come: " .. tip) end
		Mock.inCombat = false
		ns.addon:PLAYER_REGEN_ENABLED()
	end)
end

do
	local scenario = P .. "a snooze of an hour or more is counted in hours when it comes out even"
	with(scenario, {}, function(ns)
		for minutes, want in pairs({ [1] = "1 minute", [30] = "30 minutes", [60] = "1 hour", [90] = "90 minutes", [120] = "2 hours", [240] = "4 hours" }) do
			if ns.MinutesText(minutes) ~= want then fail(scenario, minutes .. " minutes read " .. ns.MinutesText(minutes)) end
		end
	end)
end

-- ------------------------------------------------------------ What's new
do
	local scenario = P .. "the release notes are put together once, and again when they change"
	with(scenario, {}, function(ns)
		local News, kept = ns.OptionsPage.News, ns.WhatsNew
		local first = News.Blocks()
		if #first == 0 then fail(scenario, "SKIPPED -- no notes") return end
		if News.Blocks() ~= first then fail(scenario, "Home puts every note together again at each of its thirty questions") end
		ns.WhatsNew = { { version = "9.9.9", sections = { { title = "Highlights", entries = { "One." } } } } }
		if News.Text(2):find("One.", 1, true) == nil then fail(scenario, "new notes are not read") end
		ns.WhatsNew = nil
		if #News.Blocks() ~= 0 then fail(scenario, "with no notes the old ones stay") end
		ns.WhatsNew = kept
		if #News.Blocks() ~= #first then fail(scenario, "the notes did not come back") end
	end)
end

do
	local scenario = P .. "a fold's own words give way to its short ones where they take over half of it"
	with(scenario, {}, function(ns, UI)
		local function summary()
			for _, sec in ipairs(UI.Model("general").sections) do
				if sec.key == "general.ledger" then return text(sec.button and sec.button.summary) end
			end
		end
		local real = ns.Ledger.Headline
		if summary() ~= real() then fail(scenario, "the ledger's fold reads " .. tostring(summary())) end
		local long = ("a very long line about today's favours "):rep(6)
		ns.Ledger.Headline = function() return long end
		ns.RefreshOptionsDisplay()
		if summary() ~= ns.L["Past buffs and favours"] then fail(scenario, "with no room for it the fold reads " .. tostring(summary())) end
		ns.Ledger.Headline = real
	end)
end
