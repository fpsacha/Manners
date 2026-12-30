-- The row of fight cards as tools/render_cards.py draws it: the addon's own cards, placed,
-- dressed and lit by the addon's own code (Modules/Combat), on the mock client.
--
-- Run by render_prompt.lua's R.drive: `R` its table, `frame` the cards' frame, `set` the
-- other settings as "name=value,name=value", `after` the seconds since the cards lit.
local R, frame, set, after = ...

-- `scene=try`: Try it, as many seconds in as `after`. `scene=move`: Move on screen as the Fight page opens it, the whole screen, the row dragged
-- by `by=x,y` from where it stood. `own=up` or `own=gone`: a priest's Inner Fire card lit as in
-- a fight on WoW Forever, with the game's own tile over it, or taken away.
local own, scene = tostring(set):match("own=(%a+)"), tostring(set):match("scene=(%a+)")
local class = own and "PRIEST" or "MAGE"
Mock.class = class
if own then Mock.setFlavour("camelot") end
local ns = R.helpers.load()
Mock.class = class
Mock.knownSpells = setmetatable({}, { __index = function() return true end })
Mock.screenWidth, Mock.screenHeight = 1600, scene and 900 or 1000
R.helpers.boot(ns, {})
if own then
	-- The game's aura display, as far as a picture needs it: one frame for its one slot.
	local create = CreateFrame
	function CreateFrame(kind, ...)
		local f = create(kind == "AuraContainer" and "Frame" or kind, ...)
		if kind == "AuraContainer" then
			f.SetUnit, f.SetAuraSlotCandidateFilters = function() end, function() end
			f.AddAuraSlot = function(self, _, _, options)
				local slot = create("Button", nil, self)
				slot.SetIcon = function() end
				options.initializeFrame(slot)
			end
		end
		return f
	end
end
-- A name of its own for every spell, or the mock's one name makes one card of them all.
local named = ns.SpellNameFor
ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
ns.Guard("probe", ns.ProbeCapabilities)
ns.SpellNameFor = named
local opts = { cards = "6", lit = "1,3,6", pressed = "", place = "under", words = "true", size = "", effects = "" }
for name, value in tostring(set or ""):gmatch("([%w]+)=([^;]+)") do opts[name] = value end
if opts.effects ~= "" then ns.db.profile.prompt.effects = opts.effects end
local m = ns.db.profile.moments
if own then
	-- The game withholds the aura there, as it does in a fight.
	ns.Sense.OwnLevels = function(ids) return ids, false end
end
for i, entry in ipairs(ns.caps.moments.list) do
	m[entry.row.key] = i <= tonumber(opts.cards) or own ~= nil and entry.row.key == "own_innerfire"
end
ns.Prompt:ApplyStyle()
ns.Moments:Refresh()
local row = m.row
row.frame, row.words, row.size, row.place = frame, opts.words == "true", tonumber(opts.size), opts.place
ns.Moments.Place()
if scene == "try" then
	-- Try it, `after` seconds in: nothing below touches the cards.
	ns.Prompt:GetButton():Hide()
	for i, key in ipairs(row.order) do ns.MomentCard.SetIcon(ns.Moments:Slot(ns.caps.moments.byKey[key].row.slot), 1000 + (i - 1) % 6 + 1) end
	ns.Moments.Try.Start()
	for _ = 1, math.floor((tonumber(after) or 0) * 20) do Mock.advance(0.05) Mock.runTimers(0) end
	local snap = R.snap(ns, {})
	snap.button = nil
	return snap
end
if scene == "move" then
	ns.Moments.ToggleMove()
	local x, y = tostring(opts.by):match("(-?%d+),(-?%d+)")
	if x then
		ns.Mover.Checkpoint()
		ns.Moments.Row.Save(ns.Moments.Row.placed.x + tonumber(x), ns.Moments.Row.placed.y + tonumber(y))
	end
	ns.Mover.PaintBar()
end
local function has(list, i) return ("," .. list .. ","):find("," .. i .. ",", 1, true) ~= nil end
for i, key in ipairs(row.order) do
	local slot = ns.Moments:Slot(ns.caps.moments.byKey[key].row.slot)
	if slot and slot.armed then
		ns.MomentCard.SetIcon(slot, 1000 + (i - 1) % 6 + 1)
		local lit = scene ~= "move" and (has(opts.lit, i) or opts.lit == "all" or slot.tiled)
		if scene ~= "move" then slot.button:SetShown(lit) end
		slot.face:SetAlpha(1)
		slot.inner:SetAlpha(1)
		ns.MomentCard.Write(slot)
		if slot.tiled then
			slot.tile.art.icon:SetTexture(1000 + (i - 1) % 6 + 1)
			slot.tile.art.owner:SetShown(own == "up")
		end
		if lit and opts.ring then ns.MomentCard.Ring(slot) end
		if has(opts.pressed, i) then ns.MomentCard.Press(slot) end
	end
end
if scene ~= "move" then ns.Prompt:GetButton():Hide() end
Mock.advance(tonumber(after) or 0.4)
FrameTree.settle()
local snap = R.snap(ns, { title = frame, backdrop = "dusk" })
snap.button = not scene and ns.Moments.Row.Frame()._serial or nil
snap.scene = scene
return snap
