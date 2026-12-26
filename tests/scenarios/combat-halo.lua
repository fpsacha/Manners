-- The Halo look of the combat cards, the second of the square looks
-- (Modules/Combat/MomentsCard.lua, SQUARE and DressFrame; Moments.lua's CardSize; the
-- Icons shelf in Looks/Looks.lua): a square card, the spell's icon in a thin painted
-- gold frame drawn with ADD blending, its words beside the square with the same switch
-- as Neon's, a frame that breathes between 1 and 0.6 (0.4 strong) and stays
-- put at any card size. Neon's own rules are in combat-neon.lua.
--
-- Every scenario name starts with "combat-halo:" so the mutations in
-- tests/mutations/combat-halo.py can name the one that has to catch them.

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local PUMMEL, BASH = "combat-interrupt-pummel", "combat-interrupt-shield-bash"
local INNER_W = 0.8837 - 0.1171

local function ready(scenario, look, size)
	Mock.reset()
	Mock.class = "WARRIOR"
	Mock.knownSpells = { [6552] = true, [72] = true }
	Mock.screenWidth, Mock.screenHeight = 2000, 800
	local ns = load(scenario)
	if not ns then return nil end
	drive(scenario, ns)
	ns.Guard("probe combat actions", ns.ProbeCapabilities)
	local pummel, bash = ns.caps.moments.byKey[PUMMEL], ns.caps.moments.byKey[BASH]
	if not (pummel and bash) then fail(scenario, "SKIPPED -- both interrupts were not learned") return nil end
	local m = ns.db.profile.moments
	m[PUMMEL], m[BASH] = true, true
	m.layout, m.grow, m.perLine, m.cardSize, m.look = "row", "right", 0, size or 135, look or "halo"
	m.places, m.promptX, m.promptY = nil, nil, nil
	local prompt = ns.Prompt:GetButton()
	prompt.GetCenter = function() return 600, 100 end
	ns.Moments:Refresh()
	return ns, ns.Moments:Slot(pummel.row.slot), ns.Moments:Slot(bash.row.slot), prompt
end

-- The mock's textures and animation groups keep nothing: they are made to remember.
local function spy(slot)
	local shot, pulse, fade = slot.card.shot, slot.neonPulse, slot.neonFade
	shot.SetTexture = function(self, file) self._file = file end
	shot.SetBlendMode = function(self, mode) self._blend = mode end
	pulse.Play = function(self) self._playing = true end
	pulse.Stop = function(self) self._playing = false end
	pulse.IsPlaying = function(self) return self._playing == true end
	fade.SetToAlpha = function(self, v) self._to = v end
	fade.SetDuration = function(self, v) self._duration = v end
	slot.dressSig = nil
end

local function sliderHeight(ns)
	local p, m = ns.db.profile.prompt, ns.db.profile.moments
	return math.max(24, math.floor((tonumber(p.height) or 44) * m.cardSize / 100 * (tonumber(p.scale) or 1) + 0.5))
end

do
	local scenario = "combat-halo: a valid look, a square of the slider's height, with the words and without"
	local ns, a = ready(scenario)
	if ns then
		local m = ns.db.profile.moments
		local h = sliderHeight(ns)
		if not ns.MomentCard.ValidLook("halo") then fail(scenario, "Halo is not a valid look") end
		ns.addon:RefreshConfig("OnProfileChanged")
		if m.look ~= "halo" then fail(scenario, "Halo was reset by the repair: " .. tostring(m.look)) end
		local w, ch = ns.Moments.CardSize(ns.db.profile.prompt)
		if not (w == h and ch == h) then fail(scenario, "CardSize is not the square: " .. tostring(w) .. " x " .. tostring(ch)) end
		if not (a.cardW == h and a.cardH == h and a.button:GetWidth() == h) then
			fail(scenario, "the card is not a square of " .. h .. ": " .. tostring(a.cardW) .. " x " .. tostring(a.cardH))
		end
		if a.card.lines.name:IsShown() then fail(scenario, "words are shown beside the square with the toggle off") end
		m.neonText = true
		ns.Moments:Refresh()
		if not (a.card.lines.name:IsShown() and a.cardH == h and a.cardW > h and a.button:GetWidth() == a.cardW) then
			fail(scenario, "no words beside the square with the toggle on: " .. tostring(a.cardW) .. " x " .. tostring(a.cardH))
		end
		m.neonText = false
		ns.Moments:Refresh()
		if a.cardW ~= h then fail(scenario, "the card stayed wide after the toggle went off") end
		m.look = "frost"
		ns.Moments:Refresh()
		if ns.Moments.CardSize(ns.db.profile.prompt) == h then fail(scenario, "the card stayed square with the look off") end
	end
	Mock.reset()
