-- The third pass's "own" package: the core, your own buffs and the tables
-- (December 2026). Every name starts "third-own:" so that a mutation in
-- tests/mutations/third-own.py can name exactly one.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- ------------------------------------------------------ modules and profiles
do
	-- One character's folders at the game's own level: what is on, and a press.
	local function folders(states)
		return {
			GetAddOnEnableState = function(folder) return states[folder] or 0 end,
			EnableAddOn = function(folder) states[folder] = 2 end,
			DisableAddOn = function(folder) states[folder] = 0 end,
		}
	end
	local function away(scenario, other, check)
		Mock.reset()
		Mock.class = "MAGE"
		local states = { Manners_MyBuffs = 0, Manners_Services = 0, Manners_Combat = 0 }
		local realDB, realC = rawget(_G, "MannersDB"), rawget(_G, "C_AddOns")
		Mock.sv.profile = { optionalModulesMigrated = true, optionalCombatMigrated = true,
			optionalModulesMigratedCharacters = { ["Alice - Mockrealm"] = true },
			optionalCombatMigratedCharacters = { ["Alice - Mockrealm"] = true } }
		Mock.playerName = { "Alice", "Mockrealm" }
		Mock.sv.profiles = { Raid = other }
		rawset(_G, "MannersDB", { profiles = Mock.sv.profiles })
		rawset(_G, "C_AddOns", folders(states))
		local ns = load(scenario, true)
		if ns then
			drive(scenario, ns)
			ns.db.keys = { char = "Alice - Mockrealm" }
			ns.db.GetCurrentProfile = function() return Mock.sv.profileName or "Default" end
			ns.db:SetProfile("Raid")
			check(states, ns)
		end
		rawset(_G, "MannersDB", realDB)
		rawset(_G, "C_AddOns", realC)
		Mock.reset()
	end

	local kept = "third-own: a profile another character carried over leaves this one's modules as they are"
	away(kept, {
		optionalModulesMigrated = true, optionalCombatMigrated = true,
		optionalModulesMigratedCharacters = { ["Ann - Mockrealm"] = true },
		optionalCombatMigratedCharacters = { ["Ann - Mockrealm"] = true },
		sources = { self = true, asked = true, courtesyRefresh = true },
		prompt = { breakFree = true },
	}, function(states, ns)
		for folder, state in pairs(states) do
			if state ~= 0 then fail(kept, folder .. " was switched back on by a change of profile") end
		end
		-- Noted all the same: the next login on this profile must not do it either.
		local done = ns.db.profile.optionalModulesMigratedCharacters or {}
		if done["Alice - Mockrealm"] ~= true then fail(kept, "the character was not noted on the profile") end
	end)

	local old = "third-own: a profile from before the modules is still carried over when it is switched to"
	away(old, {
		sources = { self = true, asked = true, courtesyRefresh = true },
		prompt = { breakFree = true },
	}, function(states)
		for folder, state in pairs(states) do
			if state ~= 2 then fail(old, folder .. " stayed off for a profile that used it") end
		end
	end)
end

