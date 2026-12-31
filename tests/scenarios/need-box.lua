-- A card whose need only the game knows (Modules/Combat/NeedBox.lua): on WoW Forever and
-- retail a buff to strip off an enemy and an ailment on you cannot be read in a fight, so
-- the game's own aura display draws the whole card, and Lua says only when it may.
--
-- Every scenario name starts with "need-box: ".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local GLOBALS = { "UnitExists", "UnitCanAttack", "UnitIsDeadOrGhost", "C_Spell", "C_UnitAuras", "PlaySound", "UnitRace", "C_Secrets" }
-- What lights each: the class, a spell of it, the unit and filter asked for, a record of
-- the kind and one that is not.
local PURGE = { class = "SHAMAN", known = 370, key = "purge", unit = "target", filter = "HELPFUL", kinds = { Magic = true },
	fits = { spellId = 1, kind = "Magic" }, other = { spellId = 2, kind = "" }, word = "Enemy buff" }
local TRANQ = { class = "HUNTER", known = 19801, key = "tranq", unit = "target", filter = "HELPFUL", kinds = { [""] = true, Enrage = true },
	fits = { spellId = 3, kind = "" }, other = { spellId = 4 }, word = "Enemy buff" }
local STEAL = { flavour = "mainline", class = "MAGE", known = 30449, key = "spellsteal", unit = "target", filter = "HELPFUL", steal = true,
	fits = { spellId = 5, steal = true }, other = { spellId = 6 }, word = "Enemy buff" }
local STONE = { class = "WARRIOR", race = "Dwarf", known = 20594, key = "racial_stoneform", unit = "player", filter = "HARMFUL",
	kinds = { Poison = true, Disease = true }, fits = { kind = "Poison" }, other = { kind = "Magic" }, word = "Debuff" }

-- The card of `case` on; aura reads throw in a fight where the client hides them.
-- env.flavour, env.refuse (no such frame), env.plain (a list of plain records to read).
local function run(scenario, case, env, body)
	Mock.reset()
	Mock.setFlavour(env.flavour or case.flavour or "camelot")
	Mock.class = case.class
	Mock.knownSpells = { [case.known] = true }
	Mock.secureActions = true
	Mock.auraContainer = not env.refuse or nil
	local saved = {}
	for _, name in ipairs(GLOBALS) do saved[name] = rawget(_G, name) end
	local w = { enemy = true, range = true, usable = true, sounds = 0 }
	if case.race then rawset(_G, "UnitRace", function() return case.race, case.race, 3 end) end
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		rawset(_G, "UnitExists", function(unit) return unit == "player" or unit == "target" end)
		rawset(_G, "UnitCanAttack", function() return w.enemy end)
		rawset(_G, "UnitIsDeadOrGhost", function(unit) return unit == "target" and w.dead == true end)
		rawset(_G, "PlaySound", function() w.sounds = w.sounds + 1 end)
		rawset(_G, "C_Spell", setmetatable({
			GetSpellCooldown = function() return { isActive = false, startTime = 0, duration = 0 } end,
			IsSpellUsable = function() return w.usable, false end,
			IsSpellInRange = function() return w.range end,
		}, { __index = saved.C_Spell }))
		if env.hides ~= nil then
			rawset(_G, "C_Secrets", setmetatable({ ShouldAurasBeSecret = function() return env.hides end }, { __index = C_Secrets }))
		end
		local function read(_, i)
			if env.plain then return env.plain[i] end
			if Mock.inCombat then error("Auras cannot be accessed when secret while tainted", 0) end
		end
		rawset(_G, "C_UnitAuras", setmetatable({ GetAuraDataByIndex = read, GetUnitAuraInstanceIDs = function() return {} end },
			{ __index = saved.C_UnitAuras }))
		local named = ns.SpellNameFor
		ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		ns.SpellNameFor = named
		if not ns.Moments.Has(case.key) then fail(scenario, "SKIPPED -- " .. case.key .. " is not learned") return end
		ns.db.profile.moments[case.key] = true
		ns.db.profile.moments.alertSound = true
		ns.Moments:Refresh()
		local slot = ns.Moments:Slot(ns.caps.moments.byKey[case.key].row.slot)
		w.slot = slot
		function w.wear(...)
			local list = { ... }
			Mock.hiddenBuffs, Mock.hiddenDebuffs = { target = list }, { player = list }
			Mock.auraEvent(case.unit)
		end
		function w.look()
			Mock.runTimers(0.3)
			Mock.advance(0.3)
			local fader = ns.Moments:Fader()
			fader:GetScript("OnUpdate")(fader, 0.3)
			Mock.auraSweep()
		end
		-- What the player sees at the card's place.
		function w.seen()
			if slot.face:GetAlpha() == 0 then return "nothing" end
			if slot.inner:GetAlpha() > 0 then return "ours" end
			return slot.box and Mock.auraShows(slot.box.box) and "the game's" or "nothing"
		end
		function w.pull()
			Mock.eventSink = ns.addon
			ns.addon:PLAYER_REGEN_DISABLED()
			Mock.inCombat = true
			Mock.protectSecure = true
			Mock.protectedCalls = {}
			slot.button._shown = true
			Mock.frameEvent("PLAYER_REGEN_DISABLED")
			w.look()
		end
		body(ns, w, slot)
		if #(Mock.protectedCalls or {}) > 0 then fail(scenario, "written in the fight: " .. table.concat(Mock.protectedCalls, ", ")) end
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	Mock.inCombat = false
	for _, name in ipairs(GLOBALS) do rawset(_G, name, saved[name]) end
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

