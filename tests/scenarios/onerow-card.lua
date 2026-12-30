-- A fight card as it is seen (Modules/Combat/MomentsCard.lua, Moments.lua): how it comes,
-- stands, is pressed and goes, the same whether Lua or only the game knows it is needed;
-- its frames; its one short word; and what the pointer finds on a place only the game judges.
--
-- Every scenario name starts with "onerow-card: ".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

-- A priest's first `n` cards in a fight where `want[key]` is each one's verdict: "lit",
-- "game" (painted by the game, `w.shows` on inner) or nothing.
local function world(scenario, n, before)
	Mock.reset()
	Mock.class = "PRIEST"
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	Mock.screenWidth, Mock.screenHeight, Mock.promptCentreY = 1365, 768, 700
	local ns = load(scenario)
	if not ns then return nil end
	drive(scenario, ns)
	local named = ns.SpellNameFor
	ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
	ns.Guard("probe combat actions", ns.ProbeCapabilities)
	ns.SpellNameFor = named
	local m = ns.db.profile.moments
	local w = { want = {}, slots = {}, shows = 1, ns = ns, m = m }
	for i = 1, n do m[ns.caps.moments.list[i].row.key] = true end
	if before then before(ns, m) end
	ns.Moments:Refresh()
	for i = 1, n do w.slots[i] = ns.Moments:Slot(ns.caps.moments.list[i].row.slot) end
	if not (w.slots[n] and w.slots[n].armed) then fail(scenario, "SKIPPED -- the cards were not armed") return nil end
	-- The mock keeps no colour of a plain rectangle.
	for _, slot in ipairs(w.slots) do
		slot.card.gold.SetColorTexture = function(self, r, g, b) self._colour = { r, g, b } end
		ns.MomentCard.Rest(slot)
	end
	ns.Sense.Evaluate = function(slot)
		local verdict = w.want[slot.row.key]
		if verdict == "game" then slot.game = { "num", w.shows } end
		return verdict or "dark", "no need"
	end
	ns.Sense.Paint = function(inner, _, alpha) inner:SetAlpha(alpha) return true end
	function w.set(i, verdict)
		w.want[w.slots[i].row.key] = verdict
		ns.Sense.Rejudge()
	end
	function w.wait(seconds)
		Mock.advance(seconds)
		local f = ns.Moments:Fader()
		if f:IsShown() then f:GetScript("OnUpdate")(f, seconds) end
	end
	function w.pull()
		ns.Moments:Take()
		Mock.inCombat = true
		ns.Moments.OnEvent("PLAYER_REGEN_DISABLED")
	end
	function w.press(i) w.slots[i].button:GetScript("PreClick")(w.slots[i].button, "LeftButton") end
	-- What is seen of a card's own regions: the edge, the icon, the wash and the word.
	function w.seen(i)
		local s = w.slots[i]
		local c = s.card.gold._colour
		return ("edge %s %s %s, wash %s, word %s"):format(tostring(c[1]), tostring(c[2]), tostring(c[3]), tostring(s.wash:IsShown()),
			s.word:IsShown() and tostring(s.word:GetText()) or "none")
	end
	return w
end

local function case(scenario, body, n, before)
	local w = world(scenario, n or 3, before)
	if w then body(scenario, w) end
	Mock.inCombat = false
	Mock.reset()
end

