# Architecture

How the project works, in two halves. The first five sections are the tooling:
how auras are kept as files, built, installed and exported. The rest is the
pack: the rules every aura follows and how each kind of aura works. Terms of
ForeverAuras, the game and this project that are not everyday words are defined
once, in the [Glossary] at the end.

Source (the files in the repository) is the long-term desired set; the game's
saved state (its [SavedVariables]) is the input for `import`, `pull`, and the
install preview. There is no sync history, per-aura hash, baseline, or manifest.
Installation stages one full deployment, and AuraSync, the in-game companion
addon, checks it again against live state before changing anything.

## Source and directional operations

**Definitions.** `auras/<path>/aura.lua` and `group.lua` return native display
tables. Each directory represents one object. `ref.lua` describes an unmanaged
structural group via `uid`, `id`, and `regionType`; its UID is mandatory. The
filesystem supplies the parent and membership links. The builder ignores native
`parent` and `controlledChildren` fields in source, and import/pull omit those
fields. Default managed child order is alphanumeric by display name. Unknown
native values are otherwise preserved; unsupported values and shared/cyclic
tables are errors. A display name or path can change without changing its [UID].

**Code in files.** Use explicit table values such as
`custom = source("code/init.lua")` for a standalone statement chunk,
`custom = source("code/trigger.lua", "function")` for a chunk returning one
anonymous function, or
`customVariables = source("code/variables.lua", "expression")` for a standalone
`return <expression>` chunk. The latter matches the verified [TSU] variables
loader, which expects a Lua expression, not a function body. A referenced file's
single trailing newline is not part of the native string; extraction adds one.
Comments before `return` in function and expression files are part of the native
code, so comments added at the top of a function in `/fa` are written above
`return`. The path is relative to its definition and cannot cross into another
definition or traverse symlinks or `..`. Files named like definitions or
`dependencies.lua` are reserved. Unreferenced files are not included. Lua 5.1
compiles code without executing it; definitions, module descriptors and native
SavedVariables are evaluated with no game or host APIs. Definitions may use
`source()`; identity fields must be literal data. Finite native values are
emitted with stable mixed-key ordering.

**Which fields are code.** `tools/code.lua` determines statement vs. expression
semantics from the pinned custom code loaders: actions including load/unload and
custom messages, trigger/untrigger, TSU variables and dynamic info, combined
trigger logic, text/anchors, animations, dynamic group grow/sort/anchor, and
nested custom conditions and changes. Filename choice on initial extraction has
no meaning to the builder. When a native function slot uses a valid expression
other than a single anonymous function, extraction uses expression mode or
leaves it inline if it cannot be represented losslessly. Pull evaluates existing
definitions with placeholder `source()` calls; this preserves paths and modes
even if a local referenced file is missing or has broken syntax. Different
incoming code for the same path is a preflight error. Removed fields lose their
references; extra files are not deleted. Renames and moves relocate an aura's
directory contents, with conflicts checked before writing. Existing external
groups are not enrolled on pull.

**Ownership.** The companion recognizes ownership only when `_fa_sync.managed`
is true and `_fa_sync.uid` matches the display's valid UID. Host import/pull
discard that marker. Matching an unmarked UID and compatible type adopts it
explicitly. Missing external groups are created unmarked under the source
parent; existing references resolve by UID to their current name and retain
settings and placement, except necessary reparenting. A different installed
region type, unmanaged name collision, or conflicting graph is rejected.
Changing a matching UID's region type in place is not supported by this bridge.
Removing a managed group rehomes surviving unmanaged children, preserving
relative order where possible. `.lua` output uses per-file atomic replacement,
not a transaction across files.

## Runtime libraries

Shared code lives in `lib/`. A build puts every module into one hidden aura,
`Trap - Library`; every other aura that uses a module looks it up there.

**A module** `lib/foo.lua` returns
`{name = "foo", dependencies = {...}, init = function(require) ... end}`. The
initializer returns the module table and must not run at build time. A module
declares its direct dependencies, and an aura lists the modules it may use in
its `dependencies.lua`; nothing is inferred, and the build refuses an undeclared
name. Its version is the pack's: the one the build was given, else `develop`. (A
licensed third-party module would go in `vendor/runtime/` and state its own
version; there is none today. The other libraries in `vendor/` are host-only and
are never embedded in auras.)

**TrapKit.** Code TrapAuras shares with the other Trap projects (TrapPort) comes
from TrapKit, copied into `vendor/trapkit` by `make kit` (from `$TRAPKIT` at
`KIT_REV`, the commit in `vendor/trapkit/VERSION`) and never edited here: a
change goes to TrapKit, then is copied in again. Its modules have the same form
as `lib/`'s. The build takes those named in `tools/bundle.lua` (`M.kit`) as if
they were in `lib/`; the kit has more than the pack carries, and a name is never
in both.

- `lib/brand.lua` tells the kit TrapAuras' name, colour and version (frames are
  named from it: `TrapAurasSelfCheck`, `TrapAurasScanTip`).
- The library aura's init sets what the kit's modules leave to a project: the
  debug lines go only to the `TrapAuras` chat window and `TrapAurasLog` (`log`),
  the game functions `/click TrapAurasSelfCheck` looks for and ForeverAuras'
  version (`self-check`), and the reminders looking again on leaving a rested
  area (`player-state`).
- The settings and their window are the kit's too; the pack's own side of them
  is `lib/aura-settings.lua` and `lib/settings-hooks.lua` (see
  [docs/settings.md]).
- `lib/item-panel.lua` gives the kit's dark panels rows of items: the item's
  icon and name, sorted by name, and its tooltip on hover.
- The kit writes TrapAuras' chat lines as `TrapAuras: ...`, the name coloured,
  and finds the chat window only while it is shown or docked.

**The library aura.** Its init is written
`source("code/action-init.lua", "library")`. The build puts every module there
(whole, minified in a release build), then code that publishes them as
`_G.TrapAurasLibrary` (in the aura [sandbox] `_G` is one table all auras share,
see `AuraEnvironment.lua`). A module runs its initializer the first time
something asks for it, once; everyone shares that instance. Treat a returned
library as immutable, keep frames, counters and callbacks in each aura's own
`aura_env`, and pass state to library functions explicitly: a module must never
capture `aura_env`.

**Which fields use it.** Only the fields the author marks: write
`source("code/init.lua", "libs")` for a chunk, or `"function+libs"`. An unmarked
field is emitted exactly as authored, so unrelated code (the "not chilling"
trigger, custom text) never looks the library up. A mark without a
`dependencies.lua`, or on a field that is not a chunk or a function, is an
error. `make pull` keeps the mark because it lives in the definition.

**What a marked field contains.** The library's id (a hash of the release
library's code), a local `require` that the authored code sees, and a few fixed
lines around it:

- A chunk (an init) starts at once when the library is there. When it is not
  yet, it waits in `_G.TrapAurasWaiting`, keeping its own `aura_env` (when the
  library later runs it, the game's `aura_env` is the library's). After ten
  seconds with no library, one line in chat says the library aura is missing.
- A function (a trigger) answers nothing until the library is there.
- An aura built for another library (a different id) does not start, and the
  library says so once in chat.

