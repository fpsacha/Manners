# Mutations for the docs sweep: tests/validate.py's README page check and its
# listing check.
#
# Run by tests/selftest.py with mutate() in scope. Each puts one rule back and
# names the check that objects.

V = "validate.py"

mutate("README.md",
       "\n### When I hold back\n",
       "\n### Quiet\n",
       "menupass-docs: the README loses a page's part",
       expect="README.md has no '### <page>' part for", script=V)

mutate(".github/curseforge-description.md",
       "`/manners help` lists every command.",
       "*Hide the prompt in combat*. `/manners help` lists every command.",
       "menupass-docs: a listing names the old label",
       expect="which the menu pass renamed", script=V)

mutate("README.md",
       "\n### In a fight\n",
       "\n### In a fight\n\n*No flashes in a fight* is gone.\n",
       "menupass-docs: the README names an option 1.12 removed",
       expect="which 1.12 removed", script=V)

mutate("README.md",
       "| Retail (Midnight) | 12.1.7 |",
       "| Retail (Midnight) | 12.1.5 |",
       "menupass-docs: the README lists retail a patch behind",
       expect="README.md's table of clients has no row for version 12.1.7", script=V)
