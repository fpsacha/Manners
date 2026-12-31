-- Manners: My Buffs -- page layout owned by the optional module.

local api = assert(MannersAPI, 'Manners is required')
local ns = assert(api:ModuleContext('mybuffs'), 'Manners module API is missing')
local L = ns.L

-- Each section's icon, as the core's (Options/Window/Layout.lua, SECTION_ICONS).
local SECTION_ICONS = {
	["self.myself"] = "Interface\\Icons\\Spell_Holy_ArcaneIntellect",
	["self.when"] = "Interface\\Icons\\INV_Misc_PocketWatch_01",
	["self.use"] = "Interface\\Icons\\INV_Misc_Bag_10",
	["self.weapons"] = "Interface\\Icons\\Spell_Fire_SealOfFire",
	["self.items"] = "Interface\\Icons\\INV_Drink_04",
	["self.custom"] = "Interface\\Icons\\INV_Misc_Bag_08",
}

local layout = {
			title = L["My own buffs"],
			blurb = L["Reminders for your own buffs, weapon oils, food, flasks and scrolls."],
			icon = "Interface\\Icons\\Spell_Holy_DivineSpirit",
			sections = {
				-- A list with icons, the ones that are on first. Its switch is in the heading.
				{ key = "self.myself", title = L["My reminders"], under = "who.self", onFirst = true,
					aside = function() return ns.db.profile.sources.self and ns.WindowLayout.ask.state("self") or nil end,
					off = { says = L["Be reminded when one of yours runs out."] }, items = {
					{ "who.self", head = true },
					-- Only the families this character knows are shown (their own rule).
					"who.own_omen",
					-- A druid's Moonkin Form, never asked for in another form.
					"who.own_moonkinform",
					-- A druid's Tree of Life (Burning Crusade, Season of Discovery).
					"who.own_treeoflife",
					"who.own_aspect",
					"who.own_trueshot",
					-- Season of Discovery's Heart of the Lion (Classic Era).
					"who.own_heartofthelion",
					"who.own_armor",
					-- A mage's Dampen Magic or Amplify Magic, off until picked.
					"who.own_magicmod",
					{ "who.ownDampenAlone", indent = true },
					{ "who.ownDampenFoe", indent = true },
					{ "who.ownAmplifyAlone", indent = true },
					{ "who.ownAmplifyFoe", indent = true },
					-- A mage's Mana Shield, and Fire Ward or Frost Ward, off until
					-- turned on; the line under them says they are reminded outside a
					-- fight only (Options/Who.lua, ownBriefNote).
					"who.own_manashield",
					"who.own_icebarrier",
					{ "who.ownBarrierFoe", indent = true },
					"who.own_ward",
					{ "who.ownBriefNote", indent = true },
					-- A mage's mana gem to conjure, when the best one known is not in the bags.
					"who.own_makemanagem",
					{ "who.ownEveryGem", indent = true },
					"who.own_aura",
					{ "who.ownAuraSwap", indent = true },
					"who.own_righteousfury",
					{ "who.ownFuryGroup", indent = true },
					"who.own_innerfire",
					"who.own_touchofweakness",
					"who.own_shadowguard",
					"who.own_shadowform",
					"who.own_shield",
					-- Season of Discovery's Spirit of the Alpha on a shaman who tanks.
					"who.own_spiritofthealpha",
					"who.own_demonarmor",
					-- A warlock's Grimoire of Sacrifice (Mists, retail).
					"who.own_grimoireofsacrifice",
					-- A warlock's Demonic Sacrifice and Soul Link (Classic Era, Forever,
					-- Burning Crusade).
					"who.own_demonicsacrifice",
					-- Forever's Soul Link of its own, with Demonic Pact known.
					"who.own_soullink",
					-- A warlock's Detect Invisibility, off until it is turned on.
					"who.own_detectinvis",
					-- A warlock's healthstone to make, when none is in the bags (every client).
					"who.own_makehealthstone",
					-- A warlock's Soulstone to make, when none is in the bags (Classic Era, Forever, Burning Crusade).
					"who.own_makesoulstone",
					-- A warlock's Unending Breath on himself, only while he swims.
					"who.own_selfbreath",
					"who.own_tracking",
					-- Forever's Find Treasure, kept on beside a gathering tracking.
					"who.own_findtreasure",
					-- A warrior's shout for himself, alone (shown to a warrior only): the
					-- one reminder he has, so here and not among the times below.
					"who.ownShout",
					{ "who.ownShoutRage", indent = true },
					-- The spells of those families you know, to leave out one by one.
					"who.own_leave",
					-- How each stands now, and why one is not being offered.
					{ "diagnostics.ownDiag", widget = "standsnow" },
				} },
				-- Where, how early, and how long a right-click holds one back.
				{ key = "self.when", with = true, title = L["When reminders appear"], items = {
					"who.ownCities",
					"when.selfTopUp",
					{ "when.selfLead", indent = true },
					{ "when.selfLeadNote", indent = true },
					-- How long a right-click leaves one alone (Options/Advanced.lua),
					-- and the choices under the prompt after it.
					"advanced.ownSkipMinutes",
					"advanced.ownSkipChoices",
				} },
				{ key = "self.weapons", title = L["Weapons"], breaks = true, items = {
					-- A shaman's weapon imbues, spells: one a hand at a time.
					"who.own_shamanimbue",
					-- Retail's off hand: Flametongue beside Windfury, or a shield's ward.
					"who.own_shamanimbueoff",
					-- Imbues ahead of the shield, for a shaman short of mana.
					{ "who.ownImbueFirst", indent = true },
					-- A Lightsmith paladin's rites on the weapon (retail).
					"who.own_rite",
					-- What goes on a weapon from the bags, per hand, while there is
					-- one in them; a rogue's poisons as spells on Mists and retail.
					"who.own_poisonmain",
					"who.own_poisonoff",
					"who.own_lethal",
					"who.own_nonlethal",
					"who.own_stonemain",
					"who.own_stoneoff",
					"who.own_oilmain",
					"who.own_oiloff",
					-- A warlock's Firestone or Spellstone on the main hand (Forever).
					"who.own_warlockstone",
					-- Making one when none is in the bags (Forever), off until turned on.
					{ "who.own_makestone", indent = true },
					"who.own_lure",
				} },
				{ key = "self.items", title = L["Food, flasks and scrolls"], breaks = true, items = {
					-- Food that gives Well Fed, off until it is turned on; every class has it.
					-- The foods to leave out right under it.
					"who.own_food",
					-- Which food, asked for on CurseForge: the best, the weakest, the fewest, or one by name.
					{ "who.ownFoodChoice", indent = true },
					{ "who.own_leave_food", indent = true },
					-- The sleeping bag's Well-Rested, off until it is turned on;
					-- shown while the bag is in the bags (Classic Era, Forever).
					"who.own_rested",
					-- Its last five minutes, asked for on CurseForge.
					{ "who.ownRestedEarly", indent = true },
					-- Food and elixirs wait for the bag, asked for on CurseForge.
					{ "who.ownRestedFirst", indent = true },
					-- A companion pet, off until it is turned on; shown while one is in
					-- the bags or (Forever) the pet journal. Which pet, under it.
					-- HOME: companion pets (the journal's reminder on Mists and
					-- retail, and anything more about them) go here, with these two.
					"who.own_pet",
					{ "who.ownPetChoice", indent = true },
					-- Flasks, elixirs and a scroll of each stat, off until turned on;
					-- shown while one is in the bags (Buffs.lua, CONSUME).
					"who.own_flask",
					-- Battle Elixir on Burning Crusade and Mists, Elixir elsewhere;
					-- Guardian Elixir its own switch there, and on Classic Era and
					-- Forever the elixirs to keep up at once, under the one switch.
					"who.own_elixir",
					{ "who.own_elixirkeep", indent = true },
					"who.own_guardianelixir",
					-- Every scroll at once, then each scroll's own switch under it, one
					-- step further in: off, those switches are gone (Options/Who.lua,
					-- ownScrolls).
					"who.ownScrolls",
					{ "who.own_scrollagility", indent = true },
					{ "who.own_scrollstrength", indent = true },
					{ "who.own_scrollprotection", indent = true },
					{ "who.own_scrollintellect", indent = true },
					{ "who.own_scrollstamina", indent = true },
					{ "who.own_scrollspirit", indent = true },
					-- A mage's scrolls on Forever, while there is one in the bags.
					{ "who.own_familiar", indent = true },
					{ "who.own_imbue", indent = true },
					-- Forever's Magical Awareness from an attractor or a censer, on;
					-- shown while one is in the bags (Buffs.lua, CONSUME).
					"who.own_awareness",
				} },
				-- How what your bags hold comes up, whichever of the two boxes above it
				-- is from, one box beside them.
				{ key = "self.use", with = true, title = L["How my consumables are offered"], items = {
					"who.ownItemsLast",
					-- Food and elixirs after the rest, asked for on GitHub (issue 101).
					"who.ownFoodLast",
					"who.ownHoldMoving",
					-- The consumables on a button of their own (Modules/MyBuffs/Supplies.lua).
					"who.ownApart",
					-- The item's name under it, or the icon alone (asked for on CurseForge).
					{ "who.ownApartName", indent = true },
					-- Where it sits, then its key, set here rather than
					-- only under Key Bindings.
					{ "who.ownApartMove", indent = true },
					{ "who.ownApartKey", indent = true },
					-- The dungeons and raids they are kept to, with what widens that under it.
					"who.ownDungeons",
					{ "who.ownFoodOutside", indent = true },
					{ "when.battleItems", indent = true },
				} },
				-- A buff of your own Manners does not know (OwnSpells.lua): the box,
				-- the answer to the last one typed, and a Remove for each spell.
				{ key = "self.custom", title = L["Add a spell of my own"], breaks = true, items = {
					"who.ownSpellNote",
					"who.ownSpellAdd",
					"who.ownSpellSaid",
					"who.ownSpell1", "who.ownSpell2", "who.ownSpell3", "who.ownSpell4", "who.ownSpell5",
					"who.ownSpell6", "who.ownSpell7", "who.ownSpell8", "who.ownSpell9", "who.ownSpell10",
				} },
			},
		}
