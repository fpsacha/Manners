-- Manners: My Buffs -- option controls owned by the optional module.

local api = assert(MannersAPI, 'Manners is required')
local ns = assert(api:ModuleContext('mybuffs'), 'Manners module API is missing')
local L, Page = ns.L, ns.OptionsPage
local InCombatLockdown = _G.InCombatLockdown
local function S() return api:GetProfile().sources end
local function sGet(info) return S()[info[#info]] == true end
local function sSet(info, value) S()[info[#info]] = value == true end

local function NothingForSelf()
	-- Well Fed is a family of every class on a client that has it, bags or
	-- none; a flask in the bags, switched off, is no known family yet: their
	-- switches are under Myself all the same (Page.BaggedShown; a retail
	-- warrior's flask, whose shout is no buff of his own).
	return #ns.SelfBuffs() == 0 and #ns.KnownOwnFamilies() == 0 and not Page.BaggedSwitchShown()
end

-- The family dropdown's Automatic, saying what it would pick right now, in
-- plain words, from the same answer the scan uses (ns.OwnAutoPick).
local function OwnAutoLabel(family)
	local spell, why = ns.OwnAutoPick(family)
	if why == "tank" or why == "notank" then return L["Automatic (only while I'm the tank)"] end
	-- Passing over one somebody else of your class has on you: no one spell
	-- to name for long, since theirs comes and goes.
	if why == "covered" then return L["Automatic"] end
	local name = spell and ns.BuffName(spell)
	if not name then return L["Automatic"] end
	if why == "last" then return L["Automatic (%s, the one you had up last)"]:format(name) end
	if why == "dungeon" then return L["Automatic (%s, in a dungeon or raid)"]:format(name) end
	if why == "world" then return L["Automatic (%s, outside dungeons and raids)"]:format(name) end
	if why == "best" then return L["Automatic (%s, the best you can use now)"]:format(name) end
	return L["Automatic (%s, until you have put one up)"]:format(name)
end

-- The same while its list is shut: the spell alone, without why.
function Page.OwnAutoShort(family)
	local spell, why = ns.OwnAutoPick(family)
	local name = why ~= "tank" and why ~= "notank" and why ~= "covered" and spell and ns.BuffName(spell)
	return name and L["Automatic (%s)"]:format(name) or nil
end

-- The choices a family's dropdown lists: the spells you know, or for a
-- mage's scrolls every one of them, so a pick stays on the list while you
-- have none of it left. A weapon enhancement has dozens to a family, so its
-- list is the ones your bags hold and the one picked, which stays while the
-- bags are empty of it.
local function OwnChoice(family, spell)
	if family.enhance then
		local picks = ns.db.profile.ownBuffs.pick
		return ns.OwnSpellKnown(spell) or (type(picks) == "table" and picks[family.key] == spell.key)
	end
	return family.scroll or ns.OwnSpellKnown(spell)
end

-- A flask, an elixir or a scroll (Buffs.lua, consumable): whether any of the
-- family is in the bags, asked of the client only for the page, and what its
-- switch says it does.
local Consumable = {}
function Consumable.Held(family)
	local count = C_Item and C_Item.GetItemCount
	if type(count) ~= "function" then return false end
	for _, spell in ipairs(family.spells) do
		local n = ns.plain(count(spell.item))
		if type(n) == "number" and n > 0 then return true end
	end
	return false
end
function Consumable.Desc(family)
	if family.key == "flask" then
		return L["Reminds you to drink a flask when none is on you and one is in your bags. The best you can use comes first."]
	elseif family.slot then
		-- Burning Crusade and Mists: a family a slot (Buffs.lua, CONSUME).
		local text = family.slot == "guardian"
			and L["Reminds you to drink a guardian elixir when none is on you and one is in your bags. The best you can use comes first. A flask counts as both elixirs."]
			or L["Reminds you to drink a battle elixir when none is on you and one is in your bags. The best you can use comes first. A flask counts as both elixirs."]
		-- Mists: a scroll takes one of the two slots (Buffs.lua, slotScrolls).
		if family.slotScrolls then
			text = text .. " " .. L["A scroll counts as a battle or a guardian elixir, as its own tooltip says."]
		end
		return text
	elseif family.key == "awareness" then
		-- Forever's Magical Awareness (Buffs.lua, onByDefault).
		return L["Reminds you to use the item in your bags that gives it, when it is not on you."]
	elseif family.key == "elixir" then
		return L["Reminds you to drink an elixir when none is on you and one is in your bags. The best you can use comes first."]
	end
	local text = L["Reminds you to use a scroll on yourself when its buff is missing and one is in your bags. The best you can use comes first."]
	-- Intellect, Stamina and Spirit where a class buff gives the same stat.
	ns.ConsumableAuras(family)
	if family.classBuff then
		text = text .. " " .. L["Not while a class buff of the same stat is on you."]
	end
	return text
end

-- Whether the Scrolls switch is shown: on a client where your class has a
-- scroll (Buffs.lua, isScroll; never retail), while it is off, so it can be
-- turned on again, or while the switch of any scroll is shown: a stat scroll
-- switched on or in the bags, a mage's familiar or imbue in the bags.
local function ScrollSwitchShown()
	if not ns.HasScrollFamilies() then return false end
	if ns.db.profile.ownBuffs.scrolls == false then return true end
	for _, family in ipairs(ns.GetOwnFamilies() or {}) do
		if family.isScroll and family.consumable and (ns.OwnPick(family) ~= "off" or Consumable.Held(family)) then
			return true
		end
	end
	for _, family in ipairs(ns.KnownOwnFamilies()) do
		if family.isScroll then return true end
	end
	return false
end

-- Whether a spell's own switch is out of sight: the spell not known, or its
-- family's reminder off or kept to another spell of it by name, where the switch
-- would change nothing.
local function Moot(spellKey, familyKey)
	local spell, family = ns.FindOwnSpell(spellKey), ns.FindOwnFamily(familyKey)
	if not (spell and family and ns.OwnSpellKnown(spell)) then return true end
	local pick = ns.OwnPick(family)
	return pick ~= "auto" and pick ~= spellKey
end

-- A switch under a reminder wears no icon of its own (Widgets.lua, W.Image, which
-- would find the spell its words name): the reminder above it has it.
local function NoIcon() end

-- A spell's own "only when an enemy is near" switch (Buffs.lua, `foe`: the
-- key under ownBuffs), on unless turned off.
local function OwnFoeSwitch(spellKey, familyKey, key, name, order)
	return {
		type = "toggle",
		name = name,
		desc = L["On: it is offered only when your target is an enemy you can attack, or an enemy with a nameplate is within about 20 yards of you. Against nobody it only costs mana."],
		order = order,
		width = "full",
		image = NoIcon,
		hidden = function() return Moot(spellKey, familyKey) end,
		disabled = function() return not S().self end,
		get = function() return ns.db.profile.ownBuffs[key] ~= false end,
		set = function(_, value)
			ns.db.profile.ownBuffs[key] = value == true
			ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
		end,
	}
end

-- One control per family of your class's own buffs, under "Myself" on Who to
-- buff: a dropdown where there is a choice (Automatic, each spell you know,
-- Don't remind me), a checkbox for a spell alone. Made for every family of
-- every class on this client and hidden but for your class's and the ones you
-- know, so learning an aspect mid-session shows it without a reload.
local function AddOwnControls(args)
	local order = 15.2
	local classes = {}
	for class in pairs(ns.OWN_BUFFS or {}) do classes[#classes + 1] = class end
	table.sort(classes)
	for _, class in ipairs(classes) do
		for _, family in ipairs(ns.OWN_BUFFS[class]) do
			-- The player's own added spells (OwnSpells.lua, `custom`), always last,
			-- have no control of their own: their rows are Add a spell of my own's.
			if family.custom then break end
			-- A family of several classes (tracking, a stone) is made once for each,
			-- and the last stands; a thousandth apiece keeps every one of them
			-- inside 15.2x, ahead of ownCities at 15.9.
			order = order + 0.001
			local pick = function() return (ns.OwnPick(family)) end
			local write = function(_, value)
				ns.db.profile.ownBuffs.pick[family.key] = value
				-- Food (and the sleeping bag) is counted in the bags only while
				-- its switch is on.
				if family.bagged and ns.ForgetScrolls then ns.ForgetScrolls() end
				-- Nor a reagent (a Soul Shard for a stone to make).
				if (family.reagent or family.holds) and ns.ForgetScrolls then ns.ForgetScrolls() end
				-- The prompt follows at once rather than at the next scan.
				ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
			end
			local control = {
				order = order,
				width = "full",
				hidden = function()
					-- Every scroll's switch goes while Scrolls is off, its pick kept.
					if ns.ScrollsOff(family) then return true end
					-- Shown bags or none: food is not counted until it is switched on.
					if family.food then return false end
					-- A companion pet: shown while one is in the bags or the journal,
					-- or switched on (Options/Shared.lua, BaggedHeld).
					if family.pet then return pick() == "off" and not Page.BaggedHeld(family) end
					-- The sleeping bag, which few have: shown while it is in the
					-- bags or switched on. Asked of the client only here.
					if family.rest then
						if pick() ~= "off" then return false end
						local count = C_Item and C_Item.GetItemCount
						local n = type(count) == "function" and ns.plain(count(family.spells[1].item)) or nil
						return not (type(n) == "number" and n > 0)
					end
					-- A flask, an elixir or a scroll: the same, for any of its items.
					-- One on by default (Buffs.lua, onByDefault: Magical Awareness) only
					-- while its item is in the bags: on, it would show to every class.
					if family.onByDefault then return not Consumable.Held(family) end
					if family.consumable then return pick() == "off" and not Consumable.Held(family) end
					for _, known in ipairs(ns.KnownOwnFamilies()) do
						if known == family then return false end
						-- A warlock's Firestone or Spellstone while making one is on, stone
						-- or none: made, it is offered only with this on too.
						if known.makes == family.key and ns.OwnPick(known) ~= "off" then return false end
					end
					return true
				end,
				disabled = function() return not S().self end,
				-- The one picked, what Automatic would offer now, or its first: every
				-- reminder has an icon.
				icon = function()
					local _, spell = ns.OwnPick(family)
					spell = spell or ns.OwnAutoPick(family) or family.spells[1]
					local info = spell and ns.BuffInfo(spell)
					local icon = info and ns.plain(info.icon)
					if not icon and spell and spell.item then icon = ns.plain(ns.safecall(C_Item and C_Item.GetItemIconByID, spell.item)) end
					return icon or family.pet and "Interface\\Icons\\INV_Box_PetCarrier_01" or nil
				end,
			}
			if (#family.spells > 1 or family.tank) and not family.bagged then
				control.type = "select"
				control.name = function() return family.food and L["Food (Well Fed)"] or ns.OwnFamilyLabel(family) end
				control.desc = function()
					if family.tank then
						return L["Automatic reminds you while your group role is tank, or, when you are alone, while your talents are a tank's; Always reminds you whenever it is not up."]
					end
					-- Fire Ward or Frost Ward (Buffs.lua, brief): outside a fight only.
					if family.brief then return L["Reminds you when no ward is on you, outside a fight only. Automatic takes the one you had up last, or the first you know."] end
					if family.enhance then
						-- A poison keeps the kind last on its hand (Buffs.lua, byLine);
						-- the rest take the best (Core.lua, Best).
						if family.byLine then
							return L["Reminds you when the weapon in your %s has nothing on it and a poison in your bags fits. Automatic takes the kind you had on it last, at the best rank for your level; pick one by name to keep to it."]
								:format(ns.HandName(family.slot))
						end
						return L["Reminds you when the weapon in your %s has nothing on it and something in your bags fits. Automatic takes the best for your level, weapon and talents; pick one by name to keep to it."]
							:format(ns.HandName(family.slot))
					end
					-- A shaman's imbues are spells, with no scroll to name (Buffs.lua, shamanimbue).
					if family.imbue and not family.spells[1].item then
						-- Retail's off hand, and a paladin's rites (Buffs.lua, MAINLINE_OWN).
						if family.slot == 17 then
							return L["Reminds you when no imbue is on the weapon or shield in your off hand. Automatic takes the first of these you know."]
						elseif family.key ~= "shamanimbue" then
							return L["Reminds you when no imbue is on the weapon in your main hand. Automatic takes the first of these you know."]
						end
						return L["Reminds you when no imbue is on the weapon in your main hand. Automatic takes the first of these you know, Windfury ahead of the rest."]
					end
					-- Making a Firestone or Spellstone (Buffs.lua, makes).
					if family.makes then
						local stone = ns.FindOwnFamily(family.makes)
						return L["Reminds you to make a stone when none is in your bags or on the weapon in your main hand and a Soul Shard is in your bags. Turn on %s as well to be reminded to put it on. Automatic makes the kind your talents favour, else the kind you used last."]
							:format(stone and ns.OwnFamilyLabel(stone) or "")
					end
					if family.imbue then
						return L["Reminds you when the weapon in your main hand has nothing on it and a scroll in your bags fits. Automatic takes the best for your talents, level and weapon; pick one by name to keep to it."]
					elseif family.scroll then
						return L["Reminds you when no familiar is with you and a scroll for one is in your bags. Automatic takes the best your level allows."]
					end
					local text = L["Reminds you when none of these is up. Automatic takes the one you had up last; pick one to always be reminded of that one."]
					-- Demonic Sacrifice with Demonic Pact known (Buffs.lua, splitTo):
					-- Soul Link has moved to a switch of its own.
					local split = family.splitTo and ns.FindOwnFamily(family.splitTo)
					if split and ns.OwnSpellKnown(split.spells[1]) then
						return L["Reminds you when it is not up. With Demonic Pact, %s has a switch of its own below and is reminded of too."]
							:format(ns.BuffName(split.spells[1]))
					end
					-- A mage before any armor has been up: where Automatic
					-- goes, both ways, while that is what it is doing.
					local dungeon = family.dungeon and ns.FindOwnSpell(family.dungeon)
					local _, why = ns.OwnAutoPick(family)
					if dungeon and ns.OwnSpellKnown(dungeon) and (why == "dungeon" or why == "world") then
						for _, spell in ipairs(family.spells) do
							if spell ~= dungeon and ns.OwnSpellKnown(spell) and not spell.neverAuto then
								return text .. " " .. L["Until you have had one up: %s in a dungeon or raid, %s elsewhere."]
									:format(ns.BuffName(dungeon), ns.BuffName(spell))
							end
						end
					end
					return text
				end
				control.values = function()
					local values = { auto = OwnAutoLabel(family), off = L["Don't remind me"] }
					for _, spell in ipairs(family.spells) do
						if OwnChoice(family, spell) then
							values[spell.key] = family.tank and L["Always"] or ns.BuffName(spell)
						end
					end
					return values
				end
				-- Automatic, the spells in the table's order, Don't remind me:
				-- AceConfig would sort them by their translated names.
				control.sorting = function()
					local sorted = { "auto" }
					for _, spell in ipairs(family.spells) do
						if OwnChoice(family, spell) then sorted[#sorted + 1] = spell.key end
					end
					sorted[#sorted + 1] = "off"
					return sorted
				end
				control.get = pick
				control.set = write
			else
				control.type = "toggle"
				control.name = function() return family.food and L["Food (Well Fed)"] or ns.OwnFamilyLabel(family) end
				control.desc = family.consumable and function() return Consumable.Desc(family) end
					or family.food
					and L["Reminds you to eat when Well Fed is not on you and food that gives it is in your bags. A food you keep for something else, a fishing food say, can be ticked under %s."]
						:format(L["Never remind me about"])
					-- Mists and retail: the journal alone, no pet is used from the bags.
					or family.pet and family.journal and #family.spells == 0
					and L["Keeps a companion pet out: Manners brings one out of your pet journal by itself. Not in fights, pet battles, dungeons, raids, battlegrounds or arenas, nor while you are mounted, stealthed or flying. Put it away and none comes until you bring one out yourself."]
					or family.pet and family.journal
					and L["Keeps a companion pet out: Manners brings one out of your pet journal by itself, and one from your bags comes up on the prompt. Not in fights, dungeons, raids, battlegrounds or arenas, nor while you are mounted, stealthed or flying. Put it away and none comes until you bring one out yourself."]
					or family.pet
					and L["Reminds you to bring out a companion pet when none is out and one is in your bags. Not in fights, dungeons, raids, battlegrounds or arenas, nor while you are mounted, stealthed or flying. Put it away and none is offered until you bring one out yourself."]
					or family.rest
					and function()
						local desc = L["Reminds you to lay down your Cozy Sleeping Bag when Well-Rested is not on you and the bag is in your bags. Not at the level cap, where there is no experience to gain."]
						-- Where one press cannot lay it at your feet (Prompt/Macro.lua).
						if ns.caps.conditionalTargeting then return desc end
						return desc .. " " .. L["The sleeping bag needs a place: after the press, click the ground where it should go. With a controller, click with its cursor."]
					end
					-- Mana Shield (Buffs.lua, brief): outside a fight only.
					or family.brief
					and L["Reminds you when it is not on you, outside a fight only."]
					-- A mana gem to conjure (Buffs.lua, bestItem).
					or family.holds and family.bestItem
					and L["Reminds you to conjure a mana gem when the best one you know is not in your bags. Outside a fight only."]
					-- A Soulstone to make (Buffs.lua, soulstone): making it only.
					or family.soulstone
					and L["Reminds you to make a Soulstone when none is in your bags and a Soul Shard is. It only makes the stone; putting it on someone is up to you. Outside a fight only."]
					-- A healthstone to make (Buffs.lua, holds): off until ticked, since 1.12.
					or family.holds and (family.reagent
						and L["Reminds you to make a healthstone when none is in your bags and a Soul Shard is. Outside a fight only."]
						or L["Reminds you to make a healthstone when none is in your bags. Outside a fight only."])
					or family.optIn
					and L["Reminds you when it is not on you, whoever cast it."]
					-- Forever's Find Treasure (Buffs.lua, onceUp): nothing until it has been up.
					or family.onceUp
					and L["Reminds you when it is not up, once you have had it up yourself."]
					-- Unending Breath on yourself (Buffs.lua, swimming).
					or family.swimming
					and L["Reminds you while you are swimming and it is not on you, whoever cast it. Never on dry land."]
					or family.form
					and L["Reminds you when you are not in it, and never while you are in another form."]
					-- Forever's Soul Link beside Demonic Sacrifice (Buffs.lua, pact).
					or family.pact
					and L["Reminds you when it is not up and a demon is out. With Demonic Pact it stands beside Demonic Sacrifice, which is reminded of first: the sacrifice takes the demon Soul Link needs."]
					or L["Reminds you when it is not up."]
				control.get = function() return pick() ~= "off" end
				control.set = function(info, value) write(info, value and "auto" or "off") end
			end
			args["own_" .. family.key] = control
			-- A paladin's aura beside another paladin's copy of it, right under it.
			if family.swapDoubled then
				args.ownAuraSwap = {
					type = "toggle",
					name = L["Change my aura when another paladin has the same one"],
					desc = L["Off: your aura is left alone while it is up. On: when another paladin's copy of your aura is on you too, Manners offers the next aura you know that nobody gives you. Only with Automatic."],
					order = order + 0.0005,
					width = "full",
					image = NoIcon,
					-- With the aura's own control: a paladin's, while an aura is known.
					hidden = function(info) return control.hidden(info) end,
					disabled = function() return not S().self or pick() ~= "auto" end,
					get = function() return ns.db.profile.ownBuffs.auraSwap == true end,
					set = function(_, value)
						ns.db.profile.ownBuffs.auraSwap = value == true
						ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
					end,
				}
			end
			-- A mana gem's own switch, right under it: one of every kind, for whoever
			-- can make more than one (GitHub issue 158).
			if family.bestItem and #family.spells[1].ranks > 1 then
				local gem = family.spells[1]
				args.ownEveryGem = {
					type = "toggle",
					name = L["Every kind of mana gem I can make"],
					desc = L["On: it keeps one mana gem of each kind you can make in your bags, the best first. Off: only the best one."],
					order = order + 0.0005,
					width = "full",
					image = NoIcon,
					hidden = function()
						if Moot(gem.key, family.key) or pick() == "off" then return true end
						local known = (ns.BuffInfo(gem) or {}).ranksKnown
						return not known or next(known, next(known)) == nil
					end,
					disabled = function() return not S().self end,
					get = function() return ns.db.profile.ownBuffs.everyGem == true end,
					set = function(_, value)
						ns.db.profile.ownBuffs.everyGem = value == true
						if ns.ForgetScrolls then ns.ForgetScrolls() end
						ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
					end,
				}
			end
			-- Righteous Fury's own switch, right under it: no reminder alone.
			if family.tank then
				args.ownFuryGroup = {
					type = "toggle",
					name = L["Righteous Fury only when I'm in a group"],
					desc = L["On: Automatic no longer reminds you while you are in no party or raid, whatever your talents. In a group it reminds you while your role is tank."],
					order = order + 0.0005,
					width = "full",
					image = NoIcon,
					hidden = function()
						local spell = ns.FindOwnSpell("righteousfury")
						return not (spell and ns.OwnSpellKnown(spell))
					end,
					disabled = function() return not S().self or pick() ~= "auto" end,
					get = function() return ns.db.profile.ownBuffs.furyGroup == true end,
					set = function(_, value)
						ns.db.profile.ownBuffs.furyGroup = value == true
						ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
					end,
				}
			end
		end
	end

	-- The spells of a family of several that can be left out one by one, for
	-- those you know: ticked, never offered. Under the families and above
	-- ownCities (15.9). Hidden while there is nothing to tick.
	-- Food has a list of its own, right under Well Fed (own_leave_food): the
	-- same ticks (ownBuffs.leave), shown where they belong.
	local function LeaveChoices(food)
		local values = {}
		for _, family in ipairs(ns.KnownOwnFamilies()) do
			if ns.OwnLeaveable(family) and (family.food and true or false) == (food == true) then
				for _, spell in ipairs(family.spells) do
					if ns.OwnSpellKnown(spell) then values[spell.key] = ns.BuffName(spell) end
				end
			end
		end
		return values
	end
	local function LeaveSet(_, key, on)
		ns.db.profile.ownBuffs.leave[key] = on and true or false
		-- The prompt follows at once rather than at the next scan.
		ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
	end
	local function LeaveGet(_, key) return ns.db.profile.ownBuffs.leave[key] == true end
	args.own_leave = {
		type = "multiselect",
		name = L["Never remind me about"],
		desc = L["Ticked spells are left out of Automatic and never offered, even one you picked above. The others of their kind still are."],
		order = 15.8,
		hidden = function() return next(LeaveChoices()) == nil end,
		disabled = function() return not S().self end,
		values = function() return LeaveChoices() end,
		get = LeaveGet,
		set = LeaveSet,
	}
	-- The foods to leave out, under Well Fed, while it is on.
	args.own_leave_food = {
		type = "multiselect",
		name = L["Never remind me about"],
		desc = L["Ticked spells are left out of Automatic and never offered, even one you picked above. The others of their kind still are."],
		order = 15.79,
		hidden = function()
			local family
			for _, f in ipairs(ns.KnownOwnFamilies()) do
				if f.food then family = f end
			end
			return not S().self or not family or ns.OwnPick(family) == "off" or next(LeaveChoices(true)) == nil
		end,
		disabled = function() return not S().self end,
		values = function() return LeaveChoices(true) end,
		get = LeaveGet,
		set = LeaveSet,
	}
	-- Elixirs to keep up at once (Classic Era, Forever: Buffs.lua, `keep`;
	-- ownBuffs.elixirKeep), under the elixir switch while it is on Automatic:
	-- those in the bags, and any already ticked.
	local function KeepFamily()
		for _, family in ipairs(ns.GetOwnFamilies() or {}) do
			if family.keep then return family end
		end
		return nil
	end
	local function KeepChoices()
		local values, family = {}, KeepFamily()
		local ticks = ns.db.profile.ownBuffs.elixirKeep
		for _, spell in ipairs(family and family.spells or {}) do
			if ns.OwnSpellKnown(spell) or (type(ticks) == "table" and ticks[spell.key] == true) then
				values[spell.key] = ns.BuffName(spell)
			end
		end
		return values
	end
	args.own_elixirkeep = {
		type = "multiselect",
		name = L["Elixirs to keep up"],
		desc = L["Tick the elixirs you want on you at once: Manners reminds you of each ticked one that is in your bags and not on you, one at a time. With none ticked, any one elixir on you will do, the best you can use first."],
		order = 15.797,
		hidden = function()
			local family = KeepFamily()
			return not family or ns.OwnPick(family) ~= "auto" or next(KeepChoices()) == nil
		end,
		disabled = function() return not S().self end,
		values = function() return KeepChoices() end,
		get = function(_, key)
			local ticks = ns.db.profile.ownBuffs.elixirKeep
			return type(ticks) == "table" and ticks[key] == true
		end,
		set = function(_, key, on)
			local own = ns.db.profile.ownBuffs
			if type(own.elixirKeep) ~= "table" then own.elixirKeep = {} end
			own.elixirKeep[key] = on and true or nil
			-- Two kept as one (db.char.elixirClash) part again with either tick:
			-- the way back from a pair wrongly taken for not stacking.
			ns.ForgetElixirClash(key)
			-- The prompt follows at once rather than at the next scan.
			ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
		end,
	}
end

local function AddOwnSpellControls(args)
	local OS = ns.OwnSpells
	args.ownBriefNote = {
		type = "description",
		fontSize = "medium",
		order = 15.2999,
		name = L["Mana Shield, Ice Barrier and the wards are reminded outside a fight only."],
		-- While one of them is on: off, there is nothing to warn of.
		hidden = function()
			for _, family in ipairs(ns.KnownOwnFamilies()) do
				if family.brief and ns.OwnPick(family) ~= "off" then return false end
			end
			return true
		end,
	}
	if not OS then return end
	args.ownSpellNote = {
		type = "description",
		fontSize = "medium",
		order = 15.85,
		name = L["Type a spell, or an item, toy or worn trinket that gives you a buff, and press Enter. Manners then reminds you of it like your other buffs. Up to ten for this character."],
	}
	args.ownSpellAdd = {
		type = "input",
		name = L["Add a spell or an item"],
		desc = L["A spell as your spellbook shows it, an item as your bags show it, or its id. Shift-click an item or a toy into the box. Press Enter to add it."],
		order = 15.851,
		width = "full",
		disabled = function() return InCombatLockdown() end,
		-- Always empty, as Never offer's box: the answer is the line under it.
		get = function() return "" end,
		set = function(_, value) OS.Add(value) end,
	}
	args.ownSpellSaid = {
		type = "description",
		fontSize = "medium",
		order = 15.852,
		name = function() return OS.Said() or "" end,
		hidden = function() return OS.Said() == nil end,
	}
	for i = 1, OS.MAX do
		args["ownSpell" .. i] = {
			type = "execute",
			order = 15.853 + i / 10000,
			width = "full",
			name = function()
				local row = OS.List()[i]
				return row and L["Remove %s"]:format(OS.Label(row)) or ""
			end,
			desc = L["Stop reminding you of it and take it off the list. You can add it again."],
			hidden = function() return OS.List()[i] == nil end,
			disabled = function() return InCombatLockdown() end,
			func = function() OS.Remove(i) end,
		}
	end
end

-- The tooltip of a switch that takes your consumables together (Core.lua,
-- ns.OwnItemsHeldToDungeons): where the client has Magical Awareness it goes with
-- them, though its items are never used up, and nothing else said so.
local function AwarenessToo(text)
	return function()
		local family = ns.FindOwnFamily("awareness")
		if not family then return text end
		return text .. " " .. L["%s is held back with your consumables too."]:format(ns.OwnFamilyLabel(family))
	end
end

local function AddSelfControls(args)
	local entries = {
-------------------------------------------------- myself
			-- You, last, as the queue ranks you: behind favours and requests,
			-- ahead of your group. Its own heading, with everything about you
			-- under the one switch: your group buff, then only your class's
			-- own buffs you know (AddOwnControls), then where. Hidden, not
			-- disabled, like the passer-by switch: nothing on this page makes
			-- a shout go on you alone.
			myselfHeader = { type = "header", name = L["Myself"], order = 15, hidden = NothingForSelf },
			self = {
				type = "toggle",
				name = L["Remind me when my own buff is missing"],
				desc = function()
					-- A hunter gives nobody anything, so his are the ones
					-- below alone.
					if #ns.KnownOwnFamilies() > 0 and #ns.SelfBuffs() == 0 then
						return L["Offers you your own buffs, the ones below, when one is missing. A press casts it on you: your target stays as it is, and no line is said."]
					elseif #ns.KnownOwnFamilies() > 0 then
						return L["Offers you your own buffs too, the ones below and the one you give others, when one is missing. A press casts it on you: your target stays as it is, and no line is said."]
					end
					return L["Offers you your own buff too, when it is missing or, with top-ups on, running low. A press casts it on you: your target stays as it is, and no line is said."]
				end,
				order = 15.1,
				width = "full",
				hidden = NothingForSelf,
				get = sGet,
				-- On the trail too, as the prompt's own Never is (Queue.lua,
				-- StopOfferingSelf): a report then says how the reminders went off.
				set = function(info, value)
					sSet(info, value)
					ns.Trail("switch", ("Remind me when my own buff is missing switched %s on its page"):format(value and "on" or "off"))
				end,
			},
			-- The families sit at 15.2x (AddOwnControls), and this under them.
			ownCities = {
				type = "toggle",
				name = L["Remind me of my own buffs in cities and inns"],
				desc = L["Off: your own buffs are not offered while you are in a city or an inn."],
				order = 15.9,
				width = "full",
				hidden = NothingForSelf,
				disabled = function() return not S().self end,
				get = function() return ns.db.profile.ownBuffs.inCities == true end,
				set = function(_, value)
					ns.db.profile.ownBuffs.inCities = value
					ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
				end,
			},

			ownDungeons = {
				type = "toggle",
				name = L["Consumables only in dungeons and raids"],
				desc = AwarenessToo(L["On: the reminder for an oil or a stone for your weapon, for food, and for a flask, an elixir or a scroll comes up only in a dungeon or a raid, not out in the world. Poisons and fishing lures are not held back."]),
				order = 15.95,
				width = "full",
				hidden = NothingForSelf,
				disabled = function() return not S().self end,
				get = function() return ns.db.profile.ownBuffs.itemsInDungeons == true end,
				set = function(_, value)
					ns.db.profile.ownBuffs.itemsInDungeons = value
					ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
				end,
			},

			-- Food still comes up out in the world while the rest waits for a
			-- dungeon (GitHub issue 37). Greyed while the switch above is off.
			ownFoodOutside = {
				type = "toggle",
				name = L["Food still offered outside dungeons and raids"],
				desc = L["On: food for Well Fed still comes up out in the world, while weapon stones and oils, flasks, elixirs and scrolls keep waiting for a dungeon or a raid. Only matters while Consumables only in dungeons and raids is on."],
				order = 15.9502,
				width = "full",
				hidden = NothingForSelf,
				disabled = function() return not S().self or ns.db.profile.ownBuffs.itemsInDungeons ~= true end,
				get = function() return ns.db.profile.ownBuffs.foodOutside == true end,
				set = function(_, value)
					ns.db.profile.ownBuffs.foodOutside = value == true
					ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
					if ns.Supplies then ns.Guard("consumables button", ns.Supplies.Refresh, ns.Supplies) end
				end,
			},

			-- Your own consumables after everybody else (Queue.lua, PRIORITY.selfLast):
			-- asked for on CurseForge by a player who buffs others in a busy place
			-- and keeps the food and stones for later.
			ownItemsLast = {
				type = "toggle",
				name = L["My consumables after everybody else"],
				desc = AwarenessToo(L["On: your own food, weapon stones and oils, flasks, elixirs and scrolls wait until nobody else needs a buff from you. In a busy place you buff other people first and keep your own for later."]),
				order = 15.9505,
				width = "full",
				hidden = NothingForSelf,
				disabled = function() return not S().self end,
				get = function() return ns.db.profile.ownBuffs.itemsLast == true end,
				set = function(_, value)
					ns.db.profile.ownBuffs.itemsLast = value == true
					ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
				end,
			},

			-- Your own uses with a cast held while you move (Core.lua, CutByMoving), asked
			-- for on GitHub (issue 31): off, they stay on the prompt on the run.
			ownHoldMoving = {
				type = "toggle",
				name = L["Hold my consumables while I move"],
				desc = L["On: food, a weapon stone or oil and anything else of yours that takes a cast leave the prompt while you move, and come back a moment after you stop. Off: they stay, but the game may refuse or cut short a press on the run, and food may be wasted."],
				order = 15.9506,
				width = "full",
				hidden = NothingForSelf,
				disabled = function() return not S().self end,
				get = function() return ns.db.profile.ownBuffs.holdMoving ~= false end,
				set = function(_, value)
					ns.db.profile.ownBuffs.holdMoving = value == true
					ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
					if ns.Supplies then ns.Guard("consumables button", ns.Supplies.Refresh, ns.Supplies) end
				end,
			},

			-- Which pet the journal brings out (Companion.lua): Forever, with the
			-- companion pet switched on.
			ownPetChoice = {
				type = "select",
				name = L["Which pet"],
				desc = L["The pet Manners brings out of your pet journal: the one you had out last, a random favourite, any pet, or one of your pets by name. With none out last, a favourite; with no favourites, any pet."],
				order = 15.951,
				width = "full",
				-- The three ways to choose, then every pet of the journal by name
				-- (Companion.lua, Pet.Choices), read as the page is drawn.
				values = function()
					return (ns.Pet.Choices({ last = L["The one I had out last"], favourite = L["A random favourite"],
						random = L["Any pet"] }, { "last", "favourite", "random" }))
				end,
				sorting = function()
					return select(2, ns.Pet.Choices({}, { "last", "favourite", "random" }))
				end,
				hidden = function()
					local family = ns.Pet and ns.Pet.Family()
					return not (family and family.journal and ns.OwnPick(family) ~= "off")
				end,
				disabled = function() return not S().self end,
				-- A pet chosen by name that the journal no longer lists reads as
				-- what Manners then does: the one out last.
				get = function()
					local choice = ns.db.profile.ownBuffs.petChoice
					if type(choice) == "string" and choice:match(ns.Pet.PICKED) then
						local listed = select(2, ns.Pet.Choices({}, {}))
						for _, key in ipairs(listed) do
							if key == choice then return choice end
						end
						return "last"
					end
					return choice
				end,
				set = function(_, value) ns.db.profile.ownBuffs.petChoice = value end,
			},

			-- Which food Well Fed reminds you to eat (Core.lua, FoodByChoice), asked
			-- for on CurseForge: the best, the weakest first, or one in the bags by
			-- name. Under Well Fed, while it is on.
			ownFoodChoice = {
				type = "select",
				name = L["Which food"],
				desc = L["Which food you are reminded of when you carry several. The weakest first uses up your cheaper food. The one I have fewest of finishes small stacks and frees a bag slot. Or pick a food by name. One ticked under Never remind me about is never picked."],
				order = 15.795,
				width = "full",
				values = function()
					local values = { best = L["The best one I can eat"], weakest = L["The weakest first"], fewest = L["The one I have fewest of"] }
					for _, family in ipairs(ns.KnownOwnFamilies()) do
						if family.food then
							for _, spell in ipairs(family.spells) do
								if ns.OwnSpellKnown(spell) then values[spell.key] = ns.BuffName(spell) end
							end
						end
					end
					return values
				end,
				sorting = function()
					local foods = {}
					for _, family in ipairs(ns.KnownOwnFamilies()) do
						if family.food then
							for _, spell in ipairs(family.spells) do
								if ns.OwnSpellKnown(spell) then foods[#foods + 1] = { spell.key, ns.BuffName(spell) or "" } end
							end
						end
					end
					table.sort(foods, function(a, b) return a[2] < b[2] end)
					local out = { "best", "weakest", "fewest" }
					for _, food in ipairs(foods) do out[#out + 1] = food[1] end
					return out
				end,
				hidden = function()
					local family
					for _, f in ipairs(ns.KnownOwnFamilies()) do
						if f.food then family = f end
					end
					return not S().self or not family or ns.OwnPick(family) == "off"
				end,
				disabled = function() return not S().self end,
				-- A food that is not in the bags now reads as the best: what Manners
				-- then does, until it is back.
				get = function()
					local order = ns.db.profile.ownBuffs.foodOrder
					if order == "best" or order == "weakest" or order == "fewest" then return order end
					for _, family in ipairs(ns.KnownOwnFamilies()) do
						if family.food then
							for _, spell in ipairs(family.spells) do
								if spell.key == order and ns.OwnSpellKnown(spell) then return order end
							end
						end
					end
					return "best"
				end,
				set = function(_, value)
					ns.db.profile.ownBuffs.foodOrder = value
					ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
				end,
			},

			-- Asked for on CurseForge: the consumables on a button of their own
			-- (Modules/MyBuffs/Supplies.lua), so the prompt can stay in plain sight and
			-- they out of the way.
			ownApart = {
				type = "toggle",
				name = L["Put consumables on a button of their own"],
				desc = L["Food, flasks, elixirs, scrolls and weapon oils, stones and poisons come up on a button of their own, named under it, instead of on the prompt. Move and its key are just below; a right-click skips the item for now. Never shown in a fight."],
				order = 15.955,
				width = "full",
				hidden = NothingForSelf,
				disabled = function() return not S().self end,
				get = function() return ns.db.profile.ownBuffs.apart == true end,
				set = function(_, value)
					ns.db.profile.ownBuffs.apart = value == true
					ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
					if ns.Supplies then ns.Guard("consumables button", ns.Supplies.Refresh, ns.Supplies) end
				end,
			},
			-- The item's name under the button, or the icon alone.
			ownApartName = {
				type = "toggle",
				name = L["Show the item's name under the consumables button"],
				desc = L["Off: the button shows only the item's icon. While you move it, its name still shows so you can find it."],
				order = 15.9552,
				width = "full",
				hidden = function() return NothingForSelf() or ns.db.profile.ownBuffs.apart ~= true end,
				disabled = function() return not S().self end,
				get = function() return ns.db.profile.ownBuffs.apartName ~= false end,
				set = function(_, value)
					ns.db.profile.ownBuffs.apartName = value == true
					if ns.Supplies then ns.Guard("consumables button", ns.Supplies.Refresh, ns.Supplies) end
				end,
			},
			-- Its key, the game's binding as the prompt's is (Options/Start.lua,
			-- Setup), saved with the binding set; under the switch. Shown only
			-- while the button is on.
			-- In the move screen, chosen.
			ownApartMove = {
				type = "execute",
				name = L["Move"],
				desc = function() return Page.MoveDesc() end,
				order = 15.9555,
				hidden = function() return NothingForSelf() or ns.db.profile.ownBuffs.apart ~= true end,
				disabled = function() return InCombatLockdown() end,
				func = function()
					if ns.PromptMove then ns.Guard("consumables button", ns.PromptMove.Begin, nil, "@supplies") end
				end,
			},
			ownApartKey = {
				type = "keybinding",
				name = L["Key for the consumables button"],
				desc = L["Saved with your game key bindings, so it works on every profile."],
				order = 15.956,
				hidden = function()
					return NothingForSelf() or ns.db.profile.ownBuffs.apart ~= true or not ns.Setup.CanBind()
				end,
				-- SetBinding is refused in a fight.
				disabled = function() return InCombatLockdown() end,
				get = function() return ns.Setup.Key(ns.Supplies.COMMAND) or "" end,
				set = function(_, value)
					ns.Setup.SetKey(value, ns.Supplies.COMMAND, function(key, was)
						return L["%s was bound to %s; it now uses the consumables button."]:format(key, was)
					end)
					if ns.Supplies then ns.Guard("consumables button", ns.Supplies.Refresh, ns.Supplies) end
				end,
			},

			-- A warrior's shout for himself when he is in no group, asked for on
			-- GitHub: it is never offered to you otherwise, so a warrior on his
			-- own was never reminded (Core.lua, CastsOnSelf).
			ownShout = {
				type = "toggle",
				name = L["Remind me of my shout when I'm alone"],
				desc = L["Off: a shout is only offered to your group. On: with nobody in your group, Battle Shout is offered to you too when it is missing or running low. In a group the group's own offer covers you."],
				order = 15.96,
				width = "full",
				hidden = function() return not ns.HasShout() end,
				disabled = function() return not S().self end,
				get = function() return ns.db.profile.ownBuffs.shoutAlone == true end,
				set = function(_, value)
					ns.db.profile.ownBuffs.shoutAlone = value == true
					ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
				end,
			},

			-- Not before there is rage to cast it, asked for on CurseForge: the
			-- reminder above shows without, for the first blow to pay for.
			ownShoutRage = {
				type = "toggle",
				name = L["Only with the rage for it"],
				desc = L["Off: the reminder shows whenever the shout is missing, even with too little rage. On: it waits until you have the rage to cast it."],
				order = 15.961,
				width = "full",
				hidden = function() return not ns.HasShout() end,
				disabled = function() return not (S().self and ns.db.profile.ownBuffs.shoutAlone == true) end,
				get = function() return ns.db.profile.ownBuffs.shoutRage == true end,
				set = function(_, value)
					ns.db.profile.ownBuffs.shoutRage = value == true
					ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
				end,
			},

			-- Dampen Magic in a group cuts the healing you get: held to when you
			-- are alone unless this is off (Buffs.lua, `solo`; Core.lua,
			-- OwnVerdict). Asked for on GitHub. Shown to a mage who has it picked.
			ownDampenAlone = {
				type = "toggle",
				name = L["Dampen Magic only when I'm alone"],
				desc = L["On: Dampen Magic is not offered while you are in a party or raid, where it would cut the healing you get."],
				order = 15.965,
				width = "full",
				image = NoIcon,
				hidden = function() return Moot("dampenmagic", "magicmod") end,
				disabled = function() return not S().self end,
				get = function() return ns.db.profile.ownBuffs.dampenAlone ~= false end,
				set = function(_, value)
					ns.db.profile.ownBuffs.dampenAlone = value == true
					ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
				end,
			},

			-- Amplify Magic's own switch, the same as Dampen Magic's.
			ownAmplifyAlone = {
				type = "toggle",
				name = L["Amplify Magic only when I'm alone"],
				desc = L["On: Amplify Magic is not offered while you are in a party or raid."],
				order = 15.966,
				width = "full",
				image = NoIcon,
				hidden = function() return Moot("amplifymagic", "magicmod") end,
				disabled = function() return not S().self end,
				get = function() return ns.db.profile.ownBuffs.amplifyAlone ~= false end,
				set = function(_, value)
					ns.db.profile.ownBuffs.amplifyAlone = value == true
					ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
				end,
			},

			-- Dampen Magic, Amplify Magic and Ice Barrier only with an enemy near,
			-- a switch each (Buffs.lua, `foe`; Core.lua, OwnVerdict;
			-- ns.EnemyNear). Asked for by the owner, then split so one can wait
			-- for an enemy and another not. Each shown while its own reminder can
			-- offer it.
			ownDampenFoe = OwnFoeSwitch("dampenmagic", "magicmod", "dampenFoe",
				L["Dampen Magic only when an enemy is near"], 15.9661),
			ownAmplifyFoe = OwnFoeSwitch("amplifymagic", "magicmod", "amplifyFoe",
				L["Amplify Magic only when an enemy is near"], 15.9662),
			ownBarrierFoe = OwnFoeSwitch("icebarrier", "icebarrier", "barrierFoe",
				L["Ice Barrier only when an enemy is near"], 15.9663),

			-- A shaman's weapon imbues ahead of his shield (Core.lua,
			-- KnownOwnFamilies), asked for on CurseForge. Shown to a shaman who
			-- knows an imbue, and to nobody else: a mage's imbue from a scroll and a
			-- paladin's rite have no shield to come before.
			ownImbueFirst = {
				type = "toggle",
				name = L["Weapon imbues before the shield"],
				desc = L["On: your weapon imbues come up ahead of your shield, so a shield you cannot cast for want of mana does not keep your imbue waiting behind it."],
				order = 15.967,
				width = "full",
				hidden = function()
					if ns.caps.class ~= "SHAMAN" then return true end
					for _, family in ipairs(ns.KnownOwnFamilies()) do
						if family.imbue then return false end
					end
					return true
				end,
				disabled = function() return not S().self end,
				get = function() return ns.db.profile.ownBuffs.imbueFirst == true end,
				set = function(_, value)
					ns.db.profile.ownBuffs.imbueFirst = value == true
					ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
				end,
			},

			-- Food, flasks, elixirs and scrolls after the rest of your own buffs
			-- (Core.lua, KnownOwnFamilies), asked for on GitHub (issue 101). Shown
			-- while one of them is known.
			ownFoodLast = {
				type = "toggle",
				name = L["Food and elixirs after my other buffs"],
				desc = L["On: food, flasks, elixirs and scrolls come up only after your own spells and tracking, so they never keep those waiting. Off: they come up before tracking."],
				order = 15.9675,
				width = "full",
				hidden = function()
					for _, family in ipairs(ns.KnownOwnFamilies()) do
						if family.food or family.consumable then return false end
					end
					return true
				end,
				disabled = function() return not S().self end,
				get = function() return ns.db.profile.ownBuffs.foodLast == true end,
				set = function(_, value)
					ns.db.profile.ownBuffs.foodLast = value == true
					ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
				end,
			},

			-- The sleeping bag before Well-Rested has gone (Core.lua, OwnVerdict),
			-- asked for on CurseForge. Shown under Well-Rested while it is on.
			ownRestedEarly = {
				type = "toggle",
				name = L["Remind me before Well-Rested runs out"],
				desc = L["On: the sleeping bag comes up again when Well-Rested has five minutes left, so you can lie down in it and renew it before it runs out. Off: only once it has gone."],
				order = 15.968,
				width = "full",
				hidden = function()
					for _, family in ipairs(ns.KnownOwnFamilies()) do
						if family.rest then return ns.OwnPick(family) == "off" end
					end
					return true
				end,
				disabled = function() return not S().self end,
				get = function() return ns.db.profile.ownBuffs.restedEarly == true end,
				set = function(_, value)
					ns.db.profile.ownBuffs.restedEarly = value == true
					ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
				end,
			},

			-- Food, flasks, elixirs, scrolls and weapon stones wait for the bag
			-- (Core.lua, ns.RestedComesFirst), asked for on CurseForge: their
			-- minutes are not spent lying in it. Shown under Well-Rested while
			-- it is on.
			ownRestedFirst = {
				type = "toggle",
				name = L["Sleeping bag before my consumables"],
				desc = L["On: while the sleeping bag is due, or you are lying in it, food, flasks, elixirs, scrolls and what you put on a weapon (stones, oils, poisons) wait, so none of them runs out while you rest. Off: they come up as usual."],
				order = 15.969,
				width = "full",
				hidden = function()
					for _, family in ipairs(ns.KnownOwnFamilies()) do
						if family.rest then return ns.OwnPick(family) == "off" end
					end
					return true
				end,
				disabled = function() return not S().self end,
				get = function() return ns.db.profile.ownBuffs.restedFirst == true end,
				set = function(_, value)
					ns.db.profile.ownBuffs.restedFirst = value == true
					ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
				end,
			},

			-- Every scroll at once (Buffs.lua, isScroll), asked for by a player
			-- who wanted them off this list: off, none is offered and their
			-- switches go (ns.ScrollsOff); each keeps its own pick for when it
			-- is on again. Shown as ScrollSwitchShown says.
			ownScrolls = {
				type = "toggle",
				name = L["Scrolls"],
				desc = L["Off: no scroll is ever offered to you, and the switches for scrolls leave this list. Turned back on, each scroll is as you left it."],
				order = 15.97,
				width = "full",
				hidden = function() return NothingForSelf() or not ScrollSwitchShown() end,
				disabled = function() return not S().self end,
				get = function() return ns.db.profile.ownBuffs.scrolls ~= false end,
				set = function(_, value)
					ns.db.profile.ownBuffs.scrolls = value == true
					-- The bags are counted again for the scrolls switched on.
					if ns.ForgetScrolls then ns.ForgetScrolls() end
					ns.Guard("own buff repaint", ns.Prompt.Refresh, ns.Prompt)
				end,
			},

	}
	for key, value in pairs(entries) do args[key] = value end
end

api:RegisterOptionsExtension("who", function(_, args)
	AddOwnControls(args)
	AddSelfControls(args)
	AddOwnSpellControls(args)
end)
