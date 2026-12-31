-- Manners -- options window: the page in the content area. Its sections and
-- rows, which of them show, pairs and columns measured in the
-- player's language, the folds, and what of it was changed.
--
-- Each page's rows are built the first time it is opened and kept: switching
-- pages hides one set and shows another, and a repaint re-reads values and
-- moves rows, never rebuilds them, so a slider being dragged or a box being
-- typed in is never pulled out from under the player.

local _, ns = ...
local L = ns.L
local UI = ns.WindowUI

-- path -> { page, sec, e }, for every placed control and note
local where = {}
local models = {}
-- While the page shows its changed settings alone, its folds are drawn open under their titles.
local flat = false
function UI.Flat() return flat end

-- Whether a section is drawn as a fold: its button, shut until it is pressed.
function UI.AsFold(sec)
	return sec.fold and not flat
end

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
				-- The part's own switch stands in its heading.
				if e.layout.head then sec.head = e end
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
-- A switch drawn as one of several cards is asked for itself.
local function SwitchOf(path)
	local w = UI.Where(path)
	return w and (w.e.subs and { item = UI.Item(path), kind = "toggle", path = path, level = 0 } or w.e)
end

local function UnderOff(e)
	local needs = e.layout.needs
	if not (e.parent or needs) or e.subs then return nil end
	if e.isControl and not UI.Disabled(e.item) then return nil end
	if needs then
		local first
		for _, path in ipairs(needs) do
			local on = SwitchOf(path)
			if on and not UI.Hidden(on.item) then
				if not SwitchedOff(on.item) then return nil end
				first = first or on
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
	-- One the layout itself has a rule for: which switches of other pages Home has room for.
	if e.layout.shows and not e.layout.shows() then return false end
	if SimpleHides(e) then return false end
	return UnderOff(e) == nil
end
UI.EntryShown = Shown

-- A row folded into another (a submenu's, a switch's own choices) is drawn while that is open.
local function FoldedAway(e)
	local sub = e.layout.submenu
	return sub ~= nil and not UI.State().open[ns.WindowWidgets.SubKey(sub)]
end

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
	-- Cards that stay on the page while their part is off (`waits`): its switch first.
	local waits = w.e.layout.waits and UI.Item(w.e.layout.waits)
	if waits then return SwitchedOff(waits) and waits or nil end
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
		e.shown = Shown(e)
		-- With the changed ones alone on the page, only those, each under its heading.
		if UI.changedOnly and UI.changedOnly == sec.page then
			e.visible = e.shown and UI.EntryChanged(e)
		else
			e.visible = e.shown and not FoldedAway(e)
		end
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
	if sec.visible and sec.def.shows and not sec.def.shows() then sec.visible = false end
	-- A module's switch stands behind the page's name. The page
	-- shows it too only while the module is off, its change waits for a reload, or the
	-- search was asked for it (UI.Reveal), until the page is left.
	if sec.def.lead and UI.leadSought ~= sec.def.lead and not UI.ModuleOff(sec.def.lead) and not UI.ModuleWaits(sec.def.lead) then sec.visible = false end
	-- What the page draws of it besides its rows, read with them, so a reflow asks nothing again:
	-- whether it is off (its own switch, in its heading), its icon, how it stands and how many
	-- of its settings were changed.
	local off = sec.def.off
	sec.isOff = sec.visible and off ~= nil and (off.when and off.when() == true
		or not off.when and sec.head ~= nil and ns.WindowBind.Value(sec.head.item) ~= true)
	if sec.visible and UI.AsFold(sec) then
		sec.says, sec.saysShort = UI.FoldSummary(sec)
		-- Its switch cannot be used now: why, in that line's place.
		local head = sec.head and sec.head.visible and UI.Disabled(sec.head.item) and sec.head
		local why = head and head.row and ns.WindowWidgets.OffNote({ item = head.item, off = true })
		if why then sec.says, sec.saysShort = why, nil end
		sec.changes = UI.SectionChanges(sec)
	end
	sec.iconTex = sec.visible and sec.fold and sec.def.icon ~= nil and SectionIcon(sec.def) or nil
	sec.iconDim = sec.iconTex ~= nil and SectionOff(sec)
	return sec.visible
