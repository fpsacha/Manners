-- Manners: Services -- one page, present only while the module is loaded.

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("services"), "Manners module API is missing")
local L, Courtesy = ns.L, ns.Courtesy
local InCombatLockdown = _G.InCombatLockdown

local function Profile()
	return api:GetProfile()
end

-- Nobody is answered while People who ask me in chat is off, and the module's
-- switches wait for the end of a fight: a service's own switch is greyed then,
-- never gone, so a class always sees what it can give and why it waits
-- (offNotes, below).
local function Waits()
	local profile = Profile()
	return InCombatLockdown() or api:ModuleActive("services") ~= true
		or not (profile and profile.sources.asked)
end

-- A service's own switch waits for no other: turned on with nobody listened to, it turns
-- the listening on with it.
local function Shut() return InCombatLockdown() or api:ModuleActive("services") ~= true end
local function Listen(value)
	local profile = Profile()
	if value and profile then profile.sources.asked = true end
end

-- Portals, healthstones and summons keep their switch in the profile's
-- `sources`, where it was before the services had settings of their own.
local function SourceToggle(key, label, desc, order)
	return {
		type = "toggle", name = label, desc = desc, order = order, width = "full",
		hidden = function() return not Courtesy.Has(key) end,
		disabled = Shut,
		get = function()
			local profile = Profile()
			return profile and profile.sources.asked == true and profile.sources[key] == true
		end,
		set = function(_, value)
			local profile = Profile()
			Listen(value)
			if profile then profile.sources[key] = value == true end
			Courtesy.Forget()
			Courtesy.Sync()
			api:RefreshPrompt()
		end,
	}
end

local function ServiceToggle(args, key, service, setting, label, desc, order)
	args[key] = {
		type = "toggle", name = label, desc = desc, order = order, width = "full",
		hidden = function() return not Courtesy.Has(setting) end,
		disabled = Shut,
		get = function() return Profile() ~= nil and Profile().sources.asked == true and Courtesy.ServiceOn(service) end,
		set = function(_, value) Listen(value) Courtesy.SetServiceOn(service, value) end,
	}
end

-- Only services that answer requests have a policy. Keep the class check for
-- each one so Home and Extras can count the picks even with listening off.
local requestSettings = {}
local function Policy(args, service, setting, prefix, order, words)
	requestSettings[service] = setting
	local function Available()
		return Courtesy.Has(setting)
	end
	local function Disabled() return Waits() or not Courtesy.ServiceOn(service) end
	args[prefix .. "Scope"] = {
		type = "multiselect", name = L["Requests I accept"], order = order + .01,
		desc = function()
			local text = L["Whose asking counts: your target's, your party or raid's, and whispers. With all three off, nobody is answered."]
			-- As People who ask me in chat says it (Options/Who.lua).
			if ns.caps.family ~= "modern" then return text end
			return text .. " " .. L["In dungeons and raids the game hides chat from Manners, so a request there is not heard."]
		end,
		hidden = function() return not Available() end, disabled = Disabled,
		values = {
			group = L["Party or raid chat"],
			whisper = L["Whispers"],
			target = L["My target"],
		},
		get = function(_, scope) return Courtesy.Scope(service, scope) end,
		set = function(_, scope, on)
			Courtesy.SetScope(service, scope, on)
			api:RefreshPrompt()
		end,
	}
	args[prefix .. "Combat"] = {
		type = "select", name = L["If they ask in a fight"], order = order + .02,
		desc = L["Services wait until you are out of a fight. \"Hold until the fight ends\" keeps what was asked; \"Ignore the request\" drops it."],
		hidden = function() return not Available() end, disabled = Disabled,
		values = { hold = L["Hold until the fight ends"], ignore = L["Ignore the request"] },
		sorting = { "hold", "ignore" },
		get = function() return Courtesy.ServiceSetting(service, "combat", "hold") end,
		set = function(_, value)
			Courtesy.SetServiceSetting(service, "combat", value)
			api:RefreshPrompt()
		end,
	}
	args[prefix .. "Where"] = {
		type = "select", name = L["Where it may be offered"], order = order + .03,
		desc = L["Anywhere still keeps to what you set on %s. Outside instances: not in dungeons, raids or battlegrounds."]
			:format(L["When I hold back"]),
		hidden = function() return not Available() end, disabled = Disabled,
		values = { anywhere = L["Anywhere"], outside = L["Outside instances"] },
		sorting = { "anywhere", "outside" },
		get = function() return Courtesy.ServiceSetting(service, "where", "anywhere") end,
		set = function(_, value)
			Courtesy.SetServiceSetting(service, "where", value)
			api:RefreshPrompt()
		end,
	}
	if words ~= false then
		args[prefix .. "Words"] = {
			type = "select", name = L["Words that count"], order = order + .04,
			desc = L["The full name of the spell or item always counts. Short words are the everyday ones, such as water or hs."],
			hidden = function() return not Available() end, disabled = Disabled,
			values = { strict = L["Full names only"], aliases = L["Full names and short words"] },
			sorting = { "strict", "aliases" },
			get = function() return Courtesy.ServiceSetting(service, "matching", "aliases") end,
			set = function(_, value)
				Courtesy.SetServiceSetting(service, "matching", value)
				api:RefreshPrompt()
			end,
		}
	end
