# The move mode's boxes over the fight buttons go when the move ends.

S = "runscenarios.py"

mutate("Modules/Combat/Moments.lua",
       "	if wasMoving then Moments.Move.Close() end\n",
       "",
       "ghostbox-fix: a move that ends leaves its boxes over the fight buttons",
       expect="ghostbox-fix: Done leaves nothing over the fight buttons", script=S)
