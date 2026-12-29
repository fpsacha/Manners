-- The Services module looked at a third time: its page as each class sees it
-- (the switches there and why one is greyed, what a shut fold says, no box that
-- says nothing), and the requests it answers -- the clients whose Slow Fall and
-- Levitate reach the caster alone, a Soulstone that is still cooling down, names
-- heard in full, people outside the group, and a trade that is called off.
--
-- Called by scenarios.lua with the addon directory and its helpers. Every
-- scenario name starts with "third-services:" so a mutation can name one.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive
local freshPrompt, strangers = H.freshPrompt, H.strangers

local P = "third-services: "

local function noErrors(scenario, ns)
	for _, e in ipairs(ns.errors or {}) do
		fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
	end
end

-- ================================================================ the page

-- One session as `class` with a page of the window open, every spell known (or
-- `opts.known`), Services the only module there with `opts.alone`, and everything
-- put back.
local function window(scenario, class, body, opts)
	opts = opts or {}
	Mock.reset()
	Mock.setFlavour(opts.flavour or "camelot")
	Mock.class = class
	Mock.knownSpells = opts.known or setmetatable({}, { __index = function() return true end })
	local ok, err = pcall(function()
		local ns = load(scenario, opts.alone)
		if not ns then return end
		if opts.alone and not H.loadModule(scenario, "Modules/Services/Manners_Services.toc") then return end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = opts.view or "full"
		ns.OpenOptions(opts.page or "services", true)
		ns.Prompt:ExitTest()
		ns.RefreshOptionsDisplay()
		body(ns, ns.WindowUI)
		ns.Prompt:ExitTest()
		noErrors(scenario, ns)
		ns.CloseOptions()
		ns.Prompt:ExitTest()
	end)
	Mock.inCombat = false
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- The sections of the open page on screen, by key.
local function sections(UI)
	local out = {}
	for _, sec in ipairs(UI.Model(UI.page).sections) do
		if sec.visible then out[sec.key] = sec end
	end
	return out
end

local function openFold(ns, UI, key)
	UI.State().open[key] = true
	ns.RefreshOptionsDisplay()
end

-- With nobody listened to in chat, which is how a character starts, a warlock's
-- stones and summons and a mage's portals showed four dead choices each and no
-- switch. Their switch is there, and turned on it turns the listening on with it.
do
	local scenario = P .. "each service shows its switch, and what it waits for, before anybody may ask"
	for _, case in ipairs({
		{ "MAGE", "services.portals", "courtesyPortals", "courtesyPortal" },
		{ "WARLOCK", "services.healthstone", "courtesyHealthstones", "courtesyHealthstone" },
		{ "WARLOCK", "services.summon", "courtesySummons", "courtesySummon" },
		{ "WARLOCK", "services.soulstone", "courtesySoulstone", "courtesySoulstone" },
		{ "SHAMAN", "services.waterwalking", "courtesyWaterWalking", "courtesyWaterWalking" },
	}) do
		window(scenario, case[1], function(ns, UI)
			ns.db.profile.sources.asked = false
			openFold(ns, UI, case[2])
			local switch, row = "who." .. case[3], UI.RowFor("who." .. case[3])
			if not UI.RowShown(switch) then
				fail(scenario, case[3] .. " has no switch on the page")
				return
			end
			if UI.RowShown("who." .. case[4] .. "Scope") then
				fail(scenario, case[3] .. " is off and still lists its choices")
			end
			if row.off then fail(scenario, case[3] .. " is greyed until another switch is on") end
			ns.db.profile.sources[case[3]] = true
			if ns.WindowBind.Value(UI.Item(switch)) == true then fail(scenario, case[3] .. " reads on with nobody listened to") end
			ns.WindowBind.Commit(UI.Item(switch), true)
			if ns.db.profile.sources.asked ~= true or ns.WindowBind.Value(UI.Item(switch)) ~= true then
				fail(scenario, case[3] .. " turned on, and nobody is listened to")
			end
			ns.RefreshOptionsDisplay()
			local said
			Mock.inCombat = true
			ns.RefreshOptionsDisplay()
			said = row.offNote and row.offNote:IsShown() and row.offNote:GetText() or nil
			if said ~= ns.L["Available after the fight."] then
				fail(scenario, case[3] .. " is greyed in a fight and says " .. tostring(said))
			end
			Mock.inCombat = false
		end)
	end
end

