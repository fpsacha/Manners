-- The options window for tools/render_options.py, and the addon loaded to draw
-- it; and a demo window built here, for proving the drawing and the checks.
--
-- A page is the addon on the mock client, opened the way /manners opens it
-- (ns.OpenOptions) and put into a state through the addon's own entry points:
-- a fight starting, the prompt unlocked, a snooze, every fold open, the reset
-- asked for, a search typed. Nothing here paints the window -- the renderer
-- draws what the frames were told -- so a picture is of the addon, not of this
-- file.
--
-- The demo is the one exception, and is only ever drawn as the demo. It builds
-- a window of every kind of frame the options window may use (Frame, Button,
-- EditBox, Slider and ScrollFrame, font objects, colour textures, gradients,
-- art, the close X) the way the window builds itself, so the renderer and its
-- checks can be proved on something whose right answer is known. "kinds" must
-- pass every check; "faults" plants one fault for each, tagged [a1], [b1] and
-- so on in its text, and the checks must find exactly those.

-- `dir` holds the mock and the recorder, `addonDir` the addon drawn. `measure`
-- and `wrap` are the renderer's own, so what the addon is told about its text
-- is what the picture shows.
local dir, addonDir, locale, class, measure, wrap = ...
addonDir = addonDir or dir
if locale == "" or locale == "enUS" then locale = nil end
if class == "" then class = nil end

dofile(dir .. "/tests/mockapi.lua")
dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

-- The player's own portrait: a gnome's.
function _G.SetPortraitTexture(texture, unit)
	texture:SetTexture("Interface\\CharacterFrame\\TemporaryPortrait-" .. (unit == "pet" and "Pet" or "Male-Gnome"))
end

