# The second bug pass of 21 December 2026 (five read-only reviewers, each claim read
# again against the code before it was fixed): every fault put back has to be caught by
# the scenario that names it. The scenarios sit with their subject, not in one file.
#
# Run by selftest.py with mutate() in scope.

S = "runscenarios.py"

# ------------------------------------------------ drawn on the screen
CARDS = "combat-placement: the cards follow the buff prompt's look, size and scale at the next scan"
mutate("Prompt/Panel.lua",
       "\tS.styleSerial = (S.styleSerial or 0) + 1\n",
       "",
       "second-pass: the combat cards never hear of a new look or size",
       expect=CARDS, script=S)
mutate("Modules/Combat/Moments.lua",
       "\tlocal _, half = Moments.Around()\n",
       "\tlocal half = R.button and R.button:GetHeight() / 2\n",
       "second-pass: the row's start by the prompt's unscaled height",
       expect="combat-placement: beside a scaled buff prompt the row still starts just above it", script=S)
NUDGE = "move-mode: a nudge or a new scale of the buff prompt leaves the cards in the move"
mutate("Modules/Combat/Moments.lua",
       "\t\t\t\tif not previewing then\n\t\t\t\t\tchanged = true\n\t\t\t\telseif not InCombatLockdown() then\n",
       "\t\t\t\tif true then\n\t\t\t\t\tchanged = true\n\t\t\t\telseif not InCombatLockdown() then\n",
       "second-pass: a nudge of the prompt ends the cards' move",
       expect=NUDGE, script=S)
mutate("Modules/Combat/Moments.lua",
       "\t\t\t\t\tif not SameShape(db.prompt) then ns.Guard(\"combat prompt look\", Moments.Restyle) end\n",
       "",
       "second-pass: a new scale never reaches the cards being moved",
       expect=NUDGE, script=S)
LEFT = "move-editor: break free attached at the prompt's left leaves the other fight buttons clear of the prompt"
mutate("Modules/Combat/Layout.lua",
       "\tif x and not RightClear(profile, x, y, rows or 1) then return nil end\n\treturn button\n",
       "\treturn button\n",
       "second-pass: the cure hangs over the prompt, right of break free",
       expect=LEFT, script=S)
mutate("Modules/Combat/Layout.lua",
       "\tif cure and RightClear(profile, cx, cy, 2) and not",
       "\tif cure and not",
       "second-pass: a ward hangs over the prompt, right of the cure",
       expect=LEFT, script=S)
mutate("Modules/Combat/Layout.lua",
       " and not (cure and Over(bx + step, by, cx, cy, rows)) then return bf end\n",
       " then return bf end\n",
       "second-pass: a ward lies on the cure, right of break free",
       expect=LEFT, script=S)
mutate("Modules/Combat/Placement.lua",
       "\t\tstood = CureStands()\n",
       "",
       "second-pass: a drag of break free leaves the cure where the drag took it",
       expect="move-editor: attaching break free leaves the cure where it stands", script=S)
mutate("Modules/Combat/Placement.lua",
       "\t\tstood = nil\n\t\tdef.module().Replace()\n",
       "\t\tKeepCure()\n\t\tdef.module().Replace()\n",
       "second-pass: a drag given up gives the cure a place",
       expect="move-editor: attaching break free leaves the cure where it stands", script=S)
mutate("Modules/Combat/Placement.lua",
       "\t\telse\n\t\t\tKeepCure()\n\t\t\tLayout.AttachSet(def.key, side)\n",
       "\t\telse\n\t\t\tLayout.AttachSet(def.key, side)\n",
       "second-pass: attaching break free drags the cure along",
       expect="move-editor: attaching break free leaves the cure where it stands", script=S)
mutate("Modules/Combat/Placement.lua",
       "\tif Layout.AttachGet(\"@breakfree\") or Layout.AttachGet(\"@cure\") then ReplaceFight() end\n",
       "",
       "second-pass: a wider prompt grows over an attached fight button",
       expect="move-editor: an attached fight button keeps to the prompt's side when the prompt is made wider", script=S)
