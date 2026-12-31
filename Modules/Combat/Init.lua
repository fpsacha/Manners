-- Manners: Combat -- connect the optional secure buttons to the core.

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("combat"), "Manners module API is missing")

local function Suspend()
	if ns.CureSuspend then api:Guard("combat cures off", ns.CureSuspend) end
	if ns.BreakFree then api:Guard("combat break free off", ns.BreakFree.Release, ns.BreakFree) end
	if ns.MendPet then api:Guard("combat mend pet off", ns.MendPet.Release, ns.MendPet) end
	if ns.CureFight then api:Guard("combat cure off", ns.CureFight.Release, ns.CureFight) end
	if ns.FightKey then api:Guard("combat fight key off", ns.FightKey.Suspend, ns.FightKey) end
	if ns.ReactiveWards then api:Guard("combat wards off", ns.ReactiveWards.Release, ns.ReactiveWards) end
	if ns.Moments then api:Guard("combat actions off", ns.Moments.Release, ns.Moments) end
	for _, component in ipairs({ ns.BreakFree, ns.MendPet, ns.CureFight, ns.ReactiveWards, ns.Moments }) do
		local frame = component and component.frame
		if frame and type(frame.UnregisterAllEvents) == "function" then
			frame:UnregisterAllEvents()
		end
	end
	if ns.MendPet then ns.MendPet.deaf = true end
end

-- Actions the generated list (ActionsData.lua) files under another key than it once
-- did: Prayer of Healing and Binding Heal light for your target where they heal it,
-- Vanish and Feint for your health and not your energy. The switch goes along with
-- its own health line and its place in the row.
local MOVED = {
	["combat-party_heal-prayer-of-healing"] = "combat-target_heal-prayer-of-healing",
	["combat-self_heal-binding-heal"] = "combat-target_heal-binding-heal",
	["combat-self_resource-vanish"] = "combat-self_defense-vanish",
	["combat-self_resource-feint"] = "combat-self_defense-feint",
}
ns.MOMENT_MOVED = MOVED -- for a settings string that names the old one (Commands.lua, Parse)
local function CarryMoved(moments)
	local here = {}
	for _, rows in pairs(ns.MOMENTS or {}) do
		for _, row in ipairs(rows) do here[row.key] = true end
	end
	for old, new in pairs(MOVED) do
		if here[new] and not here[old] then
			if moments[old] == true then moments[new], moments[old] = true, false end
			for _, field in ipairs({ "healthBy", "manaBy", "places", "attach", "sizes" }) do
				local kept = moments[field]
				if type(kept) == "table" and kept[old] ~= nil then
					if kept[new] == nil then kept[new] = kept[old] end
					kept[old] = nil
				end
			end
			for _, g in ipairs(type(moments.groups) == "table" and moments.groups or {}) do
				for i, key in ipairs(type(g.keys) == "table" and g.keys or {}) do
					if key == old then g.keys[i] = new end
				end
				if type(g.sizes) == "table" and g.sizes[old] then g.sizes[new], g.sizes[old] = g.sizes[old], nil end
			end
		end
	end
end

local function Refresh()
	if not api:ModuleActive("combat") then return Suspend() end
	local db = api:GetProfile()
	local moments = db and db.moments
	if type(moments) == "table" then
		CarryMoved(moments)
		if ns.Moments and ns.Moments.Groups then ns.Moments.Groups.Repair(moments) end
		if type(moments.alertSound) ~= "boolean" then moments.alertSound = false end
		if type(moments.cardsOff) ~= "boolean" then moments.cardsOff = false end
		-- The move screen has no grid any more.
		moments.moveGrid, moments.moveGridBright = nil, nil
		if type(moments.moveSnap) ~= "boolean" then moments.moveSnap = true end
		for _, key in ipairs(ns.MOMENT_KEYS) do
			if type(moments[key]) ~= "boolean" then moments[key] = false end
			local defaults = ns.defaults and ns.defaults.profile and ns.defaults.profile.moments
			if type(defaults) == "table" and defaults[key] == nil then defaults[key] = false end
		end
	end
	if ns.BreakFree and ns.BreakFree:Wanted(db) then api:Guard("combat break free", ns.BreakFree.Refresh, ns.BreakFree) end
	if ns.MendPet and ns.MendPet.deaf then api:Guard("combat mend pet resume", ns.MendPet.Resume, ns.MendPet) end
	if ns.MendPet and ns.MendPet:Wanted(db) then api:Guard("combat mend pet", ns.MendPet.Refresh, ns.MendPet) end
	if ns.CureFight and ns.CureFight:Wanted(db) then api:Guard("combat cure", ns.CureFight.Refresh, ns.CureFight) end
	if ns.FightKey and ns.FightKey:Wanted() then api:Guard("combat fight key", ns.FightKey.Refresh, ns.FightKey) end
	if ns.ReactiveWards and ns.ReactiveWards:Wanted(db) then api:Guard("combat wards", ns.ReactiveWards.Refresh, ns.ReactiveWards) end
	if ns.Moments and ns.Moments.Resume then api:Guard("combat actions resume", ns.Moments.Resume, ns.Moments) end
	if ns.Moments and ns.Moments:Wanted() then api:Guard("combat actions", ns.Moments.Refresh, ns.Moments) end
end

-- Where the cards stand is the profile's, and no scan reads it: Moments:Resume puts them all
-- again, whatever the new profile has on.
api:RegisterCallback("ProfileChanged", Refresh)
api:RegisterModuleLifecycle("combat", Suspend, Refresh)
api:RegisterModule("combat", "Manners: Combat")
ns.CombatActions = ns.Moments
Refresh()