do
	local scenario = "need-box: the game is asked for the right auras of the right unit, and draws the whole card"
	for _, case in ipairs({ PURGE, TRANQ, STEAL, STONE }) do
		run(scenario, case, {}, function(ns, w, slot)
			local made = slot.box
			if not (slot.boxed and made) then fail(scenario, case.key .. ": no box: " .. tostring(ns.NeedBox.Words(slot))) return end
			local box, asked = made.box, made.box._slot.filters
			if box._unit ~= case.unit or box._filter ~= case.filter then
				fail(scenario, case.key .. ": asked of " .. tostring(box._unit) .. ", " .. tostring(box._filter))
			end
			for kind in pairs(case.kinds or {}) do
				if not (asked.includeDispelTypes and asked.includeDispelTypes[kind]) then fail(scenario, case.key .. ": not asked for |" .. kind .. "|") end
			end
			for kind in pairs(asked.includeDispelTypes or {}) do
				if not case.kinds[kind] then fail(scenario, case.key .. ": asked for |" .. kind .. "|") end
			end
			if asked.isStealable ~= case.steal then fail(scenario, case.key .. ": stealable asked: " .. tostring(asked.isStealable)) end
			-- The picture is the card's own: its size, its spell's icon, its word in its place.
			local drawn
			made.art.icon.SetTexture = function(_, file) drawn = file end
			ns.MomentCard.SetIcon(slot, 77)
			slot.dressed = nil
			ns.Moments.Place()
			if made.art.icon:GetWidth() ~= slot.card.icon:GetWidth() or drawn ~= 77 then
				fail(scenario, case.key .. ": the game's picture is not the card's")
			end
			if made.box._slot.frame._icon then fail(scenario, case.key .. ": the game would put the aura's icon there") end
			local mine, theirs = slot.word.points[1], made.word.points[1]
			if made.word:GetText() ~= case.word or not made.word:IsShown() or theirs[1] ~= mine[1] or theirs[3] ~= mine[3] then
				fail(scenario, case.key .. ": its word is " .. tostring(made.word:GetText()))
			end
			w.pull()
			if slot.state ~= "game" then fail(scenario, case.key .. ": the card is " .. slot.state .. ": " .. tostring(slot.why)) return end
			if w.seen() ~= "nothing" then fail(scenario, case.key .. ": with nothing on the card shows " .. w.seen()) end
			w.wear(case.other)
			if w.seen() ~= "nothing" then fail(scenario, case.key .. ": an aura of another kind shows " .. w.seen()) end
			w.wear(case.other, case.fits)
			if w.seen() ~= "the game's" then fail(scenario, case.key .. ": needed, the card shows " .. w.seen()) end
			if slot.cover:IsShown() then fail(scenario, case.key .. ": the click is swallowed") end
			if w.sounds ~= 0 or slot.ring:IsShown() then fail(scenario, case.key .. ": it rang for what Lua does not know") end
		end)
	end
end