OFF = "move-mode: switched off by "
mutate("Prompt/Refresh.lua",
       "\tif not db.enabled and ns.PromptMove then ns.PromptMove.Off() end\n",
       "",
       "second-pass: switching Manners off leaves the move up",
       expect=OFF, script=S)
mutate("Prompt/Move.lua",
       "\treturnPage = nil\n\tMover.Close()\n\tStopAll()\n\tlocal p = ns.db.profile.prompt\n",
       "\treturnPage = nil\n\tMover.Close()\n\tlocal p = ns.db.profile.prompt\n",
       "second-pass: switching off leaves the fight buttons' boxes up",
       expect=OFF, script=S)
mutate("Looks/Painted.lua",
       "\tlocal up = Painted.KeyShown(look) and Looks.KeyActs(look.kit)\n",
       "\tlocal up = Painted.KeyShown(look)\n",
       "second-pass: a blank keycap over an unlocked prompt",
       expect="painted: the keycap goes with its letter where a press does nothing", script=S)
mutate("Looks/Looks.lua",
       "\tif type(current) == \"table\" and current.thank ~= nil then return true end\n",
       "",
       "second-pass: the key left off a prompt that thanks at a press",
       expect="thankpress: the look draws the key over a thank, which the press sends", script=S)
mutate("Modules/MyBuffs/Supplies.lua",
       "\tif before ~= entry.buff.key and tip and tip:IsOwned(button) then OnEnter(button) end\n",
       "",
       "second-pass: the consumables tooltip keeps the last item",
       expect="supplies: the tooltip under a mouse at rest follows the item", script=S)
mutate("Modules/MyBuffs/Supplies.lua",
       "\t\tif not joined then\n\t\t\tbutton:Hide()\n\t\t\treturn\n\t\tend\n",
       "",
       "second-pass: the consumables bag is up in Edit Mode",
       expect="editmode: the consumables button promises no drag in the game's Edit Mode", script=S)
mutate("Modules/Combat/MendPet.lua",
       "\tif fadeTo == 0 and _G.GameTooltip and _G.GameTooltip:IsOwned(button) then _G.GameTooltip:Hide() end\n",
       "",
       "second-pass: Mend Pet's tooltip hangs over nothing",
       expect="fightbuttons: mend pet's tooltip goes as the button fades under a mouse at rest", script=S)
mutate("Modules/Combat/BreakFree.lua",
       "\t\tif _G.GameTooltip and _G.GameTooltip:IsOwned(button) then _G.GameTooltip:Hide() end\n",
       "",
       "second-pass: break free's tooltip hangs over nothing",
       expect="fightbuttons: will of the forsaken's tooltip goes as the button fades under a mouse at rest", script=S)
mutate("Ledger.lua",
       "\tif GameTooltip:IsOwned(row) then RowTooltip(row) end\n",
       "",
       "second-pass: the ledger's tooltip stays on the last person",
       expect="ledger: the tooltip under a mouse at rest follows the row as the list scrolls", script=S)

# ------------------------------------------------ the first pass's own faults
mutate("Modules/Combat/Moments.lua",
       "\tlocal stop = row.stop and (slot.id == nil or ns.CastMs(slot.id) == 0) and \"/stopcasting\\n\" or \"\"\n",
       "\tlocal stop = row.stop and \"/stopcasting\\n\" or \"\"\n",
       "second-pass: a second press of a heal's card cuts the heal",
       expect="racials: Gift of the Naaru stops a cast under way before it goes out, never its own", script=S)
SKIP = "mage-scrolls: a short skip made while the scroll is used outlives the cast cut short"
mutate("Queue.lua",
       "\t\tlocal key = name .. \"\\0\" .. buffKey\n\t\tlocal standing = tried[key]\n\t\tif Skipped(key) then return end\n"
       "\t\tlocal db = addon.db and addon.db.profile\n\t\tlocal retry = (db and db.timing.retryCooldown) or 12\n"
       "\t\tif standing and standing > GetTime() + retry then return end\n",
       "\t\tlocal key = name .. \"\\0\" .. buffKey\n\t\tlocal standing = tried[key]\n"
       "\t\tlocal db = addon.db and addon.db.profile\n\t\tlocal retry = (db and db.timing.retryCooldown) or 12\n"
       "\t\tif standing and standing > GetTime() + retry then return end\n",
       "second-pass: a short skip is cut with the cast",
       expect=SKIP, script=S)
