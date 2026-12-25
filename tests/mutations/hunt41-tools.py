# Mutations for hunt 41 (25 December 2026), the tools: tests/release-gates.py.
#
# Run by tests/selftest.py with mutate() in scope.

mutate('tools/release.py',
       '                how = "success" if code == 0 else ended(run_id)\n',
       '                how = "success" if code == 0 else "failure"\n',
       'hunt41-tools: a dropped connection reads as a red release',
       expect='a dropped watch of the release build was read as a red run', script='release-gates.py')
