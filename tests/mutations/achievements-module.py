mutate(
    "Modules/Achievements/Rules.lua",
    "if caps[key] then return false end",
    "if false and caps[key] then return false end",
    "achievements-module: the daily per-person cap is required",
    expect="achievements-module: daily per-person caps stop spam",
    script="runscenarios.py",
)

mutate(
    "Modules/Achievements/Rules.lua",
    "if api:GetDB() then Initialize() end",
    "",
    "achievements-module: a late module never seeds after CoreReady",
    expect="achievements-module: a late module seeds after CoreReady",
    script="runscenarios.py",
)

mutate(
    "Modules/Achievements/Rules.lua",
    'if not Credit(st, "returns", name, 1, at) then return end',
    'if not Credit(st, "returns", name, 1) then return end',
    "achievements-module: historical rows cap today",
    expect="achievements-module: seed rows keep their historical days",
    script="runscenarios.py",
)

mutate(
    "Modules/Achievements/Rules.lua",
    'local notification = db.notification == "toast" and "banner" or db.notification',
    "local notification = db.notification",
    "achievements-module: a toast chosen before is no longer a notice",
    expect="achievements-module: banner and chat stay literal notification choices, and an old toast is a banner",
    script="runscenarios.py",
)

mutate(
    "Modules/Achievements/Rules.lua",
    "		if tier > 0 then kept[id] = math.min(tier, def.arrange and 3 or #def.goals) end\n",
    "		if tonumber(st.earned[id]) then kept[id] = st.earned[id] end\n",
    "achievements-module: an old save keeps a goal past the last, and a retired achievement's",
    expect="an old save keeps its counts and earns medals by the new goals",
    script="runscenarios.py",
)

mutate(
    "Modules/Achievements/Achievements.lua",
    "earned = function(st, def) return TierOf(st, def) > 0 end,",
    "earned = function() return true end,",
    "achievements-module: Earned lists achievements not earned",
    expect="Earned lists",
    script="runscenarios.py",
)

mutate(
    "Modules/Achievements/Rules.lua",
    'api:RegisterCallback("Favour.Refused", OnRefused, A)',
    "",
    "achievements-module: a refused cast keeps what it counted",
    expect="achievements-module: a refused cast takes back all it counted, and nothing else",
    script="runscenarios.py",
)

mutate(
    "Modules/Achievements/Achievements.lua",
    "db.characters[key] = fresh",
    "local _ = fresh",
    "achievements-module: Clear this character's achievements keeps the progress",
    expect="Clear this character's achievements kept its progress",
    script="runscenarios.py",
)

mutate(
    "Modules/Achievements/Rules.lua",
    "Collect(st, \"givers\", name, \"givers\")\n		Credit(st, \"received\", name)\n",
    "local _ = 0",
    "achievements-module: people who buffed you are not counted",
    expect="two people who buffed you read",
    script="runscenarios.py",
)
mutate(
    "Modules/Achievements/Achievements.lua",
    'db.theme = (value == "all" or THEME[value]) and value or "all"',
    "db.theme = value",
    "achievements-module: an unknown kind is kept for the board",
    expect="an unknown kind was kept",
    script="runscenarios.py",
)

mutate(
    "Modules/Achievements/Board.lua",
    "local cols = math.max(1, math.min(CARD_MAX_COLS, math.floor((width + GAP) / (CARD_MIN + GAP))))",
    "local cols = 1",
    "achievements-module: the board keeps one column however wide",
    expect="columns, not two",
    script="runscenarios.py",
)

mutate(
    "Modules/Achievements/Board.lua",
    "for i = n + 1, #row.cards do row.cards[i]:Hide() end",
    "local _ = list",
    "achievements-module: a filtered board keeps the cards it no longer lists",
    expect="Earned shows",
    script="runscenarios.py",
)

mutate(
    "Modules/Achievements/Board.lua",
    "A.SetView(b.field, b.value)",
    "local _ = b.field",
    "achievements-module: a tab on the board does nothing",
    expect="the Earned tab did not show what was earned",
    script="runscenarios.py",
)

