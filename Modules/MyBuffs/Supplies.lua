-- Manners -- the consumables button: your food, flasks, elixirs, scrolls and a
-- weapon's oils, stones and poisons on a small button of their own, with
-- "Put consumables on a button of their own" on (ownBuffs.apart). Asked for on
-- CurseForge: the prompt in plain sight, the consumables somewhere out of the
-- way. The prompt then never offers them (Queue.lua, OwnPick); this button
-- offers the first one due (ns.SupplyEntry), by the same rules as "Myself".
--
-- A secure button of its own (MannersSupplies), with its own key
-- (Bindings.xml) and its own place (db.supplies, dragged in the one move mode
-- the options' Move opens, Prompt/Move.lua, where it wears an outline and a name
-- like everything else that moves). Its macro is the prompt's own for the item (Prompt/Macro.lua,
-- ns.ItemMacro), armed out of combat only. Nothing of yours is used in a
-- fight, so the fight always takes it away: a secure state driver, as Hide the
-- prompt in combat uses (Prompt/Fight.lua, which says why a driver alone is
-- not enough), takes the macro off and only then hides it, in the restricted
-- environment, at the pull. The next repaint after the fight arms it afresh.
-- The button wears the socket of the prompt's look (Painted.Socket, Looks/
-- Painted.lua): the painting's frame round the icon's hole, the icon in it, and
-- round where the socket is round. Plain under Earlier art for a look that has
-- earlier art. One texture and a cached check (Wear), out of combat, no setting:
-- it follows the look.
-- A press writes what a press on the prompt writes for one of your own: the
-- retry block, the hand an oil goes on busy, the scroll last used (Core.lua,
-- NoteScrollPress). A right-click skips the item for the skip time.
-- Show the item's name under the consumables button (ownBuffs.apartName) hides
-- the caption; the placeholder keeps it.

local api = assert(MannersAPI, "Manners is required")
local ns = assert(api:ModuleContext("mybuffs"), "Manners module API is missing")
local L = ns.L
local Prompt = ns.Prompt
local lib = Prompt.lib
local InCombatLockdown = _G.InCombatLockdown

local Supplies = {}
ns.Supplies = Supplies

-- The key binding that presses the button (Bindings.xml), which the options
-- window sets from My own buffs.
Supplies.COMMAND = "CLICK MannersSupplies:LeftButton"

local STATE = "mannerssupplies"
local DRIVER = "[combat] fight; peace"
-- Shown while it is moved (the move mode), for dragging: a bag.
local PLACEHOLDER = "Interface\\Icons\\INV_Misc_Bag_08"
-- The icon's round mask, the one the painted looks use.
local ROUND_MASK = "Interface\\AddOns\\Manners\\Textures\\Painted\\Mask"

local button, icon, header, socket, mask
-- The item's name under the button.
local caption
-- The move mode's overlay on the button, and whether it is up.
local handle, joined = nil, false
local Mover, PromptMove = ns.Mover, ns.PromptMove
local DEFAULT_SPOT = { point = "BOTTOM", relPoint = "BOTTOM", x = -170, y = 300 }
-- The entry the macro is armed for, and the macro itself, written only when
-- it changes.
local current, armedMacro
-- Where it was last put, so it is placed again only when that changes.
local placedKey
-- What it wears: the look, Earlier art and the size it was last dressed for, so
-- the socket is cut again only when one of them changes.
local woreStyle, woreEarlier, woreSize, masked

-- Runs in the restricted environment: disarmed first, then hidden, so a
-- snippet stopped half way leaves a button that uses nothing.
local SNIPPET = [=[
	if newstate ~= "fight" then return end
	local button = self:GetFrameRef("supplies")
	if button then
		button:SetAttribute("type1", nil)
		button:SetAttribute("macrotext1", nil)
		button:SetAttribute("type", nil)
		button:SetAttribute("macrotext", nil)
		button:Hide(true)
	end
]=]

local function Profile()
	return ns.db and ns.db.profile
end

local function Disarm()
	current = nil
	if armedMacro ~= nil then
		button:SetAttribute("type1", nil)
		button:SetAttribute("macrotext1", nil)
		button:SetAttribute("type", nil)
		button:SetAttribute("macrotext", nil)
		armedMacro = nil
	end
