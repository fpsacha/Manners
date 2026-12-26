-- The combat cards after the forty-second sweep (Modules/Combat/Moments.lua, MomentsCard.lua,
-- Options.lua, Placement.lua): a row with a sized card and the buff prompt dragged, two cards
-- attached on adjoining sides, the glow by kind of action, Reset position after a size, the
-- bright copy of a frame that turns, where a card stops shrinking, and the space between
-- the cards of one spot.
--
-- Every scenario name starts with "sweep42-cards: ".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- What a card draws and plays is read off the recording tree (tests/frametree.lua).
dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

-- A warrior's first `n` cards in a row, on a screen of 2000 x 1000 with the buff prompt at
-- 900, 300; the armed slots as they stand, the first of the row first.
local function ready(scenario, look, n, edit)
	Mock.reset()
	Mock.class = "WARRIOR"
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	Mock.screenWidth, Mock.screenHeight = 2000, 1000
	FT.uninstall()
	FT.install()
	local ns = load(scenario)
	if not ns then return nil end
	drive(scenario, ns)
	ns.Guard("probe combat actions", ns.ProbeCapabilities)
	local m = ns.db.profile.moments
	for i, entry in ipairs(ns.caps.moments.list) do m[entry.row.key] = i <= (n or 3) end
	m.layout, m.grow, m.perLine, m.cardSize, m.look = "row", "right", 0, 150, look
	local prompt = ns.Prompt:GetButton()
	prompt.GetCenter = function() return 900, 300 end
	if edit then edit(m, ns) end
	ns.Moments:Refresh()
	local slots = {}
	for _, entry in ipairs(ns.caps.moments.list) do
		local slot = ns.Moments:Slot(entry.row.slot)
		if slot and slot.armed then slots[#slots + 1] = slot end
	end
	if #slots < math.min(2, n or 3) then
		fail(scenario, "SKIPPED -- a warrior here has " .. #slots .. " cards")
		FT.uninstall()
		Mock.reset()
		return nil
	end
	table.sort(slots, function(a, b)
		if a.placedAt[2] ~= b.placedAt[2] then return a.placedAt[2] < b.placedAt[2] end
		return a.placedAt[1] < b.placedAt[1]
	end)
	return ns, slots, m
end

local function apart(a, b)
	local dx = math.abs(a.placedAt[1] - b.placedAt[1]) - (a.placedSize[1] + b.placedSize[1]) / 2
	local dy = math.abs(a.placedAt[2] - b.placedAt[2]) - (a.placedSize[2] + b.placedSize[2]) / 2
	return math.max(dx, dy)
end

-- A row never moved starts above the prompt by its cell, the biggest card's height. Pinned
-- from the options' size alone, every card of it jumped when the buff prompt was dragged.
do
	local scenario = "sweep42-cards: the buff prompt dragged moves no card of a row with one card sized"
	for _, size in ipairs({ 2, 1, 0.75 }) do
		local ns, slots, m = ready(scenario, "frost")
		if ns then
			local p = ns.db.profile.prompt
			p.point, p.relPoint, p.x, p.y = "CENTER", "CENTER", -100, -200
			local prompt = ns.Prompt:GetButton()
			prompt.GetCenter = function() return 1000 + p.x, 500 + p.y end
			ns.Prompt:ApplyStyle()
			ns.Moments:Refresh()
			ns.PromptMove.Begin()
			if size ~= 1 then ns.Moments.SaveCardSize(slots[2], size) end
			if m.promptY ~= nil then fail(scenario, "SKIPPED -- the row has a place of its own before the drag") end
			local anchor = ns.PromptMove.Anchor()
			local before = {}
			for i, s in ipairs(slots) do before[i] = { anchor.at[1] + s.placedAt[1], anchor.at[2] + s.placedAt[2] } end
			ns.PromptMove.Handle().mover.save(-100 + 40, -200 - 150)
			if m.promptY == nil then fail(scenario, "SKIPPED -- the drag did not pin the row") end
			for i, s in ipairs(slots) do
				local x, y = anchor.at[1] + s.placedAt[1], anchor.at[2] + s.placedAt[2]
				if math.abs(x - before[i][1]) > 1 or math.abs(y - before[i][2]) > 1 then
					fail(scenario, ("with a card at %d%%, card %d moved on the screen: %d, %d to %d, %d"):format(size * 100, i,
						before[i][1], before[i][2], x, y))
				end
			end
			ns.PromptMove.Off()
		end
		FT.uninstall()
		Mock.reset()
	end
end

-- A place the row had before a reset is not brought back by the next drag of the prompt.
do
	local scenario = "sweep42-cards: after Reset position a drag of the buff prompt pins the row from where it stands"
	local ns, slots, m = ready(scenario, "frost")
	if ns then
		m.promptX, m.promptY = 300, 250
		ns.Moments:Refresh()
		local old = ns.Moments.rowAt and ns.Moments.rowAt[2]
		ns.Moments:ResetPosition()
		local now = ns.Moments.rowAt and ns.Moments.rowAt[2]
		if old == nil or now == nil then
			fail(scenario, "SKIPPED -- no row place kept")
		elseif old == now then
			fail(scenario, "SKIPPED -- the reset left the row where it was")
		end
		-- With no action on, no row stands, and none is remembered.
		for _, entry in ipairs(ns.caps.moments.list) do m[entry.row.key] = false end
		ns.Moments:Refresh()
		if ns.Moments.rowAt ~= nil then fail(scenario, "a row's place is remembered with no action on") end
	end
	FT.uninstall()
	Mock.reset()
end

-- The glow's kind is worked out once a row, not at every change of a card.
do
	local scenario = "sweep42-cards: a row's kind is read once and kept"
	local ns = ready(scenario, "frost")
	if ns then
		local row = { key = "sweep42-test", needs = { "removable" } }
		local first = ns.MomentCard.Kind(row)
		row.needs = { "lowhealth" }
		if first ~= "enemy_dispel" then fail(scenario, "a row that strips a buff reads " .. tostring(first)) end
		if ns.MomentCard.Kind(row) ~= first then fail(scenario, "the kind was worked out again") end
	end
	FT.uninstall()
	Mock.reset()
end

-- Right of the prompt and above it: a card wider and taller than the prompt reaches the
-- corner from both sides. The later one slides along its side, still against the prompt.
do
	local scenario = "sweep42-cards: two cards attached on adjoining sides of the buff prompt share no part of the screen"
	local slid = 0
	for _, case in ipairs({ { "frost", false, 1, "right", "above" }, { "steel", true, 1, "right", "above" },
		{ "frost", false, 2, "right", "above" }, { "frost", false, 1, "under", "left" }, { "steel", true, 1.5, "above", "left" },
		{ "frost", false, 1, "left", "right" } }) do
		local ns, slots, m = ready(scenario, case[1], 3, function(mm) mm.neonText = case[2] end)
		if ns then
			local where = ("%s, words %s, size %s, %s and %s"):format(case[1], tostring(case[2]), tostring(case[3]), case[4], case[5])
			ns.PromptMove.Begin()
			slots[1].handle.mover.attachSet(case[4])
			slots[2].handle.mover.attachSet(case[5])
			if case[3] ~= 1 then ns.Moments.SaveCardSize(slots[2], case[3]) end
			if apart(slots[1], slots[2]) < -0.01 then
				fail(scenario, ("the two overlap by %.1f: %s"):format(-apart(slots[1], slots[2]), where))
			end
			local _, _, box = ns.Moments.Around()
			local moved = 0
			for i, side in ipairs({ case[4], case[5] }) do
				local s = slots[i]
				local x, y = ns.PromptMove.AttachOffset(side, s.placedSize[1], s.placedSize[2])
				local level = side == "above" or side == "under"
				-- Against its side still: only along it.
				if level and math.abs(s.placedAt[2] - y) > 0.6 or not level and math.abs(s.placedAt[1] - x) > 0.6 then
					fail(scenario, ("card %d left the %s side of the prompt: %s"):format(i, side, where))
				end
				if math.abs(s.placedAt[1] - x) > 0.6 or math.abs(s.placedAt[2] - y) > 0.6 then moved = moved + 1 end
				local p, sz = s.placedAt, s.placedSize
				if p[1] - sz[1] / 2 < box[1] or p[1] + sz[1] / 2 > box[2] or p[2] - sz[2] / 2 < box[3] or p[2] + sz[2] / 2 > box[4] then
					fail(scenario, ("card %d is off the screen: %s"):format(i, where))
				end
				if ns.CombatLayout.AttachGet(s.row.key) ~= side then fail(scenario, ("card %d is no longer attached: %s"):format(i, where)) end
			end
			if moved > 1 then fail(scenario, "both cards gave way, where the later one alone does: " .. where) end
			if case[4] == "left" and case[5] == "right" and moved ~= 0 then
				fail(scenario, "two cards on opposite sides, sharing nothing, were moved: " .. where)
			end
			slid = slid + moved
			ns.PromptMove.Off()
		end
		FT.uninstall()
		Mock.reset()
	end
	if slid < 3 then fail(scenario, "SKIPPED -- only " .. slid .. " of the cases had a card to slide") end
end

-- The options say it: gold to interrupt, green to heal, red to defend yourself, blue to
-- dispel, violet for mana, rage or energy. A row written by hand has no category (the spells
-- that strip a buff, Spellsteal): its needs say what it is, as they do for its box.
do
	local scenario = "sweep42-cards: by kind of action a card that strips or steals a buff glows blue, as the options say"
	local ns, slots, m = ready(scenario, "onyx", 64)
	if ns then
		local Card = ns.MomentCard
		m.glow = "kind"
		local function colour(row)
			local c = Card.Glow({ row = row, needs = {} })
			for name, want in pairs(Card.GLOWS) do
				if want == c then return name end
			end
			return "none"
		end
		local STRIP = { "fight", "ready", "usable", "enemy", "inrange", "removable" }
		for _, case in ipairs({
			{ "a purge with no category", { key = "purge", needs = STRIP }, "blue" },
			{ "Spellsteal", { key = "spellsteal", needs = { "fight", "ready", "usable", "enemy", "inrange", "stealable" } }, "blue" },
			{ "an interrupt with no category", { key = "counterspell", needs = { "fight", "ready", "enemy", "casting", "interruptible" } }, "gold" },
			{ "rage running low", { key = "rage", needs = { "fight", "ready", "usable", "lowpower" } }, "violet" },
			{ "mana running low", { key = "evocation", needs = { "fight", "ready", "lowmana" } }, "violet" },
			{ "a heal for the group", { key = "heal", needs = { "fight", "ready", "partylowhealth" } }, "green" },
			{ "a defence", { key = "iceblock", needs = { "fight", "ready", "usable", "lowhealth" } }, "red" },
			{ "a ward", { key = "fireward", school = 4, needs = { "fight", "ready", "usable", "enemy", "schoolhit" } }, "red" },
			{ "a dispel by its category", { key = "x", category = "enemy_dispel", needs = STRIP }, "blue" },
		}) do
			local got = colour(case[2])
			if got ~= case[3] then fail(scenario, ("%s glows %s, the options say %s"):format(case[1], got, case[3])) end
		end
		-- And every card this warrior has that takes a buff off: blue on the card itself.
		local seen = 0
		for _, slot in ipairs(slots) do
			local strips = false
			for _, need in ipairs(slot.row.needs or {}) do
				if need == "removable" or need == "stealable" then strips = true end
			end
			if strips then
				seen = seen + 1
				slot.state = "lit"
				Card.Pulse(slot, true)
				local c, want = slot.halo._color, Card.GLOWS.blue
				local top, wtop = math.max(c[1], c[2], c[3]), math.max(want[1], want[2], want[3])
				if math.abs(c[1] / top - want[1] / wtop) + math.abs(c[2] / top - want[2] / wtop) + math.abs(c[3] / top - want[3] / wtop) > 0.02 then
					fail(scenario, ("%s is lit %.2f %.2f %.2f, not blue"):format(slot.row.key, c[1], c[2], c[3]))
				end
			end
		end
		-- Retail's warrior has none; the rows above are judged there all the same.
		if seen == 0 and Mock.flavour ~= "mainline" then fail(scenario, "SKIPPED -- this warrior has no card that takes a buff off") end
	end
	FT.uninstall()
	Mock.reset()
end

-- Reset position undoes a card's own size and what is attached too: it shows for them, and
-- says so.
do
	local scenario = "sweep42-cards: Reset position shows once a card was sized or attached, and says the sizes go back"
	local ns, slots, m = ready(scenario, "frost")
	if ns then
		local reset = H.findOption(ns.optionsTable, "combatActionReset")
		if not reset then
			fail(scenario, "SKIPPED -- no Reset position")
		else
			if not reset.hidden() then fail(scenario, "Reset position shows with nothing moved, sized or attached") end
			ns.PromptMove.Begin()
			ns.Moments.SaveCardSize(slots[2], 1.5)
			ns.PromptMove.Off()
			if m.promptX ~= nil or m.promptY ~= nil or m.places ~= nil then
				fail(scenario, "SKIPPED -- sizing a card moved it")
			elseif reset.hidden() then
				fail(scenario, "Reset position is hidden with a card sized by the wheel")
			end
			local desc = type(reset.desc) == "function" and reset.desc() or reset.desc
			if not tostring(desc):find("size", 1, true) then fail(scenario, "Reset position does not say the sizes go back: " .. tostring(desc)) end
			if tostring(desc):find("combat prompt", 1, true) or tostring(desc):find("Manners prompt", 1, true) then
				fail(scenario, "Reset position names the cards or the buff prompt another way: " .. tostring(desc))
			end
			reset.func()
			if m.sizes ~= nil then fail(scenario, "Reset position kept a card's size") end
			if not reset.hidden() then fail(scenario, "Reset position still shows after it was pressed") end
			ns.PromptMove.Begin()
			slots[1].handle.mover.attachSet("right")
			ns.PromptMove.Off()
			if m.places ~= nil or m.promptX ~= nil then
				fail(scenario, "SKIPPED -- attaching a card gave it a place")
			elseif reset.hidden() then
				fail(scenario, "Reset position is hidden with a card attached to the buff prompt")
			end
		end
	end
	FT.uninstall()
	Mock.reset()
end

-- Clockwork's frame turns while it is lit, and its bright copy with it: started together,
-- at one pace. A frame of light has no copy; under the pointer the still copy is not shown
-- over a frame that turns.
do
	local scenario = "sweep42-cards: the bright copy of a frame that turns goes round with it"
	for _, look in ipairs({ "clockwork", "flamering" }) do
		local ns, slots, m = ready(scenario, look)
		if ns then
			local Card, slot = ns.MomentCard, slots[1]
			if not slot.sq or not slot.sq.turn then
				fail(scenario, "SKIPPED -- " .. look .. " does not turn")
			else
				ns.db.profile.prompt.effects = "full"
				slot.state = "lit"
				Card.Pulse(slot, true)
				local solid = not slot.sq.light
				if not slot.spin:IsPlaying() then fail(scenario, look .. ": SKIPPED -- a lit frame does not turn") end
				if solid then
					if not slot.flare:IsShown() then fail(scenario, look .. ": SKIPPED -- a solid frame has no bright copy") end
					if not slot.flareSpin:IsPlaying() then fail(scenario, look .. ": the frame turns and its bright copy stands still") end
					if slot.flareTurn._duration ~= slot.turn._duration or slot.flareTurn._degrees ~= slot.turn._degrees then
						fail(scenario, ("%s: the copy turns at another pace: %s s and %s degrees, the frame %s and %s"):format(look,
							tostring(slot.flareTurn._duration), tostring(slot.flareTurn._degrees), tostring(slot.turn._duration),
							tostring(slot.turn._degrees)))
					end
				elseif slot.flareSpin:IsPlaying() then
					fail(scenario, look .. ": a frame of light turns a copy it does not show")
				end
				slot.button:GetScript("OnEnter")(slot.button)
				if slot.hover:IsShown() then fail(scenario, look .. ": the still copy under the pointer shows over a frame that turns") end
				Card.Pulse(slot, true)
				if solid and not slot.flareSpin:IsPlaying() then fail(scenario, look .. ": a second look at a lit card stopped its copy") end
				Card.Pulse(slot, false)
				if slot.spin:IsPlaying() or slot.flareSpin:IsPlaying() then fail(scenario, look .. ": a dark card goes on turning") end
				m.alert = "none"
				Card.Pulse(slot, true)
				if slot.flareSpin:IsPlaying() then fail(scenario, look .. ": the copy turns with the glow set to Quiet") end
				slot.state = "lit"
				slot.button:GetScript("OnEnter")(slot.button)
				if not slot.hover:IsShown() then fail(scenario, look .. ": a frame at rest has no light under the pointer") end
			end
		end
		FT.uninstall()
		Mock.reset()
	end
end

-- A bar's width stopped at 120 while its height went on down to 24: five to one, the
-- picture squeezed, and the move bar read "size 50%" for a card that no longer changed.
do
	local scenario = "sweep42-cards: a card stops shrinking with its shape kept, and the wheel stops and reads there"
	for _, look in ipairs({ "frost", "dragon" }) do
		local ns, slots, m = ready(scenario, look)
		if ns then
			local Moments, slot = ns.Moments, slots[2]
			local key = slot.row.key
			-- The move opened at 150%, where a card has the whole range; then the options' size
			-- goes down to 75%, as the spot's own wheel sets it.
			ns.PromptMove.Begin()
			if slot.handle.mover.scaleMin ~= 0.5 then fail(scenario, look .. ": SKIPPED -- at 150% the least is not 50%") end
			m.cardSize = 75
			Moments.Place(ns.db.profile.prompt)
			local bw, bh = slot.placedSize[1], slot.placedSize[2]
			local floor = Moments.SizeFloor()
			if look == "frost" and not (floor > 0.5 and floor < 1) then
				fail(scenario, "SKIPPED -- a bar at 75% stops shrinking at " .. tostring(floor))
			end
			Moments.SaveCardSize(slot, 0.5)
			local w, h = slot.placedSize[1], slot.placedSize[2]
			if math.abs(w / h - bw / bh) > 0.12 then
				fail(scenario, ("%s: shrunk, the card is %d x %d, its shape was %d x %d"):format(look, w, h, bw, bh))
			end
			if Moments.SizeOf(key) ~= floor then
				fail(scenario, ("%s: the size reads %s where the card stopped at %s"):format(look, tostring(Moments.SizeOf(key)), tostring(floor)))
			end
			local kept = m.sizes and m.sizes[key] or 1
			if kept ~= floor then fail(scenario, ("%s: the size kept is %s, the card stopped at %s"):format(look, tostring(kept), tostring(floor))) end
			-- The size it reads is the size it is drawn at.
			local base = { Moments.CardSize(ns.db.profile.prompt) }
			if math.abs(w - base[1] * floor) > 1.5 then
				fail(scenario, ("%s: at %d%% the card is %d wide, the others %d"):format(look, floor * 100, w, base[1]))
			end
			local spec = slot.handle.mover
			if spec.scaleMin ~= floor then
				fail(scenario, ("%s: the slider goes down to %s, the card to %s"):format(look, tostring(spec.scaleMin), tostring(floor)))
			end
			if ns.Mover.Resize(slot.handle, -1) then fail(scenario, look .. ": the wheel went on under where the card stops") end
			if not ns.Mover.Resize(slot.handle, 1) then fail(scenario, look .. ": the wheel does not make the card bigger again") end
			if math.abs(Moments.SizeOf(key) - (floor + 0.05)) > 0.001 then
				fail(scenario, look .. ": one step of the wheel up from the least is " .. tostring(Moments.SizeOf(key)))
			end
			-- A size kept by an older version, under the least: read, and drawn, at the least.
			m.sizes = { [key] = 0.5 }
			Moments.Place(ns.db.profile.prompt)
			if Moments.SizeOf(key) ~= floor then
				fail(scenario, look .. ": a size kept under the least reads " .. tostring(Moments.SizeOf(key)))
			end
			-- A narrow prompt: the cards all stop at the least together, the shape still the prompt's.
			if look == "frost" then
				local p = ns.db.profile.prompt
				local pw = p.width
				p.width = 150
				m.sizes = nil
				Moments.Place(p)
				local nw, nh = slot.placedSize[1], slot.placedSize[2]
				if math.abs(nw / nh - 150 / (tonumber(p.height) or 44)) > 0.12 then
					fail(scenario, ("a narrow prompt's card is %d x %d, the prompt %d x %d"):format(nw, nh, 150, tonumber(p.height) or 44))
				end
				p.width = pw
			end
			-- Bigger cards have the whole range again.
			m.cardSize = 150
			Moments:Refresh()
			if Moments.SizeFloor() ~= 0.5 then fail(scenario, look .. ": at 150% the least is " .. tostring(Moments.SizeFloor())) end
			ns.PromptMove.Off()
		end
		FT.uninstall()
		Mock.reset()
	end
end

-- In one spot with two actions on, the cards sit in a row from it, spaced by the gap: the
-- space is a choice there too.
do
	local scenario = "sweep42-cards: Space between the cards shows in one spot once two actions are on"
	local ns, slots, m = ready(scenario, "frost", 2)
	if ns then
		local gap = H.findOption(ns.optionsTable, "combatActionGap")
		if not gap then
			fail(scenario, "SKIPPED -- no Space between the cards")
		else
			if gap.hidden() then fail(scenario, "the space is hidden for a row") end
			m.layout = "stack"
			ns.Moments:Refresh()
			if gap.hidden() then fail(scenario, "the space is hidden in one spot with two actions on") end
			-- And it is that space they stand apart by.
			gap.set(nil, 30)
			local a, b = slots[1], slots[2]
			local d = math.abs(a.placedAt[1] - b.placedAt[1]) - (a.placedSize[1] + b.placedSize[1]) / 2
			if math.abs(d - 30) > 1 then fail(scenario, "in one spot two cards stand " .. tostring(d) .. " apart with the space at 30") end
			m[slots[2].row.key] = false
			ns.Moments:Refresh()
			if not gap.hidden() then fail(scenario, "the space shows in one spot with a single action on") end
		end
	end
	FT.uninstall()
	Mock.reset()
end
