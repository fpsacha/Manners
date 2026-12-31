-- The words of the fight cards (Modules/Combat/CardWords.lua): never cut, never on an icon, of
-- one size, in eight languages, in the usual letters and in ones a quarter wider
-- (Mock.WIDE_FONT); where they give way, and what the outlines and the edges make of them.
--
-- What is drawn is measured here from the font strings themselves, not from what the addon
-- says of them.
--
-- Every scenario name starts with "card-words: ".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- An undead mage on WoW Forever with `o.n` cards, break free and the cure, in the move screen,
-- where every card is lit with its word. o.locale, o.font ("wide"), o.sw, o.sh.
local function run(scenario, o, body)
	Mock.reset()
	Mock.setFlavour(o.flavour or "camelot")
	Mock.class, Mock.playerRace = "MAGE", "Scourge"
	Mock.locale = o.locale
	Mock.auraContainer = Mock.flavour == "camelot" or nil
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	Mock.screenWidth, Mock.screenHeight = o.sw or 1600, o.sh or 900
	local savedSecrets = rawget(_G, "C_Secrets")
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		if Mock.flavour == "camelot" then
			-- The game hides your own buffs in a fight: such a card has its tile.
			rawset(_G, "C_Secrets", setmetatable({ GetSpellAuraSecrecy = function() return 1 end,
				HasSecretRestrictions = function() return true end }, { __index = savedSecrets }))
		end
		local p, m = ns.db.profile.prompt, ns.db.profile.moments
		if o.font then
			LibStub("LibSharedMedia-3.0"):Register("font", "Wide", Mock.WIDE_FONT)
			p.font = "Wide"
		end
		local prompt = ns.Prompt:GetButton()
		prompt:SetSize(220, 44)
		prompt.GetCenter = function() return 200, 30 end
		local names = { [168] = "Frost Armor", [10220] = o.name or "Ice Armor" }
		local named = ns.SpellNameFor
		ns.SpellNameFor = function(id) return names[id] or "Spell " .. tostring(id) end
		ns.Guard("probe", ns.ProbeCapabilities)
		p.breakFree, p.cureFight = true, true
		local w = { ns = ns, m = m, G = ns.Moments.Groups, keys = {}, Card = ns.MomentCard }
		-- The first cards of the list, and always the armour's.
		for _, entry in ipairs(ns.caps.moments.list) do
			if #w.keys < (o.n or 5) - 1 or entry.row.key == "own_armor" then
				w.keys[#w.keys + 1] = entry.row.key
				m[entry.row.key] = true
			end
		end
		w.keys[#w.keys + 1] = "@breakfree"
		w.keys[#w.keys + 1] = "@cure"
		for _, name in ipairs({ "Moments", "BreakFree", "CureFight" }) do ns[name]:Refresh() end
		ns.PromptMove.Begin()
		function w.put(groups)
			m.groups = groups
			ns.Moments.Place()
		end
		function w.slot(key) return w.G.Slot(key) end
		function w.string(key)
			local slot = w.G.Slot(key)
			if slot then return slot.word, slot.inner end
			local face = ns.Moments.Move.FaceOf(key)
			return face.look.word, face
		end
		body(w, ns)
		ns.SpellNameFor = named
		for _, e in ipairs(ns.errors or {}) do fail(scenario, "guarded: " .. tostring(e.where) .. " -> " .. tostring(e.err)) end
	end)
	rawset(_G, "C_Secrets", savedSecrets)
	Mock.reset()
	Mock.locale = nil
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

-- A font string as the client draws it: { text, left, right, bottom, top, size, cut }, from
-- its one point on its card, or nil out of sight.
local function drawn(w, key)
	local word, owner = w.string(key)
	local at = w.G.at[key]
	if not word:IsShown() then return nil end
	local text = word:GetText() or ""
	local path, size = word:GetFont()
	local wide, lines = 0, 0
	for line in (text .. "\n"):gmatch("([^\n]*)\n") do
		local _, n = line:gsub("[^\128-\191]", "")
		wide, lines = math.max(wide, n * size * 0.5 * (Mock.wideFonts[path] or 1)), lines + 1
	end
	local set = word._width or 0
	local out = { text = text, size = size, lines = lines, cut = set > 0 and wide > set or wide == 0 or text:find("...", 1, true) ~= nil }
	local point = word.points[#word.points]
	local x, y, half = at.x + point[4], at.y + point[5], at.cell / 2
	if point[2] ~= owner or #word.points ~= 1 then out.cut = true end
	if point[1] == "TOP" then
		out.l, out.r, out.b, out.t = x - wide / 2, x + wide / 2, y - half - lines * size, y - half
	elseif point[1] == "BOTTOM" then
		out.l, out.r, out.b, out.t = x - wide / 2, x + wide / 2, y + half, y + half + lines * size
	elseif point[1] == "LEFT" then
		out.l, out.r, out.b, out.t = x + half, x + half + wide, y - size / 2, y + size / 2
	else
		out.l, out.r, out.b, out.t = x - half - wide, x - half, y - size / 2, y + size / 2
	end
	return out
end

-- Every word that is there: whole, on no icon and no other word, big enough, one size for one
-- size of icon, all of a group or none, inside its outline and the screen. Answers how many.
local function check(w, bad)
	local seen, by, count = {}, {}, 0
	for i, p in pairs(w.G.placed) do
		local n = 0
		for _, key in ipairs(p.keys) do
			local d = drawn(w, key)
			if d then
				n, seen[key] = n + 1, d
				if d.cut then bad(key .. ": |" .. d.text .. "| is cut") end
				if d.size < 11 then bad(key .. ": letters of " .. d.size) end
				local size = w.G.at[key].size
				if by[size] and by[size] ~= d.size then bad(("icons of %d have letters of %d and of %d"):format(size, by[size], d.size)) end
				by[size] = d.size
				if d.l < p.box[1] - 0.1 or d.r > p.box[2] + 0.1 or d.b < p.box[3] - 0.1 or d.t > p.box[4] + 0.1 then bad(key .. ": |" .. d.text .. "| is out of the outline") end
				if d.l < -Mock.screenWidth / 2 or d.r > Mock.screenWidth / 2 or d.b < -Mock.screenHeight / 2 then bad(key .. ": |" .. d.text .. "| is off the screen") end
			end
		end
		if n ~= 0 and n ~= #p.keys then bad(("group %d has %d words of %d"):format(i, n, #p.keys)) end
		count = count + n
	end
	for key, d in pairs(seen) do
		for other, at in pairs(w.G.at) do
			local half = at.cell / 2
			if d.l < at.x + half and d.r > at.x - half and d.b < at.y + half - 0.01 and d.t > at.y - half + 0.01 then
				bad(("%s: |%s| is on the icon of %s"):format(key, d.text, other))
			end
			local e = seen[other]
			if e and other ~= key and d.l < e.r and d.r > e.l and d.b < e.t and d.t > e.b then bad(("|%s| and |%s| are on each other"):format(d.text, e.text)) end
		end
	end
	return count, by
end

for _, font in ipairs({ "usual", "wide" }) do
	local scenario = "card-words: every word is whole and beside no icon but its own, 32 to 112, in eight languages (" .. font .. " letters)"
	for _, locale in ipairs({ "deDE", "esES", "frFR", "itIT", "koKR", "ptBR", "zhCN", "zhTW", "enUS" }) do
		run(scenario, { locale = locale ~= "enUS" and locale or nil, font = font == "wide" and font or nil, n = 6 }, function(w)
			for _, size in ipairs({ 32, 37, 56, 112 }) do
				local k = w.keys
				local layouts = {
					row = { { place = "under", size = size, keys = { unpack(k) } } },
					moved = { { x = 0, y = 100, size = size, perLine = 4, keys = { unpack(k) } } },
					columns = { { x = 300, y = 50, size = size, upright = true, perLine = 4, keys = { unpack(k) } } },
					apart = { { x = -500, y = 300, size = size, keys = { k[1] } }, { x = -500, y = 0, size = size, upright = true, keys = { k[2], k[8] } },
						{ x = 400, y = 200, size = size, keys = { k[3], k[4] } }, { x = 400, y = -200, size = size, upright = true, keys = { k[5], k[6], k[7] } } },
				}
				for name, groups in pairs(layouts) do
					w.put(groups)
					local where = ("%s, %s, icons of %d"):format(locale, name, size)
					local n = check(w, function(text) fail(scenario, where .. ": " .. text) end)
					-- Beside the cards there is always room, and at the usual place the row makes it.
					if (name == "columns" or name == "row" and font == "usual" and size >= 37) and n ~= #k then
						fail(scenario, where .. ": only " .. n .. " words of " .. #k)
					end
				end
			end
		end)
	end
end

do
	local scenario = "card-words: a row's words give way in turn: two lines, then smaller letters, then all of them or none"
	run(scenario, {}, function(w, ns)
		local Words = ns.CardWords
		local function row(apart, ...)
			local cards, far = {}, {}
			for i, says in ipairs({ ... }) do cards[i], far[i - 1] = { says = { says }, size = 56 }, i > 1 and apart or nil end
			far[0] = nil
			return { cards = cards, apart = far }
		end
		local function look(entry)
			local fit = Words.Solve({ entry })[1]
			if not fit then return "none" end
			local out = {}
			for i, card in ipairs(entry.cards) do out[i] = fit[i].said[card.says[1]]:gsub("\n", "/") .. " " .. fit[i].high end
			return table.concat(out, ", ")
		end
		local function is(entry, want, what)
			local got = look(entry)
			if got ~= want then fail(scenario, what .. ": " .. got .. ", not " .. want) end
		end
		-- Letters of 15 are 7.5 wide here, and two points more a word.
		is(row(90, "Low health", "Falling"), "Low health 15, Falling 15", "with room")
		is(row(72, "Low health", "Falling"), "Low health 15, Falling 15", "a short neighbour leaves its room")
		is(row(72, "Low health", "Low health"), "Low/health 15, Low/health 15", "two long ones")
		is(row(72, "Feuertreffer", "Falling"), "Feuertreffer 13, Falling 13", "a word with nowhere to break")
		is(row(72, "Feuertreffer", "Frosttreffer"), "Feuertreffer 11, Frosttreffer 11", "two of them")
		is(row(66, "Feuertreffer", "Frosttreffer", "Falling"), "none", "no room at the least size")
		-- The cards themselves make room only where nobody chose how far apart they are.
		local entry = row(66, "Feuertreffer", "Frosttreffer")
		entry.spread = 32
		local fit = Words.Solve({ entry })[1]
		if not fit or fit.extra ~= 6 then fail(scenario, "the cards go " .. tostring(fit and fit.extra) .. " further apart, not 6") end
		-- A name gives way to the short word before any letter is made smaller for it.
		entry = row(72, "Blitzschlagschild", "Falling")
		entry.cards[1].short = "Buff"
		is(entry, "Buff 15, Falling 15", "a name too long")
	end)
	run(scenario, { locale = "deDE", n = 14 }, function(w)
		-- A row that made room keeps it where the player drags it.
		w.put({ { place = "under", size = 37, keys = { unpack(w.keys) } } })
		local gap = w.G.placed[1].gap
		if gap <= 8 then fail(scenario, "SKIPPED -- the German row needs no more room") return end
		w.G.Move(1, 0, 100)
		if w.G.placed[1].gap ~= gap or not w.G.placed[1].words then fail(scenario, "moved, the row closes up and its words are gone") end
	end)
end

do
	local scenario = "card-words: one size of letters for one size of icon, whichever group and whatever kind of card"
	run(scenario, { locale = "deDE", n = 14 }, function(w)
		-- The two wards first: their German words have nowhere to break.
		local k = {}
		for _, key in ipairs(w.keys) do
			if w.ns.L["Fire hits"] == select(3, w.ns.Moments.FaceOf(key)) or w.ns.L["Frost hits"] == select(3, w.ns.Moments.FaceOf(key)) then
				table.insert(k, 1, key)
			elseif key:sub(1, 1) ~= "@" then
				k[#k + 1] = key
			end
		end
		-- The row's words need smaller letters than a card alone; break free and the cure stand apart.
		local groups = function(size) return { { x = 0, y = 200, size = 56, keys = { k[1], k[2], k[3], k[4] } },
			{ x = -500, y = 0, size = size, upright = true, keys = { "@breakfree", "@cure" } }, { x = 500, y = 0, size = 56, keys = { k[5] } } } end
		w.m.groups = groups(56)
		w.m.groups[1].gap = 5
		w.ns.Moments.Place()
		local _, by = check(w, function(text) fail(scenario, text) end)
		if by[56] == nil or by[56] >= 15 then fail(scenario, "SKIPPED -- the row needs no smaller letters: " .. tostring(by[56])) end
		w.put(groups(112))
		_, by = check(w, function(text) fail(scenario, text) end)
		if by[112] ~= 22 then fail(scenario, "icons of 112 have letters of " .. tostring(by[112])) end
	end)
end

do
	local scenario = "card-words: a card under the game's tile writes its word where the others do, and one that is true with the buff up"
	run(scenario, {}, function(w, ns)
		local slot = w.slot("own_armor")
		if not (slot and slot.tiled) then fail(scenario, "SKIPPED -- the armour has no tile") return end
		w.put({ { x = 300, y = 0, size = 37, upright = true, keys = { unpack(w.keys) } } })
		if check(w, function(text) fail(scenario, text) end) ~= #w.keys then fail(scenario, "a word is missing") end
		if slot.word:GetText() ~= "Ice Armor" or ns.MomentCard.Word(slot) ~= "Ice Armor" then fail(scenario, "it says " .. tostring(slot.word:GetText())) end
		if slot.word.points[1][1] ~= w.slot(w.keys[1]).word.points[1][1] then fail(scenario, "its word is on another side") end
		if select(3, ns.Moments.FaceOf("own_armor")) ~= "Ice Armor" then fail(scenario, "the page says another word") end
		-- Where Lua reads the buff itself the card is dark while it is up.
		slot.tiled = false
		if ns.MomentCard.Word(slot) ~= "Buff gone" then fail(scenario, "with no tile it says " .. ns.MomentCard.Word(slot)) end
	end)
end

do
	local scenario = "card-words: a person's name on the cure is whole or gives way to the ailment"
	run(scenario, {}, function(w, ns)
		local look, Say = ns.CombatLayout.Face(CreateFrame("Frame", nil, UIParent)), ns.CombatLayout.Say
		local function put(apart)
			local cards = { { says = { "Cursed" }, size = 37 }, { says = { "Feared" }, size = 37 } }
			ns.CombatLayout.Dress(look, "plain", 37, apart and "under" or "right", ns.CardWords.Solve({ { cards = cards, apart = apart and { apart } } })[1][1])
		end
		put(53)
		Say(look, "Ann", "Cursed")
		if look.word:GetText() ~= "Ann" then fail(scenario, "a short name is not said") end
		Say(look, "Bartholomew", "Cursed")
		if look.word:GetText() ~= "Cursed" then fail(scenario, "a long name runs into the next card's word") end
		put(nil)
		if look.word:GetText() ~= "Bartholomew" then fail(scenario, "beside the card there is room for it, and it says " .. look.word:GetText()) end
	end)
end

do
	local scenario = "card-words: at the screen's edge and by another group's card the words go where they can be read"
	run(scenario, { sw = 1365, sh = 768 }, function(w)
		local k = w.keys
		local function bad(text) fail(scenario, text) end
		-- A column at the left edge writes to its right, a card at the foot over itself.
		w.put({ { x = -655, y = 0, size = 37, upright = true, keys = { k[1], k[2] } }, { x = 0, y = -355, size = 37, keys = { k[3] } },
			{ x = 655, y = 200, size = 37, keys = { "own_armor" } }, { x = 200, y = 0, size = 37, upright = true, keys = { k[4], k[6] } },
			{ x = 260, y = 0, size = 37, keys = { k[7] } } })
		if check(w, bad) ~= 7 then fail(scenario, "a word is missing") end
		if w.G.placed[1].side ~= "right" or w.G.placed[2].words ~= "over" then fail(scenario, "they write to the " .. tostring(w.G.placed[1].side) .. " and " .. tostring(w.G.placed[2].words)) end
		if w.G.placed[4].side ~= "left" then fail(scenario, "a word is on the card beside its own") end
		-- None of the cards moved for it.
		if w.G.at.own_armor.x ~= 655 or w.G.at[k[3]].y ~= -355 then fail(scenario, "a card was moved for its word") end
		w.put({ { x = -400, y = 0, size = 37, upright = true, keys = { k[1], k[2] } } })
		if w.G.placed[1].side ~= "left" then fail(scenario, "with room outside it writes inside") end
	end)
end

do
	local scenario = "card-words: snapping and the outline of a card go by how wide its word is"
	run(scenario, { sw = 1600, sh = 900 }, function(w, ns)
		local Snap = ns.Mover.Snap
		-- A piece of 40 whose word goes 60 further to the right.
		local reach, screen = { 20, 80, 20, 20 }, { -800, 800, -450, 450 }
		if Snap(709, 100, 40, 40, {}, screen, reach) ~= 712 then fail(scenario, "at the screen's edge its word is over it") end
		-- Beside a box whose own word goes 50 past it.
		local box = { 0, 100, 20, 20, box = { -20, 70, 80, 120 } }
		if Snap(101, 130, 40, 40, { box }, nil, reach) ~= 98 then fail(scenario, "it snaps onto the other's word") end
		if Snap(-105, 130, 40, 40, { box }, nil, reach) ~= -108 then fail(scenario, "its own word snaps onto the other") end
		if Snap(3, 180, 40, 40, { box }, nil, reach) ~= 0 then fail(scenario, "cards no longer line up on their middles") end
		w.put({ { x = 300, y = 0, size = 37, upright = true, keys = { unpack(w.keys) } } })
		local wide = 0
		for _, key in ipairs(w.keys) do
			local d = drawn(w, key)
			wide = math.max(wide, d.r, w.G.at[key].word[2])
			local one = ns.Mover.Find("c:" .. key)
			-- One that may come to say something longer in a fight has the room for that.
			local says = w.slot(key) and #w.Card.Says(w.slot(key)) or 2
			if one.box[2] < d.r or says == 1 and one.box[2] > d.r + 6 then fail(scenario, ("%s: the outline ends at %s, its word at %s"):format(key, one.box[2], d.r)) end
		end
		local ends = w.G.placed[1].box[2]
		if ends < wide or ends > wide + 0.1 then fail(scenario, ("the group's outline ends at %s, its widest word at %s"):format(ends, wide)) end
	end)
end