for _, section in ipairs(layout.sections) do section.icon = SECTION_ICONS[section.key] end

-- What a reminder's icon is: the spell it would offer now, or the thing in the bags
-- (Options.lua); food and what has none of its own, one that stands for it.
local STANDS_FOR = { food = "Interface\\Icons\\Spell_Misc_Food", rested = "Interface\\Icons\\INV_Misc_Bag_08",
	flask = "Interface\\Icons\\INV_Potion_32" }
local function IconOf(path, key)
	return function()
		return ns.WindowLayout.ask.icon(path) or STANDS_FOR[key] or "Interface\\Icons\\INV_Misc_Bag_10"
	end
end
-- The lists with icons: every reminder of the first three parts but what stands under another.
for _, section in ipairs(layout.sections) do
	if section.key == "self.myself" or section.key == "self.weapons" or section.key == "self.items" then
		for i, item in ipairs(section.items) do
			local path = type(item) == "table" and item[1] or item
			local key = path:match("^who%.own_(%a+)$") or path == "who.ownScrolls" and "scrolls"
			if key and not (type(item) == "table" and item.indent) and key ~= "leave" then
				section.items[i] = { path, big = true, icon = IconOf(path, key), shut = function(value)
					local family = value == "auto" and ns.FindOwnFamily(key)
					return family and ns.OptionsPage.OwnAutoShort(family) or nil
				end }
			end
		end
	end