mutate("Queue.lua",
       "\t\treturn at ~= nil and at == tried[key]\n",
       "\t\treturn at ~= nil\n",
       "second-pass: a press after a skip is never cut back",
       expect=SKIP, script=S)
WARD = "combat-wards: a hit during your own cast brings the ward up as the cast ends"
mutate("Modules/Combat/Wards.lua",
       "\t\tif due then ns.Guard(\"reactive wards\", Judge, due, dueAt) end\n",
       "",
       "second-pass: a hit during a cast is forgotten",
       expect=WARD, script=S)
mutate("Modules/Combat/Wards.lua",
       "\tif active ~= key or type(left) ~= \"number\" or left > DUE_SECONDS then Hush() end\n",
       "\tHush()\n",
       "second-pass: a ward button up goes down at a hit in a cast",
       expect=WARD, script=S)
mutate("Modules/Combat/Wards.lua",
       "\tif active ~= key or type(left) ~= \"number\" or left > DUE_SECONDS then Hush() end\n",
       "\tif active ~= key or type(left) ~= \"number\" or left > worth then Hush() end\n",
       "second-pass: cast after cast takes a ready ward's button down",
       expect=WARD, script=S)
mutate("Prompt/Move.lua",
       "\t\tif d.spec.follow and d.spec.restore then d.spec.restore() end\n",
       "",
       "second-pass: a click on break free is remembered as a drag",
       expect="move-editor: attaching break free leaves the cure where it stands", script=S)
mutate("Modules/Combat/Wards.lua",
       "\tlocal worth = DUE_SECONDS - (GetTime() - at)\n",
       "\tlocal worth = DUE_SECONDS\n",
       "second-pass: a hit is remembered through cast after cast",
       expect=WARD, script=S)
mutate("Modules/Combat/Wards.lua",
       "local DUE_SECONDS = 6\n",
       "local DUE_SECONDS = 600\n",
       "second-pass: an old hit brings the ward up after its cooldown",
       expect=WARD, script=S)
mutate("Hints.lua",
       "\tif unnamed and db.profile.prompt.thankUnseen ~= true then\n",
       "\tif false then\n",
       "second-pass: told of /thank alone, for somebody the game does not name",
       expect="favour-caster: nothing learned to give back is said instead (", script=S)
mutate("Ask.lua",
       "\telseif Ask.heldAsked then\n",
       "\telseif false then\n",
       "second-pass: somebody asked a moment ago reads as nobody",
       expect="ask-now: somebody asked a moment ago is not nobody", script=S)
WELL = "services-utilities: with the Soulwell cooling down no shard goes on a stone each"
mutate("Modules/Services/Courtesy.lua",
       "\tif held then return nil, held, heldItem end\n",
       "",
       "second-pass: a shard on a stone each while the Soulwell stands",
       expect=WELL, script=S)
mutate("Modules/Services/Courtesy.lua",
       "\t\t\tVANILLA_STONES), cast = 29893, castReagent = SOUL_SHARD, reagent = SOUL_SHARD, helpers = 2, castLevel = 60 },\n",
       "\t\t\tVANILLA_STONES), cast = 29886, reagent = SOUL_SHARD },\n",
       "second-pass: Burning Crusade's Soulwell by its effect's id, which nobody knows",
       expect=WELL, script=S)

RITUAL = "services-utilities: no Soulwell where two cannot call it, nor for somebody too low for its stone"
mutate("Modules/Services/Courtesy.lua",
       "(plain(GetNumGroupMembers and GetNumGroupMembers()) or 0) <= kind.helpers then casts = false end\n",
       "false then casts = false end\n",
       "second-pass: the Soulwell offered in a party of two",
       expect=RITUAL, script=S)
