-- Manners -- the candidate queue: who is owed a favour, what the game keeps
-- refusing, the never-offer list, friends and guildmates, and BuildQueue,
-- which puts everybody the prompt could offer in order.

local ns = select(2, ...)
local L = ns.L
local addon = ns.addon

local issecretvalue = _G.issecretvalue
local InCombatLockdown = _G.InCombatLockdown
local GetTime = _G.GetTime

-- Core.lua's and Range.lua's, which load first.
local plain, safecall, caps, MANA = ns.plain, ns.safecall, ns.caps, ns.MANA
local ShortName, SafeForMacro = ns.ShortName, ns.SafeForMacro
local UnitHasBuff, UnitHasMana, MANA_CLASSES = ns.UnitHasBuff, ns.UnitHasMana, ns.MANA_CLASSES
local IsBuffableUnit, InRange, ShoutReach, SameParty = ns.IsBuffableUnit, ns.InRange, ns.ShoutReach, ns.SameParty
local prox, Resting = ns.proximity, ns.Resting

---------------------------------------------------------------------------
-- candidate queue
---------------------------------------------------------------------------

-- People who buffed us: [name] = { expires, at, guid?, class?, pvp?, gone? }. `at`
-- is when the favour was noticed, which the grace window and LiveExpiry count
-- from; `pvp` the PvP flag last read off them (see "flagged for PvP"); `gone`
-- that a token last found them where nothing can be cast on them, never saved.
local owed = {}

-- [name .. "\0" .. buffKey] = expiry for a buff we just tried on them, so
-- casting Fortitude does not stop the walk reaching Divine Spirit; and
-- [name .. "\0*"] = expiry for the whole person (a right-press skip, or a press
-- that reached nobody), so somebody behind a pillar does not walk the list.
local tried = {}

-- [name] = what the game has been refusing on this person (NoteRefusal). In
-- memory only, on purpose: whatever the server held against them (a phase, a
-- duel, a rule nobody names) rarely outlives a /reload or a new login.
local refusals = {}

ns.lastGave = {} -- [name] = buffKey, for rotating when auras cannot be read

