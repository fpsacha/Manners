-- The third pass over Words and emotes, When I hold back, top-ups and
-- favours: only what does something is drawn, two switches over one question
-- are one choice, the boxes fit their words, and each class is shown its own.
--
-- Every scenario name starts with "third-page-hold:" so the mutations in
-- tests/mutations/third-page-hold.py can name the one that has to catch them.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- One session as `class`, `page` open in the full view, everything put back.
-- opts.known: the spells learned (default every one); opts.flavour; opts.platesOff.
local function with(scenario, class, page, body, opts)
	opts = opts or {}
	Mock.reset()
	if opts.flavour then Mock.setFlavour(opts.flavour) end
	Mock.class = class
	if class ~= "ROGUE" then
		Mock.knownSpells = opts.known or setmetatable({}, { __index = function() return true end })
	end
	local cvars, members = rawget(_G, "C_CVar"), rawget(_G, "GetNumGroupMembers")
	local getCVar = rawget(_G, "GetCVar")
	if opts.platesOff then
		local function get(name) if name == "nameplateShowFriendlyPlayers" then return "0" end return nil end
		rawset(_G, "GetCVar", get)
		rawset(_G, "C_CVar", { GetCVar = get, SetCVar = function() return true end })
	end
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = "full"
		ns.OpenOptions(page)
		ns.Prompt:ExitTest()
		ns.RefreshOptionsDisplay()
		body(ns, ns.WindowUI, ns.WindowBind)
		ns.Prompt:ExitTest()
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
		ns.CloseOptions()
	end)
	rawset(_G, "C_CVar", cvars)
	rawset(_G, "GetCVar", getCVar)
	rawset(_G, "GetNumGroupMembers", members)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function nameOf(ns, path)
	return ns.WindowBind.Text(ns.WindowBind.Item(path), "name") or ""
end

-- ------------------------------------------------------------------ the line
do
	local scenario = "third-page-hold: First name only is there while the line, the whisper or an ask would say a name"
	with(scenario, "MAGE", "click", function(ns, UI)
		local p = ns.db.profile
		local path = "click.firstNameOnly"
		local function check(what, want)
			ns.RefreshOptionsDisplay()
			if UI.RowShown(path) ~= want then fail(scenario, ("with %s it is %s"):format(what, want and "away" or "drawn")) end
		end
		p.speech.enabled, p.prompt.thankWhisper, p.sources.ask = false, false, false
		check("nothing said", false)
		p.sources.ask = true
		check("asking on", true)
		p.sources.ask, p.prompt.thankWhisper = false, true
		check("the whisper on", true)
		p.prompt.thankWhisper, p.speech.enabled = false, true
		check("the line on", true)
	end)
end

do
	local scenario = "third-page-hold: Say it while grouped reads and writes the two old switches"
	with(scenario, "MAGE", "click", function(ns, UI, B)
		local sp = ns.db.profile.speech
		sp.enabled = true
		ns.RefreshOptionsDisplay()
		local item = B.Item("click.lineGrouped")
		for _, case in ipairs({ { false, false, "always" }, { true, false, "party" }, { false, true, "raid" }, { true, true, "group" } }) do
			sp.quietInParty, sp.quietInRaid = case[1], case[2]
			if B.Value(item) ~= case[3] then
				fail(scenario, ("party %s and raid %s read %s"):format(tostring(case[1]), tostring(case[2]), tostring(B.Value(item))))
			end
			sp.quietInParty, sp.quietInRaid = not case[1], not case[2]
			B.Commit(item, case[3])
			if sp.quietInParty ~= case[1] or sp.quietInRaid ~= case[2] then
				fail(scenario, ("%s wrote party %s and raid %s"):format(case[3], tostring(sp.quietInParty), tostring(sp.quietInRaid)))
			end
		end
		if not UI.IsChanged("click.lineGrouped", item) then fail(scenario, "a group left out is not marked as a change") end
	end)
end

