-- Manners -- options: the Advanced group (the tuning knobs the options window
-- draws on When to offer and Look) and the per-page reset.

local _, ns = ...
local L = ns.L
local Page = ns.OptionsPage
local rescan, restyleAndMacro, P, S, F = Page.rescan, Page.restyleAndMacro, Page.P, Page.S, Page.F
local pGet, pSet, sGet, sSet = Page.pGet, Page.pSet, Page.sGet, Page.sSet
local fGet, fSet, fGetMacro, fSetMacro = Page.fGet, Page.fSet, Page.fGetMacro, Page.fSetMacro
local tGet, tSet, HasClassBuffs = Page.tGet, Page.tSet, Page.HasClassBuffs

-- Whether nothing this character can offer takes a target at all -- a warrior,
-- whose Battle Shout is cast on himself. CastLines builds no /target line for a
-- selfCast buff, so the Targeting section has nothing to say. Follows the
-- per-spell switches and a pin, like OnlyReachesGroup.
local function NeverTargets()
	local castable = ns.CastableBuffs()
	if #castable == 0 then return false end
	for _, buff in ipairs(castable) do
		if not buff.selfCast then return false end
	end
	return true
end

---------------------------------------------------------------------------
-- the per-page reset
--
-- "Reset this page" in the options window's footer puts back the
-- page in view: every field on that page's list, including rows this class
-- does not show unless the list's `keep` says otherwise, then the hooks those
-- fields' own setters run. Never the master switch, the key, where the prompt
-- sits or its lock, the never-offer list or your lines: what somebody placed,
-- wrote or listed by hand is not a tuning knob. The settings the old Advanced
-- tab's reset put back are all here, on When to offer and Look, where they
-- now sit.
---------------------------------------------------------------------------

local function RefreshBroker()
	if ns.RefreshBrokerText then ns.Guard("broker text", ns.RefreshBrokerText) end
end

local RESET_MODULE_PATH = {
	["beast.fightMend"] = "combat",
	["sources.cures"] = "combat",
	["sources.curesStrangers"] = "combat",
	["sources.curesSelf"] = "combat",
	["filters.cureSeconds"] = "combat",
	["priority.cures"] = "combat",
	["prompt.breakFree"] = "combat",
	["prompt.cureFight"] = "combat",
	["prompt.cureFightEach"] = "combat",
	["prompt.cureFightPeople"] = "combat",
	["prompt.cureFightMods"] = "combat",
	["prompt.cureFightPromptKey"] = "combat",
	["prompt.fightKeyPicks"] = "combat",
	["prompt.fightKeyWho"] = "combat",
	["prompt.reactiveWards"] = "combat",
	["prompt.fightButtons"] = "combat",
	["supplies.size"] = "mybuffs",
}

local function ModuleActive(id)
	local api = _G.MannersAPI
	return api and api:ModuleActive(id) == true
end

-- Nothing of your own is ever on the prompt without My Buffs (your own buffs)
-- or Combat (a cure for yourself): Queue.lua, SelfEntry.
local function NoOwnEntry()
	return not (ModuleActive("mybuffs") or ModuleActive("combat"))
end

local function ModuleKeeps(path)
	local id = RESET_MODULE_PATH[path]
	return id ~= nil and not ModuleActive(id)
end

-- What a reset of Home's fields runs: the button and the box of buffs given
-- follow theirs, and the bar macro whether it hands your target back.
local function HomeAfter()
	if ns.RefreshMinimapButton then ns.Guard("minimap button", ns.RefreshMinimapButton) end
	if ns.LedgerBox then ns.Guard("given box", ns.LedgerBox.Refresh) end
	restyleAndMacro()
end

