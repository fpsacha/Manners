-- Manners: Achievements -- telling what was reached: nothing (the default), a
-- painted banner on screen, or one line in chat, each with a sound if one was
-- picked.
--
--   * What is reached in one frame is told together, in the order it happened,
--     one banner at a time. After the third of a run, two or more still waiting
--     become one last line: "and N more".
--   * While Wait until a fight ends is on (it is), a fight holds everything back,
--     and a banner on screen as one starts waits for its end with the rest. The
--     two events that say so are registered only while there is something to tell.
--   * The banner slides in, holds three seconds and a half and fades. The mouse
--     over it keeps it there; a click opens its card, a right-click puts it away.
--     It moves by one OnUpdate, there only while it is up. With Animations on Calm
--     it only fades: no slide, no light across its shield.

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("achievements"), "Manners module API is missing")
local L = ns.L
local A = ns.Achievements
local W, Art = ns.WindowWidgets, A.Art
if not (W and W.KIND and Art) then return end
local T = W.Theme
local InCombatLockdown = _G.InCombatLockdown

-- Told one by one before the rest are told as a number.
local RUN = 3
local IN, HOLD, OUT, SLIDE = 0.25, 3.5, 0.4, 12
local SHINE_AT, SHINE = 0.15, 0.5

-- The banner is drawn at a quarter as tall as it is wide, as it is painted; the
-- words in the ribbon's flat part (art/achievements/pieces.json, banner.text and
-- banner.icon_square, the mask over its left quarter).
local SIZES = { small = { w = 360, title = 14, detail = 12 }, large = { w = 480, title = 18, detail = 14 } }
local TEXT = { left = 0.24023, right = 0.74805 }
local OPENING = { left = 0.01953, top = 0.11328, right = 0.21289, bottom = 0.88672 }
local TITLE = { 1, 1, 1 }
local DETAIL = { 0.953, 0.839, 0.580 }
-- The Toast look's two lights, the core's own files: a glint and a glow, never
-- brighter than that look allows itself.
local LIGHT = "Interface\\AddOns\\Manners\\Textures\\Toast\\Toast_"
local GOLD, BRIGHTEST = { 1, 0.82, 0.45 }, 0.62

local queue, run = {}, 0
local banner, showing, hovered
local clock = 0
local due = false
local Flush

-- What waits, told at the next frame: with whatever else the same cast reached,
-- and after a fight's start has locked down, when it is one that ended a move.
local function Soon()
	if due then return end
	due = true
	C_Timer.After(0, function()
		due = false
		api:Guard("achievement banner", Flush)
	end)
end

---------------------------------------------------------------------------
-- the words
---------------------------------------------------------------------------

-- `from`: the goal it stood at, where one cast reached several at once.
local function Goal(def, tier, from)
	local goal = A.GoalOf(def, tier)
	local points = L["+%d points"]:format(A.PointsOf(def, tier) - A.PointsOf(def, from or tier - 1))
	return { def = def, title = def.name, icon = A.ICONS .. def.icon,
		detail = #def.goals > 1 and L["Goal %d of %d"]:format(math.min(tier, #def.goals), #def.goals) .. "  \194\183  " .. points or points,
		line = goal and L["%s, %s reached: %s"]:format(def.name, goal, def.desc)
			or L["%s earned: %s"]:format(def.name, def.desc) }
end

