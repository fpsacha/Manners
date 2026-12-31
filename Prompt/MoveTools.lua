-- Manners -- the move screen's small toolbar: what the ONE chosen thing can do, beside it.
--   a group        Size, Gap, and three pictures: column, block, row
--   one card       Size
--   anything else  Size, where it has one
-- and at the right end, only while they would change something, Same size for all and Usual
-- place. Everything else is on the top bar (MoveBar.lua).
--
-- WHERE IT STANDS. Under the thing, over it, right or left: the first that is whole on the
-- screen and covers no piece and no bar; where there is none, the one that covers least. By
-- one card of a group it goes round the whole group, beside a column, so no card of the
-- group is under it. IT NEVER RUNS FROM THE HAND: from the moment the pointer is on it until
-- a little after it left, it stays to the point, whatever its own buttons do to the thing;
-- new parts join at its right end. Its beak alone follows, and goes where the thing is no
-- longer on that side.
--
-- While the hand holds anything it is gone: it fades as the hand closes, and comes a moment
-- after something is chosen or let go of. Plain frames, out of a fight only.

local _, ns = ...
local L = ns.L
local Mover = assert(ns.Mover, "Move.lua loads first")
local S = assert(Mover.STYLE, "MoveStyle.lua loads first")
local GetTime = _G.GetTime

-- From the outline, in from the screen's edge, in from its own, and how long it stays put
-- once the pointer left.
local OFF, EDGE, IN, STAYS = 16, 8, 14, 0.3
local APART, NUMBER, GAP_ROOM = 14, 52, 40
-- How near an end of the plate the beak goes.
local BEAK = 18

local tools, beak
local parts, shown = {}, {}
-- Where it stands: { id, side, left, y (its middle) }, and when the pointer was last on it.
local place, touched
-- Whether it is on its way out, what it was about last, and its numbers as last drawn.
local leaving, about, said = false, nil, {}
-- The shape a picture under the pointer would make: { id, its outline }.
local preview
-- It comes this far outward from the thing.
local WAY = 6

local function Chosen() return Mover.Chosen() end

local function Shaped(shape)
	return function()
		Mover.Do(function()
			local p = Chosen()
			preview = nil
			if shape ~= p.shape then Mover.Sound("on") end
			Mover.Stepped("shape " .. shape, function() return p.by.SetShape(p, shape) end)
		end)
	end
end