mutate("Modules/Services/Courtesy.lua",
       "theirs < kind.castLevel then casts = false end\n",
       "false then casts = false end\n",
       "second-pass: the Soulwell offered to somebody too low for its stone",
       expect=RITUAL, script=S)
mutate("Ask.lua",
       "\t-- (AskedLately): by the one this asks for, not by one before a snooze.\n\tAsk.heldAsked = false\n",
       "",
       "second-pass: snoozed, it speaks of who a scan long over asked",
       expect="ask-now: somebody asked a moment ago is not nobody", script=S)

# ------------------------------------------------ settings and the options window
STRING = "settings-fix: a settings string carries the actions switched on in a fight"
mutate("Commands.lua",
       "pair:match(\"^([%w_%.%-]+)=(.*)$\")",
       "pair:match(\"^([%w_%.]+)=(.*)$\")",
       "second-pass: a string holding a fight action is called damaged",
       expect=STRING, script=S)
mutate("Commands.lua",
       "\t\t\t\telseif name:find(\"^moments%.[%w_%-]+$\") then\n",
       "\t\t\t\telseif false then\n",
       "second-pass: a fight action read without Combat is called a newer version's",
       expect=STRING, script=S)
mutate("Commands.lua",
       "\t\t\tprofile.moments.combatPromptSizeSet = true\n",
       "",
       "second-pass: a combat prompt size of 100 arrives as 150",
       expect=STRING, script=S)
mutate("Commands.lua",
       "then kept.thanks = true end\n",
       "then kept.words = true end\n",
       "second-pass: kept thank-you lines are told as kept speaking lines",
       expect="thankown-fix: a paste that keeps the thank-you lines says that, not that speaking is on", script=S)
ROGUE = "menupass-fight: a rogue with no prompt can turn on Kick and set the combat prompt"
mutate("Options/Look.lua",
       "\t\t\t\tand not (type(learned) == \"table\" and (learned.n or 0) > 0)\n",
       "",
       "second-pass: a rogue has none of the fight's switches",
       expect=ROGUE, script=S)
mutate("Options/Who.lua",
       " and not key:find(\"^beastCompanion\") and not key:find(\"^ownSpell\") then\n",
       " and not key:find(\"^beastCompanion\") then\n",
       "second-pass: a rogue cannot add a spell of his own",
       expect=ROGUE, script=S)
mutate("Options/Who.lua",
       " and not key:find(\"^beastCompanion\") and not key:find(\"^ownSpell\") then\n",
       " and not key:find(\"^ownSpell\") then\n",
       "second-pass: a class with no prompt has no companion moments",
       expect="companion: a class with no prompt reaches its switch on the Pets page", script=S)
TOWN = "townhold: Only in cities and inns stays live while it holds anybody back"
mutate("Options/Shared.lua",
       "\treturn f.restingOnly ~= true and f.quietInTowns == true\n",
       "\treturn f.quietInTowns == true\n",
       "second-pass: Only in cities and inns, ticked and in force, cannot be taken off",
       expect=TOWN, script=S)
mutate("Options/Shared.lua",
       "\t\tand f.quietInTownsWhere ~= \"cities\" and f.quietInTownsWhere ~= \"inns\"\n",
       "",
       "second-pass: Only in cities and inns greyed with offers held in cities alone",
       expect=TOWN, script=S)
mutate("Options/Launcher.lua",
       "\tlocal other = not ownOnly and ns.caps.anyKnown ~= true and not ns.OwnBuffsLive() and OtherWork()\n",
       "\tlocal other = not ownOnly and not ns.OwnBuffsLive() and OtherWork()\n",
       "second-pass: every buff switched off is said to be no trouble",
       expect="res: the launcher watches for a class with nothing but its resurrection", script=S)