end

local function Withdraw()
	Disarm()
	button:Hide()
end

local function Arm(entry)
	current = entry
	local macro = ns.ItemMacro(entry)
	-- Asked of the button too: a fight's snippet empties it behind our back.
	if macro == armedMacro and button:GetAttribute("macrotext1") == macro then return end
	button:SetAttribute("type1", "macro")
	button:SetAttribute("macrotext1", macro)
	button:SetAttribute("type", "macro")
	button:SetAttribute("macrotext", macro)
	armedMacro = macro
end

-- Attached to a side of the buff prompt (the move's place panel): hung on the prompt's own
-- spot (a plain frame, never a region), the side's place for a button this size.
local SIDES = { left = true, right = true, above = true, under = true }
local function AttachedAt(s)
	local side = SIDES[s.attach] and s.attach or nil
	if not side then return nil end
	local size = tonumber(s.size) or 48
	local ox, oy = PromptMove.AttachOffset(side, size, size)
	if not ox then return nil end
	return math.floor(ox + 0.5), math.floor(oy + 0.5)
end

local function Place(db)
	local s = db.supplies
	local ax, ay = AttachedAt(s)
	local key = table.concat({ tostring(s.point), tostring(s.relPoint), tostring(s.x), tostring(s.y), tostring(s.size),
		tostring(ax), tostring(ay) }, ":")
	if key == placedKey then return end
	placedKey = key
	button:ClearAllPoints()
	if ax then
		button:SetPoint("CENTER", PromptMove.Anchor(), "CENTER", ax, ay)
	else
		button:SetPoint(s.point or "BOTTOM", UIParent, s.relPoint or "BOTTOM", tonumber(s.x) or 0, tonumber(s.y) or 0)
	end
	button:SetSize(s.size, s.size)
	-- The move's outline has a size of its own (Reattach): changed with the move up, it follows.
	if joined and handle then handle:SetSize(s.size, s.size) end
	-- Its name grows with it past the usual size: a bigger button is for whoever
	-- could not read the small one.
	local k = math.max(1, (tonumber(s.size) or 48) / 48)
	caption:SetTextScale(k)
	caption:SetWidth(140 * k)
end

-- The socket of the prompt's look round the icon (Painted.Socket), the icon in
-- its hole and rounded where the socket is. The whole button stays the size the
-- player set; a look with no socket, or Earlier art, leaves the icon on all of it.
local function Wear(db)
	local p = db.prompt
	local style, earlier, size = p.style, p.classicArt == true, db.supplies.size
	if style == woreStyle and earlier == woreEarlier and size == woreSize then return end
	woreStyle, woreEarlier, woreSize = style, earlier, size
	local Looks = ns.Looks
	local look = Looks and style and Looks.list[style]
	local key = (look and look.fallback) or style
	if look and look.fallback then look = Looks.list[key] end
	local d = ns.PaintedData and key and ns.PaintedData[key]
	local Painted = Looks and Looks.Painted
	local round, fill = false, nil
	if d and Painted and Painted.Socket and (not earlier or (look and look.paintedOnly)) then
		local u0, u1, v0, v1, share, isRound = Painted.Socket(d)
		socket:SetTexture(d.left.file)
		socket:SetTexCoord(u0, u1, v0, v1)
		Looks.Colour(socket, 1, 1, 1)
		socket:Show()
		fill, round = share, isRound
	else
		socket:Hide()
	end
	icon:ClearAllPoints()
	if fill then
		local inset = size * (1 - fill) / 2
		icon:SetPoint("TOPLEFT", button, "TOPLEFT", inset, -inset)
		icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -inset, inset)
	else
		icon:SetAllPoints(button)
	end
	if round and mask then
		if not masked then icon:AddMaskTexture(mask); masked = true end
		mask:Show()
	elseif masked then
		icon:RemoveMaskTexture(mask); masked = nil; mask:Hide()
	end
end


-- The last press, until its cast ends: { name, key, spell, before, at, sent, guid }.
local pressed