**When the library comes up.** The game decides the order of the inits, not
their names (seen in the client: an aura's init, then the library's, then
another aura's). The library first starts every aura that waited, then publishes
itself, then sends `TRAP_LIBRARY`. Every trigger that uses the library lists
that event (a test checks it), so it runs again then. Many icons show from
native triggers alone (a cooldown, a known spell) while their click button is
set up by library code; so the "not chilling" trigger that every aura ends with
is false while there is no library, and lists `TRAP_LIBRARY` too (seen in the
client: with the library off, Evocation, Blink and others showed and their
clicks did nothing). A waiting aura whose init fails must not stop the others:
each starts in a coroutine, which catches its error (pcall is blocked), and the
error is raised again a moment later through `C_Timer.After`. Coroutines work in
aura code (seen in the client 2026-12-08: a debug build logged "started 4 auras
that loaded before it").

**Nothing unused left behind.** wago.io runs a code review (luacheck) over an
upload and reports every unused local and every global set. A module that
requires nothing in a release build takes no `require` parameter, and in a
release build a handler whose body was only a debug log takes no parameters. The
generated names start with `trap` so they cannot shadow an aura's own. Globals
the pack shares are written `_G.TrapAurasX`. Wago still reports reading `_G` and
game or addon globals its WoW Forever list lacks (`AuctionHouseFrame`,
`Auctionator`, `issecretvalue`...); those are accepted, and `-- luacheck:`
comments do not help (wago ignores them). Long data lines (over 120 characters)
are left as they are.

**No error handling.** Aura code cannot call `pcall`, `xpcall`, `setfenv`,
`getfenv`, `loadstring` or `securecall`: `AuraEnvironment.lua` answers those
names with a function that does nothing, and ForeverAuras 1.4.0 behaved the same
in the client. So the modules never catch errors; a failing initializer raises
and publishes nothing, and the next request tries again. `tests/sandbox.lua`
emulates the blocked names in tests and loads the library into each test's
environment, so module code sees the test's mocks.

**Debug and release.** Code only a debug build needs sits between a `--@debug@`
line and a `--@end-debug@` line. A release build deletes those blocks from
library code and authored fields before wrapping them, and minifies library code
(an export, the authored code too): it reads the Lua token by token, drops the
comments and the space tokens do not need, keeps a newline where there was one
(so the lines stay as written), and keeps strings exactly. The `log` module
(TrapKit's) is never switched off here: every call to it is inside such a block,
and it is marked `debugOnly`, so a release library leaves it out. The
initializer's optional second argument is `build`, currently
`{debug = boolean, version = "v1.2.3" or "develop"}`. `make install` builds
debug unless `DEBUG=0`; `make export` always builds release.

**Logging.** `log.print` prints to chat and appends a timestamped line to the
global `TrapAurasLog` when it exists (capped at 500). AuraSync creates that
table and lists it in its TOC `SavedVariables`; the game persists it on reload,
and `make logs` reads it back. A missing table is ignored, so distributed auras
do not depend on AuraSync. There is no live channel out of the client: saved
variables are written only on `/reload` or logout, and `/chatlog` wrote nothing
to `Logs/` in the client, so the log cannot be followed with `tail -f`.

**Installs can be pulled back; exports cannot.** An installed field is wrapped
in marker comments (`--[=[TrapAuras:bundle:2:<kind>]=]`,
`--[=[TrapAuras:authored:1]=]`, `--[=[TrapAuras:end:1]=]`) so `make pull` can
find the authored code again. Generated code sits only before the authored
marker and after the end marker; pull checks the fixed part after the end
marker, keeps the authored Lua and ignores edits to the generated head. Fields
from before the library aura (`bundle:1`) are still read back. A pulled field
that equals the repo's file with its debug blocks removed counts as unchanged.
An export is built with the clean flag and carries no markers. Importing a
bundle the tooling recognises is refused, with instructions to restore the
original source and dependencies, rather than silently producing an aura with
missing library code.

**A library aura, seen in the client (2026-12-08).** A spike tried one hidden
aura whose init publishes a library in a sandbox global, and two auras that use
it, all in one group:

- The inits ran A, the library, then B: not in name order (the library's name
  sorted last). Each aura's trigger ran straight after its own init, so A's
  first found no library. An aura cannot count on the library at its init.
- A trigger that looks the library up on each run found it once it was there.
- A version the library carries was read correctly (`library v1 too old`).
- With the library aura set to load Never, the others showed `no library` and
  raised no errors.
- An icon aura with alpha 0 and size 1 shows nothing on screen.

## Shared source files

`source("shared:x.lua", mode)` is the file `shared/x.lua` at the top of the aura
tree (`auras/shared/`), for code that many auras carry unchanged: the "not
chilling" trigger that is in every aura, the custom variables of the low-item
reminders, the trigger of the eight Elixir and Scroll icons
(`shared:elixir-or-scroll.lua`), and the few lines that make an aura's click
button or hand a reminder to its library. A shared file may call `require()`;
the field then names a `libs` mode as any other does, and the aura's
`dependencies.lua` lists the modules. It is still an explicit reference at the
field, and each built aura still carries its own copy, so the auras stay
independent. `make pull` keeps the reference; text edited in the game is written
back to the shared file, and if two auras come back with different text for it
the pull stops and says so. Logic belongs in `lib/`; a shared file is the glue
that would otherwise be copied.

It also shrinks the export string a great deal. LibSerialize writes a string it
has already written as a short reference, so a built field that comes out
byte-identical in several auras (the same shared file) is in the import string
once. Moving five auras' own copies of the hidden macro button onto
`shared:macro-button-hidden.lua` took the Trap string from 149,877 to 142,412
characters (2026-12-07).

## Deployment and source-verified integration

**What was reviewed.** Pinned reference:
[Tulkas22/ForeverAuras `83ab0205cc8725fc5f635f97e04d06dbc80ea181`]. The TOC
declares interface `16001` and `ForeverAurasSaved`; the DB is
`ForeverAurasSaved.displays` indexed by display name, with internal version
`90`. `Transmission.lua` uses 11-character UIDs from letters, digits and
parentheses. Install reads the installed ForeverAuras TOC and Lua version
declaration, and stages `Deployment.lua` last. The payload includes
format/version, a random operational ID, an explicit full-set marker, and
UID-based parent relationships. The live companion checks compatible interface,
internal DB version, version string, and API availability; this is not proof
that a different fork with identical version numbers is compatible. Install
accepts any client whose DB version is at least the reviewed `90`: it records
the installed addon's exact DB version in the deployment, stamps source-first
definitions that lack `internalVersion` with it, rejects definitions newer than
it, and the companion refuses to apply a deployment staged for a different DB
version. Import, pull and validate preserve any non-negative integer
`internalVersion`. The companion relies on the options-UI functions (`Add`,
`Rename`, `Delete`, `Toggle`), not a versioned public API; it checks that they
exist, but ForeverAuras 1.4.0 (DB version 91, no public source at the time of
writing) is unreviewed and only verified by in-client testing.

**Applying a deployment.** `PLAYER_LOGIN` begins asynchronous ForeverAuras
initialization. `IsLoginFinished()` becomes true after the private login queue
drains; startup checks wait for this flag for at most 30 seconds (no ordinary
gameplay polling). Mutations require no combat, no open `/fa`, and no active
native import. The plan validates the live and desired graphs, name collisions,
types, and final parents before writes. `Rename` preserves runtime identity and
rewrites existing native name links. `Add` handles regions, load code, and UID
registration; AuraSync checks postconditions because native pre-add can fail
without throwing. New groups are available before their children. For moves,
reciprocal links are maintained and affected objects/groups refreshed using the
same `Add` mechanism as the native Options UI. Children move out before
`Delete`; the addon never lets native Delete process descendants. No direct
replacement of the display map is used.

**After a change.** `Add` alone does not guarantee replacement of event
registrations for already active triggers. For a changing deployment AuraSync
uses the pinned public `Toggle()` pause/resume path to rescan loads and
registrations. This can run normal ForeverAuras load/unload hooks, including for
unmanaged auras; it does not replace their definitions. An unmanaged aura
anchoring to a renamed aura is a preflight error rather than risking a native
callback rewriting its settings. Runtime errors stop the update and report
completed operations. Retry replans from live state; limited link repair covers
exceptions during native rename/delete, not arbitrary rollback of game
internals. If native APIs leave other runtime state invalid, inspect the error
and reload or repair in the disposable client. AuraSync records only the last
successful deployment ID and result/error in its own SavedVariables, never a
copy of aura state.

**Reload dialog.** `make install RELOAD=1` stages `reload = true` in the
deployment. When such a deployment has just been applied with changes (not "up
to date", not an error or partial apply), AuraSync shows the game's own dialog
(`StaticPopup_Show`) whose Reload button calls `ReloadUI()`, so the second
`/reload` that saves the state is one click; its X (top right) or Escape leaves
it for later. A reload by itself is not possible: the client blocks `ReloadUI`
from a timer (`ADDON_ACTION_BLOCKED`, "tried to call the protected function
'Reload()'"). Unverified: that it allows the call from a click. Without
`ReloadUI` or `StaticPopup_Show` there is no dialog and the corner says
`/reload to save`. The companion is not aura code, so the sandbox rule about
`pcall` does not apply to it, but this path uses none.

## Exports and verification limits

**Where an aura says it comes from.** Every built aura and group, installed or
exported, carries the pack's address in `url` (the URL box of its Information
tab) and the build's version in `semver` (shown by the import window and at the
top of an aura's debug log). `bundle.build` stamps both, and `repo.clean` drops
them again on a pull, so neither is ever typed in the source. An aura whose
source sets a `url` of its own keeps it.

**The import string.** Host export uses the source-only managed subtree and
strips external parent links. A structural ref with managed descendants inside a
selected group is an explicit error: enroll it or export its managed descendants
separately. The wire format matches source-reviewed `Transmission.lua`:
`m = "d"`, `d`, `s`, `v`, optional preorder `c`; format `1421` strips native
hierarchy and `2000` keeps it for nested groups. The host applies native field
filters, plus the AuraSync marker filter. It serializes with upstream
[LibSerialize v1.0.0], compresses and print-encodes with upstream
[LibDeflate 1.0.2], and prefixes `!WA:2!`. Both libraries and licenses are
vendored unchanged.

**Why not the game's own export.** The pinned native exporter deep-copies data
and strips only its private `non_transmissable_fields` lists; both lists retain
`_fa_sync`. Ordinary native duplication copies the table but changes the UID, so
the copied marker is ineffective. The native filter has no public extension
point in this source; its filtered fields are used by the addon. AuraSync does
not repurpose them or patch the core. Native `/fa` and chat exports of installed
managed displays are **not safe for distribution**; use host exports. Ordinary
edit/move/rename paths in the reviewed code retain fields, but actual
save/reload marker survival, first-install discovery, native runtime behavior,
and external-client import compatibility still need the
[disposable-client tests].

## Names

The root group is `Trap`. Every aura's name says who it is for, and a test
checks that its load conditions agree:

- `General - ` is for any class and race, and has no class or race condition.
  The exceptions are the auras about mana (`General - Mana Pots`,
  `General - Use Mana Potion`, `General - Water`), which load only for the
  classes that have mana, and `General - Light Feathers`, which loads for mages
  and priests.
- `Mage - ` loads for the mage class (and so for each class), `Undead - ` for
  the undead race (and so `Troll - `, `Orc - `, `Night Elf - ` and each race).
  The load condition alone was not enough (a mage was shown a rogue's Thistle
  Teas and a warrior's Rage Potions), so `aura-settings.mine` checks the name
  too: every icon's `shared:not-chilling` trigger hides another class's or
  race's.
- `Engineering - `, `Mining - ` and `Herbalism - ` are for anyone with that
  profession. ForeverAuras has no load condition for a profession, so their own
  triggers hide them without it (and again if you drop the profession).
- `Trap - ` is the pack's own machinery, not something for a kind of player:
  `Trap - Library`. No class or race condition.

Each aura's folder under `auras/trap` is its name in lower case with dashes
(`General - Pet` is `buffs/general-pet`). Auras are found by name in a few
places, which must follow a rename: the `auras` of each setting in
`lib/setting-list.lua`, `aura-settings.config("General - Buff Food")` and
`aura-settings.config("General - Camp Item")`,
`aura-settings.config("Engineering - Bombs")` (read by the bomb macros),
`conjured.wanted` (the Conjured Water and Food reminders), the Elixir and Scroll
icons (their shared trigger reads the kind and number from the name), and the
Buffs group's sort function. The installer orders a group's children
alphabetically.

## Settings

What a player can change is a setting in `Trap - Library`, set in its window
(the Trap button on the minimap). Every setting is in `lib/setting-list.lua`,
named for what it is (`stock.healingPotions.rate`, `food.stat`, `quips.gap`),
with a default worked out for the character. An aura's code reads its own with
`require("settings").config(aura_env.id)`, and a change sends `TRAP_LIBRARY`.
[docs/settings.md] has the whole design: the layers and profiles, how values are
kept, how code reads them, and the window.

The pack's quips are the default of the `quips.*` settings and are kept nowhere
else, so a player can change or delete any of them; `quip-rhythm` (TrapKit's)
only reads them and decides when to speak, and an empty list never speaks. A
Comprehend line may start with `[Name]`: it is then for a scroll whose name
contains Name (any case) and is always the one said for it, and the deck never
deals it for another scroll. Chat sent by code is refused in a fight, so none of
them speaks there.

## First-run tour

`lib/tour.lua` shows a new player round the pack: five small panels in turn (the
Items, Buffs and Cooldown bars, the Combat and Trinket bars, the minimap
button), each beside its part with a gold outline round it, with Back, Next
(Done on the last) and Skip. It opens on the frame after the library starts (no
timer: it felt like forever) when the settings' `welcomed` flag is not set, once
per session, and sets the flag only when it is finished: Done on the last step,
or Skip. Escape, a fight or any other close leaves it unset, so it opens again
at the next login, on the step last shown (kept in the settings' saved table as
`tour.step`, so a /reload mid-tour goes on where it was); an install from before
the tour set the same flag with a chat line, and does not see it. In a fight at
that moment it waits for the next login, and a fight closes it. The "not played
with" notice (`untested`) appears at the same moment: while it is up the tour
waits (`untested.whenTold`) and opens right after its OK. A notice closed by a
click elsewhere, which the window does not report, keeps the tour waiting until
the next login. The Tour button in the settings window opens it any time, from
the first step, and finishing it there sets the flag too.

Where each part is:

- **Items, Buffs, Cooldown bars.** The box round that group's icons that show
  now: every icon lists its region in `TrapAurasIcons`, and `aura-settings.bar`
  has its group from when its own trigger asked (the tour only reads what is
  known, as `GetData` does not answer outside an aura's run). With none showing,
  one icon (52 x 42, the size of every aura in those groups) where the group
  puts its first: a dynamic group centres its icons across the way it grows
  (Items `VL` and Cooldowns `VR` are columns, Buffs `HU` a row), so with one
  icon the group's box is that icon, with the group's `selfPoint` at its
  `xOffset`, `yOffset` from the screen's centre (`anchorPoint` is `CENTER`): the
  Items icon is left of its point (`RIGHT`), the Cooldown icon right of it
  (`LEFT`) and the Buffs icon above it (`BOTTOM`). No runtime source gives the
  group's place (`GetData` does not answer there), so the tour keeps the three
  places in a small table, and a test reads the groups' definitions and fails if
  the table or the icon size drifts. A group moved in `/fa` is not followed. The
  step's panel then adds a line saying nothing is showing right now (`missing`),
  so the outline is not read as the bar.
- **Combat and Trinket bars.** Where `combat-bar`'s `frame()` puts them, from
  the screen's centre, taken to be in `UIParent`'s units (the Combat group sits
  at the centre with no offset); with neither shown, under the centre.
- **Minimap button.** LibDBIcon's button (`GetMinimapButton`), where it really
  is: its own rectangle whenever it is visible (`IsVisible`), so another addon
  that moved it is followed. Hidden (a collector's closed popup hides it with
  its parent) or missing, a fixed spot near the top right of the screen, and the
  panel adds a line that another addon may have tucked it away.

## Click buttons

An icon you can click needs a [secure button], and the game sets hard rules for
those: in combat a secure button cannot be shown, hidden, moved or given another
action. `lib/secure-button.lua` is the one place that deals with them.

**The button is never part of the aura.** A frame with a secure child counts as
protected, and ForeverAuras (`RegionPrototype.lua`) then refuses to show, hide
or move the aura in combat ("Cannot change secure frame in combat lockdown").
Anchoring a secure frame to the region has the same effect. So the button lives
on `UIParent`, and a small timer of its own (four times a second) puts it over
the icon whenever you are out of combat. Each button has its own timer on
purpose: a failing button must not stop the others.

**Auras that only load out of combat** (Buffs, Trinkets) pass `hideInCombat`.
Their buttons are children of one shared frame, `TrapAurasCombatHiderV1`, which
the game's own state driver (`[combat] hide; show`) hides when combat starts, so
nothing invisible stays clickable. The driver is on that frame and never on a
button: the game re-applies a visibility driver several times a second, so a
driver on a button kept showing it again after the timer had hidden it, and the
buttons of hidden icons took clicks meant for the one showing.

**Auras that work in combat** (Combat) cannot hide their button there, and an
icon that only comes up mid-fight (low mana, a cooldown ending) would have no
button under it. So:

- Out of combat a hidden icon's button is hidden too.
- `PLAYER_REGEN_DISABLED` arrives just before the combat lock. On it every such
  button takes its place whether or not its icon is showing, and stays there for
  the fight. A click on an empty Combat spot in combat therefore runs that
  spot's action.
- Not an aura sent away, nor one the Combat bar keeps off (`TrapAurasOffBar`,
  kept by `combat-bar.shown`: no place, a CDs icon the bar covers, or one the
  settings keep off: turned off, its bar off, or hidden until a level). An
  action with no place stays where place 1 is, and its button took that place's
  clicks for the whole fight (seen in the client).
- Such an icon must sit at a fixed place. A dynamic group would slide it off its
  button in combat, so these auras live in the static group `Combat`
  (`tests/alerts.lua` enforces it).
- A button whose action is set by a trigger (the best potion you carry) keeps
  that action while the item is on cooldown. Clearing it would leave a dead
  button when the cooldown ends mid-fight.

**Clicks.** Every button answers both mouse buttons (`type` and `macrotext`,
never `type1`). Ctrl+Shift+click is reserved: it hides the aura (see [Hiding]).
The button covers the icon, so it shows the item's or spell's tooltip itself.

## Bar macros

Aura code may not create, edit or delete a macro (ForeverAuras blocks the macro
functions), so the pack's bar macros are made by a line the player keeps as the
`Macros-Trap` macro (it is in the README); `General - Update Macros` shows when
there is something to do and runs it on a click. Each aura offers its macros
with `bar-macro.offer(name, text, setting)`.

- Every macro names a toggle under `macros.` in `lib/setting-list.lua` (General,
  Macros). One toggle may cover a set (`macros.mageSpells`: the 25 mage spell
  macros).
- Off, the macro is not made. Turned off by the player (set off at some level),
  the line also removes the one that is there; off by its default only (the
  spell macros, for the cap), one already there is kept and kept up to date
  (seen in the client: an update removed the 25 spell macros a mage had on the
  bars). Only a name this session offered and the player turned off is removed:
  never a macro the pack does not know, never `Macros-Trap`, never one of an
  aura that did not load. Macros are account-wide while the toggles may differ
  per character, so two characters that disagree undo each other's macro on each
  update; the toggles are best set for every character.
- The line calls `TrapAurasMacros.sync()`: the changes (name, text, index), then
  the removals (name, no text, index), each with the word for the chat line.
  Indexes are looked up as each is handed out, since the game keeps macros
  sorted and a create or delete moves those after it.
- The older line (`changes()`, before the toggles) still makes and edits macros,
  but cannot remove: then the update icon also asks to copy the new line, and
  stays until that is done.
- The update icon (a note, labelled Update Macros) has "Manage macros..." first
  in its right-click menu: it opens the settings window at General, Macros.

The rules for a pack macro (from the gap audit of 2026-12-16):

1. A macro only where a key press must do a secure action that a Combat place or
   click icon cannot do as well: key-bind speed, mouseover, stopcasting.
2. One macro per purpose; variants by modifier or mouse button (`Regen-Trap`,
   `Conjure-Trap`), not by more macros.
3. At most 10 pack macros per character by default; `tests/stock.lua` counts
   them per class, with race and professions at their most. The mage spell
   macros (25), `Comprehend-Trap` (it repeats its own click icon) and
   `Dummy-Trap` (the engineering macro pressed least) start off for that: an
   undead engineer mage has 10 then.
4. Every macro has a toggle, and off removes it.
5. No macro duplicates a Combat place or click icon unless it adds a key
   binding; prefer key bindings on the icons to new macros.

Not seen in the client: `DeleteMacro` run from the line, and the icon's tooltip
for a macro turned off.

## Combat

**The places.** The Combat bar is a grid of places, 1 to 5 across and 1 to 3
down (Bars, Combat Bar, Size; unset, sized by the places in use), numbered
across each row from the top left. Each place holds one action; the places are
one setting, `combat.places`, a list of 15 action names (None for an empty
place) whose default follows the class, race and level; an action with no place
hides. `lib/combat-bar.lua` works out where each place is: every Combat icon's
definition puts it at the top-left place of a 4-wide bar, and the shared "not
chilling" trigger (through `TrapAurasShown`) moves it to its place by a relative
offset, out of combat only, since a click button follows its icon only then. The
bar's top edge stays put; more rows grow it downward.

**Defaults, or a set of the player's.** Unset, the places follow the defaults,
laid out each time: the class's top row from place 1, its bottom row from the
second row's first place, each packed with the actions that are known (a spell
not yet trained leaves no gap; Mana Shield stands in for Ice Barrier, the
Evocation Scroll for Evocation). Unset, the size comes from the count alone
(`combatSize`): one place makes a bar of one, two to ten places make two rows
half as wide as the count, rounded up (six places are 3 by 2, ten are 5 by 2),
eleven and twelve are 4 by 3, and thirteen to fifteen are 5 by 3. What a row
cannot hold goes on into the bar's next empty places, round to the first row, so
Health Potion stays under Mana Potion and none goes past the end. The first
change in the window copies the whole set the bar shows (at the level the window
edits: a lower level's set if it has one, else the defaults as packed now),
changes that one place and keeps the list as one value (`combat-bar.put`). From
then on the set is the bar as it stands: nothing packs, moves or stands in by
what is known or by the level, and an untrained spell's place stays empty until
it is learned. An action picked leaves the place it had (that one becomes None);
no other place changes. Reset (the window's Clear for this setting) takes the
set away, back to the defaults. (Before, each place was a setting of its own
over the defaults, which kept repacking around the places set by hand; seen in
the client, picking one place made the others move.) "Never show" (right click)
turns off an action itself. With no size set, the bar fits the last place in
use; should that differ from the size the defaults alone fit, each place keeps
its number and the rows reflow.

Places kept the old way (`combat.place1` to `combat.place15`) are folded once,
when the library attaches its saved data, into `combat.places` at the same layer
(every character, a character, a profile): this character's defaults with those
places put in, an action they name taken from its default place, and the old
keys removed. The defaults used are the list before packing by what is known
(settings cannot ask the game which spells are known when it attaches), and for
another character's layer or a profile they are this character's; a layer that
already has `combat.places` only loses the old keys. Unverified on a real saved
file in the client.

**Potions.** `General - Use Health Potion` and `General - Use Mana Potion` drink
the best potion of their line you carry; `General - Use Free Action Potion`,
`General - Use Limited Invulnerability Potion` and
`General - Use Swiftness Potion` the one potion of that name
(`potion-tiers.fixed`, which their reminders read too). All are lit fully below
a health or mana line (Swiftness while you move, below), hide with none carried
(their grey placeholder shows) and share the potion cooldown
(`General - Potion`). The one-tier potions end every class's default bottom row
but count as known only while one is in the bags, so a character without them
has no place for them; the bags are asked out of combat only, so a place never
comes or goes in a fight (the last one drunk leaves its grey placeholder until
the fight ends). A bottom row too long for one row goes on to a third, the bar
as narrow as holds all the actions, with what of the top row does not fit after
the potions. In a set of the player's their place stays, grey with none carried,
like the other potions.

The Swiftness place drinks the Swim Speed Potion while you swim (`IsSwimming`,
asked twice a second by a ticker in the action's own init, which sends
`FA_SWIMMING_CHANGED` to it and its placeholder when it changes; the game has no
event for it) and is there while either potion is carried. The choice is made
out of combat only (`potion-tiers.forPlace`): the click button cannot change in
a fight, so the icon keeps what a click does until the fight ends. It is lit
fully while you move instead: its trigger 4 listens for `PLAYER_STARTED_MOVING`
and `PLAYER_STOPPED_MOVING`, and on any other event asks `IsPlayerMoving()`
where the game has it (missing, or a secret answer, counts as standing, so the
icon stays dimmed). Neither the events nor the function is verified on WoW
Forever.

**Class drinks.** A class's own drink takes a place in its bottom row before the
one-tier potions (`CARRIED` in `lib/setting-list.lua`), and like them only while
one is carried. `Rogue - Use Thistle Tea` drinks a Thistle Tea (kept in
`potion-tiers.fixed` with the potions, and read there by its reminder
`Rogue - Thistle Teas`, from level 25). It is lit fully at 30% energy or less,
and has its own cooldown, not the potion one: the CDs icon it hides is
`Rogue - Thistle Tea`. `Warrior - Use Rage Potion` drinks the best rage potion
you carry and can use, a line of tiers like the healing potions
(`potion-tiers.lines.rage`, whose reminder is `Warrior - Rage Potions`; the
place's name is in `potion-tiers.classLines`). It is lit fully at 20% rage or
less, which out of combat, rage gone, is always, and shares the potion cooldown
(`General - Potion`).

**Racials.** Each class's row marks one place for its race; the race's combat
actions fill it, the more useful in a fight first (`RACIAL` in
`lib/setting-list.lua`): Cannibalize then Will of the Forsaken, Berserking then
Rapid Regeneration, Blood Fury, War Stomp, Stoneform, Escape Artist, Shadowmeld,
Perception. Each is built as Berserking is, lit fully below a health line of its
own (Blood Fury always, like Rapid Fire). Only Rapid Regeneration has a WoW
Forever spell id; the others use the classic ids (as their CDs icons do) and
icons. Will of the Forsaken and every race but Undead and Troll are unverified
in the client: their ids, icons and macros.

**Class actions.** Each class has its fight spells (`COMBAT`): defensives,
escapes, interrupts and stuns, mana restores and the major offensive cooldowns,
each built as Ice Block is and named as its CDs icon is (so that icon hides
while the action has a place). Those not among the class's 8 default places
(`PLACES`) are offered first in its Place lists. Offensive cooldowns and
interrupts are lit whenever ready (like Rapid Fire); the rest below a health or
mana line of their own. Their spell ids are the classic ones, as the CDs icons
use, unverified on WoW Forever; their `/fa` list icon is still Ice Block's
(`PENDING` in `tests/stock.lua`). The mage's `Mage - Use Evocation Scroll` is an
item action like the Mana Gem (Minor Evocation, item 213564, read from level 1):
lit at 40% mana like Evocation, grey with none carried, and in Evocation's
default place before level 20 (`combatRows`). Its cooldown and whether it can be
read in combat are unverified in the client; its grey placeholder shows a plain
scroll picture, as the item's own is not known here. The mage's in-fight Blink
is `Mage - Use Combat Blink`, since `Mage - Use Blink` is the Buffs bar's, shown
out of combat. `Warrior - Use Shield Bash` also hides, grey, while no shield is
worn in the off hand (its fourth trigger reads the item there).
`General - Use Healthstone` is an item action for any class, since warlocks hand
the stones out: the best stone carried (`healthstones`), lit at 50% health like
the Health Potion, grey with none carried, in no default place. Its cooldown is
its own, not the potions', and it has no CDs icon yet. Only the mage's are
played; every other class is unverified in the client.

`General - Combat Backdrop` is a rounded, half-transparent dark panel behind the
Combat places, with darker wells on them so they read as one set; it takes the
bar's size from the settings and is drawn again when it changes. Your trinkets
sit on a bar of their own to its left, one above the other (`Trinket Bar`, a
static group with `General - Trinket Backdrop`): as many places as trinkets
worn, and none at all with none. With the Trinket Bar there, the two bars
together are centred on the screen, else the one there alone (a bar turned off
in the settings takes no room), and the Trinket Bar is centred on the Combat
bar's height beside it. The settings `combat.x` and `combat.y` (Combat Bar >
Position) move both bars and the offers from there, in pixels. The Swap Trinket
offers sit left of the Trinket Bar (left of Combat without it), as far from it
as the bars are apart, one under another, the column centred on its height, in a
static group of fixed places that `lib/combat-bar.lua` moves like the rest. Both
backdrops run `shared:bar-backdrop.lua`. The panel is drawn by TrapKit's
`rounded-panel` from seven textures: four corners cut from the round mask the
game ships for portraits, and plain bands between them.

Items, Buffs and CDs have no panel. Behind a dynamic group a panel is the box of
its whole grid, leaving an empty strip beside a short row, whether ForeverAuras'
own group border (which also came out square and bevelled) or one fitted to the
icons; both were tried in the client. Rounding the corner icons with the action
buttons' mask was tried too: that mask is smaller than its texture, so the icons
shrank, and their borders stayed square.

**Health, mana and cooldown numbers are hidden from addons** in this client
([secret values]; comparing one throws). Each place on the Combat bar and the
Trinket Bar therefore holds two auras: the icon, and behind it its placeholder
(`<icon> Placeholder`), a grey copy that shows whenever the icon has a place.
The icon layers four things:

1. Trigger 1 is the game's own Health or Power trigger, whose percent a
   condition compares. The threshold lives in the aura's Conditions tab, because
   a condition cannot read the settings.
2. Trigger 2 is the game's own cooldown trigger, shown when ready
   (`showOnReady`): `Cooldown Progress (Spell)` with the spell-known check off,
   `(Item)` on one item of a kind that shares its cooldown (as the CD icons), or
   `(Equipment Slot)`. For the bandage it is the Recently Bandaged debuff
   instead (an aura trigger shown while missing, with a timer of ours beside it,
   below). A spell's global cooldown and a wand shot count as a cooldown in this
   client (see "The global cooldown", and [docs/todo.md]). Our own code read the
   cooldown before: in combat it got no numbers, and the global cooldown after
   any cast (a mount too) flickered the items.
3. A custom trigger covers what the addon can know, and shows only while there
   is something to use: the item is carried, the spell is known (`IsSpellKnown`;
   a Combat aura loads on its class or race only, so an untrained spell loads
   too) and there is the mana (rage, energy) to cast it. The mana check is
   `C_Spell.IsSpellUsable`'s second answer (`noMana`), which leaves the cooldown
   out, re-read on `UNIT_POWER_FREQUENT:player`; any other "not usable" (a form,
   a target) is left to the cast. Whether this client has it, and whether its
   answer is secret in combat, is unverified: a missing function or a secret
   answer counts as enough mana, so the icon errs on showing and nothing is
   compared (the self-check lists it when missing; the older global
   `IsUsableSpell` is not used, as nothing here shows it exists on WoW Forever).
   It is the active trigger, which is what the button's tooltip reads: an item
   shows what you carry, picture and tooltip; a spell takes its picture from
   trigger 2 (`iconSource = 2`). `lib/action-icon.lua` is the shared code
   (`item`, and `spell` through `shared:spell-action.lua`).
4. The last trigger is "not chilling", as on every aura (Cannibalize has its DoT
   trigger before it, shown while missing).

So the icon shows only while it can be used, and has two looks: in colour at
0.5, and at 1 while the percent is low, a condition of its own. When it cannot
be used (nothing carried, not known, too little mana, cooling down, Recently
Bandaged, a DoT on an undead) it hides and the placeholder behind it is seen:
desaturated at 0.2, with the cooldown's swipe. The placeholder is the icon's
cooldown trigger shown always (its `progressSource` gives the swipe) and "not
chilling", with no conditions and no code of its own (but for the item places'
picture, below); a spell's or a trinket's takes its picture from that trigger,
an item's is the icon's fixed `displayIcon`. A potion's, the mana gem's and the
bandage's cannot be (the cooldown trigger names one item of a kind: the mana
potion's is a healing potion, and one fixed tier is wrong at most levels; a gem
or bandage you carry is another tier than the fixed one), so each has a trigger
of its own (`shared:item-placeholder.lua`) that only gives the picture
(`iconSource = 2`): the tier the icon shows (the best you carry), else the one
the low-stock reminder shows (for the gem, the best one you have learned). Its
events include the bags, so the picture follows what you carry. A trigger's own
showing and swipe are worked out inside ForeverAuras and work in combat, so the
look is the same in and out of a fight, and no Lua of ours, nor any condition,
reads a timer: the `onCooldown` condition compares the trigger's timer, a secret
value in combat, and raised "Condition Custom Test" errors on every icon (seen
in the client 2026-12-11). The low check stays on its own because the percent is
secret: inside an AND with the others it never lit in the client, alone it did.
Under a lit icon the placeholder is covered; under one at 0.5 it shows through a
little, at 0.2.

**Player auras are secret in combat.** Reading the player's debuffs from addon
code in combat throws:
`GetAuraDataByIndex(): Auras cannot be accessed when secret while tainted by *** ForceTaint_Strong ***`
(seen in the client 2026-12-12). ForeverAuras' aura trigger cannot see Recently
Bandaged there, so the icon thought the bandage usable and the placeholder drew
no swipe until the fight ended. What the addon can know is its own casts, which
are readable in combat (as `lib/cooldown-cause` relies on).
`lib/bandage-timer.lua` therefore keeps the end of the cooldown as numbers of
its own (`GetTime`, not secret):

- a cast of a bandage's spell (`UNIT_SPELLCAST_SUCCEEDED` or
  `UNIT_SPELLCAST_CHANNEL_START` for `player`, matched through
  `C_Item.GetItemSpell` of each bandage tier) starts 60 seconds;
- out of combat the real debuff is read (`UNIT_AURA`, `PLAYER_REGEN_ENABLED`,
  `PLAYER_ENTERING_WORLD`) and wins: its end replaces ours, and none clears the
  timer (not within 3 seconds of a cast, before the debuff shows). No aura is
  read in combat. `PLAYER_DEAD` clears it;
- a game timer sends `TRAP_BANDAGE` when it ends, so the icon comes back.

The icon has a trigger of ours, shown while no timer runs, beside the aura
trigger (both must be true); its placeholder's trigger 1 is ours instead of the
aura, always shown, `progressType = "timed"` with the timer's numbers while it
runs, which is its swipe. A `/reload` in combat loses the timer. Other icons
that read an aura in combat are not treated.

The placeholder is drawn below its icon by strata, not by name: it is `LOW`
(`frameStrata = 3`), the icons inherit the group's `MEDIUM`, and the backdrop is
`BACKGROUND`. ForeverAuras orders frame levels by a group's child order, which
the installer makes alphabetical, so `... Placeholder` would otherwise sit on
top. `lib/combat-bar.lua` lays each placeholder out with its icon (same place,
same `BASE`), hides it where its icon is turned off, sent away
(Ctrl+Shift+click) or has no place; `aura-settings.bar` gives it no bar, so it
has no right-click menu of its own and is not offered under "Never show".
Combat-bar gives the icon's region `trapPlace()`, the placeholder's region: the
click button (`lib/secure-button.lua`) sits over the placeholder, which is there
whenever the place is, so a hidden icon's place stays clickable, with the icon's
tooltip and right-click menu, and the button goes only with the place. The
button keeps the icon's strata, above both. As before it is never a child of
either region, and in combat it stays where it was.

An icon's alpha cannot be read back either (it is set from a secret value), so a
button cannot follow its icon's fade; the tooltip is suppressed only when an
alpha is readable and zero. A condition on a trigger's `Active` variable was
tried to keep these auras always active, and it evaluated false in the client.

## Cooldown icons

Most CDs auras are one native Cooldown Progress trigger and the "not chilling"
trigger every aura ends with, and no other code. The four that share a cooldown
between several spells or items (Fire Blast, Bomb, Potion, Mana Gem) add a
second trigger (`lib/cooldown-cause`) whose one state carries the icon and the
item or spell id of whatever you last used among those. It is the active
trigger, so the icon and the button's tooltip name the same thing; the swipe is
the game trigger's timer (`progressSource`). What was used is kept in
`aura_env.saved`, so a `/reload` remembers it; until something has been used, an
item icon shows the first candidate you carry (the gem list holds only the ranks
you can conjure).

An item is matched by its use spell (`C_Item.GetItemSpell`) on your
`UNIT_SPELLCAST_SUCCEEDED`. The aura's own list is asked first. The Potion and
Bomb icons then look in your bags, the reagent bag too, for an item whose use
spell was the cast and whose kind is that of a listed item, so a potion or
explosive missing from the lists is named all the same. The kind is the item
class and subclass that `GetItemInfoInstant` gives for the listed items, so the
code writes no class number. The game data notes give consumable subclass 1 for
potions and 7 for bandages. The repository has no data on the class of bombs and
dynamite, so the listed ones decide it. The Mana Gem icon names only its gems.

Each spell is looked up once and the answer kept, an item or none, until any
other event (bags changed, an item loaded): a spell that is no item's scans the
bags once, a known one costs a table lookup. The bags are read when the cast is
reported, so the last of a stack may already be gone and go unnamed.

A cooldown shows once. A CDs icon hides while a Combat action or Trinket Bar
icon with the same cooldown has a place on its bar, since that icon already
shows it grey with its swipe, on its placeholder (`combat-bar.shown`, through
the "not chilling" trigger). The CDs aura is found by name: the action's owner
and name ("Mage - Evocation"), both potions sharing `General - Potion`, and
"Nature's Swiftness" without the class in brackets. `General - Trinket N` goes
with `General - Use Trinket N`. With its bar turned off, or no place on it, the
CDs icon is back. A test holds every Combat action with a cooldown to a CDs icon
of that name (Mana Shield, Power Word: Shield and Life Tap have none; the
Evocation Scroll's cooldown is not known, so it has none either).

Every class and race has the cooldowns of about 20 seconds or more that a player
tracks, each a spell CDs icon as above. Only the mage's and the Undead, Troll
and Orc racials are seen in the client. The others use classic rank 1 ids, and
these, added later, are unverified there: Challenging Shout 1161, Concussion
Blow 12809, Distract 1725, Premeditation 14183, Ghostly Strike 14278, Flare
1543, Tranquilizing Shot 19801, Feedback 13896, Starshards 10797, Curse of Doom
603, Inferno 1122, Turn Undead 2878, Divine Intervention 19752, Blessing of
Sacrifice 6940, Nature's Grasp 16689, Disarm 676, Mocking Blow 694, Holy Wrath
2812 and Lightwell 724.

The Hearthstone icon, for everyone, is the cooldown of the item (6948), as
Astral Recall's is of its spell.

## The global cooldown

ForeverAuras declares itself retail (`X-Flavor: Mainline`), so it finds the
global cooldown only through spell 61304, which WoW Forever does not have
(`C_Spell.GetSpellCooldown(61304)` is nil in the client, 2026-12-11), and it
ignores a wand's `Shoot` lockout only on classic. Spell 29515 (classic's marker)
reads 0 there normally and 1.1 while wanding, as does 5019 (`Shoot`). So in
`Cooldown Progress (Spell)` every global cooldown and every wand shot is a real
cooldown: the CDs icons all show while wanding, and the Combat spell icons blink
out with each shot. Item and equipment slot cooldowns already ignore anything of
1.5 seconds or less (`CheckItemCooldown`, `CheckItemSlotCooldown`), so items are
fine.

A try that failed (2026-12-12): turning on the trigger's own Remaining Time
(`use_remaining`, `remaining > 1.5`) on the spell cooldown triggers, so that
ForeverAuras would ignore a cooldown of 1.5 seconds or less. In combat, where
cooldown numbers are secret, it throws, many times a second, from ForeverAuras
itself (`SetRegionSecretRemaining`, from `UpdateProgress` and from its own wand
handler, `WandCooldown.lua`):

```
ForeverAuras/RegionTypes/RegionPrototype.lua:416: attempted to index a table
that cannot be indexed with secret keys
```

So no spell cooldown trigger sets `use_remaining`, `remaining` or
`remaining_operator`, and the global cooldown and wand shots show as cooldowns
until a better way is found (see [docs/todo.md]). The ideas must not compare
secret numbers.

## Stock reminders

The Items auras ("low on X") all work the same way, through `lib/stock.lua`.

**The three numbers.** A reminder's settings hold hours, not item counts. From
those the library derives three counts: `critical`, the out-of-town minimum (out
of town, show below it); `town`, the in-town minimum (in town, show below it);
and `max`, the maximum (in town, show in red above it; the amount above it is
the surplus). Nothing else repeats a number, so nothing can drift. A mailbox,
vendor, auction house or bank window that is open counts as being in town. The
names, in a player's words: out-of-town minimum (short form "Min out"), in-town
minimum ("Min town"), maximum ("Max"), and "the minimums" for the first two. The
word "minimum" is never used alone.

**Hours, not counts.** The options are `rate` (uses per hour), `urgent` (the
out-of-town minimum in hours; 0 means only when you have none, -1 means never)
and `supply` (the in-town minimum in hours; same 0 and -1). Then critical = rate
x urgent and town = rate x supply, each rounded up and at least 1 (0 when turned
off). The two alerts are the same form: the icon shows below the count, so the
count is also the number to reach to be quiet. Unset, the maximum is the in-town
minimum rounded up to whole stacks of the item.

**The maximum** has a setting of its own, `maximum` (hours of play, like the
minimums). The default is -1, which means "follow the in-town minimum": the
behaviour above, scaled by `stock.scale` ("In-town minimum, times"). Set, the
maximum is rate x maximum rounded up to whole stacks, never below `town`, and
`stock.scale` does not touch it; it also stands with the in-town minimum turned
off. A default cannot ask the game for the count, so the settings window shows
the hours it follows (`supply` x scale) dimmed, and the count is worked out in
`stock.read`.

**Hours or items.** Each of the three also has a setting in items, per reminder
(the item it counts): `urgentQuantity`, `supplyQuantity` and `maximumQuantity`.
Unset (-1, the default) the hours count. Set (0 or more), it replaces its hours:
critical or town is that many, as typed, not scaled by `stock.scale`; 0 turns a
minimum off, as -1 hours does. A maximum in items is used as typed too (not
rounded to stacks), never below `town`, and 0 counts as not set. A settings key
per reminder (not one number for all items) because the hours already are per
reminder, through `rate`. Which of a pair counts is kept by `settings.set`:
setting the hours stores -1 for the items in that layer (so items from a layer
below do not count), and setting the items drops the hours from the layer. A
layer above (a profile over a character) still wins, as for every setting.

**One trigger.** A single custom trigger counts the items and keeps one state
with `stacks`, `over`, `icon`, `name` and `range`. A condition on `over` colours
the icon red, and `%range` in the aura's text shows `(low-max)`: low is the
number to reach to be quiet where you are, the in-town minimum in town and the
out-of-town minimum out of it, and max the maximum (`(low+)` when there is none,
`(n)` when both are the same). There is no custom text function, which would be
one more code field carrying the libraries.

**When it stays hidden.** A reminder hides rather than nags when you cannot use
the item: no tier of it is open at your level, you lack the profession (or
dropped it), or you have not learned the spell that needs it.

**Tiers.** Most consumables come in tiers that open at a level or a profession
rank. `lib/tiers.lua` is the engine: the best tier you can use counts, and so
does the previous one for a [grace] period that falls to nothing at level 60 (or
rank 300). The **Always count lower tiers** option counts every tier you can
use. Every reminder with tiers has a **Tier to stock** setting (camp items,
food, water, buff food, potions, oils, imbue and familiar scrolls, bombs, target
dummies, fishing lures, and the mage's conjured food, water and mana gem: the
best by default; elixirs, scrolls and Campfire Kits: one lower by default),
relative to the best you can use so it follows you as you level (2026-12-09: a
fixed item would go stale; one kept out of the way in the settings is still
open). The choice is stored by its name and read as its position in the list
([docs/settings.md]).

The item lists live in small libraries, each with its provenance in its header,
all from WoW Forever 1.60.1.71139 item data:

- `potion-tiers`: Healing and mana potions.
- `foods`, `drinks`: Plain food and drinks, grouped around the item a vendor
  sells at each level (`tiers.around`); the reminder always shows that item.
- `food-tiers`: Buff food, by the stat chosen in a dropdown.
- `scroll-tiers`: Familiar scrolls; imbue scrolls by the effect chosen.
- `craft-tiers`: Bombs, target dummies, campfire kits and camp items, by
  profession rank (`lib/skills.lua`). The camp items are one line per profession
  (Fish Bowl, Fishing Rack, Fishing Hut), and the Camp Item setting chooses the
  profession; each tier says what it gives in the tooltip.
- `lure-tiers`: Fishing lures, by Fishing skill, for the Lures reminder (shown
  only while you have a fishing pole with you). Classic 1.12 data from memory,
  not from the WoW Forever tables: the skill each lure needs is not verified.
- `consumable-lines`: Elixirs, scrolls and flasks (see their own section).
- `conjured`: which rank of Conjure Water or Food to cast: the best one whose
  cast makes at least "Switch rank at" (a new rank makes 2, and 2 more a level).
  "Tier to stock" steps down from that rank through the ranks you know
  (`mage-spells.line`), for the reminder, its button and the conjure macro; the
  Mana Gems reminder steps down from the best gem you know the same way, and
  counts the chosen gem or a better one you carry. For a friendly player you
  target, the best one you know that they can use.
- `macro-item`: a hidden named button that uses one item (or, with
  `macro-item.button`, casts a spell), for a `/click` line of a macro the user
  made.
- `bandages`: bandages by the First Aid skill they need, the tiers of the
  Bandages reminder. Its best tier is capped at the best recipe you have
  learned; until the game lists your recipes (after the First Aid window has
  opened since login), the skill alone decides.
- `bar-macro`: gives a macro the user made the icon and tooltip of an item;
  keeps the list of the pack's macros (`TrapAurasMacros.list`, and the toggle of
  each in `.settings`) that the line in the README, the `Macros-Trap` macro and
  `General - Update Macros` work from (see [Bar macros]).
- `healthstones`: the Create Healthstone ranks and their stones (the Improved
  Healthstone talent's too). The Healthstones reminder shows while you carry no
  stone of the best rank you know or better, and its click creates one.
- `mage-spells`: Conjured food and water by the best rank you know; whether you
  know a teleport or portal decides if its rune matters.

**Tooltip.** Hovering a reminder shows its item's tooltip with every tier of the
line listed under it (`lib/restock-tip.lua`): `>` marks the tier wanted, `+` the
others that count, and tiers you cannot use yet are grey. Elixirs, scrolls and
flasks also say what a tier gives and for how long. With a price addon
(Auctionator, TSM or Auctioneer) each tier shows its auction price, and holding
Shift multiplies it by how many you are short. Shift-click on a reminder puts
its item's link in chat; icons under a click button are left alone.

**Conjured food and water** also carry a click button that is only clickable
while there is room to conjure more.

## Class buffs

Each class has an icon on the Buffs bar for every buff on yourself that a player
keeps up out of combat, with a click that casts it (the spell's name without a
rank: your highest). Those with one fixed spell and an older aura use
`shared:buff-wanted`; the rest use `shared:class-buff`, whose spells are listed
once in `lib/class-buffs.lua` by aura:

- Hunter: Trueshot Aura; Aspect, a chosen aspect (`aspect.kind`: Hawk from level
  10, Monkey before), offered while you have no aspect on.
- Paladin: Blessing, a chosen blessing on yourself (`blessing.kind`, Might; a
  Greater Blessing of it counts); Aura, a chosen aura (`paladinAura.kind`,
  Devotion), offered while you have no aura on. Righteous Fury, only with
  `righteousFury.offer` on (Paladin settings, off by default): it is a tanking
  buff, and nothing in the pack knows whether a paladin tanks, while a default
  may call no game function (a shield worn) to guess.
- Shaman: Lightning Shield; Weapon Imbue, a chosen imbue (`weaponImbue.kind`:
  Windfury from level 30, Rockbiter before), offered while the main hand has
  none (`GetWeaponEnchantInfo`).
- Warlock: Demon Armor, or Demon Skin until it is learned.
- Druid: Mark of the Wild, Thorns, Omen of Clarity.
- Priest: Power Word: Fortitude, Inner Fire, Shadowform, and the racial Touch of
  Weakness (Undead) and Shadowguard (Troll).
- Mage: Arcane Intellect, the chosen armor, the imbue scroll.

Left out on purpose:

- Warrior: Battle Shout costs rage, which a warrior out of combat does not have,
  and the Buffs bar shows out of combat only.
- Rogue: poisons have their own icons; there is no spell buff to keep up.
- The races: no racial is a buff kept up (each is a cooldown, on the Combat or
  CDs bar), apart from the priest ones above.
- Situational or utility buffs: Shadow Protection, Detect Invisibility, Dampen
  and Amplify Magic, Shadow and Fire Ward, Soul Link (it needs a pet out first),
  Elune's Grace and Fear Ward (cooldowns), druid forms and paladin seals (used
  in a fight).

An aspect and a paladin aura are stances: one at a time, so any of them on you
counts, and one put on for a reason (Cheetah to travel) is not nagged about.

**Unverified.** The spell ids in `class-buffs` are the first ranks from the
classic game data, not checked in WoW Forever: Aspect of the Hawk 13165, Monkey
13163, Cheetah 5118, Pack 13159, Beast 13161, Wild 20043; Blessing of Might
19740, Wisdom 19742, Kings 20217, Sanctuary 20911, Light 19977, Salvation 1038;
Devotion Aura 465, Retribution 7294, Concentration 19746, Sanctity 20218, Shadow
Resistance 19876, Frost Resistance 19888, Fire Resistance 19891; Rockbiter
Weapon 8017, Flametongue 8024, Frostbrand 8033, Windfury 8232; Demon Skin 687;
Omen of Clarity 16864; Righteous Fury 25780; Shadowform 15473; Touch of Weakness
2652; Shadowguard 18137. So are the icons' own `displayIcon` file ids (the icon
shown is the spell's, from `C_Spell.GetSpellTexture`), and that a shaman's imbue
is cast straight onto the main hand by `/cast`.

## Buffs running out

A buff icon shows when its buff is missing and also a little before it drops:
when it has no more than `buffs.early` percent of its duration left (Buff Bar
settings, 3 by default; 0 turns it off; the library's init gives the kit its
`early()`), so there is time to renew it. TrapKit's
`player-state.runningOut(buff)` answers that from `C_UnitAuras` (by spell id or
by name). A buff with no duration never runs out, and a duration or end the game
keeps secret is never compared: the buff then counts as not running out. No game
event says when a buff crosses the line, so `runningOut`, finding a buff up and
not yet there, starts one `C_Timer.After` for that moment, which the library's
init has send `TRAP_BUFF_EARLY` (the kit's `crossed()`); only the latest timer
per buff sends it, so a refresh moves it. `UNIT_AURA` covers a buff put on or
renewed. No polling.

What reminds early:

- The class buffs on yourself: Arcane Intellect, the mage armors, Power Word:
  Fortitude, Inner Fire, Mark of the Wild, Thorns, Lightning Shield, Demon Skin
  and Armor, Omen of Clarity, Touch of Weakness, Shadowguard, Righteous Fury and
  a paladin's blessing; Trueshot Aura, the aspects, the paladin auras and
  Shadowform have no duration, so they are not expected to show early.
- Stat food (Well Fed).
- The Elixir, Scroll and Flask icons: an item's buff that is running out no
  longer counts as its line's bonus (`consumable-lines.bonusUp`), so the next
  one is offered. A class buff that is running out still counts for an item of
  its family (Arcane Intellect against the intellect elixir): it has its own
  reminder.

Left as they were: the pet, the sleeping bag, the camp item (Camp Benefits: its
timing is not known), Find Minerals and Find Herbs (tracking spells that do not
end), Blink, the macro update, the party buffs and resurrections, and the weapon
imbues, oils and poisons (an enchant on the weapon, not a buff), the shaman's
included.

**Find Minerals and Find Herbs** load by "spell known" (2580, 2383), so only a
miner or herbalist has them. Only one tracking is on at a time, so each is shown
while neither tracking buff is on: a miner who is also a herbalist sees both
until one is cast, and neither nags while the other is on.

**Deviation.** A native aura trigger shown while missing cannot express a share
of the duration, so the class buffs and stat food that used one now have a
custom trigger, `shared:buff-wanted.lua`, true while none of the aura's buffs is
on you or the one that is runs out. The names it looks for are in `buff-wanted`
(`wanted`), once, rather than in every aura's copy of the trigger; the code
lookup each such trigger carries is why the total size budget went up. An icon
shown early looks the same as one for a missing buff.

`lib/consumable-lines.lua` holds the data as **lines**. The items of one line
give the same kind of bonus, so they replace each other and only the best one
you can use matters (the `tiers` engine, by required level). There are elixir
lines (spell power, the school powers, healing, intellect, spirit, mana
regeneration, health, armor, health regeneration, agility, strength), the six
stat scroll lines, and one line per flask. The table is generated from the game
data by `tools/gamedata/consumable-lines.lua`.

**Reminders (Items).** `General - Elixirs and Scrolls 1` to `6` are one pool of
reminders for elixirs and scrolls alike, and `General - Flasks` is the flask's.
Each follows one line, picked from a dropdown; "None" turns it off. The number
of reminders is not a game limit, only how many things can be kept in stock at
once. They show only in town by default (their out-of-town minimum is off),
since these are optional. Each also has **Tier to stock**: the reminder names
and counts that tier, a better one you carry counts too, and lower ones count by
the usual grace. Lower tiers give most of the bonus for far less gold, which is
why the default is below the best.

**Buff icons (Buffs).** `General - Elixir 1` to `4` and `General - Scroll 1` to
`4` have no options and offer whatever you carry: for every line whose bonus is
not on you, the best item of it in your bags (`consumable-lines.offers`), with a
click to use it on yourself. A scroll picked up while playing is offered without
any setting; what is stocked and what is used are separate questions.
`General - Flask` is the exception: a flask is costly, so its icon offers only
the flask chosen in its options. Like Oil, these show out of town and out of
combat.

**What stacks.** The game data does not record it, so the rules below come from
play and from what players report. A buff is recognised by spell id
(`C_UnitAuras.GetPlayerAuraBySpellID`).

Seen in the client:

- Elixirs of different lines stack; within a line the stronger replaces the
  weaker and the weaker is refused.
- Different scrolls stack with each other.
- An elixir and a scroll of the same stat do not stack (spirit, armor), so those
  lines share a `family` and either counts as "the bonus is up". When you carry
  both, only the elixir is offered.
- The stamina scroll and the health elixir are different bonuses and stack.
- An intellect elixir adds nothing under Arcane Intellect.
- A stamina scroll adds nothing under a camp's stamina. The camp gives one buff,
  "Camp Benefits", whose tooltip lists each stat ("Stamina increased by 34");
  the icons read it through a hidden tooltip and offer an item only if it gives
  more than the camp does.

Reported by players or assumed, not seen:

- Power Word: Fortitude and Divine Spirit make the stamina and spirit items
  pointless, as Arcane Intellect does for intellect (`also` lists every spell of
  those names in the game data, group forms included).
- A camp's strength, intellect and spirit behave like its stamina.
- Flasks together with elixirs have not been checked at all.

Each of the sixteen auras carries the whole table, which is most of what the
size budget pays for; fewer reminders or icons is the way to shrink it.

## Imbues, oils and stones

The Imbue and Oil buffs offer what you can use now; the preference only breaks
ties. `scroll-tiers.pick(preferred, level, kind)` returns the preferred imbue if
you carry it and it suits the weapon in your hands
(`player-state.weaponKind(16)`: staff, dagger or sword, from the item's class
and subclass), else any other carried imbue that suits the weapon. The preferred
imbue replaces another imbue; a stand-in is only offered on a weapon with no
imbue. `oil-tiers.pick` does the same for oils (preferred line, else the best
Wizard or Mana oil; Blessed only when preferred), and any oil on the weapon
(read from its tooltip, since `GetWeaponEnchantInfo` reports the imbue only)
blocks another. Both are main hand only: a mage's off hand holds an orb or
shield. A rogue's two poison icons work the same way, one per hand (the aura's
name says which): `poison-tiers.pick` gives the chosen line, else the best
poison of any line you carry, and a poison already on that weapon (its tooltip
line, `poison-tiers.tooltip`) blocks another. Of the two poison reminders, the
off hand's stays quiet when both hands use the same line. All four also check
the class themselves (`poison-tiers.suits`): a level 45 mage was told to stock
Instant Poison IV, so the class load condition alone is not relied on for them.

The Oil icon's click goes to the copy of the oil in your bags with the fewest
charges left (`player-state.fewestCharges`, read from each copy's tooltip line
"N Charges"; the button's `item` attribute is then a bag and slot), so a started
oil is used up before a full one is opened. Not verified in the client.

The Fishing Lure icon shows while a fishing pole is in the main hand with no
lure on it and you carry a lure your Fishing skill can use; its click puts the
best of them on the pole (`lure-tiers.pick`, the same button as the Oil icon,
aimed at slot 16). A lure is the pole's temporary enchant, so
`GetWeaponEnchantInfo` (`player-state.weaponEnchant`) says whether one is on.
Unlike Oil it shows in town too: a pole in hand means you are fishing, wherever
that is.

Sharpening stones and weightstones are the melee twin, with no preference: the
weapon picks the line (`stone-tiers.line(slot)`: axes, swords, polearms and
daggers take sharpening stones; maces and staves weightstones; fist weapons
neither; Elemental Sharpening Stone tops both lines). The Weapon Stones reminder
counts the line of the main hand, else the off hand, and starts on for a warrior
or a paladin (a rogue's poisons and a shaman's imbues would be replaced). The
Stone icon offers the best carried stone of that line for the main hand, then
the off hand, on a weapon with no temporary enchant at all (any tooltip line
ending in a time such as "(30 min)": a stone, a poison or an oil), so it never
replaces one. Not verified in the client.

## Trinkets

`General - Use Trinket 1` and `2` (Combat) and `General - Trinket 1` and `2`
(CDs) are about whatever is worn in equipment slots 13 and 14, not about named
items. The cooldown is the game's own `Cooldown Progress (Equipment Slot)`
trigger (`itemSlot`; shown when ready for the Trinket Bar icon and always for
its placeholder, on cooldown for the CD icon), which also supplies the CD icon's
and the placeholder's picture. The Trinket Bar icon's custom trigger asks
`player-state.onUse(slot)` for the worn item, which answers only for a trinket
with something to use (the third value of `GetInventoryItemCooldown`), and sets
the button's macro to use it; a trinket with no use hides the icon, so its grey
placeholder shows (an empty slot has no place). Otherwise they look like the
Combat icons (grey on cooldown, lit when health is below half; the threshold is
in each aura's Conditions tab). A trinket named in the setting
`trinkets.alwaysLit` is lit whenever it is ready: its trigger's `always`
(`shared:trinket-variables.lua`) is a second condition.

`Trinkets` is a dynamic group (a row under the Combat icons) of four
`General - Swap Trinket N` icons, for rotating spare trinkets in while the worn
ones are on cooldown. `lib/trinket-swap.lua` works out one plan per moment for
the whole row: the slots worth swapping (empty, or more than 30 seconds of
cooldown left, since equipping costs 30 seconds; longest wait first) and the
ready spares in the bags (a trinket whose bag cooldown says it has a use). Icon
N shows spare N and its button's macro is `/equipslot <slot> <name>`; spare 1
goes to the slot with the longest wait, spare 2 to the other. The spares are
drawn smaller than the Combat icons, with the word "swap", in the same black
border and white text as every other icon. Four `General - Bag Trinket N` icons
in CDs show the cooldowns of the trinkets in the bags (same library,
`cooldown`), looking like every other CD icon; in combat the numbers are secret,
so an icon that was running is left as it is. What is worn stays until it is on
cooldown and something ready can replace it, with one exception: up to two
**preferred trinkets**, the setting `trinkets.preference` (see
[docs/settings.md]). A preferred trinket lying in the bags ready to wear is
offered first, into a slot that holds something else, even when nothing is on
cooldown, so the trinkets you want to end up wearing come back on. Out of combat
only (the auras load out of combat and their buttons hide in combat); a timer
fires `TRAP_TRINKETS` when a cooldown crosses a line no game event announces.

## Cannibalize

The click's macro is the cast plus what the **Also consume** option says
(Undead > Cannibalize): water (the default), food, food then water, nothing, or
water then food. The macro uses them in the order named, since the first line to
start is what the game takes when they compete. `drinks.pick` and `foods.pick`
choose by item id: conjured water or food first (it is free), then the strongest
bought one you are high enough level to use; "well fed" buff food only with
**Include buff food**, and then only when you carry no other food. The macro is
rebuilt out of combat when your bags or level change.

The icon lights fully at 60% mana or less, or at 50% health or less. Mana is the
native condition on trigger 1 (`percentpower <= 60`). Health cannot be a second
native condition: in the client (2026-12-12) of two such conditions on different
triggers, only the one on trigger 1 ever lit, whichever it was, so a native
condition lights by one hidden percent only. Health is a curve instead
(`lib/curve-glow.lua`). The percent is a secret value (see [secret values]) and
cannot be compared, so, as ForeverAuras does for secret remaining times, a step
curve maps it to an alpha and the answer goes straight to `SetAlpha`:

```lua
local curve = C_CurveUtil.CreateCurve()
curve:SetType(Enum.LuaCurveType.Step)
curve:AddPoint(0, 1)
curve:AddPoint(0.5001, 0)
glow:SetAlpha(UnitHealthPercent("player", false, curve))
```

`glow` is a texture made once on the icon's region (`aura_env.region`, looked up
again on each refresh, as it was not there when the init ran, or not as assumed,
in the first client try), covering all of it on the `OVERLAY` layer's highest
sublevel. It draws the aura's own picture (`displayIcon` 132278, else the
spell's texture from `C_Spell.GetSpellTexture`) at the aura's zoom (0.2 means
texcoords 0.1 to 0.9), so a lit health line looks like the icon at full alpha.
Nothing relies on `region.icon`. It is refreshed on `UNIT_HEALTH` and
`UNIT_MAXHEALTH` of the player and `PLAYER_ENTERING_WORLD` (a frame kept in
`aura_env`), on each run of the trigger (which lists `UNIT_HEALTH:player`; the
shared `spell-action.lua` calls `aura_env.glowRefresh` when an aura has one) and
when the region shows. Each function is looked for first: with `C_CurveUtil`,
`Enum.LuaCurveType` or `UnitHealthPercent` missing the glow stays at alpha 0 and
only mana lights the icon. A debug build says once per load, in the TrapAuras
chat window, whether the region and its icon were there, what was made, and the
type of the answer (never its value).

Known from the client: `C_CurveUtil.CreateCurve`, `UnitHealthPercent`,
`CurveConstants` and `issecretvalue` exist, and out of combat a Step curve with
points (0, 1) and (0.5001, 0) answered 1 at under half health on a 0 to 1 scale
(2026-12-12). The first try did not light the icon, so the drawing is the part
in doubt, not the curve. Unverified: that the glow is drawn above the icon and
that `SetAlpha` takes the secret answer in combat.

## Cannibalize's DoT list

Any damage cancels Cannibalize, so trigger 4 of
`trap/combat/undead-use-cannibalize` is an aura trigger on the player, shown
while none of a list of named harmful auras is present; with one, the icon hides
and its grey placeholder shows, as on cooldown. The list (about 500 names) comes
from datamined tables on wago.tools for the `wowf` build 1.60.1.71139
(2026-11-25): every spell whose effect applies a periodic damage, periodic leech
or periodic damage-percent aura (`SpellEffect.EffectAura` 3, 53 or 89), named
from `SpellName`, minus internal entries (dummy, visual, DNC, PT, test and
similar). The harmful-debuff filter means a helpful aura that shares a name
never matches. About 120 more names exist whose debuff periodically triggers a
damaging spell; they are not included. Aura matching is a hash lookup per name,
but the options window makes one row per name, so leave that section collapsed
in `/fa`. Combat Log triggers were tried first and did not work in the author's
client.

## Dynamic groups

`group` and `dynamicgroup` cannot be converted in place. Change the group's
`regionType` and drop its `uid`: install creates a new group of that name and a
new UID, moves the children in, and deletes the old one. In a dynamic group the
group positions each child in a slot, and a child's own `xOffset` and `yOffset`
(`RegionPrototype.lua` applies them to every region) are added on top, so
children of a dynamic group should have both set to `0` unless a deliberate
nudge is wanted. Layout lives in the group's `grow`, `gridType`, `gridWidth`,
`space`/`rowSpace`/`columnSpace`, `selfPoint`, `anchorPoint`, `xOffset` and
`yOffset`; with `selfPoint = "TOPLEFT"` and a `GRID` the offsets place the
top-left corner of the first slot, relative to the screen center. Children are
ordered alphabetically unless the group sorts them.

## Shopping list

A mailbox, vendor, auction house or bank window counts as being in town
(`stock.shopping`): a mailbox or a bank is often a few yards outside the resting
area (Gadgetzan). A watcher shared by the pack sends `TRAP_SHOPPING` the moment
such a window shows or hides (it hooks their OnShow and OnHide, and looks again
on the next frame after a hide: while Esc closes the mail window, which aura
code cannot hook, the Inbox still says it is visible), and every reminder
listens for it, so the lists below see what the reminders are below in town.

The auction window covers the reminders, so `General - Shopping List` (in
`Controls`) shows what they are below beside it. Each reminder that is below its
maximum puts `{ id, out, town, need }` in the shared table `TrapAurasShort` (in
`stock.update`, keyed by its state table with a weak key, and taken back when it
hides): how many more reach the out-of-town minimum, the in-town minimum and the
maximum (`need`), in whole items. The aura's init code builds a plain frame,
`TrapAurasShoppingList`, docked to the right of the auction window while that is
open: one line per entry with the three amounts ("To min out", "To min town",
"To max"; a dash where you are already there, and a column that no line needs is
left out) and what each costs at the auction price, the totals, and the gold you
have. A click on an amount (or on the name, for the smallest amount there is)
searches for that item with that amount, and a click on a total searches for
every item at once with that column's amounts (`restock-tip.searchAll`): through
Auctionator if installed (which fills its Quantity box with the amount; seen in
the client), else the game's browse box by name. The game's own buy screen is
never driven from addon code: that was tried, and the game then refuses the
purchase as tainted. It listens for `AUCTION_HOUSE_SHOW`,
`AUCTION_HOUSE_CLOSED`, `BAG_UPDATE_DELAYED` and `PLAYER_MONEY` and looks on the
next frame, after the reminders have recounted. The aura's own icon is never
visible (alpha 0). Reminders work without it, and it shows nothing without them.

**At a vendor** the same panel sits beside the merchant window (`MERCHANT_SHOW`,
`MERCHANT_CLOSED`, `MERCHANT_UPDATE`). It keeps only the entries the vendor
sells, prices them at the vendor's price, and a click buys the amount
(`BuyMerchantItem`, a stack at a time, or whole purchases where the vendor sells
several at once) instead of searching. So a reagent vendor shows a mage's runes,
powder and feathers, each only if its reminder is showing, which for portal
runes means a portal spell is trained. Seen in the client (2026-12-06).

## Mail list

`General - Mail List` (in `Controls`) is the same idea at the mailbox, where
auction purchases arrive: a panel, `TrapAurasMailList`, listing each item in
`TrapAurasShort` that is attached to mail in your inbox, with how many are there
and how many more reach each of the three numbers ("To min out", "To min town",
"To max"). It reads the inbox with `GetInboxNumItems`, `GetInboxHeaderInfo` and
`GetInboxItem`, and never counts or opens mail that asks for payment. The mail
window itself is blocked for aura code, so the panel is a child of `InboxFrame`,
placed beside it, so it hides in the same frame as the inbox (seen in the
client: the half-second look alone left it up to half a second after Esc), and
it hooks the inbox's `OnShow` to come back at once on the Inbox tab; it listens
for `MAIL_SHOW`, `MAIL_CLOSED` and `MAIL_INBOX_UPDATE`, and a watcher frame of
its own looks twice a second, because closing the mailbox and switching between
its tabs were seen not to send an event that can be relied on. The list was seen
working in the client.

A click on a line takes that item out of the mail: one attachment (a whole
stack) per step with `TakeInboxItem`, from the last mail back, until the maximum
is reached; "Take all of these" does every line. One more button collects the
gold of every "auction successful" mail: those are the mails with a seller's
invoice (`GetInboxInvoiceInfo`) that still hold money, taken one at a time from
the last (`TakeInboxMoney`). Both look again half a second after each step, read
what is left from the mail itself, and stop when there is nothing more to take,
the mailbox closes, or nothing moves after a few tries (full bags, or the game
refusing). Nothing is deleted. Taking and collecting are not verified in the
client.

## Bank list

`General - Bank List` (in `Controls`) is the same idea at the bank: a panel,
`TrapAurasBankList`, listing each item in `TrapAurasShort` that your bank holds,
with the three amounts of the shopping list ("To min out", "To min town", "To
max"), each no more than the bank has. A click on an amount takes that many into
your bags (the name takes the smallest there is), and a button of the same name
under each column takes the whole column. Items move one stack per step: a whole
stack goes to an empty bag slot, part of one is split off into one, and the next
step waits until the bags show the last. It stops when everything asked for is
in the bags, the bank closes, the bags are full, or nothing moves after a few
tries. Seen in the client (2026-12-08): taking items out from aura code. The
bank is the client's character bank tabs (`Enum.BagIndex.CharacterBankTab_1` on,
bags 6 to 14; seen 2026-12-10), where it names them; there `-1` is the Keyring.
Neither way uses a profession bag or the reagent bag.

The other way, a "surplus" column lists what `TrapAurasSurplus` says you carry
over the maximum, in whole items (an item with charges is left to the surplus
mail), and puts that many into the bank's empty slots the same way, with "Bank
all" under it. Columns with nothing in them are left out.

## Surplus mail

`General - Surplus Mail` (in `Controls`) is for sending what you carry over the
maximum to a bank alt. Each reminder that is over its maximum (red, in town)
puts `{ id, extra, per }` in the shared table `TrapAurasSurplus` (in
`stock.update`; never what you make yourself): `extra` is how far over it is in
its own count, and `per` how many of that count one item is (a weapon oil's five
charges, else 1). On the mailbox's Send Mail tab (while `SendMailFrame` is
visible; a watcher looks twice a second, since the tab has no event, and the
frame's `OnShow` is hooked so the list comes at once) a panel, a child of
`SendMailFrame` so it hides with it, lists them, and one button puts them into
the mail being written, one thing per step:

- A stack that is all surplus is picked up and dropped on the next free
  attachment slot (`ClickSendMailItemButton`).
- A stack that is only partly surplus is split, and the part is first put down
  in an empty bag slot and attached from there on a later step. Dropping a split
  part straight on the mail makes the game attach the whole stack (seen in the
  client). With no empty bag slot it is left out.
- An item with charges goes as whole items whose charges add up to the surplus,
  fullest first (`player-state.copies` reads each copy's "N Charges" line): 6
  surplus charges with oils of 5, 5, 5 and 1 charges is the 5 and the 1.
- An item the game will not attach is put back and left out.

It writes nothing into the "To" or subject boxes: text put there by aura code
taints the send window and the game then refuses to send (checked in the client;
attaching alone is fine). Nor can it copy a name for you to paste:
`CopyToClipboard` is forbidden to aura code (checked in the client). So there is
no bank alt setting; you type the name, and the game fills the subject with the
first item's name. A stack already attached stays in its bag slot, locked, and
counts as sent, so a second click adds nothing and the list shrinks to what is
still to go. It does not send: aura code cannot (ForeverAuras blocks `SendMail`
and the Send button), and the mail is yours to look over.

## Hiding

`General - Hiding`, in the group `Controls`, hides auras for a while. It shows
nothing itself (since 2026-12-09); the Trap button on the minimap is its face.
It is an empty region, with no icon, so not even the preview /fa draws while it
is open (an import, say) shows one. Two words used below: a **chill** hides the
whole pack; an aura **sent away** is hidden on its own.

**Starting it.** Ctrl+Shift+click on an icon sends that aura away;
Ctrl+Shift+click on the minimap button starts a chill when nothing is hidden,
and brings everything back when something is. Both start only once the time
slider (`settings-window` `M.slider`) has a time: OK takes it; Escape, a click
elsewhere or four seconds alone take nothing. Typing `/click DaddyChill 10` also
starts a chill: aura code cannot add a slash command (`SlashCmdList` is blocked
in the aura [sandbox]), so the init code makes a named button that is never
shown; the word after its name, normally a mouse button, is the minutes (5 when
left out, 0 stops).

**How the others hide.** The switch's trigger keeps two shared globals:
`TrapAurasChillUntil`, when a chill ends, and `TrapAurasAway`, the auras sent
away by name. It sends `TRAP_CHILL` at every change. Every other aura ends with
the same small trigger, `source("shared:not-chilling.lua", "function")`, which
listens for `TRAP_CHILL` and is false while a chill runs or its aura is away.
All triggers of an aura are required, so the aura hides. That trigger carries no
library code; with the Hiding aura deleted nothing is ever hidden. What is
hidden, how many and until when goes in `TrapAurasHidden`, for the minimap
button's tooltip.

**How long.** The slider's time, starting from the Hiding **Minutes** setting
(Fiddly Bits, 5 by default). The first aura of a hiding takes it; the rest of
that hiding go at once, for the same time, each starting the clock afresh. When
everything is back the next hiding starts from the setting again.

**The click on an icon.** Two paths take it:

- **An icon under a click button.** The button has `ctrl-shift-type*` set to a
  type the game does not know, so the secure click does nothing, and its
  `PostClick` hands the aura to `TrapAurasSendAway`.
- **Any other icon.** The "not chilling" trigger lists each aura's region in
  `TrapAurasIcons`. While Ctrl and Shift are held (the switch listens for
  `MODIFIER_STATE_CHANGED`) those regions take the mouse and the click; on
  release they are put back, so icons do not block clicks on the world the rest
  of the time.

**In combat.** Click buttons cannot be hidden or shown in a fight (see
[Click buttons]), so nothing is sent away and no chill starts in combat; combat
ends a chill; and ending one in combat brings sent-away auras back only after
the fight. A click button sends its aura away only while the switch exists (its
init sets `TrapAurasSwitch`), so without the Hiding aura nothing can be hidden
that could not be brought back.

**Into a dungeon or raid.** The switch also listens for `PLAYER_ENTERING_WORLD`
and `ZONE_CHANGED_NEW_AREA`; when `IsInInstance()` turns to a dungeon or raid, a
running chill ends. A chill started inside stays.

## Shared helpers

The small libraries most auras use:

- `bandage-timer`: the Recently Bandaged cooldown from our own casts and clock,
  for the Combat bar's bandage (see the Combat bar section above).
- `curve-glow`: lights an icon from a hidden health percent through a step
  curve, for a second line a native condition cannot hold (Cannibalize)
- `single-state`: shows or hides a reminder's one state, and reports a change
  only when something did change.
- `item-info`: an item's name, icon and stack size, asking the game to load
  items it has not seen.
- `secure-attribute`: changes a click button's action outside combat. It is
  apart from `secure-button` so a trigger does not carry the code that builds
  the button.
- `player-state`: buffs (and whether one is running out), item cooldowns, weapon
  enchants, tooltip text, the first empty bag slot (`emptySlot`).
- `skills`: a profession's rank (0 without the profession; an unreadable rank
  hides the profession reminders).
- `settings`, `setting-list`, `settings-window`: the settings (TrapKit's), their
  list and the window (TrapKit's); `aura-settings` and `settings-hooks`, the
  pack's own side of them (see [docs/settings.md]).
- `tour`: the first-run tour (see "First-run tour" above).
- `panel`: the list panels' frame and text lines, and how their rows are sorted,
  shown and fitted (`sort`, `show`, `fit`).

The tests rebuild each dropdown's text from the lookup the code uses
(`campLine`, `imbueLine`, `armor`, `line`), so the two cannot drift apart.

## Glossary

The game and ForeverAuras:

- **Aura**, or **display** (ForeverAuras' own word): one thing ForeverAuras
  shows, such as an icon or a text, or a group of them. Its settings are its
  **definition**, a Lua table.
- **Group**: an aura that holds others. A **static group** leaves each child
  where it was placed; a **dynamic group** lays its children out in a row or
  grid and closes the gaps as they show and hide.
- **Region**: the frame on the screen that ForeverAuras draws for an aura
  (`aura_env.region`).
- **Trigger**: what decides whether an aura shows. A native trigger is one of
  ForeverAuras' own (a cooldown, a buff, health); a custom trigger is Lua. In
  this pack every trigger of an aura must be active for it to show.
- **Trigger state**: what a custom trigger of the "trigger state updater" kind
  (TSU) fills in: one entry per thing to show, with fields such as `show`,
  `stacks` and `icon` that the aura's text and conditions read.
- **Condition**: a rule in an aura's Conditions tab that changes its look
  (alpha, colour) while a trigger's value matches. Several checks can be joined
  with AND or OR; when conditions set the same property, the later one wins.
- **Active trigger** (`activeTriggerMode`): the one trigger whose state supplies
  the aura's name, icon and timer, and which this pack's click buttons read for
  their tooltip. **`iconSource`** and **`progressSource`** can take the icon or
  the timer (the cooldown swipe) from another trigger instead.
- **`onCooldown`**, **`buffed`**: values a native trigger offers its conditions
  when it is set to show always: a cooldown trigger's "on cooldown" (not
  counting the global cooldown), an aura trigger's "the aura is on you".
- **Global cooldown** (GCD): the second or so after most casts when no other
  spell can be cast. The game reports it as a short cooldown on every spell.
- **Load conditions**: the settings (class, race, in combat, ...) that decide
  whether an aura is loaded at all. An aura that is not loaded runs no code and
  costs nothing.
- **Init**: an aura's On Init action, code that runs once when the aura loads.
- **`aura_env`**: a table of the aura's own that its code keeps state in.
- **Custom Options**: a per-aura options tab of ForeverAuras. This pack shows
  only a card there; its settings are elsewhere ([docs/settings.md]).
- **Sandbox**: the restricted environment ForeverAuras runs aura code in. Some
  game functions are blocked, and some (`pcall` and others, see
  [No error handling]) are replaced by a function that does nothing.
- **SavedVariables**: the files under `WTF/Account/<account>/SavedVariables`
  where the game keeps each addon's data. The game reads them at login and
  writes them only on `/reload` or logout. This project's tooling reads them and
  never writes them.
- **`/reload`**: reloads the game's interface: saves SavedVariables, then reads
  the addons' files again.
- **TOC**: an addon's table-of-contents file: its files, the game interface
  version it is for and its SavedVariables.
- **Internal DB version**: ForeverAuras' number for the shape of its saved data
  (`internalVersion` in a definition).
- **Secure frame**, **secure button**: a frame the game trusts to do a protected
  action, such as casting a spell or using an item, when clicked. Addon code can
  set it up but not press it.
- **Combat lockdown**: while you are in combat, addon code cannot show, hide,
  move or change a secure frame, or any frame that holds or is anchored to one.
- **Hardware event**: a real key press or mouse click. Protected actions happen
  only in answer to one, so code cannot cast or use an item on a timer.
- **State driver**: a rule such as `[combat] hide; show` that the game itself
  applies to a secure frame, in combat too.
- **Taint**: when addon code touches the game's own interface, the game may
  refuse a protected action from it afterwards ("action blocked").
- **Secret values**: numbers this client hides from addon code (health, mana,
  cooldown times and the alpha set from them). Code can hand one back to the
  game, but comparing it or doing arithmetic with it raises an error.
- **Native**: built into ForeverAuras or the game, as opposed to this pack's
  code.

This project:

- **UID**: an aura's unique 11-character id, kept when it is renamed or moved.
  The tooling knows an aura by its UID, never by its name.
- **Managed**: an aura that comes from this repository; it carries the
  `_fa_sync` marker (see "Ownership" under [Source]). Every other aura is
  **unmanaged**, and the tooling never changes or deletes it. To **enroll** an
  aura is to bring it into the repository with `make import`. A **ref**
  (`ref.lua`) stands for an unmanaged group that managed auras sit in.
- **Deployment**: the complete set of managed auras that `make install`
  **stages** (writes for AuraSync to find); AuraSync **applies** it on the next
  `/reload`.
- **Preflight**: the checks made before anything is changed; when one fails,
  nothing is.
- **Library**, **module**: the shared code in `lib/`, one module a file, all
  carried by the hidden aura `Trap - Library`. A **marked field** is one written
  with a `libs` mode, which can `require()` modules (see [Runtime libraries]).
- **Debug build**, **release build**: a debug build (`make install`) keeps the
  logging; a release build (`make install DEBUG=0`, every export) leaves it out.
- **In town**: resting (in an inn or a city), or with a mailbox, vendor or
  auction window open.
- **Tier**: one rank of a consumable, such as Minor, Lesser or Greater Healing
  Potion, that opens at a level or a profession rank. A **line** is a series of
  tiers that replace each other.
- **Grace**: how many levels (or profession points) the previous tier still
  counts after a better one opens, so a stack you carry is not ignored at once.
  It falls to nothing at level 60 (or rank 300).
- **Chill**, **sent away**: a chill hides the whole pack for a while; an aura
  sent away is hidden on its own (see [Hiding]).
- **"Not chilling" trigger**: the last trigger of every aura
  (`shared:not-chilling.lua`). It is false while the pack is chilling, the aura
  is sent away, `Trap - Library` is not there yet, or the aura's bar (or the
  aura itself) is turned off in the settings; it also asks `combat-bar` whether
  a bar's icon has a place there. It re-checks on `TRAP_CHILL` and
  `TRAP_LIBRARY`.
- **wago.io**: a site for sharing aura imports; it reviews uploaded code with
  **luacheck**, a Lua linter.

[docs/settings.md]: settings.md#how-it-is-kept-and-read
[docs/todo.md]: todo.md
[disposable-client tests]: developing.md#disposable-client-smoke-test
[Glossary]: #glossary
[SavedVariables]: #glossary
[UID]: #glossary
[TSU]: #glossary
[sandbox]: #glossary
[secure button]: #glossary
[Hiding]: #hiding
[secret values]: #glossary
[grace]: #glossary
[Click buttons]: #click-buttons
[No error handling]: #runtime-libraries
[Source]: #source-and-directional-operations
[Runtime libraries]: #runtime-libraries
[Tulkas22/ForeverAuras `83ab0205cc8725fc5f635f97e04d06dbc80ea181`]: https://github.com/Tulkas22/ForeverAuras/tree/83ab0205cc8725fc5f635f97e04d06dbc80ea181
[LibSerialize v1.0.0]: https://github.com/rossnichols/LibSerialize/tree/31948db085e95807abf4dde4725b14e971df1dcb
[LibDeflate 1.0.2]: https://github.com/SafeteeWoW/LibDeflate/tree/6831edcaa915154e7769d622e0de72ee5d25a882
[Bar macros]: #bar-macros
