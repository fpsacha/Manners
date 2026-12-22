-- The states tools/render_prompt.py draws, and the addon loaded to draw them.
--
-- Each state is the addon on the mock client, driven the way a scenario drives
-- it, and then left alone: the renderer reads the frame tree tests/frametree.lua
-- recorded and draws what the client would. A state does not paint anything
-- itself -- if it set a colour directly, the picture would be of the state and
-- not of the addon.
--
-- `at` is how far into its animations the picture is taken, in seconds after
-- the last thing the state did. A pulse is drawn near its brightest and a flash
-- a moment after it starts, because a still of an effect at its first frame is
-- a still of nothing.
--
-- `backdrop` is the world behind the picture: dusk unless it says "bright".
-- Text that reads over dusk has only passed the easy half of the test.
--
-- `lift` moves the picture's view up by that many units, for a state whose
-- panel carries something tall above it (the list hung over the panel).

-- `dir` holds the mock and the recorder; `addonDir` holds the addon being
-- drawn. They differ when an older build is drawn with today's renderer, which
-- is the only fair way to put a before and an after side by side.
--
-- `locale` is the client language the addon is loaded as, "deDE" or "frFR"
-- say, or nil for English. The longer translations are where a line that fits
-- in English runs off the panel, and the only way to see that without the
-- game is to draw the prompt in them.
--
-- `style` draws every state in that look (a state that names its own look
-- keeps it), and `key` binds that key to the prompt first, as most players who
-- use it have: the looks that show the key only show it with one bound.
local dir, addonDir, locale, style, key, size = ...
addonDir = addonDir or dir
if locale == "" or locale == "enUS" then locale = nil end
if style == "" then style = nil end
if key == "" then key = nil end
if size == "" or size == "default" then size = nil end
local COMMAND = "CLICK MannersPrompt:LeftButton"
-- Who is owed in the pictures: Anna Aim, or the two-part name MANNERS_RENDER_NAME
-- holds (render_prompt.py --name "Elowen Thistledown"), for a name of the length
-- a look has to hold.
local ANNA = os.getenv("MANNERS_RENDER_NAME")
if not ANNA or not ANNA:find("^%S+ %S+$") then ANNA = "Anna Aim" end
local ANNA_UNIT = { ANNA:match("^(%S+) (%S+)$") }

dofile(dir .. "/tests/mockapi.lua")
dofile(dir .. "/tests/frametree.lua")

local R = {}
-- What the drawn build's own toc loads, so an older checkout is drawn with its
-- own file list and today's picks up the ledger and the locales.
local FILES = dofile(dir .. "/tests/addonfiles.lua")(addonDir)
local MODULE_TOCS = {
	"Modules/Combat/Manners_Combat.toc",
	"Modules/Achievements/Manners_Achievements.toc",
	"Modules/Pets/Manners_Pets.toc",
	"Modules/MyBuffs/Manners_MyBuffs.toc",
	"Modules/Services/Manners_Services.toc",
}

-- Only the units a state names exist; everybody else is nobody. The mock's
-- default answers yes for every token, which would put the same person on the
-- panel through five of them.
local realUnitExists = UnitExists
local realInParty, realInSubgroup = UnitInParty, UnitInSubgroup
-- The mock answers "in my party" for every unit once there is a group at all;
-- a picture of the list wants the party to be the party tokens and nobody else.
local function partyIsParty()
	UnitInParty = function(unit) return type(unit) == "string" and unit:find("^party") ~= nil end
	UnitInSubgroup = UnitInParty
end
local function people(names)
	Mock.unitNames = names
	UnitExists = function(unit)
		if unit == "player" then return true end
		return names[unit] ~= nil
	end
end