-- A shut fold said "1 setting" of a service on or off, under a line telling
-- players to leave the page alone.
do
	local scenario = P .. "a shut fold says whether its service is on"
	local function says(UI, key)
		local sec = sections(UI)[key]
		return sec and sec.button:IsShown() and sec.button.summary:GetText() or nil
	end
	window(scenario, "MAGE", function(ns, UI)
		local L = ns.L
		local function expect(key, want, when)
			local said = says(UI, key)
			if said ~= want then fail(scenario, key .. " says " .. tostring(said) .. " " .. when .. ", not " .. want) end
		end
		local p = ns.db.profile
		p.sources.asked = true
		ns.RefreshOptionsDisplay()
		for _, key in ipairs({ "services.water", "services.food", "services.target", "services.portals" }) do
			expect(key, L["Off"], "in a new profile")
		end
		ns.Courtesy.SetServiceOn("food", true)
		p.sources.courtesyPortals = true
		ns.RefreshOptionsDisplay()
		expect("services.food", L["On"], "switched on")
		expect("services.portals", L["On"], "switched on")
		expect("services.water", L["Off"], "with food alone on")
		-- Nobody listened to: a service that is on does nothing, and says why not.
		p.sources.asked, p.sources.courtesyTarget = false, true
		ns.RefreshOptionsDisplay()
		expect("services.food", L["Waiting for the switch above"], "with nobody listened to")
		expect("services.water", L["Off"], "with nobody listened to")
		-- Your target is nobody's asking.
		expect("services.target", L["On"], "with nobody listened to")
		if UI.Model("services").caption.text:IsShown() then
			fail(scenario, "the page still says to change these only if something bothers you")
		end
	end)
	window(scenario, "WARLOCK", function(ns, UI)
		if says(UI, "services.fireshield") ~= ns.L["Off"] then
			fail(scenario, "Fire Shield says " .. tostring(says(UI, "services.fireshield")) .. " in a new profile")
		end
		ns.Courtesy.SetFireShield(true)
		ns.RefreshOptionsDisplay()
		if says(UI, "services.fireshield") ~= ns.L["On"] then
			fail(scenario, "Fire Shield says " .. tostring(says(UI, "services.fireshield")) .. " switched on")
		end
	end)
end

-- The tabs named one of the two or three services under them, and for three
-- classes of four the first had no name at all. Every fold is in view at once.
do
	local scenario = P .. "no class finds a nameless tab over the services"
	for _, class in ipairs({ "MAGE", "WARLOCK", "PRIEST", "SHAMAN", "WARRIOR" }) do
		for _, flavour in ipairs({ "camelot", "mainline" }) do
			window(scenario, class, function(ns, UI)
				if not UI.subbar.frame:IsShown() then return end
				for _, chip in ipairs(UI.subbar.chips) do
					if chip:IsShown() and (chip.label:GetText() or "") == "" then
						fail(scenario, class .. " on " .. flavour .. " has a tab with no name")
					end
				end
				fail(scenario, class .. " on " .. flavour .. " has tabs over a page of a few folds")
			end, { flavour = flavour })
		end
	end
end

-- One switch for each of the two, and no third over them that said On while
-- neither was offered. A profile that has the old one on keeps both.
do
	local scenario = P .. "water and food have one switch each, and an old profile keeps both"
	window(scenario, "MAGE", function(ns, UI)
		local Courtesy, sources = ns.Courtesy, ns.db.profile.sources
		sources.asked, sources.courtesyRefresh = true, true
		ns.RefreshOptionsDisplay()
		local offers = 0
		for _, sec in pairs(sections(UI)) do
			for _, e in ipairs(sec.entries) do
				if e.kind == "toggle" and e.path:find("^who%.courtesy") and e.item.def.hidden() ~= true
					and ns.WindowBind.Text(e.item, "name"):lower():find("water", 1, true)
					and e.path ~= "who.courtesyTarget" then
					offers = offers + 1
				end
			end
		end
		if offers ~= 1 then fail(scenario, offers .. " switches on the page turn water on") end
		local water, food = UI.RowFor("who.courtesyWater").item.def, UI.RowFor("who.courtesyFood").item.def
		if water.get() ~= true or food.get() ~= true then fail(scenario, "an old profile lost its water and food") end
		water.set(nil, false)
		if Courtesy.ServiceOn("water") or not Courtesy.ServiceOn("food") then
			fail(scenario, "turning water off left water " .. tostring(Courtesy.ServiceOn("water"))
				.. " and food " .. tostring(Courtesy.ServiceOn("food")))
		end
		if H.findOption(ns.optionsTable, "courtesyRefresh") then
			fail(scenario, "the shared switch is still among the options")
		end
	end)
end

-- "Your target." with the full stop cut off byte by byte left half a character
-- in Chinese.
do
	local scenario = P .. "the box for your target is a whole word in every language"
	for _, locale in ipairs({ "enUS", "zhCN", "zhTW", "koKR" }) do
		Mock.reset()
		Mock.class = "WARLOCK"
		Mock.locale = locale
		local ns = load(scenario)
		if ns then
			drive(scenario, ns)
			local scope = H.findOption(ns.optionsTable, "courtesySoulstoneScope")
			local label = scope and scope.values.target
			if label ~= ns.L["My target"] then fail(scenario, locale .. " reads " .. tostring(label)) end
		end
		Mock.locale = nil
	end
	Mock.reset()
end

-- The simple view named a mage's two and no other class's.
do
	local scenario = P .. "the simple view has every class's own service switches"
	for _, case in ipairs({
		{ "WARLOCK", "camelot", { "courtesyHealthstones", "courtesySummons", "courtesySoulstone" } },
		{ "SHAMAN", "camelot", { "courtesyWaterWalking" } },
		{ "PRIEST", "mainline", { "courtesyLevitate" } },
		{ "MAGE", "camelot", { "courtesyWater", "courtesyFood" } },
	}) do
		window(scenario, case[1], function(ns, UI)
			for _, key in ipairs(case[3]) do
				if not UI.RowShown("who." .. key) then
					fail(scenario, case[1] .. " does not see " .. key .. " in the simple view")
				end
			end
		end, { view = "simple", flavour = case[2] })
	end
end

