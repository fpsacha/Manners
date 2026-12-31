-- Buffs I give and People looked at a third time: what each buff's own rows say
-- and when they are there, the note that said the Buff order card a second time,
-- the tabs named after what they hold, the never-offer list for a class with no
-- buff for anybody, and the list once it is long.
--
-- Called by scenarios.lua with the addon directory and its helpers. Every
-- scenario name starts with "third-page-give:" so a mutation can name one.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive
local optionText = H.optionText

local P = "third-page-give: "

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- One session as `class` with a page of the window open and everything put back.
-- `opts.known` is the spells learned, by id (all of them without it), and
-- `opts.before(ns)` runs ahead of the window.
local function window(scenario, class, page, opts, body)
	Mock.reset()
	Mock.setFlavour(opts.flavour or "vanilla")
	Mock.class = class
	local known
	if opts.known then
		known = {}
		for _, id in ipairs(opts.known) do known[id] = true end
	else
		known = setmetatable({}, { __index = function() return true end })
	end
	Mock.knownSpells = known
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = opts.view or "full"
		-- What is a buff's alone is folded into its row (Layout.lua, `opens`).
		for _, list in pairs(ns.BUFFS) do for _, buff in ipairs(list) do ns.WindowUI.State().open["sub:who.offer_" .. tostring(buff.key)] = true end end
		if opts.before then opts.before(ns) end
		ns.OpenOptions(page, true)
		ns.Prompt:ExitTest()
		ns.RefreshOptionsDisplay()
		if ns.WindowUI.page ~= page then
			fail(scenario, "SKIPPED -- no " .. page .. " page for " .. class)
		else
			body(ns, ns.WindowUI, known)
		end
		ns.Prompt:ExitTest()
		noErrors(scenario, ns)
		ns.CloseOptions()
		ns.Prompt:ExitTest()
	end)
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- The words on a row that is on screen, or nil.
local function label(UI, path)
	if not UI.RowShown(path) then return nil end
	local row = UI.RowFor(path)
	-- (A mage's is a card.)
	local card = row and row.cards and row:PartOf(path)
	if card then return tostring(card.name:GetText() or "") end
	return row and row.label and tostring(row.label:GetText() or "") or nil
end

-- A note's words as the window draws them, or nil while it is not there.
local function note(UI, path)
	if not UI.RowShown(path) then return nil end
	local row = UI.RowFor(path)
	return row and row.text and tostring(row.text:GetText() or "") or nil
end

-- The headings of the open page, in order.
local function tabs(UI)
	local out = {}
	for _, sec in ipairs(UI.Model(UI.page).sections) do
		if sec.visible and (sec.def.title or sec.headerItem) then out[#out + 1] = UI.Plain(UI.SectionText(sec)) end
	end
	return table.concat(out, ", ")
end

-- What the search would offer for a control, or nil when it finds nothing. One
-- behind a switch names that switch in ref.path, and itself in ref.via.
local function found(UI, path)
	for _, entry in ipairs(UI.SearchEntries()) do
		if entry.ref and (entry.ref.via or entry.ref.path) == path then return entry end
	end
	return nil
end

-- ================================================================ People

-- The switches about whom to skip once stood under "After a
-- right-click". The never-offer list is all a hunter has of them.
do
	local scenario = P .. "the part with the skip switches is called Players to skip"
	window(scenario, "PALADIN", "people", {}, function(_, UI)
		local bar = tabs(UI)
		if bar ~= "Who gets your buff, My party and raid, Passers-by, Players to skip, Never buff these people, Returning favours, Who comes first" then
			fail(scenario, "a paladin's parts read: " .. bar)
		end
	end)
	window(scenario, "HUNTER", "people", { before = function(ns) ns.db.profile.sources.ask = true end }, function(_, UI)
		local bar = tabs(UI)
		if not bar:find("Never buff these people", 1, true) then
			fail(scenario, "a hunter, with a never-offer list, has the parts: " .. bar)
		end
		UI.ShowPart("people", "people.never")
		if not UI.RowShown("who.neverAdd") then fail(scenario, "a hunter has no never-offer list") end
		if UI.RowShown("who.skipPvP") then fail(scenario, "a hunter is shown a skip switch nothing of his goes by") end
	end)
end

-- Somebody put on the list by a slip, with a shift-right-click on the prompt,
-- could be taken off it only in chat: the window had no list for a class with no
-- buff for anybody, whose resurrection, cures and asks all keep to it.
do
	local scenario = P .. "a class with no buff for others still has the never-offer list its prompt adds to"
	local NEVER = "who.neverAdd"
	window(scenario, "SHAMAN", "people", { flavour = "camelot", before = function(ns) ns.NeverOffer("Aldric Vale", true) end },
		function(ns, UI)
			if ns.HasClassBuffs and ns.HasClassBuffs() then fail(scenario, "SKIPPED -- a shaman has a buff for others here") return end
			UI.Reveal(NEVER)
			local row = UI.RowShown(NEVER) and UI.RowFor(NEVER) or nil
			if not row then
				fail(scenario, "a shaman who raises the dead has no list")
				return
			end
			if row.count ~= 1 then fail(scenario, "the list holds " .. tostring(row.count) .. " names, not the one put on it") return end
			row.lines[1].x:GetScript("OnClick")(row.lines[1].x, "LeftButton")
			if ns.IsNeverOffered("Aldric Vale") then fail(scenario, "the X does not take a name off") end
			-- And the skip rules a resurrection and a cure go by, not the others (in their fold).
			UI.State().open["people.skip"] = true
			UI.Refresh()
			for _, path in ipairs({ "who.skipPvP", "who.skipGuilds" }) do
				if not UI.RowShown(path) then fail(scenario, path .. " is not shown to a shaman, whose resurrection goes by it") end
			end
			for _, path in ipairs({ "who.skipSameClass", "who.minLevel", "who.group", "who.strangers" }) do
				if UI.RowShown(path) then fail(scenario, path .. " is shown to a class with no buff for others") end
			end
		end)
	-- A rogue's prompt holds asks alone, and only while asking is on.
	window(scenario, "ROGUE", "people", { before = function(ns) ns.db.profile.sources.ask = true end }, function(ns, UI)
		UI.Reveal(NEVER)
		if not UI.RowShown(NEVER) then fail(scenario, "a rogue who asks people has no list") end
		UI.State().open["people.skip"] = true
		UI.Refresh()
		if UI.RowShown("who.skipPvP") then fail(scenario, "a rogue is shown a skip rule nothing of his goes by") end
		ns.db.profile.sources.ask = false
		ns.RefreshOptionsDisplay()
		if UI.RowShown(NEVER) then fail(scenario, "a rogue with nothing to offer or ask is shown the list") end
	end)
end

-- A dead "Clear the list" beside an empty list, and a page five windows tall
-- once a guild was pasted in.
do
	local scenario = P .. "the never-offer list: no Clear while it is empty, and columns once it is long"
	window(scenario, "PALADIN", "people", {}, function(ns, UI)
		UI.Reveal("who.neverAdd")
		local row = UI.RowShown("who.neverAdd") and UI.RowFor("who.neverAdd") or nil
		if not (row and row.clear) then fail(scenario, "SKIPPED -- no list on People") return end
		if row.clear.frame:IsShown() then fail(scenario, "Clear the list stands beside an empty list") end
		local function fill(n)
			for i = 1, n do ns.NeverOffer("Name" .. string.char(96 + math.ceil(i / 26)) .. string.char(97 + (i - 1) % 26), true) end
			ns.RefreshOptionsDisplay()
			return row.list:GetHeight()
		end
		local eight = fill(8)
		if row.count ~= 8 then fail(scenario, "SKIPPED -- " .. tostring(row.count) .. " names on the list, not 8") return end
		if not row.clear.frame:IsShown() then fail(scenario, "Clear the list is not there with eight names") end
		if eight < 8 * 28 then fail(scenario, "eight names are not one under the other: " .. eight) end
		local sixty = fill(60)
		if row.count ~= 60 then fail(scenario, "SKIPPED -- " .. tostring(row.count) .. " names on the list, not 60") return end
		if sixty > 35 * 30 then fail(scenario, "sixty names take " .. sixty .. " units, one under the other") end
		-- No two names in one place, and none outside the box.
		local at = {}
		for i = 1, 60 do
			local at1 = row.lines[i].points[1]
			local x, y = at1[4], at1[5]
			local key = ("%d %d"):format(math.floor(x + 0.5), math.floor(y + 0.5))
			if at[key] then fail(scenario, "names " .. at[key] .. " and " .. i .. " are drawn on one another") break end
			at[key] = i
			if x + row.lines[i]:GetWidth() > row.list:GetWidth() + 0.5 or -y + 28 > row.list:GetHeight() + 0.5 then
				fail(scenario, "name " .. i .. " is drawn outside the box")
				break
			end
		end
	end)
end

-- Three seconds to thirty minutes on one short slider: one unit of it was five
-- seconds. It covers ten minutes, the box takes the rest, and nothing saved moves.
do
	local scenario = P .. "a right-click's length past the slider's end is shown and kept"
	window(scenario, "PALADIN", "people", { before = function(ns) ns.db.profile.timing.skipSeconds = 1500 end }, function(ns, UI)
		local row = UI.RowFor("advanced.skipSeconds")
		if not (row and row.box and row.slider) then fail(scenario, "SKIPPED -- no slider for a right-click's length") return end
		local _, top = row.slider:GetMinMaxValues()
		if top ~= 600 then fail(scenario, "the slider ends at " .. tostring(top) .. " seconds") end
		if row.box:GetText() ~= "25 min" then fail(scenario, "25 minutes saved read " .. tostring(row.box:GetText())) end
		if ns.db.profile.timing.skipSeconds ~= 1500 then
			fail(scenario, "opening the page made 1500 seconds " .. tostring(ns.db.profile.timing.skipSeconds))
		end
	end)
end

-- ================================================================ Buffs I give

-- Each row under a blessing said its name and drew its icon again: the words
-- started at two places, neither under the other.
do
	local scenario = P .. "a row under a buff says neither the buff's name nor its icon again"
	window(scenario, "PALADIN", "who", {}, function(ns, UI)
		for path, want in pairs({
			["who.me_wisdom"] = "Offer it to",
			["who.relevantOnly"] = "Only to players with mana",
			["who.skipCasters"] = "Not to mages, warlocks and priests",
		}) do
			local got = label(UI, path)
			if got ~= want then fail(scenario, path .. " reads " .. tostring(got) .. ", not " .. want) end
			local row = UI.RowFor(path)
			if row and row.icon and row.icon.IsShown and row.icon:IsShown() then fail(scenario, path .. " draws the buff's icon again") end
		end
		-- Found by the buff's name all the same.
		local entry = found(UI, "who.relevantOnly")
		if not (entry and tostring(entry.label):find(ns.BuffName(ns.FindBuff("PALADIN", "wisdom")), 1, true)) then
			fail(scenario, "the search does not name the blessing of Only to players with mana")
		end
	end)
	-- A mage's one buff has no row of its own over it: the whole name stays.
	window(scenario, "MAGE", "who", {}, function(_, UI)
		local got = label(UI, "who.relevantOnly")
		if not (got and got:find("Arcane Intellect", 1, true)) then
			fail(scenario, "a mage's switch reads " .. tostring(got) .. ", with no spell named")
		end
	end)
end

-- Wisdom off, and "Only give Blessing of Wisdom to players with mana" bright and
-- on under it: the page read as if it were still being given out.
do
	local scenario = P .. "a buff's own rule goes with it when it is off or not learned"
	local RULES = { { "who.relevantOnly", "wisdom", "might" }, { "who.skipCasters", "might", "wisdom" } }
	window(scenario, "PALADIN", "who", {}, function(ns, UI)
		local buff = ns.db.profile.buff
		for _, rule in ipairs(RULES) do
			local path, key, other = rule[1], rule[2], rule[3]
			if not UI.RowShown(path) then fail(scenario, path .. " is not there with its blessing on") end
			local was = { relevant = ns.db.profile.filters.relevantOnly, casters = buff.skipCasters }
			buff.skip[key] = true
			ns.RefreshOptionsDisplay()
			if UI.RowShown(path) then fail(scenario, path .. " stays under a blessing that is off") end
			-- Found all the same, behind the blessing's own switch.
			local entry = found(UI, path)
			if not (entry and entry.ref.path == "who.offer_" .. key) then
				fail(scenario, "the search does not lead to " .. path .. " through its blessing's switch")
			end
			buff.skip[key] = nil
			ns.RefreshOptionsDisplay()
			if not UI.RowShown(path) then fail(scenario, path .. " does not come back with its blessing") end
			if ns.db.profile.filters.relevantOnly ~= was.relevant or buff.skipCasters ~= was.casters then
				fail(scenario, "switching a blessing off and on changed its rule")
			end
			-- With one spell pinned, only that spell's rule.
			buff.choice = other
			ns.RefreshOptionsDisplay()
			if UI.RowShown(path) then fail(scenario, path .. " stays with another blessing pinned") end
			buff.choice = key
			ns.RefreshOptionsDisplay()
			if not UI.RowShown(path) then fail(scenario, path .. " is gone with its own blessing pinned") end
			buff.choice = "auto"
			ns.RefreshOptionsDisplay()
		end
	end)
	-- Neither learned: neither rule, and the search does not promise what the
	-- greyed switch cannot give.
	window(scenario, "PALADIN", "who", { known = { 20217 } }, function(ns, UI)
		for _, rule in ipairs(RULES) do
			ns.db.profile.buff.skip[rule[2]] = true
			if UI.RowShown(rule[1]) then fail(scenario, rule[1] .. " is shown with its blessing not learned") end
			if found(UI, rule[1]) then fail(scenario, "the search offers " .. rule[1] .. " behind a switch that is greyed") end
		end
	end)
end

-- "Your blessings replace one another, so Automatic gives only the first of
-- Blessing of Might that suits them", on every new paladin's page.
do
	local scenario = P .. "one buff learned is said as one buff"
	window(scenario, "PALADIN", "who", { known = { 19740 } }, function(_, UI)
		local text = note(UI, "who.autoNote") or ""
		if text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") ~= "You offer Blessing of Might." then
			fail(scenario, "a paladin who knows Might alone reads: " .. text)
		end
	end)
	-- With a buff for one target beside it, the blessing is still one.
	window(scenario, "PALADIN", "who", { flavour = "mists", known = { 20217, 53563 }, view = "simple" }, function(ns, UI)
		local beacon = ns.FindBuff("PALADIN", "beacon")
		if not (beacon and ns.IsBuffKnown(beacon)) then fail(scenario, "SKIPPED -- no Beacon of Light learned") return end
		local text = note(UI, "who.autoNote") or ""
		if text:find("the first of", 1, true) or not text:find("You offer", 1, true) then
			fail(scenario, "one blessing and Beacon of Light read: " .. text)
		end
	end)
end

-- The same list in words over the list with its numbers and arrows.
do
	local scenario = P .. "the note under the switches leaves the order to the Buff order card"
	-- Without Beacon of Light, which has a line of its own.
	window(scenario, "PALADIN", "who", { known = { 19742, 19740, 20217 } }, function(ns, UI)
		if not UI.RowShown("who.orderPick") then fail(scenario, "SKIPPED -- no Buff order card") return end
		if UI.RowShown("who.autoNote") then
			fail(scenario, "the note says the order the card shows: " .. tostring(note(UI, "who.autoNote")))
		end
		-- What no list can say is still said.
		ns.db.profile.filters.whenBuffed = "always"
		ns.RefreshOptionsDisplay()
		if not (note(UI, "who.autoNote") or ""):find("it can replace one of yours", 1, true) then
			fail(scenario, "Always offer's warning is gone")
		end
	end)
	-- The simple view has no such card.
	window(scenario, "PRIEST", "who", { view = "simple" }, function(_, UI)
		local text = note(UI, "who.autoNote") or ""
		if not text:find("Automatic may offer, in this order:", 1, true) then
			fail(scenario, "the simple view does not say the order: " .. text)
		end
	end)
end

do
	local scenario = P .. "A blessing for each class is not said twice, one line apart"
	window(scenario, "PALADIN", "who", {}, function(ns, UI)
		local item = H.findOption(ns.optionsTable, "classNote")
		local text = note(UI, "who.classNote") or ""
		if text == "" then fail(scenario, "SKIPPED -- no note over the two dropdowns") return end
		if text:find("A blessing for each class", 1, true) then fail(scenario, "the card's title opens its first line: " .. text) end
		-- The game's own settings panel has no card: there the note brings the title.
		ns.CloseOptions()
		if not optionText(item.name):find("A blessing for each class", 1, true) then
			fail(scenario, "with the window shut the note has no title")
		end
		ns.OpenOptions("who", true)
	end)
end

-- Four switches at one level, the last three greyed with the shout off.
do
	local scenario = P .. "a warrior's reminders stand under Battle Shout and go with it"
	local ROWS = { "who.shoutMelee", "who.shoutCombatInstances", "who.shoutOffFight" }
	-- On a client with one shout; with a second, the third switch is about both.
	window(scenario, "WARRIOR", "who", { flavour = "camelot" }, function(ns, UI)
		for _, path in ipairs(ROWS) do
			if not UI.RowShown(path) then fail(scenario, path .. " is not there with the shout on") end
			local w = UI.Where(path)
			if not (w and w.e.parent and w.e.parent.path == "who.offer_battleshout") then
				fail(scenario, path .. " is not under Battle Shout")
			end
		end
		-- Greyed by the one above it, it says so.
		ns.db.profile.buff.shoutCombatInstances = true
		ns.RefreshOptionsDisplay()
		local row = UI.RowFor("who.shoutOffFight")
		if not (row and row.off and tostring(ns.WindowWidgets.OffNote(row)):find("Only in a fight in a dungeon or raid", 1, true)) then
			fail(scenario, "Take my shout off the prompt is greyed without a word")
		end
		ns.db.profile.buff.skip.battleshout = true
		ns.RefreshOptionsDisplay()
		for _, path in ipairs(ROWS) do
			if UI.RowShown(path) then fail(scenario, path .. " stays on the page with the shout off") end
		end
	end)
end

-- "Only when it has at least this long left" hung under Cures before everything
-- else, as if it were that switch's own; with nothing cured both stood greyed.
do
	local scenario = P .. "what is about every cure stands under none of them, and only while there is one"
	local ROWS = { "who.cureSeconds", "who.curesFirst" }
	window(scenario, "DRUID", "who", {}, function(ns, UI)
		UI.State().open["who.beyond"] = true
		ns.RefreshOptionsDisplay()
		if not UI.RowShown("who.cures") then fail(scenario, "SKIPPED -- no cures for a druid") return end
		for _, path in ipairs(ROWS) do
			if UI.RowShown(path) then fail(scenario, path .. " is shown with nobody cured") end
			local entry = found(UI, path)
			if not (entry and entry.ref.path == "who.cures") then
				fail(scenario, "the search does not lead to " .. path .. " through Cure my party and raid")
			end
		end
		ns.db.profile.sources.curesSelf = true
		ns.RefreshOptionsDisplay()
		for _, path in ipairs(ROWS) do
			if not UI.RowShown(path) then fail(scenario, path .. " is not shown with somebody cured") end
			local w = UI.Where(path)
			if w and w.e.parent then fail(scenario, path .. " stands under " .. tostring(w.e.parent.path)) end
		end
	end)
	window(scenario, "WARRIOR", "who", {}, function(_, UI)
		for _, path in ipairs(ROWS) do
			if found(UI, path) then fail(scenario, "the search offers a warrior " .. path) end
		end
	end)
end

-- Two sliders and a switch over a spell not learned yet, and the reason last.
do
	local scenario = P .. "Group buffs is one switch and one line until a group version is learned"
	local ROWS = { "who.groupBuffsAtLeast", "who.groupBuffsLowStock", "who.groupBuffsRestNote" }
	window(scenario, "PALADIN", "people", { known = { 19740 } }, function(ns, UI, known)
		if not UI.RowShown("who.groupBuffsUse") then fail(scenario, "SKIPPED -- no Group buffs for a paladin") return end
		for _, path in ipairs(ROWS) do
			if UI.RowShown(path) then fail(scenario, path .. " is shown with no group version learned") end
		end
		-- Said after the switch's own words, or under them; and in no line of its own.
		local use = UI.RowFor("who.groupBuffsUse")
		if use.how ~= ns.L["none learned yet"] or not (use.howText and use.howText:IsShown() or use.offNote and use.offNote:IsShown()) then
			fail(scenario, "nothing says why: " .. tostring(use.how))
		end
		known[25782] = true
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.RefreshOptionsDisplay()
		for _, path in ipairs(ROWS) do
			if not UI.RowShown(path) then fail(scenario, path .. " is not shown with Greater Blessing of Might learned") end
		end
		if use.how == ns.L["none learned yet"] then fail(scenario, "learned, and the switch still says none is") end
	end)
end

-- "Not learned" was read off what is offered: every Prayer known and Fortitude
-- switched off, and the page said none was learned and took its settings away.
do
	local scenario = P .. "a group version learned is not called unlearned with its buff off"
	local ROWS = { "who.groupBuffsAtLeast", "who.groupBuffsLowStock", "who.groupBuffsRestNote" }
	for _, flavour in ipairs({ "vanilla", "tbc", "camelot" }) do
		window(scenario, "PRIEST", "people", { flavour = flavour }, function(ns, UI)
			local use = UI.RowFor("who.groupBuffsUse")
			if not use.how then fail(scenario, "SKIPPED -- no word about the candles on " .. flavour) return end
			for _, buff in ipairs(ns.GetClassBuffs("PRIEST")) do ns.db.profile.buff.skip[buff.key] = true end
			ns.RefreshOptionsDisplay()
			for _, path in ipairs(ROWS) do
				if not UI.RowShown(path) then fail(scenario, path .. " is gone on " .. flavour .. " with the buffs off") end
			end
			-- No candle is about to be used, so nothing to say, and no empty row.
			if use.how then fail(scenario, "with the buffs off on " .. flavour .. ", the switch says: |" .. tostring(use.how) .. "|") end
		end)
	end
end

-- A chat line sent the player to "Only give Blessing of Wisdom to players with
-- mana" and to "Offer to", and no row on the page was called either.
do
	local scenario = P .. "a chat line names a row as the window shows it"
	local named = {}
	for _, class in ipairs({ "PALADIN", "PRIEST", "MAGE", "DRUID" }) do
		for _, flavour in ipairs({ "vanilla", "tbc", "mists", "camelot", "mainline" }) do
			window(scenario, class, "who", { flavour = flavour }, function(ns, UI)
				local row = label(UI, "who.relevantOnly")
				if not row then return end
				named[row] = true
				local said = ns.RelevantOnlyLabel()
				if said ~= row then
					fail(scenario, ("%s on %s: the line says |%s|, the row |%s|"):format(class, flavour, said, row))
				end
			end)
		end
	end
	if not named["Only to players with mana"] then fail(scenario, "SKIPPED -- no class has the short row") end
	window(scenario, "PALADIN", "who", {}, function(ns, UI)
		local row = '"' .. tostring(label(UI, "who.me_wisdom")) .. '"'
		for _, key in ipairs({ "LETGO_HELD", "TIP_LETGO_HELD" }) do
			local text = ns.Ledger.TEXT[key]
			if not text then fail(scenario, "SKIPPED -- the ledger has no " .. key)
			elseif not text:find(row, 1, true) then fail(scenario, "the ledger says " .. text .. ", the row " .. row) end
		end
	end)
end

-- "Oath of Light (your group only) (not learned)", the brackets brighter than
-- the name on a row that is meant to step back.
do
	local scenario = P .. "a greyed row is all one colour, with one bracket after the name"
	window(scenario, "PALADIN", "who", { known = { 20217 } }, function(ns, UI)
		local got = label(UI, "who.offer_wisdom")
		if got ~= ns.BuffName(ns.FindBuff("PALADIN", "wisdom")) .. " (not learned)" then
			fail(scenario, "a blessing not learned reads " .. tostring(got))
		end
		local row = UI.RowFor("who.orderPick")
		local lines = 0
		for _, line in ipairs(row and row.lines or {}) do
			local text = line:IsShown() and tostring(line.text:GetText() or "") or ""
			if text:find("(not learned)", 1, true) then
				lines = lines + 1
				if text:find("|c", 1, true) then fail(scenario, "a line of the order keeps a colour of its own: " .. text) end
			end
		end
		if lines == 0 then fail(scenario, "SKIPPED -- no buff not learned in the order") end
	end)
end

-- The two lines of Offer it to that matter only while they are true.
do
	local scenario = P .. "Offer it to speaks of asking in chat only while chat is read"
	window(scenario, "PALADIN", "who", {}, function(ns)
		local ASK = "asks for it by name in chat still gets it"
		local item = H.findOption(ns.optionsTable, "me_wisdom")
		if not item then fail(scenario, "SKIPPED -- no Offer it to under Wisdom") return end
		ns.db.profile.sources.asked = false
		if optionText(item.desc):find(ASK, 1, true) then fail(scenario, "it is said with nobody listened to") end
		ns.db.profile.sources.asked = true
		if not optionText(item.desc):find(ASK, 1, true) then fail(scenario, "it is not said with chat read") end
	end)
end