-- --------------------------------------------------------- the first login
do
	-- A new player's login in the client's order: the module chooser's window a
	-- second in, the greeting at two.
	local function login(scenario, setup)
		Mock.reset()
		Mock.sv = {}
		Mock.class = "MAGE"
		if setup then setup() end
		local ns = load(scenario)
		if not ns then return nil end
		drive(scenario, ns)
		ns.KeyNudge = nil
		-- Settings made before the first setup came: the options open, as they did.
		ns.db.global.setupSeen = true
		Mock.frameEvent("PLAYER_ENTERING_WORLD", true, false)
		Mock.printed = {}
		H.withEmptyPrompt(function() Mock.runTimers(1) Mock.runTimers(1) end)
		return ns, table.concat(Mock.printed, "\n")
	end

	local function lines(text)
		return select(2, text:gsub("\n", "\n")) + 1
	end

	local short = "third-own: the first login says two lines while the window it opened is over the prompt"
	local ns, said = login(short)
	if ns and not ns.OptionsOpen() then
		fail(short, "SKIPPED -- the chooser's window did not open")
	elseif ns then
		if lines(said) ~= 2 or not said:find("one click buffs them back", 1, true)
			or not said:find("Close the window to see where the prompt will be", 1, true) then
			fail(short, "it said: " .. said)
		end
		-- And the second line is true: the sample waits behind the window, for as long
		-- as it is open, and is there once it is shut.
		Mock.advance(300)
		H.withEmptyPrompt(function() ns.addon:Tick() end)
		ns.CloseOptions()
		Mock.advance(10)
		H.withEmptyPrompt(function() ns.addon:Tick() end)
		if not (ns.Prompt:InTest() and ns.Prompt:GetButton():IsShown()) then
			fail(short, "nothing stands where the prompt will be once the window is shut")
		end
		-- It goes by itself, and nobody asked for it: not a word.
		Mock.printed = {}
		Mock.advance(20)
		H.withEmptyPrompt(function() ns.addon:Tick() end)
		if ns.Prompt:InTest() then fail(short, "the sample never went") end
		if #Mock.printed > 0 then
			fail(short, "the end of a sample nobody asked for was said: " .. table.concat(Mock.printed, " | "))
		end
	end

	-- The whole of it is one command away, and the command's own preview says when
	-- it starts and stops.
	local full = "third-own: /manners welcome still tells the whole of it"
	ns = login(full)
	if ns then
		Mock.printed = {}
		H.withEmptyPrompt(function() ns.addon:HandleSlash("welcome") end)
		said = table.concat(Mock.printed, "\n")
		if not (said:find("/manners macro", 1, true) and said:find("pretend name", 1, true)) then
			fail(full, "it said: " .. said)
		end
		ns.CloseOptions()
		Mock.printed = {}
		H.withEmptyPrompt(function() ns.addon:HandleSlash("test") end)
		if not table.concat(Mock.printed, "\n"):find("preview off", 1, true) then
			fail(full, "/manners test put the sample away without a word")
		end
		Mock.printed = {}
		H.withEmptyPrompt(function() ns.addon:HandleSlash("test") end)
		if not table.concat(Mock.printed, "\n"):find("preview on", 1, true) then
			fail(full, "/manners test did not say what it put up")
		end
		ns.Prompt:ExitTest(nil, true)
	end

	-- The login after it: the one line it always was, and the greeting no more.
	local later = "third-own: the login line is back on the login after the greeting"
	ns = login(later, function() Mock.sv.char = { welcomed = true } end)
	if ns then
		said = table.concat(Mock.printed, "\n")
		if not said:find("watching for buffs", 1, true) or said:find("one click buffs", 1, true) then
			fail(later, "it said: " .. said)
		end
	end

	-- A character with nothing learned: what is missing, as a sentence.
	local none = "third-own: a character with nothing learned is told so in a sentence"
	ns = login(none, function()
		Mock.class = "PRIEST"
		Mock.knownSpells = {}
		Mock.sv.char = { welcomed = true }
	end)
	if ns then
		said = table.concat(Mock.printed, "\n")
		if not said:find("waiting until you learn |cffffd100Power Word: Fortitude|r from your class trainer.", 1, true) then
			fail(none, "it said: " .. said)
		end
	end
	Mock.reset()
end