do
	local scenario = "need-box: the game's card is up only while everything Lua can read is met"
	run(scenario, PURGE, {}, function(ns, w, slot)
		w.wear(PURGE.fits)
		w.pull()
		if w.seen() ~= "the game's" then fail(scenario, "SKIPPED -- no card at the pull") return end
		for _, case in ipairs({ { "enemy", false }, { "dead", true }, { "range", false }, { "usable", false } }) do
			local was = w[case[1]]
			w[case[1]] = case[2]
			w.look()
			if slot.state ~= "dark" or slot.box.wrap:IsShown() then fail(scenario, case[1] .. ": the card is " .. slot.state .. ", its box up") end
			if not slot.cover:IsShown() then fail(scenario, case[1] .. ": a dark card takes the click") end
			w[case[1]] = was
			Mock.deliver(ns.Moments:Frame(), "PLAYER_TARGET_CHANGED")
			w.look()
			if w.seen() ~= "the game's" then fail(scenario, case[1] .. " over, the card shows " .. w.seen()) end
		end
	end)
end

do
	local scenario = "need-box: a new target is looked at anew"
	run(scenario, PURGE, {}, function(ns, w, slot)
		w.wear(PURGE.fits)
		w.pull()
		local steps, wrap = {}, slot.box.wrap
		local set = wrap.SetShown
		wrap.SetShown = function(self, on) steps[#steps + 1] = on and "up" or "down" return set(self, on) end
		Mock.deliver(ns.Moments:Frame(), "PLAYER_TARGET_CHANGED")
		if table.concat(steps, " ") ~= "down up" then fail(scenario, "the box went |" .. table.concat(steps, " ") .. "|") end
	end)
end

do
	local scenario = "need-box: refused, the card is dark as before; read plainly, it is Lua's own"
	run(scenario, PURGE, { refuse = true }, function(ns, w, slot)
		if slot.boxed or slot.box then fail(scenario, "a box was made of nothing") end
		if not table.concat(ns.MomentLines(), "\n"):find("the game's own display was refused:", 1, true) then
			fail(scenario, "the check-up does not say it was refused")
		end
		local tip = H.findOption(ns.optionsTable, "momentPurge").desc
		if type(tip) == "function" then tip = tip() end
		if not tostring(tip):find("the card stays dark", 1, true) then fail(scenario, "its switch does not say it stays dark: " .. tostring(tip)) end
		w.pull()
		if slot.state ~= "dark" or w.seen() ~= "nothing" then fail(scenario, "refused, the card is " .. slot.state) end
	end)
	for _, flavour in ipairs({ "vanilla", "camelot" }) do
		run(scenario, PURGE, { flavour = flavour, plain = { { dispelName = "Magic", isStealable = false } } }, function(_, w, slot)
			if flavour == "vanilla" and slot.box then fail(scenario, "a box where auras are plain") end
			w.pull()
			if slot.state ~= "lit" or w.seen() ~= "ours" then fail(scenario, flavour .. ": read plainly, the card is " .. slot.state) end
			if slot.box and slot.box.wrap:IsShown() then fail(scenario, flavour .. ": two cards at once") end
			if w.sounds ~= 1 or not slot.ring:IsShown() then fail(scenario, flavour .. ": a need plainly seen has no ring or sound") end
		end)
	end
end

do
	-- After a /reload in a fight the first card is made as the fight ends, while the auras are
	-- still hidden: a refusal then is not the client's last word.
	local scenario = "need-box: refused while the auras are hidden, it is asked again a little later"
	local function scan(ns) if ns.Moments:Wanted() then ns.Moments:Refresh() end end
	for _, hidden in ipairs({ true, false }) do
		run(scenario, PURGE, { refuse = true, hides = hidden }, function(ns, w, slot)
			if slot.box then fail(scenario, "SKIPPED -- it was not refused") return end
			Mock.auraContainer = true
			scan(ns)
			if slot.box then fail(scenario, "asked again at every scan") end
			for _ = 1, 3 do
				Mock.advance(6)
				Mock.runTimers(6)
				scan(ns)
			end
			if hidden and not slot.boxed then fail(scenario, "dark until the next login") end
			if not hidden and slot.box then fail(scenario, "a plain refusal is asked again") end
		end)
		-- And no more than a few times.
		run(scenario, PURGE, { refuse = true, hides = hidden }, function(ns)
			local make, n = CreateFrame, 0
			rawset(_G, "CreateFrame", function(kind, ...)
				if kind == "AuraContainer" then n = n + 1 end
				return make(kind, ...)
			end)
			for _ = 1, 8 do
				Mock.advance(6)
				Mock.runTimers(6)
				scan(ns)
			end
			rawset(_G, "CreateFrame", make)
			if n > 3 then fail(scenario, "refused again and again it was asked " .. n .. " times more") end
		end)
	end
end