local function Rank(rank)
	local ladder = A.Ladder(0)
	local name = ladder[rank] and ladder[rank].name or ""
	return { title = name, crest = Art.Crest(rank), line = L["New rank: %s"]:format(name),
		detail = L["New rank"] .. "  \194\183  " .. L["Rank %d of %d"]:format(rank, #ladder) }
end

local function Week(kept, season)
	return { title = L["This week's three"], crest = Art.EmblemFile("devotion"),
		detail = L["%d of %d weeks for %s"]:format(math.min(kept, A.SEAL_WEEKS), A.SEAL_WEEKS, season.name),
		line = L["This week's three are done: %d of %d weeks for %s."]:format(math.min(kept, A.SEAL_WEEKS), A.SEAL_WEEKS, season.name) }
end

local function Seal(season)
	return { title = season.name, icon = season.icon, detail = L["Season seal"],
		line = L["Season seal earned: %s"]:format(season.name) }
end

local function More(n)
	return { title = L["and %d more"]:format(n), detail = L["See Achievements"], crest = Art.Crest(A.Standing(A.State()).rank),
		line = L["and %d more: see Achievements"]:format(n) }
end

---------------------------------------------------------------------------
-- the banner
---------------------------------------------------------------------------

-- The size chosen on the page, and the share of it the move screen's corners set.
local function Share() return A.Database().banner.share end
local function Size()
	local size, k = SIZES[A.Database().banner.size] or SIZES.small, Share()
	if k == 1 then return size end
	return { w = size.w * k, title = size.title * k, detail = size.detail * k }
end

-- A line at its size, or as much smaller as its words need to fit.
local function FitLine(fs, text, size, room)
	fs:SetWidth(0)
	fs:SetText(text)
	-- One made small in the move screen has smaller words from the start.
	local least = math.min(10, size)
	repeat
		Art.Size(fs, size)
		size = size - 1
	until size < least or W.Measure(fs) <= room
	fs:SetWidth(room)
end

local function Build()
	local b = CreateFrame("Frame", nil, UIParent)
	b:SetFrameStrata("DIALOG")
	b:SetClampedToScreen(true)
	b:Hide()
	-- What slides and fades, inside the place it has.
	local art = CreateFrame("Frame", nil, b)
	b.art = art
	b.glow = art:CreateTexture(nil, "BACKGROUND")
	b.glow:SetTexture(LIGHT .. "RingGlow")
	b.glow:SetBlendMode("ADD")
	b.face = art:CreateTexture(nil, "ARTWORK", nil, 0)
	b.face:SetAllPoints(art)
	Art.Put(b.face, Art.Banner())
	b.icon = art:CreateTexture(nil, "ARTWORK", nil, 1)
	b.icon:SetTexCoord(0.06, 0.94, 0.06, 0.94)
	b.crest = art:CreateTexture(nil, "ARTWORK", nil, 2)
	b.glint = art:CreateTexture(nil, "ARTWORK", nil, 3)
	b.glint:SetTexture(LIGHT .. "Glint")
	b.glint:SetBlendMode("ADD")
	W.Colour(b.glow, GOLD)
	W.Colour(b.glint, GOLD)
	if art.CreateMaskTexture and b.icon.AddMaskTexture then
		b.mask = art:CreateMaskTexture()
		b.mask:SetTexture(Art.BannerMask(), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		b.icon:AddMaskTexture(b.mask)
		b.glint:AddMaskTexture(b.mask)
	end
	b.title = W.Text(art, T.fonts.label, TITLE)
	b.detail = W.Text(art, T.fonts.small, DETAIL)
	b.title:SetWordWrap(false)
	b.detail:SetWordWrap(false)
	b:SetScript("OnEnter", function() hovered = true end)
	b:SetScript("OnLeave", function() hovered = false end)
	b:SetScript("OnMouseUp", function(_, button)
		api:Guard("achievement banner", function()
			local entry = showing
			if not entry then return end
			A.PutAwayBanner()
			if button == "LeftButton" then A.Open(entry.def) end
		end)
	end)
	return b
end

local place
local function Frame()
	if not banner then banner = Build() end
	return banner
end

-- Every piece at the size chosen.
local function Resize(b)
	local size = Size()
	local w, h = size.w, size.w / 4
	b:SetSize(w, h)
	b.art:SetSize(w, h)
	local function cover(tex, inset)
		tex:ClearAllPoints()
		tex:SetPoint("TOPLEFT", b.art, "TOPLEFT", w * OPENING.left + inset, -h * OPENING.top - inset)
		tex:SetPoint("BOTTOMRIGHT", b.art, "TOPLEFT", w * OPENING.right - inset, -h * OPENING.bottom + inset)
	end
	cover(b.icon, 0)
	cover(b.crest, h * 0.06)
	cover(b.glow, -h * 0.28)
	if b.mask then
		b.mask:ClearAllPoints()
		b.mask:SetPoint("TOPLEFT", b.art, "TOPLEFT", 0, 0)
		b.mask:SetSize(h, h)
	end
	b.glint:SetSize(h * 0.9, h * 1.1)
	b.title:ClearAllPoints()
	b.title:SetPoint("BOTTOMLEFT", b.art, "TOPLEFT", w * TEXT.left, -h * 0.475)
	b.detail:ClearAllPoints()
	b.detail:SetPoint("TOPLEFT", b.art, "TOPLEFT", w * TEXT.left, -h * 0.495)
	b.room = w * (TEXT.right - TEXT.left)
end

local function Dress(b, entry)
	Resize(b)
	local size = Size()
	b.icon:SetShown(entry.icon ~= nil)
	b.crest:SetShown(entry.crest ~= nil)
	if entry.icon then b.icon:SetTexture(entry.icon) end
	if entry.crest then Art.Put(b.crest, entry.crest) end
	FitLine(b.title, entry.title, size.title, b.room)
	FitLine(b.detail, entry.detail, size.detail, b.room)
end

-- Where the banner is `at` seconds in: its slide, how much of it there is, and
-- the light that crosses the shield once and is gone.
local function Pose(b, at)
	local calm = api:GetProfile().prompt.effects == "calm"
	local into = math.max(0, math.min(1, at / IN))
	local off = calm and 0 or 1 - into
	b.art:ClearAllPoints()
	b.art:SetPoint("TOPLEFT", b, "TOPLEFT", 0, SLIDE * off * off)
	b.art:SetAlpha(at <= IN + HOLD and into or math.max(0, 1 - (at - IN - HOLD) / OUT))
	local light = (at - SHINE_AT) / SHINE
	local lit = not calm and light > 0 and light < 1
	b.glint:SetShown(lit)
	b.glow:SetShown(lit)
	if lit then
		local h = b.art:GetHeight()
		b.glint:ClearAllPoints()
		b.glint:SetPoint("CENTER", b.art, "LEFT", h * (1.7 * light - 0.4), 0)
		b.glint:SetAlpha(BRIGHTEST * math.sin(math.pi * light))
		b.glow:SetAlpha(BRIGHTEST * 0.8 * math.sin(math.pi * light))
	end
end

local events
local function Listen(event, on)
	if on and not events then
		events = CreateFrame("Frame")
		events:SetScript("OnEvent", function(_, what)
			api:Guard("achievement banner", function()
				if what == "PLAYER_REGEN_DISABLED" then
					-- Put away as the fight starts, and told after it.
					if showing and not showing.example and A.Database().banner.holdCombat then
						local entry = showing
						A.PutAwayBanner(true)
						table.insert(queue, 1, entry)
						run = run - 1
						Listen("PLAYER_REGEN_ENABLED", true)
					end
				else
					Listen("PLAYER_REGEN_ENABLED", false)
					Flush()
				end
			end)
		end)
	end
	if not events then return end
	if on then events:RegisterEvent(event) else events:UnregisterEvent(event) end
end

local function Step(b, elapsed)
	clock = clock + math.min(tonumber(elapsed) or 0, 0.1)
	-- The mouse over it: held, and a moment more once it has gone.
	if hovered then clock = math.min(clock, IN + HOLD - 1) end
	if clock >= IN + HOLD + OUT then return A.PutAwayBanner() end
	Pose(b, clock)
end

-- The banner gone, and the next one up, unless `quiet`. Its clock stops whatever
-- is done with it next: while it is moved it stands still.
function A.PutAwayBanner(quiet)
	Listen("PLAYER_REGEN_DISABLED", false)
	showing, hovered = nil, false
	if banner then
		banner:SetScript("OnUpdate", nil)
		if not place.Moving() then banner:Hide() end
	end
	if not quiet then Flush() end
end

local function Sound()
	local kit = A.Database().banner.sound
	-- The prompt's channel: heard with the game's sound effects down.
	if kit > 0 and type(PlaySound) == "function" then pcall(PlaySound, kit, "Master") end
end
A.PlayChosen = Sound

local function Show(entry)
	local b = Frame()
	showing, hovered, clock = entry, false, 0
	Listen("PLAYER_REGEN_DISABLED", true)
	Dress(b, entry)
	place.Put()
	b:EnableMouse(true)
	Pose(b, 0)
	b:Show()
	b:SetScript("OnUpdate", function(self, elapsed) api:Guard("achievement banner", Step, self, elapsed) end)
end

place = A.Placeable({
	id = "achievementBanner", strata = "DIALOG",
	default = { point = "TOP", x = 0, y = -80 },
	saved = function() return A.Database().banner end,
	frame = Frame,
	wanted = function() return A.Database().notification == "banner" end,
	sized = Share,
	resize = function(share)
		A.Database().banner.share = share
		A.ResizeBanner()
	end,
	-- Moved, it stands still with an example on it, and what comes waits.
	show = function(on)
		local b = Frame()
		if not on then
			b:Hide()
			return Soon()
		end
		if showing then A.PutAwayBanner(true) end
		Dress(b, Goal(A.BY_ID.returns, 2))
		Pose(b, IN + HOLD)
		b:EnableMouse(false)
		b:Show()
	end,
})
A.BannerPlace = place

-- Its size changed: what is up changes with it.
function A.ResizeBanner()
	if place.Moving() then
		Dress(banner, Goal(A.BY_ID.returns, 2))
		place.Put()
	elseif showing then
		Dress(banner, showing)
	end
end

---------------------------------------------------------------------------
-- telling it
---------------------------------------------------------------------------

-- The next to be told: after the third of a run, two or more are one.
local function Next()
	if run >= RUN and #queue > 1 then
		local n = #queue
		queue = {}
		return More(n)
	end
	return table.remove(queue, 1)
end

Flush = function()
	local db = A.Database()
	if not A.Active() or db.notification == "none" then
		queue, run = {}, 0
		return
	end
	if showing or place.Moving() then return end
	if #queue == 0 then
		run = 0
		return
	end
	if InCombatLockdown() and db.banner.holdCombat and not queue[1].example then
		Listen("PLAYER_REGEN_ENABLED", true)
		return
	end
	Sound()
	if db.notification == "chat" then
		while #queue > 0 do
			ns.addon:Print(Next().line)
			run = run + 1
		end
		run = 0
		return
	end
	local entry = Next()
	run = run + 1
	Show(entry)
end

local function Tell(entry)
	if A.Database().notification == "none" then return end
	queue[#queue + 1] = entry
	Soon()
end

function A.Announce(def, tier, from) Tell(Goal(def, tier, from)) end
function A.AnnounceRank(rank) Tell(Rank(rank)) end
function A.AnnounceWeek(kept, season) Tell(Week(kept, season)) end
function A.AnnounceSeal(season) Tell(Seal(season)) end

-- Show an example: three in a row, a rank among them, whether there is a fight or not.
function A.ShowExample()
	A.PutAwayBanner(true)
	for i = #queue, 1, -1 do
		if queue[i].example then table.remove(queue, i) end
	end
	local three = { Goal(A.BY_ID.returns, 2), Rank(math.min(#A.Ladder(0), A.Standing(A.State()).rank + 1)), Goal(A.BY_ID.thanks, 1) }
	for i = #three, 1, -1 do
		three[i].example = true
		table.insert(queue, 1, three[i])
	end
	run = 0
	Flush()
end

-- The module is switched off: nothing waits and nothing is left on screen.
function A.SilenceBanner()
	queue, run = {}, 0
	place.Stop()
	A.PutAwayBanner(true)
	Listen("PLAYER_REGEN_ENABLED", false)
	if banner then banner:Hide() end
end
