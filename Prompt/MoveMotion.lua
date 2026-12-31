-- Manners -- how the move screen moves, sounds and holds the pointer (Move.lua says when).
--
-- A MOTION is a number on its way from one value to another, by a name (Glide). Nothing here
-- draws: whoever draws asks for the number as it is now (Value), so every picture is made
-- from what is true and how far the motions are, and one that is over has nothing left to
-- undo. They are moved on from the screen's own tick (TickMotion); with none under way there
-- is no work at all, and a fight, a closed screen or a press ends them at their end (Still).
--
-- WHAT IS UNDER THE HAND NEVER GLIDES: it is where the pointer is, that frame. What the hand
-- did is kept at once, too; only the picture of it travels.
--
-- Two kinds. One that TRAVELS or grows is left out where the player has chosen calm effects
-- (Options > Look, "Calm (less movement)"): the thing is there at once. A FADE stays then,
-- and is short.
--
-- Sounds are the client's own, by the name they have in its SOUNDKIT, through its sound
-- effects volume; silent where a client has no such name. Never for mere pointing, in Try it
-- or near a fight.

local _, ns = ...
local Mover = assert(ns.Mover, "Move.lua loads first")
local GetTime = _G.GetTime

-- A fade under calm effects takes this long at most.
local CALM = 0.08

---------------------------------------------------------------------------
-- motions
---------------------------------------------------------------------------

local function Out(t) return 1 - (1 - t) ^ 3 end
local EASE = {
	out = Out,
	["in"] = function(t) return t ^ 3 end,
	both = function(t) return t * t * (3 - 2 * t) end,
	even = function(t) return t end,
}

local motions = {}
-- Whether any is under way, and whether one ended this frame, whose end is still to be drawn.
local running, ended = false, false
-- What Toward was last asked for, and where Seen last had each box.
local goals, spots = {}, {}
-- How the next picture's boxes travel with the cards: { seconds, ease }.
local together

function Mover.Calm()
	local db = ns.db and ns.db.profile
	return db ~= nil and db.prompt.effects == "calm"
end

local function Now(m)
	if m.at <= 0 then return m.from end
	return m.from + (m.to - m.from) * EASE[m.ease](math.min(1, m.at / m.seconds))
end

-- What `key` is now: on its way, or `rest` where it is not.
function Mover.Value(key, rest)
	local m = motions[key]
	if m then return Now(m) end
	return rest
end

-- `key` from one value to another, after `wait` seconds; one already on its way goes on from
-- where it is. `fade`: it is only how much of something is seen.
function Mover.Glide(key, from, to, seconds, ease, wait, fade)
	if Mover.Calm() then
		if not fade then
			motions[key] = nil
			return
		end
		seconds, wait = math.min(seconds, CALM), 0
	end
	local was = motions[key]
	motions[key] = { from = was and was.at > 0 and Now(was) or from, to = to, at = -(wait or 0), seconds = seconds, ease = ease or "out" }
	running = true
end

-- A fade towards `to` whenever that is another than before; the value now.
function Mover.Toward(key, to, seconds, ease)
	local was = goals[key]
	if was ~= to then
		goals[key] = to
		if was ~= nil then Mover.Glide(key, was, to, seconds, ease, 0, true) end
	end
	return Mover.Value(key, to)
end

-- Whether anything is under way, or was a frame ago.
function Mover.Moving() return running or ended end
function Mover.Under(key) return motions[key] ~= nil end

function Mover.TickMotion(elapsed)
	ended = running
	if not running then return false end
	local any = false
	for key, m in pairs(motions) do
		m.at = m.at + (elapsed or 0)
		-- To a millionth: sixty frames a second add up to a hair less than a second.
		if m.at >= m.seconds - 1e-6 then motions[key] = nil else any = true end
	end
	running = any
	return true
end

