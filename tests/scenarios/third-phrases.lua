-- The third pass over the spoken lines (December 2026): what a line may claim
-- when it is said, and to whom.
--
-- - The whispered thank-you to somebody you can't buff back gives nothing, and
--   said "Here's yours!" and "All square" one time in five (Phrases.lua,
--   RP.BACK; Speech.lua, ns.ThankWhisper).
-- - A shaman spoke of storms over a shield of earth, a warrior thanked for his
--   mana, a priest was told to swing harder, an Earthen thanked his mother.
-- - The Polite set thanked strangers who had given nothing, and six Azeroth
--   lines spoke of no gift at all; both are rewritten, and a box filled with the
--   old lines has to follow.
-- - [name] and {Name} went out as typed, though the ask's own words read them.
-- - A whisper asked one person whether "any Mage here" could spare a spell.
-- - A thank-you to somebody unseen could come out as "needs a hug!".
--
-- How often two people have met is rp.lua's "rp: meeting the same person again".
--
-- Every scenario name starts with "third-phrases:" so the mutations in
-- tests/mutations/third-phrases.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive
local findOption, strangers, freshPrompt, primeAuras, favourFrom =
	H.findOption, H.strangers, H.freshPrompt, H.primeAuras, H.favourFrom

local TOUCHED = { "UnitRace", "IsInInstance", "IsResting", "GetGameTime", "DoEmote",
	"SendChatMessage", "C_ChatInfo" }
local original = {}
for _, name in ipairs(TOUCHED) do original[name] = rawget(_G, name) end
local realRandom = math.random

-- The golden-ratio counter rp.lua uses: every line of a pool comes up in turn.
local function counting()
	local rolls = 0
	math.random = function(n)
		rolls = rolls + 1
		if not n then return (rolls * 0.6180339887498949) % 1 end
		return ((rolls - 1) % n) + 1
	end
end

