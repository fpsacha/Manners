-- Manners -- speech: the ready-made phrase sets, and the line a click says
-- when speaking is on. The "In character" set is Phrases.lua's own, and it
-- loads after this file.

local ns = select(2, ...)
local L = ns.L
local addon = ns.addon

---------------------------------------------------------------------------
-- speech
--
-- C_ChatInfo.SendChatMessage refuses SAY and YELL outside instances. A /say in
-- the secure button's macro fires from your click, so the game allows it.
---------------------------------------------------------------------------

-- Ready-made phrase sets, loadable from the options: faction-neutral, short
-- enough for a 255-character macro, and in the player's language. The box they
-- fill is saved as text, so a loaded set stays in the language it was loaded in.
-- `summary` is how Start here's sentence names the set ("Says a polite line
-- in /say"): a phrase of its own, never the label dropped into one.
ns.PHRASE_SETS = {
	roleplay = {
		label = L["Azeroth"],
		summary = L["a line from Azeroth"],
		lines = {
			L["Azeroth needs you on your feet, {name}."],
			L["The Titans shaped this world, {name}. Keeping it whole falls to the likes of us."],
			L["The Scourge is always recruiting, {name}. Don't give them the satisfaction."],
			L["The Legion's been at this world for ten thousand years, {name}. It hasn't won yet."],
			L["Keep this with you, {name}, and if something whispers in the dark, don't answer."],
			L["No dragon in disguise, {name}. Just a traveller with {buff} to share."],
			L["Ley lines run under all of Azeroth, {name}. Today a little runs your way."],
			L["This should help against Stranglethorn's panthers, {name}. The ones you see, anyway."],
			L["With this you could face a murloc, {name}. Not the nine behind it."],
			L["No charge, {name}. They'd call me mad in Booty Bay."],
			L["May the Barrens be kinder to you than they were to me, {name}."],
			L["If your road runs through the Plaguelands, {name}, you'll be glad of this."],
			L["One good turn, {name}. Azeroth could use a few more of those."],
			L["Take this into Blackrock Mountain, {name}, and come back to tell the tale."],
			L["From Kalimdor to the Eastern Kingdoms, {name}, may every road bring you home."],
			L["From one wanderer of Azeroth to another."],
		},
	},
	polite = {
		label = L["Polite"],
		summary = L["a polite line"],
		-- "Least I could do" stands before "Cheers", where it once closed the set:
		-- in the old order, a player who took out the two newest lines was left
		-- with the former set to the letter (FORMER, below), and an untouched
		-- former set is filled again at every login. So for any set rewritten: no
		-- lines taken out of it may leave the text it had before.
		lines = {
			L["Thanks for the buff, {name}!"],
			L["Returning the favour, {name}."],
			L["Have some {buff}, {name}."],
			L["Least I could do, {name}."],
			L["Cheers, {name}!"],
			L["One good buff deserves another, {name}."],
			L["Here, {name}, some {buff} to help you along."],
			L["This should help, {name}. Take care out there."],
		},
	},
	cheeky = {
		label = L["Cheeky"],
		summary = L["a cheeky line"],
		lines = {
			L["You dropped this, {name}."],
			L["Buffed. You're welcome, {name}."],
			L["{name}, you look like you need this."],
			L["Consider us even, {name}."],
			L["Don't spend it all at once, {name}."],
			L["This one's on me, {name}."],
		},
	},
	quiet = {
		label = L["Just their name"],
		summary = L["just their name"],
		lines = { L["{name}."], L["For you, {name}."], L["{name} \\o"] },
	},
}

-- Phrases.lua puts "incharacter" second, after the set it is the per-character
-- version of.
ns.PHRASE_SET_ORDER = { "roleplay", "polite", "cheeky", "quiet" }

-- The sets in English, as builds up to 1.0.0-beta.5 stored them in every
-- profile on every client, and as the box holds a set picked before its lines
-- were translated; ClampSettings swaps this text for the translated set. Plain
-- strings, not L[...]: they are what a profile holds (a scenario checks they
-- match the keys above).
local EnglishPhraseSet

-- Every line a ready-made set has shipped, as translated and in English, the
-- former sets' too: a line in the box that is one of these is the addon's
-- words, which an emote quotes (ns.PickPhrase); any other is the player's
-- own, said as typed.
local SHIPPED = {}

-- The ready-made lines that only make sense as a return: a thank-you for a
-- buff, or calling it even. Said only when the press returns a favour
-- (Roll); the rest of a set can go to anybody, a stranger, a group member,
-- somebody who asked. By the translation and by the English, since the box
-- keeps the language it was filled in.
local RETURN_ONLY = {
	[L["Thanks for the buff, {name}!"]] = true,
	[L["Returning the favour, {name}."]] = true,
	[L["One good buff deserves another, {name}."]] = true,
	[L["Consider us even, {name}."]] = true,
	["Thanks for the buff, {name}!"] = true,
	["Returning the favour, {name}."] = true,
	["One good buff deserves another, {name}."] = true,
	["Consider us even, {name}."] = true,
}

-- And two that read as thanks, or as an answer to some, but are no return in so
-- many words: to somebody owed nothing they are said only when nothing else in
-- the box can be (Roll), so a box with this one line still speaks.
local RETURN_FIRST = {
	[L["Cheers, {name}!"]] = true,
	[L["Least I could do, {name}."]] = true,
	["Cheers, {name}!"] = true,
	["Least I could do, {name}."] = true,
}