-- ------------------------------------------------------------------ the boxes
do
	local scenario = "third-page-hold: a box of lines is as tall as what it holds"
	with(scenario, "MAGE", "click", function(ns, UI)
		local sp = ns.db.profile.speech
		sp.enabled = true
		local function height(text)
			sp.phrases = text
			ns.RefreshOptionsDisplay()
			return UI.RowFor("click.phrases").fieldHeight
		end
		local few = height("One, {name}.")
		local ten = height(("A line, {name}.\n"):rep(9) .. "A line, {name}.")
		local many = height(("A line, {name}.\n"):rep(60) .. "A line, {name}.")
		local more = height(("A line, {name}.\n"):rep(90) .. "A line, {name}.")
		if not (few < ten and ten < many) then
			fail(scenario, ("one line, ten and sixty are %s, %s and %s high"):format(few, ten, many))
		end
		if many ~= more then fail(scenario, "the box grows past its most: " .. many .. " and " .. more) end
	end)
end

do
	local scenario = "third-page-hold: In character's button and box are said to be its own, and other sets have neither"
	with(scenario, "MAGE", "click", function(ns, UI)
		local sp, L = ns.db.profile.speech, ns.L
		sp.enabled = true
		ns.RefreshOptionsDisplay()
		if ns.InCharacter.Active(sp) then fail(scenario, "SKIPPED -- In character is the set of a new profile") return end
		if UI.RowShown("click.leaveOutLast") then fail(scenario, "Never say my last line again is drawn with a set that has none to leave out") end
		if nameOf(ns, "click.phrases") ~= L["Your lines"] then fail(scenario, "the box of another set reads " .. nameOf(ns, "click.phrases")) end
		sp.presetChoice, sp.phrases = "incharacter", ns.PhraseSetText("incharacter")
		ns.RefreshOptionsDisplay()
		if not UI.RowShown("click.leaveOutLast") then fail(scenario, "In character has no Never say my last line again") end
		if nameOf(ns, "click.phrases") == L["Your lines"] then fail(scenario, "In character's examples are called your lines") end
	end)
end

-- ------------------------------------------------------------------ the emotes
do
	local scenario = "third-page-hold: the other emotes are drawn once asked for"
	with(scenario, "MAGE", "click", function(ns, UI, B)
		local p = ns.db.profile.prompt
		p.thankEmote, p.thankEmoteToken = true, "THANK"
		-- The one picked above is always among them: not counted as another.
		p.thankEmoteMore = { BOW = true, WAVE = true, THANK = true }
		ns.RefreshOptionsDisplay()
		local open, grid = "click.thankEmoteOpen", "click.thankEmoteMore"
		if UI.RowShown(grid) then fail(scenario, "the boxes are drawn unasked") end
		if not UI.RowShown(open) then fail(scenario, "nothing opens them") return end
		if not nameOf(ns, open):find("2", 1, true) then fail(scenario, "two others chosen, it reads " .. nameOf(ns, open)) end
		B.Run(B.Item(open))
		if not UI.RowShown(grid) then fail(scenario, "asked for, the boxes are not drawn") end
		B.Run(B.Item(open))
		if UI.RowShown(grid) then fail(scenario, "put away, the boxes are still drawn") end
		if not (p.thankEmoteMore.BOW and p.thankEmoteMore.WAVE) then fail(scenario, "putting them away took a choice with it") end
		p.thankEmote = false
		ns.RefreshOptionsDisplay()
		if UI.RowShown(open) then fail(scenario, "the way to them is drawn with the /thank off") end
	end)
end

-- ------------------------------------------------------------------ a class with nothing to give
do
	local scenario = "third-page-hold: a rogue has First name only with the thanks, and no card about a line with a buff"
	with(scenario, "ROGUE", "click", function(ns, UI, B)
		if ns.caps.hasClassBuffs then fail(scenario, "SKIPPED -- this rogue has class buffs") return end
		local p = ns.db.profile
		p.prompt.thankWhisper = true
		ns.RefreshOptionsDisplay()
		for _, sub in ipairs(UI.SubsShown("click")) do
			if sub.key == "click.said" then fail(scenario, "the bar has A line when I buff") end
		end
		if UI.Where("click.enabled").sec.visible then fail(scenario, "the card about the line is drawn") end
		local path = "click.thankFirstName"
		if not UI.RowShown(path) or UI.Where(path).sec.key ~= "click.speech" then
			fail(scenario, "First name only is not drawn with the thanks")
			return
		end
		B.Commit(B.Item(path), true)
		if p.speech.firstNameOnly ~= true then fail(scenario, "it writes another field than the one the whisper reads") end
	end)
