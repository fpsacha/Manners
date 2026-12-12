# A button for each person in the party (Modules/Combat/CureFight.lua,
# prompt.cureFightPeople).

S = "runscenarios.py"
CF = "Modules/Combat/CureFight.lua"

mutate(CF,
       "\t\t\tbutton:SetAttribute(\"unit\", person.unit)\n",
       "",
       "cure-people: a person's button names no unit",
       expect="cure-people: the five buttons are armed out of a fight with their own unit", script=S)

mutate(CF,
       'button:SetAttribute("type1", spell and "spell" or "none")',
       'button:SetAttribute("type1", spell and "macro" or "none")',
       "cure-people: a person's button is not a spell button",
       expect="cure-people: the five buttons are armed out of a fight with their own unit", script=S)

mutate(CF,
       "\t\t\tbutton:SetAttribute(\"shift-spell1\", shiftSpell and shiftSpell.name or nil)\n",
       "",
       "cure-people: the Shift cure is not mirrored on a person's button",
       expect="cure-people: the Shift cure of the first button is mirrored on its people's buttons", script=S)

mutate(CF,
       "\t\tif rec and not ((rec.spell == nil or slot.spells[rec.spell])\n",
       "\t\tif rec and not ((true)\n",
       "cure-people: a person's button lights for a cure that is not its slot's",
       expect="cure-people: a second cure button has a row of its own for its own cure", script=S)

mutate(CF,
       "\t\t\tand (unit == \"player\" or ns.InRange(unit, rec.spell and rec.spell.cure or slot.list[1].cure) ~= false)) then\n\t\t\trec = nil\n",
       "\t\t\t) then\n\t\t\trec = nil\n",
       "cure-people: a person's button lights for somebody out of reach",
       expect="cure-people: somebody out of reach has a dark button until they come back", script=S)

mutate(CF,
       "\t\t\tperson.button:SetAlpha(1)\n\t\t\tperson.cover:Hide()\n",
       "\t\t\tperson.button:SetAlpha(1)\n",
       "cure-people: the cover stays up over a lit person's button",
       expect="cure-people: in a fight the button of the one who needs the cure lights, the rest stay dark", script=S)

mutate(CF,
       "\t\t\tperson.nameText:SetText(\"\")\n\t\t\tperson.modText:SetText(\"\")\n\t\t\tperson.button:SetAlpha(0)\n\t\t\tperson.cover:SetShown(fightOn)\n\t\tend\n",
       "\t\tend\n",
       "cure-people: a person's button stays lit when the debuff goes",
       expect="cure-people: two people needing it light two buttons, and each goes dark when its debuff goes", script=S)

mutate(CF,
       "\t\tperson.button:SetAlpha(0)\n\t\tperson.cover:SetShown(fightOn)\n\tend\nend\n",
       "\t\tperson.cover:SetShown(fightOn)\n\tend\nend\n",
       "cure-people: a person's button stays lit after the fight",
       expect="cure-people: two people needing it light two buttons, and each goes dark when its debuff goes", script=S)

mutate(CF,
       "\t\t\tif people and n <= party then a:Show(true) else a:Hide(true) end\n",
       "\t\t\ta:Hide(true)\n",
       "cure-people: the header never shows the person buttons",
       expect="cure-people: in a fight the button of the one who needs the cure lights, the rest stay dark", script=S)

mutate(CF,
       "\t\t\tif people and n <= party and self:GetAttribute(\"manners-two\") then b:Show(true) else b:Hide(true) end\n",
       "\t\t\tb:Hide(true)\n",
       "cure-people: the header never shows the second cure's person buttons",
       expect="cure-people: a second cure button has a row of its own for its own cure", script=S)

mutate(CF,
       "local armedPeople = people and macro and first.list",
       "local armedPeople = macro and first.list",
       "cure-people: person buttons armed with the setting off",
       expect="cure-people: with the setting off no button is armed or lit", script=S)

mutate(CF,
       "\tif not key and slot.peopleOn and unit:find(\"^party%d$\") and header and tonumber(unit:sub(6)) + 1 <= (header:GetAttribute(\"manners-party\") or 0) then",
       "\tif false then",
       "cure-people: the line still says point at and click",
       expect="cure-people: the line says click the person's button with no key, and keeps the key line with one", script=S)

mutate(CF,
       "\tif not key and slot.peopleOn and unit:find(\"^party%d$\") and header and tonumber(unit:sub(6)) + 1 <= (header:GetAttribute(\"manners-party\") or 0) then",
       "\tif slot.peopleOn and unit:find(\"^party%d$\") and header and tonumber(unit:sub(6)) + 1 <= (header:GetAttribute(\"manners-party\") or 0) then",
       "cure-people: the line drops a bound key",
       expect="cure-people: the line says click the person's button with no key, and keeps the key line with one", script=S)

mutate(CF,
       "\t\t\t\tperson.nameText:SetText(colour and (\"|c\" .. colour .. who .. \"|r\") or who)\n",
       "\t\t\t\tperson.nameText:SetText(\"\")\n",
       "cure-people: a person's button shows no name",
       expect="cure-people: in a fight the button of the one who needs the cure lights, the rest stay dark", script=S)

mutate(CF,
       "\t\t\t\tperson.modText:SetText(mod == \"shift\" and L[\"Shift\"] or mod == \"ctrl\" and L[\"Ctrl\"] or \"\")\n",
       "\t\t\t\tperson.modText:SetText(\"\")\n",
       "cure-people: a person's button does not say Shift",
       expect="cure-people: the Shift cure of the first button is mirrored on its people's buttons", script=S)

mutate(CF,
       "\t\t\tif plain(UnitExists(PARTY[n])) == true then count = n + 1 end\n",
       "\t\t\tcount = 5\n",
       "cure-people: every person's button is shown, party or not",
       expect="cure-people: only the party there is gets buttons, none alone", script=S)

mutate(CF,
       "\t\t\tif people and n <= party then a:Show(true) else a:Hide(true) end\n",
       "\t\t\tif people then a:Show(true) else a:Hide(true) end\n",
       "cure-people: the header shows a button for nobody",
       expect="cure-people: only the party there is gets buttons, none alone", script=S)
