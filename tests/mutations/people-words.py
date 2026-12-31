# Mutations for Buffing: People, and Words (Options/Window/WidgetsCards.lua, WidgetsSpeech.lua,
# WidgetsPictures.lua, WindowFlow.lua and Options/Standing.lua). Caught by
# tests/scenarios/people-words.lua.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"
P = "people-words: "
CARDS = "Options/Window/WidgetsCards.lua"
SPEECH = "Options/Window/WidgetsSpeech.lua"
PICTURES = "Options/Window/WidgetsPictures.lua"
FLOW = "Options/Window/WindowFlow.lua"
PAGE = "Options/Window/WindowPage.lua"
LAYOUT = "Options/Window/Layout.lua"
STANDING = "Options/Standing.lua"


def _m(file, old, new, label, expect):
    mutate(file, old, new, P + label, expect=P + expect, script=S)


WHO = "who gets the buff is three cards, each writes its own switch, and nothing else on the page asks"
_m(CARDS, "\t\t\tcard:Look(on, card.off,", "\t\t\tcard:Look(true, card.off,", "a card is cloth whatever its switch says", WHO)
_m(LAYOUT, "\t\t\t\t\t\"who.emptyWarning\",\n\t\t\t\t\t\"who.asked\",\n", "\t\t\t\t\t\"who.emptyWarning\",\n\t\t\t\t\t\"general.quickWho\",\n\t\t\t\t\t\"who.asked\",\n",
   "a dropdown asks what the cards ask", WHO)
_m(LAYOUT, ".. \" \" .. L[\"Everyone near me\"],\n", ",\n", "the quick choice's name leads nowhere", WHO)

EMOTE = "the emote's bubble is the sentence of the emote in use, one of its own for each there is"
_m(SPEECH, "Emote(ns.db.profile.prompt.thankEmoteToken), COLOUR.EMOTE", "Emote(\"THANK\"), COLOUR.EMOTE", "the bubble thanks whatever the emote is", EMOTE)
_m(SPEECH, "\tMOO = L[\"{me} moos at {name}. Mooooooooooo.\"],\n", "", "an emote has no sentence", EMOTE)

LINE = "the line's bubbles are of the set chosen, or the player's own, and leave the name out where it is"
_m(PICTURES, "FirstOf(speech.phrases) or Pictures.Line(\"polite\")", "Pictures.Line(\"polite\")", "the bubble is always a polite line", LINE)
_m(PICTURES, "speech.nameWho == \"none\" and ns.WithoutName(row) or row", "speech.nameWho == \"never\" and ns.WithoutName(row) or row", "a name nobody says is in the bubble", LINE)
_m(PICTURES, "\tlocal own = FirstOf(speech.thankOwn, name)\n\tif own then return own end\n", "", "the player's own thank-you is not on its card", LINE)

ONE = "each way to say the line is on one card, and the two cards are the one control of it"
_m(SPEECH, "aloud:Look(now ~= \"WHISPER\" and not off, off)", "aloud:Look(now == \"SAY\" and not off, off)", "a yell is on neither card", ONE)
_m(SPEECH, "\tif HEARD[now] then loud = now end\n", "", "Out loud forgets which way it was", ONE)
_m(SPEECH, "\tif W.Off(row) or Bind()", "\tif Bind()", "a grey card writes", ONE)
_m("Options/Window/WidgetsChoice.lua", "if v[1] ~= row.leave then", "if true then", "the field on Out loud offers the whisper", ONE)
_m(PAGE, "\tif waits then return SwitchedOff(waits) and waits or nil end\n", "", "the search leads to grey cards", ONE)
_m(FLOW, "\tif not off.picture then\n", "\tif not off.says then\n", "a part with its cards draws no sentence while it is off", ONE)

RIBBON = "a set chosen is one change and lines written are one, and a card's ribbon stands at its name"
_m(PAGE, "~= \"roleplay\" and not LinesWritten()\n", "~= \"roleplay\"\n", "lines written count twice", RIBBON)
_m(CARDS, "\"BOTTOMLEFT\", card == cards[1] and -15 or -13, card.nameY)", "\"TOPLEFT\", 0, -4)", "a card's ribbon lies on its corner", RIBBON)

STANDS = "the finer points say how they stand, in the words of what is set"
_m(STANDING, "\tif #list == 2 then return", "\tif #list == 9 then return", "two things are not joined", STANDS)
_m(STANDING, "Add(f.skipSameClass, L[\"of my class\"])", "Add(false, L[\"of my class\"])", "a kind that is skipped goes unsaid", STANDS)
_m(STANDING, "return p.sources.owedClassBuffsOnly and", "return not p.sources.owedClassBuffsOnly and", "what counts as a favour is said the wrong way round", STANDS)
_m(LAYOUT, "fold = true, summary = Standing(\"Never\"), items", "fold = true, items", "the list does not say who is on it", STANDS)

WORDS = "my own words are the last row of the line's panel, and opened they have its width"
_m(FLOW, "\t\tif UI.SectionOpen(fold) then Alone(fold, p) else PutAway(fold) end\n", "\t\tif UI.SectionOpen(fold) then Alone(fold, p) end\n", "a shut fold leaves its rows on the page", WORDS)
_m(FLOW, "\t\tif #parts > 0 and sec.def.asRow and UI.AsFold(sec) then\n", "\t\tif false then\n", "a fold that is a row has a panel of its own", WORDS)
_m(STANDING, "\t\tif row:find(\"%S\") then n = n + 1 end\n", "\t\tn = n + 1\n\t\tif n == 2 then n = 3 end\n", "the lines are counted wrong", WORDS)

HOW = "how a switch stands is said after its words"
_m("Options/Window/Widgets.lua", "\t\tlocal at = math.ceil(W.Measure(label)) + 12\n", "\t\tlocal at = 12\n", "how it stands lies on the words", HOW)

BROKEN = "no word of a card's name is broken in two, and a bubble without spaces is broken where it must"
_m(CARDS, "\t\t\twhile size > 11 and W.Measure(self.name) > room do\n", "\t\t\twhile false do\n", "a long word is broken", BROKEN)
_m(PICTURES, "\tif fs.SetNonSpaceWrap then fs:SetNonSpaceWrap(wraps == true) end\n", "", "a line of Chinese runs out of its bubble", BROKEN)

FITS = "both pages fit the author's window, the cards of a row one height and their pictures' words never small"
_m(FLOW, "\t\t\trow.fill = high - air - under\n", "\t\t\trow.fill = e.path == \"click.thankEmote\" and 190 or high - air - under\n", "the cards of the two halves are not one height", FITS)
_m(PICTURES, "NAMES[who], x - 14, y, s + 28, 16,", "NAMES[who], x - 14, y, s + 28, 12,", "names under faces are small", FITS)
_m(CARDS, "{ friend = 132, party = 132,", "{ friend = 132, party = 532,", "the cards push the page past the window", FITS)
