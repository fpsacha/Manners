# Mutations for audit 41's gaps (25 December 2026): tests/scenarios/gaps41-press.lua.
#
# Run by tests/selftest.py with mutate() in scope. Each is a fault that no test
# noticed before these scenarios.

S = "runscenarios.py"
P = "gaps41-press: "

PET = "Modules/Pets/HunterPet.lua"
CARE = P + "Mend Pet goes by its switch, the city and the moment after a ride"
ANSWERS = P + "what the game answers about a pet is believed"
MOMENT = P + "a moment with the pet says what it is for"

mutate(PET, ('if beast.mend == true and not mendHeld and'), ('if not mendHeld and'),
       P + "Mend Pet is offered with its switch off", expect=CARE, script=S)
mutate(PET, ('if ns.Resting() == true and db.ownBuffs.inCities ~= true then return "resting" end'),
       ('if ns.Resting() == true then return "resting" end'),
       P + "pet care in a city never comes, whatever the setting", expect=CARE, script=S)
mutate(PET, ('if ns.Resting() == true and db.ownBuffs.inCities ~= true then return "resting" end'),
       ('if db.ownBuffs.inCities ~= true then return "resting" end'),
       P + "pet care off in cities is off everywhere", expect=CARE, script=S)
mutate(PET, ('\tif now < clock.settleUntil then return "settling" end'), ('\tif false then return "settling" end'),
       P + "pet care is offered while the pet is still coming back", expect=CARE, script=S)
mutate(PET, ('or event == "PLAYER_CONTROL_GAINED" or'), ('or'),
       P + "control given back settles nothing for the pet", expect=CARE, script=S)
mutate(PET, ('\telseif what == "alive" then'), ('\telseif false then'),
       P + "Revive stays up for a pet that is alive", expect=ANSWERS, script=S)
mutate(PET, ('event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED" then\n\t\treturn Cast(event, c)'),
       ('event == "UNIT_SPELLCAST_FAILED" then\n\t\treturn Cast(event, c)'),
       P + "a Revive cut off waits out its hold", expect=ANSWERS, script=S)
mutate(PET, ('\t\telseif spell == K.FEED[1] or spell == K.FEED[2] then'), ('\t\telseif spell == K.FEED[1] then'),
       P + "a meal under Feed Pet's other id is not counted", expect=ANSWERS, script=S)
mutate(PET, ('\telseif entry.care == "feed" then\n\t\tout[1]'), ('\telseif false then\n\t\tout[1]'),
       P + "Feed Pet's tooltip names no food", expect=ANSWERS, script=S)
mutate(PET, ('\t\t\tif moment and moment.kind == "share" then ns.MarkAttempted("?pet:feed", "beast:feed", K.NOT_NOW.feed) end\n\t\t\tAnswered()\n\t\tend\n\tend\n\tlocal db'),
       ('\t\t\tif moment then ns.MarkAttempted("?pet:feed", "beast:feed", K.NOT_NOW.feed) end\n\t\t\tAnswered()\n\t\tend\n\tend\n\tlocal db'),
       P + "a not now to any moment holds Feed Pet", expect=P + "letting a moment with the pet go leaves its feeding alone", script=S)
mutate(PET, ('\tif family and rec.family and rec.family ~= family then return end'), ('\tif false then return end'),
       P + "a rename gives one pet's memory to another", expect=P + "a rename is not another pet's", script=S)
mutate(PET, ('\t\tif entry.bond == "anniversary" then return'), ('\t\tif false then return'),
       P + "an anniversary does not say how long", expect=MOMENT, script=S)
mutate(PET, ('if entry.bond == "family" and m.unnamed then'), ('if entry.bond == "family" then'),
       P + "a pet with a name is asked for one", expect=MOMENT, script=S)

SRV = "Modules/Services/Courtesy.lua"
HIDDEN = P + "water for somebody whose level the game hides"
BOTH = P + "water given leaves the food asked for with it"
WORDS = P + "a service's tooltip and its name are its own"
PORTAL = P + "a portal waits for its rune, and for the game's word"
DEBUG = P + "/manners debug says what holds a service back"

mutate(SRV, ('\tif type(level) ~= "number" or level < 1 then level = nil end\n\t-- Never offered'),
       ('\tif type(level) ~= "number" then level = nil end\n\t-- Never offered'),
       P + "somebody far above you is too low for your water", expect=HIDDEN, script=S)
mutate(SRV, ('if type(level) ~= "number" or level < 1 then level = type(request)'), ('if type(level) ~= "number" then level = type(request)'),
       P + "nothing goes into a trade with somebody far above you", expect=HIDDEN, script=S)
mutate(SRV, ('\t\tif count == 1 then\n\t\t\taddon:Print('), ('\t\tif false then\n\t\t\taddon:Print('),
       P + "one stack in a trade is said as stacks", expect=HIDDEN, script=S)
