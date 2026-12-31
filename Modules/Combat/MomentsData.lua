-- Manners -- the one combat prompt's data: which actions a class offers and
-- what each waits for (Modules/Combat/Moments.lua builds the internal secure slots,
-- Modules/Combat/MomentsSense.lua reads the situation). One table per
-- client data set, chosen by ns.Flavour.flavour as Cures.lua chooses its own;
-- nothing else here branches on a client. A client with no set gets none.
--
-- ns.MOMENTS is the chosen set: CLASS -> rows in stable priority order.
-- The mage's rows and a few of other classes are written here; ActionsData.lua adds
-- what each client's own spell tables show (Kick, Pummel, Earth Shock ...), then
-- OwnBuffs.lua and Racials.lua theirs, and the same code builds them all.
--
-- One row:
--   key        the profile field moments.<key> and the options key's suffix
--   slot       1..64, the internal frame MannersMoment<slot>; a role keeps its
--              number in every class's set and never creates a separate button
--              in the menu or a public key binding
--   ranks      spell ids, highest rank first; or items + makes (a mana gem and
--              the spells that conjure one)
--   needs      the signals that must all be true, cheapest and plainest first
--              (Modules/Combat/MomentsSense.lua names them)
--   stop       "/stopcasting" before the cast or the use of an item, so the press
--              fires at once (a cast under way refuses a channel and an item);
--              left out by Moments.lua for a spell the client gives a cast time
--   self       the cast must land on you
--   fast       appears at once, with no fade (every row lights under the global
--              cooldown alone: a spell whose only wait is the global cooldown counts as ready)
--              (Blink, Counterspell, Ice Block, Cold Snap: the need passes fast)
--   peace      works out of a fight too
--   forms      not while shapeshifted (a druid, a shaman's Ghost Wolf)
--   blind      "weak" or "dark": what a needed value the game hides and no call
--              takes does to the button (default dark). Never "weak" on a row
--              whose own need is the hidden one (Blink's stuck): a card lit on a
--              need nobody read is a click that may do nothing.
--   guard      "twice": only the game knows whether it is lit (a hidden health,
--              mana, interrupt flag, stealable flag or the school of a cast);
--              the self-check names it, and one click casts as on any row
--   mana       a racial row for a class with a mana bar alone (Racials.lua)
--   manaLine   the share of mana `lowmana` lights at until the player picks one
--              for this action (moments.manaBy), in place of moments.mana
--   cooldown   seconds, for Manners' own clock; shares, resets, partner,
--              school, breaks, lockout, reagent, seconds: see Sense
--   kinds      the aura kinds (dispelName) the spell strips from a hostile target,
--              for `removable`: "Magic", and "" and "Enrage" for an enrage
--   purge      the spell removes magic: the game's isStealable flag (stolen or
--              purged by you) counts too, and carries the hidden route
--   glyph      the glyph the spell does it with, for `glyphed`
--   lockout    { aura, seconds, on }: what forbids the spell for a while, on you or
--              (on = "target") on your target, for `nolockout`; `free` a talent and
--              `buff` an aura of yours that let the spell through it, `shorter` the
--              seconds a talent takes off it, `eased` the heals that take some off:
--              { ranks, seconds, known = the talent it takes }
--   with       { [spell id] = seconds }: the spells whose cast starts its wait too
--   lasts      seconds the spell's aura is on you: for `missingown` where it is hidden and that
--              is under HELD_SECONDS; for `partnercooling`, how long Ice Block runs (SpellMisc's
--              DurationIndex in SpellDuration, 10000 on all five clients at the builds
--              data-sources.md cites)
--   tile       a defence that may still be on you when it can be cast again: covered by the
--              game's calm tile while it is, where auras are hidden (OwnTile.lua)
--   players    `ingroup` takes no pet
--
-- The ids are the ones each client's spell book names (data-sources.md).

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")

local function Row(fields) return fields end

-- Slot 8 strips a buff from a hostile target: the mage's Spellsteal, and the
-- spells of the other classes that remove one (the dispel effect of each, read
-- from SpellEffect at the builds data-sources.md cites: kind 1 Magic, 9 Enrage).
local MAGIC = { Magic = true }
local ENRAGE = { [""] = true, Enrage = true }
local ENRAGE_MAGIC = { [""] = true, Enrage = true, Magic = true }
local STRIP = { "fight", "ready", "usable", "enemy", "inrange", "removable" }
local function Strip(key, ranks, kinds, extra)
	local row = Row { key = key, slot = 8, ranks = ranks, kinds = kinds, purge = kinds.Magic == true, stop = true,
		guard = "twice", needs = STRIP }
	for field, value in pairs(extra or {}) do row[field] = value end
	return row
end
-- A warrior's Shield Slam: no "/stopcasting" (it would cancel a Slam under way).
local function Slam(ranks, extra)
	local row = Strip("shieldslam", ranks, MAGIC, { stop = false, cooldown = 6 })
	for field, value in pairs(extra or {}) do row[field] = value end
	return row
end
local function AddStrips(set, rows)
	for class, row in pairs(rows) do
		local list = set[class] or {}
		set[class] = list
		list[#list + 1] = row
	end
end

-- Forever (camelot) and Classic Era (vanilla): Ice Block and Cold Snap are
-- talents there, learned or not by the spell book.
local OLD = {
	MAGE = {
		Row { key = "counterspell", slot = 1, fast = true, ranks = { 2139 }, stop = true, guard = "twice", blind = "weak", cooldown = 30,
			needs = { "fight", "ready", "enemy", "casting", "interruptible", "inrange", "usable" } },
		Row { key = "iceblock", slot = 2, fast = true, ranks = { 11958 }, stop = true, guard = "twice", cooldown = 300, lasts = 10,
			needs = { "fight", "ready", "usable", "lowhealth" } },
		Row { key = "blink", slot = 3, fast = true, ranks = { 1953 }, stop = true, cooldown = 15,
			breaks = { STUN = true, STUN_MECHANIC = true, ROOT = true },
			needs = { "fight", "stuck", "ready", "usable" } },
		Row { key = "evocation", slot = 4, ranks = { 12051 }, stop = true, guard = "twice", cooldown = 480,
			needs = { "fight", "ready", "lowmana" } },
		Row { key = "managem", slot = 5, items = { 8008, 8007, 5513, 5514 }, makes = { 10054, 10053, 3552, 759 },
			stop = true, guard = "twice", cooldown = 120, needs = { "fight", "itemready", "lowmana" } },
		Row { key = "slowfall", slot = 6, ranks = { 130 }, peace = true, self = true, reagent = 17056, seconds = 30,
			needs = { "falling", "usable" } },
		Row { key = "coldsnap", slot = 7, fast = true, ranks = { 12472 }, partner = "iceblock", resets = { "iceblock", "frostward" },
			stop = true, guard = "twice", cooldown = 600,
			needs = { "fight", "ready", "partnercooling", "lowhealth" } },
		Row { key = "fireward", slot = 9, ranks = { 10225, 10223, 8458, 8457, 543 }, school = 4, shares = "frostward",
			stop = true, guard = "twice", cooldown = 30,
			needs = { "fight", "ready", "usable", "schoolhit" } },
		Row { key = "frostward", slot = 10, ranks = { 28609, 10177, 8462, 8461, 6143 }, school = 16, shares = "fireward",
			stop = true, guard = "twice", cooldown = 30,
			needs = { "fight", "ready", "usable", "schoolhit" } },
	},
}

local TBC = {
	MAGE = {
		Row { key = "counterspell", slot = 1, fast = true, ranks = { 2139 }, stop = true, guard = "twice", blind = "weak", cooldown = 24,
			needs = { "fight", "ready", "enemy", "casting", "interruptible", "inrange", "usable" } },
		Row { key = "iceblock", slot = 2, fast = true, ranks = { 45438 }, stop = true, guard = "twice", cooldown = 300, lasts = 10,
			lockout = { aura = 41425, seconds = 30 },
			needs = { "fight", "ready", "usable", "lowhealth", "nolockout" } },
		Row { key = "blink", slot = 3, fast = true, ranks = { 1953 }, stop = true, cooldown = 15,
			breaks = { STUN = true, STUN_MECHANIC = true, ROOT = true },
			needs = { "fight", "stuck", "ready", "usable" } },
		Row { key = "evocation", slot = 4, ranks = { 12051 }, stop = true, guard = "twice", cooldown = 480,
			needs = { "fight", "ready", "lowmana" } },
		Row { key = "managem", slot = 5, items = { 22044, 8008, 8007, 5513, 5514 },
			makes = { 27101, 10054, 10053, 3552, 759 },
			stop = true, guard = "twice", cooldown = 120, needs = { "fight", "itemready", "lowmana" } },
		Row { key = "slowfall", slot = 6, ranks = { 130 }, peace = true, self = true, reagent = 17056, seconds = 30,
			needs = { "falling", "usable" } },
		Row { key = "coldsnap", slot = 7, fast = true, ranks = { 11958 }, partner = "iceblock", resets = { "iceblock", "frostward" },
			stop = true, guard = "twice", cooldown = 480,
			needs = { "fight", "ready", "partnercooling", "lowhealth" } },
		Row { key = "spellsteal", slot = 8, ranks = { 30449 }, stop = true, guard = "twice",
			needs = { "fight", "ready", "usable", "enemy", "inrange", "stealable" } },
		Row { key = "fireward", slot = 9, ranks = { 27128, 10225, 10223, 8458, 8457, 543 }, school = 4, shares = "frostward",
			stop = true, guard = "twice", cooldown = 30,
			needs = { "fight", "ready", "usable", "schoolhit" } },
		Row { key = "frostward", slot = 10, ranks = { 32796, 28609, 10177, 8462, 8461, 6143 }, school = 16, shares = "fireward",
			stop = true, guard = "twice", cooldown = 30,
			needs = { "fight", "ready", "usable", "schoolhit" } },
	},
}

local MISTS = {
	MAGE = {
		Row { key = "counterspell", slot = 1, fast = true, ranks = { 2139 }, stop = true, guard = "twice", blind = "weak", cooldown = 24,
			needs = { "fight", "ready", "enemy", "casting", "interruptible", "inrange", "usable" } },
		Row { key = "iceblock", slot = 2, fast = true, ranks = { 45438 }, stop = true, guard = "twice", cooldown = 300, lasts = 10,
			lockout = { aura = 41425, seconds = 30 },
			needs = { "fight", "ready", "usable", "lowhealth", "nolockout" } },
		Row { key = "blink", slot = 3, fast = true, ranks = { 1953 }, stop = true, cooldown = 15,
			breaks = { STUN = true, STUN_MECHANIC = true, ROOT = true },
			needs = { "fight", "stuck", "ready", "usable" } },
		Row { key = "evocation", slot = 4, ranks = { 12051 }, stop = true, guard = "twice", cooldown = 120,
			needs = { "fight", "ready", "lowmana" } },
		Row { key = "managem", slot = 5, items = { 36799 }, makes = { 759 },
			stop = true, guard = "twice", cooldown = 120, needs = { "fight", "itemready", "lowmana" } },
		Row { key = "slowfall", slot = 6, ranks = { 130 }, peace = true, self = true, seconds = 30,
			needs = { "falling", "usable" } },
		Row { key = "coldsnap", slot = 7, fast = true, ranks = { 11958 }, partner = "iceblock", resets = { "iceblock" },
			stop = true, guard = "twice", cooldown = 180,
			needs = { "fight", "ready", "partnercooling", "lowhealth" } },
		Row { key = "spellsteal", slot = 8, ranks = { 30449 }, stop = true, guard = "twice",
			needs = { "fight", "ready", "usable", "enemy", "inrange", "stealable" } },
	},
}

local MAINLINE = {
	MAGE = {
		-- 12.1.7.71586: Counterspell waits 25 s (SpellCooldowns, CategoryRecoveryTime);
		-- Blink 20, one charge (SpellCategory 1446, ChargeRecoveryTime), less with
		-- talents: the game's own word that a spell is ready ends Manners' clock early.
		Row { key = "counterspell", slot = 1, fast = true, ranks = { 2139 }, stop = true, guard = "twice", blind = "weak", cooldown = 25,
			needs = { "fight", "ready", "enemy", "casting", "interruptible", "inrange", "usable" } },
		-- Blink 1953 only: 212653 (Shimmer) does not free you from a stun, and a
		-- mage who took it does not know 1953 and gets no Blink button.
		Row { key = "blink", slot = 3, fast = true, ranks = { 1953 }, stop = true, cooldown = 20,
			breaks = { STUN = true, STUN_MECHANIC = true, ROOT = true },
			needs = { "fight", "stuck", "ready", "usable" } },
		Row { key = "iceblock", slot = 2, fast = true, ranks = { 45438 }, stop = true, guard = "twice", cooldown = 240, lasts = 10,
			-- 12.1.7.71586: Frost Conditioning takes 10 s off Hypothermia (SpellEffect).
			lockout = { aura = 41425, seconds = 30, shorter = { [1250315] = 10 } },
			needs = { "fight", "ready", "usable", "lowhealth", "nolockout" } },
		Row { key = "slowfall", slot = 6, ranks = { 130 }, peace = true, self = true, seconds = 30,
			needs = { "falling", "usable" } },
		Row { key = "coldsnap", slot = 7, fast = true, ranks = { 235219 }, partner = "iceblock", resets = { "iceblock" },
			stop = true, guard = "twice", cooldown = 300,
			needs = { "fight", "ready", "partnercooling", "lowhealth" } },
		Row { key = "spellsteal", slot = 8, ranks = { 30449 }, stop = true, guard = "twice",
			needs = { "fight", "ready", "usable", "enemy", "inrange", "stealable" } },
	},
}

-- The other classes' strips, slot 8 like Spellsteal: Purge 8012/370, Dispel Magic
-- 988/527 (528 on Mists and retail, where 527 is Purify), Tranquilizing Shot 19801
-- (an enrage on Forever, Classic Era and Burning Crusade; an enrage or magic on
-- Mists and retail), Shield Slam 23922.. (magic; retail's no longer dispels, and
-- Mists' does only with its glyph, 58375: "$?s58375[ and dispelling 1 magical
-- effect]", Spell at 5.5.4.71317).
local SLAM_OLD = { 23925, 23924, 23923, 23922 }
AddStrips(OLD, { SHAMAN = Strip("purge", { 8012, 370 }, MAGIC), PRIEST = Strip("dispel", { 988, 527 }, MAGIC),
	HUNTER = Strip("tranq", { 19801 }, ENRAGE, { cooldown = 20 }), WARRIOR = Slam(SLAM_OLD) })
AddStrips(TBC, { SHAMAN = Strip("purge", { 8012, 370 }, MAGIC), PRIEST = Strip("dispel", { 988, 527 }, MAGIC),
	HUNTER = Strip("tranq", { 19801 }, ENRAGE, { cooldown = 20 }),
	WARRIOR = Slam({ 30356, 25258, 23925, 23924, 23923, 23922 }) })
AddStrips(MISTS, { SHAMAN = Strip("purge", { 370 }, MAGIC), PRIEST = Strip("dispel", { 528 }, MAGIC),
	HUNTER = Strip("tranq", { 19801 }, ENRAGE_MAGIC), WARRIOR = Slam({ 23922 }, { glyph = 58375,
		needs = { "fight", "ready", "usable", "enemy", "inrange", "glyphed", "removable" } }) })
AddStrips(MAINLINE, { SHAMAN = Strip("purge", { 370 }, MAGIC), PRIEST = Strip("dispel", { 528 }, MAGIC),
	HUNTER = Strip("tranq", { 19801 }, ENRAGE_MAGIC, { cooldown = 10 }) })

-- A paladin's Blessing of Freedom on a friendly target that is slowed or rooted
-- (#71): the debuffs that do it are ImpairData.lua's, read off the target.
local FREEDOM = { "fight", "ready", "usable", "friendly", "impaired", "inrange" }
local function Freedom(cooldown)
	return Row { key = "freedom", slot = 11, category = "target_freedom", ranks = { 1044 }, stop = true,
		guard = "twice", cooldown = cooldown, needs = FREEDOM }
end
for set, cooldown in pairs({ [OLD] = 20, [TBC] = 25, [MISTS] = 25, [MAINLINE] = 25 }) do
	set.PALADIN = set.PALADIN or {}
	table.insert(set.PALADIN, 1, Freedom(cooldown))
end

-- A paladin's Blessing of Sacrifice and Divine Intervention on a friendly
-- target low on health (CurseForge request), each off until ticked, at the
-- health line the Combat page sets. Forever 1.60.1 and Classic Era 1.15.9
-- (SpellName, SkillLineAbility 267, class mask 2): Sacrifice 6940 and 20729,
-- no cooldown (SpellCooldowns RecoveryTime 0; Burning Crusade 2.5.6.70577: 30 s,
-- CategoryRecoveryTime 30000); Intervention 19752, an hour
-- (RecoveryTime 3600000), which takes the paladin's life to save the target.
-- Burning Crusade adds Sacrifice's ranks 27147 and 27148.
-- Both are for a member of your party or raid alone (SpellEffect, target 57).
local FRIEND_LOW = { "fight", "ready", "usable", "friendly", "notself", "ingroup", "friendlowhealth", "inrange" }
local function Sacrifice(ranks, cooldown)
	-- After the heals (Moments.lua, Priority: 3): it shares the damage, it heals nothing.
	return Row { key = "sacrifice", slot = 12, category = "target_heal", order = 3.4, ranks = ranks, stop = true,
		fast = true, guard = "twice", cooldown = cooldown, needs = FRIEND_LOW }
end
local function Intervention()
	-- Last of all the heals and Sacrifice: it costs the paladin's life.
	return Row { key = "intervention", slot = 13, category = "target_heal", order = 3.6, ranks = { 19752 }, stop = true,
		fast = true, guard = "twice", cooldown = 3600, players = true, needs = FRIEND_LOW }
end
for set, spec in pairs({ [OLD] = { { 20729, 6940 }, 0 }, [TBC] = { { 27148, 27147, 20729, 6940 }, 30 } }) do
	set.PALADIN = set.PALADIN or {}
	table.insert(set.PALADIN, 2, Sacrifice(spec[1], spec[2]))
	table.insert(set.PALADIN, 3, Intervention())
end

-- Racial abilities (CurseForge, a warrior's ask: "can racial powers be added to
-- the list for reminder only in combat?"): each off until ticked, offered only to
-- a character of its race (`race`, ChrRaces.ClientFileString) who knows the
-- spell, lit only on a need read in the fight. Racials.lua puts them at the end
-- of every class's list. Read off wago.tools at the builds data-sources.md cites
-- (SpellName, Spell, SpellEffect, SpellMisc, SpellCooldowns, SkillLineAbility,
-- SkillRaceClassInfo, ChrRaces, SpellDispelType, SpellMechanic). A cooldown is
-- Manners' own clock, counted only where the client hides the spell's own figure
-- in a fight: the Forever one where Forever and Classic Era share a set.
--
-- Stoneform 20594, Dwarf (ChrRaces 3; skill line 101, race mask 4), on all five.
--   Forever 1.60.1.71542: SpellEffect 38 (dispel) Poison 4 and Disease 3, 108
--   (dispel mechanic) 15 bleeding; SpellCooldowns RecoveryTime 180000. Classic
--   Era 1.15.9.71313 and Burning Crusade 2.5.6.71321: aura 41 (dispel immunity)
--   Poison, "grants immunity to Bleed, Poison, and Disease effects", and
--   SpellMisc Attributes_1 0x8000, as Will of the Forsaken 7744 has, which takes
--   off what is on you already; 180000. Mists 5.5.4.71317: "Removes all poison,
--   disease and bleed effects", 120000. Retail 12.1.7.71586: 38 (dispel) Poison,
--   Disease, Curse, Magic and Bleed (SpellDispelType 11), 120000. The card reads
--   the kind an aura says (dispelName, `kinds`): Poison and Disease, and Bleed
--   where the client names it a kind (retail). Retail's Curse and Magic are left
--   to the cure: the ask was a poison, disease or bleed.
-- Escape Artist 20589, Gnome (ChrRaces 7; 753, 64), on all five. Forever: aura
--   77 (mechanic immunity) 7 rooted and 11 ensnared, Attributes_1 0x8000, 120000;
--   Classic Era: 108 (dispel mechanic) 7 and 11, 60000; Burning Crusade the same,
--   105000; Mists and retail: 77 (script) "Escape the effects of any
--   immobilization or movement speed reduction effect", 90000 and 60000. Lit by
--   a debuff on you ImpairData.lua names (aura 26 or 33), as Freedom's target.
-- Will to Survive, Human (ChrRaces 1; 754, 1). Forever 1259718: 108 (dispel
--   mechanic) 12 stunned, "Instantly removes all Stun effects", 180000. Mists
--   59752: "Removes all movement impairing effects and all effects which cause
--   loss of control of your character", CategoryRecovery 120000. Retail 59752:
--   aura 77 12 stunned, "Removes all stun effects", 180000. Classic Era and
--   Burning Crusade have Perception (20600) alone. `breaks` are the
--   loss-of-control types it ends (Blizzard's LOSS_OF_CONTROL_DISPLAY_* names),
--   read as Blink's are (MomentsSense.lua, Sense.stuck); on Mists the slows
--   (SNARE, DAZE) are left out, so a two-minute cooldown is not lit by any slow.
-- Gift of the Naaru, Draenei (ChrRaces 11; 760, 1024): a heal over time on a
--   friendly target (aura 8, target 21). Burning Crusade 28880, 180000; Mists one
--   id a class (28880 warrior, 59542 paladin, 59543 hunter, 59544 priest, 59545
--   death knight, 59547 shaman, 59548 mage, 121093 monk), 180000; retail those
--   and 370626 rogue and 416250 warlock, 120000. Forever and Classic Era have no
--   Draenei racial. Cast on yourself at your health line, as a self-heal is.
-- Read Leyline 1259705, Skyborne (ChrRaces 95 and 96, one file name; skill line
--   2980), Forever alone (CurseForge: "Could the skyborne leyline ability popup
--   appear when you're at half mana"). Forever 1.60.1.71542: SpellEffect 64
--   (trigger) 1270842, Energized: auras 110 (power regen) and 88 (health regen)
--   50% for 15 s (SpellDuration 8), more beside a leyline; RecoveryTime 120000,
--   a cast of 0.5 s (SpellCastTimes 3), so no "/stopcasting": it is never worth
--   the heal under way. `manaLine`: its own share of mana to light at, half
--   until picked (moments.manaBy; MomentsSense.lua, LowAt), not Resource below.
--   `mana`: only on the list of a class with a mana bar (CharBaseInfo gives the
--   Skyborne warriors and rogues too).
local STUNS = { STUN = true, STUN_MECHANIC = true }
local function Stoneform(cooldown, kinds)
	return Row { key = "racial_stoneform", race = "Dwarf", says = "cleanse", ranks = { 20594 }, kinds = kinds,
		stop = true, fast = true, cooldown = cooldown, needs = { "fight", "ready", "usable", "selfcleanse" } }
end
local function EscapeArtist(cooldown)
	return Row { key = "racial_escapeartist", race = "Gnome", says = "slowed", ranks = { 20589 },
		stop = true, fast = true, cooldown = cooldown, needs = { "fight", "ready", "usable", "selfimpaired" } }
end
local function WillToSurvive(id, cooldown, breaks, says)
	return Row { key = "racial_willtosurvive", race = "Human", says = says, ranks = { id }, breaks = breaks,
		stop = true, fast = true, cooldown = cooldown, needs = { "fight", "stuck", "ready", "usable" } }
end
local function Naaru(ranks, cooldown)
	return Row { key = "racial_naaru", race = "Draenei", category = "self_heal", ranks = ranks, self = true,
		stop = true, fast = true, guard = "twice", cooldown = cooldown, needs = { "fight", "ready", "usable", "lowhealth" } }
end
local function Leyline(cooldown)
	return Row { key = "racial_leyline", race = "Skyborne", category = "self_resource", ranks = { 1259705 },
		mana = true, manaLine = 50, guard = "twice", cooldown = cooldown, needs = { "fight", "ready", "usable", "lowmana" } }
end
local POISON_DISEASE = { Poison = true, Disease = true }
local NAARU_MISTS = { 28880, 59542, 59543, 59544, 59545, 59547, 59548, 121093 }
local NAARU_RETAIL = { 28880, 59542, 59543, 370626, 59544, 59545, 59547, 59548, 416250, 121093 }
local RACIALS = {
	[OLD] = { Stoneform(180, POISON_DISEASE), EscapeArtist(120), WillToSurvive(1259718, 180, STUNS, "stunned"),
		Leyline(120) },
	[TBC] = { Stoneform(180, POISON_DISEASE), EscapeArtist(105), Naaru({ 28880 }, 180) },
	[MISTS] = { Stoneform(120, POISON_DISEASE), EscapeArtist(90), Naaru(NAARU_MISTS, 180),
		WillToSurvive(59752, 120, { STUN = true, STUN_MECHANIC = true, FEAR = true, FEAR_MECHANIC = true, CHARM = true,
			SLEEP = true, CONFUSE = true, DISORIENT = true, INCAPACITATE = true, POLYMORPH = true, SAP = true,
			HORROR = true, FREEZE = true, ROOT = true }, "control") },
	[MAINLINE] = { Stoneform(120, { Poison = true, Disease = true, Bleed = true }), EscapeArtist(60),
		Naaru(NAARU_RETAIL, 120), WillToSurvive(59752, 180, STUNS, "stunned") },
}

-- Classic Era's rows are Forever's, in a set of its own: ActionsData.lua adds each
-- client's own, and the two differ (Prayer of Healing goes round you on Classic Era,
-- round your target on Forever).
local ERA = {}
for class, rows in pairs(OLD) do
	ERA[class] = {}
	for i, row in ipairs(rows) do
		local copy = {}
		for field, value in pairs(row) do copy[field] = value end
		ERA[class][i] = copy
	end
end
RACIALS[ERA] = RACIALS[OLD]

local SETS = { camelot = OLD, vanilla = ERA, tbc = TBC, mists = MISTS, mainline = MAINLINE }

-- The profile's defaults for every key any set may name (Core.lua repeats
-- them in defaults.profile.moments; a scenario holds the two together).
ns.MOMENT_DEFAULTS = { counterspell = false, spellsteal = false, blink = false, iceblock = false, coldsnap = false,
	evocation = false, managem = false, slowfall = false, fireward = false, frostward = false,
	-- A warrior presses Shield Slam anyway: its button waits to be asked for.
	purge = false, dispel = false, tranq = false, shieldslam = false, freedom = false,
	sacrifice = false, intervention = false }
-- The keys of every row, in the order the options page lists them, for the
-- scenarios and the reset list.
ns.MOMENT_KEYS = { "counterspell", "spellsteal", "purge", "dispel", "tranq", "shieldslam", "blink", "iceblock",
	"coldsnap", "evocation", "managem", "slowfall", "fireward", "frostward", "freedom", "sacrifice", "intervention" }
for key in pairs(ns.MOMENT_DEFAULTS) do
	local found = false
	for _, known in ipairs(ns.MOMENT_KEYS) do if known == key then found = true break end end
	if not found then ns.MOMENT_KEYS[#ns.MOMENT_KEYS + 1] = key end
end

local flavour = ns.Flavour and ns.Flavour.flavour
ns.MOMENTS = SETS[flavour] or {}
-- This client's racial rows, for Racials.lua to put on every class's list.
ns.MOMENT_RACIALS = RACIALS[SETS[flavour] or false] or {}
-- The sets, for ActionsData.lua to add each client's generated rows to; it lets
-- the other clients' go.
ns.MOMENT_SETS = SETS

-- The cards offered to somebody who has none on, by class: chosen by hand, the interrupt
-- first, then what saves you, then a heal or what gives power back. The first four that are
-- learned and can light are shown (Moments.lua, Starters); nothing is on before the click.
-- Keys of every client together: one a client does not have is passed over
-- (tests/validate.py: each is a key of some client).
ns.MOMENT_STARTERS = {
	MAGE = { "counterspell", "iceblock", "combat-self_defense-ice-barrier", "blink", "evocation", "managem" },
	WARRIOR = { "combat-interrupt-pummel", "combat-self_defense-shield-wall", "combat-self_heal-last-stand",
		"combat-self_defense-die-by-the-sword", "combat-enemy_self_heal-victory-rush", "combat-self_heal-victory-rush",
		"combat-self_resource-bloodrage", "combat-interrupt-shield-bash", "combat-self_defense-shield-block" },
	ROGUE = { "combat-interrupt-kick", "combat-self_defense-evasion", "combat-self_defense-vanish",
		"combat-self_defense-feint", "combat-self_resource-thistle-tea" },
	PRIEST = { "combat-interrupt-silence", "combat-self_defense-dispersion", "combat-self_heal-desperate-prayer",
		"combat-target_heal-power-word-shield", "combat-target_heal-flash-heal", "combat-target_heal-lesser-heal" },
	SHAMAN = { "combat-interrupt-wind-shear", "combat-interrupt-earth-shock", "combat-self_defense-astral-shift",
		"combat-self_defense-shamanistic-rage", "combat-target_heal-healing-surge",
		"combat-target_heal-lesser-healing-wave", "combat-target_heal-healing-wave" },
	PALADIN = { "combat-interrupt-rebuke", "combat-self_defense-divine-shield", "combat-self_defense-divine-protection",
		"combat-target_heal-lay-on-hands", "combat-target_heal-flash-of-light", "combat-target_heal-holy-light" },
	HUNTER = { "combat-interrupt-counter-shot", "combat-interrupt-silencing-shot", "combat-interrupt-muzzle",
		"combat-self_defense-aspect-of-the-turtle", "combat-self_defense-deterrence", "combat-self_heal-exhilaration",
		"combat-self_defense-feign-death" },
	WARLOCK = { "combat-interrupt-spell-lock", "combat-self_defense-unending-resolve",
		"combat-self_defense-dark-bargain", "combat-self_defense-shadow-ward", "combat-self_heal-healthstone",
		"combat-self_resource-life-tap" },
	DRUID = { "combat-self_defense-barkskin", "combat-self_heal-frenzied-regeneration", "combat-self_heal-renewal",
		"combat-target_heal-swiftmend", "combat-target_heal-regrowth", "combat-target_heal-healing-touch",
		"combat-self_resource-tiger-s-fury" },
	DEATHKNIGHT = { "combat-interrupt-mind-freeze", "combat-self_defense-icebound-fortitude",
		"combat-self_defense-anti-magic-shell", "combat-self_heal-death-pact", "combat-self_defense-vampiric-blood" },
	MONK = { "combat-interrupt-spear-hand-strike", "combat-self_defense-fortifying-brew",
		"combat-self_defense-dampen-harm", "combat-self_heal-expel-harm", "combat-target_heal-life-cocoon" },
	DEMONHUNTER = { "combat-interrupt-disrupt", "combat-self_defense-blur", "combat-self_heal-metamorphosis",
		"combat-self_defense-soul-barrier" },
	EVOKER = { "combat-interrupt-quell", "combat-self_defense-obsidian-scales", "combat-target_heal-living-flame",
		"combat-target_heal-time-dilation" },
}
