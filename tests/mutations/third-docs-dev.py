# The third pass over the project's own guides and the tools a release goes through
# (tools/release.py, tests/setversion.py, tools/housekeeping.py, tools/make_whatsnew.py, tools/read_report.py):
# each fault put back has to be caught by the check that names it in tests/release-gates.py.
#
# Run by selftest.py with mutate() in scope.

G = "release-gates.py"

mutate("tests/setversion.py",
       "(\"\" if dated else \"\\n\\n*%d %s %d*\" % (\n",
       "(\"\" if True else \"\\n\\n*%d %s %d*\" % (\n",
       "third-docs-dev: a release goes out with no day under its heading",
       expect="release-gates: setversion.py left a release with no day under its heading", script=G)
mutate("tests/setversion.py",
       "(\"\" if dated else \"\\n\\n*%d %s %d*\" % (\n",
       "(\"\" if False else \"\\n\\n*%d %s %d*\" % (\n",
       "third-docs-dev: a second day over the one in the notes",
       expect="release-gates: setversion.py wrote a second day over the one in the notes", script=G)
mutate("tools/release.py",
       "\"--\", \".\", \":(exclude)WhatsNew.lua\"",
       "\"--\", \".\"",
       "third-docs-dev: the notes over again count as a change of code",
       expect="release-gates: release.py waits for CI again on a commit that only sets the version", script=G)
mutate("tools/release.py",
       " and not DAY_LINE.match(line):\n",
       ":\n",
       "third-docs-dev: the day under the heading counts as a change of code",
       expect="release-gates: release.py waits for CI again on a commit that only sets the version", script=G)
mutate("tools/release.py",
       "            if new not in line and line[1:].strip() and not DAY_LINE.match(line):\n                return False\n",
       "",
       "third-docs-dev: a changed line of code goes out without CI",
       expect="release-gates: release.py took a changed line of code for the version alone", script=G)
mutate("tools/housekeeping.py",
       "        elif not any((c.get(\"author\") or {}).get(\"login\") == OWNER for c in issue[\"comments\"]):\n",
       "        elif False:\n",
       "third-docs-dev: an issue nobody answered goes untold",
       expect="release-gates: an issue nobody has answered was passed over", script=G)
mutate("tools/housekeeping.py",
       "        elif \"player\" not in labels:\n",
       "        elif False:\n",
       "third-docs-dev: an issue with no player label goes untold",
       expect="release-gates: an answered issue with no player label was passed over", script=G)
mutate("tools/make_whatsnew.py",
       "    if count <= MOST_ENTRIES and len(body) <= MOST_CHARS:\n",
       "    if True:\n",
       "third-docs-dev: release notes may be any length",
       expect="release-gates: release notes of more than twenty entries were let through", script=G)
mutate("tools/make_whatsnew.py",
       " and not t.startswith(WHOLE)]",
       "]",
       "third-docs-dev: the whole list of fixes goes into the game",
       expect="release-gates: the whole list of fixes is shown in the game", script=G)
mutate("tools/make_whatsnew.py",
       ".split(\"\\n### \" + WHOLE, 1)[0].strip()\n",
       ".strip()\n",
       "third-docs-dev: the whole list of fixes counts as the short notes",
       expect="release-gates: the whole list of fixes counts as the notes the game shows", script=G)
mutate("tools/read_report.py",
       "    return out + marked + held[-3:], queue[:4]\n",
       "    return out + held[-3:], queue[:4]\n",
       "third-docs-dev: what held the prompt back at a mark is left out of the report's reasons",
       expect="release-gates: read_report.py leaves out what held the prompt back when a player marked the moment", script=G)