mutate("Options/Launcher.lua",
       "\tlocal other = not ownOnly and ns.caps.anyKnown ~= true and not ns.OwnBuffsLive() and OtherWork()\n",
       "\tlocal other = not ownOnly and not HasClassBuffs() and not ns.OwnBuffsLive() and OtherWork()\n",
       "second-pass: a shaman who has learned no buff has nothing to do",
       expect="res: the launcher watches for a class with nothing but its resurrection", script=S)
mutate("Options/Launcher.lua",
       "\telseif not other and not HasClassBuffs() and ns.AskLive and ns.AskLive() then\n",
       "\telseif not HasClassBuffs() and ns.AskLive and ns.AskLive() then\n",
       "second-pass: mounted, a monk is said to be watching",
       expect="res: the launcher watches for a class with nothing but its resurrection", script=S)
mutate("Options/Launcher.lua",
       "askwatch = true, otherwatch = true }",
       "askwatch = true }",
       "second-pass: Diagnostics takes the monk's line for a hold",
       expect="res: the launcher watches for a class with nothing but its resurrection", script=S)
mutate("Options/Launcher.lua",
       "\treturn (ns.caps.res and ns.Resurrect ~= nil and ns.Resurrect.Wanted())\n\t\tor",
       "\treturn false\n\t\tor",
       "second-pass: Nothing to do, said over a prompt that raises the dead",
       expect="res: the launcher watches for a class with nothing but its resurrection", script=S)
mutate("Commands.lua",
       "\t\tif ns.OwnSpells and ns.ModuleActive(\"mybuffs\") then\n",
       "\t\tif ns.OwnSpells then\n",
       "second-pass: /manners spell promises a reminder with its module off",
       expect="ownspell: /manners spell names the module while Manners: My Buffs is off", script=S)
mutate("Modules.lua",
       "\t\tif type(ns.OptionsOpen) == \"function\" and ns.OptionsOpen() then\n",
       "\t\tif false then\n",
       "second-pass: a profile reset throws the window onto Home",
       expect="modules: the chooser never takes a player off the page they are on", script=S)
mutate("Options/Start.lua",
       "\t\t\t\t\t\tif not api:IsModuleEnabled(id) then return text end\n",
       "",
       "second-pass: the chooser says every module is on",
       expect="menu-home: the modules' chooser stands open on Home while it waits, and only then", script=S)
mutate("Modules/MyBuffs/Options.lua",
       "disabled = function() return not S().self or pick() ~= \"auto\" end,\n"
       "\t\t\t\t\tget = function() return ns.db.profile.ownBuffs.furyGroup == true end,\n",
       "disabled = function() return pick() ~= \"auto\" end,\n"
       "\t\t\t\t\tget = function() return ns.db.profile.ownBuffs.furyGroup == true end,\n",
       "second-pass: Righteous Fury's own choice is live with every reminder off",
       expect="own: a reminder's own choices are greyed with all the reminders off", script=S)

# ------------------------------------------------ against Blizzard's own code
mutate("Clicks.lua",
       "\t\treturn type(text) == \"function\" and plain(text(slot)) == MACRO_NAME\n",
       "\t\treturn false\n",
       "second-pass: the macro's key is lost while the macro shows a spell",
       expect="fightkey: bar key: the macro on slot 3 gives its key (ACTIONBUTTON3) to the fight key", script=S)
mutate("Modules/Combat/FightKey.lua",
       "local ok, _, _, offset, count, guild, other = pcall(_G.GetSpellTabInfo, tab)",
       "local ok, _, _, offset, _, count, guild, other = pcall(_G.GetSpellTabInfo, tab)",
       "second-pass: the older clients' spellbook is never listed",
       expect="fightkey: the older clients' spellbook is listed too", script=S)
mutate("Ask.lua",
       "\t\tif near == nil or checked == nil then\n\t\t\tif not Near(unit) then return nil end\n",
       "\t\tif near == nil or checked == nil then\n\t\t\treturn nil\n",
       "second-pass: a group member whose range is hidden is never asked",
       expect="ask: somebody in your group is asked, and the tooltip says what the press will say", script=S)
