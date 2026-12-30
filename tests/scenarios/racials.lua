-- Racial abilities on the combat prompt (Modules/Combat/MomentsData.lua, RACIALS;
-- Modules/Combat/Racials.lua; CurseForge, a warrior's ask): Stoneform for a
-- dwarf carrying a poison or a disease (Sense.selfcleanse), Escape Artist for a
-- gnome slowed or rooted (Sense.selfimpaired), Will to Survive for a human
-- stunned (Sense.stuck, as Blink), Gift of the Naaru for a draenei low on health,
-- Read Leyline for a skyborne under its own share of mana (Sense.lowmana).
-- Each off until switched on, offered only to a character of its race who knows
-- the spell, lit only on a need read in the fight.
--
-- The scenarios about one racial run on the client --flavour names and skip,
-- by the client's own data, where it has no such racial; those about every
-- client name each one.
--
-- Every name starts with "racials:" so the mutations in
-- tests/mutations/racials.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local STONE, ESCAPE, WILL, NAARU = "racial_stoneform", "racial_escapeartist", "racial_willtosurvive", "racial_naaru"
local LEY = "racial_leyline"

-- Each client's racial rows as its own tables give them (wago.tools at the builds
-- .claude/docs/data-sources.md cites): the spell id, and Manners' own clock.
-- Forever and Classic Era share one set: Will to Survive is Forever's spell, which
-- no Classic Era human knows, and Read Leyline, whose race Classic Era has not.
local EXPECT = {
	camelot = { [STONE] = { 20594, 180 }, [ESCAPE] = { 20589, 120 }, [WILL] = { 1259718, 180 }, [LEY] = { 1259705, 120 } },
	vanilla = { [STONE] = { 20594, 180 }, [ESCAPE] = { 20589, 120 }, [WILL] = { 1259718, 180 }, [LEY] = { 1259705, 120 } },
	tbc = { [STONE] = { 20594, 180 }, [ESCAPE] = { 20589, 105 }, [NAARU] = { 28880, 180 } },
	mists = { [STONE] = { 20594, 120 }, [ESCAPE] = { 20589, 90 }, [NAARU] = { 28880, 180 }, [WILL] = { 59752, 120 } },
	mainline = { [STONE] = { 20594, 120 }, [ESCAPE] = { 20589, 60 }, [NAARU] = { 28880, 120 }, [WILL] = { 59752, 180 } },
}
local FLAVOURS = { "camelot", "vanilla", "tbc", "mists", "mainline" }
-- The clients whose human really has Will to Survive (Classic Era's and Burning
-- Crusade's has Perception alone).
local HUMAN_BREAKS = { camelot = true, mists = true, mainline = true }

-- The classes with no mana bar, whose list has no Read Leyline.
local NO_MANA = { WARRIOR = true, ROGUE = true, DEATHKNIGHT = true, DEMONHUNTER = true }

local GLOBALS = { "C_UnitAuras", "UnitHealth", "UnitHealthMax", "HasFullControl",
	"UnitPower", "UnitPowerMax", "UnitPowerPercent", "C_CurveUtil", "Enum" }

-- A warrior (or `class`) of `race` knowing `known` (a set of ids), on the client --flavour
-- names or `flavour`. ctx.debuffs is the player's harmful auras, ctx.hp the
-- player's health of 100, ctx.mp their mana of 100. body(ns, ctx).
local function run(scenario, race, known, body, flavour, class)
	Mock.reset()
	if flavour then Mock.setFlavour(flavour) end
	Mock.class = class or "WARRIOR"
	Mock.playerRace = race
	Mock.knownSpells = known
	Mock.secureActions = true
	local ns = load(scenario)
	if not ns then return end
	drive(scenario, ns)
	local saved = {}
	for _, name in ipairs(GLOBALS) do saved[name] = rawget(_G, name) end
	local ctx = { debuffs = {}, hp = 100, mp = 100, flavour = Mock.flavour }
	local ok, err = pcall(function()
		local real = _G.C_UnitAuras
		rawset(_G, "C_UnitAuras", setmetatable({
			GetAuraDataByIndex = function(unit, i, filter)
				if unit == "player" and filter == "HARMFUL" then
					if ctx.refuse then error("Auras cannot be accessed when secret while tainted") end
					return ctx.debuffs[i]
				end
				return real.GetAuraDataByIndex(unit, i, filter)
			end,
		}, { __index = real }))
		rawset(_G, "UnitHealth", function(unit) return unit == "player" and ctx.hp or 100 end)
		rawset(_G, "UnitHealthMax", function() return 100 end)
		if class then
			rawset(_G, "UnitPower", function(unit) return unit == "player" and ctx.mp or 100 end)
			rawset(_G, "UnitPowerMax", function() return 100 end)
		end
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		ctx.entry = function(key) return ns.caps.moments and ns.caps.moments.byKey[key] end
		ctx.slot = function(key) local e = ctx.entry(key) return e and ns.Moments:Slot(e.row.slot) end
		ctx.on = function(key)
			ns.db.profile.moments[key] = true
			ns.Moments:Refresh()
		end
		ctx.pull = function()
			Mock.eventSink = ns.addon
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_DISABLED()
			Mock.inCombat = true
			Mock.frameEvent("PLAYER_REGEN_DISABLED")
			Mock.advance(0.2)
			Mock.runTimers(0)
		end
		ctx.release = function()
			Mock.inCombat = false
			ns.addon:PLAYER_REGEN_ENABLED()
		end
		ctx.judge = function(key)
			local slot = ctx.slot(key)
			if not slot then return nil, "no slot" end
			return ns.Sense.Evaluate(slot, GetTime())
		end
		body(ns, ctx)
		for _, e in ipairs(ns.errors or {}) do
			fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
		end
	end)
	Mock.inCombat = false
	for _, name in ipairs(GLOBALS) do rawset(_G, name, saved[name]) end
	Mock.lossOfControl = nil
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- This client's expected rows, or nothing where the client is not one of the five.
local function Expected(ctx) return EXPECT[ctx.flavour] or {} end

do
	local scenario = "racials: each client's rows are its own data, off by default, on every class's list"
	for _, flavour in ipairs(FLAVOURS) do
		run(scenario, "Human", {}, function(ns, ctx)
			local want, seen = EXPECT[flavour], {}
			for _, row in ipairs(ns.MOMENT_RACIALS or {}) do
				seen[row.key] = true
				local spec = want[row.key]
				if not spec then
					fail(scenario, flavour .. " has a racial its data does not: " .. tostring(row.key))
				else
					if row.ranks[1] ~= spec[1] then
						fail(scenario, ("%s %s casts %s, not %d"):format(flavour, row.key, tostring(row.ranks[1]), spec[1]))
					end
					if row.cooldown ~= spec[2] then
						fail(scenario, ("%s %s counts %s s, not %d"):format(flavour, row.key, tostring(row.cooldown), spec[2]))
					end
				end
				if type(row.race) ~= "string" then fail(scenario, flavour .. " " .. row.key .. " names no race") end
				if ns.MOMENT_DEFAULTS[row.key] ~= false then fail(scenario, flavour .. " " .. row.key .. " is on by default") end
				if ns.db.profile.moments[row.key] == true then fail(scenario, flavour .. " " .. row.key .. " is on in a new profile") end
			end
			for key in pairs(want) do
				if not seen[key] then fail(scenario, flavour .. " lacks " .. key) end
			end
			-- On the end of every class's list, once, in a slot of its own.
			for class, list in pairs(ns.MOMENTS) do
				local count, slots = {}, {}
				for _, row in ipairs(list) do
					if row.race then count[row.key] = (count[row.key] or 0) + 1 end
					if slots[row.slot] then fail(scenario, ("%s %s uses slot %d twice"):format(flavour, class, row.slot)) end
					slots[row.slot] = true
					if not (row.slot >= 1 and row.slot <= 64) then
						fail(scenario, ("%s %s %s has slot %s"):format(flavour, class, row.key, tostring(row.slot)))
					end
				end
				for key in pairs(want) do
					-- Read Leyline gives mana back: a class with no mana bar has no use for it.
					local once = (key == LEY and NO_MANA[class]) and 0 or 1
					if (count[key] or 0) ~= once then
						fail(scenario, ("%s %s holds %s %d times, not %d"):format(flavour, class, key, count[key] or 0, once))
					end
				end
			end
			-- The Combat page's reset puts each back.
			local listed = {}
			for _, path in ipairs(ns.OptionsPage.RESET.combat or {}) do listed[path] = true end
			for key in pairs(want) do
				if not listed["moments." .. key] then fail(scenario, flavour .. " reset leaves out " .. key) end
			end
		end, flavour)
	end
end

do
	local scenario = "racials: off by default, a dwarf's Stoneform has a switch and no card until it is on"
	run(scenario, "Dwarf", { [20594] = true }, function(ns, ctx)
		if not Expected(ctx)[STONE] then return end
		local entry = ctx.entry(STONE)
		if not entry then fail(scenario, "a dwarf who knows Stoneform is not offered it") return end
		if ns.db.profile.moments[STONE] == true then fail(scenario, "Stoneform is on in a new profile") end
		local option = H.findOption(ns.optionsTable, "momentRacial_stoneform")
		if not option then
			fail(scenario, "no switch for Stoneform")
		elseif option.hidden() then
			fail(scenario, "a dwarf's switch for Stoneform is hidden")
		end
		ctx.debuffs = { { dispelName = "Poison", expirationTime = Mock.now + 10, spellId = 3583 } }
		ctx.pull()
		if ns.Moments:Button(entry.row.slot) then fail(scenario, "a card was made for Stoneform while it is off") end
		ctx.release()
	end)
end

do
	local scenario = "racials: a dwarf with a poison sees Stoneform, one with nothing does not"
	run(scenario, "Dwarf", { [20594] = true }, function(ns, ctx)
		if not Expected(ctx)[STONE] then return end
		ctx.on(STONE)
		ctx.debuffs = { { dispelName = "Poison", expirationTime = Mock.now + 10, spellId = 3583 } }
		ctx.pull()
		local slot = ctx.slot(STONE)
		if not slot then fail(scenario, "no card for Stoneform") return end
		if slot.state ~= "lit" then fail(scenario, "a poison on a dwarf left Stoneform " .. tostring(slot.state) .. ": " .. tostring(slot.why)) end
		local macro = ns.Moments:Button(slot.row.slot):GetAttribute("macrotext1") or ""
		if not macro:find("/cast Stoneform", 1, true) then fail(scenario, "the card does not cast Stoneform: |" .. macro .. "|") end
		ctx.release()
		ctx.debuffs = {}
		ctx.pull()
		if slot.state ~= "dark" then fail(scenario, "Stoneform lit with nothing on the dwarf") end
		-- One at a time, read as the fight reads it.
		local cases = {
			{ { { dispelName = "Disease", expirationTime = Mock.now + 10 } }, "lit", "a disease" },
			{ { { dispelName = "Curse", expirationTime = Mock.now + 10 } }, "dark", "a curse" },
			{ { { dispelName = "Magic", expirationTime = Mock.now + 10 } }, "dark", "a magic debuff" },
			{ { { expirationTime = Mock.now + 10 } }, "dark", "a debuff of no kind" },
			{ { { dispelName = "Poison", expirationTime = Mock.now + 1 } }, "dark", "a poison about to run out" },
			{ { { dispelName = "Poison", expirationTime = 0 } }, "dark", "a poison with no timer" },
			{ { Mock.secretOf("table") }, "dark", "a debuff the game withholds" },
			{ { { dispelName = Mock.SECRET, expirationTime = Mock.now + 10 } }, "dark", "a debuff whose kind is withheld" },
			{ { Mock.secretOf("table"), { dispelName = "Poison", expirationTime = Mock.now + 10 } }, "lit",
				"a plain poison after a withheld debuff" },
		}
		for _, case in ipairs(cases) do
			ctx.debuffs = case[1]
			local got, why = ctx.judge(STONE)
			if got ~= case[2] then
				fail(scenario, ("Stoneform was %s for %s, not %s (%s)"):format(tostring(got), case[3], case[2], tostring(why)))
			end
		end
		-- Withheld is never read as nothing: the check-up says it was hidden.
		ctx.debuffs = { Mock.secretOf("table") }
		local _, why = ctx.judge(STONE)
		if not tostring(why):find("hidden", 1, true) then fail(scenario, "a withheld debuff reads as none: " .. tostring(why)) end
		-- A read the game refuses (Forever in a fight, GitHub issue 85) is dark, not an error.
		ctx.refuse = true
		local got = ctx.judge(STONE)
		ctx.refuse = nil
		if got ~= "dark" then fail(scenario, "a refused read of your debuffs left Stoneform " .. tostring(got)) end
		ctx.release()
	end)
end

do
	local scenario = "racials: retail's Stoneform lights for a bleed, the others' do not read one"
	for _, flavour in ipairs({ "camelot", "mainline" }) do
		run(scenario, "Dwarf", { [20594] = true }, function(ns, ctx)
			ctx.on(STONE)
			ctx.debuffs = { { dispelName = "Bleed", expirationTime = Mock.now + 10 } }
			ctx.pull()
			local got, why = ctx.judge(STONE)
			local want = flavour == "mainline" and "lit" or "dark"
			if got ~= want then
				fail(scenario, ("a bleed left %s's Stoneform %s, not %s (%s)"):format(flavour, tostring(got), want, tostring(why)))
			end
			ctx.release()
		end, flavour)
	end
end

do
	local scenario = "racials: a gnome rooted sees Escape Artist"
	run(scenario, "Gnome", { [20589] = true }, function(ns, ctx)
		if not Expected(ctx)[ESCAPE] then return end
		local root = next(ns.IMPAIRING or {})
		if not root then fail(scenario, "this client's list of slowing and rooting spells is empty") return end
		ctx.on(ESCAPE)
		ctx.debuffs = { { spellId = 999999999 }, { spellId = root } }
		ctx.pull()
		local slot = ctx.slot(ESCAPE)
		if not slot then fail(scenario, "no card for Escape Artist") return end
		if slot.state ~= "lit" then fail(scenario, "a rooted gnome left Escape Artist " .. tostring(slot.state) .. ": " .. tostring(slot.why)) end
		local macro = ns.Moments:Button(slot.row.slot):GetAttribute("macrotext1") or ""
		if not macro:find("/cast Escape Artist", 1, true) then fail(scenario, "the card does not cast Escape Artist: |" .. macro .. "|") end
		ctx.release()
		ctx.debuffs = { { spellId = 999999999 } }
		ctx.pull()
		if slot.state ~= "dark" then fail(scenario, "Escape Artist lit with no slow or root on the gnome") end
		ctx.debuffs = { Mock.secretOf("table") }
		if ctx.judge(ESCAPE) ~= "dark" then fail(scenario, "a withheld debuff lit Escape Artist") end
		ctx.refuse = true
		if ctx.judge(ESCAPE) ~= "dark" then fail(scenario, "a refused read of your debuffs lit Escape Artist") end
		ctx.refuse = nil
		-- Your own debuffs, not your target's.
		ctx.debuffs = {}
		if ctx.judge(ESCAPE) ~= "dark" then fail(scenario, "Escape Artist lit with nothing on the gnome") end
		ctx.release()
	end)
end

do
	local scenario = "racials: a non-dwarf never has the switch"
	-- Even where the game would answer yes to the spell: the race decides.
	run(scenario, "Gnome", { [20594] = true }, function(ns, ctx)
		if ctx.entry(STONE) then fail(scenario, "a gnome is offered Stoneform") end
		local option = H.findOption(ns.optionsTable, "momentRacial_stoneform")
		if option and not option.hidden() then fail(scenario, "a gnome sees a switch for Stoneform") end
	end)
	run(scenario, "Dwarf", {}, function(ns, ctx)
		if ctx.entry(STONE) then fail(scenario, "a dwarf who does not know Stoneform is offered it") end
	end)
	run(scenario, "Human", { [20589] = true, [28880] = true }, function(ns, ctx)
		if ctx.entry(ESCAPE) or ctx.entry(NAARU) then fail(scenario, "a human is offered another race's racial") end
	end)
end

do
	local scenario = "racials: Will to Survive breaks a stun on Forever and retail, any loss of control on Mists"
	for _, flavour in ipairs(FLAVOURS) do
		local id = (EXPECT[flavour][WILL] or {})[1]
		local known = HUMAN_BREAKS[flavour] and { [id] = true } or { [20600] = true }
		run(scenario, "Human", known, function(ns, ctx)
			if not HUMAN_BREAKS[flavour] then
				if ctx.entry(WILL) then fail(scenario, flavour .. "'s human is offered a break it does not have") end
				return
			end
			if not ctx.entry(WILL) then fail(scenario, flavour .. "'s human is not offered Will to Survive") return end
			ctx.on(WILL)
			ctx.pull()
			local slot = ctx.slot(WILL)
			if not slot then fail(scenario, flavour .. ": no card") return end
			if slot.state ~= "dark" then fail(scenario, flavour .. ": lit at the pull with nothing on you") end
			local feared = flavour == "mists" and "lit" or "dark"
			local cases = {
				{ { { locType = "STUN" } }, "lit", "a plain stun" },
				{ { { locType = "STUN_MECHANIC" } }, "lit", "a stun by mechanic" },
				{ { { locType = "FEAR" } }, feared, "a plain fear" },
				{ { { locType = "SILENCE" } }, "dark", "a silence" },
				{ nil, "dark", "nothing" },
			}
			for _, case in ipairs(cases) do
				Mock.lossOfControl = case[1]
				local got, why = ctx.judge(WILL)
				if got ~= case[2] then
					fail(scenario, ("%s: Will to Survive was %s for %s, not %s (%s)"):format(flavour, tostring(got), case[3],
						case[2], tostring(why)))
				end
			end
			Mock.lossOfControl = nil
			ctx.release()
		end, flavour)
	end
end

do
	local scenario = "racials: Gift of the Naaru lights at your health line, cast on you"
	for _, flavour in ipairs(FLAVOURS) do
		run(scenario, "Draenei", { [28880] = true }, function(ns, ctx)
			if not EXPECT[flavour][NAARU] then
				if ctx.entry(NAARU) then fail(scenario, flavour .. " offers Gift of the Naaru, which it has not") end
				return
			end
			if not ctx.entry(NAARU) then fail(scenario, flavour .. ": a draenei warrior is not offered Gift of the Naaru") return end
			ctx.on(NAARU)
			ctx.hp = 10
			ctx.pull()
			local slot = ctx.slot(NAARU)
			if not slot then fail(scenario, flavour .. ": no card") return end
			if slot.state ~= "lit" then fail(scenario, flavour .. ": low health left it " .. tostring(slot.state) .. ": " .. tostring(slot.why)) end
			local macro = ns.Moments:Button(slot.row.slot):GetAttribute("macrotext1") or ""
			if not (macro:find("Gift of the Naaru", 1, true) and (macro:find("[@player]", 1, true)
				or macro:find("/targetlasttarget", 1, true))) then
				fail(scenario, flavour .. ": the card does not cast it on you: |" .. macro .. "|")
			end
			ctx.release()
			ctx.hp = 90
			ctx.pull()
			if slot.state ~= "dark" then fail(scenario, flavour .. ": lit at full health") end
			ctx.release()
		end, flavour)
	end
	-- One id a class on Mists and retail: the mage's is on the list too.
	for _, flavour in ipairs({ "mists", "mainline" }) do
		run(scenario, "Draenei", { [59548] = true }, function(ns, ctx)
			if not ctx.entry(NAARU) then fail(scenario, flavour .. ": a draenei who knows the mage's Gift is not offered it") end
		end, flavour)
	end
end

do
	local scenario = "racials: a debuff landing in a fight lights the card"
	run(scenario, "Dwarf", { [20594] = true }, function(ns, ctx)
		if not Expected(ctx)[STONE] then return end
		ctx.on(STONE)
		ctx.pull()
		local slot = ctx.slot(STONE)
		if not slot then fail(scenario, "no card for Stoneform") return end
		if slot.state ~= "dark" then fail(scenario, "lit at the pull with nothing on you") end
		ctx.debuffs = { { dispelName = "Poison", expirationTime = Mock.now + 10 } }
		if not Mock.deliver(ns.Moments:Frame(), "UNIT_AURA", "player") then
			fail(scenario, "the fight does not listen for your own debuffs")
		end
		Mock.advance(0.2)
		Mock.runTimers(0)
		if slot.state ~= "lit" then fail(scenario, "a poison landing in the fight left Stoneform " .. tostring(slot.state)) end
		ctx.release()
	end)
end

do
	local scenario = "racials: each card says what it saw"
	local cases = {
		{ "Dwarf", { [20594] = true }, STONE, "a poison, disease or bleed is on you", function(ctx)
			ctx.debuffs = { { dispelName = "Poison", expirationTime = Mock.now + 10 } }
		end },
		{ "Gnome", { [20589] = true }, ESCAPE, "you are slowed or rooted", function(ctx, ns)
			ctx.debuffs = { { spellId = next(ns.IMPAIRING or {}) } }
		end },
		{ "Human", { [1259718] = true, [59752] = true }, WILL, "you are stunned", function()
			Mock.lossOfControl = { { locType = "STUN" } }
		end, "camelot" },
		{ "Human", { [59752] = true }, WILL, "you have lost control", function()
			Mock.lossOfControl = { { locType = "FEAR" } }
		end, "mists" },
	}
	for _, case in ipairs(cases) do
		run(scenario, case[1], case[2], function(ns, ctx)
			if not Expected(ctx)[case[3]] then return end
			ctx.on(case[3])
			case[5](ctx, ns)
			ctx.pull()
			local slot = ctx.slot(case[3])
			if not slot then fail(scenario, "no card for " .. case[3]) return end
			if slot.state ~= "lit" then
				fail(scenario, case[3] .. " is " .. tostring(slot.state) .. ": " .. tostring(slot.why))
			elseif ns.MomentCard.Reason(slot) ~= case[4] then
				fail(scenario, ("%s's card says %q, not %q"):format(case[3], ns.MomentCard.Reason(slot), case[4]))
			end
			Mock.lossOfControl = nil
			ctx.release()
		end, case[6])
	end
end

do
	local scenario = "racials: the switches sit under Other actions on the In a fight page, a heal's too"
	local function sits(ns, path)
		local count = 0
		for _, section in ipairs(ns.WindowLayout.pages.combat.sections) do
			for _, item in ipairs(section.items or {}) do
				if (type(item) == "table" and item[1] or item) == path then
					count = count + 1
					if section.key ~= "combat.other" then fail(scenario, path .. " is in " .. tostring(section.key)) end
				end
			end
		end
		if count ~= 1 then fail(scenario, "the switch is placed " .. count .. " times") end
		if ns.WindowUI.PageOf(path) ~= "combat" then fail(scenario, "the switch is not on the In a fight page") end
	end
	run(scenario, "Dwarf", { [20594] = true }, function(ns, ctx)
		if Expected(ctx)[STONE] then sits(ns, "appearance.momentRacial_stoneform") end
	end)
	run(scenario, "Draenei", { [28880] = true }, function(ns) sits(ns, "appearance.momentRacial_naaru") end, "tbc")
end

-- ------------------------------------------------------------ Read Leyline
-- A skyborne's own (CurseForge: "Could the skyborne leyline ability popup appear
-- when you're at half mana or thereabouts"), on its own share of mana.
local function Skyborne(scenario, class, body)
	run(scenario, "Skyborne", { [1259705] = true }, function(ns, ctx)
		if not Expected(ctx)[LEY] then return end
		body(ns, ctx)
	end, nil, class)
end

do
	local scenario = "racials: a skyborne mage sees Read Leyline under half mana, not over it"
	Skyborne(scenario, "MAGE", function(ns, ctx)
		if not ctx.entry(LEY) then fail(scenario, "a skyborne who knows Read Leyline is not offered it") return end
		-- The shared line stays at its own 20: it is not what decides here.
		if ns.db.profile.moments.mana ~= 20 then fail(scenario, "SKIPPED -- the shared mana line is not 20") return end
		ctx.mp = 45
		ctx.pull()
		if ns.Moments:Button(ctx.entry(LEY).row.slot) then fail(scenario, "a card was made while it is off") end
		ctx.release()
		ctx.on(LEY)
		ctx.pull()
		local slot = ctx.slot(LEY)
		if not slot then fail(scenario, "no card for Read Leyline") return end
		if slot.state ~= "lit" then fail(scenario, "at 45% mana it is " .. tostring(slot.state) .. ": " .. tostring(slot.why)) end
		local macro = ns.Moments:Button(slot.row.slot):GetAttribute("macrotext1") or ""
		if not macro:find("/cast Read Leyline", 1, true) then fail(scenario, "the card does not cast it: |" .. macro .. "|") end
		if macro:find("/stopcasting", 1, true) then fail(scenario, "the card throws away the cast under way: |" .. macro .. "|") end
		ctx.release()
		ctx.mp = 55
		ctx.pull()
		if slot.state ~= "dark" then fail(scenario, "at 55% mana it is " .. tostring(slot.state)) end
		ctx.release()
	end)
end

do
	local scenario = "racials: Read Leyline's share of mana is the one picked on the Combat page"
	Skyborne(scenario, "DRUID", function(ns, ctx)
		local path = "appearance.momentRacial_leylineMana"
		local option = H.findOption(ns.optionsTable, "momentRacial_leylineMana")
		if not option then fail(scenario, "Read Leyline has no mana line on the page") return end
		if not option.hidden() then fail(scenario, "the choice shows while Read Leyline is off") end
		ctx.on(LEY)
		if option.hidden() then fail(scenario, "the choice is hidden while Read Leyline is on") end
		if option.get() ~= "50" then fail(scenario, "a new profile's choice is " .. tostring(option.get())) end
		if not (option.values["50"] and option.values["75"]) then fail(scenario, "half or three quarters is not among the choices") end
		if not tostring(option.name()):find("Read Leyline", 1, true) then fail(scenario, "the choice does not name the action: " .. tostring(option.name())) end
		option.set(nil, "75")
		if option.get() ~= "75" then fail(scenario, "after 75% the choice reads " .. tostring(option.get())) end
		if ns.db.profile.moments.manaBy[LEY] ~= 75 then fail(scenario, "75% was kept as " .. tostring(ns.db.profile.moments.manaBy[LEY])) end
		ctx.mp = 70
		ctx.pull()
		local slot = ctx.slot(LEY)
		if not slot then fail(scenario, "no card for Read Leyline") return end
		if slot.state ~= "lit" then fail(scenario, "at 70% mana, on a line of 75, it is " .. tostring(slot.state) .. ": " .. tostring(slot.why)) end
		ctx.release()
		-- The shared line is for actions that read it: this druid has none.
		local shared = H.findOption(ns.optionsTable, "combatActionResource")
		if ns.Moments.Has("evocation") then
			fail(scenario, "SKIPPED -- a druid with Evocation")
		elseif shared and not shared.hidden() then
			fail(scenario, "the shared mana line shows with nothing to read it")
		end
		local placed = false
		for _, section in ipairs(ns.WindowLayout.pages.combat.sections) do
			if section.key == "combat.thresholds" then
				for _, item in ipairs(section.items) do
					if (type(item) == "table" and item[1] or item) == path then placed = true end
				end
			end
		end
		if not placed then fail(scenario, "the choice is not under When an action is needed") end
		local listed = false
		for _, key in ipairs(ns.OptionsPage.RESET.combat or {}) do if key == "moments.manaBy" then listed = true end end
		if not listed then fail(scenario, "Reset this page on Combat keeps the mana line") end
	end)
end

do
	local scenario = "racials: with your mana hidden, Read Leyline's share goes to the game's own read"
	Skyborne(scenario, "MAGE", function(ns, ctx)
		local asked
		rawset(_G, "UnitPower", function() return Mock.SECRET end)
		rawset(_G, "UnitPowerMax", function() return Mock.SECRET end)
		rawset(_G, "C_CurveUtil", { CreateCurve = function()
			local curve = { points = {} }
			function curve:SetType() end
			function curve:AddPoint(x, y) self.points[#self.points + 1] = { x, y } end
			return curve
		end })
		rawset(_G, "UnitPowerPercent", function(unit, power, _, curve)
			asked = { unit = unit, power = power, curve = curve }
			return Mock.SECRET
		end)
		rawset(_G, "Enum", setmetatable({ LuaCurveType = { Linear = 0 } }, { __index = rawget(_G, "Enum") }))
		ns.Sense.Probe(CreateFrame("Frame"))
		ctx.on(LEY)
		local slot = { row = ctx.entry(LEY).row }
		local answer = ns.Sense.lowmana(slot)
		if answer ~= "game" then fail(scenario, "a hidden mana answered " .. tostring(answer)) return end
		if not (asked and asked.unit == "player" and asked.power == 0) then fail(scenario, "it did not ask for your mana") return end
		local edge = asked.curve.points[3]
		if not (edge and math.abs(edge[1] / ns.Sense.scale - 0.5) < 0.0001 and edge[2] == 0) then
			fail(scenario, "the curve's edge is at " .. tostring(edge and edge[1]) .. ", not half")
		end
	end)
end

do
	local scenario = "racials: a skyborne warrior or rogue, with no mana, has no switch for Read Leyline"
	for _, class in ipairs({ "WARRIOR", "ROGUE" }) do
		Skyborne(scenario, class, function(ns, ctx)
			if ctx.entry(LEY) then fail(scenario, class .. " is offered Read Leyline") end
			local option = H.findOption(ns.optionsTable, "momentRacial_leyline")
			if option and not option.hidden() then fail(scenario, class .. " sees a switch for Read Leyline") end
		end)
	end
end

-- `stop` (MomentsData.lua): the press fires at once, a cast under way or not, for an
-- ability cast on yourself as for any other -- but never for one with a cast time of its
-- own (Burning Crusade's Gift of the Naaru: SpellCastTimes 1500), whose second press
-- would stop the first.
do
	local scenario = "racials: Gift of the Naaru stops a cast under way before it goes out, never its own"
	for _, case in ipairs({ { "mists", 0 }, { "mainline", 0 }, { "tbc", 1500 } }) do
		local flavour, ms = case[1], case[2]
		run(scenario, "Draenei", { [28880] = true }, function(ns, ctx)
			if not ctx.entry(NAARU) then fail(scenario, "SKIPPED -- " .. flavour .. " offers no Gift of the Naaru") return end
			local real = C_Spell
			rawset(_G, "C_Spell", setmetatable({
				GetSpellInfo = function(id) return { name = "x", spellID = id, castTime = id == 28880 and ms or 0 } end,
			}, { __index = real }))
			ns.ForgetCastTimes()
			ns.db.profile.moments[NAARU] = true
			ns.Moments:Refresh()
			local macro = ns.Moments:Button(ctx.entry(NAARU).row.slot):GetAttribute("macrotext1") or ""
			local stops = macro:find("/stopcasting", 1, true) ~= nil
			if stops ~= (ms == 0) then fail(scenario, flavour .. ": the macro is |" .. macro .. "|") end
			if not macro:find("/cast", 1, true) then fail(scenario, flavour .. ": it casts nothing: |" .. macro .. "|") end
			rawset(_G, "C_Spell", real)
		end, flavour)
	end
end
