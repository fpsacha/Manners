-- Manners: Pets -- now and then, a moment with your companion pet.
--
-- Asked for by the addon's owner: the hunter's Bond with my pet, for the small
-- pet that follows any class (a Panda Cub, a cat in a basket). One switch,
-- "Moments with my companion", off by default. Only the moments: a companion
-- has no health, hunger or death, so there is no care to offer.
--
-- When: at login or when it is called out (hello), after a fight of HARD_FIGHT
-- seconds with it out from the pull to the end (well done), on a quiet road (a
-- pat), standing still a while (we play), a level gained (we celebrate), an inn
-- or a city reached (a cuddle), back from the dead (it waited) and a quest
-- handed in (a treat). Each has its own switch under the master. Never in a
-- fight, a battleground or an encounter; at most one in Pace's gap (the
-- hunter's "How often moments come"), shown for SHOW seconds, never a timer.
--
-- A press targets the companion by its exact name, does the emote at it, an
-- /emote of the gesture and its answer, a line from your people with In
-- character on and lines going in /say, and puts your target back. The name
-- is the journal's (customName, else the species): a client with no journal
-- (Classic Era, Burning Crusade) cannot say which companion is out, and gets
-- no moments and no page. Which those are goes by the client, never by the API
-- being there: C_PetJournal.GetSummonedPetGUID is in the function lists of all
-- five (Ketho's BlizzardInterfaceResources), but only the other three load a
-- journal (Blizzard_Collections' tocs), so there it answers nil for ever.
--
-- The entries go through the same hooks as the hunter's (ns.Beast.*, called by
-- the prompt for any entry with `bond`); every wrap below hands anything that
-- is not a companion's to the hunter's own.

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("pets"), "Manners module API is missing")
local L = ns.L
local addon = ns.addon
local plain = ns.plain
local GetTime = _G.GetTime
local InCombatLockdown = _G.InCombatLockdown

local Beast = ns.Beast
local K = Beast.K
local Companion = {}
Beast.Companion = Companion

local C = {
	NAME = "?pet:companion",
	PRIORITY = 8.6,
	SHOW = 45,
	EXPIRE = { hello = 180, praise = 60, road = 30, play = 30, levelup = 120, home = 120, back = 120, quest = 60 },
	RANK = { levelup = 6, back = 5, praise = 4, quest = 3, hello = 2, home = 2, play = 1, road = 1 },
	HARD_FIGHT = 45,
	AFTER_FIGHT = 3,
	HELLO_AFTER = 10,
	-- Standing still this long, not away, and it wants to play.
	PLAY_AFTER = 75,
	-- After a level, a resurrection or an inn: a breath before the moment.
	SETTLE = 3,
	-- How much later the game may bring a companion back after a loading screen
	-- (Modules/MyBuffs/Companion.lua waits as long, ARRIVE).
	BACK = 8,
	-- An inn or a city counts once you have been out of one this long: walking
	-- in and out at a city's edge brings nothing.
	AWAY_FROM_REST = 600,
}
Companion.C = C
local JOURNALS = { camelot = true, mists = true, mainline = true }
Companion.HasJournal = JOURNALS[ns.Flavour and ns.Flavour.flavour] == true

local REASON = {
	road = L["pet %s"], praise = L["tell %s: well done"], hello = L["say hello to %s"],
	play = L["play with %s"], levelup = L["celebrate with %s"], home = L["cuddle %s"],
	back = L["hug %s: it waited"], quest = L["give %s a treat"],
}
-- What you do, as an /emote after your name: one of each kind, picked once a moment.
local GESTURE = {
	road = { L["scratches %s behind the ears."], L["gives %s a gentle pat on the head."],
		L["points out a butterfly to %s."] },
	praise = { L["gives %s a proud nod."], L["kneels and tells %s how brave that was."],
		L["checks %s for scrapes after the fight."] },
	hello = { L["crouches down beside %s."], L["greets %s with a soft whistle."], L["waves happily at %s."] },
	play = { L["tosses a pebble for %s to chase."], L["plays a quick game of tag with %s."],
		L["wiggles a finger for %s to pounce on."] },
	levelup = { L["lifts %s up high to celebrate."], L["does a little victory dance with %s."],
		L["tells %s the good news first."] },
	home = { L["makes a cosy spot for %s to curl up in."], L["settles down by the fire with %s."],
		L["shares a quiet moment with %s."] },
	back = { L["hugs %s, who waited the whole time."], L["finds %s waiting faithfully."],
		L["tells %s that everything is fine now."] },
	quest = { L["slips %s a little treat."], L["shares a crumb of the reward with %s."],
		L["tells %s all about the quest."] },
}
local ANSWER = { L["%s nuzzles closer."], L["%s stays close."], L["%s chirps happily."],
	L["%s does a happy little spin."], L["%s looks up adoringly."], L["%s wiggles with joy."],
	L["%s bounces around in circles."] }
