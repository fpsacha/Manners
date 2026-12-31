-- Manners -- options window: faces, and the living character. A face is the client's portrait of
-- somebody while a unit is them, else the game's own portrait for their race and sex, else their
-- class's icon, round. The figure is the player's own character in 3D, as the client draws it,
-- standing before the cloth; where it cannot be loaded, its portrait in a ring.
--
-- Plain frames all: nothing here is secure, and the one event a figure hears is that the
-- character looks different now (a shape, a mount).

local _, ns = ...
local W = ns.WindowWidgets

---------------------------------------------------------------------------
-- faces
---------------------------------------------------------------------------

local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local PORTRAIT = "Interface\\CharacterFrame\\TemporaryPortrait-"
local CLASSES = "Interface\\GLUES\\CHARACTERCREATE\\UI-CharacterCreate-Classes"
-- The races whose portraits every one of the five clients has, by the client's own word for them.
local DRAWN = { Human = true, Dwarf = true, NightElf = true, Gnome = true, Orc = true, Scourge = true, Tauren = true, Troll = true }
local RING, DARK = { 0.784, 0.620, 0.439, 0.75 }, { 0.090, 0.043, 0.059, 1 }

-- `who`: { name, class, race, sex, unit } or "player".
local function Draw(t, who)
	t:SetTexCoord(0, 1, 0, 1)
	local unit = who == "player" and who or who.unit or who.name and ns.UnitFor and ns.UnitFor(who.name)
	if unit and type(SetPortraitTexture) == "function" then
		SetPortraitTexture(t, unit)
		return "unit"
	end
	if DRAWN[who.race] and (who.sex == 2 or who.sex == 3) then
		t:SetTexture(PORTRAIT .. (who.sex == 3 and "Female-" or "Male-") .. who.race)
		return "race"
	end
	local at = _G.CLASS_ICON_TCOORDS and _G.CLASS_ICON_TCOORDS[who.class]
	if at then
		t:SetTexture(CLASSES)
		t:SetTexCoord(at[1], at[2], at[3], at[4])
		return "class"
	end
	t:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
	t:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	return "none"
end

-- A round face in a ring.
function W.Face(parent)
	local f = CreateFrame("Frame", nil, parent)
	f:EnableMouse(false)
	f.ring, f.dark = f:CreateTexture(nil, "BORDER", nil, 0), f:CreateTexture(nil, "BORDER", nil, 1)
	f.ring:SetPoint("CENTER", f, "CENTER", 0, 0)
	f.dark:SetPoint("CENTER", f, "CENTER", 0, 0)
	f.pic = f:CreateTexture(nil, "ARTWORK")
	f.pic:SetPoint("CENTER", f, "CENTER", 0, 0)
	local mask = f.CreateMaskTexture and f:CreateMaskTexture()
	if mask then
		mask:SetTexture(ROUND)
		mask:SetAllPoints(f)
		f.pic:AddMaskTexture(mask)
	end
	-- A square icon stands whole inside the ring, a face fills it.
	function f:Fit()
		local whole = self.from == "class" or self.from == "none"
		local side = (self.size or 1) * (whole and 0.76 or 1)
		self.pic:SetSize(side, side)
	end
	function f:Lay(size)
		self:SetSize(size, size)
		self.ring:SetSize(size + 6, size + 6)
		W.SetDisc(self.ring, size + 6)
		W.Colour(self.ring, RING)
		self.size = size
		self:Fit()
		self.dark:SetSize(size + 3, size + 3)
		W.SetDisc(self.dark, size + 3)
		W.Colour(self.dark, DARK)
	end
	-- Answers what it was drawn from: "unit", "race", "class" or "none".
	function f:Show_(who)
		self.from = Draw(self.pic, who)
		self:Fit()
		return self.from
	end
	return f
end

---------------------------------------------------------------------------
-- the figure
---------------------------------------------------------------------------

-- How near the camera stands, and how far the character is turned, by race and sex as UnitRace
-- and UnitSex give them ("Orc3" an orc woman); the first for all others.
local CAMERA = { usual = { zoom = 0.35, turn = 0.25 } }
-- And with its back to us, whole, on the small screen of the Fight page.
local BEHIND = { zoom = 0, turn = math.pi }
-- Numbers of the game's AnimationData: standing, and the bow (Emotes ONESHOT_BOW, AnimID 66, in
-- wago.tools' tables of Forever 1.60.1.71619, Classic Era 1.15.9.71313, Burning Crusade
-- 2.5.6.71321, Mists 5.5.4.71317 and retail 12.1.7.71586, read 31 December 2026).
local STAND, BOW = 0, 66
-- How long the client is given to load it before the portrait stands there.
local PATIENCE = 1
local PORTRAIT_SIZE = 170