end

---------------------------------------------------------------------------
-- what differs from the default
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

-- The box of lines no longer holds the set's own, but the player's; and a set other than
-- Role-play is in it. One change, so one of the two counts it.
local function LinesWritten()
	local speech = Profile().speech
	if ns.InCharacter and ns.InCharacter.Active(speech) then return false end
	return ns.PhraseSetText ~= nil and speech.phrases ~= ns.PhraseSetText(speech.presetChoice or "roleplay")
end
local function SetChanged()
	return (Profile().speech.presetChoice or "roleplay") ~= "roleplay" and not LinesWritten()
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
	["click.thankEmoteMore"] = function() return next(Profile().prompt.thankEmoteMore or {}) ~= nil end,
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
	["click.preset"] = SetChanged,
	["click.phrases"] = LinesWritten,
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

-- Whether a control counts as one changed setting: it has its ribbon by this, the foot's count
-- and its button go by it, and so does What I changed.
function UI.CountsChanged(path, item)
	if not item or not item.def then return false end
	-- A fight card that is on is a pick, as a module that is on is: every one of them starts off.
	if path:find("^appearance%.moment") and item.def.type == "toggle" then return false end
	if not (MARKED[item.def.type] or DIFFERS[path] or FIELDS[path]) then return false end
	return UI.IsChanged(path, item) or UI.Differs(path, item)
end

