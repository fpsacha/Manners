-- Manners: Combat -- cures and detected combat-action controls.

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("combat"), "Manners module API is missing")
local L = ns.L
local Page = assert(ns.OptionsPage, "Manners options API is missing")

local function Profile()
	return api:GetProfile()
end

local function CombatLooks()
	local values, sorting = ns.Looks.Choices(true)
	values.same = L["Same as Manners"]
	table.insert(sorting, 1, "same")
	return values, sorting
end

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

-- The boxes the switches stand in: three, for a class has ten switches or so and
-- a box each kind left most of them with one.
local INTERRUPT = { order = 1, title = L["Interrupts and dispels"], key = "combat.interrupt" }
local DEFENSE = { order = 2, title = L["Defence and healing"], key = "combat.defense" }
local OTHER = { order = 3, title = L["Other actions"], key = "combat.other" }
local GROUPS = {
	interrupt = INTERRUPT, enemy_dispel = INTERRUPT,
	self_defense = DEFENSE, enemy_self_heal = DEFENSE, self_heal = DEFENSE,
	target_heal = DEFENSE, party_heal = DEFENSE, target_freedom = DEFENSE,
	control = OTHER, self_resource = OTHER, self_warning = OTHER, self_buff = OTHER,
	-- Racials.lua's rows, whatever their need.
	racial = OTHER,
	other = OTHER,
}

-- Each section's icon (Options/Window/Layout.lua, SECTION_ICONS): a kind of
-- action wears its first learned one's, and these while none is learned.
-- combat.rota and combat.buttons bring the ones the core gave them.
local SECTION_ICONS = {
	["combat.start"] = "Interface\\Icons\\Ability_DualWield",
	["combat.choose"] = "Interface\\Icons\\Spell_Holy_HolySmite",
	["combat.thresholds"] = "Interface\\Icons\\Spell_Holy_GreaterHeal",
	["combat.look"] = "Interface\\Icons\\Spell_Holy_LayOnHands",
	["combat.interrupt"] = "Interface\\Icons\\Spell_Holy_DispelMagic",
	["combat.defense"] = "Interface\\Icons\\Spell_Holy_PowerWordShield",
	["combat.other"] = "Interface\\Icons\\Spell_Holy_SealOfWisdom",
	["combat.later"] = "Interface\\Icons\\INV_Misc_Note_01",
}

-- The kind is read in one place (MomentsCard.lua, Card.Kind): the glow's colour goes by it too.
local function ActionGroup(row)
	if row.race then return "racial" end
	local kind = ns.MomentCard.Kind(row)
	return GROUPS[kind] and kind or "other"
end

-- A kind of action's icon, asked as the page is painted: what this character
-- has learned changes as it levels.
local function KindIcon(key)
	return function()
		for _, row in ipairs(ns.MOMENTS and ns.MOMENTS[ns.caps.class] or {}) do
			if (GROUPS[ActionGroup(row)] or GROUPS.other).key == key and ns.Moments.Has(row.key) then
				return ns.plain(ns.Moments.IconOf(row.key)) or SECTION_ICONS[key]
			end
		end
		return SECTION_ICONS[key]
	end
end

-- What the client keeps from addons in a fight (WoW Forever and retail): said of
-- the actions that go by it, and on those clients alone.
local function Hides(text)
	if ns.caps.family ~= "modern" then return text end
	return text .. " " .. L["Where the game hides this from addons in a fight, as WoW Forever does, the card stays dark."]
end

local function ActionDescription(row)
	local category = row.category
	local key = row.key
	if category == "interrupt" or ActionGroup(row) == "interrupt" then
		return L["Lights up when your target is casting something you can stop."]
	end
	if category == "enemy_dispel" or ActionGroup(row) == "enemy_dispel" then
		return Hides(L["For enemies: lights up when your enemy target has a buff this can remove."])
	end
	if category == "self_warning" then
		return L["Lights up while your own Aspect of the Pack is on in a fight. One click puts your fighting aspect on instead."]
	end
	if category == "self_buff" then
		return L["Lights up when this buff of yours drops in a fight. Stays dark when Manners cannot tell."]
	end
	-- The racials (MomentsData.lua, `says`); Gift of the Naaru is a self-heal below.
	if row.says == "cleanse" then
		return Hides(L["Lights up when a poison, disease or bleed is on you."])
	end
	if row.says == "slowed" then
		return Hides(L["Lights up when you are slowed or rooted."])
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
		return Hides(L["Lights up when your friendly target is slowed or rooted."])
	end
	if category == "party_heal" then
		return Hides(L["Lights up when somebody in your group is low on health."])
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
		-- Life Tap: paid for in health, so it waits on the shared health line too.
		if reads.healthabove then
			return L["Lights up when you are low on mana and your health is at %d%% or more, the line set under %s."]
				:format(tonumber(ns.db.profile.moments.health) or 20, L["When an action is needed"])
		end
		if reads.lowmana then return L["Lights up when you are low on mana."] end
		return L["Lights up when you are low on mana, rage or energy."]
	end
	if key == "blink" then
		return L["Lights up when you are stunned or rooted."]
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

