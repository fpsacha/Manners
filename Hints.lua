-- Manners -- things said once, so a default does not read as a fault.
--
-- The first of them: your own buffs wait while the game calls you resting, in
-- a city or an inn (Queue.lua, HeldBackExceptList: "resting"; Who to buff,
-- Remind me of my own buffs in cities and inns, off). Most players log in at an inn, and a warlock
-- wrote on CurseForge that with no Demon Armor at login "the addon dont pop up
-- to buff". The rule stands (nobody needs Inner Fire at the auction house);
-- what was missing is anybody saying so. Said once a character, a little
-- after the screen is up, and only when something of yours is in fact missing.
-- The second and third, ns.UnnamedBuffHint and ns.UnmatchedBuffHint, are below, and the
-- key a removed control left behind (ns.LostKeyHint).

local addonName, ns = ...
local L = ns.L

-- How long after the world loads the line is said: the first scans are over
-- and the login's own chat lines have gone by.
local AFTER = 12

-- Whether a buff of yours would be on the prompt now, were you not resting:
-- any family of your class's own whose verdict names a spell to cast, or the
-- buff you give everybody, missing on yourself (a druid's Mark of the Wild, a
-- priest's Fortitude: Queue.lua, SelfEntry, held back by the same answer).
local function SomethingOfYours(profile, now)
	local name = ns.UnitFullName("player")
	if not name then return false end
	local ctx = { name = name, now = now, whenBuffed = "skip" }
	for _, family in ipairs(ns.KnownOwnFamilies()) do
		if ns.OwnVerdict(family, ctx) then return true end
	end
	return ns.SelfBuffFirst(profile, now, true) ~= nil
end

-- Says it, when it applies and has not been said to this character; true when
-- it was said. Never in a fight, never with Myself off (MyselfHeldBack
-- answers something else then), never with nothing of yours missing. Nor with
-- Manners switched off or snoozed: nothing would come up on leaving, and the
-- once is kept for a login where the line is true.
function ns.RestingHint(now)
	local db = ns.db
	if not (db and db.profile and db.char) then return false end
	local hints = db.char.hints
	if type(hints) == "table" and hints.resting then return false end
	if not db.profile.enabled or ns.SnoozeLeft(now) then return false end
	-- Nor with Hide all Manners messages on: the line would be dropped
	-- (Core.lua, addon:Print), and must not be counted as said.
	if db.profile.silentChat == true then return false end
	if ns.MyselfHeldBack(db.profile, now) ~= "resting" then return false end
	if not SomethingOfYours(db.profile, now) then return false end
	if type(hints) ~= "table" then
		hints = {}
		db.char.hints = hints
	end
	hints.resting = true
	ns.addon:Print(L["Your own buffs wait while you rest in a city or an inn, and come up when you leave. To be reminded there too, switch on %s (%s)."]:format(
		"|cffffd100" .. L["Remind me of my own buffs in cities and inns"] .. "|r", "|cffffd100" .. ns.TabName("who.ownCities") .. "|r"))
	return true
end

-- The second: somebody's class buff landed on you and the game gave no token
-- for the caster (Favours.lua, Sight), so there is nobody to buff back. On
-- WoW Forever, with no combat log, a stranger is named only through a token,
-- and with the game's friendly nameplates off, as a fresh install has them, a
-- passer-by has none: the buff came, and nothing came up and nothing was
-- said. Said once a session, on three sessions a character at most
-- (`hints.unnamed` counts them), and only when the nameplates are why: out of
-- a fight, where a caster withheld looks the same as none, and with the
-- client saying plainly that they are off.
local UNNAMED_SESSIONS = 3
local unnamedSaid = false
-- Whether its line went out this session: the short one below then stays quiet.
local platesSaid = false

-- Nothing learned to give back (below the first buff, or a class with none) and
-- no thank-you on: who buffed you changes nothing, so neither line below is said
-- and this one is, also when the game did name them (CurseForge, 21 December:
-- a character with no buff yet, sent to the nameplates by the line below). Once
-- a session, three sessions a character at most, with the switch that helps.
local nothingSaid = false

local function NothingToGive(db)
	local prompt = type(db.profile.prompt) == "table" and db.profile.prompt or {}
	return ns.caps.class ~= nil and ns.caps.anyKnown ~= true
		and prompt.thankEmote ~= true and prompt.thankWhisper ~= true
end

-- `unnamed`: the game did not say who it was, so /thank alone would thank nobody.
function ns.NothingToGiveHint(unnamed)
	if nothingSaid then return false end
	local db = ns.db
	if not (db and db.profile and db.char) then return false end
	if InCombatLockdown() or db.profile.silentChat == true or db.profile.enabled == false
		or db.profile.verbose ~= true or not NothingToGive(db) then return false end
	nothingSaid = true
	local hints = db.char.hints
	if type(hints) ~= "table" then
		hints = {}
		db.char.hints = hints
	end
	local told = type(hints.nothing) == "number" and hints.nothing or 0
	if told >= UNNAMED_SESSIONS then return false end
	hints.nothing = told + 1
	if unnamed and db.profile.prompt.thankUnseen ~= true then
		ns.addon:Print(L["Somebody buffed you, but this character knows no buff to give back. %s and %s, both on %s (|cffffd100/manners|r), thank them instead."]:format(
			"|cffffd100" .. L["/thank people who buff me"] .. "|r",
			"|cffffd100" .. L["Thank them even when I can't see who it was"] .. "|r",
			"|cffffd100" .. ns.TabName("click.thankEmote") .. "|r"))
		return true
	end
	ns.addon:Print(L["Somebody buffed you, but this character knows no buff to give back. %s on %s (|cffffd100/manners|r) thanks them instead."]:format(
		"|cffffd100" .. L["/thank people who buff me"] .. "|r",
		"|cffffd100" .. ns.TabName("click.thankEmote") .. "|r"))
	return true
end

-- Whether a buff back is something this player gives a stranger at all: a rogue has no
-- buff, a warrior's shout reaches his group alone, and People who buff me can be off.
-- Where it is not, the lines below speak of the name and the thanks, and not of a buff
-- the nameplates would never have brought.
local function NothingGoesBack(db)
	return #ns.CastableBuffs() == 0 or ns.OnlyReachesGroup() or db.profile.sources.owed ~= true
end

-- Friendly nameplates on, but shown only in a fight: both lines below say that
-- one instead, which names the same button (Speech.lua, ns.PlatesButton).
local function FightsLine()
	return L["Manners could not tell who buffed you: your nameplates only show in a fight. %s on %s (|cffffd100/manners|r) shows them all the time."]
end

-- The line names what can be done: the nameplates, and, for a player who
-- thanks with an emote, Thank them even when I can't see who it was. With
-- that on, and the caster plainly nobody (`unseen`, Favours.lua's Sight: not
-- withheld), it says the emote thanks them where it may, never that nothing
-- could be done.
function ns.UnnamedBuffHint(unseen)
	if unnamedSaid then return false end
	local db = ns.db
	if not (db and db.profile and db.char) then return false end
	if InCombatLockdown() or db.profile.silentChat == true or db.profile.verbose ~= true then return false end
	local off = ns.FriendlyPlatesOff()
	if not off then return false end
	if NothingToGive(db) then return ns.NothingToGiveHint(true) end
	local hints = db.char.hints
	local told = type(hints) == "table" and type(hints.unnamed) == "number" and hints.unnamed or 0
	unnamedSaid = true
	if told >= UNNAMED_SESSIONS then return false end
	if type(hints) ~= "table" then
		hints = {}
		db.char.hints = hints
	end
	hints.unnamed = told + 1
	platesSaid = true
	-- Start's button is there once a line has named it (Options/Start.lua, platesHidden).
	ns.platesPointed = true
	local plates = "|cffffd100" .. ns.PlatesButton() .. "|r"
	local start = "|cffffd100" .. ns.TabName("general.startShowPlates") .. "|r"
	if off == "fights" then
		ns.addon:Print(FightsLine():format(plates, start))
		return true
	end
	local prompt = type(db.profile.prompt) == "table" and db.profile.prompt or {}
	if NothingGoesBack(db) then
		if prompt.thankEmote == true and prompt.thankUnseen ~= true then
			ns.addon:Print(L["Manners could not tell who buffed you, so nobody was thanked: friendly nameplates are off. %s on %s (|cffffd100/manners|r) turns them on, or %s on %s thanks them with your emote all the same."]:format(
				plates, start, "|cffffd100" .. L["Thank them even when I can't see who it was"] .. "|r",
				"|cffffd100" .. ns.TabName("click.thankUnseen") .. "|r"))
		else
			ns.addon:Print(L["Manners could not tell who buffed you: friendly nameplates are off, so the game does not say. %s on %s (|cffffd100/manners|r) turns them on."]:format(
				plates, start))
		end
		return true
	end
	-- With Ask me before thanking on (ThankPress.lua) the emote waits for a press.
	if prompt.thankEmote == true and prompt.thankUnseen == true and unseen == true and prompt.thankAsk == true then
		ns.addon:Print(L["Somebody just buffed you, but with friendly nameplates off the game would not say who. The prompt offers to thank them with your emote, but Manners cannot buff them back: %s on %s (|cffffd100/manners|r) turns them on."]:format(
			plates, start))
	elseif prompt.thankEmote == true and prompt.thankUnseen == true and unseen == true then
		ns.addon:Print(L["Somebody just buffed you, but with friendly nameplates off the game would not say who. Manners thanks them with your emote where it may, but cannot buff them back: %s on %s (|cffffd100/manners|r) turns them on."]:format(
			plates, start))
	elseif prompt.thankEmote == true and prompt.thankUnseen ~= true then
		ns.addon:Print(L["Somebody just buffed you, but with friendly nameplates off the game would not say who, so Manners cannot buff them back or thank them. %s on %s (|cffffd100/manners|r) turns them on, or %s on %s thanks them with your emote all the same."]:format(
			plates, start, "|cffffd100" .. L["Thank them even when I can't see who it was"] .. "|r",
			"|cffffd100" .. ns.TabName("click.thankUnseen") .. "|r"))
	else
		ns.addon:Print(L["Somebody just buffed you, but with friendly nameplates off the game would not say who, so Manners cannot buff them back. %s on %s (|cffffd100/manners|r) turns them on."]:format(
			plates, start))
	end
	return true
end

-- The third: the game and every certain Manners signal left a buff's caster
-- unnamed. Said once a session, only while chat commentary is on, in words that
-- describe the limit without presenting it as an error, and that say what to do
-- about it (CurseForge: "It keeps telling me ... What am I doing wrong?"). With
-- the nameplates off that is the button that turns them on, unless the longer
-- line above went out this session; with them on it is nothing.
local unmatchedSaid = false

local function CandidateAlreadyOffered(seen)
	local prompt = ns.Prompt
	if not (prompt and type(prompt.Showing) == "function") then return false end
	local ok, showing = pcall(prompt.Showing, prompt)
	if not (ok and type(showing) == "table" and type(showing.name) == "string") then return false end
	for _, candidate in pairs(type(seen) == "table" and seen.candidates or {}) do
		if candidate.name == showing.name and (candidate.inGroup or candidate.sameParty) then return true end
	end
	return false
end

function ns.UnmatchedBuffHint(_, seen)
	if unmatchedSaid then return false end
	local db = ns.db
	if not (db and db.profile and db.char) then return false end
	if InCombatLockdown() or db.profile.silentChat == true or db.profile.enabled == false
		or db.profile.verbose ~= true or CandidateAlreadyOffered(seen) then return false end
	if NothingToGive(db) then return ns.NothingToGiveHint(true) end
	unmatchedSaid = true
	local off = ns.FriendlyPlatesOff()
	if off then
		if platesSaid then return false end
		ns.platesPointed = true
		local line = off == "fights" and FightsLine()
			or L["Manners could not tell who buffed you: friendly nameplates are off, so the game does not say. %s on %s (|cffffd100/manners|r) turns them on."]
		ns.addon:Print(line:format(
			"|cffffd100" .. ns.PlatesButton() .. "|r",
			"|cffffd100" .. ns.TabName("general.startShowPlates") .. "|r"))
		return true
	end
	ns.addon:Print(L["Manners could not tell who buffed you this time: they were out of sight, or more than one person could have cast it. There is nothing you need to switch on."])
	return true
end

-- The combat prompt had a key of its own in 1.16.1 and 1.16.2, gone since: it raised
-- an error in a fight and could not follow the prompt. The game keeps a key bound to
-- it, which then does nothing and has no row left in Key Bindings to say so. Said once
-- a character, with what does put a spell on a key in a fight; the binding is the
-- player's, and is left alone.
function ns.LostKeyHint()
	local db = ns.db
	if not (db and db.profile and db.char) or db.profile.silentChat == true or InCombatLockdown() then return false end
	local hints = db.char.hints
	if type(hints) == "table" and hints.momentKey then return false end
	local key = type(GetBindingKey) == "function" and ns.plain((GetBindingKey("CLICK MannersMoment:LeftButton"))) or nil
	local page = ns.TabName("appearance.fightKeySpell")
	if type(key) ~= "string" or key == "" or page == "" then return false end
	if type(hints) ~= "table" then
		hints = {}
		db.char.hints = hints
	end
	hints.momentKey = true
	local text = type(GetBindingText) == "function" and ns.plain(GetBindingText(key)) or nil
	ns.addon:Print(L["%s was the combat prompt's key and does nothing now: the prompt is clicked. For a spell on a key in a fight, see %s on %s (|cffffd100/manners|r)."]:format(
		"|cffffd100" .. (type(text) == "string" and text ~= "" and text or key) .. "|r",
		"|cffffd100" .. L["In a fight, my key casts"] .. "|r", "|cffffd100" .. page .. "|r"))
	return true
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("PLAYER_ENTERING_WORLD")
watcher:SetScript("OnEvent", function()
	if not (C_Timer and C_Timer.After) then return end
	C_Timer.After(AFTER, function()
		ns.Guard("resting hint", function() ns.RestingHint(GetTime()) end)
		ns.Guard("lost key hint", ns.LostKeyHint)
	end)
end)