-- The changed settings among an entry's own, one row or one drawn of several.
local function ChangedParts(e)
	local out = {}
	if not e.isControl then return out end
	for _, item in ipairs(e.subs or { e.item }) do
		if not UI.Hidden(item) and not UI.Disabled(item) and UI.CountsChanged(item.path, item) then out[#out + 1] = item end
	end
	return out
end

-- How many rows are folded into this one now, and how many settings of them were changed.
function UI.SubRows(path)
	local w, n, changed = UI.Where(path), 0, 0
	for _, e in ipairs(w and w.sec.entries or {}) do
		if e.layout.submenu == path and Shown(e) then n, changed = n + 1, changed + #ChangedParts(e) end
	end
	return n, changed
end

function UI.EntryChanged(e) return #ChangedParts(e) > 0 end

-- How many settings of the open page were changed, each once, folded or not.
function UI.PageChanges()
	local n = 0
	for _, sec in ipairs(UI.Model(UI.page).sections) do
		for _, e in ipairs(sec.entries) do
			if e.shown then n = n + #ChangedParts(e) end
		end
	end
	return n
end

-- How many of a section's settings were changed, for its fold's ribbon.
function UI.SectionChanges(sec)
	local n = 0
	for _, e in ipairs(sec.entries) do
		if e.shown then n = n + #ChangedParts(e) end
	end
	return n
end

-- The page with its changed settings alone, or whole again.
function UI.ShowChangedHere(on)
	UI.changedOnly = on and UI.page or nil
	UI.view.scrollY = 0
	UI.Refresh()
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

local function BuildFrames(m)
	if m.built then return end
	local Flow = UI.Flow
	for _, sec in ipairs(m.sections) do
		-- A section of the cloth stands in the head (WindowHome.lua).
		local child = sec.def.cloth and UI.HeroFrame() or UI.view.child
		if sec.fold then
			sec.button = Flow.FoldButton(sec, child)
		end
		-- A fold has a title too: drawn open under it while the page shows what was changed.
		if sec.def.title or sec.headerItem then Flow.SectionTitle(sec, child) end
		for _, e in ipairs(sec.entries) do e.row = BuildRow(e, child) end
	end
	-- The one heading over the page's folds.
	m.finer = { key = m.id .. ".finer", def = { title = m.page.caption or L["The finer points"] }, entries = {}, page = m.id }
	Flow.SectionTitle(m.finer, UI.view.child)
	m.built = true
end

-- Another page is shown, or the window shut: a page that wants to know hears it (`left`).
function UI.LeftPage(id)
	local page = UI.Layout().pages[id]
	if page and page.left then ns.Guard("options page left", page.left) end
end

-- Put a page's frames away when another one is shown.
function UI.HidePage(id)
	local m = models[id]
	if not (m and m.built) then return end
	UI.LeftPage(id)
	UI.Flow.HideSection(m.finer)
	for _, sec in ipairs(m.sections) do UI.Flow.HideSection(sec) end
	m.sorted, m.roomFor = nil, nil
	if m.page.hero then UI.HideHero() end
	if m.page.stage then ns.WindowStage.Hide() end
end

---------------------------------------------------------------------------
-- a page's words
---------------------------------------------------------------------------

local function SectionText(sec)
	local title = sec.def.title
	if type(title) == "function" then title = title() end
	if title then return title end
	local item = sec.headerItem
	return item and ns.WindowBind.Text(item, "name") or ""
end
UI.SectionText = SectionText

-- How a fold stands, in the one line under its name: its own words where the layout has them
-- (`summary`, with shorter ones for when the first are too long), else how many of its
-- switches are on, else how many settings it holds.
function UI.FoldSummary(sec)
	local own, short = sec.def.summary, nil
	if type(own) == "function" then own, short = own() end
	if type(own) == "string" and own ~= "" then return own, short end
	local count, switches, on = 0, 0, 0
	for _, e in ipairs(sec.entries) do
		if e.isControl and e.visible then
			count = count + 1
			if e.kind == "toggle" then
				switches = switches + 1
				if ns.WindowBind.Value(e.item) == true then on = on + 1 end
			end
		end
	end
	if count == 0 then return "" end
	if switches == count then return L["%d of %d on"]:format(on, switches) end
	if count == 1 then return L["1 setting"] end
	return L["%d settings"]:format(count)
end

-- Every row re-reads its label, value and greyed-out state; the widget
-- leaves a slider being dragged and a box being typed in alone. A row that
-- throws is named once and left out of this paint.
local function RefreshRow(e, row)
	row:Refresh()
	-- The ribbon before a setting that is not at its default (W.PaintChanged), and before each
	-- of several drawn as one row.
	if not e.isControl then return end
	if e.subs then ns.WindowWidgets.PaintParts(row, ChangedParts(e)) else ns.WindowWidgets.PaintChanged(row, e.path) end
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


-- Whether a section's rows are on screen as far as the page goes: a fold is while it is open.
-- (`shut`: they are all shut, for the measuring of a page, UI.PaintPage.)
local shut = false
function UI.SectionOpen(sec)
	if flat or not sec.fold then return true end
	if shut then return false end
	local open = UI.State().open[sec.key]
	return open == true or open == nil and sec.roomed == true
end

-- A fold opened or shut by hand; one the page had opened by itself stays shut then.
function UI.ToggleFold(sec)
	local open = UI.State().open
	if UI.SectionOpen(sec) then open[sec.key] = nil else open[sec.key] = true end
	if open[sec.key] == nil and sec.roomed then open[sec.key] = false end
	UI.Refresh()
end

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

---------------------------------------------------------------------------
-- the tabs of a page
---------------------------------------------------------------------------

-- A page whose parts all stand in the window shows them whole, as panels under each other
-- (`m.fits`, UI.PaintPage). One that has more
-- of several parts has a tab for each, in the page's order, and shows one at a time. A part
-- is a section with a name and those that stand with it: a nameless one, a fold that is a row of
-- it, one that says so (the layout's `with`). The folds of a page are one part, the last. A page
-- with one part has no tabs, nor one the layout wants `whole`; the changed settings alone have
-- none either. What each part is follows from which sections show, so it is asked at every paint.
-- `m.want`: the section to be led to, whose tab is the next paint's.
UI.session.tabs = {}

local function FindTabs(m, alone)
	local list, finer, early = {}, nil, {}
	for _, sec in ipairs(m.sections) do
		sec.tab, sec.away = nil, nil
		if sec.visible and not sec.def.cloth then
			local last = list[#list]
			if sec.fold and not sec.def.asRow then
				finer = finer or { key = m.finer.key, title = m.finer }
				sec.tab = finer
			elseif last and (sec.def.with or sec.def.asRow or not (sec.def.title or sec.headerItem)) then
				sec.tab = last
			elseif sec.def.title or sec.headerItem then
				sec.tab = { key = sec.key, title = sec }
				list[#list + 1] = sec.tab
			else
				early[#early + 1] = sec
			end
		end
	end
	if finer then list[#list + 1] = finer end
	for _, sec in ipairs(early) do sec.tab = list[1] end
	local want = m.want
	m.want, m.tabs, m.tab = nil, nil, nil
	if m.page.whole or m.page.hero or alone or m.fits or #list < 2 then return end
	local chosen = UI.session.tabs
	if want == m.finer then chosen[m.id] = m.finer.key elseif want and want.tab then chosen[m.id] = want.tab.key end
	m.tabs, m.tab = list, list[1]
	for _, tab in ipairs(list) do if tab.key == chosen[m.id] then m.tab = tab end end
	for _, sec in ipairs(m.sections) do sec.away = sec.tab ~= nil and sec.tab ~= m.tab or nil end
end

-- What a tab says: its first section's own word for it (the layout's `tab`), or its name.
function UI.TabText(tab)
	local def = tab.title.def
	return UI.Plain(def and def.tab or UI.SectionText(tab.title))
end

-- The tab with this key, from the top of it.
function UI.ShowTab(key)
	UI.session.tabs[UI.page] = key
	UI.view.scrollY = 0
	UI.Refresh()
	if UI.Shown() then ns.WindowWidgets.FadeIn(UI.view.child, 0.12) end
end

-- What is left free under the last thing on a page.
local PAGE_FOOT = 24
-- A list with the ones that are on first (the layout's `onFirst`), each with what is indented under
-- it: put in that order as the page is opened and left so while it is, or a row would jump away
-- from the pointer as it is switched.
local function OnFirst(sec)
	local on, off, block = {}, {}, nil
	for _, e in ipairs(sec.entries) do
		if e.level == 0 or not block then
			local value = e.isControl and not e.subs and ns.WindowBind.Value(e.item)
			block = (e == sec.head or e.isControl and value ~= false and value ~= "off") and on or off
		end
		block[#block + 1] = e
	end
	for _, e in ipairs(off) do on[#on + 1] = e end
	sec.entries = on
end

-- mode: nil reads every row again and lays the page out; "layout" places the
-- rows again without reading them (a row changed height by itself); "reflow"
-- also keeps which rows show as the last paint judged it, so nothing of the
-- model is asked: the window being dragged wider or narrower, every frame.
local function Paint(mode)
	if mode == true then mode = "layout" end
	local m, Flow = UI.Model(UI.page), UI.Flow
	if mode == "reflow" and not m.judged then mode = "layout" end
	BuildFrames(m)
	if not m.sorted then
		m.sorted = true
		for _, sec in ipairs(m.sections) do if sec.def.onFirst then ns.Guard("options list", OnFirst, sec) end end
	end
	-- Nothing left of the changed ones: the page is whole again.
	if mode ~= "reflow" and UI.changedOnly == m.id then
		for _, sec in ipairs(m.sections) do Judge(sec) end
		if UI.PageChanges() == 0 then UI.changedOnly = nil end
	end
	local alone = UI.changedOnly == m.id
	local top = UI.Measures().top
	-- Which sections show, all of them, before any is placed: the links
	-- down the page name the ones that are there.
	for _, sec in ipairs(m.sections) do
		if mode ~= "reflow" then
			Judge(sec)
		end
	end
	m.judged = true
	if mode ~= "reflow" then FindTabs(m, alone) end
	local clothed = {}
	for _, sec in ipairs(m.sections) do if sec.def.cloth then clothed[#clothed + 1] = sec end end
	-- A module's page with nothing for this character still says what it is, with its switch.
	local lead, any
	for _, sec in ipairs(m.sections) do
		if sec.def.lead then lead = sec else any = any or sec.visible end
	end
	if lead and not any and not lead.visible and not alone then
		for _, e in ipairs(lead.entries) do lead.visible = lead.visible or e.visible end
	end
	flat = alone
	Flow.Begin(m)
	-- The sections in order, in runs: some beside each other, some folds together under one
	-- heading, one that has the page's width to itself (`span`).
	local run, folds, captioned = {}, {}, false
	local function Flush()
		if #run > 0 then Flow.Run(run) end
		if #folds > 0 then
			-- (A page may be all folds: no heading.)
			local caption = not captioned and not m.tabs and not m.page.noCaption and m.finer or nil
			captioned = captioned or caption ~= nil
			Flow.Folds(folds, caption)
		end
		run, folds = {}, {}
	end
	local list, after, short = {}, {}, UI.Measures().kind.says == false
	for _, sec in ipairs(m.sections) do
		-- A fold that stands at the end of another section's rows has a place of its own, after the
		-- rest, in a low window.
		if sec.def.beside and short then after[#after + 1] = sec else list[#list + 1] = sec end
	end
	for _, sec in ipairs(after) do list[#list + 1] = sec end
	for _, sec in ipairs(list) do
		if mode == nil and sec.visible and not sec.away then
			-- A shut fold's rows are not drawn, so not read either.
			-- (But for its own switch, which stands on it.)
			if UI.SectionOpen(sec) then RefreshRows(sec)
			elseif sec.head and sec.head.row and sec.head.visible then ns.Guard("options row " .. sec.head.path, RefreshRow, sec.head, sec.head.row) end
		end
		if sec.def.cloth then
			-- (Laid once the page is, below.)
		elseif not sec.visible or sec.away then
			Flow.HideSection(sec)
		elseif UI.AsFold(sec) and (sec.def.beside and not short or sec.def.asRow and #run > 0) then
			run[#run + 1] = sec
		elseif UI.AsFold(sec) then
			if #run > 0 then Flush() end
			folds[#folds + 1] = sec
		else
			-- (`breaks`: it begins a pair of its own, so that two headings stand on one line.)
			if #folds > 0 or sec.def.breaks then Flush() end
			if sec.span then
				Flush()
				Flow.Whole(sec)
			else
				run[#run + 1] = sec
			end
		end
	end
	Flush()
	m.finer.visible = captioned or m.tabs ~= nil and m.tabs[#m.tabs].title == m.finer
	if not captioned then Flow.HideSection(m.finer) end
	-- Under the page: the way to the rest of its settings, or back to the few, where it has more.
	local more = MenuSections().more
	if mode ~= "reflow" then
		m.leavesOut = LeavesOut(m)
		if Judge(more) and mode == nil then RefreshRows(more) end
	end
	if m.leavesOut and more.visible and not alone then Flow.Whole(more) else Flow.HideSection(more) end
	-- (Home's last row stands on the foot.)
	local foot = m.page.hero and UI.HeroUp() and 4 or PAGE_FOOT
	UI.SetContentHeight(Flow.Finish(top, UI.view.height - foot) + foot)
	if m.page.hero then UI.LayHero(UI.Measures(), clothed) end
	if m.page.stage then ns.WindowStage.Paint() end
	return m, UI.view.height - foot - Flow.Least(top)
end

-- A page with room to spare opens a few of its folds by itself (the layout's `roomy`, and all of
-- those that have a tab of their own), as many as
-- stand on it without scrolling, the first ones first. Asked as the page is opened and as the window
-- is another size, never in between, or a fold would shut while something else is set; and not of a
-- fold the player shut.
-- Whether all of the page stands in the window without its tabs, its folds shut: laid once so, and
-- found out as the page is opened, as the window is another size and as the view changes. Not in
-- between: the page does not turn into tabs under the pointer because a switch has more under it.
-- Answers what it has to spare where that paint is the one to keep.
local function Measured(m)
	local size = UI.WIDTH .. "x" .. UI.HEIGHT .. (ns.MenuView and ns.MenuView() or "")
	if m.fitFor == size or m.page.whole or m.page.hero or UI.changedOnly == m.id then return nil end
	m.fitFor, m.roomFor = size, nil
	local want, had = m.want, m.fits
	m.want, m.fits, shut = nil, true, true
	local ok, _, spare = pcall(Paint, nil)
	shut = false
	if not ok then
		m.fits = had
		error(_, 0)
	end
	m.want = want
	m.fits = spare + UI.HEADER - UI.header.base >= 0
	FindTabs(m, false)
	-- The head with its tabs or without, so that what follows has the room there is.
	UI.FitHead()
	for _, sec in ipairs(m.sections) do if sec.fold and UI.State().open[sec.key] == true then return nil end end
	return m.fits or nil
end

function UI.PaintPage(mode)
	local kept = mode == nil and Measured(UI.Model(UI.page)) or nil
	local m, spare = Paint(kept and "layout" or mode)
	if mode ~= nil or flat then return end
	local size = UI.view.height .. "x" .. UI.PageWidth() .. (m.tab and m.tab.key or "")
	if m.roomFor == size then return end
	m.roomFor = size
	local folds = {}
	for _, sec in ipairs(m.sections) do
		if (sec.def.roomy or m.tabs or m.fits) and sec.fold and not sec.def.asRow and not sec.away then
			local was = sec.roomed
			sec.roomed = nil
			if sec.visible and UI.AsFold(sec) and UI.State().open[sec.key] == nil then folds[#folds + 1] = sec end
			if was then spare = nil end
		end
	end
	if #folds == 0 then return end
	if not spare then spare = select(2, Paint(nil)) end
	if spare < 85 then return end
	for _, sec in ipairs(folds) do sec.roomed = true end
	for i = #folds, 1, -1 do
		if select(2, Paint(nil)) >= 0 then return end
		folds[i].roomed = nil
	end
	Paint(nil)
end

---------------------------------------------------------------------------
-- finding a row: the search jump and the share box
---------------------------------------------------------------------------

-- Opens the page a control is on, its fold with it (remembered open), and
-- scrolls the row into view. Answers the entry, or nil when it is not shown.
function UI.Reveal(path)
	local w = UI.Where(path)
	if not w then return nil end
	UI.changedOnly = nil
	if UI.page ~= w.page then UI.ShowPage(w.page) end
	UI.leadSought = w.sec.def.lead
	-- What stands behind a new profile's questions is shown in their place.
	UI.askedPast = nil
	local gone = w.sec.def.shows or w.e.layout.shows
	if gone and not gone() then UI.askedPast = true end
	if w.sec.fold and w.e ~= w.sec.head then UI.State().open[w.sec.key] = true end
	UI.Model(w.page).want = w.sec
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
	-- One drawn with others in one row: from the top of them, unless it stands further down than
	-- the window shows.
	if (down or 0) + 90 < UI.view.height then down = 0 end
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
	if not (w and w.page == UI.page and w.e.row and w.e.visible and w.sec.visible and not w.sec.away) then return false end
	-- One of several drawn as one row: its own rule too (a card a class has no use for).
	for _, sub in ipairs(w.e.subs or {}) do
		if sub.path == path and UI.Hidden(sub) then return false end
	end
	-- A fold's own switch stands on it, shut or open.
	return w.e == w.sec.head or UI.SectionOpen(w.sec)
end

-- A part of the open page brought into view, its tab chosen, its fold opened, and its heading
-- washed: what the words that lead to a part of a page do.
function UI.JumpTo(sec)
	if not sec or not sec.visible then return end
	local m = UI.Model(UI.page)
	m.want = sec
	if sec.fold and not UI.SectionOpen(sec) then UI.State().open[sec.key] = true end
	UI.view.scrollY = 0
	UI.Refresh()
	-- The first of its tab is at the top of the page.
	if not (m.tab and m.tab.title == sec) then UI.ScrollTo((sec.y or sec.top or 0) - 10) end
	local wash = sec.title and sec.title:IsShown() and sec.wash or nil
	if not wash or not C_Timer then return end
	wash:SetAlpha(1)
	wash:Show()
	-- Gone in 0.6 s, in steps, with no script left behind.
	sec.washing = (sec.washing or 0) + 1
	local run = sec.washing
	for i = 1, 12 do
		C_Timer.After(i * 0.05, function()
			if run ~= sec.washing then return end
			wash:SetAlpha(1 - i / 12)
			if i == 12 then wash:Hide() end
		end)
	end
end

-- A page opened at one of its parts, by the key its section has.
function UI.ShowPart(id, key)
	if UI.page ~= id or UI.Searching() then UI.ShowPage(id) end
	local m = UI.Model(id)
	if m.finer and m.finer.key == key then return UI.JumpTo(m.finer) end
	for _, sec in ipairs(m.sections) do
		if sec.key == key then return UI.JumpTo(sec) end
	end
end
