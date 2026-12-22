# Mutations for what Manners: Achievements adds round its board: the notice's
# banner, the pinned goals on screen, moving the two, all the characters and the
# hints that warm. Judged by tests/scenarios/achievements-extras.lua.
#
# Run by tests/selftest.py with mutate() in scenario scope. Each puts one rule
# back and names the scenario that objects.

DIR = "Modules/Achievements/"
BANNER, STRIP, PLACE = DIR + "Banner.lua", DIR + "Strip.lua", DIR + "Place.lua"
MAIN, RULES, ART = DIR + "Achievements.lua", DIR + "Rules.lua", DIR + "Art.lua"
STANDING, BOARD = DIR + "Standing.lua", DIR + "Board.lua"
X = "achievements-extras: "


def _x(file, old, new, label, expect):
    mutate(file, old, new, X + label, expect=expect, script="runscenarios.py")


# ------------------------------------------------------------------ the notice
_COMES = X + "nothing is told by default, and a banner chosen comes, stands and goes"
_x(RULES, 'if notification ~= "banner" and notification ~= "chat" then notification = "none" end',
   'if notification ~= "banner" and notification ~= "chat" then notification = "banner" end',
   "a new install is told of every goal", _COMES)
_x(BANNER, "if hovered then clock = math.min(clock, IN + HOLD - 1) end", "", "the banner goes from under the mouse", _COMES)
_x(BANNER, "local lit = not calm and light > 0 and light < 1", "local lit = not calm and light > 0", "the light on the shield never goes out", _COMES)
_x(BANNER, "if clock >= IN + HOLD + OUT then return A.PutAwayBanner() end", "", "the banner never goes", _COMES)
_x(BANNER, "at <= IN + HOLD and into or", "true and into or", "the banner does not fade", _COMES)
_x(BANNER, "detail = #def.goals > 1 and", "detail = true and", "a single goal is goal 1 of 1 on the banner", _COMES)

_ORDER = X + "one banner at a time, in order, and past the third the rest are one line"
_x(BANNER, "if run >= RUN and #queue > 1 then", "if false then", "six goals are six banners", _ORDER)
_x(BANNER, "if run >= RUN and #queue > 1 then", "if run >= RUN and #queue > 0 then", "a fourth goal is told as a number", _ORDER)
_x(BANNER, "\tif showing or place.Moving() then return end\n", "\tif place.Moving() then return end\n",
   "a banner takes the place of the one before", _ORDER)
_x(BANNER, "return table.remove(queue, 1)", "return table.remove(queue)", "the last goal is told first", _ORDER)
_x(BANNER, "\tqueue[#queue + 1] = entry\n\tSoon()\n", "\tqueue[#queue + 1] = entry\n\tFlush()\n", "five goals of one cast are five sounds", _ORDER)

_FIGHT = X + "a fight holds the notice back until it ends, unless told not to"
_x(BANNER, "if InCombatLockdown() and db.banner.holdCombat and not queue[1].example then", "if false then",
   "a goal is told in a fight", _FIGHT)
_x(BANNER, "if InCombatLockdown() and db.banner.holdCombat and", "if InCombatLockdown() and", "the wait cannot be switched off", _FIGHT)
_x(BANNER, "\tListen(\"PLAYER_REGEN_DISABLED\", true)\n", "", "a banner stays up as a fight starts", _FIGHT)
_x(BANNER, "\t\t\t\t\t\ttable.insert(queue, 1, entry)\n", "", "a banner a fight cut short is lost", _FIGHT)
_x(BANNER, "\t\tListen(\"PLAYER_REGEN_ENABLED\", true)\n\t\treturn\n", "\t\treturn\n", "what waited for the fight is never told", _FIGHT)

_EXAMPLE = X + "Show an example is three with a new rank among them, a click opens the card, a right-click the next"
_x(BANNER, "not queue[1].example then", "true then", "an example asked for in a fight does nothing", _EXAMPLE)
_x(BANNER, "if button == \"LeftButton\" then A.Open(entry.def) end", "", "a click on the banner opens nothing", _EXAMPLE)
_x(MAIN, "\tif def and A.GoTo then A.GoTo(def) end\n", "", "the page opens away from the card clicked", _EXAMPLE)