-- --------------------------------------------- the words beside the buttons
do
	local scenario = "third-own: the words beside a fight button grow with it, and a name keeps to its own button"
	Mock.reset()
	Mock.class = "PALADIN"
	Mock.knownSpells = { [4987] = true, [1152] = true }
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		local p = ns.db.profile.prompt
		local function sized(scale)
			p.scale = scale
			ns.db.profile.sources.cures, p.cureFight, p.cureFightPeople = true, true, true
			ns.Guard("probe", ns.ProbeCapabilities)
			ns.CureFight:Refresh()
			return ns.CureFight:Button(), Mock.namedFrames.MannersCureWho1_2
		end
		local button, person = sized(1)
		if not (button and person) then
			fail(scenario, "SKIPPED -- no cure button, or none for the party")
		else
			for _, one in ipairs({ button, person }) do
				for _, text in ipairs(one.words or {}) do
					if (text._textScale or 1) ~= 1 then fail(scenario, "the usual size has its words at " .. text._textScale) end
				end
			end
			-- Cut at its button's edges: the next button stands four points on.
			local name = person.words and person.words[1]
			local left, right
			for _, at in ipairs(name and name.points or {}) do
				if at[2] == person and at[1] == "BOTTOMLEFT" then left = at[4] end
				if at[2] == person and at[1] == "BOTTOMRIGHT" then right = at[4] end
			end
			if not (left and right and left >= -2 and right <= 2) or name._wordWrap ~= false then
				fail(scenario, "a long name runs over the button beside it")
			end
			button, person = sized(2)
			for what, one in pairs({ ["the cure button"] = button, ["a party member's button"] = person }) do
				if one:GetWidth() ~= 60 then fail(scenario, "SKIPPED -- " .. what .. " is " .. tostring(one:GetWidth())) end
				if #(one.words or {}) == 0 then fail(scenario, what .. " has no words") end
				for _, text in ipairs(one.words or {}) do
					if text._textScale ~= 2 then
						fail(scenario, ("%s at twice the size has its words at %s"):format(what, tostring(text._textScale)))
					end
				end
			end
		end
	end
	Mock.reset()

	local own = "third-own: the consumables button's name grows with it"
	ns = load(own)
	if ns then
		drive(own, ns)
		ns.db.profile.sources.self = true
		ns.db.profile.ownBuffs.apart = true
		ns.Supplies:Refresh()
		local button = ns.Supplies:Button()
		if not button then
			fail(own, "SKIPPED -- no consumables button")
		else
			if (button.caption._textScale or 1) ~= 1 then fail(own, "at the usual size it is not as it was") end
			ns.db.profile.supplies.size = 72
			ns.Supplies:Refresh()
			if button.caption._textScale ~= 1.5 then
				fail(own, "at half as big again its name is at " .. tostring(button.caption._textScale))
			end
		end
	end
	Mock.reset()
end

-- ------------------------------------------ the outline of what is dragged
do
	-- As the client has it once a drag has taken a handle's anchors away: one
	-- point left, and no size but its own.
	local function outline(scenario, what, handle, frame)
		if not handle then fail(scenario, "SKIPPED -- no handle over " .. what) return end
		handle.GetCenter = function() return 500, 300 end
		frame.GetCenter = handle.GetCenter
		handle:GetScript("OnDragStart")(handle)
		local w, h = handle._width, handle._height
		if #handle.points ~= 1 then
			fail(scenario, "SKIPPED -- " .. what .. " is not being dragged")
		elseif w ~= frame:GetWidth() or h ~= frame:GetHeight() or not w or w <= 0 then
			fail(scenario, ("%s is dragged with an outline of %s x %s, not %s x %s"):format(what, tostring(w), tostring(h),
				tostring(frame:GetWidth()), tostring(frame:GetHeight())))
		end
		handle:GetScript("OnDragStop")(handle)
	end
	local scenario = "third-own: what is dragged keeps its outline for the whole drag"
	Mock.reset()
	Mock.class = "PRIEST"
	Mock.screenWidth, Mock.screenHeight = 2000, 800
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		local A = ns.Achievements
		ns.db.profile.sources.self, ns.db.profile.ownBuffs.apart = true, true
		A.Database().notification = "banner"
		A.ShowStrip(true)
		ns.PromptMove.Begin()
		outline(scenario, "the consumables button", ns.Supplies:Handle(), ns.Supplies:Button())
		-- Its size changed with the move still up: the outline is the button's all the same.
		ns.db.profile.supplies.size = 80
		ns.Supplies:Refresh()
		local wide, high = ns.Supplies:Handle():GetSize()
		if ns.Supplies:Button():GetWidth() ~= 80 then
			fail(scenario, "SKIPPED -- the consumables button did not grow")
		elseif wide ~= 80 or high ~= 80 then
			fail(scenario, ("the consumables button grew to 80 in an outline of %s x %s"):format(tostring(wide), tostring(high)))
		end
		outline(scenario, "the achievement banner", A.BannerPlace.Handle(), A.BannerPlace.frame())
		local strip = A.StripPlace.frame()
		outline(scenario, "the pinned goals", A.StripPlace.Handle(), strip)
		-- A goal pinned meanwhile: the outline goes round it as well.
		local before = strip:GetHeight()
		local pins = 0
		for _, def in ipairs(A.NextUp(A.State(), 3)) do
			if not A.IsPinned(A.State(), def) then A.TogglePin(def) pins = pins + 1 end
		end
		A.PaintStrip()
		if pins < 2 or strip:GetHeight() <= before then
			fail(scenario, "SKIPPED -- the pinned goals did not grow")
		elseif A.StripPlace.Handle()._height ~= strip:GetHeight() then
			fail(scenario, "the pinned goals grew out of their outline")
		end
		ns.PromptMove.Finish()
	end
	rawset(_G, "GetCursorPosition", nil)
	Mock.reset()