-- By page id, each field as "section.field" in the profile ("field" for one
-- that stands alone), and `after`, the hooks. Pages without a list (Profiles,
-- Diagnostics) have no reset button.
Page.RESET = {
	-- Home: the thank-yous' switch, the box of buffs given, and the chat
	-- lines and the minimap button (their fold has a Reset of its own too,
	-- Page.ResetFields). Never the key, the snooze or the modules.
	general = {
		"prompt.thankEmote", "givenBox",
		"silentChat", "verbose", "loginLine", "minimap.hide", "chat.frame",
		after = HomeAfter,
	},
	-- Buffs I give: what is cast, in what order, the group's casts, the dead and
	-- the cures. Whom it goes to is People's, the cure button for a fight In a
	-- fight's.
	who = {
		"buff.choice", "buff.skip", "buff.tanksOnly", "buff.meOnly", "buff.kingsFirst", "buff.order", "filters.relevantOnly",
		"buff.leaveForm",
		"buff.tanksOutside", "buff.keptBack", "buff.forClass",
		"buff.groupHeld",
		"sources.res", "sources.resStrangers",
		"sources.cures", "sources.curesStrangers", "sources.curesSelf", "filters.cureSeconds",
		"priority.cures",
		-- Somebody who already has it, and the retries.
		"filters.whenBuffed", "filters.refreshUnder", "filters.refreshRaid", "timing.retryCooldown", "timing.scanInterval",
		"buff.leaveBlessed",
		"buff.detectPassers",
		"buff.skipCasters", "buff.shoutOffFight", "buff.shoutMelee", "buff.shoutCombatInstances",
		"buff.spareFishBowl", "buff.neverFishBowl", "buff.spareCamp", "buff.tanksMe", "buff.notMeInside", "buff.notPetOut", "buff.toTarget",
		"buff.optIn",
		keep = ModuleKeeps,
		after = function()
			-- The scan's own pace is on this page.
			rescan()
			restyleAndMacro()
			-- What is offered, and the favour count, follow at once (People's
			-- reset runs these too: it has People who buff me).
			ns.Prompt:Refresh()
			RefreshBroker()
		end,
	},
	-- People: who the prompt is on, who comes first and who is left alone. The
	-- never-offer list is kept: every name on it was put there by hand.
	people = {
		"sources.owed", "sources.group", "sources.pets", "sources.share", "sources.strangers", "sources.strangerPets", "sources.asked",
		"filters.proximity", "filters.skipRaidGroups", "filters.restingOnly",
		"priority.target", "priority.friends", "priority.readyCheck", "priority.revived", "priority.self",
		"filters.verifiedOnly",
		"filters.skipPvP", "filters.skipFighting", "filters.skipSameClass", "filters.requireInRange", "filters.minLevel",
		"filters.skipGuilds",
		"filters.skipMuted",
		"filters.skipNearbyClasses", "filters.passersPicked",
		"filters.skipHigherPassers", "filters.lowRankPassers",
		"filters.higherPassersBy",
		-- How long a right-click skips (People > After a right-click).
		"timing.skipSeconds",
		-- How a favour is returned, and the group's own casts.
		"timing.reciprocateWindow", "sources.owedClassBuffsOnly", "filters.reachableOnly",
		"timing.graceSeconds", "timing.keepDebts", "filters.repayCovered",
		"groupBuffs.use", "groupBuffs.atLeast", "groupBuffs.lowStock", "groupBuffs.restNote",
		after = function()
			-- keepDebts can only go from off to on here, which deletes
			-- nothing; SaveDebts is still what its setter runs, so the two
			-- ways of switching it on leave the file the same.
			ns.addon:SaveDebts()
		end,
	},
	-- Your lines, the line set and how to read their buff tags are kept.
	-- Otherwise a reset could make a written tag part of the line.
	-- The rest of the list is also kept for a class with nothing to give,
	-- whose page holds the /thank alone (Say.lua,
	-- THANKS_ONLY): the line said with a cast is one it never says, and on a
	-- shared profile it is an alt's.
	click = {
		"prompt.thankEmote", "prompt.thankEmoteToken", "prompt.thankEmoteMore", "prompt.thankOdd", "speech.enabled", "speech.channel",
		"speech.onlyWhenReturning",
		-- First name only, and how often your own lines are said; the lines
		-- left out are kept, as your lines are.
		"speech.firstNameOnly", "speech.nameWho", "speech.mixedShare", "speech.lineEvery",
		"prompt.thankWhisper",
		"prompt.thankDelay",
		"prompt.thankUnseen",
		"prompt.thankAsk",
		-- Where the thanks and the line are said or not: grouped, and in a
		-- battleground or an arena.
		"prompt.thankNotInGroup", "prompt.thankNotInRaid", "battle.thank",
		"speech.quietInParty", "speech.quietInRaid", "battle.speak",
		-- Asking for a buff (What I say): every class can ask, so these are
		-- put back for all of them, a rogue's page included.
		"sources.ask", "ask.channel", "ask.line", "ask.blessingOrder", "ask.inTowns",
		"ask.rest", "ask.targetNow", "ask.minLevel",
		keep = function(path)
			if path == "sources.ask" or path:find("^ask%.") then return false end
			-- First name only is drawn for every class: the whispered thank-you says it.
			if path == "speech.firstNameOnly" then return false end
			if path == "speech.nameWho" then return false end
			return path ~= "prompt.thankEmote" and path ~= "prompt.thankEmoteToken" and not HasClassBuffs()
			and path ~= "prompt.thankWhisper" and path ~= "prompt.thankDelay" and path ~= "prompt.thankEmoteMore"
			and path ~= "prompt.thankUnseen" and path ~= "prompt.thankAsk" and path ~= "prompt.thankOdd"
			and path ~= "prompt.thankNotInGroup" and path ~= "prompt.thankNotInRaid" and path ~= "battle.thank"
		end,
		after = function()
			ns.Prompt:InvalidateMacro()
			-- Asking changes what the prompt offers, and the favour count.
			ns.Prompt:Refresh()
			RefreshBroker()
		end,
	},
	-- Where the prompt sits and its lock are kept.
	appearance = {
		"prompt.scale", "prompt.alpha", "prompt.width", "prompt.height", "prompt.style",
		"prompt.bgColor", "prompt.accentByReason", "prompt.reasonPalette", "prompt.accentColor",
		"prompt.accentMode", "prompt.peekOnChange", "prompt.flashStyle", "prompt.effects",
		"prompt.font", "prompt.fontSize", "prompt.fontColor", "prompt.classColor", "prompt.showSub",
		"prompt.showGuild",
		"prompt.format", "prompt.reasonTarget", "prompt.reasonOwed", "prompt.reasonAsked",
		"prompt.reasonSelf", "prompt.reasonGroup", "prompt.reasonNearby", "prompt.reasonRefresh",
		"prompt.reasonUnknown", "prompt.showIcon", "prompt.iconSize", "prompt.roundIcon",
		"prompt.iconFrame", "prompt.gryphons", "prompt.classicArt", "prompt.keycap", "prompt.textShadow",
		"prompt.showCooldown", "prompt.showCount", "prompt.showQueue", "prompt.queueRows",
		"prompt.tooltip", "prompt.tooltipPosition",
		"prompt.clickRows", "sound.enabled", "sound.file", "sound.owedOnly",
		"supplies.size",
		-- Under the key: handing the target back, and the reminder while there is none.
		"filters.restoreTarget", "keyReminder",
		-- Move it in Edit Mode: a switch, not where the prompt sits.
		"prompt.moveInEditMode",
		-- Use my class's look on each character, and each class's pick.
		"prompt.classLook", "prompt.classStyles",
		keep = ModuleKeeps,
		after = function()
			-- The profile's own look kept while the switch was on goes too, or
			-- the repair would put it back over Glass (Looks.RepairClassLook).
			ns.db.profile.prompt.profileStyle = nil
			-- The icon back inside the prompt's size, as the size sliders do.
			ns.ClampSettings()
			restyleAndMacro()
		end,
	},
}

