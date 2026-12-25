# Regression mutations for the whole-app source audit.

S = "runscenarios.py"
R = "release-gates.py"

mutate("Prompt/Press.lua",
       "\t\t\tor (top.ask ~= nil) ~= (S.current.ask ~= nil)\n",
       "",
       "audit30: a buff press can change to an ask",
       expect="a displayed buff cannot turn into a whisper on the press", script=S)
mutate("Prompt/Press.lua",
       "\tif S.current and S.current.ask and named == S.current.name then\n",
       "\tif false and S.current and S.current.ask and named == S.current.name then\n",
       "audit30: a stale held ask is allowed",
       expect="a held ask cannot whisper to the other priest still on screen", script=S)
mutate("Modules.lua",
       "\t\tif enabled == (loaded[id] ~= nil) then\n"
       "\t\t\tpendingReload[id] = nil\n"
       "\t\telse\n"
       "\t\t\tpendingReload[id] = enabled\n"
       "\t\tend\n",
       "\t\tpendingReload[id] = enabled == (loaded[id] ~= nil) and nil or enabled\n",
       "audit30: false is written as a pending reload",
       expect="a module enabled and loaded is not left pending", script=S)
mutate("Modules.lua",
       "\tif pendingReload[id] == true then pendingReload[id] = nil end\n",
       "",
       "audit30: a loaded module stays pending",
       expect="a module enabled and loaded is not left pending", script=S)
mutate("Requests.lua",
       "\t\tif Qualified(request.name) and Qualified(name) then return SameName(request.name, name) end\n",
       "\t\tif false and Qualified(request.name) and Qualified(name) then return SameName(request.name, name) end\n",
       "audit30: qualified request names collapse to a first name",
       expect="serving a qualified request leaves another unpaired realm standing", script=S)
mutate("Favours.lua",
       "\t\t\t\tif not qualified and not capitalBefore(s) then return true end\n",
       "\t\t\t\tif not qualified then return true end\n",
       "audit30: a name at the end of another full name matches",
       expect="an explicit namesake does not suppress", script=S)
mutate("Favours.lua",
       "\t\t\t\tmine = type(own) == \"string\" and ns.SameName(realm, own)\n",
       "\t\t\t\tmine = true\n",
       "audit30: another realm's Mort counts as your emote",
       expect="thank11-fix: another player on a different realm is not your emote", script=S)
mutate("Commands.lua",
       "\t\t\telseif not own and whispering and SHARE_THANK[field.name] then\n",
       "\t\t\telseif not own and asking and SHARE_THANK[field.name] then\n",
       "audit30: pasted words replace active custom thanks",
       expect="thankown-fix: a settings paste cannot replace active custom thanks", script=S)
mutate("Share.lua",
       "\t\t\tif (not pinned or pinned.key == buff.key) and not buff.oneTarget\n",
       "\t\t\tif not buff.oneTarget\n",
       "audit30: a pinned-out buff is shared with peers",
       expect="raidsplit: a pinned spell is the only one announced to peers", script=S)
mutate("Options/Start.lua",
       "\t\t\tlocal info = (not pinned or pinned.key == buff.key)\n"
       "\t\t\t\tand ns.GroupBuffInfo(ns.db.profile, buff) or nil\n",
       "\t\t\tlocal info = ns.GroupBuffInfo(ns.db.profile, buff)\n",
       "audit30: a pinned-out buff is advertised in quick setup",
       expect="groupbuffs: a pin with no group version is not advertised in quick setup", script=S)
mutate("Ask.lua",
       "\t\tlocal group = entry.groupCast\n"
       "\t\tif group and type(group.members) == \"table\" then\n"
       "\t\t\tfor _, name in ipairs(group.members) do taken[name] = true end\n"
       "\t\tend\n",
       "",
       "audit30: a group cast's members can be asked too",
       expect="ask: members covered by a group cast are not asked as well", script=S)
mutate("Resurrect.lua",
       "\tif not inGroup and not (strangers and pointed) then return nil end\n",
       "\tif not inGroup and not strangers then return nil end\n",
       "audit30: any dead nameplate is a resurrection passer-by",
       expect="res: a dead nameplate is never treated as a pointed passer-by", script=S)
mutate("LedgerBox.lua",
       "\tlocal today = sum.casts or 0\n",
       "\tlocal today = (sum.returned or 0) + (sum.given or 0)\n",
       "audit30: requested casts are absent from today's box",
       expect="given-box: a requested buff counts today and the day rolls forward", script=S)
