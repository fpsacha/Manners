# Mutations for the exact, opt-in Services casts and their zero-work gates.

S = "runscenarios.py"

mutate("Modules/Services/Courtesy.lua",
       "\t\tif kind.targeted then\n\t\t\tlocal up = Carries(unit, kind)\n\t\t\tif up == nil then return nil, \"read\" end\n\t\t\tif up then return nil, \"up\" end\n",
       "\t\tif kind.targeted then\n\t\t\tlocal up = Carries(unit, kind)\n\t\t\tif up == nil then return nil, \"read\" end\n\t\t\tif false then return nil, \"up\" end\n",
       "services-utilities: a service is offered over its aura",
       expect="services-utilities: explicit utility requests prove target, aura, range, reagent and cooldown",
       script=S)

mutate("Modules/Services/Courtesy.lua",
       "\t\tif kind.targeted and InRange(spell, unit) ~= true then return nil, \"range\" end\n",
       "\t\tif false and kind.targeted and InRange(spell, unit) ~= true then return nil, \"range\" end\n",
       "services-utilities: a service is offered out of range",
       expect="services-utilities: explicit utility requests prove target, aura, range, reagent and cooldown",
       script=S)

mutate("Modules/Services/Courtesy.lua",
       "\tif type(secret) == \"function\" and secret(answer) == true then return false end\n",
       "",
       "services-utilities: a secret spell-usability answer is trusted",
       expect="services-utilities: explicit utility requests prove target, aura, range, reagent and cooldown",
       script=S)

mutate("Modules/Services/Courtesy.lua",
       "\t\tif Cooling(spell) then return nil, \"cooldown\" end\n\t\tif not Usable(spell) then return nil, \"unusable\" end\n\t\tif kind.targeted and InRange",
       "\t\tif false and Cooling(spell) then return nil, \"cooldown\" end\n\t\tif not Usable(spell) then return nil, \"unusable\" end\n\t\tif kind.targeted and InRange",
       "services-utilities: a service is offered on cooldown",
       expect="services-utilities: explicit utility requests prove target, aura, range, reagent and cooldown",
       script=S)

mutate("Modules/Services/Courtesy.lua",
       "\tlocal refused = Policy(name, set, st)\n\tif refused then return nil, refused end\n",
       "\tlocal refused = nil\n\tif refused then return nil, refused end\n",
       "services-utilities: a request source switched off is accepted",
       expect="services-utilities: request scope, combat, instance and matching are independent per service",
       script=S)

mutate("Modules/Services/Courtesy.lua",
       "\t\t\t\t\tif Known(spell) and Courtesy.Destination(spell) then\n",
       "\t\t\t\t\tif Known(spell) then\n",
       "services-utilities: a portal destination switched off is accepted",
       expect="services-utilities: portal destinations are explicit and TBC uses its learned Soulwell",
       script=S)

mutate("Modules/Services/Courtesy.lua",
       "\t\tif not Courtesy.Destination(spell) then return nil, \"destination\" end\n",
       "\t\tif false and not Courtesy.Destination(spell) then return nil, \"destination\" end\n",
       "services-utilities: a standing portal ignores its destination switch",
       expect="services-utilities: portal destinations are explicit and TBC uses its learned Soulwell",
       script=S)

mutate("Modules/Services/Courtesy.lua",
       "\tif not ModuleOn() then return Listen(false) end\n",
       "\tif not ModuleOn() then return Listen(true) end\n",
       "services-utilities: disabled Services creates its request frame",
       expect="services-module: target refreshments and Fire Shield attach",
       script=S)

mutate("Modules/Services/FireShield.lua",
       "\tlocal on = On() == true\n",
       "\tlocal on = true\n",
       "services-utilities: Fire Shield registers while its switch is off",
       expect="services-module: target refreshments and Fire Shield attach",
       script=S)

# The sidebar's own list places the page (Layout.lua, `groups`), loaded or not;
# the group a module asks for as it registers (RegisterOptionsPage) is read only
# for a page that list does not name.
mutate("Options/Window/Layout.lua",
       "\t\t{ \"extras\", \"self\", \"combat\", \"services\", \"pet\", \"achievements\" },\n",
       "\t\t{ \"extras\", \"self\", \"combat\", \"pet\", \"achievements\" },\n",
       "services-utilities: the Services options page leaves its module group",
       expect="Services is outside the Optional modules group",
       script=S)