-- Nor did it name one on the Pets page, for a hunter or anybody else.
do
	local scenario = P .. "the simple view of Pets has its switches"
	local journal = rawget(_G, "C_PetJournal")
	rawset(_G, "C_PetJournal", { GetSummonedPetGUID = function() return nil end })
	for class, keys in pairs({ HUNTER = { "beastAll", "beastBond", "beastCompanion" }, MAGE = { "beastCompanion" } }) do
		window(scenario, class, function(ns, UI)
			for _, key in ipairs(keys) do
				if not UI.RowShown("who." .. key) then fail(scenario, class .. ": " .. key .. " is not in the simple view") end
			end
		end, { view = "simple", page = "pet" })
	end
	rawset(_G, "C_PetJournal", journal)
end

-- A class with no service opened a page that promised some and showed none.
do
	local scenario = P .. "a class with no service is told so, and has no switch that does nothing there"
	for _, case in ipairs({ { "WARRIOR", "camelot", true }, { "PRIEST", "camelot", true }, { "PRIEST", "mists", false },
		{ "SHAMAN", "camelot", false }, { "MAGE", "camelot", false } }) do
		for _, view in ipairs({ "full", "simple" }) do
			window(scenario, case[1], function(ns, UI)
				local who = case[1] .. " on " .. case[2] .. ", " .. view .. " view"
				if UI.RowShown("who.servicesNone") ~= case[3] then
					fail(scenario, who .. (case[3] and ": nothing says why the page is empty" or ": told there is nothing for the class"))
				end
				if UI.RowShown("who.servicesAsked") == case[3] then
					fail(scenario, who .. (case[3] and ": a switch with nothing under it" or ": no People who ask me in chat"))
				end
			end, { view = view, flavour = case[2] })
		end
	end
end

-- With nothing to put on a prompt every control of the old tab is hidden, the
-- modules' with it: a rogue found neither the note nor anything else, and a retail
-- warlock without My Buffs none of the switches that would have given him a prompt.
do
	local scenario = P .. "a class with no prompt finds its services, or the word that it has none"
	for _, view in ipairs({ "full", "simple" }) do
		for _, flavour in ipairs({ "camelot", "vanilla", "tbc", "mists", "mainline" }) do
			window(scenario, "ROGUE", function(ns, UI)
				local who = "ROGUE on " .. flavour .. ", " .. view .. " view"
				if ns.OptionsPage.HasPrompt() then fail(scenario, "SKIPPED -- " .. who .. " has a prompt") return end
				if not UI.RowShown("who.servicesNone") then fail(scenario, who .. ": nothing says why the page is empty") end
				if UI.RowShown("who.servicesAsked") then fail(scenario, who .. ": a switch with nothing under it") end
			end, { view = view, flavour = flavour, known = {} })
		end
		window(scenario, "WARLOCK", function(ns, UI)
			if ns.OptionsPage.HasPrompt() then fail(scenario, "SKIPPED -- the warlock has a prompt") return end
			for _, key in ipairs({ "healthstone", "summon", "soulstone" }) do openFold(ns, UI, "services." .. key) end
			for _, key in ipairs({ "servicesAsked", "courtesyHealthstones", "courtesySummons", "courtesySoulstone" }) do
				if not UI.RowShown("who." .. key) then
					fail(scenario, ("a warlock without My Buffs does not see %s in the %s view"):format(key, view))
				end
			end
			if UI.RowShown("who.servicesNone") then fail(scenario, "a warlock is told there is nothing for the class") end
			-- And they are what gives him one.
			ns.db.profile.sources.asked = true
			UI.RowFor("who.courtesySoulstone").item.def.set(nil, true)
			if not ns.OptionsPage.HasPrompt() then fail(scenario, "with Soulstones on the warlock still has no prompt") end
		end, { view = view, flavour = "mainline", alone = true })
	end
end

-- People who ask me in chat stands on People alone for a class with no service:
-- this page's reset turned it off there, unseen.
do
	local scenario = P .. "the page's reset leaves a switch that is not on it"
	for _, case in ipairs({ { "DRUID", true }, { "PRIEST", true }, { "MAGE", false } }) do
		window(scenario, case[1], function(ns, UI)
			local sources = ns.db.profile.sources
			sources.asked = true
			ns.RefreshOptionsDisplay()
			if UI.RowShown("who.servicesAsked") == case[2] then
				fail(scenario, "SKIPPED -- the switch is " .. (case[2] and "" or "not ") .. "on a " .. case[1] .. "'s page")
				return
			end
			if ns.OptionsPage.ResetPage("services") ~= true then fail(scenario, "SKIPPED -- the reset did not run") return end
			if sources.asked ~= case[2] then
				fail(scenario, case[1] .. (case[2] and " loses People who ask me in chat, which is not on the page"
					or " keeps People who ask me in chat, which leads the page"))
			end
		end)
	end
end
Mock.reset()

-- ============================================================ the requests

local SPELLS = {
	[130] = "Slow Fall", [1706] = "Levitate", [546] = "Water Walking", [698] = "Ritual of Summoning",
	[20707] = "Soulstone", [20757] = "Create Soulstone (Major)", [27238] = "Create Soulstone (Master)",
	[11730] = "Create Healthstone (Major)", [10140] = "Conjure Water", [28612] = "Conjure Food",
	[1459] = "Arcane Intellect", [687] = "Demon Skin", [1243] = "Power Word: Fortitude", [324] = "Lightning Shield",
	[11417] = "Portal: Orgrimmar",
}
local ITEMS = { [8079] = "Conjured Crystal Water", [22895] = "Conjured Cinnamon Roll", [9421] = "Major Healthstone",
	[16896] = "Major Soulstone", [22116] = "Master Soulstone" }
