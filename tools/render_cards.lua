-- The row of fight cards as tools/render_cards.py draws it: the addon's own cards, placed,
-- dressed and lit by the addon's own code (Modules/Combat), on the mock client.
--
-- Run by render_prompt.lua's R.drive: `R` its table, `frame` the cards' frame, `set` the
-- other settings as "name=value,name=value", `after` the seconds since the cards lit.
local R, frame, set, after = ...

-- The game's own icon of each spell (SpellMisc.SpellIconFileDataID, WoW Forever).
local ICONS = { [2139] = 135856, [1953] = 135736, [12472] = 135865, [12051] = 136075, [130] = 135992, [543] = 135806,
		[6143] = 135850, [11426] = 135988, [7302] = 135843, [11958] = 135841, [1463] = 136153, [6117] = 135991 }
local MANA_GEM = 134116

-- The move screen (Prompt/Move.lua), the hand in it moved by the addon's own code. `layout`:
-- `owner` the cards in groups round the screen, `row` one row of `cards`, `over` two groups on
-- each other; `act`: `first` as it opens, `rest` pointing at a card, `only` at its tag, `pull`
-- one card held over another group, `drag` a group on its way, `line` lined up with another,
-- `corner` held, `onecorner` that of one card of a group, `side` held, `chosen` a group, `one`
-- a card of it, `over` one on another, `ask` and `try`; and to see how it moves, with `t` the
-- seconds since (0.6, all at rest): `open` from its first frame (`known=true`: not a first
-- visit), `land` a card let go of in another group, `back` by Escape, `column` a group turned,
-- `shape` its picture pointed at, `rope` a box drawn round two lone cards and `several` what it
-- chose, `all` *Tidy up* (or `to=oneRow`) pointed at, `grip` the tag and `grab` a corner, `hint` the tag after a first drag.
function R.moveScreen(ns, opts, keys)
	local Groups, Mover, m = ns.Moments.Groups, ns.Mover, ns.db.profile.moments
	local function row(spell)
		for _, entry in ipairs(ns.caps.moments.list) do
			for _, id in ipairs(entry.row.ranks or entry.row.makes or {}) do
				if id == spell then return entry.row.key end
			end
		end
	end
	if opts.layout == "owner" then
		for _, entry in ipairs(ns.caps.moments.list) do m[entry.row.key] = false end
		local size = tonumber(opts.size) or 48
		local function G(x, y, upright, ...) return { x = x, y = y, upright = upright, size = size, keys = { ... } } end
		local wide = Mock.screenWidth > 1700
		if wide then
			-- Where a player's own picture has them (30 December 2026).
			size = tonumber(opts.size) or 37
			local gap = tonumber(opts.gap) or 30
			local column = G(646, 6, true, row(543), row(11426), row(6143), row(7302) or row(1463))
			column.gap = gap
			m.groups = { column, G(-884, 213, nil, row(12472)), G(-884, 85, nil, row(1953)), G(-628, -231, true, row(12051), row(10053)),
				G(363, -205, nil, row(2139)), G(507, 54, true, "@cure"), G(507, -42, true, "@breakfree"), G(678, -396, nil, row(130)) }
			m.groups[4].gap = 35
		else
		m.groups = { G(518, 40, true, row(543), row(11426), row(6143), row(7302) or row(1463)), G(-625, 137, true, row(12472), row(1953)),
			G(-438, -150, true, row(12051), row(10053)), G(300, 180, nil, row(2139)), G(380, 27, true, "@cure", "@breakfree"), G(518, -275, nil, row(130)) }
		end
		for _, g in ipairs(m.groups) do for i = #g.keys, 1, -1 do if m[g.keys[i]] == false then m[g.keys[i]] = true end end end
	elseif opts.layout == "over" then
		m.groups = { { x = 200, y = 60, upright = true, keys = { keys[1], keys[2], keys[3] } }, { x = 235, y = 110, keys = { keys[4], keys[5] } } }
	end
	if opts.others then
		ns.db.profile.ownBuffs.apart = true
		MannersAchievementsDB = MannersAchievementsDB or {}
		MannersAchievementsDB.notification = "banner"
		MannersAchievementsDB.banner = { point = "CENTER", relPoint = "CENTER", x = 24, y = Mock.screenWidth > 1700 and 458 or 353 }
		if Mock.screenWidth > 1700 then
			local p, s = ns.db.profile.prompt, ns.db.profile.supplies
			p.point, p.relPoint, p.x, p.y = "CENTER", "CENTER", 42, -403
			s.point, s.relPoint, s.x, s.y = "CENTER", "CENTER", -268, -393
		end
	end
	ns.Moments:Refresh()
	local halfW, halfH = Mock.screenWidth / 2, Mock.screenHeight / 2
	local cursor = { halfW + 128, halfH - 32 }
	rawset(_G, "GetCursorPosition", function() return cursor[1], cursor[2] end)
	-- Every frame says where it is, by its anchors.
	Mock.geometry = { width = Mock.screenWidth, height = Mock.screenHeight }
	-- What a new player is told once, only where it is to be seen.
	local known, act = ns.db.global, opts.act or "rest"
	known.moveCorner = act ~= "grab" or nil
	known.moveSeen, known.moveOne = act ~= "open" and act ~= "first" or opts.known == "true" or nil, act ~= "hint" or nil
	ns.PromptMove.Begin()
	local function dress()
		for i, entry in ipairs(ns.Moments.Rows()) do
			local slot = ns.Moments:Slot(entry.row.slot)
			local file = entry.row.items and MANA_GEM
			for _, id in ipairs(entry.row.ranks or {}) do file = file or ICONS[id] end
			if slot and slot.armed then ns.MomentCard.SetIcon(slot, file or 1000 + (i - 1) % 6 + 1) end
		end
	end
	dress()
	local function to(x, y)
		cursor[1], cursor[2] = x + halfW, y + halfH
		Mock.advance(0.06)
		Mover.Tick(0.06)
	end
	local function hold(x, y, dx, dy)
		to(x, y)
		Mover.Down("LeftButton")
		for k = 1, 12 do to(x + dx * k / 12, y + dy * k / 12) end
		for _ = 1, 6 do to(x + dx, y + dy) end
	end
	local on = opts.on or (opts.layout == "owner" and row(11426)) or keys[2] or keys[1]
	local card = Groups.at[on]
	local p = Groups.placed[card.group]
	local tag = p.side and { card.x + (p.side == "left" and -1 or 1) * (card.cell / 2 + 20), card.y } or { card.x, card.y - card.cell / 2 - 14 }
	local function click(x, y)
		to(x, y)
		Mover.Down("LeftButton")
		Mover.Up("LeftButton")
	end
	local function one()
		click(card.x, card.y)
		to(card.x, card.y)
		local b = Mover.TagBox(on)
		click((b[1] + b[2]) / 2, (b[3] + b[4]) / 2)
		to(card.x, card.y)
	end
	if opts.undo then
		ns.Mover.Checkpoint()
	end
	if act == "first" or act == "open" then
		cursor[1], cursor[2] = halfW + 128, halfH - 32
		ns.PromptMove.Finish()
		ns.PromptMove.Begin()
		dress()
	elseif act == "land" or act == "back" then
		local cast, there = Groups.at[row(2139)] or card, Groups.at[row(6143)] or Groups.at[keys[4]]
		hold(cast.x, cast.y, there.x + 40 - cast.x, there.y - 20 - cast.y)
		if act == "land" then Mover.Up("LeftButton") else Mover.KeyDown(Mover.Keys(), "ESCAPE") end
	elseif act == "column" or act == "shape" then
		click(card.x, card.y)
		for _ = 1, 6 do to(card.x, card.y) end
		local b = Mover.BarPart(opts.to or "row")
		b:GetScript(act == "shape" and "OnEnter" or "OnClick")(b)
	elseif act == "rope" or act == "several" then
		-- A box round the lone cards beside the column, and let go of.
		local a, b = Groups.at["@cure"] or card, Groups.at["@breakfree"] or card
		hold(math.min(a.x, b.x) - 60, math.max(a.y, b.y) + 60, math.abs(a.x - b.x) + 130, -math.abs(a.y - b.y) - 125)
		if act == "several" then Mover.Up("LeftButton") end
	elseif act == "all" then
		-- One row or Tidy up pointed at.
		local b = Mover.BarPart(opts.to or "tidy")
		to((b:GetLeft() + b:GetRight()) / 2 - halfW, b:GetTop() - 20 - halfH)
		b:GetScript("OnEnter")(b)
	elseif act == "grip" then
		to(card.x, card.y)
		local b = Mover.TagBox(on)
		to((b[1] + b[2]) / 2, (b[3] + b[4]) / 2)
	elseif act == "grab" then
		to(card.x, card.y)
		local o = Mover.Outline(Mover.Find("g:" .. p.keys[1]))
		to(o[2], o[4])
	elseif act == "hint" then
		hold(card.x, card.y, 40, 20)
		Mover.Up("LeftButton")
		card = Groups.at[on]
		to(card.x, card.y)
	elseif act == "try" then
		Mover.Try()
	elseif act == "one" then
		one()
	elseif act == "onecorner" then
		one()
		local o = Mover.Outline(Mover.Chosen())
		hold(o[2], o[3], tonumber(opts.dx) or 17, tonumber(opts.dy) or -17)
	elseif act == "line" then
		local cast, fear = Groups.at[row(2139)], Groups.at["@breakfree"]
		hold(cast.x, cast.y, fear.x - cast.x + 4, fear.y - (tonumber(opts.dy) or 116) - cast.y)
	elseif act == "over" then
		local cast, there = Groups.at[row(2139)], Groups.at[row(6143)]
		Mock.modifiers.alt = true
		hold(cast.x, cast.y, there.x + 24 - cast.x, there.y - 20 - cast.y)
		Mover.Up("LeftButton")
		Mock.modifiers.alt = nil
	elseif act == "only" then
		to(card.x, card.y)
		to(tag[1], tag[2])
	elseif act == "pull" and Mock.screenWidth > 1700 then
		local cast = Groups.at[row(2139)]
		hold(cast.x, cast.y, 712 - cast.x, -13 - cast.y)
	elseif act == "pull" then
		local blink, there = Groups.at[row(1953)] or card, Groups.at[row(2139)]
		to(blink.x, blink.y)
		local q = Groups.placed[blink.group]
		local bx = q.side == "left" and blink.x - blink.cell / 2 - 24 or q.side and blink.x + blink.cell / 2 + 24 or blink.x
		local by = q.side and blink.y or blink.y - blink.cell / 2 - 14
		to(bx, by)
		hold(bx, by, there.x + 72 - bx, there.y - 22 - by)
	elseif act == "drag" then
		hold(card.x, card.y, tonumber(opts.dx) or -120, tonumber(opts.dy) or -60)
	elseif act == "corner" then
		to(card.x, card.y)
		local o = Mover.Outline(Mover.Find("g:" .. p.keys[1]))
		hold(o[1], o[4], tonumber(opts.dx) or -9, tonumber(opts.dy) or 40)
	elseif act == "side" then
		click(card.x, card.y)
		local o = Mover.Outline(Mover.Find("g:" .. p.keys[1]))
		if p.upright then hold(o[2], card.y, tonumber(opts.dx) or 70, 0) else hold(p.x, o[3], 0, tonumber(opts.dy) or -70) end
	elseif act == "chosen" then
		to(card.x, card.y)
		Mover.Down("LeftButton")
		Mover.Up("LeftButton")
	elseif act == "rest" then
		to(card.x, card.y)
	elseif act == "ask" then
		hold(card.x, card.y, 30, 30)
		Mover.Up("LeftButton")
		Mover.Choose(nil)
		Mover.Ask(true)
	end
	local dim = Mover.Dim()
	for _ = 1, math.floor((tonumber(opts.t) or 0.6) * 60 + 0.5) do
		Mock.advance(1 / 60)
		Mover.Tick(1 / 60)
		if dim:GetScript("OnUpdate") then dim:GetScript("OnUpdate")(dim, 1 / 60) end
	end
	FrameTree.settle()
	if act ~= "open" and act ~= "try" then dim:SetAlpha(1) end
	local snap = R.snap(ns, { title = "", backdrop = "dusk" })
	snap.button, snap.scene = nil, "move"
	snap.screen.width = Mock.screenWidth
	snap.cursor = { x = cursor[1] - halfW, y = cursor[2] - halfH }
	return snap
