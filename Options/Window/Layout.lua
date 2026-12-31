-- Manners -- options window: where every control sits.
--
-- The window reads its controls from ns.optionsTable (Options/<Tab>.lua, the
-- model) and places them from this table. A control is "tab.key": the tab is
-- where its definition lives, not the page it is drawn on, so a control moves
-- between pages here without its definition moving. Visibility, labels and
-- values stay the model's.
--
-- Read at load, before SetupOptions has built the model, so nothing here may
-- touch ns.optionsTable or ns.db; the icons that need the character are
-- functions the window calls when it draws the rail.
--
-- A page is { title = L[...], blurb = L[...] (the line under its title: what the
-- page is for, 120 characters at most), icon, sections }.
--
-- A section is { header = "tab.key" (the model header's name is its title) or
-- title = L[...], fold = true for a row that opens its settings under it (an item with `head` in it
-- is a switch that stands on the fold, turned without opening it: a service; summary = a function giving the line that says how it stands, and a
-- shorter one; reset = a list of
-- the profile fields its Reset puts back, there under the pointer while something in it is
-- changed, Options/Advanced.lua), off = { picture, says, press } (what a part shows while its
-- own switch, the item with `head`, is off: a drawing of WidgetsPictures.lua, a sentence and
-- the path of a button that works all the same; with no picture its cards stay as they are and the
-- sentence is under them), asRow = true for a fold that is the last row of the part before it, key =
-- "<page>.<name>" (stable: an open fold is remembered by it), icon = a texture
-- path, or a function giving one (given below from SECTION_ICONS; a titled
-- section without one lays out with no gap for it), items = { ... } }. An item is "tab.key"
-- or { "tab.key", indent (true one step in, 2 two: a choice under a switch
-- that is itself in), head (the part's own switch, which stands in its heading),
-- standIn (a note that keeps its section while the controls it stands in for
-- are hidden), short (the words of a row that stands under the buff it is about:
-- that buff's name and icon are not said again; the model keeps the whole name,
-- for the search and the chat lines), lead, widget, pills (a list of up
-- to eight short names that stands on the row), mends (the button at the end of the warning
-- before it), buttons (buttons that follow one another are one run, laid
-- left to right at their own widths), match (dropdowns sharing the same match
-- draw their fields at one width), placeholder (text for a dropdown with no
-- selected value), needs (the switches a row belongs to when
-- it is more than one, so it cannot be indented under any: with all of them
-- off and the row greyed for it, it is not drawn, as an indented one is not),
-- lines (a text box sized to what it holds: { fewest, most } rows), dense (the look gallery: every look at
-- once, by shelf, no filter chips) }. tests/scenarios/layout.lua holds every
-- control to being placed exactly once.
--
-- Home alone (WindowHome.lua): `hero` on the page (its head is the scene), `split` (the left
-- half's share), and on a section `cloth` (its rows stand on the head, each at its item's `slot`),
-- `half` (1 or 2), `beside` (a fold that ends its half in a tall window, and the page in a low
-- one), `aside` (a function giving the words at a heading's end, and a press that makes them a
-- link). `shows`, on a section or an item, is a function for when it is there at all; an item with
-- `again` draws a switch that has its own place on another page.
-- `stage` on a page: its cloth holds the prompt's sample (WidgetsStage.lua). `candle`: a function; the
-- candle behind the page's name is lit while it answers true.
-- `waits` on cards that stay while their part is off names its switch, for the search.
-- `state` on a switch is a function for how it stands, a few words after its label.
--
-- A list with icons (Widgets.lua): an item with `big` has its icon (`icon`: another than its own)
-- as large as a fold's and a second line (`says`: words, or a function). `opens` = true folds the
-- items that name it (`submenu`) into it, behind a caret; false keeps the caret's room, so that
-- the switches of a list line up; `leads` is a function, and the sign leads to the page that has
-- the rest. `onFirst` on a section puts the ones that are on first as the page opens. `caption` on
-- a page is the heading over its folds in place of The finer points. `across` on a row of one
-- card gives it the page's width. `drawn`: the section's row draws the heading itself.
--
-- A page of several parts has a tab for each and shows one at a time (WindowPage.lua, FindTabs):
-- a page that stands in the window whole has none; a named section begins one (`tab`: its word there, where that is not its name), `with` on the next keeps it in the same; the folds of a page are one, its last. `whole` on a page: no tabs, all of it.
-- `left` on a page is called as it is left for another, or the window shut.
-- `box` on a section: a panel, or none, whatever it holds.
--
-- A page has two halves that share their rows (WindowFlow.lua): the sections go down the first
-- and then the other in the order they are listed here, never cut in two. So that order is the
-- reading order, and a section should be a group that stands on its own. `spans` names the
-- sections that take the page's whole width instead; one of those, and one with no neighbour,
-- deals its rows over both halves.
--
-- How the pages are arranged (1.12): by what the player came to do. A page
-- answers one question, in the order somebody asks it -- who, then what, then
-- the fine print -- and every section but the line a page opens with has a
-- heading. Each buff has a row of its own with that buff's own switches under
-- it. A sub-option is indented under its switch, and while that switch is off
-- and has greyed it, it is not drawn at all (WindowPage.lua, UnderOff), so an
-- item indented under a switch must be one that switch governs. One that two
-- switches share names both in `needs` instead. What only a
-- few change is in a fold, under the one heading for them. No page is longer than about
-- three screens of the usual window with its folds shut.
--
-- The simple view (Options/Shared.lua, ns.MenuView) draws, of every page not
-- named in `simple.pages`, only the controls and notes `simple.items` names:
-- the essentials, about a tenth of the options. A page left with nothing to
-- show leaves the sidebar. A control left off it is still found by search,
-- which opens the full view on it. The window draws the view's own controls
-- itself, from `menu`: the switch under the search box, and under a page it
-- leaves something out of, the line that says more is in the full view.
--
-- A section marked `home = true` is a home: it has a title and may have no
-- item yet, and a setting that arrives for what its comment names goes there,
-- so it is found where its kin are (other homes are a comment inside the
-- section the setting belongs to; grep HOME). A section with nothing to show
-- is not drawn.
--
-- A long page has a link in the head for every section with a title (WindowChrome.lua,
-- PaintJumps); nothing is said of it here. A page marked
-- `brief = true` on a gallery draws no line
-- under each look's name. A section's `close` stands nearer to the next.
--
-- `units` names the sliders whose box shows a unit (WidgetsEntry.lua,
-- RangeText and RangeParse): path -> { kind = "seconds" | "minutes" |
-- "percent" | "times", zero = L[...] optional }. "seconds" reads 12 s,
-- 5 min, 1 min 30 s (0.5 s where the step is a tenth); "minutes" reads 45 min,
-- 2 h, 1 h 30 min (0.5 min where the step is a half); "percent" is the
-- number as it is, 40%; "times" is 2x or 2.5x; "number" is the plain number,
-- for the word its 0 has. `zero` is the word for 0. A
-- typed 5m or 1h is converted into the setting's own unit. A slider with no
-- entry reads as a plain number. The fallback dialog has no unit field, so a
-- label that leaves its unit to the box says it in its tooltip.

local _, ns = ...
local L = ns.L

-- One of the game's own icons a page, each on all five clients
-- (ManifestInterfaceData). Never an atlas: one a client lacks draws as a green square.
local GAME = "Interface\\Icons\\"
local ICONS = {
	general = GAME .. "INV_Misc_Rune_01",
	extras = GAME .. "INV_Misc_Bag_08",
	who = GAME .. "Spell_Holy_MagicalSentry",
	people = GAME .. "Spell_Holy_PrayerOfSpirit",
	self = GAME .. "Spell_Holy_DivineSpirit",
	pet = GAME .. "INV_Box_PetCarrier_01",
	when = GAME .. "INV_Misc_PocketWatch_01",
	click = GAME .. "INV_Letter_15",
	combat = GAME .. "Ability_DualWield",
	services = GAME .. "INV_Drink_18",
	achievements = GAME .. "INV_Misc_Ribbon_01",
	quiet = GAME .. "Spell_Nature_Sleep",
	appearance = GAME .. "Spell_Holy_LayOnHands",
	profiles = GAME .. "INV_Misc_Book_09",
	diagnostics = GAME .. "INV_Misc_QuestionMark",
}

-- A fold's icon, by its section's key (WindowPage.lua, SectionIcon). The same icon means the same thing on
-- every page: a watch is timing, a coin favours and the ledger, a letter chat,
-- Surge of Light first and order, a portal places,
-- Sleep holding back, a note a list to pick from, another written words,
-- a key the key, a banner dungeons and battlegrounds, a horse being busy. Only
-- icons the addon already names elsewhere, or looked up in every client's own
-- file list (tests/validate.py, ICONS_CHECKED): one this client lacks would draw
-- as a green square. Given to each section at the end of this file; a section with
-- none, or an untitled one, lays out as it always has.
local SECTION_ICONS = {
	["general.moduleChooser"] = "Interface\\Icons\\INV_Misc_Bag_10",
	["general.minimap"] = "Interface\\Icons\\INV_Letter_06",
	["diagnostics.see"] = "Interface\\Icons\\Spell_Holy_MindVision",
	["diagnostics.tools"] = "Interface\\Icons\\INV_Misc_Gear_01",
	["diagnostics.support"] = "Interface\\Icons\\INV_Misc_Note_02",
	-- What to cast wears the buff it casts (CastIcon); this when there is none.
	["who.cast"] = "Interface\\Icons\\Spell_Holy_WordFortitude",
	["who.orderClass"] = "Interface\\Icons\\Spell_Holy_SealOfWisdom",
	["who.order"] = "Interface\\Icons\\Spell_Holy_SurgeOfLight",
	["who.beyond"] = "Interface\\Icons\\Spell_Holy_Resurrection",
	["who.castFine"] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
	["people.sources"] = "Interface\\Icons\\Spell_Holy_PrayerOfHealing02",
	["people.group"] = "Interface\\Icons\\Spell_Holy_PrayerofFortitude",
	["people.passers"] = "Interface\\Icons\\Spell_Holy_HolyBolt",
	["people.first"] = "Interface\\Icons\\Spell_Holy_SurgeOfLight",
	["people.skip"] = "Interface\\Icons\\Spell_Nature_Sleep",
	["people.never"] = "Interface\\Icons\\Spell_Holy_DispelMagic",
	["who.topUps"] = "Interface\\Icons\\Spell_Holy_Renew",
	["people.favours"] = "Interface\\Icons\\INV_Misc_Coin_01",
	["who.timing"] = "Interface\\Icons\\INV_Misc_PocketWatch_01",
	["quiet.towns"] = "Interface\\Icons\\Spell_Arcane_PortalStormWind",
	["quiet.instances"] = "Interface\\Icons\\INV_BannerPVP_02",
	["quiet.busy"] = "Interface\\Icons\\Ability_Mount_RidingHorse",
	["quiet.mana"] = "Interface\\Icons\\INV_Drink_07",
	["click.thanks"] = "Interface\\Icons\\Spell_Holy_SealOfSalvation",
	["click.line"] = "Interface\\Icons\\INV_Misc_Note_02",
	["click.lines"] = "Interface\\Icons\\INV_Misc_Note_01",
	["click.asking"] = "Interface\\Icons\\INV_Letter_15",
	-- The key: the fight's prompt is the key's (Manners: Combat takes both
	-- sections over with their icons).
	["combat.rota"] = "Interface\\Icons\\INV_Misc_Key_03",
	-- Will of the Forsaken (Modules/Combat/BreakFree.lua), the first of the buttons.
	["combat.buttons"] = "Interface\\Icons\\Spell_Shadow_RaiseDead",
	["appearance.about"] = "Interface\\Icons\\INV_Misc_Ribbon_01",
	["appearance.colour"] = "Interface\\Icons\\INV_Misc_Flower_02",
	["appearance.text"] = "Interface\\Icons\\INV_Misc_Note_02",
	["appearance.wording"] = "Interface\\Icons\\INV_Letter_02",
	["appearance.icon"] = "Interface\\Icons\\INV_Misc_Rune_06",
	["appearance.where"] = "Interface\\Icons\\INV_Misc_Map_01",
	["appearance.size"] = "Interface\\Icons\\INV_Misc_Spyglass_01",
	["appearance.attention"] = "Interface\\Icons\\INV_Misc_Bell_01",
	["appearance.queue"] = "Interface\\Icons\\INV_Misc_GroupNeedMore",
	["appearance.hover"] = "Interface\\Icons\\INV_Misc_Note_03",
	["profiles.pick"] = "Interface\\Icons\\INV_Misc_Note_01",
	["profiles.start"] = "Interface\\Icons\\Spell_Holy_Restoration",
	-- It switches by place.
	["profiles.auto"] = "Interface\\Icons\\Spell_Arcane_PortalStormWind",
	["profiles.share"] = "Interface\\Icons\\INV_Letter_15",
}

-- What to cast's icon: the pinned buff's, else the first one the walk can
-- cast, as the client gives it; Fortitude's while there is neither.
local function CastIcon()
	local buff = ns.PinnedBuff and ns.PinnedBuff()
	if not buff and ns.CastableBuffs then buff = ns.CastableBuffs()[1] end
	local info = buff and ns.BuffInfo and ns.BuffInfo(buff)
	local icon = info and ns.plain(info.icon)
	if type(icon) == "number" or (type(icon) == "string" and icon ~= "") then return icon end
	return SECTION_ICONS["who.cast"]
end

-- Why a module's switch is greyed: a fight, unless its folder is missing, which the
-- state under the switch says already (Options/Start.lua, ModuleState).
local function ModuleOffNote(id)
	return function() return not ns.ModuleMissing(id) and L["Available after the fight."] or nil end
end

-- An optional module's page leads with the module's own controls (Start.lua,
-- modulesCombat and its kin): its state, its switch, what it does, and while a
-- change waits for Reload UI, Cancel change and Reload now. The page for a
-- module that is not loaded is only this; a loaded module's own layout
-- (Modules.lua, RegisterOptionsPage) takes its place and gets the same lead.
local MODULE_OF = { self = "MyBuffs", combat = "Combat", services = "Services", pet = "Pets", achievements = "Achievements" }
-- Modules.lua's id for each, and the switch the sidebar row carries.
local MODULE_ID = { self = "mybuffs", combat = "combat", services = "services", pet = "pets", achievements = "achievements" }
local MODULES = {}
for page, name in pairs(MODULE_OF) do
	MODULES[page] = { id = MODULE_ID[page], switch = "general.modules" .. name }
end
-- What it does is left out where the line under the page's title has just said
-- it (`unplaced`, below); it stays in the switch's tooltip.
local SAID_BY_BLURB = { self = true, achievements = true }
local function ModuleLead(page)
	local name = MODULE_OF[page]
	if not name then return nil end
	local base = "general.modules" .. name
	local items = { base }
	if not SAID_BY_BLURB[page] then items[#items + 1] = base .. "Help" end
	items[#items + 1] = base .. "State"
	items[#items + 1] = { base .. "Cancel", buttons = true }
	items[#items + 1] = { base .. "Reload", buttons = true }
	return { key = page .. ".switch", lead = page, items = items }
end

-- The per-spell switches under Buff to offer (Who.lua's AddBuffToggles): one
-- per buff, only for a class with two or more or a lone one flagged switchable (a
-- warlock's Unending Breath), so a mage has none. Each class's
-- in its walk order, which is the order the buff set lists them; the model only
-- ever holds the player's own class's. On Forever that is the priest's three,
-- the paladin's six and the druid's two.
--
-- One buff a row, and under it the switches that are that buff's alone: who
-- gets it (Thorns, Unending Breath), and for the player's own class the one
-- about who it is any use to -- the buff only somebody with mana wants (a
-- priest's Divine Spirit, a paladin's Wisdom), the blessing no caster wants.
-- `placed` is told which of those two went under a buff; the class is asked
-- of the client as the file loads, and where it will not say they keep their
-- place under the list. A warrior's shout has its reminders under it the same way.
local function OwnClass()
	if type(UnitClass) ~= "function" then return nil end
	local ok, _, class = pcall(UnitClass, "player")
	class = ok and ns.plain(class) or nil
	return type(class) == "string" and class or nil
end

-- The last buff of `buffs` carrying `flag`, and whether it is the only one.
local function LastWith(buffs, flag)
	local last, count = nil, 0
	for _, buff in ipairs(buffs or {}) do
		if buff[flag] then last, count = buff, count + 1 end
	end
	return last, count == 1
end

-- The buff such a rule is about, by the rule's path: the rule goes when its buff
-- is switched off, and the search then points at that switch (parents, below).
local ruleOf = {}

-- What a dropdown stands at now, in its own words, for the line under another control.
local function ChoiceOf(path)
	return function()
		local B = ns.WindowBind
		local item = B.Item(path)
		if not item or B.Hidden(item) then return nil end
		local value = B.Value(item)
		for _, choice in ipairs(B.Values(item)) do if choice[1] == value then return choice[2] end end
	end
end

-- The first facts of the client in a line (Options/Diagnostics.lua).
local function Facts(n)
	local out = {}
	for i, fact in ipairs(ns.OptionsPage.ClientFacts()) do if i <= n then out[i] = fact[1] .. " " .. fact[2] end end
	return table.concat(out, ", ")
end

-- Whether a hunter's pet is cared for, or the companion has its moments.
local function PetOn()
	for _, path in ipairs({ "who.beastAll", "who.beastCompanion" }) do
		local item = ns.WindowBind.Item(path)
		if item and not ns.WindowBind.Hidden(item) and ns.WindowBind.Value(item) == true then return true end
	end
	return false
end

-- How a fold of The prompt stands (Options/Standing.lua).
local function PromptSays(name) return function() return ns.OptionsPage.Standing[name]() end end

local function OfferItems(placed)
	local items, seen, classes = {}, {}, {}
	local own = OwnClass()
	local ownBuffs = own and type(ns.BUFFS) == "table" and type(ns.BUFFS[own]) == "table" and ns.BUFFS[own] or nil
	local mana, manaAlone = LastWith(ownBuffs, "manaOnly")
	local melee, meleeAlone = LastWith(ownBuffs, "meleeOnly")
	local shout, shoutAlone = LastWith(ownBuffs, "selfCast")
	for class, buffs in pairs(ns.BUFFS or {}) do
		if type(buffs) == "table" and (#buffs > 1 or (#buffs == 1 and buffs[1].switchable)) then
			classes[#classes + 1] = class
		end
	end
	table.sort(classes)
	for _, class in ipairs(classes) do
		for _, buff in ipairs(ns.BUFFS[class]) do
			local path = "who.offer_" .. tostring(buff.key)
			if not seen[path] then
				seen[path] = true
				-- One of a list with icons; the switches that are this buff's alone are folded into it.
				local mine = #items + 1
				items[mine] = { path, big = true, opens = false }
				-- Thorns, held to the tanks (Buffs.lua, tankChoice), under its switch.
				if buff.tankChoice then items[#items + 1] = { "who.tank_" .. tostring(buff.key), indent = true, short = L["Offer it to"] } end
				-- Held to your group or to yourself (Buffs.lua, meChoice).
				if buff.meChoice then items[#items + 1] = { "who.me_" .. tostring(buff.key), indent = true, short = L["Offer it to"] } end
				-- And its second switch: not on you in a dungeon or a raid (notMeInside).
				if buff.tankChoice then items[#items + 1] = { "who.notMeInside_" .. tostring(buff.key), indent = true } end
				if buff.tankChoice then items[#items + 1] = { "who.notPetOut_" .. tostring(buff.key), indent = true } end
				-- And its third: your target, whatever Offer to says (toTarget).
				if buff.tankChoice then items[#items + 1] = { "who.toTarget_" .. tostring(buff.key), indent = true, short = L["Also offer it to my target"] } end
				-- A buff kept for favours and requests (Buffs.lua, returnOnly), to everybody.
				if buff.returnOnly then items[#items + 1] = { "who.everyone_" .. tostring(buff.key), indent = true, short = L["Offer it to everybody near me"] } end
				-- A buff held to your group by choice (Buffs.lua, membersOnly), to passers-by too.
				if buff.membersOnly and not (buff.partyOnly or buff.groupOnly or buff.oneTarget) then
					items[#items + 1] = { "who.passers_" .. tostring(buff.key), indent = true, short = L["Offer it to passers-by too"] }
				end
				-- Only to players with mana, under the buff it names: indented
				-- when that is the one buff it is about.
				if class == own and buff == mana then
					items[#items + 1] = { "who.relevantOnly", indent = manaAlone or nil,
						short = manaAlone and L["Only to players with mana"] or nil }
					placed["who.relevantOnly"], ruleOf["who.relevantOnly"] = true, buff
				end
				-- Not to mages, warlocks and priests, under the blessing it names.
				if class == own and buff == melee then
					items[#items + 1] = { "who.skipCasters", indent = meleeAlone or nil,
						short = meleeAlone and L["Not to mages, warlocks and priests"] or nil }
					placed["who.skipCasters"], ruleOf["who.skipCasters"] = true, buff
				end
				-- When a warrior is reminded of Battle Shout, under it.
				if class == own and buff.recipientMelee then
					items[#items + 1] = { "who.shoutMelee", indent = true }
					items[#items + 1] = { "who.shoutCombatInstances", indent = true }
					placed["who.shoutMelee"], placed["who.shoutCombatInstances"] = true, true
				end
				-- The prompt lets go of any shout: under the shout there is, for a
				-- class with one.
				if class == own and buff == shout and shoutAlone then
					items[#items + 1] = { "who.shoutOffFight", indent = true }
					placed["who.shoutOffFight"] = true
				end
				-- Its second line: who is offered it, as the choice under it says.
				local whom = buff.tankChoice and "who.tank_" or buff.meChoice and "who.me_"
				if whom then items[mine].says = ChoiceOf(whom .. tostring(buff.key)) end
				for i = mine + 1, #items do
					if items[i].indent then items[i].submenu, items[mine].opens = path, true end
				end
			end
		end
	end
	return items
end

-- Whether your class has more than five buffs to give: a paladin's on Classic
-- Era and Burning Crusade (six blessings; Forever's has three). Each is a
-- row or two of What to cast and of Buff order, and what has a tab of its own
-- under them is shut then, so that the page stays within three screens.
local function ManyBuffs()
	local own = OwnClass()
	local buffs = own and type(ns.BUFFS) == "table" and ns.BUFFS[own]
	return type(buffs) == "table" and #buffs > 5 or nil
end

-- Whether the cure has a second button to give (CureFight.Pair), for the search.
local function SecondCure()
	return ns.CureFight ~= nil and ns.CureFight.Pair ~= nil and select(2, ns.CureFight.Pair()) ~= nil
end

-- The two switches the pause, the press and the places of a thank-you hold for.
local THANKS = { "click.thankEmote", "click.thankWhisper" }
-- The one the emote's own rows are for, and the one the line's are.
local EMOTE, LINE = { "click.thankEmote" }, { "click.enabled" }

-- How a fold of People or Words stands (Options/Standing.lua, after this file's own).
local function Standing(name)
	return function() return ns.OptionsPage.Standing[name]() end
end

-- Another control's label as it reads now, in gold, for a sentence that
-- points at it (offNotes). Asked at paint time, when the model is built.
local function NameOf(path)
	local B = ns.WindowBind
	local item = B and B.Item(path)
	local name = item and B.Text(item, "name") or ""
	return "|cffffd100" .. name .. "|r"
end

-- What to cast: the buff dropdown, each buff's switch with its own under it,
-- then what is about all of them.
local castAlone
local function CastItems()
	local items, placed = { "who.choice" }, {}
	for _, item in ipairs(OfferItems(placed)) do items[#items + 1] = item end
	-- The model is built before the class probe; the controls hide themselves
	-- from classes without Battle Shout.
	for _, path in ipairs({ "who.shoutMelee", "who.shoutCombatInstances", "who.shoutOffFight", "who.skipCasters", "who.relevantOnly" }) do
		if not placed[path] and path == "who.relevantOnly" then
			-- A class whose one buff it is about has a picture of it, over the page's width.
			local own = OwnClass()
			castAlone = own ~= nil and LastWith((ns.BUFFS or {})[own], "manaOnly") ~= nil
			table.insert(items, 2, { composite = "cards", across = true, ids = { path }, pictures = { "mana" }, most = 230,
				says = { L["Whoever has no use for it is passed over: warriors, rogues and the like."] } })
		elseif not placed[path] then items[#items + 1] = path end
	end
	items[#items + 1] = { "who.autoNote", standIn = true }
	items[#items + 1] = "who.pinNote"
	return items
end

-- Other people's buffs, the fine print: what is left alone because somebody
-- else already gave it. Rare, so a fold of its own on Who to buff.
local function FineItems()
	local items = {}
	-- A paladin's: nobody another paladin has blessed.
	items[#items + 1] = "who.leaveBlessed"
	-- A druid's: out of a form that cannot cast it.
	items[#items + 1] = "who.leaveForm"
	items[#items + 1] = "who.spareFishBowl"
	-- Never Kings over it at all, shown only while the switch above is on.
	items[#items + 1] = { "who.neverFishBowl", indent = true }
	-- Forever: a campsite's Boosted buffs never cast over.
	items[#items + 1] = "who.spareCamp"
	return items
end

-- Home's own: what gives way while a new profile's questions have it, a switch of another page
-- drawn there again, and the way to the rest of them.
local function Asking() return ns.WindowUI.FirstHome() end
local function NotAsking() return not Asking() end

local function OnHome(path)
	return { path, again = true, widget = "ison",
		shows = function() return ns.WindowHome.OnShown(path) end }
end

local function AllExtras()
	return L["All extras"], function() ns.WindowUI.ShowPage("extras") end
end

ns.WindowLayout = {
	-- Whether this class has a buff for anybody else, as the files load.
	gives = #(OwnClass() and ns.GetClassBuffs and ns.GetClassBuffs(OwnClass()) or {}) > 0,
	-- The window frame: shown on every page, so no page shows them.
	header = {
		enabled = "general.enabled",
		snooze = { "general.snooze5", "general.snooze15", "general.snooze30", "general.snooze60", "general.snooze120", "general.snooze240", "general.snoozeSession", "general.snoozeStop" },
		snoozeTip = "general.snoozeNote",
	},
	strip = {
		lock = "general.lockNow",
		-- Line 2 in a fight: the open page's note. Home's gives the reason for
		-- all it greys (Options/Advanced.lua).
		combat = { general = "advanced.advCombatNotice", who = "who.combatNotice", people = "who.combatNoticePeople",
			click = "click.combatNotice", quiet = "click.quietCombatNotice", combat = "appearance.fightCombatNotice", appearance = "appearance.combatNotice" },
	},
	-- The simple view's own controls: the switch under the search box, and
	-- under a page it leaves something out of, the line that says so.
	-- A page with nothing in it for this class: neither in the short list nor a card among
	-- the extras. The search still finds it, and it says why it is empty.
	useless = {
		-- No pet of the class's, and no small one either where the client has no journal.
		pet = function()
			local small = ns.WindowUI.Item("who.beastCompanion")
			return OwnClass() ~= "HUNTER" and ns.ModuleActive("pets") == true and (not small or ns.WindowUI.Hidden(small))
		end,
		services = function()
			local none = ns.WindowUI.Item("who.servicesNone")
			return none ~= nil and not ns.WindowUI.Hidden(none)
		end,
	},
	menu = {
		simple = "general.simpleView",
		more = "general.simpleMore",
	},
	footer = { reset = "advanced.resetAdvanced" },

	-- The sidebar, top to bottom; a hairline between groups. Page ids are the
	-- old tab keys (bug reports and ns.OptionsTab() name them), plus people, which
	-- is a page of the window and not a tab of the old dialog.
	groups = {
		{ "general" },
		{ "who", "people", "quiet" },
		{ "click", "appearance" },
		{ "extras", "self", "combat", "services", "pet", "achievements" },
		{ "profiles", "diagnostics" },
	},

	-- The rail (WindowRail.lua): the sections of the window, an icon each, and the pages in
	-- them. `rest` takes a page no other section names; `foot` stands at the bottom.
	rail = {
		{ key = "home", title = L["Home"], icon = ICONS.general, pages = { "general" } },
		{ key = "buffing", title = L["Buffing"], icon = ICONS.people, pages = { "people", "who", "quiet" } },
		-- A hunter's pet is cared for by the same switch as his own buffs.
		{ key = "myself", title = L["Myself"], icon = ICONS.self, pages = OwnClass() == "HUNTER" and { "self", "pet" } or { "self" } },
		{ key = "prompt", title = L["The prompt"], icon = ICONS.appearance, pages = { "appearance" } },
		{ key = "words", title = L["Words"], icon = ICONS.click, pages = { "click" } },
		{ key = "fight", title = L["Fight"], icon = ICONS.combat, pages = { "combat" } },
		{ key = "extras", title = L["Extras"], icon = ICONS.extras, pages = { "extras" }, rest = true },
		{ key = "profiles", title = L["Profiles"], icon = ICONS.profiles, pages = { "profiles" }, foot = true },
		{ key = "help", title = L["Help"], icon = ICONS.diagnostics, pages = { "diagnostics" }, foot = true },
	},
	-- The word under a section's name in the rail: how its first page is set now. A path is a
	-- dropdown's, read as it reads on its page; a function answers the words, nil for none.
	states = {
		people = function()
			-- A class with nothing for others has nobody to name here.
			if not ns.OptionsPage.HasClassBuffs() then return nil end
			local sources, on = ns.db.profile.sources, {}
			if sources.owed then on[#on + 1] = L["Buffed me"] end
			if sources.group then on[#on + 1] = L["My group"] end
			if sources.strangers and not ns.OnlyReachesGroup() then on[#on + 1] = L["Passers-by"] end
			if #on == 3 then return L["All near me"] end
			if #on == 1 and sources.owed then return L["Only who buffs me"] end
			return #on > 0 and table.concat(on, ", ") or L["Nobody"]
		end,
		who = "who.choice",
		-- What is on inside an extra, whose own switch says only that it is there.
		services = function()
			if not (ns.Courtesy and ns.Courtesy.PickedServices) then return L["None yet"] end
			local requests, other = ns.Courtesy.PickedServices()
			local on = other + (ns.db.profile.sources.asked and requests or 0)
			if on > 0 then return L["On: %d"]:format(on) end
			return requests > 0 and L["Waiting for the switch at the top"] or L["None yet"]
		end,
		pet = function()
			return PetOn() and L["On"] or L["None yet"]
		end,
		quiet = function()
			local on = 0
			for _, path in ipairs({ "who.quietInTowns", "who.quietShortInTowns", "who.quietInInstances", "when.hideMounted",
				"when.hideFishing", "when.hideCrafting", "when.hideInFight" }) do
				local item = ns.WindowBind.Item(path)
				if item and not ns.WindowBind.Hidden(item) and ns.WindowBind.Value(item) == true then on = on + 1 end
			end
			return on > 0 and L["Rules on: %d"]:format(on) or L["Never"]
		end,
		appearance = function() return (ns.Looks.Card(ns.db.profile.prompt.style)) end,
		-- What is said, when somebody buffs you and when you buff somebody.
		click = function()
			local p = ns.db.profile
			local line = p.speech.enabled == true and ns.OptionsPage.HasClassBuffs()
			if p.prompt.thankEmote == true then return line and L["Emote and a line"] or L["Only an emote"] end
			if line then return L["Only a line"] end
			return p.prompt.thankWhisper == true and L["A whisper"] or L["Silent"]
		end,
		-- Who is on the prompt now, and nothing while nobody is.
		general = function()
			local now = ns.OptionsPage.PromptNow()
			if now.kind ~= "entry" or now.entry.reason == "self" then return nil end
			-- The first name; and it alone where the words have no room.
			local who = tostring(now.who):match("^%S+") or now.who
			return L["%s is waiting"]:format(who), who
		end,
		-- How many of your own are watched for.
		self = function()
			if not (ns.ModuleActive("mybuffs") and ns.OffersSelf()) then return L["None yet"] end
			local on = 0
			for _, family in ipairs(ns.GetOwnFamilies() or {}) do
				local item = ns.WindowBind.Item("who.own_" .. family.key)
				if item and not ns.WindowBind.Hidden(item) and ns.OwnPick(family) ~= "off" then on = on + 1 end
			end
			if on == 0 then return L["None yet"] end
			return on == 1 and L["1 reminder"] or L["%d reminders"]:format(on)
		end,
		-- How many of the extras are on, of those this character has.
		extras = function()
			local on, all = 0, 0
			for _, id in ipairs(ns.WindowUI.SectionListed(ns.WindowUI.SectionOf("extras"))) do
				-- One that is there and does nothing yet is not on.
				if id ~= "extras" then all, on = all + 1, on + ((ns.WindowUI.ModuleOff(id) or ns.WindowUI.PageIdle(id)) and 0 or 1) end
			end
			if all > 0 and on == 0 then return L["None yet"] end
			return all > 0 and L["%d of %d on"]:format(on, all) or nil
		end,
		profiles = function() return ns.db.GetCurrentProfile and ns.db:GetCurrentProfile() or nil end,
		combat = function()
			-- Those that can light today; before the first of them, those that wait to be learned.
			local on, later = ns.OptionsPage.CardsOn()
			if on == 0 then on = later end
			if on > 0 then return L["Cards on: %d"]:format(on) end
			return L["None yet"]
		end,
	},
	-- An extra that is switched on and can do nothing until something in it is picked.
	idle = {
		services = function()
			if not (ns.Courtesy and ns.Courtesy.PickedServices) then return true end
			local requests, other = ns.Courtesy.PickedServices()
			return other + (ns.db.profile.sources.asked and requests or 0) == 0
		end,
		pet = function() return PetOn() ~= true end,
	},
	-- A setting drawn on two pages by two controls: found once, at the page it is mainly of, which
	-- names the other (`twin` marks the one that is left out).
	twins = { ["appearance.hideInFight"] = "quiet" },
	-- A page that is gone, and the page that has its controls now: what asks
	-- for it by its old id (a bug report, a link, ns.OpenOptions) lands there.
	pageAliases = { skip = "people", modules = "general", fight = "combat", when = "who" },
	-- The words people knew a page by, kept as search words (WindowSearch.lua):
	-- the page's id, then its old names.
	pageNames = {
		general = { L["Start here"] },
		who = { L["Who to buff"], L["Top-ups and favours"], L["When to offer"], L["Favours and top-ups"] },
		people = { L["Who to buff"], L["Who to skip"], L["Top-ups and favours"], L["Favours and top-ups"], L["Never offer"] },
		quiet = { L["Quiet times"], L["Places"] },
		click = { L["What I say"] },
		appearance = { L["Look"], L["Text and words"] },
		combat = { L["Combat"] },
		pet = { L["My pet"], L["My companion"] },
	},

	-- A fold moved to another page keeps the open state it was saved under
	-- (UI.State copies it once): old section key -> new.
	renamedFolds = {
		["who.sources"] = "people.sources", ["who.first"] = "people.first",
		["skip.rightClick"] = "people.sources", ["skip.lead"] = "people.skip", ["skip.never"] = "people.never",
		["quiet.holdBack"] = "quiet.towns", ["fight.prompt"] = "combat.rota", ["fight.buttons"] = "combat.buttons",
		["people.raid"] = "people.sources", ["click.said"] = "click.line", ["click.speech"] = "click.thanks", ["when.targeting"] = "appearance.key", ["general.key"] = "appearance.key", ["appearance.keycapSec"] = "appearance.key",
			["general.support"] = "diagnostics.support",
		["quiet.battle"] = "quiet.towns", ["quiet.targets"] = "quiet.towns", ["quiet.instances"] = "quiet.towns", ["quiet.consumables"] = "self.use",
		["quiet.group"] = "click.thanks", ["quiet.mounted"] = "quiet.busy",
		["appearance.lookOwn"] = "appearance.themes", ["appearance.panel"] = "appearance.colour", ["appearance.supplies"] = "appearance.size",
		["who.group"] = "people.group", ["who.groupBuffs"] = "people.group",
		["when.timing"] = "who.timing", ["when.favours"] = "people.favours",
	},

	ModuleLead = ModuleLead,
	-- What a module's own layout asks of the window as it is painted: a control's icon and its
	-- tooltip's words, the live word of a page; and the way to a page, or to one of its parts.
	ask = {
		icon = function(path)
			local item = ns.WindowBind.Item(path)
			return item and ns.WindowWidgets.Image({ item = item }) or nil
		end,
		desc = function(path)
			local item = ns.WindowBind.Item(path)
			return item and ns.WindowBind.Text(item, "desc") or ""
		end,
		state = function(page) return ns.WindowUI.PageState(page) end,
		show = function(page, part)
			if part then ns.WindowUI.ShowPart(page, part) else ns.WindowUI.ShowPage(page) end
		end,
	},
	-- The pages that are an optional module's: its id and its switch, which the
	-- sidebar row carries at its right.
	modules = MODULES,

	pages = {
		general = {
			title = L["Home"],
			-- A greeting, and under it what the next press does or why there is none.
			heading = function() return ns.OptionsPage.Greeting() end,
			-- For the search; the page itself says what is going on.
			blurb = L["Who the prompt is on, the kindness of the last days, and what is on."],
			blurbNow = function() return ns.OptionsPage.PressLine() end,
			icon = ICONS.general,
			noCaption = true,
			-- Its head is a scene (WindowHome.lua), and its two halves are 60 to 40.
			hero = true, split = 0.61,
			sections = {
				-- What stands on the cloth over the page (WindowHome.lua; `slot` says where): the
				-- prompt as it is now with its key, or why nobody is on it and the one button that
				-- helps; who comes after; and a few quiet buttons.
				{ key = "general.now", cloth = true, items = {
					{ "general.promptNow", widget = "promptnow", slot = "prompt", standIn = true },
					-- (Two at a time: not while a new profile's questions have the page.)
					{ "general.nextNote", widget = "nextup", slot = "next", shows = NotAsking },
					-- The buffs held off somebody the game refused them on
					-- (Queue.lua), shown only while there is one.
					{ "who.heldRetry", slot = "button", shows = NotAsking },
					{ "general.previewStart", slot = "button", hoverPreview = true, shows = NotAsking },
					{ "general.moveToggle", slot = "button", shows = NotAsking },
				} },
				-- The optional modules' one-time welcome and the reload they ask
				-- for: there only while one of the two waits.
				{ key = "general.moduleChooser", title = L["Optional modules"], items = {
					"general.modulesWelcome",
					{ "general.modulesWelcomeDone", buttons = true },
					"general.modulesPendingNote",
					{ "general.modulesReload", mends = true },
				} },
				-- A new profile's three questions (Start.lua, Quick.Asking), which have the page to
				-- themselves until they are answered or skipped (WidgetsFirst.lua).
				{ key = "general.firstRun", asks = true, shows = Asking, title = L["|cffecbd78First:|r who gets your buff?"], items = {
					{ composite = "firstwho", ids = { "general.firstWho", "general.firstWhoNote" } },
				} },
				-- What stands in the way of anybody being seen, and what a class with nothing for
				-- others is told.
				{ key = "general.lead", items = {
					{ "general.noBuffs", standIn = true },
					-- Asking for buffs, for a class with nothing to give (Ask.lua).
					"general.startAsk",
					-- Passers-by on and the friendly nameplates off: the one thing a
					-- fresh install needs, where the chat line says it is.
					"general.startPlatesNote",
					{ "general.startShowPlates", mends = true },
				} },
				{ key = "general.firstSays", asks = true, shows = Asking, title = L["|cffecbd78Then:|r what do you say?"], items = {
					{ composite = "firstvoice", ids = { "general.firstVoice", "general.firstVoiceNote" } },
				} },
				{ key = "general.firstKey", asks = true, shows = Asking, title = L["|cffecbd78Last:|r which key returns the favour?"], items = {
					{ composite = "firstkey", ids = { "general.firstDone", "general.firstSkip" } },
				} },
				-- The last favours and gifts, off the ledger (WidgetsHome.lua).
				{ key = "general.ledger", title = L["Kindness, lately"], half = 1, shows = NotAsking, items = {
					{ "general.ledgerOpen", widget = "headlink", head = true },
					{ "general.ledgerSummary", widget = "kindness" },
				} },
				-- The switches people use most, drawn again: each is on its own page too, and says
				-- the same there. The first four this character has (Home.OnShown).
				{ key = "general.on", title = L["What is on"], half = 2, aside = AllExtras, shows = NotAsking, items = {
					OnHome("general.modulesMyBuffs"), OnHome("click.thankEmote"), OnHome("general.modulesCombat"),
					OnHome("general.modulesServices"), OnHome("general.modulesAchievements"), OnHome("general.modulesPets"),
				} },
				-- The switch that hides every chat line, which people look for, then each on
				-- its own; and what of Manners is always on the screen.
				{ key = "general.minimap", title = L["Chat and minimap"], fold = true, roomy = true, half = 2, beside = true, shows = NotAsking,
					summary = function() return ns.db.profile.silentChat and L["My messages are hidden"] or L["Messages on"] end,
					reset = { "silentChat", "verbose", "loginLine", "minimap.hide", "chat.frame", "givenBox" }, items = {
					"general.silentChat",
					"general.verbose",
					"general.loginLine",
					-- And which chat window they go to (chat.frame).
					"general.chatFrame",
					"general.minimap",
					"general.givenBox",
				} },
				-- The goal of Achievements that is nearest, in a row; without them the
				-- next thing worth a look (WidgetsHome.lua, Home.Foot).
				{ key = "general.next", box = true, items = {
					{ "general.nextSteps", widget = "rank", standIn = true },
				} },
			},
		},

		-- The modules that are extras, a card each with its switch (WidgetsCards.lua). Under them what
		-- is alive in those that are on: each module brings its own part (Modules/Achievements/Goals.lua,
		-- Modules/Services/Options.lua).
		extras = {
			title = L["All extras"],
			heading = L["Extras"],
			blurb = L["Turn on what you use. The rest stays out of your way."],
			icon = ICONS.extras,
			whole = true,
			sections = {
				{ key = "extras.cards", items = {
					-- A hunter's pet is under Myself, with its switch.
					{ composite = "cards", again = true, ids = OwnClass() == "HUNTER" and { "general.modulesServices", "general.modulesAchievements" }
							or { "general.modulesServices", "general.modulesAchievements", "general.modulesPets" },
						pages = OwnClass() == "HUNTER" and { "services", "achievements" } or { "services", "achievements", "pet" },
						pictures = { "services", "achievements", "companion" },
						names = { L["Services"], L["Achievements"], L["My companion"] },
						most = 227, says = { L["Water, portals, summons."], L["Small goals for good manners."], L["Moments with your companion."] } },
				} },
			},
		},

		who = {
			title = L["Buffs I give"],
			blurb = L["Which buff you give, in what order, and when to give it again."],
			blurbNow = function()
				return ns.OptionsPage.HasClassBuffs() and L["Which buff you give, in what order, and when to give it again."]
					or L["What your class does for others beyond buffs, and how often Manners tries again."]
			end,
			icon = ICONS.who,
			sections = {
				-- Who the prompt is on right now: what a change here does is seen.
				{ key = "who.now", items = { "who.rightNow" } },
				-- What to cast, a list with icons, the order it is tried in, and the group's own casts.
				-- Who gets them is on People, your own buffs on My own buffs, and a
				-- hunter's pet on Pets.
				{ key = "who.cast", header = "who.buffsHeader", items = CastItems() },
				-- A paladin's blessing for each class, over the order it steps out
				-- of: it decides first, so it is read first. There only for a class
				-- whose rows show.
				{ key = "who.orderClass", title = L["A blessing for each class"], items = {
					"who.classNote",
					{ "who.classPick", match = "classBlessing" },
					{ "who.classBlessing", match = "classBlessing" },
					{ "who.classReset", buttons = true },
				} },
				-- The class's buffs as a list in the order they are tried, each with an
				-- arrow up and one down (the "order" composite, Widgets: five
				-- definitions drawn as one piece); for a class with two buffs or more
				-- and no spell pinned. A paladin's Blessing of Kings first sits on
				-- top of the list it reorders, so the two read together.
				{ key = "who.order", with = true, header = "who.orderHeader", items = {
					"who.kingsFirst",
					{ composite = "order", ids = {
						"who.orderNote", "who.orderPick", "who.orderUp", "who.orderDown", "who.orderReset",
					} },
				} },
				-- Somebody who already has it, and how early they are offered it again.
				{ key = "who.topUps", title = L["When they already have it"], items = {
					{ "when.whenBuffed", short = L["Then Manners will"] },
					{ "when.refreshUnder", indent = true },
					{ "when.refreshRaid", indent = true },
					"when.alwaysNote",
				} },
				-- HOME: what a class does for people beyond its buffs:
				-- resurrection and cures. Their switches go here, a row each
				-- with its own sub-options indented under it. (The courtesies
				-- on request are under People who ask me in chat, above.) Shut
				-- under a long list of buffs.
				{ key = "who.beyond", with = true, title = L["Resurrection and cures"], home = true, fold = ManyBuffs(), items = {
					-- Your resurrection for the group's dead (Resurrect.lua), and
					-- for a dead passer-by under it.
					"who.res",
					{ "who.resStrangers", indent = true },
				} },
				-- The fine print about buffs other people have given: Paladin's
				-- blessed, Fish Bowl, campsite. Shut, as it is rarely touched.
				{ key = "who.castFine", title = L["Other people's buffs"], fold = true, roomy = true, summary = Standing("Others"), items = FineItems() },
				{ key = "who.timing", title = L["Timing and retries"], fold = true, roomy = true, summary = Standing("Timing"), items = {
					"advanced.retryCooldown",
					"advanced.scanInterval",
				} },
			},
		},

		-- Who gets your buffs, who comes first, and who is left alone: the old
		-- Who to buff list, Who comes first and Who to skip, on one page.
		people = {
			title = L["People"],
			blurb = L["Who you buff, how you return a favour, and who is left alone."],
			-- Without My Buffs a class with nothing for others has what a right-click does here.
			blurbNow = function()
				return ns.OptionsPage.HasClassBuffs() and L["Who you buff, how you return a favour, and who is left alone."]
					or L["How long a right-click keeps something off the prompt."]
			end,
			icon = ICONS.people,
			sections = {
				-- Who gets it, a card each with its switch; under them who else is answered, and how
				-- long a right-click leaves somebody alone.
				{ key = "people.sources", title = function()
						return ns.OptionsPage.HasClassBuffs() and L["Who gets your buff"] or L["After a right-click"]
					end, items = {
					{ composite = "cards", ids = { "who.owed", "who.group", "who.strangers" },
						pictures = { "friend", "party", "passer" },
						names = { nil, nil, L["Passers-by"] },
						says = { L["You buff them back."], L["Whoever is missing your buff."], L["Players near me, not in my group."] } },
					"who.emptyWarning",
					"who.asked",
					-- What a class hands out to whoever asks (Courtesy.lua: a mage's
					-- water and portals, a warlock's healthstones and summons) is
					-- on Services.
					"advanced.skipSeconds",
					-- Your own buffs' two are here for Combat alone, whose cure for yourself a
					-- right-click skips too: My Buffs takes them to its own page
					-- (Modules/MyBuffs/Layout.lua).
					"advanced.ownSkipMinutes",
					"advanced.ownSkipChoices",
				} },
				-- Your group, and the casts that reach a whole party.
				{ key = "people.group", title = L["My party and raid"], under = "who.group", items = {
					-- The raid's own groups.
					{ "who.skipRaidGroups", pills = true },
					-- A shout cannot be aimed at a group: what the ticks do for it.
					{ "who.skipRaidGroupsNote", indent = true },
					-- HOME: sharing a group with other Manners users (who buffs
					-- whom when two of you are in it) goes here. The split with
					-- the others of your class in it (Share.lua); the model shows
					-- it only while My party and raid is on.
					{ "who.share", short = L["Split the group with others of my class"] },
					-- HOME: the group's pets (anything more about them goes here).
					"who.pets",
					-- That none is learned yet, or what is in the bags.
					{ "who.groupBuffsUse", state = function() return ns.OptionsPage.GroupState() end },
					{ "who.groupBuffsAtLeast", indent = true },
					{ "who.groupBuffsLowStock", indent = true },
					{ "who.groupBuffsRestNote", indent = true },
				} },
				-- Everything about passers-by, under the switch that offers them.
				{ key = "people.passers", title = L["Passers-by"], under = "who.strangers", items = {
					-- In the switch's place, for a class whose buffs never reach them;
					-- ahead of it, as a row between would be taken for theirs.
					{ "who.strangersNote", standIn = true },
					-- While passers-by are on and the game's nameplates are off.
					"who.strangersPlatesNote",
					{ "who.strangersShowPlates", mends = true },
					"who.proximity",
					"who.passersPicked",
					-- Their pets, under the switch it widens (issue 98)
					"who.strangerPets",
					-- What they cost in mana, under the switch that spends it.
					"who.lowRankPassers",
					"who.skipNearbyClasses",
				} },
				-- The finer points, a fold each that says how it stands (Options/Standing.lua).
				-- Who is left alone: by kind, then by name.
				{ key = "people.skip", title = L["Players to skip"], fold = true, summary = Standing("Skip"), items = {
					"who.skipFighting",
					{ "who.skipSameClass", short = L["Skip players of my class"] },
					"who.skipPvP",
					-- Who that switch holds back right now, under it.
					{ "diagnostics.pvpDiag", indent = true },
					-- Nobody whose buffs the game hides.
					"when.verifiedOnly",
					"who.skipGuilds",
					"who.skipMuted",
					"who.requireInRange",
					"who.minLevel",
					"who.minLevelNote",
					{ "who.skipHigherPassers", needs = { "who.strangers" } },
					{ "who.higherPassersBy", indent = true },
					-- Out in the world none of them.
					{ "who.restingOnly", needs = { "who.strangers" }, short = L["Skip passers-by outside cities and inns"] },
				} },
				{ key = "people.never", title = L["Never buff these people"], fold = true, summary = Standing("Never"), items = {
					-- One list with a remove button per name, built from five
					-- model entries (Widgets.lua).
					{ composite = "never", ids = {
						"who.neverNote", "who.neverPick", "who.neverRemove", "who.neverAdd", "who.neverClear",
					} },
					"who.neverPaste",
				} },
				-- The fine print of People who buff me: what counts as a favour, how long it is kept.
				{ key = "people.favours", title = L["Returning favours"], under = "who.owed", fold = true, summary = Standing("Favours"), items = {
					-- What counts, then how long it is kept.
					"advanced.owedClassBuffsOnly",
					-- A favour from somebody who already has your buff.
					"advanced.repayCovered",
					"advanced.reciprocateWindow",
					"advanced.reachableOnly",
					{ "advanced.graceSeconds", indent = true },
					"advanced.keepDebts",
				} },
				{ key = "people.first", header = "who.firstHeader", fold = true, summary = Standing("First"), items = {
					"who.target",
					"who.friends",
					"who.readyCheck",
					"who.revived",
					"who.selfFirst",
				} },
			},
			-- The few of the simple view stand on one page.
		},

		-- Where and when Manners offers nothing: the place rules, a battleground
		-- beside them, what you are busy with, and low mana. Four short cards and a
		-- row, read in one go. What only says nothing or
		-- thanks nobody in a place is on Words and emotes, and your own buffs'
		-- places are on My own buffs, each with the switch it goes with.
		quiet = {
			title = L["When I hold back"],
			blurb = L["Where and when Manners offers nothing. To pause it for a while, use Snooze at the top."],
			icon = ICONS.quiet,
			sections = {
				-- Who the prompt is on right now, or what holds everybody back.
				{ key = "quiet.now", items = { "when.rightNowPlaces" } },
				-- The place rules lead: they hold back everybody, so they are not
				-- items of the list of people on People. Cities and inns, cities
				-- only or inns only.
				-- HOME: a place where nothing is offered goes here. A battleground has a
				-- switch of its own (Battle.lua), which decides there alone: beside the
				-- dungeon one, never under it.
				{ key = "quiet.towns", title = L["Places"], home = true, items = {
					{ composite = "cards", ids = { "who.quietInTowns", "who.quietInInstances", "when.battleTeam" },
						pictures = { "towns", "dungeons", "battle" },
						names = { L["Cities and inns"], L["Dungeons and raids"], L["Battlegrounds and arenas"] },
						says = { L["Nothing is offered there."], L["Nothing is offered there."], L["Nothing is offered there."] } },
					{ "who.quietInTownsWhere", needs = { "who.quietInTowns" } },
					-- For all of them, there while one holds back.
					{ "who.quietTargets", needs = { "who.quietInTowns", "who.quietInInstances", "when.battleTeam" } },
					-- Only the short buffs, where the rule above holds everything.
					"who.quietShortInTowns",
					{ "who.quietShortMinutes", indent = true },
				} },
				{ key = "quiet.busy", title = L["While I'm busy"], items = {
					-- In a fight's own switch, drawn here too on purpose.
					{ "when.hideInFight", twin = true, big = true, icon = GAME .. "Ability_DualWield", short = L["In a fight"], says = L["The prompt goes away."] },
					{ "when.hideMounted", big = true, icon = GAME .. "Ability_Mount_RidingHorse", short = L["Mounted"], says = L["The prompt goes away."] },
					{ "when.hideFishing", big = true, icon = GAME .. "Trade_Fishing", short = L["Fishing"], says = L["The prompt goes away."] },
					{ "when.hideCrafting", big = true, icon = GAME .. "INV_Misc_Gear_01", short = L["Crafting"], says = L["The prompt goes away."] },
				} },
				{ key = "quiet.mana", with = true, title = L["Low on mana"],
					off = { picture = "manalow", says = L["Below the share you set, your mana is kept for your own spells and nothing is offered."],
						when = function() return (tonumber(ns.db.profile.filters.manaFloor) or 0) <= 0 end }, items = {
					"when.manaFloor",
					-- What it still offers below it: favours and requests, your
					-- own buff only, or nothing.
					{ "when.manaFloorKeeps", indent = true },
					"when.manaNote",
				} },
			},
		},

		click = {
			title = L["Words and emotes"],
			blurb = L["What you say when somebody buffs you, and when you buff them."],
			icon = ICONS.click,
			sections = {
				-- The page is its two moments, side by side: each its cards, whose bubbles are the
				-- emote and the lines in use, and under them its own rows.
				{ key = "click.thanks", title = L["When somebody buffs you"], items = {
					{ composite = "cards", ids = { "click.thankEmote", "click.thankWhisper" }, pictures = { "speech", "speech" }, most = 248,
						names = { L["An emote"], L["A whisper"] }, says = { L["Everybody near."], L["If I can't buff back."] } },
					{ "click.thankEmoteToken", needs = EMOTE },
					-- Others to pick from, beside the one picked.
					{ "click.thankEmoteMore", needs = EMOTE, short = L["Others, picked at random"] },
					{ "click.thankOdd", needs = EMOTE },
					-- The press, the pause and the nobody-could-name rule hold for
					-- the emote and the whisper alike: there while either is on.
					-- Every thank waits for a press of the prompt (ThankPress.lua).
					{ "click.thankAsk", needs = THANKS },
					{ "click.thankDelay", needs = THANKS },
					-- A thank for somebody nobody could name, the emote's or the whisper's.
					{ "click.thankUnseen", needs = THANKS },
					{ "click.unseenNote", indent = true },
					-- Thanks while grouped, the party and raid rules in one choice;
					-- a battleground has its own (Battle.lua).
					{ "click.thankGrouped", needs = THANKS },
					{ "click.battleThank", needs = THANKS },
					-- {name} as the first word, for a class that says no line with a
					-- buff: the whispered thank-you's and an ask's.
					{ "click.thankFirstName", needs = { "click.thankWhisper", "who.ask" } },
					{ "click.thankNameWho", needs = { "click.thankWhisper" } },
					{ "click.thankOwn", needs = { "click.thankWhisper" }, lines = { 2, 6 } },
				} },
				{ key = "click.line", title = L["When you buff somebody"], off = { says = L["Nothing is said when you buff somebody."] }, items = {
					{ "click.enabled", head = true },
					-- Out loud, with the way it is said, or whispered (WidgetsSpeech.lua).
					{ composite = "voice", ids = { "click.channel" }, waits = "click.enabled" },
					-- While speaking with friendly nameplates off (Speech.lua).
					"click.platesNote",
					{ "click.showPlates", mends = true },
					{ "click.preset", placeholder = L["Your lines"] },
					{ "click.onlyWhenReturning", needs = LINE },
					"click.lineEvery",
					-- Where it is not said, or is said after all: the party and raid
					-- rules in one choice, as the thanks have them.
					{ "click.lineGrouped", needs = LINE },
					{ "when.battleSpeak", needs = LINE },
					-- {name} as the first word, in the line, the whispered thank-you
					-- and an ask alike.
					{ "click.firstNameOnly", needs = { "click.enabled", "click.thankWhisper", "who.ask" } },
					{ "click.nameWho", needs = { "click.enabled", "click.thankWhisper" } },
				} },
				-- The last of its rows: a fold, whose settings take the page's width.
				{ key = "click.lines", title = L["My own words"], fold = true, asRow = true, summary = Standing("Words"), items = {
					"click.buffTags",
					"click.phrasesHelp",
					"click.inCharacterNote",
					-- Beside the words they are about, above the long box.
					{ "click.roll", buttons = true },
					{ "click.leaveOutLast", buttons = true },
					{ "click.backToInCharacter", buttons = true },
					-- In character lines left out (speech.leftOut), while that is the set.
					{ "click.leftOut", lines = { 2, 4 } },
					{ "click.phrases", lines = { 8, 26 } },
					-- Your own lines among the In character ones, while that is the set.
					"click.mixedLines",
					-- How often they are said.
					{ "click.mixedShare", indent = true },
					"click.limits",
				} },
				-- HOME: asking for a buff (what you want from other people, and
				-- how it is asked) goes here: it is about you, not about the
				-- people you buff.
				-- Asking, not only giving (Ask.lua): the switch, how the ask is said,
				-- gone while it is off, and the one-minute ask that works with it off
				-- too. Every class's, a rogue's included.
				{ key = "click.asking", title = L["Asking for a buff"], home = true, items = {
					{ composite = "cards", across = true, ids = { "who.ask" }, pictures = { "asking" }, most = 279,
						says = { L["Asks somebody near you for a buff you are missing."] } },
					{ "who.askNow", buttons = true, short = L["Ask now"] },
					{ "who.askChannel", indent = true },
					{ "who.askLine", indent = true },
					-- While In character speaks in its place.
					{ "who.askLineNote", indent = true },
					-- The order a paladin's blessings are asked for, as the buff
					-- order is drawn (the "order" composite), a paladin's icons.
					{ composite = "order", class = "PALADIN", indent = true, ids = {
						"who.askOrderNote", "who.askOrderPick", "who.askOrderUp", "who.askOrderDown",
						"who.askOrderReset",
					} },
					{ "who.askOwn", indent = true },
					{ "who.askRest", indent = true },
					{ "who.askTargetNow", indent = true },
					{ "who.askMinLevel", indent = true },
					{ "who.askInTowns", indent = true },
				} },
			},
		},

		-- Everything that changes when a fight starts, together: what the
		-- prompt does, and the buttons that are there for the fight. The core's
		-- controls for it are all that is on the page until Manners: Combat
		-- is loaded; its layout (Modules/Combat/Options.lua) takes the page over.
		combat = {
			title = L["In a fight"],
			blurb = L["What the prompt does once a fight starts, and the buttons that come up when you need them."],
			icon = ICONS.combat,
			sections = {
				ModuleLead("combat"),
				{ key = "combat.buttons", title = L["Fight buttons"], items = {
					-- A Forsaken's Will of the Forsaken (Modules/Combat/BreakFree.lua).
					{ "appearance.breakFree", short = L["Will of the Forsaken when I am feared"] },
					{ "appearance.breakFreeKey", indent = true },
					"appearance.mendInFight",
					{ "appearance.mendInFightKey", indent = true },
					"appearance.fightButtons",
					{ "appearance.cureFight", short = L["My cure, while somebody needs it"] },
					{ "appearance.cureFightKey", indent = true },
					{ "appearance.cureFightPromptKey", indent = true },
					{ "appearance.cureFightEach", indent = true },
					{ "appearance.cureFightPeople", indent = true },
					{ "appearance.cureFightKey2", indent = true },
					{ "appearance.cureFightPlain", indent = true },
					{ "appearance.cureFightShift", indent = true },
					{ "appearance.cureFightCtrl", indent = true },
					"appearance.reactiveWards",
				} },
				{ key = "combat.rota", with = true, title = L["The buff prompt in a fight"], items = {
					{ "appearance.fightRota", short = L["Each press buffs the next in line"] },
					"appearance.hideInFight",
					-- What the prompt's key casts in a fight (Combat module).
					"appearance.fightKeySpell",
					{ "appearance.fightKeyWho", indent = true },
					{ "appearance.fightKeyShift", indent = true },
					{ "appearance.fightKeyShiftWho", indent = true },
					{ "appearance.fightKeyCtrl", indent = true },
					{ "appearance.fightKeyCtrlWho", indent = true },
				} },
			},
		},

		self = {
			title = L["My own buffs"],
			blurb = L["Reminders for your own buffs, weapon oils, food, flasks and scrolls."],
			icon = ICONS.self,
			sections = {
				ModuleLead("self"),
			},
		},

		services = {
			title = L["Services"],
			blurb = L["What your class can do for people who ask. Nothing happens until you press the prompt."],
			icon = ICONS.services,
			sections = {
				ModuleLead("services"),
			},
		},

		-- HOME: companion pets (the journal's reminder and the moments with one) go
		-- on Pets, with a hunter's own pet.
		pet = {
			title = ns.OptionsPage.PetsName(),
			blurb = L["Looking after your pet, and the moments you share with it."],
			icon = ICONS.pet,
			sections = {
				ModuleLead("pet"),
			},
		},

		achievements = {
			title = L["Achievements"],
			blurb = L["Quiet rewards for good manners: returning favours, helping passers-by, answering and thanking."],
			icon = ICONS.achievements,
			sections = {
				ModuleLead("achievements"),
			},
		},

		appearance = {
			-- The cloth over it holds a sample of the prompt in the look worn, with Show a sample and
			-- Move (WidgetsStage.lua); the line under the name says which look that is.
			stage = true,
			title = L["Prompt look"],
			blurb = L["Pick a look, then adjust it. The preview shows every change."],
			blurbNow = function() return ns.WindowStage.Line() end,
			icon = ICONS.appearance,
			sections = {
				-- The step most players skip, and then can only click the prompt: what a
				-- press does and where it stands first (No key yet, or the key), then the box
				-- that sets it, its chip for a look that draws one, and what becomes of your target.
				{ key = "appearance.key", title = L["Key"], items = {
					"general.howItWorks",
					"general.bindStatus",
					"general.bindKey",
					{ "general.makeMacro", buttons = true },
					{ "general.openBindings", buttons = true },
					"appearance.keycap",
					"advanced.restoreTarget",
					-- A warrior's: the switch is hidden, the note says why.
					{ "advanced.noTargetNote", standIn = true },
					-- The line that says how to set a key, while there is none.
					"general.keyReminder",
				} },
				-- Every look at once: the one worn now, then shelf by shelf (WidgetsTheme.lua, `dense`),
				-- one tried on the sample and the prompt under the pointer.
				{ key = "appearance.themes", title = L["Look"], items = {
					{ "appearance.style", widget = "themes", dense = true },
				} },
				-- What goes for whichever look is worn (the old drawings and their line only for a look
				-- that has them, the gryphons under them only for Glass's).
				{ key = "appearance.about", title = L["About the looks"], fold = true, summary = PromptSays("Looks"), items = {
					"appearance.classLook",
					"appearance.peekOnChange",
					{ "appearance.classicArt", short = L["The old drawings"] },
					{ "appearance.classicArtNote", indent = true },
					{ "appearance.gryphons", indent = true },
				} },
				-- Colour: the marker's colours by reason and what they are now, then
				-- the panel's.
				{ key = "appearance.colour", title = L["The colours"], fold = true, summary = PromptSays("Colours"), items = {
					"appearance.accentByReason",
					-- With Colour marker, whatever else shows: Marker colour
					-- follows on a row of its own while Colour marker by
					-- reason is off.
					"appearance.reasonPalette",
					"appearance.accentMode",
					"appearance.accentColor",
					"appearance.accentDead",
					"appearance.bgColor",
					{ "appearance.legend", widget = "legend" },
				} },
				-- Text and words: the writing, then what it says.
				{ key = "appearance.text", header = "appearance.textHeader", fold = true, summary = PromptSays("Text"), items = {
					"appearance.font",
					"appearance.fontSize",
					"appearance.fontColor",
					"appearance.classColor",
					"appearance.textShadow",
					"appearance.showSub",
					{ "appearance.showGuild", indent = true },
				} },
				-- The reason boxes two to a row, in queue order: one run of
				-- pairs, so a hunter's two still share a row.
				{ key = "appearance.wording", header = "advanced.wordingHeader", fold = true, items = {
					"advanced.formatHelp",
					"advanced.format",
					"advanced.reasonTarget",
					"advanced.reasonOwed",
					"advanced.reasonAsked",
					"advanced.reasonSelf",
					"advanced.reasonGroup",
					"advanced.reasonNearby",
					"advanced.reasonRefresh",
					"advanced.reasonUnknown",
				} },
				-- Icon and key. The model's header reads "Icon and waiting list", for
				-- the old dialog; the waiting list has its own section below.
				{ key = "appearance.icon", title = L["Icon"], fold = true, items = {
					-- Everything Show spell icon governs stands straight under it,
					-- with no row further out between: such a row would be taken
					-- for their switch, and they would stay drawn with the icon
					-- off. The round icon is greyed, with why, where the look rounds
					-- its icon itself (notes).
					"appearance.showIcon",
					{ "appearance.iconSize", indent = true },
					{ "appearance.iconSizeCapped", indent = true },
					{ "appearance.roundIcon", indent = true },
					{ "appearance.iconFrame", indent = true },
					{ "appearance.showCooldown", indent = true },
				} },
				-- Where: the ready-made places, the same on a small map, and the numbers. Move is
				-- on the cloth, in view all the time, so it is not drawn here again (see unplaced).
				{ key = "appearance.where", title = L["On your screen"], fold = true, summary = PromptSays("Where"), items = {
					"appearance.posPreset",
					{ "appearance.screenMap", widget = "placemap" },
					{ "advanced.x", widget = "number" },
					{ "advanced.y", widget = "number" },
					"appearance.moveInEditMode",
				} },
				-- The consumables button goes by another setting of its own.
				{ key = "appearance.size", title = L["Size"], fold = true, summary = PromptSays("Size"), items = {
					"appearance.scale",
					"appearance.alpha",
					"appearance.width",
					"appearance.height",
					"appearance.suppliesSize",
				} },
				-- Alerts: the flash, the sound, and a way to try them on the sample.
				{ key = "appearance.attention", title = L["Alerts"], fold = true, summary = PromptSays("Alerts"), items = {
					"appearance.flashStyle",
					"appearance.effects",
					"appearance.soundEnabled",
					{ "appearance.soundFile", indent = true },
					{ "appearance.soundOwedOnly", indent = true },
					"appearance.noSound",
					{ "appearance.tryAlert", buttons = true },
				} },
				-- The names waiting after the first, out of the icon's fold: the
				-- clickable list is a feature people look for, not a fine-tune.
				{ key = "appearance.queue", title = L["Waiting list"], fold = true, items = {
					"appearance.showCount",
					"appearance.showQueue",
					{ "appearance.queueRows", indent = true },
					{ "appearance.clickRows", indent = true },
				} },
				-- Set once, if ever.
				{ key = "appearance.hover", header = "appearance.tooltipHeader", fold = true, summary = ChoiceOf("appearance.tooltip"), items = {
					"appearance.tooltip",
					"appearance.tooltipPosition",
				} },
			},
		},

		profiles = {
			title = L["Profiles"],
			blurb = L["Share settings between characters, or switch them by where you are."],
			-- Which one this character is on, and what a profile is.
			blurbNow = function()
				local now = ns.Profiles and ns.Profiles.Current()
				if not now then return L["Share settings between characters, or switch them by where you are."] end
				return L["This character is on %s."]:format("|cfffff5e4" .. now .. "|r") .. " " .. L["Every page shows and changes the profile in use."]
			end,
			icon = ICONS.profiles,
			sections = {
				-- Every profile a card, who is on it with it (WidgetsProfiles.lua): pick, then act. What
				-- was done last, with Undo beside it; the buttons that act on the picked one in a row,
				-- the name Duplicate and Rename take, and what wakes the greyed ones under them.
				{ key = "profiles.pick", title = L["Pick a profile"], items = {
					{ "profiles.choose", widget = "profiles" },
					{ "profiles.undoNote", buttons = true },
					{ "profiles.undo", buttons = true },
					{ "profiles.use", buttons = true },
					{ "profiles.copyfrom", buttons = true },
					{ "profiles.delete", buttons = true },
					"profiles.name",
					{ "profiles.duplicate", buttons = true },
					{ "profiles.rename", buttons = true },
					{ "general.ownProfile", buttons = true },
					"profiles.pickNote",
				} },
				-- A new profile from the defaults, where a new character starts,
				-- and the profile in use back to the defaults.
				{ key = "profiles.start", with = true, title = L["Start afresh"], items = {
					"profiles.new",
					{ "profiles.create", buttons = true },
					"profiles.newCharacters",
					-- What cannot be undone, apart from the rest.
					{ "profiles.resetProfile", danger = true },
				} },
				-- Switching profile by where you are (AutoProfile.lua). The
				-- master switch, and under it a dropdown a situation and the
				-- chat line's tick, gone while it is off.
				{ key = "profiles.auto", header = "profiles.autoHeader",
					off = { picture = "places", says = L["Switches when you arrive somewhere, after any fight. A profile you pick yourself stays until you go somewhere else."] }, items = {
					{ "profiles.autoEnabled", head = true },
					{ "profiles.auto_world", indent = true, match = "auto" },
					{ "profiles.auto_dungeon", indent = true, match = "auto" },
					{ "profiles.auto_raid", indent = true, match = "auto" },
					{ "profiles.auto_battle", indent = true, match = "auto" },
					{ "profiles.autoSay", indent = true },
					-- When a switch happens, in one line.
					"profiles.switchNote",
				} },
				{ key = "profiles.share", header = "profiles.shareHeader", items = {
					"profiles.shareNote",
					"profiles.shareCopy",
					"profiles.shareText",
					-- Where a paste goes: over the profile in use, or into a new
					-- one named under it (AutoProfile.lua).
					"profiles.pasteInto",
					{ "profiles.pasteName", indent = true },
					"profiles.sharePaste",
				} },
			},
		},

		diagnostics = {
			title = L["Diagnostics"],
			blurb = L["Is Manners working right now, and what to send when something breaks."],
			-- The verdict, and the candle behind the page's name, lit while all is well.
			blurbNow = function()
				local S = ns.OptionsPage.DiagState()
				local head, line = S.head or "", S.line or ""
				-- (Not said twice where the line opens with it.)
				if line:sub(1, #head) ~= head then line = ("|cfffff5e4%s.|r %s"):format(head, line) end
				return line .. (S.note and " " .. S.note or "")
			end,
			candle = function() return ns.OptionsPage.DiagState().stop == 0 end,
			caption = L["More"],
			icon = ICONS.diagnostics,
			sections = {
				-- The five things a prompt needs, and beside them the two steps to report a bug
				-- (WidgetsDiag.lua). What holds the prompt back, Mark this moment with its key and
				-- Report a bug are their controls.
				{ key = "diagnostics.now", title = L["What the prompt needs"], items = {
					{ composite = "diagchecks", shownByNotes = true, ids = { "diagnostics.holdDiag" } },
				} },
				{ key = "diagnostics.errors", with = true, title = function()
					local n = #ns.errors
					return n > 0 and (L["Errors"] .. " " .. n) or L["Errors"]
				end, items = {
					-- Keep the tab while there is nothing, or something, to say.
					{ "diagnostics.errorList", widget = "diagerrors", standIn = true },
					{ "diagnostics.noErrors", widget = "diagclean", standIn = true },
					{ "diagnostics.allErrors", buttons = true },
				} },
				{ key = "diagnostics.help", with = true, title = L["Something went wrong?"], breaks = true, items = {
					{ composite = "diaghelp", ids = { "diagnostics.markKey", "diagnostics.markNow", "diagnostics.reportBug" } },
				} },
				-- The report: a full check-up or the short summary, in one box.
				{ key = "diagnostics.report", title = L["The report"], items = {
					{ composite = "diagseg", ids = { "diagnostics.fullReport", "diagnostics.copyReport" } },
					"diagnostics.report",
					"diagnostics.reportHint",
				} },
				-- What Manners sees: the client in a line, a table of every buff
				-- (what it knows of each, how long it lasts, when a top-up is due),
				-- and how far a passer-by can be.
				{ key = "diagnostics.see", title = L["What Manners sees"], fold = true,
					summary = function() return Facts(3), Facts(1) end, items = {
					-- Notes keep the part for a class with nothing to give.
					{ "diagnostics.facts", widget = "diagfacts", standIn = true },
					{ "diagnostics.noDiag", standIn = true },
					{ composite = "diagbuffs", shownByNotes = true, ids = { "diagnostics.diag", "diagnostics.leadDiag" } },
					{ "diagnostics.proximityDiag", widget = "diagruler" },
				} },
				-- The guided setup, and what /manners welcome says, again; and What's new (Options/Start.lua, News):
				-- the newest release's notes in short, each under a head a size up
				-- (`lead`).
				{ key = "diagnostics.support", title = L["Release notes and support"], fold = true,
					summary = function() return L["Version %s"]:format(tostring(ns.BUILD)) end, items = {
					{ "general.setupAgain", buttons = true },
					{ "general.welcomeAgain", buttons = true },
					{ "general.newsHead1", lead = 8 }, "general.newsNote1",
					{ "general.newsHead2", lead = 3 }, "general.newsNote2",
					{ "general.newsHead3", lead = 3 }, "general.newsNote3",
					{ "general.newsHead4", lead = 3 }, "general.newsNote4",
					{ "general.newsHead5", lead = 3 }, "general.newsNote5",
					{ "general.newsHead6", lead = 3 }, "general.newsNote6",
					{ "general.newsHead7", lead = 3 }, "general.newsNote7",
					{ "general.newsHead8", lead = 3 }, "general.newsNote8",
					{ "general.newsHead9", lead = 3 }, "general.newsNote9",
					{ "general.newsHead10", lead = 3 }, "general.newsNote10",
					{ "general.newsHead11", lead = 3 }, "general.newsNote11",
					{ "general.newsHead12", lead = 3 }, "general.newsNote12",
					{ "general.newsHead13", lead = 3 }, "general.newsNote13",
					{ "general.newsHead14", lead = 3 }, "general.newsNote14",
					{ "general.newsHead15", lead = 3 }, "general.newsNote15",
					{ "general.newsHead16", lead = 3 }, "general.newsNote16",
					"general.newsMore",
				} },
				{ key = "diagnostics.tools", title = L["Tools"], fold = true,
					summary = function() return L["Checks, and who makes Manners"] end, items = {
					-- Who makes Manners, its version and where it is on the web.
					{ composite = "about", shownByNotes = true, ids = { "diagnostics.aboutNote", "diagnostics.buildNote" } },
					{ "diagnostics.launchCheck", buttons = true },
					"diagnostics.selftest",
					"diagnostics.debugClicks",
				} },
			},
		},
	},

	-- The simple view's short list, the essentials a player asked for ("maybe
	-- a tenth of the options"): Manners on or off, the snooze and Move the
	-- prompt (the header's, always drawn), the key, the buff to cast, who to
	-- buff, the never-offer list, quiet in cities and instances, a few of the
	-- look, the /thank and the voice, and Report a bug. No page is drawn whole.
	-- Every buff's own switch (who.offer_*) is added under the table.
	simple = {
		pages = {},
		items = {
			-- Home: a new profile's two questions, the key, the modules' chooser,
			-- the buffs held back and the ledger.
			["general.modulesWelcome"] = true, ["general.modulesWelcomeDone"] = true, ["general.modulesReload"] = true,
			["general.modulesPendingNote"] = true,
			["who.heldRetry"] = true, ["general.startAsk"] = true,
			["general.nextSteps"] = true, ["general.setupAgain"] = true, ["general.setupHelp"] = true,
			["general.ledgerSummary"] = true, ["general.ledgerOpen"] = true,
			["general.noBuffs"] = true,
			["general.promptNow"] = true, ["general.nextNote"] = true, ["general.previewStart"] = true, ["general.moveToggle"] = true,
			["general.firstWho"] = true, ["general.firstVoice"] = true,
			["general.firstWhoNote"] = true, ["general.firstVoiceNote"] = true,
			["general.firstDone"] = true, ["general.firstSkip"] = true,
			["general.bindStatus"] = true, ["general.bindKey"] = true,
			["general.makeMacro"] = true, ["general.openBindings"] = true,
			-- The plates a fresh install needs, the reminder's own switch, and the
			-- chat lines people look for when they annoy them.
			["general.startPlatesNote"] = true, ["general.startShowPlates"] = true,
			["general.keyReminder"] = true,
			["general.minimap"] = true, ["general.loginLine"] = true, ["general.silentChat"] = true, ["general.verbose"] = true,
			-- A character of its own settings, and the prompt out of a fight's way.
			["profiles.choose"] = true, ["profiles.use"] = true, ["general.ownProfile"] = true,
			["appearance.keyStatus"] = true, ["appearance.keyOpen"] = true,
			["appearance.hideInFight"] = true,
			-- People and Buffs I give: who gets it and which buff.
			["who.emptyWarning"] = true,
			["who.owed"] = true, ["who.group"] = true, ["who.strangers"] = true,
			["who.strangersPlatesNote"] = true, ["who.strangersShowPlates"] = true, ["who.strangersNote"] = true,
			["who.rightNow"] = true, ["who.choice"] = true, ["who.autoNote"] = true, ["who.pinNote"] = true,
			-- Myself.
			["who.self"] = true,
			-- The never-offer list.
			["who.neverNote"] = true, ["who.neverPick"] = true, ["who.neverRemove"] = true, ["who.neverAdd"] = true, ["who.neverClear"] = true,
			-- Somebody who already has it: skipped, topped up or always offered.
			["when.whenBuffed"] = true, ["when.refreshUnder"] = true, ["when.alwaysNote"] = true,
			-- Where and when nothing is offered, the everyday ones.
			["when.rightNowPlaces"] = true, ["who.quietInTowns"] = true, ["who.quietInInstances"] = true,
			["when.battleTeam"] = true, ["when.hideMounted"] = true, ["when.hideInFight"] = true,
			-- The thanks, the line, asking and the voice: each one's own switch.
			["click.thankEmote"] = true, ["click.channel"] = true, ["click.preset"] = true,
			["click.thankWhisper"] = true, ["click.enabled"] = true, ["who.ask"] = true, ["who.askNow"] = true,
			-- The look, a few.
			["appearance.style"] = true, ["appearance.classLook"] = true,
			["appearance.move"] = true, ["appearance.posPreset"] = true, ["appearance.scale"] = true,
			-- Report a bug, and the check-up a player is asked for, with its box: a
			-- press on it must not turn the simple view off.
			["diagnostics.holdDiag"] = true, ["diagnostics.reportBug"] = true, ["diagnostics.fullReport"] = true,
			["diagnostics.report"] = true, ["diagnostics.reportHint"] = true,
			-- Whose addon it is, its version and its links.
			["diagnostics.aboutNote"] = true, ["diagnostics.buildNote"] = true,
		},
	},

	-- The sections that run the page's whole width when it has columns: what
	-- a page opens with, read before the columns under it.
	spans = {
		-- The painted cards, a row of pictures.
		["people.sources"] = true, ["extras.cards"] = true, ["extras.offer"] = true, ["quiet.towns"] = true, ["quiet.busy"] = true,
		-- What sets the switches in the cards under it, or stands for the whole page.
		["click.asking"] = true, ["profiles.pick"] = true, ["services.module"] = true,
		["general.firstRun"] = true, ["general.firstSays"] = true, ["general.firstKey"] = true, ["general.next"] = true,
		["general.lead"] = true,
		["general.moduleChooser"] = true,
		["who.now"] = true, ["quiet.now"] = true,
		-- A module's own controls lead its page across the whole width.
		["self.switch"] = true, ["combat.switch"] = true, ["services.switch"] = true,
		["pet.switch"] = true, ["achievements.switch"] = true,
		-- Look's gallery, so a window dragged wide has three cards to a row
		-- over the columns of settings.
		["appearance.themes"] = true,
	},

	-- How a note is drawn when not in the label colour: grey (a colour code
	-- in its text still wins), or grey in a block inset from the page. Kept
	-- apart from the items, which say where a row goes rather than how it
	-- looks.
	notes = {
		-- Something keeps Manners from working as it is set: the game's warning sign, and the
		-- button that mends it at the end of the words (the next item's `mends`).
		["who.emptyWarning"] = { warn = true },
		["who.strangersPlatesNote"] = { warn = true }, ["general.startPlatesNote"] = { warn = true },
		["click.platesNote"] = { warn = true }, ["general.modulesPendingNote"] = { warn = true },
		["general.firstWhoNote"] = { hint = true }, ["general.firstVoiceNote"] = { hint = true },
		["general.newsMore"] = { hint = true },
		["general.modulesCombatHelp"] = { hint = true },
		["general.modulesAchievementsHelp"] = { hint = true },
		["general.modulesPetsHelp"] = { hint = true },
		["general.modulesMyBuffsHelp"] = { hint = true },
		["general.modulesServicesHelp"] = { hint = true },
		["who.autoNote"] = { hint = true },
		["diagnostics.ownDiag"] = { hint = true },
		["diagnostics.pvpDiag"] = { hint = true },
		["diagnostics.leadDiag"] = { hint = true },
		["diagnostics.reportHint"] = { hint = true },
		["when.selfLeadNote"] = { hint = true },
		["who.askLineNote"] = { hint = true },
		["who.minLevelNote"] = { hint = true },
		-- Why a button is greyed, under the row of them.
		["profiles.pickNote"] = { hint = true },
		["profiles.switchNote"] = { hint = true },
		-- What Earlier art does, under it.
		["appearance.classicArtNote"] = { hint = true },
	},

	-- What a control's tooltip adds, after a second of hover (Widgets.lua,
	-- TipParagraphs): a sentence, or { when =, what =, on =, off = }, in place
	-- of its desc. Never the label again, and nothing the page already shows.
	-- A module adds its own (Modules/Pets/Options.lua).
	tips = {
		["who.group"] = L["Members of your party or raid who are missing a buff you can give, within reach of the spell."],
		["click.enabled"] = L["One line from the set you choose below, said as the spell goes out. Thank-yous and asking for a buff have switches of their own."],
		["appearance.showCount"] = L["A small number on the prompt: how many more are waiting behind the one shown."],
		["appearance.showQueue"] = L["The next few people under the prompt, each with why they are offered."],
		["appearance.classColor"] = L["Names on the prompt and its list in their class's colour, as the game's raid frames show them."],
		["appearance.showIcon"] = L["Off: only the words show; a press still casts the spell."],
		["appearance.font"] = L["Every font the game has for your client's language, and any font another addon adds to the shared list."],
	},

	-- Why a control is greyed out, drawn under it in grey while it is, and in
	-- its tooltip (Widgets.lua, W.OffNote): for a control greyed by a switch
	-- that is not the one right above it. A function is asked at paint time,
	-- and names the other switch as its own label reads now.
	offNotes = {
		-- A loaded module is turned off or back on after the fight (Modules.lua,
		-- CanToggleModule): its secure frames are not touched in one.
		-- One that is not installed says so in its state, under the switch.
		["general.modulesCombat"] = ModuleOffNote("combat"),
		["general.modulesMyBuffs"] = ModuleOffNote("mybuffs"),
		["general.modulesServices"] = ModuleOffNote("services"),
		["general.modulesPets"] = ModuleOffNote("pets"),
		["general.modulesAchievements"] = ModuleOffNote("achievements"),
		["general.modulesCombatCancel"] = L["Available after the fight."],
		["general.modulesMyBuffsCancel"] = L["Available after the fight."],
		["general.modulesServicesCancel"] = L["Available after the fight."],
		["general.modulesPetsCancel"] = L["Available after the fight."],
		["general.modulesAchievementsCancel"] = L["Available after the fight."],
		["general.modulesCombatReload"] = L["Available after the fight."],
		["general.modulesMyBuffsReload"] = L["Available after the fight."],
		["general.modulesServicesReload"] = L["Available after the fight."],
		["general.modulesPetsReload"] = L["Available after the fight."],
		["general.modulesAchievementsReload"] = L["Available after the fight."],
		["general.modulesReload"] = L["Available after the fight."],
		-- Move is refused in a fight (the prompt is secure); the combat cards'
		-- own Move also waits for an action to be on. Home's Move says it in
		-- the line beside it (Page.NextLine).
		["appearance.move"] = L["Available after the fight."],
		["who.ownApartMove"] = L["Available after the fight."],
		["appearance.combatActionMove"] = function()
			if InCombatLockdown() then return L["Available after the fight."] end
			return ns.OptionsPage.NoCardToMove and ns.OptionsPage.NoCardToMove() or nil
		end,
		["general.verbose"] = function() return L["Off while %s is on."]:format(NameOf("general.silentChat")) end,
		["who.restingOnly"] = function()
			-- Passers-by off takes the row away with its switch.
			if ns.OptionsPage.TownsQuiet() then
				return L["Off while %s is on (%s)."]:format(NameOf("who.quietInTowns"), ns.OptionsPage.TabOf("who.quietInTowns") or "")
			end
			return nil
		end,
		-- Where my own reminders come up, greyed with the reminders.
		["who.ownCities"] = function() return L["Turn on %s first"]:format(NameOf("who.self")) end,
		["who.ownDungeons"] = function() return L["Turn on %s first"]:format(NameOf("who.self")) end,
		-- Reminders kept for a fight in a dungeon want the shout on the prompt there.
		["who.shoutOffFight"] = function()
			if ns.db.profile.buff.shoutCombatInstances ~= true then return nil end
			return L["Off while %s is on."]:format(NameOf("who.shoutCombatInstances"))
		end,
		["general.loginLine"] = function() return L["Off while %s is on."]:format(NameOf("general.silentChat")) end,
		-- The reagent lines are chat lines too (GroupBuffs.lua): greyed with the
		-- switch that hides them, and only then is this the reason.
		["who.groupBuffsLowStock"] = function()
			local p = ns.db.profile
			if p.silentChat ~= true or not (p.sources.group and p.groupBuffs.use) then return nil end
			return L["Off while %s is on."]:format(NameOf("general.silentChat"))
		end,
		["who.groupBuffsRestNote"] = function()
			local p = ns.db.profile
			if p.silentChat ~= true or not (p.sources.group and p.groupBuffs.use) then return nil end
			return L["Off while %s is on."]:format(NameOf("general.silentChat"))
		end,
		["general.keyReminder"] = function() return L["Off while %s is on."]:format(NameOf("general.silentChat")) end,
		-- The pause before a thank, greyed while the thanks wait for a press; with
		-- both thanks off it is not drawn at all.
		["click.thankDelay"] = L["Off while you are asked first."],
		["appearance.flashStyle"] = L["Needs the spell icon, the colour marker or Full animations."],
		["appearance.fightButtons"] = L["Turn on the Will of the Forsaken or Mend Pet button first"],
		-- Greyed where the look rounds its icon itself, or with the icon off.
		["appearance.roundIcon"] = function()
			local p = ns.db and ns.db.profile and ns.db.profile.prompt
			if p and ns.Looks.RoundAlways(p.style) then
				return L["%s always rounds its icon."]:format((ns.Looks.Card(p.style)))
			end
			return L["Turn on %s first"]:format(NameOf("appearance.showIcon"))
		end,
		-- What only some of the three built-in looks draw.
		["appearance.iconFrame"] = function()
			local p = ns.db and ns.db.profile and ns.db.profile.prompt
			if p and p.showIcon == false then return nil end
			return L["Only Glass and Framed draw this."]
		end,
		-- A painting in its own colours; its earlier art, where it has one that is
		-- drawn over a panel, takes the colour.
		["appearance.bgColor"] = function()
			local key = ns.db.profile.prompt.style
			local why = L["This look keeps the colours it is painted in."]
			if key == "minimal" or not ns.Looks.HasEarlierArt(key) or ns.Looks.EarlierShown(key) then return why end
			return why .. " " .. L["Switch %s on to colour its panel."]:format(NameOf("appearance.classicArt"))
		end,
		["appearance.textShadow"] = L["Only Glass, Framed and Minimal draw this."],
		-- Pets, a hunter's: the care goes by the switch of your own reminders, on
		-- another page, or with the module that holds it off, that page to turn on.
		-- The first of the four rows that grey with it says it for all of them; the
		-- sub-menu they are in speaks for Everything for my pet.
		["who.beastCall"] = function()
			if ns.db.profile.beast.all == false then return nil end
			local page = ns.OptionsPage.TabOf("who.self")
			return L["Turn on %s first"]:format(page and ("%s (%s)"):format(NameOf("who.self"), page)
				or "|cffffd100" .. L["My own buffs"] .. "|r")
		end,
		["who.beastBond"] = function() return L["Turn on %s first"]:format(NameOf("who.beastAll")) end,
	},

	-- What the button of a control's question says, for the ones that ask: what it
	-- does, so nobody has to read the question again to know which one is safe
	-- (Bind.lua; the other always says Cancel).
	answers = {
		["general.bindKey"] = function(key)
			local shown = type(GetBindingText) == "function" and GetBindingText(key) or key
			return L["Use %s anyway"]:format(shown), L["Keep %s as it is"]:format(shown)
		end,
		["profiles.delete"] = L["Delete"],
		["profiles.copyfrom"] = L["Replace"],
		["profiles.resetProfile"] = L["Reset"],
		["advanced.resetAdvanced"] = L["Reset"],
		["who.neverClear"] = L["Clear"],
		["click.preset"] = L["Replace"],
		["click.backToInCharacter"] = L["Replace"],
		["who.classReset"] = L["Clear"],
		["achievements.achievementReset"] = L["Clear"],
	},

	-- The unit a slider's box shows (see the header comment).
	units = {
		["advanced.skipSeconds"] = { kind = "seconds" },
		["advanced.ownSkipMinutes"] = { kind = "minutes", zero = L["Same as for others"] },
		["advanced.reciprocateWindow"] = { kind = "seconds" },
		["advanced.graceSeconds"] = { kind = "seconds" },
		["advanced.retryCooldown"] = { kind = "seconds" },
		["advanced.scanInterval"] = { kind = "seconds" },
		["who.cureSeconds"] = { kind = "seconds" },
		["who.askRest"] = { kind = "seconds", zero = L["No wait"] },
		["who.askMinLevel"] = { kind = "number", zero = L["Anybody"] },
		["when.refreshUnder"] = { kind = "minutes" },
		["who.quietShortMinutes"] = { kind = "minutes" },
		["when.selfLead"] = { kind = "minutes", zero = L["Automatic"] },
		["when.refreshRaid"] = { kind = "times" },
		["when.manaFloor"] = { kind = "percent", zero = L["Off"] },
	},

	-- Other words people search for a control by (WindowSearch.lua): ranked
	-- with its choices, matched at the start of a word. One string a control,
	-- translated as a whole.
	keywords = {
		["general.silentChat"] = L["chat spam messages print quiet mute silent"],
		["general.bindKey"] = L["hotkey keybind bind button"] .. " " .. L["gamepad controller"],
		["general.ledgerOpen"] = L["ledger history log favours debt"],
		["who.proximity"] = L["distance range yards metres"],
		["who.passersPicked"] = L["priority first target order"],
		["who.share"] = L["split duplicate share"],
		["who.skipRaidGroups"] = L["raid group subgroup assign"],
		["advanced.scanInterval"] = L["cpu performance fps lag scan speed"],
		["who.skipMuted"] = L["mute muted ignore"],
		["who.groupBuffsUse"] = L["reagent gift prayer brilliance"],
		["who.groupBuffsLowStock"] = L["reagent candle powder stock low restock vendor"],
		["who.groupBuffsRestNote"] = L["reagent candle powder stock low restock vendor"],
		["advanced.ownSkipMinutes"] = L["skip longer food well fed ignore right click not now"],
		["advanced.skipSeconds"] = L["skip longer right click not now ignore"],
		["general.verbose"] = L["quiet mute spam"],
		["general.chatFrame"] = L["chat tab window frame redirect spam"],
		["who.ownScrolls"] = L["hide familiar imbue"],
		["who.ownFoodOutside"] = L["food well fed outside world leveling levelling experience"],
		["who.ownHoldMoving"] = L["moving move running run walking jump still hold"],
		-- Asked for as hiding "the window" in a fight.
		["appearance.hideInFight"] = L["window frame invisible fight"] .. " " .. L["combat fight rota hide"],
		["appearance.fightRota"] = L["combat fight rota hide"],
		-- Asked for as moving "the bar".
		["appearance.moveInEditMode"] = L["bar position drag place"],
		-- The gallery answers a search for look as the switch over it does.
		["appearance.style"] = L["look skin appearance design"],
		-- Asked for as For my class "on each character", for alts.
		["appearance.classLook"] = L["class character each per own"],
		["profiles.choose"] = L["alt alts character characters"],
		["general.ownProfile"] = L["alt alts character characters"],
		["profiles.shareCopy"] = L["share copy export import backup alt"],
		["profiles.sharePaste"] = L["share copy export import backup alt"],
		-- Asked for as profiles that "auto switch in raid, instance, normal".
		["profiles.autoEnabled"] = L["auto raid dungeon instance battleground arena world normal"],
		-- Asked for as thanking "with a mouse button press", for a personal touch.
		["click.thankAsk"] = L["press click manual personal"],
		-- Asked for as no thanks "in a group or raid"; two switches once, whose
		-- words still find it.
		["click.thankGrouped"] = L["group party raid quiet thank silent"]
			.. " " .. L["Don't thank anybody while I'm in a party or a raid"],
		["appearance.cureFight"] = L["cure dispel decurse cleanse fight combat button key"],
		["appearance.cureFightPromptKey"] = L["cure prompt same key fight dispel decurse"],
		["appearance.fightKeySpell"] = L["fight combat key spell shield heal barrier cast shift ctrl modifier self"]
			.. " " .. L["controller gamepad bind hotkey one same prompt"],
		["appearance.cureFightEach"] = L["cure each second button druid poison curse fight"],
		["appearance.cureFightPeople"] = L["cure each person party member button name fight dispel decurse"],
		["appearance.cureFightPlain"] = L["cure plain press modifier fight"],
		["appearance.cureFightShift"] = L["cure shift press modifier fight"],
		["appearance.cureFightCtrl"] = L["cure control ctrl press modifier fight"],
		["appearance.fightButtons"] = L["fight button hide show dim invisible will forsaken mend pet"],
		["who.curesFight"] = L["cure dispel decurse cleanse fight combat button key"],
		["who.ownSpellAdd"] = L["custom spell add new buff own toy trinket"],
		-- The consumables button: asked for as the food and flask key.
		["who.ownApart"] = L["consumables button food flask scroll key"],
		["who.ownApartName"] = L["consumables button name text label caption hide icon"],

		-- The words players typed for a control: wotf, rez, reply, queue, color.
		["appearance.breakFree"] = L["wotf forsaken break free fear charm sleep fight button turn off hide"],
		["appearance.breakFreeKey"] = L["wotf forsaken key bind"],
		["appearance.showQueue"] = L["queue list waiting next"],
		["who.res"] = L["resurrect rez res dead revive"],
		["who.resStrangers"] = L["resurrect rez res dead revive"],
		["click.thankDelay"] = L["delay wait pause seconds later"],
		["click.thankEmoteMore"] = L["Or one of these, at random"],
		["click.phrases"] = L["custom own reply replies message messages phrase phrases rp roleplay text words"],
		["click.mixedLines"] = L["custom own reply replies message messages phrase phrases rp roleplay text words"],
		["click.thankOwn"] = L["custom own thanks thank whisper message words text roleplay rp"],
		["who.askOwn"] = L["custom own reply message words text"],
		["who.ask"] = L["ask beg request missing"],
		["who.askNow"] = L["ask request buff missing now city button"],
		["advanced.format"] = L["custom own words text message wording"],
		["who.neverAdd"] = L["blacklist ignore never block"] .. " " .. L["one person player name stop buffing"],
		["who.neverPaste"] = L["paste import copy list names"],
		["who.target"] = L["priority first target order"],
		["when.whenBuffed"] = L["refresh top up top-up expire duration timer already"],
		["who.quietInTowns"] = L["quiet city town inn capital silent hide"],
		["who.quietInInstances"] = L["quiet dungeon raid instance silent hide"]
			.. " " .. L["dungeon instance raid bg battleground arena pvp"],
		["when.battleTeam"] = L["dungeon instance raid bg battleground arena pvp"],
		["when.battleSpeak"] = L["say whisper party raid yell emote talk speak"],
		["click.channel"] = L["say whisper party raid yell emote talk speak"] .. " " .. L["A polite line, whispered"],
		["click.thankWhisper"] = L["whisper tell dm stranger"],
		-- Two switches once, whose words still find it.
		["click.lineGrouped"] = L["quiet silent group party raid mute"]
			.. " " .. L["say whisper party raid yell emote talk speak"]
			.. " " .. L["Say nothing in a party"] .. " " .. L["Say nothing in a raid"],
		["when.hideInFight"] = L["window frame invisible fight"] .. " " .. L["combat fight rota hide"],
		["when.hideMounted"] = L["mount mounted riding hide"],
		["when.hideFishing"] = L["fishing pole fish lure hide quiet"],
		["when.hideCrafting"] = L["crafting craft profession trade skill recipe hide quiet"],
		["who.own_aspect"] = L["aspect pick choose one hawk monkey cheetah pack"],
		["who.own_tracking"] = L["tracking track pick choose one herbs minerals"],
		["who.own_pet"] = L["companion pet critter vanity"],
		["general.minimap"] = L["minimap icon button hide"],
		-- Everyday words for a control that goes by another name.
		["appearance.alpha"] = L["transparency transparent alpha see through"],
		["general.moveToggle"] = L["unlock lock drag position place"],
		["general.setupAgain"] = L["wizard guide start first setup"],
		["who.strangers"] = L["stranger strangers random people"] .. " " .. L["Everyone near me"],
		-- The quick choices, whose answer the cards are: their names lead to the card.
		["who.owed"] = L["Offer my buff to"] .. " " .. L["Only people who buff me"],
		["who.group"] = L["People who buff me, and my group"] .. " " .. L["My group, kept topped up (dungeons and raids)"],
		["click.thankEmote"] = L["Quick choice for what I say"] .. " " .. L["When someone buffs me"] .. " " .. L["Only /thank people who buff me"]
			.. " " .. L["Stay silent"],
		["appearance.move"] = L["unlock lock drag position place"],
		["appearance.soundFile"] = L["volume alert noise"],
		["click.preset"] = L["role play roleplay character"] .. " " .. L["A polite line"],
		["diagnostics.fullReport"] = L["error errors broken problem lua"],
		["general.welcomeAgain"] = L["what's new changelog version update release notes"],
	},

	-- A control hidden until a switch is on, and that switch: search finds the
	-- control and opens the switch, saying to turn it on first.
	parents = {
		["click.preset"] = "click.enabled",
		["click.phrases"] = "click.enabled",
		["click.buffTags"] = "click.enabled",
		["click.mixedLines"] = "click.enabled",
		["click.mixedShare"] = "click.enabled",
		["click.lineEvery"] = "click.enabled",
		["click.leaveOutLast"] = "click.enabled",
		["click.leftOut"] = "click.enabled",
		["click.thankOwn"] = "click.thankWhisper",
		-- The target and focus too, shown only while a place holds back.
		["who.quietTargets"] = "who.quietInTowns",
		["click.roll"] = "click.enabled",
		-- What is still offered, shown only while mana is saved at all.
		["when.manaFloorKeeps"] = "when.manaFloor",
		-- My group's pets too, shown only while My party and raid is on.
		["who.pets"] = "who.group",
		-- Passers-by's pets too, shown only while Passers-by is on.
		["who.strangerPets"] = "who.strangers",
		-- A class's courtesies, shown only while People who ask me in chat is on.
		-- Dead passers-by too, shown only while My group's dead is on.
		["who.resStrangers"] = "who.res",
		-- When a cure is offered, shown only while somebody is cured at all.
		["who.cureSeconds"] = "who.cures",
		["who.curesFirst"] = "who.cures",
		-- How an ask is said, shown only while asking is on.
		["who.askChannel"] = "who.ask",
		["who.askLine"] = "who.ask",
		["who.askOrderNote"] = "who.ask",
		["who.askOrderPick"] = "who.ask",
		["who.askOrderUp"] = "who.ask",
		["who.askOrderDown"] = "who.ask",
		["who.askOrderReset"] = "who.ask",
		["who.askOwn"] = "who.ask",
		["who.askInTowns"] = "who.ask",
		["who.askRest"] = "who.ask",
		["who.askTargetNow"] = "who.ask",
		["who.askMinLevel"] = "who.ask",
		-- Share the group with other Manners users, the same.
		["who.share"] = "who.group",
		-- Detect Invisibility to passers-by too, shown only once the buff is ticked.
		["who.passers_detectgroup"] = "who.offer_detectgroup",
		-- Never Kings over Boosted Stats, shown only while Don't put Kings over
		-- a Fish Bowl's Boosted Stats is on.
		["who.neverFishBowl"] = "who.spareFishBowl",
		-- Well-Rested's last five minutes, shown only while Well-Rested is on.
		["who.ownRestedEarly"] = "who.own_rested",
		-- A situation's profile and the chat line's tick, shown only while
		-- Switch profile automatically is on.
		["profiles.auto_world"] = "profiles.autoEnabled",
		["profiles.auto_dungeon"] = "profiles.autoEnabled",
		["profiles.auto_raid"] = "profiles.autoEnabled",
		["profiles.auto_battle"] = "profiles.autoEnabled",
		["profiles.autoSay"] = "profiles.autoEnabled",
		-- The break-free key, shown only while its switch is on.
		["appearance.breakFreeKey"] = "appearance.breakFree",
		["appearance.mendInFightKey"] = "appearance.mendInFight",
		["appearance.cureFightKey"] = "appearance.cureFight",
		["appearance.cureFightPromptKey"] = "appearance.cureFight",
		["appearance.cureFightEach"] = "appearance.cureFight",
		["appearance.cureFightPeople"] = "appearance.cureFight",
		["appearance.cureFightKey2"] = "appearance.cureFightEach",
		["appearance.cureFightPlain"] = "appearance.cureFight",
		["appearance.cureFightShift"] = "appearance.cureFight",
		["appearance.cureFightCtrl"] = "appearance.cureFight",
		-- The consumables button's own settings (My Buffs), shown only while
		-- Put consumables on a button of their own is on; its size is on
		-- Prompt look, and the result opens the switch on My own buffs.
		["who.ownApartName"] = "who.ownApart",
		["who.ownApartMove"] = "who.ownApart",
		["who.ownApartKey"] = "who.ownApart",
		["appearance.suppliesSize"] = "who.ownApart",
		-- Glass's gryphons, drawn only by its earlier art.
		["appearance.gryphons"] = "appearance.classicArt",
	},

	-- What else a control of `parents` needs before its switch would show it:
	-- asked by search, which does not say "turn on" a switch that would show
	-- nothing. A courtesy is its class's alone, and the lines mixed in belong
	-- to the In character set.
	parentsIf = {
		-- Only for a character with the ability: the switch shows nothing else.
		["appearance.breakFreeKey"] = function() return ns.caps.breakFree ~= nil end,
		["appearance.cureFightKey"] = function()
			return ns.CureLearned and ns.CureLearned()
		end,
		["appearance.cureFightPromptKey"] = function()
			return ns.CureLearned and ns.CureLearned()
		end,
		-- Hidden too where only the game's own display knows who needs a cure.
		["appearance.cureFightPeople"] = function()
			return ns.CureLearned and ns.CureLearned() and not ns.CureNeed.TwoClicks()
		end,
		["appearance.cureFightEach"] = SecondCure,
		["appearance.cureFightPlain"] = function()
			local l = ns.CureFightKnown and ns.CureFightKnown()
			return l ~= nil and l[2] ~= nil
		end,
		["appearance.cureFightShift"] = function()
			local l = ns.CureFightKnown and ns.CureFightKnown()
			return l ~= nil and l[2] ~= nil
		end,
		["appearance.cureFightCtrl"] = function()
			local l = ns.CureFightKnown and ns.CureFightKnown()
			return l ~= nil and l[2] ~= nil
		end,
		["appearance.cureFightKey2"] = SecondCure,
		["appearance.gryphons"] = function() return ns.db.profile.prompt.style == "glass" end,
		["click.mixedLines"] = function()
			local db = ns.db and ns.db.profile
			return ns.InCharacter ~= nil and ns.InCharacter.Active(db and db.speech)
		end,
		-- How often those lines are said, and the lines left out, the same.
		["click.mixedShare"] = function()
			local db = ns.db and ns.db.profile
			return ns.InCharacter ~= nil and ns.InCharacter.Active(db and db.speech)
		end,
		["click.leaveOutLast"] = function()
			local db = ns.db and ns.db.profile
			return ns.InCharacter ~= nil and ns.InCharacter.Active(db and db.speech)
		end,
		["click.leftOut"] = function()
			local db = ns.db and ns.db.profile
			return ns.InCharacter ~= nil and ns.InCharacter.Active(db and db.speech)
		end,
		-- Only on a client with the sleeping bag (Classic Era, Forever).
		["who.ownRestedEarly"] = function()
			for _, family in ipairs(ns.KnownOwnFamilies()) do
				if family.rest then return true end
			end
			return false
		end,
	},

	-- In the model and drawn nowhere.
	unplaced = {
		-- What a profile is, every one of them as text, and how one is edited: the head's line and
		-- the cards say it.
		["profiles.profilesIntro"] = true, ["profiles.current"] = true, ["profiles.editNote"] = true,
		-- "The defaults suit most players...": the fallback dialog's words over its fine print; the
		-- window has a heading over the folds.
		["advanced.advIntro"] = true,
		-- The quick choices and the lines about them: the cards of People and Words ask the same.
		-- The fallback dialog keeps them, and so do the slash words and the first questions.
		["general.quickWho"] = true, ["general.quickWhoSummary"] = true,
		["general.quickVoice"] = true, ["general.quickVoiceHelp"] = true, ["general.quickVoiceSummary"] = true,
		-- Who the prompt is on: Home says it.
		["who.rightNowSkip"] = true,
		-- What is in the bags: said after the switch it is about.
		["who.reagentNote"] = true,
		-- "Turn on My party and raid": its card is over the group's settings.
		["who.groupBuffsFix"] = true,
		-- The two switches click.thankGrouped is the one choice for, and
		-- click.lineGrouped's two; the fallback dialog keeps them in its place.
		["click.thankNotInGroup"] = true, ["click.thankNotInRaid"] = true,
		["click.quietInParty"] = true, ["click.quietInRaid"] = true,
		-- What to tick for the lines, the fallback dialog's: the window's switch
		-- says it.
		["click.linesOff"] = true,
		-- Moved to People, When I hold back or Home with their sections, which are titled
		-- in the window (the old headers stay in the fallback dialog).
		["who.sourcesHeader"] = true, ["who.groupHeader"] = true, ["who.neverHeader"] = true,
		["advanced.favoursHeader"] = true,
		["advanced.timingHeader"] = true, ["advanced.targetingHeader"] = true,
		["when.wayHeader"] = true, ["click.phrasesHeader"] = true,
		["general.whoHeader"] = true, ["general.firstHeader"] = true, ["general.keyHeader"] = true,
		["general.minimapHeader"] = true,
		-- "What's new": a fold of its own once, the notes now stand in Release
		-- notes and support under that title.
		["general.newsHeader"] = true,
		-- "Favour ledger": the fold's own title says it.
		["general.ledgerHeader"] = true,
		-- "Turn optional modules on or off here": each module's own page says so.
		["general.modules"] = true,
		-- The line under their pages' titles says what these two do (ModuleLead).
		["general.modulesMyBuffsHelp"] = true, ["general.modulesAchievementsHelp"] = true,
		-- AceDBOptions' opening paragraph, hidden today: profilesIntro says it.
		["profiles.desc"] = true,
		-- AceDBOptions' Reset, hidden too: profiles.resetProfile asks first.
		["profiles.reset"] = true,
		-- "These settings are shared by your other characters": the
		-- overview at the top of Profiles names who is on which profile.
		["general.sharedNote"] = true,
		-- The way to Home's key, on the same fold as the key now; the guided setup's twin beside
		-- itself, and Report a bug's: the page they came to has one of each.
		["appearance.keyStatus"] = true, ["appearance.keyOpen"] = true, ["general.setupHelp"] = true, ["general.reportJump"] = true,
		-- "3. See it": its preview is the header's button now.
		["general.tryHeader"] = true,
		-- "4. Say thanks (optional)": the voice choice leads What I say.
		["general.voiceHeader"] = true,
		-- Snooze is a menu button in the header.
		["general.snoozeHeader"] = true,
		-- "Move" under its old key (appearance.locked): Look's first control is the
		-- Move button already, the same one mode; this twin is for the fallback dialog.
		["appearance.locked"] = true,
		-- Move itself: a button of the stage pinned over Prompt look's tabs
		-- (WidgetsStage.lua), always in view there.
		["appearance.move"] = true,
		-- The fallback dialog's headings over what now stands in one card each:
		-- the size and the exact place, the flash and the sound, a look's own.
		["appearance.posHeader"] = true, ["advanced.exactPosHeader"] = true,
		["appearance.attentionHeader"] = true, ["appearance.soundHeader"] = true,
		["appearance.lookHeader"] = true,
		-- "Cures", "Asking for buffs" and "In battlegrounds and arenas", the
		-- fallback dialog's headings: the window has a home for each, titled
		-- (Resurrection and cures, Asking for a buff, When I hold back's own cards).
		["who.curesHeader"] = true,
		-- "Thanks and speech": the fallback dialog's heading; the window titles
		-- the two halves (Thank-yous, A line when I buff).
		["click.speechHeader"] = true,
		["who.askHeader"] = true,
		["when.battleHeader"] = true,
		-- The two halves of the page these stood on have the line of the page they went to,
		-- and the title there says what this heading did.
		["when.rightNow"] = true, ["when.buffedHeader"] = true,
		-- Its string is the Who to skip page's title.
		["who.skipHeader"] = true,
		-- "Icon and waiting list": the window gives the icon's fold and the
		-- waiting list titles of their own.
		["appearance.iconHeader"] = true,
		-- "Style", the fallback dialog's heading over the looks: the window
		-- has the gallery and, under it, For every look.
		["appearance.styleHeader"] = true,
		-- "Messages in chat": Log every click joined Reporting a bug.
		["diagnostics.chatHeader"] = true,
		-- The tabs of Diagnostics say what its old headings said.
		["diagnostics.capsHeader"] = true, ["diagnostics.errorsHeader"] = true,
		["diagnostics.reportHeader"] = true,
	},
}

-- The short list's buffs: each buff's own switch, wherever the pages place
-- them, and each module's own controls, which are all the simple view shows
-- of a module's page (the sidebar lists the page, and its switch).
ns.WindowLayout.spans["who.cast"] = castAlone or nil
do
	local keep, words = ns.WindowLayout.simple.items, ns.WindowLayout.keywords
	-- What a module does, in the words somebody types looking for it: with the
	-- module off its own controls are not there to be found, its switch is.
	local MODULE_WORDS = {
		Combat = L["cure dispel decurse cleanse interrupt kick ward fear break free"],
		MyBuffs = L["food flask elixir scroll oil stone poison aspect tracking consumables"],
		Services = L["water food portal healthstone soulstone summon levitate slow fall"],
		Pets = L["hunter feed revive mend growl companion"],
	}
	for _, name in pairs(MODULE_OF) do
		-- "modules", the word over them in the sidebar, finds each one's switch.
		words["general.modules" .. name] = L["Optional modules"] .. " " .. L["Choose modules"]
		if MODULE_WORDS[name] then
			local key = "general.modules" .. name
			words[key] = (words[key] and (words[key] .. " ") or "") .. MODULE_WORDS[name]
		end
		for _, suffix in ipairs({ "", "State", "Help", "Cancel", "Reload" }) do
			keep["general.modules" .. name .. suffix] = true
		end
	end
	for _, page in pairs(ns.WindowLayout.pages) do
		for _, section in ipairs(page.sections) do
			for _, item in ipairs(section.items) do
				local path = type(item) == "table" and item[1] or item
				if type(path) == "string" and path:find("^who%.offer_") then
					keep[path] = true
				end
				-- And who Thorns goes to, under its switch: the one choice a druid
				-- looks for before ticking it off altogether.
				if type(path) == "string" and path:find("^who%.tank_") then
					keep[path] = true
				end
				-- "Keep thorns to myself": only me is already one of the choices.
				if type(path) == "string" and path:find("^who%.tank_") then
					if words[path] == nil then words[path] = L["only me myself tank tanks keep"] end
				end
			end
		end
	end
end

-- A rule about one buff is found while that buff's switch is off, and only once
-- the buff is learned: the switch is greyed until then.
for path, buff in pairs(ruleOf) do
	ns.WindowLayout.parents[path] = "who.offer_" .. tostring(buff.key)
	ns.WindowLayout.parentsIf[path] = function() return ns.IsBuffKnown(buff) == true end
end

-- Each titled section its icon (SECTION_ICONS), What to cast its live one.
-- A module's page brings its own (Modules/*/: their SECTION_ICONS).
do
	local live = { ["who.cast"] = CastIcon }
	for _, page in pairs(ns.WindowLayout.pages) do
		for _, section in ipairs(page.sections) do
			local key = section.key
			if key and section.icon == nil and (section.title or section.header) then
				section.icon = live[key] or SECTION_ICONS[key]
			end
		end
	end
end