do
	local PHRASE_SETS_ENGLISH = {
		roleplay = {
			"Azeroth needs you on your feet, {name}.",
			"The Titans shaped this world, {name}. Keeping it whole falls to the likes of us.",
			"The Scourge is always recruiting, {name}. Don't give them the satisfaction.",
			"The Legion's been at this world for ten thousand years, {name}. It hasn't won yet.",
			"Keep this with you, {name}, and if something whispers in the dark, don't answer.",
			"No dragon in disguise, {name}. Just a traveller with {buff} to share.",
			"Ley lines run under all of Azeroth, {name}. Today a little runs your way.",
			"This should help against Stranglethorn's panthers, {name}. The ones you see, anyway.",
			"With this you could face a murloc, {name}. Not the nine behind it.",
			"No charge, {name}. They'd call me mad in Booty Bay.",
			"May the Barrens be kinder to you than they were to me, {name}.",
			"If your road runs through the Plaguelands, {name}, you'll be glad of this.",
			"One good turn, {name}. Azeroth could use a few more of those.",
			"Take this into Blackrock Mountain, {name}, and come back to tell the tale.",
			"From Kalimdor to the Eastern Kingdoms, {name}, may every road bring you home.",
			"From one wanderer of Azeroth to another.",
		},
		polite = {
			"Thanks for the buff, {name}!",
			"Returning the favour, {name}.",
			"Have some {buff}, {name}.",
			"Least I could do, {name}.",
			"Cheers, {name}!",
			"One good buff deserves another, {name}.",
			"Here, {name}, some {buff} to help you along.",
			"This should help, {name}. Take care out there.",
		},
		cheeky = {
			"You dropped this, {name}.",
			"Buffed. You're welcome, {name}.",
			"{name}, you look like you need this.",
			"Consider us even, {name}.",
			"Don't spend it all at once, {name}.",
			"This one's on me, {name}.",
		},
		quiet = { "{name}.", "For you, {name}.", "{name} \\o" },
	}

	-- Sets as they read before they were rewritten, under the key of the set
	-- that took their place, since a box filled with one then still holds it:
	-- the Fantasy set, which became Azeroth after 1.6.4; Azeroth with the six
	-- lines that spoke of no gift; and Polite with nothing but thanks. Each in
	-- English, as above, and as L[...], whose keys keep the old translations in
	-- the locale files, so a box filled in another language is known too. Never
	-- said.
	local FORMER = {
		roleplay = {
			{
				english = {
					"May the Light watch over you, {name}.",
					"The arcane favours you, {name}.",
					"Strength to your arm, {name}.",
					"A boon for the road, {name}.",
					"Safe travels, {name}. The roads are not kind.",
					"Winds at your back, {name}.",
					"May your blade stay keen, {name}.",
					"Fortune favour you, {name}.",
					"Go well, {name}. You will need it.",
					"Take this with you, {name}.",
					"A gift, freely given.",
					"Stay sharp out there, {name}.",
				},
				translated = {
					L["May the Light watch over you, {name}."],
					L["The arcane favours you, {name}."],
					L["Strength to your arm, {name}."],
					L["A boon for the road, {name}."],
					L["Safe travels, {name}. The roads are not kind."],
					L["Winds at your back, {name}."],
					L["May your blade stay keen, {name}."],
					L["Fortune favour you, {name}."],
					L["Go well, {name}. You will need it."],
					L["Take this with you, {name}."],
					L["A gift, freely given."],
					L["Stay sharp out there, {name}."],
				},
			},
			{
				english = {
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
				translated = {
					L["Azeroth needs you on your feet, {name}."],
					L["The Titans shaped this world, {name}. Keeping it whole falls to the likes of us."],
					L["The Scourge is always recruiting, {name}. Don't give them the satisfaction."],
					L["The Legion's been at this world for ten thousand years, {name}. It hasn't won yet."],
					L["If something whispers to you in the dark, {name}, don't answer."],
					L["Some of Deathwing's brood wear human faces, {name}. Mind who you trust."],
					L["Ley lines run under all of Azeroth, {name}. Today a little runs your way."],
					L["Watch the long grass in Stranglethorn, {name}. The panthers are watching you."],
					L["Careful by the shore, {name}. Where there's one murloc, there are nine."],
					L["No charge, {name}. They'd call me mad in Booty Bay."],
					L["May the Barrens be kinder to you than they were to me, {name}."],
					L["Stay out of the Plaguelands if you can, {name}. Go well armed if you can't."],
					L["One good turn, {name}. Azeroth could use a few more of those."],
					L["Ragnaros still burns under Blackrock Mountain, {name}. Let's keep him down there."],
					L["From Kalimdor to the Eastern Kingdoms, {name}, may every road bring you home."],
					L["From one wanderer of Azeroth to another."],
				},
			},
		},
		polite = {
			{
				english = {
					"Thanks for the buff, {name}!",
					"Returning the favour, {name}.",
					"Have some {buff}, {name}.",
					"Cheers, {name}!",
					"One good buff deserves another, {name}.",
					"Least I could do, {name}.",
				},
				translated = {
					L["Thanks for the buff, {name}!"],
					L["Returning the favour, {name}."],
					L["Have some {buff}, {name}."],
					L["Cheers, {name}!"],
					L["One good buff deserves another, {name}."],
					L["Least I could do, {name}."],
				},
			},
		},
	}

	local function Ship(lines)
		for _, text in ipairs(lines or {}) do SHIPPED[text] = true end
	end
	for key, set in pairs(ns.PHRASE_SETS) do
		Ship(set.lines)
		Ship(PHRASE_SETS_ENGLISH[key])
		for _, former in ipairs(FORMER[key] or {}) do
			Ship(former.english)
			Ship(former.translated)
		end
	end

	local function Holds(text, lines)
		return lines ~= nil and text == table.concat(lines, "\n")
	end

	local function HoldsFormer(text, key)
		for _, former in ipairs(FORMER[key] or {}) do
			if Holds(text, former.english) or Holds(text, former.translated) then return true end
		end
		return false
	end

	-- The set whose text this is, when it is the addon's and not the
	-- player's: a set in English, or a former set in English or as translated.
	function EnglishPhraseSet(text)
		if type(text) ~= "string" then return nil end
		for _, key in ipairs(ns.PHRASE_SET_ORDER) do
			if Holds(text, PHRASE_SETS_ENGLISH[key]) or HoldsFormer(text, key) then return key end
		end
		-- A set a client in another language filled the box with: once each line is
		-- this client's own reading (Phrases.lua, RP.OTHER_HASH) it is a set's text.
		-- The box is only compared, never changed; a line that is not the addon's
		-- keeps the box the player's own.
		local now = ns.InThisLanguage and ns.InThisLanguage(text)
		if now and now ~= text then
			for _, key in ipairs(ns.PHRASE_SET_ORDER) do
				local set = ns.PHRASE_SETS[key]
				if set and set.lines and (Holds(now, set.lines) or HoldsFormer(now, key)) then return key end
			end
		end
		return nil
	end
end
-- ClampSettings (Core.lua) repairs a profile's phrase box with it.
ns.EnglishPhraseSet = EnglishPhraseSet

function ns.PhraseSetText(key)
	local set = ns.PHRASE_SETS[key]
	if not set then return nil end
	-- A set written per character ("In character", Phrases.lua) makes its own.
	if set.text then return set.text() end
	return table.concat(set.lines, "\n")
end

ns.CHANNEL_COMMANDS = {
	SAY = "say",
	YELL = "yell",
	PARTY = "party",
	RAID = "raid",
	EMOTE = "emote",
	-- To the person being buffed and nobody else. PickPhrase writes their name
	-- after it, so it takes more of the macro than the others.
	WHISPER = "w",
}

-- Whether the line's channel reaches anybody right now, and with entry, the
-- person on the prompt. /party and /raid outside a party or raid reach nobody:
-- the macro's line went out on every press, the thank-you was lost, and the
-- server answered each one with "You aren't in a party." The group the game
-- forms for a battleground or a dungeon queue is not one: it talks in
-- /instance, so only your own party or raid counts (LE_PARTY_CATEGORY_HOME,
-- where the client has it). And a /party or /raid line to somebody outside
-- that group is a thank-you they never read: a stranger who buffed you while
-- you quest in a party, or a raider in another subgroup, since /party in a
-- raid reaches only your own subgroup. They get the buff with no line, as
-- anybody does out of a group. Asked where the macro is built
-- (Prompt/Macro.lua), not when the line is rolled, so joining or leaving a
-- group arms or drops it on the next repaint. Only a definite no closes it,
-- as with the range: a client that will not say keeps the line.
local function InHome(fn)
	if type(fn) ~= "function" then return nil end
	local home = _G.LE_PARTY_CATEGORY_HOME
	if home == nil then return ns.plain(fn()) end
	return ns.plain(fn(home))
end

-- Say nothing in a party, Say nothing in a raid (What I say; speech.quietInParty,
-- speech.quietInRaid, both off): "party" or "raid" while the group you are in
-- has its switch on, else nil. A party is a group that is no raid. Asked as the
-- scan asks (Core.lua, Queue.lua), with no home category: a dungeon finder's
-- group is a party. A battleground's or an arena's team is neither: there
-- Battle.lua's own switch for the line alone decides. Read by ns.ChannelOpen, so the
-- prompt, its rows and the bar macro's copy are armed with no line alike, and
-- `speak` in the macro's key re-arms it when a group forms or ends. Never asked
-- of an ask (Ask.lua), the whispered thank-you or /thank: none is a line said
-- with a cast.
function ns.GroupQuiet()
	local db = addon.db and addon.db.profile
	local speech = db and db.speech
	if type(speech) ~= "table" then return nil end
	if speech.quietInParty ~= true and speech.quietInRaid ~= true then return nil end
	-- In a battleground or an arena its own switch decides (Battle.lua,
	-- Battle.Quiet), not these: a team there is no party or raid you chose,
	-- and ticking that switch is asking to speak there.
	if ns.InBattleground() then return nil end
	if ns.plain(IsInRaid and IsInRaid()) == true then
		return speech.quietInRaid == true and "raid" or nil
	end
	if speech.quietInParty == true and ns.plain(IsInGroup and IsInGroup()) == true then return "party" end
	return nil
end

function ns.ChannelOpen(entry)
	-- Nothing is said in a battleground or an arena, in any channel, until Say
	-- my line there is ticked (Battle.lua): a fight is no place for a line.
	if ns.Battle.Quiet() then return false end
	-- Nor in a party or a raid whose switch says nothing there, to anybody.
	if ns.GroupQuiet() then return false end
	local db = addon.db and addon.db.profile
	local channel = db and db.speech.channel
	if channel ~= "PARTY" and channel ~= "RAID" then return true end
	local member = IsInRaid
	if channel == "PARTY" then member = IsInGroup end
	if InHome(member) == false then return false end
	if type(entry) ~= "table" then return true end
	if entry.inGroup ~= true then return false end
	-- UnitInParty is true for the whole instance group too: a battleground
	-- teammate outside your premade is not in the party /party reaches. The home
	-- party's own list says who is (names, realm dropped); a client without it,
	-- or with an empty answer, keeps the line. By the whole name or its first
	-- word, as a chat sender is matched (Requests.lua, Made): on Forever the
	-- list may hold "Petra" where the prompt files "Petra Stonewell".
	if channel == "PARTY" and InHome(IsInRaid) ~= true and type(entry.name) == "string"
		and type(_G.GetHomePartyInfo) == "function" and _G.LE_PARTY_CATEGORY_HOME ~= nil then
		local home = _G.GetHomePartyInfo()
		if type(home) == "table" and #home > 0 then
			local want = entry.name:match("^[^-]+") or entry.name
			local first = ns.FirstName(want)
			local found = false
			for _, name in ipairs(home) do
				local theirs = type(name) == "string" and (name:match("^[^-]+") or name)
				if theirs and (theirs == want or theirs == first) then
					found = true
					break
				end
			end
			if not found then return false end
		end
	end
	-- In a raid, /party is your own subgroup.
	if channel == "PARTY" and InHome(IsInRaid) == true and type(entry.unit) == "string" then
		if type(_G.UnitInSubgroup) == "function" then
			return ns.plain(_G.UnitInSubgroup(entry.unit)) ~= false
		end
		local theirs, ours = ns.RaidSubgroup(entry.unit), ns.RaidSubgroup("player")
		return theirs == nil or ours == nil or theirs == ours
	end
	return true
end

-- First name only (What I say; speech.firstNameOnly, off): the name {name}
-- says in a spoken line, given the name the line would say otherwise (the
-- short name, a realm already dropped by ns.ShortName). With the switch on it
-- is the first word: "Petra Stonewell" is said as "Petra"; a one-word name is
-- said whole (ns.FirstName answers nil for it). ns.FirstName cuts at a space or
-- a dash, and a dash had already ended the short name, so "Anne-Marie Stone"
-- was "Anne" before and still is; an apostrophe is part of the word ("O'Dell
-- Brand" is "O'Dell"). Only the words said: the name a whisper goes to
-- (WhisperName), every /target line, the prompt and the debts keep the whole
-- name. Asked by the fixed sets and the lines mixed in (Roll, MixedIn), the In
-- character pick (Phrases.lua) and so the whispered thank-you and Try a few,
-- and the line that asks for a buff (Ask.lua, Compose), whose whisper is
-- checked against the whole name (ns.WhisperGoesTo) as before.
function ns.SaidName(name)
	if type(name) ~= "string" then return name end
	local db = addon.db and addon.db.profile
	if not (db and type(db.speech) == "table" and db.speech.firstNameOnly == true) then return name end
	return ns.FirstName(name) or name
end

-- Say names of (What I say; speech.nameWho, "all"): whose name a line says.
-- "known" is your friends list, Battle.net included, and your guild; somebody no
-- token holds is a stranger. For somebody whose name is not said the line goes
-- without it: "Safe travels, {name}. The roads are not kind." is "Safe travels.
-- The roads are not kind." Only a name set off by a comma can go, or one the line
-- opens on; a line that is nothing without it ("bows to {name}.") is not said.
-- Asked by the fixed sets and the lines mixed in (Roll, MixedIn), the In character
-- pick (Phrases.lua) and the whispered thank-yous. Not by an ask (Ask.lua), which
-- is put to one person.
do
	local function OneOfStart(text, marks)
		for _, mark in ipairs(marks) do
			if text:sub(1, #mark) == mark then return mark end
		end
		return nil
	end
	local COMMAS = { ",", "\239\188\140", "\227\128\129" } -- , and its full-width and list forms
	-- What may follow the name: the end of a clause.
	local CLOSES = { ".", "!", "?", ",", ":", ";", "\226\128\166", "\227\128\130", "\239\188\129", "\239\188\159",
		"\239\188\140", "\227\128\129", "\239\188\154", "\239\188\155" }
	local HONORIFIC = "\235\139\152" -- Korean, straight after a name

	local function Strip(text)
		local s, e = text:find("{name}", 1, true)
		if not s or text:find("{name}", e + 1, true) then return nil end
		local before, after = text:sub(1, s - 1), text:sub(e + 1)
		if after:sub(1, #HONORIFIC) == HONORIFIC then after = after:sub(#HONORIFIC + 1) end
		local rest = after:match("^ *(.*)$")
		if before:match("^ *$") then
			local comma = OneOfStart(rest, COMMAS)
			local said = comma and rest:sub(#comma + 1):match("^ *(.-) *$")
			if not said or said == "" then return nil end
			return (said:gsub("^[a-z]", string.upper))
		end
		if rest ~= "" and not OneOfStart(rest, CLOSES) then return nil end
		local kept = before:match("^(.-) *$")
		for _, comma in ipairs(COMMAS) do
			if #kept > #comma and kept:sub(-#comma) == comma then return kept:sub(1, -#comma - 1) .. after end
		end
		return nil
	end

	-- Each line once: the In character pick asks of every line it weighs.
	local bare = {}
	function ns.WithoutName(text)
		if type(text) ~= "string" or not text:find("{name}", 1, true) then return text end
		local got = bare[text]
		if got == nil then
			got = Strip(text) or false
			bare[text] = got
		end
		return got or nil
	end

	function ns.SaysNameOf(who)
		local db = addon.db and addon.db.profile
		local whose = db and type(db.speech) == "table" and db.speech.nameWho
		if whose == "none" then return false end
		if whose ~= "known" then return true end
		if type(who) ~= "table" or not who.unit or type(who.name) ~= "string" then return false end
		-- A recycled nameplate may now hold a friend. Do not cache their
		-- friendship under the stranger's name or say that name aloud.
		if ns.safecall(ns.UnitFullName, who.unit) ~= who.name then return false end
		return ns.Closeness(who.unit, who.name, GetTime()) ~= nil
	end
end

-- How often I say a line (What I say; speech.lineEvery, 1): only one buff in 2, 3 or 5 carries
-- its line. The count moves only on presses that would have spoken -- one that
-- carried the line, or one this held it from (Press.lua, OnPostClick) -- so the
-- share is exact; per session. Asked by Arm (Prompt/Macro.lua) alone: an ask,
-- a thank-you press, the whispered thanks and /thank never come here.
do
	local wanted = 0
	local EVERY = { [2] = true, [3] = true, [5] = true }
	function ns.LineEvery()
		local db = addon.db and addon.db.profile
		local every = db and type(db.speech) == "table" and db.speech.lineEvery
		if EVERY[every] then return every end
		return 1
	end
	function ns.LineTurn() return wanted % ns.LineEvery() == 0 end
	function ns.NoteLineTurn() wanted = wanted + 1 end
end

ns.MACRO_LIMIT = 255

-- The room a spoken line gets is whatever the cast lines leave, which differs
-- per person: ns.PhraseBudget in Prompt/Macro.lua answers it. A block of its
-- own for the main chunk's 200 locals.
do
	-- A token written loosely ([buff], {buff], (Buff), < name >) is read as the
	-- token: any of { [ ( < before it, any of } ] ) > after, any case, blanks
	-- inside. A bare word is left alone: "a buff" in a sentence is no token. Read
	-- as a line is said, in every line of the player's own (WithClass below, and
	-- Ask.lua's CleanOwn); the box keeps what was typed.
	local LOOSE_TOKENS = {
		{ "[%{%[%(<] *[bB][uU][fF][fF] *[%}%]%)>]", "{buff}" },
		{ "[%{%[%(<] *[nN][aA][mM][eE] *[%}%]%)>]", "{name}" },
		{ "[%{%[%(<] *[cC][lL][aA][sS][sS] *[%}%]%)>]", "{class}" },
	}
	function ns.ReadTokens(text)
		for _, pair in ipairs(LOOSE_TOKENS) do text = text:gsub(pair[1], pair[2]) end
		return text
	end

	-- Only ASCII blanks are space here, as in CleanOwn: %s asks the C library,
	-- which on some code pages calls the last byte of an accented letter one.
	local function SanitizePhrase(text)
		if type(text) ~= "string" then return nil end
		text = text:gsub("[ \t\r\n]+", " "):match("^ *(.-) *$")
		if text == "" then return nil end
		return text
	end

	-- Whether the chat box splits a "/w" line into name and message the way
	-- regional unique names need (below). Asked of the client, which is what its
	-- own parser asks; a client that will not say is judged by its flavour, since
	-- Camelot is where those names are.
	local function RegionalNames()
		local on = ns.safecall(_G.RegionalUniqueNamesEnabled)
		if on == nil then on = (ns.Flavour and ns.Flavour.flavour) == "camelot" end
		return on == true
	end

	-- Who the client will whisper, given what follows "/w", walked as its
	-- ExtractTellTarget walks it (Blizzard_ChatFrameBase, forever branch): words
	-- come off the end while what is left still looks like more than a name.
	-- With regional unique names a name is two words ("Petra Stonewell"), so it
	-- walks while a separator, a word and a space remain; elsewhere while any
	-- space does. Its autocomplete stop is left out: no name it knows begins with
	-- a whole name and a word of the line. The word is any run of non-space
	-- characters, as Forever's UI has read it since 1.60.1 (70205): it was %w+
	-- before, which no accented letter, apostrophe, Hangul or Chinese character
	-- matches, so a surname like that was taken for the line's first word.
	local function WhisperTargetOf(text, regional)
		local target = type(text) == "string" and text:match("^%s*(.*)") or ""
		local more = regional and "[%s-](%S+)%s" or "%s"
		if not target:find(more) or target:sub(1, 1) == "|" then return nil end
		while target and target:find(more) do
			target = target:match("(.+)%s+[^%s]*")
		end
		return target
	end

	-- The name a whisper carries: the whole filed name, realm and all, since a
	-- whisper (unlike /target) needs "Mort-Ravencrest" to find somebody from
	-- another realm; on Camelot, name and surname. Nothing for a secret, or for
	-- what SafeForMacro keeps off the /target line.
	local function WhisperName(entry)
		local name = ns.plain(entry.name)
		if not (ns.SafeForMacro and ns.SafeForMacro(name)) then return nil end
		-- ASCII control characters, spelled out: %c asks the C library, which on a
		-- Windows code page calls a byte of a Chinese or Korean name a control.
		if name:find("[%z\1-\31\127]") then return nil end
		-- A realm withheld as a secret is filed as the bare name (JoinName), and
		-- a whisper to that finds somebody on your own realm instead. Asked of
		-- the unit again, since the filed name no longer shows it.
		if entry.unit then
			local secret = _G.issecretvalue
			if secret then
				local ok, first, second = pcall(_G.UnitName, entry.unit)
				if not ok or secret(first) or secret(second) then return nil end
			end
		elseif entry.targetName ~= nil and not name:find("[%s%-]") then
			-- With no unit (the tokenless fallback) a bare name cannot say whether a
			-- realm was dropped, so the client is asked by the debt's GUID, and the bare
			-- name goes out only if it says plainly: this name, your own realm. A debt
			-- back from disk has no GUID and gets no line, nor has Roll a few's stand-in.
			local debt = ns.owed and ns.owed[name]
			-- Or the GUID the entry carries: the combat log's, for a whispered
			-- thank-you to somebody owed nothing (ns.ThankWhisper).
			local guid = entry.guid or (debt and debt.guid)
			if not guid then return nil end
			local ok, _, _, _, _, _, who, realm = pcall(_G.GetPlayerInfoByGUID, guid)
			if not (ok and ns.plain(who) == name and ns.plain(realm) == "") then return nil end
		end
		return name
	end
	-- For an ask (Ask.lua), whose whole macro is a whisper: the name it carries,
	-- and who the chat box will send a "/w" line to.
	ns.WhisperName = WhisperName
	function ns.WhisperGoesTo(line)
		return WhisperTargetOf(type(line) == "string" and line:match("^/%S+(.*)$") or nil, RegionalNames())
	end

	-- The spoken line with its channel command taken off, and for a whisper the
	-- name the client will send it to: the part somebody actually reads.
	function ns.SpokenText(line)
		if type(line) ~= "string" then return line end
		local command, rest = line:match("^/(%S+)%s*(.*)$")
		if not command then return line end
		if command == ns.CHANNEL_COMMANDS.WHISPER then
			local target = WhisperTargetOf(rest, RegionalNames())
			if target then rest = rest:sub(#target + 2) end
		elseif command == ns.CHANNEL_COMMANDS.EMOTE then
			-- The words an emote quotes (PickPhrase), without the frame.
			local before, after = L['says, "%s"']:match("^(.-)%%s(.*)$")
			if before and #rest >= #before + #after and rest:sub(1, #before) == before
				and rest:sub(#rest - #after + 1) == after then
				rest = rest:sub(#before + 1, #rest - #after)
			end
		end
		return rest
	end

	-- Whether this press returns a favour: the person on it is owed one. A
	-- group cast is filed under its anchor, and the line names the anchor.
	local function Returning(entry)
		return entry.reason == "owed"
	end

	-- The line, and for "In character" the line as written, which that set
	-- remembers as said only once a press carries it (Prompt/Press.lua).
	-- With quote (an emote), the addon's own words are quoted in it, measured
	-- as they will go out; a line the player wrote is said as typed.
	-- One of the player's own lines kept to be said among the In character ones
	-- (speech.mixedLines, What I say), or nil: as often as How often my own
	-- lines are said asks (speech.mixedShare; about one press in three by
	-- default) while the box holds a line that fits. Said as typed, an emote
	-- included, as the player's lines always are.
	local MIXED_ONE_IN = 3
	-- Whether this press says one of them, by speech.mixedShare: "third" (and
	-- anything unknown) rolls one in MIXED_ONE_IN as it always has, "half" one
	-- in two, "twothirds" two in three, "always" every press, so In character
	-- speaks only when none of the player's lines fits.
	local function OwnTurn(share)
		if share == "always" then return true end
		if share == "half" then return math.random(2) == 1 end
		if share == "twothirds" then return math.random(3) ~= 1 end
		return math.random(MIXED_ONE_IN) == 1
	end
	-- {class} in a line of the player's own is their class, as the client names
	-- it (Meta1337 on CurseForge, 21 December). A line that needs a class not
	-- known is left unsaid. A stand-in (Try a few lines, the check-up) brings
	-- `sampleClass`, which only this reads: `class` would change what In
	-- character picks for it.
	local function WithClass(text, who)
		text = text and ns.ReadTokens(text)
		if not (text and text:find("{class}", 1, true)) then return text end
		local class = ns.ClassName(who.class or who.sampleClass)
		return class and ns.Swap(text, "{class}", class) or nil
	end

	-- A tag belongs only to lines said with a buff. Leave loose placeholders
	-- such as [ name ] to ReadTokens, and never treat a tag as a Lua pattern.
	local RESERVED = { name = true, buff = true, class = true, race = true }
	local function BuffTag(line)
		if line:sub(1, 1) ~= "[" then return nil, line end
		local token = line:match("^%[ *([a-zA-Z]+) *[%}%]%)>]")
		if token and RESERVED[token:lower()] then return nil, line end
		-- An unfinished tag must not turn into a line for every buff.
		local tag, rest = line:match("^%[([^%[%]]*)%] *(.*)$")
		return tag or "", rest or ""
	end

	function ns.HasBuffTags(text)
		if type(text) ~= "string" then return false end
		for line in text:gmatch("[^\r\n]+") do
			if BuffTag(SanitizePhrase(line) or "") then return true end
		end
		return false
	end

	local function Matches(tag, spell)
		if not spell then return false end
		for part in tag:gmatch("[^/,]+") do
			local word = part:match("^ *(.-) *$")
			if word ~= "" and spell:find(ns.FoldCase(word), 1, true) then return true end
		end
		return false
	end

	-- Only ask for a word that occurs in a matching row, once per roll.
	-- A roster slot or nameplate may belong to somebody else by now.
	local function Word(ctx, kind)
		if ctx[kind] then return ctx[kind] end
		local entry = ctx.entry
		local group = entry.groupCast and not Returning(entry)
		local word
		if not group then
			if ctx.unit == nil then
				local unit = ns.plain(entry.unit)
				local name = ns.plain(entry.name)
				ctx.unit = type(unit) == "string" and name ~= nil
					and ns.safecall(ns.UnitFullName, unit) == name and unit or false
			end
			if kind == "class" then
				local class = ns.plain(entry.class) or ns.plain(entry.sampleClass)
				if ctx.unit then
					local display, token = ns.safecall(_G.UnitClass, ctx.unit)
					if not class or token == class then word = display end
				end
				if type(word) ~= "string" or word == "" then word = ns.ClassName(class) end
			elseif ctx.unit then
				word = ns.safecall(_G.UnitRace, ctx.unit)
			else
				word = entry.sampleRace
				if not entry.previewOwn and entry.sampleClass then word = ns.safecall(_G.UnitRace, "player") end
			end
		end
		-- Keep the client's capitalization (including multi-word names).
		if type(word) ~= "string" or word == "" then word = group and L["Friends"] or L["Friend"] end
		ctx[kind] = word
		return word
	end

	local function LineContext(speech, entry, spell)
		if speech.buffTags == true then
			return { entry = entry, spell = spell and ns.FoldCase(spell) }
		end
	end

	-- The old boxes keep their exact interpretation until the player opts in.
	-- Resolve the capital forms before ReadTokens folds the loose ones.
	local function BuffLine(line, entry, ctx)
		line = SanitizePhrase(line)
		if not ctx or not line then return WithClass(line, entry) end
		local tag, text = BuffTag(line)
		if tag and (text == "" or not Matches(tag, ctx.spell)) then return nil end
		if text:find("{Class}", 1, true) then text = ns.Swap(text, "{Class}", Word(ctx, "class")) end
		if text:find("{Race}", 1, true) then text = ns.Swap(text, "{Race}", Word(ctx, "race")) end
		text = ns.ReadTokens(text):gsub("[%{%[%(<] *[rR][aA][cC][eE] *[%}%]%)>]", "{race}")
		if text:find("{class}", 1, true) then text = ns.Swap(text, "{class}", ns.FoldCase(Word(ctx, "class"))) end
		if text:find("{race}", 1, true) then text = ns.Swap(text, "{race}", ns.FoldCase(Word(ctx, "race"))) end
		return text, tag ~= nil
	end

	-- Give matching lines at least half the picks, without penalising a
	-- player whose box already contains mostly matching lines.
	local function PickLine(fits, tagged, entry)
		if entry.previewOwn then return tagged and tagged[1] or fits[1], tagged ~= nil end
		if tagged and #tagged < #fits and math.random(2) == 1 then fits = tagged end
		return fits[math.random(#fits)]
	end

	local function MixedIn(db, entry, command, budget)
		local text = db.speech.mixedLines
		if type(text) ~= "string" or text == "" then return nil end
		local spell = (entry.buff or entry.groupCast) and ns.EntrySpellName(entry)
		local ctx, tagged = LineContext(db.speech, entry, spell)
		local fits, named = {}, ns.SaysNameOf(entry)
		for raw in text:gmatch("[^\r\n]+") do
			local clean, match = BuffLine(raw, entry, ctx)
			if clean and not named then clean = ns.WithoutName(clean) end
			if clean then
				local phrase = ns.Swap(clean, "{name}", ns.SaidName(entry.short or entry.name))
				phrase = SanitizePhrase(ns.Swap(phrase, "{buff}", spell))
				if phrase then
					local line = "/" .. command .. " " .. phrase
					if #line <= budget then
						fits[#fits + 1] = line
						if match then
							tagged = tagged or {}
							tagged[#tagged + 1] = line
						end
					end
				end
			end
		end
		if #fits == 0 or not (entry.previewOwn or OwnTurn(db.speech.mixedShare)) then return nil end
		return PickLine(fits, tagged, entry)
	end

	local function Roll(db, entry, command, budget, quote)
		-- "In character" chooses for this person and moment, not from the box.
		local inCharacter = ns.InCharacter
		if inCharacter and inCharacter.Active(db.speech) then
			-- The player's own lines among them, now and then.
			local own, tagged = MixedIn(db, entry, command, budget)
			if own or entry.previewOwn then return own, tagged end
			if not quote then return inCharacter.Pick(entry, command, budget) end
			local line, source = inCharacter.Pick(entry, command, budget - #quote:format(""))
			if not line then return nil end
			return "/" .. command .. " " .. quote:format(line:sub(#command + 3)), source
		end

		-- A ready-made thank-you only to somebody owed one; the player's own
		-- lines are theirs to say to anybody.
		local returning = Returning(entry)
		local spell = (entry.buff or entry.groupCast) and ns.EntrySpellName(entry)
		local ctx, tagged = LineContext(db.speech, entry, spell)
		local pool = {}
		for line in tostring(db.speech.phrases or ""):gmatch("[^\r\n]+") do
			local clean, match = BuffLine(line, entry, ctx)
			if clean and (returning or not RETURN_ONLY[clean]) then
				pool[#pool + 1] = clean
				if match then ctx[#pool] = true end
			end
		end
		if #pool == 0 then return nil end

		-- Each line is built and measured before the roll, so one too long for the
		-- macro leaves the others to choose from instead of a press that says
		-- nothing (as In character's pick does). The two thank-yous (RETURN_FIRST)
		-- wait aside for somebody owed nothing, until no other line fits.
		local fits, thanks, named = {}, {}, ns.SaysNameOf(entry)
		for i, raw in ipairs(pool) do
			local phrase = named and raw or ns.WithoutName(raw)
			if phrase then
				phrase = ns.Swap(phrase, "{name}", ns.SaidName(entry.short or entry.name))
				phrase = SanitizePhrase(ns.Swap(phrase, "{buff}", spell))
			end
			if phrase then
				-- A matching tag makes this a line of the player's own,
				-- even if stripping the tag left a preset's exact wording.
				local match = ctx and ctx[i]
				if quote and not match and SHIPPED[raw] then phrase = quote:format(phrase) end
				local line = "/" .. command .. " " .. phrase
				local to = not returning and not match and RETURN_FIRST[raw] and thanks or fits
				if #line <= budget then
					to[#to + 1] = line
					if match and to == fits then
						tagged = tagged or {}
						tagged[#tagged + 1] = line
					end
				end
			end
		end
		if #fits == 0 then fits = thanks end
		if #fits == 0 then return nil end
		return PickLine(fits, tagged, entry)
	end

	-- The line with its channel command, and for "In character" the line as
	-- written (see Roll), or nil.
	function ns.PickPhrase(entry, budget)
		local db = addon.db and addon.db.profile
		if not db or not db.speech.enabled then return nil end
		-- Your own buff says nothing, whatever the settings: a line to
		-- yourself, out loud to everybody near, is the one thing worse than
		-- silence. Here rather than in the macro, so the tooltip never quotes
		-- a line, and "In character" spends none of its memory of lines said
		-- lately on one that never is.
		if entry.reason == "self" then return nil end
		-- Nor is anything said to a group member's pet ("My group's pets
		-- too", Queue.lua): no line, in no channel, and so no emote either.
		if entry.pet then return nil end
		-- Nor over a cure (Cures.lua): every line is about a buff given.
		if entry.cure then return nil end
		if db.speech.onlyWhenReturning and not Returning(entry) then return nil end

		local command = ns.CHANNEL_COMMANDS[db.speech.channel]
		if not command then return nil end
		-- An emote reads "Mortimer says, "Cheers, Bram!"" for the addon's own
		-- lines; one the player wrote for it ("bows to {name}.") goes as typed.
		local quote = db.speech.channel == "EMOTE" and L['says, "%s"'] or nil

		-- A whisper names who it goes to, so the name is part of the command, and
		-- of every length either roll measures against the budget.
		local whisperTo
		if db.speech.channel == "WHISPER" then
			whisperTo = WhisperName(entry)
			if not whisperTo then return nil end
			command = command .. " " .. whisperTo
		end

		local line, source = Roll(db, entry, command, budget, quote)
		-- A whisper the chat box would read as going to somebody else, or would
		-- drop, says nothing: "/w Petra Cheers mate" is Petra Cheers on Camelot,
		-- where names have surnames. Not asked of the stand-ins the Roll a few
		-- buttons make, which carry no targetName (Queue.lua writes one for
		-- everybody real) and a name in the reader's language. With First name
		-- only the words may open on "Petra" while the whisper goes to "Petra
		-- Stonewell": whisperTo is still the whole name, so "/w Petra Stonewell
		-- Petra, take this" walks back to it and goes, and a one-word name on
		-- Camelot ("/w Petra Cheers mate") fails as it did, since its first name
		-- is the name itself.
		if line and whisperTo and entry.targetName ~= nil
			and WhisperTargetOf(line:match("^/%S+(.*)$"), RegionalNames()) ~= whisperTo then
			return nil
		end
		return line, source
	end

	-- Private previews only. Try the player's actual spells, including the
	-- learned group versions. Prefer a tagged example over a generic one.
	-- No RNG, changes to the character's pin or In character history.
	function ns.BuffLineSamples(name, class, race, limit)
		local db = addon.db.profile
		local first = ns.ResolveBuff(true)
		local buffs = ns.PinnedBuff() and { first } or ns.CastableBuffs()
		local samples, seen, fallback = {}, {}
		local function sample(buff, group)
			local fake = { name = name, short = name, reason = "owed", buff = buff,
				groupCast = group, sampleClass = class, sampleRace = race, previewOwn = true }
			local spell = ns.EntrySpellName(fake)
			if seen[spell] then return end
			seen[spell] = true
			local line, tagged = ns.PickPhrase(fake, ns.PhraseBudget(fake))
			if not line then return end
			if tagged then
				samples[#samples + 1] = { spell = spell, line = line }
			elseif not fallback then
				fallback = { spell = spell, line = line }
			end
		end
		if first then sample(first) end
		for _, buff in ipairs(buffs) do
			if #samples >= limit then break end
			if buff ~= first then sample(buff) end
			local info = db.sources.group and db.groupBuffs.use and ns.GroupBuffInfo(db, buff)
			if #samples < limit and info and info.groupName then
				sample(buff, { spell = info.groupRank, spellName = info.groupName })
			end
		end
		if #samples == 0 and fallback then samples[1] = fallback end
		return samples
	end

	-- A thank-you whispered to somebody who buffed you and whom you will not buff
	-- back ("Whisper a thank-you to whoever I can't buff back", Favours.lua,
	-- ThankFavour; asked for on CurseForge by a warrior). An In character thanks
	-- line, by your people and class, and naming what they gave you where a line
	-- does. Sent outright: a whisper needs no key press, where /say does outside
	-- an instance. `unit` is the token Sight holds them under, or nil for a
	-- favour the combat log named and no token holds (Favours.lua,
	-- ThankByName): then the name goes as WhisperName lets a tokenless one go,
	-- a bare name only once the client says by their GUID that it is somebody
	-- of your own realm. True when it went.
	-- The player's own thank-you lines (speech.thankOwn), one per line: one
	-- other than the last, with {name} their first name, {class} their class and
	-- {buff} what they gave. A line that needs the buff's name or their class
	-- goes unsaid where it is not known.
	local lastOwnThank
	function ns.OwnThankLine(seen, unit)
		local speech = addon.db and addon.db.profile and addon.db.profile.speech
		local raw = speech and speech.thankOwn
		if type(raw) ~= "string" or raw:match("^[ \t\r\n]*$") then return nil end
		local spell = type(seen.key) == "number" and ns.SpellNameFor(seen.key) or nil
		-- "First name only" (ns.SaidName) holds for these lines as for the fixed ones.
		local first = ns.SaidName(ns.ShortName(seen.name))
		local choices, named = {}, ns.SaysNameOf({ name = seen.name, unit = unit })
		for row in raw:gmatch("[^\r\n]+") do
			row = WithClass(row:gsub("|", ""):match("^[ \t]*(.-)[ \t]*$"), seen) or ""
			if not named then row = ns.WithoutName(row) or "" end
			if row ~= "" and not (row:find("{buff}", 1, true) and not spell) then
				row = row:gsub("{name}", function() return first end):gsub("{buff}", function() return spell end)
				if #row > 250 then
					-- Cut between characters: never before a UTF-8 continuation byte (128-191).
					local cut = 250
					while cut > 0 and row:byte(cut + 1) >= 128 and row:byte(cut + 1) <= 191 do cut = cut - 1 end
					row = row:sub(1, cut)
				end
				choices[#choices + 1] = row
			end
		end
		-- Written, and none can be said to them: the second value keeps the whisper
		-- from saying an In character line nobody wrote in its place.
		if #choices == 0 then return nil, true end
		local pick = choices[math.random(#choices)]
		if #choices > 1 and pick == lastOwnThank then
			for _, text in ipairs(choices) do
				if text ~= lastOwnThank then pick = text break end
			end
		end
		lastOwnThank = pick
		return pick
	end

	-- Whether any line can be said to them: false where every one of the player's
	-- own needs a name, a class or a spell that cannot be said.
	function ns.CanThankWhisper(seen, unit)
		local last = lastOwnThank
		local _, unsaid = ns.OwnThankLine(seen, unit)
		lastOwnThank = last
		return not unsaid
	end

	function ns.ThankWhisper(seen, unit)
		local own, unsaid = ns.OwnThankLine(seen, unit)
		if unsaid then return false end
		if own then
			local to = WhisperName({ name = seen.name, unit = unit,
				targetName = not unit and seen.name or nil, guid = not unit and seen.guid or nil })
			if not to then return false end
			local chat = _G.C_ChatInfo
			local send = chat and type(chat.SendChatMessage) == "function" and chat.SendChatMessage or _G.SendChatMessage
			if type(send) ~= "function" then return false end
			return pcall(send, own, "WHISPER", nil, to) == true
		end
		local rp = ns.InCharacter
		if not (rp and rp.Pick) then return false end
		local to = WhisperName({ name = seen.name, unit = unit,
			targetName = not unit and seen.name or nil, guid = not unit and seen.guid or nil })
		if not to then return false end
		local spell = type(seen.key) == "number" and seen.key or nil
		local buff = spell and ns.BUFF_BY_ID and ns.BUFF_BY_ID[spell] or nil
		-- nothingBack: none of the lines that say something is given back.
		local entry = { name = seen.name, short = ns.ShortName(seen.name), reason = "owed", unit = unit, nothingBack = true,
			inGroup = seen.inGroup == true, gift = spell and ns.SpellNameFor(spell) or nil,
			giftKey = buff and (buff.gift or buff.key) or nil }
		local command = ns.CHANNEL_COMMANDS.WHISPER .. " " .. to
		local line, written = rp.Pick(entry, command, ns.MACRO_LIMIT)
		if type(line) ~= "string" then return false end
		local text = line:sub(#command + 3)
		if text == "" then return false end
		local chat = _G.C_ChatInfo
		local send = chat and type(chat.SendChatMessage) == "function" and chat.SendChatMessage or _G.SendChatMessage
		if type(send) ~= "function" then return false end
		if not pcall(send, text, "WHISPER", nil, to) then return false end
		if rp.Remember then rp.Remember(written) end
		return true
	end
end

---------------------------------------------------------------------------
-- friendly nameplates
--
-- A line goes out only with a press on somebody a token names now
-- (Prompt/Press.lua, HoldLine). A passer-by has one through a target, the
-- mouseover or a nameplate, and with the game's friendly nameplates off most
-- have none, so every line to a stranger is held back without a word. What I
-- say says so while it is true, with a button that turns them on; the first
-- such hold of a session says it once in chat. The setting is the game's, and
-- changes only when that button is clicked.
---------------------------------------------------------------------------

do
	local said = false

	-- The setting's name: nameplateShowFriendlyPlayers on WoW Forever and
	-- retail (Bindings_Standard.xml's FRIENDNAMEPLATES), nameplateShowFriends
	-- on the Classic clients. The first the client answers for is the one.
	ns.FRIENDLY_PLATES_CVARS = { "nameplateShowFriendlyPlayers", "nameplateShowFriends" }

	function ns.FriendlyPlatesCVar()
		local get = _G.GetCVar or (C_CVar and C_CVar.GetCVar)
		if type(get) ~= "function" then return nil end
		for _, name in ipairs(ns.FRIENDLY_PLATES_CVARS) do
			local ok, value = pcall(get, name)
			value = ok and ns.plain(value) or nil
			if value ~= nil then return name, value end
		end
	end

	local function IsOff(value) return value == "0" or value == 0 or value == false end

	-- The game's second setting, Always Show Nameplates: with it off, as retail
	-- has it from the start, nameplates show only in a fight (the client's own
	-- words for nameplateShowAll, on all five), so friendly ones switched on
	-- still tell nobody apart out of one (CurseForge, 21 December: "even after I
	-- turn them on, it still doesn't work").
	ns.PLATES_ALWAYS_CVAR = "nameplateShowAll"

	function ns.PlatesOnlyInFights()
		local get = _G.GetCVar or (C_CVar and C_CVar.GetCVar)
		if type(get) ~= "function" then return false end
		local ok, value = pcall(get, ns.PLATES_ALWAYS_CVAR)
		return ok and IsOff(ns.plain(value))
	end

	-- Off only when the client says so plainly; no answer is not "off". true:
	-- the friendly ones are off. "fights": they are on, but show only in a fight
	-- and you are out of one.
	function ns.FriendlyPlatesOff()
		local _, value = ns.FriendlyPlatesCVar()
		if IsOff(value) then return true end
		if value ~= nil and not InCombatLockdown() and ns.PlatesOnlyInFights() then return "fights" end
		return false
	end

	-- The button's work: both settings, so that one click is enough. Refused in a
	-- fight, as the client refuses it there.
	function ns.ShowFriendlyPlates()
		local off = ns.FriendlyPlatesOff()
		if InCombatLockdown() or not off then return false end
		local set = _G.SetCVar or (C_CVar and C_CVar.SetCVar)
		if type(set) ~= "function" then return false end
		local ok = true
		if off == true then ok = pcall(set, (ns.FriendlyPlatesCVar()), "1") end
		if ns.PlatesOnlyInFights() then ok = pcall(set, ns.PLATES_ALWAYS_CVAR, "1") and ok end
		return ok
	end

	-- The button's name, its tooltip and the note above it, wherever they stand
	-- (Start, Who to buff, What I say, the window's strip): what is off now.
	function ns.PlatesButton()
		return ns.FriendlyPlatesOff() == "fights" and L["Always show nameplates"] or L["Show friendly nameplates"]
	end

	-- How they are turned on, a sentence of its own after any that says they are
	-- off: the button by its name, on the page `path` is on.
	function ns.PlatesHow(path)
		return L["Type |cffffd100/manners|r and press %s on %s."]:format("|cffffd100" .. ns.PlatesButton() .. "|r",
			"|cffffd100" .. ns.TabName(path) .. "|r")
	end

	function ns.PlatesButtonDesc()
		return ns.PlatesOnlyInFights()
			and L["This turns on the game's own Always Show Nameplates, so enemy nameplates show out of a fight as well. You can turn it off again under Nameplates in the game's options."]
			or L["The game's own setting, under Nameplates in its options, where you can turn it off again."]
	end

	function ns.PlatesNote(off)
		return ns.FriendlyPlatesOff() == "fights"
			and L["Your nameplates only show in a fight. Show them all the time, so Manners can see passers-by."] or off
	end

	-- A press whose line HoldLine held back for want of a token. Said once a
	-- session, only with "Tell me in chat" on, only where a line was wanted at all and the nameplates
	-- are why: not for your own buff, nor a first buff with "only when I buff
	-- someone back" on, nor in /party or /raid to somebody outside it
	-- (ns.ChannelOpen), who gets no line whatever the nameplates say -- and
	-- anybody inside it has a party or raid token.
	function ns.NoteTokenlessHold(entry)
		if said or type(entry) ~= "table" then return end
		local speech = addon.db and addon.db.profile.speech
		if not (speech and addon.db.profile.verbose) then return end
		if not (speech and speech.enabled) or entry.reason == "self" or entry.pet or entry.cure then return end
		-- A resurrection and a courtesy carry no line either, whatever the nameplates.
		if entry.res or entry.courtesy then return end
		if speech.onlyWhenReturning and entry.reason ~= "owed" then return end
		if not ns.ChannelOpen(entry) then return end
		local off = ns.FriendlyPlatesOff()
		if not off then return end
		said = true
		local line = off == "fights"
			and L["a line was left out: your nameplates only show in a fight, so Manners cannot tell whether a stranger is in range to hear you."]
			or L["a line was left out: with friendly nameplates off, Manners cannot tell whether a stranger is in range to hear you."]
		addon:Print(line .. " " .. ns.PlatesHow("click.showPlates"))
	end
end
