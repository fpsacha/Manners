# The fight cards in groups of the player's own (Modules/Combat/Groups.lua): every fault is
# caught by the scenario of tests/scenarios/groups.lua that names it.
#
# Run by tests/selftest.py with mutate() in scope.

G = "Modules/Combat/Groups.lua"
MOMENTS = "Modules/Combat/Moments.lua"
CURE = "Modules/Combat/CureFight.lua"

def _t(file, old, new, label, expect):
    mutate(file, old, new, "groups: " + label, expect="groups: " + expect, script="runscenarios.py")

_SHAPE = "a line, lines or a column, any gap, round a middle that stays"
_t(G, "math.max(0, math.min(math.max(GAP_MAX, list[i].gap or 0), Round(gap)))", "math.max(0, math.min(GAP_MAX, Round(gap)))",
   "a larger gap brought along jumps to 40", _SHAPE)
_t(G, "	if g.place and p and (upright == true) ~= p.upright then g.x, g.y, g.place = p.x, p.y, nil end\n", "",
   "a row at your left cannot be laid down", _SHAPE)
_t(G, "	local mid = (first + low) / 2\n", "	local mid = 0\n", "lines hang from their first, not round their middle", _SHAPE)
_MIXED = "cards of different sizes stand on their middles, the gap is between their edges, none on another"
_t(G, "along = along + cell + gap\n", "along = along + Card.Cell(sizes[1]) + gap\n", "a big card covers its neighbour", _MIXED)
_t(G, "		list[i].size, list[i].sizes = nil, nil\n", "		list[i].size = nil\n", "the usual size leaves a card its own", _MIXED)
for _who in ("mage", "priest", "hunter"):
    _OWN = "every card can be made bigger or smaller by itself, alone or in its group, and keeps it (%s)" % _who
    _t(G, "			g.sizes[key] = fits ~= SizeOf(g) and fits or nil\n", "			g.size = fits\n", "one card made bigger takes the group along (%s)" % _who, _OWN)
    _t(G, "	for key, mine in pairs(g.sizes or {}) do g.sizes[key] = Fine(mine * size / own) end\n", "", "a group resized leaves its odd card behind (%s)" % _who, _OWN)
_OWN = "every card can be made bigger or smaller by itself, alone or in its group, and keeps it (mage)"
_t(G, "math.floor(size * 100 + 0.5) / 100", "math.floor(size)", "a card's share wears off step by step", _OWN)
_t(G, "	if own then g.sizes[key] = nil end\n	return g, size, own\n", "	return g, SizeOf(g)\n", "a card pulled out loses its size", _OWN)
_OUT = "a card pulled out leaves the longer side of its group where it stands"
_t(G, "	if at - 1 >= #keys - at + 1 then return keys[1] end\n", "	if at - 1 < #keys - at + 1 then return keys[1] end\n", "the longer side closes up", _OUT)
_t(G, "	if nx then g.x, g.y = Tenth(g.x + x - nx), Tenth(g.y + y - ny) end\n", "", "every card of the group moves", _OUT)
_t(G, "			if #g.keys > 0 then out[#out + 1] = g end\n", "			out[#out + 1] = g\n", "an empty group is left behind", _OUT)
_IN = "a card or a whole group joins another where it is dropped, and takes its size and gap"
_t(G, "			target.upright = upright or nil\n		end\n		KeepSize(target)\n", "		end\n		KeepSize(target)\n", "under a card alone it stands beside it", _IN)
_t(G, "			for k, each in ipairs(coming) do table.insert(target.keys, place + k - 1, each) end\n",
   "			for _, each in ipairs(coming) do target.keys[#target.keys + 1] = each end\n", "what joins goes to the end", _IN)
_t(G, "			if each == key and at > k then at = at - 1 break end\n", "", "a card moved along its own line goes one too far", _IN)
_STAYS = "where the player puts a card it stays, on another, on the buff prompt, partly off the screen; wholly off, it is in reach"
_t(G, "	if b[1] < sw / 2 and b[2] > -sw / 2 and b[3] < sh / 2 and b[4] > -sh / 2 then return x, y end\n", "", "a card half off the screen is pulled in", _STAYS)
_t(G, "			x, y = InReach(x, y, shape)\n", "", "a card on another monitor is out of reach", _STAYS)
_t(G, '	watch:RegisterEvent("UI_SCALE_CHANGED")\n', "", "another UI scale is seen at the next pull", _STAYS)
_t(G, "	for _, usual in ipairs({ false, true }) do\n", "	for _, usual in ipairs({ true, false }) do\n", "a usual place is taken before the player's is known", _STAYS)
_t(CURE, "	button:SetClampedToScreen(false)\n	button:RegisterForClicks", "	button:SetClampedToScreen(true)\n	button:RegisterForClicks",
   "the client pulls a cure half off the screen in", _STAYS)