-- The needs that go by each of the two shared lines. `healthabove` stays dark
-- under the health line instead of lighting there, and reads it all the same.
local SHARED = {
	health = { lowhealth = true, friendlowhealth = true, partylowhealth = true, healthabove = true },
	resource = { lowmana = true, lowpower = true },
}
local function ReadsShared(row, line)
	for _, need in ipairs(row.needs or {}) do
		-- A row with a mana line of its own does not read the shared one.
		if SHARED[line][need] and not (need == "lowmana" and row.manaLine) then return true end
	end
	return false
end

-- The names of the boxes some switches stood in up to 1.16.3: still searched for.
local OLD_BOXES = {
	racial = L["Racial abilities"],
	self_defense = L["Defensive actions"], enemy_self_heal = L["Defensive actions"],
	control = L["Movement and control"], target_freedom = L["Movement and control"],
}

-- An action's own health line (moments.healthBy, read by MomentsSense.lua's
-- LowAt): the choices, the shared line first, and whether a row reads health.
local OwnHealth = { sorting = { "shared" }, paths = {} }
for n = 5, 90, 5 do OwnHealth.sorting[#OwnHealth.sorting + 1] = tostring(n) end
function OwnHealth.Values()
	local values = { shared = L["Shared (%d%%)"]:format(tonumber(ns.db.profile.moments.health) or 20) }
	for n = 5, 90, 5 do values[tostring(n)] = ("%d%%"):format(n) end
	return values
end
function OwnHealth.Reads(row)
	for _, need in ipairs(row.needs or {}) do
		if need == "lowhealth" or need == "friendlowhealth" or need == "partylowhealth" then return true end
	end
	return false
end
function OwnHealth.Shown(row)
	return api:ModuleActive("combat") == true and ns.Moments.Has(row.key) and ns.db.profile.moments[row.key] == true
end

-- The mana line of an action that has one of its own (MomentsData.lua, `manaLine`).
local OwnMana = { sorting = {}, values = {}, paths = {} }
for n = 10, 90, 5 do
	OwnMana.sorting[#OwnMana.sorting + 1] = tostring(n)
	OwnMana.values[tostring(n)] = ("%d%%"):format(n)
end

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
	-- The switches of the rows still to be learned.
	local LATER = {}
	-- The rows this character has learned, and how many of them are switched on.
	local function Learned()
		local out = {}
		for _, row in ipairs(ns.MOMENTS[ns.caps.class] or {}) do
			if ns.Moments.Has(row.key) then out[#out + 1] = row end
		end
		return out
	end
	local function PartyChoice()
		return ns.Moments.PartySpell(ns.db.profile.moments.partyHeal)
	end
	local function CountOn()
		local learned, on = Learned(), 0
		local switches = ns.db.profile.moments
		for _, row in ipairs(learned) do
			if switches[row.key] == true then on = on + 1 end
		end
		if PartyChoice() then return on + 1, #learned + 1 end
		return on, #learned
	end
	-- How many are on ahead of being learned.
	local function Waiting()
		local waiting = 0
		if ns.db.profile.moments.partyHeal ~= "off" and not PartyChoice() then waiting = waiting + 1 end
		for _, row in ipairs(ns.MOMENTS[ns.caps.class] or {}) do
			if ns.db.profile.moments[row.key] == true and ns.Moments.Later(row.key) then waiting = waiting + 1 end
		end
		return waiting
	end
	-- Whether an action that is on goes by this shared line.
	local function Needs(line)
		for _, row in ipairs(Learned()) do
			if ns.db.profile.moments[row.key] == true and ReadsShared(row, line) then return true end
		end
		return false
	end
	local function Off() return api:ModuleActive("combat") ~= true end
	local function Restyle()
		ns.Guard("combat prompt look", ns.Moments.Restyle)
	end

	args.combatActionStatus = {
		type = "description", order = 32.4995, width = "full", fontSize = "medium",
		hidden = Off,
		name = function()
			local on, learned = CountOn()
			local waiting = Waiting()
			local ahead = waiting > 0 and "\n" .. L["On, and ready the day you learn them: %d."]:format(waiting) or ""
			if learned == 0 then
				return L["This character has not learned an action Manners can offer in a fight yet. Turn on the ones you want below: each card is ready the day you learn it."] .. ahead
			end
			if on == 0 and waiting == 0 then
				return L["Nothing is on yet. Turn on an action below: its card lights up in a fight only when you need it."]
			end
			return L["%d of %d on. A card lights up in a fight only when you need it; click it to cast."]:format(on, learned) .. ahead
		end,
	}
	args.combatActionMove = {
		type = "execute", order = 32.4996,
		name = function()
			if ns.Moments.Moving() then return L["Done moving"] end
			return L["Move"]
		end,
		desc = function()
			if not ns.Moments.AnyArmed() then return Page.NoCardToMove() end
			return Page.MoveDesc()
		end,
		disabled = function() return InCombatLockdown() or not ns.Moments.AnyArmed() end,
		hidden = Off,
		func = function() ns.Guard("move combat prompt", ns.Moments.TogglePreview) end,
	}
	-- Why Move is greyed, on its tip and beside it (Window/Layout.lua).
	function Page.NoCardToMove()
		if Waiting() > 0 and (CountOn()) == 0 then return L["A card can be moved once you have learned its spell."] end
		return L["Turn on at least one action first, so there is a card to move."]
	end
	-- Shown only once something was moved: a greyed reset beside the move read
	-- as a second, unclear way to place the prompt.
	-- A card sized by the wheel, or attached beside the buff prompt, counts: the reset
	-- undoes those too.
	local function Moved()
		local m = ns.db.profile.moments
		return m.promptX ~= nil or m.promptY ~= nil or next(m.places or {}) ~= nil
			or next(type(m.sizes) == "table" and m.sizes or {}) ~= nil
			or next(type(m.attach) == "table" and m.attach or {}) ~= nil
	end
	args.combatActionReset = {
		type = "execute", name = L["Reset position"], order = 32.4997,
		desc = L["Puts the cards back beside the buff prompt, and each card back to the size of the others."],
		disabled = function() return InCombatLockdown() end,
		hidden = function() return Off() or #Learned() == 0 or not Moved() end,
		func = function() ns.Guard("reset combat prompt place", ns.Moments.ResetPosition, ns.Moments) end,
	}
	-- How the move behaves: the bar while moving has the same two switches.
	local function MoveTool(field, name, desc, order)
		return {
			type = "toggle", name = name, desc = desc, order = order, width = "full",
			hidden = function() return Off() or #Learned() == 0 end,
			get = function() return ns.db.profile.moments[field] ~= false end,
			set = function(_, value)
				ns.db.profile.moments[field] = value == true
				if ns.Moments.Move and ns.Moments.Move.Open() and ns.Moments.Place then
					ns.Guard("combat prompt move", ns.Moments.Place, ns.db.profile.prompt)
				end
			end,
		}
	end
	args.combatActionMoveGrid = MoveTool("moveGrid", L["Grid while moving the cards"],
		L["Draws a light grid on the screen while you move the combat cards. With Snap on, the cards snap to it."],
		32.49965)
	args.combatActionMoveSnap = MoveTool("moveSnap", L["Snap while moving the cards"],
		L["A card you drag snaps to the other cards' edges and centres, to the buff prompt and to the middle of the screen, with a guide line drawn. Hold Alt while dragging to place one freely."],
		32.49966)
	local function SetEvery(value)
		local switches = ns.db.profile.moments
		for _, row in ipairs(Learned()) do switches[row.key] = value end
		ns.Guard("combat actions", ns.Moments.Refresh, ns.Moments)
	end
	args.combatActionAllOn = {
		type = "execute", name = L["Turn all on"], order = 32.4998,
		desc = L["Turn on every combat action this character has learned. Each still appears only when it is needed."],
		disabled = function()
			local on, learned = CountOn()
			return InCombatLockdown() or on == learned
		end,
		hidden = function() return Off() or #Learned() < 2 end,
		func = function() SetEvery(true) end,
	}
	args.combatActionAllOff = {
		type = "execute", name = L["Turn all off"], order = 32.4999,
		desc = L["Turn off every action. No card then lights up in a fight."],
		disabled = function() return InCombatLockdown() or (CountOn()) + Waiting() == 0 end,
		hidden = function() return Off() or ns.db.profile.moments.partyHeal == "off" and #Learned() < 2 and Waiting() < 2 end,
		func = function()
			ns.db.profile.moments.partyHeal = "off"
			for _, row in ipairs(ns.MOMENTS[ns.caps.class] or {}) do
				if ns.db.profile.moments[row.key] == true then ns.db.profile.moments[row.key] = false end
			end
			SetEvery(false)
		end,
	}
	-- "Can one key do it?", asked again and again: what the prompt's key does in a
	-- fight is a choice on another tab (Options/Look.lua, fightKeySpell), said here
	-- where the cards are switched on, with the way there.
	local function NoFightKey()
		local key = args.fightKeySpell
		return Off() or #Learned() == 0 or not key or key.hidden() == true
	end
	args.combatActionKeyNote = {
		type = "description", order = 32.49991, width = "full", fontSize = "medium",
		hidden = NoFightKey,
		name = "|cff888888" .. L["You click the cards. Your prompt's key can cast a spell of your choice in a fight too."] .. "|r",
	}
	args.combatActionKeyOpen = {
		type = "execute", order = 32.49992,
		name = function()
			local pick = args.fightKeySpell.get()
			local spell = pick ~= "none" and args.fightKeySpell.values()[pick]
			if not spell then return L["Choose a spell for my key"] end
			return L["My key casts %s"]:format(spell)
		end,
		desc = function() return args.fightKeySpell.desc end,
		hidden = NoFightKey,
		func = function() ns.WindowUI.Choose({ path = "appearance.fightKeySpell" }) end,
	}
	-- "Dispel Magic is on and never shows for my group" (Discord): a card that strips a
	-- buff is for enemies, the cure for friends has a button of its own on another tab.
	local function NoCureHere()
		local cure = args.cureFight
		if Off() or not cure or not ns.CureLearned() then return true end
		for _, row in ipairs(Learned()) do
			if ActionGroup(row) == "enemy_dispel" then return false end
		end
		return true
	end
	args.combatActionCureNote = {
		type = "description", order = 32.5501, width = "full", fontSize = "medium",
		hidden = NoCureHere,
		name = "|cff888888" .. L["These are for enemies. To dispel or cure your own group in a fight, use the cure button."] .. "|r",
	}
	args.combatActionCureOpen = {
		type = "execute", order = 32.5502,
		name = CureFightName,
		desc = CureFightDesc,
		hidden = NoCureHere,
		func = function() ns.WindowUI.Choose({ path = "appearance.cureFight" }) end,
	}
	args.partyHeal = {
		type = "select", name = L["Party heal"], order = 32.5008, width = "full",
		desc = L["Pick a heal for your party outside raids. Each member has a fixed card in combat. Click it to heal them without changing targets."],
		hidden = function()
			if Off() then return true end
			for _, row in ipairs(Learned()) do
				if ns.Moments.PartySpell(row.key) then return false end
			end
			return true
		end,
		disabled = InCombatLockdown,
		values = function()
			local values = { off = L["Off"] }
			for _, row in ipairs(Learned()) do
				local spell = ns.Moments.PartySpell(row.key)
				if spell then values[row.key] = spell.name end
			end
			return values
		end,
		get = function() return PartyChoice() and ns.db.profile.moments.partyHeal or "off" end,
		set = function(_, key)
			if InCombatLockdown() or not (key == "off" or ns.Moments.PartySpell(key)) then return end
			ns.db.profile.moments.partyHeal = key
			ns.Guard("party heal", ns.Moments.Refresh, ns.Moments)
		end,
	}
	args.partyHealth = {
		type = "range", name = L["Party health below"], order = 32.5009, width = "full",
		desc = L["A party member's heal card lights up below this much health."],
		min = 5, max = 90, step = 5,
		hidden = function() return Off() or not PartyChoice() end,
		get = function() return ns.db.profile.moments.partyHealth end,
		set = function(_, value) ns.db.profile.moments.partyHealth = value end,
	}
	args.combatActionHealth = {
		type = "range", name = L["Lights up when health is below"], order = 32.501,
		desc = L["A healing or defensive action lights up once health falls below this: yours, or your friendly target's for a heal cast on them."],
		min = 5, max = 90, step = 5, width = "full",
		hidden = function() return Off() or not Needs("health") end,
		get = function() return ns.db.profile.moments.health end,
		set = function(_, value)
			ns.db.profile.moments.health = value
			ns.Guard("combat action threshold", ns.Moments.Refresh, ns.Moments)
		end,
	}
	-- Under it, a line of its own for each health action that is on (a
	-- CurseForge request: Protection at 25, Lay on Hands at 20, Intervention at 10).
	args.combatActionHealthEach = {
		type = "description", order = 32.5011, width = "full", fontSize = "medium",
		name = L["Or its own for each:"],
		hidden = function()
			for _, row in ipairs(ns.MOMENTS and ns.MOMENTS[ns.caps.class] or {}) do
				if OwnHealth.Reads(row) and OwnHealth.Shown(row) then return false end
			end
			return true
		end,
	}
	args.combatActionResource = {
		type = "range", name = L["Lights up when mana, rage or energy is below"], order = 32.502,
		desc = L["An action that gives back mana, rage or energy lights up once yours falls below this."],
		min = 5, max = 90, step = 5, width = "full",
		hidden = function() return Off() or not Needs("resource") end,
		get = function() return ns.db.profile.moments.mana end,
		set = function(_, value)
			ns.db.profile.moments.mana = value
			ns.Guard("combat action threshold", ns.Moments.Refresh, ns.Moments)
		end,
	}
	local function SameLook() return ns.db.profile.moments.look == "same" end
	local function SquareLook() return ns.MomentCard.IsSquare(ns.db.profile.moments.look) end
	args.combatActionLookSame = {
		type = "toggle", name = L["Same look as the buff prompt"], order = 32.5034,
		desc = L["The cards look like your buff prompt. Off: pick a look of their own below."],
		width = "full", hidden = Off,
		get = function() return SameLook() end,
		set = function(_, value)
			local m = ns.db.profile.moments
			if value then
				m.look = "same"
			elseif SameLook() then
				-- The gallery starts on the look it wore, so nothing jumps.
				local style = ns.db.profile.prompt.style
				m.look = type(style) == "string" and ns.Looks.Allowed()[style] and style or "glass"
			end
			Restyle()
		end,
	}
	args.combatActionLook = {
		type = "select", name = L["Look of the cards"], order = 32.5035,
		desc = L["Any look you like, for the cards in a fight alone."],
		values = CombatLooks(),
		sorting = select(2, CombatLooks()),
		width = "full",
		hidden = function() return Off() or SameLook() end,
		get = function()
			local look = ns.db.profile.moments.look
			if look == "same" then return ns.db.profile.prompt.style end
			if ns.MomentCard.IsSquare(look) then return look end
			return type(look) == "string" and ns.Looks.Allowed()[look] and look or ns.db.profile.prompt.style
		end,
		set = function(_, value)
			ns.db.profile.moments.look =
				type(value) == "string" and (ns.Looks.COMBAT_ONLY[value] or ns.Looks.Allowed()[value]) and value or "same"
			ns.Moments.tried = nil
			Restyle()
		end,
	}
	-- The icon looks (the gallery's Icons shelf, Looks.COMBAT_ONLY): their words are a
	-- choice only while one of them is the look worn.
	args.combatActionNeonText = {
		type = "toggle", name = L["Show the name beside the icon"], order = 32.50346,
		desc = L["Write the action's name and why it is lit beside the icon. Off, the card is the icon alone."],
		width = "full", hidden = function() return Off() or not SquareLook() end,
		get = function() return ns.db.profile.moments.neonText == true end,
		set = function(_, value)
			ns.db.profile.moments.neonText = value == true
			Restyle()
		end,
	}
	args.combatActionWordsSide = {
		type = "select", name = L["Where the words go"], order = 32.50347,
		desc = L["Which side of the icon the name and the reason are written on."],
		values = { right = L["Right"], left = L["Left"], above = L["Above"], below = L["Under"] },
		sorting = { "right", "left", "above", "below" },
		width = "full",
		hidden = function() return Off() or not SquareLook() or ns.db.profile.moments.neonText ~= true end,
		get = function() return ns.MomentCard.WordsSide() end,
		set = function(_, value)
			ns.db.profile.moments.wordsSide = ns.MomentCard.SIDES[value] and value or "right"
			Restyle()
		end,
	}
	-- The gallery's cards try a look on the combat prompt under the pointer
	-- (Options/Window/WidgetsTheme.lua, OwnTry), not on the Manners prompt.
	if ns.WindowLayout then
		ns.WindowLayout.trials = ns.WindowLayout.trials or {}
		ns.WindowLayout.trials["appearance.combatActionLook"] = function(key)
			ns.Guard("combat prompt look", ns.Moments.TryLook, key)
		end
	end
	args.combatActionSize = {
		type = "range", name = L["Size of the cards"], order = 32.5036,
		desc = L["Compared with your buff prompt. Bigger is easier to see and to click in a fight."],
		min = 75, max = 200, step = 5, width = "full",
		hidden = Off,
		get = function() return ns.db.profile.moments.cardSize or 150 end,
		set = function(_, value)
			ns.db.profile.moments.cardSize = value
			ns.db.profile.moments.combatPromptSizeSet = true
			Restyle()
		end,
	}
	args.combatActionGap = {
		type = "range", name = L["Space between the cards"], order = 32.50366,
		desc = L["How far apart the cards of the row stand, in points."],
		min = 0, max = 60, step = 1, width = "full",
		-- In one spot too once two actions are on: they sit in a row from it, by this space.
		hidden = function() return Off() or ns.db.profile.moments.layout == "stack" and (CountOn()) <= 1 end,
		get = function() return tonumber(ns.db.profile.moments.gap) or 6 end,
		set = function(_, value)
			ns.db.profile.moments.gap = math.max(0, math.min(60, math.floor((tonumber(value) or 6) + 0.5)))
			Restyle()
		end,
	}
	args.combatActionGlow = {
		type = "select", name = L["Colour of the glow"], order = 32.50375,
		desc = L["The light round a lit card. By kind of action: gold to interrupt, green to heal, red to defend yourself, blue to dispel, violet for mana, rage or energy."],
		values = { own = L["The look's own"], kind = L["By kind of action"], gold = L["Gold"], red = L["Red"], green = L["Green"],
			blue = L["Blue"], violet = L["Violet"], white = L["White"] },
		sorting = { "own", "kind", "gold", "red", "green", "blue", "violet", "white" },
		width = "full",
		hidden = function() return Off() or ns.db.profile.moments.alert == "none" and not SquareLook() end,
		get = function() return ns.db.profile.moments.glow or "own" end,
		set = function(_, value)
			ns.db.profile.moments.glow = (value == "kind" or ns.MomentCard.GLOWS[value]) and value or "own"
			Restyle()
		end,
	}
	args.combatActionLayout = {
		type = "select", name = L["How the cards are placed"], order = 32.50362,
		desc = L["A row gives each action its own place, so a click always casts the card you see. One spot holds a single action: Blizzard does not let an addon change which card is on top during a fight, so with two or more on, the cards sit in a row."],
		values = { row = L["In a row"], stack = L["All in one spot"] },
		sorting = { "row", "stack" },
		width = "full",
		hidden = Off,
		get = function()
			local layout = ns.db.profile.moments.layout
			return layout == "stack" and layout or "row"
		end,
		set = function(_, value)
			ns.db.profile.moments.layout = value == "stack" and value or "row"
			Restyle()
		end,
	}
	args.combatActionGrow = {
		type = "select", name = L["Which way the row grows"], order = 32.50364,
		desc = L["From the place you chose, the most urgent action first."],
		values = { right = L["Right"], left = L["Left"], up = L["Up"], down = L["Down"] },
		sorting = { "right", "left", "up", "down" },
		width = "full",
		hidden = function()
			local layout = ns.db.profile.moments.layout
			return Off() or layout == "stack"
		end,
		get = function()
			local grow = ns.db.profile.moments.grow
			return (grow == "left" or grow == "up" or grow == "down") and grow or "right"
		end,
		set = function(_, value)
			ns.db.profile.moments.grow = (value == "left" or value == "up" or value == "down") and value or "right"
			Restyle()
		end,
	}
	-- A grid: so many cards a line, then the next line (Moments.lua, Fit). 0 puts
	-- as many on a line as the screen holds; a row never runs off the screen.
	args.combatActionPerLine = {
		type = "range", name = L["Cards per line"], order = 32.50365,
		desc = L["How many cards sit on a line before the next line starts, away from the buff prompt. A line never runs off the edge of the screen."],
		min = 0, max = 16, step = 1, width = "full",
		hidden = function()
			local layout = ns.db.profile.moments.layout
			return Off() or layout == "stack"
		end,
		get = function() return tonumber(ns.db.profile.moments.perLine) or 0 end,
		set = function(_, value)
			value = math.floor(tonumber(value) or 0)
			ns.db.profile.moments.perLine = math.max(0, math.min(16, value))
			Restyle()
		end,
	}
	-- Under All in one spot: why two cards or more stand in a row all the same.
	args.combatActionPlaceHint = {
		type = "description", order = 32.50363, width = "full", fontSize = "medium",
		hidden = function() return Off() or ns.db.profile.moments.layout ~= "stack" end,
		name = L["Drag the card: a single action shows on that spot. Blizzard does not let an addon change which card is on top during a fight, so two or more sit in a row from it."],
	}
	args.combatActionAlert = {
		type = "select", name = L["How a lit card glows"], order = 32.5037,
		desc = L["Quiet: a lit card stays still. Pulse: it glows gently. Strong pulse: faster and brighter."],
		values = { none = L["Quiet"], pulse = L["Pulse"], strong = L["Strong pulse"] },
		sorting = { "none", "pulse", "strong" },
		width = "full",
		hidden = Off,
		get = function() return ns.db.profile.moments.alert or "pulse" end,
		set = function(_, value)
			ns.db.profile.moments.alert = value == "strong" and "strong" or (value == "none" and "none" or "pulse")
			Restyle()
		end,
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

	args.combatActionClickThrough = {
		type = "toggle", name = L["Let my clicks through the cards"], order = 32.5039,
		desc = L["Off: the cards' place takes your clicks all fight, even while empty, so a lit card can be clicked at once. On: clicks go through to what is behind; a card only shows the action and you press the spell yourself. From the next fight."],
		width = "full",
		hidden = Off,
		get = function() return ns.db.profile.moments.clickThrough == true end,
		set = function(_, value)
			-- Read at the next pull (Moments.lua, SetMouse): the client allows no
			-- change to a card's mouse in a fight.
			ns.db.profile.moments.clickThrough = value == true
		end,
	}

	wipe(OwnHealth.paths)
	wipe(OwnMana.paths)
	local rows = ns.MOMENTS and ns.MOMENTS[ns.caps.class] or {}
	local grouped = {}
	local simple = ns.WindowLayout and ns.WindowLayout.simple
	for _, row in ipairs(rows) do
		local suffix = row.key:sub(1, 1):upper() .. row.key:sub(2)
		-- The window's paths are tab.key with letters, digits and _ only.
		local toggle = "moment" .. suffix:gsub("[^%w_]", "_")
		local category = ActionGroup(row)
		local path = "appearance." .. toggle
		local definition = GROUPS[category] or GROUPS.other
		grouped[definition.key] = grouped[definition.key] or { definition = definition, items = {} }
		grouped[definition.key].items[#grouped[definition.key].items + 1] = path
		-- In the simple view too, or a new player could turn on all of them or none.
		if simple and type(simple.items) == "table" then simple.items[path] = true end
		-- Found by its old box's name too, and by a shared line's while that line
		-- waits for an action that reads it: turning this one on brings it up.
		if ns.WindowLayout and type(ns.WindowLayout.keywords) == "table" and not row.packWarn then
			ns.WindowLayout.keywords[path] = function()
				local words = { OLD_BOXES[category] }
				if ReadsShared(row, "health") and not Needs("health") then words[#words + 1] = L["Health below"] end
				if ReadsShared(row, "resource") and not Needs("resource") then words[#words + 1] = L["Resource below"] end
				return table.concat(words, " ")
			end
		end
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
				ns.db.profile.moments[row.key] = value == true
				ns.Guard("combat action", ns.Moments.Refresh, ns.Moments)
			end,
		}
		-- The same switch while the spell is still to be learned, in a section of its own.
		if row.ranks and not (row.own or row.watch or row.packWarn) then
			LATER[#LATER + 1] = path .. "Later"
			-- On the short list while there is nothing else to pick there, and while it is on.
			if simple and type(simple.items) == "table" then 
				simple.items[path .. "Later"] = function() return #Learned() == 0 or ns.db.profile.moments[row.key] == true end
			end
			local later = {}
			for field, value in pairs(args[toggle]) do later[field] = value end
			later.order = 32.7 + (row.slot or 0) * .001
			later.hidden = function() return Off() or not ns.Moments.Later(row.key) end
			later.set = function(_, value)
				ns.Moments.SetLater(row.key, value)
				ns.Guard("combat action", ns.Moments.Refresh, ns.Moments)
			end
			args[toggle .. "Later"] = later
		end
		if OwnHealth.Reads(row) then
			OwnHealth.paths[#OwnHealth.paths + 1] = path .. "Health"
			args[toggle .. "Health"] = {
				type = "select",
				name = function() return ns.Moments.NameOf(row.key) or row.key end,
				desc = L["The action lights up below this much health: yours, or your friendly target's if it is cast on them. The first choice follows the shared setting above."],
				values = OwnHealth.Values, sorting = OwnHealth.sorting,
				order = 32.5012 + (row.slot or 0) * .00001,
				width = "full",
				hidden = function() return not OwnHealth.Shown(row) end,
				get = function()
					local own = type(ns.db.profile.moments.healthBy) == "table"
						and tonumber(ns.db.profile.moments.healthBy[row.key])
					return own and tostring(own) or "shared"
				end,
				set = function(_, value)
					local m = ns.db.profile.moments
					if type(m.healthBy) ~= "table" then m.healthBy = {} end
					m.healthBy[row.key] = tonumber(value)
					ns.Guard("combat action threshold", ns.Moments.Refresh, ns.Moments)
				end,
			}
		end
		if row.manaLine then
			OwnMana.paths[#OwnMana.paths + 1] = path .. "Mana"
			args[toggle .. "Mana"] = {
				type = "select",
				name = function() return L["%s: mana below"]:format(ns.Moments.NameOf(row.key) or row.key) end,
				desc = L["The action lights up in a fight once your mana is below this."],
				values = OwnMana.values, sorting = OwnMana.sorting,
				order = 32.503 + (row.slot or 0) * .00001,
				width = "full",
				hidden = function() return not OwnHealth.Shown(row) end,
				get = function() return tostring(ns.Sense.ManaLine(row)) end,
				set = function(_, value)
					local m = ns.db.profile.moments
					if type(m.manaBy) ~= "table" then m.manaBy = {} end
					m.manaBy[row.key] = tonumber(value)
					ns.Guard("combat action threshold", ns.Moments.Refresh, ns.Moments)
				end,
			}
		end
	end

	-- Each group's switches into its section of the Combat page, in place: every
	-- section emptied first, so a group this class lacks keeps nothing of another's.
	-- The health lines of their own go under the shared line.
	local page = ns.WindowLayout and ns.WindowLayout.pages and ns.WindowLayout.pages.combat
	for _, section in ipairs(page and page.sections or {}) do
		if section.key == "combat.later" then
			wipe(section.items)
			for i, path in ipairs(LATER) do section.items[i] = { path, columns = 2 } end
		elseif section.home then
			wipe(section.items)
			local group = grouped[section.key]
			for i, path in ipairs(group and group.items or {}) do section.items[i] = { path, columns = 2 } end
			if section.key == INTERRUPT.key then
				section.items[#section.items + 1] = "appearance.combatActionCureNote"
				section.items[#section.items + 1] = "appearance.combatActionCureOpen"
			end
		elseif section.key == "combat.thresholds" then
			wipe(section.items)
			section.items[1] = "appearance.combatActionHealth"
			section.items[2] = "appearance.combatActionHealthEach"
			section.items[3] = "appearance.partyHeal"
			section.items[4] = "appearance.partyHealth"
			-- Two to a row: a healer has a dozen.
			for _, path in ipairs(OwnHealth.paths) do section.items[#section.items + 1] = { path, columns = 2 } end
			section.items[#section.items + 1] = "appearance.combatActionResource"
			for _, path in ipairs(OwnMana.paths) do section.items[#section.items + 1] = path end
		end
	end
	if Page.ForgetPageMap then Page.ForgetPageMap() end
end)

-- The In a fight page, in the order it is set up: what to offer (a section per
-- kind of action, filled as the options are built, a section with nothing learned
-- not drawn) and when an action counts as needed, then where the cards sit and how
-- they look, the buff prompt in a fight, and the buttons beside it. Every control
-- keeps its "appearance." path, so its saved setting and a search for it are unchanged.
do
	local sections = {
		{ key = "combat.choose", title = L["Actions to offer"], icon = SECTION_ICONS["combat.choose"], items = {
			-- Alone here for a character with one action, or none yet.
			{ "appearance.combatActionStatus", standIn = true },
			{ "appearance.combatActionAllOn", buttons = true },
			{ "appearance.combatActionAllOff", buttons = true },
			"appearance.combatActionKeyNote",
			"appearance.combatActionKeyOpen",
		} },
	}
	local actions, seen, order = { title = L["Actions to offer"], "combat.choose" }, {}, {}
	for _, definition in pairs(GROUPS) do
		if not seen[definition.key] then
			seen[definition.key] = true
			order[#order + 1] = definition
		end
	end
	table.sort(order, function(a, b) return a.order < b.order end)
	for _, definition in ipairs(order) do
		-- HOME: this kind of action's switches, filled as the options are built.
		sections[#sections + 1] = { key = definition.key, title = definition.title,
			icon = KindIcon(definition.key), items = {}, home = true }
		actions[#actions + 1] = definition.key
	end
	actions[#actions + 1] = "combat.thresholds"
	sections[#sections + 1] = { key = "combat.thresholds", title = L["When an action is needed"],
		icon = SECTION_ICONS["combat.thresholds"], items = {
		"appearance.combatActionHealth", "appearance.combatActionHealthEach", "appearance.partyHeal",
		"appearance.partyHealth", "appearance.combatActionResource",
	} }
	-- What the class can still learn: switched on ahead, or only to see what is coming.
	actions[#actions + 1] = "combat.later"
	sections[#sections + 1] = { key = "combat.later", title = L["Not learned yet"],
		icon = SECTION_ICONS["combat.later"], items = {}, home = true }
	sections[#sections + 1] = { key = "combat.start", title = L["Where the cards sit"], icon = SECTION_ICONS["combat.start"], items = {
		"appearance.combatActionMove",
		"appearance.combatActionLayout",
		{ "appearance.combatActionPlaceHint", indent = true },
		{ "appearance.combatActionGrow", indent = true },
		{ "appearance.combatActionPerLine", indent = true },
		{ "appearance.combatActionGap", indent = true },
	} }
	sections[#sections + 1] = { key = "combat.look", title = L["Look and alerts"], icon = SECTION_ICONS["combat.look"], items = {
		"appearance.combatActionLookSame",
		{ "appearance.combatActionLook", widget = "themes" }, "appearance.combatActionNeonText",
		{ "appearance.combatActionWordsSide", indent = true }, "appearance.combatActionSize",
		"appearance.combatActionAlert", "appearance.combatActionGlow", "appearance.combatActionSound", "appearance.combatActionClickThrough",
	} }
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
			sections[#sections + 1] = { key = "combat.buttons", title = L["Fight buttons beside the prompt"],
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
		subpages = {
			actions,
			{ "combat.start", "combat.look", title = L["Place and look"] },
			{ "combat.rota", title = L["The buff prompt"] },
			{ "combat.buttons", title = L["Fight buttons"] },
		},
		-- Short tabs, no All: every section sits in exactly one. The few of the simple view
		-- stand on one page.
		simpleWhole = true,
		noAll = true,
	}, "modules")
	local layout = ns.WindowLayout
	if layout then
		-- The card placement tools live on the move bar (Reset all, Grid, Snap):
		-- the page keeps only the Move button.
		if type(layout.unplaced) == "table" then
			for _, name in ipairs({ "combatActionReset", "combatActionMoveGrid", "combatActionMoveSnap" }) do
				layout.unplaced["appearance." .. name] = true
			end
		end
		-- The simple view keeps what sets the page up: how many are on, a switch each
		-- (put here as the options are built) and one for all, the health an action
		-- waits for, the way to a key, and moving the cards.
		if layout.simple and type(layout.simple.items) == "table" then
			for _, path in ipairs({ "appearance.combatActionStatus", "appearance.combatActionMove",
				"appearance.combatActionAllOn", "appearance.combatActionAllOff", "appearance.combatActionHealth",
				"appearance.partyHeal", "appearance.partyHealth",
				"appearance.combatActionKeyNote", "appearance.combatActionKeyOpen",
				"appearance.combatActionCureNote", "appearance.combatActionCureOpen" }) do
				layout.simple.items[path] = true
			end
		end
		-- In a fight, the page says its changes wait for the fight's end, as In a fight did.
		-- (Layout.lua keys the note by the combat page already.)
		-- Asked for as a "grid" of cards, or "columns".
		if type(layout.keywords) == "table" then
			layout.keywords["appearance.combatActionPerLine"] = L["grid columns rows wrap line cards per row"]
			layout.keywords["appearance.momentPackwarn"] = L["pack aspect daze dazed stun warning hunter"]
			-- What the cards were called up to 1.16.3.
			for _, name in ipairs({ "Move", "Layout", "LookSame", "Look", "Size", "Alert", "Sound", "ClickThrough", "WordsSide", "Glow", "Gap" }) do
				layout.keywords["appearance.combatAction" .. name] = L["Combat prompt"]
			end
			-- "Health below" is found by the words of its new name; this one is not.
			layout.keywords["appearance.combatActionResource"] = L["Resource below"]
		end
		if type(layout.units) == "table" then
			layout.units["appearance.combatActionSize"] = { kind = "percent" }
			layout.units["appearance.combatActionHealth"] = { kind = "percent" }
			layout.units["appearance.partyHealth"] = { kind = "percent" }
			layout.units["appearance.combatActionResource"] = { kind = "percent" }
			layout.units["appearance.combatActionPerLine"] = { kind = "count", zero = L["As many as fit"] }
		end
	end
end

-- Reset this page on Combat: what it offers, its look and alerts, its
-- thresholds. Where the prompt sits is kept, as on every page; its own button
-- puts it back.
do
	local reset = Page.RESET
	if type(reset) == "table" then
		local list = {
			"moments.health", "moments.healthBy", "moments.mana", "moments.manaBy", "moments.cardSize", "moments.look", "moments.neonText",
			"moments.partyHeal", "moments.partyHealth",
			"moments.wordsSide", "moments.glow", "moments.gap", "moments.sizes",
			"moments.alert", "moments.alertSound", "moments.clickThrough", "moments.layout", "moments.grow", "moments.perLine",
			"moments.moveGrid", "moments.moveSnap",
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
			end
		end
		reset.combat = list
	end
end
