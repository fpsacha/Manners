-- Manners: Combat -- cures and detected combat-action controls.

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("combat"), "Manners module API is missing")
local L = ns.L
local Page = assert(ns.OptionsPage, "Manners options API is missing")
local W = assert(ns.WindowWidgets, "Manners options window is missing")

local function Profile()
	return api:GetProfile()
end

-- The frames a card may wear, the plain gold edge first (Looks.COMBAT_ONLY names them).
local FRAMES, FRAME_ORDER = { plain = L["Plain gold"] }, {}
for key, name in pairs(ns.Looks.COMBAT_ONLY) do
	FRAMES[key] = name
	FRAME_ORDER[#FRAME_ORDER + 1] = key
end
table.sort(FRAME_ORDER, function(a, b) return FRAMES[a] < FRAMES[b] end)
table.insert(FRAME_ORDER, 1, "plain")

local function NoCures()
	return not api:ModuleActive("combat") or not ns.ClassHasCures()
end

local function Source(key)
	local profile = Profile()
	return profile and profile.sources[key] == true
end

-- The label and the tooltip of the two buttons that lead to the cure button for a fight.
local function CureFightName()
	return L["Cure in a fight too: %s"]:format(Page.P().cureFight == true and L["On"] or L["Off"])
end
local function CureFightDesc()
	return L["The cure button for a fight is set on its own page: %s, with its key and which cure Shift and Ctrl cast."]
		:format(Page.RefTo(
			L["Show my cure on a button in a fight, only while somebody needs it"],
			"appearance.cureFight"))
end

api:RegisterOptionsExtension("who", function(_, args)
	local function CuresOff()
		return not (Source("cures") or Source("curesStrangers") or Source("curesSelf"))
	end
	-- What is about every cure is there while there is one: greyed at the foot of
	-- the card, it never said what it waited for.
	local function NothingCured() return NoCures() or CuresOff() end
	args.curesHeader = { type = "header", name = L["Cures"], order = 14.9, hidden = NoCures }
	args.curesNote = {
		type = "description",
		order = 14.91,
		hidden = NoCures,
		name = function() return "|cff888888" .. ns.CureSummary() .. "|r" end,
	}
	args.cures = {
		type = "toggle",
		name = L["Cure my party and raid"],
		desc = L["Out of a fight, offer to take a poison, a disease, a curse or a harmful spell off someone in your party or raid, with the spell your class has for it. A cure comes before a buff for the same person, and after a favour you owe."],
		order = 14.92, width = "full", hidden = NoCures,
		get = Page.sGet, set = Page.sSet,
	}
	args.curesStrangers = {
		type = "toggle",
		name = L["Cure passers-by"],
		desc = L["The same for players near you who are not in your group, seen through nameplates, your target, focus and mouseover."],
		order = 14.93, width = "full", hidden = NoCures,
		get = Page.sGet, set = Page.sSet,
	}
	args.curesSelf = {
		type = "toggle",
		name = L["Cure myself too"],
		desc = L["Out of a fight, offer to take a poison, a disease, a curse or a harmful spell off yourself, with the spell your class has for it. It comes before your own buffs."],
		order = 14.935, width = "full", hidden = NoCures,
		get = Page.sGet, set = Page.sSet,
	}
	args.curesFirst = {
		type = "toggle",
		name = L["Cures before everything else"],
		desc = L["Off: a cure waits behind your target and anybody you owe a buff. On: it comes first, for them too. Only somebody to resurrect goes ahead of it."],
		order = 14.945, width = "full", hidden = NothingCured, disabled = CuresOff,
		get = function() return ns.db.profile.priority.cures == true end,
		set = function(_, value) ns.db.profile.priority.cures = value == true end,
	}
	args.cureSeconds = {
		type = "range",
		name = L["Only when it has at least this long left"],
		desc = L["In seconds."] .. " " .. L["A poison, disease, curse or spell about to run out on its own is left alone. One with no timer is never offered."]
			.. " " .. L["10 by default. At 0, one about to run out is offered too."],
		order = 14.94, min = 0, max = 120, step = 1,
		hidden = NothingCured, disabled = CuresOff,
		get = Page.fGet, set = Page.fSet,
	}
	-- The cure button for a fight has its own switch, on In a fight, off: how it
	-- stands and the way there, right under the switch for out of one (a
	-- CurseForge report: the switch here was on, and nothing came in a fight).
	args.curesFight = {
		type = "execute",
		name = CureFightName,
		desc = CureFightDesc,
		order = 14.925,
		hidden = function() return NoCures() or not ns.CureFight or not ns.CureLearned() end,
		func = function()
			if ns.OptionsWindow and ns.OptionsWindow:IsShown() then ns.WindowUI.Choose({ path = "appearance.cureFight" }) end
		end,
	}
end)

api:InsertLayoutItems("who", "who.resStrangers", {
	"who.curesNote", "who.cures", { "who.curesFight", indent = true }, "who.curesStrangers", "who.curesSelf",
	-- About all three, so under none of them.
	"who.cureSeconds", "who.curesFirst",
})

-- The kind of an action, read in one place (MomentsCard.lua, Card.Kind): its word goes by it too.
local function ActionGroup(row)
	return row.race and "racial" or ns.MomentCard.Kind(row)
end

-- What the client keeps from addons in a fight (WoW Forever and retail): said of
-- the actions that go by it, and on those clients alone; not of one the game draws there
-- itself (NeedBox.lua).
local function Hides(text, row)
	if ns.caps.family ~= "modern" or ns.NeedBox.Would(row) then return text end
	return text .. " " .. L["Where the game hides this from addons in a fight, as WoW Forever does, the card stays dark."]
end

local function ActionDescription(row)
	local category = row.category
	local key = row.key
	if category == "interrupt" or ActionGroup(row) == "interrupt" then
		return L["Lights up when your target is casting something you can stop."]
	end
	if category == "enemy_dispel" or ActionGroup(row) == "enemy_dispel" then
		return Hides(L["For enemies: lights up when your enemy target has a buff this can remove."], row)
	end
	if category == "self_warning" then
		return L["Lights up while your own Aspect of the Pack is on in a fight. One click puts your fighting aspect on instead."]
	end
	if category == "self_buff" then
		if ns.OwnTile.Would(row) then return ns.MomentCard.CALM end
		return L["Lights up when this buff of yours drops in a fight. Stays dark when Manners cannot tell."]
	end
	-- The racials (MomentsData.lua, `says`); Gift of the Naaru is a self-heal below.
	if row.says == "cleanse" then
		return Hides(L["Lights up when a poison, disease or bleed is on you."], row)
	end
	if row.says == "slowed" then
		return Hides(L["Lights up when you are slowed or rooted."], row)
	end
	if row.says == "stunned" then
		return L["Lights up when you are stunned."]
	end
	if row.says == "control" then
		return L["Lights up when you lose control of your character."]
	end
	if category == "target_heal" then
		return L["Lights up when your friendly target is low on health."]
	end
	if category == "target_freedom" then
		return Hides(L["Lights up when your friendly target is slowed or rooted."], row)
	end
	if category == "party_heal" then
		return Hides(L["Lights up when somebody in your group is low on health."], row)
	end
	if category == "enemy_self_heal" or category == "self_heal" then
		return L["Lights up when your health is low."]
	end
	if category == "self_resource" or ActionGroup(row) == "self_resource" then
		if key == "managem" then
			return L["Lights up when you are low on mana and have a mana gem, or can make one."]
		end
		local reads = {}
		for _, need in ipairs(row.needs or {}) do reads[need] = true end
		-- Life Tap: paid for in health, so it waits on its health line too.
		if reads.healthabove then
			return L["Lights up when you are low on mana and your health is at %d%% or more."]:format(ns.Sense.HealthLine(row))
		end
		if reads.lowmana then return L["Lights up when you are low on mana."] end
		return L["Lights up when you are low on mana, rage or energy."]
	end
	if key == "blink" then
		return ns.caps.secretRestrictions == true and L["Lights up when you are stunned."] or L["Lights up when you are stunned or rooted."]
	end
	if key == "slowfall" then
		return L["Lights up once you have been falling for a second, in a fight or out of one."]
	end
	if key == "coldsnap" then
		return L["Lights up when your health is low and a spell it brings back is on cooldown."]
	end
	if row.school then
		return L["Lights up when fire or frost hits you, or your target is casting it."]
	end
	if category == "self_defense" or ActionGroup(row) == "self_defense" then
		return L["Lights up when your health is low and it is not on you already."]
	end
	return L["Lights up when you need it."]
end

-- What an action waits for that is a share of something: its health (yours, or the friend's
-- it heals), and its mana, rage or energy. Each is its own (moments.healthBy and manaBy,
-- read by MomentsSense.lua's HealthLine and ManaLine), on the small box of its tile;
-- `healthabove` stays dark under its line instead of lighting there.
local HEALTH = { lowhealth = true, friendlowhealth = true, partylowhealth = true, healthabove = true }
local function Limits(row)
	local health, power
	for _, need in ipairs(row.needs or {}) do
		if HEALTH[need] then health = need end
		if need == "lowmana" or need == "lowpower" then power = need end
	end
	return health, power
end

-- The names of the boxes some switches stood in up to 1.16.3: still searched for.
local OLD_BOXES = {
	racial = L["Racial abilities"],
	self_defense = L["Defensive actions"], enemy_self_heal = L["Defensive actions"],
	control = L["Movement and control"], target_freedom = L["Movement and control"],
}

-- What the page draws, a tile each (FightPage.lua): filled as the options are built, with
-- the paths of everything on the tiles for the search and the short view.
local ACTIONS, TILE_PATHS = {}, {}

api:RegisterOptionsExtension("appearance", function(_, args)
	args.reactiveWards = {
		type = "toggle",
		name = L["Ward button when fire or frost hits me"],
		desc = L["When fire or frost hits you in a fight, a button with the right ward comes up and one click casts it. It goes away once you cast a ward, while one is on you, and when the fight ends."],
		order = 32.493,
		width = "full",
		image = function() return ns.ReactiveWards and ns.ReactiveWards.Icon() end,
		hidden = function()
			return not ns.ReactiveWards or not ns.ReactiveWards.Supported()
				or not ns.ReactiveWards.Knows()
		end,
		get = Page.pGet,
		set = function(info, value)
			Page.pSet(info, value)
			if value == true then
				ns.Guard("reactive wards", ns.ReactiveWards.Refresh, ns.ReactiveWards)
			else
				ns.Guard("reactive wards off", ns.ReactiveWards.Release, ns.ReactiveWards)
			end
		end,
	}
	-- The rows this character has learned, and how many of them are switched on.
	local function Learned()
		local out = {}
		for _, row in ipairs(ns.MOMENTS[ns.caps.class] or {}) do
			if ns.Moments.Has(row.key) then out[#out + 1] = row end
		end
		return out
	end
	-- Of those that can light on this client.
	local function CountOn()
		local on, n = 0, 0
		local switches = ns.db.profile.moments
		for _, row in ipairs(Learned()) do
			if ns.Moments.CanLight(row) then
				n = n + 1
				if switches[row.key] == true then on = on + 1 end
			end
		end
		return on, n
	end
	-- How many are on ahead of being learned.
	local function Waiting()
		local waiting = 0
		for _, row in ipairs(ns.MOMENTS[ns.caps.class] or {}) do
			if ns.db.profile.moments[row.key] == true and ns.Moments.Later(row.key) then waiting = waiting + 1 end
		end
		return waiting
	end
	local function Off() return api:ModuleActive("combat") ~= true end
	-- Every card off by the one switch over the page, the picks kept.
	local function CardsOff() return ns.db.profile.moments.cardsOff == true end
	local Groups = ns.Moments.Groups
	-- The group the page is about, or the first one (Groups.Choose).
	local function Group() return Groups.Chosen() or Groups.First() end
	local function Cards() return (Groups.PageKeys(Groups.Chosen())) end
	-- What all the cards share (Groups.lua, moments.row), put on them at once, out of a fight.
	local function RowGet(name) return ns.Moments.Groups.Look()[name] end
	local function RowSet(name, value)
		ns.Moments.Groups.Look()[name] = value
		ns.Guard("combat row", ns.Moments.Place)
	end

	args.combatActionOn = {
		type = "toggle", order = 32.499,
		name = L["Fight cards on"],
		desc = L["Off: no card lights up, and your picks, their order and their places are kept. The cure, breaking free, the wards and Mend Pet have their own switches, under Fight buttons."],
		width = "full", hidden = Off,
		disabled = function() return InCombatLockdown() end,
		get = function() return not CardsOff() end,
		set = function(_, value)
			ns.db.profile.moments.cardsOff = value ~= true
			ns.Guard("fight cards on", ns.Moments.Refresh, ns.Moments)
		end,
	}
	-- Once, for a profile whose cards were arranged another way before (Carry.lua).
	args.combatActionNews = {
		type = "description", order = 32.4991, width = "full", fontSize = "medium",
		name = L["Your cards are now one row. Move it as a whole with Move on screen."],
		hidden = function() return Off() or RowGet("news") ~= true or Groups.Count() > 1 end,
	}
	args.combatActionStatus = {
		type = "description", order = 32.4995, width = "full", fontSize = "medium",
		hidden = Off,
		name = function()
			local on, learned = CountOn()
			local waiting = Waiting()
			local ahead = waiting > 0 and "  " .. L["On, and ready the day you learn them: %d."]:format(waiting) or ""
			if learned == 0 then return waiting > 0 and W.Trim(ahead) or L["Turn on what you want ahead: each card is ready the day you learn it."] end
			return L["%d of %d on"]:format(on, learned) .. ahead
		end,
	}
	args.combatActionMove = {
		type = "execute", order = 32.4996,
		name = function()
			if ns.Moments.Moving() then return L["Done moving"] end
			return L["Move on screen"]
		end,
		desc = function()
			if not ns.Moments.AnyArmed() then return Page.NoCardToMove() end
			return Page.MoveDesc()
		end,
		disabled = function() return InCombatLockdown() or not ns.Moments.AnyArmed() end,
		hidden = Off,
		func = function() ns.Guard("move combat row", ns.Moments.ToggleMove) end,
	}
	args.combatActionTry = {
		type = "execute", order = 32.49961, name = L["Try it"],
		desc = L["Puts this window away and shows your cards where they stand: at rest, one needed, three needed, one pressed. Nothing is cast. Escape ends it."],
		disabled = function()
			if InCombatLockdown() or CardsOff() then return true end
			for _, key in ipairs(Groups.Keys()) do
				for _, entry in ipairs(ns.Moments.Rows()) do
					if entry.row.key == key and ns.Moments.CanLight(entry.row) then return false end
				end
			end
			return true
		end,
		hidden = function() return Off() or ns.OptionsFallback() end,
		func = function() ns.Guard("try the cards", ns.Moments.Try.Start) end,
	}
	-- For somebody with no card on: a few of their class, on with one click, and off again
	-- with the next until the page is left (FightPage.lua).
	local started
	function ns.Moments.Started() return started end
	function ns.Moments.KeepStart() started = nil end
	local function NoneOn()
		return #(Groups.PageKeys()) == 0 and Waiting() == 0
	end
	function ns.Moments.Offer() return not CardsOff() and NoneOn() and ns.Moments.Starters() or {} end
	args.combatActionStart = {
		type = "execute", order = 32.49955,
		name = function() return started and L["Take these back"] or L["Start with these"] end,
		desc = function()
			local names = {}
			for i, key in ipairs(started or ns.Moments.Offer()) do names[i] = ns.Moments.NameOf(key) or key end
			return (started and L["Turns off again: %s."] or L["Turns on: %s."]):format(table.concat(names, ", "))
		end,
		disabled = function() return InCombatLockdown() end,
		hidden = function() return Off() or not started and #ns.Moments.Offer() == 0 end,
		func = function()
			local m, keys, on = ns.db.profile.moments, started or ns.Moments.Offer(), started == nil
			Groups.Migrate(m)
			for _, key in ipairs(keys) do m[key] = on end
			-- The first of the list stands first.
			if on and Groups.List()[1] then
				local here = Groups.List()[1].keys
				for _, key in ipairs(keys) do
					if not Groups.Of(key) then here[#here + 1] = key end
				end
			else
				for _, key in ipairs(keys) do
					local i, k = Groups.Of(key)
					if i then table.remove(Groups.List()[i].keys, k) end
				end
			end
			started = on and keys or nil
			ns.Guard("combat action", ns.Moments.Refresh, ns.Moments)
		end,
	}
	-- The order of the row, for whoever does not drag: the card, and one step either way.
	-- On the page the card is the one clicked, and the two are arrows over the row.
	local chosen
	local function Chosen()
		local keys = Cards()
		for i, key in ipairs(keys) do
			if key == chosen then return i, keys end
		end
		return keys[1] and 1 or nil, keys
	end
	local function OrderOff() return InCombatLockdown() or CardsOff() or #Cards() < 2 end
	args.combatActionOrderPick = {
		type = "select", order = 32.5041, name = L["Order of the cards"],
		desc = L["Your first card stands leftmost, or on top. Drag the cards of the row, or choose one here and move it a step."],
		values = function()
			local values = {}
			for _, key in ipairs(Cards()) do values[key] = select(2, ns.Moments.FaceOf(key)) or key end
			return values
		end,
		sorting = Cards,
		width = "full", hidden = Off, disabled = OrderOff,
		get = function()
			local at, keys = Chosen()
			return at and keys[at]
		end,
		set = function(_, value) chosen = value end,
	}
	local function OrderStep(suffix, order, name, by)
		args["combatActionOrder" .. suffix] = {
			type = "execute", order = order, name = name, hidden = Off,
			disabled = function()
				local at, keys = Chosen()
				return OrderOff() or not at or keys[at + by] == nil
			end,
			func = function()
				local at, keys = Chosen()
				if not at or not keys[at + by] then return end
				chosen = keys[at]
				keys[at], keys[at + by] = keys[at + by], keys[at]
				ns.Guard("combat row order", ns.Moments.Groups.Reorder, keys)
			end,
		}
	end
	OrderStep("Left", 32.5042, L["Move the card a step towards the first"], -1)
	OrderStep("Right", 32.5043, L["Move the card a step towards the last"], 1)
	-- To what a fight does beside the cards, on a part of the page of its own.
	args.combatActionPrompt = {
		type = "execute", order = 32.5044, name = L["The buff prompt in a fight"],
		desc = L["What the buff prompt and its key do once a fight starts, and the fight buttons: your cure, breaking free, Mend Pet."],
		hidden = function() return Off() or ns.OptionsFallback() end,
		func = function() ns.WindowUI.ShowSub("combat", "combat.rota") end,
	}
	-- And to the buttons a fight brings up beside the cards, where this character has any.
	local BUTTONS = { breakFree = L["Break free"], cureFight = L["Cures"], mendInFight = ns.SpellNameFor(136),
		reactiveWards = L["Wards"] }
	local function Buttons()
		local out = {}
		for _, name in ipairs({ "breakFree", "cureFight", "mendInFight", "reactiveWards" }) do
			local item = ns.WindowUI and ns.WindowUI.Item("appearance." .. name)
			if item and BUTTONS[name] and not ns.WindowBind.Hidden(item) then out[#out + 1] = BUTTONS[name] end
		end
		return out
	end
	args.combatActionButtons = {
		type = "execute", order = 32.5045, name = L["Fight buttons"],
		desc = function() return L["You have: %s."]:format(table.concat(Buttons(), ", ")) end,
		hidden = function() return Off() or ns.OptionsFallback() or #Buttons() == 0 end,
		func = function() ns.WindowUI.ShowSub("combat", "combat.buttons") end,
	}
	-- Why Move is greyed, on its tip and beside it (Window/Layout.lua).
	function Page.NoCardToMove()
		if Waiting() > 0 and (CountOn()) == 0 then return L["A card can be moved once you have learned its spell."] end
		return L["Turn on at least one action first, so there is a card to move."]
	end
	-- Shown only once something was moved: a greyed reset beside the move read
	-- as a second, unclear way to place the prompt.
	local function Moved() return ns.Moments.Groups.Moved() end
	args.combatActionReset = {
		type = "execute", name = L["Reset position"], order = 32.4997,
		desc = L["Puts every card back in one row under you, at the usual size."],
		disabled = function() return InCombatLockdown() end,
		hidden = function() return Off() or #Learned() == 0 or not Moved() end,
		func = function() ns.Guard("reset combat prompt place", ns.Moments.ResetPosition, ns.Moments) end,
	}
	-- How the move screen behaves: its bar has the same switch.
	args.combatActionMoveSnap = {
		type = "toggle", name = L["Snap"], order = 32.49966, width = "full",
		desc = L["In the move screen, what you drag lines up with the middle of the screen, its edges and the other things there. Hold Alt while dragging to place it freely."],
		hidden = function() return Off() or #Learned() == 0 end,
		get = function() return ns.db.profile.moments.moveSnap ~= false end,
		set = function(_, value) ns.db.profile.moments.moveSnap = value == true end,
	}
	-- With more than one group: which of them the size, the gap, the lines, the place and the
	-- order here are of. On the page it is the one clicked on the small screen.
	args.combatActionGroup = {
		type = "select", name = L["Group"], order = 32.50335, width = "full",
		desc = L["Your cards stand in more than one group. Choose one to set it by itself."],
		hidden = function() return Off() or Groups.Count() < 2 end,
		values = function()
			local values = { all = L["All cards"] }
			for i, p in pairs(Groups.placed) do
				local names = {}
				for k, key in ipairs(p.keys) do names[k] = select(2, ns.Moments.FaceOf(key)) or key end
				values["g" .. i] = table.concat(names, ", ")
			end
			return values
		end,
		sorting = function()
			local list = { "all" }
			for i in ipairs(Groups.List()) do if Groups.placed[i] then list[#list + 1] = "g" .. i end end
			return list
		end,
		get = function() return Groups.Chosen() and "g" .. Groups.Chosen() or "all" end,
		set = function(_, value) Groups.Choose(tonumber(tostring(value):match("^g(%d+)$"))) end,
	}
	-- The usual place the group stands at, "free" for one that was moved.
	local function PlaceNow()
		local g = Groups.List()[Group()]
		return not g and "under" or g.place or "free"
	end
	-- Where the player had it, kept while a usual place is chosen.
	local function Free()
		local g = Groups.List()[Group()]
		return g ~= nil and (not g.place or g.own ~= nil)
	end
	args.combatActionPlace = {
		type = "select", name = L["Place"], order = 32.5034,
		desc = L["Where your row of cards stands. At your left or right it stands upright. Move on screen puts it anywhere."],
		values = function()
			local values = { under = L["Under you"], over = L["Over you"], left = L["Left"], right = L["Right"] }
			if Free() then values.free = L["Your own place"] end
			return values
		end,
		sorting = function()
			local list = { "under", "over", "left", "right" }
			if Free() then list[5] = "free" end
			return list
		end,
		width = "full", hidden = Off,
		disabled = function() return InCombatLockdown() end,
		get = PlaceNow,
		set = function(_, value) ns.Guard("combat row place", Groups.SavePlace, Group(), value) end,
	}
	-- Whether what `read` answers of each group differs between them, while the page is about
	-- all of them: one number would even them out unasked.
	local function Differ(read)
		if Groups.Chosen() then return false end
		local seen
		for i in pairs(Groups.placed) do
			local value = read(i)
			if seen ~= nil and value ~= seen then return true end
			seen = value
		end
		return false
	end
	local function OfAll(words, read)
		return function()
			if not Differ(read) then return words end
			return words .. "\n\n" .. L["Your groups differ here. Click a group to set it by itself."]
		end
	end
	-- The groups a size, a gap or a line is set for: the chosen one, else all.
	local function Each(what, change)
		local one = Groups.Chosen()
		if one then return ns.Guard(what, change, one) end
		for i = 1, #Groups.List() do ns.Guard(what, change, i) end
	end
	args.combatActionSize = {
		type = "range", name = L["Size"], order = 32.5035,
		desc = L["How big the cards are. Until you choose, 56, and 48 from seven cards on."],
		min = ns.Moments.Groups.SIZE_MIN, max = ns.Moments.Groups.SIZE_MAX, step = 1, width = "full",
		hidden = Off,
		disabled = function() return InCombatLockdown() end,
		-- Of all the groups it is the smallest card's; the page's box says the largest too.
		get = function()
			if Groups.Count() > 1 and not Groups.Chosen() then return (Groups.Sizes()) end
			local p, g = Groups.placed[Group()], Groups.List()[Group()]
			return p and p.size or g and g.size or Groups.UsualFor(#Groups.Keys())
		end,
		-- A card with a size of its own keeps its share of it; all the groups go by as much each.
		set = function(_, value)
			if Groups.Count() > 1 and not Groups.Chosen() then return ns.Guard("combat row size", Groups.Spread, value) end
			Each("combat row size", function(i) Groups.Resize(i, value) end)
		end,
	}
	local function GapOf(i)
		local g = Groups.List()[i]
		return g and g.gap or Groups.GAP
	end
	args.combatActionGap = {
		type = "range", name = L["Gap"], order = 32.50351,
		desc = OfAll(L["The space between two cards."], GapOf),
		min = 0, max = Groups.GAP_MAX, step = 1, width = "full",
		hidden = Off, disabled = function() return InCombatLockdown() or Differ(GapOf) end,
		get = function() return GapOf(Group()) end,
		set = function(_, value) Each("combat row gap", function(i) Groups.SetGap(i, value) end) end,
	}
	-- How many stand on a line of a group by itself; with no card on yet, as a row begins.
	local function Usual(i)
		local n = Groups.placed[i] and Groups.placed[i].n or #Groups.Keys()
		return n > 0 and Groups.Lines(n)[1] or Groups.ONE_LINE
	end
	local function LineOf(i)
		local g = Groups.List()[i]
		return math.max(1, math.min(8, g and g.perLine or Usual(i)))
	end
	args.combatActionPerLine = {
		type = "range", name = L["Cards per line"], order = 32.50352,
		desc = OfAll(L["How many cards stand on one line before the next begins."], LineOf),
		min = 1, max = 8, step = 1, width = "full",
		hidden = Off, disabled = function() return InCombatLockdown() or Differ(LineOf) end,
		get = function() return LineOf(Group()) end,
		set = function(_, value)
			Each("combat row lines", function(i)
				local p = Groups.placed[i]
				Groups.SetShape(i, p and p.upright or false, value ~= Usual(i) and value or nil)
			end)
		end,
	}
	-- One row and Tidy up change every place at once: what was there is kept until the page is
	-- left, and one press has it back.
	local kept
	local function Undoable(what, change)
		local before = Groups.Keep()
		ns.Guard(what, function() if change() then kept = before end end)
	end
	function ns.Moments.KeepPlaces() kept = nil end
	args.combatActionBack = {
		type = "execute", name = L["Put it back"], order = 32.50355,
		desc = L["Every card back where it stood, and as big, before One row or Tidy up."],
		hidden = function() return Off() or kept == nil end,
		disabled = function() return InCombatLockdown() end,
		func = function()
			ns.Guard("cards put back", Groups.Restore, kept)
			kept = nil
		end,
	}
	args.combatActionOneRow = {
		type = "execute", name = L["One row"], order = 32.50353,
		desc = L["Puts every card back in one row under you, at the usual size."],
		hidden = function() return Off() or Groups.IsOneRow() end,
		disabled = function() return InCombatLockdown() end,
		func = function() Undoable("one row", Groups.OneRow) end,
	}
	args.combatActionTidy = {
		type = "execute", name = L["Tidy up"], order = 32.50354,
		desc = L["Joins cards that stand side by side and evens out the gaps. Every card keeps its size, and each group stays where it is."],
		hidden = function() return Off() or not Groups.CanTidy() end,
		disabled = function() return InCombatLockdown() end,
		func = function() Undoable("tidy the cards", Groups.Tidy) end,
	}
	args.combatActionFrame = {
		type = "select", name = L["Frame"], order = 32.5036,
		desc = L["What is drawn round each card's icon."],
		values = FRAMES, sorting = FRAME_ORDER,
		width = "full", hidden = Off,
		get = function() return RowGet("frame") end,
		set = function(_, value) RowSet("frame", FRAMES[value] and value or "plain") end,
	}
	args.combatActionWords = {
		type = "toggle", name = L["Word under card"], order = 32.5037,
		desc = L["One or two words that say why a card is lit: Casting, Low health, Buff gone."],
		width = "full", hidden = Off,
		get = function() return RowGet("words") == true end,
		set = function(_, value) RowSet("words", value == true) end,
	}
	args.combatActionSound = {
		type = "toggle", name = L["Play a sound when a card lights up"], order = 32.5038,
		desc = L["Plays the alert sound once for each need, as its card lights up. Where the game hides health, mana and energy from addons (WoW Forever and retail), a card for one of them running low shows without a sound. Switching this on plays it once so you hear it."],
		width = "full",
		hidden = Off,
		get = function() return ns.db.profile.moments.alertSound == true end,
		set = function(_, value)
			ns.db.profile.moments.alertSound = value == true
			if value == true then ns.Moments.SampleSound() end
		end,
	}

	args.combatActionClickCasts = {
		type = "toggle", name = L["Click casts"], order = 32.5039,
		desc = L["On: one click on a lit card casts it. Off: the cards only remind you, and every click goes through to what is behind. From the next fight."],
		width = "full",
		hidden = Off,
		get = function() return ns.db.profile.moments.clickThrough ~= true end,
		set = function(_, value)
			-- Read at the next pull (Moments.lua, SetMouse): the client allows no
			-- change to a card's mouse in a fight.
			ns.db.profile.moments.clickThrough = value ~= true
		end,
	}

	wipe(ACTIONS)
	for i = #TILE_PATHS, 1, -1 do TILE_PATHS[i] = nil end
	for i, name in ipairs({ "Status", "Prompt", "Buttons" }) do TILE_PATHS[i] = "appearance.combatAction" .. name end
	local rows = ns.MOMENTS and ns.MOMENTS[ns.caps.class] or {}
	local layout = ns.WindowLayout or {}
	local keywords = type(layout.keywords) == "table" and layout.keywords or {}
	local units = type(layout.units) == "table" and layout.units or {}
	-- A limit of one action, 5 to 90: `read` is what it stands at, its own or the start it
	-- had before it was given one.
	local function LimitOption(row, path, suffix, order, name, desc, field, read, short, known)
		local full = path .. suffix
		args[full:match("%.(.+)$")] = {
			type = "range", name = function() return name:format(ns.Moments.NameOf(row.key) or row.key) end,
			desc = desc, min = 5, max = 90, step = 5, order = order, width = "full",
			hidden = function() return Off() or not ns.Moments.Has(row.key) end,
			get = function() return read(row) end,
			set = function(_, value)
				local m = ns.db.profile.moments
				if type(m[field]) ~= "table" then m[field] = {} end
				m[field][row.key] = tonumber(value)
				ns.Guard("combat action threshold", ns.Moments.Refresh, ns.Moments)
			end,
		}
		units[full], keywords[full] = { kind = "percent" }, known
		return { path = full, short = short, row = row, field = field, read = read }
	end
	for _, row in ipairs(rows) do
		local suffix = row.key:sub(1, 1):upper() .. row.key:sub(2)
		-- The window's paths are tab.key with letters, digits and _ only.
		local toggle = "moment" .. suffix:gsub("[^%w_]", "_")
		local category = ActionGroup(row)
		local path = "appearance." .. toggle
		local health, power = Limits(row)
		local action = { key = row.key, row = row, path = path, limits = {} }
		ACTIONS[#ACTIONS + 1], TILE_PATHS[#TILE_PATHS + 1] = action, path
		-- Found by its old box's name too, and by what it waits for.
		if not row.packWarn then keywords[path] = OLD_BOXES[category] end
		args[toggle] = {
			type = "toggle",
			name = function()
				if row.packWarn then
					return L["Warn me while my %s is on"]:format(ns.SpellNameFor(13159) or row.key)
				end
				return ns.Moments.NameOf(row.key) or row.key
			end,
			image = function() return ns.Moments.IconOf(row.key) end,
			desc = function() return ActionDescription(row) .. "\n\n" .. L["Click the card to cast it."] end,
			order = 32.55 + (row.slot or 0) * .001,
			width = "full",
			hidden = function() return Off() or not ns.Moments.Has(row.key) end,
			get = function() return ns.db.profile.moments[row.key] == true end,
			set = function(_, value)
				-- An older profile is carried over with what was on before this.
				ns.Moments.Groups.Migrate(ns.db.profile.moments)
				ns.Moments.Groups.Steady(function()
					ns.db.profile.moments[row.key] = value == true
					ns.Guard("combat action", ns.Moments.Refresh, ns.Moments)
				end)
			end,
		}
		-- The same switch while the spell is still to be learned.
		if row.ranks and not (row.own or row.watch or row.packWarn) then
			TILE_PATHS[#TILE_PATHS + 1] = path .. "Later"
			local later = {}
			for field, value in pairs(args[toggle]) do later[field] = value end
			later.order = 32.7 + (row.slot or 0) * .001
			later.hidden = function() return Off() or not ns.Moments.Later(row.key) end
			later.set = function(_, value)
				ns.Moments.Groups.Migrate(ns.db.profile.moments)
				ns.Moments.SetLater(row.key, value)
				ns.Guard("combat action", ns.Moments.Refresh, ns.Moments)
			end
			args[toggle .. "Later"] = later
		end
		-- The one its word is about first: the box on the tile shows that one.
		if power then
			action.limits[1] = LimitOption(row, path, "Mana", 32.503 + (row.slot or 0) * .00001,
				power == "lowmana" and L["%s: mana below"] or L["%s: mana, rage or energy below"],
				L["The action lights up in a fight once yours is below this."], "manaBy", ns.Sense.ManaLine,
				power == "lowmana" and L["Mana below"] or L["Resource below"], L["Resource below"])
		end
		if health then
			local above = health == "healthabove"
			action.limits[#action.limits + 1] = LimitOption(row, path, "Health", 32.5012 + (row.slot or 0) * .00001,
				above and L["%s: only with this much health"] or L["%s: health below"],
				above and L["The action costs health: its card stays dark while yours is below this."]
					or L["The action lights up below this much health: yours, or your friendly target's if it is cast on them."],
				"healthBy", ns.Sense.HealthLine, above and L["Only with this much health"] or L["Health below"], L["Health below"])
		end
		-- Those that wait for the same: one number may be given to them all.
		if power then action.limits[1].same = power end
		if health and health ~= "healthabove" then
			action.limits[#action.limits].same = health == "partylowhealth" and "friendlowhealth" or health
		end
		for _, limit in ipairs(action.limits) do TILE_PATHS[#TILE_PATHS + 1] = limit.path end
	end
	if Page.ForgetPageMap then Page.ForgetPageMap() end
end)

-- The Fight page. Its first part takes the whole width and is drawn by FightPage.lua, four
-- composites of the options above; the button on its last line leads to the two others,
-- what the buff prompt does in a fight and the buttons beside it, which have the short
-- list with the way back. Every control keeps its "appearance." path, so its saved
-- setting and a search for it are unchanged.
do
	local function Paths(...)
		local out = {}
		for i, name in ipairs({ ... }) do out[i] = "appearance.combatAction" .. name end
		return out
	end
	local HEAD = Paths("On", "News")
	local ROW = Paths("OrderPick", "OrderLeft", "OrderRight", "Start", "Group", "Place", "Size", "Gap", "PerLine", "OneRow", "Tidy", "Back", "Move", "Try")
	local LINE = Paths("Frame", "Words", "ClickCasts", "Sound")
	local cards = { "combat.head", "combat.switch", "combat.row", "combat.tiles", "combat.line", title = L["Fight cards"] }
	local sections = {
		{ key = "combat.head", close = true, items = { { composite = "fighthead", ids = HEAD } } },
		-- The module's own switch, with its state and its reload: while it is off, or changed.
		ns.WindowLayout.ModuleLead("combat"),
		{ key = "combat.row", close = true, items = { { composite = "fightrow", ids = ROW } } },
		{ key = "combat.tiles", close = true, items = { { composite = "fighttiles", ids = TILE_PATHS, actions = ACTIONS } } },
		{ key = "combat.line", foot = true, items = { { composite = "fightline", ids = LINE } } },
	}
	-- Everything In a fight held comes here, so every choice about a fight is on
	-- one page (and In a fight, left with nothing, leaves the sidebar): what the
	-- prompt does once a fight starts, first, and the buttons a fight brings up
	-- beside it (Will of the Forsaken, the cure in a fight, Mend Pet, the ward).
	do
		local fight = ns.WindowLayout and ns.WindowLayout.pages and ns.WindowLayout.pages.combat
		local moved = {}
		for _, section in ipairs(fight and fight.sections or {}) do
			if section.key == "combat.rota" or section.key == "combat.buttons" then
				moved[section.key] = section
			end
		end
		if moved["combat.rota"] then
			sections[#sections + 1] = { key = "combat.rota", title = L["The buff prompt in a fight"],
				icon = moved["combat.rota"].icon, items = moved["combat.rota"].items }
		end
		if moved["combat.buttons"] then
			sections[#sections + 1] = { key = "combat.buttons", title = L["Fight buttons"],
				icon = moved["combat.buttons"].icon, items = moved["combat.buttons"].items }
		end
	end
	api:RegisterOptionsPage("combat", function()
		return { type = "group", name = L["Combat"], args = {} }
	end, {
		title = L["In a fight"],
		blurb = L["Cards for the actions you pick, and what the buff prompt does once a fight starts."],
		icon = "Interface\\Icons\\Ability_DualWield",
		sections = sections,
		whole = "combat.head",
		subpages = {
			cards,
			{ "combat.rota", title = L["The buff prompt"] },
			{ "combat.buttons", title = L["Fight buttons"] },
		},
		-- No All: every section sits in exactly one part.
		noAll = true,
	}, "modules")
	local layout = ns.WindowLayout
	if layout then
		-- The card placement tools live on the move bar (Reset all, Grid, Snap):
		-- the page keeps only the Move button.
		if type(layout.unplaced) == "table" then
			for _, name in ipairs({ "combatActionReset", "combatActionMoveSnap" }) do
				layout.unplaced["appearance." .. name] = true
			end
		end
		-- The cards' part is short as it is: the simple view keeps all of it.
		-- (A row that draws several is there while one of them is on the short list.)
		if layout.simple and type(layout.simple.items) == "table" then
			for _, list in ipairs({ HEAD, ROW, LINE }) do
				for _, path in ipairs(list) do layout.simple.items[path] = true end
			end
			for _, name in ipairs({ "Status", "Prompt", "Buttons" }) do layout.simple.items["appearance.combatAction" .. name] = true end
		end
		if type(layout.spans) == "table" then
			for _, section in ipairs(sections) do
				if section.key ~= "combat.rota" and section.key ~= "combat.buttons" then layout.spans[section.key] = true end
			end
		end
		-- In a fight, the page says its changes wait for the fight's end, as In a fight did.
		-- (Layout.lua keys the note by the combat page already.)
		if type(layout.keywords) == "table" then
			layout.keywords["appearance.momentPackwarn"] = L["pack aspect daze dazed stun warning hunter"]
			-- What the cards were called up to 1.16.3.
			for _, name in ipairs({ "Move", "Place", "Size", "Frame", "Words", "Sound", "ClickCasts" }) do
				layout.keywords["appearance.combatAction" .. name] = L["Combat prompt"]
			end
		end
	end
end

-- Reset this page on Combat: what it offers, its look and alerts, its
-- thresholds, their order. Where the row stands is kept, as on every page; its own button
-- puts it back.
do
	local reset = Page.RESET
	if type(reset) == "table" then
		local list = {
			"moments.health", "moments.healthBy", "moments.mana", "moments.manaBy", "moments.row.frame", "moments.row.words",
			"moments.alertSound", "moments.clickThrough", "moments.cardsOff",
			"moments.moveSnap",
			-- What came here from In a fight: hiding the prompt, the rota and
			-- the fight's buttons.
			"prompt.hideInFight", "prompt.fightRota", "prompt.breakFree", "beast.fightMend", "prompt.cureFight",
			"prompt.cureFightEach", "prompt.cureFightPeople", "prompt.cureFightMods", "prompt.cureFightPromptKey", "prompt.fightKeyPicks", "prompt.fightKeyWho", "prompt.reactiveWards", "prompt.fightButtons",
		}
		for _, key in ipairs(ns.MOMENT_KEYS or {}) do list[#list + 1] = "moments." .. key end
		list.keep = function() return not api:ModuleActive("combat") end
		local fightAfter = reset.combat and reset.combat.after
		list.after = function()
			if fightAfter then fightAfter() end
			if api:ModuleActive("combat") and ns.Moments then
				ns.Guard("reset combat actions", ns.Moments.Refresh, ns.Moments)
				ns.Guard("reset the cards' sizes", ns.Moments.Groups.ResetLook)
			end
		end
		reset.combat = list
	end
end