_FAR = "a group grows as far as the screen allows, and never past 112 or under 32"
_t(G, "	while size > own and size > SIZE_MIN and not Fits(g, keys, now, size) do size = size - 1 end\n", "", "a group grows off the screen", _FAR)
_t(G, "and (b[2] <= sw / 2 or was[2] > sw / 2)", "and b[2] <= sw / 2", "a group partly off the screen cannot grow", _FAR)
_t(G, "g.sizes[key] = Fine(mine * by) end\n", "end\n", "a step leaves a card of its own size out", _FAR)
_t(G, "math.min(math.max(1, SIZE_MAX / from.high), share)", "share", "the largest card stops and the others go on", _FAR)
_t(G, "	if not run or run.now ~= Said(Groups.List()) then\n", "	if true then\n", "a card's share wears off as all are stepped", _FAR)
_t(G, "			sizes = own and { [key] = own }\n", "", "a card sized by hand takes the size of the group it joins", _OWN)
_NEW = "a card just switched on joins the end of the first group, where nothing else moves"
_t(G, "		Holding(g, before[1], function()\n", "		Holding(g, nil, function()\n", "a card switched on moves the others", _NEW)
_t(G, "			if not g.place and not g.perLine and #before == ONE_LINE then g.perLine = LINE_MAX end\n", "", "the seventh card breaks the line", _NEW)
_t(G, "			KeepSize(g, #before)\n", "", "the seventh card makes the others smaller", _NEW)
_t(G, "	if moved then Moments.Place() end\n", "", "a card switched off moves the others", _NEW)
_t(CURE, 'beside = index == 2 and "@cure" or nil,\n', "", "the second cure stands anywhere", _NEW)
_TOP = "where two overlap the more urgent is on top and break free over all, dark or lit, and no click casts what is not shown"
_t(G, "		if a.rank ~= b.rank then return a.rank > b.rank end\n", "		if a.rank ~= b.rank then return a.rank < b.rank end\n", "the least urgent is on top", _TOP)
_t(G, "local BAND = 20\n", "local BAND = 5\n", "a dark card's cover lies over the next", _TOP)
_t(MOMENTS, "	slot.cover:SetFrameLevel(level + 10)\nend\n", "end\n", "a cover stays where it was made", _TOP)
_ONCE = "One row, Tidy up and Same size are one step of undo each, and absent where they would change nothing"
_t(G, "	if InCombatLockdown() or not Groups.CanTidy() then return false end\n	ns.Mover.Checkpoint()\n", "	if InCombatLockdown() or not Groups.CanTidy() then return false end\n",
   "Tidy up cannot be undone", _ONCE)
_t(G, "	if InCombatLockdown() or Groups.IsOneRow() then return false end\n	ns.Mover.Checkpoint()\n", "	if InCombatLockdown() or Groups.IsOneRow() then return false end\n",
   "One row cannot be undone", _ONCE)
_t(G, "	if Groups.AllOf(size) then return false end\n", "", "the same size again is another step", _ONCE)
_t(G, "		if a.x ~= b.x then return a.x < b.x end\n		return a.i < b.i\n", "		return a.i < b.i\n", "One row does not read from left to right", _ONCE)
_t(G, "math.abs(p[across] - q[across]) <= cell / 4 and", "math.abs(p[across] - q[across]) <= 0 and", "Tidy up leaves two all but lined up", _ONCE)
_t(G, "			g.gap, g.sizes = nil, nil\n			g.size = Groups.UsualFor", "			g.size = Groups.UsualFor", "Tidy up leaves an odd gap", _ONCE)
_t(G, '	if InCombatLockdown() or not moments or type(moments.groups) ~= "table" then return false end\n', '	if not moments or type(moments.groups) ~= "table" then return false end\n',
   "a group is changed in a fight", "nothing of the cards is written in a fight, whoever asks")
_NEW = "a cure new to a moved row, with no action card made ready, neither sizes nor shifts it"
_t(MOMENTS, "	local early = settledFor ~= db.moments\n", "	local early = false\n", "a cure joins the row before its cards are there", _NEW)
_t(MOMENTS, "	local changed = dirtyRefresh or waiting\n", "	local changed = dirtyRefresh\n", "nothing looks again after the cure asked", _NEW)
_t(G, "		if on[key] or moments[key] == true and Moments.Has(key) then out[#out + 1] = key end\n", "		if on[key] then out[#out + 1] = key end\n",
   "cards at rest do not count for the row", _NEW)