-- What landed on whom, and when: a cast the game confirmed, kept so that a buff
-- somebody wears with nobody named as its caster (WoW Forever names no caster
-- on another player's aura) can still be told for ours. One time per buff key
-- per name: a blessing cast after your Oath must not make the Oath look like
-- somebody else's. Memory only, bounded.
do
	-- giftAt: the same, for the casts that were gifts (`gift`: the ledger's
	-- "Gave", returning no favour of theirs), which a buff from them in their
	-- time answers (ns.GaveLately). A return written later takes its place.
	local gaveAt, giftAt, gaveCount = {}, {}, 0

	-- Answers with what it wrote over ({ at, gave, gift }), for a refusal that
	-- comes after it to put back (ns.DropGave).
	function ns.NoteGave(name, buffKey, gift)
		if not name or not buffKey then return nil end
		local entry = gaveAt[name]
		if not entry then
			if gaveCount >= 300 then
				wipe(gaveAt)
				wipe(giftAt)
				gaveCount = 0
			end
			gaveCount = gaveCount + 1
			entry = {}
			gaveAt[name] = entry
		end
		local now = GetTime()
		local gifts = giftAt[name]
		local was = { at = now, gave = entry[buffKey], gift = gifts and gifts[buffKey] or nil }
		entry[buffKey] = now
		if gift then
			if not gifts then
				gifts = {}
				giftAt[name] = gifts
			end
			gifts[buffKey] = now
		elseif gifts then
			gifts[buffKey] = nil
		end
		return was
	end

	-- The server refused that cast after all: what stood before it stands again.
	-- Nothing where a later cast has been noted since.
	function ns.DropGave(name, buffKey, was)
		local entry = name and gaveAt[name]
		if not (entry and buffKey and was and entry[buffKey] == was.at) then return end
		entry[buffKey] = was.gave
		local gifts = giftAt[name]
		if was.gift and not gifts then
			gifts = {}
			giftAt[name] = gifts
		end
		if gifts then gifts[buffKey] = was.gift end
	end

	-- Whether what they wear of `buffKey`, with `remaining` seconds on a buff
	-- that lasts `length`, can be the cast noted for them: that cast ran for as
	-- long as `length` and no more, so a buff that runs longer was cast again
	-- since, by somebody else (a few seconds are allowed for the clocks).
	function ns.GaveSince(name, buffKey, remaining, length)
		local entry = name and gaveAt[name]
		local at = entry and entry[buffKey]
		if not at then return false end
		if type(remaining) ~= "number" or type(length) ~= "number" then return false end
		return at + length + 5 >= GetTime() + remaining
	end

	-- coverAt: a cast that landed on `name` (a press settled, or a group cast
	-- that reached them), which covers a reading the game hides for the buff's
	-- single length (the shorter of its two). Kept apart from gaveAt so the
	-- ledger's gift reading (GaveLately) does not change. diedAt: when a scan
	-- last saw a GUID dead, which ends a cover or gift noted before it. A cover a
	-- refusal spread (SpreadBounce, below) is { at, ends } instead of a time:
	-- it ends sooner than the buff would, and still only a death after it ends it
	-- before then.
	local coverAt, diedAt, coverCount = {}, {}, 0

	function ns.NoteCover(name, buffKey, at, ends)
		if not name or not buffKey then return end
		local entry = coverAt[name]
		if not entry then
			if coverCount >= 300 then
				wipe(coverAt)
				wipe(diedAt)
				coverCount = 0
			end
			coverCount = coverCount + 1
			entry = {}
			coverAt[name] = entry
		end
		entry[buffKey] = ends and { at = at, ends = ends } or at
	end

	-- The covers refusals spread, taken back: everybody is offered again.
	function ns.DropSpread()
		for _, entry in pairs(coverAt) do
			for key, cover in pairs(entry) do
				if type(cover) == "table" then entry[key] = nil end
			end
		end
	end

	-- Takes a cover back, only the one written at `at` (a later cast stays).
	function ns.DropCover(name, buffKey, at)
		local entry = name and coverAt[name]
		if entry and buffKey and entry[buffKey] == at then entry[buffKey] = nil end
	end

	function ns.NoteSeenDead(guid, now)
		if guid then diedAt[guid] = now end
	end

	-- Whether any cast was ever noted as a cover: the tick's death watch
	-- (WatchGroupDeaths) asks the group's dead for their GUID only then.
	function ns.AnyCover()
		return next(coverAt) ~= nil
	end

	function ns.CoveredByCast(name, buff, now, guid)
		local at = name and coverAt[name] and coverAt[name][buff.key]
		if not at then return false end
		local ends
		if type(at) == "table" then at, ends = at.at, at.ends end
		local died = guid and diedAt[guid]
		if died and died >= at then return false end
		if ends then return type(now) == "number" and now < ends end
		local single = ns.BuffSeconds(buff)
		return type(single) == "number" and single > 0 and type(now) == "number" and at + single > now
	end

	-- A buff Manners saw land on `name` as a gift that still has more than its
	-- top-up lead to run, by the cast's own time (no aura read): its key, or
	-- nil. `leadOf(length)` is the lead for a buff that long. The longer of a
	-- buff's two lengths (a group version can last longer), so a cast is never
	-- taken to have run out early. For a buff back from somebody you buffed
	-- first (Favours.lua), which the aura alone cannot say on WoW Forever. A
	-- cast that returned their favour is no gift: a buff from them after it is
	-- a new favour.
	function ns.GaveLately(name, now, leadOf, guid)
		local entry = name and giftAt[name]
		if not entry then return nil end
		local class = ns.caps and ns.caps.class
		local died = guid and diedAt[guid]
		for key, at in pairs(entry) do
			local buff = ns.FindBuff(class, key)
			local single, group = ns.BuffSeconds(buff)
			local length = math.max(single or 0, group or 0)
			if (not died or at > died) and length > 0 and at + length - leadOf(length) > now then return key end
		end
		return nil
	end
end

ns.owed, ns.tried, ns.refusals = owed, tried, refusals

-- The key a group version is blocked under for the one it was aimed at, beside
-- the buff's own: name .. "\0" .. buff key .. this (NoteRefusal writes it,
-- GroupBuffs.lua's Build asks it).
ns.GROUP_HOLD = "\1group"

-- When a debt really runs out: the stamp it was filed with, or its age against
-- the window as it stands now, whichever comes first -- so lowering "Remember a
-- buff for" applies to debts already owed. Every reader asks this.
local function LiveExpiry(entry)
	local db = addon.db and addon.db.profile
	local window = db and db.timing and db.timing.reciprocateWindow
	if type(entry.at) ~= "number" or type(window) ~= "number" then return entry.expires end
	return math.min(entry.expires, entry.at + window)
end
ns.DebtExpiry = LiveExpiry

-- GetTime() is time since boot, so it restarts after a reboot and differs per
-- machine: debts go out on the wall clock and are rebased on the way back in,
-- `at` included. db.char, not the profile: a debt is owed to a character.
local function SaveDebts()
	local store = addon.db and addon.db.char
	local wall = plain(time and time())
	if not store or type(wall) ~= "number" then return end

	-- Switched off means the file is cleared, not merely not written.
	if addon.db.profile and addon.db.profile.timing.keepDebts == false then
		store.debts = nil
		return
	end

	local now, out = GetTime(), nil
	for name, entry in pairs(owed) do
		local expires = LiveExpiry(entry)
		if expires > now then
			out = out or {}
			-- The class and the PvP flag are all the tokenless fallback judges by. The
			-- guid is not kept: nothing reads it back.
			out[name] = {
				expires = wall + (expires - now),
				at = wall - (now - entry.at),
				class = entry.class,
				pvp = entry.pvp == true or nil,
				-- And their level, for the rank the fallback's macro names.
				level = type(entry.level) == "number" and entry.level or nil,
			}
		end
	end
	store.debts = out -- nil when empty, so AceDB prunes the section on logout
end
ns.SaveDebts = SaveDebts

local function RestoreDebts()
	local store = addon.db and addon.db.char
	local saved = store and store.debts
	local wall = plain(time and time())
	if type(saved) ~= "table" or type(wall) ~= "number" then return end

	-- Honoured on the way in too: a file can outlive the setting (a profile
	-- switched between logins, or changed on another character).
	if addon.db.profile and addon.db.profile.timing.keepDebts == false then
		store.debts = nil
		return
	end

	local now = GetTime()
	local window = (addon.db and addon.db.profile.timing.reciprocateWindow) or 120
	for name, entry in pairs(saved) do
		if type(entry) == "table" and type(entry.expires) == "number"
			and type(entry.at) == "number" and SafeForMacro(name) then
			-- Clamped to the window as it stands now, counted from the favour
			-- as LiveExpiry does. A stamp from the future (the clock set back
			-- since it was written) counts as now, or the skew would be added
			-- to the window.
			local at = math.min(entry.at, wall)
			local left = math.min(entry.expires, at + window) - wall
			if left > 0 then
				-- `at` goes negative just after a reboot, correctly: now - at
				-- is still the real age of the debt.
				owed[name] = {
					expires = now + left,
					at = now - (wall - at),
					class = type(entry.class) == "string" and entry.class or nil,
					pvp = entry.pvp == true or nil,
					level = type(entry.level) == "number" and entry.level >= 1 and entry.level or nil,
				}
			end
		end
	end
end
ns.RestoreDebts = RestoreDebts

-- Run at the logout (below) and by two settings (Options/Advanced.lua: Keep
-- favours through a /reload, and Reset this page).
function addon:SaveDebts()
	ns.Guard("SaveDebts", SaveDebts)
end

-- AceDB fires this from its PLAYER_LOGOUT handler, before it strips the
-- defaults, so writing here is safe: the modules' last moment with the settings
-- whole, too. Only here are they told of a logout.
function addon:SaveAtLogout()
	self:SaveDebts()
	-- With the move screen up: what was placed is kept, and the prompt is locked again.
	if ns.PromptMove then ns.Guard("move screen at logout", ns.PromptMove.Leave) end
	ns.TellModules("Logout")
end

-- The only writers and reader of the two key shapes in `tried`, in a block of
-- their own for the main chunk's 200 locals.
do
	-- One writer under both shapes. keepLonger extends a block and never
	-- shortens it, so the two-second rewind of a press that went nowhere cannot
	-- cancel a right-press skip at the full retry cooldown.
	local function Block(key, seconds, keepLonger)
		if not seconds then
			local db = addon.db and addon.db.profile
			seconds = (db and db.timing.retryCooldown) or 12
		end
		local expiry = GetTime() + seconds
		local standing = tried[key]
		if keepLonger and standing and standing > expiry then return nil end
		tried[key] = expiry
		return expiry
	end

	-- [key] = the expiry a skip wrote: the player's own choice, which a press or a
	-- cast that comes to nothing may not cut short, however brief the skip is.
	local skipped = {}
	local function Skipped(key)
		local at = skipped[key]
		return at ~= nil and at == tried[key]
	end

	function ns.MarkAttempted(name, buffKey, seconds, keepLonger)
		if not name or not buffKey then return end
		Block(name .. "\0" .. buffKey, seconds, keepLonger)
	end

	function ns.IsSkipped(name, buffKey, now)
		if not name or not buffKey then return false end
		local key = name .. "\0" .. buffKey
		return Skipped(key) and tried[key] > (now or GetTime())
	end

	-- A right-click's skip, or Not now in the menu.
	function ns.MarkSkipped(name, buffKey, seconds, keepLonger)
		if not name or not buffKey then return end
		local key, now = name .. "\0" .. buffKey, GetTime()
		for old, at in pairs(skipped) do
			if at <= now then skipped[old] = nil end
		end
		local expiry = Block(key, seconds, keepLonger)
		if expiry then skipped[key] = expiry end
	end

	function ns.BlockPerson(name, seconds, keepLonger)
		if not name then return end
		Block(name .. "\0*", seconds, keepLonger)
	end

	-- Lets go of the retry block a press wrote, and only that: a skip, and a block
	-- that stands longer than any press's, is somebody's choice and stays.
	function ns.ReleaseRetry(name, buffKey)
		if not name or not buffKey then return end
		local key = name .. "\0" .. buffKey
		local standing = tried[key]
		if Skipped(key) then return end
		local db = addon.db and addon.db.profile
		local retry = (db and db.timing.retryCooldown) or 12
		if standing and standing <= GetTime() + retry then tried[key] = 0 end
	end

	-- Cuts the retry block a press wrote back to `seconds`, the same way: a skip
	-- made since stays.
	function ns.CutRetry(name, buffKey, seconds)
		if not name or not buffKey then return end
		local key = name .. "\0" .. buffKey
		local standing = tried[key]
		if Skipped(key) then return end
		local db = addon.db and addon.db.profile
		local retry = (db and db.timing.retryCooldown) or 12
		if standing and standing > GetTime() + retry then return end
		ns.MarkAttempted(name, buffKey, seconds)
	end

	-- How long a right-click on the prompt, or Not now in its menu, leaves
	-- somebody (or your own buff) alone: its own setting, apart from the retry
	-- cooldown, which is for a cast that failed.
	function ns.SkipSeconds()
		local db = addon.db and addon.db.profile
		return (db and db.timing.skipSeconds) or (db and db.timing.retryCooldown) or 12
	end

	-- The same for one of your own buffs: its own length in minutes (a skipped
	-- food is often skipped for the evening), and 0 follows skipSeconds.
	function ns.OwnSkipSeconds()
		local db = addon.db and addon.db.profile
		local minutes = db and tonumber(db.timing.ownSkipMinutes)
		if minutes and minutes > 0 then return minutes * 60 end
		return ns.SkipSeconds()
	end

	-- A skip of one of your own: Well Fed comes from any food, so a skipped food is every food.
	function ns.SkipOwn(name, key, seconds)
		local spell = ns.FindOwnSpell(key)
		local family = spell and spell.family
		if family and family.food and family.spells then
			for _, each in ipairs(family.spells) do ns.MarkSkipped(name, each.key, seconds) end
		else
			ns.MarkSkipped(name, key, seconds)
		end
	end

	-- The keys one person's blocks are filed under, built once per person and
	-- kept, since IsBlocked is asked for everybody on every scan. The
	-- whole-person key sits under a table key no buff can have.
	local blockKeys, blockKeyCount = {}, 0
	local WHOLE_PERSON = {}

	local function BlockKeys(name)
		local keys = blockKeys[name]
		if keys then return keys end
		-- Bounded: a city puts hundreds of people through the scan in a session.
		if blockKeyCount >= 500 then
			wipe(blockKeys)
			blockKeyCount = 0
		end
		keys = { [WHOLE_PERSON] = name .. "\0*" }
		blockKeys[name] = keys
		blockKeyCount = blockKeyCount + 1
		return keys
	end

	-- The whole-person key is always consulted, and so is a back-off after
	-- refusals in a row, a block on the whole person too.
	function ns.IsBlocked(name, buffKey, now)
		if not name then return false end
		now = now or GetTime()
		local refused = refusals[name]
		if refused and refused.blockUntil > now then return true end
		if next(tried) == nil then return false end
		local keys = BlockKeys(name)
		local person = tried[keys[WHOLE_PERSON]]
		if person and person > now then return true end
		if not buffKey then return false end
		local key = keys[buffKey]
		if not key then
			key = name .. "\0" .. buffKey
			keys[buffKey] = key
		end
		local one = tried[key]
		return one ~= nil and one > now
	end
end

-- What the game keeps refusing, per person, and what follows. The spoken line
-- is held for a while after a refusal: a macro runs every line even when its
-- /cast fails, so a thank-you went out over a buff that never landed, once per
-- press (beta.8). And the person backs off further with each refusal in a row:
-- somebody the game will never let you buff came straight back after two
-- seconds, forever. A cast that lands forgets it all (PruneSettled).
do
	-- How long each refusal in a row keeps the person off the prompt. The first
	-- is the two seconds RewindClick has always written, so one stray refusal
	-- costs nothing new. Somebody who buffed you backs off more gently:
	-- returning the favour is the point, and the favour itself stays owed.
	local STEPS = { 2, 30, 300 }
	local OWED_STEPS = { 2, 20, 60 }
	-- The refusal in a row that says so in chat, once per run.
	local TELL_AT = 3
	-- How long the spoken line stays held after a press came to nothing, and
	-- past the end of any back-off.
	local QUIET_SECONDS = 30
	-- A run of refusals this long over is forgotten, and the sweep lets the
	-- person go: somebody never seen again must not be kept all session.
	local FORGET_SECONDS = 600
	local CAP = 200
	-- How close an error line and a refusal must be to be about the same cast.
	local ERROR_SECONDS = 1

	local lastError, lastErrorAt = nil, 0
	-- Who the newest refusal was about, for an error line arriving just after.
	local newest
	-- Whom the player last picked as their target on purpose: what
	-- PLAYER_TARGET_CHANGED last handed LiftBackoff, nil once they cleared it.
	-- Not whoever the prompt's own macro left targeted, which the event ignores.
	local pointedAt

	-- Errors about the caster rather than the person (out of mana, moving, the
	-- cooldown, still on a flying mount): they hold the spoken line, since
	-- nothing landed, but say nothing about whether the game will refuse this
	-- person next time. Named by the client's own global strings, since the
	-- text is localised.
	local CASTER_SIDE = { "ERR_OUT_OF_MANA", "SPELL_FAILED_MOVING", "SPELL_FAILED_NOT_READY",
		"ERR_SPELL_COOLDOWN", "ERR_ABILITY_COOLDOWN", "SPELL_FAILED_SPELL_IN_PROGRESS",
		"SPELL_FAILED_SILENCED", "SPELL_FAILED_STUNNED", "SPELL_FAILED_CASTER_DEAD",
		"SPELL_FAILED_INTERRUPTED", "SPELL_FAILED_NOT_MOUNTED" }

	-- Those of them that are your own state and nothing else. One arriving after
	-- the refusal takes that refusal's step back (NoteGameError); the rest (a
	-- cooldown, a cast in progress) a second press inside the moment raises too,
	-- and says nothing of why the first was refused.
	local OWN_STATE = { "ERR_OUT_OF_MANA", "SPELL_FAILED_MOVING", "SPELL_FAILED_SILENCED",
		"SPELL_FAILED_STUNNED", "SPELL_FAILED_CASTER_DEAD", "SPELL_FAILED_INTERRUPTED",
		"SPELL_FAILED_NOT_MOUNTED" }

	-- Refusals the press asks about again before it lets a line go
	-- (Prompt/Press.lua, HoldLine): the range, the mana, a cooldown or a cast
	-- in progress, the target dead. A press that carried no line and was
	-- refused for one of these leaves nothing to hold: the next press says the
	-- line only if it finds that cleared.
	local RECHECKED = { "ERR_OUT_OF_RANGE", "SPELL_FAILED_OUT_OF_RANGE", "ERR_OUT_OF_MANA",
		"SPELL_FAILED_NOT_READY", "ERR_SPELL_COOLDOWN", "ERR_ABILITY_COOLDOWN",
		"SPELL_FAILED_SPELL_IN_PROGRESS", "SPELL_FAILED_TARGETS_DEAD" }

	-- The game itself said they are out of range, which the scan cannot always
	-- learn on this client: long enough for the prompt not to put them straight
	-- back up. A floor under the first step of their own (WHERE), not a step.
	local OUT_OF_RANGE = { "ERR_OUT_OF_RANGE", "SPELL_FAILED_OUT_OF_RANGE" }
	local OUT_OF_RANGE_SECONDS = 10

	-- Refusals about where they stand, not who they are: out of sight round a
	-- pillar, or out of range. A step puts them right, so they are a run of
	-- their own (`away` on the record), never past half a minute, no step of
	-- the person's run (`count`, whose third step is five minutes) and never
	-- the chat line that the game keeps refusing them. Counted in with the
	-- person's run, a healer behind a pillar was off the prompt for five
	-- minutes after three presses (review 2026-11-15). Line of sight no scan
	-- can read, and range not always, so they still back off, a little more
	-- each time: somebody who stays forty yards off is not pressed at every
	-- few seconds. And nothing left to dispel: somebody else's cure was quicker,
	-- which is no refusal of the person either.
	local WHERE = { "SPELL_FAILED_LINE_OF_SIGHT", "ERR_OUT_OF_RANGE", "SPELL_FAILED_OUT_OF_RANGE",
		"SPELL_FAILED_NOTHING_TO_DISPEL" }
	local WHERE_STEPS = { 5, 15, 30 }
	-- A passer-by out of sight (offered as they pass: not your group, not owed, not your own target) is held far longer: in a city somebody round a wall or on another floor stays there (issue 90, Undercity: fifteen presses in twenty seconds on eight passers-by, each refused for sight). Range keeps WHERE_STEPS: passers-by out of reach are let go by the scan (issue 84).
	local SIGHT = { "SPELL_FAILED_LINE_OF_SIGHT" }
	local PASSER_SIGHT_STEPS = { 30, 120, 300 }

	-- The game said this buff cannot land on them, and nothing about them: a
	-- stronger one of the same kind is on them already (a campfire's or a
	-- scroll's, which no aura read of ours knows to hold it off), or they are
	-- too low a level for the rank. Retrying in two seconds, or in half a
	-- minute, never helps: the buff is held off that person for ten minutes and
	-- everything else about them stays as it was.
	local THIS_BUFF = { "SPELL_FAILED_AURA_BOUNCED", "SPELL_FAILED_LOWLEVEL" }
	local BOUNCED = { "SPELL_FAILED_AURA_BOUNCED" }
	local THIS_BUFF_SECONDS = 600
	-- Core.lua's table of the buffs so held, which its Castable reads.
	local heldOff = ns.heldOff

	-- The same buff refused on the same person twice running, with nothing about
	-- them changed between (no aura added to them or taken off), and no reason
	-- from the game or one of these about them: held off that person as above,
	-- whether or not they are your target (1.11.25 on Forever: five presses on
	-- one target in a minute, each refused, each put straight back up). Range,
	-- sight, mana and moving are about the caster or the place and hold nobody.
	local AGAIN = { "SPELL_FAILED_BAD_TARGETS", "SPELL_FAILED_TARGET_AURASTATE" }
	-- [name] = { key = buff key, at = when }: the first such refusal, waiting for
	-- a second; [name] = { [buff key] = true }: the holds that rule made, which a
	-- new aura on them lifts (ns.AuraChangedOn). A THIS_BUFF hold is the game's
	-- own word and stays.
	local firstRefusal, heldAgain = {}, {}

	-- The newest error's string id (GetGameMessageInfo, Clicks.lua), for the
	-- trail: its words may name somebody, its id never does.
	local lastErrorId

	-- What holds one of your own consumables off you: [spell key] = { ids = the
	-- buffs on you when it was made (Core.lua, ns.StoodOnYou), stale = one of your
	-- auras changed since, askAt = when to ask again after a read refused }. The
	-- hold itself is in heldOff, with everybody's.
	local yourHolds = {}
	-- [spell key] = { n, at }: uses of it come to nothing in a row; and the last
	-- one refused with no reason yet, for one that comes a moment after.
	local itemRuns, itemLate = {}, nil

	-- Whether the game's words are one of these global strings.
	local function OneOf(message, keys)
		if type(message) ~= "string" then return false end
		local bare = message:gsub("%.$", "")
		for _, key in ipairs(keys) do
			local text = plain(_G[key])
			if type(text) == "string" and text:gsub("%.$", "") == bare then return true end
		end
		return false
	end

	local function AboutTheCaster(message)
		return OneOf(message, CASTER_SIDE)
	end

	-- Said whether or not chat lines are on: it is the only thing that says
	-- why somebody vanished from the prompt.
	local function Tell(name, why)
		-- Your own buff (SelfEntry) by what it is: your name in the third
		-- person reads as somebody else who shares it. Targeting yourself
		-- lifts it, as targeting anybody does (LiftBackoff).
		if ns.IsPlayerName(name) then
			addon:Print(type(why) == "string"
				and L["|cffff8080the game keeps refusing your own buff|r (it said: %s) -- it will not be offered to you for a while; target yourself to try again."]
					:format((why:gsub("%.$", "")))
				or L["|cffff8080the game keeps refusing your own buff|r -- it will not be offered to you for a while; target yourself to try again."])
			return
		end
		if type(why) == "string" then
			addon:Print(L["|cffff8080the game keeps refusing buffs on %s|r (it said: %s) -- they will not be offered for a while; target them to try again."]
				:format(name, (why:gsub("%.$", ""))))
		else
			addon:Print(L["|cffff8080the game keeps refusing buffs on %s|r -- they will not be offered for a while; target them to try again."]
				:format(name))
		end
	end

	function ns.SweepRefusals(now)
		for name, r in pairs(refusals) do
			if r.blockUntil <= now and r.quietUntil <= now and now - r.last > FORGET_SECONDS then
				refusals[name] = nil
			end
		end
		-- And the buffs held off one person that have run their ten minutes.
		for name, held in pairs(heldOff) do
			for key, lifts in pairs(held) do
				-- One of your own consumables: what stood in its way may still be on you.
				if lifts <= now and not (yourHolds[key] and ns.IsPlayerName(name) and ns.HeldOffYou(key, now)) then
					held[key] = nil
				end
			end
			if next(held) == nil then heldOff[name] = nil end
		end
		for key, run in pairs(itemRuns) do
			if now - run.at > FORGET_SECONDS then itemRuns[key] = nil end
		end
		-- A first refusal never repeated, and the holds of a second whose ten
		-- minutes ran out above.
		for name, first in pairs(firstRefusal) do
			if now - first.at > FORGET_SECONDS then firstRefusal[name] = nil end
		end
		for name, mine in pairs(heldAgain) do
			local held = heldOff[name]
			for key in pairs(mine) do
				if not (held and held[key]) then mine[key] = nil end
			end
			if next(mine) == nil then heldAgain[name] = nil end
		end
		if ns.refusalWatch and next(firstRefusal) == nil and next(heldAgain) == nil then ns.refusalWatch = nil end
	end

	-- One buff held off one person as the wrong one for them (Core.lua,
	-- heldOff, which Castable reads). Bounded as the refusals are.
	local function HoldOff(name, buffKey, lifts)
		local held = heldOff[name]
		if not held then
			local count = 0
			for _ in pairs(heldOff) do count = count + 1 end
			if count >= CAP then wipe(heldOff) end
			held = {}
			heldOff[name] = held
		end
		held[buffKey] = lifts
	end

	local function DropYourHold(key)
		local me = ns.UnitFullName("player")
		local held = me and heldOff[me]
		yourHolds[key] = nil
		if held then
			held[key] = nil
			if next(held) == nil then heldOff[me] = nil end
		end
	end

	-- Whether one of your own consumables is held off you. Ten minutes, and past
	-- them for as long as every buff that was on you when the game refused it
	-- still is: what stood in its way is one of those. Lifted as soon as one of
	-- them is seen gone, on a death, and by Offer held-back buffs again. A read
	-- the client refuses changes nothing, and neither does the empty list just
	-- after a loading screen.
	function ns.HeldOffYou(key, now)
		if next(heldOff) == nil then return false end
		local me = ns.UnitFullName("player")
		local held = me and heldOff[me]
		local lifts = held and held[key]
		if type(lifts) ~= "number" then return false end
		local hold = yourHolds[key]
		if not (hold and hold.ids) then return lifts > now end
		if lifts > now and not hold.stale then return true end
		if (hold.askAt and now < hold.askAt) or ns.OwnBuffsUnread(now) then return true end
		local on = ns.StillOnYou(hold.ids)
		if on == false then
			DropYourHold(key)
			ns.Trail("held", "a buff on you went: " .. tostring(key) .. " is offered again", me)
			return false
		end
		if on == nil then
			hold.askAt = now + 5
			return true
		end
		hold.stale, hold.askAt = nil, nil
		if lifts <= now then held[key] = now + THIS_BUFF_SECONDS end
		return true
	end

	-- UNIT_AURA on you (Favours.lua): the holds above look again at their next asking.
	function ns.YourAurasChanged()
		for _, hold in pairs(yourHolds) do hold.stale = true end
	end

	-- A death takes your buffs, what stood in the way among them (Core.lua, PLAYER_DEAD).
	function ns.LiftYourHolds()
		for key in pairs(yourHolds) do DropYourHold(key) end
		wipe(itemRuns)
		itemLate = nil
	end

	local function HoldYours(spell, words, lasting, now)
		local me = ns.UnitFullName("player")
		if not me then return end
		HoldOff(me, spell.key, now + THIS_BUFF_SECONDS)
		yourHolds[spell.key] = { ids = lasting and ns.StoodOnYou() or nil }
		itemRuns[spell.key] = nil
		ns.Trail("held", ("%s: %s held off you%s"):format(words, tostring(spell.key),
			yourHolds[spell.key].ids and " until a buff on you goes" or " for ten minutes"), me)
	end

	-- A use of one of your own consumables came to nothing, from the prompt
	-- (NoteRefusal) or the consumables button (Supplies.lua). `why` is the game's
	-- words where the caller has them, else the error raised within a second of
	-- the refusal or of the press (`sentAt`). "A more powerful spell is already
	-- active" holds it off you at once; anything else but your own state (moving,
	-- a cooldown) does at the second in a row, each item counted by itself, since
	-- the button goes round the ones you keep up.
	function ns.NoteItemRefusal(spell, why, sentAt)
		local now = GetTime()
		if why == nil and lastError and (sentAt == nil or lastErrorAt >= sentAt)
			and (now - lastErrorAt <= ERROR_SECONDS or (sentAt and lastErrorAt - sentAt <= ERROR_SECONDS)) then
			why = lastError
		end
		ns.Trail("refused", ("the game refused %s: %s"):format(tostring(spell.key), tostring(why or "no reason given")),
			ns.UnitFullName("player"))
		itemLate = nil
		if OneOf(why, THIS_BUFF) then
			HoldYours(spell, "the game's word", OneOf(why, BOUNCED), now)
			return
		end
		if AboutTheCaster(why) then return end
		local run = itemRuns[spell.key]
		if not run or now - run.at > FORGET_SECONDS then
			run = { n = 0 }
			itemRuns[spell.key] = run
		end
		run.n, run.at = run.n + 1, now
		local held = run.n >= 2
		if held then HoldYours(spell, "came to nothing twice running", why == nil or OneOf(why, AGAIN), now) end
		if why == nil then itemLate = { spell = spell, at = now, held = held } end
	end

	-- It came on after all: the run is over.
	function ns.NoteItemLanded(spell) itemRuns[spell.key] = nil end

	-- The reason of a refusal just noted without one, arriving after it.
	local function LateItemReason(message, now)
		local late = itemLate
		if not late then return end
		itemLate = nil
		if now - late.at > ERROR_SECONDS then return end
		if OneOf(message, THIS_BUFF) then
			HoldYours(late.spell, "the game's word, after the refusal", OneOf(message, BOUNCED), now)
		elseif AboutTheCaster(message) then
			-- Your own state after all: that one does not count.
			if late.held then
				DropYourHold(late.spell.key)
				itemRuns[late.spell.key] = { n = 1, at = now }
			else
				itemRuns[late.spell.key] = nil
			end
		end
	end

	-- The game said a stronger one of `buffKey` is on `name`, a member of your
	-- group, and the buff has a group version (Gift of the Wild over Mark of
	-- the Wild): most likely somebody's group version, which reached everybody
	-- it reaches. Where the game hides their buffs (a battleground on WoW
	-- Forever, GitHub issue 116) nothing else can say so, and the prompt went
	-- down the team one refused press at a time. Each one the group version
	-- reaches is covered as a cast of ours covers a hidden reading
	-- (ns.CoveredByCast), for ten minutes or until they are seen dead after it.
	-- A reading the game gives still decides: the cover answers only a hidden one.
	local function SpreadBounce(name, buffKey, now)
		local buff = ns.FindBuff(caps.class, buffKey)
		if not (buff and buff.group) then return end
		local single = ns.BuffSeconds(buff)
		if type(single) ~= "number" or single <= 0 then return end
		local n = plain(GetNumGroupMembers and GetNumGroupMembers())
		if type(n) ~= "number" or n < 2 then return end
		local inRaid = plain(IsInRaid and IsInRaid()) == true
		local prefix, count = inRaid and "raid" or "party", math.min(inRaid and n or n - 1, 40)
		local theirs
		if ns.IsPlayerName(name) then theirs = "player" end
		for i = 1, count do
			if theirs then break end
			if ns.UnitFullName(prefix .. i) == name then theirs = prefix .. i end
		end
		if not theirs then return end
		-- Forever's group versions reach the whole raid, Classic Era's the
		-- subgroup of the one they were cast on.
		local subgroup = inRaid and not ns.GROUP_IS_RAID and ns.RaidSubgroup(theirs) or nil
		if inRaid and not ns.GROUP_IS_RAID and not subgroup then return end
		-- A paladin's Greater Blessing reaches one class only (ns.GROUP_BY_CLASS):
		-- the others it never touched, and one whose class is unread is left alone.
		local class
		if ns.GROUP_BY_CLASS[caps.class] == true then
			class = plain(select(2, UnitClass(theirs)))
			if not class then return end
		end
		local ends = now + math.min(single, THIS_BUFF_SECONDS)
		local covered = 0
		local function Cover(unit)
			local who = ns.UnitFullName(unit)
			-- A cast of ours that reached them later keeps its own, longer cover,
			-- unless they have died since.
			if who and who ~= name and (not subgroup or ns.RaidSubgroup(unit) == subgroup)
				and (not class or plain(select(2, UnitClass(unit))) == class)
				and not ns.CoveredByCast(who, buff, now, plain(UnitGUID(unit))) then
				ns.NoteCover(who, buffKey, now, ends)
				covered = covered + 1
			end
		end
		if not inRaid then Cover("player") end
		for i = 1, count do Cover(prefix .. i) end
		if covered > 0 then
			ns.Trail("held", ("a stronger one is on them, likely a group version: %s taken as on %d more in reach for ten minutes")
				:format(tostring(buffKey), covered), name)
		end
	end

	-- Said once, when the hold is made, whether or not chat lines are on: it is
	-- the only thing that says why they left the prompt, and how to try again.
	local function TellAgain(name, buffKey)
		local buff = ns.FindBuff(caps.class, buffKey) or ns.FindOwnSpell(buffKey)
		local label = buff and ns.BuffName(buff) or buffKey
		-- The button by its name and its page, wherever the window has it.
		local button, page = "|cffffd100" .. L["Offer held-back buffs again"] .. "|r", ns.TabName("who.heldRetry")
		if ns.IsPlayerName(name) then
			addon:Print(L["|cffff8080the game refused %s on you twice running|r -- it is not offered to you for ten minutes, or until a buff on you changes. To try again now: %s (%s)."]
				:format(label, button, page))
		else
			addon:Print(L["|cffff8080the game refused %s on %s twice running|r, with nothing about them changed between -- it is not offered to them for ten minutes, or until a buff on them changes. To try again now: %s (%s)."]
				:format(label, name, button, page))
		end
	end

	-- One buff on one person that came to nothing at press after press: refused
	-- with no reason or one of AGAIN, whatever changed on them between, or never
	-- answered by the game at all. RefusedAgain's hold is lifted by any aura on
	-- them, and in a group auras change every few seconds: the same name came
	-- back forty times in twenty-five minutes (GitHub issue 128). The third in a
	-- row (`nothing` on their record, gone with it once a cast lands) holds the
	-- buff off them for ten minutes whatever changes. Returns true when it did.
	local NOTHING_AT = 3

	-- `told` is whether the run had its line before this one took `said`.
	local function TellNothing(name, r, buffKey, told)
		local buff = ns.FindBuff(caps.class, buffKey)
		if not (buff and r.nothing and (r.nothing[buffKey] or 0) >= NOTHING_AT) then
			-- Taken back since: the game's reason came a moment after (TakeBack).
			-- The refusal it explains may have backed them off all the same, and
			-- that line was held for this one. Not your own target, still offered.
			if told or not r.said then return end
			r.said = r.count >= TELL_AT and r.blockUntil > GetTime() or nil
			if r.said then Tell(name, r.why) end
			return
		end
		addon:Print(L["|cffff8080%s did not land on %s, three times in a row|r -- it is not offered to them for ten minutes. To try again now: %s (%s)."]
			:format(ns.BuffName(buff), name, "|cffffd100" .. L["Offer held-back buffs again"] .. "|r", ns.TabName("who.heldRetry")))
	end

	local function CameToNothing(name, r, buffKey, now)
		-- A buff on somebody else alone: a cure (its key is no buff's) goes by
		-- what the next debuff on them asks for, and yours is RefusedAgain's.
		if ns.IsPlayerName(name) or not ns.FindBuff(caps.class, buffKey) then return false end
		r.nothing = r.nothing or {}
		r.nothing[buffKey] = (r.nothing[buffKey] or 0) + 1
		if r.nothing[buffKey] < NOTHING_AT then return false end
		-- No hold of RefusedAgain's, which an aura on them would lift.
		firstRefusal[name] = nil
		local mine = heldAgain[name]
		if mine then
			mine[buffKey] = nil
			if next(mine) == nil then heldAgain[name] = nil end
		end
		ns.MarkAttempted(name, buffKey, THIS_BUFF_SECONDS, true)
		HoldOff(name, buffKey, now + THIS_BUFF_SECONDS)
		ns.Trail("held", "came to nothing three times in a row: " .. tostring(buffKey)
			.. " held off them for ten minutes, whatever changes on them", name)
		-- Said once a run, and in place of the line that the game keeps refusing them.
		local told = r.said
		r.said = true
		if r.nothing[buffKey] > NOTHING_AT then return true end
		if C_Timer and C_Timer.After then
			C_Timer.After(0.3, function() ns.Guard("refusal line", TellNothing, name, r, buffKey, told) end)
		else
			TellNothing(name, r, buffKey, told)
		end
		return true
	end

	-- That refusal was about the place, the caster or a stronger buff after all:
	-- not one of the three, and the hold it made is lifted.
	local function TakeBack(name, r, buffKey)
		local n = buffKey and r.nothing and r.nothing[buffKey]
		if not n then return end
		r.nothing[buffKey] = n > 1 and n - 1 or nil
		if n < NOTHING_AT then return end
		local held = heldOff[name]
		if held then
			held[buffKey] = nil
			if next(held) == nil then heldOff[name] = nil end
		end
		ns.MarkAttempted(name, buffKey, 0)
	end

	-- A refusal of one buff on one person that is no reason to back them off
	-- (AGAIN, above): the first is remembered, the second holds the buff off them.
	-- Returns true when it held.
	local function RefusedAgain(name, buffKey, why, now)
		if why ~= nil and not OneOf(why, AGAIN) then
			firstRefusal[name] = nil
			return false
		end
		local first = firstRefusal[name]
		if not (first and first.key == buffKey) then
			firstRefusal[name] = { key = buffKey, at = now }
			ns.refusalWatch = true
			return false
		end
		firstRefusal[name] = nil
		ns.MarkAttempted(name, buffKey, THIS_BUFF_SECONDS, true)
		HoldOff(name, buffKey, now + THIS_BUFF_SECONDS)
		local mine = heldAgain[name] or {}
		heldAgain[name] = mine
		mine[buffKey] = true
		ns.refusalWatch = true
		ns.Trail("held", "refused twice running with nothing changed: " .. tostring(buffKey)
			.. " held off them for ten minutes", name)
		TellAgain(name, buffKey)
		return true
	end

	-- One hold the rule above made, taken back.
	local function LiftAgain(name, buffKey)
		local mine = heldAgain[name]
		if not (mine and mine[buffKey]) then return end
		mine[buffKey] = nil
		if next(mine) == nil then heldAgain[name] = nil end
		local held = heldOff[name]
		if held then
			held[buffKey] = nil
			if next(held) == nil then heldOff[name] = nil end
		end
		ns.MarkAttempted(name, buffKey, 0)
	end

	-- The game's reason, arriving after the refusal it explains (Forever sends
	-- UI_ERROR_MESSAGE after UNIT_SPELLCAST_FAILED for a cast the server refused):
	-- what the refusal would have done with it, done now. `late` is what the
	-- refusal left (NoteRefusal): the buff, the group, the count and the block it
	-- found, and whether it held the buff as refused twice.
	local function LateReason(name, r, late, message, now)
		ns.Trail("refused", "the game's reason came after the refusal: " .. tostring(lastErrorId or "an error with no id"), name)
		-- Not for a cooldown or a cast in progress, which a second press inside the
		-- moment raises too (OWN_STATE).
		if not late.members and not OneOf(message, AGAIN)
			and (OneOf(message, OWN_STATE) or not AboutTheCaster(message)) then
			TakeBack(name, r, late.key)
		end
		if late.key and OneOf(message, THIS_BUFF) then
			-- No count towards backing them off, as THIS_BUFF in NoteRefusal.
			r.count, r.blockUntil = late.count, late.block
			-- Nor the line that the game keeps refusing them, still to be said.
			if r.count < TELL_AT then r.said = nil end
			local what = late.members and (late.key .. ns.GROUP_HOLD) or late.key
			ns.MarkAttempted(name, what, THIS_BUFF_SECONDS, true)
			HoldOff(name, what, now + THIS_BUFF_SECONDS)
			-- A stronger one on you ends the death's guess here too (NoteRefusal).
			if not late.members and ns.IsPlayerName(name) and OneOf(message, BOUNCED) then ns.NoteCastSinceDeath(late.key) end
			-- A group version on them is on everybody it reaches (SpreadBounce).
			if OneOf(message, BOUNCED) then SpreadBounce(name, late.key, now) end
			firstRefusal[name] = nil
			return
		end
		-- About the caster or the place after all: nothing about them to hold.
		if not OneOf(message, AGAIN) and (OneOf(message, OWN_STATE) or not AboutTheCaster(message)) then
			firstRefusal[name] = nil
			if late.again then LiftAgain(name, late.key) end
		end
	end

	-- UNIT_AURA on `unit` while a refusal is remembered (Favours.lua, asked only
	-- while ns.refusalWatch): an aura added to them or taken off is something
	-- changed, so the first refusal is forgotten and the holds it led to lifted.
	-- An update of an aura already there (a timer, a stack) is not.
	function ns.AuraChangedOn(unit, info)
		if type(info) == "table" and not (issecretvalue and issecretvalue(info)) then
			if plain(info.isFullUpdate) ~= true and plain(info.addedAuras) == nil
				and plain(info.removedAuraInstanceIDs) == nil then return end
		end
		local name = ns.UnitFullName(unit)
		if not name then return end
		if firstRefusal[name] then firstRefusal[name] = nil end
		local mine = heldAgain[name]
		if mine then
			for key in pairs(mine) do LiftAgain(name, key) end
			ns.Trail("held", "a buff on them changed: what was held off them is offered again", name)
		end
		if next(firstRefusal) == nil and next(heldAgain) == nil then ns.refusalWatch = nil end
	end

	-- Whether any buff is held off anybody, for the button that offers them again.
	function ns.AnyHeldOff()
		return next(heldOff) ~= nil
	end

	-- Home, Offer held-back buffs again: every buff held off
	-- anybody (the game's "a more powerful spell", too low a level, or refused
	-- twice running) offered again now, and the refusals behind them forgotten.
	function ns.OfferHeldAgain()
		for name, held in pairs(heldOff) do
			for key in pairs(held) do
				ns.MarkAttempted(name, key, 0)
				if ns.GROUP_HOLD then ns.MarkAttempted(name, key .. ns.GROUP_HOLD, 0) end
			end
			-- And the person, who may be backed off for the same refusals.
			local r = refusals[name]
			if r then r.nothing, r.blockUntil = nil, 0 end
		end
		-- And whoever was taken to wear the stronger one a refusal told of.
		ns.DropSpread()
		wipe(heldOff)
		wipe(heldAgain)
		wipe(firstRefusal)
		wipe(yourHolds)
		wipe(itemRuns)
		ns.refusalWatch = nil
		ns.Trail("held", "the player offered every held-back buff again")
		addon:Print(L["Buffs held off people are offered again."])
		if ns.Prompt and ns.Prompt.Refresh then ns.Guard("offer held buffs again", ns.Prompt.Refresh, ns.Prompt) end
	end

	-- One person's record, room made for it first. Counted here, not tallied: a
	-- new record is rare, and a count cannot drift from the table.
	local function Record(name, now)
		local r = refusals[name]
		if r then return r end
		local held, oldest, at = 0, nil, nil
		for who, rec in pairs(refusals) do
			held = held + 1
			if not at or rec.last < at then oldest, at = who, rec.last end
		end
		-- Full even so: the person refused longest ago goes.
		if held >= CAP then refusals[oldest] = nil end
		r = { count = 0, last = now, blockUntil = 0, quietUntil = 0 }
		refusals[name] = r
		return r
	end

	-- A refusal about where they stand (WHERE): a step of their own run, held
	-- under OUT_OF_RANGE_SECONDS' floor when the game said range. Their own
	-- target, picked out by the player, is spared as the person's run spares it
	-- (see NoteRefusal). `hold` is whether the spoken line is held.
	local function StoodAway(name, r, why, now, hold)
		r.away = (r.away or 0) + 1
		if name == pointedAt and ns.UnitFullName("target") == pointedAt then return end
		local steps = WHERE_STEPS
		if r.passer and OneOf(why, SIGHT) then
			local debt = owed[name]
			if not (debt and LiveExpiry(debt) > now) then steps = PASSER_SIGHT_STEPS end
		end
		local seconds = steps[math.min(r.away, #steps)]
		if seconds < OUT_OF_RANGE_SECONDS and OneOf(why, OUT_OF_RANGE) then seconds = OUT_OF_RANGE_SECONDS end
		if now + seconds > r.blockUntil then r.blockUntil = now + seconds end
		-- The spoken line held past it, as for the person's run.
		local quiet = r.blockUntil + QUIET_SECONDS
		if hold and quiet > r.quietUntil then r.quietUntil = quiet end
	end

	-- Every error line the game raises. One arriving just after a refusal that
	-- had no reason of its own is taken as that reason. `id` is the message's
	-- string id where the client gives one (Clicks.lua, UI_ERROR_MESSAGE). When
	-- it says where they stand (WHERE), the step that refusal took on the
	-- person's run is taken back and taken on their own instead (`undo`, written
	-- by that step): the error line can come a moment after the refusal.
	function ns.NoteGameError(message, id)
		if type(message) ~= "string" then return end
		local now = GetTime()
		lastError, lastErrorAt, lastErrorId = message, now, type(id) == "string" and id or nil
		LateItemReason(message, now)
		local r = newest and refusals[newest]
		if r and r.why == nil and now - r.last <= ERROR_SECONDS and not AboutTheCaster(message) then
			local undo = r.undo
			local unsaid = undo and undo.at == r.last and undo.silentQuiet and OneOf(message, RECHECKED)
			if undo and undo.at == r.last and OneOf(message, WHERE) then
				r.undo = nil
				r.count = r.count - 1
				r.blockUntil, r.quietUntil = undo.blockUntil, unsaid and undo.silentQuiet or undo.quietUntil
				if r.count < TELL_AT then r.said = nil end
				StoodAway(newest, r, message, now, undo.hold and not unsaid)
				ns.Trail("refused", ("the game's reason came after the refusal: %s -- where they stand, held %ds")
					:format(tostring(lastErrorId or "an error with no id"), math.max(0, math.ceil(r.blockUntil - now))), newest)
				-- Nor does it count towards the same buff refused twice (LateReason).
				local late = r.late
				r.late = nil
				if late and not OneOf(message, AGAIN) then
					if not late.members then TakeBack(newest, r, late.key) end
					firstRefusal[newest] = nil
					if late.again then LiftAgain(newest, late.key) end
				end
				return
			end
			if unsaid then r.quietUntil = undo.silentQuiet end
			r.why = message
		elseif r and r.why == nil and now - r.last <= ERROR_SECONDS and r.undo and r.undo.at == r.last
			and OneOf(message, OWN_STATE) then
			-- Your own state after all: no step of theirs, as when the reason
			-- comes first (NoteRefusal, AboutTheCaster). The line stays held.
			r.count = r.count - 1
			r.blockUntil = r.undo.blockUntil
			r.quietUntil = OneOf(message, RECHECKED) and r.undo.silentQuiet or r.undo.quietUntil
			if r.count < TELL_AT then r.said = nil end
			r.undo = nil
		end
		-- And acted on as the refusal would have, had it come first.
		local late = r and r.late
		if late and now - late.at <= ERROR_SECONDS then
			r.late = nil
			LateReason(newest, r, late, message, now)
		end
	end

	-- A press on this person came to nothing: an error inside the press's
	-- window, or a refusal after it was sent. `why` is the game's own words
	-- where the caller has them. `quietOnly` holds the spoken line and no more,
	-- for a press the game never answered at all: nothing refused anybody
	-- there, so it is no evidence the game will refuse them next time. With
	-- `buffKey` it counts towards the three that come to nothing all the same.
	-- `spoke` is false for a press whose macro carried no line (PostClick
	-- records it): refused for something the next press asks again
	-- (RECHECKED), or not refused at all (quietOnly), that holds no line, or
	-- the press that lands once they are back in reach would go out silent
	-- too. The back-off stands either way. `passer` is true when the press was
	-- offered as a passer-by (entry reason "nearby"): out of sight holds longer.
	function ns.NoteRefusal(name, why, quietOnly, spoke, buffKey, members, passer, sentAt)
		if not name then return end
		-- One of your own consumables: its own rule, the consumables button's too.
		local item = buffKey and not quietOnly and ns.IsPlayerName(name) and ns.FindOwnSpell(buffKey)
		if item and item.item and (item.family.consumable or item.family.food) then
			ns.NoteItemRefusal(item, why, sentAt)
			return
		end
		local now = GetTime()
		if why == nil and lastError and now - lastErrorAt <= ERROR_SECONDS
			and (sentAt == nil or lastErrorAt >= sentAt) then why = lastError end
		ns.Trail("refused", "the game refused: " .. tostring(why or "no reason given"), name)
		local r = Record(name, now)
		local quietWas = r.quietUntil
		local hold = spoke ~= false or (not quietOnly and not OneOf(why, RECHECKED))
		-- Never shortened: a quiet note must not cut the longer hold a back-off
		-- below wrote.
		if hold and now + QUIET_SECONDS > r.quietUntil then r.quietUntil = now + QUIET_SECONDS end
		newest = name
		if quietOnly or AboutTheCaster(why) then
			r.last = now
			if quietOnly and buffKey and not members then CameToNothing(name, r, buffKey, now) end
			return
		end
		r.passer = passer == true
		-- This buff on this person, not the person: held off for a good while,
		-- and no count towards backing them off from everything.
		if buffKey and OneOf(why, THIS_BUFF) then
			r.last = now
			-- A group cast (`members`): what cannot land is the group version
			-- aimed at this one, so that is what is held, off them as the one a
			-- group cast is aimed at (GroupBuffs.lua, Build). The single buff
			-- is held off nobody: until the right-buff audit it was held off
			-- everybody the cast covered, and one member too low for Arcane
			-- Brilliance cost the whole party its Intellect for ten minutes.
			local held = members and (buffKey .. ns.GROUP_HOLD) or buffKey
			ns.MarkAttempted(name, held, THIS_BUFF_SECONDS, true)
			-- And told to the walk as the wrong buff for them, not as a press to
			-- wait out (Core.lua, Castable): a paladin's walk goes on to the
			-- next blessing.
			HoldOff(name, held, now + THIS_BUFF_SECONDS)
			-- The game says a stronger one is on you: a death no longer leaves it guessed gone (Core.lua, GoneWithDeath), a team druid's Gift you could not see.
			if not members and ns.IsPlayerName(name) and OneOf(why, BOUNCED) then ns.NoteCastSinceDeath(buffKey) end
			-- And a group version on them most likely reached the rest too (SpreadBounce).
			if OneOf(why, BOUNCED) then SpreadBounce(name, buffKey, now) end
			return
		end
		-- A run long over was swept (SweepRefusals), so this starts again at one.
		r.last = now
		-- Where they stand, not who they are: a run of its own (WHERE).
		if OneOf(why, WHERE) then
			r.undo = nil
			StoodAway(name, r, why, now, hold)
			return
		end
		-- What this step is about to write, for an error line just after it
		-- saying where they stand (NoteGameError). Only with no reason yet.
		r.undo = why == nil and { at = now, blockUntil = r.blockUntil, quietUntil = r.quietUntil, hold = hold,
			silentQuiet = spoke == false and quietWas or nil } or nil
		r.count = r.count + 1
		r.why = type(why) == "string" and why or nil
		-- What a reason arriving after this refusal acts on (LateReason): the
		-- count and the block as they stood before it.
		r.late = why == nil and { at = now, key = buffKey, members = members, count = r.count - 1,
			block = r.blockUntil } or nil
		-- The same buff come to nothing on them a third time, or refused twice
		-- running: held off, target or not.
		if buffKey and not members and not ((why == nil or OneOf(why, AGAIN)) and CameToNothing(name, r, buffKey, now))
			and RefusedAgain(name, buffKey, why, now) and r.late then r.late.again = true end
		-- Somebody the player has picked out and still has selected is not backed
		-- off: the lift is a change of target (LiftBackoff), and selecting the
		-- person already selected sends none, so the prompt would turn from them
		-- for good. The refusal is counted, so the next one, once they are no
		-- longer the target, backs them off at the step it has reached. Only a
		-- target the player chose: the macro's own /target (a hand-back switched
		-- off, or nothing targeted before it) leaves its person targeted too, and
		-- they must still be let go. Nothing to say in chat either: they stay offered.
		if name == pointedAt and ns.UnitFullName("target") == name then return end
		local debt = owed[name]
		local steps = (debt and LiveExpiry(debt) > now) and OWED_STEPS or STEPS
		local seconds = steps[math.min(r.count, #steps)]
		if now + seconds > r.blockUntil then r.blockUntil = now + seconds end
		-- The line stays held past the back-off: somebody the game keeps refusing
		-- comes back when it runs out, and the first press then would thank them
		-- over yet another refused cast. A cast that lands clears it (NoteLanded).
		if hold and r.blockUntil + QUIET_SECONDS > r.quietUntil then r.quietUntil = r.blockUntil + QUIET_SECONDS end
		if r.count >= TELL_AT and not r.said then
			r.said = true
			if r.why or not (C_Timer and C_Timer.After) then
				Tell(name, r.why)
			else
				-- The error line can arrive a moment after the refusal it explains,
				-- and when it says where they stand this was no step of the
				-- person's run at all (NoteGameError takes `said` back).
				C_Timer.After(0.3, function()
					if r.said then ns.Guard("refusal line", Tell, name, r.why) end
				end)
			end
		end
	end

	-- A cast on them landed: nothing the game refused before that cast (`at`)
	-- stands; a refusal since does.
	function ns.NoteLanded(name, at)
		local r = name and refusals[name]
		if r and (at == nil or r.last <= at) then refusals[name] = nil end
	end

	function ns.SpeechHeld(name, now)
		local r = name and refusals[name]
		return r ~= nil and r.quietUntil > (now or GetTime())
	end

	-- The player pointed at them on purpose (PLAYER_TARGET_CHANGED): the
	-- back-off lifts, the count stays, so another refusal backs off again. `name`
	-- is nil when the target was cleared, and the choice is remembered either way
	-- (see NoteRefusal).
	function ns.LiftBackoff(name)
		pointedAt = name
		local r = name and refusals[name]
		if r then r.blockUntil = 0 end
	end

	-- For /manners debug: who is backed off or kept quiet, and for how long.
	-- Seconds rather than a clock time: the minimap clock may be the realm's.
	function ns.RefusalLines(now)
		local out = {}
		for name, r in pairs(refusals) do
			if r.blockUntil > now then
				out[#out + 1] = L["backed off for %ds more: |cffffffff%s|r -- refused %d times in a row"]
					:format(math.ceil(r.blockUntil - now), name, math.max(r.count, r.away or 0))
			elseif r.quietUntil > now then
				out[#out + 1] = L["no spoken line for %ds more: |cffffffff%s|r -- the game refused a cast on them"]
					:format(math.ceil(r.quietUntil - now), name)
			end
		end
		-- And each buff held off one person, by the key the buff is filed under.
		for name, held in pairs(heldOff) do
			for key, lifts in pairs(held) do
				if lifts > now then
					out[#out + 1] = L["%s held off for %ds more: |cffffffff%s|r -- the game refused it on them"]
						:format((key:gsub(ns.GROUP_HOLD, " (group)")), math.ceil(lifts - now), name)
				end
			end
		end
		table.sort(out)
		return out
	end
end

-- The debt is paid. An expected record means the press that asked to clear it
-- can only clear that exact debt; a newer favour replaced it in the meantime.
function ns.SettleFavour(...)
	local name, expected = ...
	if not name then return false end
	if select("#", ...) > 1 and owed[name] ~= expected then return false end
	owed[name] = nil
	SaveDebts()
	return true
end

---------------------------------------------------------------------------
-- the never-offer list
--
-- People the player has said never to offer anything to, filed under the same
-- name debts are, in the profile. It reaches the queue at its next rebuild (in
-- a fight, the end of it); nothing here touches the button.
---------------------------------------------------------------------------

-- Defined with the favour ledger's other hook further down, and declared here
-- so the never-offer list below can tell the ledger about a favour it lets go.
local TellLedger

-- What a never-offer entry holds: true for a name the player typed (and for
-- every list saved before there was a marker), NEVER_FILED for one filed from a
-- name the game gave. Core's ClampSettings keeps both.
local NEVER_FILED = "filed"

local function NeverSet()
	local db = addon.db and addon.db.profile
	local never = db and db.never
	if type(never) ~= "table" then return nil end
	return never
end

local function CleanName(name)
	if type(name) ~= "string" then return nil end
	name = name:gsub("%s+", " "):match("^%s*(.-)%s*$")
	if name == "" then return nil end
	return name
end

-- Whether a listed name matches, regardless of case, since names are typed by
-- hand. Folded by the client's strcmputf8i where there is one (string.lower
-- leaves accented capitals alone); plain lower is the fallback, and all there
-- is to it for two names in A to Z. The scan asks this of every asker it
-- remembers against every request on every pass, so the pcall is kept for a
-- name that needs it.
local function SameName(a, b)
	if not b then return false end
	if a == b then return true end
	local fold = _G.strcmputf8i
	if type(fold) == "function" and (a:find("[\128-\255]") or b:find("[\128-\255]")) then
		local ok, cmp = pcall(fold, a, b)
		if ok and type(cmp) == "number" then return cmp == 0 end
	end
	return a:lower() == b:lower()
end
ns.SameName = SameName

-- A typed name with your own realm on it, as the game files that person: without
-- it. "Bert-Firemaw" copied from a roster on Firemaw matched nobody, "Bert" being
-- all the game says of him there. nil for any other name.
local function OwnRealmOff(name)
	local own = _G.GetNormalizedRealmName
	own = type(own) == "function" and plain(own()) or nil
	local bare, realm = name:match("^([^%-]+)%-(.+)$")
	if not bare or type(own) ~= "string" then return nil end
	realm = realm:gsub("[%s%-]", "")
	return SameName(realm, own) and bare or nil
end

-- Whether a sorts before b, case folded the same way SameName folds it, so a
-- name typed in small letters sorts among the capitalised ones in any script.
-- Not full collation (Ё still sorts apart from Е). Ties fall back to lower and
-- then to bytes, so the order is total, which table.sort needs.
local function NameBefore(a, b)
	local fold = _G.strcmputf8i
	if type(fold) == "function" then
		local ok, cmp = pcall(fold, a, b)
		if ok and type(cmp) == "number" and cmp ~= 0 then return cmp < 0 end
	end
	local la, lb = a:lower(), b:lower()
	if la ~= lb then return la < lb end
	return a < b
end

-- What the list walk has already answered, by name: the entry, or false. The
-- scan asks about everybody 2.5 times a second, two case-folded compares per
-- entry. Checked against a copy of the list rather than cleared by an editor,
-- because imports, profile switches and the scenarios write the table
-- directly; a different fold function throws the answers away too. `scan` is
-- the answers while BuildQueue walks the units.
local neverSeen = {
	list = nil, fold = nil, size = 0, copy = {}, verdict = {}, count = 0,
	max = 1000, scan = nil,
}

-- The answers, valid for the list as it stands now. nil when there is no list.
local function NeverVerdicts()
	local never = NeverSet()
	if not never then return nil end
	local copy, fold = neverSeen.copy, _G.strcmputf8i
	local fresh = neverSeen.list == never and neverSeen.fold == fold
	if fresh then
		local size = 0
		for key, flag in pairs(never) do
			if copy[key] ~= flag then fresh = false break end
			size = size + 1
		end
		if size ~= neverSeen.size then fresh = false end
	end
	if not fresh then
		wipe(copy)
		local size = 0
		for key, flag in pairs(never) do
			copy[key] = flag
			size = size + 1
		end
		neverSeen.list, neverSeen.fold, neverSeen.size = never, fold, size
		wipe(neverSeen.verdict)
		neverSeen.count = 0
	end
	return neverSeen.verdict
end

-- The entry on the list that names this person, or nil: exact, then regardless
-- of case, then -- for an entry the player typed -- with the realm taken off the
-- name (as the prompt shows it), never the other way round. An entry filed from
-- a name the game gave (the prompt, the ledger) is marked NEVER_FILED and
-- matches that name alone: a same-realm "Anna" on the list is not the Anna of
-- another realm, who is filed "Anna-Realm" and shows on the prompt as "Anna".
-- An exact entry always beats a realm-less one. `verdict` is NeverVerdicts'
-- table, passed only by the scan; anybody else walks the list.
local function ListedAs(name, verdict)
	local never = NeverSet()
	if not never or type(name) ~= "string" or next(never) == nil then return nil end
	local held = never[name]
	if held == true or held == NEVER_FILED then return name end
	if verdict then
		local known = verdict[name]
		if known ~= nil then return known or nil end
	end
	local short = ShortName(name)
	local found, typed
	for key, flag in pairs(never) do
		if type(key) == "string" then
			if SameName(key, name) then found = key break end
			if flag == true and not typed and SameName(key, short) then typed = key end
		end
	end
	found = found or typed
	if verdict then
		-- Bounded like the other per-person caches.
		if neverSeen.count >= neverSeen.max then
			wipe(verdict)
			neverSeen.count = 0
		end
		verdict[name] = found or false
		neverSeen.count = neverSeen.count + 1
	end
	return found
end
ns.ListedAs = ListedAs

-- The scan's answers while it walks; between scans the same answers, checked
-- against the list as it stands (NeverVerdicts, table lookups alone), so an
-- edit is honoured at once. The repaint and the options page ask about the
-- same few names over and over, and a list walk per ask was most of the cost.
function ns.IsNeverOffered(name)
	return ListedAs(name, neverSeen.scan or NeverVerdicts()) ~= nil
end

-- Whether somebody is on your /ignore list, the game's own "leave me alone":
-- by token (or name: IsIgnored takes either), else by GUID. Neither call
-- throws on a plain string, and each answers a plain yes or no, so nothing is
-- pcalled; false on a client without them. Unlike the never-offer list, a
-- favour is no exception: nobody you ignore is thanked or offered one back
-- (Favours.lua, Sight and the combat log), and no passer-by is offered at
-- all. A group member stays offered: buffing a teammate you ignore still
-- helps the group.
function ns.Ignored(unit, guid)
	local friends = _G.C_FriendList
	if type(friends) ~= "table" then return false end
	if type(unit) == "string" and type(friends.IsIgnored) == "function"
		and plain(friends.IsIgnored(unit)) == true then return true end
	if type(guid) == "string" and type(friends.IsIgnoredByGuid) == "function"
		and plain(friends.IsIgnoredByGuid(guid)) == true then return true end
	return false
end

-- Whether the ignore list has anybody on it, asked once a scan so an empty
-- one costs the walk nothing.
local function IgnoresAnybody()
	local friends = _G.C_FriendList
	local count = type(friends) == "table" and type(friends.GetNumIgnores) == "function"
		and plain(friends.GetNumIgnores()) or nil
	return type(count) == "number" and count > 0
end

-- Puts somebody on the list. Returns the spelling now on it, and whether they
-- were already there (whose spelling is kept, so nobody is listed twice). A
-- name the player typed (`typed`) also answers to the same person from another
-- realm ("Anna" for "Anna-Realm", as the prompt shows her); a name the game gave
-- is filed as NEVER_FILED and means that one person only.
function ns.NeverOffer(name, typed)
	name = CleanName(name)
	local never = NeverSet()
	if not name or not never then return nil end
	-- With the realm written out it is that one person, as a name the game gave.
	local bare = typed and OwnRealmOff(name)
	if bare then name, typed = bare, nil end
	local already = ListedAs(name)
	if already then
		if typed and never[already] == NEVER_FILED then never[already] = true end
		return already, true
	end
	never[name] = typed and true or NEVER_FILED
	return name, false
end

-- Takes somebody off. Returns the spelling that came off, or nil when nobody
-- on the list answers to that name.
function ns.AllowAgain(name)
	name = CleanName(name)
	local listed = ListedAs(name) or name and ListedAs(OwnRealmOff(name))
	if not listed then return nil end
	NeverSet()[listed] = nil
	return listed
end

-- Everybody on it, sorted the way a reader looks for a name.
function ns.NeverList()
	local names = {}
	for name, flag in pairs(NeverSet() or {}) do
		if flag == true or flag == NEVER_FILED then names[#names + 1] = name end
	end
	table.sort(names, NameBefore)
	return names
end

function ns.ClearNeverList()
	local never = NeverSet()
	if never then wipe(never) end
end

-- Puts somebody on the list as a deliberate act (a shift-right-click on the
-- prompt, /manners never, the options box) and always says so, since it is
-- where the way back is written. Returns the spelling on the list, or nil for
-- a name that was only space. A favour they are owed goes with them, even when
-- already listed: owed people are exempt from the list (STATUS.md), so they
-- would come straight back once the skip ran out.
function ns.PutOnNeverList(name, typed)
	local listed, already = ns.NeverOffer(name, typed)
	if not listed then return nil end

	local forgiven = false
	-- Matched against the one entry just listed, by ListedAs' rule, rather than
	-- walking the whole list once per favour: the name itself, and for an entry
	-- the player typed also the same name with the realm taken off the favour's
	-- key -- but only when no favour is filed under exactly the typed name, which
	-- is then the one meant.
	local who = CleanName(name)
	who = typed and OwnRealmOff(who) or who
	local other = not SameName(listed, who)
	local byRealm = not other and NeverSet()[listed] == true
	local viaRealm
	for key in pairs(owed) do
		if SameName(other and who or listed, key) then
			byRealm = false
			owed[key] = nil
			forgiven = true
			-- The ledger's row goes with the debt: its own sweep walks the
			-- debts and could never reach one let go here.
			TellLedger("LetGo", key, "never")
		elseif byRealm and SameName(listed, ShortName(key)) then
			viaRealm = viaRealm or {}
			viaRealm[#viaRealm + 1] = key
		end
	end
	if viaRealm and byRealm then
		for _, key in ipairs(viaRealm) do
			owed[key] = nil
			forgiven = true
			TellLedger("LetGo", key, "never")
		end
	end
	-- Repainted here too, since somebody already listed never reaches the end.
	if forgiven then
		SaveDebts()
		ns.RepaintOptions()
	end

	-- In a fight the secure button cannot be re-armed, so if the prompt names
	-- the person just listed, a press still casts at them until it ends, and
	-- the line has to say so. Guarded: the prompt may not have loaded.
	local onPromptInFight = false
	if InCombatLockdown() and ns.Prompt and ns.Prompt.Showing then
		ns.Guard("never-offer prompt check", function()
			local showing = ns.Prompt:Showing()
			onPromptInFight = type(showing) == "table" and type(showing.name) == "string"
				and ListedAs(showing.name) == listed
		end)
	end

	if already then
		if forgiven and onPromptInFight then
			addon:Print(L["|cffffffff%s|r is already on your never-offer list, and the favour they did you is let go -- but the prompt cannot move off them in this fight, and a press still casts at them."]
				:format(listed))
		elseif onPromptInFight then
			addon:Print(L["|cffffffff%s|r is already on your never-offer list -- but the prompt cannot move off them in this fight, and a press still casts at them."]
				:format(listed))
		elseif forgiven then
			addon:Print(L["|cffffffff%s|r is already on your never-offer list, and the favour they did you is let go."]
				:format(listed))
		else
			addon:Print(L["|cffffffff%s|r is already on your never-offer list."]:format(listed))
		end
		return listed
	end

	-- The way back goes in whole: it is typed exactly as shown in every language.
	local undo = "/manners allow " .. listed
	if forgiven and onPromptInFight then
		addon:Print(L["|cffffffff%s|r will not be offered anything again unless they buff you, and their favour is let go -- but in this fight a press still casts at them. |cffffd100%s|r takes them off the list."]
			:format(listed, undo))
	elseif onPromptInFight then
		addon:Print(L["|cffffffff%s|r will not be offered anything again unless they buff you -- but the prompt cannot move off them in this fight, and a press still casts at them. |cffffd100%s|r takes them off the list."]
			:format(listed, undo))
	elseif forgiven then
		addon:Print(L["|cffffffff%s|r will not be offered anything again unless they buff you, and the favour they just did you is let go. |cffffd100%s|r takes them off the list."]
			:format(listed, undo))
	else
		addon:Print(L["|cffffffff%s|r will not be offered anything again unless they buff you. |cffffd100%s|r takes them off the list."]
			:format(listed, undo))
	end
	ns.RepaintOptions()
	return listed
end

-- Who to skip > Paste a list of names: a list copied from anywhere, one name a
-- line or with commas between. Each goes on as if typed (so it answers to the
-- same name from another realm too). Blanks, and names already on the list or
-- twice in the paste, are passed over, and one line says how many went on.
-- Unlike a shift-right-click, a favour owed is kept: the list's exception for
-- favours stands (STATUS.md).
function ns.NeverOfferList(text)
	if type(text) ~= "string" then return 0, 0 end
	local added, already = 0, 0
	for piece in text:gmatch("[^\r\n,]+") do
		local listed, was = ns.NeverOffer(piece, true)
		if listed then
			if was then already = already + 1 else added = added + 1 end
		end
	end
	if added == 0 and already == 0 then
		addon:Print(L["No names to add: the list was empty."])
	elseif already == 0 then
		addon:Print(L["%d added to your never-offer list."]:format(added))
	else
		addon:Print(L["%d added to your never-offer list, %d already on it."]:format(added, already))
	end
	if added > 0 and InCombatLockdown() and ns.Prompt and ns.Prompt.Showing then
		ns.Guard("never-offer paste prompt check", function()
			local showing = ns.Prompt:Showing()
			if type(showing) == "table" and type(showing.name) == "string" and ListedAs(showing.name) then
				addon:Print(L["The prompt cannot move off |cffffffff%s|r in this fight, and a press still casts at them."]:format(showing.name))
			end
		end)
	end
	ns.RepaintOptions()
	return added, already
end

---------------------------------------------------------------------------
-- friends and guildmates
--
-- For "Who comes first": a preference about order, never a reason to offer or
-- drop anybody, so anything the client will not say reads as "not a friend".
---------------------------------------------------------------------------

-- The section's two entry points; the rest is private to the block below, for
-- the main chunk's 200 locals.
local SweepCloseness, Closeness
do
	-- How long an answer about one person is kept: a friends list changes over
	-- minutes, and the scan asks about everybody two and a half times a second.
	local CLOSE_SECONDS = 10
	local closeCache = {}
	local friendNames, friendGuids, friendsReadAt = {}, {}, nil

	-- The fallback for a client whose C_FriendList has no IsFriend: the list read
	-- by index, the way the addons known to work on this client read it.
	local function ReadFriendsList(now)
		if friendsReadAt and now - friendsReadAt < CLOSE_SECONDS then return end
		friendsReadAt = now
		wipe(friendNames)
		wipe(friendGuids)
		local list = _G.C_FriendList
		if type(list) ~= "table" then return end
		local count = safecall(list.GetNumFriends)
		if type(count) ~= "number" then return end
		-- The game caps a friends list well below this; the bound is there so a
		-- nonsense count cannot turn one scan into a very long one.
		for i = 1, math.min(count, 200) do
			local info = safecall(list.GetFriendInfoByIndex, i)
			if type(info) == "table" then
				local name, guid = plain(info.name), plain(info.guid)
				if type(name) == "string" then friendNames[name:lower()] = true end
				if type(guid) == "string" then friendGuids[guid] = true end
			end
		end
	end

	-- Old answers go, once per lifetime of an answer: Closeness checks an answer's
	-- age before trusting it, so one left standing a little longer is never used.
	local closeSweptAt

	function SweepCloseness(now)
		if closeSweptAt and now >= closeSweptAt and now - closeSweptAt < CLOSE_SECONDS then return end
		closeSweptAt = now
		for name, answer in pairs(closeCache) do
			if now - answer.at >= CLOSE_SECONDS then closeCache[name] = nil end
		end
	end

	-- GetGuildInfo's realm as something to compare: "" for your own realm, which
	-- it answers as nil, and nil (matching nothing) for a secret or nonsense.
	local function GuildRealm(realm)
		if issecretvalue and issecretvalue(realm) then return nil end
		if realm == nil then return "" end
		if type(realm) ~= "string" then return nil end
		return realm
	end

	-- "friend", "guild", or nil for neither and for could-not-tell alike; friend
	-- first, the more particular thing for the tooltip to say. The GUID goes to
	-- the client as handed over, and is never compared or read here: a secret
	-- throws on both.
	function Closeness(unit, full, now)
		local cached = closeCache[full]
		if cached and now - cached.at < CLOSE_SECONDS then return cached.kind or nil end

		local kind
		local rawGuid = UnitGUID(unit)
		local list, bnet = _G.C_FriendList, _G.C_BattleNet
		if type(list) == "table" and safecall(list.IsFriend, rawGuid) == true then
			kind = "friend"
		elseif type(bnet) == "table"
			and type(safecall(bnet.GetGameAccountInfoByGUID, rawGuid)) == "table" then
			-- Answers for Battle.net friends and nobody else; the Camelot social
			-- addon accepts group invites from friends on exactly this.
			kind = "friend"
		else
			ReadFriendsList(now)
			local guid = plain(rawGuid)
			-- By the name as filed, which is how the list spells a friend: "Anna"
			-- of your own realm, "Anna-Realm" of another. Not with the realm taken
			-- off (ns.TargetName), which made a stranger from another realm who
			-- shares a first name with a friend a friend herself.
			if (type(guid) == "string" and friendGuids[guid])
				or friendNames[full:lower()] then
				kind = "friend"
			end
		end

		if not kind then
			local inMine
			if type(_G.UnitIsInMyGuild) == "function" then
				local ok, answer = pcall(_G.UnitIsInMyGuild, unit)
				if ok then inMine = plain(answer) end
			end
			if inMine == true then
				kind = "guild"
			elseif inMine == nil then
				-- Only where UnitIsInMyGuild gave no answer (a plain no is one): the two guild
				-- names and their realms, a guild's name being unique only on its realm.
				-- pcall, not safecall: the realm is the fourth return.
				local okTheirs, theirs, _, _, theirRealm = pcall(_G.GetGuildInfo, unit)
				local okOurs, ours, _, _, ourRealm = pcall(_G.GetGuildInfo, "player")
				theirs, ours = plain(theirs), plain(ours)
				theirRealm, ourRealm = GuildRealm(theirRealm), GuildRealm(ourRealm)
				if okTheirs and okOurs and type(theirs) == "string" and theirs ~= ""
					and theirs == ours and theirRealm and theirRealm == ourRealm then
					kind = "guild"
				end
			end
		end

		closeCache[full] = { at = now, kind = kind or false }
		return kind
	end
	-- For whose names a line says (Speech.lua, ns.SaysNameOf).
	ns.Closeness = Closeness
end

---------------------------------------------------------------------------
-- guilds
--
-- For "Leave out these guilds" (filters.skipGuilds) and the guild line under a
-- name (prompt.showGuild). Both are off until asked for, and nothing here is
-- read otherwise. A guild the client will not say (not loaded yet, a secret)
-- reads as none: nobody is left out on a guess.
---------------------------------------------------------------------------

local GuildOf, SkippedGuilds, SkippedClasses
do
	-- A name is kept longer than a miss, which the client may answer a moment
	-- on, once the person's details have loaded.
	local FOUND_SECONDS, MISS_SECONDS, FLUSH_SECONDS = 10, 2, 60
	local guildCache, flushedAt = {}, 0

	-- The guild somebody is in, or nil.
	function GuildOf(unit, full, now)
		if now - flushedAt >= FLUSH_SECONDS then
			wipe(guildCache)
			flushedAt = now
		end
		local cached = guildCache[full]
		if cached and now - cached.at < (cached.name and FOUND_SECONDS or MISS_SECONDS) then
			return cached.name or nil
		end
		-- RememberPasserBy needs only what the walk already read for a filter.
		if not unit then return nil end
		local name
		if type(_G.GetGuildInfo) == "function" then
			local ok, answer = pcall(_G.GetGuildInfo, unit)
			if ok then name = plain(answer) end
		end
		if type(name) ~= "string" or name == "" then name = nil end
		guildCache[full] = { at = now, name = name or false }
		return name
	end

	-- A guild's name in small letters, for comparing in any case. string.lower
	-- folds A to Z alone, so the two-byte capitals of Latin-1 (É), Latin
	-- Extended-A (Ł, Œ), Greek and Cyrillic (О) are folded here; strcmputf8i
	-- only compares, and the list is kept as a set of folded names.
	local char = string.char
	local function SmallLetter(lead, rest)
		local code = (lead:byte() - 192) * 64 + rest:byte() - 128
		local small
		if code >= 0xC0 and code <= 0xDE and code ~= 0xD7 then
			small = code + 32
		elseif (code >= 0x100 and code <= 0x137) or (code >= 0x14A and code <= 0x177) then
			if code % 2 == 0 then small = code + 1 end
		elseif (code >= 0x139 and code <= 0x148) or (code >= 0x179 and code <= 0x17E) then
			if code % 2 == 1 then small = code + 1 end
		elseif code == 0x178 then
			small = 0xFF
		elseif code >= 0x391 and code <= 0x3AB and code ~= 0x3A2 then
			small = code + 32
		elseif code >= 0x410 and code <= 0x42F then
			small = code + 32
		elseif code >= 0x400 and code <= 0x40F then
			small = code + 80
		end
		if not small then return nil end
		return char(192 + math.floor(small / 64), 128 + small % 64)
	end
	-- A to Z through lower a run at a time: on a client whose C library has a
	-- Latin-1 locale, lower over the whole name turns a UTF-8 lead byte (0xC3)
	-- into another (0xE3).
	local lower = string.lower
	local function FoldGuild(name)
		name = name:gsub("[A-Z]+", lower)
		if not name:find("[\195-\208]") then return name end
		return (name:gsub("([\195-\208])([\128-\191])", SmallLetter))
	end
	ns.FoldGuild = FoldGuild
	-- The same UTF-8 folding for spell tags and names in the player's lines.
	ns.FoldCase = FoldGuild

	-- The typed list as a set of lower-case names, parsed again only when the
	-- text changes; nil for an empty list, so the walk asks nobody anything.
	-- A name with a * in it is a pattern instead (asked for on Discord):
	-- *Gankers* any guild with Gankers in its name, Gank* any that starts
	-- so, in any case; `wild` holds them as Lua patterns, every other
	-- character taken as itself.
	local parsedText, parsed, wild = nil, {}, {}
	function SkippedGuilds(db)
		local text = db.filters.skipGuilds
		if type(text) ~= "string" or text == "" then return nil end
		if text ~= parsedText then
			parsedText = text
			wipe(parsed)
			wipe(wild)
			for line in text:gmatch("[^\r\n,]+") do
				local name = line:match("^%s*(.-)%s*$")
				-- <Name> as the game writes a guild under a player
				name = name:match("^<(.*)>$") or name
				name = name:match("^%s*(.-)%s*$")
				local lower = FoldGuild(name)
				if lower:find("*", 1, true) then
					local body = lower:gsub("[%^%$%(%)%%%.%[%]%+%-%?]", "%%%0")
					wild[#wild + 1] = "^" .. body:gsub("%*+", ".-") .. "$"
				elseif name ~= "" then
					parsed[lower] = true
				end
			end
		end
		return (next(parsed) or wild[1]) and parsed or nil
	end

	-- Whether a guild's name fits one of the list's * patterns.
	-- Asked through ns: one more upvalue would put BuildQueue over the limit.
	function ns.GuildFitsWild(guild)
		if not wild[1] then return false end
		local lower = FoldGuild(guild)
		for _, pattern in ipairs(wild) do
			if lower:find(pattern) then return true end
		end
		return false
	end

	-- Whether the list leaves out `guild`, or the guild `unit` is in (read as
	-- the walk reads it), by exact name or * pattern. For the readers outside
	-- the walk: a passer-by remembered (OfferPassersBy) and the resurrection
	-- (Resurrect.lua, Consider).
	function ns.GuildLeftOut(db, guild, unit, full, now)
		local skip = SkippedGuilds(db)
		if not skip then return false end
		if unit then guild = GuildOf(unit, full, now) end
		if type(guild) ~= "string" or guild == "" then return false end
		return skip[FoldGuild(guild)] == true or ns.GuildFitsWild(guild)
	end

	-- The box's text as it is kept: one guild a line, < > taken off, blanks and
	-- names already in it (in any case) dropped, first spelling kept.
	function ns.TidyGuildList(text)
		if type(text) ~= "string" then return "" end
		local out, seen = {}, {}
		for piece in text:gmatch("[^\r\n,]+") do
			local name = piece:match("^%s*(.-)%s*$")
			name = name:match("^<(.*)>$") or name
			name = name:match("^%s*(.-)%s*$")
			local key = FoldGuild(name)
			if name ~= "" and not seen[key] then
				seen[key] = true
				out[#out + 1] = name
			end
		end
		return table.concat(out, "\n")
	end

	-- "Classes I buff as passers-by" (filters.skipNearbyClasses): the classes
	-- unticked, as a set of class tokens; nil when none is, so the walk asks
	-- nobody's class for it.
	function SkippedClasses(filters)
		local set = filters.skipNearbyClasses
		if type(set) ~= "table" or next(set) == nil then return nil end
		return set
	end
end

---------------------------------------------------------------------------
-- Skip the players and guilds the mute list mutes (filters.skipMuted, off;
-- GitHub issue 30). Read from its saved table at the moment of deciding,
-- never copied or written; nil while the switch is off, the table missing or
-- its own muting switched off. Keyed as it keys a player: "name-realm" in
-- lower case, the realm without spaces or dashes, your own when there is none
-- (a Forever surname is part of the name: "bacon eggz-realm").
---------------------------------------------------------------------------
local Mute = {}
do
	local keys, keyCount, ownRealm = {}, 0, nil
	local function OwnRealm()
		if ownRealm then return ownRealm end
		local fn = _G.GetNormalizedRealmName
		local r = type(fn) == "function" and plain(fn()) or nil
		if type(r) ~= "string" or r == "" then
			fn = _G.GetRealmName
			r = type(fn) == "function" and plain(fn()) or nil
			if type(r) == "string" then r = r:gsub("[%s%-]", "") end
		end
		if type(r) == "string" and r ~= "" then ownRealm = r end
		return ownRealm
	end
	local function KeysOf(full)
		local got = keys[full]
		if got then return got end
		local name, dash = full, full:find("-", 1, true)
		local settled = true
		if not dash then
			local realm = OwnRealm()
			if realm then name = name .. "-" .. realm else settled = false end
		elseif name:find("[%s%-]", dash + 1) then
			name = name:sub(1, dash) .. (name:sub(dash + 1):gsub("[%s%-]", ""))
		end
		got = { name:lower() }
		if caps.unitNameIsSurname then
			local first, last = full:match("^(%S+) (%S+)$")
			if first then got[2] = (first .. "-" .. last):lower() end
		end
		if settled then
			if keyCount >= 500 then wipe(keys); keyCount = 0 end
			keys[full] = got
			keyCount = keyCount + 1
		end
		return got
	end
	local function Through(m, key)
		local allow, pass = m.allow, m.partyPass
		return (type(allow) == "table" and allow[key]) or (type(pass) == "table" and pass[key] ~= nil) or false
	end
	function Mute.Source(db)
		if not (db and db.filters.skipMuted == true) then return nil end
		local m = rawget(_G, "OlympusMuteDB")
		if type(m) ~= "table" or m.enabled ~= true or type(m.names) ~= "table" then return nil end
		return m
	end
	-- `unit` reads the guild (GuildOf); without one, `guild` if the caller has it.
	function Mute.Listed(m, full, unit, now, guild)
		if type(full) ~= "string" then return false end
		local k = KeysOf(full)
		local key = k[1]
		if Through(m, key) then return false end
		local names = m.names
		if names[key] ~= nil then return true end
		local old = k[2]
		if old and names[old] ~= nil and not Through(m, old) then return true end
		local words = m.keywords
		if type(words) ~= "table" or words[1] == nil then return false end
		if unit then guild = GuildOf(unit, full, now) end
		if type(guild) ~= "string" or guild == "" then return false end
		local g = guild:lower()
		local open = m.guildAllow
		if type(open) == "table" and open[g] then return false end
		for i = 1, #words do
			local w = words[i]
			if type(w) == "string" and w ~= "" and g:find(w, 1, true) then return true end
		end
		return false
	end
	-- For the files outside the walk (Ask, Courtesy, Cures, Resurrect).
	function ns.MuteListed(full, unit, now)
		local m = Mute.Source(addon.db and addon.db.profile)
		return m ~= nil and Mute.Listed(m, full, unit, now or GetTime())
	end
	-- One line for /manners debug: only while the table is there or the switch is on.
	function ns.MuteLines()
		local db = addon.db and addon.db.profile
		if not db then return {} end
		local on = db.filters.skipMuted == true
		local m = rawget(_G, "OlympusMuteDB")
		local switch = "|cffffd100" .. L["Skip the players and guilds I have muted"] .. "|r"
		if type(m) ~= "table" then
			if not on then return {} end
			return { L["|cffffd100mute list|r -- %s is on, but the list of your mute addon is not loaded: nobody is skipped for it"]:format(switch) }
		end
		local players, words = 0, 0
		if type(m.names) == "table" then
			for key in pairs(m.names) do
				if not Through(m, key) then players = players + 1 end
			end
		end
		if type(m.keywords) == "table" then
			for _, w in ipairs(m.keywords) do if type(w) == "string" and w ~= "" then words = words + 1 end end
		end
		if not on then
			return { L["|cffffd100mute list|r -- %s is off: %d muted players and %d guild words are offered as anybody is"]:format(switch, players, words) }
		elseif m.enabled ~= true then
			return { L["|cffffd100mute list|r -- %s is on, but your mute addon has its muting switched off: nobody is skipped for it"]:format(switch) }
		end
		return { L["|cffffd100mute list|r -- %s is on: %d muted players and %d guild words are skipped"]:format(switch, players, words) }
	end
end

-- Tell the favour ledger (Ledger.lua) what happened to a favour: one way only,
-- so it never changes who is offered what, and guarded. Assigns the local
-- declared above the never-offer list.
local function UpdateLedger(event, ...)
	local ledger = ns.Ledger
	local fn = ledger and ledger[event]
	if type(fn) == "function" then fn(...) end
	-- The launcher counts the favours waiting to be returned. Both are
	-- read-only core updates; one guard covers them after the module callbacks
	-- have had their own isolated boundary.
	if ns.RefreshBrokerText then ns.RefreshBrokerText() end
end

function TellLedger(event, ...)
	local modules = _G.MannersAPI
	if modules and type(modules.Fire) == "function" then
		modules:Fire("Favour." .. event, ...)
	end
	if ns.FavourFate then ns.FavourFate(event, ...) end
	ns.Guard("ledger " .. event, UpdateLedger, event, ...)
	-- "In character" counts the exchanges with each person this session from
	-- the same four moments, for its lines about meeting somebody again.
	local heard = ns.InCharacter and ns.InCharacter.Heard
	if type(heard) == "function" then ns.Guard("in character " .. event, heard, event, ...) end
end
ns.TellLedger = TellLedger

-- Somebody who asked comes after the people who buffed you and before your
-- group. One and a half rather than a renumbering, so the other numbers keep
-- meaning what they mean in the sort, the prompt's hold and bug reports.
local PRIORITY = { target = 0, owed = 1, asked = 1.5, group = 2, nearby = 3 }
-- A group member put first by a ready check or by coming back from the dead:
-- behind your deliberate target, ahead of everybody else.
PRIORITY.sweep = 0.5
-- Your own buff: behind everybody waiting on you for something -- your pick, a
-- ready check or a death, a favour, a request -- since they may walk off and
-- you will not; ahead of your group and passers-by, since what you carry is
-- what you fight with.
PRIORITY.self = 1.75
-- What you carry in the bags, with *Offer my food and flasks last*
-- (ownBuffs.itemsLast): behind passers-by, so a busy place offers other
-- people first and your own food and stones wait for a quiet moment.
PRIORITY.selfLast = 3.5
-- Your own buff, missing, with *Myself first* (priority.self, off; asked for
-- on CurseForge): ahead of everybody but your deliberate target.
PRIORITY.selfFirst = 0.25
-- For Share.lua, which keeps a group member for the fold as the walk does.
ns.PRIORITY = PRIORITY

-- The order inside one of those tiers, after the range (the sort at the end of
-- BuildQueue, and the prompt's pick: Prompt/Hold.lua, PickTop). First by what
-- the reading says: somebody read as missing the buff, then somebody nobody
-- could read (a guess must not come before a certain gap), then a top-up or a
-- refresh of what they still wear. Then by the buff's place in the walk
-- (CastableBuffs' order, written by BuildQueue for the scan in hand), so
-- everybody's Fortitude comes before anybody's Divine Spirit: a priest who put
-- Fortitude on the first of the party was kept on that one for Spirit and
-- Shadow Protection while the rest stood there with nothing. A group cast is
-- "missing" while anybody it counts is. A buff the walk has no place for (one
-- of your class's own, one only a request names) comes after the ones it has.
local walkPlace = {}
-- The entries kept for the fold alone (visit, `foldOnly`), one table apiece
-- reused from scan to scan: they leave the queue before it is handed on, so
-- nothing holds one, and a raid spread over a room made forty a scan.
local fold = { pool = {}, used = 0 }
local function OfferRank(entry)
	local reading = 2
	local group = entry.groupCast
	if group then
		if (group.missing or 0) > 0 then reading = 0 end
	elseif entry.known == false then
		reading = 0
	elseif entry.known == nil then
		reading = 1
	end
	local buff = entry.buff
	return reading, buff and walkPlace[buff.key] or 99
end
ns.OfferRank = OfferRank

-- The group's unit tokens, spelled out once rather than joined on every scan.
-- Their pets' too (raidpetN is raidN's, partypetN partyN's), walked only with
-- "My group's pets too" on, and `names`, the group's names for that walk
-- (ns.GroupNames), on this table to spare the main chunk a local. `strays` is
-- the scan's passers-by's pets (issue 98), tokens a visit found and sent
-- round again; `plateNames` and `plateFirst`, what ns.StrayNameShared counts.
local GROUP_TOKENS = { raid = {}, party = {}, raidpet = {}, partypet = {}, names = {}, petNames = {},
	strays = {}, plateNames = {}, plateFirst = {} }
for i = 1, 40 do
	GROUP_TOKENS.raid[i] = "raid" .. i
	GROUP_TOKENS.party[i] = "party" .. i
	GROUP_TOKENS.raidpet[i] = "raidpet" .. i
	GROUP_TOKENS.partypet[i] = "partypet" .. i
end

-- fn(unit, pointed). `pointed` marks a unit the player deliberately picked out:
-- target and focus, which stand until the player changes them. Mouseover is
-- wherever the cursor happens to be, and counting it would flash distant
-- strangers onto the prompt. Focus comes before mouseover because one verdict
-- is reached per person per scan, on whichever token reaches them first.
--
-- `pets` asks for the group's pets as well ("My group's pets too",
-- sources.pets; BuildQueue alone asks): fn(unit, nil, nil, owner), `owner`
-- being the token of the member the pet belongs to. Without it not one of
-- their tokens is touched, so the switch off costs a scan nothing.
--
-- `strays` is a list of tokens (BuildQueue's, the passers-by's pets of issue 98
-- that visit found and sent round again): fn(token, nil, nil, nil, true), last
-- of all, for the same reason as the group's pets.
local function IterateUnits(fn, pets, strays)
	fn("target", true)
	fn("focus", true)
	fn("mouseover")

	local owners, petTokens, count
	local n = plain(GetNumGroupMembers and GetNumGroupMembers()) or 0
	if n > 0 then
		local inRaid = plain(IsInRaid and IsInRaid()) == true
		local prefix = inRaid and "raid" or "party"
		local tokens = GROUP_TOKENS[prefix]
		count = inRaid and n or (n - 1)
		for i = 1, count do
			fn(tokens[i] or (prefix .. i))
		end
		if pets then
			owners, petTokens = tokens, inRaid and GROUP_TOKENS.raidpet or GROUP_TOKENS.partypet
		end
	end

	-- Our own list from NAME_PLATE_UNIT_ADDED (ns.nameplateUnits, Core.lua): a
	-- frame's token is a secret. The frames only when that list is empty.
	local plated = 0
	for token in pairs(ns.nameplateUnits) do
		if plain(UnitExists(token)) then
			plated = plated + 1
			fn(token)
		else
			ns.nameplateUnits[token] = nil
		end
	end

	if plated == 0 and caps.namePlates then
		local plates = safecall(C_NamePlate.GetNamePlates)
		if type(plates) == "table" then
			for _, plate in pairs(plates) do
				local token = plate and plain(plate.namePlateUnitToken)
				if token then fn(token) end
			end
		end
	end

	-- The group's pets, after everybody: a pet is filed under its name like
	-- anybody, and one verdict is reached per name per scan, so a person a
	-- token found is never walked over by a pet that shares their name.
	if petTokens then
		for i = 1, count do
			local token = petTokens[i]
			if token and owners[i] then fn(token, nil, nil, owners[i]) end
		end
	end
	if strays then
		for i = 1, #strays do fn(strays[i], nil, nil, nil, true) end
	end
end
-- For Courtesy.lua, which finds whoever asked by the same walk and files its entries in the request's tier.
ns.IterateUnits, ns.PRIORITY = IterateUnits, PRIORITY

-- The names of the hunters and warlocks of the group with a pet out, for
-- buff.notPetOut (BuildQueue asks once a scan; visit reads it per person). A
-- pet token exists only for group members, so nobody outside is ever read.
-- No pcall (busy path); every read goes through plain(), and a class or a pet
-- that cannot be read counts as no pet.
GROUP_TOKENS.petOut = {}
GROUP_TOKENS.petClasses = { HUNTER = true, WARLOCK = true }
function ns.PetOwnersOut()
	local out = GROUP_TOKENS.petOut
	wipe(out)
	local n = plain(GetNumGroupMembers and GetNumGroupMembers()) or 0
	if n <= 0 then return out end
	local inRaid = plain(IsInRaid and IsInRaid()) == true
	local tokens = inRaid and GROUP_TOKENS.raid or GROUP_TOKENS.party
	local pets = inRaid and GROUP_TOKENS.raidpet or GROUP_TOKENS.partypet
	for i = 1, inRaid and n or (n - 1) do
		local who, pet = tokens[i], pets[i]
		local class = who and plain(select(2, UnitClass(who)))
		if class and GROUP_TOKENS.petClasses[class] and plain(UnitExists(pet)) == true then
			local name = ns.UnitFullName(who)
			if name then out[name] = true end
		end
	end
	return out
end

-- The names of everybody in the group, you among them, as they are filed
-- (ns.UnitFullName) and by their first word, for the walk of the group's pets
-- (BuildQueue, visit): a pet is targeted by its name, and one named as a
-- person of the group could not be told from them on the /target line, nor
-- one named as another pet of the group or as your own pet. One
-- table, emptied and filled when asked, which is once a scan and only when a
-- pet is out.
function ns.GroupNames()
	local names = GROUP_TOKENS.names
	wipe(names)
	-- The pets' names are asked of a passer-by's pet too (issue 98), grouped
	-- or not, so they are emptied and your own pet's kept every time. And the
	-- scan's count of names near (ns.StrayNameShared) starts over here, this
	-- being asked once a scan, before any of its questions.
	local once = GROUP_TOKENS.petNames
	wipe(once)
	GROUP_TOKENS.platesRead = nil
	do
		local own = plain(UnitExists("pet")) and ns.UnitFullName("pet")
		if own then once[own] = true end
	end
	local function add(name)
		if not name then return end
		names[name] = true
		local first = ns.FirstName(name)
		if first then names[first] = true end
	end
	add(ns.UnitFullName("player"))
	local n = plain(GetNumGroupMembers and GetNumGroupMembers()) or 0
	if n > 0 then
		local inRaid = plain(IsInRaid and IsInRaid()) == true
		local tokens = inRaid and GROUP_TOKENS.raid or GROUP_TOKENS.party
		for i = 1, inRaid and n or (n - 1) do
			if tokens[i] and plain(UnitExists(tokens[i])) then add(ns.UnitFullName(tokens[i])) end
		end
		-- And a name two pets of the group go by (two hunters' "Wolf"), or one
		-- that is your own pet's: /target could not say which is meant, and one
		-- verdict a name would stand for both.
		local pets = inRaid and GROUP_TOKENS.raidpet or GROUP_TOKENS.partypet
		for i = 1, inRaid and n or (n - 1) do
			local token = pets[i]
			-- Your own by its owner, as Context.lua (ns.ContextTarget) has it.
			if token and plain(UnitExists(token)) and not plain(UnitIsUnit(tokens[i], "player")) then
				local name = ns.UnitFullName(token)
				if name then
					if once[name] then names[name] = true else once[name] = true end
				end
			end
		end
	end
	return names, once
end

-- Whether a passer-by's pet goes by a name anything else near you goes by
-- (issue 98): /target takes the first of the name, and could as well land on a
-- player, an NPC or a wild beast. Counted once a scan, on first asking, over
-- target, focus, mouseover and every nameplate, a unit met by two tokens (the
-- target with its nameplate) counted once. A name met on a unit other than
-- `unit` is shared, and so is one whose sameness the client withholds.
do
	local SAME_SPOTS = { "target", "focus", "mouseover" }
	-- Whether two tokens are one unit: by the GUID too, since WoW Forever and
	-- retail answer nothing for two tokens that are neither you nor your target
	-- (a pet that is your focus and has a nameplate). A GUID withheld says no.
	local function SameUnit(a, b)
		if a == b or plain(UnitIsUnit(a, b)) == true then return true end
		local guid = plain(UnitGUID(a))
		return guid ~= nil and guid == plain(UnitGUID(b))
	end
	local function Add(names, first, name, token)
		local n = names[name]
		if not n then
			names[name], first[name] = 1, token
		elseif not SameUnit(token, first[name]) then
			names[name] = n + 1
		end
	end
	-- Under the whole name and under its first word: /target takes a prefix, so
	-- a pet called Biter is also what "Biter Quill" is found by.
	local function Count(names, first, token)
		if not plain(UnitExists(token)) then return end
		local name = ns.UnitFullName(token)
		if not name then return end
		Add(names, first, name, token)
		local word = ns.FirstName(name)
		if word and word ~= name then Add(names, first, word, token) end
	end
	function ns.StrayNameShared(full, unit)
		local names, first = GROUP_TOKENS.plateNames, GROUP_TOKENS.plateFirst
		if not GROUP_TOKENS.platesRead then
			GROUP_TOKENS.platesRead = true
			wipe(names)
			wipe(first)
			for i = 1, #SAME_SPOTS do Count(names, first, SAME_SPOTS[i]) end
			for token in pairs(ns.nameplateUnits) do Count(names, first, token) end
		end
		local n = names[full]
		if not n then return false end
		return n >= 2 or not SameUnit(unit, first[full])
	end
end

-- The token that names this person at this moment, or nil. Asked by the
-- prompt's press (Prompt/Press.lua), which speaks only to somebody a token
-- still holds: a remembered passer-by and the tokenless favour have none, and
-- the token the scan found them by may name somebody else by now. Every token
-- the scan walks, compared by the name they are filed under (UnitFullName:
-- the surname on Forever, the realm elsewhere), so another "Weirbeard" is not
-- Weirbeard Jenkins. `hint`, the scan's token, is asked first. Once a press,
-- never on the scan.
function ns.UnitFor(name, hint)
	if type(name) ~= "string" then return nil end
	if hint and plain(UnitExists(hint)) and ns.UnitFullName(hint) == name then return hint end
	local found
	IterateUnits(function(unit)
		if not found and unit ~= hint and plain(UnitExists(unit)) and ns.UnitFullName(unit) == name then
			found = unit
		end
	end)
	return found
end

---------------------------------------------------------------------------
-- dungeons and raids
--
-- Two moments put a group member missing your buff at the front: a ready
-- check, which is when a buffer sweeps the group before a pull, and coming
-- back from the dead, which costs every buff. And two limits on offers nobody
-- asked for: the mana you keep for yourself, and the raid groups you were
-- given. A favour owed and a request from chat are held back by neither, but
-- for the floor's "While saving mana, still offer" set to your own buff or nothing.
---------------------------------------------------------------------------

-- How long a ready check counts as running when the client names no time, or
-- a nonsense one: the game's own lasts 35 seconds.
local READY_CHECK_SECONDS = 35
-- How long the group stays first once everybody has answered: the check is
-- where the pre-pull sweep starts, not all of it, and everybody answers in a
-- few seconds. The pull ends it sooner.
local READY_CHECK_AFTER = 60
-- With somebody away the check runs its whole time, and its end is heard as that
-- runs out or a moment later: how much later it is still the end of that check.
local READY_CHECK_LATE = 5
-- How long somebody back from the dead stays at the front: long enough to be
-- rezzed, to stand up and to be buffed, short enough to be about the death.
local REVIVED_SECONDS = 120
-- Once mana is being saved, how far past the floor it must climb before the
-- group comes back, so that one cast dipping under it and the regen climbing
-- back do not blink the group on and off the prompt between casts.
local MANA_MARGIN = 5

-- readyUntil: when the group stops coming first for a ready check, or nil;
-- checkEnds: when the check running now runs out, nil with none running.
-- down: [unit token] = the name read when it was seen dead (false when none
-- could be read). revived: [name] = GetTime() they were seen alive again.
-- prefix: which tokens `down` is about. saving: true while the mana floor is
-- holding offers back. One table for the main chunk's 200 locals.
local sweep = { readyUntil = nil, down = {}, revived = {}, prefix = nil, saving = nil }

-- Either end of a ready check repaints at once rather than at the next scan:
-- a ready check lasts seconds.
function addon:READY_CHECK(_, _, timeLeft)
	local seconds = plain(timeLeft)
	if type(seconds) ~= "number" or seconds <= 0 or seconds > 120 then seconds = READY_CHECK_SECONDS end
	sweep.checkEnds = GetTime() + seconds
	sweep.readyUntil = sweep.checkEnds
	if ns.Prompt then ns.Guard("ready check", ns.Prompt.Refresh, ns.Prompt) end
end

-- Everybody has answered, which in an organised raid takes seconds: the buffing
-- before the pull has only started, so the group stays first a while longer.
-- An end heard with no check running (a reload in the middle of one) starts
-- nothing.
function addon:READY_CHECK_FINISHED()
	local now, ends = GetTime(), sweep.checkEnds
	sweep.checkEnds = nil
	if ends and now - ends < READY_CHECK_LATE then
		sweep.readyUntil = now + READY_CHECK_AFTER
	end
	if ns.Prompt then ns.Guard("ready check over", ns.Prompt.Refresh, ns.Prompt) end
end

-- The pull is the real end of the sweep before it; called as the fight starts.
function ns.EndReadyCheck()
	sweep.readyUntil, sweep.checkEnds = nil, nil
end

function ns.ReadyCheckRunning(now)
	local untilAt = sweep.readyUntil
	return untilAt ~= nil and untilAt > (now or GetTime())
end

-- Who in the group has just come back from the dead, walked on every tick
-- rather than on UNIT_HEALTH, which fires hundreds of times a second in a raid
-- fight: forty questions every 0.4 s is cheaper, and the tick runs in fights
-- and while you are dead. A secret answer changes nothing. The name is read
-- as somebody dies, on every tick they lie dead, and as they stand up: a
-- roster change can hand the token to somebody else, dead or alive, and one
-- found under a new name is a new arrival, asked about Feign Death as such.
function ns.WatchGroupDeaths(now)
	local db = addon.db and addon.db.profile
	local down, revived = sweep.down, sweep.revived
	local n = plain(GetNumGroupMembers and GetNumGroupMembers()) or 0
	if not (db and db.priority.revived == true) or n <= 0 then
		sweep.prefix = nil
		if next(down) then wipe(down) end
		if next(revived) then wipe(revived) end
		-- With the switch off the group's dead are still looked for while a
		-- cast of yours covers a hidden reading (the note below).
		if n > 0 and ns.AnyCover() then
			local inRaid = plain(IsInRaid and IsInRaid()) == true
			local tokens = GROUP_TOKENS[inRaid and "raid" or "party"]
			-- Not a hunter's Feign Death, which costs no buffs (below).
			local feigning = _G.UnitIsFeignDeath
			for i = 1, math.min(inRaid and n or (n - 1), 40) do
				if plain(UnitIsDeadOrGhost(tokens[i])) == true
					and plain(type(feigning) == "function" and feigning(tokens[i])) ~= true then
					ns.NoteSeenDead(plain(UnitGUID(tokens[i])), now)
				end
			end
		end
		return
	end

	local inRaid = plain(IsInRaid and IsInRaid()) == true
	local prefix = inRaid and "raid" or "party"
	-- A party that became a raid renumbered everybody.
	if prefix ~= sweep.prefix then
		wipe(down)
		sweep.prefix = prefix
	end
	local tokens = GROUP_TOKENS[prefix]
	local count = math.min(inRaid and n or (n - 1), 40)
	-- Called directly, as UnitIsDeadOrGhost is: a group token never throws.
	local feigning = _G.UnitIsFeignDeath
	if type(feigning) ~= "function" then feigning = nil end
	for i = 1, count do
		local unit = tokens[i]
		local dead = plain(UnitIsDeadOrGhost(unit))
		if dead == true and down[unit] ~= nil then
			local name = ns.UnitFullName(unit)
			if name and name ~= down[unit] then down[unit] = nil end
		end
		-- A hunter's Feign Death reads as dead here, and standing up from it
		-- costs no buffs: taken as no answer, so nothing about them changes.
		-- Asked only of somebody not yet down: for one already down either
		-- answer leaves them so, and a wiped raid lying dead asked it of
		-- every one of them on every tick.
		if dead == true and down[unit] == nil and feigning and plain(feigning(unit)) == true then
			dead = nil
		end
		if dead == true then
			if down[unit] == nil then down[unit] = ns.UnitFullName(unit) or false end
			-- Their death took the buff a cast of yours covered (ns.CoveredByCast).
			-- The walk notes it too, but no walk runs while you are dead, mounted
			-- with Not while mounted on, or fighting in a battleground.
			if ns.AnyCover() then ns.NoteSeenDead(plain(UnitGUID(unit)), now) end
		elseif dead == false and down[unit] ~= nil then
			local was = down[unit]
			down[unit] = nil
			if was and ns.UnitFullName(unit) == was then revived[was] = now end
		end
	end
	-- Tokens past the end of a group that shrank.
	for unit in pairs(down) do
		local index = tonumber(unit:match("(%d+)$"))
		if not index or index > count then down[unit] = nil end
	end
	for name, at in pairs(revived) do
		if now - at >= REVIVED_SECONDS then revived[name] = nil end
	end
end

-- Why this group member goes to the front now, or nil: "readycheck" or
-- "revived". `ready` is the scan's reading of the ready check.
local function SweepReason(name, now, ready, db)
	if ready then return "readycheck" end
	local at = db.priority.revived == true and sweep.revived[name]
	if at and now - at < REVIVED_SECONDS then return "revived" end
	return nil
end

-- The raid group (1-8) a unit is in, or nil when it cannot be told: Core's
-- one reading of the roster, which the group casts ask too.
local RaidGroupOf = ns.RaidSubgroup

-- The raid groups still ticked, as "1, 2, 3", for /manners debug: nil when all
-- eight are (the setting changes nothing), false when none are.
function ns.BuffedRaidGroups()
	local db = addon.db and addon.db.profile
	local skip = db and db.filters and db.filters.skipRaidGroups
	if type(skip) ~= "table" or next(skip) == nil then return nil end
	local ticked = {}
	for group = 1, 8 do
		if not skip[group] then ticked[#ticked + 1] = tostring(group) end
	end
	if #ticked == 0 then return false end
	return table.concat(ticked, ", ")
end

-- WoW Forever and retail never show an addon your mana, in a fight or out of it
-- (Blizzard's UnitDocumentation.lua, SecretWhenUnitPowerRestricted), but they say
-- plainly whether you can pay for a spell, and what it costs. So there the floor is
-- judged by the dearest spell of yours that costs no more than it: at or under the
-- floor, never above it, or a full bar might never be enough.
do
	-- Your buffs' known ranks, { id, cost }, the dearest first. Made again with each
	-- capability probe (a rank, a talent), and until the client names a cost.
	local costs = {}
	local function CostOf(id)
		local ask = C_Spell and C_Spell.GetSpellPowerCost
		local list = type(ask) == "function" and plain(ask(id))
		if type(list) ~= "table" then return nil end
		for _, one in ipairs(list) do
			if type(one) == "table" and plain(one.type) == MANA then return plain(one.cost) end
		end
		return nil
	end
	local function Costs()
		if costs.of == caps.buffs then return costs end
		wipe(costs)
		local seen = {}
		local function add(id)
			if not id or seen[id] or not ns.SpellKnown(id) then return end
			seen[id] = true
			local cost = CostOf(id)
			if type(cost) == "number" and cost > 0 then costs[#costs + 1] = { id = id, cost = cost } end
		end
		for _, infos in ipairs({ caps.buffs or {}, caps.own or {} }) do
			for _, info in pairs(infos) do
				for _, id in ipairs(info.buff and info.buff.ranks or {}) do add(id) end
				add(info.groupRank)
			end
		end
		table.sort(costs, function(a, b)
			if a.cost ~= b.cost then return a.cost > b.cost end
			return a.id < b.id
		end)
		if #costs > 0 then costs.of = caps.buffs end
		return costs
	end

	-- Whether you are under `limit` percent of `most`, and the percent it was judged at.
	-- nil for the first where no spell answers: a form, say, where none can be cast.
	function sweep.UnderByCost(limit, most)
		local check = C_Spell and C_Spell.IsSpellUsable
		if type(check) ~= "function" then return nil end
		for _, one in ipairs(Costs()) do
			if one.cost * 100 <= limit * most then
				local usable, noMana = check(one.id)
				if plain(noMana) == true then return true, one.cost * 100 / most end
				if plain(usable) == true then return false, one.cost * 100 / most end
			end
		end
		return nil
	end

	-- The percent of your mana the floor really stops at where the client hides it, 0
	-- where no spell of yours is cheap enough to tell; nil where your mana is shown.
	-- A spell that will not say (a group buff with no reagent) is passed over, as in
	-- UnderByCost; where none will (a form), the dearest stands.
	function ns.ManaFloorByCost(floor)
		if plain(UnitPower("player", MANA)) ~= nil then return nil end
		local most = plain(UnitPowerMax("player", MANA))
		if type(most) ~= "number" or most <= 0 then return 0 end
		local check, dearest = C_Spell and C_Spell.IsSpellUsable, nil
		for _, one in ipairs(Costs()) do
			if one.cost * 100 <= floor * most then
				local at = math.max(1, math.floor(one.cost * 100 / most + 0.5))
				local usable, noMana
				if type(check) == "function" then usable, noMana = check(one.id) end
				if plain(usable) == true or plain(noMana) == true then return at end
				dearest = dearest or at
			end
		end
		return dearest or 0
	end
end

-- What a class with no buff for anybody else still does for them: the rules of
-- When I hold back stop these, so its pages show the rules (Options/Who.lua,
-- STILL_READ; Options/When.lua).
function ns.HelpsOthers()
	return (ns.Resurrect ~= nil and ns.Resurrect.Has() and true)
		or (ns.ClassHasCures ~= nil and ns.ClassHasCures() == true)
		or (ns.Courtesy ~= nil and ns.Courtesy.Active ~= nil and ns.Courtesy.Active() == true)
end

-- While the mana floor is holding back offers nobody asked for: the floor, and
-- the share of your mana at which the group comes back. nil when it is not
-- (off, a class with no mana bar, or a client that hides your mana and no spell to
-- tell it by, which offers as before). Saving starts under the floor and lasts until
-- MANA_MARGIN past it.
function ns.SavingMana()
	local db = addon.db and addon.db.profile
	-- A hunter's pages have no floor (another character's, on a shared profile).
	if caps.hasClassBuffs ~= true and not ns.HelpsOthers() then
		sweep.saving = nil
		return nil
	end
	local floor = db and db.filters and db.filters.manaFloor
	-- The extra five points prevent flicker for one setting. A new floor
	-- or a different profile must start from the reading it has now.
	if sweep.manaProfile ~= db or sweep.manaFloor ~= floor then
		sweep.manaProfile, sweep.manaFloor = db, floor
		sweep.saving, sweep.resume = nil, nil
	end
	if type(floor) ~= "number" or floor <= 0 then
		sweep.saving = nil
		return nil
	end
	-- Nor before a battleground's or an arena's gates open, where a cast costs
	-- nothing (Battle.lua): asked only with a floor set.
	if ns.Battle.State() == "prep" then
		sweep.saving = nil
		return nil
	end
	local most = plain(UnitPowerMax("player", MANA))
	local mana = plain(UnitPower("player", MANA))
	if type(most) ~= "number" or most <= 0 then
		sweep.saving = nil
		return nil
	end
	local resume = math.min(floor + MANA_MARGIN, 100)
	local limit = sweep.saving and resume or floor
	if type(mana) ~= "number" then
		local under, at = sweep.UnderByCost(limit, most)
		-- No spell answering says nothing new: what was so stays so.
		if under == nil and ns.ManaFloorByCost(floor) == 0 then under = false end
		if under ~= nil then sweep.saving, sweep.resume = under or nil, at and math.ceil(at) end
		if sweep.saving then return floor, sweep.resume or resume end
		return nil
	end
	sweep.saving = mana * 100 < limit * most or nil
	if sweep.saving then return floor, resume end
	return nil
end

-- What the floor still offers while it holds back ("While saving mana, still offer",
-- filters.manaFloorKeeps; asked for on CurseForge, where on WoW Forever most
-- offers are favours and a floor that let them all through kept no mana):
--   "asked"  people who buffed you or asked, and your own buff (as it always did)
--   "self"   your own buff alone
--   "none"   nothing at all
-- A favour held back is not let go: the debt stays and waits for the mana.
do
	local KEEPS = { asked = true, self = true, none = true }
	function ns.ManaFloorKeeps(db)
		db = db or (addon.db and addon.db.profile)
		local keeps = db and db.filters and db.filters.manaFloorKeeps
		return KEEPS[keeps] and keeps or "asked"
	end
end

-- The same as every line about the floor says it, with "Myself" asked: one of
-- "askedself", "asked", "self" or "none". Your own buff is kept only where
-- Myself offers one, so "self" without it is nothing.
function ns.ManaFloorKept()
	local keeps = ns.ManaFloorKeeps()
	local own = ns.OffersSelf()
	if keeps == "asked" then return own and "askedself" or "asked" end
	if keeps == "self" and own then return "self" end
	return "none"
end

-- Whether "Not while mounted" is keeping the prompt away right now: one answer
-- for the queue, a keypress on the empty prompt and /manners debug. A withheld
-- answer counts as not mounted, so the switch can hide the prompt but never
-- lose it.
function ns.HiddenWhileMounted()
	local db = addon.db and addon.db.profile
	if not (db and db.filters and db.filters.hideMounted == true) then return false end
	if type(IsMounted) ~= "function" then return false end
	return plain(safecall(IsMounted)) == true
end

-- Whether "Hide the prompt while I'm fishing" holds the prompt back now: a
-- fishing pole (weapon subclass 20) in the main hand. A weapon the game will
-- not name counts as no pole.
function ns.HiddenWhileFishing()
	local db = addon.db and addon.db.profile
	if not (db and db.filters and db.filters.hideFishing == true) then return false end
	return type(ns.HandWeapon) == "function" and ns.HandWeapon(16) == 20
end

local craftUntil = 0

-- Whether "Hide the prompt while I'm crafting" holds the prompt back now: a
-- profession window open (TRADE_SKILL_SHOW until TRADE_SKILL_CLOSE, or the
-- classic CraftFrame shown), or a tradeskill cast going (UnitCastingInfo's
-- sixth return) and two seconds past its end, so Create All's gaps do not
-- flash the prompt. Never in a fight: the pull's queue must stay whole.
function ns.HiddenWhileCrafting()
	local db = addon.db and addon.db.profile
	if not (db and db.filters and db.filters.hideCrafting == true) then return false end
	if InCombatLockdown() or (type(_G.UnitAffectingCombat) == "function" and plain(_G.UnitAffectingCombat("player")) == true) then return false end
	if ns.craftWindowOpen == true then return true end
	local craft = _G.CraftFrame
	if type(craft) == "table" and type(craft.IsShown) == "function" and craft:IsShown() == true then return true end
	local now = GetTime()
	local casting = _G.UnitCastingInfo
	if type(casting) == "function" then
		local _, _, _, _, endMS, trade = casting("player")
		if plain(trade) == true then
			endMS = plain(endMS)
			craftUntil = (type(endMS) == "number" and endMS / 1000 or now) + 2
			return true
		end
	end
	return craftUntil > now
end

-- Whether you are up in the air, where a cast fails ("You are mounted") rather
-- than taking you off the mount: warcraft.wiki.gg, Mount macros, "If you are
-- flying, you can no longer cast spells". Not with the client's Auto Dismount
-- in Flight on (autoDismountFlying, off by default), which drops you instead.
-- The queue still offers, as it does on the ground; the press asks this for
-- its spoken line alone (Prompt/Press.lua, HoldLine), and the refusal is
-- yours, not theirs (CASTER_SIDE). A withheld answer counts as on the ground.
function ns.FlyingCastFails()
	if plain(safecall(_G.IsFlying)) ~= true then return false end
	local value = plain(safecall(_G.GetCVar or (C_CVar and C_CVar.GetCVar), "autoDismountFlying"))
	return not (value == "1" or value == 1 or value == true)
end

---------------------------------------------------------------------------
-- flagged for PvP
--
-- A buff on somebody flagged for PvP flags you too, for minutes -- and so does
-- a group spell or a shout landing on one flagged member of your party, and on
-- Mists and retail any buff cast on one of you (LandsOnParty). So while "Skip
-- players flagged for PvP" is on and you are not flagged yourself, nobody who
-- reads as flagged is offered anything, whatever the reason. While
-- you are flagged -- a battleground, /pvp, an enemy town -- buffing them costs
-- nothing more and the rule stands aside; not while your own flag is running
-- out, though (YouAreFlagged), since a buff restarts that countdown. Your own
-- entry (SelfEntry) never passes through it, unless the buff lands on your
-- whole party (LandsOnParty); held back, your class's own take its place.
--
-- A flag the game will not show is "cannot tell", and the person is offered.
-- Somebody no token reaches -- a favour from a stranger, a passer-by
-- remembered -- is judged on the flag last read off them, kept on the debt and
-- on the memory. A favour owed to somebody flagged stays owed, and is offered
-- if the flag drops while it is still remembered: the lesser case (a flag lasts
-- five minutes, a favour two by default), so nothing promises it to the player.
--
-- War Mode: Forever has Retail's C_PvP war mode calls but no way to switch it
-- on, and where it is on, a player in it reads as flagged anyway. So nothing
-- asks about War Mode.
---------------------------------------------------------------------------

-- Whether a unit is flagged, the free-for-all flag included: true, false, or
-- nil when the game will not say. Called directly (the policy atop Core.lua):
-- the walk has already handed the same token to UnitExists and the rest.
-- Written out rather than as `f and plain(f(unit)) or nil`, which turns a
-- definite false into nil.
local function PvPFlag(unit)
	local isPvP, isFFA = _G.UnitIsPVP, _G.UnitIsPVPFreeForAll
	local pvp, ffa
	if type(isPvP) == "function" then pvp = plain(isPvP(unit)) end
	if type(isFFA) == "function" then ffa = plain(isFFA(unit)) end
	if pvp == true or ffa == true then return true end
	if pvp == false and ffa == false then return false end
	return nil
end
ns.PvPFlag = PvPFlag

-- Whether you are flagged, which stands the rule aside, and second whether it
-- stands only because your flag is running out. Your own flag withheld counts
-- as not flagged -- except in a battleground or arena -- because the mistakes
-- are unequal: one costs an offer, the other the very flag the setting spares
-- you. Flagged with the countdown running (after /pvp off, a flagged player
-- buffed, an enemy town left) counts as not flagged outside a battleground or
-- arena: every flagged player buffed restarts the five minutes (the owner's
-- own report). A countdown the game will not show is no countdown.
local function YouAreFlagged()
	local mine = PvPFlag("player")
	if mine == false then return false end
	local inside, kind = safecall(_G.IsInInstance)
	local battle = (inside == true or inside == 1) and (kind == "pvp" or kind == "arena")
	if mine == nil or battle then return battle end
	if safecall(_G.IsPVPTimerRunning) == true then return false, true end
	return true
end

-- Inside an instance of any kind (a dungeon, raid, battleground, arena or
-- scenario), by the game's word; could-not-tell is outside, so nothing is held
-- back on a guess. Not player housing, whose neighbourhoods and houses are kinds of
-- place of their own (Blizzard_FrameXML/InstanceDifficulty.lua, live and forever
-- branches): people meet there, and no rule about dungeons means it.
local HOUSING = { neighborhood = true, interior = true }
function ns.HousingKind(kind) return kind ~= nil and HOUSING[kind] == true end
local function Inside()
	local inside, kind = safecall(_G.IsInInstance)
	inside, kind = plain(inside), plain(kind)
	return (inside == true or inside == 1) and type(kind) == "string" and kind ~= "none"
		and not HOUSING[kind]
end

-- Which place rule is holding back offers right now, as BuildQueue reads them
-- (its "Passers-by left alone out in the world" block): "both", "cities" or
-- "inns" (Offer nothing in cities and inns, by its Where), "instances" (the
-- dungeon switch), "battle" (Offer nothing in battlegrounds and arenas on, in
-- one of them), "world" (Only in cities and inns: passers-by alone, out in the
-- world), or nil. For the lines that name the rule where a player looks
-- (Options/Launcher.lua); tests/scenarios/par-clarity.lua holds the answer to
-- what the queue then offers, rule by rule.
function ns.PlaceHold(now)
	local db = addon.db and addon.db.profile
	local f = db and db.filters
	if type(f) ~= "table" then return nil end
	if ns.Battle.State(now) then
		-- There the battleground's own switch decides, whatever the others say.
		if not ns.Battle.On("team") then return "battle" end
	else
		if f.quietInTowns == true and Resting() == true then
			local where = f.quietInTownsWhere
			if where ~= "cities" and where ~= "inns" then return "both" end
			-- A map the client will not name holds back both.
			local city = ns.InCity()
			if city == nil then return "both" end
			if city == (where == "cities") then return where end
		end
		if f.quietInInstances == true and Inside() then return "instances" end
	end
	if f.restingOnly == true and db.sources.strangers == true and Resting() == false then return "world" end
	return nil
end

local function PvPRuleStands(db)
	return db.filters.skipPvP == true and not YouAreFlagged()
end

-- Whether the rule would hold back somebody whose flag reads `flag`: for the
-- favour's chat line (Favours.lua), which is said before any scan.
function ns.PvPHoldsBack(flag)
	local db = addon.db and addon.db.profile
	return flag == true and db ~= nil and PvPRuleStands(db)
end

-- What the last scan made of it, for the prompt (HeldForPvP), /manners debug
-- and Diagnostics: `names` everybody held back, `groups` the group casts and
-- shouts held back ({ spell, label, name } each), `stands` whether the rule
-- stood, `you` whether it stood aside because you are flagged, `countdown`
-- whether it stood only because your flag is running out. Every scan starts
-- it again.
local pvpScan = { names = {}, groups = {} }

-- The record of the scan under way while the rule stands in it, nil while
-- it does not: GroupCasts writes the group casts it holds back into it.
function ns.PvPRecord()
	if pvpScan.stands then return pvpScan end
	return nil
end

-- Whether a press on this entry lands on the whole party, whoever it names: a
-- shout, or, on a set whose buffs cast on somebody in your party or raid land
-- on every one of them (ns.WIDE_CASTS: Mists, retail), a buff aimed at a group
-- member or at yourself in a group. A stranger outside the group takes it
-- alone, and so does anybody given a buff marked `alone` or one of your
-- class's own. On those sets a shout and such a buff both reach the whole
-- party and raid within 100 yards (Buffs.lua), which is where ShoutFlagged
-- looks.
local function LandsOnParty(entry)
	local buff = entry.buff
	-- A cure on yourself lands on you alone (Cures.lua).
	if not buff or entry.cure then return false end
	if buff.selfCast then return true end
	return ns.WIDE_CASTS == true and entry.inGroup == true and not entry.groupCast
		and not buff.alone and not buff.own
end
ns.LandsOnParty = LandsOnParty

-- Whether the prompt must let go of this entry for PvP: the last scan held
-- its person back -- which the prompt, having just scanned, is asking about
-- this moment -- or it is a group cast, a shout or a buff that lands on the
-- whole party (LandsOnParty), and somebody in it reads as flagged now. The
-- panel's hold and a press both ask, so neither outlasts a flag raised since
-- the paint.
function ns.HeldForPvP(entry)
	if not (entry and entry.name and pvpScan.stands) then return false end
	if pvpScan.names[entry.name] then return true end
	if entry.groupCast then return ns.GroupCastFlagged(entry) ~= nil end
	if LandsOnParty(entry) then return ns.ShoutFlagged() ~= nil end
	return false
end

-- For /manners debug and Diagnostics: who the rule is holding back, in the
-- words the rest of those lines use. `scan` scans first, for a page that is not
-- repainted by one.
function ns.PvPLines(scan)
	if scan then ns.Guard("PvP lines", ns.BuildQueue) end
	local out = {}
	if pvpScan.you then
		out[1] = L["|cffffd100you are flagged for PvP|r -- players flagged for PvP are offered until you are not"]
		return out
	end
	-- Flagged, and yet the rule stands: said, or the list below reads as
	-- the tooltip's "ignored while you are flagged" broken.
	if pvpScan.countdown then
		out[1] = L["|cffffd100your PvP flag is running out|r -- players flagged for PvP are not offered, since buffing one would start it again"]
	end
	local names = {}
	for name in pairs(pvpScan.names) do names[#names + 1] = name end
	table.sort(names)
	-- A handful by name, then a count: a battleground crowd is forty.
	for i, name in ipairs(names) do
		if i > 5 then
			out[#out + 1] = L["...and %d more flagged for PvP"]:format(#names - 5)
			break
		end
		out[#out + 1] = L["|cffffffff%s|r: flagged for PvP -- buffing them would flag you"]:format(name)
	end
	for _, held in ipairs(pvpScan.groups) do
		out[#out + 1] = L["no %s for %s: |cffffffff%s|r is flagged for PvP, and it would land on them too"]
			:format(held.spell, held.label, held.name)
	end
	return out
end

-- A shout lands on your whole party (in a raid your subgroup, or the whole
-- raid where shouts reach it: ShoutFlagged), whoever the prompt names, so
-- while the rule stands one flagged member holds back every shout, as for a
-- group cast, each a verdict. So does a buff that lands on the whole party
-- however it is aimed (LandsOnParty), yours included. The party is walked
-- only when one is queued. Returns what is kept, and the flagged member's
-- name when it held anything back. `among` says who holds it back: ShoutFlagged,
-- written down for the PvP lines (`record`), or ShoutFighting.
local function HoldShouts(queue, rejected, inRaid, among, record)
	local shout
	for _, entry in ipairs(queue) do
		if LandsOnParty(entry) then
			shout = entry.buff
			break
		end
	end
	local flagged = shout and among(inRaid)
	if not flagged then return queue end
	if record then
		local label = not inRaid and L["your party"]
			or ns.PARTY_IS_SUBGROUP and L["your group"] or L["your raid"]
		pvpScan.groups[#pvpScan.groups + 1] = { spell = ns.BuffName(shout), label = label, name = flagged }
	end
	local kept = {}
	for _, entry in ipairs(queue) do
		if LandsOnParty(entry) then
			rejected[entry.name] = true
		else
			kept[#kept + 1] = entry
		end
	end
	return kept, flagged
end

---------------------------------------------------------------------------
-- passers-by, remembered
--
-- Friendly nameplates are off by default, so for most players a stranger is
-- found by the cursor alone: "mouseover" is the one token that reaches them,
-- and it goes the moment the cursor leaves them for the prompt. The next scan
-- had nobody, the empty-queue fuse took the prompt down, and the offer
-- vanished on the way to being clicked, every time (a CurseForge report on
-- 1.1.0). With nameplates on, somebody pacing the edge of "Passers-by within"
-- blinked on and off the same way.
--
-- So a passer-by offered through a token nobody pointed at -- the cursor, a
-- nameplate -- is remembered by name, and for a few seconds after the last
-- token reached them is offered as the owed fallback offers a favour: no
-- token, the macro's /target line, range unknown. A cast on somebody who has
-- walked off is refused, and the back-off (NoteRefusal) lets them go. Only
-- plain data is kept, never a unit token, which may name somebody else by then.
--
-- Somebody who asked in chat is remembered the same way while the request
-- stands: a request names a person, not a unit. Somebody who buffed you longer
-- ago than "Let them go after" is offered by the owed fallback again for the
-- same few seconds after a token last reached them (`near` on the debt): being
-- found is evidence of reach as good as a fresh favour.
---------------------------------------------------------------------------

-- How long after the last token reached them. Reaching the prompt and reading
-- it takes a second or two; somebody running off at seven yards a second
-- leaves a buff's thirty yards in about three, somebody standing about far
-- later. Ten covers the trip, and a runner costs one refused cast; longer
-- would fill the queue with a crowd long gone.
local LINGER_SECONDS = 10
-- Past the Nearby step, or last found on a nameplate, nobody is on their way
-- to the prompt; the ten seconds are for the cursor's trip.
local SHORT_LINGER_SECONDS = 3
-- A city square puts dozens of people through the scan in ten seconds; the
-- ones seen longest ago make room.
local LINGER_CAP = 40

-- [name] = { seen, reason, within, buff, class, targetName, hasMana, known,
-- checked, expires, close, pvp }: `seen` is the last moment a token reached
-- them (near enough, for a passer-by), `reason` why they were offered then --
-- "nearby" or "asked" -- and `within` the "Passers-by within" step that
-- judged a passer-by near. The rest is what their queue entry said then,
-- `expires` being the top-up's remaining time as a moment on the clock, so it
-- counts down while they are unseen, `hasMana` what the walk read for "Only
-- buffs they can use", and `pvp` their PvP flag as last read (nil when the
-- setting is off, which reads none).
local passing = {}
ns.passersBy = passing

-- Written by the walk for every passer-by or asker it offers through a token
-- nobody pointed at, from the entry it just queued. Somebody new makes room
-- first.
local function RememberPasserBy(entry, now, within, hasMana, guid)
	local memo = passing[entry.name]
	if not memo then
		local held, oldest, at = 0, nil, nil
		for who, other in pairs(passing) do
			held = held + 1
			if not at or other.seen < at then oldest, at = who, other.seen end
		end
		if held >= LINGER_CAP then passing[oldest] = nil end
		memo = {}
		passing[entry.name] = memo
	end
	memo.seen, memo.reason, memo.within = now, entry.reason, within
	memo.buff, memo.class, memo.targetName = entry.buff, entry.class, entry.targetName
	memo.hasMana = hasMana
	memo.plate = type(entry.unit) == "string" and entry.unit:find("^nameplate") ~= nil
	memo.isMelee = entry.isMelee
	-- For the /ignore list, asked of a name alone when the person is no longer in
	-- reach (OfferPassersBy).
	memo.guid = guid
	memo.pvp = entry.pvp
	-- The reading as well, so the panel keeps saying what it said while they
	-- had a token: "needs" does not turn into "unverified" as the cursor
	-- leaves them.
	memo.known, memo.checked, memo.close = entry.known, entry.checked, entry.close
	memo.withheld = entry.withheld
	memo.guild = entry.guild or GuildOf(nil, entry.name, now)
	-- Their level while a token still says it, for the rank the macro names
	-- once none does (Prompt/Macro.lua, ns.CastName): without it a low
	-- passer-by remembered was cast at your best rank, and refused (GitHub
	-- issue 42). A level withheld or a skull is none.
	local level = entry.unit and plain(UnitLevel(entry.unit))
	memo.level = type(level) == "number" and level >= 1 and level or nil
	memo.expires = entry.remaining and (now + entry.remaining) or nil
	memo.seconds, memo.lead, memo.leadKind = entry.duration, entry.lead, entry.leadKind
end

-- The fight is over (PLAYER_REGEN_ENABLED): a passer-by remembered on a
-- reading the client withheld is let go, since nothing can read them again
-- without a token and the fight refused everybody. A token reaching them
-- asks afresh. Somebody who asked stays: the request is the reason. So does a
-- refusal that no fight made (a buff this client never shows): letting it go
-- only took them off the prompt until the next scan.
function ns.ForgetUnreadPassersBy()
	for name, memo in pairs(passing) do
		if memo.reason == "nearby" and memo.withheld then passing[name] = nil end
	end
end

-- "Skip players of my class, who can buff themselves": the same rank
-- exception on the walk and for a player the cursor has just left.
local function CanSelfServe(candidate, level)
	if candidate.selfCast or candidate.talent then return false end
	local info = ns.BuffInfo(candidate)
	local need = ns.RankLevel(info and info.topRank) or 1
	return level == nil or level < 0 or level >= need
end

-- Whether the buff they were offered is still one the walk would offer them:
-- still switched on and learned (the scan's `candidates`), still the pin where
-- one is set, and, for a passer-by with "Only buffs they can use" on, still of
-- use to them (a request asks for what it asks for). Not re-picked when it is
-- not: without a token nothing says what else they lack, and the reading kept
-- is about this buff alone. `askOnly` is the scan's neverAuto spells a request
-- may name (ns.AskOnlyBuffs), still castable for somebody who asked for one.
local function StillCastable(memo, candidates, f, askOnly, shoutCombatAllowed, named, townShort)
	local key = memo.buff.key
	local pinned = ns.PinnedBuff()
	if pinned and pinned.key ~= key then return false end
	if townShort and not named then
		local seconds = ns.BuffSeconds(memo.buff)
		if seconds and seconds > 0 and seconds <= townShort then return false end
	end
	-- Held to you alone since they were remembered (Offer to: Only me): theirs
	-- no longer, unless they asked for it by name.
	local db = addon.db and addon.db.profile
	if memo.buff.returnOnly and not named and db and db.buff.keptBack and db.buff.keptBack[key] then return false end
	local meOnly = db and db.buff.meOnly
	if (memo.buff.tankChoice or memo.buff.meChoice) and meOnly and meOnly[key] and not named then return false end
	-- Held to your group since (Offer to: My group): nobody remembered here is of it.
	if memo.buff.meChoice and db and db.buff.groupHeld and db.buff.groupHeld[key] and not named then return false end
	-- Held to the tanks of your group since (Offer to: Tanks only), which holds
	-- it from everybody outside the group, as anybody remembered here is.
	local tanksOnly = db and db.buff.tanksOnly
	if memo.buff.tankChoice and tanksOnly and tanksOnly[key] and not named
		and not (db.buff.tanksOutside and db.buff.tanksOutside[key]) then
		return false
	end
	-- Held to your group again since ("to passers-by too" unticked under a buff
	-- Manners keeps to the group, Detect Invisibility): nobody remembered here
	-- is of the group, asking or not, as Castable answers a token on them.
	if memo.buff.membersOnly and not ns.PassersToo(memo.buff) then return false end
	if memo.reason == "asked" and (memo.buff.groupOnly or memo.buff.partyOnly or memo.buff.oneTarget) then return false end
	-- Might, once "Don't offer Might to mages, warlocks and priests" is on.
	if memo.buff.meleeOnly and not named and db and db.buff.skipCasters == true
		and ns.CASTER_CLASSES[memo.class] then
		return false
	end
	if memo.buff.recipientMelee and memo.reason ~= "asked" and db then
		if db.buff.shoutMelee == true and memo.isMelee ~= true then return false end
		if db.buff.shoutCombatInstances == true and shoutCombatAllowed ~= true then return false end
	end
	for _, buff in ipairs(candidates) do
		if buff.key == key then
			return not (f.relevantOnly and not named
				and buff.manaOnly and memo.hasMana == false)
		end
	end
	if askOnly and named then
		for _, buff in ipairs(askOnly) do
			if buff.key == key then return true end
		end
	end
	return false
end

-- The walk's second half for the remembered: everybody no token reached this
-- scan, offered by name until LINGER_SECONDS after one last did. In
-- `rejected` (the walk's), true is a verdict about the person -- covered,
-- dead, out of range, listed, outside a city -- and lets them go; "far" is
-- only the nearness check, which does not (see visit). `drop` turns every
-- passer-by down, but not somebody who asked: a request is a source of its
-- own. Somebody last read as flagged for PvP is let go while the rule stands,
-- and recorded.
--
-- Letting somebody go on a verdict writes it into `rejected` too, which
-- BuildQueue hands the prompt, so the cursor's hold cannot outlast it
-- (hovering, Prompt/Prompt.lua). Running out of time is no verdict. `verdict`
-- is the scan's never-offer answers (NeverVerdicts); `askOnly`
-- StillCastable's; `ignoring` that the /ignore list has anybody on it, whom
-- no memory offers either: a member of the group stays offered, and so is
-- remembered, and the group may be gone by the time the memory is read.
local function OfferPassersBy(queue, seen, rejected, now, db, candidates, askOnly, verdict, passerLevel, townShort, drop, ignoring,
	dropAsked, shoutCombatAllowed)
	local skipClasses = SkippedClasses(db.filters)
	local mute = Mute.Source(db)
	for name, memo in pairs(passing) do
		local debt = db.sources.owed and owed[name]
		local nearby = memo.reason == "nearby"
		-- Asking again can replace a named request while the unit is gone.
		local standing, named
		if not nearby then standing, named = ns.StillAsked(name, memo.buff.key, now) end
		-- Remembered while you were flagged yourself, and flagged when last
		-- read: held back like anybody a token finds flagged, and so let go,
		-- a verdict. A token reaching them again reads the flag afresh.
		local flagged = pvpScan.stands and memo.pvp == true
		if flagged then pvpScan.names[name] = true end
		-- Let go for good on any of these. Near by a "Passers-by within" step
		-- that no longer stands is not near, so narrowing it applies at once.
		-- One block test covers a right-press skip and a press that reached
		-- nobody (the whole person), the retry cooldown a press on this buff
		-- wrote, and the back-off after refusals. A request answered, lapsed
		-- or switched off is no reason left to offer them.
		if (nearby and (drop or memo.within ~= db.filters.proximity))
			or (nearby and db.filters.passersPicked == true)
			or (memo.level and memo.level < (db.filters.minLevel or 1))
			or (nearby and db.filters.skipSameClass and memo.class == caps.class and CanSelfServe(memo.buff, memo.level))
			or (nearby and skipClasses and memo.class and skipClasses[memo.class])
			or (nearby and passerLevel and memo.level and memo.level > passerLevel)
			or (nearby and memo.guild and ns.GuildLeftOut(db, memo.guild))
			or (not nearby and not standing)
			or (not nearby and dropAsked)
			or (ns.zonedAt and memo.seen < ns.zonedAt)
			or rejected[name] == true
			or flagged
			or not StillCastable(memo, candidates, db.filters, askOnly, shoutCombatAllowed, named, townShort)
			or ns.IsBlocked(name, memo.buff.key, now)
			or (db.filters.verifiedOnly and nearby and memo.checked and memo.known == nil)
			or ListedAs(name, verdict) ~= nil
			or (mute and not (debt and LiveExpiry(debt) > now) and Mute.Listed(mute, name, nil, now, memo.guild))
			or (ignoring and ns.Ignored(name, memo.guid))
			or not SafeForMacro(name) then
			passing[name] = nil
			if not seen[name] then rejected[name] = true end
		elseif now - memo.seen >= LINGER_SECONDS then
			passing[name] = nil
		elseif nearby and now - memo.seen >= SHORT_LINGER_SECONDS and rejected[name] ~= "unread"
			and (rejected[name] == "far" or (memo.plate and not seen[name])) then
			passing[name] = nil
		elseif rejected[name] == "unread" then
			-- A token reached them this scan and the client would not say
			-- (visit): what was read of them before says nothing more.
		elseif not seen[name] and not (debt and LiveExpiry(debt) > now) then
			-- Neither a token this scan nor a favour, whose paths offer them.
			queue[#queue + 1] = {
				name = name,
				short = ShortName(name),
				targetName = memo.targetName,
				class = memo.class,
				buff = memo.buff,
				reason = memo.reason,
				inGroup = false,
				priority = PRIORITY[memo.reason],
				-- ranged is left unwritten, as on the owed fallback: nothing
				-- measured them this scan.
				-- Offered from memory alone, which the pull's own repaint
				-- leaves out (Prompt/Fight.lua, ForFight): a press in the fight
				-- is no time to find out whether they are still about.
				remembered = true,
				known = memo.known,
				remaining = memo.expires and (memo.expires - now) or nil,
				checked = memo.checked,
				close = memo.close,
				duration = memo.seconds,
				lead = memo.lead,
				leadKind = memo.leadKind,
			}
			local decision = ns.ContextDecision("buff", "buff", name,
				PRIORITY[memo.reason], memo.reason, true, math.max(0, now - memo.seen))
			queue[#queue].priority, queue[#queue].reason = decision.priority, decision.reason
			-- Written after the table is built, as in the scan's own entry.
			if db.prompt.showGuild and memo.guild then queue[#queue].guild = memo.guild end
			if memo.level then queue[#queue].level = memo.level end
		end
	end
end

-- Favours whose giver the walk has just read as covered (BuildQueue marks the
-- debt, `covered`: their GUID, or true where the client gave none): they wear
-- everything you could give them with more than the top-up lead left, whoever
-- cast it, and "Buff them back even when they already have my buff" is off.
-- Nothing is left to return, so the favour is let go at once rather than
-- sitting as Still owed with nothing on the prompt: the ledger files it with
-- its own reason, and the line follows only a "buffed you" line that promised
-- the prompt (`said` on the debt). Run after the walk, never from inside it,
-- and the names gathered before any debt is cleared. Not on a reading kept
-- from before a fight (Core.lua, ReadingSource): the next reading the client
-- gives decides.
local function LetGoCovered(db, candidates)
	local names
	for name, entry in pairs(owed) do
		local guid = entry.covered
		if guid then
			entry.covered = nil
			local kept = false
			if guid ~= true then
				for i = 1, #candidates do
					if ns.ReadingSource(guid, candidates[i].key) == "kept" then
						kept = true
						break
					end
				end
			end
			if not kept then
				names = names or {}
				names[#names + 1] = name
			end
		end
	end
	if not names then return end
	for i = 1, #names do
		local name = names[i]
		local said = owed[name].said
		owed[name] = nil
		TellLedger("LetGo", name, "covered")
		ns.Trail("favour", "let go: they already wear everything you could give them", name)
		if said and db.verbose then
			addon:Print(L["|cff80ff80%s already has your buff|r -- nothing to return, so the favour is let go"]:format(name))
		end
	end
	SaveDebts()
end

-- PickBuffFor's callbacks for the queue, at file level so that no person
-- costs a closure. The tokenless path has no aura to read, hence NoReading.
-- "Skip players of my class, who can buff themselves": somebody of your class,
-- offered unasked, whose level is at or past the one your best rank of this
-- buff is learned at (Buffs.lua, RANK_LEVEL), could give themselves the same.
-- One below it is still offered: yours is better than theirs. A talent buff,
-- which not everybody of the class has, and a shout, which reaches them
-- anyway, are never skipped this way. A level the client will not give is
-- taken as one that could cast it, and -1 (a skull) is above every rank.
-- Handed to PickBuffFor as opts.skip, apart from opts.blocked: a paladin's
-- walk reads a block as "just offered, wait", and the skip read that way left
-- another paladin with nothing.
local function SelfServed(candidate, opts)
	return opts.sameClass and CanSelfServe(candidate, opts.level)
end

local function QueueBlocked(candidate, opts)
	return ns.IsBlocked(opts.name, candidate.key, opts.now)
end

-- The walk's aura reading, off the unit, GUID and `checked` the walk writes
-- into opts. The client's answer, and nothing else: a policy (offer the owed
-- regardless) must never be written as a reading, or PickBuffFor takes it for
-- the client saying nothing landed. Choosing not to look answers nil, not
-- false, since the walk stops at the first definite gap.
local function ReadAura(buff, opts)
	if not opts.checked then return nil end
	local has, remaining, mine, over, seconds, caster = UnitHasBuff(opts.unit, buff, opts.guid)
	-- The game hides their buffs and our cast landed: it stands, no timer.
	if has == nil and ns.CoveredByCast(opts.name, buff, opts.now, opts.guid) then return true, nil, true end
	-- "Give passers-by the lowest rank": a passer-by wearing any rank of it is covered, and the lowest is refused under a stronger one.
	if has == false and opts.lowRank and ns.ReadingSource(opts.guid, buff.key, opts.now) == "below" then return true, nil, caster, true, nil, caster end
	return has, remaining, mine, over, seconds, caster
end

-- The one buff the last reading of a favour's giver picked (visit, `pick`), as
-- the list the walk without a token is given.
local LAST_PICK = {}

local function NoReading()
	return nil
end

-- What a favour's giver no token reaches is offered: `pick` when a reading left
-- one (false: nothing to give), and never the bare walk then, which could only
-- name a buff they were just read wearing.
local function PickUnread(candidates, pick, opts)
	local list = candidates
	if pick ~= nil then
		list = LAST_PICK
		list[1] = nil
		for i = 1, #candidates do
			if candidates[i] == pick then list[1] = pick break end
		end
	end
	return ns.PickBuffFor(list, opts, NoReading)
end
ns.NoReading = NoReading

-- Who in your group wears one of yours of a buff for one target at a time
-- (Buffs.lua, oneTarget), read once a scan before anybody is walked: a cast on
-- the tank would take it off whoever has it, so every member is read, you
-- included, and not only the tank. [key] = the name of the one wearing yours,
-- or true where a reading was refused (the client may be hiding yours) or
-- names nobody; nothing for a key nobody wears. Yours is the client naming you
-- as its caster, or, where it names nobody (WoW Forever on another player's
-- aura), the cast Manners saw land on them (ns.GaveSince). Castable (Core.lua)
-- reads the answer. nil when no such buff is in hand, and one table reused, or
-- `into` (Favours.lua's question, which must not wipe the scan's).
local OneTargetHolders
do
	local ONE_HELD = {}

	local function ReadHolder(buff, into, count, tokens, prefix)
		-- A buff the game will not let you cast on yourself (notSelf) is not
		-- read on you: the aura on you is the druid's own, which Symbiosis
		-- puts on its caster, and the partner wears another.
		local myGuid = buff.notSelf and plain(UnitGUID("player")) or nil
		for i = 0, count do
			local unit = i == 0 and "player" or tokens[i] or (prefix .. i)
			local guid = plain(UnitGUID(unit))
			if guid and not (buff.notSelf and (i == 0 or guid == myGuid)) then
				local has, remaining, mine = UnitHasBuff(unit, buff, guid)
				if has == nil then
					into[buff.key] = true
					return
				end
				if has == true and mine ~= false then
					local full = ns.UnitFullName(unit)
					if mine == true or ns.GaveSince(full, buff.key, remaining, (ns.BuffSeconds(buff))) then
						into[buff.key] = full or true
						return
					end
				end
			end
		end
	end

	-- Whether `buff` is one of `candidates`.
	local function Listed(candidates, buff)
		for _, each in ipairs(candidates) do
			if each == buff then return true end
		end
		return false
	end

	OneTargetHolders = function(candidates, into)
		local any = false
		for _, buff in ipairs(candidates) do
			if buff.oneTarget then any = true break end
		end
		if not any then return nil end
		into = into or ONE_HELD
		wipe(into)
		local n = plain(GetNumGroupMembers and GetNumGroupMembers()) or 0
		if n == 0 then return into end
		local inRaid = plain(IsInRaid and IsInRaid()) == true
		local prefix = inRaid and "raid" or "party"
		local tokens = GROUP_TOKENS[prefix]
		local count = inRaid and n or (n - 1)
		for _, buff in ipairs(candidates) do
			if buff.oneTarget then ReadHolder(buff, into, count, tokens, prefix) end
		end
		-- The other one of yours a buff is kept apart from (Buffs.lua, apartFrom:
		-- Beacon of Faith and of Light), read even while it is switched off and
		-- so no candidate: the one wearing yours still wears it.
		for _, buff in ipairs(candidates) do
			local other = buff.oneTarget and buff.apartFrom
			local partner = other and ns.FindBuff(buff.class, other)
			if partner and not Listed(candidates, partner) then ReadHolder(partner, into, count, tokens, prefix) end
		end
		return into
	end
end
ns.OneTargetHolders = OneTargetHolders

-- Why nothing at all is offered to you right now, whatever you are missing,
-- or nil and your name. One answer for both kinds of your own buff -- your
-- group buff and your class's own -- so there is one rule for "You" on the
-- prompt, and /manners debug and the options page say it the same way:
--   "switch"   "Myself" is switched off
--   "fight"    in a fight: the pull's own repaint arms the macro every press
--              of the fight runs, and it must not be a buff on yourself
--   "resting"  in a city or an inn, with "Remind me of my own buffs in cities and inns" off
--   "skipped"  a right-press skip, the press just made, or the game refusing
--              you; asked once here rather than per buff, which the walk
--              would answer the same way, so a skipped you costs no aura read
--   "noname"   the game will not say your name
--   "listed"   your own name is on the never-offer list
-- Resting as the city rule for passers-by reads it: only a definite yes
-- holds back, and could-not-tell offers.
--
-- Two functions, because "listed" is the one answer that walks something. The
-- first is all but that: SelfEntry asks it, and asks the list itself at the
-- very end, through the scan's answers, so only an offer about to be made pays
-- for the walk. The second is for what only explains (SelfBuffFirst and
-- MyselfLines, for /manners debug and the options page), and asks the list
-- the way a repaint does, off its cached answers.
local function HeldBackExceptList(db, now, pastFight)
	if db.sources.self ~= true then return "switch" end
	-- `pastFight`: asked again for the shout a fight lets through (SelfEntry).
	if not pastFight and (InCombatLockdown() or safecall(_G.UnitAffectingCombat, "player") == true) then return "fight" end
	if not (db.ownBuffs and db.ownBuffs.inCities == true) and Resting() == true then return "resting" end
	local full = ns.UnitFullName("player")
	if not full then return "noname" end
	if ns.IsBlocked(full, nil, now or GetTime()) then return "skipped" end
	return nil, full
end

function ns.MyselfHeldBack(db, now)
	local held, full = HeldBackExceptList(db, now)
	if held then return held end
	if ns.IsNeverOffered(full) then return "listed" end
	return nil, full
end

-- The first of your class's own families that comes up missing (Core.lua,
-- OwnVerdict), in the table's order, as your entry: the spell, the reading,
-- the time left for a top-up, the charges left for a charge shield's, and for
-- a top-up how long it lasts, its lead and the kind of lead. nil when none does.
local function OwnPick(db, full, now, onlyKind)
	-- In a battleground or an arena the order is the fight's: what you fight
	-- with before the long extras, the missing before the low (Battle.lua).
	if not onlyKind and ns.Battle.State(now) then return ns.Battle.OwnPick(db, full, now) end
	local ctx = { name = full, now = now, whenBuffed = ns.SelfWhenBuffed(db.filters),
		refreshUnder = db.filters.refreshUnder }
	-- "Put consumables on a button of their own": the families used from the
	-- bags are the consumables button's (ns.SupplyEntry), never the prompt's.
	local apart = ns.ItemsApart(db)
	for _, family in ipairs(ns.KnownOwnFamilies()) do
		if not (apart and ns.ItemFamily(family)) and (not onlyKind or family.kind == onlyKind) then
			local spell, has, remaining, _, _, charges, seconds, lead, kind = ns.OwnVerdict(family, ctx)
			if spell then return spell, has, remaining, charges, seconds, lead, kind end
		end
	end
	return nil
end

-- Whether a family of your own is used from the bags (Buffs.lua: food, the
-- sleeping bag, flasks, elixirs, scrolls, a weapon's oils, stones and
-- poisons where those are items): any of its spells names an item.
function ns.ItemFamily(family)
	for _, spell in ipairs(family.spells or {}) do
		if spell.item then return true end
	end
	return false
end

-- "Put consumables on a button of their own" (ownBuffs.apart), asked for on
-- CurseForge: the button is Modules/MyBuffs/Supplies.lua.
function ns.ItemsApart(db)
	return db ~= nil and db.ownBuffs ~= nil and db.ownBuffs.apart == true
end

-- Nothing can be cast or used while dead, charmed, in a vehicle or on a taxi,
-- so offering anything would just be a button that fails. On ns: one more
-- upvalue would put BuildQueue over the limit.
function ns.CannotAct()
	return plain(UnitIsDeadOrGhost("player")) == true
		or plain(UnitIsCharmed and UnitIsCharmed("player")) == true
		or plain(UnitInVehicle and UnitInVehicle("player")) == true
		or plain(UnitOnTaxi and UnitOnTaxi("player")) == true
end

-- Whether the client has yet to hand your own buffs over: for a moment after a
-- loading screen or a login its list is empty, which reads as wearing nothing,
-- and the prompt offered a buff you had on (0.8 to 7 seconds in players' trails;
-- GitHub issues 100 and 145). Held a moment whatever the list says, and while it
-- is empty for ten seconds: somebody who really wears nothing is reminded then.
-- Not after a /reload, which keeps the list (Favours.lua, PLAYER_ENTERING_WORLD).
local function OwnBuffsUnread(now)
	local since = ns.enteredAt and now - ns.enteredAt
	if not since or since >= 10 then return false end
	return since < 2 or ns.auraScan.read == 0
end
ns.OwnBuffsUnread = OwnBuffsUnread

-- The consumables button's entry: the first of your item families that is
-- due, by the same rules as "Myself" (the switch, a fight, a city, a skip,
-- the never-offer list) and the prompt's own (your own state, "Hide the prompt
-- while" mounted, crafting or fishing), or nil. Asked only with the button
-- switched on (Modules/MyBuffs/Supplies.lua, Refresh).
function ns.SupplyEntry(db, now)
	if ns.CannotAct() or OwnBuffsUnread(now) or ns.HiddenWhileMounted() or ns.HiddenWhileCrafting() then return nil end
	local held, full = ns.MyselfHeldBack(db, now)
	if held then return nil end
	local fishing = ns.HiddenWhileFishing()
	local ctx = { name = full, now = now, whenBuffed = ns.SelfWhenBuffed(db.filters),
		refreshUnder = db.filters.refreshUnder }
	for _, family in ipairs(ns.KnownOwnFamilies()) do
		if (not fishing or family.kind == "lure") and ns.ItemFamily(family) then
			local spell, has, remaining = ns.OwnVerdict(family, ctx)
			if spell and spell.item then
				local entry = { name = full, short = ShortName(full), display = L["You"],
					targetName = ns.TargetName(full), unit = "player", class = caps.class,
					buff = spell, reason = "self", known = has, remaining = remaining, checked = true }
				local decision = ns.ContextDecision("own", "item", full, PRIORITY.self, "self", true, nil)
				entry.priority, entry.reason = decision.priority, decision.reason
				return entry
			end
		end
	end
	return nil
end

-- The buffs Affordable left out of the scan in hand (filled by BuildQueue and
-- by SelfBuffFirst, each before it asks for anything): handed to PickBuffFor
-- as opts.unpaid, one table for the file so that no scan makes one.
local UNPAID = {}

-- Your own group buff, when you are missing it or (with top-ups on) it is
-- running low: the buff, the reading, the time left and for a top-up how long it
-- lasts, its lead and the kind of lead, or nil. `mine` is
-- what of the scan's candidates goes on yourself (ns.SelfBuffs).
local function SelfBuff(db, mine, full, now)
	local f = db.filters
	local guid = plain(UnitGUID("player"))
	-- Your auras are always read, whatever "When they already have it" says:
	-- Always offer is for people the game hides theirs on, and offering you
	-- one you are wearing would come back every retry cooldown all evening.
	-- The setting still asks for a top-up, which is all PickBuffFor reads it
	-- for.
	local function reading(buff)
		local has, remaining, mine, over, seconds = UnitHasBuff("player", buff, guid)
		-- A death took it and the game hides your auras (a battleground match).
		if has == nil and ns.GoneWithDeath(buff.key, buff.throughDeath) then return false end
		return has, remaining, mine, over, seconds
	end
	-- The same walk everybody gets: the switches, the pin, a paladin's one
	-- blessing at a time, and the per-buff retry cooldown.
	-- A buff held to the tanks of your group (Offer to: Tanks only, either
	-- kind): in a group you are a member like any other, reminded of yours only
	-- while you are its tank (a healer asked: Thorns for the tank, not for me).
	-- Alone there is no group to hold it to, and yours is reminded of as ever.
	local grouped = (plain(GetNumGroupMembers and GetNumGroupMembers()) or 0) > 0
	local tanksHeld = grouped and db.buff.tanksOnly
	if tanksHeld and next(tanksHeld) == nil then tanksHeld = nil end
	-- Offer to: Tanks and me (buff.tanksMe): the group held to its tanks,
	-- and yours reminded of whatever your role. Those keys are left out of
	-- the set handed to your own walk.
	local tanksMe = tanksHeld and db.buff.tanksMe
	if tanksMe and next(tanksMe) ~= nil then
		local rest = {}
		for key in pairs(tanksHeld) do
			if not tanksMe[key] then rest[key] = true end
		end
		tanksHeld = next(rest) ~= nil and rest or nil
	end
	-- Not on you in a dungeon or a raid (buff.notMeInside, asked for on
	-- CurseForge): whatever Offer to says. Where you are is asked only while
	-- something is ticked.
	local notMeInside = db.buff.notMeInside
	local inside = notMeInside and next(notMeInside) ~= nil and ns.InDungeon()
	if not inside then notMeInside = nil end
	local buff, has, remaining, seconds, lead, kind = ns.PickBuffFor(mine, {
		-- Yours: a top-up comes earlier than for anybody else's (Core.lua, ns.LeadFor).
		own = true,
		hasMana = UnitHasMana("player"),
		inGroup = grouped,
		tanksOnly = tanksHeld or nil,
		isTank = tanksHeld and ns.IsTankUnit("player") or nil,
		notMeInside = notMeInside,
		-- Your own class, for a blessing chosen for it.
		theirClass = next(db.buff.forClass) ~= nil and ns.caps and ns.caps.class or nil,
		-- The caster is always inside their own party.
		inParty = true,
		relevantOnly = f.relevantOnly,
		whenBuffed = ns.SelfWhenBuffed(f),
		refreshUnder = f.refreshUnder,
		name = full,
		blocked = QueueBlocked,
		unpaid = UNPAID,
		now = now,
	}, reading)
	-- A pin replaces the list the walk was handed, so a pinned shout still
	-- has to be turned away here.
	if not ns.CastsOnSelf(buff) then return nil end
	-- Only on a reading: missing, or running low for a top-up. A client that
	-- will not say is no reason to offer you what you may be wearing -- your
	-- own buff bar says it better.
	if not (has == false or remaining ~= nil) then return nil end
	return buff, has, remaining, seconds, lead, kind
end

-- CastableBuffs' answer less what the game says you cannot pay for now, once
-- per scan, for everything the scan offers from it. A mage at 150 mana was
-- offered an Intellect that costs more and every press failed -- the caster's
-- fault, so nothing backed off: the prompt went round everybody, thanking
-- each, and buffed nobody. Only a no for want of mana counts: a plain no can
-- be a form the macro may still get past, and a client that will not say
-- keeps the buff. The zero-mana stop in BuildQueue stays for a client without
-- the call; your own buffs and the group spell ask for themselves.
-- `unpaid`, when given, is emptied and filled with the buffs left out: they
-- are still yours on somebody, and a paladin's walk reads them for that alone
-- (PickBuffFor, opts.unpaid).
local function Affordable(candidates, unpaid)
	if unpaid then
		for i = #unpaid, 1, -1 do unpaid[i] = nil end
	end
	local check = C_Spell and C_Spell.IsSpellUsable
	if type(check) ~= "function" then check = _G.IsUsableSpell end
	if type(check) ~= "function" then return candidates end
	local pinned = ns.PinnedBuff()
	local out = {}
	for _, buff in ipairs(candidates) do
		local info = ns.BuffInfo(buff)
		local id = (info and info.topRank) or (buff.ranks and buff.ranks[1])
		local usable, noMana = safecall(check, id)
		-- Out of mana, or (cooldown: Fear Ward) still cooling down: the press
		-- would be refused, so it is left out as a buff of no mana is.
		if not ((usable == false and noMana == true) or (buff.cooldown and ns.CoolingDown(id))) then
			out[#out + 1] = buff
		elseif pinned and pinned.key == buff.key then
			-- A pin is "only ever this one": PickBuffFor swaps whatever list
			-- it is handed for the pin, so one that is left would offer it. It is
			-- then the only one left out that matters (RageShout).
			if unpaid then
				for i = #unpaid, 1, -1 do unpaid[i] = nil end
				unpaid[1] = buff
			end
			return {}
		elseif buff.oneTarget then
			-- Not kept for a paladin's walk: a Beacon of Light is no blessing
			-- (Core.lua, PickBuffFor), and his on somebody covers nothing.
		elseif unpaid then
			unpaid[#unpaid + 1] = buff
		end
	end
	return out
end

-- The group buff SelfEntry would put you on the prompt for right now, ahead
-- of your class's own, or nil: for /manners debug and Diagnostics, whose line
-- per family would otherwise call a spell "the one to cast" while the prompt
-- is on your Intellect (Commands.lua, MyselfLines). Not one held back for a
-- flagged member of the party it lands on, which the prompt is not on. Nor
-- one while your own name is on the never-offer list (MyselfHeldBack says so):
-- SelfEntry offers you nothing then. `pastResting`: the one it would be on
-- were you not resting in a city or an inn, for the line that says your buffs
-- wait there (Hints.lua); every other hold still answers nil.
-- Battle Shout's own narrowing (#65) reaches you as it does the group: taken
-- off your own list (not offered to a warrior who is not fighting in melee,
-- nor out of a dungeon or raid fight when it is kept to those) before the pick,
-- so your other buffs still come up while it is held.
local function ShoutHeld(db, list)
	local melee = db.buff.shoutMelee == true
	local fight = db.buff.shoutCombatInstances == true
	if not (melee or fight) or #list == 0 then return list end
	local out = {}
	for _, b in ipairs(list) do
		local held = b.recipientMelee and ((melee and ns.IsMeleeUnit("player", caps.class) ~= true)
			or (fight and ns.ShoutCombatAllowed() ~= true))
		if not held then out[#out + 1] = b end
	end
	return out
end

-- A shout for yourself is not held for want of rage (GitHub issue 77). A
-- warrior out of a fight has none, so Affordable left Battle Shout out of
-- every scan and "Remind me of my shout when I'm alone" reminded nobody: the
-- shout ran out between two fights and came back to no list, and the pull's
-- snapshot (SelfEntry, `fight`) had nothing to keep. Rage is not mana: it
-- comes with the first blow, and the press is for then. Only with that switch
-- on and in no group, where the reminder is yours alone; in a group the walk's
-- own rule stands. `mine` is ns.SelfBuffs' own table, added to in place.
local function RageShout(db, mine)
	if #UNPAID == 0 or db.ownBuffs.shoutAlone ~= true then return mine end
	-- "Only with the rage for it": left out as Affordable has it.
	if db.ownBuffs.shoutRage == true then return mine end
	if (plain(GetNumGroupMembers and GetNumGroupMembers()) or 0) ~= 0 then return mine end
	local added = false
	for i = 1, #UNPAID do
		local b = UNPAID[i]
		if b.selfCast and ns.CastsOnSelf(b) then
			mine[#mine + 1] = b
			added = true
		end
	end
	return added and ShoutHeld(db, mine) or mine
end

function ns.SelfBuffFirst(db, now, pastResting)
	local held, full = ns.MyselfHeldBack(db, now)
	if held == "resting" and pastResting then
		held, full = nil, ns.UnitFullName("player")
		if not full or ns.IsBlocked(full, nil, now or GetTime()) or ns.IsNeverOffered(full) then return nil end
	end
	if held or OwnBuffsUnread(now or GetTime()) then return nil end
	-- The list BuildQueue hands SelfEntry: a group buff you cannot pay for is
	-- not the one the prompt is on.
	local mine = ShoutHeld(db, ns.SelfBuffs(Affordable(ns.CastableBuffs(), UNPAID)))
	mine = RageShout(db, mine)
	if #mine == 0 then return nil end
	local buff = SelfBuff(db, mine, full, now)
	local inGroup = (plain(GetNumGroupMembers and GetNumGroupMembers()) or 0) > 0
	if buff and LandsOnParty({ buff = buff, inGroup = inGroup }) then
		if PvPRuleStands(db) and ns.ShoutFlagged() ~= nil then return nil end
		if ns.HoldsForFight(db) and ns.ShoutFighting() ~= nil then return nil end
	end
	return buff
end

-- A form waits while a buff the client refuses in it is up for somebody (Mark
-- of the Wild on Classic Era and TBC, Buffs.lua `shiftsOut`): that press drops
-- the form, and the form back in ahead of the next member would be shifted
-- out again by the next one. Which forms: Buffs.lua `shiftedOut` (Moonkin
-- Form there, and TBC's Tree of Life).
local function FormWaits(mine, queue)
	local family = mine.buff and mine.buff.family
	if not (family and family.shiftedOut) then return false end
	for i = 1, #queue do
		local other = queue[i].buff
		if other and other.shiftsOut then return true end
	end
	return false
end

-- Your own buff, missing or (with top-ups on) running low: the one entry
-- BuildQueue makes for you, after the walk, since IsBuffableUnit turns
-- "player" away everywhere else. Returns the entry, or nil.
--
-- One entry for you at a time, your group buff first: it is the one your group
-- sees you missing, and the class's own follow in Buffs.lua's order.
--
-- Not held back while saving mana, unlike the group: a buff on yourself is
-- what the floor keeps mana for -- unless "While saving mana, still offer" is Nothing
-- (ns.ManaFloorKeeps), read off the scan's own answer to SavingMana, which
-- BuildQueue asks before it asks this. Nor by the raid groups, which are about whom
-- you buff. Your own name on the never-offer list is honoured, though "never"
-- on the prompt switches this source off instead (StopOfferingSelf).
-- `ownOnly` leaves your group buff out, for when it is held back for PvP
-- (BuildQueue): your class's own land on you alone.
local function SelfEntry(db, candidates, now, verdict, ownOnly, onlyKind)
	if sweep.saving and ns.ManaFloorKeeps(db) == "none" then return nil end
	-- A debuff on you that your class can take off (Cures.lua, *Cure myself
	-- too*) is the one entry you get, and wins over any buff for yourself. Not
	-- held by Myself's own switch, which is about buffs; the never-offer list
	-- holds it here, and a skip of the cure or of you (ctrl-right-click) in
	-- Cures.lua's CureFor, which asks IsBlocked for the person as a whole too.
	if ns.CureSelf and not onlyKind then
		local full = ns.UnitFullName("player")
		local cure = full and ns.CureSelf(full) or nil
		if cure and not ListedAs(full, verdict) then return cure end
	end
	-- My own buffs are an optional module; a pending disable stops them at once.
	if not (ns.ModuleActive and ns.ModuleActive("mybuffs")) then return nil end
	if OwnBuffsUnread(now) then return nil end
	local held, full = HeldBackExceptList(db, now)
	-- Every class may snapshot its enabled own buff on the pull. The macro is
	-- then frozen for the fight; under lockdown none of this is reconsidered.
	local prompt = ns.Prompt
	local fight = held == "fight" and not ownOnly and prompt ~= nil
		and prompt.armedForFight == true and not InCombatLockdown()
	if fight then held, full = HeldBackExceptList(db, now, true) end
	if held then return nil end
	-- A shout already covers you, and a few spells refuse the caster.
	local mine = ownOnly and {} or ShoutHeld(db, ns.SelfBuffs(candidates))
	if not ownOnly then mine = RageShout(db, mine) end
	-- Hold back short buffs in cities and inns reaches you too: a group buff for
	-- yourself that lasts no longer than that is not offered while you rest
	-- (own buffs in cities on lets the rest through; CurseForge, Thorns at 15).
	-- Never in cities and inns never holds you, so it does not lift this.
	local f = db.filters
	if not fight and #mine > 0 and f.quietShortInTowns == true and Resting() == true then
		local limit = (tonumber(f.quietShortMinutes) or 15) * 60
		local kept = {}
		for _, b in ipairs(mine) do
			local single = ns.BuffSeconds(b)
			if not (single and single > 0 and single <= limit) then kept[#kept + 1] = b end
		end
		mine = kept
	end
	local buff, has, remaining, charges, seconds, lead, kind
	if #mine > 0 then buff, has, remaining, seconds, lead, kind = SelfBuff(db, mine, full, now) end
	if not buff then
		buff, has, remaining, charges, seconds, lead, kind = OwnPick(db, full, now, onlyKind)
		if fight and buff and ns.ItemFamily(buff.family) then buff = nil end
	end
	-- In a battleground or an arena (Battle.lua), your group buff only running
	-- low steps behind something you fight with and are missing altogether:
	-- after a death there it is the armor that is gone.
	local battle = not fight and not onlyKind and ns.Battle.State(now)
	if battle and buff and has == true then
		local spell, up, left, count, length, early, how = ns.Battle.OwnPick(db, full, now, true)
		if spell then buff, has, remaining, charges, seconds, lead, kind = spell, up, left, count, length, early, how end
	end
	if not buff then return nil end
	-- Last, so the list is walked only for an offer about to be made, and
	-- through the scan's answers, which a list edit alone sets walking again.
	-- MyselfHeldBack says the same to /manners debug ("listed").
	if ListedAs(full, verdict) then return nil end

	local entry = {
		name = full,
		short = ShortName(full),
		display = L["You"],
		-- The spelling the macro's /target line carries: you are targeted by
		-- name like anybody else (STRATEGIES.self in Prompt/Macro.lua says
		-- why).
		targetName = ns.TargetName(full),
		unit = "player",
		class = caps.class,
		buff = buff,
		reason = "self",
		-- In a party or raid a group cast counts you and covers you
		-- (GroupBuffs.lua), as it does anybody in it.
		inGroup = (plain(GetNumGroupMembers and GetNumGroupMembers()) or 0) > 0,
		priority = PRIORITY.self,
		-- A spell on yourself is always within reach.
		ranged = true,
		known = has,
		remaining = remaining,
		-- A charge shield on its last charges (Core.lua, OwnVerdict): the
		-- reason line says so rather than the time it has left.
		charges = charges,
		checked = true,
	}
	-- A top-up says how long the buff lasts and when it was due (the tooltip).
	if remaining then entry.duration, entry.lead, entry.leadKind = seconds, lead, kind end
	-- *Offer my food and flasks last*: the bag items that
	-- Consumables only in dungeons and raids would hold back go last instead.
	local own = db.ownBuffs
	if own and own.itemsLast == true and ns.OwnItemsHeldToDungeons(buff.family) then
		entry.priority = PRIORITY.selfLast
	end
	-- A top-up of what you still wear ranks with your group, where the order
	-- inside a tier puts it behind everybody missing something (OfferRank):
	-- your Fortitude with minutes to run came ahead of a party member with
	-- none. Missing, your own buff keeps its place ahead of the group.
	-- What waits for everybody waits for a top-up too.
	if has == true and entry.priority ~= PRIORITY.selfLast then entry.priority = PRIORITY.group end
	-- In a battleground or an arena what you fight with and are missing comes
	-- ahead of the team, the people a graveyard raised beside you included,
	-- and the long extras after it (Battle.lua).
	if battle then ns.Battle.Rank(entry) end
	-- *Myself first* (Who comes first, off): what you are missing goes ahead of
	-- favours, asks and the group; a top-up and the bag items kept last do not.
	if db.priority.self == true and has ~= true and entry.priority ~= PRIORITY.selfLast
		and entry.priority ~= ns.Battle.EXTRAS and entry.priority > PRIORITY.selfFirst then
		entry.priority = PRIORITY.selfFirst
	end
	local decision = ns.ContextDecision("own", "self-buff", full, entry.priority, "self", true, nil)
	entry.priority, entry.reason = decision.priority, decision.reason
	return entry
end

-- "Never" for yourself, from a shift-right-press on the prompt or the
-- launcher's menu: the never-offer list is a list of other people, so this
-- source goes off instead, and the line says where it comes back. Said
-- whatever Tell me in chat is set to, as a listing is. The caller repaints.
function ns.StopOfferingSelf(entry)
	local db = addon.db and addon.db.profile
	if not db then return end
	-- For the check-up: weeks later nothing else says how the switch went off.
	ns.Trail("switch", ("Never on your own %s switched off: %s"):format(
		tostring(entry and entry.buff and entry.buff.key), entry and entry.cure and "Cure myself too"
			or "Remind me when my own buff is missing"))
	-- A cure on you (Cures.lua): its own switch goes off, not Myself's.
	if entry and entry.cure then
		db.sources.curesSelf = false
		addon:Print(L["cures for yourself are off -- switch on %s (%s) to have them back."]
			:format("|cffffd100" .. L["Cure myself too"] .. "|r", ns.TabName("who.curesSelf")))
		ns.RepaintOptions()
		return
	end
	db.sources.self = false
	addon:Print(L["reminders of your own buffs are off, all of them -- switch on %s (%s) to have them back."]
		:format("|cffffd100" .. L["Remind me when my own buff is missing"] .. "|r", ns.TabName("who.self")))
	ns.RepaintOptions()
end

-- The queue, sorted, and what the scan turned down: [name] = true for
-- everybody a token reached and found covered, dead, out of range or sight,
-- listed or held back for mana (and the remembered let go on a verdict), or
-- true for the whole queue refused for your own state. The prompt reads it to
-- tell a verdict from a token merely lost (hovering, Prompt/Prompt.lua).
-- `watch` says the prompt holds somebody the queue may not: a verdict about
-- the dead then costs a name read anyway.
function ns.BuildQueue(watch)
	local db = addon.db and addon.db.profile
	-- What this scan holds back for PvP, started again whichever way it ends.
	wipe(pvpScan.names)
	wipe(pvpScan.groups)
	pvpScan.stands, pvpScan.you, pvpScan.countdown = false, nil, nil
	if not db or not ns.CanCastAnything() then return {}, true end

	if ns.CannotAct() then return {}, true end
	-- A mount is different: the cast works and takes you off it. So it is
	-- the player's call, and only asked when they have made it.
	if ns.HiddenWhileMounted() then return {}, true end
	-- A profession window open or a craft going, with "Hide the prompt while I'm crafting" on.
	if ns.HiddenWhileCrafting() then return {}, true end

	local now = GetTime()
	local seen, queue = {}, {}
	-- Anybody the main path looked at and turned down. The owed fallback below
	-- holds no unit token and cannot repeat those judgements, so it reads this.
	local rejected = {}
	local f = db.filters

	-- Per scan, so /manners debug and the options page report the crowd in
	-- front of the player now. The run-of-silence count that demotes a source
	-- is deliberately not reset: forty units over ten scans is the same
	-- evidence as forty in one.
	prox.asked, prox.answered = 0, 0

	-- In a battleground or an arena (Battle.lua): nil anywhere else, there
	-- "prep" until the gates open, "fight" while you are in combat, else "open".
	local battle = ns.Battle.State(now)

	-- Everything below until the walk is asked once per scan, not per person.
	-- Nothing you cannot pay for is offered to anybody (see Affordable); an
	-- empty list is the "nothing to give anybody else" below.
	local candidates = Affordable(ns.CastableBuffs(), UNPAID)
	-- Each one's place in the walk, for the order inside a tier (OfferRank).
	-- None for a class whose buffs replace one another (a paladin): nobody
	-- there has a second buff to wait for, and which blessing somebody gets
	-- says nothing about whose turn it is.
	wipe(walkPlace)
	fold.used = 0
	if not ns.EXCLUSIVE_BUFFS[caps.class] then
		for place, buff in ipairs(candidates) do walkPlace[buff.key] = place end
	end
	-- What a request in chat may name beside them: a spell Automatic never
	-- walks to (Source of Magic) that somebody asked for. nil for none.
	local askOnly = ns.AskOnlyBuffs()
	if askOnly then askOnly = Affordable(askOnly) end
	-- Whether anybody's level decides what they are offered this scan: only
	-- with a buff in hand whose lowest rank is out of a low level's reach
	-- (Buffs.lua, lowLevel). A mage's Intellect has none, and asks nobody.
	local levelDecides = false
	for _, buff in ipairs(candidates) do
		if buff.lowLevel then levelDecides = true break end
	end
	for _, buff in ipairs(not levelDecides and askOnly or {}) do
		if buff.lowLevel then levelDecides = true break end
	end
	-- Who in the group wears one of yours of a buff for one target at a time,
	-- before anybody is walked (OneTargetHolders). nil for none in hand.
	local oneHeld = OneTargetHolders(candidates)
	-- A warrior's shout reaches the group and nobody else, so passers-by are
	-- dropped before the distance check rather than measured for nothing
	-- (which would fill the proximity counts with people never offered).
	local groupOnly = ns.OnlyReachesGroup(candidates)
	local inRaid = plain(IsInRaid and IsInRaid()) == true
	local neverVerdict = NeverVerdicts()

	-- Offers nobody asked for, held back while you keep your mana and, in a
	-- raid, for the groups you were not given; and whether a ready check has
	-- the group first. See "dungeons and raids". Once per scan.
	local savingMana = ns.SavingMana() ~= nil
	-- And whether it holds back the favours and requests as well ("Below it,
	-- still offer": your own buff only, or nothing). The debts stay.
	local manaHoldsAsked = savingMana and ns.ManaFloorKeeps(db) ~= "asked"
	local skipGroups
	if inRaid and type(f.skipRaidGroups) == "table" and next(f.skipRaidGroups) ~= nil then
		skipGroups = f.skipRaidGroups
	end
	-- Before the gates open the whole team is offered, every raid group of it.
	if battle == "prep" then skipGroups = nil end
	local readyCheck = db.priority.readyCheck == true and ns.ReadyCheckRunning(now)
	local ignoring = IgnoresAnybody()

	-- Flagged for PvP (see above). Flags are read only with the setting on,
	-- but then even while you are flagged yourself and the rule stands aside,
	-- so the flags kept on debts and memories are current the moment you are
	-- not. `pvpHeld` is where the walk writes who it holds back, and nil
	-- while the rule does not stand.
	local pvpRead = f.skipPvP == true
	local pvpHeld
	if pvpRead then
		local you, countdown = YouAreFlagged()
		pvpScan.you, pvpScan.countdown = you or nil, countdown or nil
		if not pvpScan.you then pvpHeld = pvpScan.names end
		pvpScan.stands = pvpHeld ~= nil
	end

	-- Passers-by left alone out in the world, when asked: only a definite "not
	-- resting" does it, and could-not-tell offers them.
	local notResting = f.restingOnly == true and Resting() == false
	-- Nothing for anybody while resting, when that is asked for (Who to buff,
	-- Never in cities and inns): passers-by are turned down as a kind too.
	local inTown = f.quietInTowns == true and Resting() == true
	-- Cities only, or inns only (filters.quietInTownsWhere; asked for on
	-- CurseForge): which of the two this is, by the map (Range.lua, ns.InCity).
	-- A map the client will not name holds back both, as it always did.
	if inTown and f.quietInTownsWhere ~= "both" then
		local city = ns.InCity()
		if city == true then
			inTown = f.quietInTownsWhere ~= "inns"
		elseif city == false then
			inTown = f.quietInTownsWhere ~= "cities"
		end
	end
	-- And inside a dungeon or a raid, when that is asked for: the same rule,
	-- the target and focus still exempt.
	if f.quietInInstances == true and Inside() then inTown = true end
	-- A battleground or an arena has a switch of its own, which decides there
	-- whatever the one above says (Battle.lua, Offer nothing in battlegrounds
	-- and arenas): on, the same rule, the target and focus still exempt.
	if battle then inTown = not ns.Battle.On("team") end
	if inTown then notResting = true end
	-- A resurrection waits by the same rule (Resurrect.lua): the dead are handed
	-- over by the walk before any of this is asked of them.
	if ns.deadSeen then ns.deadSeen.quiet = inTown or nil end
	-- The short buffs alone, while resting (Who to buff: Hold back short buffs in
	-- cities and inns): their length in seconds, nil when nothing is held. The
	-- whole-person rule above already holds everything, so it is not asked then.
	local townShort = nil
	if f.quietShortInTowns == true and not inTown and Resting() == true then
		townShort = (tonumber(f.quietShortMinutes) or 15) * 60
	end
	-- Nobody is asked about friends when Who comes first is off, which is most
	-- of its cost.
	local friendsFirst = db.priority.friends == true
	if friendsFirst then SweepCloseness(now) end
	-- Guilds left out, and the guild line under a name: nobody is asked about
	-- a guild with both off.
	local skipGuilds = SkippedGuilds(db)
	local skipClasses = SkippedClasses(f)
	local showGuild = db.prompt.showGuild == true
	-- Might held back from mages, warlocks and priests (Core.lua, Castable).
	local skipCasters = db.buff.skipCasters == true
	-- The buffs held to the tanks of the group, or nil with none: the scan's own
	-- answer to "does anybody need their role read".
	local tanksHeld = db.buff.tanksOnly
	if tanksHeld and next(tanksHeld) == nil then tanksHeld = nil end
	-- A blessing chosen for a class (buff.forClass): the class is read for the
	-- walk only while one is.
	local classHeld = next(db.buff.forClass) ~= nil
	-- And the ones held to you alone: nobody else is offered them.
	local meHeld = db.buff.meOnly
	if meHeld and next(meHeld) == nil then meHeld = nil end
	-- The buffs your target is offered whatever Offer to says (buff.toTarget).
	local toTargetHeld = db.buff.toTarget
	if toTargetHeld and next(toTargetHeld) == nil then toTargetHeld = nil end
	-- Of the buffs held to tanks, the ones everybody outside the group is still
	-- offered (Offer to: Tanks, and anyone outside my group). Without it, Tanks
	-- only holds a buff from everybody outside the group (Core.lua, Castable).
	local tanksOutside = tanksHeld and db.buff.tanksOutside or nil

	-- A buff that cannot be paid for is a button that fails -- but only classes
	-- with a mana bar can run out: a warrior's mana reads a permanent 0. Empty
	-- stops everything, your own buffs too, on any client; short of empty it
	-- is the game's word per spell (Affordable), where the game gives one.
	local myMax = plain(UnitPowerMax("player", MANA))
	if myMax and myMax > 0 then
		local myMana = plain(UnitPower("player", MANA))
		if myMana ~= nil and myMana <= 0 then return {}, true end
	end

	-- Nothing to give anybody else -- a hunter, whose own aspects are all
	-- there is, every spell of yours switched off, or none you can pay for
	-- right now -- leaves you alone to offer (an armor costs less than an
	-- Intellect), and no walk: every person it reached would be turned down.
	-- Except for somebody asking by name for a spell Automatic leaves alone
	-- (askOnly), whom only the walk reads. And except with a cure to offer and
	-- one of its switches on (Cures.lua): a shaman on Classic Era has no buff
	-- for anybody else, and still walks for a poison or a disease.
	-- The cure scan is asked first, once: only what it hands back is walked for,
	-- so a fight, where it hands back nothing, is no walk for a class with no buff.
	-- A fishing pole in the main hand with "Hide the prompt while I'm fishing" on:
	-- nobody is offered, and of your own buffs only a lure for the pole.
	-- `true` beside an entry, here and below: nobody but you, so the cursor on the
	-- prompt does not hold somebody the whole scan turned down.
	if ns.HiddenWhileFishing() then
		local own = SelfEntry(db, candidates, now, neverVerdict, true, "lure")
		if own then return { own }, true end
		return {}, true
	end

	if ns.CureScan then ns.CureScan(db, now) end
	local curesScanned = ns.CureScanned and ns.CureScanned() or nil
	-- A courtesy asked for (Courtesy.lua: water, a portal) is no buff, and is offered with none to give; with a spell only a request names, the walk below adds it.
	-- Not with a cure to offer, which the walk reads, nor in a battleground's fight: both are the lines below. And somebody to ask (Ask.lua) still follows it.
	if #candidates == 0 and not (askOnly and #askOnly > 0) and battle ~= "fight" and not curesScanned and ns.Courtesy and ns.Courtesy.Standing(now) then
		if ns.AskWanted and ns.AskWanted() and ns.AskInto then return ns.AskInto(ns.Courtesy.Alone(SelfEntry(db, candidates, now, neverVerdict), now, inTown, manaHoldsAsked)) end
		return ns.Courtesy.Alone(SelfEntry(db, candidates, now, neverVerdict), now, inTown, manaHoldsAsked)
	end
	if #candidates == 0 and not (askOnly and #askOnly > 0 and ns.RequestStanding(now)) and not curesScanned then
		local own = SelfEntry(db, candidates, now, neverVerdict)
		-- Somebody to ask for a buff instead (Ask.lua), behind your own.
		if ns.AskWanted and ns.AskWanted() and ns.AskInto then return ns.AskInto(own and { own } or {}, true) end
		if own then return { own }, true end
		return {}, true
	end

	-- In a battleground or an arena, once the gates are open, nobody else is
	-- offered while you fight (Battle.lua): the pull's own repaint finds the
	-- queue empty, so no press of the fight targets a team-mate. Your own is
	-- SelfEntry's to judge, as in any fight.
	if battle == "fight" then
		local own = SelfEntry(db, candidates, now, neverVerdict)
		if own then return { own }, true end
		return {}, true
	end

	-- What PickBuffFor is told about the person in hand, one table reused for
	-- everybody the walk reaches.
	-- tanksOutside is the scan's, the same for everybody, so written once here.
	local shoutCombatAllowed = db.buff.shoutCombatInstances == true and ns.ShoutCombatAllowed() or nil
	local opts = {
		unpaid = UNPAID, tanksOutside = tanksOutside,
	}
	if f.skipHigherPassers == true then
		local mine = plain(UnitLevel("player"))
		if type(mine) == "number" and mine > 0 then opts.passerLevel = mine + (tonumber(f.higherPassersBy) or 0) end
	end
	if db.buff.shoutMelee == true then opts.shoutMelee = true end
	if db.buff.shoutCombatInstances == true then
		opts.shoutCombatInstances, opts.shoutCombatAllowed = true, shoutCombatAllowed
	end
	for _, buff in ipairs(candidates) do
		if buff.forTank then opts.forTank = true break end
	end
	-- toTargetHeld rides on it too (visit is out of upvalues), copied to
	-- opts.toTarget for the target alone.
	opts.toTargetHeld = toTargetHeld
	-- Not to a hunter or a warlock with the pet out (buff.notPetOut): the held
	-- set and the names it holds this scan, nil with nothing chosen.
	opts.petOutHeld = db.buff.notPetOut
	if opts.petOutHeld and next(opts.petOutHeld) == nil then opts.petOutHeld = nil end
	opts.petOwners = opts.petOutHeld and ns.PetOwnersOut() or nil
	-- A passer-by's pet (issue 98, "Passers-by's pets too"): the list visit
	-- fills with the tokens of pets it met and IterateUnits walks again last,
	-- only with that switch and Passers-by on and more than the group
	-- reachable. nil asks for none, and costs the walk nothing.
	if db.sources.strangerPets == true and db.sources.strangers == true and not groupOnly then
		opts.strays = wipe(GROUP_TOKENS.strays)
	end
	-- Cures (Cures.lua): the two switches as this scan has them, or nil with
	-- none to offer (both off, nothing learned, a fight). The scan's too.
	opts.cures = curesScanned
	-- In a battleground or an arena nobody measured out of a single cast's
	-- reach is offered one, whatever Only in range says (Battle.lua, Reach):
	-- so the walk keeps them for a group cast's fold there as that switch does.
	opts.reachOnly = battle and true or nil
	-- Skip the players and guilds the mute list mutes: the table once a scan, nil with nothing to skip.
	opts.mute = Mute.Source(db)
	opts.muteListed = Mute.Listed

	-- `unasked` walks somebody as if they had made no request (see below).
	-- `owner` is given for a pet of the group ("My group's pets too",
	-- IterateUnits): the token of the member it belongs to, nil for a person.
	-- `stray` marks a passer-by's pet (issue 98): the second visit of a token
	-- the first found to be a pet nobody in the group owns (opts.strays).
	local function visit(unit, pointed, unasked, owner, stray)
		-- A stray comes round with no pointing: target and focus are the
		-- player's own picking, the nameplate's token is not.
		if stray then pointed = (unit == "target" or unit == "focus") or nil end
		local ok, person, dead = IsBuffableUnit(unit, f, owner, stray)
		if not ok then
			-- A player's pet outside the group arrives as an NPC the first
			-- time: kept for the second round when it is controlled by a
			-- player and has a creature family (a hunter's beast, a warlock's
			-- demon; no totem), and not for the cursor, which is no hold on
			-- the prompt for it. The client's own reads, each only plain and
			-- of a kind: a withheld one leaves the pet out. The globals, as
			-- `visit` has no upvalue to spare.
			if not person and not owner and not stray and opts.strays and unit ~= "mouseover"
				and type(_G.UnitIsPlayer) == "function" and type(_G.UnitPlayerControlled) == "function"
				and type(_G.UnitCreatureFamily) == "function"
				and plain(_G.UnitIsPlayer(unit)) == false
				and plain(_G.UnitPlayerControlled(unit)) == true
				and type(plain(_G.UnitCreatureFamily(unit))) == "string" then
				local strays = opts.strays
				strays[#strays + 1] = unit
				return
			end
			-- A stray turned down writes no verdict: its name is a player's
			-- too, as far as anything here can tell.
			if stray then return end
			-- Somebody turned down here must not walk back in through the
			-- fallbacks, which cannot check any of this, nor be held on the
			-- panel by the cursor. The name costs a call, so only when a debt
			-- outstanding or a passer-by remembered could resurface, or the
			-- caller is watching, or a death overrides another token.
			if person and (dead or watch or next(owed) or next(passing)) then
				local bad = ns.UnitFullName(unit)
				-- The target may have given no answer before the party slot
				-- reported a death. Withdraw even a distant member kept only
				-- to count towards a group buff, before the group is formed.
				if dead and bad and not owner and (seen[bad] or opts.folding) then
					for i = #queue, 1, -1 do
						if queue[i].name == bad and not queue[i].pet then table.remove(queue, i) end
					end
				end
				-- Not a pet's over a person this scan has offered: the name is
				-- theirs first.
				if bad and not (owner and seen[bad]) then rejected[bad] = true end
				-- Kept on the debt as well: a verdict stands for one scan, and the
				-- fallback offered them again by name once the token went.
				if bad and not owner and owed[bad] then owed[bad].gone = true end
			end
			return
		end

		local full = ns.UnitFullName(unit)
		if not full then return end
		-- A pet of the group is reached by its name alone, as everybody is, so
		-- one named as somebody of the group, you included, is left out: the
		-- /target line could not tell the two apart (ns.GroupNames, read at
		-- the scan's first pet).
		if owner or stray then
			if not opts.groupNames then opts.groupNames, opts.petNames = ns.GroupNames() end
			if opts.groupNames[full] then return end
			-- A passer-by's pet is left out too under the name of a pet of the
			-- group (that is for "My group's pets too" to reach), of your own,
			-- or of anything else near you (ns.StrayNameShared).
			if stray and (opts.petNames[full] or ns.StrayNameShared(full, unit)) then return end
		end
		-- One verdict per person per scan, whichever way it went: somebody in
		-- front of you is commonly both your target and a nameplate.
		if seen[full] or rejected[full] then return end

		-- The whole-person block: a right-press skip, or a press that reached
		-- nobody, so we do not march down the list failing at each buff.
		if ns.IsBlocked(full, nil, now) then return end

		-- A pet of the group is in it on the walk's word: UnitInParty answers
		-- false of one.
		local inGroup = owner ~= nil or plain(UnitInParty and UnitInParty(unit)) or plain(UnitInRaid and UnitInRaid(unit))
		local isOwed = db.sources.owed and owed[full] and LiveExpiry(owed[full]) > now
		-- Nor is a pet anybody's debtor or asker. One named as somebody you
		-- owe a favour is left out while it stands, before any verdict is
		-- written under that name: the favour is theirs, and a pet offered or
		-- turned down under it would keep the fallback below off them. And no
		-- request is looked up for a pet: a name it happens to share with
		-- somebody who asked is theirs.
		if owner or stray then
			if isOwed then return end
			unasked = true
		end

		-- The never-offer list, for everybody but a person owed a favour: that
		-- exception is a decision (STATUS.md), and the options page says so. Safe to
		-- write into `rejected`: the fallback asks the same two questions isOwed did.
		if not isOwed and ns.IsNeverOffered(full) then
			rejected[full] = true
			return
		end
		-- Your /ignore list, for everybody outside your group, a favour
		-- included (ns.Ignored).
		if ignoring and not inGroup and ns.Ignored(unit) then
			rejected[full] = true
			return
		end

		-- The mute list (filters.skipMuted): as the never-offer list, for
		-- everybody but a favour owed, a request included; as the other skip
		-- switches, not your target or focus. A pet is nobody's there. A verdict,
		-- so a passer-by remembered is not offered from memory.
		if opts.mute and not isOwed and not pointed and not owner
			and not stray and opts.muteListed(opts.mute, full, unit, now) then
			rejected[full] = true
			return
		end

		-- What they asked for in chat, of what this character casts; nil for
		-- nobody and for anybody owed, whose favour is the better reason.
		-- Below the never-offer list on purpose: asking is not the exception
		-- buffing you is.
		local asked = not isOwed and not unasked and ns.AskedFor(unit, full, now, candidates, askOnly) or nil
		-- Whether they named the buff ("int pls") or none ("buff pls"): the
		-- second return of the same call, asked again only for an asker.
		local named = false
		if asked then
			local _, byName = ns.AskedFor(unit, full, now, candidates, askOnly)
			named = byName == true
		end

		-- Decide whether we would offer this person at all before reading any
		-- auras, which is the expensive part. A request is a source of its own:
		-- the group and passer-by switches, the nearness and city checks do
		-- not apply to it. Casting range still does, further down.
		local reason = isOwed and "owed" or (asked and "asked") or (inGroup and "group" or "nearby")
		-- Whether a cure may be offered them (Cures.lua): its own two switches,
		-- apart from the buff switches below, which do not turn away somebody a
		-- cure switch reaches until they have been read for one. Never somebody
		-- owed a favour, whose buff back comes first, unless cures come before
		-- everything (priority.cures), nor a pet.
		local curing = opts.cures and (not isOwed or opts.cures.first) and not owner
			and not stray
			and (inGroup and opts.cures.group or not inGroup and opts.cures.strangers) or nil
		-- The group switch off turns a member away for good, so it is a verdict:
		-- a stranger remembered as a passer-by who has joined the party since
		-- would otherwise be offered from that memory (OfferPassersBy) while it
		-- lasts. The passers-by switch below needs none, the memories being
		-- dropped whole for it (`drop`).
		if reason == "group" and not db.sources.group and not curing then
			rejected[full] = true
			return
		end
		if reason == "nearby" and not db.sources.strangers and not curing then return end
		if reason == "nearby" and groupOnly and not curing then return end
		-- "Only passers-by I target": a verdict, so that nobody remembered from
		-- before it was switched on stays.
		if reason == "nearby" and f.passersPicked == true and not pointed and not curing then
			rejected[full] = true
			return
		end
		-- Nor with no buff in hand (a class walking for its cure alone) and no
		-- cure for a passer-by: nothing could be offered them, so nobody is
		-- measured for it.
		if reason == "nearby" and #candidates == 0 and not curing then return end
		-- A guild left out ("Leave out these guilds"), for the group and for
		-- passers-by. A favour owed, a request and a target or focus are not
		-- held back by it, as the never-offer list is not for a favour. A
		-- verdict, so a passer-by remembered is not offered from memory.
		if skipGuilds and (reason == "group" or reason == "nearby") and not pointed then
			-- A pet has none: the answer is kept by name, and a player's
			-- must not leave out a pet that shares it.
			local guild = not owner and not stray and GuildOf(unit, full, now)
			if guild and skipGuilds[ns.FoldGuild(guild)] then
				rejected[full] = true
				return
			end
			if guild and ns.GuildFitsWild(guild) then
				rejected[full] = true
				return
			end
		end
		-- A class left out as passers-by ("Classes I buff as passers-by"): your
		-- group, a favour, a request and your target or focus are not. A
		-- verdict, so a passer-by remembered is not offered from memory either.
		if skipClasses and reason == "nearby" and not pointed
			and not stray
			and skipClasses[plain(select(2, UnitClass(unit))) or ""] then
			rejected[full] = true
			return
		end

		-- Nobody asked for these, so they wait while you keep your mana. A
		-- favour owed or a request never reaches here as group or nearby, and
		-- waits too only when "While saving mana, still offer" says so (manaHoldsAsked):
		-- the debt and the request stay. Written down as a verdict: your own
		-- mana, not a token lost.
		if savingMana and (reason == "group" or reason == "nearby" or manaHoldsAsked) then
			rejected[full] = true
			return
		end
		-- In a raid, only the groups you buff. Whoever you picked out on
		-- purpose is exempt, as from the city rule below; a group that cannot
		-- be read is offered. A verdict, like the group switch above: somebody
		-- remembered as a passer-by who has joined a group switched off would
		-- otherwise be offered from that memory (OfferPassersBy).
		if skipGroups and reason == "group" and not pointed then
			-- A pet goes by the group of the member it belongs to: the roster
			-- lists people.
			local group = RaidGroupOf(owner or unit)
			if group and skipGroups[group] then
				rejected[full] = true
				return
			end
		end
		-- A group member the game says is out of sight -- in town while the raid is
		-- inside, or far off in it -- is out of range for certain, which this client's
		-- range check often will not say. A range rule, so a favour and a request
		-- meet it too: a raider who buffed you and hearthed sat on the prompt, every
		-- press failing, for the whole favour. Their debt and request stay; `rejected`
		-- keeps the fallbacks off them until a scan sees them again. Only the group's
		-- tokens outlast sight.
		if inGroup and f.requireInRange
			and plain(UnitIsVisible and UnitIsVisible(unit)) == false then
			if isOwed then owed[full].gone = true end
			rejected[full] = true
			return
		end

		-- Nobody at all in a city or an inn, when that is asked for: the group
		-- and a favour owed too. Somebody you targeted or focused you picked on
		-- purpose, and is exempt.
		if inTown and (not pointed or f.quietTargets == true) then
			rejected[full] = true
			return
		end

		-- Passers-by only in a city or an inn, when that is asked for. A stranger
		-- you targeted or focused you picked on purpose, and is exempt.
		if reason == "nearby" and not pointed and notResting then
			rejected[full] = true
			return
		end

		-- Flagged for PvP, for every reason alike. Below the tests above, so /manners
		-- debug names only people the rule itself holds back; above those below, since
		-- two flags cost less than a distance or an aura read. A verdict, so the
		-- cursor's hold lets them go, where "far" would not. What was read goes on
		-- their debt for the owed fallback, which has no token to ask; the debt stays.
		-- Somebody owed meets only the whole-person and out-of-sight tests above,
		-- which the fallback honours too, so every token finding them offerable
		-- refreshes it.
		local flag
		if pvpRead then
			flag = PvPFlag(unit)
			if owed[full] then owed[full].pvp = flag end
			if pvpHeld and flag == true then
				rejected[full] = true
				pvpHeld[full] = true
				return
			end
		end

		-- In a fight (Who to skip: Skip players in a fight; a buff on somebody
		-- fighting puts you in the fight), read only with the switch on, for
		-- every reason alike but your target or focus, whom you picked on
		-- purpose. A verdict for this scan, so a passer-by remembered is not
		-- offered from memory; the fight's end offers them again, and a debt or
		-- a request stays. The global read here: `visit` has no upvalue to spare.
		if f.skipFighting == true and not pointed and type(_G.UnitAffectingCombat) == "function"
			and plain(_G.UnitAffectingCombat(owner or unit)) == true then
			if isOwed then owed[full].gone = true end
			rejected[full] = true
			return
		end

		-- A passer-by has to be near, not merely castable on. The other reasons
		-- carry their own evidence of nearness, and so does a pointed unit. Above
		-- the aura read on purpose: in a crowd, one distance check is much
		-- cheaper than a walk down somebody's auras.
		if reason == "nearby" and not pointed and ns.NearEnough(unit) == false then
			-- Marked "far" rather than true: a passer-by remembered (see
			-- OfferPassersBy) is not let go for it, only no longer renewed.
			-- Somebody pacing along the edge of the setting read near and far
			-- on alternate scans and blinked on and off the prompt, and past
			-- the edge the spell still reaches them three times as far out.
			-- Unless a token measures them out of the remembered buff's own
			-- reach (or past the follow prompt): that is a verdict, and the
			-- memory lets them go (OfferPassersBy), the cursor's hold ends.
			local memo = ns.passersBy[full]
			if memo and memo.buff and ns.ReachNow(unit, memo.buff) == false then
				rejected[full] = true
				return
			end
			rejected[full] = "far"
			return
		end

		local hasMana = UnitHasMana(unit)
		local guid = plain(UnitGUID(unit))
		-- A cure (Cures.lua), for somebody one of its switches reaches: read
		-- here, past every test of the person and before any buff, and theirs
		-- is the one entry they get, so it comes before a buff for them. With
		-- nothing to cure the buff switches stand as they did above.
		if curing and ns.CureFor then
			local cure = ns.CureFor(unit, full, guid, inGroup, pointed, flag)
			if cure then
				seen[full] = true
				queue[#queue + 1] = cure
				return
			end
			if reason == "group" and not db.sources.group then
				rejected[full] = true
				return
			end
			-- A verdict, as for a buff: read and with nothing to cure, so the
			-- prompt's hold lets go of a cure offered them a moment ago.
			if reason == "nearby" and (not db.sources.strangers or groupOnly or f.passersPicked == true and not pointed) then
				rejected[full] = true
				return
			end
		end
		local whenBuffed = f.whenBuffed or "skip"
		local checked = whenBuffed ~= "always"
		-- Their level, where it decides anything (Core.lua, Castable), and for
		-- somebody owed on a client whose casts are held to it: kept on the
		-- debt, since the favour's own way onto the prompt has no token to ask
		-- and its macro must name a rank that lands on them (Prompt/Macro.lua,
		-- ns.CastName). A level the client will not say, or a skull, is none.
		local level
		-- Keep cures, requests and favours independent of the passer-by filter.
		local limit = reason == "nearby" and not pointed and not stray and opts.passerLevel
		if levelDecides or limit or (isOwed and ns.LEVEL_GATED) then
			level = plain(UnitLevel(unit))
			if type(level) ~= "number" or level < 1 then level = nil end
			if limit and level and level > limit then
				rejected[full] = true
				return
			end
			if level and isOwed then owed[full].level = level end
		end
		opts.targetLevel = level

		-- Every field written for every person; PickBuffFor keeps nothing.
		opts.unit, opts.guid, opts.checked = unit, guid, checked
		-- Your target gets your best, passer-by or not.
		opts.lowRank = reason == "nearby" and unit ~= "target" and f.lowRankPassers == true
		-- Somebody who asked gets only what they asked for, relevant to them or
		-- not (a warrior may want Intellect), but never when already covered.
		opts.hasMana = hasMana
		-- Short buffs held back in a city or an inn, but not for somebody you
		-- pointed at on purpose.
		opts.shortHeld = (not pointed) and townShort or nil
		opts.inGroup = inGroup
		-- Who a shout reaches, which in a raid is not the group: see
		-- SameParty. inGroup stays the reason on the card. Never a pet: a
		-- shout is aimed at nobody, and UnitInParty says no of one.
		opts.inParty = not owner and SameParty(unit, inRaid)
		opts.relevantOnly = f.relevantOnly and not asked
		opts.casterOnly = skipCasters and ns.CASTER_CLASSES[plain(select(2, UnitClass(unit)))] or nil
		-- "Asked", to the walk, is asked for by name: what lifts its rules for
		-- one buff (Core.lua, Castable and PickBuffFor). A plain "buff pls"
		-- lifts none of them.
		opts.asked = named
		-- A chat request, even a plain "buff pls", is an explicit choice of the
		-- source and is never held by Battle Shout's recipient/timing filters.
		if opts.shoutMelee or opts.shoutCombatInstances then
			opts.requested = asked and true or nil
			if opts.shoutMelee and not opts.requested then
				opts.isMelee = ns.IsMeleeUnit(unit, plain(select(2, UnitClass(unit)))) or nil
			else
				opts.isMelee = nil
			end
		end
		-- A favour owed, for a buff kept for that and for a request by name
		-- (Buffs.lua, returnOnly).
		opts.owed = isOwed and true or nil
		-- Buffs held to the tanks of your group (Core.lua, Castable): read for
		-- somebody in the group, and only when one is held. Not for somebody who
		-- asked for it by name, who has said what they want.
		local tanksOnly = not asked and tanksHeld or nil
		opts.tanksOnly = tanksOnly
		opts.isTank = (tanksOnly or opts.forTank) and inGroup and ns.IsTankUnit(unit) or nil
		-- And for a buff for one target at a time (Core.lua, Castable): who
		-- wears yours, whether they tank, and their class (Symbiosis).
		opts.oneHeld = oneHeld
		if oneHeld and inGroup then
			if opts.isTank == nil then opts.isTank = ns.IsTankUnit(unit) end
			opts.class = plain(select(2, UnitClass(unit)))
		else
			opts.class = nil
		end
		-- Their class, for a blessing chosen for it (Core.lua, PickBuffFor).
		opts.theirClass = next(db.buff.forClass) ~= nil and not owner and not stray and plain(select(2, UnitClass(unit))) or nil
		-- Held to you alone, for everybody who is not you, and not for somebody
		-- who asked for it by name.
		opts.meOnly = not asked and meHeld or nil
		-- Held to your group (Offer to: My group), the same way.
		opts.groupHeld = not asked and db.buff.groupHeld or nil
		-- Somebody who asked and named no buff ("buff pls") has said nothing
		-- about any one of them: what suits them, and what is held to your
		-- tanks or to you, is judged as for anybody who did not ask. A warrior
		-- was handed Divine Spirit for it, and a mage Might.
		if asked and not named then
			opts.relevantOnly = f.relevantOnly
			opts.tanksOnly = tanksHeld
			if opts.isTank == nil then
				opts.isTank = (tanksHeld or opts.forTank) and inGroup and ns.IsTankUnit(unit) or nil
			end
			opts.meOnly = meHeld
			opts.groupHeld = db.buff.groupHeld
		end
		-- Your target, for a buff ticked "Also offer it to my target"
		-- (buff.toTarget): Offer to does not hold it back from them.
		opts.toTarget = unit == "target" and opts.toTargetHeld or nil
		-- A pet's owner in the group (buff.notPetOut): a request by name lifts
		-- it, a plain "buff pls" does not, as with Offer to.
		opts.notPetOut = not opts.asked and not owner and opts.petOwners and opts.petOwners[full] and opts.petOutHeld or nil
		opts.whenBuffed = whenBuffed
		opts.refreshUnder = f.refreshUnder
		opts.name = full
		-- Owing somebody means offering them even when covered: a decision about
		-- who gets an offer, saying nothing about what their auras read. Not
		-- somebody who wears your own cast with more than the top-up time left
		-- (PickBuffFor reads it, paidUp): a warrior's shout lapses between
		-- pulls and lands again as a new favour, and every one asked for a
		-- full-mana refresh of a Fortitude with forty minutes to run; and a
		-- passer-by you buffed, who buffed you back, is not asked of you again
		-- (1.11.2, a player's report).
		opts.offerAnyway = isOwed
		opts.paidUp = isOwed and checked or nil
		-- Nor, by default, somebody who wears it from anybody else with that
		-- much left ("Buff them back even when they already have my buff",
		-- filters.repayCovered, off): a priest was asked for a Fortitude on top
		-- of the Fortitude they wore, and a thank-you is enough. Only what is
		-- missing or due a top-up returns the favour; covered, it is let go
		-- (below). Never without a reading (`checked`).
		opts.spareCovered = isOwed and checked and f.repayCovered ~= true or nil
		opts.blocked = QueueBlocked
		opts.now = now
		-- Your own class, offered unasked: see SelfServed. Never somebody who
		-- buffed you, asked, or you picked out on purpose.
		local same = f.skipSameClass == true and not pointed and (reason == "group" or reason == "nearby")
			and plain(select(2, UnitClass(unit))) == caps.class
		opts.sameClass = same
		opts.level = same and plain(UnitLevel(unit)) or nil
		opts.skip = SelfServed
		-- A pet of the group (Core.lua, Castable, keeps a buff for one target
		-- at a time off it). Its "class" is the client's own and nothing a
		-- player knows it by, so no rule that goes by one reads it: Might
		-- held from casters, your own class skipped, Symbiosis. Nor is it a
		-- tank, whatever role the client gives it, so a buff held to your
		-- tanks is not for it. What does nothing for it still goes by its
		-- mana (hasMana).
		opts.pet = (owner or stray) and true or nil
		if owner or stray then
			opts.casterOnly, opts.sameClass, opts.level = nil, false, nil
			opts.isTank, opts.class = nil, nil
		end
		local buff, has, remaining, seconds, lead, leadKind
		-- A named blessing comes first because another would replace it.
		-- For buffs that stack, try the usual favour first. If nothing suits
		-- them (e.g. My group), their explicit request still stands.
		local blessingFirst = isOwed and not unasked and ns.EXCLUSIVE_BUFFS[caps.class]
		if not blessingFirst then
			buff, has, remaining, seconds, lead, leadKind = ns.PickBuffFor(asked or candidates, opts, ReadAura)
		end
		if not buff and isOwed and not unasked then
			local wished, byName = ns.AskedFor(unit, full, now, candidates, askOnly)
			if wished and byName then
				local relevant, tanks, mine, group = opts.relevantOnly, opts.tanksOnly, opts.meOnly, opts.groupHeld
				local anyway, petOut = opts.offerAnyway, opts.notPetOut
				opts.asked, opts.relevantOnly, opts.tanksOnly, opts.meOnly, opts.groupHeld = true, false, nil, nil, nil
				opts.offerAnyway, opts.notPetOut = blessingFirst and anyway, nil
				local pick, known, left, duration, early, kind = ns.PickBuffFor(wished, opts, ReadAura)
				opts.offerAnyway, opts.notPetOut = anyway, petOut
				opts.asked, opts.relevantOnly, opts.tanksOnly, opts.meOnly, opts.groupHeld = false, relevant, tanks, mine, group
				-- A miss must preserve the original reading for LetGoCovered.
				if pick then buff, has, remaining, seconds, lead, leadKind = pick, known, left, duration, early, kind end
			end
		end
		if blessingFirst and not buff then
			buff, has, remaining, seconds, lead, leadKind = ns.PickBuffFor(candidates, opts, ReadAura)
		end
		-- In another Manners user's share of the group for that buff (Share.lua):
		-- theirs to offer, unless you picked this one out. What is offered is
		-- another of yours that is in your own share, and nothing with none.
		if buff and reason == "group" and not pointed and ns.ShareHolds
			and ns.ShareHolds(opts, buff, owner, has, remaining, queue) then
			buff, has, remaining, seconds, lead, leadKind = ns.ShareOther(candidates, opts, ReadAura, owner)
			-- Kept for the fold of a group cast of yours (Share.lua, Keep), with
			-- nothing else for them: not turned down yet ("fold", no verdict to
			-- the prompt). The cast may be aimed at them, and its line was held
			-- and the cursor's hold ended as for somebody refused; the fold
			-- says so when nothing came of it.
			if not buff and queue[#queue] and queue[#queue].foldOnly and queue[#queue].name == full then
				rejected[full] = "fold"
				return
			end
		elseif not buff and reason == "group" and not pointed and ns.ShareSaw then
			-- Nothing for them: Share is told they were looked at, so the
			-- seconds it counts for somebody held back start again.
			ns.ShareSaw(opts, queue)
		end

		if not buff then
			-- A favour's giver read as covered (PickBuffFor's third value, which
			-- is `remaining` when there is a buff): marked on the debt, and let
			-- go once the walk is over (LetGoCovered).
			if remaining == true and isOwed then owed[full].covered = guid or true end
			-- Read, and nothing to give: nor is anything once their token is gone.
			-- Not over a pick only waiting out its last press, but where a worn
			-- blessing is what stands in the way.
			if isOwed and not asked and has == true then
				local pick = owed[full].pick
				if not pick or ns.EXCLUSIVE_BUFFS[caps.class] or not ns.IsBlocked(full, pick.key, now) then
					owed[full].pick = not ns.EXCLUSIVE_BUFFS[caps.class] and ns.UnpaidGap(opts, ReadAura)
				end
			end
			-- Covered for what they asked -- somebody else answered first -- is
			-- no reason to offer them nothing. They are walked again as if they
			-- had not asked, through every rule the request let them past: they
			-- lost the rest of what they were offered, as a group member or a
			-- passer-by, for the request's whole minute. Turned down there too,
			-- they are turned down for good, or the passer-by memory would
			-- offer the asker the buff they are wearing.
			if asked then
				visit(unit, pointed, true)
				if not seen[full] then rejected[full] = true end
				return
			end
			rejected[full] = true
			return
		end
		if not checked then has = nil end
		-- What this reading found to give them, for when their token is gone: the
		-- walk without one reads nobody, and would name the first buff in the
		-- order, worn or not. A refused reading leaves an earlier pick standing.
		if isOwed and not asked then
			if has ~= nil then
				owed[full].pick = buff
			elseif owed[full].pick == false then
				owed[full].pick = nil
			end
		end

		-- A reading the client refused, for somebody offered on it alone: never
		-- with "Only offer people whose buffs can be read" on, and not in the
		-- first seconds after a fight, at the pull's own repaint, or while you
		-- or they are in a fight ahead of the lockdown or after it (Core.lua,
		-- AtFightEdge) when the client may answer a moment on ("withheld"): a
		-- fight refuses every reading and the client may go on refusing for a
		-- moment around it, and the scans there offered people already wearing
		-- the buff.
		-- Nor a top-up off what was last read worn ("kept"), which only holds an
		-- offer back: their timer may have been renewed, or the buff lost, since.
		-- Not a verdict on them, "unread": the next scan asks again, and what is
		-- remembered of a passer-by is not offered on top (OfferPassersBy).
		-- Somebody owed or who asked is offered whatever the reading, and says
		-- so on the prompt.
		local src = checked and ns.ReadingSource(guid, buff.key) or nil
		if checked and reason ~= "owed" and reason ~= "asked"
			and ((has and src == "kept")
				or (has == nil and (f.verifiedOnly or (src == "withheld" and ns.AtFightEdge(now, unit))))) then
			rejected[full] = "unread"
			return
		end

		local ranged = InRange(unit, buff)
		-- A shout has no range for InRange to measure, so whatever can say how
		-- far off they are is asked instead, and the answer rides on the entry
		-- to the press: a shout nothing measured repays nobody.
		if ranged == nil and buff.selfCast then ranged = ShoutReach(unit) end
		if ranged == nil then ranged = ns.PastFollowReach(unit) end
		-- Out of the single buff's reach, and still inside its group version's:
		-- where that reaches the whole party and raid within a hundred yards
		-- (ns.GROUP_IS_RAID: WoW Forever's Arcane Brilliance, Prayers and Gift
		-- of the Wild) and one is ready to cast (GroupBuffs.lua, ns.GroupReady),
		-- a member read as missing the buff, or running out of it, is kept for
		-- the fold alone (`foldOnly`): counted towards "When this many need
		-- it", covered by the cast, never the one it is aimed at (they are
		-- measured out of reach), and taken out again after the fold if no
		-- group cast came of it. Four across a room were one single cast and
		-- three people never offered until they walked up. Their verdict
		-- stands either way: out of range, as far as a single cast goes. Out
		-- of sight they never get here (the test above).
		-- Never a pet, which no group cast counts or is aimed at (GroupBuffs.lua).
		-- In a battleground or an arena with Only in range off too
		-- (`opts.reachOnly`): Battle.Reach takes their own entry out below, and
		-- ten of the team across the yard were counted by no Arcane Brilliance.
		if (f.requireInRange or opts.reachOnly) and ranged == false and inGroup and not owner and checked and ns.GROUP_IS_RAID
			and (has == false or remaining ~= nil) then
			if opts.foldReady == nil then opts.foldReady = ns.GroupReady and ns.GroupReady(db, candidates) or false end
			if opts.foldReady and opts.foldReady[buff.key] then
				fold.used = fold.used + 1
				local kept = fold.pool[fold.used]
				if not kept then
					kept = { inGroup = true, ranged = false, foldOnly = true }
					fold.pool[fold.used] = kept
				end
				kept.name, kept.short, kept.targetName, kept.unit = full, ShortName(full), ns.TargetName(full), unit
				kept.class, kept.buff, kept.reason = plain(select(2, UnitClass(unit))), buff, reason
				kept.priority, kept.known, kept.remaining, kept.checked = PRIORITY[reason], has, remaining, checked
				local decision = ns.ContextDecision("buff", "buff", full,
					kept.priority, reason, true, nil)
				kept.priority, kept.reason = decision.priority, decision.reason
				queue[#queue + 1] = kept
				opts.folding = true
			end
		end
		if f.requireInRange and ranged == false then
			if isOwed then owed[full].gone = true end
			rejected[full] = true
			return
		end

		-- A deliberate target outranks a debt, but only once their auras were read
		-- and the buff found missing: a guess must not put somebody covered above a
		-- person who buffed you. The words come from the reason, so an owed or asking
		-- target keeps them. Switchable: some players target to inspect.
		local priority = PRIORITY[reason]
		if unit == "target" and db.priority.target
			and checked and has == false then
			if not asked and not isOwed then reason = "target" end
			priority = PRIORITY.target
		end

		-- A group member put first by a ready check or by coming back from the
		-- dead -- but, as for a target, only once their auras were read and the
		-- buff found missing or running out: a guess must not jump the queue.
		-- The reason stays, so somebody owed still says so.
		local swept
		if inGroup and checked and (has == false or remaining ~= nil) then
			swept = SweepReason(full, now, readyCheck, db)
			if swept and priority > PRIORITY.sweep then priority = PRIORITY.sweep end
		end

		-- Asked last, since the answer only orders the queue, and not for a
		-- favour owed or your target, who outrank everybody it could pass.
		local close
		if friendsFirst and not owner and not stray and (reason == "group" or reason == "nearby") then
			close = Closeness(unit, full, now)
		end

		seen[full] = true
		local entry = {
			name = full,
			short = ShortName(full),
			-- The spelling the macro's /target line carries, which is not always
			-- the name they are filed under: off Camelot a cross-realm player is
			-- keyed "Mort-Ravencrest" and targeted as "Mort".
			targetName = ns.TargetName(full),
			unit = unit,
			class = plain(select(2, UnitClass(unit))),
			buff = buff,
			reason = reason,
			-- Whether they are in the group, which `reason` stops saying once
			-- they are owed or targeted; the ledger files by it.
			inGroup = not not inGroup,
			priority = priority,
			ranged = ranged,
			known = has,
			-- How long what they carry has left, set only for a top-up.
			remaining = remaining,
			-- false when we chose not to look, as opposed to looked and were
			-- refused. Only the second is the client's doing.
			checked = checked,
			-- "friend" or "guild" where Who comes first asked; the sort and the
			-- tooltip read it.
			close = close,
			-- "readycheck" or "revived" when that put them first; the reason
			-- line and the tooltip say so.
			sweep = swept,
			-- Their PvP flag as read this scan (nil with the setting off),
			-- which the memory of them keeps (RememberPasserBy).
			pvp = flag,
		}
		if opts.shoutMelee then entry.isMelee = opts.isMelee end
		local decision = ns.ContextDecision("buff", "buff", full, priority, reason, true, nil)
		entry.priority, entry.reason = decision.priority, decision.reason
		queue[#queue + 1] = entry
		-- A refusal the client may lift a moment on (Core.lua, ReadingSource):
		-- the end of a fight lets go of a passer-by remembered on one
		-- (ForgetUnreadPassersBy). Set after the table is built, only when
		-- true: one more field in the constructor doubles the hash part of
		-- every entry of every scan.
		if has == nil and src == "withheld" then queue[#queue].withheld = true end
		-- Their guild, for the line under the name: only when asked for.
		if showGuild then queue[#queue].guild = GuildOf(unit, full, now) end
		-- A top-up: how long the buff lasts, the lead that made it due and its
		-- kind, for the tooltip. Written after the table is built, as above.
		if remaining then
			local made = queue[#queue]
			made.duration, made.lead, made.leadKind = seconds, lead, leadKind
		end
		-- A pet of the group: marked as one, with whose it is, which the
		-- reason line says (Prompt/Paint.lua). No class, the client's own for
		-- a pet being nothing to colour a name by or to count among a class
		-- for a Greater Blessing, and no guild, which is kept by name. Written
		-- after the table is built, as above.
		-- A passer-by's pet has no owner known (issue 98): the reason line says so.
		if owner or stray then
			local made = queue[#queue]
			made.pet, made.owner = true, owner and ns.UnitFullName(owner) or nil
			made.class, made.guild = nil, nil
		end
		-- Remembered for when the token goes, which for the cursor is the
		-- moment the player moves it to the prompt. Not somebody pointed at:
		-- a target or focus stands until the player changes it. A favour is
		-- remembered on the debt itself, which the owed fallback reads. Never
		-- a passer-by's pet, which only a token can vouch for (issue 98).
		if not pointed and not stray then
			if reason == "nearby" or reason == "asked" then
				RememberPasserBy(queue[#queue], now, f.proximity, hasMana, guid)
			elseif isOwed then
				owed[full].near = now
			end
		end
	end

	-- The never-offer list's answers stand for the length of the walk only:
	-- the list may be edited between two scans. So the walk is protected, the
	-- answers withdrawn whichever way it ends, and a failure goes on as before.
	neverSeen.scan = neverVerdict
	local walked, walkError = pcall(IterateUnits, visit, db.sources.pets == true and db.sources.group == true, opts.strays)
	neverSeen.scan = nil
	if not walked then error(walkError, 0) end
	-- The walk ran, so every dead unit it met has been handed over (Resurrect.lua).
	if ns.deadSeen then ns.deadSeen.walked = true end

	-- The favours the walk read as covered, let go now that it is over.
	if f.repayCovered ~= true and next(owed) ~= nil then LetGoCovered(db, candidates) end

	-- Somebody who buffed you and holds no token we can see is the ordinary
	-- case: a passing stranger rarely shows a nameplate. The macro's /target
	-- line still reaches them ([@Name] would not: it resolves only for group
	-- members), and buffing you proved they were in range, so they are offered
	-- for a short grace window and then let go.
	-- With nobody owed there is nobody to walk, and nothing is built for it.
	if not db.sources.owed or inTown or manaHoldsAsked then
		-- No unit to point at, so no exemption from a quiet place. Tell
		-- the prompt and the press to let go, leaving the debt for later.
		-- A live offer still stands, and a remembered request or passer-by
		-- gets its own verdict below when only favours are switched off.
		-- So does somebody whose cure is remembered (Cures.lua).
		local cures = not (inTown or manaHoldsAsked) and ns.CureRemembers
		for full in pairs(owed) do
			if not seen[full] and not passing[full] and not (cures and cures(full)) then rejected[full] = true end
		end
	elseif next(owed) ~= nil then
		local grace = db.timing.graceSeconds or 45
		-- One table for every favour below; only what differs between two
		-- people is written inside the loop.
		local tokenless = {
			-- A favour, which is what a buff kept for one is for (Buffs.lua,
			-- returnOnly).
			owed = true,
			shortHeld = townShort,
			-- No token, so no telling whether they are in the group; a
			-- party-only buff would be a button that fails.
			inGroup = false,
			inParty = false,
			relevantOnly = f.relevantOnly,
			-- No aura reading either, so never rotate past what they may
			-- already be carrying; what the last one found is the debt's own
			-- (`pick`, below).
			whenBuffed = "skip",
			rotate = false,
			-- A buff held to you alone is nobody else's, a favour's included.
			meOnly = meHeld,
			-- Nor is one held to your group (My group) anybody's outside it.
			groupHeld = db.buff.groupHeld,
			-- Nor is one held to the tanks of your group anybody's outside it
			-- (Tanks only), which is where somebody with no token is taken to be.
			tanksOnly = tanksHeld,
			tanksOutside = tanksOutside,
		}
		for full, entry in pairs(owed) do
			-- A token nobody pointed at found them a moment ago (`near`, written
			-- by the walk): as good a sign they are about as a fresh favour, so
			-- the cursor leaving them for the prompt does not take an older one
			-- off it (see "passers-by, remembered"). What a token found since that
			-- turns them down is on the debt itself (`gone`, `pvp`, `pick`).
			-- Found dead, out of reach or in a fight they are left out of
			-- (`gone`, written by the walk), or no press found them by name
			-- (Clicks.lua): the debt waits for a token to offer them again.
			if seen[full] then entry.gone = nil end
			local near = entry.near and now - entry.near < LINGER_SECONDS
				and not (ns.zonedAt and entry.near < ns.zonedAt)
			-- And only for a favour noticed since the last loading screen (see
			-- PLAYER_ENTERING_WORLD); the debt stays, for a token to find them.
			-- All of these, `gone` too, are "probably gone", so none of them
			-- applies with that option off.
			local fresh = not db.filters.reachableOnly or (not entry.gone and (near
				or ((not ns.zonedAt or entry.at >= ns.zonedAt) and (now - entry.at) <= grace)))
			-- Nor anybody on your /ignore list, which the walk asks of a token:
			-- a debt filed before you ignored them is no reason to /target
			-- them by name. Never a group member here, who has a token.
			if LiveExpiry(entry) > now and fresh and not seen[full] and not rejected[full]
				and not (ignoring and ns.Ignored(full, entry.guid))
				and SafeForMacro(full) and not ns.IsBlocked(full, nil, now) then
				-- Flagged when last read, and the rule stands: held back, a
				-- verdict like the walk's, and still owed, to be returned if a
				-- token reads the flag gone (or you are flagged yourself)
				-- before the favour runs out.
				if pvpHeld and entry.pvp == true then
					rejected[full] = true
					pvpHeld[full] = true
				elseif entry.level and entry.level < (f.minLevel or 1) then
					-- A known level also ends a hold under the cursor.
					rejected[full] = true
				else
					-- Resolved per person, through the same filters as the
					-- main path. A recorded level counts, while somebody
					-- known only by name still gets the benefit of the doubt.
					local hasMana
					if entry.class then hasMana = MANA_CLASSES[entry.class] == true end

					tokenless.hasMana = hasMana
					-- Their level as a token last read it (visit, and
					-- Favours.lua as the favour was noticed), nil for none.
					tokenless.targetLevel = entry.level
					tokenless.casterOnly = skipCasters and ns.CASTER_CLASSES[entry.class] or nil
					tokenless.theirClass = classHeld and entry.class or nil
					tokenless.name = full
					-- What they asked for by name goes back first, by a request's
					-- rules, as where a token shows them (visit).
					local buff
					local wished = ns.EXCLUSIVE_BUFFS[caps.class] and ns.NamedUnseen(full, candidates, now)
					if wished then
						tokenless.asked, tokenless.relevantOnly = true, false
						tokenless.meOnly, tokenless.groupHeld, tokenless.tanksOnly = nil, nil, nil
						buff = PickUnread(wished, nil, tokenless)
						tokenless.asked, tokenless.relevantOnly = nil, f.relevantOnly
						tokenless.meOnly, tokenless.groupHeld, tokenless.tanksOnly = meHeld, db.buff.groupHeld, tanksHeld
					end
					buff = buff or PickUnread(candidates, entry.pick, tokenless)

					-- One buff per favour: nothing here can verify the first landed. Not a shout:
					-- it is judged repaid on whether the press measured them in reach, and with no
					-- token they may be a zone away.
					if buff and not buff.selfCast and not ns.IsBlocked(full, buff.key, now) then
						queue[#queue + 1] = {
							name = full,
							short = ShortName(full),
							-- From the key, since this path has no unit to ask.
							targetName = ns.TargetName(full),
							class = entry.class,
							buff = buff,
							reason = "owed",
							priority = PRIORITY.owed,
							-- ranged and known are left unwritten: a constructor
							-- sizes the table for every field it names. No token
							-- means nothing read, the client's doing, so `checked`
							-- follows the setting.
							checked = (f.whenBuffed or "skip") ~= "always",
						}
						local decision = ns.ContextDecision("buff", "buff", full,
							PRIORITY.owed, "owed", true,
							type(entry.at) == "number" and math.max(0, now - entry.at) or nil)
						queue[#queue].priority, queue[#queue].reason = decision.priority, decision.reason
						-- Their level, for the rank the macro names: written
						-- after the table is built, only when there is one.
						if entry.level then queue[#queue].level = entry.level end
					end
				end
			end
		end
	end

	-- Passers-by and askers no token reached this scan, for a few seconds
	-- after one last did. Everything that turns passers-by down as a kind
	-- turns the remembered ones down for good: the switch off, a shout, saving
	-- mana, a city-only rule out in the world. And the askers while the floor
	-- holds requests back too. A remembered asker is never a live target.
	OfferPassersBy(queue, seen, rejected, now, db, candidates, askOnly, neverVerdict, opts.passerLevel, townShort,
		not db.sources.strangers or groupOnly or savingMana or notResting, ignoring, manaHoldsAsked or inTown,
		shoutCombatAllowed)
	-- And the passers-by remembered for a cure (Cures.lua), by its own switch.
	if opts.cures and ns.CuresRemembered then
		ns.CuresRemembered(queue, seen, rejected, now, savingMana or notResting)
	end

	-- In a battleground or an arena only somebody within reach (Battle.lua):
	-- nobody measured out of range, whatever Only in range says, and nobody
	-- no token names.
	if battle then queue = ns.Battle.Reach(queue, rejected) end

	-- And you, once everybody else is in: before the fold below, so a group
	-- cast counts you among your party.
	-- A shout the walk queued for nobody covers you through nobody: said to
	-- CastsOnSelf (Core.lua) for this one question, so "Remind me of my shout
	-- when I'm alone" holds in a group whose members are all out of reach.
	ns.shoutUnreached = true
	for i = 1, #queue do
		if queue[i].buff and queue[i].buff.selfCast then
			ns.shoutUnreached = nil
			break
		end
	end
	-- Nor one the walk left to another Manners user (Share.lua): theirs to cast.
	if ns.ShareShoutHeld and ns.ShareShoutHeld(queue) then ns.shoutUnreached = nil end
	local mine = SelfEntry(db, candidates, now, neverVerdict)
	ns.shoutUnreached = nil
	-- Where a buff on anybody lands on the whole party, yours on yourself is
	-- another Manners user's to cast while the split says so (Share.lua): your
	-- class's own come in its place.
	if ns.WIDE_CASTS == true and ns.ShareHoldsSelf and ns.ShareHoldsSelf(mine, queue, now) then
		mine = SelfEntry(db, candidates, now, neverVerdict, true)
	end
	if mine and FormWaits(mine, queue) then mine = nil end
	if mine then
		queue[#queue + 1] = mine
	elseif watch then
		-- Not offered to you, for whatever reason: a verdict on you, never a
		-- token lost, so a cursor resting on the prompt does not hold "You"
		-- there after you buffed yourself by hand (see hovering,
		-- Prompt/Prompt.lua).
		local me = ns.UnitFullName("player")
		if me then rejected[me] = true end
	end

	-- A shout lands on the whole party, flagged members and all, and on Mists
	-- and retail so does a buff on any of you, yourself included: after you
	-- are in. Your group buff held back, your class's own come in its place,
	-- as they would once it was cast: they land on you alone.
	-- "Skip players in a fight" holds them the same way for a member in one.
	for pass = 1, 2 do
		if pass == 1 and pvpHeld or pass == 2 and ns.HoldsForFight(db) then
			local held
			queue, held = HoldShouts(queue, rejected, inRaid, pass == 1 and ns.ShoutFlagged or ns.ShoutFighting, pass == 1)
			if held and mine and LandsOnParty(mine) then
				mine = SelfEntry(db, candidates, now, neverVerdict, true)
				if mine then
					queue[#queue + 1] = mine
					rejected[mine.name] = nil
				end
			end
		end
	end

	-- A party's single casts folded into one group cast where the player has
	-- the group version and its reagent (GroupBuffs.lua), before the sort, so
	-- the group cast takes its place by the best of the people it covers.
	-- Guarded: a fault there costs the group cast, never the single ones.
	if ns.GroupCasts then
		ns.Guard("group buffs", function()
			queue = ns.GroupCasts(queue, db, candidates, inRaid)
		end)
	end
	-- Before the gates open a cast costs nothing: the group casts first.
	if battle == "prep" then ns.Battle.GroupFirst(queue) end
	-- Whoever was kept for the fold alone (visit, `foldOnly`) and went into no
	-- group cast is out of a single cast's reach, and is offered nothing.
	if opts.folding then
		local kept = {}
		for _, entry in ipairs(queue) do
			if not entry.foldOnly then kept[#kept + 1] = entry end
			-- Whoever went into no group cast is turned down, where the walk
			-- had left it open (Share.lua's, above).
			if entry.foldOnly and rejected[entry.name] == "fold" then rejected[entry.name] = true end
		end
		queue = kept
	end

	-- Whoever asked for a courtesy (Courtesy.lua), before the sort: only with one standing, so a scan pays nothing.
	if ns.Courtesy and ns.Courtesy.Standing(now) then ns.Guard("courtesies", ns.Courtesy.Queue, queue, rejected, now, inTown, manaHoldsAsked) end

	table.sort(queue, function(a, b)
		if a.priority ~= b.priority then return a.priority < b.priority end
		local ar = a.ranged == true and 0 or (a.ranged == nil and 1 or 2)
		local br = b.ranged == true and 0 or (b.ranged == nil and 1 or 2)
		if ar ~= br then return ar < br end
		-- What is missing before what nobody could read before a top-up, then
		-- the buff's place in the walk (OfferRank).
		local aReading, aPlace = OfferRank(a)
		local bReading, bPlace = OfferRank(b)
		if aReading ~= bReading then return aReading < bReading end
		if aPlace ~= bPlace then return aPlace < bPlace end
		-- A group cast ahead of single casts of its kind: one press covers a
		-- party, so it clears the queue fastest.
		if (a.groupCast ~= nil) ~= (b.groupCast ~= nil) then return a.groupCast ~= nil end
		-- Friends first inside a kind of offer, never across one, and below the
		-- range key: a friend out of reach must not lead with a cast that fails
		-- (STATUS.md). With Who comes first off this is always a tie.
		if (a.close ~= nil) ~= (b.close ~= nil) then return a.close ~= nil end
		return (a.name or "") < (b.name or "")
	end)

	-- Somebody to ask for a buff (Ask.lua), last of everything.
	if ns.AskWanted and ns.AskWanted() and ns.AskInto then return ns.AskInto(queue, rejected) end
	return queue, rejected
end
