# Revalidate exactly what the player saw before arming a pet action or a service.
P = "Prompt/Press.lua"
S = "runscenarios.py"

mutate(P, "if pressStale and (top.care or top.bond or top.courtesy) then", "if false then",
       "tidy-press: let a held pet action survive the fresh scan",
       expect="third-pets: a dropped Mend cannot use the hold ahead of Feed", script=S)
mutate(P, "shown.petName == fresh.petName and shown.item == fresh.item and shown.buff.spell == fresh.buff.spell",
       "shown.petName == fresh.petName and shown.buff.spell == fresh.buff.spell",
       "tidy-press: ignore the food on the prompt",
       expect="third-pets: the prompt does not substitute another food", script=S)
mutate(P, "if SameAction(entry, candidate) then fresh = candidate end", "fresh = candidate",
       "tidy-press: arm a different pet action on the same row",
       expect="third-pets: a list row does not substitute another food", script=S)
mutate(P, "if before or after then\n\t\treturn before and after and before.key == after.key",
       "if false then\n\t\treturn before and after and before.key == after.key",
       "tidy-press: follow the person even when the service has changed",
       expect="courtesy-review: a press to conjure cannot open a trade", script=S)
