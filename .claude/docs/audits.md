# Manners -- deep source audits

A passing check proves the modelled cases still pass. A source audit looks for
reachable states that the simulator has not modelled yet. Use this process for a
full app pass, a subsystem review, or a report that smells broader than its
first symptom.

## Start with the shipped graph

1. Use the live worktree on its own branch as required by `CLAUDE.md`. Read
   `CLAUDE.md`, `STATUS.md` and `lessons.md` first.
2. Inventory tracked code by subsystem before reading it:
   - runtime Lua from the TOC, including optional folders and `Bindings.xml`;
   - Python and YAML that generate data, run tests and release;
   - the two JavaScript helpers;
   - scenario and mutation coverage.
3. Record the exact revision, worktree and changed files. Preserve unrelated
   work, and read the pending diff separately from released code.
4. Use the normal check only as a baseline. Record it as evidence, never as a
   verdict that no bug exists.

## Split the runtime by state, not by file count

Keep these six passes. Two read-only agents may share one pass; builders do not
share a worktree.

- **Decision:** `BuildQueue`, favour ownership, askers, groups, sharing, aura
  reads and remembered entries. Follow every source into one final entry.
- **Press:** paint, hold, pre-click rescan, secure macro, post-click settle.
  Compare the action shown with the action that the press arms.
- **Lifecycle:** login, zone/profile/module changes, off, snooze, combat entry,
  combat exit, logout and reset. Recheck state at every delayed callback.
- **Identity:** unit token, full name, surname, realm, GUID and a shortened
  echo. Make the same token belong to two people and try both orders.
- **Optional modules:** suspension, resume and references back into core.
  Switching a folder off must affect only that module's state.
- **Tools:** generated catalogs, manifests, clean baselines, release tags,
  checks that judge another check and data made from partial downloads.

For each pass, start at the user-visible outcome and walk backwards to the
oldest decision that can still change it. Search callers and wrappers, not just
the function definition.

## Force a finding to be concrete

Record only this shape:

`file:line | input state -> wrong output | expected output | client(s) |
severity`

Drop a claim with no exact transition, no concrete input, or no observable
wrong output. Then try to refute it:

1. Read every direct caller and its guard.
2. Check the persisted state, timers, module state and combat state.
3. Reproduce it in an in-memory scenario or a minimal script.
4. Run the inverse and a near miss. Change the person, client, key, pin,
   profile, realm, switch and load order one at a time.
5. Search for an existing scenario and a mutation that prove the same case.
6. Label live-client-only uncertainty in `STATUS.md`; do not present it as a
   source bug.

For UI work, compare physical screen position, visible state and secure
attributes. For secure frames, simulate the pre-lockdown repaint separately
from the locked combat repaint.

Two habits that found faults on 21 December: compare every event word, id and field a
module waits for with the other place that reads the same event, since the suite only
proves what its author typed; and list what a settled press wrote, then check the late
refusal takes back every line of that list.

Three more from the second pass of the same day:

- **Give your own fixes to somebody who did not write them.** A reviewer handed only
  `git diff <before>..<after>` found six faults in nineteen fixes, one of them new; the
  same on the next forty-three found nine, and on those nine, seven, all small. Do it
  again until a round finds nothing that matters.
- **Read Blizzard's own documentation, not the mock.** `Blizzard_APIDocumentationGenerated`
  says of every event and call what comes in which place and what is hidden
  (`SecretReturns`, `SecretWhenAurasRestricted`, `RequiresNonSecretAura`: a hidden aura is
  answered with nothing, not with a secret). Six of the mock's or a scenario's own stubs
  were wrong in the same way as the code they tested.
- **Read a tooltip against the code it describes**, number by number, and a greyed control
  against the code that obeys its setting: greyed is a promise that it changes nothing.

And from 25 December (hunt 41), on code that had been audited four days before:

- **Look where no test looks.** `tools/mutants.py` breaks the code at random and `tools/coverage.py` lists what never
  runs. Its list overcounts (a fault is tried on 24 scenario files at most), but it says where a reviewer should start.
- **Three hands a finding:** one finds it, another tries to refute it and has to leave a red scenario, a third asks whether
  the real client can be there and whether it is on purpose.
- **Two fixes can undo each other.** One kept a debt, another forgot what it was for, and a third threw in a raid off
  Forever. Only a reviewer handed the whole diff saw any of it: do that before the merge, every time.
- **A random game that fails is the checker's fault more often than the addon's** (about 20 of 23): shrink it, find the
  setting, and teach `tests/fuzz_check.lua` the rule. Seeds with `seed % 7 == 3` play a client that sometimes says nothing.
- **Run reviewers a few at a time.** Fourteen at once met a usage limit together and all were lost.

## Fix only what the case proves

Before each edit:

```text
python tools/anchors_for.py FILE:LINE
```

For each accepted finding add a permanent scenario and a mutation that removes
the fix. Mutations are part of the audit: if the named scenario is already red,
the mutation proves nothing. Retarget moved anchors rather than deleting them.

Run the smallest command that covers the changed path:

```text
python tools/lint.py
python tests/runscenarios.py --file topic.lua --jobs 2
python tools/prove.py "label text" --jobs 2
python tools/anchors_for.py --check-after
```

Group mutations by topic, but keep one named expectation for each distinct
failure. A broad source audit should leave the same evidence the next audit can
replay.

## Close the pass

1. Rerun all affected scenarios together.
2. Prove every new mutation and re-prove every retargeted one.
3. Run `python tools/check.py --lint --flavours --anchors --jobs 2`.
4. Run the changed selftest only when the focused checks are green.
5. Write player-facing notes in `CHANGELOG.md`; put reusable audit lessons
   here, not in `STATUS.md`.
6. Run housekeeping and report the revision, passing counts, every unproved or
   live-only case, and what changed. Never call the application bug-free.