end

-- Whether this class has no service at all on this client.
local function Nothing()
	return #Courtesy.Kinds() == 0
end

-- The words for a spell the game casts at your party or raid alone.
local function ForGroup(what)
	return L["Somebody in your party or raid who asks for %s and is in range is offered it, unless they already have it."]:format(what)
end

api:RegisterOptionsExtension("who", function(_, args)
	args.servicesModule = {
		type = "toggle", name = L["Manners: Services"], order = 13.98, width = "full",
		desc = L["Load or unload the optional Services addon. Turning it off stops its requests, frames and queue work immediately; Reload UI completes the addon change."],
		disabled = function() return InCombatLockdown() end,
		get = function() return api:IsModuleEnabled("services") == true end,
		set = function(_, value) api:SetModuleEnabled("services", value == true) Courtesy.Sync() end,
	}
	args.servicesModuleHelp = {
		type = "description", order = 13.981,
		name = L["Mage refreshments and portals, warlock summons and stones, Priest Levitate, Shaman Water Walking, and Fire Shield where the client supports them."],
	}
	args.servicesReload = {
		type = "execute", name = L["Reload now"], order = 13.982, width = "full",
		desc = L["Apply an optional-module load or unload change."],
		hidden = function() return not api:ModuleReloadPending() end,
		disabled = function() return InCombatLockdown() end,
		func = function()
			if not InCombatLockdown() and type(ReloadUI) == "function" then ReloadUI() end
		end,
	}
	args.servicesAsked = {
		type = "toggle", name = L["Answer people who ask me in chat"],
		desc = L["Somebody who asks in chat for your buff, or for a service you switch on below, is offered it for a minute. Off by default, because chat is guesswork."],
		order = 13.983, width = "full",
		-- With nothing to give here it is about buffs alone, and stands on People.
		hidden = Nothing,
		disabled = function() return InCombatLockdown() end,
		get = function()
			local profile = Profile()
			return profile and profile.sources.asked == true
		end,
		set = function(_, value)
			local profile = Profile()
			if profile then profile.sources.asked = value == true end
			Courtesy.Forget()
			Courtesy.Sync()
			api:RefreshPrompt()
		end,
	}
	args.servicesNone = {
		type = "description", order = 13.984, hidden = function() return not Nothing() end,
		name = L["Your class has no service to give. This page is for what a class makes or casts for somebody who asks, such as a mage's water or a warlock's healthstones."],
	}

	-- Water and food had one switch between them once (sources.courtesyRefresh).
	-- An old profile with it on finds both of these on (Courtesy.lua, ServiceOn).
	ServiceToggle(args, "courtesyWater", "water", "courtesyWater", L["Conjured water, when they ask"],
		L["Somebody who asks for water is offered the best you can conjure for their level. With none in your bags, the first press conjures it and the next opens a trade."], 70.10)
	Policy(args, "water", "courtesyWater", "courtesyWater", 70.10)
	ServiceToggle(args, "courtesyFood", "food", "courtesyFood", L["Conjured food, when they ask"],
		L["Somebody who asks for food is offered the best you can conjure for their level. With none in your bags, the first press conjures it and the next opens a trade."], 70.20)
	Policy(args, "food", "courtesyFood", "courtesyFood", 70.20)

	args.courtesyPortals = SourceToggle("courtesyPortals", L["Portals, when my group asks"],
		L["Somebody in your party or raid who asks for a portal you know is offered it. Only the city they named is cast, and your target stays as it is."], 70.30)
	Policy(args, "portal", "courtesyPortals", "courtesyPortal", 70.30, false)
	args.courtesyPortalDestinations = {
		type = "multiselect", name = L["Portal destinations"],
		desc = L["Only requests for the cities chosen here are answered. You also need to know the portal."],
		order = 70.35, hidden = function() return not Courtesy.Has("courtesyPortals") end,
		disabled = function()
			local profile = Profile()
			return InCombatLockdown() or not (profile and profile.sources.asked
				and profile.sources.courtesyPortals)
		end,
		values = function() return Courtesy.PortalDestinations() end,
		get = function(_, spell) return Courtesy.Destination(spell) end,
		set = function(_, spell, on)
			Courtesy.SetDestination(spell, on)
			api:RefreshPrompt()
		end,
	}

	args.courtesyHealthstones = SourceToggle("courtesyHealthstones", L["Healthstones, when they ask"],
		function()
			local well, stones = Courtesy.StonesFrom()
			if well and stones then
				return L["Somebody who asks for a healthstone is offered one, or a Soulwell for your group while you can cast it. With no stone in your bags, the first press makes one and the next opens a trade."]
			elseif well then
				return L["Somebody in your group who asks for a healthstone is offered a Soulwell."]
			end
			return L["Somebody who asks for a healthstone is offered one. With none in your bags, the first press makes it and the next opens a trade."]
		end, 70.40)
	Policy(args, "healthstone", "courtesyHealthstones", "courtesyHealthstone", 70.40)

	args.courtesySummons = SourceToggle("courtesySummons", L["Group summons, when they ask"],
		L["Somebody in your party or raid who asks for a summon is offered Ritual of Summoning. The press targets them and leaves them targeted, as the ritual needs."], 70.50)
	Policy(args, "summon", "courtesySummons", "courtesySummon", 70.50)
	ServiceToggle(args, "courtesySoulstone", "soulstone", "courtesySoulstone", L["Soulstones, when they ask"],
		function()
			local stones, group = Courtesy.SoulstoneFrom()
			if not stones then return ForGroup(L["a Soulstone"]) end
			if group then
				return L["Somebody in your party or raid who asks for a Soulstone is offered one. With none in your bags, the first press makes it and the next puts it on them. Nobody who already has one is offered another."]
			end
			return L["Somebody who asks for a Soulstone is offered one. With none in your bags, the first press makes it and the next puts it on them. Nobody who already has one is offered another."]
		end, 70.60)
	Policy(args, "soulstone", "courtesySoulstone", "courtesySoulstone", 70.60)
	ServiceToggle(args, "courtesySlowFall", "slowfall", "courtesySlowFall", L["Slow Fall, when they ask"],
		function() return ForGroup(L["Slow Fall"]) end, 70.70)
	Policy(args, "slowfall", "courtesySlowFall", "courtesySlowFall", 70.70)
	ServiceToggle(args, "courtesyLevitate", "levitate", "courtesyLevitate", L["Levitate, when they ask"],
		function() return ForGroup(L["Levitate"]) end, 70.80)
	Policy(args, "levitate", "courtesyLevitate", "courtesyLevitate", 70.80)
	ServiceToggle(args, "courtesyWaterWalking", "waterwalking", "courtesyWaterWalking", L["Water Walking, when they ask"],
		L["Somebody who asks for Water Walking and is in range is offered it, unless they already have it."], 70.90)
	Policy(args, "waterwalking", "courtesyWaterWalking", "courtesyWaterWalking", 70.90)

	args.courtesyTarget = {
		type = "toggle", name = L["Offer water and food to my target"],
		desc = L["Out of a fight, a friendly player you target is offered water and food for their level, or food alone if they have no mana. With none in your bags, you conjure it first; the trade waits until they are close enough."],
		order = 71.00, width = "full",
		hidden = function() return not Courtesy.Has("courtesyRefresh") end,
		disabled = function() return InCombatLockdown() or api:ModuleActive("services") ~= true end,
		get = function() local p = Profile(); return p and p.sources.courtesyTarget == true end,
		set = function(_, value)
			local p = Profile()
			if p then p.sources.courtesyTarget = value == true end
			Courtesy.Sync()
			api:RefreshPrompt()
		end,
	}
	args.courtesyAmount = {
		type = "select", name = L["How much to trade"], order = 71.01,
		desc = L["One stack of each, or as many as your bags hold and the trade window takes."],
		values = { fill = L["Fill the trade window"], one = L["One stack"] }, sorting = { "fill", "one" },
		hidden = function()
			local p = Profile()
			return not (p and Courtesy.Has("courtesyRefresh")
				and (p.sources.courtesyTarget or (p.sources.asked
					and (Courtesy.ServiceOn("water") or Courtesy.ServiceOn("food")))))
		end,
		get = function() local p = Profile(); return p and p.sources.courtesyAmount or "fill" end,
		set = function(_, value)
			local p = Profile()
			if p then p.sources.courtesyAmount = value == "one" and "one" or "fill" end
		end,
	}

	if type(Courtesy.SetFireShield) == "function" then
		args.courtesyFireShield = {
			type = "toggle", name = L["Fire Shield from my imp on the tank"],
			desc = L["Offers your imp's Fire Shield to your party's tank. Only with an imp out that knows it, never in a fight and never on yourself."],
			order = 71.02, width = "full",
			disabled = function() return InCombatLockdown() or api:ModuleActive("services") ~= true end,
			get = Courtesy.FireShieldOn,
			set = function(_, value) Courtesy.SetFireShield(value) end,
		}
	end
end)