end

do
	local scenario = "combat-halo: the painted frame is the halo texture, ADD blended, larger than the square"
	local ns, a = ready(scenario)
	if ns then
		local h = sliderHeight(ns)
		spy(a)
		ns.Moments:Refresh()
		local shot = a.card.shot
		if type(shot._file) ~= "string" or not shot._file:find("Card_halo", 1, true) then
			fail(scenario, "the frame's picture is not the halo texture: " .. tostring(shot._file))
		end
		if shot._blend ~= "ADD" then fail(scenario, "the frame is not ADD blended: " .. tostring(shot._blend)) end
		local tl, br = shot.points[1], shot.points[2]
		if not (tl and br and tl[4] < 0 and tl[5] > 0 and br[4] > h and br[5] < -h) then
			fail(scenario, "the frame does not reach past the square on every side")
		end
		local at = a.card.at
		if not (at and at.l == 0 and at.t == 0 and at.b == 1 and math.abs(at.r * a.cardW - h) < 0.01) then
			fail(scenario, "the icon does not fill the square")
		end
		-- Neon and back: the other look's picture, and a card dim again.
		ns.db.profile.moments.look = "neon"
		ns.Moments:Refresh()
		if not tostring(a.card.shot._file):find("Card_neon", 1, true) then fail(scenario, "Neon kept Halo's picture") end
		if math.abs(a.card.shot:GetAlpha() - 0.45) > 0.001 then fail(scenario, "Neon after Halo is not dim as Neon") end
		-- Dressed straight over Neon's dressing, the frame starts dim as Halo's own.
		ns.MomentCard.Dress(a, "halo", a.cardW, a.cardH)
		if math.abs(a.card.shot:GetAlpha() - 0.35) > 0.001 then fail(scenario, "Halo dressed over Neon is not dim as Halo") end
		ns.db.profile.moments.look = "halo"
		ns.Moments:Refresh()
		if not tostring(a.card.shot._file):find("Card_halo", 1, true) then fail(scenario, "Halo after Neon kept Neon's picture") end
		if math.abs(a.card.shot:GetAlpha() - 0.35) > 0.001 then fail(scenario, "Halo after Neon is not dim as Halo") end
	end
	Mock.reset()
end

do
	local scenario = "combat-halo: the frame's alpha, dark, steady and breathing per alert"
	local ns, a = ready(scenario)
	if ns then
		local m = ns.db.profile.moments
		local card = ns.MomentCard
		spy(a)
		a.row.alert = nil
		local fade, frame = a.neonFade, a.card.shot
		card.Pulse(a, false)
		if math.abs(frame:GetAlpha() - 0.35) > 0.001 or a.neonPulse:IsPlaying() then
			fail(scenario, "a dark card's frame is not dim and still: " .. tostring(frame:GetAlpha()))
		end
		m.alert = "pulse"
		card.Pulse(a, true)
		if not a.neonPulse:IsPlaying() then fail(scenario, "the frame does not breathe on a lit card") end
		if math.abs(fade._to - 0.6) > 0.001 or math.abs(fade._duration - 1.1) > 0.001 then
			fail(scenario, ("the pulse ends are %s over %s s, not 0.6 over 1.1"):format(tostring(fade._to), tostring(fade._duration)))
		end
		m.alert = "strong"
		card.Pulse(a, true)
		if math.abs(fade._to - 0.4) > 0.001 or math.abs(fade._duration - 0.6) > 0.001 then
			fail(scenario, ("the strong pulse ends are %s over %s s, not 0.4 over 0.6"):format(tostring(fade._to), tostring(fade._duration)))
		end
		m.alert = "none"
		card.Pulse(a, true)
		if a.neonPulse:IsPlaying() or math.abs(frame:GetAlpha() - 1) > 0.001 then
			fail(scenario, "the frame is not steady at 1 with the alert off")
		end
	end
	Mock.reset()