end

-- ------------------------------------------------------------------ asking
do
	local scenario = "third-page-hold: asking says when In character speaks instead, and the lowest level says anybody"
	with(scenario, "MAGE", "click", function(ns, UI)
		local p = ns.db.profile
		p.sources.ask, p.ask.line, p.ask.minLevel = true, "moment", 0
		ns.RefreshOptionsDisplay()
		local note = "who.askLineNote"
		if UI.RowShown(note) then fail(scenario, "the note is drawn with another set") end
		p.speech.presetChoice, p.speech.phrases = "incharacter", ns.PhraseSetText("incharacter")
		for line, want in pairs({ moment = true, may = true, mind = true, any = false, own = false }) do
			p.ask.line = line
			ns.RefreshOptionsDisplay()
			if UI.RowShown(note) ~= want then fail(scenario, ("with the choice %s the note is %s"):format(line, want and "away" or "drawn")) end
		end
		local box = UI.RowFor("who.askMinLevel").box
		if box:GetText() ~= ns.L["Anybody"] then fail(scenario, "no lowest level reads " .. tostring(box:GetText())) end
		if not (UI.Where("who.askNow").e.y > UI.Where("who.askInTowns").e.y) then
			fail(scenario, "Ask for my missing buffs now stands between the switch and its choices")
		end
	end)
end

-- ------------------------------------------------------------------ the strip
do
	local scenario = "third-page-hold: Show friendly nameplates is on the page once"
	with(scenario, "MAGE", "click", function(ns, UI)
		local p = ns.db.profile
		p.speech.enabled, p.sources.strangers = true, true
		ns.RefreshOptionsDisplay()
		if not UI.strip.plates:IsShown() then fail(scenario, "SKIPPED -- the strip has no button") return end
		if UI.RowShown("click.showPlates") then fail(scenario, "the card repeats the strip's button") end
		if not UI.RowShown("click.platesNote") then fail(scenario, "the note about being heard went with it") end
		-- An unlocked prompt has the strip say Lock it: the card's button is back.
		p.prompt.locked = false
		ns.RefreshOptionsDisplay()
		if not UI.strip.plates:IsShown() and not UI.RowShown("click.showPlates") then
			fail(scenario, "with Lock it on the strip there is no button at all")
		end
		p.prompt.locked = true
		-- Another line has the strip: a snooze.
		ns.StartSnooze(15)
		ns.RefreshOptionsDisplay()
		if UI.strip.plates:IsShown() or not UI.RowShown("click.showPlates") then
			fail(scenario, "with a snooze on the strip the card has no button")
		end
		ns.StopSnooze()
		p.sources.strangers = false
		ns.RefreshOptionsDisplay()
		if UI.strip.plates:IsShown() or not UI.RowShown("click.showPlates") then
			fail(scenario, "with nothing on the strip the card has no button")
		end
	end, { platesOff = true })
end

-- ------------------------------------------------------------------ low on mana
do
	local scenario = "third-page-hold: nothing is drawn under a mana floor that is off"
	with(scenario, "MAGE", "quiet", function(ns, UI)
		local f = ns.db.profile.filters
		for _, floor in ipairs({ 0, 30 }) do
			f.manaFloor = floor
			ns.RefreshOptionsDisplay()
			for _, path in ipairs({ "when.manaFloorKeeps", "when.manaNote" }) do
				if UI.RowShown(path) ~= (floor > 0) then
					fail(scenario, ("%s is %s with the floor at %d"):format(path, floor > 0 and "away" or "drawn", floor))
				end
			end
		end
		f.manaFloor = 0
		ns.RefreshOptionsDisplay()
		local hit
		for _, entry in ipairs(UI.SearchEntries()) do hit = hit or (entry.ref.via == "when.manaFloorKeeps" and entry.ref.path) end
		if hit ~= "when.manaFloor" then fail(scenario, "search opens " .. tostring(hit) .. " for what is still offered") end
	end)
