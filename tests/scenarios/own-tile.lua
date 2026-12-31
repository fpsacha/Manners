-- Your own buff's fight card where the client hides your auras in a fight (GitHub issue
-- 164: Inner Fire clicked off or used up lit nothing until the fight was over). The card
-- is lit the whole fight and the game's own aura display lays a calm tile over it while
-- the buff is up (Modules/Combat/OwnTile.lua). Where the client will not make one, the
-- card goes by its record as before; where auras are plain, nothing of this is there.
--
-- Every scenario name starts with "own-tile: ".

local dir, H = ...
local fail, load, drive = H.fail, H.load, H.drive

local FIRE = 588
local KEYS = { "own_innerfire", "own_touchofweakness" }

-- A priest who knows Inner Fire and Touch of Weakness, both cards on, Inner Fire worn at
-- the pull. Lua reads auras out of a fight and is told nothing in one; the game's display
-- goes by Mock.hiddenBuffs. env.flavour, env.refuse (no such frame), env.plain (every
-- rank NeverSecret).
local function with(scenario, env, body)
	Mock.reset()
	Mock.setFlavour(env.flavour or "camelot")
	Mock.class = "PRIEST"
	Mock.knownSpells = setmetatable({}, { __index = function() return true end })
	Mock.secureActions = true
	Mock.auraContainer = not env.refuse and (env.flavour or "camelot") == "camelot" or nil
	local savedAuras, savedSecrets = rawget(_G, "C_UnitAuras"), rawget(_G, "C_Secrets")
	local w = { worn = { [FIRE] = { spellId = FIRE, auraInstanceID = 7, expirationTime = Mock.now + 600, duration = 600 } } }
	local ok, err = pcall(function()
		local ns = load(scenario)
		if not ns then return end
		drive(scenario, ns)
		rawset(_G, "C_UnitAuras", setmetatable({
			GetUnitAuraBySpellID = function(unit, id)
				if unit ~= "player" then return nil end
				if Mock.inCombat and Mock.flavour == "camelot" then return nil end
				return w.worn[id]
			end,
		}, { __index = savedAuras }))
		if Mock.flavour == "camelot" then
			rawset(_G, "C_Secrets", setmetatable({
				ShouldSpellAuraBeSecret = function() return Mock.inCombat == true and not env.plain end,
				GetSpellAuraSecrecy = function() return env.plain and 0 or 1 end,
				HasSecretRestrictions = function() return true end,
			}, { __index = savedSecrets }))
		end
		local named = ns.SpellNameFor
		ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
		ns.Guard("probe combat actions", ns.ProbeCapabilities)
		ns.SpellNameFor = named
		local m = ns.db.profile.moments
		for _, key in ipairs(KEYS) do m[key] = true end
		if env.frame then m.row = { version = 2, frame = env.frame } end
		w.ns, w.m = ns, m
		-- What the game's display has to go by.
		function w.wear(list)
			local seen = {}
			for _, id in ipairs(list) do seen[#seen + 1] = { spellId = id } end
			Mock.hiddenBuffs = { player = seen }
			Mock.auraEvent("player")
		end
		w.wear({ FIRE })
		ns.Moments:Refresh()
		function w.slot(key)
			local entry = ns.caps.moments.byKey[key]
			return entry and ns.Moments:Slot(entry.row.slot)
		end
		function w.pull()
			ns.addon:PLAYER_REGEN_DISABLED()
			Mock.inCombat = true
			-- The state driver's own work.
			for _, key in ipairs(KEYS) do if w.slot(key) then w.slot(key).button._shown = true end end
			Mock.auraSweep()
			Mock.frameEvent("PLAYER_REGEN_DISABLED")
			Mock.advance(0.05)
		end
		function w.release()
			Mock.inCombat = false
			ns.Moments:Release()
		end
		-- What the player sees at the card's place.
		function w.seen(key)
			local s = w.slot(key)
			if s.face:GetAlpha() == 0 or s.inner:GetAlpha() == 0 then return "nothing" end
			if s.face:GetAlpha() < 1 then return "half a card" end
			return s.tile and Mock.auraShows(s.tile.box) and "calm" or "lit"
		end
		body(ns, w)
	end)
	Mock.inCombat = false
	rawset(_G, "C_UnitAuras", savedAuras)
	rawset(_G, "C_Secrets", savedSecrets)
	Mock.reset()
	if not ok then fail(scenario, "threw: " .. tostring(err)) end
end

do
	local scenario = "own-tile: on WoW Forever a buff gone in the fight lights its card, whatever took it"
	with(scenario, {}, function(ns, w)
		local fire, touch = w.slot(KEYS[1]), w.slot(KEYS[2])
		if not (fire and touch and fire.tiled and touch.tiled) then fail(scenario, "a card has no tile of the game's") return end
		w.pull()
		if w.seen(KEYS[1]) ~= "calm" then fail(scenario, "Inner Fire is up and its card is " .. w.seen(KEYS[1]) .. " (" .. tostring(fire.why) .. ")") end
		if w.seen(KEYS[2]) ~= "lit" then fail(scenario, "Touch of Weakness was never on and its card is " .. w.seen(KEYS[2])) end
		-- Clicked off: the game says nothing to Lua.
		w.wear({})
		if w.seen(KEYS[1]) ~= "lit" then fail(scenario, "Inner Fire was clicked off and its card is " .. w.seen(KEYS[1])) end
		if fire.cover:IsShown() then fail(scenario, "the lit card does not take a click") end
		-- Any rank of the family covers it again, and only its own card.
		local rank = touch.ownIds[#touch.ownIds]
		w.wear({ rank })
		if w.seen(KEYS[2]) ~= "calm" or w.seen(KEYS[1]) ~= "lit" then
			fail(scenario, "with Touch of Weakness on: " .. w.seen(KEYS[1]) .. " and " .. w.seen(KEYS[2]))
		end
	end)
end

do
	local scenario = "own-tile: a card only the game knows of has no ring, no sound and no fade that would let it through"
	with(scenario, {}, function(ns, w)
		local s = w.slot(KEYS[1])
		w.m.alertSound = true
		w.m[KEYS[2]] = false
		ns.Moments:Refresh()
		local played, sound = 0, _G.PlaySound
		rawset(_G, "PlaySound", function() played = played + 1 end)
		w.pull()
		rawset(_G, "PlaySound", sound)
		if played > 0 or s.ring:IsShown() then fail(scenario, "it rang with the buff up") end
		if w.seen(KEYS[1]) ~= "calm" then fail(scenario, "it is " .. w.seen(KEYS[1])) end
		if s.tile.holder:GetFrameLevel() <= s.mark:GetFrameLevel() then fail(scenario, "the tile is under the card") end
		Mock.inCombat = false
		ns.Moments:Release()
		if s.face:GetAlpha() ~= 0 then fail(scenario, "it stays a moment after the fight, half faded") end
	end)
end

do
	local scenario = "own-tile: the tile is as big as the card and wears its frame, and the word by it is true either way"
	for _, frame in ipairs({ "plain", "neon", "dragon" }) do
		with(scenario, { frame = frame }, function(ns, w)
			local s = w.slot(KEYS[1])
			local art = s.tile.art
			if art.icon:GetWidth() ~= s.card.icon:GetWidth() then fail(scenario, frame .. ": the icons differ in size") end
			local solid = frame == "dragon"
			if frame ~= "plain" and (not art.shot:IsShown() or art.shot:GetWidth() ~= s.card.shot:GetWidth()) then
				fail(scenario, frame .. ": the painting is not covered by its like")
			end
			if not solid and (not art.black:IsShown() or art.black:GetWidth() < math.max(s.button:GetWidth(), s.card.shot:IsShown() and s.card.shot:GetWidth() or 0)) then
				fail(scenario, frame .. ": the black is " .. tostring(art.black:GetWidth()) .. " wide")
			end
			-- Where every card has its word: no tile covers it, and nothing of it is on the icon.
			local at = s.word.points[1]
			if at[1] ~= "TOP" or at[2] ~= s.inner or at[3] ~= "BOTTOM" or at[5] >= 0 then fail(scenario, frame .. ": its word is not under the card") end
			w.pull()
			for _, worn in ipairs({ { FIRE }, {} }) do
				w.wear(worn)
				if not s.word:IsShown() or s.word:GetText():gsub("\n", " ") ~= s.name then
					fail(scenario, frame .. ": with the tile " .. (worn[1] and "up" or "gone") .. " it says " .. tostring(s.word:GetText()))
				end
			end
			w.release()
			-- Another frame picked: the tile goes with it.
			w.m.row.frame = "steel"
			ns.Moments.Place()
			if art.shot:GetWidth() ~= s.card.shot:GetWidth() or not art.shot:IsShown() then fail(scenario, frame .. ": the tile kept the old frame") end
		end)
	end
end

do
	local scenario = "own-tile: the cards shown out of a fight have no tile on them"
	with(scenario, {}, function(ns, w)
		local s = w.slot(KEYS[1])
		ns.Moments.Preview(false)
		if s.tile.holder:IsShown() then fail(scenario, "the buff that is up covers the card being shown") end
		ns.Moments.EndPreview()
		if not s.tile.holder:IsShown() then fail(scenario, "the tile did not come back for the next fight") end
	end)
end

do
	local scenario = "own-tile: where the client refuses its display the record answers, and the check-up says which"
	with(scenario, { refuse = true }, function(ns, w)
		local s = w.slot(KEYS[1])
		if s.tiled or s.tile then fail(scenario, "a tile was made of nothing") end
		local said = table.concat(ns.MomentLines(), "\n")
		if not said:find("from the record (the game's own display was refused:", 1, true) then fail(scenario, "the check-up does not say it was refused") end
		w.pull()
		if w.seen(KEYS[1]) ~= "nothing" then fail(scenario, "Inner Fire is up by the record and its card is " .. w.seen(KEYS[1])) end
		if w.slot(KEYS[2]).state ~= "lit" then fail(scenario, "Touch of Weakness was missing at the pull and its card is dark") end
	end)
	with(scenario, {}, function(ns)
		if not table.concat(ns.MomentLines(), "\n"):find("the game's own display covers the card", 1, true) then
			fail(scenario, "the check-up does not say the game shows it")
		end
	end)
end

do
	local scenario = "own-tile: where the buff is read plainly the card shows only once it is gone"
	for _, env in ipairs({ { flavour = "vanilla" }, { plain = true } }) do
		with(scenario, env, function(ns, w)
			local s = w.slot(KEYS[1])
			if s.tiled or s.tile then fail(scenario, "a tile was made where none is needed") end
			w.pull()
			if env.flavour then
				if w.seen(KEYS[1]) ~= "nothing" then fail(scenario, "Inner Fire is up and its card is " .. w.seen(KEYS[1])) end
				w.worn[FIRE] = nil
				Mock.deliver(ns.Moments:Frame(), "UNIT_AURA", "player", {})
				Mock.advance(0.2)
				Mock.runTimers(0)
				if s.state ~= "lit" then fail(scenario, "Inner Fire is gone and its card is dark: " .. tostring(s.why)) end
			end
		end)
	end
end

do
	-- A warrior's rage goes to nothing after every blow: the calm tile blinked with it.
	local scenario = "own-tile: with nothing to pay for it the calm tile stands, and nothing else does"
	with(scenario, {}, function(ns, w)
		local s = w.slot(KEYS[1])
		w.m[KEYS[2]] = false
		w.m.alertSound = true
		ns.Moments:Refresh()
		local saved, sound, pay, played = rawget(_G, "C_Spell"), rawget(_G, "PlaySound"), true, 0
		rawset(_G, "PlaySound", function() played = played + 1 end)
		rawset(_G, "C_Spell", setmetatable({ IsSpellUsable = function() return pay, not pay end }, { __index = saved }))
		w.pull()
		local least, set = 1, s.face.SetAlpha
		s.face.SetAlpha = function(self, alpha) least = math.min(least, alpha) return set(self, alpha) end
		for turn = 1, 2 do
			pay = false
			Mock.runTimers(0.3)
			if s.state ~= "dark" or s.inner:GetAlpha() ~= 0 or not s.cover:IsShown() or s.peek:IsShown() then
				fail(scenario, "turn " .. turn .. ", not payable: " .. s.state .. ", its own card at " .. s.inner:GetAlpha())
			end
			if not Mock.auraShows(s.tile.box) then fail(scenario, "the tile went with the mana") end
			if ns.Moments.selected == s then fail(scenario, "a card at rest is the one selected") end
			pay = true
			Mock.runTimers(0.3)
			if s.state ~= "game" or s.inner:GetAlpha() ~= 1 or s.cover:IsShown() then fail(scenario, "payable again, the card is " .. s.state) end
		end
		if least < 1 then fail(scenario, "the tile blinked") end
		if played > 0 or s.ring:IsShown() then fail(scenario, "it rang") end
		-- The record says it is gone: dark, like any card that cannot be paid for.
		s.own.gone = true
		pay = false
		Mock.runTimers(0.3)
		if s.face:GetAlpha() ~= 0 then fail(scenario, "gone by the record and not payable, something stands") end
		rawset(_G, "C_Spell", saved)
		rawset(_G, "PlaySound", sound)
	end)
end