end

-- `scene=try`: Try it, as many seconds in as `after`. `scene=move`: Move on screen as the Fight page opens it, the whole screen, the row dragged
-- by `by=x,y` from where it stood. `own=up` or `own=gone`: a priest's Inner Fire card lit as in
-- a fight on WoW Forever, with the game's own tile over it, or taken away.
-- `others=true`: an undead's break free and cure among the cards. `spread=true`: in groups of
-- several shapes and sizes round the screen.
local own, scene = tostring(set):match("own=(%a+)"), tostring(set):match("scene=(%a+)")
local class = own and "PRIEST" or "MAGE"
Mock.class = class
if own or scene == "move" then Mock.setFlavour("camelot") end
local ns = R.helpers.load()
Mock.class = class
Mock.knownSpells = setmetatable({}, { __index = function() return true end })
if tostring(set):find("others=true", 1, true) then Mock.playerRace = "Scourge" end
Mock.screenWidth, Mock.screenHeight = 1600, scene and 900 or 1000
do
	local w, h = tostring(set):match("screen=(%d+)x(%d+)")
	if w then Mock.screenWidth, Mock.screenHeight = tonumber(w), tonumber(h) end
end
R.helpers.boot(ns, {})
-- The owner's own screen has the game's tiles too: where they are, the words are other ones.
local tiled = own ~= nil or tostring(set):find("layout=owner", 1, true) ~= nil
if tiled then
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
local NAMES = { [10220] = "Ice Armor", [168] = "Frost Armor" }
ns.SpellNameFor = function(id) return NAMES[id] or "Spell " .. tostring(id) end
ns.Guard("probe", ns.ProbeCapabilities)
ns.SpellNameFor = named
local opts = { cards = "6", lit = "1,3,6", pressed = "", place = "under", words = "true", size = "", effects = "" }
for name, value in tostring(set or ""):gmatch("([%w]+)=([^;]+)") do opts[name] = value end
if opts.effects ~= "" then ns.db.profile.prompt.effects = opts.effects end
if opts.font then ns.db.profile.prompt.font = opts.font end
local m = ns.db.profile.moments
if tiled then
	-- The game withholds the aura there, as it does in a fight.
	ns.Sense.OwnLevels = function(ids) return ids, false end
