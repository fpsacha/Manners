-- The icon looks of the combat cards (Looks/IconFrames.lua, Modules/Combat/MomentsCard.lua's
-- SQUARE, Shape, DressFrame and PulseIcon), a card's own size and the space between cards
-- (Moments.lua's SizeOf, SaveCardSize, Fit), the wheel and the size slider of the move mode
-- (Prompt/Move.lua, MoveBar.lua, Placement.lua) and the colour of the glow.
--
-- What the card draws is read off the recording tree (tests/frametree.lua).
--
-- Every scenario name starts with "combat-icons: ".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

dofile(dir .. "/tests/frametree.lua")
local FT = FrameTree

-- The three cards on: the class's interrupt, and two more it has, a defence among them where
-- the client gives a warrior one of its own.
local KEYS

-- Three warrior cards in a row on a screen of 2000 x 1000, the buff prompt at 900, 300.
local function ready(scenario, look, edit)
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
	local slots = {}
	KEYS = {}
	local rows = {}
	for _, entry in ipairs(ns.caps.moments.list) do rows[#rows + 1] = entry.row end
	for _, want in ipairs({ "interrupt", "self_defense", "any", "any" }) do
		for at, row in ipairs(rows) do
			if #KEYS < 3 and (want == "any" or row.category == want) then
				KEYS[#KEYS + 1] = row.key
				table.remove(rows, at)
				break
			end
		end
	end
	if #KEYS < 3 then
		fail(scenario, "SKIPPED -- a warrior here has " .. #KEYS .. " of the three actions")
		return nil
	end
	for _, key in ipairs(KEYS) do m[key] = true end
	m.layout, m.grow, m.perLine, m.cardSize, m.look = "row", "right", 0, 150, look
	local prompt = ns.Prompt:GetButton()
	prompt.GetCenter = function() return 900, 300 end
	if edit then edit(m, ns) end
	ns.Moments:Refresh()
	for i, key in ipairs(KEYS) do slots[i] = ns.Moments:Slot(ns.caps.moments.byKey[key].row.slot) end
	-- As they stand, the first of the row first (the interrupt, the most urgent).
	table.sort(slots, function(a, b)
		if a.placedAt[2] ~= b.placedAt[2] then return a.placedAt[2] < b.placedAt[2] end
		return a.placedAt[1] < b.placedAt[1]
	end)
	for i, slot in ipairs(slots) do KEYS[i] = slot.row.key end
	return ns, slots, m
end

local function done()
	FT.uninstall()
	Mock.reset()
end

local function near(a, b) return math.abs(a - b) < 1 end

-- A region's edges on the card: left, top, right, bottom, from the card's top left, down positive.
local function box(region)
	local l, t, r, b
	for _, p in ipairs(region.points or {}) do
		if p[1] == "TOPLEFT" then l, t = p[4], -p[5] elseif p[1] == "BOTTOMRIGHT" then r, b = p[4], -p[5] end
	end
	return l, t, r, b
end

local function apart(a, b)
	local dx = math.abs(a.placedAt[1] - b.placedAt[1]) - (a.placedSize[1] + b.placedSize[1]) / 2
	local dy = math.abs(a.placedAt[2] - b.placedAt[2]) - (a.placedSize[2] + b.placedSize[2]) / 2
	return math.max(dx, dy)
end

do
	local scenario = "combat-icons: every icon look holds its icon and its frame on the card, whichever side the words stand"
	local ns, slots, m = ready(scenario, "onyx")
	if ns then
		local n = 0
		for key in pairs(ns.Looks.COMBAT_ONLY) do
			n = n + 1
			local sq, frame = ns.MomentCard.SQUARE[key], ns.Looks.ICON_FRAMES[key]
			for _, side in ipairs({ "none", "right", "left", "above", "below" }) do
				m.look, m.neonText, m.wordsSide = key, side ~= "none", side ~= "none" and side or "right"
				ns.Moments:Refresh()
				local slot = slots[1]
				local card, where = slot.card, key .. ", words " .. side
				local il, it, ir, ib = box(card.icon)
				local fl, ft, fr, fb = box(card.shot)
				if not near(ir - il, ib - it) then fail(scenario, where .. ": the icon is not square") end
				-- The frame's opening is the icon's square.
				local whole = fr - fl
				if not (near(fl + frame.lo * whole, il) and near(ft + frame.lo * whole, it)
					and near(fl + frame.hi * whole, ir) and near(ft + frame.hi * whole, ib)) then
					fail(scenario, where .. ": the frame's opening is not round the icon")
				end
				if il < -0.5 or it < -0.5 or ir > slot.cardW + 0.5 or ib > slot.cardH + 0.5 then
					fail(scenario, where .. ": the icon leaves the card")
				end
				-- A solid frame is on the card (the picture's empty rim aside).
				local rim = whole * 0.04
				if not frame.bare and (fl + rim < -1 or ft + rim < -1 or fr - rim > slot.cardW + 1 or fb - rim > slot.cardH + 1) then
					fail(scenario, where .. ": the frame laps over the card's edge")
				end
				if card.shot._blend ~= (frame.light and "ADD" or "BLEND") then
					fail(scenario, where .. ": the frame is blended " .. tostring(card.shot._blend))
				end
				if (card.masked == true) ~= (frame.round == true) then
					fail(scenario, where .. ": the icon's shape is not the frame's")
				end
				if not tostring(card.shot._file):find(frame.file or ("Icon_" .. key), 1, true) then
					fail(scenario, where .. ": the frame is " .. tostring(card.shot._file))
				end
				for _, name in ipairs({ "name", "reason" }) do
					local fs = card.lines[name]
					if fs:IsShown() ~= (side ~= "none") then fail(scenario, where .. ": the " .. name .. " is wrongly shown or hidden") end
					if side ~= "none" then
						local l, t, r, b = box(fs)
						if l < -1 or t < -1 or r > slot.cardW + 1 or b > slot.cardH + 1 then
							fail(scenario, where .. ": the " .. name .. " leaves the card")
						end
						local clear = side == "right" and l >= ir or side == "left" and r <= il or side == "above" and b <= it + 1
							or side == "below" and t >= ib - 1
						if (side == "right" or side == "left") and r - l < (slot.cardW - slot.cardH) * 0.85 then fail(scenario, where .. ": the " .. name .. " has no room") end
						if not clear then fail(scenario, where .. ": the " .. name .. " is not on that side of the icon") end
					end
				end
				if sq == nil then fail(scenario, key .. " is not an icon look") end
			end
			local file, light, at = ns.Looks.IconPicture(key)
			if not (file and at and light == (frame.light == true)) then fail(scenario, key .. " has no picture for the gallery") end
			if ns.Looks.Category(key) ~= "icon" then fail(scenario, key .. " is not on the Icons shelf") end
		end
		if n ~= 18 then fail(scenario, "there are " .. n .. " icon looks") end
	end
	done()
end

do
	local scenario = "combat-icons: a card's own size: the row makes room, nothing overlaps, and it is kept"
	for _, look in ipairs({ "dragon", "frost" }) do
		local ns, slots, m = ready(scenario, look)
		if ns then
			local before = slots[2].placedSize[1]
			ns.Moments.SaveCardSize(slots[2], 1.62)
			if m.sizes == nil or m.sizes[KEYS[2]] ~= 1.6 then fail(scenario, look .. ": the size kept is not 1.6") end
			if math.abs(slots[2].placedSize[1] / before - 1.6) > 0.03 then
				fail(scenario, look .. ": the card did not grow: " .. slots[2].placedSize[1] .. " from " .. before)
			end
			if slots[1].placedSize[1] ~= before then fail(scenario, look .. ": another card changed its size") end
			if slots[2].button:GetWidth() ~= slots[2].placedSize[1] then fail(scenario, look .. ": the button is not the card's size") end
			for i = 1, 3 do
				for j = i + 1, 3 do
					if apart(slots[i], slots[j]) < 0 then fail(scenario, look .. ": cards " .. i .. " and " .. j .. " overlap") end
				end
			end
			-- One step apart, the biggest card's width and the gap, with no hole left in the row.
			local step = slots[2].placedAt[1] - slots[1].placedAt[1]
			if math.abs(step - slots[2].placedSize[1] - 6) > 1 then fail(scenario, look .. ": the row steps by " .. step) end
			-- Out of the bounds, and back to the others'.
			ns.Moments.SaveCardSize(slots[2], 9)
			if m.sizes[KEYS[2]] ~= 2 then fail(scenario, look .. ": a card may be more than twice the others") end
			ns.Moments.SaveCardSize(slots[2], 1)
			if m.sizes ~= nil then fail(scenario, look .. ": a card of the others' size still keeps one of its own") end
			-- A card with a place of its own grows clear of its neighbour.
			ns.Moments.SaveCardAt(slots[1], 0, 200)
			ns.Moments.SaveCardAt(slots[2], slots[1].placedSize[1] + 8, 200)
			ns.Moments.SaveCardSize(slots[2], 2)
			if apart(slots[1], slots[2]) < 0 then fail(scenario, look .. ": a card dragged beside another grew over it") end
			-- Not in a fight.
			Mock.inCombat = true
			if ns.Moments.SaveCardSize(slots[2], 1) ~= false or m.sizes[KEYS[2]] ~= 2 then
				fail(scenario, look .. ": a card was resized in a fight")
			end
			Mock.inCombat = false
			ns.Moments:ResetPosition()
			if m.sizes ~= nil then fail(scenario, look .. ": Reset all keeps a card's own size") end
		end
		done()
	end
end

do
	local scenario = "combat-icons: the space between the cards is the player's, both ways the row grows"
	for _, grow in ipairs({ "right", "up" }) do
		for _, gap in ipairs({ 0, 6, 40 }) do
			local ns, slots = ready(scenario, "steel", function(m) m.grow, m.gap = grow, gap end)
			if ns then
				local at = apart(slots[1], slots[2])
				if math.abs(at - gap) > 0.6 then
					fail(scenario, ("growing %s, the cards stand %s apart, not %d"):format(grow, tostring(at), gap))
				end
			end
			done()
		end
	end
end

do
	local scenario = "combat-icons: the wheel over a card in the move mode resizes it, Undo takes it back, and the panel's slider does the same"
	local ns, slots, m = ready(scenario, "gilded")
	if ns then
		local Mover = ns.Mover
		local handle
		ns.PromptMove.Begin()
		handle = slots[1].handle
		if not (handle and handle:IsShown()) then
			fail(scenario, "the card has no handle in the move mode")
		else
			local wheel = handle:GetScript("OnMouseWheel")
			if type(wheel) ~= "function" then
				fail(scenario, "the wheel does nothing over a card")
			else
				wheel(handle, 1)
				wheel(handle, 1)
				if not (m.sizes and m.sizes[KEYS[1]] == 1.1) then fail(scenario, "two notches up are not 110%") end
				if handle:GetWidth() ~= slots[1].placedSize[1] then fail(scenario, "the handle did not grow with its card") end
				Mover.Undo()
				if m.sizes ~= nil then fail(scenario, "Undo kept the card's size") end
				wheel(handle, -1)
				if not (m.sizes and m.sizes[KEYS[1]] == 0.95) then fail(scenario, "a notch down is not 95%") end
			end
			Mover.OpenPanel(handle)
			local panel = Mover.Panel()
			if not panel.scale:IsShown() then fail(scenario, "a card's panel has no size slider") end
			panel.scale:GetScript("OnValueChanged")(panel.scale, 1.5)
			if not (m.sizes and m.sizes[KEYS[1]] == 1.5) then fail(scenario, "the slider did not size the card") end
			-- The buff prompt's own, by the same wheel.
			local prompt = ns.PromptMove.Handle()
			local was = ns.db.profile.prompt.scale
			prompt:GetScript("OnMouseWheel")(prompt, 1)
			if math.abs(ns.db.profile.prompt.scale - was - 0.05) > 0.001 then fail(scenario, "the wheel does not size the buff prompt") end
		end
		ns.PromptMove.Off()
		if handle then
			local was = m.sizes and m.sizes[KEYS[1]]
			handle:GetScript("OnMouseWheel")(handle, 1)
			if (m.sizes and m.sizes[KEYS[1]]) ~= was then fail(scenario, "the wheel sizes a card out of the move mode") end
		end
	end
	done()
end

do
	local scenario = "combat-icons: a lit card's glow: the look's own, the player's, or by kind of action"
	local ns, slots, m = ready(scenario, "onyx")
	if ns then
		local Card = ns.MomentCard
		local function glows(slot)
			slot.state = "lit"
			Card.Pulse(slot, true)
			local c = slot.halo._color
			local top = math.max(c[1], c[2], c[3])
			return c[1] / top, c[2] / top, c[3] / top
		end
		local function same(want, slot, what)
			local r, g, b = glows(slot)
			local top = math.max(want[1], want[2], want[3])
			if math.abs(r - want[1] / top) + math.abs(g - want[2] / top) + math.abs(b - want[3] / top) > 0.02 then
				fail(scenario, ("%s glows %.2f %.2f %.2f"):format(what, r, g, b))
			end
		end
		same(ns.Looks.ICON_FRAMES.onyx.glow, slots[1], "the look's own")
		m.glow = "green"
		same(Card.GLOWS.green, slots[1], "green")
		m.glow = "kind"
		same(Card.GLOWS.gold, slots[1], "an interrupt by kind")
		-- The kinds by hand: each row lent the category, whatever this client's warrior has.
		local row, kind = slots[2].row, slots[2].row.category
		for category, want in pairs({ self_defense = "red", self_heal = "green", enemy_dispel = "blue", self_resource = "violet" }) do
			row.category = category
			same(Card.GLOWS[want], slots[2], category .. " by kind")
		end
		row.category = kind
		if not slots[1].halo:IsShown() then fail(scenario, "a lit card has no halo") end
		Card.Pulse(slots[1], false)
		if slots[1].halo:IsShown() then fail(scenario, "a dark card keeps its halo") end
		-- A bar's bright copy takes the colour too, and the spell's icon stands over it.
		m.look, m.glow = "frost", "red"
		ns.Moments:Refresh()
		Card.Pulse(slots[1], true)
		local c = slots[1].flare._color
		if not (c and c[1] == 1 and c[2] < 0.3) then fail(scenario, "a bar's glow is not the red picked") end
		local flare, icon = slots[1].flare, slots[1].card.icon
		if not (icon._layer == "OVERLAY" and icon._sublevel > flare._sublevel and icon._sublevel > slots[1].hover._sublevel) then
			fail(scenario, "the picture's stand-in icon lights up over the spell's own")
		end
		m.look = "dragon"
		ns.Moments:Refresh()
		if not (icon._layer == "ARTWORK" and slots[1].card.shot._layer == "OVERLAY") then
			fail(scenario, "an icon look's frame is under the icon")
		end
	end
	done()
end

do
	local scenario = "combat-icons: a lit card lands once, turns and breathes; dark, quiet or calm it is still; and nothing is written on the button"
	for _, look in ipairs({ "clockwork", "flamering" }) do
		local ns, slots, m = ready(scenario, look)
		if ns then
			local Card, slot = ns.MomentCard, slots[1]
			local groups = { slot.pop, slot.spin, slot.breath, slot.neonPulse, slot.pulse }
			local function moving()
				local n = 0
				for _, g in ipairs(groups) do if g:IsPlaying() then n = n + 1 end end
				return n
			end
			local lands = 0
			local play = slot.pop.Play
			slot.pop.Play = function(self) lands = lands + 1 return play(self) end
			ns.db.profile.prompt.effects = "full"
			Mock.inCombat = true
			local wrote
			local set = slot.button.SetAttribute
			slot.button.SetAttribute = function(self, ...) wrote = tostring((...)) return set(self, ...) end
			slot.state = "lit"
			Card.Pulse(slot, true)
			Card.Pulse(slot, true)
			if lands ~= 1 then fail(scenario, look .. ": the frame landed " .. lands .. " times") end
			if not (slot.spin:IsPlaying() and slot.breath:IsPlaying()) then fail(scenario, look .. ": a lit card does not turn and breathe") end
			local light = look == "flamering"
			if slot.neonPulse:IsPlaying() ~= light or slot.pulse:IsPlaying() == light then
				fail(scenario, look .. ": the wrong part of the frame breathes")
			end
			Card.Pulse(slot, false)
			if moving() > 0 then fail(scenario, look .. ": a dark card moves") end
			if slot.flare:IsShown() then fail(scenario, look .. ": a dark card keeps its bright copy") end
			m.alert = "none"
			Card.Pulse(slot, true)
			if moving() > 0 then fail(scenario, look .. ": a card moves with the glow set to Quiet") end
			m.alert = "pulse"
			ns.db.profile.prompt.effects = "calm"
			Card.Pulse(slot, false)
			Card.Pulse(slot, true)
			if moving() > 0 then fail(scenario, look .. ": a card moves on calm effects") end
			if (slot.card.shot._alpha or 1) ~= 1 then fail(scenario, look .. ": a still card is dimmed") end
			if wrote then fail(scenario, look .. ": the glow wrote " .. wrote .. " on the secure button") end
			slot.button.SetAttribute = set
			Mock.inCombat = false
		end
		done()
	end
end

do
	local scenario = "combat-icons: settings gone wrong are mended: a side, a glow, a gap and a size nobody can pick"
	local ns, _, m = ready(scenario, "steel")
	if ns then
		m.wordsSide, m.glow, m.gap = "sideways", "plaid", 900
		m.sizes = { [KEYS[1]] = "big", [KEYS[2]] = 1.5 }
		ns.addon:RefreshConfig("OnProfileChanged")
		if m.wordsSide ~= "right" then fail(scenario, "the side stayed " .. tostring(m.wordsSide)) end
		if m.glow ~= "own" then fail(scenario, "the glow stayed " .. tostring(m.glow)) end
		if m.gap ~= 60 then fail(scenario, "the gap is " .. tostring(m.gap)) end
		if not (m.sizes and m.sizes[KEYS[1]] == nil and m.sizes[KEYS[2]] == 1.5) then fail(scenario, "the sizes were not mended") end
	end
	done()
end

do
	local scenario = "combat-icons: out of the move mode nothing of the cards keeps the wheel from the camera"
	for _, layout in ipairs({ "row", "stack" }) do
		local ns, slots = ready(scenario, "steel", function(m) m.layout = layout end)
		if ns then
			local anchor = ns.Moments.Anchor()
			-- What the last call of each said: the client keeps them apart.
			local wheel = {}
			for _, frame in ipairs({ anchor, slots[1].handle }) do
				local set = frame.EnableMouseWheel
				frame.EnableMouseWheel = function(self, on) wheel[self] = on == true return set(self, on) end
			end
			if anchor._wheel == true then fail(scenario, layout .. ": the cards' spot takes the wheel before any move") end
			ns.PromptMove.Begin()
			local mover = layout == "stack" and anchor or slots[1].handle
			if not mover or mover._wheel ~= true and #slots == 1 then fail(scenario, layout .. ": the wheel is off in the move") end
			ns.PromptMove.Off()
			for _, frame in ipairs({ anchor, slots[1].handle, ns.PromptMove.Handle() }) do
				if frame._wheel == true then fail(scenario, layout .. ": the wheel stays on after the move") end
			end
		end
		done()
	end
end

do
	local scenario = "combat-icons: the box of one spot is sized by the wheel, and the move goes on"
	local ns, slots, m = ready(scenario, "steel", function(m, ns)
		for i, key in ipairs(KEYS) do m[key] = i == 1 end
		m.layout = "stack"
	end)
	if ns then
		ns.PromptMove.Begin()
		local anchor = ns.Moments.Anchor()
		if anchor._wheel ~= true then fail(scenario, "the box takes no wheel in the move") end
		local was = slots[1].placedSize[1]
		anchor:GetScript("OnMouseWheel")(anchor, 1)
		if m.cardSize ~= 155 then fail(scenario, "a notch makes the cards " .. tostring(m.cardSize)) end
		if slots[1].placedSize[1] <= was then fail(scenario, "the card did not grow") end
		if ns.Moments:Wanted() then fail(scenario, "the next scan refreshes the cards") end
		ns.addon:Tick()
		if not ns.Moments.Moving() then fail(scenario, "the move of the cards ended at the next scan") end
		ns.PromptMove.Off()
	end
	done()
end

do
	local scenario = "combat-icons: a card grown and shrunk again is back; one attached to the prompt pushes its neighbour clear"
	local ns, slots, m = ready(scenario, "steel")
	if ns then
		local Moments = ns.Moments
		Moments.SaveCardAt(slots[1], 0, 250)
		Moments.SaveCardAt(slots[2], slots[1].placedSize[1] + 6, 250)
		local x = m.places[KEYS[2]].x
		Moments.SaveCardSize(slots[2], 1.5)
		if m.places[KEYS[2]].x <= x then fail(scenario, "the card grew over its neighbour") end
		Moments.SaveCardSize(slots[2], 1)
		if m.places[KEYS[2]].x ~= x then fail(scenario, "made small again the card is not back where it was") end
		-- Attached to the right of the buff prompt, with a dragged card just beside it.
		ns.PromptMove.Begin()
		slots[1].handle.mover.attachSet("right")
		local at, size = slots[1].placedAt, slots[1].placedSize
		Moments.SaveCardAt(slots[2], at[1] + size[1] + 6, at[2])
		Moments.SaveCardSize(slots[1], 2)
		if apart(slots[1], slots[2]) < 0 then fail(scenario, "a card attached to the prompt grew over the one beside it") end
		ns.PromptMove.Off()
	end
	done()
end

do
	local scenario = "combat-icons: the size slider keeps the place beside it true, and the panel stays under the pointer"
	local ns, slots = ready(scenario, "steel")
	if ns then
		ns.PromptMove.Begin()
		local handle = slots[2].handle
		ns.Mover.OpenPanel(handle)
		local panel = ns.Mover.Panel()
		panel.scale:GetScript("OnValueChanged")(panel.scale, 1.5)
		if tonumber(panel.x:GetText()) ~= math.floor(slots[2].placedAt[1] + 0.5) then
			fail(scenario, ("the box says %s, the card is at %s"):format(tostring(panel.x:GetText()), tostring(slots[2].placedAt[1])))
		end
		for _, p in ipairs(panel.points or {}) do
			if p[2] == handle then fail(scenario, "the panel hangs on the card it sizes") end
		end
		ns.PromptMove.Off()
	end
	done()
end

do
	local scenario = "combat-icons: the gallery's icon stays in its frame as another look is picked"
	local ns, _, m = ready(scenario, "onyx")
	if ns and ns.OptionsWindow == nil and not ns.OpenOptions then
		fail(scenario, "SKIPPED -- no options window")
	elseif ns then
		ns.OpenOptions("combat", true)
		local UI = ns.WindowUI
		UI.Reveal("appearance.combatActionLook")
		local row = UI.RowFor("appearance.combatActionLook")
		local tab = row and row.tabs and row.tabs.icon
		if tab then tab:GetScript("OnClick")(tab, "LeftButton", false) end
		if not (row and row.cards and row.count and row.count > 0) then
			fail(scenario, "the gallery of the combat looks is not built")
		else
			local function check(when)
				local seen = 0
				for i = 1, row.count do
					local card = row.cards[i]
					if ns.Looks.COMBAT_ONLY[card.key] and card.picW then
						seen = seen + 1
						local l, t, r, b = box(card.icon)
						if math.abs((r - l) - (b - t)) > 0.5 then fail(scenario, when .. ": " .. card.key .. "'s icon is stretched") end
						if math.abs((l + r) / 2 - card.picW / 2) > 0.5 then fail(scenario, when .. ": " .. card.key .. "'s icon is off its frame") end
					end
				end
				if seen == 0 then fail(scenario, when .. ": no icon look was laid out") end
			end
			check("as opened")
			m.look = "dragon"
			row:Refresh()
			check("after a pick")
		end
	end
	done()
end