case("onerow-card: a needed card is there in a tenth of a second and then stands still, its word under it", function(scenario, w)
	w.want[w.slots[1].row.key] = "lit"
	w.pull()
	local s = w.slots[1]
	if s.face:GetAlpha() > 0.2 then fail(scenario, "it was there at once") end
	if s.cover:IsShown() then fail(scenario, "a lit card does not take the click at once") end
	w.wait(0.05)
	local half = s.face:GetAlpha()
	w.wait(0.06)
	if not (half > 0.2 and half < 0.9) or s.face:GetAlpha() ~= 1 then fail(scenario, ("%s half way, %s after a tenth"):format(half, s.face:GetAlpha())) end
	if not s.ring:IsShown() then fail(scenario, "no ring round it") end
	local seen = w.seen(1)
	if seen ~= "edge 1 0.824 0.243, wash false, word " .. w.ns.MomentCard.WordOf(s.row) then fail(scenario, "it is drawn: " .. seen) end
	local top = s.word.points[1]
	if top[1] ~= "TOP" or top[2] ~= s.inner or top[3] ~= "BOTTOM" then fail(scenario, "the word is not under the card") end
	for _ = 1, 5 do
		w.wait(0.5)
		w.ns.Sense.Rejudge()
		if s.face:GetAlpha() ~= 1 or w.seen(1) ~= seen then fail(scenario, "it does not stand still") break end
	end
	for _, i in ipairs({ 2, 3 }) do
		if w.slots[i].face:GetAlpha() ~= 0 or not w.slots[i].cover:IsShown() then fail(scenario, "a card nobody needs shows, or takes a click") end
	end
end)

case("onerow-card: a card only the game knows of looks as any other, with no ring and no sound of its own", function(scenario, w)
	w.m.alertSound = true
	local played = 0
	local sound = _G.PlaySound
	rawset(_G, "PlaySound", function() played = played + 1 end)
	w.pull()
	w.set(1, "game")
	w.wait(0.2)
	if played ~= 0 or w.slots[1].ring:IsShown() then fail(scenario, "a card that may be nothing on the screen rang") end
	w.set(2, "lit")
	w.wait(0.2)
	rawset(_G, "PlaySound", sound)
	if played ~= 1 then fail(scenario, "the sound played " .. played .. " times") end
	local a, b = w.slots[1], w.slots[2]
	if a.face:GetAlpha() ~= 1 or a.inner:GetAlpha() ~= 1 then fail(scenario, "the game's card is not there") end
	if w.seen(1):gsub("word .*", "") ~= w.seen(2):gsub("word .*", "") or not a.word:IsShown() then
		fail(scenario, w.seen(1) .. " beside " .. w.seen(2))
	end
	-- Everything seen of it goes with what the game paints.
	for name, region in pairs({ edge = a.card.gold, black = a.card.black, icon = a.card.icon, frame = a.card.shot, word = a.word, wash = a.wash }) do
		if region:GetParent() ~= a.inner then fail(scenario, "the " .. name .. " is not on the frame the game paints") end
	end
	if b.ring:GetParent() ~= b.mark then fail(scenario, "the ring is on the frame the game paints") end
	w.set(1, nil)
	w.wait(0.21)
	if a.face:GetAlpha() ~= 0 then fail(scenario, "it did not go") end
end)

case("onerow-card: two lit together have one ring, none with Animations on Calm, and one sound in a second and a half", function(scenario, w)
	w.m.alertSound = true
	local played = 0
	local sound = _G.PlaySound
	rawset(_G, "PlaySound", function() played = played + 1 end)
	w.pull()
	w.set(1, "lit")
	w.wait(0.2)
	w.set(2, "lit")
	if w.slots[2].ring:IsShown() then fail(scenario, "a second ring two tenths of a second after the first") end
	if played ~= 1 then fail(scenario, "two cards together sounded " .. played .. " times") end
	w.wait(1.4)
	w.ns.db.profile.prompt.effects = "calm"
	w.set(3, "lit")
	if w.slots[3].ring:IsShown() then fail(scenario, "a ring with Animations on Calm") end
	if played ~= 2 then fail(scenario, "a card lit after that sounded " .. played .. " times in all") end
	rawset(_G, "PlaySound", sound)
end)

