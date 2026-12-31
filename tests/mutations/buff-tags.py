# Issue 162, both editable boxes and private previews.
S = "runscenarios.py"
P = "buff-tags: "
OPT = "opt in and keep loose tokens"
MATCH = "literal alternatives and the outgoing spell"
WEIGHT = "both boxes weight only lines that fit"
WORDS = "read the right person once and handle hidden words"
IMPORT = "settings imports keep active wording and privacy"
PREVIEW = "private samples find another blessing and respect a pin"


def fault(path, old, new, label, check):
    mutate(path, old, new, P + label, expect=P + check, script=S)


def line(old, new, label, check):
    fault("Speech.lua", old, new, label, check)


fault("Core.lua", "buffTags = false,", "buffTags = true,", "the option starts on", OPT)
fault("Options/Window/Layout.lua", '\t\t\t\t\t"click.buffTags",\n', "",
      "the toggle is missing from the page", OPT)
line("if token and RESERVED[", "if false and token and RESERVED[",
     "a leading token swallowed as a tag", OPT)
line('tag:gmatch("[^/,]+")', 'tag:gmatch("[^,]+")', "only one alternative", MATCH)
line("spell:find(ns.FoldCase(word), 1, true)", "spell:find(ns.FoldCase(word))",
     "tags treated as patterns", MATCH)
line("spell = spell and ns.FoldCase(spell)", "spell = spell and spell:lower()",
     "accented capitals ignored", MATCH)
line("if tagged and #tagged < #fits", "if false and tagged and #tagged < #fits",
     "tagged lines lost among generic ones", WEIGHT)
line("if match then ctx[#pool] = true end", "", "only mixed lines get priority", WEIGHT)
line("if match then\n\t\t\t\t\t\t\ttagged", "if false then\n\t\t\t\t\t\t\ttagged",
     "mixed lines lose priority", WEIGHT)
line("if ctx[kind] then return ctx[kind] end", "", "race read for every row", WORDS)
line("ns.safecall(ns.UnitFullName, unit) == name", "true", "somebody else's race", WORDS)
line("ns.safecall(_G.UnitRace, ctx.unit)", "_G.UnitRace(ctx.unit)", "withheld race read raw", WORDS)
line("local group = entry.groupCast and not Returning(entry)", "local group = entry.groupCast",
     "a group cast overlooks who is owed", WORDS)
fault("Prompt/Macro.lua", "\t\tns.EntrySpellName(entry),\n", "",
      "a renamed spell keeps the old line", "a renamed spell re-arms its own line")
fault("Commands.lua", '\t\t["speech.buffTags"] = true,\n', "", "a paste turns tags off", IMPORT)
fault("Commands.lua", '\t\t["speech.mixedShare"] = true,\n', "", "a paste changes the share", IMPORT)
fault("Commands.lua", '\tlocal SHARE_ASK = {\n\t\t["speech.firstNameOnly"] = true,',
      '\tlocal SHARE_ASK = {', "a paste changes the name in a request", IMPORT)
fault("Commands.lua", '\t\t["speech.nameWho"] = true,\n', "", "a paste speaks names", IMPORT)
fault("Commands.lua", '\t\t["speech.thankOwn"] = true,\n\t\t["speech.nameWho"] = true,',
      '\t\t["speech.thankOwn"] = true,', "a paste whispers names", IMPORT)
line("ns.PinnedBuff() and { first } or ns.CastableBuffs()", "{ first }",
     "the first spell is the only sample", PREVIEW)
line("ns.PinnedBuff() and { first } or ns.CastableBuffs()", "ns.CastableBuffs()",
     "a preview ignores the pin", PREVIEW)
mutate("Options/Window/WidgetsPictures.lua", "if p.speech.buffTags then", "if false then",
       P + "unexpanded tags in the speech bubble", expect="tagged bubble says", script=S)
mutate("Options/Say.lua", "or not (p.thankWhisper and p.thankUnseen)", "or true",
       P + "no explanation for unseen thanks", expect="wrong emote hint", script=S)
line("db.sources.group and db.groupBuffs.use and ns.GroupBuffInfo(db, buff)", "ns.BuffInfo(buff)",
     "preview includes a disabled group spell", "previews respect group switches")
mutate("Speech.lua", "\t\tif ns.safecall(ns.UnitFullName, who.unit) ~= who.name then return false end\n", "",
       P + "a stale unit borrows a friend verdict", expect="a recycled nameplate names a stranger", script=S)
mutate("Options/Window/WidgetsPictures.lua", 'if sample and p.speech.channel == "WHISPER" then', 'if false then',
       P + "a whisper drops its first word", expect="whisper bubble says", script=S)
mutate("Options/Window/Widgets.lua", 'local MARK_X, MARK_Y = -15, 9', 'local MARK_X, MARK_Y = -8, 9',
       "buff-tags: the ribbon lies on the switch's words", expect='third-window: the ribbon of a changed setting is level with its words, in a gutter of its own', script=S)
fault("Options/Window/WidgetsChoice.lua", 'return row.item.layout and row.item.layout.placeholder or ""',
      'return ""', "edited lines leave a blank set", OPT)
