-- Issue 162. The two editable boxes, the real macro and private previews.
local _, H = ...
local function session(label, body, playerClass)
	local scenario = "buff-tags: " .. label
	local race, random = UnitRace, math.random
	Mock.reset()
	Mock.class = playerClass or "MAGE"
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	Mock.unitClass = "PRIEST"
	Mock.nameplates = { "nameplate1" }
	local undo = H.strangers({ nameplate1 = { "Anna", "Aim" } })
	local ok, err = pcall(function()
		local ns = H.load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		local speech = ns.db.profile.speech
		speech.enabled, speech.onlyWhenReturning, speech.channel = true, false, "SAY"
		speech.presetChoice = "custom"
		local name = H.full("Anna Aim")
		local entry = { name = name, short = name, unit = "nameplate1", reason = "owed",
			class = "PRIEST", buff = ns.ResolveBuff(true), ranged = true }
		assert(entry.buff, "no known buff")
		body(ns, speech, entry)
		for _, e in ipairs(ns.errors or {}) do H.fail(scenario, e.where .. ": " .. tostring(e.err)) end
	end)
	UnitRace, math.random = race, random
	undo()
	Mock.reset()
	if not ok then H.fail(scenario, tostring(err)) end
end

local function same(actual, expected)
	assert(actual == expected, "got " .. tostring(actual) .. ", wanted " .. tostring(expected))
end

session("opt in and keep loose tokens", function(ns, sp, e)
	same(sp.buffTags, false)
	sp.phrases = "[note] Hello, {class}."
	same(ns.PickPhrase(e, 255), "/say [note] Hello, Priest.")
	local opt = H.findOption(ns.optionsTable, "buffTags")
	assert(opt and not opt.hidden(), "missing switch")
	ns.db.profile.menuView = "full"
	ns.OpenOptions("click")
	local UI = ns.WindowUI
	UI.Choose({ path = "click.buffTags", page = "click" })
	assert(UI.RowShown("click.buffTags"), "switch missing from Words")
	same(UI.RowFor("click.preset").value:GetText(), "Your lines")
	UI.RowFor("click.buffTags").hit:Click()
	ns.CloseOptions()
	same(sp.buffTags, true)
	same(ns.PickPhrase(e, 255), nil)
	sp.phrases = "[ BuFF ] for <name>, {Class}."
	same(ns.PickPhrase(e, 255), "/say " .. ns.EntrySpellName(e) .. " for " .. e.name .. ", Priest.")
	sp.phrases = "[name] has 100% of {BUFF}."
	same(ns.PickPhrase(e, 255), "/say " .. e.name .. " has 100% of " .. ns.EntrySpellName(e) .. ".")
	sp.phrases = "[name}, have [buff]."
	same(ns.PickPhrase(e, 255), "/say " .. e.name .. ", have " .. ns.EntrySpellName(e) .. ".")
	sp.phrases = "[Unfinished"
	same(ns.PickPhrase(e, 255), nil)
	sp.enabled = false
	assert(opt.hidden(), "visible without speech")
end)

session("literal alternatives and the outgoing spell", function(ns, sp, e)
	sp.buffTags = true
	e.groupCast = { spellName = "Greater Blessing of Might" }
	sp.phrases = " [ kings / MiGhT ] Strength, {class}!\n[Wisdom] No.\n[.*] No.\n[/] No.\n[Might] "
	same(ns.PickPhrase(e, 255), "/say Strength, priest!")
	e.groupCast.spellName = "Blessing of Kings"
	same(ns.PickPhrase(e, 255), "/say Strength, priest!")
	e.groupCast.spellName = "Blessing of Wisdom"
	same(ns.PickPhrase(e, 255), "/say No.")
	sp.phrases = "[intellect] Wrong.\n[wisdom] Now {buff}."
	same(ns.PickPhrase(e, 255), "/say Now Blessing of Wisdom.")
	e.groupCast.spellName = "BÉNÉDICTION"
	sp.phrases = "[béné] Oui."
	same(ns.PickPhrase(e, 255), "/say Oui.")
	sp.phrases = "[%%] No.\n[.*] No.\n[ ] No.\n[béné]"
	same(ns.PickPhrase(e, 255), nil)
end)

session("both boxes weight only lines that fit", function(ns, sp, e)
	sp.buffTags = true
	e.groupCast = { spellName = "Arcane Brilliance" }
	local lines = "Any.\nAny.\nAny.\nAny.\n[Brill] Good.\n[Intellect] No."
	for _, mixed in ipairs({ false, true }) do
		if mixed then
			sp.presetChoice, sp.phrases = "incharacter", ns.PhraseSetText("incharacter")
			sp.mixedShare, sp.mixedLines = "always", lines
		else
			sp.phrases = lines
		end
		math.random = function() return 1 end
		same(ns.PickPhrase(e, 10), "/say Good.")
		same(ns.PickPhrase(e, 9), "/say Any.")
		math.random = function(n) return n == 2 and 2 or 1 end
		same(ns.PickPhrase(e, 10), "/say Any.")
		sp.nameWho = "none"
		local hidden = "[brill] Well met, {name}."
		if mixed then sp.mixedLines = hidden else sp.phrases = hidden end
		same(ns.PickPhrase(e, 250), "/say Well met.")
	end
end)