end

do
	local scenario = "combat-halo: never a buff prompt's look, on the Icons shelf after Neon, in the gallery"
	local ns = ready(scenario, "same")
	if ns then
		local Looks = ns.Looks
		local gallery = H.findOption(ns.optionsTable, "combatActionLook")
		local text = H.findOption(ns.optionsTable, "combatActionNeonText")
		if Looks.Allowed().halo or Looks.list.halo then fail(scenario, "the Manners prompt could wear Halo") end
		local _, plain = Looks.Choices()
		for _, key in ipairs(plain) do if key == "halo" then fail(scenario, "the Manners prompt's gallery lists Halo") end end
		local _, sorting = Looks.Choices(true)
		local at = {}
		for i, key in ipairs(sorting) do at[key] = i end
		if not (gallery and gallery.values.halo and at.halo) then fail(scenario, "Halo is not in the combat prompt's gallery") end
		if at.halo and at.neon and at.halo ~= at.neon + 1 then fail(scenario, "Halo does not follow Neon on the shelf") end
		if Looks.Category("halo") ~= "icon" then fail(scenario, "Halo is not on the Icons shelf: " .. tostring(Looks.Category("halo"))) end
		local title, line = Looks.Card("halo")
		if title ~= "Halo" or (line or "") == "" then fail(scenario, "the Halo card has no name or line") end
		if gallery and text then
			local m = ns.db.profile.moments
			m.look = "frost"
			gallery.set(nil, "halo")
			if m.look ~= "halo" or gallery.get() ~= "halo" then fail(scenario, "choosing Halo did not set the look") end
			if text.hidden() then fail(scenario, "the words switch is hidden with Halo chosen") end
			gallery.set(nil, "frost")
			if not text.hidden() then fail(scenario, "the words switch shows with another look") end
		end
		ns.OpenOptions("combat", true)
		local UI = ns.WindowUI
		UI.Reveal("appearance.combatActionLook")
		local row = UI.RowFor("appearance.combatActionLook")
		local card
		for _, c in ipairs(row and row.cards or {}) do
			if c.key == "halo" then card = c end
		end
		if not card then
			fail(scenario, "the window's gallery has no Halo card")
		else
			if card.category ~= "icon" then fail(scenario, "the Halo card is on the " .. tostring(card.category) .. " shelf") end
			if not tostring(card.file):find("Card_halo", 1, true) then fail(scenario, "the Halo card's picture is " .. tostring(card.file)) end
		end
		ns.CloseOptions()
		ns.Moments.TryLook("halo")
		local w, h = ns.Moments.CardSize(ns.db.profile.prompt)
		if w ~= h and w ~= (ns.MomentCard.IconSize("halo", sliderHeight(ns))) then fail(scenario, "Halo tried is not shown as a square card") end
		ns.Moments.TryLook(nil)
	end
	Mock.reset()
end

do
	local scenario = "combat-halo: the frame spans the square's side over the inner width at card size 60 and 300"
	for _, size in ipairs({ 60, 300 }) do
		local ns, a = ready(scenario, "halo", size)
		if ns then
			local h = sliderHeight(ns)
			local side = h / INNER_W
			local function span(region, what)
				local tl, br = region.points[1], region.points[2]
				if not (tl and br) then fail(scenario, what .. " has no two points at size " .. size) return end
				if math.abs((br[4] - tl[4]) - side) > 0.01 or math.abs((tl[5] - br[5]) - side) > 0.01 then
					fail(scenario, ("%s spans %.2f x %.2f, not %.2f, at card size %d"):format(what, br[4] - tl[4], tl[5] - br[5], side, size))
				end
				-- The line sits round the icon square: the square's corners are inside the picture's inner box.
				if math.abs(-tl[4] - 0.1171 * side) > 0.01 then fail(scenario, what .. " is not placed on the inner square at size " .. size) end
			end
			span(a.card.shot, "the frame")
			span(a.hover, "the hover")
			span(a.flare, "the flare")
			if not (a.cardH == h and a.button:GetHeight() == h) then fail(scenario, "the card is not " .. h .. " high at size " .. size) end
		end
		Mock.reset()
	end
end