-- People's reset refreshes what Buffs I give's does, and rescans for the skips.
do
	local people, who = Page.RESET.people, Page.RESET.who
	local own = people.after
	people.after = function()
		own()
		who.after()
	end
end

-- My own buffs: what Manners reminds you of for yourself, when, and how early.
-- The picks and the lists of what to leave out go back too: Who to buff's reset
-- no longer reaches them. Your own spells (db.char) are kept.
Page.RESET.self = {
	"sources.self", "ownBuffs.pick", "ownBuffs.leave", "ownBuffs.inCities", "ownBuffs.itemsInDungeons", "ownBuffs.foodOutside", "ownBuffs.itemsLast",
	"ownBuffs.shoutRage",
	"ownBuffs.auraSwap",
	"ownBuffs.shoutAlone", "ownBuffs.foodOrder", "ownBuffs.dampenAlone", "ownBuffs.amplifyAlone", "ownBuffs.furyGroup", "ownBuffs.everyGem", "ownBuffs.dampenFoe", "ownBuffs.amplifyFoe", "ownBuffs.barrierFoe", "ownBuffs.imbueFirst", "ownBuffs.foodLast",
	"ownBuffs.restedEarly", "ownBuffs.scrolls", "ownBuffs.elixirKeep", "ownBuffs.apart", "ownBuffs.apartName", "ownBuffs.holdMoving",
	"filters.selfTopUp", "filters.selfLead",
	-- Consumables in a battleground too, under the dungeon switch.
	"battle.items",
	-- How long a right-click leaves one of them alone.
	"timing.ownSkipMinutes", "timing.ownSkipChoices",
	"ownBuffs.restedFirst",
	-- Which pet, drawn on this page (Layout.lua).
	"ownBuffs.petChoice",
	keep = function() return not ModuleActive("mybuffs") end,
	after = function()
		if not ModuleActive("mybuffs") then return end
		rescan()
		restyleAndMacro()
		-- The bags counted again for what is switched on now (Scrolls, the picks).
		if ns.ForgetScrolls then ns.ForgetScrolls() end
		-- The consumables button follows its switch.
		if ns.Supplies then ns.Guard("consumables button", ns.Supplies.Refresh, ns.Supplies) end
		-- An own buff's pick shows at once, as its own control does it.
		ns.Prompt:Refresh()
		RefreshBroker()
	end,
}