session("read the right person once and handle hidden words", function(ns, sp, e)
	sp.buffTags = true
	local reads = 0
	UnitRace = function(unit)
		reads = reads + 1
		assert(unit == e.unit)
		return "Night Elf", "NightElf"
	end
	local row = "{Class} {class} {Race} {race}"
	sp.phrases = row .. "\n" .. row
	same(ns.PickPhrase(e, 255), "/say Priest priest Night Elf night elf")
	same(reads, 1)
	e.unit, e.class = "player", nil
	same(ns.PickPhrase(e, 255), "/say Friend friend Friend friend")
	same(reads, 1)
	e.unit = "nameplate1"
	UnitRace = function() return Mock.SECRET end
	sp.phrases = "[race] {Race}"
	same(ns.PickPhrase(e, 255), "/say friend Friend")
	UnitRace = function() error("withheld") end
	same(ns.PickPhrase(e, 255), "/say friend Friend")
	e.groupCast, e.reason = { spellName = "Party" }, "group"
	sp.phrases = "[party] {Class} {race}"
	same(ns.PickPhrase(e, 255), "/say Friends friends")
	e.groupCast.owed = { { name = e.name, unit = "nameplate1", class = "PRIEST" } }
	same(ns.PickPhrase(ns.LineSpeaker(e), 255), "/say Priest friend")
end)

session("a renamed spell re-arms its own line", function(ns, sp, e)
	sp.buffTags = true
	sp.phrases = "[First] First line.\n[Second] Second line."
	ns.db.profile.filters.requireInRange = false
	local info = ns.BuffInfo(e.buff)
	H.owe(ns, e.name)
	info.name = "First"
	ns.Prompt:InvalidateMacro()
	ns.addon:Tick()
	local function armed() return ns.Prompt:GetButton():GetAttribute("macrotext1") or "" end
	assert(armed():find("/say First line.", 1, true), armed())
	info.name = "Second"
	ns.addon:Tick()
	assert(armed():find("/say Second line.", 1, true), armed())
	local ran = tostring(H.pressButton(ns))
	assert(ran:find("/say Second line.", 1, true), "press lost the line: " .. ran)
end)

session("settings imports keep active wording and privacy", function(ns, sp)
	sp.enabled = false
	local plain = ns.ExportSettings()
	sp.enabled, sp.buffTags, sp.nameWho, sp.firstNameOnly, sp.mixedShare = true, true, "none", true, "always"
	sp.phrases = "[intellect] Safe, {class}."
	assert(ns.ImportSettings(plain))
	same(sp.buffTags, true)
	same(sp.mixedShare, "always")
	same(sp.nameWho, "none")
	same(sp.firstNameOnly, true)
	same(sp.phrases, "[intellect] Safe, {class}.")
	sp.enabled, ns.db.profile.prompt.thankWhisper = false, true
	assert(ns.ImportSettings(plain))
	same(sp.nameWho, "none")
	same(sp.firstNameOnly, true)
	same(sp.buffTags, false)
	ns.db.profile.prompt.thankWhisper = false
	ns.db.profile.sources.ask = true
	assert(ns.ImportSettings(plain))
	same(sp.firstNameOnly, true)
end)

session("private samples find another blessing and respect a pin", function(ns, sp)
	sp.buffTags = true
	local first = ns.ResolveBuff(true)
	local second
	for _, buff in ipairs(ns.CastableBuffs()) do
		if ns.BuffName(buff) ~= ns.BuffName(first) then second = buff break end
	end
	assert(second, "no second blessing")
	sp.phrases = "[" .. ns.BuffName(second) .. "] Go, {race}!"
	local function preview()
		local lines = {}
		local reply = ns.addon.Reply
		ns.addon.Reply = function(_, line) lines[#lines + 1] = line end
		H.findOption(ns.optionsTable, "roll").func()
		ns.addon.Reply = reply
		-- A learned Greater Blessing can match the same tag.
		assert(#lines >= 1 and #lines <= 3, "wrong number of previews")
		return table.concat(lines, "\n")
	end
	local said = preview()
	assert(said:find(ns.BuffName(second), 1, true) and said:find("Go, human!", 1, true), said)
	sp.mixedLines, sp.presetChoice, sp.phrases = sp.phrases, "incharacter", ns.PhraseSetText("incharacter")
	same(preview(), said)
	ns.db.profile.buff.choice = first.key
	assert(preview():find("Check your tags", 1, true), "preview ignored pin")
end, "PALADIN")

session("previews respect group switches", function(ns, sp, e)
	local db, info = ns.db.profile, ns.BuffInfo(e.buff)
	info.groupName = "Party blessing"
	sp.buffTags, sp.phrases = true, "[Party blessing] Together."
	db.sources.group, db.groupBuffs.use = true, true
	local function count() return #ns.BuffLineSamples("Anna", "MAGE", nil, 3) end
	same(count(), 1)
	db.sources.group = false
	same(count(), 0)
	db.sources.group = true
	db.buff.meOnly[e.buff.key] = true
	same(count(), 0)
end)
