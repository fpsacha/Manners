-- Manners -- a fight card the game itself draws, where only the game knows of the need.
--
-- WHY. On WoW Forever and retail an addon may not read auras in a fight: the read throws
-- ("Auras cannot be accessed when secret while tainted"). So a buff to strip off your
-- target (Purge, Dispel Magic, Tranquilizing Shot, Shield Slam, Spellsteal) and an ailment
-- on you (Stoneform) are never known to Lua there, and their cards stayed dark.
--
-- WHAT IS DONE. The game's aura display (CureNeed.lua, MakeBox) shows the auras of one unit
-- that pass a filter, secrets and all. Its one slot is dressed as the whole lit card,
-- edge, the spell's icon and word, so the game's showing it IS the card lighting. Lua
-- judges everything else as ever (range, cooldown, mana, a living enemy) and puts the
-- wrap up only while all of that is met: state "game", its own card at alpha 0, the cover
-- down, the icon faint under the pointer, no ring and no sound. A plain read wins
-- wherever there is one (MomentsSense.lua, OrBox).
--
--   wrap   a plain frame of Lua's on the card's face, up while the rest of the need is
--          met. Down and up again on a new target: the box does not follow its token
--   box    the game's container: "target" and HELPFUL, or "player" and HARMFUL
--
-- The filters are Blizzard's own (AuraContainerUtil.DoesAuraPassCandidateFilters,
-- Blizzard_AuraContainerUtil.lua, `forever` branch, read 30 December 2026):
-- includeDispelTypes is looked up by the aura's dispelName, isStealable compared with its
-- flag, neither limited to friends as spell ids are. NOT SEEN IN THE GAME YET: that a box
-- draws an enemy's buffs, and whether an enrage's kind is "" or "Enrage" (both are asked).
-- A slow or a root has no such filter, so Escape Artist and Blessing of Freedom have none.
--
-- Made out of a fight, once a card. Refused, the card is dark there as before; refused while
-- the client hides auras, it is asked for again (CureNeed.lua, LastWord).

local ns = assert(MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local caps = ns.caps
local CureNeed = assert(ns.CureNeed, "CureNeed.lua loads first")
local InCombatLockdown = _G.InCombatLockdown

local NeedBox = {}
ns.NeedBox = NeedBox

-- Need -> whose auras, which, and whether by the kinds of the row.
local ASKS = {
	removable = { unit = "target", filter = "HELPFUL", kinds = true },
	stealable = { unit = "target", filter = "HELPFUL" },
	selfcleanse = { unit = "player", filter = "HARMFUL", kinds = true },
}
-- Need -> why the client would not make one, once that was its last word; and how often it
-- was asked in vain.
local refused, asked = {}, {}

local function NeedOf(row)
	for _, need in ipairs(row.needs or {}) do
		if ASKS[need] then return need end
	end
end

local function Make(slot, ask)
	local wrap = CreateFrame("Frame", nil, slot.face)
	wrap:Hide()
	wrap:SetAllPoints(slot.face)
	wrap:SetFrameLevel(slot.mark:GetFrameLevel() + 1)
	local made = { wrap = wrap, up = false }
	local pass = { isStealable = true }
	if ask.kinds then
		pass = { includeDispelTypes = {} }
		for kind in pairs(slot.row.kinds or {}) do pass.includeDispelTypes[kind] = true end
	end
	made.box = CureNeed.MakeBox(wrap, ask.unit, ask.filter, pass, function(frame, box)
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
		frame:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
		-- The card's own button takes the click and the pointer.
		if type(frame.EnableMouse) == "function" then frame:EnableMouse(false) end
		-- The spell's icon, not the aura's: the game is given no texture to fill.
		made.art = ns.MomentCard.Art(frame)
		made.word = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
		made.word:SetWordWrap(false)
	end)
	return made
end

-- The card's box, made the first time it is armed on a client that hides auras.
function NeedBox.Attach(slot)
	local need = NeedOf(slot.row)
	slot.boxed = false
	if not need or caps.secretRestrictions ~= true then return end
	if not slot.box and not refused[need] and not CureNeed.Waits() and not InCombatLockdown() then
		local ok, made = pcall(Make, slot, ASKS[need])
		if ok then
			slot.box = made
		else
			asked[need] = (asked[need] or 0) + 1
			if CureNeed.LastWord(asked[need]) then refused[need] = tostring(made) end
		end
	end
	slot.boxed = slot.box ~= nil
end

-- Whether the card of `row` is one the game can show where its need is hidden.
function NeedBox.Would(row)
	local need = NeedOf(row)
	return need ~= nil and caps.secretRestrictions == true and refused[need] == nil
end

-- Up while everything Lua can read is met. A plain frame: allowed in a fight.
function NeedBox.Show(slot, on)
	local made = slot.box
	if made and made.up ~= on then
		made.up = on
		made.wrap:SetShown(on)
	end
end

-- The game's card as Lua's own is dressed: frame, size, icon and word. Out of a fight
-- only; false where the client would not have it now, to be asked again.
function NeedBox.Fit(slot, key, size, side)
	local made = slot.box
	if not (made and slot.boxed) or InCombatLockdown() then return true end
	return (pcall(function()
		local Card = ns.MomentCard
		local art, word = made.art, made.word
		Card.Picture(art, key, size)
		art.icon:SetTexture(slot.iconFile)
		word:SetShown(side ~= nil)
		if not side then return end
		Card.HangWord(word, art.owner, side)
		word:SetFont(slot.word:GetFont())
		word:SetWidth(slot.wordRoom or Card.WordRoom(size))
		word:SetText(Card.Word(slot))
	end))
end

-- For /manners debug; nil for a card with nothing hidden to show.
function NeedBox.Words(slot)
	local need = NeedOf(slot.row)
	if not need or caps.secretRestrictions ~= true then return nil end
	if slot.boxed then return "where the auras are hidden the game's own display draws the card" end
	return "dark where the auras are hidden (the game's own display was refused: " .. tostring(refused[need] or "no reason given") .. ")"
end