-- My pet (HunterPet.lua): care and the moments, all on again. Mend Pet in a
-- fight is also on In a fight (the same field, drawn twice on purpose).
Page.RESET.pet = {
	"beast.companion", "beast.companionPace", "beast.companionMode", "beast.companionAnswer", "beast.companionWords",
	"beast.companionHello", "beast.companionPraise", "beast.companionRoad", "beast.companionPlay",
	"beast.companionLevel", "beast.companionHome", "beast.companionBack", "beast.companionQuest",
	"beast.call", "beast.revive", "beast.feed", "beast.mend", "beast.bond", "beast.fightMend",
	"beast.all", "beast.leaveFood", "beast.growl", "beast.training", "beast.pace", "beast.answer", "beast.words", "beast.memory", "beast.praise", "beast.comfort", "beast.welcome", "beast.sorry", "beast.hello", "beast.morning", "beast.road", "beast.play", "beast.share", "beast.family", "beast.missed", "beast.saved", "beast.grown", "beast.anniversary",
	keep = function(path)
		return not ModuleActive("pets") or ModuleKeeps(path)
			or (ns.PlayerClass() ~= "HUNTER" and not path:find("^beast%.companion"))
	end,
	after = function()
		if not ModuleActive("pets") then return end
		local companion = ns.Beast and ns.Beast.Companion
		if companion then ns.Guard("companion reset", companion.Suspend) end
		restyleAndMacro()
		if ModuleActive("combat") and ns.MendPet then
			ns.Guard("mend pet", ns.MendPet.Refresh, ns.MendPet)
		end
		ns.Prompt:Refresh()
	end,
}

-- When I hold back: where and when Manners offers nothing. What says nothing or
-- thanks nobody in a place is Words and emotes' (RESET.click), and your own
-- buffs' places are My own buffs' (RESET.self).
Page.RESET.quiet = {
	"filters.quietInTowns", "filters.quietInInstances", "filters.quietTargets", "filters.quietInTownsWhere",
	"filters.quietShortInTowns", "filters.quietShortMinutes", "filters.hideMounted", "filters.hideFishing", "filters.hideCrafting", "filters.manaFloor", "filters.manaFloorKeeps",
	"battle.team",
	-- Drawn here and on In a fight (RESET.combat), the same field.
	"prompt.hideInFight",
	after = function()
		rescan()
		restyleAndMacro()
		ns.Guard("quiet repaint", ns.Prompt.Refresh, ns.Prompt)
	end,
}

-- Services owns its legacy source fields and the module-only policy table.
Page.RESET.services = {
	"sources.courtesyRefresh", "sources.courtesyPortals", "sources.courtesyHealthstones", "sources.courtesySummons",
	"sources.courtesyTarget", "sources.courtesyAmount",
	-- People who ask me in chat, the switch that leads the page.
	"sources.asked",
	keep = function(path)
		if not ModuleActive("services") then return true end
		-- Not on this page for a class with no service, who has it on People alone.
		return path == "sources.asked" and #(_G.MannersAPI:ServiceKinds() or {}) == 0
	end,
	after = function()
		if not ModuleActive("services") then return end
		local profile = ns.db and ns.db.profile
		if type(profile and profile.services) == "table" then wipe(profile.services) end
		if profile and profile.buff and type(profile.buff.optIn) == "table" then
			profile.buff.optIn.fireshield = nil
		end
		if ns.Courtesy then
			ns.Guard("reset Services", ns.Courtesy.Forget)
			ns.Guard("reset Services hooks", ns.Courtesy.Sync)
		end
		ns.Prompt:Refresh()
	end,
}

-- In a fight: the prompt's fight behaviour and the buttons made for a fight.
-- The cure in a fight is also on Buffs I give's list (the same field, drawn
-- twice on purpose), so that page's reset puts it back too.
Page.RESET.combat = {
	"prompt.hideInFight", "prompt.fightRota",
	"prompt.breakFree", "beast.fightMend", "prompt.cureFight", "prompt.cureFightEach",
	"prompt.cureFightMods", "prompt.reactiveWards", "prompt.fightButtons",
	"prompt.cureFightPromptKey", "prompt.cureFightPeople", "prompt.fightKeyPicks", "prompt.fightKeyWho",
	keep = ModuleKeeps,
	after = function()
		restyleAndMacro()
		if ModuleActive("combat") and ns.BreakFree then
			ns.Guard("break free", ns.BreakFree.Refresh, ns.BreakFree)
		end
		if ModuleActive("combat") and ns.MendPet then
			ns.Guard("mend pet", ns.MendPet.Refresh, ns.MendPet)
		end
		if ModuleActive("combat") and ns.CureFight then
			ns.Guard("cure in a fight", ns.CureFight.Refresh, ns.CureFight)
		end
		if ModuleActive("combat") and ns.ReactiveWards then
			ns.Guard("reactive wards", ns.ReactiveWards.Refresh, ns.ReactiveWards)
		end
		ns.Prompt:Refresh()
	end,
}