-- What the client has and the mock does without: the classes' colours and names, the short
-- minutes, and, with MANNERS_GAME_ART, each spell's own icon (tools/game_art.py).
_G.RAID_CLASS_COLORS = {
	WARRIOR = { r = 0.78, g = 0.61, b = 0.43 }, PALADIN = { r = 0.96, g = 0.55, b = 0.73 }, HUNTER = { r = 0.67, g = 0.83, b = 0.45 },
	ROGUE = { r = 1, g = 0.96, b = 0.41 }, PRIEST = { r = 1, g = 1, b = 1 }, SHAMAN = { r = 0, g = 0.44, b = 0.87 },
	MAGE = { r = 0.25, g = 0.78, b = 0.92 }, WARLOCK = { r = 0.53, g = 0.53, b = 0.93 }, DRUID = { r = 1, g = 0.49, b = 0.04 },
}
for _, c in pairs(_G.RAID_CLASS_COLORS) do c.colorStr = ("ff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255) end
_G.CLASS_ICON_TCOORDS = _G.CLASS_ICON_TCOORDS or {
	WARRIOR = { 0, 0.25, 0, 0.25 }, MAGE = { 0.25, 0.5, 0, 0.25 }, ROGUE = { 0.5, 0.75, 0, 0.25 }, DRUID = { 0.75, 1, 0, 0.25 },
	HUNTER = { 0, 0.25, 0.25, 0.5 }, SHAMAN = { 0.25, 0.5, 0.25, 0.5 }, PRIEST = { 0.5, 0.75, 0.25, 0.5 },
	WARLOCK = { 0.75, 1, 0.25, 0.5 }, PALADIN = { 0, 0.25, 0.5, 0.75 },
}
_G.LOCALIZED_CLASS_NAMES_MALE = { PRIEST = "Priest", DRUID = "Druid", WARRIOR = "Warrior", SHAMAN = "Shaman", WARLOCK = "Warlock" }
_G.MINUTE_ONELETTER_ABBR = _G.MINUTE_ONELETTER_ABBR or "%d m"
local spellIcons = {}
do
	local art = os.getenv("MANNERS_GAME_ART")
	local list = art and io.open(art .. "/spells.txt")
	for line in list and list:lines() or function() end do
		local spell, icon = line:match("^(%d+) (%d+)$")
		if spell then spellIcons[tonumber(spell)] = tonumber(icon) end
	end
	if list then list:close() end
end

local R = {}
local FILES = dofile(dir .. "/tests/addonfiles.lua")(addonDir)

-- `s` with what Python cannot read as UTF-8 turned into U+FFFD, one for each
-- broken character as Python counts them (the start of a character and the
-- continuation bytes it did get), and whether there was any.
local function mendUtf8(s)
	local out, i, n, bad = {}, 1, #s, false
	while i <= n do
		local c = s:byte(i)
		local len, lo, hi = 0, 0x80, 0xBF
		if c < 0x80 then
			len = 1
		elseif c >= 0xC2 and c <= 0xDF then
			len = 2
		elseif c >= 0xE0 and c <= 0xEF then
			len = 3
			if c == 0xE0 then lo = 0xA0 elseif c == 0xED then hi = 0x9F end
		elseif c >= 0xF0 and c <= 0xF4 then
			len = 4
			if c == 0xF0 then lo = 0x90 elseif c == 0xF4 then hi = 0x8F end
		end
		-- How many bytes from i make a whole character, or a broken start.
		local got = len > 0 and 1 or 0
		while got > 0 and got < len and i + got <= n do
			local d = s:byte(i + got)
			if d < (got == 1 and lo or 0x80) or d > (got == 1 and hi or 0xBF) then break end
			got = got + 1
		end
		if len > 0 and got == len then
			out[#out + 1] = s:sub(i, i + len - 1)
		else
			out[#out + 1] = "\239\191\189"
			bad = true
		end
		i = i + math.max(got, 1)
	end
	return table.concat(out), bad
end

-- The renderer's measure and wrap, handed text it can read: Python stops at
-- the first byte that is not UTF-8, and a page with one is still to be drawn
-- (R.scrub names it).
local function readable(fn)
	return function(text, ...)
		if type(text) == "string" and text:find("[\128-\255]") then text = mendUtf8(text) end
		return fn(text, ...)
	end
end

-- 1280 x 720 at UI scale 1, the screen the window is sized for.
local SCREEN = { width = 1365, height = 768 }
-- Sidebar order, used when the layout cannot be asked.
R.PAGES = { "general", "who", "people", "when", "quiet", "click", "appearance", "self", "combat", "services", "pet", "achievements", "profiles", "diagnostics" }

-- AceDBOptions' Profiles controls as the library builds them (its English
-- words, its orders, its handler methods), over the mock's database. The
-- mock's own stand-in builds only the opening paragraph, which would draw
-- Profiles without the controls a player sees on it.
local function profileOptions()
	local lib = LibStub("AceDBOptions-3.0")
	lib.GetOptionsTable = function(_, db)
		local function current() return Mock.sv.profileName or "Default" end
		-- The sidebar's second line under Profiles is the profile's name.
		db.GetCurrentProfile = db.GetCurrentProfile or function() return current() end
		-- Who this character is in AceDB's record of who uses what, as the
		-- mock writes it, so Profiles' overview says "this character".
		db.keys = db.keys or { char = Mock.character .. " - Mockrealm" }
		-- The saved file whole, as the library's own `sv` is: the profiles
		-- beside who uses which, for the page's Rename and Duplicate.
		if db.sv and db.sv.profileKeys == Mock.sv.profileKeys then db.sv = Mock.sv end
		-- The names, for the page's own dropdowns (AutoProfile.lua).
		db.GetProfiles = db.GetProfiles or function(_, out)
			out = out or {}
			local seen = { [current()] = true }
			out[#out + 1] = current()
			for name in pairs(Mock.sv.profiles or {}) do
				if not seen[name] then out[#out + 1] = name end
			end
			return out, #out
		end
		local H = { db = db }
		function H.GetCurrentProfile() return current() end
		function H.SetProfile(_, _, name) db:SetProfile(name) end
		function H.ListProfiles(_, info)
			local out = { Default = "Default" }
			for name in pairs(Mock.sv.profiles or {}) do out[name] = name end
			out[current()] = current()
			if info.arg == "nocurrent" then out[current()] = nil end
			return out
		end
		function H.HasNoProfiles(self, info) return next(self:ListProfiles(info)) == nil end
		function H.CopyProfile() end
		function H.DeleteProfile() end
		function H.Reset() end
		local gold, close = NORMAL_FONT_COLOR_CODE or "|cffffd200", FONT_COLOR_CODE_CLOSE or "|r"
		return { type = "group", name = "Profiles", handler = H, args = {
			desc = { order = 1, type = "description",
				name = "You can change the active database profile, so you can have different settings for every character.\n" },
			descreset = { order = 9, type = "description",
				name = "Reset the current profile back to its default values, in case your configuration is broken, or you simply want to start over." },
			reset = { order = 10, type = "execute", name = "Reset Profile", desc = "Reset the current profile to the default", func = "Reset" },
			current = { order = 11, type = "description",
				name = function(info) return "Current Profile: " .. gold .. info.handler:GetCurrentProfile() .. close end },
			choosedesc = { order = 20, type = "description",
				name = "\nYou can either create a new profile by entering a name in the editbox, or choose one of the already existing profiles." },
			new = { order = 30, type = "input", name = "New", desc = "Create a new empty profile.", get = false,
				set = "SetProfile", usage = "Profile names cannot be longer than 50 characters.",
				validate = function(_, text) return #text > 0 and #text <= 50 and not text:find("^ +$") end },
			choose = { order = 40, type = "select", name = "Existing Profiles", desc = "Select one of your currently available profiles.",
				get = "GetCurrentProfile", set = "SetProfile", values = "ListProfiles", arg = "common" },
			copydesc = { order = 50, type = "description",
				name = "\nCopy the settings from one existing profile into the currently active profile." },
			copyfrom = { order = 60, type = "select", name = "Copy From", desc = "Copy the settings from one existing profile into the currently active profile.",
				get = false, set = "CopyProfile", values = "ListProfiles", disabled = "HasNoProfiles", arg = "nocurrent" },
			deldesc = { order = 70, type = "description",
				name = "\nDelete existing and unused profiles from the database to save space, and cleanup the SavedVariables file." },
			delete = { order = 80, type = "select", name = "Delete a Profile", desc = "Deletes a profile from the database.",
				get = false, set = "DeleteProfile", values = "ListProfiles", disabled = "HasNoProfiles", arg = "nocurrent",
				confirm = true, confirmText = "Are you sure you want to delete the selected profile?" },
		} }
	end
end

local function fresh()
	Mock.reset()
	if next(spellIcons) then
		local spells = {}
		for name, value in pairs(_G.C_Spell) do spells[name] = value end
		spells.GetSpellTexture = function(id) return spellIcons[id] or 135932 end
		rawset(_G, "C_Spell", spells)
	end
	Mock.screenHeight = SCREEN.height
	FT.uninstall()
	FT.install()
	FT.measure, FT.wrap, FT.screen = readable(measure), readable(wrap), SCREEN
	-- In the function lists of all five clients (Ketho's BlizzardInterfaceResources):
	-- without it Pets was drawn empty for every class but the hunter. No pet out.
	rawset(_G, "C_PetJournal", { GetSummonedPetGUID = function() end, GetNumPets = function() return 0, 0 end })
	profileOptions()
end

local function load()
	fresh()
	-- After the reset, which puts the client back to an English mage, and
	-- before the files load: Locales/Init.lua reads the language once.
	Mock.locale = locale
	Mock.class = class or "MAGE"
	local ns = {}
	for _, file in ipairs(FILES) do
		local chunk, err = loadfile(addonDir .. "/" .. file)
		if not chunk then error("load " .. file .. ": " .. tostring(err)) end
		chunk("Manners", ns)
	end
	local moduleTocs = {
		"Modules/Combat/Manners_Combat.toc",
		"Modules/Achievements/Manners_Achievements.toc",
		"Modules/Pets/Manners_Pets.toc",
		"Modules/MyBuffs/Manners_MyBuffs.toc",
		"Modules/Services/Manners_Services.toc",
	}
	for _, toc in ipairs(moduleTocs) do
		local moduleFiles = dofile(dir .. "/tests/addonfiles.lua")(addonDir, toc)
		for _, file in ipairs(moduleFiles) do
			local chunk, err = loadfile(addonDir .. "/" .. file)
			if not chunk then error("load " .. file .. ": " .. tostring(err)) end
			chunk()
		end
	end
	return ns
end

-- What each class has learned, as tests/scenarios/window-classes.lua gives it
-- for its class table: its buffs by key (every rank) and spell ids, and the
-- buffs of its own that table lists under Myself (Inner Fire 588; Devotion Aura
-- 465 and Righteous Fury 25780; Trueshot Aura 19506). The mock client on its
-- own knows Arcane Intellect and nothing else, which would draw every other
-- class as a character that has learned nothing yet. `tracking` is what the
-- minimap's tracking list holds (Core.lua reads tracking from it, not from
-- the spellbook): Track Beasts for the hunter.
local KNOWS = {
	MAGE = { known = { 1459, 168, 2139, 543, 11958 } },
	-- Shadowform (15473) too, which only a priest with the talent has.
	PRIEST = { buffs = { "fortitude", "spirit", "shadow" }, known = { 588, 15473 } },
	PALADIN = { buffs = { "wisdom", "might", "kings", "beacon" }, known = { 465, 25780 } },
	WARRIOR = { buffs = { "battleshout" } },
	-- Symbiosis on Mists; Moonkin Form (24858) everywhere it is a form.
	DRUID = { buffs = { "motw", "thorns", "symbiosis" }, known = { 24858 } },
	HUNTER = { known = { 13165, 13163, 19506 }, tracking = { 1494 } },
	-- Lightning and Water Shield, Earth Shield, and the weapon imbues
	-- (Windfury, Earthliving, Flametongue, Frostbrand, Rockbiter).
	SHAMAN = { buffs = { "earthshieldtank" }, known = { 324, 52127, 974, 8232, 51730, 8024, 8033, 8017 } },
}
local mockKnown, mockPlayerSpell = IsSpellKnown, IsPlayerSpell

local function know(ns)
	IsSpellKnown, IsPlayerSpell = mockKnown, mockPlayerSpell
	rawset(_G, "C_Minimap", nil)
	local spec = KNOWS[Mock.class]
	if not spec then return end
	local set = {}
	for _, id in ipairs(spec.known or {}) do set[id] = true end
	for _, key in ipairs(spec.buffs or {}) do
		local buff = ns.FindBuff and ns.FindBuff(Mock.class, key)
		for _, id in ipairs(buff and buff.ranks or {}) do set[id] = true end
	end
	local tracking = spec.tracking or {}
	for _, id in ipairs(tracking) do set[id] = true end
	IsSpellKnown = function(id) return set[id] == true end
	IsPlayerSpell = IsSpellKnown
	if #tracking > 0 then
		rawset(_G, "C_Minimap", {
			GetNumTrackingTypes = function() return #tracking end,
			GetTrackingInfo = function(i) return { spellID = tracking[i], active = false } end,
		})
	end
end

-- The client's clock as the header shows a snooze's end: hours and minutes.
-- The mock's date() answers "12:00:00" whatever it is asked, which would draw
-- the German header wider than the game does.
local mockDate = date
date = function(format, ...)
	if format == "%H:%M" then return "12:00" end
	if format == "%H" then return "20" end
	-- The days the Achievements page writes, which the mock answers noon for too.
	if format == "%Y-%m-%d" then return os.date("!%Y-%m-%d", math.floor((...) or time())) end
	return mockDate(format, ...)
end

local function boot(ns)
	know(ns)
	-- The game's own key bindings page, which Home's Open key bindings
	-- opens (Setup.CanOpenBindings): there on this client generation.
	rawset(_G, "Settings", rawget(_G, "Settings") or {})
	Settings.OpenToCategory = Settings.OpenToCategory or function() end
	Settings.KEYBINDINGS_CATEGORY_ID = Settings.KEYBINDINGS_CATEGORY_ID or 1
	ns.addon:OnInitialize()
	ns.addon:OnEnable()
	ns.addon:PLAYER_ENTERING_WORLD()
	Mock.runTimers(3)
	Mock.advance(60)
end

-- The pages in sidebar order, from the layout when this tree has one.
function R.pages()
	local ns = load()
	local out, layout = {}, ns.WindowLayout
	for _, group in ipairs(layout and layout.groups or {}) do
		for _, id in ipairs(group) do out[#out + 1] = id end
	end
	if #out == 0 then out = R.PAGES end
	return out
end

-- ------------------------------------------------------------------ finding things

local function walk(frame, visit)
	visit(frame)
	for _, child in ipairs(frame._children or {}) do walk(child, visit) end
end

local function shown(r)
	return FT.visible(r) and r._shown ~= false
end

-- The text a frame shows, from its first font string.
local function labelOf(frame)
	for _, child in ipairs(frame._children or {}) do
		if child._kind == "FontString" and child._text then return tostring(child._text) end
	end
end

-- Fallback for older windows with the search box in the sidebar.
local function searchBox(win)
	if type(win.search) == "table" and win.search._kind == "EditBox" then return win.search end
	local wlo = FT.span(win, "x")
	local best, bestTop
	walk(win, function(r)
		if r._kind ~= "EditBox" or not shown(r) then return end
		local lo = FT.span(r, "x")
		local _, top = FT.span(r, "y")
		if lo and wlo and lo < wlo + 170 and (not bestTop or top > bestTop) then best, bestTop = r, top end
	end)
	return best
end

local function buttonLabelled(win, label)
	local found
	walk(win, function(r)
		if not found and r._kind == "Button" and shown(r) and labelOf(r) == label then found = r end
	end)
	return found
end

-- The client runs every shown frame's OnUpdate each frame, and the mock runs
-- none: a second of them, twenty to the second, with the clock and the timers
-- moving, so a fade the window drives itself has run its course.
local function frames(win, seconds)
	for _ = 1, math.floor(seconds * 20 + 0.5) do
		Mock.advance(0.05)
		walk(win, function(f)
			local fn = f._kind ~= "Texture" and f._kind ~= "FontString" and f.scripts and f.scripts.OnUpdate
			if fn and shown(f) then fn(f, 0.05) end
		end)
		Mock.runTimers()
	end
	FT.settle()
end

-- ------------------------------------------------------------------ states

-- States set before the window opens, and states acted out once it is open.
local BEFORE, AFTER = {}, {}
-- Handed out, so a caller can add states of its own to them (tools/make-
-- screenshots.py puts the spell icons a picture wants in front of the mock's).
R.BEFORE, R.AFTER = BEFORE, AFTER

-- The look chosen: `look KEY` (Look's own settings follow it).
function BEFORE.look(ns, _, key)
	ns.db.profile.prompt.style = key
end

-- Home with something on it: `home WHAT`, a list of words with commas between. "owed" somebody on
-- the prompt who buffed you and two behind them, "key" a key set, "off", "snoozed", "fight", "long"
-- the longest the lines get, "none" an empty ledger, "record" the Achievements' too, "noface" a client that
-- draws no character, "nobody" on the prompt, "bare" Achievements off, "thanks" two settings changed, "nudge" a key waited for, "practised" a new player's press, "old" entries
-- from before faces were kept.
local HOME_LEDGER = {
	{ "Wren", "HUNTER", "Troll", 3, 20043, 1460, "returned", 100000 }, { "Tomas", "ROGUE", "Scourge", 2, nil, 1460, "given", 95000 },
	{ "Mira", "WARLOCK", "Orc", 3, 132, 1460, "returned", 3700 }, { "Elowen", "DRUID", "Tauren", 3, 1126, 1460, "returned", 1300 },
	{ "Anna", "PRIEST", "Scourge", 3, 1243, nil, "owed", 10 },
}
function BEFORE.home(ns, _, what)
	local on = {}
	for word in tostring(what):gmatch("%a+") do on[word] = true end
	R.home = on
	-- (The character is drawn as a figure of the renderer's own.)
	if on.noface then Mock.modelLoads = false end
	Mock.hour = 20
	ns.db.global.window = { previewShown = true, open = {}, w = ns.db.global.window and ns.db.global.window.w, h = ns.db.global.window and ns.db.global.window.h }
	local now, entries = time(), {}
	if not on.none then
		for _, e in ipairs(HOME_LEDGER) do
			local given = e[7] == "given"
			entries[#entries + 1] = { kind = given and "given" or "received", name = e[1], class = e[2], race = not on.old and e[3] or nil,
				sex = not on.old and e[4] or nil, spells = not given and { on.long and 23028 or e[5] } or nil, spell = given and e[6] or nil, to = "stranger",
				state = not given and e[7] or nil, at = now - e[8], gave = not given and e[6] or nil, times = 1 }
		end
		ns.db.char.ledger = { entries = entries, totals = { received = 260, returned = 212, letGo = 0, group = 148, strangers = 97 } }
		ns.owed = ns.owed or {}
		ns.owed.Anna = { at = GetTime() }
	end
	if on.record then BEFORE.record(ns, nil, "0.25") end
	if on.key then Mock.bindings = Mock.bindings or {} Mock.bindings.F = "CLICK MannersPrompt:LeftButton" end
	if on.off then ns.db.profile.enabled = false end
	if on.snoozed then ns.StartSnooze(30) end
	if on.owed or on.fight then
		local buff = ns.ResolveBuff(true)
		local anna = { name = "Anna", short = "Anna", class = "PRIEST", reason = "owed", buff = buff }
		ns.Prompt.Showing = function() return anna end
		ns.Prompt.InTest = function() return false end
		ns.Prompt.state.pickedFrom = { anna, { name = "Mort", reason = "self", class = "MAGE", buff = buff }, { name = "Wren", class = "HUNTER", reason = "nearby", buff = buff } }
	end
	if on.nobody or on.off or on.snoozed then
		ns.Prompt.Showing = function() return nil end
		ns.Prompt.state.pickedFrom = nil
	end
	if on.bare then
		local real = ns.ModuleActive
		ns.ModuleActive = function(id) return id ~= "achievements" and real(id) end
	end
	if on.thanks then ns.db.profile.prompt.thankEmote, ns.db.profile.silentChat = true, true end
	if on.practised or on.asking then ns.db.profile.firstRun = "pending" else ns.db.profile.firstRun = "answered" end
end

function AFTER.home(ns)
	local on, UI = R.home, ns.WindowUI
	if on.fight then Mock.inCombat = true end
	if on.nudge then ns.WindowWidgets.WaitForKey(UI.RowFor("general.promptNow").key) end
	if on.practised then UI.RowFor("general.promptNow").press:Click() end
	UI.Refresh()
end

-- Earlier art on: the cards of the looks that have one wear its picture.
function BEFORE.earlier(ns)
	ns.db.profile.prompt.classicArt = true
end

-- The Achievements record of somebody who has played a while: `record SHARE`, 0
-- to 1, is about how much of everything there is they have done. The counts are
-- set, the goals they reach found in them, and the days dealt out over the last
-- weeks.
function BEFORE.record(ns, _, arg)
	local A = assert(ns.Achievements, "this tree has no achievements")
	local share = math.max(0, math.min(1, tonumber(arg) or 0.4))
	local st, now, DAY = A.State(), time(), 86400
	-- The client's months, which the mock has not.
	for _, name in ipairs({ "January", "February", "March", "April", "May", "June", "July", "August", "September",
		"October", "November", "December" }) do
		rawset(_G, "FULLDATE_MONTH_" .. name:upper(), name)
	end
	A.Arrange()
	local reached = {}
	for i, def in ipairs(A.DEFS) do
		if def.applies and def.metric ~= "medals" then
			-- Uneven, as a record is: some far along, some not begun.
			local own = share * (0.35 + 1.3 * ((i * 37) % 100) / 100)
			local top = def.goals[#def.goals]
			local value = def.hidden and (own > 0.62 and top or 0) or math.floor(top * own * own + own * 1.6)
			st.metrics[def.metric] = math.max(st.metrics[def.metric] or 0, value)
		end
	end
	for _, def in ipairs(A.DEFS) do
		local tier = 0
		for i, goal in ipairs(def.goals) do
			if def.applies and (st.metrics[def.metric] or 0) >= goal then tier = i end
		end
		if tier > 0 then
			st.earned[def.id], st.whenTier[def.id] = tier, {}
			for i = 1, tier do reached[#reached + 1] = { def = def, tier = i } end
		end
	end
	table.sort(reached, function(a, b)
		if a.tier ~= b.tier then return a.tier < b.tier end
		return (a.def.order * 29) % 53 < (b.def.order * 29) % 53
	end)
	local rank = 1
	for i, one in ipairs(reached) do
		local at = now - math.floor((#reached - i) * 1.7) * DAY - 3600
		st.whenTier[one.def.id][one.tier], st.when[one.def.id] = at, at
		st.log[#st.log + 1] = { at = at, id = one.def.id, tier = one.tier }
		local step = math.floor(A.Standing(st).rank * i / #reached)
		if step > rank then
			rank = step
			st.log[#st.log + 1] = { at = at, rank = rank }
		end
	end
	-- The last week's counts, the best days, and people returned to.
	for i, stat in ipairs(A.STATS) do
		local all = st.metrics[stat[1]] or 0
		if all > 0 and not ({ classes = 1, people = 1, givers = 1, widest = 1, serviceKinds = 1, activeDays = 1,
			bestStreak = 1, bestWeeks = 1, zones = 1, differentDaily = 1 })[stat[1]] then
			local day = A.Day(now - (i % 5) * DAY)
			st.week[day] = st.week[day] or {}
			st.week[day][stat[1]] = math.ceil(all / 14)
			st.best[stat[1]] = { n = math.ceil(all / 9), day = day }
		end
	end
	for i, name in ipairs({ "Bellamy Ashdown", "Tamsin Oakheart", "Orrin Vale", "Maribel Frostwhisper", "Edda Stone", "Corwin Hale" }) do
		if share > i / 12 then
			st.personDays[name] = { n = math.max(2, math.floor(26 * share / i)), last = A.Day(now - i * DAY) }
		end
	end
	local thisWeek = math.floor((now / DAY + 3) / 7)
	st.weeks, st.seen = { last = thisWeek, run = math.floor(9 * share) }, now - 5 * DAY
	-- Weeks kept: most of last season's, some of this one's; this week's three, uneven.
	for i = 1, math.floor(26 * share) do
		if i % 4 ~= 0 then st.weeksKept[thisWeek - i] = true end
	end
	A.Week(st)
	for i, id in ipairs(st.thisWeek.ids or {}) do
		st.thisWeek.seen[id] = {}
		for n = 1, i == 1 and 12 or i do st.thisWeek.seen[id]["Friend " .. n] = 1 end
	end
	-- Two more characters of the account, for All characters.
	local function copy(class, who, part, rank, points)
		local other = A.Fresh()
		other.class, other.who, other.bestRank, other.points = class, who, rank, points
		other.lastDay = A.Day(now - rank * 3 * DAY)
		for id, tier in pairs(st.earned) do
			if #id % part == 0 then other.earned[id] = tier + 1 end
		end
		for i = 1, points do other.people["Friend " .. i] = true end
		A.Database().characters[who .. ":" .. class] = other
	end
	copy("PRIEST", "Tamsin Oakheart-Mockrealm", 2, 9, 1480)
	copy("WARRIOR", "Orrin Vale-Mockrealm", 5, 4, 265)
end

-- Two of the optional modules just switched off, the reload still to come.
function AFTER.modulesoff(ns)
	local off = {}
	rawset(_G, "C_AddOns", setmetatable({
		GetAddOnEnableState = function(folder) return off[folder] and 0 or 2 end,
		DisableAddOn = function(folder) off[folder] = true end,
	}, { __index = _G.C_AddOns }))
	_G.MannersAPI:SetModuleEnabled("combat", false)
	_G.MannersAPI:SetModuleEnabled("pets", false)
	ns.WindowUI.Refresh()
end

-- The notice's banner over the window, a second in: `banner small`, `large`, or
-- `rank` for a new rank's.
function AFTER.banner(ns, _, size)
	local A = ns.Achievements
	A.Database().notification, A.Database().banner.size = "banner", size
	if size == "rank" then A.AnnounceRank(9) else A.Announce(A.BY_ID.returns, 2) end
	Mock.runTimers(0)
	local frame = A.BannerPlace.frame()
	for _ = 1, 12 do frame:GetScript("OnUpdate")(frame, 0.1) end
end

-- The pinned goals on screen, over the window's middle.
function AFTER.strip(ns)
	local A = ns.Achievements
	for _, id in ipairs({ "returns", "raid", "echo" }) do A.TogglePin(A.BY_ID[id]) end
	local at = A.Database().strip
	at.point, at.relPoint, at.x, at.y = "CENTER", "CENTER", 0, 0
	A.ShowStrip(true)
	A.StripPlace.frame():SetFrameStrata("TOOLTIP")
end

-- What the Achievements board shows: `pick FIELD=VALUE`, as its chips, its
-- boxes and its stars set it; `pin=ID` is the star on that card.
function BEFORE.pick(ns, _, arg)
	local field, value = tostring(arg):match("^(%l+)=(.*)$")
	assert(field, "pick needs FIELD=VALUE")
	local A = ns.Achievements
	if field == "pin" then
		A.TogglePin(assert(A.BY_ID[value], "no achievement " .. value))
	else
		A.SetView(field, (field == "others" or field == "account") or value)
	end
end

-- One of the look picker's tabs chosen, as a click on it: `tab KEY` (mine,
-- all, minimal, classic, themed, class).
function AFTER.tab(ns, _, key, notes)
	local row = ns.WindowUI.RowFor("appearance.style")
	local b = row and row.tabs and row.tabs[key]
	assert(b and b:IsShown(), "no tab " .. tostring(key) .. " over the looks")
	b:GetScript("OnClick")(b, "LeftButton", false)
	notes[#notes + 1] = "tab: " .. tostring(key) .. " chosen"
end

-- What can stand over the Fight page or on it: `fight all` (every action on), `one` (the first
-- alone, and the class has no other), `none` (nothing learned), `limit` (the panel of the first
-- tile with a limit), `frames` (the frames to choose from), `picked` (a card clicked), `free`
-- (moved to a place of its own), `news` (an older profile's first look).
-- A name of its own for every action: the mock has one for all it does not know, and an
-- action with the name of another is not offered twice.
local HAND_NAMES = { icebarrier = "Ice Barrier", coldsnap = "Cold Snap", blink = "Blink", managem = "Mana Gem",
	evocation = "Evocation", manashield = "Mana Shield", iceblock = "Ice Block", slowfall = "Slow Fall", fireward = "Fire Ward",
	frostward = "Frost Ward", counterspell = "Counterspell", dispel = "Dispel Magic", purge = "Purge", shieldslam = "Shield Slam" }
local function nameActions(ns)
	local names, real = {}, ns.SpellNameFor
	for _, row in ipairs(ns.MOMENTS and ns.MOMENTS[ns.caps.class] or {}) do
		local name = HAND_NAMES[row.key]
		local tail = row.key:match("^combat%-[%a_]+%-(.+)$")
		if tail then name = tail:gsub("%-", " "):gsub("(%a)(%a*)", function(a, b) return a:upper() .. b end) end
		for _, id in ipairs(name and row.ranks or {}) do names[id] = name end
		for _, id in ipairs(name and row.makes or {}) do names[id] = name end
	end
	ns.SpellNameFor = function(id) return names[id] or real(id) end
end
function BEFORE.fight(ns, _, which)
	nameActions(ns)
	ns.ProbeCapabilities()
	if which == "none" then IsSpellKnown, IsPlayerSpell = function() return false end, function() return false end
	elseif which == "one" then
		IsSpellKnown = function(id) return id == 2139 or id == 6552 end
		IsPlayerSpell = IsSpellKnown
	elseif which == "drawn" or which == "chosen" or which == "full" or which == "point" or which == "drag" or which == "join" or which == "tight" then
		IsSpellKnown = function(id) return which == "full" or id ~= 11958 and id ~= 27619 and id ~= 45438 end
		IsPlayerSpell = IsSpellKnown
	else return end
	ns.ProbeCapabilities()
end
function AFTER.fight(ns, _, which, notes)
	local UI, Page, m = ns.WindowUI, ns.Moments.Page, ns.db.profile.moments
	notes[#notes + 1] = "fight: " .. tostring(which)
	if which == "all" or which == "one" or which == "picked" then
		ns.Moments.Groups.Migrate(m)
		for _, entry in ipairs(ns.caps.moments and ns.caps.moments.list or {}) do m[entry.row.key] = true end
		ns.Moments:Refresh()
	elseif which == "free" then
		ns.Moments.Groups.Move(1, -260, 90)
	elseif which == "news" then
		m.row.news = true
	elseif which == "groups" or which == "group" then
		-- Cards round the screen, as a player who placed them by hand has them.
		local list = ns.caps.moments and ns.caps.moments.list or {}
		for i, entry in ipairs(list) do m[entry.row.key] = i <= 10 end
		ns.Moments:Refresh()
		local keys = ns.Moments.Groups.Keys()
		for i, at in ipairs({ { -420, 40 }, { 330, 60 }, { -260, -170 }, { 420, -60 } }) do
			local n = keys[i * 2] and ns.Moments.Groups.Pull(keys[i * 2], at[1], at[2])
			if n and keys[i * 2 + 7] then ns.Moments.Groups.Join(keys[i * 2 + 7], n, 2, i % 2 == 0) end
		end
		if which == "group" then ns.Moments.Groups.Choose(1) end
	elseif which == "drawn" or which == "chosen" or which == "full" or which == "point" or which == "drag" or which == "join" or which == "tight" then
		-- As the approved drawing has a mage: ten cards on, in five groups.
		ns.Moments.Groups.Migrate(m)
		local rows = {}
		for _, row in ipairs(ns.MOMENTS[ns.caps.class]) do rows[#rows + 1] = row.key end
		local function Key(tail)
			for _, key in ipairs(rows) do if key:gsub("%-", ""):find(tail .. "$") then return key end end
			return tail
		end
		for _, key in ipairs(rows) do m[key] = not (key:find("mana%-shield") or key:find("racial")) end
		m.groups = {
			{ x = 199, y = 78, keys = { "counterspell" } },
			{ x = -585, y = 168, upright = true, keys = { "coldsnap", "blink" } },
			{ x = 437, y = 81, upright = true, size = 37, keys = { "fireward", Key("icebarrier"), "frostward", Key("armor") } },
			{ x = -347, y = -140, upright = true, keys = { "evocation", "managem" } },
			{ x = 243, y = -220, keys = { "slowfall" } },
		}
		-- As the owner had them: two groups so near that their words have no room.
		if which == "tight" then m.groups[1].x, m.groups[1].y, m.groups[1].upright, m.groups[1].keys = 350, 85, true, { "counterspell", "slowfall" } m.groups[5] = nil end
		ns.Moments:Refresh()
		if which == "drawn" or which == "chosen" then ns.Moments.Groups.Choose(3) end
	elseif which == "off" then
		for i, entry in ipairs(ns.caps.moments and ns.caps.moments.list or {}) do m[entry.row.key] = i <= 5 end
		m.cardsOff = true
		ns.Moments:Refresh()
	elseif which == "start" then
		UI.Item("appearance.combatActionStart").def.func()
	end
	UI.Refresh()
	if which == "limit" then
		for _, tile in ipairs(UI.RowFor("appearance.combatActionStatus").shown) do
			if tile.box:IsShown() and not tile.later then return Page.OpenLimits(tile.box) end
		end
	elseif which == "more" or which == "group" then
		Page.OpenMore(UI.RowFor("appearance.combatActionPlace"))
	elseif which == "frames" then
		Page.OpenFrames(UI.RowFor("appearance.combatActionFrame").Frame.field)
	elseif which == "picked" then
		local st = UI.RowFor("appearance.combatActionPlace").stage
		st.cards[ns.Moments.Groups.Keys()[2]]:Click()
	elseif which == "point" or which == "drag" or which == "join" or which == "tight" then
		-- The pointer on the small screen: over the last group, or with it in the hand.
		local G, st = ns.Moments.Groups, UI.RowFor("appearance.combatActionPlace").stage
		local at = G.at[G.placed[#G.List()].keys[1]]
		local b = st.cards[G.placed[at.group].keys[1]]
		local x, y = 0, 0
		_G.GetCursorPosition = function()
			local s = st.frame:GetEffectiveScale()
			return (st.frame:GetLeft() + x) * s, (st.frame:GetTop() - y) * s
		end
		b:GetScript("OnEnter")(b)
		GameTooltip:Hide()
		if which == "point" or which == "tight" then return end
		local g, to = st.made[at.group], st.made[2]
		x, y = g.x, g.y
		b:GetScript("OnDragStart")(b)
		if which == "drag" then x, y = st.w / 2 + 2, g.y - 40 else x, y = to.x + to.r - 4, to.y end
		st.hand:GetScript("OnUpdate")(st.hand, 0.02)
	end
end

-- Five fight cards on, in a frame (`cards dragon`; `cards plain`: the gold edge).
function AFTER.cards(ns, _, key, notes)
	local m = ns.db.profile.moments
	ns.Moments.Groups.Migrate(m)
	for i, entry in ipairs(ns.caps.moments and ns.caps.moments.list or {}) do
		if i <= 5 then m[entry.row.key] = true end
	end
	ns.Moments:Refresh()
	m.row.frame = key
	ns.Moments.Place()
	ns.WindowUI.Refresh()
	notes[#notes + 1] = "cards: " .. tostring(key)
end

-- The pointer resting on a row: `hover PATH`; a tick-list opened over the page: `ticks PATH`.
function AFTER.hover(ns, _, path)
	local e = assert(ns.WindowUI.Reveal(path), "no row for " .. tostring(path))
	local on = e.row.hit or e.row.frame
	local over = on.IsMouseOver
	on.IsMouseOver, e.row.frame.IsMouseOver = function() return true end, function() return true end
	on:GetScript("OnEnter")(on)
	on.IsMouseOver = over
end
function AFTER.ticks(ns, _, path)
	local e = assert(ns.WindowUI.Reveal(path), "no row for " .. tostring(path))
	e.row.field:Click()
end

-- One of the small windows, drawn in the options window's place: `small bug`
-- (Report a bug as it opens), `made` (its report made, and Select all pressed),
-- `fight` (asked for in a fight), `links`, or `names` (the ledger's Copy names).
function AFTER.small(ns, _, which)
	ns.OptionsWindow:Hide()
	if which == "links" then
		ns.Links.Show()
		R.small = ns.Links.Window()
		R.small.boxes.discord.select:Click()
	elseif which == "names" then
		ns.LedgerCopy.Show("all")
		R.small = ns.LedgerCopy.Window()
	else
		assert(which == "bug" or which == "made" or which == "fight", "no small window " .. tostring(which))
		ns.BugReport.Show()
		R.small = ns.BugReport.Window()
		if which ~= "bug" then
			R.small.radios[1]:Click()
			R.small.words:SetText("the prompt stayed empty")
			Mock.inCombat = which == "fight"
			R.small.make:Click()
			if which == "made" then R.small.boxA.select:Click() end
		end
	end
end

-- A player who has had the window open before: the first open of all starts
-- the prompt's preview by itself, once, and the header then reads Stop preview
-- where every later open reads Show me the prompt.
function BEFORE.returning(ns)
	local saved = ns.db.global.window
	if type(saved) ~= "table" then
		saved = {}
		ns.db.global.window = saved
	end
	saved.previewShown = true
end

-- "Offer a top-up when it runs low" chosen, so Favours and top-ups shows the two
-- sliders that go with it (the ceiling and the raid's multiplier).
function BEFORE.topups(ns)
	ns.db.profile.filters.whenBuffed = "refresh"
end

-- Put Manners on an action bar pressed: the macro is on the cursor, and Start
-- here says where to drop it.
function BEFORE.carrying(ns)
	assert(ns.CreateClickMacro, "this tree has no ns.CreateClickMacro")
	ns.CreateClickMacro()
end

-- The options window's two views (Options/Shared.lua, ns.MenuView): the short
-- list a new profile starts on, and everything with the line that offers the
-- short list to a profile from before it. With neither, the mock's player has
-- chosen Show everything.
function BEFORE.simple(ns)
	ns.db.profile.menuView = "simple"
end

-- Switch profile automatically on (AutoProfile.lua), with a profile for the
-- open world and one for raids, so Profiles shows the rows under the switch.
function BEFORE.switching(ns)
	ns.db:SetProfile("Raid")
	ns.db:SetProfile("Default")
	ns.db.char.autoProfile = { enabled = true, say = true, at = "world",
		rules = { world = "Default", raid = "Raid" }, chose = { profile = "Default", at = "world" } }
	-- Alts on both, so the overview at the top of Profiles names them.
	local keys = ns.db.sv and ns.db.sv.profileKeys
	if type(keys) == "table" then
		keys["Bellamy - Mockrealm"], keys["Tamsin - Mockrealm"] = "Raid", "Raid"
		keys["Orrin - Silvermoon"] = "Default"
	end
	-- And the last action's line with Undo beside it, under the overview.
	if ns.Profiles and ns.Profiles.Rename then ns.Profiles.Rename("Raid team", "Raid") end
end

-- The game's friendly nameplates off, as a fresh install has them (Speech.lua,
-- ns.FriendlyPlatesOff): either client's name for the setting answers "0".
function BEFORE.platesoff()
	local real = rawget(_G, "GetCVar")
	rawset(_G, "GetCVar", function(name)
		if name == "nameplateShowFriendlyPlayers" or name == "nameplateShowFriends" then return "0" end
		if type(real) == "function" then return real(name) end
		return nil
	end)
end

-- A profile never set up: Quick setup's two questions are asking
-- (Options/Start.lua, Quick.Asking).
function BEFORE.firstrun(ns)
	ns.db.profile.firstRun = "pending"
end

-- Every spell of the class learned, so the lists of spells (combat actions, own
-- buffs) show whole.
function BEFORE.learned(ns)
	rawset(_G, "IsSpellKnown", function() return true end)
	rawset(_G, "IsPlayerSpell", function() return true end)
	if ns.ProbeCapabilities then ns.ProbeCapabilities() end
end

function BEFORE.offer(ns)
	ns.db.profile.menuView = "offer"
end

function BEFORE.unlocked(ns)
	ns.db.profile.prompt.locked = false
	if ns.Prompt and ns.Prompt.ApplyStyle then ns.Prompt:ApplyStyle() end
end

function BEFORE.snoozed(ns)
	assert(ns.StartSnooze, "this tree has no ns.StartSnooze")
	ns.StartSnooze(15)
end

-- The class's buffs put in an order of the player's own, by the addon's own
-- move: the one it lists second goes up a place (Wisdom over Kings, Spirit over
-- Fortitude, Thorns over Mark of the Wild).
function BEFORE.order(ns)
	assert(ns.MoveBuff, "this tree has no buff order")
	local second = { PALADIN = "wisdom", PRIEST = "spirit", DRUID = "thorns" }
	local key = second[Mock.class]
	assert(key, "no buff order to show for " .. tostring(Mock.class))
	assert(ns.MoveBuff(key, -1), "the buff did not move")
end

-- In the client's order: the event comes just before lockdown begins, to Core
-- and to every frame that registered for it, and what they put off to the
-- next frame runs under lockdown.
function AFTER.combat(ns)
	ns.addon:PLAYER_REGEN_DISABLED()
	if Mock.frameEvent then Mock.frameEvent("PLAYER_REGEN_DISABLED") end
	Mock.inCombat = true
	Mock.runTimers()
end

-- Every folded section open, as the window remembers them: shut, the
-- keys written where the window keeps them, and opened again.
AFTER["folds-open"] = function(ns, _, page)
	local open = {}
	for _, p in pairs(ns.WindowLayout and ns.WindowLayout.pages or {}) do
		for _, section in ipairs(p.sections or {}) do
			if section.fold and section.key then open[section.key] = true end
		end
	end
	ns.CloseOptions()
	local saved = ns.db.global and ns.db.global.window
	assert(type(saved) == "table", "the window keeps no ns.db.global.window")
	saved.open = open
	ns.OpenOptions(page)
end

-- Every sub-menu open (Widgets.lua, KIND.submenu), as a click on each row does it.
function AFTER.submenus(ns)
	local UI = ns.WindowUI
	assert(UI and UI.Refresh, "this tree has no ns.WindowUI.Refresh")
	for _, p in pairs(ns.WindowLayout and ns.WindowLayout.pages or {}) do
		for _, section in ipairs(p.sections or {}) do
			for _, item in ipairs(section.items or {}) do
				if type(item) == "table" and item.members then
					UI.State().open[ns.WindowWidgets.SubKey(item[1])] = true
				end
			end
		end
	end
	UI.Refresh()
end

-- The third buff of the Buff order pressed up a place, as a click does it, and
-- the picture taken a tenth of a second later: the buff that moved is still lit.
function AFTER.press(ns, _, _, notes)
	local UI = ns.WindowUI
	local row = UI and UI.RowFor and UI.RowFor("who.orderPick")
	assert(row and row.lines and row.lines[3], "no Buff order list on this page")
	local up = row.lines[3].up
	up:GetScript("OnClick")(up, "LeftButton", false)
	R.settle = 0.1
	notes[#notes + 1] = "press: the third buff moved up a place"
end

-- The window made bigger by its grip, as a drag leaves it: 1100 x 800.
function AFTER.big(ns)
	local UI = ns.WindowUI
	assert(UI and UI.SetWindowSize, "this tree has no ns.WindowUI.SetWindowSize")
	UI.SetWindowSize(1100, 800)
end

-- The window dragged wide on a 16:9 screen, as the author's screenshot had it:
-- 1320 x 720, where a page's sections flow into two columns.
function AFTER.wide(ns)
	local UI = ns.WindowUI
	assert(UI and UI.SetWindowSize, "this tree has no ns.WindowUI.SetWindowSize")
	UI.SetWindowSize(1320, 720)
end

-- A 21:9 screen (1792 x 768 at UI scale 1) and the window dragged across it:
-- 1740 x 720, where a page's sections flow into three columns.
function BEFORE.ultrawide()
	Mock.screenWidth = 1792
	FT.screen = { width = 1792, height = SCREEN.height }
end

function AFTER.ultrawide(ns)
	local UI = ns.WindowUI
	assert(UI and UI.SetWindowSize, "this tree has no ns.WindowUI.SetWindowSize")
	-- The grip's bounds were set when the window was built, from the screen.
	if UI.frame.SetResizeBounds then UI.frame:SetResizeBounds(UI.MIN_W, UI.MIN_H, 1752, 728) end
	UI.SetWindowSize(1740, 720)
end

-- The page scrolled to its end, as the mouse wheel would take it, for what a
-- long page holds below the first screen.
function AFTER.scrolled(ns)
	local UI = ns.WindowUI
	assert(UI and UI.ScrollTo, "this tree has no ns.WindowUI.ScrollTo")
	-- MANNERS_RENDER_SCROLL: that many points down instead, to look at the
	-- middle of a page longer than two screens.
	UI.ScrollTo(tonumber(os.getenv("MANNERS_RENDER_SCROLL") or "") or math.huge)
end

-- The confirm box, asked for the way a player asks: the footer's reset pressed.
-- A page without a reset gets the same box opened directly with its words.
function AFTER.modal(ns, win, _, notes)
	local B, W = ns.WindowBind, ns.WindowWidgets
	local ctx = { Window = win, OnChange = function() end, OnHold = function() end }
	local item = B and B.Item and B.Item("advanced.resetAdvanced", {}, ctx)
	local label = item and B.Text(item, "name")
	local button = label and buttonLabelled(win, label)
	if button and button.Click then
		button:Click("LeftButton")
		notes[#notes + 1] = "modal: pressed " .. label
		return
	end
	assert(W and W.Modal, "this tree has no ns.WindowWidgets.Modal")
	W.Modal(win, item and B.Text(item, "confirmText") or "?", function() end, function() end)
	notes[#notes + 1] = "modal: no reset on this page, the box opened directly"
end

-- The page at one of its parts, as a link in its head leads there: the argument is the
-- section's key ("who.beyond").
function AFTER.sub(ns, _, key, notes)
	local UI = ns.WindowUI
	UI.ShowPart(UI.page, key)
	notes[#notes + 1] = "sub: at " .. tostring(key)
end

-- The author's own window, 1291 x 1161 units, on a screen that holds it; and a wide one.
local function Sized(name, w, h)
	BEFORE[name] = function()
		Mock.screenWidth, Mock.screenHeight = w + 120, h + 80
		FT.screen = { width = w + 120, height = h + 80 }
	end
	AFTER[name] = function(ns) ns.WindowUI.SetWindowSize(w, h) end
end
Sized("owner", 1291, 1161)
Sized("hall", 1700, 1000)

-- A few settings changed, and the page showing those alone, as the foot's button does.
function AFTER.changed(ns)
	local UI = ns.WindowUI
	local n = 0
	for _, sec in ipairs(UI.Model(UI.page).sections) do
		for _, e in ipairs(sec.entries) do
			if e.kind == "toggle" and e.shown and not UI.Disabled(e.item) and n < 4 and not e.path:find("modules") then
				ns.WindowBind.Commit(e.item, ns.WindowBind.Value(e.item) ~= true)
				n = n + 1
			end
		end
	end
	UI.ShowChangedHere(true)
end

-- The prompt's sample at another moment: owed, group, stranger or queue (with its list on).
function AFTER.moment(ns, _, id)
	ns.db.profile.prompt.showQueue = true
	ns.WindowStage.state.situation = id
	ns.WindowUI.Refresh()
end

-- The gamepad's line on the control that writes PATH.
function AFTER.pad(ns, _, path)
	local UI = ns.WindowUI
	UI.Reveal(path)
	local row = assert(UI.RowFor(path), "no such control: " .. tostring(path))
	UI.Pad.Edges = function(f)
		local l, r = FT.span(f, "x")
		local b, t = FT.span(f, "y")
		return l, r, t, b
	end
	UI.Pad.StandOn(row.hit or row.field or row.button or row.slider or row.frame)
end

-- Words with something said on both sides: the emote WHAT (blush by default), or "whisper",
-- "off", "party" and the like for what the cards show then.
function AFTER.words(ns, _, what)
	local p = ns.db.profile
	what = tostring(what or "BLUSH"):upper()
	p.prompt.thankEmote, p.prompt.thankEmoteToken = what ~= "OFF", ns.THANK_EMOTE_SET[what] and what or "BLUSH"
	for _, token in ipairs({ "THANK", "BOW", "SMILE", "WAVE" }) do p.prompt.thankEmoteMore[token] = true end
	p.prompt.thankOdd, p.prompt.thankAsk, p.battle.thank = true, true, false
	p.speech.enabled, p.speech.onlyWhenReturning = what ~= "OFF", true
	p.prompt.thankWhisper = what == "WHISPER"
	if ns.CHANNEL_COMMANDS[what] then p.speech.channel = what end
	p.speech.presetChoice, p.speech.phrases = "polite", ns.PhraseSetText("polite")
	ns.WindowUI.Refresh()
end

function AFTER.search(ns, win, text)
	local search = ns.WindowUI and ns.WindowUI.search
	local box = search and search.box or searchBox(win)
	assert(box, "no search box in the window")
	if box.SetFocus then box:SetFocus() end
	box:SetText(text or "")
	local changed = box.scripts and box.scripts.OnTextChanged
	if changed then changed(box, true) end
	-- Past the 0.15 s the search waits for typing to stop.
	Mock.runTimers(0.3)
	if search and search.results and (text or ""):find("%S") then
		assert(search.results:IsShown(), "search results did not open")
	end
end

AFTER["next-results"] = function(ns)
	local search = ns.WindowUI.search
	local button = search.changedMore
	assert(search.results:IsShown() and button:IsShown(), "no next page of results")
	local before = search.buttons[1].ref
	button:Click("LeftButton")
	assert(search.buttons[1].ref ~= before and search.previous:IsShown(), "search did not advance")
end

-- "combat\nsearch\tthe words" from the renderer: one state a line, its
-- argument after a tab.
local function parseStates(spec)
	local out = {}
	for line in tostring(spec or ""):gmatch("[^\n]+") do
		local name, arg = line:match("^([^\t]+)\t?(.*)$")
		out[#out + 1] = { name = name, arg = arg }
	end
	return out
end

local function apply(list, states, ns, win, page, notes)
	for _, s in ipairs(states) do
		local fn = list[s.name]
		if fn then fn(ns, win, s.arg ~= "" and s.arg or page, notes) end
	end
end

-- The tree with the window open on `page` in `spec`'s states.
function R.page(page, spec)
	local states = parseStates(spec)
	for _, s in ipairs(states) do
		assert(BEFORE[s.name] or AFTER[s.name], "no such state: " .. tostring(s.name))
	end
	local ns, notes, win = load(), {}, nil
	R.settle, R.small, R.home = nil, nil, nil
	local ok, err = pcall(function()
		boot(ns)
		apply(BEFORE, states, ns, nil, page, notes)
		assert(ns.OpenOptions, "this tree has no ns.OpenOptions")
		ns.OpenOptions(page)
		win = ns.OptionsWindow
		assert(win, "ns.OptionsWindow is not built: this tree does not have the new options window")
		for _, s in ipairs(states) do
			local fn = AFTER[s.name]
			local takes = s.name == "home" or s.name == "search" or s.name == "sub" or s.name == "tab" or s.name == "cards" or s.name == "banner"
				or s.name == "small" or s.name == "fight" or s.name == "hover" or s.name == "words" or s.name == "moment" or s.name == "pad" or s.name == "ticks"
			if fn then fn(ns, win, takes and s.arg or page, notes) end
		end
		-- Past the window's fades, every timer run and every one-shot settled
		-- (a state that wants a fade caught part way says how long to wait).
		Mock.runTimers()
		win = R.small or win
		frames(win, R.settle or 1)
	end)
	return {
		tree = FT.snapshot(UIParent),
		window = win and win._serial,
		page = ns.OptionsTab and ns.OptionsTab() or nil,
		requested = page,
		failed = not ok and tostring(err) or nil,
		notes = notes,
		now = Mock.now,
		screen = FT.screen or SCREEN,
		errors = ns.errors and #ns.errors or 0,
		firstError = ns.errors and ns.errors[1] and (tostring(ns.errors[1].where) .. " -> "
			.. tostring(ns.errors[1].err)) or nil,
	}
end

-- ------------------------------------------------------------------ a player's steps

-- One session taken step by step (tools/walk_options.py): a new install logs in, and
-- each step is what a player does -- a click where the pointer is, a word typed, a key.
local walkNs

local function words(r)
	local text = tostring(r._text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function under(r, x, y)
	local x0, x1 = FT.span(r, "x")
	local y0, y1 = FT.span(r, "y")
	return x0 and y0 and x >= x0 and x <= x1 and y >= y0 and y <= y1
end

-- Whether a point of a frame is not scrolled out of sight.
local function inSight(r, x, y)
	local p = r._parent
	while p do
		if p._kind == "ScrollFrame" and not under(p, x, y) then return false end
		p = p._parent
	end
	return true
end

local function hitAt(x, y)
	local best, level, depth
	local function visit(r, d)
		if r._shown == false then return end
		local takes = r._kind == "EditBox" or r._kind == "Button" or r._kind == "CheckButton"
			or (type(r.GetScript) == "function" and (r:GetScript("OnMouseDown") or r:GetScript("OnMouseUp")))
		if takes and under(r, x, y) and inSight(r, x, y) and not (r.IsEnabled and r:IsEnabled() == false) then
			local l = r.GetFrameLevel and r:GetFrameLevel() or 0
			if not best or l > level or l == level and d >= depth then best, level, depth = r, l, d end
		end
		for _, child in ipairs(r._children or {}) do visit(child, d + 1) end
	end
	visit(UIParent, 0)
	return best
end

local function press(x, y, button)
	local r = hitAt(x, y)
	if not r then return "nothing there takes a click" end
	local enter = r:GetScript("OnEnter")
	if enter then enter(r) end
	if r._kind == "EditBox" then r:SetFocus() return nil end
	local down, up, click = r:GetScript("OnMouseDown"), r:GetScript("OnMouseUp"), r:GetScript("OnClick")
	if down then down(r, button) end
	if up then up(r, button) end
	if click then click(r, button, false) end
	local leave = r:GetScript("OnLeave")
	if leave and r._shown ~= false then leave(r) end
	return nil
end

-- The middle of the words on screen: the whole of a label first, then a part of one.
local function find(text)
	local whole, part
	local function visit(r)
		if r._shown == false then return end
		if r._kind == "FontString" and r._text then
			local said = words(r)
			local x0, x1 = FT.span(r, "x")
			local y0, y1 = FT.span(r, "y")
			if x0 and y0 and inSight(r, (x0 + x1) / 2, (y0 + y1) / 2) then
				if said:lower() == text:lower() then
					whole = whole or { (x0 + x1) / 2, (y0 + y1) / 2 }
				elseif said:lower():find(text:lower(), 1, true) then
					part = part or { (x0 + x1) / 2, (y0 + y1) / 2 }
				end
			end
		end
		for _, child in ipairs(r._children or {}) do visit(child) end
	end
	visit(UIParent)
	return whole or part
end

local STEPS = {}
function STEPS.open() walkNs.addon:HandleSlash("") end
function STEPS.slash(arg) walkNs.addon:HandleSlash(arg) end
function STEPS.click(arg)
	local at = find(arg)
	if not at then return "no such words on the screen" end
	return press(at[1], at[2], "LeftButton")
end
function STEPS.at(arg)
	local x, y = arg:match("([%d.]+)[ ,]+([%d.]+)")
	return press(tonumber(x), tonumber(y), "LeftButton")
end
function STEPS.scroll(arg) walkNs.WindowUI.WheelBy(tonumber(arg) or 200) end
function STEPS.wait(arg) Mock.advance(tonumber(arg) or 5) end
function STEPS.type(arg)
	local box
	local function visit(r)
		if r._kind == "EditBox" and r.HasFocus and r:HasFocus() then box = r end
		for _, child in ipairs(r._children or {}) do visit(child) end
	end
	visit(UIParent)
	if not box then return "no box has the cursor" end
	box:SetText(arg)
	local changed, enter = box:GetScript("OnTextChanged"), box:GetScript("OnEnterPressed")
	if changed then changed(box, true) end
	if enter then enter(box) end
end
function STEPS.key(arg)
	local took
	local function visit(r)
		if r._shown == false then return end
		local fn = type(r.GetScript) == "function" and r:GetScript("OnKeyDown")
		if fn and r._keyboard ~= false then took = took or {} took[#took + 1] = { r, fn } end
		for _, child in ipairs(r._children or {}) do visit(child) end
	end
	visit(UIParent)
	if not took then return "nothing takes a key" end
	for i = #took, 1, -1 do took[i][2](took[i][1], arg) end
end

-- A step taken; the first is "login". What the picture is of, what chat said since the
-- step before, and why a step did nothing.
function R.step(kind, arg)
	Mock.printed = {}
	local said
	local ok, err = pcall(function()
		if kind == "login" then
			-- Exactly what a new install finds: the view and the questions of a new profile.
			walkNs = load()
			Mock.newMenu = true
			know(walkNs)
			-- Keys the game comes with.
			Mock.bindings = { W = "MOVEFORWARD", A = "TURNLEFT", S = "MOVEBACKWARD", D = "TURNRIGHT", SPACE = "JUMP", F = "INTERACTTARGET",
				["1"] = "ACTIONBUTTON1", ["2"] = "ACTIONBUTTON2", ["3"] = "ACTIONBUTTON3", G = "", R = "REPLY", Z = "TOGGLESHEATH", X = "SITORSTAND" }
			for name, said in pairs({ MOVEFORWARD = "Move Forward", TURNLEFT = "Turn Left", MOVEBACKWARD = "Move Backward", TURNRIGHT = "Turn Right",
				JUMP = "Jump", INTERACTTARGET = "Interact with Target", ACTIONBUTTON1 = "Action Button 1", ACTIONBUTTON2 = "Action Button 2",
				ACTIONBUTTON3 = "Action Button 3", REPLY = "Reply", TOGGLESHEATH = "Sheath/Unsheath Weapon", SITORSTAND = "Sit/Move Down" }) do
				rawset(_G, "BINDING_NAME_" .. name, said)
			end
			walkNs.addon:OnInitialize()
			walkNs.addon:OnEnable()
			-- The login as the client tells it, which the modules' own frames hear too.
			Mock.frameEvent("PLAYER_ENTERING_WORLD", true, false)
			walkNs.addon:PLAYER_ENTERING_WORLD()
			for _ = 1, 24 do Mock.advance(0.5) end
		else
			said = assert(STEPS[kind], "no such step: " .. tostring(kind))(arg)
		end
		Mock.runTimers()
		local win = walkNs.OptionsWindow
		if win then frames(win, 1) else FT.settle() end
	end)
	local setup = walkNs and walkNs.FirstSetup and walkNs.FirstSetup.window
	local win = setup and setup:IsShown() and setup or walkNs and walkNs.OptionsWindow
	local open = win and win:IsShown()
	return {
		tree = FT.snapshot(UIParent), window = open and win._serial or nil, screen = FT.screen or SCREEN, now = Mock.now,
		chat = table.concat(Mock.printed or {}, "\n"), said = said, failed = not ok and tostring(err) or nil,
		page = open and (win == setup and "the guided setup" or walkNs.OptionsTab()) or nil,
		errors = walkNs and walkNs.errors and #walkNs.errors or 0,
		firstError = walkNs and walkNs.errors and walkNs.errors[1] and tostring(walkNs.errors[1].err) or nil,
	}
end

-- ------------------------------------------------------------------ broken text

-- A snapshot the renderer could not read, put right in place: every string
-- in it mended, and each region whose text was broken listed, so the page is
-- still drawn and the fault is named rather than ending the run.
function R.scrub(snap)
	local found = {}
	local function mend(t, entry, depth)
		if depth > 8 then return end
		for k, v in pairs(t) do
			if type(v) == "string" then
				local fixed, bad = mendUtf8(v)
				if bad then
					t[k] = fixed
					found[#found + 1] = { id = entry and entry.id, kind = entry and entry.kind,
						field = tostring(k), text = fixed }
				end
			elseif type(v) == "table" then
				mend(v, entry, depth + 1)
			end
		end
	end
	for _, entry in ipairs(snap.tree or {}) do mend(entry, entry, 2) end
	for k, v in pairs(snap) do
		if k ~= "tree" then
			if type(v) == "string" then
				local fixed, bad = mendUtf8(v)
				if bad then
					snap[k] = fixed
					found[#found + 1] = { field = tostring(k), text = fixed }
				end
			elseif type(v) == "table" then
				mend(v, nil, 2)
			end
		end
	end
	return found
end

-- ------------------------------------------------------------------ the demo

local D = {}
local FRIZ = "Fonts\\FRIZQT__.TTF"

local function hex(s, a)
	return tonumber(s:sub(1, 2), 16) / 255, tonumber(s:sub(3, 4), 16) / 255,
		tonumber(s:sub(5, 6), 16) / 255, a or 1
end

-- mockup.html's colours.
D.C = {
	win = { hex("0f0f13") }, head1 = { hex("1e1c22") }, head2 = { hex("121116") },
	side = { hex("141418") }, content = { hex("0d0d11") }, edge = { hex("4d412c") },
	line = { 1, 1, 1, 0.09 }, field = { hex("060608") }, fieldEdge = { hex("3d3c45") },
	gold = { 1, 0.82, 0, 1 }, rule = { 1, 0.82, 0, 0.42 }, hint = { hex("8e8b84") },
	red = { hex("ff8080") }, dot = { hex("ff4a3a") }, strip = { 1, 0.82, 0, 0.055 },
}

-- The client's font objects; the mock's when it has them.
function D.font(name)
	if type(_G[name]) == "table" then return _G[name] end
	local spec = FT.FONTS[name]
	return { _name = name, GetFont = function() return spec[1], spec[2], "" end }
end

function D.tex(parent, layer, c, sub)
	local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub)
	t:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
	return t
end

function D.fill(parent, layer, c, sub)
	local t = D.tex(parent, layer, c, sub)
	t:SetAllPoints(parent)
	return t
end

-- Borders are four textures, as Interface 4 asks.
function D.border(frame, c)
	local top, bottom = D.tex(frame, "BORDER", c), D.tex(frame, "BORDER", c)
	top:SetPoint("TOPLEFT") top:SetPoint("TOPRIGHT") top:SetHeight(1)
	bottom:SetPoint("BOTTOMLEFT") bottom:SetPoint("BOTTOMRIGHT") bottom:SetHeight(1)
	local left, right = D.tex(frame, "BORDER", c), D.tex(frame, "BORDER", c)
	left:SetPoint("TOPLEFT") left:SetPoint("BOTTOMLEFT") left:SetWidth(1)
	right:SetPoint("TOPRIGHT") right:SetPoint("BOTTOMRIGHT") right:SetWidth(1)
end

function D.text(parent, font, s, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY")
	fs:SetFontObject(D.font(font))
	fs:SetJustifyH(justify or "LEFT")
	fs:SetText(s)
	return fs
end

-- A button sized to its label, a field-coloured box with a gold edge.
function D.button(parent, label, height)
	local b = CreateFrame("Button", nil, parent)
	D.fill(b, "BACKGROUND", D.C.field)
	D.border(b, D.C.edge)
	b.label = D.text(b, "GameFontNormal", label, "CENTER")
	b.label:SetPoint("CENTER")
	b:SetSize(math.ceil(b.label:GetStringWidth()) + 24, height or 22)
	return b
end

-- A toggle: a Button holding its box, its tick and its label.
function D.toggle(parent, label, on, disabled)
	local b = CreateFrame("Button", nil, parent)
	local box = D.tex(b, "ARTWORK", D.C.field)
	box:SetSize(14, 14)
	box:SetPoint("LEFT", 2, 0)
	local tick = b:CreateTexture(nil, "OVERLAY")
	tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
	tick:SetSize(18, 18)
	tick:SetPoint("CENTER", box, "CENTER")
	tick:SetShown(on)
	if disabled then tick:SetDesaturated(true) b:Disable() end
	b.label = D.text(b, disabled and "GameFontDisable" or "GameFontHighlight", label)
	b.label:SetPoint("LEFT", box, "RIGHT", 8, 0)
	b:SetSize(math.ceil(b.label:GetStringWidth()) + 28, 20)
	return b
end

-- Laying rows down the scroll child, top to bottom.
local Rows = {}
Rows.__index = Rows

function D.rows(child, width)
	return setmetatable({ child = child, width = width, y = 14 }, Rows)
end

function Rows:put(frame, height, indent, gap)
	indent = indent or 0
	frame:SetPoint("TOPLEFT", self.child, "TOPLEFT", 16 + indent, -self.y)
	self.y = self.y + height + (gap or 6)
	return frame
end

function Rows:row(height, indent)
	local f = CreateFrame("Frame", nil, self.child)
	f:SetSize(self.width - 32 - (indent or 0), height)
	return self:put(f, height, indent)
end

-- A wrapped note as tall as its lines: measured, as the window measures it.
function Rows:note(s, font, color, indent)
	local f = CreateFrame("Frame", nil, self.child)
	local fs = D.text(f, font or "GameFontHighlightSmall", s)
	if color then fs:SetTextColor(color[1], color[2], color[3], color[4] or 1) end
	local width = self.width - 32 - (indent or 0)
	fs:SetWidth(width)
	fs:SetPoint("TOPLEFT")
	local height = math.ceil(fs:GetStringHeight())
	f:SetSize(width, height)
	f.text = fs
	return self:put(f, height, indent)
end

-- A section title: Friz 13 in gold over a thin gold rule.
function Rows:section(title)
	self.y = self.y + 8
	local f = self:row(22)
	local fs = f:CreateFontString(nil, "OVERLAY")
	fs:SetFont(FRIZ, 13, "")
	fs:SetTextColor(1, 0.82, 0, 1)
	fs:SetText(title)
	fs:SetPoint("TOPLEFT")
	local rule = D.tex(f, "ARTWORK", D.C.rule)
	rule:SetHeight(1)
	rule:SetPoint("BOTTOMLEFT")
	rule:SetPoint("BOTTOMRIGHT")
	return f
end

function Rows:toggle(label, on, indent, disabled)
	local b = D.toggle(self.child, label, on, disabled)
	return self:put(b, 20, indent)
end

-- A label with a control to its right, the pair the window lays on one row.
-- `make(parent)` builds the control in the row.
function Rows:labelled(label, make, indent)
	local f = self:row(24, indent)
	local fs = D.text(f, "GameFontHighlight", label)
	fs:SetPoint("LEFT")
	make(f):SetPoint("LEFT", f, "LEFT", 220, 0)
	return f
end

-- ------------------------------------------------------------------ demo controls

function D.select(parent, value)
	local b = CreateFrame("Button", nil, parent)
	D.fill(b, "BACKGROUND", D.C.field)
	D.border(b, D.C.fieldEdge)
	b:SetSize(220, 22)
	local fs = D.text(b, "GameFontHighlightSmall", value)
	fs:SetPoint("LEFT", 8, 0)
	fs:SetPoint("RIGHT", -22, 0)
	fs:SetWordWrap(false)
	local arrow = b:CreateTexture(nil, "ARTWORK")
	arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
	arrow:SetSize(12, 12)
	arrow:SetPoint("RIGHT", -6, 0)
	return b
end

function D.edit(parent, width, height, s, multi)
	local e = CreateFrame("EditBox", nil, parent)
	D.fill(e, "BACKGROUND", D.C.field)
	D.border(e, D.C.fieldEdge)
	e:SetFontObject(D.font("GameFontHighlightSmall"))
	e:SetTextInsets(6, 6, 4, 4)
	e:SetAutoFocus(false)
	e:SetMultiLine(multi and true or false)
	e:SetSize(width, height)
	e:SetText(s)
	e:SetCursorPosition(0)
	return e
end

function D.slider(parent, min, max, value)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(300, 20)
	local s = CreateFrame("Slider", nil, holder)
	s:SetOrientation("HORIZONTAL")
	s:SetSize(220, 16)
	s:SetPoint("LEFT")
	local track = D.tex(s, "BACKGROUND", D.C.fieldEdge)
	track:SetHeight(4)
	track:SetPoint("LEFT")
	track:SetPoint("RIGHT")
	local thumb = D.tex(s, "OVERLAY", D.C.gold)
	thumb:SetSize(8, 16)
	s:SetThumbTexture(thumb)
	s:SetMinMaxValues(min, max)
	s:SetValueStep(0.05)
	s:SetValue(value)
	local box = D.edit(holder, 52, 20, string.format("%.2f", value))
	box:SetJustifyH("RIGHT")
	box:SetPoint("LEFT", s, "RIGHT", 10, 0)
	return holder
end

-- A number box with nudge arrows (advanced.x / advanced.y).
function D.number(parent, value)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(120, 22)
	local box = D.edit(holder, 64, 22, tostring(value))
	box:SetPoint("LEFT")
	for i, dir in ipairs({ "Up", "Down" }) do
		local nudge = CreateFrame("Button", nil, holder)
		nudge:SetSize(16, 11)
		nudge:SetPoint("TOPLEFT", box, "TOPRIGHT", 2, -(i - 1) * 11)
		local art = nudge:CreateTexture(nil, "ARTWORK")
		art:SetTexture("Interface\\Buttons\\Arrow-" .. dir .. "-Up")
		art:SetAllPoints()
	end
	return holder
end

function D.swatch(parent, r, g, b)
	local s = CreateFrame("Button", nil, parent)
	s:SetSize(36, 18)
	D.fill(s, "ARTWORK", { r, g, b, 1 })
	D.border(s, D.C.fieldEdge)
	return s
end

-- The never-offer list in a box that cuts what it holds (SetClipsChildren):
-- the band behind the names runs well past it and is cut at its edges.
function D.clipped(rows)
	local box = rows:row(46)
	box:SetClipsChildren(true)
	D.fill(box, "BACKGROUND", D.C.field)
	local band = D.tex(box, "ARTWORK", { 1, 1, 1, 1 })
	band:SetGradient("HORIZONTAL", CreateColor(0.30, 0.22, 0.05, 1), CreateColor(0.05, 0.05, 0.08, 1))
	band:SetPoint("TOPLEFT", box, "TOPLEFT", -40, 3)
	band:SetSize(900, 7)
	for i, name in ipairs({ "Brannoc Vale", "Corwin Ash", "Delphine Moor" }) do
		local fs = D.text(box, "GameFontHighlightSmall", name)
		fs:SetPoint("TOPLEFT", 8, -6 - (i - 1) * 13)
	end
	return box
end

-- A report box: a multi-line edit box in its own scroll frame, scrolled to
-- its end, the first lines off its top.
function D.report(rows, s)
	local holder = rows:row(44)
	D.border(holder, D.C.fieldEdge)
	local scroll = CreateFrame("ScrollFrame", nil, holder)
	scroll:SetPoint("TOPLEFT", 1, -1)
	scroll:SetPoint("BOTTOMRIGHT", -1, 1)
	local width = rows.width - 34
	local box = D.edit(scroll, width, 10, s, true)
	local probe = holder:CreateFontString(nil, "ARTWORK")
	probe:SetFontObject(D.font("GameFontHighlightSmall"))
	probe:SetWidth(width - 12)
	probe:SetText(s)
	probe:Hide()
	box:SetHeight(math.ceil(probe:GetStringHeight()) + 8)
	scroll:SetScrollChild(box)
	scroll:SetVerticalScroll(scroll:GetVerticalScrollRange())
	return holder
end

-- ------------------------------------------------------------------ demo chrome

function D.header(win, strip)
	local head = CreateFrame("Frame", nil, win)
	head:SetPoint("TOPLEFT")
	head:SetPoint("TOPRIGHT")
	head:SetHeight(44)
	local band = D.fill(head, "BACKGROUND", { 1, 1, 1, 1 })
	band:SetGradient("VERTICAL", CreateColor(D.C.head2[1], D.C.head2[2], D.C.head2[3], 1),
		CreateColor(D.C.head1[1], D.C.head1[2], D.C.head1[3], 1))
	local icon = head:CreateTexture(nil, "ARTWORK")
	icon:SetTexture("Interface\\Icons\\Spell_Holy_MagicalSentry")
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	icon:SetSize(24, 24)
	icon:SetPoint("LEFT", 12, 0)
	local title = D.text(head, "GameFontNormalLarge", "Manners")
	title:SetPoint("LEFT", icon, "RIGHT", 8, 0)
	local close = CreateFrame("Button", nil, head, "UIPanelCloseButton")
	close:SetPoint("RIGHT", -8, 0)
	local on = D.toggle(head, "Manners is on", true)
	on:SetPoint("RIGHT", close, "LEFT", -14, 0)
	local snooze = D.button(head, "Snooze")
	snooze:SetPoint("RIGHT", on, "LEFT", -12, 0)
	local preview = D.button(head, "Show me the prompt")
	preview:SetPoint("RIGHT", snooze, "LEFT", -8, 0)
	if not strip then return 44 end
	local line = CreateFrame("Frame", nil, win)
	line:SetPoint("TOPLEFT", 0, -44)
	line:SetPoint("TOPRIGHT", 0, -44)
	line:SetHeight(26)
	D.fill(line, "BACKGROUND", D.C.strip)
	local words = D.text(line, "GameFontHighlightSmall",
		"Unlocked -- the prompt is up to be dragged and casts nothing until you lock it.")
	words:SetPoint("LEFT", 12, 0)
	local lock = D.button(line, "Lock it", 20)
	lock:SetPoint("RIGHT", -10, 0)
	return 70
end

local SIDEBAR = {
	{ "Home", "Interface\\Icons\\INV_Misc_Book_09" }, false,
	{ "Buffs I give", "Interface\\Icons\\Spell_Holy_MagicalSentry", selected = true },
	{ "People", "Interface\\Icons\\Ability_Rogue_Disguise" },
	{ "Favours and top-ups", "Interface\\Icons\\INV_Misc_PocketWatch_01", warn = true },
	{ "Words and emotes", "Interface\\Icons\\INV_Letter_15" },
	{ "Prompt look", "Interface\\Icons\\INV_Misc_Spyglass_03" }, false,
	{ "Profiles", "Interface\\Icons\\INV_Misc_Note_05", second = "Default" },
	{ "Diagnostics", "Interface\\Icons\\INV_Misc_Gear_01" },
}

function D.entry(side, spec, y)
	local b = CreateFrame("Button", nil, side)
	local h = spec.second and 34 or 24
	b:SetPoint("TOPLEFT", 6, -y)
	b:SetPoint("TOPRIGHT", -6, -y)
	b:SetHeight(h)
	if spec.selected then
		D.fill(b, "BACKGROUND", { 1, 0.82, 0, 0.08 })
		local bar = D.tex(b, "ARTWORK", D.C.gold)
		bar:SetPoint("TOPLEFT") bar:SetPoint("BOTTOMLEFT") bar:SetWidth(3)
	end
	local icon = b:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(spec[2])
	icon:SetSize(16, 16)
	icon:SetPoint("TOPLEFT", 8, -4)
	local name = D.text(b, "GameFontHighlight", spec[1])
	name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 7, -2)
	if spec.second then
		local sub = D.text(b, "GameFontDisableSmall", spec.second)
		sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -3)
	end
	if spec.warn then
		local dot = D.tex(b, "OVERLAY", D.C.dot)
		dot:SetSize(6, 6)
		dot:SetPoint("RIGHT", -8, 0)
	end
	return y + h + 2
end

function D.sidebar(win, top)
	local side = CreateFrame("Frame", nil, win)
	side:SetPoint("TOPLEFT", 0, -top)
	side:SetPoint("BOTTOMLEFT", 0, 34)
	side:SetWidth(160)
	D.fill(side, "BACKGROUND", D.C.side)
	local search = D.edit(side, 144, 22, "")
	search:SetPoint("TOPLEFT", 8, -10)
	local hint = D.text(search, "GameFontDisableSmall", "Search")
	hint:SetPoint("LEFT", 8, 0)
	win.search = search
	local y = 44
	for _, spec in ipairs(SIDEBAR) do
		if spec then
			y = D.entry(side, spec, y)
		else
			local hair = D.tex(side, "ARTWORK", D.C.line)
			hair:SetHeight(1)
			hair:SetPoint("TOPLEFT", 10, -y - 3)
			hair:SetPoint("TOPRIGHT", -10, -y - 3)
			y = y + 8
		end
	end
end

function D.footer(win)
	local foot = CreateFrame("Frame", nil, win)
	foot:SetPoint("BOTTOMLEFT")
	foot:SetPoint("BOTTOMRIGHT")
	foot:SetHeight(34)
	D.fill(foot, "BACKGROUND", D.C.head2)
	local hair = D.tex(foot, "ARTWORK", D.C.line)
	hair:SetHeight(1)
	hair:SetPoint("TOPLEFT")
	hair:SetPoint("TOPRIGHT")
	local reset = D.button(foot, "Put these back to default")
	reset:SetPoint("LEFT", 10, 0)
	local build = D.text(foot, "GameFontDisableSmall", "Manners 1.5.4", "CENTER")
	build:SetPoint("CENTER")
	local close = D.button(foot, "Close")
	close:SetPoint("RIGHT", -10, 0)
end

-- The window and its content scroll frame, as Interface 4 describes it.
function D.window(strip)
	local win = CreateFrame("Frame", "MannersOptionsDemo", UIParent)
	win:SetSize(820, 600)
	win:SetPoint("CENTER")
	win:SetFrameStrata("HIGH")
	win:SetToplevel(true)
	win:SetClampedToScreen(true)
	D.fill(win, "BACKGROUND", D.C.win)
	D.border(win, D.C.edge)
	local top = D.header(win, strip)
	D.sidebar(win, top)
	D.footer(win)
	local scroll = CreateFrame("ScrollFrame", nil, win)
	scroll:SetPoint("TOPLEFT", 161, -top)
	scroll:SetPoint("BOTTOMRIGHT", -1, 34)
	D.fill(scroll, "BACKGROUND", D.C.content)
	local child = CreateFrame("Frame", nil, scroll)
	child:SetWidth(640)
	scroll:SetScrollChild(child)
	scroll:SetVerticalScroll(0)
	win:Raise()
	return win, D.rows(child, 640), scroll
end

-- ------------------------------------------------------------------ demo pages

local LONG = "The defaults suit most players; change these only if something bothers you. "
	.. "This sentence goes on long enough to wrap onto a second line at the content's width, "
	.. "which is the case every note on the window has to survive in German."

local REPORT = "Manners 1.5.4 on WoW Forever (Camelot), Mage, level 60, enUS.\n"
	.. "Prompt: glass, 220 x 44 at BOTTOM +300, locked. Key: SHIFT-F.\n"
	.. "Buffs: Arcane Intellect (known), Arcane Brilliance (known), Mage Armor (known).\n"
	.. "Sources: owed, group, asked, self, strangers within 10 yards.\n"
	.. "Errors this session: none."

-- `scrolled`: the content scrolled to its end, as far as the scroll frame
-- says it goes.
function D.kinds(scrolled)
	local win, rows, scroll = D.window(true)
	local title = D.text(rows.child, "GameFontNormalLarge", "Buffs I give")
	rows:put(title, 18)
	rows:note("Manners offers your buff to the people you pick here, and asks first.", "GameFontHighlight")
	rows:section("Which buff")
	rows:toggle("Skip players it does nothing for", true)
	rows:note("You offer Arcane Intellect (mana users only).")
	rows:section("Offer my buff to")
	rows:toggle("People who buff me", true)
	rows:toggle("Passers-by: players near me who are not in my group", true)
	rows:labelled("Passers-by within", function(f) return D.select(f, "Nearby (about 10 yards)") end, 16)
	rows:toggle("Passers-by only in cities and inns", false, 16, true)
	-- A row hidden where the first row is: neither drawn nor checked.
	local hidden = D.toggle(rows.child, "A hidden row", true)
	hidden:SetPoint("TOPLEFT", rows.child, "TOPLEFT", 16, -14)
	hidden:Hide()
	rows:section("Size and colour")
	rows:labelled("Scale", function(f) return D.slider(f, 0.5, 2, 1.2) end)
	rows:labelled("Across (x)", function(f) return D.number(f, -120) end)
	rows:labelled("Panel colour", function(f) return D.swatch(f, 0.12, 0.10, 0.22) end)
	rows:labelled("Key", function(f) return D.button(f, "SHIFT-F") end)
	rows:section("Raid groups")
	local grid = rows:row(46)
	for i = 1, 8 do
		local t = D.toggle(grid, "Group " .. i, i ~= 3 and i ~= 7)
		t:SetPoint("TOPLEFT", ((i - 1) % 4) * 140, -math.floor((i - 1) / 4) * 24)
	end
	rows:section("Never offer to")
	rows:labelled("Add a name", function(f) return D.edit(f, 200, 22, "Brannoc Vale") end)
	rows:note("|cffff8080That name is already on the list.|r")
	D.clipped(rows)
	rows:section("Diagnostics")
	D.report(rows, REPORT)
	-- A frame faded to half, and the rules in it fade with it.
	local faded = rows:row(10)
	faded:SetAlpha(0.5)
	for i = 0, 2 do
		local rule = D.tex(faded, "ARTWORK", D.C.gold)
		rule:SetSize(120, 2)
		rule:SetPoint("LEFT", i * 140, 0)
	end
	rows:note(LONG, "GameFontHighlightSmall", D.C.hint)
	local fold = rows:row(22)
	local chevron = fold:CreateTexture(nil, "ARTWORK")
	chevron:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
	chevron:SetSize(12, 12)
	chevron:SetPoint("LEFT")
	local name = D.text(fold, "GameFontNormal", "Who comes first")
	name:SetPoint("LEFT", chevron, "RIGHT", 6, 0)
	local dot = D.tex(fold, "OVERLAY", D.C.gold)
	dot:SetSize(6, 6)
	dot:SetPoint("LEFT", name, "RIGHT", 8, 0)
	rows:toggle("A row past the bottom, scrolled to", true)
	rows.child:SetHeight(rows.y + 16)
	if scrolled then scroll:SetVerticalScroll(scroll:GetVerticalScrollRange()) end
	return win, {}
end

-- Each fault tagged in its own text, so a finding can be matched to it.
function D.faults()
	local win, rows = D.window(false)
	local planted = {}
	local function plant(kind, tag) planted[#planted + 1] = { kind = kind, tag = tag } end
	rows:section("Planted faults")
	local a1 = rows:row(16)
	local fs = D.text(a1, "GameFontHighlight", "[a1] A label cut short: word wrap is off and it is far too long")
	fs:SetWordWrap(false)
	fs:SetPoint("LEFT")
	fs:SetWidth(150)
	plant("a", "a1")
	local a2 = rows:row(28)
	fs = D.text(a2, "GameFontHighlightSmall",
		"[a2] Two lines at most, but this sentence needs rather more than two lines to say all it has "
		.. "to say, and it goes on saying it")
	fs:SetPoint("TOPLEFT")
	fs:SetWidth(180)
	fs:SetMaxLines(2)
	plant("a", "a2")
	local a3 = rows:row(16)
	fs = D.text(a3, "GameFontHighlightSmall", "[a3] One line high, holding three lines of wrapped text")
	fs:SetPoint("TOPLEFT")
	fs:SetSize(120, 12)
	plant("a", "a3")
	rows:toggle("[b1] Row one", true)
	rows.y = rows.y - 18
	rows:toggle("[b1] Row two, laid over row one", true)
	plant("b", "b1")
	local off = D.button(win, "[c1] Off the window")
	off:SetPoint("TOPLEFT", win, "TOPRIGHT", 20, -200)
	plant("c", "c1")
	rows:labelled("Too wide", function(f) return D.edit(f, 560, 22, "[c2] cut by the content's edge") end)
	plant("c", "c2")
	rows:note("[d1] Grey on dark, too faint to read", "GameFontHighlight", { 0.3, 0.3, 0.32, 1 })
	plant("d", "d1")
	local pale = rows:row(22)
	D.fill(pale, "BACKGROUND", { 0.86, 0.84, 0.76, 1 })
	fs = D.text(pale, "GameFontNormal", "[d2] Gold on a pale row")
	fs:SetPoint("LEFT", 6, 0)
	plant("d", "d2")
	-- Chinese in a Latin face, and a character cut in half by a trim that
	-- took its last byte for a space.
	rows:note("[e1] Chinese the face cannot draw: \228\184\173\230\150\135", "GameFontHighlight")
	plant("e", "e1")
	rows:note("[e2] Reason text: top-up \229\138", "GameFontHighlight")
	plant("e", "e2")
	rows.child:SetHeight(rows.y + 16)
	local below = D.button(rows.child, "[c3] Past the end of the scroll child")
	below:SetPoint("TOPLEFT", rows.child, "TOPLEFT", 16, -(rows.y + 60))
	plant("c", "c3")
	return win, planted
end

function R.demo(which)
	fresh()
	local builds = { kinds = D.kinds, faults = D.faults, scrolled = function() return D.kinds(true) end }
	local build = assert(builds[which], "no such demo: " .. tostring(which))
	local win, planted = build()
	Mock.advance(1)
	FT.settle()
	return {
		tree = FT.snapshot(UIParent),
		window = win._serial,
		page = "demo-" .. which,
		requested = "demo-" .. which,
		planted = planted,
		notes = {},
		now = Mock.now,
		screen = SCREEN,
		errors = 0,
	}
end

return R
