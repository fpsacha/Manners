-- Manners -- options: the When to offer tab.

local _, ns = ...
local L = ns.L
local Page = ns.OptionsPage
local F, P, fGet, fSet = Page.F, Page.P, Page.fGet, Page.fSet
local HasClassBuffs, HasPrompt, OffersSelf, TAB = Page.HasClassBuffs, Page.HasPrompt, Page.OffersSelf, Page.TAB
local RefTo = Page.RefTo

-- When to offer, and when the prompt holds back. The favour, timing and
-- targeting controls are defined in Advanced.lua; the options window draws
-- them on this page, under these sections (Options/Window/Layout.lua).
-- What When they already have my buff can say, for its own box and for the line
-- on Buffs I give that names the choice (Who.lua, topUpHint).
function Page.WhenBuffedChoices()
	return {
		skip = L["Skip them (default)"],
		refresh = L["Offer a top-up when it runs low"],
		always = L["Always offer (costs a lot of mana)"],
	}
end

function Page.BuildWhenTab()
	-- A class with no mana bar has nothing to keep: the floor and the line
	-- under it go together. An unknown class (before the probe) shows both.
	-- The floor keeps mana back from other people, and the favours are other
	-- people's too: neither means anything to a class with nothing for them
	-- (a hunter), whose prompt is for its own buffs alone. A cure, a resurrection or a
	-- service is something for them (ns.HelpsOthers: Forever's shaman, retail's monk).
	local function noManaBar()
		local class = ns.caps and ns.caps.class
		return (class ~= nil and ns.MANA_CLASSES[class] ~= true) or not (HasClassBuffs() or ns.HelpsOthers())
	end
	-- In the window, whose slider says Off itself, nothing is drawn under a floor
	-- that is off; the old dialog has the choice greyed and the note.
	local function floorHidden()
		if noManaBar() then return true end
		return ns.OptionsWindow ~= nil and ns.OptionsWindow:IsShown() and (tonumber(F().manaFloor) or 0) <= 0
	end
	-- A class with nothing for others whose own buffs are not offered either, My
	-- Buffs being switched off (ns.KnownOwnFamilies): nothing is topped up at all,
	-- and the whole card goes.
	local function nobodysBuffs()
		return not HasClassBuffs() and not (ns.ModuleActive and ns.ModuleActive("mybuffs"))
	end
	-- How early a top-up comes, where there are any: other people's, or for a
	-- class with nothing for them its own (ns.SelfWhenBuffed).
	local function noTopUps()
		if nobodysBuffs() then return true end
		local when = F().whenBuffed
		if not HasClassBuffs() then when = ns.SelfWhenBuffed(F()) end
		return when ~= "refresh"
	end
	return {
		type = "group",
		name = TAB.when,
		order = 3,
		-- A hunter's prompt too, for his own buffs: the mount is still where
		-- it is hidden (the launcher and a press on a hidden prompt send him
		-- here), and a shaman's Lightning Shield is topped up from here.
		hidden = function() return not HasPrompt() end,
		args = {
			-- Who the prompt is on right now (Shared.lua).
			rightNow = Page.RightNowNote(0.5),
			-- About other people, which a class with nothing for them (a
			-- hunter) has none of: its choice there is about its own buffs.
			buffedHeader = {
				type = "header",
				name = function() return HasClassBuffs() and L["Topping people up"] or L["Top-ups"] end,
				order = 1,
				hidden = nobodysBuffs,
			},
			whenBuffed = {
				type = "select",
				name = L["When they already have my buff"],
				-- The favour exception is said here because none of the
				-- three choices touches it: BuildQueue offers a debt
				-- regardless of this setting. For a class with nothing for
				-- anybody else, what the choice does to its own buffs.
				desc = function()
					if not HasClassBuffs() then
						return L["Your own buffs are offered when none is up; with Offer a top-up when it runs low, also when one is running out (never an aura or an aspect)."]
					end
					-- By default not somebody who already has it with time to
					-- spare (Buffing back, "Refresh a buff they already have,
					-- to return a favour"): only with that on is it always.
					if F().repayCovered ~= true then
						return L["Someone who buffed you is offered a buff back unless they already have it with time to spare; Diagnostics shows which buffs Manners can see on others."]
					end
					return L["Someone who buffed you is always offered a buff back; Diagnostics shows which buffs Manners can see on others."]
				end,
				order = 2,
				width = "full",
				-- For its own buffs alone it says nothing while they are topped up
				-- anyway (Top up my own buffs before they run out).
				hidden = function() return nobodysBuffs() or not HasClassBuffs() and F().selfTopUp ~= false end,
				values = Page.WhenBuffedChoices(),
				-- Least to most mana, rather than the alphabet's order.
				sorting = { "skip", "refresh", "always" },
				get = fGet,
				set = fSet,
			},
			refreshUnder = {
				type = "range",
				name = L["Top up at most this early"],
				-- How the moment is worked out (Core.lua, ns.TopUpLead).
				desc = L["In minutes."] .. " " .. L["A buff is offered again when about a tenth of its time is left: a minute for a ten-minute buff, five for an hour. This is the most it can be. Your own buffs come a little earlier, and in a raid or a dungeon they all do."],
				order = 3,
				min = 1,
				max = 60,
				step = 1,
				hidden = noTopUps,
				get = fGet,
				set = fSet,
			},
			refreshRaid = {
				type = "range",
				name = L["Earlier in a raid or dungeon"],
				desc = L["In a raid or a dungeon top-ups come this many times earlier, so nobody runs out halfway through a fight. People outside your group are topped up only in the last half minute."],
				order = 3.5,
				min = 1,
				max = 4,
				step = 0.5,
				hidden = noTopUps,
				get = fGet,
				set = fSet,
			},
			-- Yours are topped up whatever the choice above says for other
			-- people (ns.SelfWhenBuffed), so these two are never hidden by it,
			-- and sit under a heading of their own.
			selfHeader = { type = "header", name = L["Topping up early"], order = 6 },
			selfTopUp = {
				type = "toggle",
				name = L["Top up my own buffs before they run out"],
				desc = L["Your own buffs, and the ones you put on yourself, are offered again shortly before they end, whatever When they already have my buff says for other people."]
					.. " " .. L["Food, flasks, elixirs and stat scrolls come up again only once they are gone, and so does what you put on a weapon while you are in no group."],
				order = 6.1,
				width = "full",
				get = fGet,
				set = fSet,
			},
			selfLead = {
				type = "range",
				name = L["Remind me this long before mine run out"],
				desc = L["In minutes."] .. " " .. L["At 0, Manners works it out from how long the buff lasts, and reminds you earlier in a dungeon or a raid. Any other time counts everywhere, but never more than half the buff's length."]
					.. " " .. L["Food, flasks, elixirs and stat scrolls are not counted: they come up once they are gone."],
				order = 6.2,
				min = 0,
				max = 10,
				step = 0.5,
				disabled = function() return not F().selfTopUp and F().whenBuffed ~= "refresh" end,
				get = fGet,
				set = fSet,
			},
			-- What the slider's 0 means, under it while it is there.
			selfLeadNote = {
				type = "description",
				order = 6.3,
				hidden = function() return (tonumber(F().selfLead) or 0) ~= 0 end,
				name = "|cff888888" .. L["Automatic: worked out from how long each buff lasts."] .. "|r",
			},
			alwaysNote = {
				type = "description",
				order = 4,
				-- About offers to other people, which a hunter makes none of.
				hidden = function() return F().whenBuffed ~= "always" or not HasClassBuffs() end,
				-- The second sentence is a setting on another tab going
				-- quiet. A target is promoted only on a reading that they
				-- lack the buff, and this mode takes no readings.
				name = function()
					return "|cffff8080"
						.. L["Everyone you offer to is offered again and again, even with a fresh buff."]
						.. "|r\n\n|cff888888"
						.. L["%s does nothing in this mode."]:format(RefTo(L["My target first"], "who.target"))
						.. "|r"
				end,
			},
			-- Somebody whose buffs the client will not show is offered
			-- "may already have it" (Queue.lua, UNVERIFIED_SECONDS); this offers them
			-- never. Always offer reads nothing, so nothing is refused there,
			-- and a class with nothing for anybody else is only offered its
			-- own buffs, which are always read.
			verifiedOnly = {
				type = "toggle",
				name = L["Don't offer when the game hides their buffs"],
				-- On Forever a battleground hides them from first to last (Battle.lua, HidesTeam).
				desc = function()
					local text = L["In a fight, and sometimes just after, the game hides other players' buffs. Off: yours is offered then all the same, marked \"may already have it\". On: only somebody who buffed you or asked is offered it."]
					if ns.caps.secretRestrictions ~= true then return text end
					return text .. " " .. L["In a battleground or an arena that is the whole match: nobody on your team is offered there."]
				end,
				order = 5,
				width = "full",
				-- A client without the restrictions hides nobody's (C_Secrets.HasSecretRestrictions).
				hidden = function()
					return ns.caps.secretRestrictions == false or F().whenBuffed == "always" or not HasClassBuffs()
				end,
				get = fGet,
				set = fSet,
			},

			-- The same over When I hold back, in the window alone.
			rightNowPlaces = Page.RightNowNote(12.9, true),

			-- A battleground or an arena, a situation of its own (Battle.lua):
			-- four switches on db.battle, which decide there whatever the
			-- place rules say: the team here, the line and the consumables
			-- with the switch each goes under (Window/Layout.lua), and the
			-- thanks with the thanks (Say.lua, battleThank).
			battleHeader = { type = "header", name = L["In battlegrounds and arenas"], order = 14.1 },
			battleTeam = {
				type = "toggle",
				-- The saved field says who is offered, the switch who is not, as
				-- every other switch of the page does: shown the other way round.
				name = L["Offer nothing in battlegrounds and arenas"],
				desc = function()
					return L["On: in a battleground or an arena nobody is offered anything but your target and focus. Off: your team is offered your buffs, freely while the gates are shut, then only out of a fight and within reach. %s does not count there, and your own buffs come up either way."]
						:format("|cffffd100" .. Page.InstancesLabel() .. "|r")
				end,
				order = 14.2,
				width = "full",
				-- About other people, which a class with nothing for them has none of.
				hidden = function() return not (HasClassBuffs() or ns.HelpsOthers()) end,
				get = function() return ns.db.profile.battle.team ~= true end,
				set = function(_, value)
					ns.db.profile.battle.team = value ~= true
					ns.Guard("battleground repaint", ns.Prompt.Refresh, ns.Prompt)
				end,
			},
			battleSpeak = {
				type = "toggle",
				name = L["Say my line in battlegrounds and arenas"],
				desc = function()
					return L["Off: nothing is said when you buff somebody in a battleground or an arena, whatever %s is set to. On: your line is said there as it is anywhere else."]
						:format("|cffffd100" .. L["Say a line when I buff someone"] .. "|r")
				end,
				order = 14.3,
				width = "full",
				hidden = function() return not HasClassBuffs() end,
				-- No line at all, none there either.
				disabled = function() return Page.SP().enabled ~= true end,
				get = function() return ns.db.profile.battle.speak == true end,
				-- The line is part of the armed macro, so it is built again.
				set = function(_, value)
					ns.db.profile.battle.speak = value == true
					ns.Prompt:InvalidateMacro()
				end,
			},
			-- It widens Consumables only in dungeons and raids (My own buffs), and
			-- is greyed while that or the reminders themselves are off.
			battleItems = {
				type = "toggle",
				name = L["Consumables in battlegrounds and arenas too"],
				desc = function()
					return L["On: battlegrounds and arenas count as a dungeon for %s. Off: your consumables wait there too."]
						:format("|cffffd100" .. L["Consumables only in dungeons and raids"] .. "|r")
				end,
				order = 14.5,
				width = "full",
				-- The reminders are My Buffs' own, and so is the switch this one widens.
				hidden = function() return not (ns.ModuleActive and ns.ModuleActive("mybuffs")) end,
				disabled = function() return ns.db.profile.sources.self ~= true or ns.db.profile.ownBuffs.itemsInDungeons ~= true end,
				get = function() return ns.db.profile.battle.items == true end,
				set = function(_, value)
					ns.db.profile.battle.items = value == true
					ns.Guard("battleground repaint", ns.Prompt.Refresh, ns.Prompt)
				end,
			},

			-- Only the mount has a switch: dead, a taxi and a vehicle are
			-- places nothing can be cast from, while a cast from a mount
			-- works and costs you the mount, a trade some players want.
			wayHeader = { type = "header", name = L["Hold back"], order = 10 },
			hideMounted = {
				type = "toggle",
				name = L["Hide the prompt while I'm mounted"],
				desc = L["Casting would dismount you; it is always hidden while dead, on a flight path or in a vehicle."],
				order = 11,
				width = "full",
				get = fGet,
				set = fSet,
			},
			hideFishing = {
				type = "toggle",
				name = L["Hide the prompt while I'm fishing"],
				desc = L["While a fishing pole is in your main hand, nobody is offered a buff, so a press never stops your fishing. A fishing lure for the pole still comes up."],
				order = 12,
				width = "full",
				get = fGet,
				set = fSet,
			},
			hideCrafting = {
				type = "toggle",
				name = L["Hide the prompt while I'm crafting"],
				desc = L["While a profession window is open, or while you are making something, nobody is offered a buff, so a press never gets in the way of your crafting. It never holds anything back in a fight."],
				order = 12.5,
				width = "full",
				get = fGet,
				set = fSet,
			},
			-- In a fight's own switch (Options/Look.lua, hideInFight), the same field
			-- drawn twice on purpose: it is one more thing the prompt is hidden for.
			-- The window's alone; the old dialog has it on its Look tab.
			hideInFight = {
				type = "toggle",
				name = L["Hide the prompt in a fight"],
				desc = L["Off the screen for the whole fight, and nothing casts from it meanwhile: not its key, not a name in its list, not the Manners macro on your bar. It comes back when the fight ends. A change made in a fight counts from the next one."],
				order = 12.6,
				width = "full",
				hidden = function() return not (ns.OptionsWindow and ns.OptionsWindow:IsShown()) end,
				get = Page.pGet,
				set = Page.pSet,
			},
			manaFloor = {
				type = "range",
				name = L["Save mana below"],
				-- What is still offered under it, by the choice below it
				-- (ns.ManaFloorKept): the two kinds that asked, and your own
				-- buff (Queue.lua, SelfEntry) wherever "Myself" is on; your own
				-- buff alone; or nothing.
				desc = function()
					local kept = ns.ManaFloorKept()
					local says = L["In percent of your mana."] .. " "
					if kept == "askedself" then
						return says .. L["Below this, only your own buff and people who buffed you or asked are offered."]
					elseif kept == "asked" then
						return says .. L["Below this, only people who buffed you or asked are offered."]
					elseif kept == "self" then
						return says .. L["Below this, only your own buff is offered."]
					end
					return says .. L["Below this, nothing is offered."]
				end,
				order = 13,
				min = 0,
				max = 90,
				step = 5,
				hidden = noManaBar,
				get = fGet,
				set = fSet,
			},
			-- What the floor still lets through (asked for on CurseForge: on
			-- WoW Forever most offers are favours, so a floor that kept them
			-- cast the mana away all the same). Read by BuildQueue
			-- (ns.ManaFloorKeeps); a favour held back stays owed and waits.
			-- Greyed while the floor is off, as Where is under its switch, or can hold nothing.
			manaFloorKeeps = {
				type = "select",
				name = L["While saving mana, still offer"],
				desc = L["Who is still offered while you are under the floor. Someone who buffed you and is held back stays owed, and is offered once your mana is back."],
				order = 13.2,
				values = {
					asked = L["People who buffed me or asked"],
					self = L["Only my own buff"],
					none = L["Nothing"],
				},
				sorting = { "asked", "self", "none" },
				hidden = floorHidden,
				disabled = function()
					local floor = tonumber(F().manaFloor) or 0
					return not (floor > 0) or ns.ManaFloorByCost(floor) == 0
				end,
				get = fGet,
				set = fSet,
			},
			-- What the floor does at its current value, said under it: off
			-- at 0, otherwise where it stops, what it still offers (the
			-- choice above, ns.ManaFloorKept) and where the rest resume
			-- (SavingMana lets go 5 points above the floor). Where the game hides
			-- your mana, the share it really stops at instead (ns.ManaFloorByCost).
			manaNote = {
				type = "description",
				order = 13.5,
				hidden = floorHidden,
				name = function()
					local floor = tonumber(F().manaFloor) or 0
					local kept = ns.ManaFloorKept()
					local at = floor > 0 and ns.ManaFloorByCost(floor) or nil
					local text
					if floor <= 0 then
						text = L["Off: buffs are offered at any mana."]
					elseif at == 0 then
						text = L["The game hides your mana from Manners, and no buff of yours is cheap enough to tell it by, so this holds nothing back. A higher number may."]
					elseif at then
						text = L["The game hides your mana from Manners, so it goes by what your buffs cost: this holds back below about %d%%."]
							:format(at)
					elseif kept == "askedself" then
						-- Your own buff is kept as well (see the slider's desc).
						text = L["Below %d%% only favours, requests and your own buff are offered; the rest come back at %d%%."]
							:format(floor, floor + 5)
					elseif kept == "asked" then
						text = L["Below %d%% only favours and requests are offered; the rest come back at %d%%."]
							:format(floor, floor + 5)
					elseif kept == "self" then
						text = L["Below %d%% only your own buff is offered; the rest come back at %d%%."]
							:format(floor, floor + 5)
					else
						text = L["Below %d%% nothing is offered; it all comes back at %d%%."]
							:format(floor, floor + 5)
					end
					return "|cff888888" .. text .. "|r"
				end,
			},
		},
	}
end