-- Not a page of the window. The old dialog, which the window falls back to
-- (Register.lua), draws the reset on one tab, Advanced, so that tab has a
-- list: the old reset's seventeen, which are the controls on it -- When to
-- offer's favours, timings and targeting and Look's wording -- less the exact
-- position beside them. Their setters' hooks are When to offer's, whose
-- restyle covers the wording.
Page.RESET.advanced = {
	"sources.owedClassBuffsOnly", "timing.reciprocateWindow", "filters.reachableOnly",
	"timing.graceSeconds", "timing.keepDebts", "timing.retryCooldown", "timing.skipSeconds", "timing.ownSkipMinutes", "timing.ownSkipChoices", "timing.scanInterval",
	"filters.restoreTarget", "prompt.format", "prompt.reasonTarget", "prompt.reasonOwed",
	"prompt.reasonAsked", "prompt.reasonSelf", "prompt.reasonGroup", "prompt.reasonNearby",
	"prompt.reasonRefresh", "prompt.reasonUnknown",
	"filters.repayCovered",
	after = Page.RESET.people.after,
}

-- The page the reset's question was asked on. The box stays up while the
-- page under it can change -- the minimap button or a slash command opening
-- another, another tab clicked in the old dialog -- and YES is a yes to the
-- page that was asked about.
local askedFor
local RESET_ASK = L["Put every setting on this page back to its default? Where the prompt sits, the lines you wrote and the never-offer list are kept."]

local function Copy(value)
	if type(value) ~= "table" then return value end
	local out = {}
	for k, v in pairs(value) do out[k] = Copy(v) end
	return out
end

-- One field back to its default. A set (buff.skip, ownBuffs.pick, the raid
-- groups) is wiped in place and refilled, so anything holding the table sees
-- it change; a colour gets a fresh copy, so the profile never holds the
-- defaults' own table for a picker to write into.
local function ResetField(path)
	local section, name = path:match("^([^.]+)%.(.+)$")
	-- One that stands in the profile itself (silentChat), in no section.
	if not section then name = path end
	local default, into = ns.defaults.profile, ns.db.profile
	if section then default, into = default[section], into[section] end
	-- One of a table in the section (moments.row.frame).
	local inner, own = name:match("^([^.]+)%.(.+)$")
	if inner and type(default[inner]) == "table" and type(into[inner]) == "table" then
		default, into, name = default[inner], into[inner], own
	end
	default = default[name]
	local current = into[name]
	local serviceFireShield = path == "buff.optIn" and type(current) == "table"
		and current.fireshield == true or nil
	if type(default) == "table" and type(current) == "table" and default[1] == nil then
		wipe(current)
		for k, v in pairs(default) do current[k] = Copy(v) end
	else
		into[name] = Copy(default)
	end
	if serviceFireShield and type(into[name]) == "table" then into[name].fireshield = true end
end

-- Without My Buffs, whose page has them, People draws how long a right-click
-- skips your own buffs (Modules/MyBuffs/Layout.lua), and its reset has them.
do
	local people = Page.RESET.people
	local after = people.after
	people.after = function()
		if not ModuleActive("mybuffs") then
			ResetField("timing.ownSkipMinutes")
			ResetField("timing.ownSkipChoices")
		end
		after()
	end
	-- And My own buffs' has what a class with nothing for others finds there.
	local mine = Page.RESET.self
	local mineAfter = mine.after
	mine.after = function()
		if ModuleActive("mybuffs") and not HasClassBuffs() then
			for _, path in ipairs({ "filters.whenBuffed", "filters.refreshUnder", "filters.refreshRaid",
				"timing.retryCooldown", "timing.scanInterval", "timing.skipSeconds" }) do ResetField(path) end
		end
		mineAfter()
	end
end

-- What a page's reset puts back, in the words of the sidebar: its own title.
-- Nil for a page the window does not name.
function Page.ResetScope(pageId)
	local alias = ns.WindowLayout and ns.WindowLayout.pageAliases
	pageId = alias and alias[pageId] or pageId
	local page = ns.WindowLayout and ns.WindowLayout.pages and ns.WindowLayout.pages[pageId]
	return page and page.title or nil