-- A service's own switch stands on its fold; what it holds is under it.
local function Items(service, prefix, words)
	local out = { { "who." .. prefix, head = true } }
	for _, suffix in ipairs({ "Scope", "Combat", "Where", words ~= false and "Words" or nil }) do
		if suffix then out[#out + 1] = { "who." .. prefix .. suffix, indent = true } end
	end
	return out
end

-- Each section's icon is its own spell's, as the client gives it, so no file
-- name is guessed; these while it gives none (Options/Window/Layout.lua,
-- SECTION_ICONS).
local SECTION_ICONS = {
	["services.water"] = "Interface\\Icons\\INV_Drink_18",
	["services.food"] = "Interface\\Icons\\INV_Drink_04",
	["services.target"] = "Interface\\Icons\\INV_Drink_07",
	["services.portals"] = "Interface\\Icons\\Spell_Arcane_PortalStormWind",
	["services.fireshield"] = "Interface\\Icons\\Spell_Fire_SealOfFire",
	["services.healthstone"] = "Interface\\Icons\\INV_Misc_QuestionMark",
	["services.summon"] = "Interface\\Icons\\INV_Misc_QuestionMark",
	["services.soulstone"] = "Interface\\Icons\\INV_Misc_QuestionMark",
	["services.slowfall"] = "Interface\\Icons\\INV_Misc_QuestionMark",
	["services.levitate"] = "Interface\\Icons\\INV_Misc_QuestionMark",
	["services.waterwalking"] = "Interface\\Icons\\INV_Misc_QuestionMark",
}
-- The service a section is named for, where its key is not the service's own.
-- My target has no spell of its own: it offers water and food.
local SERVICE_OF = { ["services.portals"] = "portal", ["services.target"] = "" }

-- The spell a section's icon is: of a service's ranks or portals the first one
-- learned, else the last listed (the first rank); else the one spell it casts.
local function FindSpell(row)
	local spells = row.ranks or row.spells or {}
	if #spells == 0 then
		spells = {}
		for i, rank in ipairs(row.rows or {}) do spells[i] = rank.spell end
	end
	for _, spell in ipairs(spells) do
		if ns.SpellKnown and ns.SpellKnown(spell) == true then return spell end
	end
	return spells[#spells] or row.spell or row.cast
end

-- The page asks at every repaint, so the spellbook is read once for every
-- service and kept until the next probe, which empties caps (Core.lua,
-- ProbeCapabilities). Before the first one nothing is kept.
local function IconSpell(service)
	local found = ns.caps.serviceIcons
	if not found then
		found = {}
		for name, row in pairs(Courtesy.AuditData().services) do found[name] = FindSpell(row) end
		if ns.caps.class then ns.caps.serviceIcons = found end
	end
	return found[service]
end

local function ServiceIcon(key)
	local service = SERVICE_OF[key] or key:match("%.(%w+)$")
	return function()
		local spell = IconSpell(service)
		local icon = spell and ns.plain(ns.safecall(_G.C_Spell and _G.C_Spell.GetSpellTexture, spell)
			or ns.safecall(_G.GetSpellTexture, spell))
		return icon or SECTION_ICONS[key]
	end
end

local layout = {
	title = L["Services"],
	blurb = L["What your class can do for people who ask. Nothing happens until you press the prompt."],
	icon = "Interface\\Icons\\INV_Drink_18",
	-- Every fold is a service, off until it is turned on: the one thing to change
	-- on this page, and no fine print to be left alone.
	caption = L["What you offer"], whole = true,
	sections = {
		-- The module's own switch and its Reload lead the page (Layout.lua,
		-- ModuleLead); who.servicesModule, its help and its reload stay in the
		-- model for the fallback dialog and are not drawn twice.
		{ key = "services.module", items = {
			{ composite = "cards", across = true, ids = { "who.servicesAsked" }, pictures = { "services" }, most = 230,
				-- (Services picked while this is off wait for it: said where the switch is.)
				says = { function()
					local waits = Courtesy.PickedServices()
					if waits > 0 and Profile().sources.asked ~= true then return L["Turn this on: what you picked below waits for it."] end
					return L["Somebody asks in chat, and it is on your prompt for a minute. One press makes it, the next hands it over."]
				end } },
			{ "who.servicesNone", standIn = true },
		} },
		{ key = "services.water", title = L["Conjured water"], fold = true, items = Items("water", "courtesyWater") },
		{ key = "services.food", title = L["Conjured food"], fold = true, items = Items("food", "courtesyFood") },
		{ key = "services.target", title = L["My target"], fold = true, items = {
			{ "who.courtesyTarget", head = true }, { "who.courtesyAmount", indent = true },
		} },
		{ key = "services.portals", title = L["Portals"], fold = true, items = (function()
			local items = Items("portal", "courtesyPortal", false)
			items[1] = { "who.courtesyPortals", head = true }
			items[#items + 1] = { "who.courtesyPortalDestinations", indent = true }
			return items
		end)() },
		{ key = "services.healthstone", title = L["Healthstones"], fold = true, items = (function()
			local items = Items("healthstone", "courtesyHealthstone")
			items[1] = { "who.courtesyHealthstones", head = true }
			return items
		end)() },
		{ key = "services.summon", title = L["Group summons"], fold = true, items = (function()
			local items = Items("summon", "courtesySummon")
			items[1] = { "who.courtesySummons", head = true }
			return items
		end)() },
		{ key = "services.soulstone", title = L["Soulstones"], fold = true, items = Items("soulstone", "courtesySoulstone") },
		{ key = "services.slowfall", title = L["Slow Fall"], fold = true, items = Items("slowfall", "courtesySlowFall") },
		{ key = "services.levitate", title = L["Levitate"], fold = true, items = Items("levitate", "courtesyLevitate") },
		{ key = "services.waterwalking", title = L["Water Walking"], fold = true, items = Items("waterwalking", "courtesyWaterWalking") },
	},
}
if type(Courtesy.SetFireShield) == "function" then
	layout.sections[#layout.sections + 1] = {
		key = "services.fireshield", title = L["Fire Shield"], fold = true,
		items = { { "who.courtesyFireShield", head = true } },
	}
end
-- My target and Fire Shield need no request. Count them separately so that
-- switching off chat leaves both running and keeps the other picks waiting.
function Courtesy.PickedServices()
	local profile = Profile()
	if not profile or not api:ModuleActive("services") then return 0, 0 end
	local requests, other = 0, 0
	for service, setting in pairs(requestSettings) do
		if Courtesy.Has(setting) and Courtesy.ServiceOn(service) then requests = requests + 1 end
	end
	if Courtesy.Has("courtesyRefresh") and profile.sources.courtesyTarget then other = other + 1 end
	if Courtesy.FireShieldOn and Courtesy.FireShieldOn() then other = other + 1 end
	return requests, other
end

-- The spells the game casts at your party or raid alone.
local GROUP_ONLY = { portal = true, summon = true, slowfall = true, levitate = true }
-- What a fold says under its name: who is answered, which its switch says nothing of.
local function Summary(key)
	local service = SERVICE_OF[key] or key:match("%.(%w+)$")
	local group = GROUP_ONLY[service]
	return function()
		if key == "services.target" then return L["Water and food without asking"] end
		if key == "services.fireshield" then return L["For the tank of your party"] end
		if service == "portal" then
			local names = {}
			for spell, name in pairs(Courtesy.PortalDestinations() or {}) do
				if Courtesy.Destination(spell) then names[#names + 1] = tostring(name) end
			end
			table.sort(names)
			if #names > 0 then return table.concat(names, ", "), L["%d cities"]:format(#names) end
		end
		return group and L["For my party or raid"] or L["For anybody who asks"]
	end
end
local extras = {}
for _, section in ipairs(layout.sections) do
	if SECTION_ICONS[section.key] then section.icon = ServiceIcon(section.key) end
	if section.fold then
		section.summary, section.roomy = Summary(section.key), true
		-- What it is, while it is off and there is nothing to set.
		local path = section.items[1][1]
		section.off = { says = function() return ns.WindowLayout.ask.desc(path) end }
		-- On All extras a row of the same: the same icon, words and switch; the rest of it is here.
		extras[#extras + 1] = { path, again = true, big = true, short = section.title, icon = section.icon, says = section.summary,
			leads = function() ns.WindowLayout.ask.show("services", section.key) end }
	end
end
extras[#extras + 1] = { "who.servicesAsked", again = true, big = true, icon = "Interface\\Icons\\INV_Letter_15",
	short = L["People who ask me in chat"], says = L["Services wait for this switch"],
	leads = function() ns.WindowLayout.ask.show("services", "services.module") end }
api:AddLayoutSection("extras", { key = "extras.offer", title = L["What you offer"], items = extras,
	shows = function() return api:ModuleActive("services") == true and #Courtesy.Kinds() > 0 end,
	aside = function() return L["Open Services"], function() ns.WindowLayout.ask.show("services") end end })
api:RegisterOptionsPage("services", function()
	return { type = "group", name = L["Services"], args = {} }
end, layout, "modules")
-- The simple view keeps the switch that leads the page and each class's own
-- services, a mage's two of them: a page with none to turn on says nothing.
if ns.WindowLayout and ns.WindowLayout.simple and ns.WindowLayout.simple.items then
	for _, path in ipairs({ "who.servicesAsked", "who.servicesNone", "who.courtesyWater", "who.courtesyFood",
		"who.courtesyHealthstones", "who.courtesySummons", "who.courtesySoulstone", "who.courtesyLevitate",
		"who.courtesyWaterWalking" }) do
		ns.WindowLayout.simple.items[path] = true
	end
end
if ns.WindowLayout and ns.WindowLayout.unplaced then
	for _, key in ipairs({ "servicesModule", "servicesModuleHelp", "servicesReload" }) do
		ns.WindowLayout.unplaced["who." .. key] = true
	end
end
if ns.WindowLayout and ns.WindowLayout.parents then
	local parents = ns.WindowLayout.parents
	local masters = {
		courtesyWater = "who.courtesyWater", courtesyFood = "who.courtesyFood",
		courtesyPortal = "who.courtesyPortals", courtesyHealthstone = "who.courtesyHealthstones",
		courtesySummon = "who.courtesySummons", courtesySoulstone = "who.courtesySoulstone",
		courtesySlowFall = "who.courtesySlowFall", courtesyLevitate = "who.courtesyLevitate",
		courtesyWaterWalking = "who.courtesyWaterWalking",
	}
	local offNotes = ns.WindowLayout.offNotes
	for prefix, parent in pairs(masters) do
		parents[parent] = "who.servicesAsked"
		-- Why it is greyed (Waits, above).
		offNotes[parent] = function()
			if InCombatLockdown() then return L["Available after the fight."] end
		end
		local setting = prefix == "courtesyPortal" and "courtesyPortals"
			or prefix == "courtesyHealthstone" and "courtesyHealthstones"
			or prefix == "courtesySummon" and "courtesySummons" or prefix
		ns.WindowLayout.parentsIf[parent] = function() return Courtesy.Has(setting) end
		for _, suffix in ipairs({ "Scope", "Combat", "Where", "Words" }) do
			parents["who." .. prefix .. suffix] = parent
		end
	end
	parents["who.courtesyPortalDestinations"] = "who.courtesyPortals"
	parents["who.courtesyAmount"] = "who.courtesyTarget"
end