mutate("Ask.lua",
       "\t\tif near == nil or checked == nil then\n\t\t\tif not Near(unit) then return nil end\n",
       "\t\tif near == nil or checked == nil then\n\t\t\tif false then return nil end\n",
       "second-pass: a far group member whose range is hidden is asked",
       expect="ask: somebody in your group is asked, and the tooltip says what the press will say", script=S)
mutate("Modules/Pets/HunterPet.lua",
       "\t\t\tunit = plain(unit)\n\t\t\tif unit == nil then\n\t\t\t\tst.dirty, st.auraDirty = true, true\n\t\t\t\treturn\n\t\t\tend\n",
       "",
       "second-pass: a hidden aura event of the pet's is compared and dropped",
       expect="hunterpet: an aura event whose token is hidden has the pet read again, and is never compared", script=S)
mutate("Modules/Combat/CureFight.lua",
       "\tunit = plain(unit)\n\tif unit == nil then\n",
       "\tif unit == \"player\" and false then\n",
       "second-pass: the cure button compares a hidden aura event's token",
       expect="retail-fix: the cure button and the pet never compare a secret aura event's token", script=S)
LOSS = "wotfneed: the added event index exposes sleep before the active count"
mutate("Modules/Combat/BreakFree.lua",
       "\t\tlocal index = plain(spare)\n",
       "\t\tlocal index = plain(unit)\n",
       "second-pass: the loss of control's index read off its first argument",
       expect=LOSS, script=S)
mutate("Modules/Combat/BreakFree.lua",
       "\t\tif who ~= nil and who ~= \"player\" then return end\n",
       "",
       "second-pass: a creature's loss of control taken for yours",
       expect=LOSS, script=S)
SENSE = "combat-actions:"
mutate("Modules/Combat/MomentsSense.lua",
       "\tif slot.castAt and GetTime() - slot.castAt < (slot.row.lasts or Sense.HELD_SECONDS) and Sense.MaybeHidden(slot.id) then\n",
       "\tif false then\n",
       "second-pass: a hidden shield just cast is asked for again",
       expect="a shield just cast is asked for again where the game hides it", script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "Sense.HELD_SECONDS = 30\n",
       "Sense.HELD_SECONDS = 3000\n",
       "second-pass: a hidden shield is never asked for again",
       expect="half a minute on it is never asked for again", script=S)
SAME = "interrupt-immune: with the creature's name hidden too, the memory is of this target"
mutate("Modules/Combat/MomentsSense.lua",
       "\treturn \"this target \" .. Sense.targets\n",
       "\treturn nil\n",
       "second-pass: no memory of a creature whose name is hidden",
       expect=SAME, script=S)
mutate("Modules/Combat/Moments.lua",
       "\t\tSense.targets = Sense.targets + 1\n",
       "",
       "second-pass: the next hidden target pays for the last one",
       expect=SAME, script=S)
mutate("Resurrect.lua",
       "\tlocal pointed = unit == \"target\" or unit == \"focus\" or unit == \"mouseover\"\n\t\tor plain",
       "\tlocal pointed = plain",
       "second-pass: a dead passer-by under the cursor is compared with the cursor",
       expect="res: a dead passer-by under the cursor is offered where the game compares no such pair", script=S)
mutate("Queue.lua",
       "\t\treturn unit ~= first[full] and plain(UnitIsUnit(unit, first[full])) ~= true\n",
       "\t\treturn plain(UnitIsUnit(unit, first[full])) ~= true\n",
       "second-pass: a pet's nameplate is compared with itself",
       expect="strangerpets: a pet on a nameplate is offered where the game compares no two nameplates", script=S)
mutate("Modules/Pets/Options.lua",
       "\t\t\t\tif not ns.Beast.HealthHidden() then return text end\n",
       "\t\t\t\tif true then return text end\n",
       "second-pass: nothing says why Mend Pet after a fight stays quiet",
       expect="hunterpet: what goes by health says so where the game hides it", script=S)