end

-- ---------------------------------------------- the key a removed control left
do
	local scenario = "third-own: a key still bound to the old combat prompt says so once"
	local function login(bound, char, silent)
		Mock.reset()
		Mock.class = "PRIEST"
		if char then Mock.sv.char = char end
		local ns = load(scenario)
		if not ns then return nil end
		drive(scenario, ns)
		ns.KeyNudge = nil
		ns.db.profile.moduleWelcome1125 = true
		ns.db.profile.silentChat = silent == true
		if bound then Mock.bindings[bound] = "CLICK MannersMoment:LeftButton" end
		Mock.printed = {}
		Mock.frameEvent("PLAYER_ENTERING_WORLD", true, false)
		Mock.runTimers(15)
		local line
		for _, text in ipairs(Mock.printed) do
			if tostring(text):find("combat cards' key", 1, true) then line = text end
		end
		return line, ns.db.char, bound and Mock.bindings[bound]
	end
	local line, char, still = login("BUTTON4")
	if char then
		if not line then
			fail(scenario, "nothing was said about a key that does nothing")
		elseif not (line:find("BUTTON4", 1, true) and line:find("In a fight, my key casts", 1, true)) then
			fail(scenario, "it names neither the key nor the setting: " .. line)
		end
		if still ~= "CLICK MannersMoment:LeftButton" then fail(scenario, "the player's binding was changed") end
		if login("BUTTON4", char) then fail(scenario, "said again on the next login") end
		if login(nil) then fail(scenario, "said to somebody with no such key") end
		local quiet, kept = login("BUTTON4", nil, true)
		if quiet or (kept.hints and kept.hints.momentKey) then
			fail(scenario, "with all messages hidden it was said, or counted as said")
		end
	end
	Mock.reset()
end