-- The first matching send belongs to this press. A second use of the same oil
-- from another button may be refused while the first is still going on.
local function CastSent(guid, spellId)
	local p = pressed
	if p and not p.sent and ns.plain(spellId) == p.spell.ranks[1] then
		p.sent, p.guid = true, ns.plain(guid)
	end
end

-- How that cast ended (the player's own casts, Create). Cut short or turned down,
-- nothing was used: the press is taken back as the prompt's is (Clicks.lua,
-- ScrollCastStopped), and the item is back in two seconds, not after the retry time.
local function CastEnded(event, guid, spellId)
	local p = pressed
	if not p then return end
	guid = ns.plain(guid)
	local identified = p.guid ~= nil and guid ~= nil
	if identified then
		if p.guid ~= guid then return end
	elseif ns.plain(spellId) ~= p.spell.ranks[1] then
		return
	end
	-- Turned down while a cast is running: a second use of it, and the first goes on.
	-- The cast alone, not ns.CastReady: where the client gives no figure for the global
	-- cooldown it is counted from the send, and every refusal falls inside it.
	if not identified and event == "UNIT_SPELLCAST_FAILED" and type(_G.UnitCastingInfo) == "function"
		and ns.plain((_G.UnitCastingInfo("player"))) ~= nil then
		return
	end
	pressed = nil
	if _G.GetTime() - p.at > 20 then return end
	if event == "UNIT_SPELLCAST_SUCCEEDED" then
		ns.EndScrollPress(p.spell)
	else
		ns.CutRetry(p.name, p.key, 2)
		ns.UndoScrollPress(p.spell, p.before)
	end
end

-- A left press: what a press on the prompt writes for one of your own.
local function PreClick(_, mouse)
	if InCombatLockdown() or mouse ~= "LeftButton" or not current then return end
	local db = Profile()
	local now = _G.GetTime()
	local fresh = db and db.enabled == true and ns.ModuleActive("mybuffs")
		and db.prompt and db.prompt.locked == true and db.ownBuffs and db.ownBuffs.apart == true
		and not ns.SnoozeLeft(now) and ns.SupplyEntry(db, now) or nil
	if not fresh or not fresh.buff or not current.buff
		or fresh.name ~= current.name or fresh.buff.key ~= current.buff.key then
		Withdraw()
		return
	end
	-- Moving since the scan armed it (Core.lua, ns.StillCut), or a cast or the global
	-- cooldown running: nothing is used, and the next scan arms it again.
	if ns.StillCut(current, now) or not ns.CastReady() then
		Disarm()
		return
	end
	-- The same trinket can have moved to the other slot since the repaint.
	-- Rebuild before recording a press, while we can still change the button.
	Arm(fresh)
	ns.MarkAttempted(current.name, current.buff.key)
	pressed = { name = current.name, key = current.buff.key, spell = current.buff, at = now,
		before = ns.NoteScrollPress(current.buff) }
	ns.Trail("press", ("pressed: %s, from the consumables button"):format(tostring(current.buff.key)), current.name)
end

-- A right press: not now, for the skip time; the next due comes up.
local function OnClick(_, mouse)
	if mouse ~= "RightButton" or InCombatLockdown() or not current then return end
	ns.SkipOwn(current.name, current.buff.key, ns.OwnSkipSeconds())
	Supplies:Refresh()
end

local function OnEnter(self)
	local tip = _G.GameTooltip
	if not tip then return end
	tip:SetOwner(self, "ANCHOR_TOP")
	if current and not joined then
		tip:AddLine(L["Manners: consumables"], 1, 0.82, 0)
		tip:AddLine(ns.BuffName(current.buff) or "", 1, 1, 1)
		tip:AddLine(L["Left-click to use it, right-click to skip it for now."], 0.75, 0.75, 0.75, true)
	else
		tip:AddLine(L["Manners: consumables"], 1, 1, 1)
		tip:AddLine(L["Drag it to move it."], 0.75, 0.75, 0.75, true)
	end
	ns.AddSettingsLine(tip, "who.ownApart")
	tip:Show()
end

local function OnLeave()
	local tip = _G.GameTooltip
	if tip and tip:IsOwned(button) then tip:Hide() end
end