-- These motions at their end now: those whose name begins so, or all.
function Mover.Still(name)
	for key in pairs(motions) do
		if not name or key:sub(1, #name) == name then motions[key] = nil end
	end
end
function Mover.End(key) motions[key] = nil end
-- Nothing known of what was drawn: the next picture stands where it belongs from the start.
function Mover.ForgetMotion()
	wipe(motions)
	wipe(goals)
	wipe(spots)
	running, ended, together = false, false, nil
end

-- For the tests: how many are under way.
function Mover.Motions()
	local n = 0
	for _ in pairs(motions) do n = n + 1 end
	return n
end

---------------------------------------------------------------------------
-- boxes that travel
---------------------------------------------------------------------------

-- The cards are on their way in so many seconds: what is drawn round them goes along.
function Mover.Together(seconds, ease) together = { seconds, ease } end
function Mover.TogetherOver() together = nil end

-- Where the box of `key` (its line, the light) is drawn now. `who`: what it is about. To
-- another thing it travels in `seconds`; round the same one it goes with the cards where
-- those travel, and is there at once where the hand draws it. What it travels to may move
-- meanwhile: only the way still to go is eased, never the hand.
function Mover.Seen(key, who, box, seconds)
	local s, name = spots[key], "at " .. key
	if not s then
		spots[key] = { who = who, to = box, seen = box }
		return box
	end
	local far, go = 0, nil
	for i, v in ipairs(box) do far = math.max(far, math.abs(v - s.to[i])) end
	if who ~= s.who then go = { seconds, "out" } elseif far > 0.05 and together then go = together end
	if go then
		s.off = {}
		for i, v in ipairs(box) do s.off[i] = s.seen[i] - v end
		motions[name] = nil
		Mover.Glide(name, 1, 0, go[1], go[2])
	end
	local k = Mover.Value(name, 0)
	s.who, s.to, s.seen = who, box, box
	if k > 0 and s.off then
		s.seen = {}
		for i, v in ipairs(box) do s.seen[i] = v + s.off[i] * k end
	end
	return s.seen
end
-- As if it had been drawn there last.
function Mover.Place(key, who, box) spots[key], motions["at " .. key] = { who = who, to = box, seen = box }, nil end
function Mover.Gone(key) spots[key], motions["at " .. key] = nil, nil end

---------------------------------------------------------------------------
-- a number that answers
---------------------------------------------------------------------------

-- A number a button changed is large for a moment; one that can go no further says no.
function Mover.Pulse(key) Mover.Glide("pulse " .. key, 1.12, 1, 0.12) end
function Mover.Refuse(key)
	if not motions["shake " .. key] then Mover.Glide("shake " .. key, 0, 1, 0.20, "even") end
end
-- How far aside it is as it does: three, twice.
function Mover.Aside(key)
	local v = Mover.Value("shake " .. key, 1)
	return v < 1 and 3 * math.sin(v * 4 * math.pi) * (1 - v) or 0
end

---------------------------------------------------------------------------
-- sounds
---------------------------------------------------------------------------

-- By the names in Blizzard's own SoundKitConstants.lua, the first a client has (branches
-- forever 1.60.1.71619, classic_era, classic_anniversary, classic and live, read 30 December
-- 2026: the second of `lift` and all the others are in all five).
local KITS = {
	open = { "IG_MAINMENU_OPEN" }, close = { "IG_MAINMENU_CLOSE" },
	lift = { "UI_CURSOR_PICKUP_OBJECT", "IG_MAINMENU_OPTION_CHECKBOX_ON" }, drop = { "IG_ABILITY_ICON_DROP" },
	catch = { "U_CHAT_SCROLL_BUTTON" },
	on = { "IG_MAINMENU_OPTION_CHECKBOX_ON" }, off = { "IG_MAINMENU_OPTION_CHECKBOX_OFF" },
}
local caught

function Mover.Sound(name)
	if Mover.Trying() or _G.InCombatLockdown() or ns.PromptMove.Fighting() then return end
	if name == "catch" then
		-- A button held down, a card drawn along a line of others: ten a second at most.
		if caught and GetTime() - caught < 0.1 - 1e-6 then return end
		caught = GetTime()
	end
	local kits, play = _G.SOUNDKIT, _G.PlaySound
	if type(kits) ~= "table" or type(play) ~= "function" then return end
	for _, each in ipairs(KITS[name]) do
		if type(kits[each]) == "number" then return play(kits[each], "SFX") end
	end
end

---------------------------------------------------------------------------
-- the pointer
---------------------------------------------------------------------------

-- The client's own arrows while something is dragged (the file Blizzard's own code gives
-- SetCursor: Blizzard_PTRFeedback, the same five branches), and its glove again after.
local crossed = false
function Mover.Cursor(on)
	if on == crossed then return end
	crossed = on
	if on then
		if type(_G.SetCursor) == "function" then _G.SetCursor("Interface\\CURSOR\\UI-Cursor-Move") end
	elseif type(_G.ResetCursor) == "function" then
		_G.ResetCursor()
	end
end
