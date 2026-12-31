-- Manners -- options window: the page in the content area. Its sections and
-- rows, which of them show, pairs and columns measured in the
-- player's language, the folds and their gold dots.
--
-- Each page's rows are built the first time it is opened and kept: switching
-- pages hides one set and shows another, and a repaint re-reads values and
-- moves rows, never rebuilds them, so a slider being dragged or a box being
-- typed in is never pulled out from under the player.

local _, ns = ...
local L = ns.L
local UI = ns.WindowUI

local PAD_LEFT, PAD_RIGHT, PAD_TOP, PAD_BOTTOM = 28, 28, 18, 28
-- Over and under a part drawn over the whole width (UI.WholePart).
local PAD_WHOLE = 12
-- The page's width: the window's, less the sidebar, the bar and the padding.
-- Worked out again at every layout, since the window can be resized
-- (Window.lua, UI.Resized).
local function ContentWidth() return UI.WIDTH - UI.SIDEBAR - 13 - PAD_LEFT - PAD_RIGHT end
local CONTENT_W = ContentWidth()
local GAP, ROW_GAP, SECTION_GAP, INDENT = 18, 6, 10, 16
-- Columns: a page wide enough for two columns of MIN_COLUMN flows its sections
-- into two, and into three when there is room for three (UI.ColumnsFor). The
-- usual 1100 window is one column of 815. COLUMN_W is the
-- width of the column being laid out, the page's own while there is one.
-- A page with fewer sections than columns does not stretch them past
-- MAX_COLUMN: a line of text that long is hard to read back.
local COLUMN_GAP, MIN_COLUMN, MAX_COLUMN, MAX_COLUMNS = 28, 420, 760, 3
local COLUMN_W = CONTENT_W
-- Every row placed in the paint under way carries its number, so the columns
-- move only what this paint laid out.
local stamp = 0
local C = UI.C

-- path -> { page, sec, e }, for every placed control and note
local where = {}
local models = {}
-- While a sub-division is in view (Layout.lua, `subpages`), its folds are
-- drawn open under their titles, with no caption over them.
local flat = false
local NONE = {}

-- A fold with a switch or two left of it in the simple view, drawn open there
-- too (Layout.lua, simpleOpen): a service's own switch behind a click would
-- be hidden for nothing.
local function OpenInSimple(sec)
	return sec.def.simpleOpen == true and ns.MenuView() == "simple"
end

-- Whether a section is drawn as a fold: its button, shut until it is pressed.
local function AsFold(sec)
	return sec.fold and not flat and not OpenInSimple(sec)
end

-- page id -> the key of the sub-division last chosen on it, for the session
-- (a /reload forgets it); nil is All, the whole page.
UI.subOf = UI.subOf or {}

---------------------------------------------------------------------------
-- the page model: sections and entries, no frames
---------------------------------------------------------------------------

local function KindOf(item, entry)
	if entry.composite then return entry.composite end
	if entry.widget then return entry.widget end
	local t = item.def.type
	if t == "input" and item.def.multiline then return "multiline" end
	return t
end

local function IsNote(item)
	local t = item.def.type
	return t == "description" or t == "header"
end

-- A placed item's layout entry, with how the layout draws it as a note (its
-- `notes` table: grey, or a grey block) folded into a copy.
local function EntryLayout(raw)
	local entry = type(raw) == "table" and raw or { raw }
	local look = type(entry[1]) == "string" and (UI.Layout().notes or {})[entry[1]]
	if type(look) ~= "table" then return entry end
	local out = {}
	for k, v in pairs(entry) do out[k] = v end
	for k, v in pairs(look) do out[k] = v end
	return out
end