end
for i, entry in ipairs(ns.caps.moments.list) do
	m[entry.row.key] = i <= tonumber(opts.cards) or own ~= nil and entry.row.key == "own_innerfire"
end
ns.Prompt:ApplyStyle()
ns.Moments:Refresh()
local Groups = ns.Moments.Groups
if opts.others then
	ns.db.profile.prompt.breakFree, ns.db.profile.prompt.cureFight = true, true
	ns.BreakFree:Refresh()
	ns.CureFight:Refresh()
end
m.row.frame, m.row.words = frame, opts.words == "true"
m.groups[1].size, m.groups[1].place = tonumber(opts.size), opts.place
if opts.spread then
	local k = m.groups[1].keys
	m.groups = { { x = 420, y = 60, upright = true, keys = { k[1], k[2], k[3] }, sizes = { [k[2]] = 90 } }, { x = -420, y = 120, upright = true, size = 48, keys = { k[4], k[5] } },
		{ x = 0, y = -120, size = 72, keys = { k[6] } }, { x = -80, y = 220, size = 40, gap = 0, keys = { "@breakfree", "@cure" } } }
end
ns.Moments.Place()
local keys = Groups.Keys()
if scene == "try" then
	-- Try it, `after` seconds in: nothing below touches the cards.
	ns.Prompt:GetButton():Hide()
	for i, key in ipairs(keys) do ns.MomentCard.SetIcon(ns.Moments:Slot(ns.caps.moments.byKey[key].row.slot), 1000 + (i - 1) % 6 + 1) end
	ns.Moments.Try.Start()
	for _ = 1, math.floor((tonumber(after) or 0) * 20) do Mock.advance(0.05) Mock.runTimers(0) end
	local snap = R.snap(ns, {})
	snap.button = nil
	return snap
end
if scene == "move" then return R.moveScreen(ns, opts, keys) end
local function has(list, i) return ("," .. list .. ","):find("," .. i .. ",", 1, true) ~= nil end
-- `icons=own`: each card its own spell's icon, by the number the game has it under.
local function iconOf(i, row)
	local file = opts.icons == "own" and row.items and MANA_GEM or nil
	for _, id in ipairs(opts.icons == "own" and row.ranks or {}) do file = file or ICONS[id] end
	return file or 1000 + (i - 1) % 6 + 1
end
for i, key in ipairs(keys) do
	local slot = ns.Moments:Slot(ns.caps.moments.byKey[key].row.slot)
	if slot and slot.armed then
		ns.MomentCard.SetIcon(slot, iconOf(i, ns.caps.moments.byKey[key].row))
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
snap.button = not scene and Groups.Frame(1)._serial or nil
snap.scene = scene
return snap