end

-- Whether page `pageId` has anything its reset would put back: not one whose
-- module is off, which keeps every field (`keep`), so its reset would ask for
-- a yes and do nothing.
function Page.HasReset(pageId)
	local list = Page.RESET[pageId]
	for _, path in ipairs(list or {}) do
		if not (list.keep and list.keep(path)) then return true end
	end
	return false
end

-- Put page `pageId` back to its defaults, with no question asked (the button's
-- own confirm has asked it), and repaint. Answers false for a page with no
-- list.
function Page.ResetPage(pageId)
	-- A page that has gone (Layout.lua, pageAliases) resets as the one that has its controls now.
	local alias = ns.WindowLayout and ns.WindowLayout.pageAliases
	pageId = alias and alias[pageId] or pageId
	local list = Page.RESET[pageId]
	if not list then return false end
	return ns.Guard("reset page", function()
		for _, path in ipairs(list) do
			if not (list.keep and list.keep(path)) then ResetField(path) end
		end
		if list.after then list.after() end
		ns.RefreshOptionsDisplay()
	end)
end

-- A fold's own Reset (Layout.lua, a section's `reset`): those fields alone, as
-- the page's reset would put them back. Nothing is asked: it is there only
-- while one of them is changed, and they are a handful of switches.
function Page.ResetFields(pageId, fields)
	local list = Page.RESET[pageId]
	return ns.Guard("reset section", function()
		for _, path in ipairs(fields) do ResetField(path) end
		if list and list.after then list.after() end
		ns.RefreshOptionsDisplay()
	end)
end