local function load()
	Mock.reset()
	-- After the reset, which puts the client back to English, and before the
	-- files load, because Locales/Init.lua reads the language once at load.
	Mock.locale = locale
	UnitExists = realUnitExists
	UnitInParty, UnitInSubgroup = realInParty, realInSubgroup
	FrameTree.uninstall()
	FrameTree.install()
	local ns = {}
	for _, file in ipairs(FILES) do
		local chunk, err = loadfile(addonDir .. "/" .. file)
		if not chunk then error("load " .. file .. ": " .. tostring(err)) end
		chunk("Manners", ns)
	end
	local addonFiles = dofile(dir .. "/tests/addonfiles.lua")
	for _, toc in ipairs(MODULE_TOCS) do
		local module = {}
		for _, file in ipairs(addonFiles(addonDir, toc)) do
			local chunk, err = loadfile(addonDir .. "/" .. file)
			if not chunk then error("load " .. file .. ": " .. tostring(err)) end
			chunk("Manners module", module)
		end
	end
	if style and ns.defaults then ns.defaults.profile.prompt.style = style end
	return ns
end

-- Up and running with nobody about, the clock well past the login and every
-- cooldown, and the nameplates the state names registered with the scan.
local function boot(ns, names)
	people(names or {})
	if key then Mock.bindings = { [key] = COMMAND } end
	ns.addon:OnInitialize()
	if style then ns.db.profile.prompt.style = style end
	-- Earlier art on (prompt.classicArt), for a look's second picture on the
	-- options window's cards (tools/make_look_previews.py sets the global).
	if rawget(_G, "MANNERS_RENDER_EARLIER") == true then ns.db.profile.prompt.classicArt = true end
	-- `size` "large": the top of the usual range, for a picture of how an
	-- effect scales (a state that sets its own size keeps it).
	-- "extreme": the narrowest prompt that holds the biggest icon (the icon is
	-- held eight units inside the panel's height), with a large font. "tiny":
	-- the smallest useful icon.
	local sizes = { large = { 320, 58, 17, 40 }, extreme = { 220, 48, 17, 40 }, tiny = { 220, 44, 13, 16 } }
	-- Or four numbers, "WIDTHxHEIGHTxFONTxICON" (--size 160x32x13x24).
	local w, h, f, i = tostring(size):match("^(%d+)x(%d+)x(%d+)x(%d+)$")
	if w then sizes[size] = { tonumber(w), tonumber(h), tonumber(f), tonumber(i) } end
	if sizes[size] then
		local p = ns.db.profile.prompt
		p.width, p.height, p.fontSize, p.iconSize = sizes[size][1], sizes[size][2], sizes[size][3], sizes[size][4]
	end
	ns.addon:OnEnable()
	ns.addon:PLAYER_ENTERING_WORLD()
	Mock.runTimers(3)
	Mock.advance(60)
	wipe(ns.owed)
	wipe(ns.tried)
	ns.pendingClick = nil
	for unit in pairs(names or {}) do
		if unit:find("^nameplate") then ns.nameplateUnits[unit] = true end
	end
	ns.Guard("probe", ns.ProbeCapabilities)
	ns.Prompt:ApplyStyle()
	return ns
end

local function owe(ns, name)
	ns.owed[name] = { expires = GetTime() + 100, at = GetTime(), class = "PRIEST" }
end

local function tick(ns)
	ns.addon:Tick()
	FrameTree.settle()
end

-- A fight starts and the picture is taken once it has settled: the fight's
-- own one-shot fades (the text's swap, a flare) have run out by then, and a
-- still of them mid-run would be brighter than the panel a player sees.
local function fight(ns)
	Mock.inCombat = true
	ns.addon:PLAYER_REGEN_DISABLED()
	tick(ns)
	Mock.advance(2)
	FrameTree.settle()
	tick(ns)
end

local STRANGER = { nameplate1 = { "Brannoc", "Vale" } }
local OWED = { nameplate1 = ANNA_UNIT }

local function withPrompt(edit)
	return function(ns)
		boot(ns, OWED)
		if edit then edit(ns.db.profile.prompt, ns) end
		ns.Prompt:ApplyStyle()
		owe(ns, ANNA)
		tick(ns)
	end
end

-- The prompt in Arcane with Anna owed on top, 40 s into her 100: `edit` the
-- settings, `names` the people about (a party among them makes a group), and
-- `after` what happens next.
local function arcane(edit, names, after)
	return function(ns)
		Mock.bindings = { F = COMMAND }
		if names and names.party1 then
			Mock.groupSize = 2
			partyIsParty()
		end
		boot(ns, names or OWED)
		ns.db.profile.prompt.style = "arcane"
		if edit then edit(ns.db.profile.prompt, ns) end
		ns.Prompt:ApplyStyle()
		ns.owed[ANNA] = { expires = GetTime() + 60, at = GetTime() - 40, class = "PRIEST" }
		tick(ns)
		if after then after(ns) end
	end
end

-- The order is the contact sheet's.
R.states = {
	{ key = "idle", title = "Idle -- nobody to buff", setup = function(ns)
		boot(ns, {})
		tick(ns)
	end },
	{ key = "owed", title = "Somebody buffed you (pulse)", at = 1.2, setup = function(ns)
		boot(ns, OWED)
		owe(ns, ANNA)
		tick(ns)
	end },
	{ key = "counted", title = "Somebody buffed you, two more waiting (the count chip)", at = 1.2, setup = function(ns)
		-- Two more waiting, or MANNERS_RENDER_COUNT of them (a count of three digits).
		local units = { nameplate1 = ANNA_UNIT }
		for i = 1, tonumber(os.getenv("MANNERS_RENDER_COUNT")) or 2 do
			units["nameplate" .. (i + 1)] = { "Waiter" .. i, "Vale" }
		end
		if not os.getenv("MANNERS_RENDER_COUNT") then
			units.nameplate2, units.nameplate3 = { "Brannoc", "Vale" }, { "Corwin", "Ash" }
		end
		boot(ns, units)
		owe(ns, ANNA)
		tick(ns)
	end },
	{ key = "owed-arrival", title = "The moment they buffed you", at = 0.12, setup = function(ns)
		boot(ns, OWED)
		owe(ns, ANNA)
		tick(ns)
	end },
	{ key = "group", title = "A group member", setup = function(ns)
		Mock.groupSize = 2
		boot(ns, { party1 = { "Gwen", "Hollow" } })
		tick(ns)
	end },
	{ key = "stranger", title = "A stranger nearby", setup = function(ns)
		boot(ns, STRANGER)
		tick(ns)
	end },
	{ key = "target", title = "Your target", setup = function(ns)
		boot(ns, { target = { "Tamsin", "Reed" } })
		tick(ns)
	end },
	{ key = "refused", title = "A refused buff", at = 0.10, setup = function(ns)
		boot(ns, OWED)
		owe(ns, ANNA)
		tick(ns)
		ns.Prompt:ShowOutcome("failed", ANNA, "Out of range.")
		FrameTree.settle()
	end },
	{ key = "success", title = "A buff that landed", at = 0.20, setup = function(ns)
		boot(ns, OWED)
		owe(ns, ANNA)
		tick(ns)
		ns.Prompt:ShowOutcome("cast", ANNA, ns.L["favour returned"])
		FrameTree.settle()
	end },
	{ key = "leaving", title = "After the last buff", at = 0.48, setup = function(ns)
		boot(ns, OWED)
		owe(ns, ANNA)
		tick(ns)
		-- What a press does to the only person on the prompt: they are
		-- retired for the retry cooldown, so the queue behind the flash is
		-- empty and the panel is on its way down.
		ns.BlockPerson(ANNA)
		wipe(ns.owed)
		ns.Prompt:ShowOutcome("cast", ANNA, ns.L["favour returned"])
		FrameTree.settle()
	end },
	{ key = "calm", title = "A buff that landed, Effects: Calm", at = 0.28, setup = function(ns)
		boot(ns, OWED)
		ns.db.profile.prompt.effects = "calm"
		owe(ns, ANNA)
		tick(ns)
		ns.Prompt:ShowOutcome("cast", ANNA, ns.L["favour returned"])
		FrameTree.settle()
	end },
	{ key = "sent", title = "Sent, unconfirmed", at = 0.15, setup = function(ns)
		boot(ns, OWED)
		owe(ns, ANNA)
		tick(ns)
		ns.Prompt:ShowOutcome("sent", ANNA)
		FrameTree.settle()
	end },
	{ key = "gcd", title = "Global cooldown running", at = 0.5, setup = function(ns)
		boot(ns, OWED)
		owe(ns, ANNA)
		tick(ns)
		-- A cast that went out half a second ago, as the client reports it.
		Mock.spellCooldowns = { [61304] = { startTime = Mock.now - 0.5, duration = 1.5 } }
		if ns.addon.UNIT_SPELLCAST_SENT then
			ns.Guard("sent", ns.addon.UNIT_SPELLCAST_SENT, ns.addon, nil, "player", nil, nil, 1459)
		end
		tick(ns)
	end },
	{ key = "combat", title = "Held in combat", at = 0.85, setup = function(ns)
		boot(ns, OWED)
		owe(ns, ANNA)
		tick(ns)
		fight(ns)
	end },
	{ key = "queue", title = "Queue list shown", at = 0.85, setup = function(ns)
		Mock.groupSize = 2
		partyIsParty()
		boot(ns, { party1 = { "Gwen", "Hollow" }, nameplate1 = ANNA_UNIT,
			nameplate2 = { "Brannoc", "Vale" }, nameplate3 = { "Corwin", "Ash" } })
		ns.db.profile.prompt.showQueue = true
		ns.db.profile.prompt.queueRows = 3
		ns.Prompt:ApplyStyle()
		owe(ns, ANNA)
		tick(ns)
	end },
	{ key = "preview", title = "Preview", at = 0.85, setup = function(ns)
		boot(ns, {})
		Mock.optionsOpen = true
		ns.Prompt:ToggleTest()
		FrameTree.settle()
	end },
	{ key = "unlocked", title = "Unlocked to drag", setup = function(ns)
		boot(ns, OWED)
		ns.db.profile.prompt.locked = false
		ns.Prompt:ApplyStyle()
		tick(ns)
	end },
	{ key = "framed", title = "Look: framed", at = 0.85, setup = withPrompt(function(p)
		p.style = "framed"
	end) },
	{ key = "minimal", title = "Look: minimal", at = 0.85, setup = withPrompt(function(p)
		p.style = "minimal"
	end) },
	{ key = "stripe", title = "Reason colour: stripe", at = 0.85, setup = withPrompt(function(p)
		p.accentMode = "stripe"
	end) },
	{ key = "both", title = "Reason colour: both", at = 0.85, setup = withPrompt(function(p)
		p.accentMode = "both"
	end) },
	{ key = "noaccent", title = "Reason colour: neither", at = 0.85, setup = withPrompt(function(p)
		p.accentMode = "off"
	end) },
	{ key = "accent", title = "One accent colour", at = 0.85, setup = withPrompt(function(p)
		p.accentByReason = false
		p.accentColor = { 0.85, 0.35, 0.75, 1 }
	end) },
	{ key = "lightpanel", title = "A light panel colour", at = 0.85, setup = withPrompt(function(p)
		p.bgColor = { 0.86, 0.84, 0.78, 0.92 }
		p.fontColor = { 0.10, 0.10, 0.12, 1 }
	end) },
	-- The same panel with the text colour left alone, which is what nearly
	-- everybody who picks a light panel does: the text has to find its own way
	-- to dark.
	{ key = "lightauto", title = "Light panel, text colour untouched", at = 0.85,
		setup = withPrompt(function(p)
			p.bgColor = { 0.86, 0.84, 0.78, 0.92 }
		end) },
	-- Neither light nor dark: the panel colour where the choice between light
	-- and dark text is closest.
	{ key = "midpanel", title = "A mid-blue panel", at = 0.85, setup = withPrompt(function(p)
		p.bgColor = { 0.30, 0.45, 0.80, 0.92 }
	end) },
	-- No panel over a bright world: snow, a lit field, a white wall. The dusk
	-- behind every other picture is the easy case for white text.
	{ key = "minimal-bright", title = "Look: minimal, over a bright world", at = 0.85,
		backdrop = "bright", setup = withPrompt(function(p)
			p.style = "minimal"
		end) },
	-- No panel with the list up, over both worlds: the words after each name
	-- carry a grey of their own, and it is the one the look has to reach.
	{ key = "minimal-list", title = "Look: minimal, list shown", at = 0.85, setup = function(ns)
		Mock.groupSize = 2
		partyIsParty()
		boot(ns, { party1 = { "Gwen", "Hollow" }, nameplate1 = ANNA_UNIT,
			nameplate2 = { "Brannoc", "Vale" }, nameplate3 = { "Corwin", "Ash" } })
		ns.db.profile.prompt.style = "minimal"
		ns.db.profile.prompt.showQueue = true
		ns.db.profile.prompt.queueRows = 3
		ns.Prompt:ApplyStyle()
		owe(ns, ANNA)
		tick(ns)
	end },
	{ key = "minimal-list-bright", title = "Look: minimal, list shown, bright world", at = 0.85,
		backdrop = "bright", setup = function(ns)
		Mock.groupSize = 2
		partyIsParty()
		boot(ns, { party1 = { "Gwen", "Hollow" }, nameplate1 = ANNA_UNIT,
			nameplate2 = { "Brannoc", "Vale" }, nameplate3 = { "Corwin", "Ash" } })
		ns.db.profile.prompt.style = "minimal"
		ns.db.profile.prompt.showQueue = true
		ns.db.profile.prompt.queueRows = 3
		ns.Prompt:ApplyStyle()
		owe(ns, ANNA)
		tick(ns)
	end },
	-- The colour-blind palette, with the list up so three reasons are on
	-- screen at once.
	{ key = "palette", title = "Colour-blind palette, list shown", at = 0.85, setup = function(ns)
		Mock.groupSize = 2
		partyIsParty()
		boot(ns, { party1 = { "Gwen", "Hollow" }, nameplate1 = ANNA_UNIT,
			nameplate2 = { "Brannoc", "Vale" } })
		ns.db.profile.prompt.showQueue = true
		ns.db.profile.prompt.queueRows = 3
		ns.db.profile.prompt.reasonPalette = "colourblind"
		ns.Prompt:ApplyStyle()
		owe(ns, ANNA)
		tick(ns)
	end },
	{ key = "round", title = "Round icon", at = 0.85, setup = withPrompt(function(p)
		p.roundIcon = true
	end) },
	-- The looks from Looks/ are the default now; the one that was, drawn by
	-- name so it is still seen.
	{ key = "glass", title = "Look: glass", at = 0.85, setup = withPrompt(function(p)
		p.style = "glass"
	end) },
	-- Arcane, as a player who picks it sees it: a key bound for its keycap and
	-- the favour's clock part-run. (--style arcane --key F draws every state
	-- in it.)
	{ key = "arcane", title = "Look: arcane", at = 0.85, setup = arcane() },
	{ key = "arcane-round", title = "Look: arcane, round icon", at = 0.85, setup = arcane(function(p)
		p.roundIcon = true
	end) },
	{ key = "arcane-combat", title = "Look: arcane, held in combat", at = 0.85, setup = arcane(nil, nil,
		fight) },
	{ key = "arcane-queue", title = "Look: arcane, list shown", at = 0.85, setup = arcane(function(p)
		p.showQueue = true
		p.queueRows = 3
	end, { party1 = { "Gwen", "Hollow" }, nameplate1 = ANNA_UNIT,
		nameplate2 = { "Brannoc", "Vale" }, nameplate3 = { "Corwin", "Ash" } }) },
	{ key = "arcane-noicon", title = "Look: arcane, icon off, list shown", at = 0.85,
		setup = arcane(function(p)
			p.showIcon = false
			p.showQueue = true
			p.queueRows = 3
		end, { party1 = { "Gwen", "Hollow" }, nameplate1 = ANNA_UNIT,
			nameplate2 = { "Brannoc", "Vale" }, nameplate3 = { "Corwin", "Ash" } }) },
	{ key = "arcane-light", title = "Look: arcane, a light panel, list shown", at = 0.85,
		setup = arcane(function(p)
			p.bgColor = { 0.86, 0.84, 0.78, 0.92 }
			p.showQueue = true
			p.queueRows = 3
		end, { party1 = { "Gwen", "Hollow" }, nameplate1 = ANNA_UNIT,
			nameplate2 = { "Brannoc", "Vale" }, nameplate3 = { "Corwin", "Ash" } }) },
	{ key = "hover", title = "The cursor on the panel", at = 0.3, setup = function(ns)
		boot(ns, OWED)
		owe(ns, ANNA)
		tick(ns)
		local button = ns.Prompt:GetButton()
		if button.scripts.OnEnter then button.scripts.OnEnter(button) end
	end },
	{ key = "list-above", title = "Queue list above the panel", at = 0.85, lift = 34, setup = function(ns)
		Mock.groupSize = 2
		partyIsParty()
		-- Low on the screen, where the list hangs over the panel.
		Mock.promptCentreY = 120
		boot(ns, { party1 = { "Gwen", "Hollow" }, nameplate1 = ANNA_UNIT,
			nameplate2 = { "Brannoc", "Vale" }, nameplate3 = { "Corwin", "Ash" } })
		ns.db.profile.prompt.showQueue = true
		ns.db.profile.prompt.queueRows = 3
		ns.Prompt:ApplyStyle()
		owe(ns, ANNA)
		tick(ns)
	end },
	{ key = "one-line", title = "Second line off", at = 0.85, setup = withPrompt(function(p)
		p.showSub = false
		p.height = 32
	end) },
	{ key = "no-icon", title = "Icon off", at = 0.85, setup = withPrompt(function(p)
		p.showIcon = false
	end) },
	{ key = "small-size", title = "180 x 40, 11 pt, icon 26", at = 0.85, setup = withPrompt(function(p)
		p.width, p.height, p.fontSize, p.iconSize = 180, 40, 11, 26
	end) },
	{ key = "large-size", title = "320 x 58, 17 pt, icon 40", at = 0.85, setup = withPrompt(function(p)
		p.width, p.height, p.fontSize, p.iconSize = 320, 58, 17, 40
	end) },
	-- The ends of the sliders, with the count chip up (two owed): the name keeps
	-- room between the icon and the chip (Prompt/Text.lua, PlaceLines).
	{ key = "narrow-big", title = "80 x 36, 24 pt, two owed", at = 0.85, setup = function(ns)
		boot(ns, { nameplate1 = ANNA_UNIT, nameplate2 = { "Bert", "Beside" } })
		local p = ns.db.profile.prompt
		p.width, p.height, p.fontSize, p.iconSize = 80, 36, 24, 24
		p.showIcon, p.showCount = true, true
		ns.Prompt:ApplyStyle()
		owe(ns, ANNA)
		owe(ns, "Bert Beside")
		tick(ns)
	end },
	{ key = "tall-narrow", title = "140 x 120, 13 pt", at = 0.85, setup = withPrompt(function(p)
		p.width, p.height, p.fontSize, p.iconSize = 140, 120, 13, 30
	end) },
	-- A key bound to the prompt, which a look may show on the panel.
	{ key = "keybound", title = "A key bound to the prompt", at = 0.85, setup = function(ns)
		Mock.bindings = { ["SHIFT-F"] = "CLICK MannersPrompt:LeftButton" }
		boot(ns, OWED)
		owe(ns, ANNA)
		tick(ns)
	end },
	-- A favour most of the way to forgotten: the time left to return it.
	{ key = "clock", title = "A favour with a third of its time left", at = 0.85, setup = function(ns)
		boot(ns, OWED)
		local window = ns.db.profile.timing.reciprocateWindow or 300
		ns.owed[ANNA] = { expires = GetTime() + window, at = GetTime() - window * 2, class = "PRIEST" }
		ns.owed[ANNA].expires = GetTime() + window / 3
		ns.owed[ANNA].at = GetTime() - window * 2 / 3
		tick(ns)
	end },
	{ key = "combat-bright", title = "Held in combat, over a bright world", at = 0.85,
		backdrop = "bright", setup = function(ns)
		boot(ns, OWED)
		owe(ns, ANNA)
		tick(ns)
		fight(ns)
	end },
	-- A mage on the panel, and a mage's own buff, in the client's class colour.
	{ key = "mage-target", title = "A mage as your target, names by class", at = 0.85, setup = function(ns)
		Mock.unitClass = "MAGE"
		boot(ns, { target = { "Tamsin", "Reed" } })
		tick(ns)
	end },
	{ key = "mage-self", title = "A mage's own buff", at = 0.85, setup = function(ns)
		boot(ns, {})
		Mock.playerHeld = {}
		ns.ForgetUnitAuras(ns.plain(UnitGUID("player")))
		tick(ns)
	end },
	-- One line with people waiting: the count chip on the one line.
	{ key = "one-line-count", title = "Second line off, three more waiting", at = 0.85, setup = function(ns)
		Mock.groupSize = 2
		partyIsParty()
		boot(ns, { party1 = { "Gwen", "Hollow" }, nameplate1 = ANNA_UNIT,
			nameplate2 = { "Brannoc", "Vale" }, nameplate3 = { "Corwin", "Ash" } })
		ns.db.profile.prompt.showSub = false
		ns.db.profile.prompt.height = 32
		ns.Prompt:ApplyStyle()
		owe(ns, ANNA)
		tick(ns)
	end },
	-- One line, and the buff lands: the name line has to say so.
	{ key = "one-line-success", title = "Second line off, a buff that landed", at = 0.28,
		setup = function(ns)
		boot(ns, OWED)
		ns.db.profile.prompt.showSub = false
		ns.db.profile.prompt.height = 32
		ns.Prompt:ApplyStyle()
		owe(ns, ANNA)
		tick(ns)
		ns.Prompt:ShowOutcome("cast", ANNA, ns.L["favour returned"])
		FrameTree.settle()
	end },
	-- 13 pt at 40 tall: two lines on glass, so two lines here as well.
	{ key = "h40", title = "40 tall at 13 pt", at = 0.85, setup = withPrompt(function(p)
		p.height = 40
	end) },
	-- A panel made nearly clear, over snow: the text has to carry itself.
	{ key = "clear-bright", title = "A nearly clear panel over a bright world", at = 0.85,
		backdrop = "bright", setup = withPrompt(function(p)
			p.bgColor = { 0.04, 0.04, 0.06, 0.1 }
		end) },
	{ key = "calm-owed", title = "Somebody buffed you, Effects: Calm", at = 0.85, setup = function(ns)
		boot(ns, OWED)
		ns.db.profile.prompt.effects = "calm"
		owe(ns, ANNA)
		tick(ns)
	end },
	{ key = "small", title = "Scale 0.7", at = 0.85, setup = withPrompt(function(p)
		p.scale = 0.7
	end) },
	{ key = "large", title = "Scale 1.6", at = 0.85, setup = withPrompt(function(p)
		p.scale = 1.6
	end) },
	-- The prompt coming up for a favour: the two rules of light drawing out
	-- from the icon along the panel's edges while it rises, the words a beat
	-- behind (Prompt/Effects.lua, PlayIntro). The panel is taken down and
	-- brought back by the next scan so the entrance is the last thing done;
	-- --strip 0.05,0.15,0.30,0.60 is the film of it.
	{ key = "entrance", title = "The prompt coming up", at = 0.12, setup = function(ns)
		boot(ns, OWED)
		owe(ns, ANNA)
		tick(ns)
		Mock.advance(2)
		FrameTree.settle()
		ns.Prompt:GetButton():Hide()
		ns.addon:Tick()
	end },
	-- The same for a stranger, in the grey of a passer-by's reason.
	{ key = "entrance-stranger", title = "The prompt coming up for a stranger", at = 0.12, setup = function(ns)
		boot(ns, STRANGER)
		tick(ns)
		Mock.advance(2)
		FrameTree.settle()
		ns.Prompt:GetButton():Hide()
		ns.addon:Tick()
	end },
}

-- Any extra states a newer addon adds, by key, so an old and a new tree can be
-- asked for the same list and the one that lacks a state simply leaves a gap.
function R.find(key)
	for _, s in ipairs(R.states) do
		if s.key == key then return s end
	end
end

function R.keys()
	local out = {}
	for i, s in ipairs(R.states) do out[i] = s.key end
	return out
end

-- One state, drawn: the tree under UIParent, the button's id so the picture
-- can be framed on it, and the clock the animations are to be read at. `dress`:
-- Lua that gives a function(ns), run on the prompt before the tree is read
-- (make_card_cutouts.py).
function R.run(key, atOverride, dress)
	local state = R.find(key)
	if not state then return nil end
	local ns = load()
	local ok, err = pcall(state.setup, ns)
	UnitExists = realUnitExists
	UnitInParty, UnitInSubgroup = realInParty, realInSubgroup
	if not ok then error("state " .. key .. ": " .. tostring(err)) end
	-- The clock is taken to the moment of the picture and the one-shots that
	-- have run out by then are finished, as the client finishes them: their
	-- OnFinished parks each where the addon wants it. Left playing, the
	-- renderer would draw them at their last frame instead -- a fade the
	-- addon then sets somewhere else drawn brighter than it is.
	-- `atOverride` (--at) moves the picture along the animation.
	if type(atOverride) ~= "number" or atOverride < 0 then atOverride = nil end
	Mock.advance(atOverride or state.at or 0)
	FrameTree.settle()
	if dress then assert(loadstring(dress))()(ns) end
	return R.snap(ns, state)
end

-- What the states are built from, for a tool that drives one loaded addon
-- through several pictures of its own (tools/audit_look_contrast.py), with
-- R.snap for each.
R.helpers = {
	load = load, boot = boot, owe = owe, tick = tick, fight = fight, people = people, partyIsParty = partyIsParty,
	-- The mock's own answers put back, as R.run does after a state.
	restore = function()
		UnitExists = realUnitExists
		UnitInParty, UnitInSubgroup = realInParty, realInSubgroup
	end,
}

-- A driver of its own, run in this Lua and handed R and its arguments.
function R.drive(path, ...)
	local chunk = assert(loadfile(path))
	return chunk(R, ...)
end

-- The tree as it stands, with what the picture needs beside it. `state`: the
-- picture's title, backdrop and lift, all optional.
function R.snap(ns, state)
	state = state or {}
	-- Art that moves by its texture coordinates (Looks/Flow.lua) is written as
	-- it stands at that moment: the mock runs no OnUpdate.
	if ns.Looks and ns.Looks.Flow then ns.Looks.Flow.TickAll(GetTime()) end
	local button = ns.Prompt:GetButton()
	-- The texture the prompt's spell icon is drawn into, which every look
	-- places and shapes for itself (tools/make_look_previews.py records it).
	local regions = ns.Prompt:Regions()
	local icon = regions.icon
	-- The prompt's two lines, whose rectangles, faces and colours the picker's
	-- cards lay live text at (tools/make_look_previews.py records them), and the
	-- face the prompt writes in when a look has none of its own.
	local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
	local profile = ns.db and ns.db.profile and ns.db.profile.prompt
	local defaultFont = LSM and profile and LSM:Fetch("font", profile.font) or STANDARD_TEXT_FONT
	return {
		tree = FrameTree.snapshot(UIParent),
		button = button and button._serial,
		icon = icon and icon._serial,
		name = regions.name and regions.name._serial,
		sub = regions.sub and regions.sub._serial,
		-- The count beside the lines and the list's names, which the contrast
		-- audit tells apart from a look's own tags.
		count = regions.count and regions.count._serial,
		rows = (function()
			local out = {}
			for i, row in ipairs(regions.rows or {}) do out[i] = row._serial end
			return out
		end)(),
		-- How wide the reason line's words measure to the prompt, which is
		-- what a look that sets them in a tag of their own (Luxe) sized the
		-- tag from: the tool reads how far the tag reaches past the words.
		subWidth = regions.sub and regions.sub.GetStringWidth and regions.sub:GetStringWidth() or nil,
		defaultFont = defaultFont,
		now = Mock.now,
		title = state.title,
		locale = locale,
		backdrop = state.backdrop,
		lift = state.lift,
		screen = { width = 1600, height = Mock.screenHeight or 1000 },
		errors = ns.errors and #ns.errors or 0,
		firstError = ns.errors and ns.errors[1] and (tostring(ns.errors[1].where) .. " -> "
			.. tostring(ns.errors[1].err)) or nil,
	}
end

return R
