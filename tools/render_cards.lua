-- The combat cards' states tools/render_cards.py draws: the addon's own cards, dressed and
-- lit by the addon's own code (Modules/Combat), on the mock client.
--
-- Run by render_prompt.lua's R.drive: `R` its table, `look` the cards' look, `set` the
-- other settings as "name=value,name=value", `after` the seconds since the cards lit.
local R, look, set, after = ...

local ACTIONS = { "combat-interrupt-pummel", "combat-interrupt-shield-bash", "combat-self_defense-shield-wall",
	"combat-self_defense-last-stand" }
local ICONS = { 1001, 1002, 1003, 1004 }

Mock.class = "WARRIOR"
local ns = R.helpers.load()
Mock.class = "WARRIOR"
Mock.knownSpells = { [6552] = true, [72] = true, [871] = true, [12975] = true }
Mock.screenWidth, Mock.screenHeight = 1600, 1000
R.helpers.boot(ns, {})
ns.Guard("probe", ns.ProbeCapabilities)
local m = ns.db.profile.moments
local count = 4
for name, value in tostring(set or ""):gmatch("([%w]+)=([%w%.%-]+)") do
	if name == "cards" then count = tonumber(value)
	elseif name == "effects" then ns.db.profile.prompt.effects = value
	elseif value == "true" or value == "false" then m[name] = value == "true"
	else m[name] = tonumber(value) or value end
end
m.look = look
local on = 0
for _, key in ipairs(ACTIONS) do
	if ns.caps.moments.byKey[key] and on < count then
		m[key] = true
		on = on + 1
	end
end
ns.Prompt:ApplyStyle()
ns.Moments:Refresh()
local first, last, shown = nil, nil, 0
for n = 1, ns.Moments.MAX do
	local slot = ns.Moments:Slot(n)
	if slot and slot.armed then
		shown = shown + 1
		first = first or slot
		if not last or slot.placedAt[1] > last.placedAt[1] then last = slot end
		if slot.placedAt[1] < first.placedAt[1] then first = slot end
		ns.MomentCard.SetIcon(slot, ICONS[(shown - 1) % #ICONS + 1])
		slot.state = "lit"
		slot.button:Show()
		slot.face:SetAlpha(1)
		slot.inner:SetAlpha(1)
		ns.MomentCard.ShowReason(slot, "lit")
		ns.MomentCard.Pulse(slot, true)
	end
end
assert(first, "no card was armed")
-- What the view is centred on: a bare frame from the first card to the last.
local view = CreateFrame("Frame", nil, UIParent)
view:SetPoint("TOPLEFT", first.button, "TOPLEFT", 0, 0)
view:SetPoint("BOTTOMRIGHT", last.button, "BOTTOMRIGHT", 0, 0)
ns.Prompt:GetButton():Hide()
Mock.advance(tonumber(after) or 0.05)
FrameTree.settle()
local snap = R.snap(ns, { title = look, backdrop = "dusk" })
snap.button = view._serial
snap.shown = shown
return snap
