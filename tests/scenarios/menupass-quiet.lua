-- Where and when Manners offers nothing is on one page, When I hold back: the
-- place rules with a battleground's beside them, what you are busy with and low
-- on mana. Where the line is not said and the thanks do not go is on Words and
-- emotes, with the switches they belong to. Each page's reset puts its own
-- back, and keeps what a class with nothing to give never says.
--
-- Every scenario name starts with "menupass-quiet:".
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- The page's controls, by path.
local QUIET = {
	"who.quietInTowns", "who.quietInTownsWhere", "who.quietShortInTowns", "who.quietShortMinutes",
	"who.quietInInstances", "when.battleTeam", "who.quietTargets",
	"when.hideMounted", "when.hideFishing", "when.hideCrafting", "when.manaFloor", "when.manaFloorKeeps",
}
-- And the rules for what is said, on Words and emotes: path -> its section.
local SAID = {
	["click.quietInParty"] = "click.said", ["click.quietInRaid"] = "click.said", ["when.battleSpeak"] = "click.said",
	["click.thankGrouped"] = "click.speech", ["click.battleThank"] = "click.speech",
}

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- opts.class (default PRIEST).
local function with(scenario, opts, body)
	opts = opts or {}
	Mock.reset()
	Mock.class = opts.class or "PRIEST"
	local ns = load(scenario)
	if not ns then return end
	local ok, err = pcall(function()
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI)
		ns.Prompt:ExitTest()
		noErrors(scenario, ns)
	end)
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- ------------------------------------------------------------------ the page
do
	local scenario = "menupass-quiet: every place rule is on When I hold back, every rule for what is said on Words and emotes"
	with(scenario, nil, function(ns, UI)
		for _, path in ipairs(QUIET) do
			if UI.PageOf(path) ~= "quiet" then
				fail(scenario, path .. " is on " .. tostring(UI.PageOf(path)) .. ", not When I hold back")
			end
		end
		for path, key in pairs(SAID) do
			local at = UI.Where(path)
			if not at or at.sec.key ~= key then
				fail(scenario, path .. " is in " .. tostring(at and at.sec.key) .. ", not " .. key)
			end
		end
		if ns.OptionsPage.TAB.quiet ~= ns.L["When I hold back"] or ns.WindowLayout.pages.quiet.title ~= ns.L["When I hold back"] then
			fail(scenario, "the page's name is " .. tostring(ns.OptionsPage.TAB.quiet))
		end
		ns.OpenOptions("quiet")
		if ns.OptionsTab() ~= "quiet" then fail(scenario, "OpenOptions(\"quiet\") opened " .. tostring(ns.OptionsTab())) end
		local sidebar = {}
		for _, group in ipairs(ns.WindowLayout.groups) do
			for _, id in ipairs(group) do sidebar[#sidebar + 1] = id end
		end
		if not table.concat(sidebar, " "):find("who people when quiet click appearance self ", 1, true) then
			fail(scenario, "the sidebar is " .. table.concat(sidebar, " "))
		end
	end)
end

-- ------------------------------------------------------------------ with their switches
do
	local scenario = "menupass-quiet: what is said in a group sits under the switch it goes with"
	with(scenario, nil, function(ns, UI)
		local db = ns.db.profile
		db.speech.enabled, db.prompt.thankEmote = true, true
		ns.OpenOptions("click")
		ns.RefreshOptionsDisplay()
		for path in pairs(SAID) do
			if not UI.RowShown(path) then fail(scenario, path .. " is not drawn on Words and emotes") end
		end
		local enabled = UI.Where("click.enabled")
		for _, path in ipairs({ "click.quietInParty", "click.quietInRaid", "when.battleSpeak" }) do
			local at = UI.Where(path)
			if at and enabled and at.e.x <= enabled.e.x then fail(scenario, path .. " is not indented under Say a line") end
		end
		-- The line off takes its rules away; the thanks' stay.
		db.speech.enabled = false
		ns.RefreshOptionsDisplay()
		for _, path in ipairs({ "click.quietInParty", "click.quietInRaid", "when.battleSpeak" }) do
			if UI.RowShown(path) then fail(scenario, path .. " is drawn with Say a line off") end
		end
		if not UI.RowShown("click.thankGrouped") then fail(scenario, "the thanks' choice went with the line") end
	end)
end

-- ------------------------------------------------------------------ the shared options
do
	local scenario = "menupass-quiet: with only the whisper on, its shared options show"
	with(scenario, nil, function(ns, UI)
		local db = ns.db.profile
		db.prompt.thankEmote, db.prompt.thankWhisper = false, true
		db.prompt.thankAsk, db.prompt.thankDelay = false, false
		ns.OpenOptions("click")
		ns.RefreshOptionsDisplay()
		for _, path in ipairs({ "click.thankDelay", "click.thankAsk", "click.thankUnseen", "click.thankGrouped", "click.battleThank" }) do
			if not UI.RowShown(path) then
				fail(scenario, path .. " is not drawn with the whisper on")
			else
				local row = UI.RowFor(path)
				if row and row.off then fail(scenario, path .. " is greyed with the whisper on") end
				if UI.PageOf(path) ~= "click" then fail(scenario, path .. " is on " .. tostring(UI.PageOf(path))) end
			end
		end
		for _, raw in ipairs(ns.WindowLayout.pages.click.sections) do
			if raw.key == "click.speech" then
				for _, item in ipairs(raw.items) do
					local path = type(item) == "table" and item[1] or item
					if (path == "click.thankDelay" or path == "click.thankAsk" or path == "click.thankUnseen")
						and type(item) == "table" and item.indent then
						fail(scenario, path .. " is indented under one thank switch")
					end
				end
			end
		end
	end)
end

-- ------------------------------------------------------------------ the greyed notes
do
	local scenario = "menupass-quiet: greyed thank switches say what to tick"
	with(scenario, nil, function(ns, UI)
		local W, B = ns.WindowWidgets, ns.WindowBind
		local db = ns.db.profile
		db.speech.enabled = false
		db.prompt.thankEmote, db.prompt.thankWhisper = false, false
		-- The pause, the press, the thank for nobody named and where they go.
		ns.OpenOptions("click")
		ns.RefreshOptionsDisplay()
		for _, path in ipairs({ "click.thankDelay", "click.thankAsk", "click.thankUnseen", "click.thankGrouped", "click.battleThank" }) do
			local r = UI.RowFor(path)
			if not (UI.RowShown(path) and r and r.off) then
				fail(scenario, path .. " is not drawn greyed with both thanks off")
			else
				-- Said once, under the first of them, not five times over.
				local note = W.OffNote(r)
				if path ~= "click.thankDelay" then
					if note then fail(scenario, path .. " repeats the note over it: " .. note) end
				elseif not (note or ""):find(B.Text(B.Item("click.thankWhisper"), "name"), 1, true) then
					fail(scenario, path .. "'s note names no switch: " .. tostring(note))
				end
			end
		end
		-- With Ask me before thanking left ticked too, what to tick comes first:
		-- turning that one off would change nothing.
		db.prompt.thankAsk = true
		ns.RefreshOptionsDisplay()
		local delay = W.OffNote(UI.RowFor("click.thankDelay")) or ""
		if not delay:find(B.Text(B.Item("click.thankWhisper"), "name"), 1, true) then
			fail(scenario, "with Ask me ticked too the pause's note names no switch to tick: " .. delay)
		end
		db.prompt.thankAsk = false
		-- A search for a rule of the line finds it, and opens the line's switch.
		local found = ns.WindowSearch.Find("say nothing in a party", UI.SearchEntries(), 8)
		local hit
		for _, entry in ipairs(found) do
			local ref = entry.ref or {}
			if ref.via == "click.quietInParty" then hit = entry end
		end
		if not hit then
			fail(scenario, "a search for Say nothing in a party does not find it")
		elseif hit.ref.path ~= "click.enabled" then
			fail(scenario, "the search opens " .. tostring(hit.ref.path) .. ", not Say a line when I buff someone")
		end
	end)
end

-- ------------------------------------------------------------------ the reset
do
	local scenario = "menupass-quiet: each page's reset puts its own back and keeps a rogue's speech"
	for _, class in ipairs({ "WARRIOR", "ROGUE" }) do
		with(scenario, { class = class }, function(ns, UI)
			local db, d = ns.db.profile, ns.defaults.profile
			db.filters.quietInTowns, db.filters.hideMounted = true, true
			db.battle.team, db.battle.speak, db.battle.thank, db.battle.items = false, true, false, true
			db.speech.quietInParty, db.speech.quietInRaid = true, true
			db.prompt.thankNotInGroup, db.prompt.thankNotInRaid = true, true
			db.ask.inTowns = not d.ask.inTowns
			if ns.OptionsPage.ResetPage("quiet") ~= true then fail(scenario, class .. ": the reset did not run") return end
			if db.filters.quietInTowns ~= d.filters.quietInTowns or db.filters.hideMounted ~= d.filters.hideMounted
				or db.battle.team ~= d.battle.team then
				fail(scenario, class .. ": a place rule was not put back")
			end
			-- What is said, thanked or reminded there is another page's.
			if db.battle.speak ~= true or db.battle.thank ~= false or db.battle.items ~= true
				or db.speech.quietInParty ~= true or db.prompt.thankNotInGroup ~= true or db.ask.inTowns == d.ask.inTowns then
				fail(scenario, class .. ": When I hold back's reset reached another page's settings")
			end
			if ns.OptionsPage.ResetPage("click") ~= true then fail(scenario, class .. ": Words and emotes' reset did not run") return end
			if db.prompt.thankNotInGroup ~= d.prompt.thankNotInGroup or db.prompt.thankNotInRaid ~= d.prompt.thankNotInRaid
				or db.battle.thank ~= d.battle.thank or db.ask.inTowns ~= d.ask.inTowns then
				fail(scenario, class .. ": a rule for the thanks or the ask was not put back")
			end
			if class == "WARRIOR" then
				-- A warrior has class buffs, so what he says in a group is his to reset.
				if db.speech.quietInParty ~= d.speech.quietInParty or db.speech.quietInRaid ~= d.speech.quietInRaid
					or db.battle.speak ~= d.battle.speak then
					fail(scenario, "a warrior's speech switches were not put back")
				end
			else
				-- A rogue has nothing to give: the spoken line is an alt's on a shared profile.
				if db.speech.quietInParty ~= true or db.speech.quietInRaid ~= true or db.battle.speak ~= true then
					fail(scenario, "a rogue's reset put back speech he cannot see")
				end
			end
			if ns.OptionsPage.ResetPage("self") and db.battle.items ~= d.battle.items then
				fail(scenario, class .. ": My own buffs' reset left the consumables in a battleground on")
			end
		end)
	end
end