case("onerow-card: a press flashes white, also on the game's card, and the word comes back only if it is still needed", function(scenario, w)
	w.pull()
	for i, verdict in ipairs({ "lit", "game" }) do
		w.set(i, verdict)
		w.wait(0.2)
		local before = w.seen(i)
		w.press(i)
		if w.seen(i) ~= "edge 1 1 1, wash true, word none" then fail(scenario, verdict .. " pressed is drawn: " .. w.seen(i)) end
		w.wait(0.13)
		Mock.runTimers(0)
		if not w.seen(i):find("edge 1 0.824 0.243, wash false, word none", 1, true) then fail(scenario, verdict .. ", after the flash: " .. w.seen(i)) end
		w.wait(0.5)
		Mock.runTimers(0)
		if w.seen(i) ~= before then fail(scenario, verdict .. " still needed is not as it was: " .. w.seen(i)) end
	end
	-- It went out: away in a fifth of a second, and closed to clicks at once.
	w.press(1)
	w.set(1, nil)
	if not w.slots[1].cover:IsShown() then fail(scenario, "a card going still takes a click") end
	w.wait(0.1)
	local a = w.slots[1].face:GetAlpha()
	if a < 0.3 or a > 0.7 then fail(scenario, "half way out it is at " .. a) end
	w.wait(0.11)
	if w.slots[1].face:GetAlpha() ~= 0 then fail(scenario, "it is still there") end
	w.set(1, "lit")
	w.wait(0.11)
	if not w.slots[1].word:IsShown() then fail(scenario, "needed again it has no word") end
end)

case("onerow-card: what is lit as the fight ends goes softly, and takes no click while it does", function(scenario, w)
	w.pull()
	w.set(1, "lit")
	w.wait(0.2)
	Mock.inCombat = false
	w.ns.Moments:Release()
	local s = w.slots[1]
	if not s.button:IsShown() or s.face:GetAlpha() < 0.9 then fail(scenario, "it was gone at once") end
	if not s.cover:IsShown() then fail(scenario, "it takes a click with the fight over") end
	if w.slots[2].button:IsShown() then fail(scenario, "a dark card came up with the fight over") end
	w.wait(0.15)
	if s.face:GetAlpha() < 0.3 or s.face:GetAlpha() > 0.7 then fail(scenario, "half way it is at " .. s.face:GetAlpha()) end
	w.wait(0.16)
	if s.button:IsShown() or s.cover:IsShown() or s.face:GetAlpha() ~= 0 then fail(scenario, "it stays up after the fight") end
	-- A new fight in the middle of it starts dark.
	w.pull()
	w.set(1, "lit")
	w.wait(0.2)
	Mock.inCombat = false
	w.ns.Moments:Release()
	w.want = {}
	w.pull()
	if s.face:GetAlpha() ~= 0 then fail(scenario, "the last fight's card is on the next one") end
	w.wait(0.4)
	if not s.cover:IsShown() then fail(scenario, "the last fight's end opened a dark card") end
end)

case("onerow-card: the pointer on a place only the game judges shows what a click there casts, faint and under the card", function(scenario, w)
	w.shows = 0
	w.pull()
	w.set(1, "game")
	local s = w.slots[1]
	if s.peek:IsShown() then fail(scenario, "it shows with no pointer there") end
	s.button:GetScript("OnEnter")(s.button)
	if not s.peek:IsShown() or s.peek:GetAlpha() ~= 0.45 or s.peek:GetParent() ~= s.face then fail(scenario, "nothing shows under the pointer") end
	if s.face:GetFrameLevel() >= s.inner:GetFrameLevel() then fail(scenario, "it is over the lit card, not under it") end
	if not s.tipShown then fail(scenario, "the spell is not named") end
	s.button:GetScript("OnLeave")(s.button)
	if s.peek:IsShown() then fail(scenario, "it stays when the pointer goes") end
	-- A card Lua knows of needs none, nor a dark one.
	w.set(2, "lit")
	w.slots[2].button:GetScript("OnEnter")(w.slots[2].button)
	w.slots[3].button:GetScript("OnEnter")(w.slots[3].button)
	if w.slots[2].peek:IsShown() or w.slots[3].peek:IsShown() then fail(scenario, "it shows on a card Lua knows of") end
	-- The pointer there before the place was the game's to judge.
	w.slots[3].button.IsMouseOver = function() return true end
	w.set(3, "game")
	if not w.slots[3].peek:IsShown() then fail(scenario, "a pointer resting there already finds nothing") end
	w.set(3, nil)
	if w.slots[3].peek:IsShown() then fail(scenario, "it stays on a card gone dark") end
end)

