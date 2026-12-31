-- Manners -- your own buff on its fight card, shown by the game itself.
--
-- WHY (GitHub issue 164). On WoW Forever and retail the game keeps your auras from an
-- addon in a fight, and with them the whole event that says one is gone. A card for Inner
-- Fire or Touch of Weakness could only go by the buff's own clock (MomentsSense.lua,
-- Sense.owngone): one used up, dispelled or clicked off lit nothing until the fight was over.
--
-- WHAT IS DONE. The card is lit for the whole fight, and the game lays a calm tile over it
-- while the buff is up: the buff's icon and the card's frame, dim and grey, as big as the
-- whole card (whose word is written on it, not under it, to be covered too). The buff goes, the game takes the tile away, and the lit card under it is bare.
-- Lua never knows which of the two is on the screen, so the ring, the sound and the
-- cover are for a card its own record says is gone or is not (Sense.owngone still keeps it).
--
-- The tile is a slot of the game's aura display (CureNeed.lua, MakeBox), on you, for
-- helpful auras of the family's own ranks (includeSpellIDs). The game always lets an addon
-- name a helpful aura on yourself: AuraContainerUtil.CanApplyIdentityCandidateFilters,
-- Blizzard_AuraContainerUtil.lua, `forever` branch, read 30 December 2026.
-- C_UnitAuras.GetUnitAuraInstanceIDs is refused to an addon in a fight there: not for this.
--
-- A DEFENCE of yours that may still be on you when it can be cast again (Mana Shield:
-- row.tile, from the spell tables) has the same tile, hung on the card's painted part
-- (slot.inner), so it comes and goes with it: health low with the shield up is the calm
-- tile, with the shield broken the bare lit card. NOT SEEN IN THE GAME YET: that the tile
-- draws under a frame whose alpha is a hidden value. Refused, the half minute after your
-- own cast answers (Sense.missingown).
--
--   holder  a plain frame on the card's face, over everything Lua draws there, so it comes
--           and goes with the card. Down while the cards are shown out of a fight
--   box     the game's container, one slot, whose frame has the picture (Card.Art)
--
-- Made out of a fight, once a card. Where the client refuses it (or has no such frame)
-- the card keeps its record: /manners debug says which. It costs nothing out of a fight:
-- the container listens only while the button is on the screen.

local ns = assert(MannersAPI and MannersAPI:ModuleContext("combat"), "Manners module API is missing")
local caps = ns.caps
local CureNeed = assert(ns.CureNeed, "CureNeed.lua loads first")
local InCombatLockdown = _G.InCombatLockdown

local OwnTile = {}
ns.OwnTile = OwnTile

-- How the calm picture is drawn: no colour, and this much of its light.
local DIM = 0.5
-- Why the client would not make one, once that was its last word (CureNeed.lua, LastWord);
-- and how often it was asked in vain.
local refused
local asked = 0

local function Make(slot, ranks)
	local holder = CreateFrame("Frame", nil, slot.row.own and slot.face or slot.inner)
	holder:SetAllPoints(slot.face)
	holder:SetFrameLevel(slot.mark:GetFrameLevel() + 1)
	local tile = { holder = holder }
	local ids = {}
	for _, id in ipairs(ranks) do ids[id] = true end
	tile.box = CureNeed.MakeBox(holder, "player", "HELPFUL", { includeSpellIDs = ids }, function(frame, box)
		frame:ClearAllPoints()
		frame:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
		frame:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
		-- The card's own button takes the click and the pointer.
		if type(frame.EnableMouse) == "function" then frame:EnableMouse(false) end
		local art = ns.MomentCard.Art(frame)
		art.gold:SetAlpha(0)
		for _, region in ipairs({ art.icon, art.shot }) do
			region:SetDesaturated(true)
			region:SetVertexColor(DIM, DIM, DIM)
		end
		frame:SetIcon(art.icon)
		tile.art = art
	end)
	return tile
end

-- The card's tile, made the first time; none where Lua may read the buff itself, or the
-- client will not make one.
function OwnTile.Attach(slot)
	local row, ranks = slot.row, nil
	if caps.secretRestrictions == true then
		if row.own and slot.ownRoute == "watch" then
			ranks = slot.ownIds
		elseif row.tile and not select(2, ns.Sense.OwnLevels(row.ranks)) then
			ranks = row.ranks
		end
	end
	if not ranks then
		slot.tiled = false
		return OwnTile.Show(slot, false)
	end
	if not slot.tile and not refused and not CureNeed.Waits() and not InCombatLockdown() then
		local ok, made = pcall(Make, slot, ranks)
		if ok then
			slot.tile = made
		else
			asked = asked + 1
			if CureNeed.LastWord(asked) then refused = tostring(made) end
		end
	end
	slot.tiled = slot.tile ~= nil
	OwnTile.Show(slot, true)
end

-- Whether the card of `row`, on, would be one the game shows (for its words on the page).
function OwnTile.Would(row)
	if not row.own or refused or caps.secretRestrictions ~= true then return false end
	return not select(2, ns.Sense.OwnLevels(row.ranks))
end

-- The tile in the card's own frame and size, over all of what the card draws: a solid
-- frame by the same painting, with black behind it where the word (`wide`, `high`) would
-- show through a gap in it; one of light by black as wide as it reaches (`room`). Out of
-- a fight only, and only as the card itself is dressed anew. False where the client would
-- not have it now (auras may be secret a while after a fight): to be asked again.
function OwnTile.Fit(slot, key, size, room, wide, high)
	local tile = slot.tile
	if not (tile and slot.tiled) or InCombatLockdown() then return true end
	return (pcall(function()
		local art, square = tile.art, ns.MomentCard.SQUARE[key]
		ns.MomentCard.Picture(art, key, size, room)
		art.black:ClearAllPoints()
		if square and not square.light then
			art.black:SetPoint("BOTTOM", art.owner, "BOTTOM", 0, (ns.MomentCard.Rim(size)))
			art.black:SetSize(wide, high)
			art.black:SetShown(wide > 0)
		else
			local whole = square and room or ns.MomentCard.Cell(size)
			art.black:SetPoint("CENTER", art.owner, "CENTER", 0, 0)
			art.black:SetSize(whole, whole)
			art.black:Show()
		end
	end))
end

-- Down while the cards are moved or tried: the buff may well be up then. The refresh that
-- ends it brings the tile back (Attach).
function OwnTile.Show(slot, on)
	if slot.tile then slot.tile.holder:SetShown(on and slot.tiled) end
end

-- Whether a card that cannot be paid for just now rests: nothing of it is lit, and the tile
-- stays for as long as the game keeps the buff up. With the buff gone by the record it is
-- dark like any other. Its place is empty where the buff is gone and only the game knows.
function OwnTile.Rests(slot, now)
	if not slot.tiled or slot.failed ~= "usable" then return false end
	local verdict = ns.Sense.owngone(slot, now)
	slot.game = nil
	return verdict == "game"
end

-- For /manners debug and the self-test.
function OwnTile.Words(slot)
	if slot.tiled then return "the game's own display covers the card while the buff is up" end
	if slot.row.tile and refused and caps.secretRestrictions == true then
		return "held for a while after your own cast (the game's own display was refused: " .. refused .. ")"
	end
	if slot.ownRoute ~= "watch" or not slot.row.own then return nil end
	if caps.secretRestrictions ~= true then return "from the record" end
	return "from the record (the game's own display was refused: " .. tostring(refused or "no reason given") .. ")"
end