mutate("Modules.lua",
       "\telse\n\t\tpendingReload[id] = enabled\n\tend\n\tlocal active = api:ModuleActive(id)\n",
       "\telse\n\t\tpendingReload[id] = nil\n\tend\n\tlocal active = api:ModuleActive(id)\n",
       "services-utilities: disabling loaded Services loses pending reload state",
       expect="modules: disabling loaded Services stops its runtime immediately and still asks for Reload UI",
       script=S)

mutate("Modules/Services/Courtesy.lua",
       "\twipe(waiting)\n",
       "",
       "services-utilities: suspended Services keeps an in-flight cast",
       expect="modules: disabling loaded Services stops its runtime immediately and still asks for Reload UI",
       script=S)

mutate("Modules/Services/Courtesy.lua",
       "\t\t\t\tif type(key) == \"string\" and key:sub(1, 9) == \"courtesy:\" then\n"
       "\t\t\t\t\tkeys[key] = nil\n"
       "\t\t\t\t\tremoved = true\n"
       "\t\t\t\tend\n",
       "\t\t\t\tif false then keys[key] = nil end\n",
       "services-utilities: suspended Services keeps its standing request alive",
       expect="modules: disabling loaded Services stops its runtime immediately and still asks for Reload UI",
       script=S)

mutate("Core.lua",
       "\tif ns.Courtesy and ns.Courtesy.Active and ns.Courtesy.Active() then return true end\n",
       "",
       "services-utilities: a Services-only class has no castable prompt",
       expect="services-utilities: a learned service alone gives a class a castable prompt",
       script=S)

mutate("Options/Shared.lua",
       "\tif ns.Courtesy and ns.Courtesy.Active and ns.Courtesy.Active() then return true end\n",
       "",
       "services-utilities: Start here hides a Services-only class's prompt",
       expect="services-utilities: a learned service alone gives a class a castable prompt",
       script=S)

mutate("Requests.lua",
       "\t\t\t\tfiltered = filter(keys, channel)\n",
       "\t\t\t\tfiltered = filter(keys, channel) or (channel == \"WHISPER\" and keys or nil)\n",
       "services-utilities: an ignored combat whisper falls through to the core hold",
       expect="services-utilities: request scope, combat, instance and matching are independent per service",
       script=S)

mutate("Modules/Services/Courtesy.lua",
       "\treturn st.onTarget == true and Scope(name, \"target\")\n",
       "\treturn st.pointed == true and Scope(name, \"target\")\n",
       "services-utilities: focus is accepted as the current target",
       expect="services-utilities: request scope, combat, instance and matching are independent per service",
       script=S)

mutate("Modules/Services/Courtesy.lua",
       "\treturn plain(inside) == false\n",
       "\treturn plain(inside) ~= true\n",
       "services-utilities: unknown instance state is trusted as outdoors",
       expect="services-utilities: outside-only services fail closed when the instance is unknown",
       script=S)

mutate("Modules/Services/Courtesy.lua",
       "\tif ns.HousingKind(plain(kind)) then return true end\n",
       "",
       "services-utilities: a housing neighbourhood is taken for a dungeon",
       expect="services-utilities: a service kept out of dungeons is still given in player housing",
       script=S)

FAR = "services-utilities: a summon is offered to a group member who is far away"
mutate("Modules/Services/Courtesy.lua",
       "\t\tif kind.targeted and not sighted then return nil, \"sight\" end\n",
       "\t\tif not sighted then return nil, \"sight\" end\n",
       "services-utilities: a summon is refused to somebody out of sight",
       expect=FAR, script=S)
WELL = "services-utilities: a healthstone in the bags is traded while the Soulwell cannot be cast"
mutate("Modules/Services/Courtesy.lua",
       "\t\tif not kind.rows then return nil, held, heldItem end\n",
       "\t\tif true then return nil, held, heldItem end\n",
       "services-utilities: a cooling Soulwell keeps back the stone in the bags",
       expect=WELL, script=S)
