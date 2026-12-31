-- Buffing: People, and Words, as the hall has them (Options/Window/WidgetsCards.lua,
-- WidgetsSpeech.lua, Options/Standing.lua): one control for a question, cards whose pictures
-- say what is set, a fold that says how it stands, and both pages whole in the author's window.
--
-- Every scenario name starts with "people-words:" so the mutations in
-- tests/mutations/people-words.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

local P = "people-words: "

-- opts: class, page, before(ns), known (every spell unless false).
local function with(scenario, opts, body)
	Mock.reset()
	FT.install()
	local ok, err = pcall(function()
		Mock.class = opts.class or "MAGE"
		Mock.screenWidth, Mock.screenHeight = 2100, 1400
		local ns = load(scenario)
		if not ns then return end
		if opts.known ~= false then Mock.knownSpells = setmetatable({}, { __index = function() return true end }) end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = "full"
		ns.db.profile.firstRun = "answered"
		if opts.before then opts.before(ns) end
		ns.OpenOptions(opts.page or "people")
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI, ns.WindowWidgets)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	Mock.inCombat = false
	FT.uninstall()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function press(b) b:GetScript("OnClick")(b, "LeftButton") end

-- The row of cards a setting is one of, and its card.
local function cards(UI, path)
	local row = UI.RowFor(path)
	return row, (row:PartOf(path))
end

-- Every value of the profile that differs between two copies, as paths.
local function flat(t, at, out)
	out, at = out or {}, at or ""
	for k, v in pairs(t) do
		if type(v) == "table" then flat(v, at .. tostring(k) .. ".", out) else out[at .. tostring(k)] = v end
	end
	return out