-- A call a client may not have.
local function Tell(model, method, ...)
	if type(model[method]) == "function" then return model[method](model, ...) end
end

local Figure = {}

local function Camera()
	local race = type(UnitRace) == "function" and ns.plain(select(2, UnitRace("player"))) or ""
	local sex = type(UnitSex) == "function" and ns.plain(UnitSex("player")) or ""
	return CAMERA[tostring(race) .. tostring(sex)] or CAMERA.usual
end

local function Loaded(f, on)
	f.loaded = on
	f.portrait:SetShown(not on and f.gaveUp == true and not f.shade)
	if f.shade then f.shade:SetShown(not on) end
	if f.model then f.model:SetAlpha(on and 1 or 0) end
end

-- The character as it looks now; the portrait where nothing has come of it after a second.
local function Load(f)
	f.gaveUp = f.model == nil
	Loaded(f, false)
	if not f.model then return f.portrait:Show_("player") end
	f.asked = (f.asked or 0) + 1
	local asked = f.asked
	Tell(f.model, "SetUnit", "player")
	C_Timer.After(PATIENCE, function()
		if asked ~= f.asked or f.loaded or not f.standing then return end
		f.gaveUp = true
		f.portrait:Show_("player")
		Loaded(f, false)
	end)
end

-- Shown, and looked at again; and put away, with nothing of it kept. Asked for by whoever
-- shows it: a frame hears no OnShow of its parents' on every way there.
function Figure:Stand()
	if self.standing then return end
	self.standing = true
	self:Show()
	self:RegisterUnitEvent("UNIT_MODEL_CHANGED", "player")
	Load(self)
end

function Figure:Rest()
	if not self.standing then return end
	self.standing, self.bowing = false, nil
	self.asked = (self.asked or 0) + 1
	self:UnregisterAllEvents()
	if self.model then Tell(self.model, "ClearModel") end
	Loaded(self, false)
	self:Hide()
end

function Figure:Bow()
	local model = self.model
	if not (model and self.loaded) then
		-- As soon as there is somebody to bow.
		self.bowing = model ~= nil
		return false
	end
	self.bowing = nil
	if W.Calm() or Tell(model, "HasAnimation", BOW) ~= true then return false end
	Tell(model, "SetAnimation", BOW)
	return true
end

function Figure:Lay(w, h)
	self:SetSize(w, h)
	local size = math.min(PORTRAIT_SIZE, h - 24, w - 24)
	self.portrait:Lay(size)
	-- Half as wide as it is high, on its feet.
	if self.shade then self.shade:SetSize(h / 2, h) end
end

-- `W.Figure(parent)`: a frame to size with Lay, that stands from Stand to Rest. `behind`: seen
-- from behind, whole; a dark figure stands in its place until the client has drawn it.
function W.Figure(parent, behind)
	local f = CreateFrame("Frame", nil, parent)
	for name, method in pairs(Figure) do f[name] = method end
	f:EnableMouse(false)
	f.portrait = W.Face(f)
	f.portrait:SetPoint("CENTER", f, "CENTER", 0, 0)
	f.portrait:Hide()
	if behind then
		f.shade = W.Picture(f, "ARTWORK", 0, "Figure")
		f.shade:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
	end
	local ok, model = pcall(CreateFrame, "PlayerModel", nil, f)
	if ok and model and type(model.SetUnit) == "function" then
		f.model = model
		model:SetAllPoints(f)
		model:EnableMouse(false)
		-- Refused where a client knows no such script: the portrait's second then settles it.
		pcall(model.SetScript, model, "OnModelLoaded", function()
			if not f.standing then return end
			-- The camera is the loaded model's.
			local at = behind and BEHIND or Camera()
			Tell(model, "SetPortraitZoom", at.zoom)
			Tell(model, "SetRotation", at.turn)
			Loaded(f, true)
			if f.bowing then f:Bow() end
		end)
		pcall(model.SetScript, model, "OnAnimFinished", function() Tell(model, "SetAnimation", STAND) end)
	end
	f:SetScript("OnEvent", function(self) ns.Guard("options figure", Load, self) end)
	f:Hide()
	return f
end