-- Something said to the companion, with In character on and lines in /say: its
-- own pool first, the player's people's lines for a pet after it.
local WORDS = {
	road = { L["Who's a good little friend? You are, {name}."], L["Keep up, {name}! Not much farther."],
		L["Look at you go, {name}. Best travel company in Azeroth."] },
	praise = { L["You were so brave back there, {name}!"], L["Not a scratch on you, {name}. Good."],
		L["That was a big one, {name}. I'm proud of you."] },
	hello = { L["There you are, {name}! Did you miss me?"], L["Hello, {name}. Ready for another day?"],
		L["Good to see you, {name}. Let's go."] },
	play = { L["Go on, {name}, fetch!"], L["Tag, {name}! You're it."], L["Got you, {name}! Again?"] },
	levelup = { L["We did it, {name}! A little stronger every day."], L["Look, {name}! I'm getting better at this."],
		L["Celebration snack for you, {name}."] },
	home = { L["Rest now, {name}. We're safe here."], L["Warm fire, soft bed. Perfect, {name}?"],
		L["Curl up, {name}. We've earned this."] },
	back = { L["Sorry I scared you, {name}. I'm back."], L["You waited for me, {name}? Of course you did."],
		L["I'm alright, {name}. Don't worry."] },
	quest = { L["Half the reward is yours, {name}."], L["Here, {name}, you earned it too."],
		L["Another job done, {name}. Treat?"] },
}
local RACE_WORDS = { road = "pet", hello = "pet", play = "pet", home = "pet", praise = "petpraise",
	levelup = "petpraise", quest = "petpraise", back = "petcomfort" }
-- The emote done at it: the hunter's own, matched to the moment.
local EMOTE = { road = "road", hello = "hello", praise = "praise", play = "play", levelup = "grown",
	home = "anniversary", back = "missed", quest = "praise" }
-- The room kept for the hand-back, the longest it can be.
local BACK = "/targetlasttarget"
local CLEARED = { "type1", "macrotext1", "spell1", "unit1", "type", "macrotext", "spell", "unit",
	"type2", "type3", "type4", "type5" }

local function Profile() return addon.db and addon.db.profile end
local function Switches()
	local db = Profile()
	return type(db) == "table" and type(db.beast) == "table" and db.beast or nil
end
-- The switch, and Manners itself on.
local function Wanted()
	local db, beast = Profile(), Switches()
	return ns.ModuleActive("pets") and db ~= nil and db.enabled == true and beast ~= nil and beast.companion == true
		and Companion.HasJournal
end
Companion.Wanted = Wanted

local function Char()
	local char = addon.db and addon.db.char
	if type(char) ~= "table" then return nil end
	if type(char.companionBondAt) ~= "number" then char.companionBondAt = nil end
	return char
end

local function Pace()
	local beast = Switches()
	return K.PACE[beast and beast.companionPace] or K.PACE.sometimes
end

-- One moment's own switch, under the master (nil reads as on).
local MOMENT_SWITCH = { hello = "companionHello", praise = "companionPraise", road = "companionRoad",
	play = "companionPlay", levelup = "companionLevel", home = "companionHome", back = "companionBack",
	quest = "companionQuest" }
local function MomentOn(kind)
	local beast = Switches()
	return beast ~= nil and beast[MOMENT_SWITCH[kind]] ~= false
end

local function After(seconds, fn)
	local timer = _G.C_Timer
	if timer and type(timer.After) == "function" then timer.After(seconds, fn) end
end

local function RepaintNow()
	local prompt = ns.Prompt
	if prompt and type(prompt.Refresh) == "function" then ns.Guard("companion repaint", prompt.Refresh, prompt) end
end

---------------------------------------------------------------------------
-- which companion is out
---------------------------------------------------------------------------

-- The journal's out pet, read on every queue: one call, no pcall (busy path).
local function OutGuid()
	local journal = _G.C_PetJournal
	local read = type(journal) == "table" and journal.GetSummonedPetGUID
	if type(read) ~= "function" then return nil end
	local guid = plain(read())
	if type(guid) == "string" and guid ~= "" then return guid end
	return nil
end