-- One session: opts.flavour, class, race and locale, then body(ns), and
-- everything put back whether it finished or threw.
local function with(scenario, opts, body)
	Mock.reset()
	if opts.flavour then Mock.setFlavour(opts.flavour) end
	if opts.class then Mock.class = opts.class end
	if opts.locale then Mock.locale = opts.locale end
	if opts.race then
		rawset(_G, "UnitRace", function(unit)
			if unit == "player" then return opts.race, opts.race, 1 end
			return nil
		end)
	end
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		ns.Prompt:ExitTest()
		local speech = ns.db.profile.speech
		speech.enabled, speech.onlyWhenReturning, speech.channel = true, false, "SAY"
		body(ns, speech)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	math.random = realRandom
	for _, name in ipairs(TOUCHED) do rawset(_G, name, original[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- In character through its own pick, `n` times: the lines as written that came
-- up, as a set. The memory of lines said lately is not fed, so every line that
-- may be said comes up.
local function heard(ns, entry, n)
	counting()
	local out = {}
	for _ = 1, n or 400 do
		local _, written = ns.InCharacter.Pick(entry, "say", 250)
		if written then out[written] = true end
	end
	return out
end

-- Every string under `tbl`, as a set.
local function strings(tbl, out)
	out = out or {}
	for _, value in pairs(tbl) do
		if type(value) == "table" then strings(value, out) elseif type(value) == "string" then out[value] = true end
	end
	return out
end

local function some(set, marked)
	for text in pairs(set) do if marked[text] then return text end end
	return nil
end

-- ------------------------------------------------------- nothing given back
for _, race in ipairs({ "Orc", "Troll", "Scourge", "Human", "Gnome", "Goblin", "Haranir" }) do
	local scenario = "third-phrases: a whispered thank-you never says something is given back (" .. race .. ")"
	with(scenario, { class = "ROGUE", race = race == "Haranir" and "Harronir" or race }, function(ns)
		local RP = ns.InCharacter
		-- A city at night, and an old friend: the pools of the moment are all
		-- lines said over a gift, so none of them joins either.
		rawset(_G, "IsInInstance", function() return false, "none" end)
		rawset(_G, "IsResting", function() return true end)
		rawset(_G, "GetGameTime", function() return 23, 0 end)
		for _ = 1, 5 do
			RP.Heard("Received", { name = "Anna Aim", key = 10938 }, true)
			Mock.now = Mock.now + 600
		end
		local wrong = strings({ RP.HISTORY, RP.PLACE, RP.TIME, RP.TARGET, RP.KIN })
		for text in pairs(RP.BACK) do wrong[text] = true end
		local written = {}
		local remember = RP.Remember
		RP.Remember = function(text) written[#written + 1] = text end
		rawset(_G, "C_ChatInfo", nil)
		rawset(_G, "SendChatMessage", function() end)
		counting()
		local sent = 0
		for _ = 1, 400 do
			if ns.ThankWhisper({ name = "Anna Aim", key = 10938, class = "PRIEST" }, nil) then sent = sent + 1 end
		end
		RP.Remember = remember
		if sent == 0 then
			-- Without a token the bare name needs the client's word on the realm.
			fail(scenario, "SKIPPED -- no whisper went")
			return
		end
		local bad, kinds = {}, {}
		for _, text in ipairs(written) do
			if wrong[text] and not bad[text] then
				bad[text] = true
				bad[#bad + 1] = text
			end
			kinds[text] = true
		end
		if #bad > 0 then fail(scenario, #bad .. " line(s) that claim a gift went, such as: " .. bad[1]) end
		local n = 0
		for _ in pairs(kinds) do n = n + 1 end
		if n < 12 then fail(scenario, "only " .. n .. " different lines are left to say") end
	end)
end

do
	local scenario = "third-phrases: a press that returns a buff may say so"
	with(scenario, { class = "MAGE", race = "Orc" }, function(ns)
		local entry = { name = "Bram", short = "Bram", reason = "owed", buff = ns.FindBuff("MAGE", "intellect") }
		if not some(heard(ns, entry), ns.InCharacter.BACK) then
			fail(scenario, "no line about giving back came up when something is given back")
		end
	end)
end

do
	-- Enough left to say in every pool of thanks a whisper draws from.
	local scenario = "third-phrases: every people keeps thanks that claim no gift"
	with(scenario, {}, function(ns)
		local RP = ns.InCharacter
		local function plain(pool, what)
			local n = 0
			for _, text in ipairs(pool or {}) do
				if not RP.BACK[text] and not text:find("{buff}", 1, true) then n = n + 1 end
			end
			if pool and n < RP.SPREAD then fail(scenario, ("%s has %d"):format(what, n)) end
		end
		for family, pools in pairs(RP.RACE) do plain(pools.thanks, family) end
		for side, pools in pairs(RP.FACTION) do plain(pools.thanks, side) end
		for class, pools in pairs(RP.CLASS) do plain(pools.thanks, class) end
		plain(RP.GENERAL.thanks, "the general pool")
	end)
end

-- ------------------------------------------------------------ marked lines
do
	local scenario = "third-phrases: a gift refused and given again at once is one meeting"
	with(scenario, {}, function(ns)
		local RP = ns.InCharacter
		local A = { name = "Ada Aim" }
		RP.Heard("Settled", A.name, nil)
		RP.Heard("Refused", A.name, GetTime())
		RP.Heard("Settled", A.name, nil)
		Mock.now = Mock.now + 600
		if RP.Familiar(A, "offer") ~= "again" then
			fail(scenario, "the gift that went through reads as " .. tostring(RP.Familiar(A, "offer")))
		end
	end)
end

do
	local scenario = "third-phrases: a shaman speaks of storms over Skyfury alone"
	local function storms(ns)
		local out = {}
		for text, key in pairs(ns.InCharacter.ABOUT) do if key == "skyfury" then out[text] = true end end
		return out
	end
	for _, kind in ipairs({ "asked", "nearby" }) do
		with(scenario, { flavour = "mists", class = "SHAMAN", race = "Orc" }, function(ns)
			local entry = { name = "Bram", short = "Bram", reason = kind, class = "SHAMAN",
				buff = { key = "earthshieldtank", ranks = { 974 } } }
			local got = heard(ns, entry)
			local bad = some(got, storms(ns))
			if bad then fail(scenario, "over a shield of earth: " .. bad) end
			for text in pairs(got) do
				local low = text:lower():gsub("stormwind", "")
				if low:find("storm", 1, true) or low:find("fury", 1, true) then
					fail(scenario, "over a shield of earth: " .. text)
				end
			end
			if not some(got, strings({ ns.InCharacter.CLASS.SHAMAN })) then
				fail(scenario, "no shaman's line is left for a shield of earth")
			end
		end)
		with(scenario, { flavour = "mainline", class = "SHAMAN", race = "Orc" }, function(ns)
			local entry = { name = "Bram", short = "Bram", reason = kind, class = "SHAMAN",
				buff = { key = "skyfury", ranks = { 462854 } } }
			if not some(heard(ns, entry), storms(ns)) then fail(scenario, "no storm over Skyfury") end
		end)
	end
end

do
	local scenario = "third-phrases: somebody without mana never thanks for it"
	local function thanks(class, key)
		local entry = { name = "Bram", short = "Bram", reason = "owed", gift = "Divine Spirit", giftKey = key }
		local got
		with(scenario, { class = class, race = "Orc" }, function(ns)
			-- The gift's own lines alone, whatever else the moment calls for.
			entry.lean = "trade"
			got = some(heard(ns, entry), ns.InCharacter.MANA)
		end)
		return got
	end
	for _, key in ipairs({ "spirit", "wisdom", "intellect" }) do
		local bad = thanks("WARRIOR", key)
		if bad then fail(scenario, "a warrior said: " .. bad) end
		if not thanks("MAGE", key) then fail(scenario, "a mage never mentions his mana after " .. key) end
	end
end

do
	local scenario = "third-phrases: nobody who casts is told to swing"
	with(scenario, { flavour = "mists", class = "PALADIN", race = "Human" }, function(ns)
		local RP = ns.InCharacter
		local function said(class)
			return some(heard(ns, { name = "Bram", short = "Bram", reason = "nearby", class = class, lean = "spell",
				buff = { key = "might", ranks = { 19740 } } }), RP.SWING)
		end
		for _, class in ipairs({ "PRIEST", "MAGE", "WARLOCK" }) do
			local bad = said(class)
			if bad then fail(scenario, "a " .. class .. " heard: " .. bad) end
		end
		if not said("WARRIOR") then fail(scenario, "a warrior never hears one") end
		if not said(nil) then fail(scenario, "somebody whose class is not known never hears one") end
	end)
end

do
	local scenario = "third-phrases: an allied race leaves out its parent people's life story"
	for _, race in ipairs({ "ZandalariTroll", "MagharOrc", "EarthenDwarf", "DarkIronDwarf", "Mechagnome",
		"KulTiran", "LightforgedDraenei", "HighmountainTauren" }) do
		with(scenario, { class = "MAGE", race = race }, function(ns)
			local RP = ns.InCharacter
			local never, lines = RP.NOT_SAID_BY[race], strings(RP.RACE[RP.FAMILY[race]])
			if not never then fail(scenario, race .. " leaves nothing out") return end
			for text in pairs(never) do
				if not lines[text] then fail(scenario, ("%s leaves out a line its people has not got: %s"):format(race, text)) end
			end
			for _, reason in ipairs({ "owed", "asked", "nearby", "group" }) do
				local entry = { name = "Bram", short = "Bram", reason = reason, buff = ns.FindBuff("MAGE", "intellect"),
					lean = "race" }
				local bad = some(heard(ns, entry), never)
				if bad then fail(scenario, race .. " said: " .. bad) end
			end
		end)
	end
	-- The parent people still tells it.
	with(scenario, { class = "MAGE", race = "Troll" }, function(ns)
		local entry = { name = "Bram", short = "Bram", reason = "nearby", buff = ns.FindBuff("MAGE", "intellect"),
			lean = "race" }
		if not some(heard(ns, entry), ns.InCharacter.NOT_SAID_BY.ZandalariTroll) then
			fail(scenario, "a Darkspear troll does not tell it either")
		end
	end)
end

-- -------------------------------------------------------- lines left out
do
	local scenario = "third-phrases: a line left out stays out under its mended words"
	with(scenario, {}, function(ns, speech)
		local RP = ns.InCharacter
		local lines = strings({ RP.RACE, RP.FACTION, RP.GENERAL, RP.CLASS, RP.SAME })
		for old, now in pairs(RP.RESPELLED) do
			if not lines[now] then fail(scenario, "no such line: " .. now) end
			if lines[old] then fail(scenario, "still said as it was: " .. old) end
		end
		local mine = "The rest of the words are the player's, {name}."
		speech.leftOut = {
			"Yes, {name}. The loa owe me a favour, and I'm spendin' it on you.",
			"The jungle wakes at night, {name}. So do I. This one's fresh.",
			"No reason, {name}. It just felt like a {buff} sort of day.",
			mine,
		}
		ns.ClampSettings()
		local want = {
			"Yes, {name}. Da loa owe me a favour, and I'm spendin' it on you.",
			"Da jungle wakes at night, {name}. So do I. This one's fresh.",
			"No reason, {name}. It just felt like a day for {buff}.",
			mine,
		}
		for i, text in ipairs(want) do
			if speech.leftOut[i] ~= text then fail(scenario, ("row %d reads: %s"):format(i, tostring(speech.leftOut[i]))) end
			if i < 4 and not lines[text] then fail(scenario, "SKIPPED -- the set has no line: " .. text) end
		end
		-- And the box's rows as they read are kept.
		ns.ClampSettings()
		if #speech.leftOut ~= 4 or speech.leftOut[1] ~= want[1] then fail(scenario, "a second repair changed them") end
	end)
end

-- ------------------------------------------------------------ the fixed sets
local function setOf(ns, speech, key)
	speech.presetChoice, speech.phrases = key, ns.PhraseSetText(key)
end

do
	local scenario = "third-phrases: Polite thanks nobody who gave nothing"
	with(scenario, { class = "MAGE" }, function(ns, speech)
		setOf(ns, speech, "polite")
		local buff = ns.FindBuff("MAGE", "intellect")
		local function lines(reason, room)
			counting()
			local out = {}
			for _ = 1, 60 do
				local line = ns.PickPhrase({ name = "Bram", short = "Bram", reason = reason, buff = buff }, room or 250)
				if line then out[line] = true end
			end
			return out
		end
		for _, reason in ipairs({ "nearby", "asked", "group" }) do
			local got = lines(reason)
			for _, thanks in ipairs({ "Cheers, Bram!", "Least I could do, Bram." }) do
				if got["/say " .. thanks] then fail(scenario, ("%s said to somebody %s"):format(thanks, reason)) end
			end
			local n = 0
			for _ in pairs(got) do n = n + 1 end
			if n < 3 then fail(scenario, ("only %d line(s) for somebody %s"):format(n, reason)) end
		end
		if not lines("owed")["/say Cheers, Bram!"] then fail(scenario, "somebody owed never hears Cheers") end
		-- A box with nothing else in it still speaks.
		speech.phrases = "Cheers, {name}!"
		if not lines("nearby")["/say Cheers, Bram!"] then fail(scenario, "a box of that one line fell silent") end
		-- And one whose other line has no room in the macro; with the room for
		-- it, that one is said.
		speech.phrases = "Cheers, {name}!\n" .. ("Mind how you go out there, {name}. "):rep(5)
		if not lines("nearby", 100)["/say Cheers, Bram!"] then
			fail(scenario, "a box whose other line is too long fell silent")
		end
		if lines("nearby")["/say Cheers, Bram!"] then fail(scenario, "Cheers said while the long line fits") end
	end)
end

do
	-- The sets as 1.16.3 filled the box with them.
	local WAS = {
		polite = {
			"Thanks for the buff, {name}!",
			"Returning the favour, {name}.",
			"Have some {buff}, {name}.",
			"Cheers, {name}!",
			"One good buff deserves another, {name}.",
			"Least I could do, {name}.",
		},
		roleplay = {
			"Azeroth needs you on your feet, {name}.",
			"The Titans shaped this world, {name}. Keeping it whole falls to the likes of us.",
			"The Scourge is always recruiting, {name}. Don't give them the satisfaction.",
			"The Legion's been at this world for ten thousand years, {name}. It hasn't won yet.",
			"If something whispers to you in the dark, {name}, don't answer.",
			"Some of Deathwing's brood wear human faces, {name}. Mind who you trust.",
			"Ley lines run under all of Azeroth, {name}. Today a little runs your way.",
			"Watch the long grass in Stranglethorn, {name}. The panthers are watching you.",
			"Careful by the shore, {name}. Where there's one murloc, there are nine.",
			"No charge, {name}. They'd call me mad in Booty Bay.",
			"May the Barrens be kinder to you than they were to me, {name}.",
			"Stay out of the Plaguelands if you can, {name}. Go well armed if you can't.",
			"One good turn, {name}. Azeroth could use a few more of those.",
			"Ragnaros still burns under Blackrock Mountain, {name}. Let's keep him down there.",
			"From Kalimdor to the Eastern Kingdoms, {name}, may every road bring you home.",
			"From one wanderer of Azeroth to another.",
		},
	}
	-- Those lines as this client translates them, kept for the next client.
	local german = {}
	for _, locale in ipairs({ "deDE", "enUS", "frFR" }) do
		local scenario = "third-phrases: a box of the old Polite or Azeroth lines takes the new ones (" .. locale .. ")"
		with(scenario, { locale = locale ~= "enUS" and locale or nil }, function(ns, speech)
			for key, lines in pairs(WAS) do
				local here = {}
				for i, text in ipairs(lines) do here[i] = ns.L[text] end
				if locale == "deDE" then german[key] = table.concat(here, "\n") end
				local boxes = { { "the English box", table.concat(lines, "\n") }, { "this client's box", table.concat(here, "\n") },
					{ "a German box", german[key] } }
				for _, box in ipairs(boxes) do
					speech.presetChoice, speech.phrases = key, box[2]
					-- The English box by the English copy alone (Speech.lua, FORMER):
					-- the hashes of the other languages know those lines too.
					local read = ns.InThisLanguage
					if box[1] == "the English box" then ns.InThisLanguage = nil end
					ns.ClampSettings()
					ns.InThisLanguage = read
					if speech.phrases ~= ns.PhraseSetText(key) then
						fail(scenario, ("%s of the old %s lines was kept"):format(box[1], key))
					end
				end
				-- One line changed, and it is the player's.
				local own = table.concat(lines, "\n") .. "\nMine, {name}."
				speech.phrases = own
				ns.ClampSettings()
				if speech.phrases ~= own then fail(scenario, "a box with a line of the player's own was rewritten") end
			end
		end)
	end

	-- Whoever does not care for the new lines and takes them out has edited the
	-- box: what is left must never read as the set it was before them, which is
	-- filled again at every login.
	for _, locale in ipairs({ "deDE", "enUS" }) do
		local scenario = "third-phrases: the new lines of a set taken out of the box stay out (" .. locale .. ")"
		with(scenario, { locale = locale ~= "enUS" and locale or nil }, function(ns, speech)
			for key, lines in pairs(WAS) do
				local was, left, out = {}, {}, 0
				for _, text in ipairs(lines) do was[ns.L[text]] = true end
				setOf(ns, speech, key)
				for line in speech.phrases:gmatch("[^\n]+") do
					if was[line] then left[#left + 1] = line else out = out + 1 end
				end
				if out == 0 or #left == 0 then fail(scenario, "SKIPPED -- " .. key .. " has no new lines among old ones") end
				local mine = table.concat(left, "\n")
				speech.phrases = mine
				ns.ClampSettings()
				if speech.phrases ~= mine then fail(scenario, ("the %d new lines of %s are back"):format(out, key)) end
			end
		end)
	end
end

do
	-- The French, Italian and Brazilian lines the last translation pass mended.
	local scenario = "third-phrases: a set's lines as an earlier release translated them are known"
	for locale, line in pairs({ frFR = "Sinon, partez bien armé.", itIT = "Le linee arcane scorrono", ptBR = "iam me chamar de louco" }) do
		with(scenario, { locale = locale }, function(ns)
			local found = false
			for key, olds in pairs(ns.InCharacter.LEGACY_TRANSLATED[locale] or {}) do
				for _, old in ipairs(olds) do
					if old:find(line, 1, true) then
						found = true
						if ns.InThisLanguage(old) ~= ns.L[key] then
							fail(scenario, locale .. ": not read as today's line: " .. old)
						end
					end
				end
			end
			if not found then fail(scenario, locale .. ": the earlier line is not kept") end
		end)
	end
end

-- ----------------------------------------------------------- your own words
do
	local scenario = "third-phrases: a token written loosely is read in every line of your own"
	with(scenario, { class = "MAGE" }, function(ns, speech)
		local buff = ns.FindBuff("MAGE", "intellect")
		local spell = ns.BuffName(buff)
		local entry = { name = "Bram", short = "Bram", reason = "nearby", buff = buff, class = "WARRIOR" }
		local function is(what, got, want)
			if got ~= want then fail(scenario, ("%s says |%s|, not |%s|"):format(what, tostring(got), want)) end
		end
		speech.presetChoice, speech.phrases = "polite", "Cheers [name], have {BUFF}, (Class)!"
		is("the box", (ns.PickPhrase(entry, 250)), "/say Cheers Bram, have " .. spell .. ", " .. ns.ClassName("WARRIOR") .. "!")
		if speech.phrases ~= "Cheers [name], have {BUFF}, (Class)!" then fail(scenario, "the box itself was rewritten") end
		-- Letters whose last byte some code pages call a blank.
		speech.phrases = "  Voilà \t {name}  "
		is("the box with an accent", (ns.PickPhrase(entry, 250)), "/say Voilà Bram")
		speech.phrases = "a buff for the name of it"
		is("the box with bare words", (ns.PickPhrase(entry, 250)), "/say a buff for the name of it")
		setOf(ns, speech, "incharacter")
		speech.mixedLines, speech.mixedShare = "For {Name}: < buff >.", "always"
		is("a line mixed in", (ns.PickPhrase(entry, 250)), "/say For Bram: " .. spell .. ".")
		speech.thankOwn = "Thanks for the [buff], [Name]!"
		is("my own thank-you", ns.OwnThankLine({ name = "Bram", key = 10938 }),
			"Thanks for the " .. ns.SpellNameFor(10938) .. ", Bram!")
	end)
end

-- --------------------------------------------------------- asking for a buff
do
	local scenario = "third-phrases: a whisper never asks one person whether any of the class is here"
	with(scenario, { class = "WARRIOR", race = "Orc" }, function(ns, speech)
		local ask = ns.db.profile.ask
		-- A name and surname on WoW Forever, one word everywhere else.
		local who = ns.Flavour.flavour == "camelot" and "Anna Aim" or "Anna"
		local entry = { ask = true, name = who, short = who, class = "MAGE", buff = ns.FindBuff("MAGE", "intellect") }
		local spell = ns.BuffName(entry.buff)
		ask.line, ask.channel = "any", "WHISPER"
		setOf(ns, speech, "polite")
		local want = ("/w %s Could I have %s when you have a moment, %s? Thank you."):format(who, spell, who)
		local got = ns.Ask.MacroFor(entry, {})
		if got ~= want then fail(scenario, "the whisper is |" .. tostring(got) .. "|") end
		if ask.line ~= "any" then fail(scenario, "the choice was changed to " .. tostring(ask.line)) end
		-- With In character, one of its own.
		setOf(ns, speech, "incharacter")
		got = tostring(ns.Ask.MacroFor(entry, {}))
		if got:find(" any ", 1, true) or not got:find(who .. ".*" .. who) then
			fail(scenario, "with In character the whisper is |" .. got .. "|")
		end
		for channel, start in pairs({ SAY = "/say Could any ", EMOTE = '/emote asks, "Could any ' }) do
			ask.channel = channel
			got = tostring(ns.Ask.MacroFor(entry, {}))
			if got:sub(1, #start) ~= start then fail(scenario, channel .. " is |" .. got .. "|") end
		end
	end)
end

do
	local scenario = "third-phrases: First name only is live for somebody who only asks"
	with(scenario, { class = "ROGUE" }, function(ns, speech)
		local option = findOption(ns.optionsTable, "firstNameOnly")
		if not (option and type(option.disabled) == "function") then fail(scenario, "SKIPPED -- no such switch") return end
		speech.enabled, ns.db.profile.prompt.thankWhisper, ns.db.profile.sources.ask = false, false, false
		if not option.disabled() then fail(scenario, "live with no line, no whisper and no ask") end
		ns.db.profile.sources.ask = true
		if option.disabled() then fail(scenario, "greyed while Manners asks for buffs by name") end
	end)
end

-- --------------------------------------------- a thank-you to somebody unseen
do
	local scenario = "third-phrases: a thank-you to nobody in particular never asks for a hug"
	-- One landing with `source` as its caster (nil: nobody), the emote as set;
	-- the emotes made, and what the prompt would say of it, parked.
	local nextId = 9900
	local function land(token, more, source, park)
		local emotes, summary = {}, nil
		Mock.reset()
		Mock.nameplates = { "nameplate1", "nameplate2" }
		Mock.class = "ROGUE"
		rawset(_G, "IsInInstance", function() return false, "none" end)
		rawset(_G, "DoEmote", function(emote) emotes[#emotes + 1] = emote end)
		-- Two in sight: with one the cast watch is waited for, to name them.
		local undo = strangers({ nameplate1 = { "Anna", "Aim" }, nameplate2 = { "Bess", "Oak" } })
		local ok, err = pcall(function()
			local ns = load(scenario)
			if not ns then return end
			freshPrompt(ns, scenario)
			local prompt = ns.db.profile.prompt
			prompt.thankEmote, prompt.thankUnseen, prompt.thankDelay = true, true, false
			prompt.thankEmoteToken, prompt.thankEmoteMore = token, more or {}
			prompt.thankAsk = park == true
			primeAuras(ns)
			nextId = nextId + 1
			favourFrom(ns, source, ns.BUFF_BY_ID[10938] and 10938 or 21562, nextId)
			if park then
				for _, entry in ipairs(ns.BuildQueue()) do
					if entry.thank then summary = table.concat(ns.ThankPress.Summary(entry), "\n") end
				end
			end
			for _, e in ipairs(ns.errors or {}) do
				fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
			end
		end)
		undo()
		for _, name in ipairs(TOUCHED) do rawset(_G, name, original[name]) end
		Mock.reset()
		if not ok then fail(scenario, "threw: " .. tostring(err)) end
		return emotes[1], summary
	end
	for _, token in ipairs({ "HUG", "PROUD", "HIGHFIVE", "FLEX", "GRIN" }) do
		local got = land(token, nil, nil)
		if got ~= "THANK" then fail(scenario, ("/%s to nobody went as %s"):format(token:lower(), tostring(got))) end
	end
	local got = land("BOW", nil, nil)
	if got ~= "BOW" then fail(scenario, "a bow to nobody went as " .. tostring(got)) end
	got = land("HUG", nil, "nameplate1")
	if got ~= "HUG" then fail(scenario, "a hug for somebody named went as " .. tostring(got)) end
	-- The ticked ones the same: here the last of the draw would be the hug.
	math.random = function(n) return n or 0.5 end
	got = land("WAVE", { HUG = true }, nil)
	math.random = realRandom
	if got ~= "WAVE" then fail(scenario, "a ticked hug to nobody went as " .. tostring(got)) end
	-- And parked for a press, the prompt says what will go.
	local _, says = land("HUG", nil, nil, true)
	if not (says and says:find("/thank", 1, true)) or says:find("/hug", 1, true) then
		fail(scenario, "parked, the prompt says: " .. tostring(says))
	end
	_, says = land("WAVE", { HUG = true }, nil, true)
	if not (says and says:find("/wave", 1, true)) then
		fail(scenario, "parked with a hug ticked, the prompt says: " .. tostring(says))
	end
end