-- ------------------------------ a buff another folder adds, after the core is up
do
	-- As the game loads them: the core reads and repairs the file, then Services
	-- adds the imp's Fire Shield to a warlock's list.
	local function warlock(scenario, buff)
		Mock.reset()
		Mock.class = "WARLOCK"
		buff.optIn = buff.optIn or { fireshield = true }
		Mock.sv.profile = { sources = { asked = true }, buff = buff }
		local ns = load(scenario, true)
		if not ns then return nil end
		drive(scenario, ns)
		if not H.loadModule(scenario, "Modules/Services/Manners_Services.toc") then return nil end
		return ns
	end
	local function walk(ns)
		local out = {}
		for _, buff in ipairs(ns.WalkBuffs()) do out[#out + 1] = buff.key end
		return table.concat(out, " ")
	end

	local late = "third-own: Fire Shield joins a warlock's own buff order as it is switched on"
	local ns = warlock(late, { optIn = {}, order = { WARLOCK = { "detectgroup", "breath" } } })
	if ns then
		if walk(ns) ~= "detectgroup breath" then
			fail(late, "SKIPPED -- the order read " .. walk(ns))
		else
			ns.Courtesy.SetFireShield(true)
			if walk(ns) ~= "detectgroup breath fireshield" then fail(late, "switched on, the walk is " .. walk(ns)) end
			ns.Courtesy.SetFireShield(false)
			if walk(ns) ~= "detectgroup breath" then fail(late, "switched off again, the walk is " .. walk(ns)) end
		end
	end

	local kept = "third-own: Fire Shield's place in the order and a pin on it outlive a login"
	ns = warlock(kept, { choice = "fireshield", order = { WARLOCK = { "breath", "fireshield", "detectgroup" } } })
	if ns then
		if walk(ns) ~= "breath fireshield detectgroup" then fail(kept, "after a login the walk is " .. walk(ns)) end
		if ns.db.profile.buff.choice ~= "fireshield" then
			fail(kept, "after a login Buff to offer is " .. tostring(ns.db.profile.buff.choice))
		end
		-- A step up is kept as a step is.
		ns.MoveBuff("fireshield", -1)
		if walk(ns) ~= "fireshield breath detectgroup" then fail(kept, "moved up, the walk is " .. walk(ns)) end
		-- Nonsense still goes, and a pin no class has ever had.
		ns.db.profile.buff.choice = "nonsense"
		ns.ClampSettings()
		if ns.db.profile.buff.choice ~= "auto" then fail(kept, "a pin nobody has is kept") end
	end
	Mock.reset()
end

-- ------------------------------------- a damaged list, repaired as its folder loads
do
	-- The core reads the file before Manners: My Buffs is there to repair its part.
	local scenario = "third-own: a damaged list of your own spells is repaired at the login"
	Mock.reset()
	Mock.class = "PRIEST"
	Mock.sv.char = { ownSpells = { "junk", { id = "x" }, { id = 6346, name = "Fear Ward", seen = true }, 5 } }
	local ns = load(scenario, true)
	if ns then
		drive(scenario, ns)
		if H.loadModule(scenario, "Modules/MyBuffs/Manners_MyBuffs.toc") then
			local list = ns.db.char.ownSpells
			if #list ~= 1 or type(list[1]) ~= "table" or list[1].id ~= 6346 or list[1].seen ~= true then
				fail(scenario, ("%d entries are left, the first %s"):format(#list, tostring(list[1])))
			end
			for _, e in ipairs(ns.errors or {}) do
				fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err))
			end
		end
	end
	Mock.reset()
end

-- ---------------------------------------------------- what a switch holds back
for _, case in ipairs({ { "camelot", true }, { "vanilla", false } }) do
	local scenario = "third-own: a switch over your consumables names Magical Awareness where there is one: " .. case[1]
	Mock.reset()
	Mock.setFlavour(case[1])
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		for _, name in ipairs({ "ownDungeons", "ownItemsLast" }) do
			local control = H.findOption(ns.optionsTable, name)
			local text = control and (type(control.desc) == "function" and control.desc() or control.desc) or ""
			local family = ns.FindOwnFamily("awareness")
			local named = family and tostring(text):find(ns.OwnFamilyLabel(family) .. " is held back with your consumables too.", 1, true) or nil
			if (family ~= nil) ~= case[2] or (named ~= nil) ~= case[2] then
				fail(scenario, name .. " says: " .. tostring(text))
			end
		end
	end
	Mock.reset()
end

-- ------------------------------------------------- buffs nobody can read
-- Somebody who buffed you and walked off, on a client that hides nothing and on one
-- that does: no reading, and not the game's doing. The tooltip gives no such reason.
for _, client in ipairs({ "vanilla", "camelot" }) do
	local scenario = "third-own: a favour from somebody out of sight is not put down to the game hiding their buffs: " .. client
	Mock.reset()
	Mock.setFlavour(client)
	Mock.class = "MAGE"
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		Mock.advance(60)
		ns.Guard("probe", ns.ProbeCapabilities)
		ns.db.profile.filters.whenBuffed = "skip"
		ns.db.profile.prompt.tooltip = "full"
		H.owe(ns, "Vann Locke")
		local offered
		for _, entry in ipairs(ns.BuildQueue()) do
			if entry.name == "Vann Locke" then offered = entry end
		end
		if not offered then
			fail(scenario, "SKIPPED -- the favour was not offered")
		else
			ns.Prompt:ApplyTarget(offered)
			Mock.tooltip = {}
			local button = ns.Prompt:GetButton()
			button.scripts.OnEnter(button)
			local said = table.concat(Mock.tooltip, "\n")
			if said:find("game is hiding", 1, true) or not said:find("Manners cannot see their buffs right now", 1, true) then
				fail(scenario, "the tooltip says: " .. said)
			end
		end
		wipe(ns.owed)
	end
	Mock.reset()
end

-- ------------------------------------------- the saved file's diagnostic trails
do
	local scenario = "third-own: another character's trail goes a week after its last line"
	Mock.reset()
	local day = 86400
	local function trail(daysAgo) return { { at = time() - daysAgo * day - 60, kind = "press", text = "a line" } } end
	-- The mock's database has no file of its own, so it is given one as AceDB keeps it.
	local sv = { char = {
		["Old - Realm"] = { trail = trail(8), welcomed = true },
		["New - Realm"] = { trail = trail(6) },
		["Odd - Realm"] = { trail = { "junk" } },
		["Me - Realm"] = { trail = trail(30) },
		["None - Realm"] = "junk",
	} }
	local realDB = LibStub("AceDB-3.0")
	local realNew = realDB.New
	realDB.New = function(...)
		local db = realNew(...)
		db.sv = db.sv or {}
		db.sv.char, db.keys = sv.char, { char = "Me - Realm" }
		return db
	end
	local ns = load(scenario)
	if ns then
		drive(scenario, ns)
		if sv.char["Old - Realm"].trail then fail(scenario, "a trail eight days old is kept") end
		if sv.char["Old - Realm"].welcomed ~= true then fail(scenario, "more than the trail went") end
		if not sv.char["New - Realm"].trail then fail(scenario, "a trail six days old is gone") end
		if sv.char["Odd - Realm"].trail then fail(scenario, "a trail nobody can date is kept") end
		if not sv.char["Me - Realm"].trail then fail(scenario, "this character's own trail is gone") end
		for _, e in ipairs(ns.errors or {}) do fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err)) end
	end
	realDB.New = realNew
	Mock.reset()