mutate(SRV, ('\tif other and request.keys[other] and Both(MySet()) then'), ('\tif other and request.keys[other] then'),
       P + "water given answers the food too", expect=BOTH, script=S)
mutate(SRV, ('\t\tif key == "courtesy:food" then return L["asked for food -- conjure it first"] end\n'), (''),
       P + "food to conjure reads as a healthstone", expect=BOTH, script=S)
mutate(SRV, ('\telseif plan.stage == "summon" then\n\t\tout'), ('\telseif false then\n\t\tout'),
       P + "a summon's tooltip says nobody is targeted", expect=WORDS, script=S)
mutate(SRV, ('\telseif plan.stage == "targetcast" then\n\t\tout'), ('\telseif false then\n\t\tout'),
       P + "Slow Fall's tooltip says nobody is targeted", expect=WORDS, script=S)
mutate(SRV, ('\tif key == "courtesy:slowfall" then return L["Slow Fall"] end\n'), (''),
       P + "Slow Fall goes by another name", expect=WORDS, script=S)
mutate(SRV, ('\t\t\ton[#on + 1] = name == "portal" and L["portals"] or Noun("courtesy:" .. name)\n'), ('\n'),
       P + "debug names no service that is on", expect=WORDS, script=S)
mutate(SRV, ('\tif (ns.Flavour and ns.Flavour.flavour) == "camelot" then\n\t\tlocal check'), ('\tif false then\n\t\tlocal check'),
       P + "a portal the game gives without a rune is not offered", expect=PORTAL, script=S)
mutate(SRV, ('\tif (ns.Flavour and ns.Flavour.flavour) == "camelot" then\n\t\tlocal check'), ('\tif true then\n\t\tlocal check'),
       P + "a portal with no rune is offered on Classic Era", expect=PORTAL, script=S)
mutate(SRV, ('\t\tif not Usable(spell) then return nil, "unusable" end\n\t\treturn { stage = "cast"'),
       ('\t\treturn { stage = "cast"'),
       P + "a portal the game refuses is offered", expect=PORTAL, script=S)
mutate(SRV, ('\t\t\telseif verdict == "sight" then'), ('\t\t\telseif false then'),
       P + "debug does not say out of sight", expect=DEBUG, script=S)
mutate(SRV, ('\t\t\telseif verdict == "scope" then\n'), ('\t\t\telseif false then\n'),
       P + "debug does not say the source is off", expect=DEBUG, script=S)
mutate(SRV, ('\t\t\telseif verdict == "skipped" or verdict == "pressed" then\n'), ('\t\t\telseif verdict == "skipped" then\n'),
       P + "debug does not say pressed a moment ago", expect=DEBUG, script=S)
mutate(SRV, ('\t\t\tif not inGroup and ns.Ignored(unit) then'), ('\t\t\tif ns.Ignored(unit) then'),
       P + "a member on the ignore list is not served", expect=DEBUG, script=S)

RES = "Resurrect.lua"
DEAD = P + "a member who is offline, or met twice, is not raised twice"
mutate(RES, ('\tif not name or taken[name] then return nil end'), ('\tif not name then return nil end'),
       P + "your dead target in the party is two dead", expect=DEAD, script=S)
mutate(RES, ('\tif plain(UnitIsConnected(unit)) == false then return nil end\n\t-- Helping'), ('\t-- Helping'),
       P + "a dead member offline is offered a resurrection", expect=DEAD, script=S)
mutate(RES, ('\tif c.resting > 0 then'), ('\tif c.resting >= 0 then'),
       P + "debug says nobody rests", expect=DEAD, script=S)

CL = "Clicks.lua"
SENT = P + "another spell going out is said on the prompt, and a refusal keeps the favour on file"
SELF = P + "another spell going out over a buff on yourself is said"
OWNER = P + "a bar macro the player is still writing is left alone"

mutate(CL, ('\t\tns.pendingClick = nil\n\t\t-- The chat line\'s sentence, without colour codes: the sub-line is\n\t\t-- already tinted, and a nested one renders as literal text.\n\t\tShowOutcome('),
       ('\t\tns.pendingClick = nil\n\t\tlocal _ = ('),
       P + "another spell out over a press shows nothing", expect=SENT, script=S)
mutate(CL, ('\t\t\towed[settled.name] = settled.owed\n\t\tend\n\t\tSaveDebts()'), ('\t\t\towed[settled.name] = settled.owed\n\t\tend'),
       P + "a favour given back by a refusal is lost at a logout", expect=SENT, script=S)
mutate(CL, ('\tif self.db.profile.verbose and ns.lastClickTime and'), ('\tif ns.lastClickTime and'),
       P + "could not cast is said with chat switched off", expect=SENT, script=S)
