-- Manners -- options: the Who to buff tab.

local _, ns = ...
local L = ns.L
local Page = ns.OptionsPage
local restyleAndMacro, S, F, B = Page.restyleAndMacro, Page.S, Page.F, Page.B
local sGet, sSet, fGet, fSet = Page.sGet, Page.sSet, Page.fGet, Page.fSet
local bSet, prGet, prSet, HasClassBuffs = Page.bSet, Page.prGet, Page.prSet, Page.HasClassBuffs
local OnlyReachesGroup, HasPrompt, TAB = Page.OnlyReachesGroup, Page.HasPrompt, Page.TAB
local function TabOf(path) return Page.TabOf(path) or "" end
-- A resurrection this class has on this client (Resurrect.lua), on or off.
local function ResLearned() return ns.Resurrect ~= nil and ns.Resurrect.Has() and true or false end

-- Whether Manners: My Buffs runs. Without it nobody is reminded of their own
-- buffs, so a buff held to you alone (Only me, Tanks and me) would reach
-- nobody: those choices are not offered then. One already saved stays listed,
-- so the box still reads what the setting does and can be turned from it.
local function OwnModuleOn() return ns.ModuleActive ~= nil and ns.ModuleActive("mybuffs") == true end

-- The keys of `order` that `values` holds, in that order.
local function Present(order, values)
	local out = {}
	for _, key in ipairs(order) do
		if values[key] ~= nil then out[#out + 1] = key end
	end
	return out
end

-- The module's switch in gold, and the page it is on.
local function ModuleRef() return Page.RefTo(L["Manners: My Buffs"], "general.modulesMyBuffs") end

-- What Only me says, and where the switch it needs is while that one is off,
-- while the module that gives it runs. With the module off, one line for an
-- Only me still saved: what it does now, so the box does not read a choice the
-- tooltip has dropped. These lines bring their own line break, for the tooltip
-- they follow.
local function OnlyMeLines(key)
	if not OwnModuleOn() then
		if not B().meOnly[key] then return "" end
		return "\n" .. L["Only me: offered to nobody until %s is on."]:format(ModuleRef())
	end
	local line = "\n" .. L["Only me: you are still reminded when yours is down."]
	if S().self == true then return line end
	return line .. " " .. L["Without %s, a buff held to you is offered to nobody."]
		:format(Page.RefTo(L["Remind me when my own buff is missing"], "who.self"))
end

-- Tanks and me as saved: Tanks only with the player added (buff.tanksMe).
local function TanksMeSaved(key)
	local b = B()
	return b.tanksOnly[key] and b.tanksMe[key] and not b.tanksOutside[key] and not b.meOnly[key] and true or false
end

-- What Tanks and me says: as Only me, a line of what it does now while the
-- module is off and it is saved.
local function TanksMeLine(key)
	if OwnModuleOn() then return "\n" .. L["Tanks and me: the tanks, and you whatever your role."] end
	if not TanksMeSaved(key) then return "" end
	return "\n" .. L["Tanks and me: offered to the tanks alone until %s is on."]:format(ModuleRef())
end

-- A request by name gets past Offer to, while chat is read at all.
local function AskedLine()
	if S().asked ~= true then return "" end
	return "\n\n" .. L["Somebody who asks for it by name in chat still gets it."]
end

-- Offer to under a buff (Buffs.lua, meChoice): Everyone, My group, Only me.
local MeOrder = { "all", "group", "me" }
local function MeValues(buff)
	local values = { all = L["Everyone"], group = L["My group"] }
	if OwnModuleOn() or B().meOnly[buff.key] then values.me = L["Only me"] end
	return values
end

-- Offer to under a buff held to tanks (Buffs.lua, tankChoice).
local TankOrder = { "all", "tanks", "tanksme", "outside", "me" }
local function TankValues(buff)
	local values = { all = L["Everyone"], tanks = L["Tanks only"],
		outside = L["Tanks, and anyone outside my group"] }
	local own, b = OwnModuleOn(), B()
	local key = buff.key
	if own or TanksMeSaved(key) then values.tanksme = L["Tanks and me"] end
	if own or b.meOnly[key] then values.me = L["Only me"] end
	return values
end

local function BuffChoices()
	local values = { auto = L["Automatic (whatever they are missing)"] }
	for _, buff in ipairs(ns.GetClassBuffs(ns.caps.class) or {}) do
		local info = ns.BuffInfo(buff)
		local label = (info and info.name) or buff.key
		if not (info and info.known) then label = L["%s |cff808080(not learned)|r"]:format(label) end
		values[buff.key] = label
	end
	return values
end

-- The named distances, read off the list Range.lua measures with, so the
-- dropdown cannot offer a setting nothing implements. Each with its rough
-- yardage, since what somebody picks is a feeling but they will want to know
-- roughly what they just asked for.
local function ProximityChoices()
	local values = {}
	for _, tier in ipairs(ns.PROXIMITY) do
		values[tier.key] = tier.about and ("%s (%s)"):format(tier.name, tier.about) or tier.name
	end
	return values
end

-- AceConfig sorts a select's values by their labels unless it is given an
-- order, and a translation would scramble loosest-to-tightest.
local function ProximityOrder()
	local keys = {}
	for _, tier in ipairs(ns.PROXIMITY) do
		keys[#keys + 1] = tier.key
	end
	return keys
end

-- The spell's name, with the one thing about it that changes who it is offered
-- to. "Mana users only" only while "Skip players it does nothing for" is
-- on, since that filter is what holds a mana-only spell back.
local function BuffLabel(buff)
	local label = ns.BuffName(buff)
	if buff.pet and buff.forTank then return L["%s from my imp on the tank"]:format(label) end
	if buff.manaOnly and F().relevantOnly then
		label = L["%s |cff808080(mana users only)|r"]:format(label)
	end
	if buff.partyOnly or buff.groupOnly or buff.oneTarget then label = L["%s |cff808080(your group only)|r"]:format(label) end
	-- Held to your group by choice (Buffs.lua, membersOnly: Detect Invisibility).
	if buff.membersOnly and not (buff.partyOnly or buff.groupOnly or buff.oneTarget) then
		-- Not once it goes to passers-by too (the switch under it).
		if not ns.PassersToo(buff) then label = L["%s |cff808080(your group only)|r"]:format(label) end
	end
	return label
end

-- What "Automatic" will actually do, for this character, as it is configured
-- right now: the list in the order it is walked, taken from the same function
-- the scan uses so the two cannot drift.
local function AutoExplanation()
	local castable = ns.CastableBuffs()
	if #castable == 0 then
		-- Each way to have nothing to offer gets its own answer, so nobody is
		-- sent looking at switches that are already on.
		if not HasClassBuffs() then
			return L["This character has nothing it can cast on another player."]
		end
		local anyKnown = false
		for _, buff in ipairs(ns.GetClassBuffs(ns.caps.class) or {}) do
			if ns.IsBuffKnown(buff) then anyKnown = true end
		end
		if not anyKnown then
			-- Grey, and what is to come: a new character has nothing to put right.
			local learn = ns.FirstBuffToLearn()
			return "|cff888888"
				.. (learn and (not ns.LEVEL_TAUGHT and L["You start giving buffs once your class trainer has taught you %s."]
						or L["You start giving buffs once you have learned %s."]):format(learn)
					or L["You have not learned any of these yet, so nobody will be offered anything."])
				.. "|r"
		end
		-- The only thing learned is one Automatic never reaches for -- a Mists
		-- warlock with Unending Breath and no Dark Intent yet.
		for _, buff in ipairs(ns.GetClassBuffs(ns.caps.class) or {}) do
			if buff.neverAuto and ns.IsBuffKnown(buff) and not B().skip[buff.key] then
				return "|cffff8080"
					.. L["Automatic never offers %s -- nobody standing in a city wants it -- so nobody will be offered anything."]
						:format(ns.BuffName(buff))
					.. "|r\n\n"
					.. L["Pick it in Buff to offer if you want it given out anyway."]
			end
		end
		-- Everything learned is switched off, but a spell not learned yet is
		-- still ticked, and learning it brings the prompt back. A neverAuto
		-- spell is left out: learning it would bring nothing back.
		for _, buff in ipairs(ns.GetClassBuffs(ns.caps.class) or {}) do
			if not buff.neverAuto and not ns.IsBuffKnown(buff) and not B().skip[buff.key] and not ns.OptedOut(buff, B()) then
				return "|cffff8080"
					.. L["Every spell you have learned is switched off, so nothing is offered until you switch one back on or learn one of the others."]
					.. "|r"
			end
		end
		return "|cffff8080" .. L["Every spell here is switched off, so the prompt will never appear."]
			.. "|r"
	end

	-- One buff to give: which one, and no walk to explain.
	if #castable == 1 then
		return L["You offer %s."]:format("|cffffffff" .. BuffLabel(castable[1]) .. "|r")
	end

	-- With two or more, the Buff order card under this one is the same list with
	-- its numbers and arrows: only what a list cannot say is said here. The
	-- simple view does not draw that card.
	local listed = ns.MenuView() ~= "simple"

	local names = {}
	for _, buff in ipairs(castable) do
		names[#names + 1] = "|cffffffff" .. BuffLabel(buff) .. "|r"
	end
	local list = table.concat(names, ", ")

	-- Blessings overwrite one another, so for these classes Automatic gives one
	-- and stops. "Left alone" rests on reading what they carry: "Always offer"
	-- chooses not to look and a client that hides a blessing's aura cannot, and
	-- either way the first blessing that suits them can replace one of yours
	-- (deliberately, see PickBuffFor).
	--
	-- Whole sentences rather than one with a clause bolted on, so that a
	-- translation can put the exception wherever its own grammar wants it.
	if ns.EXCLUSIVE_BUFFS[ns.caps.class] then
		-- A buff for one target at a time (a paladin's Beacon of Light) is
		-- not one of the blessings that replace one another: the line after
		-- this says who gets it.
		local blessings = {}
		for _, buff in ipairs(castable) do
			if not buff.oneTarget then blessings[#blessings + 1] = "|cffffffff" .. BuffLabel(buff) .. "|r" end
		end
		if #blessings > 0 then list = table.concat(blessings, ", ") end
		local hidden = false
		for _, buff in ipairs(castable) do
			local info = ns.BuffInfo(buff)
			if not (info and info.readable) then hidden = true end
		end
		if #blessings == 1 then
			return listed and "" or L["You offer %s."]:format(blessings[1])
		end
		if F().whenBuffed == "always" then
			return L["Your blessings replace one another, so Automatic gives only the first of %s that suits them. |cffffd100Always offer|r does not check what they carry, so it can replace one of yours."]
				:format(list)
		elseif hidden then
			return L["Your blessings replace one another, so Automatic gives only the first of %s that suits them. Where the game hides which blessing somebody carries, it can replace one of yours."]
				:format(list)
		end
		if listed then return "" end
		return L["Your blessings replace one another, so Automatic gives only the first of %s that suits them. Anybody already carrying one of yours is left alone."]
			:format(list)
	end

	local text = L["Automatic may offer, in this order: %s. Each person gets the first one they are missing."]
		:format(list)
	if listed then text = "" end
	if ns.RotatesBuffs() then
		text = (text == "" and "" or text .. "\n")
			.. L["When the game hides what someone has, Automatic tries the next one each time."]
	end
	return text
end

-- Who a buff for one target at a time goes to (Buffs.lua, oneTarget), one
-- line for each the walk holds, after what Automatic does: those sentences
-- speak of everybody, and this one goes to one person. Empty for none.
local function OneTargetNote(castable)
	local out = ""
	for _, buff in ipairs(castable) do
		if buff.oneTarget then
			local line = ns.OneTargetLine(buff)
			out = out .. "\n" .. line:format("|cffffffff" .. ns.BuffName(buff) .. "|r")
		end
	end
	return out
end

-- The whole note under the switches, or nothing when the page says it all
-- already. In the note's own colour: the window draws it as a hint
-- (Window/Layout.lua, `notes`), and a second grey in it read as another note.
local function AutoNote()
	return ((AutoExplanation() .. OneTargetNote(ns.CastableBuffs())):gsub("^\n", ""))
end

-- What pinning one spell means, and the one case where pinning is a silent
-- switch-off: a pinned buff you have not learned is offered to nobody. The pin
-- is deliberately not reset for you (a failed spell probe must not rewrite a
-- setting), which is why it has to be said out loud here.
local function PinExplanation()
	local choice = B().choice
	local buff = ns.FindBuff(ns.caps.class, choice)
	local name = buff and ns.BuffName(buff) or tostring(choice)

	if buff and ns.IsBuffKnown(buff) then
		return L["Only |cffffffff%s|r is offered. Set \"Buff to offer\" back to Automatic to use all your buffs."]
			:format(name)
	end

	return "|cffff8080"
		.. L["You picked %s in Buff to offer, but have not learned it, so nothing is offered."]:format(name)
		.. "|r\n\n"
		.. L["Learn it or set \"Buff to offer\" back to Automatic."]
end

-- One toggle per spell the class can put on somebody else, built once with the
-- page (only whether each is learned changes, and the label asks that live).
-- Switched on is the *absence* of a key, so an untouched profile stores nothing.
local function AddBuffToggles(args)
	local buffs = ns.GetClassBuffs(ns.caps.class) or {}
	-- One spell is not a choice. The walk has nothing to walk, and a lone
	-- toggle under "Automatic" reads as a second way to switch the addon off --
	-- unless it is one many do not want (Buffs.lua, switchable: Unending Breath).
	if #buffs < 2 and not (buffs[1] and buffs[1].switchable) then return end

	for index, buff in ipairs(buffs) do
		args["offer_" .. buff.key] = {
			type = "toggle",
			-- One not learned says only that: who it would go to is nothing yet, and
			-- two brackets ran together. The imp's shield keeps its own name.
			name = function()
				if ns.IsBuffKnown(buff) then return BuffLabel(buff) end
				local own = buff.pet and buff.forTank and BuffLabel(buff) or ns.BuffName(buff)
				return L["%s |cff808080(not learned)|r"]:format(own)
			end,
			desc = L["Off: this buff is never offered."],
			-- Sub-one steps so the whole block sits between the buff dropdown
			-- and "Skip players it does nothing for" (4.9) whatever the class
			-- has, and in the order the buff set lists them (which is the walk's,
			-- but for a paladin's Kings first: Automatic's note says that one).
			order = 4 + index / 10,
			width = "full",
			-- A pinned spell is the only one considered, so these would be
			-- switches over something that is not consulted. Only a pin of this
			-- class's counts: another class's is Automatic here.
			hidden = function() return ns.PinnedBuff() ~= nil end,
			disabled = function() return not ns.IsBuffKnown(buff) end,
			get = function() return not ns.BuffOff(buff, B()) end,
			set = function(_, value)
				-- nil rather than false: AceDB stores the difference from the
				-- defaults, and an empty table is stored as nothing.
				if buff.optIn then
					-- Off until it is ticked (Buffs.lua, optIn): ticked is a key in
					-- buff.optIn, and a key in skip would hold it off all the same.
					B().optIn[buff.key] = value or nil
					if value then B().skip[buff.key] = nil end
				else
					B().skip[buff.key] = (not value) or nil
				end
				restyleAndMacro()
			end,
		}
		-- One that is off until it is ticked says so (Buffs.lua, optIn).
		if buff.optIn then
			args["offer_" .. buff.key].desc = L["On: this buff is offered too."]
		end
		if buff.optIn and buff.oneTarget and buff.cooldown then
			args["offer_" .. buff.key].desc = L["On: it is offered to one tank of your group at a time, and never while it cools down. Somebody in your group who asks for it by name gets it too."]
		end
		if buff.pet and buff.forTank then
			args["offer_" .. buff.key].desc = L["On: while your imp is out and knows it, whoever has the tank role in your party is offered it, and a press has your imp cast it. Somebody in your party who asks for it by name gets it too."]
		end
		-- And a switch under one that may be kept for a favour returned and a
		-- request by name (Buffs.lua, returnOnly: Unending Breath, a warlock's
		-- only buff for others): on, it goes to everybody as before 1.11.19.
		if buff.returnOnly then
			args["everyone_" .. buff.key] = {
				type = "toggle",
				name = function() return L["Offer %s to everybody near me"]:format(ns.BuffName(buff) or buff.key) end,
				desc = L["On: your group and passers-by are offered it. Off: it is kept for returning a favour, and for somebody who asks for it by name in chat."],
				order = 4 + index / 10 + 0.05,
				width = "full",
				hidden = function() return ns.PinnedBuff() ~= nil and ns.PinnedBuff().key ~= buff.key end,
				disabled = function() return not ns.IsBuffKnown(buff) or B().skip[buff.key] == true end,
				get = function() return B().keptBack[buff.key] ~= true end,
				set = function(_, value)
					B().keptBack[buff.key] = (not value) or nil
					restyleAndMacro()
				end,
			}
		end
		-- And a switch under one Manners holds to your group by choice (Buffs.lua,
		-- membersOnly: a warlock's Detect Invisibility), asked for by a player:
		-- on, passers-by are offered it too. Off by default, there only where the
		-- class and the client have such a buff, and shown once the buff itself
		-- is ticked.
		if buff.membersOnly and not (buff.partyOnly or buff.groupOnly or buff.oneTarget) then
			args["passers_" .. buff.key] = {
				type = "toggle",
				name = function() return L["Offer %s to passers-by too"]:format(ns.BuffName(buff) or buff.key) end,
				desc = function()
					return L["Off: only your party or raid is offered it. On: so is a passer-by who asks for it in chat and, with %s on, any passer-by who is missing it."]
						:format(Page.RefTo(L["Passers-by: players near me who are not in my group"], "who.strangers"))
				end,
				order = 4 + index / 10 + 0.05,
				width = "full",
				hidden = function()
					if ns.PinnedBuff() ~= nil and ns.PinnedBuff().key ~= buff.key then return true end
					-- Pinned, it is offered whatever its own tick says
					-- (ns.CastableBuffs), and that tick is hidden under a pin:
					-- this one stays in reach.
					if ns.PinnedBuff() ~= nil then return false end
					return ns.BuffOff(buff, B())
				end,
				disabled = function() return not ns.IsBuffKnown(buff) end,
				get = function() return B().detectPassers == true end,
				set = function(_, value)
					B().detectPassers = value and true or false
					restyleAndMacro()
				end,
			}
		end
		-- A buff the player may hold to their group or to themselves (Buffs.lua,
		-- meChoice; asked for on Discord): Everyone, My group or Only me. Everybody is the
		-- absence of a key, as the switches are.
		if buff.meChoice then
			args["me_" .. buff.key] = {
				type = "select",
				name = function() return L["Offer %s to"]:format(ns.BuffName(buff) or buff.key) end,
				desc = function()
					return L["My group: your party or raid, and you. Nobody else, not even somebody who buffed you."]
						.. OnlyMeLines(buff.key) .. AskedLine()
				end,
				order = 4 + index / 10 + 0.05,
				width = "full",
				-- Only me while My Buffs runs, or while it is the saved choice.
				values = function() return MeValues(buff) end,
				sorting = function() return Present(MeOrder, MeValues(buff)) end,
				-- Under every buff since issue 148, so it is drawn only for one that
				-- is learned and ticked: a page of dropdowns over nothing otherwise.
				hidden = function()
					if ns.PinnedBuff() ~= nil then return ns.PinnedBuff().key ~= buff.key end
					return not ns.IsBuffKnown(buff) or ns.BuffOff(buff, B())
				end,
				get = function()
					if B().meOnly[buff.key] then return "me" end
					return B().groupHeld[buff.key] and "group" or "all"
				end,
				set = function(_, value)
					-- One of the three: nil rather than false, as the switches are.
					B().meOnly[buff.key] = value == "me" and true or nil
					B().groupHeld[buff.key] = value == "group" and true or nil
					restyleAndMacro()
				end,
			}
		end
		-- A buff the player may hold to the tanks of their group (Buffs.lua,
		-- tankChoice: Thorns), under its own switch. Everybody is the absence of
		-- a key, as the switches are.
		if buff.tankChoice then
			args["tank_" .. buff.key] = {
				type = "select",
				name = function() return L["Offer %s to"]:format(ns.BuffName(buff) or buff.key) end,
				desc = function()
					return L["Tanks only: nobody outside your group, and in a group you only while you tank."] .. "\n"
						.. L["Tanks, and anyone outside my group: passers-by and people who buffed you are offered it as usual."]
						.. TanksMeLine(buff.key) .. OnlyMeLines(buff.key) .. AskedLine()
				end,
				order = 4 + index / 10 + 0.05,
				width = "full",
				-- "tanks" is Tanks only as it reads: nobody outside the group
				-- either (a player's report). "outside" is what it did before it
				-- was made to mean it, kept as a choice of its own: both keep the
				-- buff's key in buff.tanksOnly, "outside" in buff.tanksOutside too.
				-- Tanks and me and Only me while My Buffs runs, or while saved.
				values = function() return TankValues(buff) end,
				sorting = function() return Present(TankOrder, TankValues(buff)) end,
				hidden = function() return ns.PinnedBuff() ~= nil and ns.PinnedBuff().key ~= buff.key end,
				disabled = function() return not ns.IsBuffKnown(buff) or B().skip[buff.key] == true end,
				get = function()
					if B().meOnly[buff.key] then return "me" end
					if B().tanksOnly[buff.key] and B().tanksOutside[buff.key] then return "outside" end
					if B().tanksOnly[buff.key] and B().tanksMe[buff.key] then return "tanksme" end
					return B().tanksOnly[buff.key] and "tanks" or "all"
				end,
				set = function(_, value)
					-- One of the five: nil rather than false, as the switches are.
					B().tanksOnly[buff.key] = (value == "tanks") or nil
					-- "outside" and "tanksme" hold the group to its tanks too, and
					-- say so in both sets.
					if value == "outside" or value == "tanksme" then B().tanksOnly[buff.key] = true end
					B().tanksOutside[buff.key] = (value == "outside") or nil
					B().tanksMe[buff.key] = (value == "tanksme") or nil
					B().meOnly[buff.key] = (value == "me") or nil
					restyleAndMacro()
				end,
			}
			-- Under it, a switch of its own: not on yourself inside a dungeon or a
			-- raid, whatever Offer to says (asked for on CurseForge by a druid who
			-- heals there).
			args["notMeInside_" .. buff.key] = {
				type = "toggle",
				name = L["Not on me in a dungeon or raid"],
				desc = L["On: in a dungeon or a raid you are not reminded to put it on yourself, whatever you picked above. Everywhere else, and for the rest of your group, your choice above counts."],
				order = 4 + index / 10 + 0.06,
				width = "full",
				hidden = function() return ns.PinnedBuff() ~= nil and ns.PinnedBuff().key ~= buff.key end,
				disabled = function() return not ns.IsBuffKnown(buff) or B().skip[buff.key] == true end,
				get = function() return B().notMeInside[buff.key] == true end,
				set = function(_, value)
					B().notMeInside[buff.key] = value and true or nil
					restyleAndMacro()
				end,
			}
			-- And a switch for the group's hunters and warlocks with their pet out
			-- (buff.notPetOut, issue 98).
			args["notPetOut_" .. buff.key] = {
				type = "toggle",
				name = L["Not to hunters and warlocks with their pet out"],
				desc = L["On: hunters and warlocks in your group are not offered it while their pet is out, since the pet takes the hits. Anybody who asks for it by name still is."],
				order = 4 + index / 10 + 0.062,
				width = "full",
				hidden = function() return ns.PinnedBuff() ~= nil and ns.PinnedBuff().key ~= buff.key end,
				disabled = function() return not ns.IsBuffKnown(buff) or B().skip[buff.key] == true end,
				get = function() return B().notPetOut[buff.key] == true end,
				set = function(_, value)
					B().notPetOut[buff.key] = value and true or nil
					restyleAndMacro()
				end,
			}
			-- And a third: your target is offered it whatever Offer to says
			-- (buff.toTarget, asked for on CurseForge: Thorns on whoever you
			-- pick out, the tank rule kept for the rest).
			args["toTarget_" .. buff.key] = {
				type = "toggle",
				name = function() return L["Also offer %s to my target"]:format(ns.BuffName(buff) or buff.key) end,
				desc = L["On: a friendly player you target is offered it too, whatever you picked above."],
				order = 4 + index / 10 + 0.065,
				width = "full",
				hidden = function() return ns.PinnedBuff() ~= nil and ns.PinnedBuff().key ~= buff.key end,
				disabled = function() return not ns.IsBuffKnown(buff) or B().skip[buff.key] == true end,
				get = function() return B().toTarget[buff.key] == true end,
				set = function(_, value)
					B().toTarget[buff.key] = value and true or nil
					restyleAndMacro()
				end,
			}
		end
	end
end

-- What a class with no buff for anybody else still does for other people, by the
-- control of this tab that governs it: a resurrection, a cure, an ask or a
-- service keeps to the never-offer list as a buff does, and the prompt puts
-- people on it with a shift-right-click whatever the class. The skip rules go by
-- what reads them (Resurrect.lua, Cures.lua, and the walk a cure is found on).
local function Cures() return ns.ClassHasCures ~= nil and ns.ClassHasCures() == true end
local function Helps() return ResLearned() or Cures() end
local function Reaches()
	return Helps() or S().ask == true
		or ns.Courtesy ~= nil and ns.Courtesy.Active ~= nil and ns.Courtesy.Active() == true
end
local STILL_READ = {
	quietInTowns = ns.HelpsOthers, quietInTownsWhere = ns.HelpsOthers, quietInInstances = ns.HelpsOthers,
	quietTargets = ns.HelpsOthers, restingOnly = Cures,
	neverHeader = Reaches, neverNote = Reaches, neverAdd = Reaches, neverPaste = Reaches,
	neverPick = Reaches, neverRemove = Reaches, neverClear = Reaches, skipMuted = Reaches,
	skipHeader = Helps, skipPvP = Helps, skipGuilds = Helps, skipFighting = Cures, requireInRange = Cures,
}

-- Everything on Who to buff but "Myself", hidden from a class with nothing
-- for anybody else (a hunter, a shaman): their tab is their own buffs alone,
-- and the lists above while it has something for them. Each control keeps its
-- own rule on top.
local function ForOthersOnly(args)
	for key, arg in pairs(args) do
		-- Consumables only in dungeons and raids is about your own buffs too:
		-- a hunter's or a shaman's food and flasks.
		if not (key == "myselfHeader" or key == "self" or key == "ownCities" or key == "ownDungeons"
			-- Food outside is the same switch's sub-choice.
			or key == "ownFoodOutside"
			-- Which pet stands under the companion pet's switch, which is every
			-- class's own (a retail death knight has nothing else on this page).
			or key == "ownScrolls" or key == "ownShout" or key == "ownShoutRage" or key == "ownAuraSwap" or key == "ownImbueFirst" or key == "ownFoodLast" or key == "ownPetChoice"
			or key == "ownRestedEarly" or key == "ownHoldMoving"
			-- The consumables button and its key, Which food and own items last
			-- are your own buffs too: a rogue's poisons and food.
			or key == "ownApart" or key == "ownApartKey" or key == "ownFoodChoice" or key == "ownItemsLast"
			or key:find("^own_")) then
			local was, still = arg.hidden, STILL_READ[key]
			arg.hidden = function(...)
				if not HasClassBuffs() and not (still and still()) then return true end
				if type(was) == "function" then return was(...) end
				return was
			end
		end
	end
end

-- For a class with no prompt (a rogue), only asking is left of this tab: every
-- other control, the modules' too, is hidden by `noPrompt`, its own rule under
-- it. Over the whole tab once it stands, so a control added later is in it. But for
-- three of the modules' that are for every class: the moments with a companion pet, and
-- the two such a class may get a prompt by, Add a spell of my own and the services (a
-- retail warlock without My Buffs has them alone). Those hide what a class has not got
-- themselves, and tell one with none.
local function AskAlone(args, noPrompt)
	for key, arg in pairs(args) do
		if (not key:find("^ask") or key == "asked") and not key:find("^beastCompanion") and not key:find("^ownSpell")
			and not key:find("^courtesy") and key ~= "servicesAsked" and key ~= "servicesNone" then
			local was = arg.hidden
			arg.hidden = function(...)
				if noPrompt() then return true end
				if type(was) == "function" then return was(...) end
				return was
			end
		end
	end
end

-- Added after ForOthersOnly, as the cures are: a shaman on WoW Forever and a
-- monk on retail have no buff for anybody else and still raise the dead.
function Page.AddResControls(args)
	-- Your resurrection for the group's dead (Resurrect.lua): on, and
	-- shown only to a class that has one on this client. A dead
	-- passer-by is a second switch under it, off until ticked, and not
	-- shown while the first is off (the layout's `parents`).
	args.res = {
		type = "toggle",
		name = L["Resurrect my group's dead"],
		desc = L["Somebody in your party or raid who is dead and within reach comes first on the prompt. Never in a fight, after they have released their spirit, or while another resurrection is on its way to them."],
		order = 12.7,
		width = "full",
		hidden = function() return not (ns.Resurrect and ns.Resurrect.Has()) end,
		get = sGet,
		set = sSet,
	}
	args.resStrangers = {
		type = "toggle",
		name = L["Dead passers-by too"],
		desc = L["Also offer it for a dead player outside your group whom you could help: your target, your focus or whoever is under your cursor."],
		order = 12.8,
		width = "full",
		hidden = function() return not (ns.Resurrect and ns.Resurrect.Has() and S().res) end,
		get = sGet,
		set = sSet,
	}
end

-- Asking, not only giving (Ask.lua): the one thing on Who to buff that is about
-- what other people cast, under a heading of its own after the sources. The
-- switch, and under it how the ask is said: shown only while it is on (the
-- layout's `parents` lets search find them). In the fallback dialog the block
-- runs 14.45 to 14.8, after the courtesies (to 14.4) and before the cures (14.9).
function Page.AddAskControls(args)
	local function off() return S().ask ~= true end
	args.askHeader = { type = "header", name = L["Asking for buffs"], order = 14.45 }
	args.ask = {
		type = "toggle",
		name = L["Ask people for a buff I'm missing"],
		desc = L["When somebody in your group or beside you could give you a buff you lack, the prompt offers to ask them, last of all: one polite line at a press. Never in a fight, and nobody twice in ten minutes for the same buff."],
		order = 14.5,
		width = "full",
		get = function() return S().ask == true end,
		set = function(_, v)
			S().ask = v == true
			ns.Prompt:InvalidateMacro()
			ns.Prompt:Refresh()
			-- Start here and this page's own shape follow the switch.
			ns.RepaintOptions()
		end,
	}
	-- Not hidden with the switch off: the one-minute window works either way.
	args.askNow = {
		type = "execute",
		name = L["Ask for my missing buffs now"],
		desc = L["For the next minute the prompt puts an ask first, in a city too: each press asks one person in your group or beside you for a buff you are missing. Never in a fight."],
		order = 14.55,
		disabled = function() return InCombatLockdown() end,
		func = function() ns.Ask.Now() end,
	}
	args.askChannel = {
		type = "select",
		name = L["Ask in"],
		desc = L["A whisper reaches only the person you ask. /say and an emote are seen by everybody near you, and an emote starts with your name."],
		order = 14.6,
		values = { WHISPER = L["A whisper to them"], SAY = L["/say, aloud"], EMOTE = L["/e, an emote"] },
		sorting = { "WHISPER", "SAY", "EMOTE" },
		hidden = off,
		get = function() return ns.db.profile.ask.channel end,
		set = function(_, v)
			ns.db.profile.ask.channel = v
			ns.Prompt:InvalidateMacro()
		end,
	}
	args.askLine = {
		type = "select",
		name = L["What the ask says"],
		desc = L["{name}, {class} and {buff} are filled in for you. The fourth line names nobody and is for /say or an emote; a whisper says the first line instead."],
		order = 14.7,
		width = "full",
		values = function() return ns.Ask.Choices() end,
		sorting = function() return ns.Ask.CHOICE_ORDER end,
		hidden = off,
		get = function() return ns.db.profile.ask.line end,
		set = function(_, v)
			ns.db.profile.ask.line = v
			ns.Prompt:InvalidateMacro()
		end,
	}
	-- The first three give way to In character (Ask.lua, Compose), so the choice
	-- above shows a sentence nobody will hear: said under it.
	args.askLineNote = {
		type = "description",
		order = 14.705,
		hidden = function()
			local line = ns.db.profile.ask.line
			return off() or line == "any" or line == "own"
				or not (ns.InCharacter and ns.InCharacter.Active(ns.db.profile.speech))
		end,
		name = L["In character is your line set, so a line in character is said instead."],
	}
	-- My own words (Ask.lua, CleanOwn), shown while they are the choice.
	args.askOwn = {
		type = "input",
		name = L["My own words"],
		desc = L["One line. {name} is their name, {class} their class and {buff} the spell. An emote starts with your name, so write what follows it: looks for a {class} with {buff}. Left empty, the first line above is said."],
		order = 14.75,
		width = "full",
		hidden = function() return off() or ns.db.profile.ask.line ~= "own" end,
		get = function() return ns.db.profile.ask.own or "" end,
		set = function(_, v)
			ns.db.profile.ask.own = ns.Ask.CleanOwn(v)
			ns.Prompt:InvalidateMacro()
		end,
	}
	-- The order a paladin's blessings are asked for (Ask.lua, Ask.BlessingOrder),
	-- shown while asking is on on a client whose paladins have two blessings or
	-- more: a list with an arrow up and one down for each (the window draws
	-- these five as one piece, Window/WidgetsOrder.lua), as the buff order is.
	local function askOrderHidden()
		if off() then return true end
		local _, keys = ns.Ask.Blessings()
		return #keys < 2
	end
	local askPicked
	local function askRank(key)
		for rank, k in ipairs(ns.Ask.BlessingOrder()) do
			if k == key then return rank end
		end
		return 0
	end
	local function askPick()
		if askPicked and askRank(askPicked) > 0 then return askPicked end
		return ns.Ask.BlessingOrder()[1]
	end
	local function askChanged()
		ns.Prompt:InvalidateMacro()
		ns.Ask.ForgetWorn()
		ns.Prompt:Refresh()
		ns.RefreshOptionsDisplay()
	end
	local function askMove(step)
		local key = askPick()
		if key and ns.Ask.MoveBlessing(key, step) then
			askPicked = key
			askChanged()
		end
	end
	args.askOrderNote = {
		type = "description",
		order = 14.71,
		hidden = askOrderHidden,
		name = function()
			local state = ns.Ask.HasBlessingOrder() and L["Your own order is in use."]
				or L["Following Automatic's order."]
			return L["Manners asks a paladin for the first blessing here you are missing. If another paladin already gave you one, this one is asked for the next."]
				.. "\n|cffe6c45e" .. state .. "|r"
		end,
	}
	args.askOrderPick = {
		type = "select",
		name = L["Blessing to ask a paladin for"],
		order = 14.72,
		width = "full",
		hidden = askOrderHidden,
		values = function() return (ns.Ask.Blessings()) end,
		sorting = function() return ns.Ask.BlessingOrder() end,
		get = askPick,
		set = function(_, v) askPicked = v end,
	}
	args.askOrderUp = {
		type = "execute",
		name = L["Move up"],
		order = 14.73,
		hidden = askOrderHidden,
		disabled = function() return askRank(askPick()) <= 1 end,
		func = function() askMove(-1) end,
	}
	args.askOrderDown = {
		type = "execute",
		name = L["Move down"],
		order = 14.735,
		hidden = askOrderHidden,
		disabled = function()
			local rank = askRank(askPick())
			return rank == 0 or rank >= #ns.Ask.BlessingOrder()
		end,
		func = function() askMove(1) end,
	}
	-- Only once something has been moved: Automatic needs no way back.
	args.askOrderReset = {
		type = "execute",
		name = L["Back to Automatic"],
		order = 14.74,
		hidden = function() return askOrderHidden() or not ns.Ask.HasBlessingOrder() end,
		func = function()
			if ns.Ask.ClearBlessingOrder() then askChanged() end
		end,
	}
	args.askInTowns = {
		type = "toggle",
		name = L["Ask in cities and inns too"],
		desc = L["Off: nobody is asked while you are in a city or an inn."],
		order = 14.8,
		width = "full",
		hidden = off,
		get = function() return ns.db.profile.ask.inTowns == true end,
		set = function(_, v) ns.db.profile.ask.inTowns = v == true end,
	}
	args.askRest = {
		type = "range",
		name = L["Wait between asks"],
		desc = L["After you ask somebody, nobody else is asked for this long. 0 is no wait. The same person is still asked for a buff only once in ten minutes."],
		order = 14.82,
		min = 0,
		max = 600,
		step = 10,
		hidden = off,
		get = function() return ns.db.profile.ask.rest end,
		set = function(_, v) ns.db.profile.ask.rest = v end,
	}
	args.askTargetNow = {
		type = "toggle",
		name = L["Someone I target can be asked at once"],
		desc = L["On: the person you target can be asked even while the wait between asks runs. Still not twice in ten minutes for the same buff."],
		order = 14.84,
		width = "full",
		hidden = off,
		get = function() return ns.db.profile.ask.targetNow == true end,
		set = function(_, v) ns.db.profile.ask.targetNow = v == true end,
	}
	args.askMinLevel = {
		type = "range",
		name = L["Lowest level to ask"],
		desc = L["Nobody below this level is asked. 0 asks anybody. Somebody whose level the game does not tell is still asked."],
		order = 14.86,
		min = 0,
		max = ns.MaxPlayerLevel(),
		step = 1,
		hidden = off,
		get = function() return ns.db.profile.ask.minLevel end,
		set = function(_, v) ns.db.profile.ask.minLevel = v end,
	}
end

-- A hunter's pet (HunterPet.lua): care, a switch each, held to Myself, and the
-- moments with it under a switch of their own, with what Manners remembers of
-- each pet under that. Shown to a hunter alone; Feed Pet only where pets eat.
-- Added after ForOthersOnly: a hunter has no buff for anybody else.
-- Who is picked in the never-offer dropdown, waiting for Remove from list; a
-- state of the window, like Page.reportOpen.
local neverPicked

-- The never-offer list as dropdown choices, built fresh each time, because a
-- shift-right-click or /manners never can add to it while the page is open.
local function NeverChoices()
	local values = {}
	for _, name in ipairs(ns.NeverList()) do values[name] = name end
	return values
end

-- The eight raid groups as checkbox labels, keyed by group number, which is
-- what the profile stores.
local function RaidGroupChoices()
	local values = {}
	for group = 1, 8 do values[group] = L["Group %d"]:format(group) end
	return values
end

-- The classes this client has, for "Classes I buff as passers-by": the nine of
-- the old world, Death Knights and Monks from Mists, Demon Hunters and Evokers
-- on retail. By class token, in the player's own words.
local CLASSES_BY_FLAVOUR = {
	classic = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" },
	mists = { "DEATHKNIGHT", "MONK" },
	mainline = { "DEATHKNIGHT", "MONK", "DEMONHUNTER", "EVOKER" },
}
local function ClassChoices()
	local values = {}
	local flavour = ns.Flavour and ns.Flavour.flavour
	for _, class in ipairs(CLASSES_BY_FLAVOUR.classic) do values[class] = ns.ClassName(class) end
	for _, class in ipairs(CLASSES_BY_FLAVOUR[flavour] or {}) do values[class] = ns.ClassName(class) end
	return values
end

-- A blessing for each class (buff.forClass; Core.lua, PickBuffFor): for a class
-- whose buffs replace one another and that knows two of them, and not while one
-- spell is pinned. One class is picked at a time, a state of the window.
local classPicked

local function ClassHidden()
	return ns.PinnedBuff() ~= nil or #ns.ClassBlessings() < 2
end

-- The classes by their names, as the client spells them.
local function ClassKeys()
	local values, keys = ClassChoices(), {}
	for class in pairs(values) do keys[#keys + 1] = class end
	table.sort(keys, function(a, b)
		if values[a] == values[b] then return a < b end
		return tostring(values[a]) < tostring(values[b])
	end)
	return keys
end

local function ClassPick()
	local values = ClassChoices()
	if classPicked and values[classPicked] then return classPicked end
	return ClassKeys()[1]
end

-- The chosen blessing's buff for a class, or nil: one this character knows.
local function ClassBlessing(class)
	local key = B().forClass[class]
	if not key then return nil end
	for _, buff in ipairs(ns.ClassBlessings()) do
		if buff.key == key then return buff end
	end
	return nil
end

local function ClassNote()
	local values, chosen = ClassChoices(), {}
	for _, class in ipairs(ClassKeys()) do
		local buff = ClassBlessing(class)
		if buff then chosen[#chosen + 1] = tostring(values[class]) .. ": " .. (ns.BuffName(buff) or buff.key) end
	end
	local text = L["Pick a class, then the blessing it gets first. If they already wear that one from another paladin, your buff order decides."]
	-- The old dialog has no heading for it; the window's card is titled.
	if not (ns.OptionsWindow and ns.OptionsWindow:IsShown()) then
		text = "|cffffd100" .. L["A blessing for each class"] .. "|r\n" .. text
	end
	if #chosen == 0 then return text end
	return text .. "\n\n" .. L["Chosen: %s."]:format(table.concat(chosen, ", "))
end

-- A passer-by is seen mostly through a nameplate token, and with the game's
-- friendly nameplates off almost nobody outside your group has one, so the
-- note and the button under the passers-by switch say so (they hold only
-- while it is so, and What I say has the same pair for spoken lines). Away
-- with passers-by off or meaningless for this class, before the first buff to
-- give them is learned, and unless the client plainly says the nameplates are
-- off (Speech.lua).
local function PlatesHidden()
	-- With nothing to cast on them there is still asking them for theirs.
	if ns.caps.anyKnown ~= true and not (ns.AskLive and ns.AskLive()) then return true end
	return not S().strangers or F().passersPicked == true or OnlyReachesGroup() or not ns.FriendlyPlatesOff()
end

-- The same answer for the pages that call the player to it: Who to buff's red
-- dot (Shared.lua, Page.Warn) and Start here's note and button under step 1.
function Page.PlatesWanted()
	return not PlatesHidden()
end

-- The dungeon switch's name: a battleground or an arena is never its own, but
-- Offer nothing in battlegrounds and arenas' (Battle.lua). Read wherever the
-- switch is named, so they agree.
function Page.InstancesLabel()
	return L["Offer nothing in dungeons and raids"]
end

-- The buff order (Core.lua, ns.WalkBuffs): a list of the class's buffs in the
-- order they are tried, each one moved up or down a place, and the way back to
-- Automatic. For a class with a choice to make -- two buffs or more on this
-- client -- and not while one spell is pinned, which is all that is considered
-- then (as the Kings switch's rule is).
local function OrderHidden()
	return ns.PinnedBuff() ~= nil or #(ns.GetClassBuffs(ns.caps.class) or {}) < 2
end

-- Who is picked in the list, for the buttons that move one: a state of the
-- window, like the never-offer list's.
local orderPicked

-- The class's buffs as the walk tries them: their keys, and a key's place (0
-- for none).
local function OrderKeys()
	local keys = {}
	for _, buff in ipairs(ns.BuffWalkOrder()) do
		keys[#keys + 1] = buff.key
	end
	return keys
end

local function OrderRank(key)
	for rank, k in ipairs(OrderKeys()) do
		if k == key then return rank end
	end
	return 0
end

-- The name as the switches above show it: the spell, what narrows who it goes
-- to, or, for a spell not learned, only that: who it would go to says nothing
-- until it can be cast, and both would not fit the list's line.
local function OrderLabel(buff)
	if not ns.IsBuffKnown(buff) then
		return L["%s |cff808080(not learned)|r"]:format(ns.BuffName(buff))
	end
	return BuffLabel(buff)
end

local function OrderChoices()
	local values = {}
	for _, buff in ipairs(ns.BuffWalkOrder()) do
		values[buff.key] = OrderLabel(buff)
	end
	return values
end

-- The one picked, or the first when nothing is (or what was picked is gone).
local function OrderPick()
	if orderPicked and OrderRank(orderPicked) > 0 then return orderPicked end
	return OrderKeys()[1]
end

-- What the list is: how the walk goes about it, then whose order it is. Two
-- sentences for the two kinds of class, since a blessing and a Fortitude do not
-- cover somebody alike.
local function OrderNote()
	local text = ns.EXCLUSIVE_BUFFS[ns.caps.class]
		and L["Manners offers each person the first of these they can use, and leaves alone anybody who already wears one of yours."]
		or L["Manners offers each person the first of these they are missing."]
	local state
	if ns.HasBuffOrder() then
		state = L["Your own order is in use."]
	else
		local first = B().kingsFirst == true and ns.StrongestBuff()
		state = first and L["Following Automatic's order, with %s first."]:format(ns.BuffName(first))
			or L["Following Automatic's order."]
	end
	return text .. "\n|cffe6c45e" .. state .. "|r"
end

-- One step of the picked buff; the picked one stays picked, so a buff goes up
-- three places in three presses.
local function MoveOrder(step)
	local key = OrderPick()
	if key and ns.MoveBuff(key, step) then
		orderPicked = key
		restyleAndMacro()
		ns.RefreshOptionsDisplay()
	end
end

-- In a fight: who is on the prompt is who the fight found there.
local function CombatNotice(order, windowOnly)
	return {
		type = "description",
		order = order,
		hidden = function()
			if not InCombatLockdown() then return true end
			return windowOnly and not (ns.OptionsWindow and ns.OptionsWindow:IsShown()) or false
		end,
		name = "|cffffd100"
			.. L["In a fight: the prompt keeps who it has, and what you change here counts once it ends."]
			.. "|r\n",
	}
end

-- Four questions, top to bottom: what to cast, who it goes to (with the group
-- and raid settings under their own heading), who comes first, and who is
-- skipped or never offered.
function Page.BuildWhoTab()
	-- The dropdown in the order the per-spell switches are drawn, Automatic
	-- first: AceConfig would otherwise sort it by the translated names.
	local function BuffOrder()
		local keys = { "auto" }
		for _, buff in ipairs(ns.GetClassBuffs(ns.caps.class) or {}) do
			keys[#keys + 1] = buff.key
		end
		return keys
	end

	-- A class with one spell to give has nothing to choose between, the rule
	-- AddBuffToggles already follows. Except where Automatic never reaches for
	-- that one spell: the dropdown is then the only way to offer it at all.
	local function OneBuff()
		local buffs = ns.GetClassBuffs(ns.caps.class) or {}
		return #buffs == 1 and not buffs[1].neverAuto
	end

	-- The class's own spells that "Skip players it does nothing for" holds
	-- back, by name, so the tooltip names what the switch acts on here.
	local function ManaOnlyNames()
		local names = {}
		for _, buff in ipairs(ns.GetClassBuffs(ns.caps.class) or {}) do
			if buff.manaOnly then names[#names + 1] = ns.BuffName(buff) end
		end
		return names
	end

	-- Whether the rule about the buffs carrying `flag` has one to work on: the
	-- one pinned, or one that is learned and switched on. The dropdown under a
	-- buff goes by the same (AddBuffToggles): a live switch under a buff that is
	-- off read as if that buff were still given out.
	local function RuleAtWork(flag)
		local pin = ns.PinnedBuff()
		if pin then return pin[flag] ~= nil and pin[flag] ~= false end
		for _, buff in ipairs(ns.GetClassBuffs(ns.caps.class) or {}) do
			if buff[flag] and ns.IsBuffKnown(buff) and not ns.BuffOff(buff, B()) then return true end
		end
		return false
	end

	-- The mana switch's label names the spells it holds back, so it reads as
	-- what it does here ("Only give Arcane Intellect to players with mana").
	local function RelevantLabel()
		local names = ManaOnlyNames()
		if #names == 0 then return L["Only give mana buffs to players with mana"] end
		return L["Only give %s to players with mana"]:format(table.concat(names, ", "))
	end

	-- For the chat line that names the switch (Favours.lua): under the one buff
	-- it is about, the window's row leaves the name out (Layout.lua, `short`).
	function ns.RelevantOnlyLabel()
		if #ManaOnlyNames() == 1 and not OneBuff() then return L["Only to players with mana"] end
		return RelevantLabel()
	end

	local function NoGroupBuffs()
		return not (ns.ClassHasGroupBuffs and ns.ClassHasGroupBuffs())
	end

	-- And whether none of those is learned yet, as the line under the switch says
	-- it: how many it takes and what is left in the bags then govern nothing. Of
	-- everything learned: a buff that is switched off has not been forgotten.
	local function GroupUnlearned()
		for _, buff in ipairs(ns.GetClassBuffs(ns.caps.class) or {}) do
			local info = ns.IsBuffKnown(buff) and ns.BuffInfo(buff)
			if info and info.groupRank then return false end
		end
		return true
	end

	-- One line per reagent the group spells this character would cast eat, as
	-- the bags hold it now: a group buff that is never offered is most often a
	-- bag with no candles in it, and nothing else on the page says so.
	local function ReagentLines()
		local lines, seen = {}, {}
		for _, buff in ipairs(ns.CastableBuffs()) do
			local info = ns.BuffInfo(buff)
			local item = info and info.groupReagent
			if item and not seen[item] then
				seen[item] = true
				local name = (ns.ReagentName and ns.ReagentName(item)) or tostring(item)
				local count = ns.ReagentCount and ns.ReagentCount(item)
				if count == nil then
					lines[#lines + 1] = "|cff888888"
						.. L["%s: the game does not say how many you carry."]:format(name) .. "|r"
				elseif count > 0 then
					lines[#lines + 1] = L["%s: %d in your bags"]:format(name, count)
				elseif ns.ReagentWaived and ns.ReagentWaived(info, count) then
					-- Forever's Reagent Economy (GroupBuffs.lua).
					lines[#lines + 1] = L["%s: none needed -- the game lets you cast without it."]:format(name)
				else
					lines[#lines + 1] = "|cffff8080"
						.. L["%s: none in your bags, so group buffs are not offered."]:format(name)
						.. "|r"
				end
			end
		end
		if #lines == 0 then
			-- Learned, and none of it on offer (switched off, or another spell
			-- picked): there is no reagent to count.
			if not GroupUnlearned() then return "" end
			return "|cff9d9d9d" .. L["You have not learned a group version of your buffs yet."] .. "|r"
		end
		return table.concat(lines, "\n")
	end

	-- Guarded: a `name` is read by AceConfig with nothing around it, and an item
	-- API that throws must not take the page down.
	local function ReagentText()
		local ok, text = pcall(ReagentLines)
		return ok and text or ""
	end

	-- A hunter has "Myself" here and nothing else (ForOthersOnly); so
	-- does a class whose only prompt waits on a switch here (a retail
	-- death knight's flask), or that switch could never be reached. A
	-- resurrection learned keeps it too: its switch (and the cures') is
	-- here, and a retail monk with it off would have no way back. The rule of
	-- every control here but asking (AskAlone, below).
	local function noPrompt()
		return not HasPrompt() and not Page.OwnSwitchWaiting() and not ResLearned()
	end

	local who = {
		type = "group",
		name = TAB.who,
		order = 2,
		-- The tab itself is there for every class: asking is, and a rogue has
		-- nothing else on it.
		args = {
			-- Who the prompt is on right now, over this page and People.
			rightNow = Page.RightNowNote(0.5),
			rightNowSkip = Page.RightNowNote(39.5, true),
			-- What a fight does to a change here: the window's strip says it, on
			-- each of the two pages (a control has one place). The old dialog,
			-- which puts both on this tab, says it once.
			combatNotice = CombatNotice(0.6),
			combatNoticePeople = CombatNotice(39.6, true),

			-------------------------------------------------- what to cast
			buffsHeader = { type = "header", name = L["What to cast"], order = 1 },
			choice = {
				type = "select",
				name = L["Buff to offer"],
				order = 2,
				values = BuffChoices,
				sorting = BuffOrder,
				-- Shown again for a pin, so there is a way back to Automatic.
				hidden = function() return OneBuff() and ns.PinnedBuff() == nil end,
				-- What the walk is honouring, rather than what is stored. The
				-- profile is shared, so a pin can be another class's, and read
				-- raw the dropdown was blank over a walk that was Automatic.
				get = function()
					local pin = ns.PinnedBuff()
					return pin and pin.key or "auto"
				end,
				set = bSet,
			},
			autoNote = {
				type = "description",
				order = 3,
				-- And while there is nothing left for it to say.
				hidden = function() return ns.PinnedBuff() ~= nil or AutoNote() == "" end,
				name = AutoNote,
			},
			-- Asked for here and set on another page: what is done about somebody
			-- who already has the buff.
			topUpHint = {
				type = "description",
				order = 5.9,
				hidden = function() return not HasClassBuffs() end,
				name = function()
					local choice = F().whenBuffed
					return L["Someone who already has it: %s. Change it on %s."]
						:format("|cffffffff" .. tostring(Page.WhenBuffedChoices()[choice] or choice) .. "|r",
							TabOf("when.whenBuffed"))
				end,
			},
			-- After the per-spell switches (4.1, 4.2, ...) and ahead of the mana
			-- switch: all of them decide what is cast. Only for a class whose list
			-- has a strongest buff to put first (a paladin's Kings on Classic Era,
			-- Burning Crusade and Forever), and not while one spell is pinned, which
			-- is all that is considered then, nor once the player has put the buffs
			-- in an order of their own (Buff order below): that is what it means then.
			kingsFirst = {
				type = "toggle",
				name = function()
					local buff = ns.StrongestBuff()
					return buff and L["%s first"]:format(ns.BuffName(buff)) or ""
				end,
				desc = function()
					local buff = ns.StrongestBuff()
					return buff and L["Offer %s to everybody before any other blessing. Somebody who already carries it from another paladin, or who cannot be given it, gets the blessing Automatic would have chosen instead; anybody carrying one of yours is left alone."]
						:format(ns.BuffName(buff)) or ""
				end,
				order = 4.8,
				width = "full",
				hidden = function() return ns.PinnedBuff() ~= nil or ns.StrongestBuff() == nil or ns.HasBuffOrder() end,
				get = function() return B().kingsFirst == true end,
				set = bSet,
			},
			-- For a class whose buffs overwrite one another (a paladin's
			-- blessings): leave alone whoever another paladin has blessed. Asked
			-- for on CurseForge, by a player whose group shares out the blessings.
			leaveBlessed = {
				type = "toggle",
				name = L["Skip players another paladin has blessed"],
				desc = L["On: somebody who already carries any blessing from another paladin is not offered one of yours, even one they lack. Somebody who asks you for a blessing by name is still offered it."],
				order = 4.85,
				width = "full",
				hidden = function() return not ns.EXCLUSIVE_BUFFS[ns.caps.class] end,
				get = function() return B().leaveBlessed == true end,
				set = bSet,
			},
			-- A melee blessing (Buffs.lua, meleeOnly) is no use to the three
			-- classes that never fight in melee. Asked for on CurseForge.
			skipCasters = {
				type = "toggle",
				name = function()
					for _, buff in ipairs(ns.GetClassBuffs(ns.caps.class) or {}) do
						if buff.meleeOnly then
							return L["Don't offer %s to mages, warlocks and priests"]:format(ns.BuffName(buff))
						end
					end
					return ""
				end,
				desc = L["On: they are never offered it, however the blessing would be chosen, since it does nothing for them. Their other blessings are still offered and refreshed. Somebody who asks you for it by name is still given it."],
				order = 4.86,
				width = "full",
				hidden = function() return not RuleAtWork("meleeOnly") end,
				get = function() return B().skipCasters == true end,
				set = bSet,
			},
			shoutMelee = {
				type = "toggle",
				name = L["Only when a tank or melee player is missing it"],
				desc = L["On: you are reminded of Battle Shout only when a tank or a melee player is missing it. Somebody whose class can also heal counts only when the game shows that they tank or fight in melee. A favour you owe and a request in chat are offered as usual."],
				order = 4.861,
				width = "full",
				hidden = function()
					local buff = ns.FindBuff(ns.caps.class, "battleshout")
					return not (buff and buff.recipientMelee)
				end,
				disabled = function()
					local buff = ns.FindBuff(ns.caps.class, "battleshout")
					return not (buff and ns.IsBuffKnown(buff)) or B().skip.battleshout == true
				end,
				get = function() return B().shoutMelee == true end,
				set = bSet,
			},
			shoutCombatInstances = {
				type = "toggle",
				name = L["Only in a fight in a dungeon or raid"],
				desc = L["On: you are reminded of Battle Shout only while you fight inside a dungeon or a raid. A favour you owe and a request in chat are offered at any time."],
				order = 4.862,
				width = "full",
				hidden = function()
					local buff = ns.FindBuff(ns.caps.class, "battleshout")
					return not (buff and buff.recipientMelee)
				end,
				disabled = function()
					local buff = ns.FindBuff(ns.caps.class, "battleshout")
					return not (buff and ns.IsBuffKnown(buff)) or B().skip.battleshout == true
				end,
				get = function() return B().shoutCombatInstances == true end,
				set = bSet,
			},
			-- Asked for on Discord: the prompt gone in a fight once the shout is up.
			shoutOffFight = {
				type = "toggle",
				name = L["Take my shout off the prompt when a fight starts"],
				desc = L["On: a shout on the prompt goes away as a fight starts, instead of staying until it ends. To be told when it drops during a fight, turn on its card on In a fight, under Actions to offer."],
				order = 4.863,
				width = "full",
				hidden = function()
					for _, buff in ipairs(ns.GetClassBuffs(ns.caps.class) or {}) do
						if buff.selfCast then return false end
					end
					return true
				end,
				-- Live while one shout it can let go of is known and not unticked.
				disabled = function()
					for _, buff in ipairs(ns.GetClassBuffs(ns.caps.class) or {}) do
						if buff.selfCast and ns.IsBuffKnown(buff) and B().skip[buff.key] ~= true
							and not (B().shoutCombatInstances == true and buff.recipientMelee) then
							return false
						end
					end
					return true
				end,
				get = function() return B().shoutOffFight == true end,
				set = bSet,
			},
			-- Asked for on GitHub (issue 12): WoW Forever's Fish Bowl, which Kings
			-- replaces. Only where the camp's Fish Bowl exists, and for a class
			-- whose strongest blessing is the one at stake.
			spareFishBowl = {
				type = "toggle",
				name = L["Offer Kings last to someone with a Fish Bowl's Boosted Stats"],
				desc = L["Sitting by a Fish Bowl gives Boosted Stats, 8% to all stats, and Blessing of Kings replaces it. On: somebody wearing it is offered your other blessings first, and Kings only when nothing else of yours is missing for them."],
				order = 4.87,
				width = "full",
				-- The Fish Bowl is a campsite's: only on a set that has campsites
				-- (Buffs.lua, campFeature), never by the client's name.
				hidden = function()
					if not next(ns.CAMP_FEATURE or {}) then return true end
					for _, buff in ipairs(ns.GetClassBuffs(ns.caps.class) or {}) do
						if buff.strongest then return false end
					end
					return true
				end,
				get = function() return B().spareFishBowl == true end,
				set = bSet,
			},
			-- Asked for on GitHub (issue 17): the strict one, under it. Greyed
			-- while the switch above is off, so the window does not draw it
			-- (the layout's `parents`).
			neverFishBowl = {
				type = "toggle",
				name = L["Never offer them Kings while it lasts"],
				desc = L["On: somebody wearing a Fish Bowl's Boosted Stats is not offered Blessing of Kings at all while it lasts, even with nothing else of yours missing. Somebody who asks you for Kings by name is still given it."],
				order = 4.871,
				width = "full",
				hidden = function()
					if not next(ns.CAMP_FEATURE or {}) then return true end
					for _, buff in ipairs(ns.GetClassBuffs(ns.caps.class) or {}) do
						if buff.strongest then return false end
					end
					return true
				end,
				disabled = function() return B().spareFishBowl ~= true end,
				get = function() return B().neverFishBowl == true end,
				set = bSet,
			},
			-- Asked for on CurseForge: WoW Forever's campsite gives Boosted
			-- Stamina, Intellect and Spirit, which a stronger Fortitude, Arcane
			-- Intellect or Divine Spirit is cast over. Only for a class with a
			-- buff a campsite's buff holds off (Buffs.lua, blockers).
			spareCamp = {
				type = "toggle",
				name = L["Leave a campsite's Boosted buffs alone"],
				desc = L["Resting at a campsite gives a Boosted buff, and a class buff of the same kind replaces it. On: nobody wearing one, you included, is offered the buff that would replace it, even a stronger one."],
				order = 4.872,
				width = "full",
				hidden = function()
					if not next(ns.CAMP_FEATURE or {}) then return true end
					for _, buff in ipairs(ns.GetClassBuffs(ns.caps.class) or {}) do
						for _, id in ipairs(buff.blockerIds or {}) do
							if ns.CAMP_FEATURE[id] then return false end
						end
					end
					return true
				end,
				get = function() return B().spareCamp == true end,
				set = bSet,
			},
			-- The per-spell switches (AddBuffToggles) sit at 4.1, 4.2, ... and
			-- this one after them: all three decide what is cast. Only for a
			-- class with a mana-only spell, which is all it holds back.
			relevantOnly = {
				type = "toggle",
				name = RelevantLabel,
				desc = function()
					local names = ManaOnlyNames()
					if #names == 1 then
						return L["%s is not offered to players without mana, such as warriors and rogues."]:format(names[1])
					end
					return L["%s are not offered to players without mana, such as warriors and rogues."]
						:format(table.concat(names, ", "))
				end,
				order = 4.9,
				width = "full",
				-- A mage's page is this row: her one buff has no switch to go with.
				hidden = function()
					if #ManaOnlyNames() == 0 then return true end
					return not OneBuff() and not RuleAtWork("manaOnly")
				end,
				get = fGet,
				set = fSet,
			},
			-- Below the per-spell switches, because when it is red the thing it
			-- is about is the dropdown at the top rather than the switches.
			pinNote = {
				type = "description",
				order = 5,
				fontSize = "medium",
				hidden = function() return ns.PinnedBuff() == nil end,
				name = function() return PinExplanation() end,
			},

			-------------------------------------------------- buff order
			-- A list of the class's buffs in the order they are tried, each with
			-- an arrow up and one down (the window draws these five as one piece,
			-- Window/WidgetsOrder.lua; the old dialog gets a dropdown and buttons).
			orderHeader = { type = "header", name = L["Buff order"], order = 6, hidden = OrderHidden },
			orderNote = {
				type = "description",
				order = 6.1,
				hidden = OrderHidden,
				name = OrderNote,
			},
			orderPick = {
				type = "select",
				name = L["Buff order"],
				order = 6.2,
				values = OrderChoices,
				sorting = OrderKeys,
				hidden = OrderHidden,
				get = OrderPick,
				set = function(_, value) orderPicked = value end,
			},
			orderUp = {
				type = "execute",
				name = L["Move up"],
				order = 6.3,
				hidden = OrderHidden,
				disabled = function() return OrderRank(OrderPick()) <= 1 end,
				func = function() MoveOrder(-1) end,
			},
			orderDown = {
				type = "execute",
				name = L["Move down"],
				order = 6.4,
				hidden = OrderHidden,
				disabled = function()
					local rank = OrderRank(OrderPick())
					return rank == 0 or rank >= #OrderKeys()
				end,
				func = function() MoveOrder(1) end,
			},
			-- Only once something has been moved: Automatic needs no way back.
			orderReset = {
				type = "execute",
				name = L["Back to Automatic"],
				order = 6.5,
				hidden = function() return OrderHidden() or not ns.HasBuffOrder() end,
				func = function()
					if ns.ClearBuffOrder() then
						restyleAndMacro()
						ns.RefreshOptionsDisplay()
					end
				end,
			},

			-------------------------------------------------- a blessing a class
			-- Asked for on CurseForge by a paladin: Wisdom for mages, say, where
			-- the order would give them Kings.
			classNote = {
				type = "description",
				order = 6.6,
				fontSize = "medium",
				hidden = ClassHidden,
				name = ClassNote,
			},
			classPick = {
				type = "select",
				name = L["Class"],
				order = 6.7,
				values = ClassChoices,
				sorting = ClassKeys,
				hidden = ClassHidden,
				get = ClassPick,
				set = function(_, value) classPicked = value end,
			},
			classBlessing = {
				type = "select",
				name = L["Blessing for that class"],
				desc = L["Automatic leaves this class to your buff order."],
				order = 6.8,
				values = function()
					local values = { auto = L["Automatic"] }
					for _, buff in ipairs(ns.ClassBlessings()) do
						values[buff.key] = ns.BuffName(buff) or buff.key
					end
					return values
				end,
				sorting = function()
					local keys = { "auto" }
					for _, buff in ipairs(ns.ClassBlessings()) do keys[#keys + 1] = buff.key end
					return keys
				end,
				hidden = ClassHidden,
				get = function()
					local buff = ClassBlessing(ClassPick())
					return buff and buff.key or "auto"
				end,
				set = function(_, value)
					B().forClass[ClassPick()] = (value ~= "auto") and value or nil
					restyleAndMacro()
					ns.RefreshOptionsDisplay()
				end,
			},
			-- Only once a class has one: nothing chosen needs no way back.
			classReset = {
				type = "execute",
				name = L["Clear every class's blessing"],
				order = 6.9,
				hidden = function() return ClassHidden() or next(B().forClass) == nil end,
				-- Every class's pick goes at once, as Clear the list asks for its own.
				confirm = true,
				confirmText = L["Clear the blessing picked for every class?"],
				func = function()
					wipe(B().forClass)
					restyleAndMacro()
					ns.RefreshOptionsDisplay()
				end,
			},

			-------------------------------------------------- who it goes to
			sourcesHeader = { type = "header", name = L["Offer my buff to"], order = 10 },
			-- Every source off, and the only symptom is a prompt that never
			-- appears -- which is what a broken addon looks like.
			emptyWarning = {
				type = "description",
				order = 10.5,
				-- The same answer the page's red dot reads (Shared.lua).
				hidden = function() return not Page.NoSources() end,
				name = "|cffff8080"
					.. L["Everything here is off, so the prompt will never appear."] .. "|r",
			},
			owed = {
				type = "toggle",
				name = L["People who buff me"],
				-- A function: a warrior's shout reaches only his group (his own
				-- subgroup in a raid on the older flavours), so a stranger who
				-- buffed him is turned down until they join.
				desc = function()
					if OnlyReachesGroup() then
						if ns.GroupMeansSubgroup() then
							return L["Offer a buff back to anyone who buffs you. Yours reaches only your own party (in a raid, your subgroup), so someone outside it is offered once they join."]
						end
						return L["Offer a buff back to anyone who buffs you. Yours reaches only your group, so someone outside it is offered once they join."]
					end
					return L["Offer a buff back to anyone who buffs you, in your group or not."]
				end,
				order = 11,
				width = "full",
				get = sGet,
				set = sSet,
			},
			group = {
				type = "toggle",
				name = L["My party and raid"],
				order = 12,
				width = "full",
				get = sGet,
				set = sSet,
			},
			-- Their pets, under the switch it widens (asked for on CurseForge
			-- by a hunter and a warlock). Off until ticked, and not shown
			-- while the group is off, when it would offer nobody: search
			-- still finds it (the layout's `parents`).
			pets = {
				type = "toggle",
				name = L["My group's pets too"],
				desc = L["Also offers your buffs to a hunter's beast or a warlock's demon in your party or raid. The press finds a pet by its name, so one that shares its name may be missed."],
				order = 12.5,
				width = "full",
				hidden = function() return not S().group end,
				get = sGet,
				set = sSet,
			},
			-- The group split with the other Manners users of your class in it
			-- (Share.lua), under the switch it narrows. On: it only takes double
			-- offers away. Not shown while the group is off; search still finds
			-- it (the layout's `parents`).
			share = {
				type = "toggle",
				name = L["Split the group with others of my class who use Manners"],
				desc = L["With another Manners user of your class in the group, each of you is offered different people. Favours, requests, your target and your focus always come up, and so does anybody still without the buff after 45 seconds."],
				order = 12.6,
				width = "full",
				hidden = function() return not S().group end,
				get = sGet,
				set = sSet,
			},
			strangers = {
				type = "toggle",
				name = L["Passers-by: players near me who are not in my group"],
				-- IterateUnits asks target, mouseover and focus before it
				-- touches a single nameplate.
				desc = function()
					return L["Seen through nameplates, your target, focus and mouseover."] .. " "
						.. L["They are offered unless a switch on %s holds them back."]:format(TabOf("who.quietInTowns"))
				end,
				order = 13,
				width = "full",
				-- Hidden, not disabled: nothing on this page could ever make a
				-- shout reach a stranger.
				hidden = OnlyReachesGroup,
				get = sGet,
				set = sSet,
			},
			strangersPlatesNote = {
				type = "description",
				order = 13.05,
				hidden = PlatesHidden,
				-- Red, under the page's red dot: passers-by are switched on and
				-- Manners can hardly find any.
				name = function()
					return "|cffff8080"
						.. ns.PlatesNote(L["Turn on friendly nameplates so Manners can see passers-by: without them it sees almost nobody outside your group."])
						.. "|r"
				end,
			},
			strangersShowPlates = {
				type = "execute",
				name = function() return ns.PlatesButton() end,
				desc = function() return ns.PlatesButtonDesc() end,
				order = 13.06,
				hidden = PlatesHidden,
				-- The client refuses the setting in a fight.
				disabled = function() return InCombatLockdown() end,
				func = function()
					if ns.ShowFriendlyPlates() then ns.RefreshOptionsDisplay() end
				end,
			},
			-- Their pets, under the switch it widens (issue 98). Off until
			-- ticked, and not shown with Passers-by off or when nothing
			-- reaches them (the layout's `parents`).
			strangerPets = {
				type = "toggle",
				name = L["Passers-by's pets too"],
				desc = L["Also offers your buffs to a hunter's beast or a warlock's demon outside your group, while you target or focus it or its nameplate shows. One that shares its name with anything near you is left out."],
				order = 13.31,
				width = "full",
				hidden = function() return OnlyReachesGroup() or not S().strangers end,
				get = sGet,
				set = sSet,
			},
			strangersNote = {
				type = "description",
				order = 13.1,
				hidden = function() return not OnlyReachesGroup() end,
				-- A shout is cast on yourself; Earth Shield, Beacon of Light or
				-- Symbiosis goes to a member of your group, never on yourself.
				name = function()
					for _, buff in ipairs(ns.CastableBuffs()) do
						if not buff.selfCast then
							return "|cff888888"
								.. L["What you can offer goes only to members of your group, so there is nothing for passers-by."]
								.. "|r"
						end
					end
					-- How far a shout reaches is the client's (Buffs.lua): your own
					-- party on Classic Era and Burning Crusade, the whole raid
					-- round you on WoW Forever, Mists and retail.
					return "|cff888888"
						.. (ns.PARTY_IS_SUBGROUP
							and L["Everything you can offer is cast on yourself and reaches only your party, so there is nothing for passers-by."]
							or L["Everything you can offer is cast on yourself and reaches your party and raid around you, so there is nothing for passers-by."])
						.. "|r"
				end,
			},
			-- The two passer-by settings, right under the switch they narrow
			-- and greyed while it is off. Which signal is measuring, and how
			-- well, is on Diagnostics.
			proximity = {
				type = "select",
				name = L["Passers-by within"],
				desc = L["Only passers-by are measured, and only roughly: the game gives no exact distance."],
				order = 13.2,
				width = "full",
				values = ProximityChoices,
				sorting = ProximityOrder,
				hidden = OnlyReachesGroup,
				disabled = function() return not S().strangers end,
				get = fGet,
				set = fSet,
			},
			passersPicked = {
				type = "toggle",
				name = L["Only passers-by I target"],
				desc = L["Of the passers-by, only your target or focus is offered your buff. Your group, and people who buff you or ask, are offered as before."],
				order = 13.15,
				width = "full",
				hidden = OnlyReachesGroup,
				disabled = function() return not S().strangers end,
				get = fGet,
				set = fSet,
			},
			restingOnly = {
				type = "toggle",
				name = L["Only in cities and inns"],
				desc = L["Out in the world, passers-by are left alone; your group and people who buff you are offered anywhere."],
				order = 13.3,
				width = "full",
				hidden = OnlyReachesGroup,
				-- And while nothing at all is offered in cities and inns (When I hold
				-- back), which leaves it nobody to narrow to. Not while it is ticked: it
				-- still leaves passers-by alone out in the world, and must come off. Nor
				-- with that rule for cities or for inns alone, the other half being left.
				disabled = function()
					-- A passer-by's cure keeps to it too, with a switch of its own.
					return not (S().strangers or S().curesStrangers) or Page.TownsQuiet()
				end,
				get = fGet,
				set = fSet,
			},
			quietInTowns = {
				type = "toggle",
				name = L["Offer nothing in cities and inns"],
				-- The other switch's page is named, read when the tooltip is: that
				-- switch comes with Manners: My Buffs, so only while it runs.
				desc = function()
					local text = L["On: in a city or an inn nobody is offered anything, not even your group or somebody you owe. Your target and focus still are."]
					if not OwnModuleOn() then return text end
					return text .. " " .. L["Your own buffs have a switch of their own: %s."]
						:format(Page.Ref(L["Remind me of my own buffs in cities and inns"], TabOf("who.ownCities")))
				end,
				order = 13.35,
				width = "full",
				get = fGet,
				set = fSet,
			},
			-- Where that switch holds (asked for on CurseForge: no offers in a
			-- city, but the people resting at an inn buffed). A city is a
			-- capital by the map the client says you are on (Range.lua,
			-- ns.InCity); a map it will not name counts as both.
			quietInTownsWhere = {
				type = "select",
				name = L["Where"],
				desc = L["A city is a capital, such as Stormwind or Orgrimmar; an inn is anywhere else you rest. When the game will not say which map you are on, both count."],
				order = 13.355,
				values = {
					both = L["Cities and inns"],
					cities = L["Cities only"],
					inns = L["Inns only"],
				},
				sorting = { "both", "cities", "inns" },
				disabled = function() return F().quietInTowns ~= true end,
				get = fGet,
				set = fSet,
			},
			-- The same rule inside an instance: a player asked on CurseForge for
			-- no offers in a dungeon, where the group sorts out its own buffs.
			quietInInstances = {
				type = "toggle",
				name = function() return Page.InstancesLabel() end,
				-- A battleground or an arena has its own switch beside it
				-- (When.lua, Battle.lua), which decides there alone: neither
				-- moves the other.
				desc = function()
					return L["On: in a dungeon or a raid nobody is offered anything, not even your group or somebody you owe. Your target, your focus and your own buffs still are. Battlegrounds and arenas go by %s."]
						:format("|cffffd100" .. L["Offer nothing in battlegrounds and arenas"] .. "|r")
				end,
				order = 13.36,
				width = "full",
				get = fGet,
				set = fSet,
			},
			-- Short buffs alone held back while resting (asked for on CurseForge: a
			-- druid wants Mark of the Wild shared everywhere and Thorns not).
			quietShortInTowns = {
				type = "toggle",
				name = L["Hold back short buffs in cities and inns"],
				desc = L["On: in a city or an inn, a buff that lasts only a few minutes, such as Thorns, is not offered. Your target, your focus and anybody who asks for it by name still get it."],
				order = 13.356,
				width = "full",
				get = fGet,
				set = fSet,
			},
			quietShortMinutes = {
				type = "range",
				name = L["A buff counts as short up to"],
				desc = L["In minutes."] .. " " .. L["Buffs that last up to this long are held back in a city or an inn."],
				order = 13.357,
				min = 5,
				max = 60,
				step = 5,
				disabled = function() return F().quietShortInTowns ~= true end,
				get = fGet,
				set = fSet,
			},
			-- Both place rules leave the target and focus alone; this takes
			-- them in (a player asked on GitHub for no offers at all in a
			-- city).
			quietTargets = {
				type = "toggle",
				name = L["These places hold back my target and focus too"],
				-- And a battleground or an arena with its own switch on, which is
				-- the same rule there (Queue.lua, inTown).
				desc = L["Off: the switches for cities, inns, dungeons, raids and battlegrounds never hold back somebody you target or focus. On: they do. The switch for short buffs never does."],
				order = 13.37,
				width = "full",
				-- Nothing for it to widen while no rule it goes for is on.
				hidden = function()
					return F().quietInTowns ~= true and F().quietInInstances ~= true
						and ns.db.profile.battle.team ~= false
				end,
				get = fGet,
				set = fSet,
			},
			-- The source that reads chat. The full rule for what counts as
			-- asking lives in Requests.lua, which is the rule in code.
			asked = {
				type = "toggle",
				name = L["People who ask me in chat"],
				-- Chat reaches an addon hidden wherever the game restricts it: Blizzard's
				-- ChatInfoDocumentation.lua, SecretInChatMessagingLockdown, on WoW Forever and retail.
				desc = function()
					local text = L["For a minute, offer your buff to someone who asks for it (\"fort pls\"); off by default because chat is guesswork."]
					if ns.caps.family ~= "modern" then return text end
					return text .. " " .. L["In dungeons and raids the game hides chat from Manners, so a request there is not heard."]
				end,
				order = 14,
				width = "full",
				get = sGet,
				set = sSet,
			},
			-------------------------------------------------- group and raid
			-- Group buffs (GroupBuffs.lua) only ever replace offers to your
			-- party, so they follow My party and raid. Shown to the classes that
			-- have a group version at all, learned yet or not.
			groupHeader = { type = "header", name = L["My group and raid"], order = 20 },
			groupBuffsUse = {
				type = "toggle",
				name = L["Use group buffs"],
				-- Worded for this class and the group spells it has learned.
				desc = function() return (ns.GroupBuffDescriptions()) end,
				order = 21,
				width = "full",
				hidden = NoGroupBuffs,
				disabled = function() return not S().group end,
				get = function() return ns.db.profile.groupBuffs.use end,
				-- The next scan (a fraction of a second) folds or unfolds the
				-- party, and the macro follows it.
				set = function(_, v) ns.db.profile.groupBuffs.use = v end,
			},
			groupBuffsAtLeast = {
				type = "range",
				name = L["When this many need it"],
				desc = function()
					return select(2, ns.GroupBuffDescriptions()) .. " " .. L["At 1, even one person gets the group version."]
				end,
				order = 22,
				min = 1,
				max = 5,
				step = 1,
				hidden = function() return NoGroupBuffs() or GroupUnlearned() end,
				disabled = function() return not (S().group and ns.db.profile.groupBuffs.use) end,
				get = function() return ns.db.profile.groupBuffs.atLeast end,
				set = function(_, v) ns.db.profile.groupBuffs.atLeast = math.floor(v) end,
			},
			groupBuffsLowStock = {
				type = "range",
				name = L["Warn when this many reagents are left"],
				desc = function()
					return L["When a group cast brings a reagent down to this many, a line in chat says how many are left. It comes only with %s on."]
						:format(Page.RefTo(L["Show what Manners is doing in my chat window"], "general.verbose"))
				end,
				order = 22.2,
				min = 1,
				max = 20,
				step = 1,
				hidden = function() return NoGroupBuffs() or GroupUnlearned() end,
				-- Its lines are chat lines: nothing to set while every one is hidden.
				disabled = function()
					return not (S().group and ns.db.profile.groupBuffs.use) or ns.db.profile.silentChat == true
				end,
				get = function() return ns.db.profile.groupBuffs.lowStock end,
				set = function(_, v) ns.db.profile.groupBuffs.lowStock = math.floor(v) end,
			},
			groupBuffsRestNote = {
				type = "toggle",
				name = L["Also remind me in a city or an inn"],
				desc = L["On: when you arrive in a city or an inn with a reagent at or below that number, a line in chat says how many are left, so you can buy more."],
				order = 22.3,
				width = "full",
				hidden = function() return NoGroupBuffs() or GroupUnlearned() end,
				disabled = function()
					return not (S().group and ns.db.profile.groupBuffs.use) or ns.db.profile.silentChat == true
				end,
				get = function() return ns.db.profile.groupBuffs.restNote end,
				set = function(_, v) ns.db.profile.groupBuffs.restNote = v end,
			},
			-- The switch they follow is on People: turned on from here in one
			-- press, so nobody is sent away to look for it.
			groupBuffsFix = {
				type = "execute",
				name = function() return L["Turn on %s"]:format(L["My party and raid"]) end,
				desc = function()
					return L["Group buffs go to your party and raid, and %s is off."]
						:format(Page.RefTo(L["My party and raid"], "who.group"))
				end,
				order = 22.4,
				hidden = function() return NoGroupBuffs() or S().group == true end,
				func = function() sSet({ "group" }, true) end,
			},
			reagentNote = {
				type = "description",
				order = 22.5,
				hidden = function()
					return NoGroupBuffs() or not (S().group and ns.db.profile.groupBuffs.use)
						or ReagentText() == ""
				end,
				name = ReagentText,
			},
			skipRaidGroups = {
				type = "multiselect",
				name = L["Raid groups I buff"],
				-- Somebody told "groups 1 to 4" should be able to untick the
				-- rest and forget about it.
				desc = L["In a raid, only these groups are offered your buff; people who buff you or ask are offered anyway."],
				order = 23,
				values = RaidGroupChoices,
				disabled = function() return not S().group end,
				-- Stored as the groups switched off, so a new profile buffs all
				-- eight and the box shows them ticked.
				get = function(_, group) return F().skipRaidGroups[group] ~= true end,
				set = function(_, group, on)
					F().skipRaidGroups[group] = (not on) or nil
				end,
			},
			-- A shout is cast on yourself and lands on whoever it reaches, so
			-- the ticks above cannot aim it: they choose whose missing shout
			-- brings the prompt up. How far it reaches is the client's
			-- (Buffs.lua: partyIsSubgroup on Classic Era and Burning Crusade).
			skipRaidGroupsNote = {
				type = "description",
				order = 23.1,
				hidden = function()
					if not S().group then return true end
					local castable = ns.CastableBuffs()
					if #castable == 0 then return true end
					for _, buff in ipairs(castable) do
						if not buff.selfCast then return true end
					end
					return false
				end,
				name = function()
					return "|cff888888" .. (ns.PARTY_IS_SUBGROUP
						and L["What you offer is cast on yourself and reaches only your own group of a raid, so the other groups' ticks change nothing."]
						or L["What you offer is cast on yourself and reaches every group of the raid around you: these ticks only choose whose missing buff brings the prompt up."])
						.. "|r"
				end,
			},

			-------------------------------------------------- who comes first
			-- Not a source: everybody here is already on the list by one of the
			-- sources above. This decides who reaches the top of it.
			firstHeader = { type = "header", name = L["Who comes first"], order = 30 },
			target = {
				type = "toggle",
				name = L["My target first"],
				-- Always offer (When to offer) reads nobody's buffs, so there is
				-- never a reading to promote a target on. The switch greys out
				-- then, and says why only while it is grey.
				desc = function()
					local text = L["Your target goes ahead of everyone when the game can see they lack the buff."]
					if F().whenBuffed == "always" then
						text = text .. "\n\n"
							.. L["Greyed out while |cffffd100Always offer|r is chosen on %s: nothing is read then."]:format(TabOf("when.whenBuffed"))
					end
					return text
				end,
				order = 31,
				width = "full",
				disabled = function() return F().whenBuffed == "always" end,
				get = prGet,
				set = prSet,
			},
			friends = {
				type = "toggle",
				name = L["Friends and guildmates first"],
				-- Inside a kind of offer and never across one, which is what the
				-- sort does; see BuildQueue.
				desc = L["Only changes the order; nobody is added or left out."],
				order = 32,
				width = "full",
				get = prGet,
				set = prSet,
			},
			readyCheck = {
				type = "toggle",
				name = L["My group first at a ready check"],
				desc = L["From a ready check until the pull, or for a minute once the check is over, group members missing your buff go first."],
				order = 33,
				width = "full",
				get = prGet,
				set = prSet,
			},
			revived = {
				type = "toggle",
				name = L["Group members just revived first"],
				desc = L["For two minutes after someone is brought back, they go first if they lack your buff."],
				order = 34,
				width = "full",
				get = prGet,
				set = prSet,
			},
			-- Asked for on CurseForge: your own buff before anybody else's.
			selfFirst = {
				type = "toggle",
				name = L["Myself first in line"],
				desc = L["Off: a buff you are missing waits behind your target, the people who buffed you and the people who asked. On: only your target comes ahead of it."],
				order = 35,
				width = "full",
				-- Your own buffs are My Buffs': nothing to put first without it.
				hidden = function() return not (ns.ModuleActive and ns.ModuleActive("mybuffs")) end,
				get = function() return ns.db.profile.priority.self == true end,
				set = function(_, value) ns.db.profile.priority.self = value == true end,
			},

			-------------------------------------------------- who to skip
			skipHeader = { type = "header", name = L["Who to skip"], order = 40 },
			minLevel = {
				type = "range",
				name = L["Skip players below level"],
				desc = L["Someone known only by name is offered anyway."],
				order = 41,
				min = 1,
				-- This client's level cap, as the repair has it (Core.lua):
				-- 70 on Burning Crusade, 90 on Mists and retail. A number
				-- when the tab is built, which AceConfig requires.
				max = ns.MaxPlayerLevel(),
				step = 1,
				get = fGet,
				set = fSet,
			},
			-- What the slider's 1 means, under it while it is there.
			minLevelNote = {
				type = "description",
				order = 41.5,
				hidden = function() return (tonumber(F().minLevel) or 1) > 1 end,
				name = "|cff888888" .. L["1: nobody is skipped for their level."] .. "|r",
			},
			requireInRange = {
				-- The label is the promise: only a known out-of-range is hidden.
				type = "toggle",
				name = L["Skip players out of range"],
				desc = L["If the game cannot tell the range they are still offered."],
				order = 42,
				width = "full",
				get = fGet,
				set = fSet,
			},
			-- For everybody, a favour owed included: see "flagged for PvP" in
			-- Queue.lua. The exception, and the countdown that is no
			-- exception, are what a player would ask about, so they are in
			-- the tooltip.
			skipPvP = {
				type = "toggle",
				name = L["Skip players flagged for PvP"],
				desc = L["Buffing somebody flagged for PvP flags you too. Ignored while you are flagged yourself, as in a battleground, but not while your own flag is running out."],
				order = 43,
				width = "full",
				get = fGet,
				set = fSet,
			},
			-- Asked for on CurseForge: see "in a fight" in Queue.lua.
			skipFighting = {
				type = "toggle",
				name = L["Skip players in a fight"],
				desc = L["Buffing somebody in a fight pulls you into it, and what they are fighting may turn on you. They are offered again once the fight is over. Your target and focus are still offered."],
				order = 43.2,
				width = "full",
				get = fGet,
				set = fSet,
			},
			-- Asked for by a player: see SelfServed in Queue.lua.
			skipSameClass = {
				type = "toggle",
				name = L["Skip players of my class, who can buff themselves"],
				desc = L["They are left out unless their level is too low for the rank you cast. People who buffed you or asked, your target and your focus are always offered."],
				order = 43.5,
				width = "full",
				get = fGet,
				set = fSet,
			},

			-- Asked for on CurseForge: leave a guild out of the list. A box, one
			-- name a line; your own guild's name works too.
			skipGuilds = {
				type = "input",
				name = L["Skip these guilds"],
				desc = L["One guild per line, as the game shows it under a player, then press Accept."]
					.. " " .. L["Their members are not offered anything, except your target, your focus and people who buffed you or asked."]
					.. " " .. L["*Gankers* leaves out every guild with Gankers in its name."],
				order = 43.6,
				multiline = 4,
				width = "full",
				get = fGet,
				set = function(info, value) fSet(info, ns.TidyGuildList(value)) end,
			},
			-- Asked for on GitHub (issue 30): see Mute in Queue.lua. Shown only
			-- while the mute list's saved table is there.
			skipMuted = {
				type = "toggle",
				name = L["Skip the players and guilds I have muted"],
				desc = L["Players on your mute list, by name or by guild, are not offered anything, not even when they ask, and are never asked for a buff. People who buffed you, your target and your focus are still offered."],
				order = 43.65,
				width = "full",
				hidden = function() return type(rawget(_G, "OlympusMuteDB")) ~= "table" end,
				get = fGet,
				set = fSet,
			},
			skipHigherPassers = {
				type = "toggle",
				name = L["Skip passers-by above my level"],
				desc = L["Your group, people who buff you or ask, and your target and focus are still offered. Players whose level is unknown are still offered too."],
				order = 43.68,
				width = "full",
				hidden = OnlyReachesGroup,
				disabled = function() return not S().strangers end,
				get = fGet,
				set = fSet,
			},
			higherPassersBy = {
				type = "range",
				name = L["Levels above mine that are still fine"],
				desc = L["At 0, only passers-by of your level or lower are offered. At 5, somebody up to five levels above you still is."],
				order = 43.685,
				min = 0,
				max = 20,
				step = 1,
				hidden = OnlyReachesGroup,
				disabled = function() return not (S().strangers and F().skipHigherPassers) end,
				get = fGet,
				set = fSet,
			},
			lowRankPassers = {
				type = "toggle",
				name = L["Give passers-by the lowest rank"],
				desc = L["On: somebody who is only passing by gets your first rank, to save mana. Your group, people who buff you or ask, and your target still get your best."],
				order = 43.69,
				width = "full",
				-- Retail and Mists have one spell to a buff: no rank to pick.
				hidden = function()
					if OnlyReachesGroup() then return true end
					for _, buff in ipairs(ns.GetClassBuffs() or {}) do
						if buff.ranks and #buff.ranks > 1 and not buff.item then return false end
					end
					return true
				end,
				disabled = function() return not S().strangers end,
				get = fGet,
				set = fSet,
			},
			-- Asked for on CurseForge: some classes left out as passers-by.
			-- Stored as the classes switched off, so a new profile offers all
			-- of them and the boxes show them ticked.
			skipNearbyClasses = {
				type = "multiselect",
				name = L["Classes I buff as passers-by"],
				desc = L["Passers-by of a class you untick are not offered your buff. Your group, people who buff you or ask, and your target and focus are offered anyway."],
				order = 43.7,
				values = ClassChoices,
				disabled = function() return not S().strangers end,
				hidden = OnlyReachesGroup,
				get = function(_, class) return F().skipNearbyClasses[class] ~= true end,
				set = function(_, class, on)
					F().skipNearbyClasses[class] = (not on) or nil
				end,
			},

			-------------------------------------------------- never offer
			neverHeader = { type = "header", name = L["Never offer"], order = 50 },
			neverNote = {
				type = "description",
				order = 51,
				fontSize = "medium",
				name = function()
					local count = #ns.NeverList()
					if count == 0 then
						return L["Nobody is on the list. Shift-right-click the prompt to add the person it shows, or type a name below."]
					end
					-- The favour exception (STATUS.md) is said every time the list
					-- is, rather than in a tooltip nobody hovers.
					local text = count == 1
						and L["One person is on the list. They are never offered anything as a passer-by or as a member of your group."]
						or L["%d people are on the list. They are never offered anything as passers-by or as members of your group."]:format(count)
					return text .. "\n\n"
						.. L["Somebody on it who buffs you is still offered the favour back. Shift-right-click them on the prompt to let that favour go."]
				end,
			},
			neverAdd = {
				type = "input",
				name = L["Add a name"],
				desc = L["Type it as the prompt shows it and press Enter."],
				order = 52,
				width = "full",
				-- Always empty: it is a box to type into, not a setting with a
				-- value to show back.
				get = function() return "" end,
				set = function(_, value) ns.PutOnNeverList(value, true) end,
			},
			neverPaste = {
				type = "input",
				name = L["Paste a list of names"],
				desc = L["One name per line, or several with commas between, as the prompt shows them. Press Accept to put them all on the list. Blank lines and names already on it are passed over."],
				order = 52.5,
				multiline = 4,
				width = "full",
				get = function() return "" end,
				set = function(_, value) ns.NeverOfferList(value) end,
			},
			neverPick = {
				type = "select",
				name = L["Pick a name"],
				order = 53,
				values = NeverChoices,
				disabled = function() return #ns.NeverList() == 0 end,
				-- Only somebody still on the list: the pick outlives a removal
				-- made from chat.
				get = function()
					if neverPicked and ns.IsNeverOffered(neverPicked) then return neverPicked end
					return nil
				end,
				set = function(_, value) neverPicked = value end,
			},
			neverRemove = {
				type = "execute",
				name = L["Remove from list"],
				order = 54,
				disabled = function()
					return not (neverPicked and ns.IsNeverOffered(neverPicked))
				end,
				func = function()
					local name = neverPicked and ns.AllowAgain(neverPicked)
					neverPicked = nil
					if name then
						ns.addon:Print(L["|cffffffff%s|r can be offered again."]:format(name))
					end
				end,
			},
			neverClear = {
				type = "execute",
				name = L["Clear the list"],
				order = 55,
				disabled = function() return #ns.NeverList() == 0 end,
				confirm = true,
				confirmText = L["Take everybody off the never-offer list?"],
				func = function()
					ns.ClearNeverList()
					neverPicked = nil
				end,
			},
			-- On Home, under the card: the buffs the game refused on somebody,
			-- held off them for ten minutes (Queue.lua), offered again on
			-- purpose. There only while one is held.
			heldRetry = {
				type = "execute",
				name = L["Offer held-back buffs again"],
				desc = L["A buff the game refused on somebody, or that came to nothing three times in a row, is not offered to them for ten minutes. This offers every such buff again now."],
				order = 56,
				hidden = function() return not ns.AnyHeldOff() end,
				func = function() ns.OfferHeldAgain() end,
			},
		},
	}
	AddBuffToggles(who.args)
	-- Last, over everything above and the per-spell switches alike.
	ForOthersOnly(who.args)
	-- Asking for buffs, added after it: a class with nothing for anybody else
	-- is the one it is for above all.
	Page.AddAskControls(who.args)
	-- And the resurrection's two switches: a class with nothing else for others
	-- has one too.
	Page.AddResControls(who.args)
	local modules = _G.MannersAPI
	if modules and type(modules.OptionsExtensions) == "function" then
		for _, build in ipairs(modules:OptionsExtensions("who")) do
			ns.Guard("module options extension who", build, modules, who.args)
		end
	end
	AskAlone(who.args, noPrompt)
	return who
end

-- Add a spell of my own (OwnSpells.lua), under Myself, after ForOthersOnly: a
-- hunter's own buffs are all his page has. The line under Mana Shield and the
-- wards (Buffs.lua, brief) is here too.