local BASE = { MAGE = 1459, WARLOCK = 687, PRIEST = 1243, SHAMAN = 324 }

local TOUCHED = { "IsSpellKnown", "IsPlayerSpell", "C_Spell", "C_Item", "C_Container", "C_UnitAuras", "GetItemCount",
	"UnitInParty", "UnitInRaid", "UnitLevel", "UnitGUID", "CheckInteractDistance", "ClickTradeButton",
	"GetTradePlayerItemLink", "GetCursorInfo", "CursorHasItem", "ClearCursor", "MAX_TRADABLE_ITEMS",
	"GetGameMessageInfo" }

-- A character of `opts.class` in a party with Anna and Bert, Nia passing by, with
-- `opts.known` learned and `opts.bags` in the bags; the bags, the cursor, a trade
-- window and every cooldown are the world's, which the body changes as it goes.
local function scene(scenario, opts, body)
	Mock.reset()
	Mock.setFlavour(opts.flavour or "camelot")
	Mock.class = opts.class
	Mock.groupSize = 3
	local names = { party1 = { "Anna", "Aim" }, party2 = { "Bert", "Beside" }, nameplate1 = { "Nia", "Near" } }
	for unit, name in pairs(opts.names or {}) do names[unit] = name end
	local restore = strangers(names)
	local saved = {}
	for _, name in ipairs(TOUCHED) do saved[name] = rawget(_G, name) end
	local w = { known = { [BASE[opts.class]] = true }, bags = opts.bags or {}, auras = {}, cooling = {}, trade = {} }
	for _, id in ipairs(opts.known or {}) do w.known[id] = true end
	local function slots()
		local list = {}
		for item, count in pairs(w.bags) do if count > 0 then list[#list + 1] = item end end
		table.sort(list)
		return list
	end
	local knows = function(id) return w.known[id] == true end
	local function left(id)
		if w.cooling[id] then return GetTime() - 60, w.cooling[id], 1 end
		return 0, 0, 1
	end
	local globals = {
		IsSpellKnown = knows, IsPlayerSpell = knows,
		C_Spell = setmetatable({
			GetSpellName = function(id) return SPELLS[id] end,
			IsSpellUsable = function() return true end,
			IsSpellInRange = function() return true end,
			GetSpellCooldown = function() return nil end,
		}, { __index = saved.C_Spell }),
		C_Item = setmetatable({
			GetItemCount = function(id) return w.bags[id] or 0 end,
			IsUsableItem = function() return true, false end,
			IsItemInRange = function() return true end,
			GetItemNameByID = function(id) return ITEMS[id] end,
		}, { __index = saved.C_Item }),
		C_Container = {
			GetContainerNumSlots = function(bag) return bag == 0 and 16 or 0 end,
			GetContainerItemID = function(bag, slot) return bag == 0 and slots()[slot] or nil end,
			GetContainerItemInfo = function() return { isLocked = false } end,
			PickupContainerItem = function(_, slot) w.cursor = slots()[slot] end,
			GetItemCooldown = left,
		},
		C_UnitAuras = setmetatable({
			GetUnitAuraBySpellID = function(_, id) if w.auras[id] then return { spellId = id, name = SPELLS[id] or "Aura" } end end,
		}, { __index = saved.C_UnitAuras }),
		GetItemCount = function(id) return w.bags[id] or 0 end,
		UnitInParty = function(unit) return type(unit) == "string" and unit:find("^party") ~= nil end,
		UnitInRaid = function() return false end,
		UnitLevel = function() return 60 end,
		UnitGUID = function(unit) return "Player-1-" .. tostring(unit == "NPC" and w.partner or unit) end,
		CheckInteractDistance = function() return true end,
		ClickTradeButton = function(index) w.trade[index], w.cursor = w.cursor, nil end,
		GetTradePlayerItemLink = function(index)
			return w.trade[index] and ("|Hitem:%d::::::::60|h[Thing]|h"):format(w.trade[index]) or nil
		end,
		GetCursorInfo = function() if w.cursor then return "item", w.cursor end end,
		CursorHasItem = function() return w.cursor ~= nil end,
		ClearCursor = function() w.cursor = nil end,
		MAX_TRADABLE_ITEMS = 6,
		GetGameMessageInfo = function(id) return ({ [11674] = "ERR_TRADE_COMPLETE", [10903] = "ERR_TRADE_CANCELLED" })[id] end,
	}
	for name, value in pairs(globals) do rawset(_G, name, value) end
	local ok, caught = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		freshPrompt(ns, scenario)
		local sources = ns.db.profile.sources
		sources.strangers, sources.group, sources.self, sources.asked = false, false, false, true
		body(ns, w, names)
		noErrors(scenario, ns)
	end)
	for _, name in ipairs(TOUCHED) do rawset(_G, name, saved[name]) end
	restore()
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(caught)) end
end

local function hear(ns, channel, words, unit)
	local who = ns.UnitFullName(unit)
	local event = "CHAT_MSG_" .. channel
	ns.addon[event](ns.addon, event, words, who, "Common", "", "", "", 0, 0, "", 0, 1, "Player-1-" .. unit)