end

-- The right-click's two for your own buffs stand with the reminders (self.when):
-- off People, which keeps them for a character without this module.
do
	local mine = { ["advanced.ownSkipMinutes"] = true, ["advanced.ownSkipChoices"] = true }
	-- A class with nothing for others has no use for the pages about them: how early a
	-- buff of its own is offered again, how long a right-click holds it back and how often
	-- Manners tries stand here with the rest.
	if ns.WindowLayout and ns.WindowLayout.gives == false then
		for _, path in ipairs({ "when.whenBuffed", "when.refreshUnder", "when.refreshRaid", "when.alwaysNote",
			"advanced.skipSeconds", "advanced.retryCooldown", "advanced.scanInterval" }) do mine[path] = true end
		for _, section in ipairs(layout.sections) do
			if section.key == "self.when" then
				local items = {}
				for _, item in ipairs(section.items) do
					if item == "advanced.ownSkipMinutes" then
						items[#items + 1] = "when.whenBuffed"
						for _, path in ipairs({ "when.refreshUnder", "when.refreshRaid" }) do
							items[#items + 1] = { path, needs = { "when.selfTopUp", "when.whenBuffed" } }
						end
						items[#items + 1] = "when.alwaysNote"
						items[#items + 1] = "advanced.skipSeconds"
					end
					items[#items + 1] = item
				end
				section.items = items
			end
		end
		layout.sections[#layout.sections + 1] = { key = "self.timing", title = L["Timing and retries"], fold = true,
			icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", items = { "advanced.retryCooldown", "advanced.scanInterval" } }
	end
	-- Their own switch is not on the simple view's short list, and they are nothing alone.
	if ns.WindowLayout and ns.WindowLayout.gives == false then
		for _, path in ipairs({ "when.whenBuffed", "when.refreshUnder", "when.alwaysNote" }) do ns.WindowLayout.simple.items[path] = nil end
	end
	local pages = ns.WindowLayout and ns.WindowLayout.pages or {}
	for _, page in ipairs({ pages.people, pages.who }) do
		for _, section in ipairs(page.sections) do
			for i = #section.items, 1, -1 do
				local item = section.items[i]
				if mine[type(item) == "table" and item[1] or item] then table.remove(section.items, i) end
			end
		end
		-- A section left with nothing goes.
		for k = #page.sections, 1, -1 do
			local section = page.sections[k]
			if #section.items == 0 and not section.home then
				table.remove(page.sections, k)
			end
		end
	end
end

-- The headers the sections above are titled in place of (the fallback dialog
-- keeps them).
if ns.WindowLayout and ns.WindowLayout.unplaced then
	ns.WindowLayout.unplaced["who.myselfHeader"] = true
	ns.WindowLayout.unplaced["when.selfHeader"] = true
end

-- The simple view shows each reminder this character could have, a switch each:
-- the one over them alone is an empty page to a rogue or a warrior.
do
	local keep = ns.WindowLayout and ns.WindowLayout.simple and ns.WindowLayout.simple.items
	local finer = { ["who.own_leave"] = true, ["who.own_leave_food"] = true, ["who.own_elixirkeep"] = true }
	for _, section in ipairs(type(keep) == "table" and layout.sections or {}) do
		for _, item in ipairs(section.items) do
			local path = type(item) == "table" and item[1] or item
			if path:find("^who%.own_") and not finer[path] then keep[path] = true end
		end
	end
	if type(keep) == "table" then keep["who.ownShout"], keep["who.ownScrolls"] = true, true end
end

-- Hidden under a reminder that is off, and found by search all the same: the
-- reminder to turn on first (Options/Window/Layout.lua, parents), said only
-- where that would show the switch.
do
	local parents, needs = ns.WindowLayout and ns.WindowLayout.parents, ns.WindowLayout and ns.WindowLayout.parentsIf
	for name, of in pairs(type(parents) == "table" and type(needs) == "table" and {
		ownDampenAlone = { "magicmod", "dampenmagic" }, ownDampenFoe = { "magicmod", "dampenmagic" },
		ownAmplifyAlone = { "magicmod", "amplifymagic" }, ownAmplifyFoe = { "magicmod", "amplifymagic" },
		ownBarrierFoe = { "icebarrier", "icebarrier" },
	} or {}) do
		parents["who." .. name] = "who.own_" .. of[1]
		needs["who." .. name] = function()
			local family, spell = ns.FindOwnFamily(of[1]), ns.FindOwnSpell(of[2])
			return family ~= nil and ns.OwnPick(family) == "off" and ns.OwnSpellKnown(spell)
		end
	end
end

-- The module's own switch is on Home, and here while it is off: the one in the heading is the
-- reminders'.
if ns.WindowLayout and ns.WindowLayout.modules and ns.WindowLayout.modules.self then ns.WindowLayout.modules.self.part = true end

api:RegisterOptionsPage("self", function()
	return { type = "group", name = L["My own buffs"], args = {} }
end, layout, "modules")
