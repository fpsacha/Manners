-- Every page is there for every character, from the first level: a hunter with no aspect
-- yet had no Prompt look, no Move, no Snooze and an empty page under Fight, for the menu
-- went by whether there was something to cast that day. What the class can still learn for
-- a fight is on the page, to be switched on ahead.
--
-- Called by scenarios.lua with the addon directory and its helpers.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local P = "every-page: "

-- `coreOnly`: without the optional modules, My Buffs among them.
local function with(scenario, class, known, body, coreOnly)
	Mock.reset()
	Mock.class = class
	Mock.knownSpells = known
	local ok, err = pcall(function()
		local ns = load(scenario, coreOnly)
		if not ns then return end
		drive(scenario, ns)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.Prompt:ExitTest()
		ns.db.profile.menuView = "full"
		ns.db.profile.firstRun = "answered"
		ns.OpenOptions("general")
		ns.Prompt:ExitTest()
		body(ns, ns.WindowUI)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
		ns.CloseOptions()
		ns.Prompt:ExitTest()
	end)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

local function listed(UI, id)
	for _, page in ipairs(UI.SectionListed(UI.SectionOf(id))) do
		if page == id then return true end
	end
	return false
end

for _, class in ipairs({ "HUNTER", "ROGUE", "SHAMAN", "WARRIOR", "MAGE" }) do
	local scenario = P .. "a character who knows nothing yet has every page and its controls (" .. class .. ")"
	with(scenario, class, {}, function(ns, UI)
		for _, id in ipairs({ "general", "quiet", "appearance", "click", "self", "combat",
			"achievements", "profiles", "diagnostics" }) do
			if not listed(UI, id) then fail(scenario, id .. " is not in the menu") end
		end
		-- The two about other people are there for a class with a buff for them; what they
		-- would hold for the rest is on My own buffs. A shaman has them for whom he
		-- resurrects and cures.
		local gives = #(ns.GetClassBuffs(class) or {}) > 0
		for _, id in ipairs({ "people", "who" }) do
			local there = gives or class == "SHAMAN"
			if listed(UI, id) ~= there then fail(scenario, id .. " is " .. (there and "not " or "") .. "in the menu") end
		end
		for path, page in pairs({ ["advanced.skipSeconds"] = "people", ["advanced.retryCooldown"] = "who", ["when.refreshUnder"] = "who" }) do
			local w = UI.Where(path)
			local want = gives and page or "self"
			if not w or w.sec.key:match("^%a+") ~= want then
				fail(scenario, path .. " is on " .. tostring(w and w.sec.key) .. ", not " .. want)
			end
		end
		-- A pet to look after is a hunter's; nobody else has more than a small one, from a journal.
		if listed(UI, "pet") ~= (class == "HUNTER") then fail(scenario, "Pets is " .. (listed(UI, "pet") and "" or "not ") .. "in the menu") end
		-- What they came for: the looks, the place, the key, the snooze.
		for page, paths in pairs({ appearance = { "appearance.style" }, quiet = { "when.hideMounted" },
			general = { "general.bindKey", "general.previewStart", "general.moveToggle" },
			combat = { "appearance.hideInFight", "appearance.combatActionFrame", "appearance.combatActionMove" } }) do
			ns.OpenOptions(page)
			for _, path in ipairs(paths) do
				local item = UI.Item(path)
				if not item or ns.WindowBind.Hidden(item) then fail(scenario, path .. " is not there") end
			end
		end
		-- The sample is its own button, in its own name.
		local _, why = ns.SampleBuff()
		local own = ns.caps.hasClassBuffs ~= true and #(ns.GetClassBuffs(class) or {}) == 0
		if own and why ~= "self" then fail(scenario, "the sample is up for " .. tostring(why)) end
		if not UI.header.snooze:IsShown() then fail(scenario, "no Snooze in the title bar") end
		if ns.OptionsPage.CardsOn() ~= 0 then fail(scenario, "the menu counts " .. ns.OptionsPage.CardsOn() .. " cards on") end
	end)
end