end

-- ------------------------------------------------- a quiet scan and the items left off
do
	-- Food, flasks, elixirs, pets and scrolls are off as shipped: a scan of somebody
	-- standing alone does not go through the hundreds of them. Core.lua's own calls
	-- are counted, a number that is the same on every machine.
	local scenario = "third-own: a quiet scan does not walk the consumables that are off"
	Mock.reset()
	Mock.setFlavour("mists")
	Mock.class = "MAGE"
	local ns = load(scenario)
	if ns then
		local calls, walked = 0, 0
		H.withEmptyPrompt(function()
			drive(scenario, ns)
			for _, family in ipairs(ns.GetOwnFamilies("MAGE") or {}) do
				if family.bagged then walked = walked + #family.spells end
			end
			for _ = 1, 5 do Mock.advance(0.4) ns.addon:Tick() end
			Mock.advance(0.4)
			debug.sethook(function()
				local info = debug.getinfo(2, "S")
				if info and tostring(info.source):find("Core.lua", 1, true) then calls = calls + 1 end
			end, "c")
			ns.addon:Tick()
			debug.sethook()
		end)
		if walked < 300 then fail(scenario, "SKIPPED -- only " .. walked .. " items to walk") end
		if calls > 600 then
			fail(scenario, ("%d calls in Core.lua for one quiet scan, with %d items switched off"):format(calls, walked))
		end
		-- And what is there is still found: switched on, the first one the bags hold.
		local family = ns.FindOwnFamily("food")
		local item = family and family.spells[3].item
		local realItem = rawget(_G, "C_Item")
		rawset(_G, "C_Item", setmetatable({ GetItemCount = function(id) return id == item and 2 or 0 end },
			{ __index = realItem or {} }))
		ns.db.profile.sources.self = true
		local function food()
			ns.ForgetScrolls()
			for _, one in ipairs(ns.KnownOwnFamilies()) do if one == family then return true end end
			return false
		end
		if food() then fail(scenario, "food switched off is one of your families") end
		ns.db.profile.ownBuffs.pick.food = "auto"
		if not food() then fail(scenario, "food switched on and in the bags is not one of your families") end
		rawset(_G, "C_Item", realItem)
	end
	Mock.reset()
end