end

-- ------------------------------------------------------------------ top-ups
do
	local scenario = "third-page-hold: a hunter's Top-ups has what moves his own, not a choice about people"
	with(scenario, "HUNTER", "self", function(ns, UI, B)
		if ns.caps.hasClassBuffs then fail(scenario, "SKIPPED -- this hunter has buffs for others") return end
		local f = ns.db.profile.filters
		if UI.RowShown("when.whenBuffed") then fail(scenario, "the choice about other people is drawn, and changes nothing") end
		for _, path in ipairs({ "when.refreshUnder", "when.refreshRaid" }) do
			if not UI.RowShown(path) then fail(scenario, path .. " is not drawn") end
		end
		if B.Text(B.Item("when.buffedHeader"), "name") ~= ns.L["Top-ups"] then fail(scenario, "the card is about topping people up") end
		-- His own not topped up by their switch: the choice decides again, so it is there.
		f.selfTopUp = false
		ns.RefreshOptionsDisplay()
		if not UI.RowShown("when.whenBuffed") then fail(scenario, "with Top up my own buffs off the choice that decides is away") end
		if UI.RowShown("when.refreshUnder") then fail(scenario, "how early is drawn with no top-ups at all") end
	end)
end

do
	local scenario = "third-page-hold: a hunter with My Buffs off has no Top-ups card at all"
	with(scenario, "HUNTER", "self", function(ns, UI, B)
		if ns.caps.hasClassBuffs then fail(scenario, "SKIPPED -- this hunter has buffs for others") return end
		local f, active = ns.db.profile.filters, ns.ModuleActive
		ns.ModuleActive = function(id) return id ~= "mybuffs" and active(id) end
		local ok, err = pcall(function()
			for _, own in ipairs({ true, false }) do
				f.selfTopUp, f.whenBuffed = own, "refresh"
				ns.RefreshOptionsDisplay()
				for _, path in ipairs({ "when.whenBuffed", "when.refreshUnder", "when.refreshRaid" }) do
					if UI.RowShown(path) then fail(scenario, ("%s is drawn with his top-ups %s"):format(path, own and "on" or "off")) end
				end
				if not UI.Hidden(B.Item("when.buffedHeader")) then fail(scenario, "the heading stands over nothing") end
			end
		end)
		ns.ModuleActive = active
		if not ok then error(err, 0) end
	end)
end

do
	local scenario = "third-page-hold: Top-ups and favours is read in one go, what counts before how long"
	-- Top-ups stand on Buffs I give, which has no parts.
	with(scenario, "MAGE", "who", function(_, UI)
		if UI.subbar.frame:IsShown() or #UI.SubsShown("who") > 0 then fail(scenario, "the page has a row of sub-divisions") end
		if not UI.RowShown("when.whenBuffed") then fail(scenario, "the choice about top-ups is not on it") end
	end)
	-- Favours are one fold on People, under the switch they belong to.
	with(scenario, "MAGE", "people", function(ns, UI)
		UI.State().open["people.favours"] = true
		ns.RefreshOptionsDisplay()
		local last = 0
		for _, path in ipairs({ "advanced.owedClassBuffsOnly", "advanced.repayCovered", "advanced.reciprocateWindow",
			"advanced.reachableOnly", "advanced.graceSeconds", "advanced.keepDebts" }) do
			local y = UI.RowShown(path) and UI.Where(path).e.y or -1
			if y <= last then fail(scenario, path .. " is out of its order") end
			last = y
		end
	end)
end