case("onerow-card: Click casts off lets every click through from the pull, and nothing shows under the pointer", function(scenario, w)
	w.m.clickThrough = true
	w.pull()
	w.set(1, "lit")
	local s = w.slots[1]
	if s.button:IsMouseEnabled() or s.cover:IsShown() or w.slots[2].cover:IsShown() then fail(scenario, "a click is caught") end
	s.button.IsMouseOver = function() return true end
	w.set(1, "game")
	if s.peek:IsShown() then fail(scenario, "it says a click casts") end
end)

case("onerow-card: every frame leaves the card's place and size as they are, its picture never on the next card", function(scenario, w)
	local Card, Groups = w.ns.MomentCard, w.ns.Moments.Groups
	local count = 0
	local s = w.slots[2]
	local at = s.placedAt[1]
	if not (s.card.gold:IsShown() and s.card.black:IsShown()) or s.card.shot:IsShown() then fail(scenario, "the plain card has no gold edge") end
	if s.card.icon:GetWidth() ~= 56 then fail(scenario, "its icon is " .. s.card.icon:GetWidth()) end
	for key in pairs(w.ns.Looks.ICON_FRAMES) do
		count = count + 1
		for _, size in ipairs({ 32, 56, 112 }) do
			Groups.Look().frame = key
			Groups.Resize(1, size)
			if s.button:GetWidth() ~= Card.Cell(size) then fail(scenario, key .. " made a card of another size") end
			if s.card.gold:IsShown() or s.card.black:IsShown() or not s.card.shot:IsShown() then fail(scenario, key .. " wears the gold edge too") end
			local icon, whole = s.card.icon:GetWidth(), s.card.shot:GetWidth()
			local sq = Card.SQUARE[key]
			if icon > size or icon < size * 0.6 then fail(scenario, ("%s at %d has an icon of %d"):format(key, size, icon)) end
			if math.abs(whole * (sq.at.r - sq.at.l) - icon) > 0.5 then fail(scenario, key .. "'s opening is not the icon's") end
			-- What of the painting is a solid frame ends before the middle of the next card's edge.
			if not sq.bare and whole * 0.94 > Card.Cell(size) + 8.5 then fail(scenario, ("%s at %d is %.1f wide, over the next card"):format(key, size, whole * 0.94)) end
		end
	end
	if count ~= 18 then fail(scenario, "SKIPPED -- " .. count .. " frames, not 18") end
	Groups.Look().frame = "plain"
	Groups.Resize(1, 56)
	if not s.card.gold:IsShown() or s.card.shot:IsShown() or s.placedAt[1] ~= at then fail(scenario, "the plain card did not come back") end
end)

do
	local scenario = "onerow-card: every action of every class has one or two words, and never only that it is needed"
	local seen = 0
	for _, class in ipairs({ "MAGE", "PRIEST", "WARRIOR", "DRUID", "PALADIN", "SHAMAN", "HUNTER", "ROGUE", "WARLOCK" }) do
		Mock.reset()
		Mock.class = class
		local ns = load(scenario)
		if ns then
			for _, row in ipairs(ns.MOMENTS[class] or {}) do
				local word = ns.MomentCard.WordOf(row)
				seen = seen + 1
				if type(word) ~= "string" or word == "" or word == "Needed" or #word > 13 or select(2, word:gsub(" ", "")) > 2 then
					fail(scenario, class .. " " .. row.key .. " says " .. tostring(word))
				end
			end
		end
	end
	if seen > 0 and seen < 100 then fail(scenario, "SKIPPED -- only " .. seen .. " actions") end
	Mock.reset()
