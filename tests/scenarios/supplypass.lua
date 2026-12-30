-- The consumables button, with Wizard Oil ready in the bags and a bare mace.
local _, H = ...
local OIL, USE, MACE = 20750, 25121, 900004

local function check(name, body)
	local scenario = "supplypass: " .. name
	Mock.reset()
	Mock.setFlavour("camelot")
	Mock.class = "SHAMAN"
	local undo = H.strangers({})
	local keys = { "C_Item", "GetInventoryItemID", "UnitLevel", "CreateFrame" }
	local saved = {}
	for _, key in ipairs(keys) do saved[key] = rawget(_G, key) end
	local owned = GameTooltip.IsOwned
	local ok, err = pcall(function()
		local base = C_Item
		rawset(_G, "C_Item", setmetatable({
			GetItemCount = function(id) return id == OIL and 3 or 0 end,
			GetItemNameByID = function(id) if id == OIL then return "Wizard Oil" end end,
			GetItemIconByID = function(id) return 7100000 + id end,
			RequestLoadItemDataByID = function() end,
			GetItemInfoInstant = function(id)
				if id == MACE then return id, "Weapon", "", "INVTYPE_WEAPON", 7100000 + id, 2, 4 end
				return id, "Miscellaneous", "", "", 7100000 + id, 15, 0
			end,
		}, { __index = base }))
		rawset(_G, "GetInventoryItemID", function(unit, slot)
			if unit == "player" and slot == 16 then return MACE end
		end)
		rawset(_G, "UnitLevel", function() return 40 end)
		Mock.playerHeld = {}
		local ns = H.load(scenario)
		if not ns then return end
		H.freshPrompt(ns, scenario)
		H.extrasOn(ns)
		ns.db.profile.ownBuffs.apart = true
		local made, make = {}, CreateFrame
		rawset(_G, "CreateFrame", function(...)
			local frame = make(...)
			made[#made + 1] = frame
			return frame
		end)
		ns.Supplies:Refresh()
		rawset(_G, "CreateFrame", make)
		local b = ns.Supplies:Button()
		assert(b and b:IsShown() and ns.Supplies:Current().buff.item == OIL, "no oil on the separate button")
		local function cast(event, ...)
			for _, frame in ipairs(made) do Mock.deliver(frame, "UNIT_SPELLCAST_" .. event, "player", ...) end
		end
		GameTooltip.IsOwned = function(self, owner) return self:IsShown() and Mock.tooltipOwner == owner end
		body(ns, b, cast, function(reason) H.fail(scenario, reason) end)
		for _, e in ipairs(ns.errors or {}) do H.fail(scenario, tostring(e.where) .. " " .. tostring(e.err)) end
	end)
	GameTooltip.IsOwned = owned
	GameTooltip:Hide()
	for _, key in ipairs(keys) do rawset(_G, key, saved[key]) end
	undo()
	Mock.reset()
	if not ok then H.fail(scenario, tostring(err)) end
end

local function press(ns, b, cast)
	b.scripts.PreClick(b, "LeftButton", true)
	assert(b:GetAttribute("macrotext1") and ns.HandBusy(16, GetTime()), "no pending oil")
	cast("SENT", "", "Cast-other", USE + 1)
	cast("SENT", "", "Cast-oil", USE)
	Mock.advance(0.2)
end

check("another use of the same oil leaves our cast alone", function(ns, b, cast, fail)
	press(ns, b, cast)
	cast("SENT", "", "Cast-next", USE)
	cast("FAILED", "Cast-next", USE)
	if not ns.HandBusy(16, GetTime()) then fail("a second refusal freed the hand") end
	cast("SUCCEEDED", "Cast-other", USE)
	if not ns.HandBusy(16, GetTime()) then fail("the other success freed the hand") end
	cast("SUCCEEDED", "Cast-oil", USE)
	if ns.HandBusy(16, GetTime()) then fail("our success did not free the hand") end
	Mock.advance(2.1)
	ns.Supplies:Refresh()
	if b:IsShown() then fail("the other refusal shortened our retry") end
end)

check("our own refusal counts even when a new cast has started", function(ns, b, cast, fail)
	press(ns, b, cast)
	Mock.casting = { spellId = USE + 1, startsAt = GetTime(), endsAt = GetTime() + 2 }
	cast("FAILED", "Cast-oil", USE)
	Mock.casting = nil
	if ns.HandBusy(16, GetTime()) then fail("our refusal was ignored") end
	Mock.advance(2.1)
	ns.Supplies:Refresh()
	if not b:IsShown() then fail("the failed oil is still blocked") end
end)

check("a known cast still settles with a missing spell number", function(ns, b, cast, fail)
	press(ns, b, cast)
	cast("INTERRUPTED", "Cast-oil", nil)
	if ns.HandBusy(16, GetTime()) then fail("a matching interruption was lost") end
end)

check("a hidden cast number falls back to the item's spell", function(ns, b, cast, fail)
	press(ns, b, cast)
	cast("SUCCEEDED", Mock.secretOf("string"), USE + 1)
	if not ns.HandBusy(16, GetTime()) then fail("a different spell ended the cast") end
	cast("INTERRUPTED", Mock.secretOf("string"), USE)
	if ns.HandBusy(16, GetTime()) then fail("the matching spell did not end the cast") end
end)

check("a later send cannot claim a cast with no number", function(ns, b, cast, fail)
	b.scripts.PreClick(b, "LeftButton", true)
	assert(ns.HandBusy(16, GetTime()), "no pending oil")
	cast("SENT", "", nil, USE)
	Mock.casting = { spellId = USE, startsAt = GetTime(), endsAt = GetTime() + 3 }
	cast("SENT", "", "Cast-next", USE)
	cast("FAILED", "Cast-next", USE)
	if not ns.HandBusy(16, GetTime()) then fail("the duplicate send replaced our cast") end
	Mock.casting = nil
	cast("SUCCEEDED", nil, USE)
	if ns.HandBusy(16, GetTime()) then fail("the original cast did not finish") end
end)

check("the tooltip closes with the item", function(ns, b, cast, fail)
	b.scripts.OnEnter(b)
	assert(GameTooltip:IsOwned(b), "no oil tooltip")
	b.scripts.OnClick(b, "RightButton", true)
	assert(not b:IsShown(), "the skip left the oil up")
	if GameTooltip:IsOwned(b) then fail("the hidden oil still has a tooltip") end
end)

check("a stale press withdraws the button and its tooltip", function(ns, b, cast, fail)
	b.scripts.OnEnter(b)
	C_Item.GetItemCount = function() return 0 end
	ns.addon:BAG_UPDATE_DELAYED()
	b.scripts.PreClick(b, "LeftButton", true)
	assert(not b:GetAttribute("macrotext1"), "the missing oil stayed armed")
	if b:IsShown() or GameTooltip:IsOwned(b) then fail("the missing oil is still offered") end
end)

check("a late mouse exit leaves someone else's tooltip alone", function(ns, b, cast, fail)
	b.scripts.OnEnter(b)
	GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
	GameTooltip:Show()
	b.scripts.OnLeave(b)
	if not GameTooltip:IsOwned(UIParent) then fail("the new tooltip was closed") end
end)

check("the tooltip changes when the item turns into a mover", function(ns, b, cast, fail)
	b.scripts.OnEnter(b)
	ns.addon:HandleSlash("unlock")
	ns.Supplies:Refresh()
	assert(b:IsShown() and ns.Supplies:Moving(), "no mover")
	if GameTooltip:IsOwned(b) and table.concat(Mock.tooltip, " "):find("Wizard Oil", 1, true) then
		fail("the mover still offers an oil")
	end
	ns.addon:HandleSlash("lock")
end)