do
	local scenario = P .. "the sample is a spell this client has a picture for"
	with(scenario, "HUNTER", {}, function(ns)
		-- The first of the hunter's own a sample could be has no picture, the next one has. A retail
		-- hunter has no such spell: his sample is what he may have in the bags.
		local blank, want
		for _, family in ipairs(ns.GetOwnFamilies("HUNTER") or {}) do
			for _, one in ipairs(not ns.ItemFamily(family) and not family.tracking and family.spells or {}) do
				if not one.neverAuto then
					if not blank then blank = one elseif not want then want = one end
				end
			end
		end
		if not want then
			local spell, why = ns.SampleBuff()
			if Mock.flavour ~= "mainline" then fail(scenario, "SKIPPED -- no two spells of a hunter's own") end
			if not (spell and spell.item) or why ~= "self" then fail(scenario, "with no spell of his own the sample is " .. tostring(spell and spell.key)) end
			return
		end
		-- The mock makes C_Spell anew at each reading: one of this scenario's own.
		local own = setmetatable({ GetSpellTexture = function(id) return id == blank.ranks[1] and 134400 or 135932 end }, { __index = C_Spell })
		rawset(_G, "C_Spell", own)
		local ok, spell = pcall(ns.SampleBuff)
		rawset(_G, "C_Spell", nil)
		if not ok then return fail(scenario, tostring(spell)) end
		if not spell or spell.key ~= want.key then fail(scenario, "the sample is " .. tostring(spell and spell.key)) end
	end)
end

do
	local scenario = P .. "what is kept beside the cards, or another class's, is not counted as a card"
	with(scenario, "HUNTER", {}, function(ns)
		ns.db.profile.moments.placesMigrated = true
		ns.db.profile.moments.counterspell = true
		if ns.OptionsPage.CardsOn() ~= 0 then fail(scenario, "Cards on: " .. ns.OptionsPage.CardsOn()) end
	end)
end

do
	local scenario = P .. "an action not learned yet is switched on ahead, and has its own tile once learned"
	local known = {}
	with(scenario, "ROGUE", known, function(ns, UI)
		local early, item
		-- (The mock gives most spells one name; the page lists a name once.)
		ns.Moments.NameOf = function(key) return key end
		for _, row in ipairs(ns.MOMENTS.ROGUE or {}) do
			if ns.Moments.Later(row.key) then
				early = row
				break
			end
		end
		if not early then return fail(scenario, "SKIPPED -- a rogue has nothing to learn here") end
		local name = "appearance.moment" .. (early.key:sub(1, 1):upper() .. early.key:sub(2)):gsub("[^%w_]", "_")
		ns.OpenOptions("combat")
		item = UI.Item(name .. "Later")
		if not UI.RowShown(name .. "Later") then return fail(scenario, name .. " is not under Not learned yet") end
		if UI.RowShown(name) then fail(scenario, name .. " is also among the learned ones") end
		-- The simple view has it too.
		ns.db.profile.menuView = "simple"
		if UI.HiddenBySimple(name .. "Later") then fail(scenario, "the simple view leaves a new character's page empty") end
		ns.db.profile.menuView = "full"
		ns.WindowBind.Commit(item, true)
		if ns.db.profile.moments[early.key] ~= true then fail(scenario, "the switch did not turn " .. early.key .. " on") end
		local on, later = ns.OptionsPage.CardsOn()
		if on ~= 0 or later ~= 1 then fail(scenario, "it is not counted as ready for the day") end
		for _, rank in ipairs(early.ranks) do known[rank] = true end
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.RefreshOptionsDisplay()
		if not ns.Moments.Has(early.key) then return fail(scenario, "SKIPPED -- " .. early.key .. " was not learned") end
		if UI.RowShown(name .. "Later") then fail(scenario, "learned, it is still under Not learned yet") end
		if not UI.RowShown(name) then fail(scenario, "learned, it is not among the actions") end
		if ns.WindowBind.Value(UI.Item(name)) ~= true then fail(scenario, "learned, it is off again") end
		ns.db.profile.menuView = "simple"
		if UI.HiddenBySimple(name) then fail(scenario, "learned, the simple view leaves it out") end
	end)
end