-- What you put on a weapon is topped up only in a group (Core.lua, OwnVerdict).
do
	local scenario = "third-page-hold: a weapon stone is said to wait until it is gone for somebody playing alone"
	with(scenario, "WARRIOR", "general", function(ns)
		ns.db.profile.sources.self = true
		local real = ns.KnownOwnFamilies
		local stone = { key = "thirdstone", enhance = true, spells = { { key = "thirdstone" } } }
		ns.KnownOwnFamilies = function() return { stone } end
		local known, seconds, name = ns.OwnSpellKnown, ns.OwnSeconds, ns.BuffName
		ns.OwnSpellKnown = function() return true end
		local lasts = 1800
		ns.OwnSeconds = function() return lasts end
		ns.BuffName = function(b) if b == stone.spells[1] then return "Third Stone" end return name(b) end
		local function said()
			for _, line in ipairs(ns.LeadLines()) do
				if line:find("Third Stone", 1, true) then return line end
			end
			return ""
		end
		local function never()
			for _, row in ipairs(ns.LeadRows()) do
				if row.name == "Third Stone" then return row.never == true end
			end
		end
		-- What Diagnostics' table says of it: how long it lasts, and when it is topped up.
		local function cells()
			ns.OpenOptions("diagnostics")
			ns.RefreshOptionsDisplay()
			local grid = ns.WindowUI.RowFor("diagnostics.diag")
			for i, d in ipairs(grid and grid.list or {}) do
				if d.name == "Third Stone" then
					return tostring(grid.pool[i].cells[4]:GetText()) .. " / " .. tostring(grid.pool[i].cells[5]:GetText())
				end
			end
			return "no row"
		end
		local ok, err = pcall(function()
			rawset(_G, "GetNumGroupMembers", function() return 0 end)
			if said():find("topped up at", 1, true) or not said():find("once it has worn off", 1, true) then
				fail(scenario, "alone, it reads " .. said())
			end
			if not never() then fail(scenario, "alone, the table gives a moment it is topped up at") end
			-- One nobody knows the length of (Blackfathom Mana Oil) waits as well.
			lasts = nil
			if said():find("topped up at", 1, true) or not said():find("length unknown", 1, true)
				or not said():find("once it has worn off", 1, true) then
				fail(scenario, "alone, with no known length, it reads " .. said())
			end
			if not never() then fail(scenario, "alone, with no known length, the table gives a moment it is topped up at") end
			local want = ns.L["Unknown"] .. " / " .. ns.L["Never"]
			if cells() ~= want then fail(scenario, "alone, with no known length, Diagnostics reads " .. cells()) end
			lasts = 1800
			rawset(_G, "GetNumGroupMembers", function() return 3 end)
			if not said():find("topped up at", 1, true) then fail(scenario, "in a group, it reads " .. said()) end
			if never() then fail(scenario, "in a group, the table says it is never topped up") end
		end)
		ns.KnownOwnFamilies, ns.OwnSpellKnown, ns.OwnSeconds, ns.BuffName = real, known, seconds, name
		if not ok then error(err, 0) end
	end)
end

-- ------------------------------------------------------------------ the rows themselves
do
	local scenario = "third-page-hold: a slider's label clears the row over it, and a greyed switch's reason its hairline"
	with(scenario, "MAGE", "quiet", function(ns, UI)
		local W = ns.WindowWidgets
		-- How far down a row puts one of its texts, asked as it is laid out.
		local function top(row, fs, width)
			local down
			local had = rawget(fs, "SetPoint")
			rawset(fs, "SetPoint", function(_, _, _, _, _, y) down = y end)
			row:Layout(width or row.width)
			rawset(fs, "SetPoint", had)
			return down
		end
		local row = UI.RowFor("when.manaFloor")
		-- In a column too narrow for the two side by side.
		local y = top(row, row.label, 200)
		if not (type(y) == "number" and y <= -8) then fail(scenario, "the slider's label starts " .. tostring(y) .. " down") end
		if row.fieldTop < 8 + W.TextHeight(row.label) then fail(scenario, "the slider's box runs into its label") end
		local p = ns.db.profile.prompt
		p.thankEmote, p.thankAsk = true, true
		ns.OpenOptions("click")
		ns.RefreshOptionsDisplay()
		row = UI.RowFor("click.thankDelay")
		if not (row.offNote and row.offNote:IsShown()) then fail(scenario, "SKIPPED -- the pause gives no reason") return end
		y = top(row, row.offNote)
		local clear = row.height + y - W.TextHeight(row.offNote)
		if clear < 6 then fail(scenario, "the reason ends " .. tostring(clear) .. " above the hairline") end
	end)
end