-- Made the first time it is wanted, out of combat.
function Supplies:Create()
	if button or InCombatLockdown() then return end
	button = CreateFrame("Button", "MannersSupplies", UIParent, "SecureActionButtonTemplate")
	button:SetFrameStrata("MEDIUM")
	button:SetClampedToScreen(true)
	button:RegisterForClicks("AnyDown")
	-- A key press is a down click: without this the client takes it as neither
	-- the action nor a release while ActionButtonUseKeyDown is off (Panel.lua).
	button:SetAttribute("pressAndHoldAction", true)
	socket = button:CreateTexture(nil, "BACKGROUND")
	socket:SetAllPoints(button)
	socket:Hide()
	icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetAllPoints(button)
	icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	if button.CreateMaskTexture and icon.AddMaskTexture then
		mask = button:CreateMaskTexture()
		mask:SetTexture(ROUND_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetAllPoints(icon)
		mask:Hide()
	end
	button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
	local hl = button:GetHighlightTexture()
	if hl then hl:SetAllPoints(icon) end
	-- On the frame, for the scenarios to read.
	button.socket, button.socketMask = socket, mask
	-- Only the left button uses the item: every other one is told to do
	-- nothing, the modifier-prefixed lookups too (Prompt/Macro.lua says why).
	for index = 2, 31 do
		if index <= 5 then button:SetAttribute("type" .. index, "none") end
		button:SetAttribute("*type" .. index, "none")
	end
	button:SetScript("PreClick", PreClick)
	button:HookScript("OnClick", OnClick)
	-- What it is, under it, so a lone square on the screen reads as Manners'.
	caption = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	caption:SetPoint("TOP", button, "BOTTOM", 0, -2)
	caption:SetWidth(140)
	caption:SetWordWrap(false)
	button.caption = caption
	-- The pull ends a move (the driver hides the button itself).
	local watch = CreateFrame("Frame")
	watch:RegisterEvent("PLAYER_REGEN_DISABLED")
	watch:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
	watch:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
	watch:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")
	watch:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
	watch:SetScript("OnEvent", function(_, event, _, a, b, c)
		if event == "PLAYER_REGEN_DISABLED" then Supplies:Pull()
		elseif event == "UNIT_SPELLCAST_SENT" then CastSent(b, c)
		else CastEnded(event, a, b) end
	end)
	button:SetScript("OnEnter", OnEnter)
	button:SetScript("OnLeave", OnLeave)
	button:HookScript("OnHide", OnLeave)
	button:Hide()
	if type(_G.RegisterStateDriver) == "function" then
		local ok, made = pcall(CreateFrame, "Frame", nil, UIParent, "SecureHandlerStateTemplate")
		if ok and type(made) == "table" and type(made.SetFrameRef) == "function" then
			made:SetFrameRef("supplies", button)
			made:SetAttribute("_onstate-" .. STATE, SNIPPET)
			_G.RegisterStateDriver(made, STATE, DRIVER)
			header = made
		end
	end
end

-- On every scan (Core.lua, TickBody), and at both ends of a fight. Out of
-- combat only: in one, the snippet has it, and nothing of yours is offered.
function Supplies:Refresh(now)
	local db = Profile()
	if not db or InCombatLockdown() then return end
	if not ns.ModuleActive("mybuffs") or not ns.ItemsApart(db) then
		if button then
			Withdraw()
		end
		return
	end
	if not button then self:Create() end
	if not button then return end
	-- The next pull is a change whatever the driver last read.
	if header and header:GetAttribute("state-" .. STATE) ~= "peace" then
		header:SetAttribute("state-" .. STATE, "peace")
	end
	Place(db)
	-- Before the unlocked branch: the drag placeholder wears the look too.
	Wear(db)
	-- Unlocked: with the move mode up, shown, holding nothing, to be dragged where it
	-- goes. Unlocked for the game's Edit Mode, or with Manners off, nothing drags it.
	if not db.prompt.locked then
		Disarm()
		if not joined then
			button:Hide()
			return
		end
		icon:SetTexture(PLACEHOLDER)
		caption:SetText(L["Manners: consumables"])
		caption:Show()
		button:Show()
		return
	end
	now = now or GetTime()
	local entry = db.enabled and not ns.SnoozeLeft(now) and ns.SupplyEntry(db, now) or nil
	if not entry then
		Withdraw()
		return
	end
	local before = current and current.buff and current.buff.key
	Arm(entry)
	icon:SetTexture(lib.EntryIcon(entry))
	caption:SetText(ns.BuffName(entry.buff) or "")
	caption:SetShown(db.ownBuffs.apartName ~= false)
	button:Show()
	-- Another item under a mouse at rest (a skip, a scan): the tooltip is about that one.
	local tip = _G.GameTooltip
	if before ~= entry.buff.key and tip and tip:IsOwned(button) then OnEnter(button) end
end

-- Whether a scan has anything to do here: the switch on, or a button made
-- before it went off, to be taken down.
function Supplies:Wanted()
	return ns.ModuleActive("mybuffs") and (button ~= nil or ns.ItemsApart(Profile()))
end

function Supplies:Suspend()
	Supplies.Stop()
	if not button then return end
	pressed = nil
	Withdraw()
end

-- In the one move mode (Prompt/Move.lua) ---------------------------------

local function Round(v) return math.floor(v + 0.5) end

-- The button's centre from the middle of the screen, in UIParent's units.
local function CentreNow()
	local x, y = button:GetCenter()
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	if type(x) ~= "number" or type(y) ~= "number" or type(sw) ~= "number" or type(sh) ~= "number" then return nil end
	local k, s, us = 1, button:GetEffectiveScale(), UIParent:GetEffectiveScale()
	if type(s) == "number" and type(us) == "number" and s > 0 and us > 0 then k = s / us end
	return x * k - sw / 2, y * k - sh / 2
end

local function Limit()
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	if type(sw) ~= "number" or type(sh) ~= "number" or sw <= 0 or sh <= 0 then return nil end
	return { -sw / 2, sw / 2, -sh / 2, sh / 2 }
end

-- The handle back over the button, once it sits where it was kept: with a size of its
-- own, since a drag clears its anchors, and one sized only by them is left 0 x 0.
local function Reattach()
	if not handle then return end
	handle:ClearAllPoints()
	handle:SetPoint("CENTER", button, "CENTER", 0, 0)
	handle:SetSize(button:GetWidth(), button:GetHeight())
end

local function Replace()
	placedKey = nil
	Supplies:Refresh()
	Reattach()
end

local SPEC = {}
function SPEC.name() return L["Manners: consumables"] end
function SPEC.where()
	local x, y = CentreNow()
	return x and { x, y } or nil
end
function SPEC.size() return button:GetWidth(), button:GetHeight() end
function SPEC.origin()
	local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
	if type(sw) ~= "number" or type(sh) ~= "number" then return nil end
	return sw / 2, sh / 2
end
function SPEC.canDrag() return Mover.IsOpen(PromptMove.host) and not InCombatLockdown() end
function SPEC.targets()
	local sw = UIParent:GetWidth()
	-- Beside the buff prompt it lines up with it, and sits in the slots that attach it.
	local box = PromptMove.Box()
	local boxes = box and { { box[1], box[2], box[3], box[4], L["the buff prompt"] } } or {}
	return boxes, Limit(), type(sw) == "number" and { 0, 0 } or nil
end
SPEC.id = "@supplies"
SPEC.promptBox = function() return PromptMove.Box() end
function SPEC.attachGet()
	local db = Profile()
	local side = db and db.supplies.attach
	return SIDES[side] and side or nil
end
function SPEC.attachSet(side)
	local db = Profile()
	if not db or InCombatLockdown() or (side ~= nil and not SIDES[side]) then return end
	local s = db.supplies
	if side == nil then
		-- Let go: where it sits becomes its own place.
		local x, y = CentreNow()
		s.attach = nil
		if x then s.point, s.relPoint, s.x, s.y = "CENTER", "CENTER", Round(x), Round(y) end
	else
		s.attach = side
	end
	Replace()
end
function SPEC.nudgeHit()
	local screen, W, H = Limit(), button:GetWidth(), button:GetHeight()
	return function(x, y)
		if screen and (x - W / 2 < screen[1] or x + W / 2 > screen[2] or y - H / 2 < screen[3] or y + H / 2 > screen[4]) then
			return false
		end
		return nil
	end
end
-- Kept from the middle of the screen, in whole points, out of a fight only.
function SPEC.save(x, y)
	local db = Profile()
	if not db or InCombatLockdown() or type(x) ~= "number" or type(y) ~= "number" then return false end
	local s = db.supplies
	s.point, s.relPoint, s.x, s.y = "CENTER", "CENTER", Round(x), Round(y)
	s.attach = nil
	Replace()
	return true
end
-- The button follows its handle while it is dragged.
function SPEC.follow(h)
	button:ClearAllPoints()
	button:SetPoint("CENTER", h, "CENTER", 0, 0)
end
function SPEC.restore() Replace() end
SPEC.backLabel = L["Reset position"]
SPEC.hint = L["From the middle of the screen, in points: right and up are positive."]
function SPEC.back() Supplies:ResetSpot() end

-- Whether the button is part of the move now.
function Supplies:Moving() return joined end

-- The move mode's overlay on the button, for tests.
function Supplies:Handle() return handle end

function Supplies.Start()
	if InCombatLockdown() or not ns.ModuleActive("mybuffs") then return end
	local db = Profile()
	if not (db and ns.ItemsApart(db)) then return end
	if not button then Supplies:Create() end
	if not button then return end
	joined = true
	OnLeave()
	Supplies:Refresh()
	if not handle then
		handle = CreateFrame("Frame", "MannersSuppliesMover", UIParent)
		handle:SetFrameStrata("TOOLTIP")
		handle:SetClampedToScreen(true)
		handle:SetMovable(true)
		Mover.Dress(handle, SPEC)
	end
	Reattach()
	handle:EnableMouse(true)
	handle:Show()
	handle.moverArt:Show()
	handle.moverArt.name:SetText(SPEC.name())
	Mover.Paint(handle)
end

function Supplies.Stop()
	joined = false
	if not handle then return end
	handle:EnableMouse(false)
	handle:Hide()
	handle.moverArt:Hide()
	Mover.Deselect(handle)
end

-- The place and what it is attached to are one step of undo with the rest of the move.
Mover.Track({
	get = function()
		local db = Profile()
		local s = db and db.supplies
		if type(s) ~= "table" then return {} end
		return { point = s.point, relPoint = s.relPoint, x = s.x, y = s.y, attach = s.attach }
	end,
	set = function(d)
		local db = Profile()
		if not db or InCombatLockdown() or type(db.supplies) ~= "table" then return end
		local s = db.supplies
		s.point, s.relPoint, s.x, s.y, s.attach = d.point, d.relPoint, d.x, d.y, d.attach
		if button then Replace() end
	end,
})

-- The prompt grew or shrank: a button attached to it is put again.
PromptMove.OnAnchored(function()
	local db = Profile()
	if button and db and db.supplies.attach then Replace() end
end)

PromptMove.RegisterProvider({
	module = "mybuffs",
	frames = function()
		local db = Profile()
		local why
		if not joined and not (db and ns.ItemsApart(db)) then
			why = L["Turn on %s, in %s."]:format(L["Put consumables on a button of their own"], L["My own buffs"])
		end
		return { { name = L["Consumables button"], on = joined, why = why, frame = function() return handle end } }
	end,
	attached = function()
		local db = Profile()
		local side = db and db.supplies.attach
		return SIDES[side] and { ["@supplies"] = side } or {}
	end,
	active = function() return joined end,
	start = Supplies.Start,
	stop = Supplies.Stop,
})

-- Back where it starts, under the prompt's left.
function Supplies:ResetSpot()
	local db = Profile()
	if not db or InCombatLockdown() then return end
	for k, v in pairs(DEFAULT_SPOT) do db.supplies[k] = v end
	db.supplies.attach = nil
	Replace()
end

-- A fight ends the move: the driver hides the button, and nothing is armed.
function Supplies:Pull()
	Supplies.Stop()
end

-- For tests and /manners selftest.
function Supplies:Button() return button end
function Supplies:Header() return header end
function Supplies:Current() return current end