mutate(
    "Modules/Achievements/Board.lua",
    "local CARD_MIN, CARD_MAX_COLS = 330, 3",
    "local CARD_MIN, CARD_MAX_COLS = 330, 4",
    "achievements-module: a very wide board cramps four columns",
    expect="names get cut off past three",
    script="runscenarios.py",
)
mutate(
    "Modules/Achievements/Board.lua",
    "pip.shown = goal ~= nil",
    "pip.shown = false",
    "achievements-module: a card no longer shows its goals as pips",
    expect="does not show its three goals as pips",
    script="runscenarios.py",
)
mutate(
    "Modules/Achievements/Achievements.lua",
    "\tif tier < 1 or #def.goals < 2 then return nil end",
    "\tif tier < 1 then return nil end",
    "achievements-module: a single-goal achievement is named goal 1 of 1",
    expect="the goal reached is not named as a count",
    script="runscenarios.py",
)

# ------------------------------------------------ the counts and what feeds them
_A = "Modules/Achievements/Rules.lua"
_PAGE = "Modules/Achievements/Achievements.lua"
_P = "achievements-module: "


def _m(old, new, label, expect, file=_A):
    mutate(file, old, new, _P + label, expect=expect, script="runscenarios.py")


_GAP = _P + "what comes after an empty argument reaches the modules"
_m("one.callback(one.owner, unpack(args, 1, n))", "one.callback(one.owner, unpack(args))",
   "an empty argument cuts off the rest", _GAP, "Modules.lua")
_m('return type(list) == "table" and #list > 0', "return true",
   "everybody is said to be listening", _GAP, "Modules.lua")

_PET = _P + "a group member's pet counts for nothing, and a shout for everybody who heard it"
_m("""		if pending.inGroup == true then Journaled(name, function(st) Happened(st, "goodboy") end) end
		return
""", "", "a pet is counted as a person", _PET)
_m('if pending.inGroup == true then Journaled(name, function(st) Happened(st, "goodboy") end) end',
   'Journaled(name, function(st) Happened(st, "goodboy") end)', "a passer-by's pet is a group member's", _PET)
_m('if pending.inGroup == true then Journaled(name, function(st) Happened(st, "goodboy") end) end',
   'Journaled(name, function(st) Happened(st, "goodboy") end)',
   "a passer-by's pet the prompt offers is a group member's",
   "strangerpets: the prompt says A passer-by's pet, says no line and files nothing in the ledger")
_m("pending.shoutMembers or pending.wideMembers", "nil", "a shout counts only who it was aimed at", _PET)

_REFUSED = _P + "a refused cast takes back all it counted, and nothing else"
_m("if one.name == name and one.clock == clock then", "if one.name == name then",
   "any refusal of theirs takes the count back", _REFUSED)
_m("for at = #one.journal, 1, -1 do one.journal[at]() end", "for at = 1, #one.journal do one.journal[at]() end",
   "a refusal is undone first to last",
   "groupbuffs: the achievements count everybody a group cast reached, and a refusal takes it back")
_m("		if st.score == score then st.metrics.differentDaily = math.max(score.before or 0, score.returns) end\n", "",
   "a refused return stays in the day's best", _REFUSED)

_GRACE = _P + "No Hard Feelings is for a passer-by buffed again who never buffed back"
_m("if days > 1 and not st.givers[name] then", "if days > 1 then",
   "No Hard Feelings is earned for somebody who buffed you", _GRACE)
_m("if days > 1 and not st.givers[name] then", "if days > 0 and not st.givers[name] then",
   "No Hard Feelings is earned on the same day", _GRACE)

_CLEAN = _P + "a clean day is three favours returned and none left to run out, scored once it is over"
_m("if not Active() or why ~= nil then return end", "if not Active() then return end",
   "a favour let go for a reason spoils the day", _CLEAN)
_m("(score.expired or 0) == 0", "true", "a favour run out leaves the day clean", _CLEAN)
_m("local CLEAN_RETURNS = 3", "local CLEAN_RETURNS = 1", "one return makes a clean day", _CLEAN)
_m("Meet(st, BY_ID.week, at == nil, score.at)", "Meet(st, BY_ID.week, at == nil, time())",
   "a clean day is dated when it was scored", _CLEAN)

_m('''	if hour >= 5 and hour < 8 then Happened(st, "early") end
	if hour < 4 then Happened(st, "late") end
''', '''	if st.lastDay ~= day and hour >= 5 and hour < 8 then Happened(st, "early") end
	if st.lastDay ~= day and hour < 4 then Happened(st, "late") end
''', "the hour is asked of the day's first only", _P + "the hour counts on every buff, not only the day's first")

_CAL = _P + "a run of days goes by the calendar when the clocks change and the year ends"
_m("m.streak = gap == 1 and (m.streak or 0) + 1 or 1",
   "m.streak = last and Day((at or time()) - 86400) == last and (m.streak or 0) + 1 or 1",
   "a run of days counts back 24 hours", _CAL)