-- One placed item: a control or a note, or the never-offer composite, which
-- is one row built from several definitions.
local function Entry(raw, sec)
	local entry = EntryLayout(raw)
	local e = { layout = entry, sec = sec }
	if entry.composite then
		e.subs = {}
		for _, path in ipairs(entry.ids or {}) do
			local sub = UI.Item(path, entry)
			if sub then e.subs[#e.subs + 1] = sub end
		end
		if #e.subs == 0 then return nil end
		e.item, e.path, e.kind, e.isControl = e.subs[1], e.subs[1].path, entry.composite, true
		return e
	end
	e.path = entry[1]
	e.item = UI.Item(e.path, entry)
	if not e.item then return nil end
	e.kind = KindOf(e.item, entry)
	e.isControl = not IsNote(e.item)
	e.standIn = entry.standIn and true or false
	return e
end

-- How many steps in the layout indents a row: `indent = true` one, `indent =
-- 2` two (a choice that belongs to a switch which is itself indented).
local function Level(e)
	local n = e.layout.indent
	if not n then return 0 end
	return n == true and 1 or tonumber(n) or 1
end

-- The page's sub-divisions from the layout's `subpages`: each the sections
-- it names, in the page's order, each section in one at most (sec.sub). A key
-- the page does not have is passed over; an entry left with none is dropped.
local function Subdivide(m)
	m.subs = {}
	local byKey = {}
	for _, sec in ipairs(m.sections) do byKey[sec.key] = sec end
	for _, def in ipairs(m.page and m.page.subpages or {}) do
		local sub = { def = def, key = def[1], secs = {}, page = m.id }
		for _, key in ipairs(def) do
			local sec = byKey[key]
			if sec and not sec.sub then sec.sub = sub end
		end
		for _, sec in ipairs(m.sections) do
			if sec.sub == sub then sub.secs[#sub.secs + 1] = sec end
		end
		if #sub.secs > 0 then m.subs[#m.subs + 1] = sub end
	end
end

-- A page's sections and entries, made once. Controls the model does not have
-- for this character are left out.
function UI.Model(id)
	local m = models[id]
	if m then return m end
	local page = UI.Layout().pages[id]
	m = { id = id, page = page, sections = {} }
	for si, s in ipairs(page and page.sections or {}) do
		local sec = { def = s, key = s.key or (id .. "." .. si), fold = s.fold and true or false,
			entries = {}, hasControls = false, page = id }
		sec.span = (UI.Layout().spans or {})[sec.key] and true or false
		sec.headerItem = UI.Item(s.header)
		-- A section of settings that belong to a switch drawn as a card over it (`under`):
		-- its rows go with that switch, as rows indented under one do.
		local owner = s.under and UI.Item(s.under)
		if owner then sec.owner = { path = s.under, item = owner, kind = "toggle", level = -1, sec = sec, layout = {} } end
		for _, raw in ipairs(s.items or {}) do
			local e = Entry(raw, sec)
			if e then
				-- What the row is indented under: the nearest row above it that
				-- is further out (UnderOff).
				e.level = Level(e)
				e.parent = sec.owner
				for k = #sec.entries, 1, -1 do
					if e.level == 0 then break end
					if sec.entries[k].level < e.level then
						e.parent = sec.entries[k]
						break
					end
				end
				sec.entries[#sec.entries + 1] = e
				sec.hasControls = sec.hasControls or e.isControl
				-- A second drawing of switches that have their own page (`again`, the Extras
				-- cards): that page is where they are.
				if not e.layout.again then where[e.path] = { page = id, sec = sec, e = e } end
				for _, sub in ipairs(not e.layout.again and e.subs or {}) do
					where[sub.path] = where[sub.path] or { page = id, sec = sec, e = e }
				end
			end
		end
		m.sections[#m.sections + 1] = sec
	end
	Subdivide(m)
	models[id] = m
	return m
end

-- Which page a control is placed on.
function UI.PageOf(path)
	if not where[path] then
		for id in pairs(UI.Layout().pages) do UI.Model(id) end
	end
	local w = where[path]
	return w and w.page or nil
end

function UI.Where(path)
	UI.PageOf(path)
	return where[path]
end

-- A switch's value as the window reads any; one that throws reads as on, so
-- nothing is hidden on the strength of a rule that failed.
local function SwitchedOff(item)
	local ok, value = pcall(ns.WindowBind.Value, item)
	return ok and value ~= true
end

-- The switch a row is indented under, while that switch is off and has made
-- the row useless: a sub-option is not drawn under a switch that is off, where
-- it used to stand greyed out. Going by the layout's indents, up through every
-- row it is under (a choice under a dropdown under a switch): the first switch
-- on the way that is on screen and off. A control goes only while its own rule
-- greys it too -- the model decides what a switch governs, so the pause before
-- a /thank stays while the whisper that shares it is on -- and a note goes
-- with its switch.
-- A row that belongs to more than one switch (the layout's `needs`) goes the
-- same way once every one of them is off: the first on screen is the one to
-- turn on.
local function UnderOff(e)
	local needs = e.layout.needs
	if not (e.parent or needs) or e.subs then return nil end
	if e.isControl and not UI.Disabled(e.item) then return nil end
	if needs then
		local first
		for _, path in ipairs(needs) do
			local w = UI.Where(path)
			if w and not UI.Hidden(w.e.item) then
				if not SwitchedOff(w.e.item) then return nil end
				first = first or w.e
			end
		end
		if first then return first end
	end
	local p = e.parent
	while p do
		if p.kind == "toggle" and not UI.Hidden(p.item) and SwitchedOff(p.item) then return p end
		p = p.parent
	end
	return nil
end

-- Whether an entry is shown by its own rules and its tab's. A composite is
-- shown while any of its controls is. A rule that throws hides its entry
-- (UI.Hidden).
local function ShownByModel(e)
	-- A submenu's row is there while one of the rows it holds is.
	if e.layout.members then
		for _, path in ipairs(e.layout.members) do
			local w = where[path]
			if w and ShownByModel(w.e) then return not UI.Hidden(e.item) end
		end
		return false
	end
	if e.subs then
		for _, sub in ipairs(e.subs) do
			-- A composite of notes (`shownByNotes`) is shown while one of them is.
			if (e.layout.shownByNotes or not IsNote(sub)) and not UI.Hidden(sub) then return true end
		end
		return false
	end
	return not UI.Hidden(e.item)
end

-- Whether the simple view leaves an entry out: on, the page not one drawn
-- whole, and the entry (for a composite, every control of it) not on the
-- short list (Layout.lua, `simple`). Never the view's own lines.
-- `ever`: whether it would, whichever view is on.
local function SimpleHides(e, ever)
	if e.chrome or not ever and ns.MenuView() ~= "simple" then return false end
	local simple = UI.Layout().simple
	if type(simple) ~= "table" or (simple.pages or {})[e.sec.page] then return false end
	local keep = simple.items or {}
	if e.subs then
		for _, sub in ipairs(e.subs) do
			if keep[sub.path] then return false end
		end
		return true
	end
	-- Or kept only while something is so: a function that says it.
	local kept = keep[e.path]
	if type(kept) == "function" then kept = kept() end
	return not kept
end

-- ...and by the window's: on the short list while the simple view is on, and
-- not under a switch that is off.
local function Shown(e)
	if not ShownByModel(e) then return false end
	if SimpleHides(e) then return false end
	-- A row of a submenu is drawn while the submenu is open.
	local sub = e.layout.submenu
	if sub and not UI.State().open[ns.WindowWidgets.SubKey(sub)] then return false end
	return UnderOff(e) == nil
end
UI.EntryShown = Shown

-- Whether a control is one the simple view is leaving out now.
function UI.HiddenBySimple(path)
	local w = UI.Where(path)
	return w ~= nil and ShownByModel(w.e) and SimpleHides(w.e)
end

-- Whether the simple view would leave a control out, shown by its own rule
-- or not: for a search result that leads to it through its switch.
function UI.OffShortList(path)
	local w = UI.Where(path)
	return w ~= nil and SimpleHides(w.e)
end

-- The switch to turn on first for a control the model shows and the window
-- does not draw (UnderOff), or nil: for the search, which finds the control
-- and opens its switch.
function UI.SwitchFor(path)
	local w = UI.Where(path)
	if not w or w.e.path ~= path or not ShownByModel(w.e) then return nil end
	local p = UnderOff(w.e)
	return p and p.item or nil
end

-- A page is there while one of its controls is shown. Notes never keep it
-- there, and their rules are never asked for a page not open.
function UI.PageVisible(id)
	for _, sec in ipairs(UI.Model(id).sections) do
		for _, e in ipairs(sec.entries) do
			if e.isControl and ShownByModel(e) then return true end
		end
	end
	return false
end

-- ...and in the sidebar while one of them is on the simple view's short list
-- too: a page it leaves nothing of goes from the sidebar, and search still
-- finds what is on it.
function UI.PageListed(id)
	for _, sec in ipairs(UI.Model(id).sections) do
		for _, e in ipairs(sec.entries) do
			if e.isControl and ShownByModel(e) and not SimpleHides(e) then return true end
		end
	end
	return false
end

-- A titled section's icon (Layout.lua, SECTION_ICONS): a texture path or a
-- file id, or a function giving one (a live spell's icon, with its fallback).
-- Nil for none, or for a function that throws or answers nothing.
local function SectionIcon(def)
	local icon = def.icon
	if type(icon) == "function" then
		local ok, got = pcall(icon)
		icon = ok and ns.plain(got) or nil
	end
	if type(icon) == "number" or (type(icon) == "string" and icon ~= "") then return icon end
	return nil
end

-- Whether every control the section shows is greyed out: its icon is dimmed
-- then, as a row's own icon is (Widgets.lua, the switch's Refresh).
local function SectionOff(sec)
	local any = false
	for _, e in ipairs(sec.entries) do
		if e.isControl and e.visible then
			if not UI.Disabled(e.item) then return false end
			any = true
		end
	end
	return any
end

-- The note rule: a section shows while a control in it does. A
-- note keeps it only when it stands in for a hidden control, or when the
-- section holds no controls at all; any other note is attached and never
-- keeps a section by itself.
local function Judge(sec)
	local control, standIn, note = false, false, false
	for _, e in ipairs(sec.entries) do
		e.visible = Shown(e)
		if e.visible then
			if e.isControl then
				control = true
			elseif e.standIn then
				standIn = true
			else
				note = true
			end
		end
	end
	sec.visible = control or standIn or (note and not sec.hasControls)
	-- A module's switch stands in the short list, at one place for all of them. Its page
	-- shows it too only while the module is off, its change waits for a reload, or the
	-- search was asked for it (UI.Reveal), until the page is left.
	if sec.def.lead and UI.leadSought ~= sec.def.lead and not UI.ModuleOff(sec.def.lead) and not UI.ModuleWaits(sec.def.lead) then sec.visible = false end
	-- Its icon, read with the rows, so a reflow asks nothing again.
	sec.iconTex = sec.visible and sec.def.icon ~= nil and SectionIcon(sec.def) or nil
	sec.iconDim = sec.iconTex ~= nil and SectionOff(sec)
	return sec.visible
end

---------------------------------------------------------------------------
-- the gold dot on a fold: something inside differs from default
---------------------------------------------------------------------------

-- The profile fields each foldable control writes. Only controls shown now
-- count, so a reason text a hunter cannot see does not light the dot.
local FIELDS = {
	["who.target"] = { { "priority", "target" } },
	["who.friends"] = { { "priority", "friends" } },
	["who.readyCheck"] = { { "priority", "readyCheck" } },
	["who.revived"] = { { "priority", "revived" } },
	["who.selfFirst"] = { { "priority", "self" } },
	-- Other people's buffs (Who to buff).
	["who.leaveBlessed"] = { { "buff", "leaveBlessed" } },
	["who.ownHoldMoving"] = { { "ownBuffs", "holdMoving" } },
	["who.ownFoodOutside"] = { { "ownBuffs", "foodOutside" } },
	["who.ownApartName"] = { { "ownBuffs", "apartName" } },
	["who.spareFishBowl"] = { { "buff", "spareFishBowl" } },
	["who.neverFishBowl"] = { { "buff", "neverFishBowl" } },
	["who.spareCamp"] = { { "buff", "spareCamp" } },
	-- Start here: the chat window Manners' lines go to.
	["general.chatFrame"] = { { "chat", "frame" } },
	["advanced.retryCooldown"] = { { "timing", "retryCooldown" } },
	["advanced.skipSeconds"] = { { "timing", "skipSeconds" } },
	["advanced.ownSkipMinutes"] = { { "timing", "ownSkipMinutes" } },
	["advanced.ownSkipChoices"] = { { "timing", "ownSkipChoices" } },
	["advanced.scanInterval"] = { { "timing", "scanInterval" } },
	["advanced.restoreTarget"] = { { "filters", "restoreTarget" } },
	["advanced.x"] = { { "prompt", "x" }, { "prompt", "point" }, { "prompt", "relPoint" } },
	["advanced.y"] = { { "prompt", "y" }, { "prompt", "point" }, { "prompt", "relPoint" } },
}
for _, key in ipairs({ "format", "reasonTarget", "reasonOwed", "reasonAsked", "reasonSelf", "reasonGroup",
	"reasonNearby", "reasonRefresh", "reasonUnknown" }) do
	FIELDS["advanced." .. key] = { { "prompt", key } }
end
for _, key in ipairs({ "font", "fontSize", "fontColor", "classColor", "showSub", "showIcon", "iconSize",
	"roundIcon", "iconFrame", "textShadow", "showCooldown", "showCount", "showQueue", "queueRows", "clickRows",
	-- Look's Tooltip and This window, folds since 1.12.
	"tooltip", "tooltipPosition", "peekOnChange" }) do
	FIELDS["appearance." .. key] = { { "prompt", key } }
end
-- Look's colours (Style), a fold too: its dot says a colour is not the look's own.
-- Not accentMode: on a look with one place for the colour its box shows that one
-- whatever is saved, so its own getter says whether it differs (UI.IsChanged).
for _, key in ipairs({ "bgColor", "accentByReason", "accentColor" }) do
	FIELDS["appearance." .. key] = { { "prompt", key } }
end
-- The pane's width and height, in Exact position's fold with where it sits.
for _, key in ipairs({ "width", "height" }) do
	FIELDS["appearance." .. key] = { { "prompt", key } }
end

local function Profile() return ns.db.profile end

-- The food family's spell keys: ownBuffs.leave holds the ticks of both Never
-- remind me about lists, the food's (who.own_leave_food) and the rest's.
local function FoodKeys()
	local keys = {}
	for _, family in ipairs(ns.GetOwnFamilies and ns.GetOwnFamilies() or {}) do
		if family.food then
			for _, spell in ipairs(family.spells or {}) do keys[spell.key] = true end
		end
	end
	return keys
end

local function AnyTicked(ticks, only)
	for key, on in pairs(type(ticks) == "table" and ticks or {}) do
		if on == true and (only == nil or only[key]) then return true end
	end
	return false
end

-- The line set, by its definition rather than what the box shows: a set
-- other than Role-play, or the box no longer holding the set's own lines.
local function LinesChanged()
	local speech = Profile().speech
	local choice = speech.presetChoice or "roleplay"
	if choice ~= "roleplay" then return true end
	return ns.PhraseSetText ~= nil and speech.phrases ~= ns.PhraseSetText(choice)
end

-- Controls whose shown value is computed: a later layout that folds one
-- must use these, never the value the control displays.
local function CureModSaved(mod)
	local by = Profile().prompt.cureFightMods
	local mine = type(by) == "table" and ns.caps.class and by[ns.caps.class] or nil
	return type(mine) == "table" and mine[mod] ~= nil
end

local DIFFERS = {
	-- Shown as the size in use, which follows how many cards there are until one is chosen.
	["appearance.combatActionSize"] = function()
		for _, g in ipairs(Profile().moments.groups or {}) do
			if g.size ~= nil or g.sizes ~= nil then return true end
		end
		return false
	end,
	["appearance.combatActionGap"] = function()
		for _, g in ipairs(Profile().moments.groups or {}) do if g.gap ~= nil then return true end end
		return false
	end,
	["appearance.combatActionPerLine"] = function()
		for _, g in ipairs(Profile().moments.groups or {}) do if g.perLine ~= nil then return true end end
		return false
	end,
	["appearance.combatActionGroup"] = function() return false end,
	["appearance.posPreset"] = function() return ns.CurrentPositionPreset() ~= "bars" end,
	["general.quickWho"] = function() return ns.QuickSetup.Match(ns.QuickSetup.WHO) ~= "nearby" end,
	["general.quickVoice"] = function() return ns.QuickSetup.Match(ns.QuickSetup.VoiceList()) ~= "silent" end,
	["who.choice"] = function() return Profile().buff.choice ~= "auto" end,
	["who.skipRaidGroups"] = function() return next(Profile().filters.skipRaidGroups or {}) ~= nil end,
	["who.skipNearbyClasses"] = function() return next(Profile().filters.skipNearbyClasses or {}) ~= nil end,
	["who.own_leave"] = function()
		local foods = FoodKeys()
		for key, on in pairs(Profile().ownBuffs.leave or {}) do
			-- A food's tick is the food list's change, not this one's.
			if foods[key] then on = false end
			if on == true then return true end
		end
		return false
	end,
	["who.own_leave_food"] = function() return AnyTicked(Profile().ownBuffs.leave, FoodKeys()) end,
	["who.own_elixirkeep"] = function() return AnyTicked(Profile().ownBuffs.elixirKeep) end,
	["appearance.reasonPalette"] = function() return Profile().prompt.reasonPalette == "colourblind" end,
	["appearance.cureFightPlain"] = function() return CureModSaved("plain") end,
	["appearance.cureFightShift"] = function() return CureModSaved("shift") end,
	["appearance.cureFightCtrl"] = function() return CureModSaved("ctrl") end,
	["general.minimap"] = function() return Profile().minimap.hide == true end,
	["click.preset"] = LinesChanged,
	["click.phrases"] = LinesChanged,
}

-- Numbers within half a step, colours per component within 0.002 (alpha 1
-- when missing), anything else exactly.
local function Same(a, b, step)
	if type(a) == "number" and type(b) == "number" then
		return math.abs(a - b) <= (step and step / 2 or 1e-9)
	end
	if type(a) == "table" and type(b) == "table" then
		for i = 1, 4 do
			local x, y = a[i], b[i]
			if i == 4 then x, y = x == nil and 1 or x, y == nil and 1 or y end
			if type(x) ~= "number" or type(y) ~= "number" or math.abs(x - y) > 0.002 then return false end
		end
		return true
	end
	return a == b
end

-- The kinds of control that have a default to go back to.
local MARKED = { toggle = true, range = true, select = true, input = true, color = true }

-- A control with a getter of its own (a thank switch, battle.*, ask.*, the
-- group buffs, silentChat...) is compared with what that getter says of the
-- defaults: asked once per path, with the defaults put in the profile's
-- place for that one call, and kept (ownGet.defaults) until the profile changes
-- or a page is registered or rebuilt (UI.ForgetDefaults). A repaint then
-- only reads the control's value. Getters only read, so the swap is safe;
-- the stand-in reads from a copy, so a getter that writes anyway leaves the
-- real defaults alone, and the profile is put back even if one throws (the
-- pcall is the one-off ask's, never a repaint's).
--
-- A getter that never reads the profile in that call (a module's switch, the
-- class picked to set a blessing for, the profile pages' own choices) has no
-- profile default: asked once, it would only keep the value it had then.
-- Only switches, choices, sliders and colours: a text box's getter may build
-- its text from the whole profile (the share box, the bug report), and a
-- first-run picker reads which preset the profile matches; neither is a
-- value to go back to.
local ownGet = {
	KINDS = { toggle = true, select = true, range = true, color = true },
	SKIP = { ["general.firstWho"] = true, ["general.firstVoice"] = true },
	NONE = {},
	-- path -> { default } once asked, or NONE when its getter gave none.
	defaults = {},
	-- The copy of the defaults the stand-in reads, and whether it was read.
	copy = nil, read = false,
}

local function Copy(t)
	local out = {}
	for k, v in pairs(t) do out[k] = type(v) == "table" and Copy(v) or v end
	return out
end

-- The profile's stand-in: every read and write goes to the copy, and is noted.
ownGet.standIn = setmetatable({}, {
	__index = function(_, k) ownGet.read = true return ownGet.copy[k] end,
	__newindex = function(_, k, v) ownGet.read = true ownGet.copy[k] = v end,
})

function UI.ForgetDefaults()
	ownGet.defaults, ownGet.copy = {}, nil
end

-- A profile switched to, copied or reset may run other modules, and so other
-- getters (Core.lua, RefreshConfig).
do
	local api = _G.MannersAPI
	if api and api.RegisterCallback then api:RegisterCallback("ProfileChanged", function()
		UI.ForgetDefaults()
		ns.WindowWidgets.ForgetChoices()
		ns.WindowWidgets.StopCapture()
		ns.WindowWidgets.ForgetEdits()
		-- A reset question and the list of changed settings both belong to
		-- the old profile. Hiding the question answers No.
		local question = ns.WindowWidgets.Asking()
		if question and question:GetParent() == UI.frame then question:Hide() end
		if UI.LeaveSearch then UI.LeaveSearch() end
		-- A colour picker left up belongs to the profile it opened on.
		if ns.WindowWidgets.PickerUp() then _G.ColorPickerFrame:Hide() end
	end) end
end

-- A colour comes back as four numbers: kept as one table, as a default is.
local function Packed(def, a, b, c, d)
	if def.type ~= "color" then return a end
	if type(a) ~= "number" then return nil end
	return { a, b, c, d == nil and 1 or d }
end

local function OwnDefault(path, item)
	local known = ownGet.defaults[path]
	if known == nil then
		local Value, db = ns.WindowBind.Value, ns.db
		local real = db.profile
		ownGet.copy = ownGet.copy or Copy(ns.defaults.profile)
		ownGet.read = false
		db.profile = ownGet.standIn
		local ok, a, b, c, d = pcall(Value, item)
		db.profile = real
		-- A switch's default is often false: compared with nil, not tested.
		local want
		if ok and ownGet.read then want = Packed(item.def, a, b, c, d) end
		if want == nil then known = ownGet.NONE else known = { want } end
		ownGet.defaults[path] = known
	end
	if known == ownGet.NONE then return nil end
	return known[1]
end

local function OwnGetter(path, item)
	if ownGet.SKIP[path] or not ownGet.KINDS[item.def.type] then return nil end
	local want = OwnDefault(path, item)
	if want == nil then return nil end
	return want, Packed(item.def, ns.WindowBind.Value(item))
end

-- The profile default of a control, and the value it holds now; nil, nil when
-- it has none to go back to. A path with exactly one FIELDS entry, or a
-- control whose get is a shared getter (Options/Shared.lua, BOUND) and so
-- reads the profile table under the option's own key, or one with a getter
-- of its own (OwnGetter). A table default counts for a colour only.
local function Locate(path, item)
	local def = item and item.def
	if type(def) ~= "table" or not MARKED[def.type] then return nil end
	local p, defaults = Profile(), ns.defaults.profile
	local fields, section, key = FIELDS[path], nil, nil
	if fields then
		if #fields ~= 1 then return nil end
		section, key = fields[1][1], fields[1][2]
	else
		local bound = ns.OptionsPage.BOUND
		section = bound[def.get] or bound[def.getColor]
		-- One judged by its definition (DIFFERS) has no value to go back to.
		if not section then
			if DIFFERS[path] then return nil end
			return OwnGetter(path, item)
		end
		key = path:match("%.([^.]+)$")
		if not key then return nil end
	end
	local want = (defaults[section] or {})[key]
	if want == nil or (type(want) == "table" and def.type ~= "color") then return nil end
	-- A clamp to the prompt's size alone is not a change.
	if key == "iconSize" and type(want) == "number" and ns.IconCeiling then
		want = math.min(want, ns.IconCeiling(p.prompt))
	end
	return want, (p[section] or {})[key]
end

function UI.DefaultOf(path, item)
	return (Locate(path, item))
end

function UI.IsChanged(path, item)
	local want, have = Locate(path, item)
	if want == nil then return false end
	return not Same(have, want, item.def.step)
end

function UI.Differs(path, item)
	local differs = DIFFERS[path]
	if differs then return differs() and true or false end
	local p = Profile()
	local skip = path:match("^who%.offer_(.+)$")
	-- A buff that is off until it is ticked (Buffs.lua, optIn) differs ticked.
	if skip then return (p.buff.skip or {})[skip] == true or (p.buff.optIn or {})[skip] == true end
	local tanks = path:match("^who%.tank_(.+)$")
	if tanks then return (p.buff.tanksOnly or {})[tanks] == true or (p.buff.meOnly or {})[tanks] == true end
	-- Offer to under a buff (Buffs.lua, meChoice): My group or Only me differs.
	local held = path:match("^who%.me_(.+)$")
	if held then return (p.buff.groupHeld or {})[held] == true or (p.buff.meOnly or {})[held] == true end
	local inside = path:match("^who%.notMeInside_(.+)$")
	if inside then return (p.buff.notMeInside or {})[inside] == true end
	local petOut = path:match("^who%.notPetOut_(.+)$")
	if petOut then return (p.buff.notPetOut or {})[petOut] == true end
	local toTarget = path:match("^who%.toTarget_(.+)$")
	if toTarget then return (p.buff.toTarget or {})[toTarget] == true end
	local family = path:match("^who%.own_(.+)$")
	if family then
		local pick = (p.ownBuffs.pick or {})[family]
		return pick ~= nil and pick ~= ns.defaults.profile.ownBuffs.pick[family]
	end
	local fields = FIELDS[path]
	if not fields then return UI.IsChanged(path, item) end
	local defaults = ns.defaults.profile
	local step = item and item.def.step
	for _, f in ipairs(fields) do
		local want = (defaults[f[1]] or {})[f[2]]
		-- A clamp to the prompt's size alone does not light the dot.
		if f[2] == "iconSize" and type(want) == "number" and ns.IconCeiling then
			want = math.min(want, ns.IconCeiling(p.prompt))
		end
		if not Same((p[f[1]] or {})[f[2]], want, step) then return true end
	end
	return false
end

function UI.FoldChanged(sec)
	for _, e in ipairs(sec.entries) do
		if e.isControl and e.visible and UI.Differs(e.path, e.item) then return true end
	end
	return false
end

---------------------------------------------------------------------------
-- frames: built once per page
---------------------------------------------------------------------------

-- A row that will not build is named in /manners errors and left out; the
-- rest of the page still works.
local function BuildRow(e, child)
	local W = ns.WindowWidgets
	local ok, row = pcall(W.Build, e.kind, child, e.item)
	if not ok then
		ns.Guard("options row " .. e.path, error, row, 0)
		return nil
	end
	row.frame:Hide()
	-- Resting the pointer on Show the prompt while a preview runs lets the
	-- window fade for a peek at it (UI.HoverPreview).
	if e.layout.hoverPreview and row.button then
		row.button:HookScript("OnEnter", UI.Guarded(function() UI.HoverPreview(true) end))
		row.button:HookScript("OnLeave", UI.Guarded(function() UI.HoverPreview(false) end))
		-- Still resting on it after a click: the 0.4 s counts again from the
		-- click, so a preview just started gets its peek without the pointer moving.
		row.button:HookScript("OnClick", UI.Guarded(function(b)
			if b:IsMouseOver() then UI.HoverPreview(true) end
		end))
	end
	return row
end

local function ToggleFold(sec)
	local open = UI.State().open
	open[sec.key] = not open[sec.key] or nil
	UI.Refresh()
end

-- A fold: the head of any other section (its icon, its title in ink at 18), with a
-- summary in grey and a caret at the right, where a dropdown and a nested list
-- have theirs, and a hairline under it.
local FOLD_H = 36
-- The room between one fold's panel and the next; and between a panel's rows and its
-- head over them and its edge under them.
local CARD_GAP, HEAD_GAP = 10, 4
-- A section's icon, 20 on every head, with the title 26 to its right.
local TITLE_ICON, TITLE_ICON_SHIFT = 20, 26
-- How far left of the rows a fold's head begins, so that it lights up a little wider
-- than its words; and what its caret takes at the right.
local FOLD_IN, FOLD_CARET = 4, 26

-- The icon's picture as the last judge read it (Judge), dimmed while every
-- control of the section is greyed out. A game icon, by path or by file id (a
-- live spell's), has a border of its own baked in and is cropped as a row's is
-- (Widgets.lua); the addon's own art fills its square, as in the sidebar
-- (WindowChrome.lua, PaintPageButton).
local function PaintIcon(tex, sec)
	local icon = sec.iconTex
	tex:SetTexture(icon)
	if type(icon) == "string" and icon:find("^Interface\\AddOns\\") then
		tex:SetTexCoord(0, 1, 0, 1)
	else
		tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	end
	tex:SetDesaturated(sec.iconDim and true or false)
	tex:SetAlpha(sec.iconDim and 0.55 or 1)
end

-- A small Reset on a fold's head, after its gold dot, for a section that
-- names what it puts back (Layout.lua, `reset`): there only while the dot is
-- (PlaceFold). A press on it does not open or shut the fold.
local function FoldReset(sec, b)
	local link = CreateFrame("Button", nil, b)
	link.text = UI.Text(link, GameFontDisableSmall, C.gold)
	link.text:SetPoint("CENTER", link, "CENTER", 0, 0)
	link.text:SetWordWrap(false)
	link.text:SetText(L["Reset"])
	link:SetSize(math.ceil(UI.TextWidth(link.text, 13)) + 12, 20)
	link:SetScript("OnClick", UI.Guarded(function() ns.OptionsPage.ResetFields(sec.page, sec.def.reset) end))
	-- The head stays lit under it: it is part of it.
	link:SetScript("OnEnter", function(self)
		b.hover:Show()
		self.text:SetTextColor(C.ink[1], C.ink[2], C.ink[3], 1)
	end)
	link:SetScript("OnLeave", function(self)
		b.hover:Hide()
		self.text:SetTextColor(C.gold[1], C.gold[2], C.gold[3], 1)
	end)
	link:Hide()
	return link
end

local function FoldButton(sec, child)
	local b = CreateFrame("Button", nil, child)
	b:SetHeight(FOLD_H)
	b.hover = UI.Solid(b, "BACKGROUND", C.hover)
	b.hover:SetAllPoints()
	b.hover:Hide()
	local rule = UI.Solid(b, "BORDER", C.faint)
	rule:SetPoint("BOTTOMLEFT")
	rule:SetPoint("BOTTOMRIGHT")
	rule:SetHeight(1)
	b.chevron = b:CreateTexture(nil, "ARTWORK")
	b.chevron:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
	b.chevron:SetSize(12, 12)
	b.chevron:SetVertexColor(C.nav[1], C.nav[2], C.nav[3], 1)
	b.chevron:SetPoint("RIGHT", b, "RIGHT", -8, 0)
	-- The section's icon; PlaceFold shows it and moves the title over for it.
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetSize(TITLE_ICON, TITLE_ICON)
	b.icon:SetPoint("LEFT", b, "LEFT", FOLD_IN, 0)
	b.icon:Hide()
	b.label = UI.Text(b, GameFontNormalLarge, C.ink)
	b.label:SetPoint("LEFT", b, "LEFT", FOLD_IN, 0)
	b.label:SetWordWrap(false)
	b.summary = UI.Text(b, GameFontDisableSmall, C.hint)
	b.summary:SetJustifyH("RIGHT")
	b.summary:SetPoint("RIGHT", b, "RIGHT", -FOLD_CARET, 0)
	b.summary:SetWordWrap(false)
	b.dot = UI.Dot(b, C.gold)
	if sec.def.reset then b.reset = FoldReset(sec, b) end
	b:SetScript("OnClick", UI.Guarded(function() ToggleFold(sec) end))
	b:SetScript("OnEnter", function(self) self.hover:Show() end)
	b:SetScript("OnLeave", function(self) self.hover:Hide() end)
	b:Hide()
	return b
end

-- A fold's panel: a faint lighter face in a hairline edge, behind the fold's
-- row and everything open under it, so each group of settings reads as one
-- thing and not as rows in a list. Under the rows: a frame level down.
local CARD_PAD = 10

local function FoldCard(child)
	local card = CreateFrame("Frame", nil, child)
	card:SetFrameLevel(math.max(0, child:GetFrameLevel()))
	-- The well begins under the head (AnchorSection): a title drawn on the page
	-- behind the panel keeps its full ink.
	card.face = UI.Solid(card, "BACKGROUND", C.card)
	card.face:SetPoint("TOPLEFT")
	card.face:SetPoint("BOTTOMRIGHT")
	card.head = UI.Solid(card, "BACKGROUND", C.cardHead, 1)
	card.head:SetPoint("TOPLEFT")
	card.head:SetPoint("TOPRIGHT")
	for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local edge = UI.Solid(card, "BORDER", C.faint)
		if side == "TOP" or side == "BOTTOM" then
			edge:SetHeight(1)
			edge:SetPoint(side .. "LEFT")
			edge:SetPoint(side .. "RIGHT")
		else
			edge:SetWidth(1)
			edge:SetPoint("TOP" .. side)
			edge:SetPoint("BOTTOM" .. side)
		end
	end
	card:Hide()
	return card
end

local function SectionTitle(sec, child)
	sec.title = UI.Text(child, GameFontNormalLarge, C.ink)
	sec.title:SetWordWrap(false)
	sec.title:Hide()
	sec.rule = UI.Solid(child, "ARTWORK", C.faint)
	sec.rule:SetHeight(1)
	sec.rule:Hide()
	-- Only for a section the layout gives an icon (Layout.lua, SECTION_ICONS).
	if sec.def.icon ~= nil then
		sec.icon = child:CreateTexture(nil, "ARTWORK")
		sec.icon:SetSize(TITLE_ICON, TITLE_ICON)
		sec.icon:Hide()
	end
	if not sec.card then sec.card = FoldCard(child) end
end

-- The hairline above the folds, captioned in grey with advIntro's sentence.
local function Caption(m, child)
	local cap = {}
	cap.text = UI.Text(child, GameFontDisableSmall, C.hint)
	cap.text:SetJustifyH("CENTER")
	cap.text:SetWordWrap(true)
	if cap.text.SetNonSpaceWrap then cap.text:SetNonSpaceWrap(true) end
	cap.left = UI.Solid(child, "ARTWORK", C.line)
	cap.left:SetHeight(1)
	cap.right = UI.Solid(child, "ARTWORK", C.line)
	cap.right:SetHeight(1)
	cap.item = UI.Item(UI.Layout().foldCaption)
	m.caption = cap
	UI.ShowCaption(m, false)
end

function UI.ShowCaption(m, on)
	local cap = m.caption
	cap.text:SetShown(on)
	cap.left:SetShown(on)
	cap.right:SetShown(on)
end

-- The example beside a page's title (Layout.lua, `scenes`; WidgetsPictures.lua): what the
-- page's settings do, as they stand. The title and its line keep clear of it.
local SCENE_WIDE, SCENE_SMALL, SCENE_TOP, SCENE_GAP = 340, 250, 10, 16
-- How far down the title stands beside one, the same on every page that has one.
local SCENE_TITLE = 24

-- Puts it there; answers how far down that moves the title, 0 without one.
-- A reflow (the window being dragged) keeps the drawing and moves it alone.
local function PlaceScene(m, mode)
	local view = UI.view
	if mode == "reflow" and view.scenePage == m.id then
		if view.scene and view.scene:IsShown() then
			view.scene:SetPoint("TOPRIGHT", view.child, "TOPLEFT", PAD_LEFT + CONTENT_W, -SCENE_TOP)
		end
		return view.sceneDown
	end
	view.scenePage = m.id
	local name = (UI.Layout().scenes or {})[m.id]
	view.sceneUsed, view.sceneFoot = 0, 0
	if not name then
		if view.scene then view.scene:Hide() end
		view.sceneDown = 0
		return 0
	end
	if not view.scene then view.scene = ns.WindowPictures.New(view.child) end
	-- Smaller in a part of the page other than the first, which repeats the head.
	local part, first = UI.SubInView(m.id), UI.SubsShown(m.id)[1]
	local small = part ~= nil and part ~= first
	-- Faint while the page's module is off, as its icon in the rail is.
	ns.WindowPictures.Grey(view.scene, UI.ModuleOff(m.id))
	local h, used = view.scene:Draw(name, small and SCENE_SMALL or SCENE_WIDE)
	-- The title at the height of its neighbours', with nothing to show for this class.
	view.sceneDown = small and 14 or SCENE_TITLE
	if not h then return view.sceneDown end
	view.scene:ClearAllPoints()
	view.scene:SetPoint("TOPRIGHT", view.child, "TOPLEFT", PAD_LEFT + CONTENT_W, -SCENE_TOP)
	view.sceneUsed, view.sceneFoot = used + SCENE_GAP, SCENE_TOP + h
	return view.sceneDown
end

local function BuildFrames(m)
	if m.built then return end
	local child = UI.view.child
	m.title = UI.Text(child, 24, C.gold)
	m.title:SetFont(ns.WindowWidgets.Theme.display, 32, "")
	m.title:Hide()
	m.blurb = UI.Text(child, GameFontHighlightSmall, C.nav)
	m.blurb:Hide()
	for _, sec in ipairs(m.sections) do
		if sec.fold then
			sec.card = FoldCard(child)
			sec.button = FoldButton(sec, child)
		end
		-- A fold has a title too: drawn open under it in a sub-division.
		if sec.def.title or sec.headerItem then SectionTitle(sec, child) end
		for _, e in ipairs(sec.entries) do e.row = BuildRow(e, child) end
	end
	Caption(m, child)
	m.built = true
end

local function HideTitle(sec)
	if sec.title then
		sec.title:Hide()
		sec.rule:Hide()
		if sec.icon then sec.icon:Hide() end
		if sec.card and not sec.fold then sec.card:Hide() end
	end
end

local function HideSection(sec)
	HideTitle(sec)
	if sec.button then sec.button:Hide() end
	if sec.card then sec.card:Hide() end
	for _, e in ipairs(sec.entries) do
		if e.row then e.row.frame:Hide() end
	end
end

-- Put a page's frames away when another one is shown.
function UI.HidePage(id)
	local m = models[id]
	if not (m and m.built) then return end
	m.title:Hide()
	m.blurb:Hide()
	UI.ShowCaption(m, false)
	for _, sec in ipairs(m.sections) do HideSection(sec) end
end

---------------------------------------------------------------------------
-- laying a page out
---------------------------------------------------------------------------

local function NaturalWidth(e)
	local row = e.row
	local w = row and row.NaturalWidth and row.NaturalWidth(row)
	return type(w) == "number" and w or math.huge
end

-- A row laid out at a width and given its place within its section: x from
-- the column's left edge, y from the section's top. The section is put in its
-- column afterwards (AnchorSection), which is what anchors and shows the row.
-- `h` when the row was laid out at this width already.
local function Place(e, x, y, width, h)
	local row = e.row
	h = h or row.Layout(row, width) or 20
	row.frame:SetSize(width, h)
	e.y, e.x, e.h, e.stamp = y, x, h, stamp
	return h
end

local function Usable(e) return e.visible and e.row ~= nil end

-- How far in a row starts: `indent = true` one step, `indent = 2` two (a
-- choice that belongs to a switch which is itself indented).
local function Indent(e)
	local n = e.layout.indent
	if not n then return 0 end
	return (n == true and 1 or tonumber(n) or 1) * INDENT
end

-- How far down a row the middle of its control is: under the label for a
-- dropdown, a slider or a box, at the top for a switch or a swatch. Nil for a
-- row with no control to line up (a note).
local function Middle(row)
	if not (row and row.fieldHeight) then return nil end
	return (row.fieldTop or 0) + row.fieldHeight / 2
end

-- A one-line row (row.lined, Widgets.lua) has its hairline as its foot, and the next
-- one stands against it; any other row keeps a gap under it. `above`: whether what
-- stands over y is such a hairline, or a section's head; a row that is not one line
-- itself (a note, a run of buttons, a long box) keeps clear of it.
local LINE_GAP = 8
local function Clear(y, above, lined)
	return above and not lined and y + LINE_GAP or y
end

-- The y under a row that ends at `y`, and whether a hairline is what stands there.
local function After(y, lined)
	return lined and y or y + ROW_GAP, lined
end

-- One row on its own, at y or clear of what stands over it.
local function PlaceOne(e, x, y, width, above)
	local h = e.row.Layout(e.row, width) or 20
	local lined = e.row.lined or false
	y = Clear(y, above, lined)
	return After(y + Place(e, x, y, width, h), lined)
end

-- Two rows side by side, the one whose control sits higher moved down until
-- the two controls are level: Lock position beside its dropdown rather than
-- beside the dropdown's label.
local function PlaceTwo(a, b, x, half, y, above)
	local ha = a.row.Layout(a.row, half) or 20
	local hb = b.row.Layout(b.row, half) or 20
	local ma, mb = Middle(a.row), Middle(b.row)
	local da, db = 0, 0
	if ma and mb then
		if ma > mb then db = math.floor(ma - mb + 0.5) else da = math.floor(mb - ma + 0.5) end
	end
	local lined = a.row.lined and b.row.lined or false
	y = Clear(y, above, lined)
	local tallest = math.max(ha + da, hb + db)
	-- Both hairlines at one height, where the words of one take a line more.
	if lined then ha, hb = tallest - da, tallest - db end
	Place(a, x, y + da, half, ha)
	Place(b, x + half + GAP, y + db, half, hb)
	return After(y + tallest, lined)
end

-- The items from i that a run of pairs covers: a pair and the item after it,
-- and the next pair when it starts straight after (the reason boxes are one
-- run of four pairs).
local function PairRun(list, i)
	local last, k = i, i
	while list[k] and list[k].layout.pair and list[k + 1] do
		last = k + 1
		k = k + 2
	end
	return last
end

-- A run's shown items two to a row, in order, so two still share a row when
-- the ones between them are hidden (a hunter's two reason boxes), and a pair
-- whose partner is hidden is not joined to whatever follows the run. Two share
-- a row when both fit half the width, measured in this language; otherwise
-- one goes above the other.
local function PlacePairs(list, i, y, above)
	local last, shown = PairRun(list, i), {}
	for k = i, last do
		if Usable(list[k]) then
			shown[#shown + 1] = list[k]
		elseif list[k].row then
			list[k].row.frame:Hide()
		end
	end
	local k = 1
	while k <= #shown do
		local a, b = shown[k], shown[k + 1]
		local x, width = PAD_LEFT + Indent(a), COLUMN_W - Indent(a)
		local half = math.floor((width - GAP) / 2)
		if b and NaturalWidth(a) <= half and NaturalWidth(b) <= half then
			y, above = PlaceTwo(a, b, x, half, y, above)
			k = k + 2
		else
			y, above = PlaceOne(a, x, y, width, above)
			k = k + 1
		end
	end
	return y, last + 1, above
end

-- A run of items in `columns` columns (the per-spell switches, the reason
-- boxes), when every one fits a column; stacked otherwise.
local function PlaceColumns(list, i, y, above)
	local e = list[i]
	local cols = e.layout.columns
	local run, last = {}, i
	for k = i, #list do
		if list[k].layout.columns ~= cols then break end
		last = k
		if Usable(list[k]) then
			run[#run + 1] = list[k]
		elseif list[k].row then
			list[k].row.frame:Hide()
		end
	end
	-- One switch alone has its box at the page's edge, as every other row has.
	if #run == 1 and run[1].row.kind == "toggle" then cols = 1 end
	local x, width = PAD_LEFT + Indent(e), COLUMN_W - Indent(e)
	local colW = math.floor((width - (cols - 1) * GAP) / cols)
	local fits = true
	for _, r in ipairs(run) do
		if NaturalWidth(r) > colW then fits = false end
	end
	if not fits then
		for _, r in ipairs(run) do y, above = PlaceOne(r, PAD_LEFT + Indent(r), y, COLUMN_W - Indent(r), above) end
		return y, last + 1, above
	end
	for from = 1, #run, cols do
		local to, tallest, lined, high = math.min(from + cols - 1, #run), 0, true, {}
		for k = from, to do
			high[k] = run[k].row.Layout(run[k].row, colW) or 20
			tallest = math.max(tallest, high[k])
			lined = lined and run[k].row.lined or false
		end
		y = Clear(y, above, lined)
		for k = from, to do Place(run[k], x + (k - from) * (colW + GAP), y, colW, lined and tallest or high[k]) end
		y, above = After(y + tallest, lined)
	end
	return y, last + 1, above
end

-- A run of buttons (the layout's `buttons`): the shown ones left to right at
-- their own widths, a gap between, onto the next line where the width runs
-- out; Done beside Skip rather than half a page apart.
local BUTTON_GAP = ns.WindowWidgets.Theme.gap

-- A note in a run of buttons (the line Profiles' Undo stands beside) set
-- level with them: moved down by half of what the line's tallest has more.
local function Level(line, tallest)
	for _, e in ipairs(line) do
		if e.row.kind == "description" and e.h < tallest then e.y = e.y + math.floor((tallest - e.h) / 2) end
	end
end

local function PlaceButtons(list, i, y, above)
	local last, top = i, y
	y = Clear(y, above, false)
	while list[last + 1] and list[last + 1].layout.buttons do last = last + 1 end
	local x0 = PAD_LEFT + Indent(list[i])
	local right = PAD_LEFT + COLUMN_W
	local x, tallest, line = x0, 0, {}
	-- `right`: a button the line keeps at its right edge (Home's Show the
	-- prompt and Move), after the note that fills the room left of them.
	local edge, far = right, {}
	for k = last, i, -1 do
		local e = list[k]
		if e.layout.right and Usable(e) then
			local w = math.min(NaturalWidth(e), right - x0)
			edge = edge - w
			far[e] = edge
			edge = edge - BUTTON_GAP
		end
	end
	right = math.max(x0 + 40, edge + BUTTON_GAP)
	for k = i, last do
		local e = list[k]
		if far[e] then
			tallest = math.max(tallest, Place(e, far[e], y, math.min(NaturalWidth(e), PAD_LEFT + COLUMN_W - x0)))
			line[#line + 1] = e
		elseif Usable(e) then
			local w = math.min(NaturalWidth(e), right - x0)
			if x > x0 and x + w > right then
				Level(line, tallest)
				y, x, tallest, line = y + tallest + ROW_GAP, x0, 0, {}
			end
			tallest = math.max(tallest, Place(e, x, y, w))
			line[#line + 1] = e
			x = x + w + BUTTON_GAP
		elseif e.row then
			e.row.frame:Hide()
		end
	end
	Level(line, tallest)
	if tallest == 0 then return top, last + 1, above end
	return y + tallest + ROW_GAP, last + 1, false
end

-- Dropdowns of one `match` draw their fields at the widest one's width
-- (WidgetsChoice.lua reads row.matchField), so two questions asked one under
-- the other line up in any language. Dropdowns with no `match` of their own
-- line up with the others of their section, and with its sliders and one-line
-- boxes: a column of fields with one left edge, not one edge a field.
local FIELDS = { select = true, range = true, input = true }
local function MatchTag(e)
	return e.layout.match or (FIELDS[e.kind] and "section") or nil
end

local function MatchFields(sec)
	local widest = {}
	for _, e in ipairs(sec.entries) do
		local tag = MatchTag(e)
		if tag and e.row and Usable(e) then
			widest[tag] = math.max(widest[tag] or 0, e.row.fieldNeed or 0)
		end
	end
	for _, e in ipairs(sec.entries) do
		local tag = MatchTag(e)
		if tag and e.row then e.row.matchField = widest[tag] end
	end
end

local function LayoutRows(sec, y)
	local list, i = sec.entries, 1
	-- Under a head the first row is as clear of its hairline as of a row's.
	local above = (sec.title ~= nil or sec.button ~= nil) and not sec.saidByTab
	MatchFields(sec)
	while i <= #list do
		local e = list[i]
		local cols = e.layout.columns
		if e.row then e.row.column = nil end
		if e.layout.buttons then
			y, i, above = PlaceButtons(list, i, y, above)
		elseif e.layout.pair then
			y, i, above = PlacePairs(list, i, y, above)
		elseif not Usable(e) then
			if e.row then e.row.frame:Hide() end
			i = i + 1
		elseif cols and cols > 1 and e.kind ~= "multiselect" and e.kind ~= "never" then
			y, i, above = PlaceColumns(list, i, y, above)
		else
			-- Indented or not, its field starts where the others of the column do.
			e.row.column = COLUMN_W
			y, above = PlaceOne(e, PAD_LEFT + Indent(e), y, COLUMN_W - Indent(e), above)
			i = i + 1
		end
	end
	return y
end

local function SectionText(sec)
	if sec.def.title then return sec.def.title end
	local item = sec.headerItem
	return item and ns.WindowBind.Text(item, "name") or ""
end
UI.SectionText = SectionText

-- What a fold says of itself at its right: how many of its settings differ
-- from the default, else how many it holds.
local function FoldSummary(sec)
	-- A fold with words of its own says them (Home's: the key, the version), and
	-- may bring shorter ones, for when the first take over half its width.
	local own, short = sec.def.summary, nil
	if type(own) == "function" then own, short = own() end
	if type(own) == "string" and own ~= "" then return own, short end
	local count, changed = 0, 0
	for _, e in ipairs(sec.entries) do
		if e.isControl and e.visible then
			count = count + 1
			if UI.Differs(e.path, e.item) then changed = changed + 1 end
		end
	end
	if count == 0 then return "" end
	if changed > 0 then return L["%d changed"]:format(changed) end
	if count == 1 then return L["1 setting"] end
	return L["%d settings"]:format(count)
end

local function PlaceFold(sec, y)
	local b = sec.button
	b:SetWidth(COLUMN_W + 4)
	b.label:SetText(SectionText(sec))
	local summary, short = FoldSummary(sec)
	b.summary:SetText(summary)
	if short and UI.TextWidth(b.summary, 13) > COLUMN_W / 2 then b.summary:SetText(short) end
	-- The title moved over for the section's icon.
	local shift = sec.iconTex and TITLE_ICON_SHIFT or 0
	b.icon:SetShown(sec.iconTex ~= nil)
	if sec.iconTex then PaintIcon(b.icon, sec) end
	b.label:ClearAllPoints()
	b.label:SetPoint("LEFT", b, "LEFT", FOLD_IN + shift, 0)
	-- The title keeps what the summary, and Reset while it is there, leave.
	local changed = UI.FoldChanged(sec)
	local reset = changed and b.reset and b.reset:GetWidth() + 14 or 0
	b.label:SetWidth(math.max(40, COLUMN_W - shift - FOLD_CARET - math.ceil(UI.TextWidth(b.summary, 13)) - 16 - reset))
	b.dot:ClearAllPoints()
	b.dot:SetPoint("LEFT", b.label, "LEFT", math.min(math.ceil(UI.TextWidth(b.label, 18)), b.label:GetWidth()) + 8, 0)
	b.dot:SetShown(changed)
	if b.reset then
		b.reset:ClearAllPoints()
		b.reset:SetPoint("LEFT", b.dot, "RIGHT", 4, 0)
		b.reset:SetShown(changed)
	end
	-- Pointing right when shut, down when open.
	if UI.State().open[sec.key] then
		b.chevron:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
	else
		b.chevron:SetTexCoord(0, 1, 0, 1)
	end
	sec.y = y
	return y + FOLD_H
end

-- Whether the tab just over a card says its title already: on a page with no head of
-- its own (Prompt look), a card named as its tab is.
local function SaidByTab(sec)
	local m = models[UI.page]
	local sub = m and sec.sub or nil
	if sub and not (m.page.noHead or sub.def.noHead) then return false end
	return sub ~= nil and UI.Plain(UI.SubLabel(sub)) == UI.Plain(SectionText(sec))
end

-- The title in ink at 18, and a hairline under it across its column, as the
-- mockup and a model header row (Widgets.lua) draw it. Measured here;
-- AnchorSection puts both in the column.
local function PlaceTitle(sec, y)
	sec.title:SetText(SectionText(sec))
	sec.saidByTab = SaidByTab(sec)
	if sec.saidByTab then
		sec.headH, sec.ruleMiddle, sec.ruleFrom, sec.ruleTo = 0, y, 0, 0
		sec.cardTop, sec.y = y, y
		return y + HEAD_GAP
	end
	-- Beside its icon, when it has one (AnchorSection).
	sec.title:SetWidth(COLUMN_W - ((sec.icon and sec.iconTex) and TITLE_ICON_SHIFT or 0))
	local h = math.ceil(UI.TextHeight(sec.title, 18))
	-- The title sits in the head of the section's panel, as a fold's does,
	-- and the hairline is the head's foot, across the panel.
	sec.headH = h + 18
	sec.ruleFrom = 1 - CARD_PAD
	sec.ruleTo = COLUMN_W + CARD_PAD - 1
	sec.ruleMiddle = y + sec.headH
	sec.cardTop = y
	sec.y = y + 9
	return y + sec.headH + HEAD_GAP
end

-- A section laid out (LayoutSection) put where its column has it: its fold
-- button or its title and rule, and every row this paint placed in it, moved
-- by the column's left edge and the section's top. Placement only: nothing is
-- laid out or read again.
local function AnchorSection(sec, ox, oy, column, height)
	local child = UI.view.child
	if AsFold(sec) then
		HideTitle(sec)
		local b = sec.button
		b:ClearAllPoints()
		b:SetPoint("TOPLEFT", child, "TOPLEFT", ox + PAD_LEFT - 4, -(oy + sec.y))
		b:Show()
		-- Its panel, from the fold's row to under its last row.
		local card = sec.card
		card:ClearAllPoints()
		card:SetPoint("TOPLEFT", child, "TOPLEFT", ox + PAD_LEFT - CARD_PAD, -(oy + sec.y))
		card:SetSize(COLUMN_W + 2 * CARD_PAD, math.max(FOLD_H, (height or FOLD_H) - CARD_GAP))
		card.head:SetHeight(FOLD_H)
		card.face:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -FOLD_H)
		card:Show()
	elseif sec.title then
		if sec.button then sec.button:Hide() end
		-- The icon at the column's edge, a pixel over the title's top, and
		-- the title to its right.
		local shift = (sec.icon and sec.iconTex) and TITLE_ICON_SHIFT or 0
		if sec.icon then
			sec.icon:ClearAllPoints()
			sec.icon:SetPoint("TOPLEFT", child, "TOPLEFT", ox + PAD_LEFT, -(oy + sec.y) + 1)
			if shift > 0 then PaintIcon(sec.icon, sec) end
			sec.icon:SetShown(shift > 0)
		end
		sec.title:ClearAllPoints()
		sec.title:SetPoint("TOPLEFT", child, "TOPLEFT", ox + PAD_LEFT + shift, -(oy + sec.y))
		sec.title:Show()
		local middle = -(oy + sec.ruleMiddle)
		sec.rule:ClearAllPoints()
		sec.rule:SetPoint("LEFT", child, "TOPLEFT", ox + PAD_LEFT + sec.ruleFrom, middle)
		sec.rule:SetPoint("RIGHT", child, "TOPLEFT", ox + PAD_LEFT + sec.ruleTo, middle)
		sec.rule:Show()
		if sec.saidByTab then
			sec.title:Hide()
			sec.rule:Hide()
			if sec.icon then sec.icon:Hide() end
		end
		-- Its panel, as a fold's: from the title's head to under its last row.
		local card = sec.card
		if card then
			card:ClearAllPoints()
			card:SetPoint("TOPLEFT", child, "TOPLEFT", ox + PAD_LEFT - CARD_PAD, -(oy + sec.cardTop))
			card:SetSize(COLUMN_W + 2 * CARD_PAD, math.max(sec.headH, (height or sec.headH) - CARD_GAP))
			card.head:SetShown(not sec.saidByTab)
			card.head:SetHeight(math.max(1, sec.headH))
			card.face:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -sec.headH)
			card:Show()
		end
	end
	local lines = {}
	for _, e in ipairs(sec.entries) do
		if e.stamp == stamp and e.row then
			local frame = e.row.frame
			e.x, e.y = e.x + ox, e.y + oy
			frame:ClearAllPoints()
			frame:SetPoint("TOPLEFT", child, "TOPLEFT", e.x, -e.y)
			frame:Show()
			if e.row.lined then lines[e.y] = true end
		end
	end
	-- A row's hairline divides it from the row standing against it: none over a note
	-- or the buttons that belong to it, nor along a panel's own edge.
	for _, e in ipairs(sec.entries) do
		if e.stamp == stamp and e.row and e.row.lined then
			e.row.divides = lines[e.y + e.h] == true
			e.row.rule:SetShown(e.row.divides)
		end
	end
	if AsFold(sec) or sec.title then sec.y = sec.y + oy end
	-- Where the section stands: its column (1 the leftmost), that column's
	-- left edge and width, and its own top.
	sec.column, sec.left, sec.width, sec.top = column, ox, COLUMN_W, oy
end

-- Across the whole page, over however many columns the folds under it take.
local function PlaceCaption(m, y)
	local cap = m.caption
	local text = cap.item and ns.WindowBind.Text(cap.item, "name")
	text = text and UI.Plain(text) or ""
	cap.text:SetWidth(CONTENT_W - 80)
	cap.text:SetText(text)
	local w = math.min(CONTENT_W - 80, UI.TextWidth(cap.text, 10))
	local h = UI.TextHeight(cap.text, 10)
	local mid = y + 6 + math.floor(h / 2)
	cap.text:ClearAllPoints()
	cap.text:SetPoint("TOP", UI.view.child, "TOPLEFT", PAD_LEFT + CONTENT_W / 2, -(y + 6))
	local side = math.max(8, math.floor((CONTENT_W - w) / 2) - 10)
	cap.left:ClearAllPoints()
	cap.left:SetPoint("TOPLEFT", UI.view.child, "TOPLEFT", PAD_LEFT, -mid)
	cap.left:SetWidth(side)
	cap.right:ClearAllPoints()
	cap.right:SetPoint("TOPRIGHT", UI.view.child, "TOPLEFT", PAD_LEFT + CONTENT_W, -mid)
	cap.right:SetWidth(side)
	UI.ShowCaption(m, true)
	return y + h + 16
end

-- A visible section laid out at the column's width from its own top: its
-- fold button or title, then its rows. Answers how tall it is, the gap under
-- it included.
local function LayoutSection(sec)
	local y = 0
	if AsFold(sec) then
		y = PlaceFold(sec, y)
		if not UI.State().open[sec.key] then
			for _, e in ipairs(sec.entries) do
				if e.row then e.row.frame:Hide() end
			end
			return y + CARD_GAP
		end
		return LayoutRows(sec, y + HEAD_GAP) + HEAD_GAP + CARD_GAP
	elseif sec.title then
		y = PlaceTitle(sec, y)
		return LayoutRows(sec, y) + HEAD_GAP + CARD_GAP
	end
	y = LayoutRows(sec, y)
	-- The parts of a page of its own head stand closer, and its last line has nothing under it.
	if sec.def.foot then return y - ROW_GAP end
	return y + SECTION_GAP - (sec.def.close and ROW_GAP or 0)
end

-- Every row re-reads its label, value and greyed-out state; the widget
-- leaves a slider being dragged and a box being typed in alone. A row that
-- throws is named once and left out of this paint.
local function RefreshRow(e, row)
	row:Refresh()
	-- The gold mark on a setting that is not at its default (W.PaintChanged).
	if e.isControl and not e.subs then ns.WindowWidgets.PaintChanged(row, e.path) end
end

local function RefreshRows(sec)
	for _, e in ipairs(sec.entries) do
		local row = e.row
		if row and e.visible then
			local ok, err = pcall(RefreshRow, e, row)
			if not ok then
				ns.Guard("options row " .. e.path, error, err, 0)
				e.visible = false
			end
		end
	end
end

---------------------------------------------------------------------------
-- the view's own lines: the offer over a page, what the short list leaves out
---------------------------------------------------------------------------

-- Two sections of the window's own, on no page of the layout and so drawn on
-- whichever is open (Layout.lua, `menu`): under the page, the line that says
-- the simple view leaves settings of it out. Built once, with the rows of any
-- page, and shown by its own rule (Options/Start.lua).
local menu

local function MenuSection(key, raws)
	local sec = { def = {}, key = key, fold = false, entries = {}, hasControls = false, chrome = true }
	for _, raw in ipairs(raws) do
		local e = raw[1] and Entry(raw, sec)
		if e then
			e.level, e.chrome = 0, true
			e.row = BuildRow(e, UI.view.child)
			sec.entries[#sec.entries + 1] = e
			sec.hasControls = sec.hasControls or e.isControl
		end
	end
	return sec
end

local function MenuSections()
	if menu then return menu end
	local slots = UI.Layout().menu or {}
	menu = {
		more = MenuSection("menu.more", { { slots.more } }),
	}
	return menu
end

-- The row of one of the view's own controls ("more"), for the scenarios; nil until a page has been painted.
function UI.MenuRow(slot)
	local path = (UI.Layout().menu or {})[slot]
	for _, sec in pairs(menu or {}) do
		for _, e in ipairs(sec.entries) do
			if e.path == path then return e.row, e end
		end
	end
	return nil
end


---------------------------------------------------------------------------
-- sub-divisions: the second level of the sidebar (Layout.lua, `subpages`)
---------------------------------------------------------------------------

-- A page's sub-divisions that have a section shown, as the last paint judged
-- the page; none at all unless two or more have, and none before the page
-- has been painted (the paint that judges it paints the sidebar again).
function UI.SubsShown(id)
	local m = models[id]
	local out = {}
	if not (m and m.judged and m.subs) then return out end
	for _, sub in ipairs(m.subs) do
		for _, sec in ipairs(sub.secs) do
			if sec.visible then
				out[#out + 1] = sub
				break
			end
		end
	end
	if #out < 2 then return {} end
	-- The few of the simple view on one page, where the layout says so (Fight).
	if m.page.simpleWhole and ns.MenuView() == "simple" then return {} end
	return out
end

-- The sub-division chosen on a page while it has something to show; nil for
-- All. One that has nothing now (the simple view on) shows All and is kept.
-- A page with no All (`noAll` in its layout) shows its first tab instead
-- whenever the choice is nil or no longer shown.
function UI.SubInView(id)
	local key = UI.subOf[id]
	local shown = UI.SubsShown(id)
	if key ~= nil then
		for _, sub in ipairs(shown) do
			if sub.key == key then return sub end
		end
	end
	if shown[1] and UI.NoAll(id) then return shown[1] end
	return nil
end

-- Whether what is in view is the part of the page that takes the whole width (the page's
-- `whole`, Layout.lua: Fight's cards): with no short list beside it, and a head of its
-- own. Not while the page's module is off: the list and its switch are there then.
function UI.WholePart(id)
	local page = UI.Layout().pages[id]
	if not (page and page.whole) or UI.ModuleOff(id) then return false end
	local sub = UI.SubInView(id)
	return sub == nil or sub.key == page.whole
end

-- Whether the page has tabs only, never All (Layout.lua, `noAll`).
function UI.NoAll(id)
	local m = models[id]
	return m ~= nil and m.page ~= nil and m.page.noAll == true
end

-- What the sidebar calls a sub-division: its title, or the title of its first
-- section shown.
function UI.SubLabel(sub)
	local title = sub.def.title
	if type(title) == "function" then title = title() end
	if title then return title end
	for _, sec in ipairs(sub.secs) do
		if sec.visible and (sec.def.title or sec.headerItem) then return SectionText(sec) end
	end
	return SectionText(sub.secs[1])
end

-- A sub-division chosen in the sidebar (key nil: All), on its page, from the
-- top.
function UI.ShowSub(id, key)
	UI.subOf[id] = key
	if UI.page ~= id then return UI.ShowPage(id) end
	if UI.LeaveSearch then UI.LeaveSearch() end
	UI.view.scrollY = 0
	UI.Refresh()
end

-- Whether a section's rows are on screen as far as the page goes: in the
-- sub-division in view, and open (a fold is open in a sub-division, and one
-- marked simpleOpen in the simple view). Read from the choice as it stands, not from the last paint, so the strip
-- painted before the page agrees with it.
function UI.SectionOpen(sec)
	local sub = UI.SubInView(sec.page)
	if sub and sec.sub and sec.sub ~= sub then return false end
	return sub ~= nil or not sec.fold or OpenInSimple(sec) or UI.State().open[sec.key] == true
end

-- How many columns a page of this width flows into: one until there is room
-- for two of MIN_COLUMN with the gap between them, three at most.
function UI.ColumnsFor(width)
	local n = math.floor(((tonumber(width) or 0) + COLUMN_GAP) / (MIN_COLUMN + COLUMN_GAP))
	return math.max(1, math.min(MAX_COLUMNS, n))
end

-- How many columns the page in view has room for as the window stands.
function UI.Columns() return UI.ColumnsFor(ContentWidth()) end

-- Where to break a run of sections into `n` columns: the sections stay in
-- order and whole, each column a stretch of the run, and of every way to cut
-- it the one whose tallest column is shortest; between two as short, the one
-- that fills the columns to the left first. Answers the index each column
-- starts at. The runs are a handful of sections and the columns three at
-- most, so every cut is simply tried.
local function Breaks(heights, n)
	local count = #heights
	local sum = { [0] = 0 }
	for i = 1, count do sum[i] = sum[i - 1] + heights[i] end
	if n <= 1 or count <= 1 then return { 1 } end
	local best, bestTall, bestLeft
	local function Try(a, b)
		local one, two = sum[a - 1], b and sum[b - 1] - sum[a - 1] or sum[count] - sum[a - 1]
		local three = b and sum[count] - sum[b - 1] or 0
		local tall = math.max(one, two, three)
		-- Left first: the leftmost column as tall as the cut allows, then the next.
		local left = one * 1e6 + two
		if not best or tall < bestTall or (tall == bestTall and left > bestLeft) then
			best, bestTall, bestLeft = b and { 1, a, b } or { 1, a }, tall, left
		end
	end
	for a = 2, count do
		if n >= 3 and count >= 3 then
			for b = a + 1, count do Try(a, b) end
		else
			Try(a)
		end
	end
	return best
end
UI.ColumnBreaks = Breaks

-- A run of sections that share the page's width: laid out at the width of a
-- column, cut into columns (Breaks) and put there. A run of one section, or a
-- page with room for one column, is the page as it always was. Answers the y
-- under the tallest column.
local function FlowRun(run, y, columns)
	local n = math.min(columns, #run)
	if n < 1 then return y end
	local width = math.floor((CONTENT_W - (n - 1) * COLUMN_GAP) / n)
	-- Fewer sections than the page has columns for: not stretched across it, but for one
	-- alone, which ends where the rows over and under it do.
	if columns > 1 and n > 1 then width = math.min(width, MAX_COLUMN) end
	COLUMN_W = width
	local heights = {}
	for i, sec in ipairs(run) do heights[i] = LayoutSection(sec) end
	local starts = Breaks(heights, n)
	local bottom = y
	for c, first in ipairs(starts) do
		local last = (starts[c + 1] or (#run + 1)) - 1
		local ox, oy = (c - 1) * (width + COLUMN_GAP), y
		for i = first, last do
			AnchorSection(run[i], ox, oy, c, heights[i])
			oy = oy + heights[i]
		end
		bottom = math.max(bottom, oy)
	end
	COLUMN_W = CONTENT_W
	return bottom
end

-- A section that takes the page's whole width whatever the columns: one the
-- layout's `spans` names (the line a page opens with).
local function FlowSpan(sec, y)
	COLUMN_W = CONTENT_W
	local h = LayoutSection(sec)
	-- The last line of a page (`foot`) stands at the foot of the window while the page is
	-- shorter than it.
	if sec.def.foot then
		y = math.max(y, (UI.view.height or 0) - PAD_WHOLE - h)
	end
	AnchorSection(sec, 0, y, 1, h)
	return y + h
end

-- Whether the simple view leaves out something this page would show.
local function LeavesOut(m)
	for _, sec in ipairs(m.sections) do
		for _, e in ipairs(sec.entries) do
			-- One under a switch that is off would not be drawn in the full view either.
			if e.isControl and SimpleHides(e, true) and ShownByModel(e) and not UnderOff(e) then return true end
		end
	end
	return false
end

-- One of the view's own sections, across the page at y while its rules show
-- it. Answers the y under it.
local function PaintChrome(sec, y, mode)
	if mode ~= "reflow" and Judge(sec) and mode ~= "layout" then RefreshRows(sec) end
	if not sec.visible then
		HideSection(sec)
		return y
	end
	return FlowSpan(sec, y)
end

-- The line under the page's title, saying what the page is for; answers the
-- y under it.
local function PaintBlurb(m, y)
	-- A page may say it by a function instead (Home: what the next press does,
	-- while there is a prompt to press; "" for no line at all). Its `blurb` is
	-- then the search's alone.
	local blurb = m.page.blurb
	if m.page.blurbNow then blurb = m.page.blurbNow() end
	if blurb and blurb ~= "" then
		m.blurb:SetText(blurb)
		-- Beside an example, no further than where it starts.
		m.blurb:SetWidth(math.floor(CONTENT_W - UI.view.sceneUsed))
		m.blurb:SetWordWrap(true)
		m.blurb:ClearAllPoints()
		m.blurb:SetPoint("TOPLEFT", UI.view.child, "TOPLEFT", PAD_LEFT, -y)
		m.blurb:Show()
		return y + UI.TextHeight(m.blurb, 15) + 14
	end
	m.blurb:Hide()
	return y
end

-- Over the sections: the page's title and its line, and nothing over the title: the
-- sidebar beside it lights the page and names its group, and every title stands at
-- one height. Answers the y under them.
local function PaintHead(m, y, mode)
	-- Home is titled by what it shows, by a function (Layout.lua).
	local heading = m.page.heading
	if type(heading) == "function" then heading = heading() end
	m.title:SetText(heading or m.page.title or "")
	y = y + PlaceScene(m, mode)
	m.title:SetWidth(math.floor(CONTENT_W - UI.view.sceneUsed))
	m.title:ClearAllPoints()
	m.title:SetPoint("TOPLEFT", UI.view.child, "TOPLEFT", PAD_LEFT, -y)
	m.title:Show()
	y = y + UI.TextHeight(m.title, 24) + 8
	y = PaintBlurb(m, y)
	return math.max(y, math.floor(UI.view.sceneFoot))
end

-- mode: nil reads every row again and lays the page out; "layout" places the
-- rows again without reading them (a row changed height by itself); "reflow"
-- also keeps which rows show as the last paint judged it, so nothing of the
-- model is asked: the window being dragged wider or narrower, every frame.
function UI.PaintPage(mode)
	if mode == true then mode = "layout" end
	CONTENT_W = ContentWidth()
	local m = UI.Model(UI.page)
	if mode == "reflow" and not m.judged then mode = "layout" end
	BuildFrames(m)
	stamp = stamp + 1
	COLUMN_W = CONTENT_W
	local whole = UI.WholePart(m.id)
	local y = whole and PAD_WHOLE or PAD_TOP
	if m.page.noHead or whole then
		-- A page whose head is pinned over it (Prompt look's stage), or a part
		-- with one of its own: its sections start at the top (Layout.lua, `noHead`).
		m.title:Hide()
		m.blurb:Hide()
		if UI.view.scene then UI.view.scene:Hide() end
	else
		y = PaintHead(m, y, mode)
	end
	-- Which sections show, all of them, before any is placed: the sidebar's
	-- sub-divisions are the ones with a section shown.
	for _, sec in ipairs(m.sections) do
		if mode ~= "reflow" then
			Judge(sec)
		end
	end
	m.judged = true
	-- A module's page with nothing for this character still says what it is, with its switch.
	local lead, any
	for _, sec in ipairs(m.sections) do
		if sec.def.lead then lead = sec else any = any or sec.visible end
	end
	if lead and not any and not lead.visible then
		for _, e in ipairs(lead.entries) do lead.visible = lead.visible or e.visible end
	end
	-- The sub-division in view, nil for the whole page: only its sections are
	-- placed, each fold of them open, and no caption is drawn over them.
	local sub = UI.SubInView(m.id)
	flat = sub ~= nil
	local captioned, open = flat, UI.State().open
	local columns = UI.ColumnsFor(CONTENT_W)
	m.columns = columns
	-- The sections in order, in runs: the ones before the folds, then the
	-- folds under their caption, a `span` section standing alone between runs.
	local run = {}
	local function Flush()
		if #run > 0 then
			y = FlowRun(run, y, columns)
			run = {}
		end
	end
	for _, sec in ipairs(m.sections) do
		-- A fold that opens by itself the first time it shows (Quick setup,
		-- while a new profile's questions wait), and is the player's after.
		if sec.visible and sec.def.openOnce then
			local state = UI.State()
			state.opened = type(state.opened) == "table" and state.opened or {}
			if not state.opened[sec.key] then
				state.opened[sec.key] = true
				state.open[sec.key] = true
			end
		end
		-- Out of the sub-division in view: put away, and not read.
		sec.away = sub ~= nil and sec.sub ~= nil and sec.sub ~= sub
		if mode == nil and sec.visible and not sec.away then
			-- A shut fold's rows are not drawn, so not read either.
			if not AsFold(sec) or open[sec.key] then RefreshRows(sec) end
		end
		if not sec.visible or sec.away then
			HideSection(sec)
		else
			-- Over the first fold of fine print: a `plain` fold (What's new
			-- on Start here) holds no setting and takes no caption.
			if AsFold(sec) and not sec.def.plain and not m.page.noCaption and not captioned then
				Flush()
				y = PlaceCaption(m, y)
				captioned = true
			end
			if sec.span then
				Flush()
				y = FlowSpan(sec, y)
			else
				run[#run + 1] = sec
			end
		end
	end
	Flush()
	-- Under the page: the way to the rest of its settings, or back to the few, where it has more.
	local more = MenuSections().more
	if mode ~= "reflow" then m.leavesOut = LeavesOut(m) end
	-- Not under a part drawn whole, which is all there: what is left out is of the others.
	if m.leavesOut and not whole then y = PaintChrome(more, y, mode) else HideSection(more) end
	if flat or not captioned then UI.ShowCaption(m, false) end
	UI.SetContentHeight(y + (whole and PAD_WHOLE or PAD_BOTTOM))
end

---------------------------------------------------------------------------
-- finding a row: the search jump and the share box
---------------------------------------------------------------------------

-- Opens the page a control is on, its fold with it (remembered open), and
-- scrolls the row into view. Answers the entry, or nil when it is not shown.
function UI.Reveal(path)
	local w = UI.Where(path)
	if not w then return nil end
	-- The sub-division that holds it, chosen and remembered as a click would.
	if w.sec.sub then UI.subOf[w.page] = w.sec.sub.key end
	if UI.page ~= w.page then UI.ShowPage(w.page) end
	UI.leadSought = w.sec.def.lead
	if w.sec.fold then UI.State().open[w.sec.key] = true end
	if w.e.layout.submenu then UI.State().open[ns.WindowWidgets.SubKey(w.e.layout.submenu)] = true end
	UI.Refresh()
	-- Left out by the simple view: nothing is lost, the full view opens on it.
	if not UI.RowShown(path) and UI.HiddenBySimple(path) then
		ns.SetMenuView("full")
		UI.Refresh()
	end
	if not UI.RowShown(path) then
		-- Not drawn under a switch that is off: the switch is what to show.
		local switch = UI.SwitchFor(path)
		if switch and switch.path ~= path then return UI.Reveal(switch.path) end
		return nil
	end
	local e = w.e
	local _, down = e.row:PartOf(path)
	UI.ScrollTo(e.y + (down or 0) - 30)
	return e
end

-- The row for a path on the page as built, for the search flash and tests.
function UI.RowFor(path)
	local w = UI.Where(path)
	return w and w.e.row or nil
end

-- Whether the row is drawn on the open page right now.
function UI.RowShown(path)
	local w = UI.Where(path)
	if not (w and w.page == UI.page and w.e.row and w.e.visible and w.sec.visible) then return false end
	-- One of several drawn as one row: its own rule too (a card a class has no use for).
	for _, sub in ipairs(w.e.subs or {}) do
		if sub.path == path and UI.Hidden(sub) then return false end
	end
	return UI.SectionOpen(w.sec)
end