# ------------------------------------------------ the core
FAVOUR = "offergroup: a passer-by's favour with the buff offered to "
mutate("Favours.lua",
       "\t\t\tmeOnly = not anyway and db.buff.meOnly or nil,\n\t\t\tgroupHeld = db.buff.groupHeld,\n",
       "\t\t\tmeOnly = not anyway and db.buff.meOnly or nil,\n",
       "second-pass: a favour promised to a passer-by with the buff held to your group",
       expect=FAVOUR, script=S)
mutate("Favours.lua",
       "\t\t\tmeOnly = not anyway and db.buff.meOnly or nil,\n\t\t\tgroupHeld = db.buff.groupHeld,\n",
       "\t\t\tgroupHeld = db.buff.groupHeld,\n",
       "second-pass: a favour promised with the buff held to yourself",
       expect=FAVOUR, script=S)
mutate("Favours.lua",
       "\t\treturn judging ~= nil and ns.UnitFullName(\"target\") == judging and db.buff.toTarget or nil\n",
       "\t\treturn nil\n",
       "second-pass: your target's favour let go with the buff offered to your target",
       expect="offergroup: your target's favour, with the buff also offered to your target", script=S)
mutate("Favours.lua",
       "\t\t\tTellLedger(\"Received\", seen, heldBack and \"held\" or true)\n",
       "\t\t\tTellLedger(\"Received\", seen, true)\n",
       "second-pass: the ledger says no use to them, where Offer to held it",
       expect=FAVOUR, script=S)
mutate("Buffs.lua",
       "oneTarget = true, alone = true, neverSelf = true, cooldown = true, gift = \"fearward\" },\n\t},\n\n\tDRUID = {\n\t\t-- 5% stats",
       "oneTarget = true, neverSelf = true, cooldown = true, gift = \"fearward\" },\n\t},\n\n\tDRUID = {\n\t\t-- 5% stats",
       "second-pass: Mists' Fear Ward taken for a buff of the whole group",
       expect="fearward: on Mists it is the tank's alone", script=S)
mutate("Buffs.lua",
       "\t[974] = 50, [32593] = 60, [32594] = 70,\n",
       "",
       "second-pass: Earth Shield's best rank on a tank too low for it",
       expect="downrank: Earth Shield goes out at a rank the tank can take", script=S)
mutate("Core.lua",
       "\t\t\t\t\t\tif not ns.IsSkipped(me, spell.key, now) then return spell, \"best\" end\n",
       "\t\t\t\t\t\tif true then return spell, \"best\" end\n",
       "second-pass: a skipped elixir holds the others back",
       expect=": one you skip makes way for the next you ticked", script=S)
mutate("Core.lua",
       "\t\t\t\t\t\tif not ns.IsSkipped(me, spell.key, now) then return spell, \"best\" end\n",
       "\t\t\t\t\t\tif not ns.IsBlocked(me, spell.key, now) then return spell, \"best\" end\n",
       "second-pass: a pressed elixir brings up the next while it is drunk",
       expect=": one you skip makes way for the next you ticked", script=S)
mutate("Core.lua",
       "\t\t\t\t\tif ok and on == nil and ns.GoneWithDeath(\"own:\" .. spell.family.key, spell.family.throughDeath) then on = false end\n",
       "",
       "second-pass: ticked elixirs are never offered after a hidden death",
       expect="elixir-pair: after a death where the game hides your auras, a ticked elixir is offered again", script=S)
mutate("Clicks.lua",
       "\t\tif own and own.family and NamesYou(to) then ns.NoteCastSinceDeath(\"own:\" .. own.family.key) end\n",
       "\t\tif own and own.family then ns.NoteCastSinceDeath(\"own:\" .. own.family.key) end\n",
       "second-pass: your own spell cast on somebody else counts as yours",
       expect="bg-selfname: an own spell cast on somebody else is no recast of yours", script=S)
mutate("Core.lua",
       "\t\tif type(name) == \"string\" then return type(profiles[name]) == \"table\" end\n",
       "\t\tif type(name) == \"string\" and type(profiles[name]) == \"table\" then return true end\n",
       "second-pass: a profile only just made counts as an old one",
       expect="modules migration: a profile AceDB has only just made is no profile from before the modules", script=S)