-- Its name and icon, read once a pet (a guid) and again for each new moment (a
-- pet renamed keeps its guid), pcall'd: a call the client may have changed.
local named = { guid = nil, name = nil, icon = nil }
local function Out()
	local guid = OutGuid()
	if not guid then return nil end
	if named.guid ~= guid then
		named.guid, named.name, named.icon = guid, nil, nil
		local journal = _G.C_PetJournal
		if type(journal.GetPetInfoByPetID) == "function" then
			local ok, species, custom, _, _, _, _, _, name, icon = pcall(journal.GetPetInfoByPetID, guid)
			if ok then
				custom, name, icon = plain(custom), plain(name), plain(icon)
				named.name = (type(custom) == "string" and custom ~= "" and custom)
					or (type(name) == "string" and name ~= "" and name) or nil
				named.icon = icon
				if not named.icon and type(journal.GetPetInfoBySpeciesID) == "function" and plain(species) then
					local ok2, _, speciesIcon = pcall(journal.GetPetInfoBySpeciesID, plain(species))
					if ok2 then named.icon = plain(speciesIcon) end
				end
			end
		end
		-- No name yet is no answer to keep.
		if not named.name then named.guid = nil end
	end
	return named.name, named.icon
end
Companion.Out = Out

---------------------------------------------------------------------------
-- the moment
---------------------------------------------------------------------------

local moment
local clock = { afterFight = 0, quietSince = nil, pullAt = nil, outAtPull = nil, stillSince = nil,
	guid = nil, seen = false, resting = nil, died = false, leftRest = nil, lapsedAt = nil }

local function GapLeft()
	local char = Char()
	local at = char and char.companionBondAt
	if type(at) ~= "number" then return 0 end
	local since = time() - at
	if since < 0 then return 0 end
	return math.max(0, Pace().gap - since)
end

-- A moment seen, pressed or let go: the gap and the quiet stretch start again.
local function Spend(now)
	clock.quietSince = now
	local char = Char()
	if char then char.companionBondAt = time() end
end

-- The pat and the game come of nothing happening, where the others answer
-- something you did. One of them that lapsed with nobody to see it, or to press
-- a key for it, spends no gap, but is not asked again for as long as one: with
-- nobody at the keyboard it came round every two minutes.
local function OnItsOwn(kind) return kind == "road" or kind == "play" end

local function Trigger(kind, now)
	if not Wanted() or not MomentOn(kind) or GapLeft() > 0 then return end
	if moment and C.RANK[moment.kind] >= C.RANK[kind] then return end
	if OnItsOwn(kind) and clock.lapsedAt and now - clock.lapsedAt < Pace().gap then return end
	named.guid = nil
	local name = Out()
	if not name then return end
	moment = { kind = kind, at = now, name = name, guid = named.guid }
	ns.Trail("pet", "a moment with the companion: " .. kind, name)
	After(0, RepaintNow)
	After((C.EXPIRE[kind] or 60) + 0.05, RepaintNow)
end
Companion.Trigger = Trigger

-- A game call's plain answer, nil where this client has no such call.
local function Ask(name, ...)
	local fn = _G[name]
	if type(fn) ~= "function" then return nil end
	return plain(fn(...))
end

-- Why no moment may be offered now, or nil.
local function Held(now)
	if InCombatLockdown() or Ask("UnitAffectingCombat", "player") == true then return "fight" end
	if now < clock.afterFight then return "fight" end
	if ns.InBattleground and ns.InBattleground() then return "battle" end
	if Beast.InEncounter() then return "encounter" end
	if Ask("UnitIsDeadOrGhost", "player") == true or Ask("UnitOnTaxi", "player") == true then return "unable" end
	if ns.HiddenWhileMounted() then return "mounted" end
	if ns.HiddenWhileFishing() then return "fishing" end
	if ns.HiddenWhileCrafting() then return "crafting" end
	return nil
end

local function Lapsed(now)
	if not moment then return false end
	if moment.shownAt then return now - moment.shownAt >= C.SHOW end
	return now - moment.at >= (C.EXPIRE[moment.kind] or 60)
end

-- A quiet stretch on the road: out in the world, moving, not away.
local function Road(now)
	if moment or not clock.quietSince or now - clock.quietSince < Pace().road then return end
	if GapLeft() > 0 or Held(now) then return end
	if ns.Resting() == true then return end
	if Ask("IsInInstance") == true then return end
	local speed = Ask("GetUnitSpeed", "player")
	if type(speed) ~= "number" or speed <= 0 then return end
	if Ask("UnitIsAFK", "player") == true then return end
	Trigger("road", now)
end