-- The tuning knobs: favours, timing, targeting, exact position and the
-- prompt's wording. Every control keeps its own key and get/set, so moving it
-- here left its profile field where it was. No longer a page of its own: the
-- options window draws these on When to offer and Look, and the intro, the
-- combat notice and the reset in its frame.
function Page.BuildAdvancedTab()
	-- The group is there for every class; the knobs about other
	-- people -- favours, their reason lines, handing a target back -- are
	-- hidden from a class that only ever offers you your own buff (a hunter's
	-- aspect), where they would be switches that change nothing.
	local function NoOthers() return not HasClassBuffs() end

	return {
		type = "group",
		-- Named for the old dialog, which the window falls back to if it
		-- cannot be shown.
		name = L["Advanced"],
		order = 6,
		args = {
			advIntro = {
				type = "description",
				order = 0.5,
				name = L["The defaults suit most players; change these only if something bothers you."] .. "\n",
			},
			advCombatNotice = {
				type = "description",
				order = 0.6,
				hidden = function() return not InCombatLockdown() end,
				-- Home's line in a fight, where the prompt's buttons and its key are
				-- greyed; a change to the switch it names is taken, and waits too.
				name = function()
					local text = L["In a fight: what is greyed here comes back when it ends."]
					local UI = ns.WindowUI
					if ns.OptionsFallback() or UI and UI.OnScreen and UI.OnScreen("advanced.restoreTarget") then
						text = text .. " " .. L["A change to %s waits until then."]:format("|cffffd100" .. L["Hand my target back afterwards"] .. "|r")
					end
					return text .. "\n"
				end,
			},
			-- The footer's reset, for whichever page is open; hidden on a
			-- page with nothing to put back.
			resetAdvanced = {
				type = "execute",
				name = L["Reset this page"],
				order = 0.7,
				hidden = function() return not Page.HasReset(ns.OptionsTab()) end,
				-- Asked as it is pressed, which is when the page is noted. The
				-- question names the page, whose settings alone go back.
				confirm = function()
					askedFor = ns.OptionsTab()
					local scope = Page.ResetScope(askedFor)
					if not scope then return true end
					return L["Reset every setting on %s to its default? Where the prompt sits, the lines you wrote and the never-offer list are kept."]
						:format("|cffffd100" .. scope .. "|r")
				end,
				confirmText = RESET_ASK,
				-- Run with no question asked, it puts back the page in view.
				func = function()
					local pageId = askedFor or ns.OptionsTab()
					askedFor = nil
					Page.ResetPage(pageId)
				end,
			},

			favoursHeader = { type = "header", name = L["Buffing back"], order = 10, hidden = NoOthers },
			owedClassBuffsOnly = {
				type = "toggle",
				name = L["Only class buffs count as favours"],
				desc = L["Off: other things put on you count too, such as a heal over time or a shield."]
					.. " " .. L["The same goes for /thank people who buff me."],
				order = 11,
				width = "full",
				hidden = function() return NoOthers() and not (P().thankEmote or P().thankWhisper) end,
				disabled = function() return not (S().owed or P().thankEmote or P().thankWhisper) end,
				get = sGet,
				set = sSet,
			},
			-- Somebody who buffed you and already wears everything you could
			-- give them, with time to spare: off, nothing is offered and the
			-- favour is let go (Queue.lua, LetGoCovered); on, what they hold is
			-- refreshed to return it, as it was before a priest asked.
			repayCovered = {
				type = "toggle",
				name = L["Buff them back even when they already have my buff"],
				desc = L["Off: somebody who already has everything you could give, with time to spare, is let go. A buff they are missing, or one about to run out, is still offered."]
					.. "\n\n" .. L["On: the buff they already have is offered again."],
				order = 11.5,
				width = "full",
				hidden = NoOthers,
				disabled = function() return not S().owed end,
				get = fGet,
				set = fSet,
			},
			-- Most of these are a number of seconds. The window's box shows the
			-- unit itself (Layout.lua, units), and the label no longer says it;
			-- the dialog the window falls back to has no unit field, so each
			-- tooltip starts with the unit.
			reciprocateWindow = {
				type = "range",
				name = L["How long a favour stays on offer"],
				desc = L["In seconds."] .. " " .. L["Somebody you have not buffed back by then is let go."],
				order = 12,
				width = "double",
				hidden = NoOthers,
				min = 15,
				max = 600,
				step = 5,
				get = tGet,
				set = tSet,
			},
			reachableOnly = {
				type = "toggle",
				name = L["Let them go sooner if they have probably left"],
				desc = L["Manners can rarely tell whether somebody who buffed you is still in range, so they are let go after the time below."],
				order = 13,
				width = "full",
				hidden = NoOthers,
				get = fGet,
				set = fSet,
			},
			graceSeconds = {
				-- BuildQueue measures from the moment they buffed you, the one
				-- instant they were provably in range; nothing notices a player
				-- walking off.
				type = "range",
				name = L["Let them go after"],
				desc = L["In seconds."] .. " " .. L["Counted from their buff, not from when they walked off."],
				order = 14,
				min = 10,
				max = 180,
				step = 5,
				width = "double",
				hidden = NoOthers,
				disabled = function() return not F().reachableOnly end,
				get = tGet,
				set = tSet,
			},
			keepDebts = {
				type = "toggle",
				name = L["Keep favours through a /reload"],
				desc = L["Turning it off forgets what is already kept."],
				order = 15,
				width = "full",
				hidden = NoOthers,
				get = tGet,
				set = function(info, value)
					tSet(info, value)
					-- Off means gone, now. SaveDebts owns the stored debts,
					-- so it does the erasing too.
					ns.addon:SaveDebts()
				end,
			},

			timingHeader = { type = "header", name = L["Timing"], order = 20 },
			-- Per spell, deliberately: PickBuffFor is built on it, and it
			-- is what moves a priest off Fortitude and onto Divine Spirit
			-- on the very next scan. A right-click skips for its own length
			-- (skipSeconds, below).
			retryCooldown = {
				type = "range",
				name = L["Wait before trying the same spell on someone again"],
				desc = function()
					return L["In seconds."] .. " " .. L["In case the cast failed. How long a right-click skips someone is set on %s."]:format(Page.TabOf("advanced.skipSeconds") or "")
				end,
				order = 21,
				width = "double",
				min = 3,
				max = 60,
				step = 1,
				get = tGet,
				set = tSet,
			},
			skipSeconds = {
				type = "range",
				name = function() return HasClassBuffs() and L["A right-click skips someone for"] or L["A right-click skips something for"] end,
				desc = L["In seconds: how long right-clicking the prompt, or Skip for now under Who's next in the minimap button's menu, leaves that person, or your own buff, alone."]
					.. " " .. L["For longer, up to 30 minutes, type it in the box."],
				order = 21.5,
				width = "double",
				min = 3,
				-- The slider covers what people use; its box takes the rest.
				softMax = 600,
				max = 1800,
				step = 1,
				get = tGet,
				set = tSet,
			},
			ownSkipMinutes = {
				type = "range",
				name = L["A right-click skips my own buffs for"],
				-- The other length's page is named, read when the tooltip is: with
				-- Manners: My Buffs on, this slider is on My own buffs.
				desc = function()
					return L["In minutes: how long one of your own buffs is left alone after a right-click, or Skip for now under Who's next in the minimap button's menu. Skipping one food skips them all. At 0 it follows %s."]
						:format(Page.RefTo(L["A right-click skips someone for"], "advanced.skipSeconds"))
				end,
				order = 21.6,
				width = "double",
				hidden = NoOwnEntry,
				min = 0,
				max = 240,
				step = 1,
				bigStep = 5,
				get = tGet,
				set = tSet,
			},
			ownSkipChoices = {
				type = "toggle",
				name = L["After a right-click on my own buff, offer 15, 30, 45 or 60 minutes"],
				desc = L["Four small buttons come up under the prompt for a few seconds after the right-click. Press one to leave that buff alone that long instead, while you fish or craft for example."],
				order = 21.61,
				width = "full",
				hidden = NoOwnEntry,
				get = tGet,
				set = tSet,
			},
			scanInterval = {
				type = "range",
				name = L["Look for people every"],
				desc = L["In seconds."] .. " " .. L["0.4 by default."] .. " " .. L["Lower reacts faster and uses a little more CPU."],
				order = 22,
				width = "double",
				min = 0.1,
				max = 2,
				step = 0.1,
				get = tGet,
				set = tSet,
			},

			targetingHeader = { type = "header", name = L["Targeting"], order = 30, hidden = NoOthers },
			restoreTarget = {
				type = "toggle",
				name = L["Hand my target back afterwards"],
				desc = L["The prompt has to target someone to buff them; this puts your old target back."],
				order = 31,
				width = "full",
				-- Hidden, not disabled, like the strangers toggle: nothing
				-- on this page would put a /target in a Battle Shout macro.
				-- A press on yourself always hands your target back
				-- (STRATEGIES.self, Prompt/Macro.lua), so for a class whose
				-- only prompt is "You" this would be a switch that changes
				-- nothing.
				hidden = function() return NeverTargets() or NoOthers() end,
				get = fGetMacro,
				set = fSetMacro,
			},
			noTargetNote = {
				type = "description",
				order = 31.5,
				hidden = function() return not NeverTargets() end,
				name = "|cff888888" .. L["Everything you can offer is cast on yourself and heard by your party, so the prompt never takes your target and has none to hand back."]
					.. "|r\n",
			},

			exactPosHeader = { type = "header", name = L["Exact position and size"], order = 40 },
			x = { type = "range", name = L["Left / right"], order = 41, min = -2000, max = 2000, step = 1, get = pGet, set = pSet },
			y = { type = "range", name = L["Up / down"], order = 42, min = -2000, max = 2000, step = 1, get = pGet, set = pSet },

			wordingHeader = { type = "header", name = L["Words on the prompt"], order = 50 },
			-- Above the box it explains, so it is read first.
			formatHelp = {
				type = "description",
				order = 51,
				name = L["Placeholders: {name} their name, {reason} why, {count} how many others are waiting, {class} their class, {buff} the spell, {time} time left on their buff (top-ups only)."]
					.. "\n|cff888888"
					.. L["The second line always shows the reason."]
					.. "|r\n",
			},
			format = {
				type = "input",
				name = L["First line"],
				order = 52,
				width = "full",
				get = pGet,
				-- An empty first line is a prompt that names nobody, and the
				-- load-time repair would put the default back anyway: it
				-- snaps back here, so what the box shows is what is kept.
				set = function(info, value)
					if not ns.UsableFormat(value) then
						value = ns.defaults.profile.prompt.format
					end
					pSet(info, value)
				end,
			},
			-- The second line, in the order the queue ranks people.
			reasonTarget = {
				type = "input",
				name = L["For my target"],
				order = 53,
				hidden = NoOthers,
				get = pGet,
				set = pSet,
			},
			reasonOwed = { type = "input", name = L["For someone who buffed me"], order = 54, hidden = NoOthers, get = pGet, set = pSet },
			reasonAsked = {
				type = "input",
				name = L["For someone who asked in chat"],
				order = 55,
				hidden = NoOthers,
				get = pGet,
				set = pSet,
			},
			-- Between the two it sits between in the queue.
			reasonSelf = {
				type = "input",
				name = L["For my own buff"],
				order = 55.5,
				hidden = NoOwnEntry,
				get = pGet,
				set = pSet,
			},
			reasonGroup = { type = "input", name = L["For my group"], order = 56, hidden = NoOthers, get = pGet, set = pSet },
			reasonNearby = { type = "input", name = L["For a passer-by"], order = 57, hidden = NoOthers, get = pGet, set = pSet },
			reasonRefresh = {
				type = "input",
				name = L["For a top-up"],
				desc = L["{time} is how long theirs has left."],
				order = 58,
				get = pGet,
				set = pSet,
			},
			reasonUnknown = {
				type = "input",
				name = L["When the game hides their buffs"],
				order = 59,
				-- Your own buffs are never offered on a reading the game
				-- withholds, so this line is only ever about somebody else.
				hidden = NoOthers,
				get = pGet,
				set = pSet,
			},
		},
	}
end
