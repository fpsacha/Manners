# New unreferenced shipped Lua locals fail rather than silently accumulating.

mutate("tools/unused_lua.py",
       "    return [(name, line, kind) for name, line, kind in declarations if counts.get(name, 0) == 1]\n",
       "    return [(name, line, kind) for name, line, kind in declarations if counts.get(name, 0) > 1]\n",
       "unused-lua: unreferenced locals are not detected",
       expect="unused-lua:",
       script="validate.py")

mutate("tools/unused_lua.py",
       '            if entry not in known:\n',
       '            if True:\n',
       "unused-lua: the reviewed existing locals stop the gate",
       expect="unused local local MASK_FILL",
       script="validate.py")

mutate("tools/unused_lua.py",
       '    gone = [] if args.paths else sorted(known - met)\n',
       '    gone = []\n',
       "unused-lua: a known name that is gone stays on the list",
       expect="release-gates: unused_lua.py kept a known name that is gone",
       script="release-gates.py")