-- Standing still a while, out in the world or in town, not away: play.
local function Idle(now)
	if moment or GapLeft() > 0 or Held(now) then clock.stillSince = nil return end
	local speed = Ask("GetUnitSpeed", "player")
	if type(speed) ~= "number" or speed > 0 or Ask("UnitIsAFK", "player") == true then
		clock.stillSince = nil
		return
	end
	if not clock.stillSince then clock.stillSince = now return end
	if now - clock.stillSince >= C.PLAY_AFTER then
		clock.stillSince = nil
		Trigger("play", now)
	end
end

-- A companion called out after login: hello. The first one seen is login's, and one
-- back within C.BACK of a loading screen is the game's doing, not a call.
local function Called(now)
	local guid = OutGuid()
	if clock.seen and guid == clock.guid then return end
	local was = clock.guid
	clock.guid = guid
	local returned = clock.enteredAt and now - clock.enteredAt < C.SETTLE + C.BACK
	if guid and clock.seen and was == nil and not returned then Trigger("hello", now) end
	clock.seen = true
end

local entry
local function Entry()
	if entry and entry.moment == moment then return entry end
	local _, icon = Out()
	entry = {
		name = C.NAME, short = moment.name, display = moment.name, petName = moment.name,
		bond = moment.kind, moment = moment, companion = true,
		buff = { key = "companion:bond", bond = true, beastInfo = { key = "companion:bond",
			name = L["A moment with your companion"], icon = icon or 136460 } },
		reason = "bond", inGroup = false, priority = C.PRIORITY,
		ranged = true, inRange = true, known = false, checked = true,
	}
	return entry
end

local function Insert(queue, made)
	local at = #queue + 1
	for i, other in ipairs(queue) do
		if type(other.priority) == "number" and other.priority > made.priority then at = i break end
	end
	table.insert(queue, at, made)
end

-- By itself (beast.companionMode "auto"): the gesture and its answer in /emote,
-- with no press on the prompt. Chat sending is a restricted call (the game
-- blocks it, with an ADDON_ACTION_BLOCKED popup, outside a hardware event), so a
-- scan or a timer never sends: the moment is parked, and the player's next key
-- press or click in the world sends it. Only a press of the prompt may target the
-- companion or speak in /say, so those stay the prompt's.
-- blocked: the game refused a send this session, moments go on the prompt.
local session = { blocked = false, sentAt = nil }
local function Auto()
	local beast = Switches()
	return beast ~= nil and beast.companionMode == "auto" and not session.blocked
end
Companion.Auto = Auto

local keys, worldHooked
-- The key frame is only shown while a moment is parked. Hiding is allowed in a
-- fight; keyboard propagation is set once at its making, out of one, and never
-- touched again (it is protected in a fight).
local function Release()
	if keys and keys:IsShown() then keys:Hide() end
end