-- Three squares over each other, two by two, three in a line.
local SHAPES = { column = { 1, 3 }, block = { 2, 2 }, row = { 3, 1 } }
local function ShapeButton(shape, tip)
	local b = Mover.Button(tools, "shape", Shaped(shape))
	b:Size(S.shape[1], S.shape[2])
	b.tip = tip
	-- Pointed at, the outline the group would have is drawn.
	b:HookScript("OnEnter", function()
		local p = Chosen()
		local box = p and p.by.WouldShape and p.by.WouldShape(p, shape)
		preview = box and { p.id, box } or nil
		Mover.Stale()
	end)
	local function Over()
		if preview then Mover.Stale() end
		preview = nil
	end
	b:HookScript("OnLeave", Over)
	b:HookScript("OnHide", Over)
	local across, down = SHAPES[shape][1], SHAPES[shape][2]
	for i = 1, across do
		for j = 1, down do
			local t = Mover.Solid(b, "ARTWORK", S.white)
			t:SetSize(6, 6)
			t:SetPoint("CENTER", b, "CENTER", (i - (across + 1) / 2) * 8, (j - (down + 1) / 2) * 8)
			b.inks[#b.inks + 1] = t
		end
	end
	b:Paint()
	return b
end

local function Words(text, onClick)
	local b = Mover.Button(tools, "quiet", onClick)
	b:Words(text, S.quiet)
	b:Size(Mover.Wide(b.label) + 4, S.step + 4)
	b:Paint()
	return b
end

local function Build()
	tools = Mover.Panel(Mover.LEVEL.tools, S.toolsHigh)
	beak = { Mover.Picture(tools, "BACKGROUND", 4, "Beak", S.panel[1]), Mover.Picture(tools, "BACKGROUND", 5, "Beak", S.panel[2]) }
	local function Size(by)
		local p = Chosen()
		if p then Mover.Grow(p.id, by) end
	end
	local function Gap(by)
		local p = Chosen()
		if not p then return end
		Mover.Stepped("gap " .. p.id, function() return p.by.SetGap(p, by) end)
		local now = Mover.Find(p.id)
		if now and now.gap ~= p.gap then Mover.Sound("catch") else Mover.Refuse("gap") end
	end
	-- The wheel over a number is its two buttons.
	function tools.wheel(delta, x)
		if not place then return end
		x = x - place.left
		local by = delta > 0 and 1 or -1
		if Mover.OnNumber(parts.less, parts.more, x) then Mover.Do(Size, by) elseif Mover.OnNumber(parts.nearer, parts.wider, x) then Mover.Do(Gap, by) end
	end
	parts.size = Mover.Label(tools, L["Size"], S.label)
	parts.less = Mover.Stepper(tools, false, function() Mover.Do(Size, -1) end)
	parts.sizeIs = Mover.Label(tools, "", S.number)
	parts.more = Mover.Stepper(tools, true, function() Mover.Do(Size, 1) end)
	parts.gapRule = Mover.Rule(tools)
	parts.gap = Mover.Label(tools, L["Gap"], S.label)
	parts.nearer = Mover.Stepper(tools, false, function() Mover.Do(Gap, -1) end)
	parts.gapIs = Mover.Label(tools, "", S.number)
	parts.wider = Mover.Stepper(tools, true, function() Mover.Do(Gap, 1) end)
	parts.shapeRule = Mover.Rule(tools)
	parts.column, parts.block, parts.row = ShapeButton("column", L["Column"]), ShapeButton("block", L["Block"]), ShapeButton("row", L["Row"])
	parts.lastRule = Mover.Rule(tools)
	parts.same = Words(L["Same size for all"], function()
		Mover.Do(function()
			local p = Chosen()
			Mover.Cards().SameSize(p.by.Size(p))
			Mover.Sound("drop")
		end)
	end)
	parts.home = Words(L["Usual place"], function()
		Mover.Do(function()
			local p = Chosen()
			Mover.Checkpoint()
			if p.thing then Mover.Steady(p.thing.back) else p.by.Home(p) end
			Mover.Sound("drop")
		end)
	end)
end

function Mover.Tools() return tools end
function Mover.ToolPart(key) return parts[key] end
function Mover.ToolParts() return shown end

---------------------------------------------------------------------------
-- what is on it
---------------------------------------------------------------------------

-- The outline a group would have by the picture under the pointer, nil for none.
function Mover.Previewed()
	local p = preview and Chosen()
	return p and p.id == preview[1] and preview[2] or nil
end

local function Number(key, text, style)
	if said[key] and said[key] ~= text then Mover.Pulse(key) end
	said[key] = text
	parts[key .. "Is"]:SetText(text)
	Mover.Beat(parts[key .. "Is"], style, key)
end

local function Wanted(p)
	local out, cards = {}, Mover.Cards()
	local function Put(...) for _, key in ipairs({ ... }) do out[#out + 1] = key end end
	local size, low, high, _, percent = p.by.Size(p)
	if size then
		Put("size", "less", "sizeIs", "more")
		Number("size", Mover.SizeText(size, percent), S.number)
		parts.less.off, parts.more.off = size <= low, size >= high
	end
	if p.group and not p.key and p.n > 1 then
		Put("gapRule", "gap", "nearer", "gapIs", "wider", "shapeRule", "column")
		if p.n > 3 then Put("block") end
		Put("row")
		Number("gap", tostring(math.floor(p.gap + 0.5)), S.number)
		parts.nearer.off, parts.wider.off = p.gap <= 0, p.gap >= cards.GAP_MOST
		for _, shape in ipairs({ "column", "block", "row" }) do parts[shape].on = p.shape == shape end
	end
	local last = #out
	if p.group and size and not cards.AllOf(size) then Put("same") end
	if p.away or p.thing and p.thing.away and p.thing.away() then Put("home") end
	if #out > last and last > 0 then table.insert(out, last + 1, "lastRule") end
	return out
end

local ROOM = { sizeIs = NUMBER, gapIs = GAP_ROOM }
local AFTER = { size = 10, gap = 10, less = 0, sizeIs = 0, nearer = 0, gapIs = 0, column = 3, block = 3 }

local function Wide(key)
	local part = parts[key]
	return ROOM[key] or part.inks and part:GetWidth() or key:find("Rule") and 1 or Mover.Wide(part)
end
local function Long(keys)
	local w = 2 * IN
	for i, key in ipairs(keys) do w = w + Wide(key) + (i < #keys and (AFTER[key] or APART) or 0) end
	return w
end
local function Without(keys, ...)
	local gone, out = {}, {}
	for _, key in ipairs({ ... }) do gone[key] = true end
	for _, key in ipairs(keys) do if not gone[key] then out[#out + 1] = key end end
	return out
end

---------------------------------------------------------------------------
-- where it stands
---------------------------------------------------------------------------

local function Clamp(v, low, high) return math.max(low, math.min(high, v)) end

local function Over(a, b)
	local w, h = math.min(a[2], b[2]) - math.max(a[1], b[1]), math.min(a[4], b[4]) - math.max(a[3], b[3])
	return w > 0 and h > 0 and w * h or 0
end

local function BoxAt(side, o, x, y, w, sw, sh)
	local h = S.toolsHigh
	local left, middle
	if side == "under" or side == "over" then
		left = Clamp(x - w / 2, EDGE - sw / 2, sw / 2 - EDGE - w)
		middle = side == "under" and o[3] - OFF - h / 2 or o[4] + OFF + h / 2
	else
		left = side == "right" and o[2] + OFF or o[1] - OFF - w
		middle = Clamp(y, EDGE + h / 2 - sh / 2, sh / 2 - EDGE - h / 2)
	end
	return { left, left + w, middle - h / 2, middle + h / 2 }
end

local WAYS, BESIDE = { "under", "over", "right", "left" }, { "left", "right", "under", "over" }

local function Find(p, w)
	local sw, sh = Mover.Screen()
	if not sw then return { id = p.id, side = "under", left = 0, y = 0 } end
	-- Round the whole group, for one card of it.
	local whole = p.key and Mover.Find("g:" .. p.key) or p
	local o = Mover.Outline(whole)
	local inTheWay = { Mover.BarBox() }
	for _, q in ipairs(Mover.Pieces()) do inTheWay[#inTheWay + 1] = q.box end
	local ways = p.key and whole.upright and BESIDE or WAYS
	if ways == BESIDE and p.placed.side == "left" then ways = { "right", "left", "under", "over" } end
	local x, y = p.x, p.y
	-- A group's middle is that of its outline, words and all.
	if not p.key then x, y = (o[1] + o[2]) / 2, (o[3] + o[4]) / 2 end
	local best, least
	for _, side in ipairs(ways) do
		local b = BoxAt(side, o, x, y, w, sw, sh)
		local out = math.max(0, -sw / 2 - b[1]) + math.max(0, b[2] - sw / 2) + math.max(0, -sh / 2 - b[3]) + math.max(0, b[4] - sh / 2)
		-- Off the screen is worse than over anything on it.
		local bad = out * 100000
		for _, q in ipairs(inTheWay) do bad = bad + Over(b, q) end
		if not least or bad < least then best, least = { id = p.id, side = side, left = b[1], y = (b[3] + b[4]) / 2 }, bad end
		if bad == 0 then break end
	end
	-- A piece as large as the screen: on it all the same.
	best.left = Clamp(best.left, EDGE - sw / 2, math.max(EDGE - sw / 2, sw / 2 - EDGE - w))
	best.y = Clamp(best.y, EDGE + S.toolsHigh / 2 - sh / 2, sh / 2 - EDGE - S.toolsHigh / 2)
	return best
end

-- Where it is seen: { left, y }.
local at
-- What it covers now, or will in a moment: { left, right, bottom, top }.
function Mover.ToolsBox()
	if not (tools and tools:IsShown() and place) then return nil end
	return { place.left, place.left + tools.wide, place.y - S.toolsHigh / 2, place.y + S.toolsHigh / 2 }
end

local function Under(x, y)
	if not (Mover.ToolsBox() and at and x) then return false end
	return x >= at[1] and x <= at[1] + tools.wide and math.abs(y - at[2]) <= S.toolsHigh / 2
end
-- Whether the bar, one of its plates or the toolbar is at x, y: nothing beneath is pointed at.
function Mover.OnPlate(x, y)
	local b = Mover.BarBox()
	return Under(x, y) or b ~= nil and Mover.Inside(b, x, y)
end

-- The beak on the side of the thing, at its middle.
local ROT = { under = { 0, 0, 0, 1, 1, 0, 1, 1 }, over = { 0, 1, 0, 0, 1, 1, 1, 0 }, right = { 1, 0, 0, 0, 1, 1, 0, 1 }, left = { 0, 1, 1, 1, 0, 0, 1, 0 } }
local function PaintBeak(p, w)
	local b, o, side = Mover.ToolsBox(), Mover.Outline(p.key and Mover.Find("g:" .. p.key) or p), place.side
	local off = side == "under" and o[3] - b[4] or side == "over" and b[3] - o[4] or side == "right" and b[1] - o[2] or o[1] - b[2]
	local flat = side == "under" or side == "over"
	local x, y = p.x, p.y
	if not p.key then x, y = (o[1] + o[2]) / 2, (o[3] + o[4]) / 2 end
	local at = flat and x - (b[1] + b[2]) / 2 or y - (b[3] + b[4]) / 2
	local reach = flat and w / 2 - BEAK or S.toolsHigh / 2 - BEAK
	local points = off >= -0.5 and (not flat or x > b[1] - 30 and x < b[2] + 30)
	at = Clamp(at, -reach, reach)
	local c = ROT[side]
	for i, t in ipairs(beak) do
		t:SetShown(points)
		-- The body is the upper half of the picture, its line the lower.
		local v = (i - 1) / 2
		t:SetTexCoord(c[1], v + c[2] / 2, c[3], v + c[4] / 2, c[5], v + c[6] / 2, c[7], v + c[8] / 2)
		t:SetSize(flat and 32 or 16, flat and 16 or 32)
		t:ClearAllPoints()
		-- Its foot is laid over the plate's black, so the two are one shape.
		if side == "under" then t:SetPoint("BOTTOM", tools, "TOP", at, -3)
		elseif side == "over" then t:SetPoint("TOP", tools, "BOTTOM", at, 3)
		elseif side == "right" then t:SetPoint("RIGHT", tools, "LEFT", 3, at)
		else t:SetPoint("LEFT", tools, "RIGHT", -3, at) end
	end
end

function Mover.HideTools()
	if not tools then return end
	Mover.LetButtons()
	tools:Hide()
	for _, part in pairs(parts) do part:Hide() end
	shown, place, touched = {}, nil, nil
	leaving, about, preview = false, nil, nil
	Mover.Gone("tools")
end

-- Out of the way: it fades where it stands, and nothing counts it any more.
local function Leave()
	if not (tools and tools:IsShown()) then return end
	if not leaving then
		local v = Mover.Value("tools", 1)
		leaving, place, touched, shown, about = true, nil, nil, {}, nil
		Mover.LetButtons()
		Mover.End("tools")
		Mover.Glide("tools", v, 0, 0.12, "in", 0, true)
	end
	local v = Mover.Value("tools", 0)
	if v <= 0 then return Mover.HideTools() end
	tools:SetAlpha(v)
end

function Mover.PaintTools()
	local p = Mover.IsOpen() and not (Mover.Held() or Mover.Trying() or Mover.Asking() or ns.PromptMove.FromSetup()) and Chosen() or nil
	if not p then return Leave() end
	if not tools then Build() end
	if about ~= p.id then said = {} end
	local keys, sw = Wanted(p), Mover.Screen() or 1365
	if #keys == 0 then return Leave() end
	if Long(keys) > sw - 2 * EDGE then keys = Without(keys, "gapRule", "gap", "nearer", "gapIs", "wider") end
	if Long(keys) > sw - 2 * EDGE then keys = Without(keys, "shapeRule", "column", "block", "row") end
	local w, x = Long(keys), IN
	Mover.Only(parts, keys)
	for i, key in ipairs(keys) do
		local part, wide = parts[key], Wide(key)
		part:ClearAllPoints()
		part.from = x
		if ROOM[key] then part:SetPoint("CENTER", tools, "LEFT", x + wide / 2 + Mover.Aside(key == "sizeIs" and "size" or "gap"), 0) else part:SetPoint("LEFT", tools, "LEFT", x, 0) end
		if part.Paint then part:Paint() end
		part:Show()
		x = x + wide + (i < #keys and (AFTER[key] or APART) or 0)
	end
	-- The hand is on it, or just was: it stays.
	local px, py = Mover.Pointer()
	if place and Under(px, py) then touched = GetTime() end
	local stays = place and place.id == p.id and touched and GetTime() - touched < STAYS
	if not stays then place = Find(p, w) end
	shown = keys
	if about ~= p.id then
		-- About another thing: it comes anew, once the choice has been seen.
		Mover.Gone("tools")
		Mover.End("tools")
		Mover.Glide("tools", 0, 1, 0.16, "out", 0.10, true)
		leaving, about = false, p.id
	end
	-- To another place it glides; `at`: where it is seen.
	at = Mover.Seen("tools", place.left .. ":" .. place.y, { place.left, place.y }, 0.16)
	local v = Mover.Value("tools", 1)
	local short = Mover.Calm() and 0 or WAY * (1 - v)
	local dx, dy = place.side == "right" and -short or place.side == "left" and short or 0, place.side == "over" and -short or place.side == "under" and short or 0
	tools:Wide(w)
	tools:ClearAllPoints()
	tools:SetPoint("LEFT", UIParent, "CENTER", at[1] + dx, at[2] + dy)
	tools:SetAlpha(v)
	tools:Show()
	PaintBeak(p, w)
end

-- Every frame: once the pointer has been gone a moment it goes to where it belongs.
function Mover.TickTools(x, y)
	if not (tools and tools:IsShown() and touched or Under(x, y)) then return end
	if Under(x, y) then
		touched = GetTime()
		if Mover.Under("at tools") then
			-- The hand has come onto it on its way: it stops there.
			place.left, place.y = at[1], at[2]
			Mover.Gone("tools")
			Mover.Stale()
		end
	elseif GetTime() - touched >= STAYS then
		touched = nil
		Mover.Stale()
	end
end
