-- Manners: Combat -- reactive Fire Ward and Frost Ward buttons.

local ns = assert(MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local L = ns.L
local plain = ns.plain
local Layout = assert(ns.CombatLayout, "Manners Combat layout API is missing")
local InCombatLockdown = _G.InCombatLockdown

local Wards = {}
ns.ReactiveWards = Wards

local FIRE, FROST = 4, 16
local STATE = "mannersreactivewards"
local DRIVER = "[combat] fight; peace"
local FALLBACK = "Interface\\Icons\\Spell_Fire_SealOfFire"
local FIGHT_EVENTS = { "UNIT_COMBAT", "UNIT_AURA", "UNIT_SPELLCAST_SUCCEEDED", "PLAYER_DEAD" }
local ROWS = {
	fire = {
		key = "fire", school = FIRE,
		ranks = { 27128, 10225, 10223, 8458, 8457, 543 },
		icon = "Interface\\Icons\\Spell_Fire_SealOfFire", word = L["Fire hits"],
	},
	frost = {
		key = "frost", school = FROST,
		ranks = { 32796, 28609, 10177, 8462, 8461, 6143 },
		icon = "Interface\\Icons\\Spell_Frost_FrostWard", word = L["Frost hits"],
	},
}
local ORDER = { ROWS.fire, ROWS.frost }
-- What Bindings.xml declares: the button CreateSlot names for each row, named
-- in Key Bindings by the spell's own name in the client's language.
do
	local spellName = _G.C_Spell and _G.C_Spell.GetSpellName
	for _, row in ipairs(ORDER) do
		-- Once, at load: a throw here would stop the whole file, so it is guarded.
		local ok, name = false, nil
		if type(spellName) == "function" then ok, name = pcall(spellName, row.ranks[#row.ranks]) end
		if not ok then name = nil end
		if type(name) ~= "string" or name == "" then name = row.key == "fire" and "Fire Ward" or "Frost Ward" end
		local button = "Manners" .. row.key:gsub("^%l", string.upper) .. "Ward"
		_G["BINDING_NAME_CLICK " .. button .. ":LeftButton"] = L["%s in a fight"]:format(name)
	end
end
local RANK = {}
for _, row in ipairs(ORDER) do
	for _, id in ipairs(row.ranks) do RANK[id] = row end
end

local slots, header = {}, nil
local fightOn, active, frame, settledOn = false, nil, nil, nil
-- The ward the last hit asked for while your own cast or the global cooldown still
-- held a press back, when that hit was, and when to check it again.
local due, dueAt, looking = nil, 0, nil
-- How long such a hit is worth: about the longest cast, never a cooldown, and never a
-- chain of casts one after another.
local DUE_SECONDS = 6
local dirty = true
-- Whether the frame hears the spell book change (Refresh): what was learned from it then
-- stands, a class with no ward's nothing included, and no scan asks the client again.
local hearing = false

local function Profile()
	return ns.db and ns.db.profile
end

local function Enabled(db)
	db = db or Profile()
	return ns.ModuleActive and ns.ModuleActive("combat") == true
		and db ~= nil and db.enabled == true and db.prompt
		and db.prompt.reactiveWards == true
end

local function Supported()
	return ns.caps and ns.caps.secretRestrictions ~= true
end

function Wards.Supported() return Supported() end

function Wards.Learn()
	for _, row in ipairs(ORDER) do
		row.id, row.name = nil, nil
		for _, id in ipairs(row.ranks) do
			if ns.SpellKnown(id) == true then
				row.id = id
				row.name = ns.SpellNameFor(id)
				break
			end
		end
	end
	dirty = true
end

function Wards.Known(row)
	row = type(row) == "string" and ROWS[row] or row
	return row and row.id ~= nil and type(row.name) == "string" and row.name ~= ""
end

-- The icon for the options switch: the ward this character knows, fire first.
function Wards.Icon()
	if Wards.Known(ROWS.fire) then return ROWS.fire.icon end
	if Wards.Known(ROWS.frost) then return ROWS.frost.icon end
	return nil
end

function Wards.Knows()
	if not hearing and ROWS.fire.id == nil and ROWS.frost.id == nil then Wards.Learn() end
	return Wards.Known(ROWS.fire) or Wards.Known(ROWS.frost)
end

-- Whether a press would cast it now, and, where only time is in the way, how long.
local function Usable(row)
	if not Wards.Known(row) then return false end
	local check = C_Spell and C_Spell.IsSpellUsable
	if type(check) ~= "function" then check = _G.IsUsableSpell end
	local usable, noMana = ns.safecall(check, row.id)
	if usable ~= true or noMana == true then return false end
	if not ns.CastReady then return false end
	local ready, left = ns.CastReady(row.id)
	return ready == true, left
end

function Wards.Applies(db)
	return Enabled(db) and Supported() and Wards.Knows()
end

local function SchoolHas(mask, school)
	return mask >= school and mask % (school * 2) >= school
end

-- The game's word for a hit is "WOUND" (Blizzard_FrameXML's CombatFeedback.lua,
-- Classic Era and Burning Crusade, read 21 December 2026), as the ward cards
-- read it (MomentsSense.lua, Sense.Hit). Up to 1.16.3 this waited for "DAMAGE",
-- which no client sends, and the button never lit.
local function DamageSchool(unit, action, amount, school)
	if plain(unit) ~= "player" or plain(action) ~= "WOUND" then return nil end
	local hit, mask = plain(amount), plain(school)
	if type(hit) ~= "number" or hit <= 0 or type(mask) ~= "number" or mask <= 0 then return nil end
	local fire, frost = SchoolHas(mask, FIRE), SchoolHas(mask, FROST)
	if fire == frost then return nil end
	return fire and "fire" or "frost"
end

local function WardAura()
	local auras = _G.C_UnitAuras
	local read = type(auras) == "table" and auras.GetAuraDataByIndex or nil
	if type(read) ~= "function" then return false end
	for index = 1, 40 do
		local aura = read("player", index, "HELPFUL")
		if type(aura) ~= "table" then break end
		local id = plain(aura.spellId)
		if type(id) == "number" and RANK[id] then return true end
	end
	return false
end

local function Show(row, on)
	local slot = slots[row.key]
	if not slot or not slot.button then return end
	slot.visible = on == true
	slot.button:SetAlpha(slot.visible and 1 or 0)
	Layout.Say(slot.look, slot.visible and row.word or "")
	slot.cover:SetShown(fightOn and not slot.visible)
	if not slot.visible then Layout.HideTip(slot.button) end
end

local function Hush()
	active, due = nil, nil
	for _, row in ipairs(ORDER) do Show(row, false) end
end

-- A hit of this ward's school: the button up, at once where a press would cast it, or
-- as soon as your own cast and the global cooldown are over (a mage is nearly always
-- in one of the two). One already up for it stays up meanwhile.
local function Judge(key, at)
	local row = ROWS[key]
	local worth = DUE_SECONDS - (GetTime() - at)
	if not fightOn or not Wards.Applies() or WardAura() then return Hush() end
	if plain(UnitIsDeadOrGhost("player")) == true then return Hush() end
	-- A late timer may find the spell ready long after this hit expired.
	if worth < 0 then due = nil return end
	local ready, left = Usable(row)
	if ready then
		if active ~= key then Hush() end
		active, due = key, nil
		return Show(row, true)
	end
	-- One already up goes down for a cooldown, not for being an old hit's.
	if active ~= key or type(left) ~= "number" or left > DUE_SECONDS then Hush() end
	due = nil
	if type(left) ~= "number" or left > worth then return end
	due, dueAt = key, at
	local timer = _G.C_Timer
	if type(timer) ~= "table" or type(timer.After) ~= "function" then return end
	-- A shorter cast can replace the previous one. Keep the earliest check
	-- and let a superseded callback go by without judging the new hit.
	local wake = GetTime() + left + 0.05
	if looking and looking <= wake then return end
	looking = wake
	timer.After(left + 0.05, function()
		if looking ~= wake then return end
		looking = nil
		if due then ns.Guard("reactive wards", Judge, due, dueAt) end
	end)
end

local function Disarm()
	for _, row in ipairs(ORDER) do
		local slot = slots[row.key]
		local button = slot and slot.button
		if button and not InCombatLockdown() then
			button:SetAttribute("type1", nil)
			button:SetAttribute("macrotext1", nil)
			button:SetAttribute("type", nil)
			button:SetAttribute("macrotext", nil)
		end
	end
end

local function DisarmRow(row)
	local slot = slots[row.key]
	local button = slot and slot.button
	if button and not InCombatLockdown() then
		button:SetAttribute("type1", nil)
		button:SetAttribute("macrotext1", nil)
		button:SetAttribute("type", nil)
		button:SetAttribute("macrotext", nil)
	end
end

local function Arm(row)
	local slot = slots[row.key]
	if not (slot and slot.button) then return end
	if not Wards.Known(row) then
		DisarmRow(row)
		return
	end
	local macro = "/cast " .. row.name
	slot.button:SetAttribute("type1", "macro")
	slot.button:SetAttribute("macrotext1", macro)
	slot.button:SetAttribute("type", "macro")
	slot.button:SetAttribute("macrotext", macro)
end

local function PreClick(row, mouse)
	-- Both bindings survive losing a spell or turning off the buttons.
	if mouse ~= "LeftButton" or not Wards.Known(row)
		or slots[row.key].button:GetAttribute("type1") ~= "macro" then return end
	local pending = ns.pendingClick
	if pending and ns.ExpirePendingClick then ns.ExpirePendingClick(pending, L["you cast a ward instead"]) end
	Hush()
	ns.Trail("press", "pressed: " .. row.name)
end

local function OnEnter(slot, self)
	if not slot.visible then return end
	local tip = _G.GameTooltip
	if not tip then return end
	tip:SetOwner(self, "ANCHOR_TOP")
	if type(tip.SetSpellByID) == "function" then tip:SetSpellByID(slot.row.id) end
	tip:AddLine(L["Manners: a left click here casts this ward."], 0.75, 0.75, 0.75, true)
	ns.AddSettingsLine(tip, "appearance.reactiveWards")
	tip:Show()
end

local SNIPPET = [=[
	local fire = self:GetFrameRef("fireward")
	local frost = self:GetFrameRef("frostward")
	local on = newstate == "fight" and self:GetAttribute("manners-on")
	if fire then
		if on then fire:Show(true) else fire:Hide(true) end
	end
	if frost then
		if on then frost:Show(true) else frost:Hide(true) end
	end
]=]

local function CreateSlot(row, relative)
	local old = slots[row.key]
	if old then return old end
	local button = CreateFrame("Button", "Manners" .. row.key:gsub("^%l", string.upper) .. "Ward",
		UIParent, "SecureActionButtonTemplate")
	button:SetFrameStrata("MEDIUM")
	button:SetClampedToScreen(false)
	button:RegisterForClicks("AnyDown")
	button:SetAttribute("pressAndHoldAction", true)
	button:SetAlpha(0)
	button:EnableMouse(true)
	local look = Layout.Face(button)
	look.icon:SetTexture(row.icon or FALLBACK)
	local cover = CreateFrame("Frame", nil, button)
	cover:SetAllPoints(button)
	cover:SetFrameLevel(button:GetFrameLevel() + 10)
	cover:EnableMouse(true)
	cover:Hide()
	button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	for index = 2, 31 do
		if index <= 5 then button:SetAttribute("type" .. index, "none") end
		button:SetAttribute("*type" .. index, "none")
	end
	local slot = { row = row, button = button, look = look, cover = cover, visible = false }
	slots[row.key] = slot
	button:SetScript("PreClick", function(_, mouse) PreClick(row, mouse) end)
	button:SetScript("OnEnter", function(self) OnEnter(slot, self) end)
	button:SetScript("OnLeave", Layout.HideTip)
	button:Hide()
	return slot
end

local function EventFrame()
	if frame then return frame end
	frame = CreateFrame("Frame")
	frame:SetScript("OnEvent", function(_, event, unit, action, flag, amount, school)
		if event == "UNIT_COMBAT" and plain(unit) ~= "player" then return end
		if event == "UNIT_AURA" and plain(unit) ~= "player" then return end
		if event == "UNIT_SPELLCAST_SUCCEEDED" and plain(unit) ~= "player" then return end
		ns.Guard("reactive wards", function()
			if event == "PLAYER_REGEN_DISABLED" then
				fightOn = true
				Hush()
				for _, watched in ipairs(FIGHT_EVENTS) do frame:RegisterEvent(watched) end
				if WardAura() then Hush() end
			elseif event == "PLAYER_DEAD" then
				Hush()
			elseif event == "UNIT_COMBAT" then
				local key = DamageSchool(unit, action, amount, school)
				if key and fightOn then Judge(key, GetTime()) end
			elseif event == "UNIT_AURA" then
				if WardAura() then Hush() end
			elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
				local id = plain(flag)
				if (active or due) and type(id) == "number" and RANK[id] then Hush() end
			elseif event == "SPELLS_CHANGED" then
				if not InCombatLockdown() then
					Wards.Learn()
					Wards:Refresh()
				else
					-- Refresh must read the book again before it re-arms.
					dirty, settledOn = true, false
				end
			end
		end)
	end)
	Wards.frame = frame
	return frame
end

function Wards:Create()
	if slots.fire or InCombatLockdown() then return end
	local fire = CreateSlot(ROWS.fire)
	local frost = CreateSlot(ROWS.frost)
	if type(_G.RegisterStateDriver) == "function" then
		local ok, made = pcall(CreateFrame, "Frame", nil, UIParent, "SecureHandlerStateTemplate")
		if ok and type(made) == "table" and type(made.SetFrameRef) == "function" then
			made:SetFrameRef("fireward", fire.button)
			made:SetFrameRef("frostward", frost.button)
			made:SetAttribute("manners-on", false)
			made:SetAttribute("_onstate-" .. STATE, SNIPPET)
			_G.RegisterStateDriver(made, STATE, DRIVER)
			header = made
		end
	end
end

function Wards:Refresh()
	if InCombatLockdown() then return end
	local db = Profile()
	if not db then return end
	local wanted = Enabled(db)
	-- Switched on: the spellbook was not listened to while it was off.
	if wanted and Supported() and settledOn ~= true then Wards.Learn() end
	local eventFrame = wanted and Supported() and EventFrame() or frame
	if eventFrame then
		eventFrame:RegisterEvent("SPELLS_CHANGED")
		eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
		hearing = wanted and Supported()
		if not hearing then
			eventFrame:UnregisterAllEvents()
		end
	end
	if not Wards.Applies(db) then
		Disarm()
		Hush()
		local was = settledOn
		fightOn, settledOn = false, false
		if header then header:SetAttribute("manners-on", false) end
		for _, row in ipairs(ORDER) do
			local slot = slots[row.key]
			if slot and slot.button:IsShown() then slot.button:Hide() end
		end
		dirty = false
		if was then Layout.Put() end
		return
	end
	Wards:Create()
	for _, row in ipairs(ORDER) do
		Arm(row)
		Show(row, false)
	end
	Layout.Put()
	Hush()
	if header then
		header:SetAttribute("manners-on", true)
		header:SetAttribute("state-" .. STATE, "peace")
	end
	for _, row in ipairs(ORDER) do
		local slot = slots[row.key]
		if slot and slot.button:IsShown() then slot.button:Hide() end
	end
	settledOn, dirty, fightOn = true, false, false
end

function Wards:Wanted()
	local db = Profile()
	if not db or InCombatLockdown() then return false end
	local on = Wards.Applies(db) and true or false
	return dirty or on ~= settledOn
end

function Wards:Release()
	fightOn = false
	if frame then
		for _, event in ipairs(FIGHT_EVENTS) do frame:UnregisterEvent(event) end
	end
	Hush()
	if not Wards.Applies(Profile()) then
		if frame then
			frame:UnregisterEvent("SPELLS_CHANGED")
			frame:UnregisterEvent("PLAYER_REGEN_DISABLED")
			hearing = false
		end
		Disarm()
		for _, row in ipairs(ORDER) do
			local slot = slots[row.key]
			if slot then slot.cover:SetShown(InCombatLockdown()) end
		end
		settledOn, dirty = false, true
		return
	end
	dirty = true
	self:Refresh()
end

function Wards:Button(key) local slot = slots[key or "fire"] return slot and slot.button end
function Wards:Look(key)
	local slot = slots[key or "fire"]
	return slot and { alpha = slot.button:GetAlpha(), word = slot.look.word:GetText(),
		cover = slot.cover, visible = slot.visible }
end

-- Two of the fight cards, the frost one beside the fire one until the player moves it.
for _, row in ipairs(ORDER) do
	Layout.AddCard({ key = "@" .. row.key .. "ward", rank = 4, beside = row.key == "frost" and "@fireward" or nil,
		applies = function() return Wards.Applies() and Wards.Known(row) end,
		button = function() return Wards:Button(row.key) end,
		face = function() return row.icon, row.name, row.word end,
		words = function() return { row.word } end,
		dress = function(frame, size, side, text) Layout.Dress(slots[row.key].look, frame, size, side, text) end,
		level = function(n)
			slots[row.key].button:SetFrameLevel(n)
			slots[row.key].cover:SetFrameLevel(n + 10)
		end,
	})
end