end

case("onerow-card: the word follows what the fight says, and is drawn smaller rather than on the next card", function(scenario, w)
	local Card = w.ns.MomentCard
	local s = w.slots[1]
	s.row = { key = "x", needs = { "stuck" } }
	s.needs = { stuck = true }
	for kind, word in pairs({ STUN = "Stunned", ROOT = "Rooted", FEAR = "No control" }) do
		s.lossKind = kind
		if Card.Word(s) ~= word then fail(scenario, kind .. " says " .. Card.Word(s)) end
	end
	s.row, s.needs = { key = "y", category = nil, needs = { "lowpower" } }, { lowpower = true }
	local power = _G.UnitPowerType
	for kind, word in pairs({ [0] = "Low mana", [1] = "Low rage", [3] = "Low energy", [6] = "Low power" }) do
		rawset(_G, "UnitPowerType", function() return kind end)
		if Card.Word(s) ~= word then fail(scenario, kind .. " says " .. Card.Word(s)) end
	end
	rawset(_G, "UnitPowerType", power)
	s.word.GetUnboundedStringWidth = function(self) return select(2, self:GetFont()) * 4 end
	s.dressed = nil
	Card.Dress(s, "plain", 56, "under")
	local usual = select(2, s.word:GetFont())
	-- A word wider than a card.
	s.word.GetUnboundedStringWidth = function(self) return select(2, self:GetFont()) * 6 end
	s.dressed = nil
	Card.Dress(s, "plain", 56, "under")
	local small = select(2, s.word:GetFont())
	if usual ~= 15 or small ~= 12 then fail(scenario, ("letters of %s, and of %s where the word is too wide"):format(tostring(usual), tostring(small))) end
	Card.Dress(s, "plain", 56, nil)
	if s.word:IsShown() then fail(scenario, "Word under card off leaves the word") end
	Card.Rest(s)
	if s.word:IsShown() then fail(scenario, "the word came back after a press with Word under card off") end
end)

case("onerow-card: a bar that hovers at its limit does not make its card flicker, and each action may have its own limit", function(scenario, w)
	local saved = { rawget(_G, "UnitHealth"), rawget(_G, "UnitHealthMax"), rawget(_G, "UnitPower"), rawget(_G, "UnitPowerMax") }
	local now = 19
	rawset(_G, "UnitHealth", function() return now end)
	rawset(_G, "UnitHealthMax", function() return 100 end)
	rawset(_G, "UnitPower", function() return now end)
	rawset(_G, "UnitPowerMax", function() return 100 end)
	local Sense = w.ns.Sense
	local slot = { row = { key = "k", needs = {} }, state = "dark" }
	for name, by in pairs({ lowhealth = "healthBy", lowmana = "manaBy", lowpower = "manaBy" }) do
		local function says(percent, state)
			now, slot.state = percent, state
			return (Sense[name](slot))
		end
		if says(19, "dark") ~= "yes" or says(20, "dark") ~= "no" then fail(scenario, name .. " does not light under 20") end
		if says(22, "lit") ~= "yes" then fail(scenario, name .. " goes out a hair over its limit") end
		if says(23, "lit") ~= "no" then fail(scenario, name .. " stays three over its limit") end
		w.m[by] = { k = 50 }
		if says(49, "dark") ~= "yes" or says(51, "dark") ~= "no" then fail(scenario, name .. " does not go by the action's own limit") end
		w.m[by] = {}
	end
	for i, name in ipairs({ "UnitHealth", "UnitHealthMax", "UnitPower", "UnitPowerMax" }) do rawset(_G, name, saved[i]) end
end)