end

-- What is offered to the person behind `unit` now: the courtesy's stage, or nil.
local function offered(ns, unit)
	local who = ns.UnitFullName(unit)
	for _, entry in ipairs(ns.BuildQueue()) do
		if entry.name == who and entry.courtesy then return entry.courtesy.stage, entry end
	end
	return nil
end

local function said(ns) return table.concat(ns.RequestLines(), " / ") end

-- Slow Fall (130) and Levitate (1706) reach the caster alone on Forever, Classic
-- Era and Burning Crusade (SpellEffect's target 1, no range): a press for
-- somebody else put them on you, for a feather.
do
	local scenario = P .. "Slow Fall and Levitate are given only where the game casts them at somebody else"
	for _, case in ipairs({
		{ "MAGE", 130, "slowfall", "courtesySlowFall", "slow fall pls", 17056 },
		{ "PRIEST", 1706, "levitate", "courtesyLevitate", "levitate pls", 17056 },
		{ "SHAMAN", 546, "waterwalking", "courtesyWaterWalking", "water walking pls", 17058, true },
	}) do
		for _, client in ipairs({ "camelot", "vanilla", "tbc", "mists", "mainline" }) do
			local modern = client == "mists" or client == "mainline"
			scene(scenario, { flavour = client, class = case[1], known = { case[2] }, bags = { [case[6]] = 5 } }, function(ns)
				local want = modern or case[7] == true
				ns.Courtesy.SetServiceOn(case[3], true)
				if ns.Courtesy.Has(case[4]) ~= want then
					fail(scenario, client .. (want and " has no " or " still has ") .. case[3])
				end
				hear(ns, "PARTY", case[5], "party1")
				local stage = offered(ns, "party1")
				if (stage == "targetcast") ~= want then
					fail(scenario, client .. ": " .. case[3] .. " asked for in party is " .. tostring(stage) .. ": " .. said(ns))
				end
			end)
		end
	end
end

-- One Soulstone may be carried, and every kind shares half an hour's cooldown
-- (ItemSparse, ItemEffect): with it running there is nothing to make or to use.
do
	local scenario = P .. "a Soulstone still cooling down is not made again"
	for _, case in ipairs({ { "camelot", 20757, 16896 }, { "vanilla", 20757, 16896 }, { "tbc", 27238, 22116 } }) do
		for _, held in ipairs({ 1, 0 }) do
			scene(scenario, { flavour = case[1], class = "WARLOCK", known = { case[2] },
				bags = { [6265] = 5, [case[3]] = held } }, function(ns, w)
				ns.Courtesy.SetServiceOn("soulstone", true)
				w.cooling[case[3]] = 1800
				hear(ns, "PARTY", "soulstone pls", "party1")
				local stage = offered(ns, "party1")
				if stage then
					fail(scenario, ("%s: with %d in the bags and the cooldown running the press would %s"):format(case[1], held, stage))
				elseif not said(ns):find("cooling down", 1, true) then
					fail(scenario, case[1] .. ": the check-up says " .. said(ns))
				end
				w.cooling[case[3]] = nil
				stage = offered(ns, "party1")
				local want = held == 1 and "item" or "conjure"
				if stage ~= want then fail(scenario, case[1] .. ": ready again, the press would " .. tostring(stage) .. ", not " .. want) end
			end)
		end
	end
end

-- "Explicit names only" heard the name of the conjuring spell and nothing else.
do
	local scenario = P .. "with full names only, the service's own name is heard and a nickname is not"
	for _, case in ipairs({
		{ "WARLOCK", "healthstone", "party1", { 11730 }, { "healthstone pls", "major healthstone pls", "create healthstone (major) pls" },
			{ "hs pls", "cookie pls" } },
		{ "WARLOCK", "soulstone", "party1", { 20757 }, { "soulstone pls", "major soulstone pls", "soul stone pls", "soulstone pls on me" },
			{ "soulstone pls for the tank", "ss pls" } },
		{ "WARLOCK", "summon", "party1", { 698 }, { "summon pls", "ritual of summoning pls" }, { "summ pls", "sum pls" } },
		{ "MAGE", "water", "party1", { 10140 }, { "conjured water pls", "mage water pls", "conjured crystal water pls", "conjure water pls" },
			{ "water pls" } },
		{ "MAGE", "food", "party1", { 28612 }, { "conjured food pls", "conjured cinnamon roll pls" }, { "food pls", "bread pls" } },
		{ "SHAMAN", "waterwalking", "party1", { 546 }, { "water walking pls" }, { "water walk pls" } },
	}) do
		scene(scenario, { class = case[1], known = case[4], bags = { [6265] = 5, [17058] = 5 } }, function(ns)
			local Courtesy, setting = ns.Courtesy, ({ healthstone = "courtesyHealthstones", summon = "courtesySummons" })[case[2]]
			if setting then ns.db.profile.sources[setting] = true else Courtesy.SetServiceOn(case[2], true) end
			local function heard(words)
				wipe(ns.standingRequests)
				hear(ns, "PARTY", words, case[3])
				return #ns.standingRequests > 0
			end
			for _, matching in ipairs({ "strict", "aliases" }) do
				Courtesy.SetServiceSetting(case[2], "matching", matching)
				for _, words in ipairs(case[5]) do
					if not heard(words) then fail(scenario, ("%q is not heard (%s)"):format(words, matching)) end
				end
				if matching == "strict" then
					for _, words in ipairs(case[6]) do
						if heard(words) then fail(scenario, ("%q is heard with full names only"):format(words)) end
					end
				end
			end
			if not heard(case[6][1]) then
				fail(scenario, ("%q is not heard with short words on"):format(case[6][1]))
			end
		end)
	end
end

-- A warlock's stones were answered in /say until any choice under them was
-- touched, whichever it was.
do
	local scenario = P .. "a choice about fights or places leaves who is answered as it was"
	scene(scenario, { class = "WARLOCK", known = { 11730 }, bags = { [6265] = 5 } }, function(ns)
		ns.db.profile.sources.courtesyHealthstones = true
		local function answered(when, want)
			wipe(ns.standingRequests)
			hear(ns, "SAY", "healthstone pls", "nameplate1")
			if (offered(ns, "nameplate1") ~= nil) ~= want then
				fail(scenario, "asked in /say " .. when .. (want and ", nobody is answered: " or ", they are answered: ") .. said(ns))
			end
		end
		answered("before", true)
		ns.Courtesy.SetServiceSetting("healthstone", "combat", "hold")
		answered("once If they ask in a fight is chosen", true)
		ns.Courtesy.SetServiceSetting("healthstone", "where", "anywhere")
		ns.Courtesy.SetServiceSetting("healthstone", "matching", "aliases")
		answered("once the place and the words are chosen", true)
		-- Requests I accept is the choice about who: made, it is kept to.
		ns.Courtesy.SetScope("healthstone", "whisper", false)
		answered("once Requests I accept is chosen", false)
	end)
	-- So is a service's own new switch.
	scene(scenario, { class = "MAGE", known = { 10140 } }, function(ns)
		ns.Courtesy.SetServiceOn("water", true)
		hear(ns, "SAY", "water pls", "nameplate1")
		if offered(ns, "nameplate1") then fail(scenario, "water with its own switch answers /say") end
	end)
	-- An old profile's water, turned off and on again, is as it was.
	scene(scenario, { class = "MAGE", known = { 10140 } }, function(ns)
		ns.db.profile.sources.courtesyRefresh = true
		ns.Courtesy.SetServiceOn("water", false)
		hear(ns, "SAY", "water pls", "nameplate1")
		if offered(ns, "nameplate1") then fail(scenario, "water turned off is offered") end
		ns.Courtesy.SetServiceOn("water", true)
		hear(ns, "SAY", "water pls", "nameplate1")
		if not offered(ns, "nameplate1") then fail(scenario, "an old profile's water, off and on again, no longer answers /say") end
	end)
end

-- What the game casts at your party or raid alone is no offer to a passer-by: a
-- Burning Crusade warlock spent a shard on a stone nobody could be given.
do
	local scenario = P .. "a spell for your party or raid is not offered to a passer-by"
	for _, case in ipairs({
		{ "camelot", "WARLOCK", "soulstone", 20757, "soulstone pls", true },
		{ "vanilla", "WARLOCK", "soulstone", 20757, "soulstone pls", true },
		{ "tbc", "WARLOCK", "soulstone", 27238, "soulstone pls", false },
		{ "mists", "WARLOCK", "soulstone", 20707, "soulstone pls", false },
		{ "mainline", "WARLOCK", "soulstone", 20707, "soulstone pls", false },
		{ "mists", "MAGE", "slowfall", 130, "slow fall pls", false },
		{ "mainline", "MAGE", "slowfall", 130, "slow fall pls", false },
		{ "mists", "PRIEST", "levitate", 1706, "levitate pls", false },
		{ "mainline", "PRIEST", "levitate", 1706, "levitate pls", false },
		{ "camelot", "SHAMAN", "waterwalking", 546, "water walking pls", true },
		{ "mists", "SHAMAN", "waterwalking", 546, "water walking pls", true },
	}) do
		scene(scenario, { flavour = case[1], class = case[2], known = { case[4] }, bags = { [6265] = 5, [17058] = 5 } }, function(ns)
			ns.Courtesy.SetServiceOn(case[3], true)
			hear(ns, "WHISPER", case[5], "nameplate1")
			local stage = offered(ns, "nameplate1")
			if (stage ~= nil) ~= case[6] then
				fail(scenario, ("%s %s: a passer-by's whisper gives %s"):format(case[1], case[3], tostring(stage)))
			elseif not case[6] and not said(ns):find("not in your party or raid", 1, true) then
				fail(scenario, ("%s %s: the check-up says %s"):format(case[1], case[3], said(ns)))
			end
			hear(ns, "PARTY", case[5], "party1")
			if not offered(ns, "party1") then fail(scenario, ("%s %s: a member is not offered it"):format(case[1], case[3])) end
		end)
	end
end

-- Levitate's own id puts no aura on anybody on Mists and retail: the one they
-- wear has another.
do
	local scenario = P .. "somebody already floating is not offered Levitate again"
	for _, case in ipairs({ { "mists", { 111758, 111759 } }, { "mainline", { 111759, 252620 } } }) do
		scene(scenario, { flavour = case[1], class = "PRIEST", known = { 1706 } }, function(ns, w)
			ns.Courtesy.SetServiceOn("levitate", true)
			hear(ns, "PARTY", "levitate pls", "party1")
			if not offered(ns, "party1") then
				fail(scenario, "SKIPPED -- " .. case[1] .. " offers no Levitate: " .. said(ns))
				return
			end
			for _, id in ipairs(case[2]) do
				w.auras = { [id] = true }
				if offered(ns, "party1") then fail(scenario, case[1] .. ": offered over the aura " .. id) end
			end
		end)
	end
end

-- The /target finds nobody once they have turned a corner, and the cast went on
-- you, or the half hour's Soulstone on whoever you had targeted.
do
	local scenario = P .. "a service for a passer-by asks for a friendly target first"
	for _, case in ipairs({
		{ "SHAMAN", "waterwalking", 546, "water walking pls", {}, "/cast [help] Water Walking", "/cast Water Walking" },
		{ "WARLOCK", "soulstone", 20757, "soulstone pls", { [16896] = 1 }, "/use [help] item:16896", "/use item:16896" },
	}) do
		local bags = case[5]
		bags[17058], bags[6265] = 5, 5
		for unit, want in pairs({ nameplate1 = case[6], party1 = case[7] }) do
			scene(scenario, { class = case[1], known = { case[3] }, bags = bags }, function(ns)
				local parse = _G.SecureCmdOptionParse
				_G.SecureCmdOptionParse = function(text) return text:find("[help]", 1, true) and "0" or "1" end
				ns.Courtesy.SetServiceOn(case[2], true)
				hear(ns, "WHISPER", case[4], unit)
				ns.Prompt:Refresh()
				local macro = ns.Prompt:GetButton():GetAttribute("macrotext1") or "nothing"
				if not ("\n" .. macro .. "\n"):find("\n" .. want .. "\n", 1, true) then
					fail(scenario, ("%s for %s runs %s"):format(case[2], unit, (macro:gsub("\n", " / "))))
				end
				_G.SecureCmdOptionParse = parse
			end)
		end
	end
end

-- The items in the window were counted as given the moment they lay there; a
-- trade either side then called off left no request, no offer and ten minutes'
-- silence for your target.
do
	local scenario = P .. "a trade called off is offered again, and one that went through is not"
	for _, case in ipairs({
		{ "called off", function() Mock.frameEvent("UI_INFO_MESSAGE", 10903, "Trade cancelled.") Mock.frameEvent("TRADE_CLOSED") end, true },
		{ "closed by a step too far", function() Mock.frameEvent("TRADE_CLOSED") end, true },
		{ "gone through", function() Mock.frameEvent("UI_INFO_MESSAGE", 11674, "Trade complete.") Mock.frameEvent("TRADE_CLOSED") end, false },
	}) do
		for _, asked in ipairs({ true, false }) do
			scene(scenario, { class = "MAGE", known = { 10140, 28612 }, bags = { [8079] = 20, [22895] = 20 },
				names = { target = { "Tess", "Target" } } }, function(ns, w, names)
				local unit = asked and "party1" or "target"
				local who = (asked and "asked for and " or "your target's, ") .. case[1]
				if asked then
					ns.db.profile.sources.courtesyRefresh = true
					hear(ns, "PARTY", "water and food pls", unit)
				else
					ns.db.profile.sources.courtesyTarget = true
				end
				local stage, entry = offered(ns, unit)
				if stage ~= "trade" then
					fail(scenario, "SKIPPED -- " .. who .. ": no trade is offered (" .. tostring(stage) .. "): " .. said(ns))
					return
				end
				ns.Courtesy.Pressed(entry, { isBar = false }, GetTime())
				names.NPC, w.partner = names[unit], unit
				Mock.frameEvent("TRADE_SHOW")
				if not (w.trade[1] and w.trade[2]) then
					fail(scenario, "SKIPPED -- " .. who .. ": nothing went into the trade")
					return
				end
				Mock.advance(50)
				case[2]()
				names.NPC, w.trade = nil, {}
				Mock.runTimers(2)
				Mock.advance(9)
				stage = offered(ns, unit)
				if (stage == "trade") ~= case[3] then
					fail(scenario, who .. ": afterwards they are offered " .. tostring(stage) .. ": " .. said(ns))
				end
				local frame = ns.Courtesy.frame
				if frame and frame.events and frame.events.UI_INFO_MESSAGE then
					fail(scenario, who .. ": it still listens once the trade is over")
				end
			end)
		end
	end
end

-- ...and somebody who asked for something else meanwhile is not answered twice.
do
	local scenario = P .. "a trade called off does not bring back what they have asked again"
	scene(scenario, { class = "MAGE", known = { 10140, 28612 }, bags = { [8079] = 20, [22895] = 20 } }, function(ns, w, names)
		ns.db.profile.sources.courtesyRefresh = true
		hear(ns, "PARTY", "water pls", "party1")
		local _, entry = offered(ns, "party1")
		if not entry then fail(scenario, "SKIPPED -- no trade is offered") return end
		ns.Courtesy.Pressed(entry, { isBar = false }, GetTime())
		names.NPC, w.partner = names.party1, "party1"
		Mock.frameEvent("TRADE_SHOW")
		if not w.trade[1] then fail(scenario, "SKIPPED -- nothing went into the trade") return end
		hear(ns, "PARTY", "food pls", "party1")
		Mock.frameEvent("TRADE_CLOSED")
		names.NPC, w.trade = nil, {}
		Mock.runTimers(2)
		if #ns.standingRequests ~= 1 or not ns.standingRequests[1].keys["courtesy:food"] then
			fail(scenario, #ns.standingRequests .. " requests of one person stand")
		end
	end)
end

-- "Water pls", and "food pls" with the window open and the water in it: the first
-- came back, was taken for something asked since, and the food was lost.
do
	local scenario = P .. "two requests answered in one trade both come back when it is called off"
	scene(scenario, { class = "MAGE", known = { 10140, 28612 }, bags = { [8079] = 20, [22895] = 20 } }, function(ns, w, names)
		ns.db.profile.sources.courtesyRefresh = true
		local function press(words)
			hear(ns, "PARTY", words, "party1")
			local stage, entry = offered(ns, "party1")
			if stage ~= "trade" then
				fail(scenario, ("SKIPPED -- %q gets no trade (%s): %s"):format(words, tostring(stage), said(ns)))
				return false
			end
			ns.Courtesy.Pressed(entry, { isBar = false }, GetTime())
			return true
		end
		if not press("water pls") then return end
		names.NPC, w.partner = names.party1, "party1"
		Mock.frameEvent("TRADE_SHOW")
		-- The window that is open is what a second press puts its item in.
		local frame = rawget(_G, "TradeFrame")
		rawset(_G, "TradeFrame", { IsShown = function() return true end })
		local pressed = press("food pls")
		rawset(_G, "TradeFrame", frame)
		if not pressed then return end
		if w.trade[1] ~= 8079 or w.trade[2] ~= 22895 then
			fail(scenario, ("SKIPPED -- the window holds %s and %s"):format(tostring(w.trade[1]), tostring(w.trade[2])))
			return
		end
		Mock.frameEvent("TRADE_CLOSED")
		names.NPC, w.trade = nil, {}
		Mock.runTimers(2)
		local list = ns.standingRequests
		local keys = list[1] and list[1].keys or {}
		if #list ~= 1 or not keys["courtesy:water"] or not keys["courtesy:food"] then
			fail(scenario, ("%d stand, with water %s and food %s"):format(#list,
				tostring(keys["courtesy:water"]), tostring(keys["courtesy:food"])))
		end
	end)
end

-- Pulled with the window open: the request was in the trade as the fight began, so
-- nothing held it, and its half minute ran out while nothing could be offered. Held
-- once, as every request is, or chained pulls would keep it for the whole dungeon.
do
	local scenario = P .. "a trade called off in a fight is held through it, once, as every request is"
	scene(scenario, { class = "MAGE", known = { 10140, 28612 }, bags = { [8079] = 20, [22895] = 20 } }, function(ns, w, names)
		ns.db.profile.sources.courtesyRefresh = true
		-- The trade is opened and filled, the pull comes, it closes, and the fight goes on.
		local function round()
			local _, entry = offered(ns, "party1")
			if not entry then fail(scenario, "SKIPPED -- no trade is offered: " .. said(ns)) return false end
			ns.Courtesy.Pressed(entry, { isBar = false }, GetTime())
			names.NPC, w.partner = names.party1, "party1"
			Mock.frameEvent("TRADE_SHOW")
			if not w.trade[1] then fail(scenario, "SKIPPED -- nothing went into the trade") return false end
			ns.HoldRequestsForFight()
			Mock.inCombat = true
			Mock.advance(3)
			Mock.frameEvent("TRADE_CLOSED")
			names.NPC, w.trade = nil, {}
			Mock.runTimers(2)
			Mock.advance(90)
			Mock.inCombat = false
			ns.RequestsAfterFight()
			return true
		end
		hear(ns, "PARTY", "water pls", "party1")
		hear(ns, "PARTY", "food pls", "party2")
		if not round() then return end
		if offered(ns, "party2") ~= "trade" then
			fail(scenario, "SKIPPED -- the request beside it is not offered after the fight: " .. said(ns))
			return
		end
		if offered(ns, "party1") ~= "trade" then
			fail(scenario, "after the fight the one whose trade was called off is offered nothing: " .. said(ns))
			return
		end
		if round() and offered(ns, "party1") then fail(scenario, "it stands through a second fight as well") end
	end)
end

-- They close the window and open it again at once: what the first held goes into
-- the second.
do
	local scenario = P .. "a trade opened again a moment after it closed is filled again"
	scene(scenario, { class = "MAGE", known = { 10140, 28612 }, bags = { [8079] = 20 } }, function(ns, w, names)
		ns.db.profile.sources.courtesyRefresh = true
		hear(ns, "PARTY", "water pls", "party1")
		local _, entry = offered(ns, "party1")
		if not entry then fail(scenario, "SKIPPED -- no trade is offered") return end
		ns.Courtesy.Pressed(entry, { isBar = false }, GetTime())
		names.NPC, w.partner = names.party1, "party1"
		Mock.frameEvent("TRADE_SHOW")
		if not w.trade[1] then fail(scenario, "SKIPPED -- nothing went into the trade") return end
		Mock.frameEvent("TRADE_CLOSED")
		w.trade = {}
		Mock.frameEvent("TRADE_SHOW")
		if w.trade[1] ~= 8079 then fail(scenario, "the second window was left empty") end
	end)
end
Mock.reset()