mutate("LedgerBox.lua",
       "\tif day ~= paintedDay then Box.Refresh() end\n",
       "\tif false then Box.Refresh() end\n",
       "audit30: the given box keeps yesterday after midnight",
       expect="given-box: a requested buff counts today and the day rolls forward", script=S)
mutate("Ledger.lua",
       "\t\tlocal oldCasts = Whole(today.casts) and today.casts\n"
       "\t\t\tor (today.given + math.max(0, Whole(today.returned) and today.returned or 0))\n",
       "\t\tlocal oldCasts = Whole(today.casts) and today.casts or 0\n",
       "audit30: an old ledger loses its same-day cast count",
       expect="given-box: an old same-day ledger keeps its previous cast count", script=S)
mutate("Core.lua",
       "\t\t\t\tif not castable and not pinned then\n"
       "\t\t\t\t\tlocal held, remaining, mine, _, seconds, caster = has(buff, opts)\n"
       "\t\t\t\t\tif held == false and caster == true then return nil, true end\n"
       "\t\t\t\t\tif held == true and (mine == true or mine == nil\n"
       "\t\t\t\t\t\tand ns.GaveSince(opts.name, buff.key, remaining, Length(buff, seconds))) then\n"
       "\t\t\t\t\t\treturn nil, true\n"
       "\t\t\t\t\tend\n"
       "\t\t\t\t\t-- \"Skip players another paladin has blessed\": one naming nobody\n"
       "\t\t\t\t\t-- that Manners did not see land is taken as theirs.\n"
       "\t\t\t\t\tif held == true and mine == nil and db.buff.leaveBlessed == true and not opts.asked then return nil, true end\n"
       "\t\t\t\tend\n",
       "",
       "audit30: narrowing Offer to stops an active blessing from covering",
       expect="a blessing held by Offer to is still coverage", script=S)

mutate("Prompt/Rows.lua",
       "\t\t\t\tplace = i + last - row.heldListed\n",
       "\t\t\t\tplace = i\n",
       "audit30: a growing above-list moves the hovered physical row",
       expect="an above-list click keeps its physical row as names are added", script=S)
mutate("Prompt/Rows.lua",
       "\t\tlocal entry = not pulling and clickable and data and data.entry or nil\n"
       "\t\tif pulling then\n",
       "\t\tlocal entry = clickable and data and data.entry or nil\n"
       "\t\tif false then\n",
       "audit30: row buttons stay visible at a pull",
       expect="a click on a name in a fight does nothing at all", script=S)
mutate("Modules/Combat/Placement.lua",
       "\t\t\t\tMover.Push(before)\n",
       "",
       "audit30: Reset all is not undoable",
       expect="Reset all is one undoable step and Discard restores every place", script=S)
mutate("Modules/Combat/Layout.lua",
       "\tif not cx and not bx then return cure or bf or prompt end\n",
       "\tif not cx and not bx then return bf or prompt end\n",
       "audit30: wards anchor beside a nearer button they cover",
       expect="combat-wards: the ward sits after the armed cure, never over it", script=S)
mutate("Modules/Combat/CureFight.lua",
       "\tif slot.index == 1 and PromptKeyForCure(Profile()) and type(GetBindingKey) == \"function\" then\n",
       "\tif slot.index == 1 and PromptKeyOn(Profile()) and type(GetBindingKey) == \"function\" then\n",
       "audit30: fight-key ownership removes the cure modifier",
       expect="a fight-key owner leaves the cure's Shift clause alone", script=S)
mutate("Modules/Combat/MomentsSense.lua",
       "\tlocal resource = which == \"power\" and \"mana\" or which\n"
       "\tlocal threshold = moments and moments[resource] or 20\n",
       "\tlocal threshold = moments and moments[which] or 20\n",
       "audit30: primary resource ignores the configured threshold",
       expect="generated friend, group, resource and own-aura signals read plain state", script=S)
mutate("Looks/Painted.lua",
       "\tif asked and asked > 0 then\n"
       "\t\tlocal most = ns.IconCeiling(p)\n"
       "\t\tlocal scale = math.max(0.5, math.min(1.25, math.min(asked, most) / math.min(30, most)))\n"
       "\t\tsize = math.min(2 * g.socketR * (reach or 1), size * scale)\n"
       "\tend\n",
       "\tif false and asked then size = math.min(size, asked) end\n",
       "audit30: painted icon size ignores the slider",
       expect="painted-glass: Icon size changes the live painting without leaving its socket", script=S)