do
	local scenario = P .. "dark words on a gold button have no black shadow behind them"
	with(scenario, "MAGE", {}, function(ns)
		local W = ns.WindowWidgets
		local b = W.Button(UIParent, "Next", function() end)
		local said
		b.label.SetShadowColor = function(_, _, _, _, a) said = a end
		b.primary = true
		W.ButtonLook(b)
		if said ~= 0 then fail(scenario, "the shadow is " .. tostring(said) .. " strong under dark words") end
		b.primary = nil
		W.ButtonLook(b)
		if not (said and said > 0.5) then fail(scenario, "light words lost their shadow") end
	end)
end

do
	local scenario = P .. "only what the class is taught is to be learned, each spell once"
	with(scenario, "PRIEST", {}, function(ns)
		local later, names, twin = 0, {}, nil
		-- The mock names most spells alike: each row its own name, two of them one.
		local rows, real = ns.MOMENTS.PRIEST, ns.Moments.NameOf
		local first, second
		for _, row in ipairs(rows) do
			if row.later == true then
				if not first then first = row elseif not second then second = row end
			end
		end
		if not second then return fail(scenario, "SKIPPED -- no two rows a priest is taught") end
		ns.Moments.NameOf = function(key) return key == second.key and first.key or key end
		for _, row in ipairs(rows) do
			if ns.Moments.Later(row.key) then
				later = later + 1
				if row.category and row.later == nil then fail(scenario, row.key .. " is promised, and no priest is taught it") end
				local name = ns.Moments.NameOf(row.key)
				if names[name] then fail(scenario, name .. " is there twice") end
				names[name] = true
			end
		end
		if later == 0 then fail(scenario, "SKIPPED -- nothing to learn") end
		ns.Moments.SetLater(first.key, true)
		if ns.db.profile.moments[second.key] ~= true then fail(scenario, "the spell's other row stays off") end
		ns.Moments.NameOf = real
	end)
end

do
	local scenario = P .. "a new warrior is not asked about passers-by"
	with(scenario, "WARRIOR", {}, function(ns)
		if not ns.OnlyReachesGroup() then fail(scenario, "his shout is taken to reach passers-by") end
		if ns.QuickSetup.FirstValues(ns.QuickSetup.WHO).nearby then fail(scenario, "Everyone near me is offered") end
	end)
	with(scenario, "MAGE", {}, function(ns)
		if ns.OnlyReachesGroup() then fail(scenario, "a new mage's buff is taken to stay in the group") end
	end)
end

do
	local scenario = P .. "Simple view leaves a page it empties, for one that has something"
	-- People, for a class with nothing for others and no My Buffs: one slider, off the short list.
	with(scenario, "ROGUE", {}, function(ns, UI)
		ns.OpenOptions("people")
		if UI.page ~= "people" then return fail(scenario, "SKIPPED -- People did not open") end
		ns.SetMenuView("simple")
		if UI.page == "people" or not UI.PageListed(UI.page) then fail(scenario, "left on " .. tostring(UI.page)) end
		if UI.page == "general" then fail(scenario, "thrown onto Home, with pages beside it") end
	end, true)
end

do
	local scenario = P .. "a line under a page's name says only what is on the page"
	with(scenario, "HUNTER", {}, function(ns, UI)
		-- A profile shared with a mage.
		ns.db.profile.filters.quietInTowns = true
		if UI.PageState("quiet") ~= ns.L["Never"] then fail(scenario, "When I hold back says " .. tostring(UI.PageState("quiet"))) end
		-- There without My Buffs, and names nobody.
		if not listed(UI, "people") then fail(scenario, "SKIPPED -- People is not in the menu") end
		if UI.PageState("people") ~= nil then fail(scenario, "people says " .. tostring(UI.PageState("people"))) end
	end, true)
end

do
	local scenario = P .. "Buffs I give names no pick for a class with nothing to give"
	local function check(ns, UI)
		-- (On the other clients a shaman has Earth Shield to give.)
		if ns.caps.hasClassBuffs then return end
		if listed(UI, "who") and UI.PageState("who") ~= nil then fail(scenario, ns.caps.class .. "'s says " .. tostring(UI.PageState("who"))) end
	end
	-- A shaman's page holds resurrection and cures, a hunter's without My Buffs the retries.
	with(scenario, "SHAMAN", {}, check)
	with(scenario, "HUNTER", {}, check, true)
end