_m("return 365 * y + math.floor(y / 4)", "return 365 * y",
   "a leap day breaks the run", _CAL)
_m("if m < 3 then y, m = y - 1, m + 12 end", "if m < 3 then m = m + 12 end",
   "the year's end breaks the run", _CAL)

_SEED = _P + "the ledger's rows are counted oldest first, each as what it was and on its own day"
_m("if a.at ~= b.at then return a.at < b.at end\n		return a.order < b.order\n	end)\n	for _, one",
   "return a.order > b.order\n	end)\n	for _, one",
   "the ledger is read newest first", _SEED)
_m('	elseif row.kind == "given" and row.res then\n		Rescued(st, name, at)\n', "",
   "a resurrection in the ledger is a buff", _SEED)
_m('local unasked = not row.asked and row.to ~= "group"', 'local unasked = row.to ~= "group"',
   "a request in the ledger is a passer-by buffed unasked", _SEED)
_m("			Gave(st, name, row.key, at)\n			Returned", "			Returned",
   "a favour returned in the ledger is no buff given", _SEED)
_m('Credit(st, "groups", name, 1, at)', 'Credit(st, "groups", name, row.covered or 1, at)',
   "a group cast in the ledger counts people it does not name", _SEED)
_m('Raise(st, "widest", math.max(1, (tonumber(row.covered) or 1) - 1))', 'Raise(st, "widest", tonumber(row.covered) or 1)',
   "a group cast in the ledger reached you too", _SEED)
_m('Credit(st, "twoway", name, 1, row.at)', "local _ = row", "a buff back in the ledger is none", _SEED)
_m("if not n or today - n >= kept then st[field][day] = nil end", "",
   "the caps of every day are kept", _SEED)

_m("	if not at then return end\n", "	at = at or time()\n",
   "an old save read again is dated today", _P + "an old save read again dates nothing today")

_NAME = _P + "with no GUID to read, a character is told by its name"
_m('local id = type(guid) == "string" and guid or name', 'local id = type(guid) == "string" and guid or nil',
   "every character of a class shares a record without a GUID", _NAME)
_m("return characters[named] and named or key, name", "return key, name",
   "the record kept by name is lost once the GUID is read", _NAME)
_m("if type(st) == \"table\" and st.who == name and (st.class or class) == class then return other, name end", "",
   "a withheld GUID starts a second record", _NAME)

_PAINT = _P + "a count repaints the page only while it is on screen, once a frame"
_m("local page = A.OnScreen and A.OnScreen() and ns.RefreshOptionsDisplay", "local page = ns.RefreshOptionsDisplay",
   "a count repaints a closed window", _PAINT)
_m("if repaintDue or not Active() then return end", "if not Active() then return end",
   "every count of a frame repaints the page", _PAINT)

_m("if ha ~= hb then return hb end\n			if ha then return ByKind(a, b) end", "",
   "a hidden one sorts by the name it keeps secret", _P + "a hidden one sorts last by name, in any alphabet", _PAGE)

_COUNTS = _P + "buffs received and services count, and receiving is no day of good manners"
_m("local PASSIVE = { received = true, twoway = true, echoes = true }", "local PASSIVE = {}",
   "being buffed is a day of good manners", _COUNTS)
_m('		Collect(st, "people", name, "people")\n		if kind', '		if kind',
   "somebody served is nobody", _COUNTS)

_m('type(achievements) == "table" and type(achievements.Standing) == "function"',
   'type(achievements) == "table" and type(achievements.Totals) == "function"',
   "/manners debug asks for what the module no longer has",
   _P + "/manners debug says where this character stands", "Commands.lua")

_m("## DefaultState: disabled", "## DefaultState: enabled", "it ships switched on",
   _P + "it ships switched off", "Modules/Achievements/Manners_Achievements.toc")
_m("if ns.IsBuffKnown(buff) then learned[buff.key] = true end", "learned[buff.key] = true",
   "every family is told learned", _P + "the modules are told a class's buff families", "Modules.lua")

_m("		if not buff.pet then\n			keys[#keys + 1] = buff.key", "		if true then\n			keys[#keys + 1] = buff.key",
   "the imp's buff is one of the warlock's own", _P + "the modules are told a class's buff families", "Modules.lua")

# ------------------------------------------------ what the core tells, from each press
_R = "res: the cast for the group counts everybody it brought back"
_m("			for _, other in ipairs(others) do Rescued(st, other) end\n", "",
   "a mass resurrection counts one", _R)