mutate("Modules/Services/Courtesy.lua",
       "\t\tif kind and request.keys[key] and not Policy(name, set, State(request))\n",
       "\t\tif kind and request.keys[key]\n",
       "audit30: mixed courtesy fills a forbidden service",
       expect="a mixed request fills only a service whose source is on", script=S)
mutate("Modules/MyBuffs/Supplies.lua",
       "\tif not fresh or not fresh.buff or not current.buff\n"
       "\t\tor fresh.name ~= current.name or fresh.buff.key ~= current.buff.key then\n",
       "\tif false then\n",
       "audit30: a disabled supplies button stays armed",
       expect="disarms the separate button before the next scan", script=S)
mutate("Modules/Services/Courtesy.lua",
       "\t\t\tif removed and next(keys) == nil then table.remove(list, i) end\n",
       "\t\t\tif next(keys) == nil then table.remove(list, i) end\n",
       "audit30: suspended Services removes an ASK.ANY request",
       expect="suspending Services keeps a plain buff request", script=S)
mutate("Modules/Pets/Companion.lua",
       "\tfunction Beast.Live()\n"
       "\t\tif live() then return true end\n"
       "\t\treturn Wanted()\n"
       "\tend\n",
       "\tfunction Beast.Live()\n"
       "\t\tif live() then return true end\n"
       "\t\treturn Wanted() and OutGuid() ~= nil\n"
       "\tend\n",
       "audit30: first companion summon waits for a queue scan",
       expect="first summon greets without an earlier queue read", script=S)
mutate("Modules/Achievements/Achievements.lua",
       "\t\t\tlocal raised = undoable and resetUndo.raised or A.SwapRaised({})\n",
       "\t\t\tlocal raised = {}\n",
       "audit30: reset keeps transient wipe progress",
       expect="starting over clears the session's wipe history", script=S)
mutate("Modules/Achievements/Achievements.lua",
       "\t\t\tlocal old = undoable and resetUndo.old or db.characters[key]\n"
       "\t\t\tlocal raised = undoable and resetUndo.raised or A.SwapRaised({})\n",
       "\t\t\tlocal old = undoable and resetUndo.old or db.characters[key]\n"
       "\t\t\tlocal raised = A.SwapRaised({})\n",
       "audit30: a second reset loses the first Undo snapshot",
       expect="starting over twice still undoes the first reset", script=S)

mutate("tools/release.py",
       "    r = run([\"git\", \"tag\", \"-a\", tag, \"-m\", title, sha])\n",
       "    r = run([\"git\", \"tag\", \"-a\", tag, \"-m\", title])\n",
       "audit30: release tags the later HEAD",
       expect="the release tag did not target and verify the checked commit", script=R)
mutate("tests/selftest.py",
       "SUITES = (\"validate.py\", \"runharness.py\", \"release-gates.py\", \"runscenarios.py\")\n",
       "SUITES = (\"validate.py\", \"runharness.py\", \"runscenarios.py\")\n",
       "audit30: release gates have no clean baseline",
       expect="selftest has no clean baseline for release-gates.py", script=R)
mutate("tools/make_combat_actions.py",
       "    if client.missing:\n"
       "        raise RuntimeError(\"%s: combat action tables missing: %s\"\n",
       "    if False and client.missing:\n"
       "        raise RuntimeError(\"%s: combat action tables missing: %s\"\n",
       "audit30: missing action tables write a partial catalog",
       expect="missing combat tables generated a partial action catalog", script=R)
mutate("tools/make_combat_actions.py",
       "        \"local function Seen(categories, category)\",\n"
       "        \"\\tif not categories then return false end\",\n"
       "        \"\\tif categories[category] then return true end\",\n"
       "        \"\\tfor old in pairs(categories) do if not Split(old, category) then return true end end\",\n"
       "        \"\\treturn false\",\n"
       "        \"end\",\n",
       "        \"local function Seen() return false end\",\n",
       "audit30: the generated catalog collapses disjoint Flash Heal ranks",
       expect="generated combat rows collapsed distinct heal or duplicate defense variants", script=R)