local function DoItself(now)
	local m = moment
	local chat = _G.C_ChatInfo
	local send = chat and type(chat.SendChatMessage) == "function" and chat.SendChatMessage or _G.SendChatMessage
	moment = nil
	if type(send) ~= "function" then return end
	local pool = GESTURE[m.kind] or GESTURE.road
	local gesture = pool[math.random(#pool)]:format(m.name)
	local beast = Switches()
	if beast and beast.companionAnswer ~= false then gesture = gesture .. " " .. ANSWER[math.random(#ANSWER)]:format(m.name) end
	session.sentAt = GetTime()
	local sent = pcall(send, gesture, "EMOTE")
	if session.blocked then
		-- The game refused: the moment goes on the prompt instead.
		moment, m.parked = m, nil
		After(0, RepaintNow)
		return
	end
	if not sent then return end
	Spend(now)
	ns.Trail("pet", "a moment with the companion, by itself", m.name)
end

-- Inside a key press or a click in the world: the parked moment goes out.
local function SendParked()
	local m = moment
	Release()
	if not (m and m.parked) then return end
	if not Wanted() or not MomentOn(m.kind) then moment = nil return end
	local now = GetTime()
	if ns.SnoozeLeft and ns.SnoozeLeft(now) then return end
	if Held(now) then return end
	if Lapsed(now) or Out() ~= m.name or named.guid ~= m.guid then moment = nil return end
	if not Auto() then m.parked = nil return end
	DoItself(now)
end

local function Park()
	if moment.parked and keys then
		if not keys:IsShown() then keys:Show() end
		return
	end
	moment.parked = true
	ns.Trail("pet", "a moment with the companion, waiting for your next key press or click", moment.name)
	if not keys then
		keys = CreateFrame("Frame")
		keys:EnableKeyboard(true)
		if type(keys.SetPropagateKeyboardInput) == "function" then keys:SetPropagateKeyboardInput(true) end
		keys:SetScript("OnKeyDown", function() ns.Guard("companion key", SendParked) end)
	end
	keys:Show()
	local world = _G.WorldFrame
	if not worldHooked and type(world) == "table" and type(world.HookScript) == "function" then
		worldHooked = true
		world:HookScript("OnMouseDown", function()
			if moment and moment.parked then ns.Guard("companion click", SendParked) end
		end)
	end
end

local function OfferNow(queue, verdicts, now)
	if type(queue) ~= "table" then return queue, verdicts end
	if not Wanted() then moment = nil return queue, verdicts end
	if ns.SnoozeLeft and ns.SnoozeLeft(now) then return queue, verdicts end
	if InCombatLockdown() then return queue, verdicts end
	local prompt = ns.Prompt
	if prompt and prompt.armedForFight == true then return queue, verdicts end
	if Lapsed(now) or (moment and not MomentOn(moment.kind)) then
		if OnItsOwn(moment.kind) and not moment.shownAt then clock.lapsedAt = now end
		moment = nil
		Release()
	end
	Called(now)
	Road(now)
	Idle(now)
	if not moment or Held(now) then return queue, verdicts end
	-- Put away, or another one out, since the moment came: it is gone.
	if Out() ~= moment.name or named.guid ~= moment.guid then moment = nil return queue, verdicts end
	if Auto() then
		Park()
		return queue, verdicts
	end
	moment.parked = nil
	Insert(queue, Entry())
	if type(verdicts) ~= "table" then verdicts = {} end
	return queue, verdicts
end

local function Offer(queue, verdicts, now)
	queue, verdicts = OfferNow(queue, verdicts, now)
	-- Nothing parked (none, dropped, in a fight, held): the key frame goes.
	if keys and not (moment and moment.parked) then Release() end
	return queue, verdicts
end
Companion.Offer = Offer

---------------------------------------------------------------------------
-- the button
---------------------------------------------------------------------------

local function EmoteCommand(kind)
	local spec = K.EMOTE[EMOTE[kind] or "road"] or K.EMOTE.road
	local command = plain(_G[spec[1]])
	if type(command) ~= "string" or not command:find("^/%S+$") then command = spec[2] end
	return command
end

local function Pick(pool) return pool[math.random(#pool)] end

-- A line to it: the companion's own pool, then the player's people's, never the
-- one said last, nothing the player left out, and only one that fits.
local lastSaid
local function Words(kind, name, room)
	local db = Profile()
	local out = {}
	for _, text in ipairs(db and type(db.speech) == "table" and type(db.speech.leftOut) == "table"
		and db.speech.leftOut or {}) do
		if type(text) == "string" then out[text] = true end
	end
	local fits = {}
	for _, text in ipairs(WORDS[kind] or WORDS.road) do
		if not out[text] and text ~= lastSaid then
			local line = text:gsub("{name}", function() return name end)
			if #line <= room then fits[#fits + 1] = { line, text } end
		end
	end
	if #fits > 0 then
		local pick = Pick(fits)
		lastSaid = pick[2]
		return pick[1], pick[2]
	end
	return Beast.Words(RACE_WORDS[kind] or "pet", name, room)
end
Companion.Words = Words

-- How the press finds the companion. By its exact name first; the game echoes
-- your own emote (CHAT_MSG_TEXT_EMOTE, "You wave at Panda Cub."), and an echo
-- with no name in it is an emote that went at nobody (GitHub issue 103), so
-- from then on this session looks for it with /target, which takes a name that
-- only begins with it. Each press's outcome goes in the trail.
local aim = { loose = false, name = nil, untilAt = nil }
Companion.aim = aim
local aimWatch
local function Echo(_, _, text, sender)
	text, sender = plain(text), plain(sender)
	if not aim.untilAt or GetTime() > aim.untilAt then
		aim.untilAt = nil
		if aimWatch then aimWatch:UnregisterEvent("CHAT_MSG_TEXT_EMOTE") end
		return
	end
	if type(text) ~= "string" or type(sender) ~= "string" then return end
	local me = plain(UnitName("player"))
	if type(me) ~= "string" or not (sender == me or sender == ns.UnitFullName("player") or sender:sub(1, #me + 1) == me .. "-") then return end
	-- An echo that names somebody else is another emote of yours: keep listening.
	if not text:find(aim.name, 1, true) and (text:match("^You%s+(.*)") or ""):find("%u") then return end
	aim.untilAt = nil
	aimWatch:UnregisterEvent("CHAT_MSG_TEXT_EMOTE")
	if text:find(aim.name, 1, true) then
		ns.Trail("pet", "the emote reached the companion" .. (aim.loose and ", by /target" or ""), aim.name)
	elseif not aim.loose then
		aim.loose = true
		ns.Trail("pet", "the emote went at nobody: its exact name found no companion; next time by /target", aim.name)
	else
		ns.Trail("pet", "the emote went at nobody, by /target too", aim.name)
	end
end
local function WatchEcho(name)
	if type(name) ~= "string" then return end
	if not aimWatch then
		aimWatch = CreateFrame("Frame")
		aimWatch:SetScript("OnEvent", function(...) ns.Guard("companion echo", Echo, ...) end)
	end
	aim.name, aim.untilAt = name, GetTime() + 2
	aimWatch:RegisterEvent("CHAT_MSG_TEXT_EMOTE")
end

-- The macro: the companion targeted by name, the emote at it, the gesture and
-- its answer, the line when it may go and fits, your target back.
local function Macro(made)
	local m, name = made.moment, made.petName
	if not (m and type(name) == "string") then return nil end
	local lines = { (aim.loose and "/target " or "/targetexact ") .. name, EmoteCommand(m.kind) }
	local emote = "/" .. ns.CHANNEL_COMMANDS.EMOTE .. " "
	m.gesture = m.gesture or Pick(GESTURE[m.kind] or GESTURE.road)
	m.answer = m.answer or Pick(ANSWER)
	local gesture = m.gesture:format(name)
	local beast = Switches()
	local answer = (beast and beast.companionAnswer ~= false) and (" " .. m.answer:format(name)) or ""
	local used = #table.concat(lines, "\n") + 1 + #BACK + 1
	local n = #lines
	if used + #emote + #gesture + #answer <= ns.MACRO_LIMIT then
		lines[n + 1] = emote .. gesture .. answer
	elseif used + #emote + #gesture <= ns.MACRO_LIMIT then
		lines[n + 1] = emote .. gesture
	end
	local said, source
	if lines[n + 1] and beast and beast.companionWords ~= false and Beast.VoiceOpen() then
		local say = "/" .. ns.CHANNEL_COMMANDS.SAY .. " "
		local room = ns.MACRO_LIMIT - (used + #lines[n + 1] + 1) - #say
		if m.line == nil then
			m.line, m.source = Words(m.kind, name, room)
			if m.line == nil then m.line = false end
		end
		if m.line and #m.line <= room then
			said, source = m.line, m.source
			lines[n + 2] = say .. said
		end
	end
	-- With the companion your target already, there is nothing to hand back.
	if not (plain(UnitName("target")) == name and plain(UnitIsPlayer("target")) == false) then
		lines[#lines + 1] = ns.Prompt.lib.HandBack()
	end
	return table.concat(lines, "\n"), said, source
end
Companion.Macro = Macro

-- Answered, by a press or a "not now". One that stood only in the list spends
-- the gap here, as the prompt's did when it was first shown.
local function Answered()
	if moment and not moment.shownAt then Spend(GetTime()) end
	moment = nil
end

local function Arm(R, S, made)
	local macro, said, source
	local prompt = ns.Prompt
	if not InCombatLockdown() and not (prompt and prompt.armedForFight == true) and made.moment == moment then
		macro, said, source = Macro(made)
	end
	local applied = table.concat({ "companion", tostring(made.bond), tostring(macro) }, "\1")
	if applied == S.appliedKey then return end
	S.armed = nil
	S.phraseKey, S.phraseText, S.phraseArmed, S.phraseSource = nil, nil, nil, nil
	S.phraseHeld = nil
	S.barText, S.barSpoke, S.barSource = nil, nil, nil
	S.barHeld = nil
	if macro then
		R.button:SetAttribute("type1", "macro")
		R.button:SetAttribute("macrotext1", macro)
		R.button:SetAttribute("type", "macro")
		R.button:SetAttribute("macrotext", macro)
		ns.Prompt.lib.SilenceOtherButtons(R)
	else
		for _, attribute in ipairs(CLEARED) do R.button:SetAttribute(attribute, nil) end
	end
	S.beastMacro, S.beastSaid, S.beastSource = macro, said, source
	if not S.isRow then
		local m = made.moment
		if m and m == moment and not m.shownAt and macro then
			m.shownAt = GetTime()
			Spend(m.shownAt)
			After(C.SHOW + 0.05, RepaintNow)
		end
		ns.lastMacro = macro or "[companion, not armed]"
		ns.SyncMacroSlot(nil)
	end
	S.appliedKey = applied
end

local function Pressed(S, ran)
	if type(ran) ~= "string" or ran ~= S.beastMacro then return end
	local m = S.current.moment
	if S.beastSaid and S.beastSource and ns.InCharacter and ns.InCharacter.Remember then
		ns.InCharacter.Remember(S.beastSource)
	end
	if moment == m then Answered() end
	ns.Trail("pet", "a moment with the companion, from " .. (S.isRow and "the list" or "the prompt"), S.current.petName)
	WatchEcho(S.current.petName)
	S.beastMacro, S.beastSaid, S.beastSource = nil, nil, nil
	if not S.isRow then ns.Prompt:StopAttention() end
	After(0, RepaintNow)
end

local function LetGo(fromRow)
	Answered()
	local db = Profile()
	if db and db.verbose then addon:Print(L["Right-click: not now."]) end
	if not fromRow and ns.Prompt then ns.Prompt:StopAttention() end
	RepaintNow()
end

-- Each hook the prompt calls on a pet entry: a companion's here, the rest to
-- the hunter's own.
do
	local function Mine(made) return type(made) == "table" and made.companion == true end
	local reason, tooltip, summary, clicks = Beast.Reason, Beast.TooltipLine, Beast.Summary, Beast.ClickLines
	local pressed, dismissEntry, dismissName = Beast.Pressed, Beast.DismissEntry, Beast.DismissName
	local live, arm = Beast.Live, ns.BeastArm
	function Beast.Reason(made)
		if Mine(made) then return (REASON[made.bond] or REASON.road):format(tostring(made.petName)) end
		return reason(made)
	end
	function Beast.TooltipLine(made)
		if Mine(made) then return L["A moment with your companion, now and then. Letting it pass costs nothing."] end
		return tooltip(made)
	end
	function Beast.Summary(made)
		if not Mine(made) then return summary(made) end
		local out = { L["A moment with %s: a press does an emote for it. Your target stays as it is."]:format(tostring(made.petName)) }
		local m = made.moment
		local beast = Switches()
		if m and m.line and beast and beast.companionWords ~= false and Beast.VoiceOpen() then out[2] = L["Says: |cffffffff%s|r"]:format(m.line) end
		return out
	end
	function Beast.ClickLines(made)
		if Mine(made) then return { L["Right-click: not now."] } end
		return clicks(made)
	end
	function Beast.Pressed(S, ran)
		if Mine(S.current) then return Pressed(S, ran) end
		return pressed(S, ran)
	end
	function Beast.DismissEntry(made, fromRow)
		if Mine(made) then return LetGo(fromRow) end
		return dismissEntry(made, fromRow)
	end
	function Beast.DismissName(name, S)
		if name == C.NAME then return LetGo(S and S.isRow) end
		return dismissName(name, S)
	end
	-- A class with nothing else to press still builds its queue for a moment.
	function Beast.Live()
		if live() then return true end
		return Wanted()
	end
	function ns.BeastArm(R, S, made)
		if Mine(made) then return Arm(R, S, made) end
		return arm(R, S, made)
	end
end

---------------------------------------------------------------------------
-- events and the queue
---------------------------------------------------------------------------

-- Resting or not, as the client says it now: an inn or a city reached after
-- long enough out of one brings the cuddle, on foot or by a loading screen.
local function Rested(resting, now)
	if resting and clock.resting == false and clock.leftRest and now - clock.leftRest >= C.AWAY_FROM_REST then
		-- The game brings the companion back a moment after a loading screen: asked
		-- once more where it is not out yet.
		local function Home()
			if clock.resting then ns.Guard("companion home", Trigger, "home", GetTime()) end
		end
		After(C.SETTLE, function()
			Home()
			if not Out() then After(C.BACK, Home) end
		end)
	end
	if not resting and clock.resting ~= false then clock.leftRest = now end
	clock.resting = resting
end

local frame, listening
local function OnEvent(_, event, first, second)
	local now = GetTime()
	if event == "PLAYER_REGEN_DISABLED" then
		Release()
		clock.pullAt, clock.outAtPull, clock.quietSince = now, OutGuid(), nil
	elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
		-- Our own send, just made: the game will not take it by itself.
		if (first == "Manners" or first == "Manners_Pets") and session.sentAt and now - session.sentAt < 2
			and not session.blocked then
			session.blocked = true
			ns.Trail("pet", "the game blocked the /emote by itself (" .. tostring(second)
				.. "): moments go on the prompt this session")
		end
	elseif event == "PLAYER_REGEN_ENABLED" then
		clock.afterFight, clock.quietSince = now + C.AFTER_FIGHT, now
		local was = clock.outAtPull
		if was and OutGuid() == was and clock.pullAt and now - clock.pullAt >= C.HARD_FIGHT then Trigger("praise", now) end
		clock.pullAt, clock.outAtPull = nil, nil
		After(C.AFTER_FIGHT + 0.05, RepaintNow)
	elseif event == "PLAYER_ENTERING_WORLD" then
		clock.quietSince, clock.stillSince, clock.enteredAt = now, nil, now
		-- Where a login or a reload finds you is where you were.
		if first == true or second == true then clock.resting = nil end
		Rested(Ask("IsResting") == true, now)
		if first == true and OutGuid() then
			After(C.HELLO_AFTER, function() ns.Guard("companion hello", Trigger, "hello", GetTime()) end)
		end
	elseif event == "PLAYER_LEVEL_UP" then
		After(C.SETTLE, function() ns.Guard("companion level", Trigger, "levelup", GetTime()) end)
	elseif event == "QUEST_TURNED_IN" then
		Trigger("quest", now)
	elseif event == "PLAYER_UPDATE_RESTING" then
		Rested(Ask("IsResting") == true, now)
	elseif event == "PLAYER_DEAD" then
		clock.died = true
	elseif event == "PLAYER_UNGHOST" or event == "PLAYER_ALIVE" then
		if clock.died and Ask("UnitIsDeadOrGhost", "player") ~= true then
			clock.died = false
			After(C.SETTLE, function() ns.Guard("companion back", Trigger, "back", GetTime()) end)
		end
	end
end

-- The frame is made the first time the switch is found on: a character that
-- never turns it on gets nothing from this file but a comparison.
local function Listen(on)
	if not on then
		if frame then frame:UnregisterAllEvents() end
		listening = false
		return
	end
	if not Wanted() then return end
	if not frame then
		frame = CreateFrame("Frame")
		frame:SetScript("OnEvent", function(...) ns.Guard("companion event", OnEvent, ...) end)
	end
	frame:RegisterEvent("PLAYER_REGEN_DISABLED")
	frame:RegisterEvent("PLAYER_REGEN_ENABLED")
	frame:RegisterEvent("PLAYER_ENTERING_WORLD")
	frame:RegisterEvent("ADDON_ACTION_BLOCKED")
	frame:RegisterEvent("ADDON_ACTION_FORBIDDEN")
	for _, event in ipairs({ "PLAYER_LEVEL_UP", "QUEST_TURNED_IN", "PLAYER_UPDATE_RESTING", "PLAYER_DEAD",
		"PLAYER_UNGHOST", "PLAYER_ALIVE" }) do
		frame:RegisterEvent(event)
	end
	listening = true
end
After(1, function() ns.Guard("companion start", Listen, true) end)

function Companion.Suspend()
	Listen(false)
	moment = nil
	Release()
end

function Companion.Resume() Listen(true) end

do
	local Build = ns.BuildQueue
	function ns.BuildQueue(watch)
		local queue, verdicts = Build(watch)
		if not Wanted() then return queue, verdicts end
		-- An import or profile switch can turn it back on without a click.
		if not listening then Listen(true) end
		return Offer(queue, verdicts, GetTime())
	end
end

-- /manners debug and the full check-up: the switch, who is out, the moment
-- waiting and the gap, after the hunter's own lines.
do
	local lines = ns.BeastLines
	function ns.BeastLines(now)
		local out = lines and lines(now) or {}
		local beast = Switches()
		if not (beast and beast.companion == true) then return out end
		now = now or GetTime()
		out[#out + 1] = L["moments with your companion: on, out now: |cffffffff%s|r"]:format(tostring(Out() or "-"))
		if moment then
			local left = moment.shownAt and C.SHOW - (now - moment.shownAt) or (C.EXPIRE[moment.kind] or 60) - (now - moment.at)
			out[#out + 1] = L["a moment with your companion: %s, %ds left"]:format(moment.kind, math.max(0, math.floor(left)))
		end
		local gap = GapLeft()
		if gap > 0 then out[#out + 1] = L["next moment with your companion in %s"]:format(ns.TimeText(gap)) end
		if session.blocked then
			out[#out + 1] = "by itself: the game blocked the /emote, so moments go on the prompt this session"
		elseif moment and moment.parked then
			out[#out + 1] = "by itself: a moment waits for your next key press or click out of a fight"
		end
		return out
	end
end

-- For /manners debug and the tests.
function Companion.State()
	return { moment = moment and moment.kind or nil, name = moment and moment.name or nil, gap = GapLeft() }
end