_m("if res and res.IsSpell(source.spell) then row.res = true end", "",
   "the ledger's row does not say it was a resurrection", _R, "Ledger.lua")

_G1 = "groupbuffs: the achievements count everybody a group cast reached, and a refusal takes it back"
_m("if group and group.asked == true then", "if group then",
   "everybody in a group cast asked because one did", _G1)
_m("return true, request.keys ~= ASK.ANY and not request.generic, request.at",
   "return true, request.keys ~= ASK.ANY and not request.generic",
   "the modules are not told when they asked", _G1, "Requests.lua")
_m("			size = ns.GroupCastSize(S.current.groupCast),\n", "",
   "the modules are not told how many a group cast is for", _G1, "Prompt/Press.lua")
_G2 = "groupbuffs: the modules are told the size of the raid group it is for, and of the ready check"
_m("		sweep = S.current.sweep,\n", "", "the modules are not told of a ready check", _G2, "Prompt/Press.lua")
_m("if where == (cast.class or cast.where) then size = size + 1 end", "size = size + 1",
   "a raid group is the whole raid", _G2, "GroupBuffs.lua")

_m('	if pending.cure then ns.TellModules("Cure.Given", pending.name, pending.inGroup == true) end\n', "",
   "a cure is never told", "cures: a cure that went out is counted, and a refused one is taken back", "Clicks.lua")

_C = "cure-people: a cure in a fight is counted once it has gone out, for whoever it reached"
_m("		TellCured(spellId)\n", "", "a cure in a fight is never told", _C, "Modules/Combat/CureFight.lua")
_m("local mine = spellId == nil", "local mine = true", "any spell after the click is the cure", _C,
   "Modules/Combat/CureFight.lua")
_m('if not unit or unit == "player" or plain(UnitIsUnit(unit, "player")) == true then return end',
   "if not unit then return end", "a cure on yourself is counted", _C, "Modules/Combat/CureFight.lua")

_m('	ns.TellModules("Ask.Sent", entry.name, ofClass)\n', "", "a polite ask is never told",
   "ask: the modules hear whom a press asked", "Ask.lua")

_H = "raidsplit: another Manners user is told to the modules once, by a hello or a buff's word"
_m("	if not why then ns.ModulesMeet(plain(sender)) end\n", "	ns.ModulesMeet(plain(sender))\n",
   "a refused hello is told", _H, "Share.lua")
_m("if met[name] or ns.IsPlayerName(name) then return end", "if ns.IsPlayerName(name) then return end",
   "every hello is told", _H, "Share.lua")
_m("			ns.ModulesMeet(sender)\n", "", "a buff's word is never told", _H, "Favours.lua")
_m("local name = unit and ns.UnitFullName(unit) or Filed(sender)", "local name = unit and ns.UnitFullName(unit) or sender",
   "a passer-by's word keeps your own realm on their name",
   "raidsplit: a passer-by's word is told without your own realm on their name", "Share.lua")

_T = "thank11-fix: a thank-you answered with a thank is told to the modules once"
_m("		Answered(text, sender)\n", "", "a thank back is never told", _T, "Favours.lua")
_m("if text:sub(-#THANKS_YOU[i]) == THANKS_YOU[i] then", "if true then",
   "any emote of theirs is a thank back", _T, "Favours.lua")
_m("if now - at <= ANSWER_SECONDS and (name == sender", "if (name == sender",
   "a thank back counts however late", _T, "Favours.lua")
_m("(name == sender or ns.ShortName(name) == short\n				or ns.FirstName(name) == short)", "name == sender",
   "a thank back from another realm, sent without it, is nobody's",
   "thank11-fix: a thank back from another realm is theirs", "Favours.lua")

_S = "courtesy: a trade is a service given when it goes through"
_m('if name ~= "ERR_TRADE_COMPLETE" and', "if false and", "any line of the game ends the trade well", _S,
   "Modules/Services/Courtesy.lua")
_m("if plain(first) == 1 or plain(second) == 1 then Recount() end", "",
   "what was taken out of the trade is counted", _S, "Modules/Services/Courtesy.lua")
_m("		_G.C_Timer.After(1, function()\n			if given == mine then ForgetTrade() end\n		end)\n",
   "		if given == mine then ForgetTrade() end\n",
   "a trade closed before its line is forgotten", _S, "Modules/Services/Courtesy.lua")
_m("if set[name] and not same then", "if set[name] then", "one item is two kinds of service",
   "courtesy: the modules are told the kinds of service a class has", "Modules/Services/Courtesy.lua")