_RANK = X + "a rank reached is told after the goal that reached it, and a size or a sound is a choice"
_x(RULES, "if announce and A.AnnounceRank then A.AnnounceRank(stand.rank) end", "", "a new rank is not told", _RANK)
_x(MAIN, "Database().banner.sound = SOUNDS[value] and value or 0", "Database().banner.sound = value",
   "any number is kept as a sound", _RANK)
_x(MAIN, "if A.ResizeBanner then A.ResizeBanner() end", "", "a banner on screen keeps its old size", _RANK)

_OFF = X + "switched off, the module leaves nothing waiting and nothing on screen"
_x(MAIN, "if A.SilenceBanner then A.SilenceBanner() end\n\tif A.PutAwayStrip", "if A.PutAwayStrip",
   "a switched off module leaves its banner", _OFF)
_x(MAIN, "\tif A.PutAwayStrip then A.PutAwayStrip() end\n", "", "a switched off module leaves the pinned goals", _OFF)
_x(MAIN, "end, function()\n\tif A.PaintStrip then A.PaintStrip() end\nend)", "end, function() end)",
   "switched back on, the pinned goals stay away", _OFF)

# ------------------------------------------------------------ the pinned goals
_TRACK = X + "the pinned goals are off by default, and the spyglass on a card pins it and shows them"
_x(RULES, "db.strip.shown = db.strip.shown == true", "db.strip.shown = db.strip.shown ~= false",
   "the pinned goals are on screen unasked", _TRACK)
_x(STRIP, "if A.IsTracked(st, def) then return A.TogglePin(def) end", "", "the spyglass only ever puts on", _TRACK)
_x(STRIP, "if not A.IsPinned(st, def) then A.TogglePin(def) end", "", "the spyglass does not pin", _TRACK)
_x(RULES, "if not (page or A.PaintStrip and Database().strip.shown) then return end", "if not page then return end",
   "the pinned goals stand still with the window shut", _TRACK)
_x(STRIP, "\t\tA.TogglePin(b.def)\n\telse\n", "\telse\n", "a right-click on a pinned goal does nothing", _TRACK)
_x(STRIP, "f:SetHeight(PAD * 2 + #pinned * LINE_H)", "f:SetHeight(PAD * 2 + 3 * LINE_H)", "one pinned goal takes the room of three", _TRACK)

_AWAY = X + "the pinned goals are gone in a fight, and listen for one only while they are there"
_x(STRIP, "if #pinned == 0 or not moving and (fighting or InCombatLockdown()) then", "if #pinned == 0 then",
   "the pinned goals stay in a fight", _AWAY)
_x(STRIP, "Listen(#pinned > 0)", "Listen(true)", "nothing pinned listens for fights", _AWAY)

_MOVE = X + "the banner and the pinned goals are moved in the one move mode, undone and put back"
_x(PLACE, "or not (A.Active() and p.wanted()) then return end", "then return end", "a move puts up a banner nobody chose", _MOVE)
_x(PLACE, "if moving then p.Put() end", "", "Undo leaves the banner where it was moved", _MOVE)
_x(PLACE, "at.point, at.relPoint, at.x, at.y = nil, nil, nil, nil", "", "Reset position does nothing", _MOVE)
_x(BANNER, "if showing or place.Moving() then return end", "if showing then return end",
   "a goal covers the example while it is moved", _MOVE)
_x(BANNER, "\t\t\tb:Hide()\n\t\t\treturn Soon()\n", "\t\t\tb:Hide()\n\t\t\treturn Flush()\n",
   "a fight that ends a move begins with a banner", _MOVE)
_x(STRIP, "if moving and #pinned == 0 then pinned = A.NextUp(st, 1) end", "", "nothing pinned, there is nothing to move", _MOVE)

