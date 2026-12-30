-- Manners -- a companion pet kept out (1.11.16), under Myself on Who to buff:
-- Buffs.lua's `pet` family, off until it is turned on.
--
-- Two kinds of pet, by client:
--
--   the pet journal (Forever)  most of Forever's pets are taught once by their
--       item and live in the journal after. Manners brings one out itself, with
--       no press: C_PetJournal.SummonPetByGUID, or SummonRandomPet for a
--       favourite or any pet (Which pet, which also lists every pet of the
--       journal by name: Pet.Choices). Whether one is out is the journal's
--       own word (GetSummonedPetGUID). Should the game refuse it (a try that
--       brings nothing out, three times running, or ADDON_ACTION_FORBIDDEN or
--       _BLOCKED naming Manners), the journal is left to the player for the
--       session.
--   the pet journal alone (Mists and retail)  every pet there lives in the
--       journal and none is used from the bags, so the family has no rows
--       (`journalOnly`, at the end of this file). Brought out as Forever's is,
--       by the same calls, which no client keeps to its own code: each one's
--       /summonpet, /randompet and /randomfavoritepet, and its journal
--       window's own buttons, make them from plain Lua. Two holds of its own:
--       a pet battle, and the air (a druid's Flight Form is no mount).
--   a pet used from the bags (Classic Era and Burning Crusade, a handful on
--       Forever: Pets.lua)  a press, on the prompt, as food is: /use item:<id>.
--       No call says whether one is out, so Manners keeps its own count: out
--       once the use of one is seen (UNIT_SPELLCAST_SUCCEEDED), gone at death,
--       a loading screen (a /reload keeps it) or a flight, and put away when
--       the same item is used again while it is out (the item is a toggle).
--
-- Never in a fight, a dungeon, a raid, a battleground or an arena; never
-- mounted, stealthed, dead, flying, in a vehicle or casting; and a pet the
-- player put away stays away until they bring one out again. A moment's wait
-- after a loading screen, a landing or a resurrection lets the game settle.
--
-- Kept per character (db.char.pet): the bag pet out (its spell key), whether
-- the player put the pet away, the journal pet last out (its GUID), and which
-- kind was out last ("journal" or the bag pet's key), so a turtle egg used
-- last is offered again rather than the journal's.

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("mybuffs"), "Manners module API is missing")
local addon = ns.addon
local plain = ns.plain

local Pet = {}
ns.Pet = Pet

-- Seconds between two journal summons; how long a summon has to bring a pet
-- out before it counts as refused; how many refusals in a row leave the
-- journal to the player; the wait after a landing or a resurrection; and the
-- longer one after a login or a loading screen where the pets live in the journal
-- (family.journal), whose pet the game brings back itself: a summon in that moment
-- puts it away again (12 of the 20 over five weeks of one player's needed a second).
local TRY_EVERY, CHECK_AFTER, GIVE_UP, SETTLE, ARRIVE = 10, 3, 3, 2, 8
Pet.TRY_EVERY, Pet.CHECK_AFTER, Pet.GIVE_UP, Pet.SETTLE = TRY_EVERY, CHECK_AFTER, GIVE_UP, SETTLE

-- This session's journal state: the last try, whether it is being judged,
-- refusals in a row, refused for the session, the quiet after a loading
-- screen, and whether a summon of ours is running (the hook below takes the
-- player's own dismissals, not ours).
local session = { lastTry = -math.huge, judging = nil, failures = 0, refused = false, quietUntil = 0,
	ours = false, standing = nil }
Pet.session = session

-- Whether this client's pets all live in the journal (Mists and retail: the
-- family has no bag rows). Found at the end of this file, and Pet.journalOnly.
local journalOnly = false

-- This character's pet family (Buffs.lua), or nil where there is none.
local function Family()
	for _, family in ipairs(ns.GetOwnFamilies() or {}) do
		if family.pet then return family end
	end
	return nil
end
Pet.Family = Family

-- db.char.pet, made on first write.
local function Char(create)
	local char = addon.db and addon.db.char
	if type(char) ~= "table" then return nil end
	if type(char.pet) ~= "table" then
		if not create then return nil end
		char.pet = {}
	end
	return char.pet
end

-- The client's pet journal, where it has one.
local function Journal()
	local journal = _G.C_PetJournal
	if type(journal) == "table" and type(journal.GetSummonedPetGUID) == "function" then return journal end
	return nil
end

-- Whether a journal pet is out: true with its GUID, false, nil for the game
-- will not say.
local function JournalOut()
	local journal = Journal()
	if not journal then return false end
	local ok, guid = pcall(journal.GetSummonedPetGUID)
	if not ok then return nil end
	local value = plain(guid)
	if issecretvalue and issecretvalue(guid) then return nil end
	if type(value) == "string" and value ~= "" then return true, value end
	return false
end
Pet.JournalOut = JournalOut

-- How many pets the journal holds, 0 where it has none.
local function Owned()
	local journal = Journal()
	if not (journal and type(journal.GetNumPets) == "function") then return 0 end
	local ok, _, owned = pcall(journal.GetNumPets)
	owned = ok and plain(owned) or nil
	return type(owned) == "number" and owned or 0
end

-- Whether the journal has a pet for Manners to bring out (Options/Shared.lua
-- shows the switch for it).
function ns.PetJournalOwned()
	local family = Family()
	return family ~= nil and family.journal == true and Owned() > 0
end

-- Whether a bag pet is in the bags.
local function InBags(spell)
	local count = C_Item and C_Item.GetItemCount
	local n = type(count) == "function" and plain(count(spell.item)) or nil
	return type(n) == "number" and n > 0
end

-- The summon spell of every bag pet, to its spell entry (Buffs.lua): no two pets of
-- one client share a summon.
local bySpell
local function BagPet(spellId)
	if not bySpell then
		bySpell = {}
		local family = Family()
		for _, spell in ipairs(family and family.spells or {}) do bySpell[spell.ranks[1]] = spell end
	end
	return bySpell[spellId]
end

-- Whether a pet is out: true with the bag pet's spell when it is one, false,
-- nil for the game will not say (Core.lua, ReadOwnFamily). The journal's word
-- first, then Manners' own count of the bag pet.
function ns.ReadPet(family)
	if family.journal then
		local out = JournalOut()
		if out == nil then return nil end
		if out then return true end
	end
	local mine = Char()
	local spell = mine and ns.FindOwnSpell(mine.out)
	if spell and spell.family == family then return true, spell end
	return false
end

-- Whether a dungeon, a raid, a battleground or an arena.
local function Instanced()
	if type(_G.IsInInstance) ~= "function" then return false end
	local inside, kind = _G.IsInInstance()
	if plain(inside) ~= true then return false end
	kind = plain(kind)
	return kind == "party" or kind == "raid" or kind == "pvp" or kind == "arena"
end

local function Yes(fn, ...)
	return type(fn) == "function" and plain(fn(...)) == true
end

-- Whether a pet battle is on (Mists and retail): the game puts your pet away
-- for it, lets none be brought out (the journal's own summon button is locked
-- by the same question) and brings yours back after.
local function InPetBattle()
	local battles = _G.C_PetBattles
	return type(battles) == "table" and Yes(battles.IsInBattle)
end

-- A mage's Familiar scroll on Forever (Buffs.lua, the familiar family) is a
-- pet of its own that a journal pet would replace: its auras, the Cat, Frog
-- and Rat (a player's report: the deployer put the Rat away).
local FAMILIAR_AURAS = { 1302303, 1302285, 1296202 }
local function FamiliarUp()
	local read = _G.C_UnitAuras and _G.C_UnitAuras.GetUnitAuraBySpellID
	if type(read) ~= "function" then return false end
	for _, id in ipairs(FAMILIAR_AURAS) do
		if plain(read("player", id)) ~= nil then return true end
	end
	return false
end

-- Why no pet is brought out or offered just now, or nil (Core.lua,
-- OwnVerdict): "dismissed" (the player put it away), "instance", "mounted",
-- "petbusy" (dead, flying, in a vehicle, stealthed, casting, or a moment after
-- a loading screen), and where the journal is all there is "petbattle".
function ns.PetHold(now)
	local mine = Char()
	-- Put away, by the count of an item no longer taken for a pet (Pets.lua: a
	-- quest's lantern): no pet of yours was, and none came out until one was
	-- brought out by hand.
	if mine and mine.dismissed and mine.last and mine.last ~= "journal" and not ns.FindOwnSpell(mine.last) then
		mine.dismissed, mine.last = nil, nil
	end
	if mine and mine.dismissed then return "dismissed" end
	if Instanced() then return "instance" end
	if Yes(_G.IsMounted) then return "mounted" end
	if (now or GetTime()) < session.quietUntil then return "petbusy" end
	if ns.Flavour.flavour == "camelot" and FamiliarUp() then return "petbusy" end
	if Yes(_G.UnitIsDeadOrGhost, "player") or Yes(_G.UnitOnTaxi, "player") or Yes(_G.UnitInVehicle, "player")
		or Yes(_G.IsStealthed) then
		return "petbusy"
	end
	-- Mists and retail: not in a pet battle, nor in the air, where a druid's
	-- Flight Form is no mount and a summon that brings nothing out would count
	-- towards leaving the journal to the player.
	if journalOnly then
		if InPetBattle() then return "petbattle" end
		if Yes(_G.IsFlying) then return "petbusy" end
	end
	if type(_G.UnitCastingInfo) == "function" and plain((_G.UnitCastingInfo("player"))) ~= nil then return "petbusy" end
	if type(_G.UnitChannelInfo) == "function" and plain((_G.UnitChannelInfo("player"))) ~= nil then return "petbusy" end
	return nil
end

-- Whether a journal pet can be summoned by its GUID.
local function Summonable(guid)
	local journal = Journal()
	if not (journal and type(guid) == "string" and type(journal.PetIsSummonable) == "function") then return false end
	local ok, can = pcall(journal.PetIsSummonable, guid)
	return ok and plain(can) == true
end

-- Which pet's value for one pet of the journal: "pet:" and its GUID.
local PICKED = "^pet:(.+)$"
Pet.PICKED = PICKED

-- The pets the journal holds that can be brought out, by name: a list of
-- { guid =, name = }, a second of the same name numbered. The journal's own
-- list of what is owned (GetOwnedPetIDs: every pet, whatever the journal's
-- search box and filters say), each named as the journal's own window names
-- it (the name the player gave it, else the pet's). Read when the options
-- page is drawn, never in the scan.
function Pet.Listed()
	local journal = Journal()
	local out = {}
	if not (journal and type(journal.GetOwnedPetIDs) == "function" and type(journal.GetPetInfoByPetID) == "function") then
		return out
	end
	local ok, ids = pcall(journal.GetOwnedPetIDs)
	ids = ok and plain(ids) or nil
	if type(ids) ~= "table" then return out end
	for _, id in ipairs(ids) do
		local guid = plain(id)
		if type(guid) == "string" and guid ~= "" and Summonable(guid) then
			local got, _, custom, _, _, _, _, _, name = pcall(journal.GetPetInfoByPetID, guid)
			custom, name = got and plain(custom) or nil, got and plain(name) or nil
			local shown = type(custom) == "string" and custom ~= "" and custom or name
			if type(shown) == "string" and shown ~= "" then out[#out + 1] = { guid = guid, name = shown } end
		end
	end
	table.sort(out, function(a, b)
		if a.name ~= b.name then return a.name < b.name end
		return a.guid < b.guid
	end)
	local seen = {}
	for _, pet in ipairs(out) do
		local n = (seen[pet.name] or 0) + 1
		seen[pet.name] = n
		if n > 1 then pet.label = ("%s (%d)"):format(pet.name, n) end
	end
	return out
end

-- Which pet's choices for the options page: the values and their order, the
-- three ways to choose first, then every pet by name.
function Pet.Choices(lead, order)
	local values, sorting = {}, {}
	for _, key in ipairs(order) do
		values[key] = lead[key]
		sorting[#sorting + 1] = key
	end
	for _, pet in ipairs(Pet.Listed()) do
		local key = "pet:" .. pet.guid
		values[key] = pet.label or pet.name
		sorting[#sorting + 1] = key
	end
	return values, sorting
end

-- What Which pet asks for, as the journal can do it: a GUID, "favourite" or
-- "random", or nil for nothing to bring out; and "picked" when the GUID is a
-- pet chosen by name. A pet chosen by name that the journal no longer has is
-- read as "the one I had out last".
local function JournalPick()
	if Owned() < 1 then return nil end
	local db = addon.db and addon.db.profile
	local choice = db and db.ownBuffs and db.ownBuffs.petChoice or "last"
	local mine = Char()
	local picked = type(choice) == "string" and choice:match(PICKED)
	if picked then
		if Summonable(picked) then return picked, "picked" end
		choice = "last"
	end
	if choice == "last" and mine and Summonable(mine.guid) then return mine.guid end
	if choice == "random" then return "random" end
	local journal = Journal()
	local has = type(journal.HasFavoritePets) == "function" and select(2, pcall(journal.HasFavoritePets))
	return plain(has) == true and "favourite" or "random"
end

-- Whether the pet to bring out comes from the journal, Manners bringing it out
-- itself, rather than from the bags on the prompt: the journal, not refused,
-- with a pet in it, unless the pet out last was a bag pet still in the bags.
-- Nil with "refused" when the journal would have been asked and the game
-- turned Manners away this session.
function ns.PetFromJournal(family)
	if not family.journal or not Journal() then return false end
	if not JournalPick() then return false end
	local mine = Char()
	local last = mine and ns.FindOwnSpell(mine.last)
	if last and last.family == family and last.item and InBags(last) then return false end
	if session.refused then return false, "refused" end
	return true
end

-- With the switch on, on a client with the journal: the scan pays nothing for
-- this otherwise (Core.lua, TickBody).
function Pet:Wanted()
	if not ns.ModuleActive("mybuffs") then return false end
	local family = Family()
	return family ~= nil and family.journal == true and ns.OwnPick(family) ~= "off"
end

-- One summon from the journal, as Which pet asks.
local function Summon(journal, pick)
	session.ours = true
	if pick == "favourite" or pick == "random" then
		pcall(journal.SummonRandomPet, pick == "favourite")
	else
		pcall(journal.SummonPetByGUID, pick)
	end
	session.ours = false
end

-- The player's own call on the journal a second ago (Pet:PutAway, below).
local function JudgeAsked(now)
	local asked = session.asked
	if not asked or now - asked.at < 1 then return end
	session.asked = nil
	local mine = Char(true)
	if mine and JournalOut() == false and (asked.guid == nil or asked.guid == mine.guid) then
		mine.dismissed = true
	end
end

-- Each scan, with the switch on: judges the last summon, and brings a pet out
-- of the journal when the queue's own verdict says one is due from there
-- (Core.lua, OwnVerdict's "journal").
function Pet:Tick(now)
	if not ns.ModuleActive("mybuffs") then return end
	now = now or GetTime()
	JudgeAsked(now)
	if session.judging and now - session.judging >= CHECK_AFTER then
		session.judging = nil
		local out = JournalOut()
		if out then
			session.failures = 0
		elseif out == false then
			session.failures = session.failures + 1
			if session.failures >= GIVE_UP and not session.refused then
				session.refused = true
				ns.Trail("pet", "the journal brought no pet out " .. GIVE_UP .. " times: left to the player")
			end
		end
	end
	-- The player's own call on the journal is still to be judged (a second,
	-- JudgeAsked): none out may be a pet just put away, so nothing is brought
	-- out until that is known.
	if session.asked then return end
	if session.judging or session.refused or now - session.lastTry < TRY_EVERY then return end
	if InCombatLockdown() then return end
	local db = addon.db and addon.db.profile
	if not (db and db.sources and db.sources.self == true) then return end
	-- Switched off or snoozed, Manners brings nothing out, as it offers nothing.
	if not db.enabled or ns.SnoozeLeft(now) then return end
	local family = Family()
	local ctx = { name = ns.UnitFullName("player"), now = now, whenBuffed = ns.SelfWhenBuffed(db.filters),
		refreshUnder = db.filters.refreshUnder }
	local _, _, _, why = ns.OwnVerdict(family, ctx)
	if why ~= "journal" then return end
	local journal = Journal()
	local pick, how = JournalPick()
	if not (journal and pick) then return end
	session.lastTry, session.judging = now, now
	ns.Trail("pet", "brought a pet out of the journal (" .. (pick == "favourite" and "a favourite"
		or pick == "random" and "any pet" or how == "picked" and "the one picked by name" or "the last one out") .. ")")
	Summon(journal, pick)
end

-- A cast of yours: a bag pet's summon puts it out, or away when it was out
-- (the item is a toggle, and Manners offers it only with none out).
function Pet:Cast(spellId)
	if not ns.ModuleActive("mybuffs") then return end
	spellId = plain(spellId)
	local spell = type(spellId) == "number" and BagPet(spellId)
	if not spell then return end
	local mine = Char(true)
	if not mine then return end
	if mine.out == spell.key then
		mine.out, mine.dismissed = nil, true
	else
		mine.out, mine.dismissed, mine.last = spell.key, nil, spell.key
	end
	ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
end

-- The journal's pet changed: one out is the journal's (a bag pet it replaced
-- is gone), and none out after one was is the game's doing unless the player
-- put it away (the hooks below).
function Pet:JournalChanged()
	if not ns.ModuleActive("mybuffs") then return end
	local out, guid = JournalOut()
	session.standing = out and guid or nil
	if not out then return end
	-- The journal has already shown the pet. Losing it before the next
	-- scan (a death, for instance) cannot undo a successful summon.
	if session.judging then session.judging, session.failures = nil, 0 end
	-- A call that named the pet already out puts it away, though it still
	-- stands for a moment: that one waits for JudgeAsked.
	if session.asked and session.asked.guid == guid and not session.asked.standing then session.asked = nil end
	local mine = Char(true)
	if not mine then return end
	mine.out, mine.dismissed, mine.guid, mine.last = nil, nil, guid, "journal"
end

-- The player's own call on the journal: its Dismiss (no GUID), or
-- SummonPetByGUID, which puts the pet away when it is the one out (the
-- journal's toggle, /dismisspet) and brings it out otherwise. Which of the two
-- it was is read a second later (Pet:Tick): none out, and the call was a
-- Dismiss or named the pet last out, is the player putting it away. Not a
-- summon of ours.
function Pet:PutAway(guid)
	if not ns.ModuleActive("mybuffs") then return end
	if session.ours then return end
	-- Nothing is noted with the switch off (no scan judges it then), so a pet
	-- put away before the switch was turned on does not keep the journal shut
	-- once it is.
	if not self:Wanted() then return end
	guid = plain(guid)
	session.asked = { guid = guid, at = GetTime(), standing = guid ~= nil and guid == session.standing }
end

-- No pet for so many seconds: never sooner than a wait already begun (control comes
-- back in the middle of the one after a loading screen).
local function Quiet(seconds)
	session.quietUntil = math.max(session.quietUntil, GetTime() + seconds)
end

-- What the game takes the bag pet away at, and the moment after which a pet
-- is brought out again.
function Pet:Gone(settle)
	if not ns.ModuleActive("mybuffs") then return end
	local mine = Char()
	if mine then mine.out = nil end
	session.standing = nil
	if settle then Quiet(settle) end
end

function Pet:OnEvent(event, ...)
	if not ns.ModuleActive("mybuffs") then return end
	if event == "UNIT_SPELLCAST_SUCCEEDED" then
		local unit, _, spellId = ...
		if unit == "player" then self:Cast(spellId) end
	elseif event == "COMPANION_UPDATE" then
		-- Mists and retail send it with no kind for anybody near who mounts or
		-- brings a pet out: there only "CRITTER" is read, your own pet changing,
		-- the one kind their journal window reads (Blizzard_PetCollection).
		local kind = ...
		if kind ~= "MOUNT" and (kind == "CRITTER" or not journalOnly) then self:JournalChanged() end
	elseif event == "PLAYER_ENTERING_WORLD" then
		local _, reload = ...
		-- A /reload keeps the pet; a login or a loading screen does not. A try it
		-- cut short was not turned down.
		if reload == true then
			local out, guid = JournalOut()
			session.standing = out and guid or nil
			Quiet(SETTLE)
		else
			-- The family's word: Classic Era and Burning Crusade have the journal's calls too,
			-- over pets that are items in the bags, and bring none back.
			local family = Family()
			self:Gone(family and family.journal and Journal() and ARRIVE or SETTLE)
			session.judging, session.failures = nil, 0
		end
	elseif event == "PLAYER_DEAD" then
		self:Gone()
	elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" or event == "PLAYER_CONTROL_GAINED" then
		Quiet(SETTLE)
	elseif event == "PLAYER_CONTROL_LOST" then
		-- A flight takes the pet away.
		if Yes(_G.UnitOnTaxi, "player") then self:Gone() end
	elseif event == "ADDON_ACTION_FORBIDDEN" or event == "ADDON_ACTION_BLOCKED" then
		local who, what = ...
		if (who == "Manners" or who == "Manners_MyBuffs") and type(what) == "string"
			and (what:find("SummonRandomPet", 1, true) or what:find("SummonPetByGUID", 1, true)) then
			session.refused = true
			ns.Trail("pet", "the game refused " .. what .. ": the journal is left to the player")
		end
	elseif event == "PET_BATTLE_CLOSE" then
		-- The game brings your pet back itself after a pet battle: a moment for
		-- it, as after a loading screen.
		Quiet(SETTLE)
	end
end

-- Registered where a pet family exists, the journal's events where there is a
-- journal (a client without one refuses an unknown event). A frame of its own,
-- so the addon's own handlers for the same events stay theirs.
local eventUnits = {}
local function ListenEvent(frame, event, unit)
	eventUnits[event] = unit or false
	if unit and type(frame.RegisterUnitEvent) == "function" then
		pcall(frame.RegisterUnitEvent, frame, event, unit)
	else
		pcall(frame.RegisterEvent, frame, event)
	end
end

do
	local frame = CreateFrame("Frame")
	Pet.frame = frame
	-- A cast by anybody else costs nothing here: no protected call for it (the
	-- frame is registered for the player's casts alone where the client allows).
	frame:SetScript("OnEvent", function(_, event, unit, ...)
		if event == "UNIT_SPELLCAST_SUCCEEDED" and plain(unit) ~= "player" then return end
		ns.Guard("companion pet", Pet.OnEvent, Pet, event, unit, ...)
	end)
	local data = ns.PETS and ns.Flavour and ns.PETS[ns.Flavour.flavour]
	if data then
		for _, event in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "PLAYER_ENTERING_WORLD", "PLAYER_DEAD", "PLAYER_ALIVE",
			"PLAYER_UNGHOST", "PLAYER_CONTROL_GAINED", "PLAYER_CONTROL_LOST", "ADDON_ACTION_FORBIDDEN",
			"ADDON_ACTION_BLOCKED" }) do
			if event == "UNIT_SPELLCAST_SUCCEEDED" and type(frame.RegisterUnitEvent) == "function"
				and pcall(frame.RegisterUnitEvent, frame, event, "player") then
				eventUnits[event] = "player"
				-- the player's casts alone
			else
				ListenEvent(frame, event)
			end
		end
		if ns.Flavour.flavour == "camelot" then
			ListenEvent(frame, "COMPANION_UPDATE")
			local journal = _G.C_PetJournal
			if type(journal) == "table" and type(hooksecurefunc) == "function" then
				if type(journal.DismissSummonedPet) == "function" then
					hooksecurefunc(journal, "DismissSummonedPet", function() Pet:PutAway(nil) end)
				end
				if type(journal.SummonPetByGUID) == "function" then
					-- Before the toggle has run the pet is still out; a post-hook
					-- runs after, so the GUID last seen out is asked as well.
					hooksecurefunc(journal, "SummonPetByGUID", function(guid) Pet:PutAway(guid) end)
				end
			end
		end
	end
end

-- Mists and retail: Pets.lua has no rows for them, so the block above
-- registers nothing there. The family alone says it (Buffs.lua: the journal's,
-- with no bag rows), for an unknown client that takes retail's set too. What
-- the journal needs and no more: no cast is read (no bag pet to count, and
-- UNIT_SPELLCAST_SUCCEEDED is every cast of the session), nor a death or a
-- flight, which only ever cleared that count. The same hooks tell the player's
-- own putting away, as on Forever: the journal's Dismiss, and SummonPetByGUID,
-- which /dismisspet and the journal's button call on the pet that is out.
do
	local only = false
	for _, families in pairs(ns.OWN_BUFFS or {}) do
		for _, family in ipairs(families) do
			if family.pet and family.journal == true and #family.spells == 0 then only = true end
		end
	end
	if only then
		journalOnly, Pet.journalOnly = true, true
		local frame = Pet.frame
		for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_ALIVE", "PLAYER_UNGHOST", "PLAYER_CONTROL_GAINED",
			"ADDON_ACTION_FORBIDDEN", "ADDON_ACTION_BLOCKED", "COMPANION_UPDATE", "PET_BATTLE_CLOSE" }) do
			ListenEvent(frame, event)
		end
		local journal = _G.C_PetJournal
		if type(journal) == "table" and type(hooksecurefunc) == "function" then
			if type(journal.DismissSummonedPet) == "function" then
				hooksecurefunc(journal, "DismissSummonedPet", function() Pet:PutAway(nil) end)
			end
			if type(journal.SummonPetByGUID) == "function" then
				hooksecurefunc(journal, "SummonPetByGUID", function(guid) Pet:PutAway(guid) end)
			end
		end

	end
end

function Pet:SetListening(on)
	local frame = Pet.frame
	if not frame then return end
	if not on then
		frame:UnregisterAllEvents()
		return
	end
	for event, unit in pairs(eventUnits) do ListenEvent(frame, event, unit or nil) end
end