mutate(CL, ('\t\tRewindClick(pending)\n\t\tShowOutcome("failed", pending.name, (why:'), ('\t\tRewindClick(pending)\n\t\tlocal _ = select(1, "failed", pending.name, (why:'),
       P + "another spell out over your own buff shows nothing", expect=SELF, script=S)
mutate(CL, ('if unanswered and debt and debt.at <= pending.at then'), ('if unanswered and debt then'),
       P + "a favour newer than the press waits as the old one does", expect=P + "a favour done while a press went unanswered is offered by name", script=S)
mutate(CL, ('\t\t\tif arg == "" or arg:find("[", 1, true) then return false end\n\t\t\ttargeted'), ('\t\t\tif arg:find("[", 1, true) then return false end\n\t\t\ttargeted'),
       P + "a /target with no name yet is written over", expect=OWNER, script=S)
mutate(CL, ('\t\t\tif spell == "" or spell:find('), ('\t\t\tif spell:find('),
       P + "a /cast with no spell yet is written over", expect=OWNER, script=S)
mutate(CL, ('if command and SPOKEN[command] and arg ~= "" and not'), ('if command and SPOKEN[command] and not'),
       P + "a /say with no words yet is written over", expect=OWNER, script=S)
mutate(CL, ('\t\telseif command == "use" and not targeted and arg == "[@player] item:211527" then'),
       ('\t\telseif not targeted and arg == "[@player] item:211527" then'),
       P + "an /equip of the bag is written over", expect=OWNER, script=S)
mutate(CL, ('\t\telseif command == "use" and arg:match("^item:%d+$") and OneOfMine('), ('\t\telseif arg:match("^item:%d+$") and OneOfMine('),
       P + "an /equip after your alt's name is written over", expect=OWNER, script=S)
mutate(CL, ('\t\t\t\tif after == "" or after == " " or after == "-" then return true end'), ('\t\t\t\tif after == "" or after == " " then return true end'),
       P + "an alt named with its realm is a stranger", expect=OWNER, script=S)

THANK = P + "a thank-you waits out a flight and a fight the lockdown has not caught"
LINE = P + "a favour's line is said however lately they were spoken to"
QUIET = P + "a party's silence and a raid's go by their own switch alone"
ASKED = P + "an ask stays with whoever was asked, and says how it goes out"
mutate("ThankPress.lua", ('\tif type(fighting) == "function" and plain(fighting("player")) == true then return true end'), (''),
       P + "a thank-you comes up in a fight", expect=THANK, script=S)
mutate("ThankPress.lua", ('\tif UnitOnTaxi and plain(UnitOnTaxi("player")) == true then return true end'), (''),
       P + "a thank-you comes up on a flight", expect=THANK, script=S)
mutate("Prompt/Macro.lua", ('\tif entry.reason == "owed" then return true end\n\tlocal at = spokeAt'), ('\tlocal at = spokeAt'),
       P + "a return is silent to somebody just spoken to", expect=LINE, script=S)
mutate("Speech.lua", ('\tif speech.quietInParty ~= true and speech.quietInRaid ~= true then return nil end'), ('\tif speech.quietInRaid ~= true then return nil end'),
       P + "Say nothing in a party does nothing alone", expect=QUIET, script=S)
mutate("Speech.lua", ('\tif speech.quietInParty ~= true and speech.quietInRaid ~= true then return nil end'), ('\tif speech.quietInParty ~= true then return nil end'),
       P + "Say nothing in a raid does nothing alone", expect=QUIET, script=S)
mutate("Ask.lua", ('if pointed or entry.name == Ask.lastName then'), ('if pointed then'),
       P + "an ask swaps between two people", expect=ASKED, script=S)
mutate("Ask.lua", ('\tif db.ask.channel == "SAY" then\n\t\tout'), ('\tif false then\n\t\tout'),
       P + "an ask in /say is told as a whisper", expect=ASKED, script=S)
mutate("Modules/Pets/Companion.lua", ('and other.priority > made.priority then at = i break'), ('then at = i break'),
       P + "a companion comes ahead of people", expect=P + "a companion's moment comes after somebody who buffed you", script=S)
mutate(PET, ('\tif event == "PLAYER_ENTERING_WORLD" then\n\t\tclock.settleUntil = now + K.SETTLE'), ('\tif event == "PLAYER_ENTERING_WORLD" then'),
       P + "Call Pet comes up behind every loading screen", expect=CARE, script=S)
mutate("Favours.lua", ('\t\t\t\tif plain(UnitExists(unit)) ~= true then return end\n\t\t\t\tif plain(UnitIsUnit(unit, "player")) == true then return end\n\t\t\t\tlocal isPlayer'),
       ('\t\t\t\tif plain(UnitExists(unit)) ~= true then return end\n\t\t\t\tlocal isPlayer'),
       P + "your own nameplate is a second possible caster", expect=P + "your own nameplate is nobody who could have buffed you", script=S)