_STILL = X + "a banner on screen as a move starts stands still for it"
_x(BANNER, "\t\tbanner:SetScript(\"OnUpdate\", nil)\n\t\tif not place.Moving() then banner:Hide() end\n",
   "\t\tif not place.Moving() then\n\t\t\tbanner:SetScript(\"OnUpdate\", nil)\n\t\t\tbanner:Hide()\n\t\tend\n",
   "a banner fades away while it is moved", _STILL)
_BAR = X + "the move's bar names the banner and the pinned goals, and does not lie over them"
_x("Prompt/Move.lua", "\tif Mover.PaintBar then Mover.PaintBar() end\n\tif opening", "\tif opening",
   "the move's bar is painted before the banner is up", _BAR)
_x("Prompt/Move.lua", "\tif opening and Mover.PlaceBar then Mover.PlaceBar() end\n", "", "the move's bar lies over the banner", _BAR)
_x("Prompt/MoveBar.lua", "local foot = top > 0 and Covered(INSET) < top", "local foot = bar.toast ~= nil and Covered(INSET) < 9",
   "the move's bar is at the foot of the screen for nothing", _BAR)
_x("Prompt/MoveBar.lua", "\t\tbar.toast:SetPoint(\"BOTTOM\", bar, \"TOP\", 0, 8)\n", "\t\tbar.toast:SetPoint(\"BOTTOM\", UIParent, \"BOTTOM\", 0, 36)\n",
   "what is said last lies over the move's bar", _BAR)
_x("Prompt/MoveBar.lua", "width - (y == top and taken or 0)", "width", "a chip of the move's bar lies under Reset all", _BAR)
_x(PLACE, "on = moving, why = p.why()", "on = moving", "a frame not in use does not say why it cannot be moved", _BAR)

# ----------------------------------------------------------- all my characters
_ALL = X + "All characters tells of every record, adds the people up once, and writes to none"
_x(STANDING, "if not helped[name] then helped[name], people = true, people + 1 end", "people = people + 1",
   "somebody two characters helped is two people", _ALL)
_x(RULES, "\t\tif a.mine ~= b.mine then return a.mine end\n\t\tif a.points", "\t\tif a.points",
   "this character is lost among the others", _ALL)
_x(STANDING, "\tA.SetView(\"account\", false)\n", "", "the page opens on all characters", _ALL)
_x(BOARD, "if tier > 0 and tier > (out[id] and out[id].tier or A.TierOf(st, def)) then", "if tier > 0 then",
   "what you earned yourself is told as another's", _ALL)
_x(BOARD, "\tif not A.session.account then return out end\n", "", "a card names other characters unasked", _ALL)
_x(STANDING, "row.many = #everybody > 1 and not row.short", "row.many = #everybody > 1",
   "All characters stands over this one's journal", _ALL)
_x(STANDING, "row.many = #everybody > 1", "row.many = #everybody > 0", "one character alone is offered All characters", _ALL)

# --------------------------------------------------------- the hints that warm
_HINT = X + "a hidden one's hint clears after fourteen days played, its cloth warms, and a secret stays one"
_x(MAIN, "- since >= CLEARER_DAYS and def.clearer or def.hint", ">= CLEARER_DAYS and def.clearer or def.hint",
   "a hint clears by the days before it was seen", _HINT)
_x(MAIN, "if not st.hintSeen[def.id] then st.hintSeen[def.id]", "if true then st.hintSeen[def.id]",
   "a hint never clears while it is looked at", _HINT)
_x(MAIN, "return n >= near[3] and 2 or n >= near[2] and 1 or 0", "return n >= near[2] and 1 or 0",
   "a hidden one is never nearly there", _HINT)
_x(MAIN, "if not def.clearer or not since or Database().keepSecret then return def.hint end",
   "if not def.clearer or not since then return def.hint end", "a hint kept secret clears all the same", _HINT)
_x(MAIN, "if not near or Database().keepSecret then return 0 end", "if not near then return 0 end",
   "a hidden one kept secret warms all the same", _HINT)
_x(BOARD, 'if def.hidden then return (known and L["Found on %s"] or L["Found before %s"]):format(day), T.green end', "",
   "a hidden one found does not say when it was found", _HINT)
