-- The row of fight cards as tools/render_cards.py draws it: the addon's own cards, placed,
-- dressed and lit by the addon's own code (Modules/Combat), on the mock client.
--
-- Run by render_prompt.lua's R.drive: `R` its table, `frame` the cards' frame, `set` the
-- other settings as "name=value,name=value", `after` the seconds since the cards lit.
local R, frame, set, after = ...

Mock.class = "MAGE"
local ns = R.helpers.load()
Mock.class = "MAGE"
Mock.knownSpells = setmetatable({}, { __index = function() return true end })
Mock.screenWidth, Mock.screenHeight = 1600, 1000
R.helpers.boot(ns, {})
-- A name of its own for every spell, or the mock's one name makes one card of them all.
local named = ns.SpellNameFor
ns.SpellNameFor = function(id) return "Spell " .. tostring(id) end
ns.Guard("probe", ns.ProbeCapabilities)
ns.SpellNameFor = named
local opts = { cards = "6", lit = "1,3,6", pressed = "", place = "under", words = "true", size = "", effects = "" }
for name, value in tostring(set or ""):gmatch("([%w]+)=([^;]+)") do opts[name] = value end
if opts.effects ~= "" then ns.db.profile.prompt.effects = opts.effects end
local m = ns.db.profile.moments
for i, entry in ipairs(ns.caps.moments.list) do m[entry.row.key] = i <= tonumber(opts.cards) end
ns.Prompt:ApplyStyle()
ns.Moments:Refresh()
local row = m.row
row.frame, row.words, row.size, row.place = frame, opts.words == "true", tonumber(opts.size), opts.place
ns.Moments.Place()
local function has(list, i) return ("," .. list .. ","):find("," .. i .. ",", 1, true) ~= nil end
for i, key in ipairs(row.order) do
	local slot = ns.Moments:Slot(ns.caps.moments.byKey[key].row.slot)
	if slot and slot.armed then
		ns.MomentCard.SetIcon(slot, 1000 + (i - 1) % 6 + 1)
		local lit = has(opts.lit, i) or opts.lit == "all"
		slot.button:SetShown(lit)
		slot.face:SetAlpha(1)
		slot.inner:SetAlpha(1)
		ns.MomentCard.Write(slot)
		if lit and opts.ring then ns.MomentCard.Ring(slot) end
		if has(opts.pressed, i) then ns.MomentCard.Press(slot) end
	end
end
ns.Prompt:GetButton():Hide()
Mock.advance(tonumber(after) or 0.4)
FrameTree.settle()
local snap = R.snap(ns, { title = frame, backdrop = "dusk" })
snap.button = ns.Moments.Row.Frame()._serial
return snap