end
local function changed(a, b)
	local out = {}
	for k, v in pairs(b) do if a[k] ~= v then out[#out + 1] = k end end
	for k in pairs(a) do if b[k] == nil then out[#out + 1] = k end end
	table.sort(out)
	return table.concat(out, " ")
end

-- ------------------------------------------------------------ who gets it
do
	local scenario = P .. "who gets the buff is three cards, each writes its own switch, and nothing else on the page asks"
	with(scenario, {}, function(ns, UI)
		for path, field in pairs({ ["who.owed"] = "sources.owed", ["who.group"] = "sources.group", ["who.strangers"] = "sources.strangers" }) do
			local row, card = cards(UI, path)
			if not card or not card:IsShown() then fail(scenario, path .. " has no card") return end
			local was = flat(ns.db.profile)
			local on = card.on
			press(card)
			local did = changed(was, flat(ns.db.profile))
			if did ~= field then fail(scenario, path .. "'s card writes " .. did) end
			if card.on == on or card.cloth:IsShown() == on or card.plate:IsShown() ~= on then fail(scenario, path .. "'s card does not show its switch") end
			press(card)
			if #row.shown ~= 3 then fail(scenario, #row.shown .. " cards on People") end
		end
		for _, path in ipairs({ "general.quickWho", "general.quickWhoSummary", "general.quickVoice", "who.rightNowSkip" }) do
			if UI.Where(path) then fail(scenario, path .. " is still on a page") end
		end
		-- The names of what is gone lead to the cards.
		for words, path in pairs({ ["Offer my buff to"] = "who.owed", ["Everyone near me"] = "who.strangers", ["kept topped up"] = "who.group",
			["Quick choice for what I say"] = "click.thankEmote", ["A polite line, whispered"] = "click.channel" }) do
			local first = ns.WindowSearch.Find(words, UI.SearchEntries(), 8)
			local got
			for _, hit in ipairs(first) do if (hit.ref.via or hit.ref.path) == path then got = true end end
			if not got then fail(scenario, "a search for " .. words .. " does not lead to " .. path) end
		end
	end)
end

-- ------------------------------------------------------------ what a bubble says
do
	local scenario = P .. "the emote's bubble is the sentence of the emote in use, one of its own for each there is"
	with(scenario, { page = "click", before = function(ns) ns.db.profile.prompt.thankEmote = true end }, function(ns, UI)
		local seen = {}
		for _, token in ipairs(ns.THANK_EMOTES) do
			ns.db.profile.prompt.thankEmoteToken = token
			ns.RefreshOptionsDisplay()
			local _, card = cards(UI, "click.thankEmote")
			local text = card.text or ""
			if seen[text] then fail(scenario, token .. " says what " .. seen[text] .. " says: " .. text) end
			seen[text] = token
			if not text:find("Anna", 1, true) or text:find("[{}]") then fail(scenario, token .. "'s bubble says " .. text) end
			local drawn = false
			for _, fs in ipairs(card.art.kit.pool.words) do drawn = drawn or fs:IsShown() and fs:GetText() == text end
			if not drawn then fail(scenario, token .. "'s sentence is not on the card") end
			if #card.faces ~= 3 then fail(scenario, "an emote everybody near sees has " .. #card.faces .. " faces") end
		end
	end)
end

do
	local scenario = P .. "the line's bubbles are of the set chosen, or the player's own, and leave the name out where it is"
	with(scenario, { page = "click", before = function(ns) ns.db.profile.speech.enabled = true end }, function(ns, UI)
		local sp = ns.db.profile.speech
		local function said()
			ns.RefreshOptionsDisplay()
			local row = UI.RowFor("click.channel")
			if row.cards[1].text ~= row.cards[2].text then fail(scenario, "the two cards say two lines") end
			return row.cards[1].text
		end
		for _, key in ipairs({ "polite", "roleplay" }) do
			sp.presetChoice, sp.phrases = key, ns.PhraseSetText(key)
			local want = ns.Swap(ns.PHRASE_SETS[key].lines[1], "{name}", "Anna")
			if want:find("{", 1, true) == nil and said() ~= want then fail(scenario, key .. " says " .. tostring(said()) .. ", not " .. want) end
		end
		sp.phrases = "Mine for you, {name}.\nAnother."
		if said() ~= "Mine for you, Anna." then fail(scenario, "a line of the player's own reads " .. tostring(said())) end
		sp.nameWho = "none"
		if said() ~= "Mine for you." then fail(scenario, "with no name said it reads " .. tostring(said())) end
		-- The whispered thank-you: the player's own first line.
		sp.nameWho, sp.thankOwn = "all", "Bless you, {name}."
		ns.RefreshOptionsDisplay()
		local _, card = cards(UI, "click.thankWhisper")
		if card.text ~= "Bless you, Tomas." or #card.faces ~= 1 then fail(scenario, "the whispered thank-you reads " .. tostring(card.text)) end
	end)
end

-- ------------------------------------------------------------ out loud or whispered
do
	local scenario = P .. "each way to say the line is on one card, and the two cards are the one control of it"
	with(scenario, { page = "click", before = function(ns) ns.db.profile.speech.enabled = true end }, function(ns, UI)
		local sp = ns.db.profile.speech
		local row = UI.RowFor("click.channel")
		local aloud, whispered = row.cards[1], row.cards[2]
		for channel in pairs(ns.CHANNEL_COMMANDS) do
			sp.channel = channel
			ns.RefreshOptionsDisplay()
			local quiet = channel == "WHISPER"
			if aloud.on ~= not quiet or whispered.on ~= quiet then fail(scenario, channel .. " does not show on its card alone") end
			if not quiet and row.pick.value:GetText() ~= ns.WindowBind.Item("click.channel").def.values[channel] then
				fail(scenario, channel .. "'s card says " .. tostring(row.pick.value:GetText()))
			end
			if channel == "EMOTE" and not aloud.text:find("^" .. ns.WindowPictures.MyName()) then fail(scenario, "an emote does not start on who makes it: " .. aloud.text) end
		end
		if #whispered.faces ~= 1 or #aloud.faces < 2 then fail(scenario, "a whisper has " .. #whispered.faces .. " faces, a line out loud " .. #aloud.faces) end
		for _, v in ipairs(row.pick.values) do if v[1] == "WHISPER" then fail(scenario, "the field on Out loud offers the whisper too") end end
		if #row.pick.values ~= 5 then fail(scenario, #row.pick.values .. " ways out loud") end
		-- Back from a whisper it is the way it was last.
		sp.channel = "YELL"
		ns.RefreshOptionsDisplay()
		press(whispered)
		if sp.channel ~= "WHISPER" then fail(scenario, "Whispered writes " .. tostring(sp.channel)) end
		press(aloud)
		if sp.channel ~= "YELL" then fail(scenario, "Out loud writes " .. tostring(sp.channel)) end
		-- Off: the cards stay, without a chosen one and without an answer; the rows go.
		sp.enabled = false
		ns.RefreshOptionsDisplay()
		if not UI.RowShown("click.channel") or aloud.on or whispered.on or not aloud.art.grey then fail(scenario, "with the line off the cards do not stand there grey") end
		press(whispered)
		if sp.channel ~= "YELL" then fail(scenario, "a grey card still writes") end
		for _, path in ipairs({ "click.preset", "click.onlyWhenReturning", "click.lineEvery", "click.lineGrouped", "when.battleSpeak" }) do
			if UI.RowShown(path) then fail(scenario, path .. " stays with the line off") end
		end
		local part = UI.Where("click.channel").sec.offPart
		if not (part and part:IsShown() and part.says:GetText() == ns.L["Nothing is said when you buff somebody."]) then fail(scenario, "nothing says that nothing is said") end
		local first = UI.SwitchFor("click.channel")
		if not (first and first.path == "click.enabled") then fail(scenario, "the search does not send to the switch first") end
	end)
end

-- ------------------------------------------------------------ one change, one ribbon
do
	local scenario = P .. "a set chosen is one change and lines written are one, and a card's ribbon stands at its name"
	with(scenario, { page = "click", before = function(ns)
		ns.db.profile.speech.enabled, ns.db.profile.prompt.thankWhisper = true, true
	end }, function(ns, UI)
		local sp = ns.db.profile.speech
		local base = UI.PageChanges()
		sp.presetChoice, sp.phrases = "polite", ns.PhraseSetText("polite")
		ns.RefreshOptionsDisplay()
		if UI.PageChanges() ~= base + 1 then fail(scenario, "another line set counts as " .. UI.PageChanges() - base) end
		sp.phrases = "Mine."
		ns.RefreshOptionsDisplay()
		if UI.PageChanges() ~= base + 1 then fail(scenario, "lines written count as " .. UI.PageChanges() - base) end
		local row, card = cards(UI, "click.thankWhisper")
		local mark
		for _, part in ipairs(row.marks or {}) do if part.item.path == "click.thankWhisper" and part.mark:IsShown() then mark = part.mark end end
		if not mark then fail(scenario, "the changed card has no ribbon") return end
		local at = mark.points[1]
		local to, x, y = at[2], at[4], at[5]
		if to ~= card or not (x < -9) or y ~= card.nameY then fail(scenario, ("the ribbon stands at %s, %s of its card"):format(tostring(x), tostring(y))) end
	end)
end

-- ------------------------------------------------------------ how a fold stands
do
	local scenario = P .. "the finer points say how they stand, in the words of what is set"
	with(scenario, {}, function(ns, UI)
		local p, L = ns.db.profile, ns.L
		local function says(key)
			ns.RefreshOptionsDisplay()
			for _, sec in ipairs(UI.Model("people").sections) do
				if sec.key == key then
					if not sec.button:IsShown() or sec.button.summary:GetText() ~= sec.says then fail(scenario, key .. " draws " .. tostring(sec.button.summary:GetText())) end
					return sec.says
				end
			end
		end
		local f = p.filters
		f.skipPvP, f.requireInRange, f.minLevel = false, false, 1
		if says("people.skip") ~= L["Nobody"] then fail(scenario, "nobody skipped reads " .. says("people.skip")) end
		f.skipFighting, f.skipSameClass = true, true
		if says("people.skip") ~= "In a fight, and of my class" then fail(scenario, "two kinds read " .. says("people.skip")) end
		f.skipPvP, f.minLevel = true, 20
		if says("people.skip") ~= "In a fight, of my class and 2 more" then fail(scenario, "four kinds read " .. says("people.skip")) end
		if says("people.never") ~= L["Nobody yet"] then fail(scenario, "an empty list reads " .. says("people.never")) end
		ns.NeverOffer("Aldric Vale", true)
		if says("people.never") ~= L["1 person"] then fail(scenario, "one name reads " .. says("people.never")) end
		p.sources.owedClassBuffsOnly, p.timing.reciprocateWindow = true, 300
		if says("people.favours") ~= "Class buffs only, kept for 5 min" then fail(scenario, "favours read " .. says("people.favours")) end
		p.sources.owedClassBuffsOnly, p.timing.reciprocateWindow = false, 45
		if says("people.favours") ~= "Any buff, kept for 45 s" then fail(scenario, "favours read " .. says("people.favours")) end
		for _, key in ipairs({ "readyCheck", "revived", "self" }) do p.priority[key] = false end
		p.priority.target, p.priority.friends = true, false
		if says("people.first") ~= "My target" then fail(scenario, "first reads " .. says("people.first")) end
		p.priority.target = false
		if says("people.first") ~= L["In the order they turn up"] then fail(scenario, "nobody first reads " .. says("people.first")) end
	end)
end

do
	local scenario = P .. "my own words are the last row of the line's panel, and opened they have its width"
	with(scenario, { page = "click", before = function(ns) ns.db.profile.speech.enabled = true end }, function(ns, UI)
		H.tabs(ns)
		UI.SetWindowSize(1100, 720)
		UI.ShowPart("click", "click.line")
		local sec = UI.Where("click.phrases").sec
		local last = UI.Where("click.nameWho").e
		local b = sec.button
		if not (b:IsShown() and math.abs(b:GetWidth() - UI.PageWidth()) < 1 and sec.y >= last.y + last.h - 2) then
			fail(scenario, ("the fold stands at %s, the row over it ends at %s"):format(tostring(sec.y), tostring(last.y + last.h)))
		end
		if UI.RowShown("click.phrases") then fail(scenario, "the lines are drawn with the fold shut") end
		for _, tab in ipairs(UI.header.tabs.list) do
			if tab:IsShown() and tab.label:GetText() == ns.L["My own words"] then fail(scenario, "a row has a tab in the head") end
		end
		local sp = ns.db.profile.speech
		if b.summary:GetText() ~= ns.L["None yet"] then fail(scenario, "with no words of one's own it says " .. tostring(b.summary:GetText())) end
		sp.phrases = "One.\n\nTwo, {name}."
		ns.RefreshOptionsDisplay()
		if b.summary:GetText() ~= ns.L["%d lines"]:format(2) then fail(scenario, "with two lines it says " .. tostring(b.summary:GetText())) end
		sp.presetChoice, sp.phrases, sp.mixedLines = "incharacter", ns.PhraseSetText("incharacter"), "Mine."
		ns.RefreshOptionsDisplay()
		if b.summary:GetText() ~= ns.L["1 line"] then fail(scenario, "one mixed in reads " .. tostring(b.summary:GetText())) end
		press(b)
		local e = UI.Where("click.phrases").e
		if not UI.RowShown("click.phrases") or math.abs(e.row.frame:GetWidth() - UI.PageWidth() + 2 * UI.PANEL_PAD) > 1 or e.y < sec.y + b:GetHeight() then
			fail(scenario, "opened, its box is " .. tostring(e.row.frame:GetWidth()) .. " wide")
		end
		press(b)
		if e.row.frame:IsShown() then fail(scenario, "shut again, its box stays on the page") end
	end)
end

do
	local scenario = P .. "how a switch stands is said after its words"
	with(scenario, { known = false }, function(ns, UI)
		local row = UI.RowFor("who.groupBuffsUse")
		if not UI.RowShown("who.groupBuffsUse") then
			if ns.FindBuff("MAGE", "intellect").groupCast then fail(scenario, "SKIPPED -- no Use group buffs") end
			return
		end
		UI.SetWindowSize(1291, 1161)
		if not (row.howText and row.howText:IsShown() and row.howText:GetText() == ns.L["none learned yet"]) then fail(scenario, "nothing says that none is learned") return end
		local x = row.howText.points[1][4]
		if x < UI.TextWidth(row.label, 17) then fail(scenario, "it lies on the switch's own words") end
	end)
end

do
	local scenario = P .. "no word of a card's name is broken in two, and a bubble without spaces is broken where it must"
	with(scenario, { page = "click", before = function(ns) ns.db.profile.speech.enabled = true end }, function(ns, UI, W)
		UI.SetWindowSize(1100, 720)
		local card = UI.RowFor("click.channel").cards[1]
		card:Say("Chuchotementissime", "")
		card:Words(190)
		local _, size = card.name:GetFont()
		if card.name:GetText() ~= "Chuchotementissime" then fail(scenario, "the name reads " .. tostring(card.name:GetText())) end
		if size >= 15 or size < 11 then fail(scenario, "a long word is written " .. tostring(size) .. " high") end
		card:Say("Out loud", "")
		card:Words(190)
		_, size = card.name:GetFont()
		if size ~= 15 then fail(scenario, "a short name stays small, " .. tostring(size)) end
		for _, fs in ipairs(card.art.kit.pool.words) do
			if fs:IsShown() and not (fs._ft or {}).nonSpaceWrap then fail(scenario, "a line of Chinese is cut in its bubble") end
		end
	end)
end

-- ------------------------------------------------------------ both pages whole
do
	local scenario = P .. "both pages fit the author's window, the cards of a row one height and their pictures' words never small"
	local function Look(ns, UI, id)
		for _, size in ipairs({ { 1291, 1161 }, { 1100, 720 }, { 1700, 1000 } }) do
			H.tabs(ns)
			UI.SetWindowSize(size[1], size[2])
			ns.OpenOptions(id)
			ns.RefreshOptionsDisplay()
			if size[1] == 1291 and (UI.view.range or 0) > 0 then fail(scenario, id .. " scrolls in the author's window, by " .. UI.view.range) end
			if size[1] == 1291 and not UI.Model(id).fits then fail(scenario, id .. " does not stand in the author's window whole") end
			local high, tops = {}, {}
			for _, sec in ipairs(UI.Model(id).sections) do
				for _, e in ipairs(sec.entries) do
					if (e.kind == "cards" or e.kind == "voice") and e.row and e.row.frame:IsShown() then
						for _, card in ipairs(e.row.shown or e.row.cards) do
							local at = math.floor(e.y + 0.5)
							if not high[at] then tops[#tops + 1] = at end
							high[at] = high[at] or card:GetHeight()
							if math.abs(card:GetHeight() - high[at]) > 0.6 then
								fail(scenario, ("%s, %d wide: a card is %s high at %s, the first there %s"):format(id, size[1], card:GetHeight(), e.y, high[at]))
							end
							for _, fs in ipairs(card.art.kit.pool.words) do
								local _, px = fs:GetFont()
								if fs:IsShown() and px * card.art:GetScale() < 14.5 then fail(scenario, ("%s, %d wide: %s is %s high"):format(id, size[1], tostring(fs:GetText()), px)) end
							end
						end
					end
				end
			end
			-- On Words the cards of the two halves stand on one line, and asking has its own under them.
			if UI.Model(id).fits and #tops ~= (id == "click" and 2 or 1) then fail(scenario, ("%s, %d wide: its cards stand on %d lines"):format(id, size[1], #tops)) end
			if not next(high) then fail(scenario, "SKIPPED -- no cards on " .. id) end
		end
	end
	with(scenario, {}, function(ns, UI) Look(ns, UI, "people") end)
	with(scenario, { page = "click", before = function(ns)
		ns.db.profile.speech.enabled, ns.db.profile.prompt.thankEmote = true, true
	end }, function(ns, UI) Look(ns, UI, "click") end)
end
