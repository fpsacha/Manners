# Manners -- optional-module API

`Modules.lua` publishes `MannersAPI`; optional addons never receive the core's
raw `ns` table.

- `GetProfile`, `GetDB`, `GetFlavour`: the existing Manners AceDB values.
- `RegisterModule`, `ModuleLoaded`: dependency presence, never feature logic.
- `RegisterModuleLifecycle(id, suspend, resume)`: one pair for loaded modules.
  A pending disable runs `suspend` immediately; a cancellation/re-enable runs
  `resume`. They must stop scans, event frames and visible/armed frames without
  rewriting SavedVariables. Secure-frame creation and destruction wait for
  Reload UI.
- `RegisterCallback` / `Fire`: named core lifecycle and favour events. An
  argument left empty in the middle is passed on as it is.
- `Listening(event)`: whether any loaded module listens. The core asks it (as
  `ns.ModulesListen`, with `ns.TellModules` to fire only then) before it works
  anything out for an event alone, so a module that is off costs nothing.
- `RegisterOptionsExtension`, `RegisterOptionsPage`, `InsertLayoutItems` and
  `AddLayoutSection`: model and layout ownership for loaded modules only.
- `ModuleContext(id)`: a scoped allow-list used by moved code. Combat, Pets,
  My Buffs and Services each have separate read/write sets.
- `RecentLedgerEntries`: a bounded copy of at most 200 ledger rows, not the
  mutable store, with `asked`, `res` (told by the spell), `gave` and `key` (the
  family of the buff given, or given back).
  `RegisterLedgerTab` gives a ledger tab one content frame.
- `GiftFamilies`: the keys of the buffs this class has for others on this
  client (Buffs.lua), a set of the ones learned, and what each is (`reach`
  `anyone`, `group` or `one` at a time; `group` `party`, `raid` or `class` where
  one cast can land on several; `shout`, `talent`, `pets`). `CanRevive` and
  `CanCure`: whether the class has a resurrection, and a cure while Combat is
  on. `ServiceKinds`: the kinds of service the class has, as `Service.Given`
  names them, nil without Services.
- `RegisterServiceBuff` / `UnregisterServiceBuff` are restricted to Services
  and rebuild the buff lookups. Fire Shield uses them lazily so its buff and
  pet events exist only while that service is on. `NotePetBuffCast` settles
  the imp's cast. `ModuleActive` is true only for an addon already loaded this
  session and not pending-disable; enabling an unloaded addon remains inactive
  until Reload UI. `IsModuleEnabled` is the saved addon state.

The events, each with one place it is fired from:

| event | arguments | when |
|---|---|---|
| `Favour.Received` | seen, useless, partyOnly, back | somebody buffed you; `back`: you had buffed them first. Told to a class with nothing to give back as well |
| `Favour.Settled` | name, debt, pending, spell id | a buff, or a resurrection (`pending.res`), went out; `debt` is nil when nothing was owed |
| `Favour.Refused` | name, clock | the server refused a cast already told, a cure's too: take back what the event at that `GetTime()` counted |
| `Favour.LetGo` | name, why | a favour let go: nil when its time ran out, else `covered` or `never` |
| `Thanked` | name, clock | a /thank or a whispered thank-you went |
| `Thanked.Echo` | name | somebody Manners thanked thanked you back within two minutes |
| `Cure.Given` | name, in your group | a cure went out, from the prompt or the Combat module's cure button; never yourself |
| `Service.Given` | kind, name | `water`, `food` or `healthstone` once the trade goes through; `portal`, `summon`, `soulstone`, `slowfall`, `levitate`, `waterwalking` or a Soulwell's `healthstone` once the cast has gone out |
| `Ask.Sent` | name | a polite ask went out |
| `Share.Heard` | name | another Manners user, once a session: a hello in the group or their word of a buff |

`pending` (`Prompt/Press.lua`) says `reason`, `inGroup`, `buffKey`, `class`, `pet`,
`sweep` (`readycheck` or `revived`), `askedAt` (when somebody who asked did) and, for a
group cast, `group` with `members`, `asked` (all of them did) and `size` (how many it is
for, you among them). `askedAt` and `size` are read only while `Favour.Settled` has a
listener. A shout and a buff that lands on the whole group name the others in
`shoutMembers` and `wideMembers`.

Pets reads `ns.HiddenWhileMounted()`, `ns.HiddenWhileFishing()` and `ns.HiddenWhileCrafting()` (all in its
allow-list, `PET_KEYS` in `Modules.lua`): pet care and companion moments wait while the
prompt is held back for a mount, a fishing pole in the main hand or a profession window.

`ns.Mover` and `ns.PromptMove` (`Prompt/Move.lua`) are read-only to Combat, My Buffs and
Achievements: one move mode for the buff prompt, the cards, the fight buttons, the consumables
button, and the achievements' banner and pinned goals. A module calls `PromptMove.RegisterProvider` once ({ `active`, `start`, `stop`,
`extras` }; `RegisterPartner` is its old name) and, for what hangs on the prompt,
`PromptMove.RegisterFollower` ({ `pin(dx, dy)` }), `PromptMove.Anchor()` (the prompt's
spot to place from), `PromptMove.Begin(page)` (every Move control, the one way in),
`PromptMove.Finish` (Done), `PromptMove.OnOptionsLeft(fn)` (what a look shown must end
with), and `Mover.Open(PromptMove.host)`, `Mover.Close(quiet)`, `Mover.IsOpen`,
`Mover.ShowGrid`, `Mover.Dress(frame, spec)` (a spec is `name`, `where`, `size`, `origin`,
`targets`, `canDrag`, `hit`, `nudgeHit`, `save`, `restore`, `back`, `follow`; to be attachable beside the
buff prompt also `id`, `attachGet`, `attachSet(side)` and `promptBox`) with the
tools' names (`Mover.Snap`, `Nudge`, `KeyDown`, ...). What a module keeps of its places is one
`Mover.Track({ get, set })`, so Undo and Close without saving bring it back; a change made
through the tools is a `Mover.Checkpoint()` first. A provider may also give `module`,
`frames()` (its chips on the bar, off ones with a reason) and `attached()`; what is attached
sits at `PromptMove.AttachOffset(side, w, h)` from `PromptMove.Anchor()`, and
`PromptMove.OnAnchored(fn)` tells it the prompt changed size. Nothing is written on a secure
frame in a fight.

The saved feature paths remain under `MannersDB` so enabling a module restores
the player's old choices. Achievements alone owns
`MannersAchievementsDB`; it receives core favour events and cannot touch the prompt
or queue. The only game events it registers are `PLAYER_REGEN_DISABLED` and
`PLAYER_REGEN_ENABLED`, and only while a notice waits or is up, or a pinned goal is on
screen. Its two frames on screen join the one move mode as any module's do (`ns.Mover`,
`ns.PromptMove`, `Modules/Achievements/Place.lua`) and stand on the move's bar greyed, saying
what to turn on, while they are not in use; `ns.OpenOptions` takes a click on either to its card.

`MigrateOptionalModules` reads legacy feature switches once per profile. It
enables My Buffs or Services only for a pre-existing profile whose feature
switch was active, preserves its saved values and writes
`optionalModulesMigrated` so a later intentional disable is untouched.
