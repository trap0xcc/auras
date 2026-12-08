# Architecture

How the project works, in two halves. The first five sections are the tooling:
how auras are kept as files, built, installed and exported. The rest is the
pack: the rules every aura follows and how each kind of aura works.

Source represents the long-term desired set; persisted native game state is the
input for `import`, `pull`, and the install preview. There is no sync history,
per-aura hash, baseline, or manifest. Installation stages one full deployment,
and the in-game companion checks it again against live state before mutation.

## Source and directional operations

**Definitions.** `auras/<path>/aura.lua` and `group.lua` return native display
tables. Each directory represents one object. `ref.lua` describes an unmanaged
structural group via `uid`, `id`, and `regionType`; its UID is mandatory. The
filesystem supplies the parent and membership links. The builder ignores native
`parent` and `controlledChildren` fields in source, and import/pull omit those
fields. Default managed child order is alphanumeric by display name. Unknown
native values are otherwise preserved; unsupported values and shared/cyclic
tables are errors. A display name or path can change without changing its UID.

**Code in files.** Use explicit table values such as
`custom = source("code/init.lua")` for a standalone statement chunk,
`custom = source("code/trigger.lua", "function")` for a chunk returning one
anonymous function, or
`customVariables = source("code/variables.lua", "expression")` for a standalone
`return <expression>` chunk. The latter matches the verified TSU variables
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

Shared code lives in `lib/`. A build copies the modules an aura uses into that
aura, so every aura is self-contained, and at run time the copies share one
running instance.

**A module** `lib/foo.lua` returns
`{name = "foo", dependencies = {...}, init = function(require) ... end}`. The
initializer returns the module table and must not run at build time. A module
declares its direct dependencies, and an aura lists the modules it may use in
its `dependencies.lua`; nothing is inferred, and the build refuses an undeclared
name. Its version is the pack's: the one the build was given, else `develop`
(the `VERSION` file). (A licensed third-party module would go in
`vendor/runtime/` and state its own version; there is none today. The libraries
in `vendor/` are host-only and are never embedded in auras.)

**Which fields get libraries.** Only the fields the author marks: write
`source("code/init.lua", "libs")` for a chunk, or `"function+libs"` /
`"expression+libs"`. An unmarked field is emitted exactly as authored, so
unrelated code (the "not chilling" trigger, custom text) never carries library
code. A mark without a `dependencies.lua`, or on a field that is not executable
code, is an error. `make pull` keeps the mark because it lives in the
definition.

**What a marked field contains.** A small loader, the modules that field can
reach (found from the `require("name")` calls in its code and, recursively, in
the modules' code), and the authored code, which sees a local `require`. For a
function field the wrapper is an expression that builds and returns the authored
function, keeping its parameters and return values.

**Pruning.** Unused code is dropped per aura. A module member written at the
library's standard indentation (`function M.x(...)` ... `end` at 8 spaces, or
`M.x = ...` including a multi-line table) stays only if the code built into that
aura uses it through its module: `M.x` in the module itself,
`require("module").x`, or `name.x` where `name` is a local that was assigned
`require("module")`. So `tiers.count` does not keep another library's `count`.
Where a module is used less plainly (copied to another name, passed on, indexed
with `[ ]`), the rule falls back to the member's name after any dot, which can
only keep too much. Keep library members at that indentation and call them as
`module.name(...)`; a member reached only as `M[name]` inside its own module
would be pruned. A comment in a library is not a use, so a header may name
members freely; an aura's own code is read whole, comments included, because one
of its strings could hold `--` (no library string does). Strings, though, are
read as code: a module local named like a word in one of its strings (`player`
beside `"/use [@player] ..."`) counts as used, is kept, and `make lint` then
reports it unused. Name such a local differently.

**Nothing unused left behind.** wago.io runs a code review (luacheck) over an
upload and reports every unused local and every global set. So after pruning, a
module's own top-level locals that only dropped members used go too (a
`local function`, or a `local` whose value has no side effect: a `require`, a
table, a literal), and a module that requires nothing more takes no `require`
parameter. In a release build a handler whose body was only a debug log takes no
parameters. Globals the pack shares are written `_G.TrapAurasX`. Wago still
reports reading `_G` and game or addon globals its WoW Forever list lacks
(`AuctionHouseFrame`, `Auctionator`, `issecretvalue`...); those are accepted,
and `-- luacheck:` comments do not help (wago ignores them). Modules never touch
`aura_env` (a test reads `lib/` for it), so the loader does not hide it. Long
data lines (over 120 characters) are left as they are.

**One running instance.** The loader keeps instances in the shared table
`_G.TrapAurasModules` (in the aura sandbox `_G` is one table all auras share,
see `AuraEnvironment.lua`). An instance is keyed by the module's name and a hash
of the code that was built (after pruning, with the keys of the modules it uses,
and debug or release). The first aura to ask runs the initializer; the others
reuse the result. Auras that kept different parts of a module get different keys
and so never share an instance, which is why the version number is only
bookkeeping. Treat a returned library as immutable, keep frames, counters and
callbacks in each aura's own `aura_env`, and pass state to library functions
explicitly: a module must never capture `aura_env`.

**No error handling.** Aura code cannot call `pcall`, `xpcall`, `setfenv`,
`getfenv`, `loadstring` or `securecall`: `AuraEnvironment.lua` answers those
names with a function that does nothing, and ForeverAuras 1.4.0 behaved the same
in the client. So the loader and the modules never catch errors; a failing
initializer raises and publishes nothing. `tests/sandbox.lua` emulates the
blocked names in tests.

**Debug and release.** Code only a debug build needs sits between a `--@debug@`
line and a `--@end-debug@` line. A release build deletes those blocks from
library code and authored fields before wrapping them, and also drops comments,
blank lines and indentation. `lib/log.lua` has no off switch: every call to it
is inside such a block, so a release build, which includes only the modules its
code still requires, leaves it out. The initializer's optional second argument
is `build`, currently `{debug = boolean}`. `make install` builds debug unless
`DEBUG=0`; `make export` always builds release.

**Logging.** `log.print` prints to chat and appends a timestamped line to the
global `TrapAurasLog` when it exists (capped at 500). AuraSync creates that
table and lists it in its TOC `SavedVariables`; the game persists it on reload,
and `make logs` reads it back. A missing table is ignored, so distributed auras
do not depend on AuraSync. There is no live channel out of the client: saved
variables are written only on `/reload` or logout, and `/chatlog` wrote nothing
to `Logs/` in the client, so the log cannot be followed with `tail -f`.

**Installs can be pulled back; exports cannot.** An installed field is wrapped
in marker comments (`--[=[TrapAuras:bundle:1:<mode>]=]`,
`--[=[TrapAuras:authored:1]=]`, `--[=[TrapAuras:end:1]=]`) so `make pull` can
find the authored code again; it validates the wrapper, keeps the authored Lua
and ignores edits to the generated part. A pulled field that equals the repo's
file with its debug blocks removed counts as unchanged. An export is built with
the clean flag and carries no markers. Importing a bundle the tooling recognises
is refused, with instructions to restore the original source and dependencies,
rather than silently producing an aura with missing library code.

## Shared source files

`source("shared:x.lua", mode)` is the file `shared/x.lua` at the top of the aura
tree (`auras/shared/`), for code that many auras carry unchanged: the "not
chilling" trigger that is in every aura, the custom variables of the low-item
reminders, and the few lines that make an aura's click button or hand a reminder
to its library. A shared file may call `require()`; the field then names a
`libs` mode as any other does, and the aura's `dependencies.lua` lists the
modules. It is still an explicit reference at the field, and each built aura
still carries its own copy, so the auras stay independent. `make pull` keeps the
reference; text edited in the game is written back to the shared file, and if
two auras come back with different text for it the pull stops and says so. Logic
belongs in `lib/`; a shared file is the glue that would otherwise be copied.

It also shrinks the export string a great deal. LibSerialize writes a string it
has already written as a short reference, so a built field that comes out
byte-identical in several auras (the same shared file, and the same pruned
libraries behind it) is in the import string once. Moving five auras' own copies
of the hidden macro button onto `shared:macro-button-hidden.lua` took the Trap
string from 149,877 to 142,412 characters (2026-12-07).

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
and external-client import compatibility still need the disposable-client tests
in `DEVELOPING.md`.

## Names

The root group is `Trap`. Every aura's name says who it is for, and a test
checks that its load conditions agree:

- `General - ` is for any class and race, and has no class or race condition.
  The exceptions are the auras about mana (`General - Mana Pots`,
  `General - Use Mana Potion`, `General - Water`), which load only for the
  classes that have mana.
- `Mage - ` loads for the mage class, `Undead - ` for the undead race.
- `Engineering - ` and `Mining - ` are for anyone with that profession.
  ForeverAuras has no load condition for a profession, so their own triggers
  hide them without it (and again if you drop the profession).

Each aura's folder under `auras/trap` is its name in lower case with dashes
(`General - Pet` is `buffs/general-pet`). Auras are found by name in a few
places, which must follow a rename: `group-config.read("General - Buff Food")`
and `read("General - Camp Item")`, the Buffs group's sort function, and Daddy
Chill, which looks for the `General - Swap Trinket N` icons so it can sit below
their row while that shows. The installer orders a group's children
alphabetically.

## Custom Options layout

Every aura with options opens with the same card of three description elements:
the pack's name as a large coloured title, a small grey line with the version
and the author, and a small grey line with the repository's address. The version
line is written `version("...%s...")`, so it shows the version the build was
given, or `develop` (see "Versions and releases" in `DEVELOPING.md`), like the
modules' (a build-time call like `source()`, kept by `make pull`); identical
text, so the merged view shows it once. For breathing room there is a blank line
(a description whose text is one space) under the card and at the end of every
section. Options are in collapsible option groups (sections), on the aura they
are about. The top level follows the name prefix: everything a `General - ` aura
has is inside a **General** group, and likewise **Mage**, **Undead**,
**Engineering** and **Mining**. Inside those:

- Every low-item reminder has the same general sections, in this order:
  **Items** (uses per hour, warn at hours, stock in town hours) and **Tiers**
  (grace, always count lower tiers). They appear once under General and once
  under Mage. Each Items section opens with a description element (text only, no
  key) saying the values are best set on the aura itself, since typing one with
  a group selected writes it to every reminder in the group; the text is
  identical everywhere so the merged view shows it once per section.
- A reminder with a choice has that section after them: `bombs` (Bomb type),
  `food` (Buff food stat). The Imbue Scroll and Weapon Oils reminders have their
  `imbue` / `oil` section (Preferred imbue, Preferred oil) *first*, and so do
  the Imbue and Oil buffs: the reminder stocks its preference and the buff
  offers its own first (see "Imbues and oils"), and because the sections are
  identical the parent view shows each once and edits both.
- The other buffs have only their own: `campfire` (Camp item), `armor` (Armor),
  `pet` (Default pet, Summon pets with no bonus).

Cannibalize has an **Undead** group with its own section (Also consume, Include
buff food), listed after Shenanigans. **Shenanigans** stays at the top level,
outside the prefix groups, because a mage aura and an undead aura share it:
Comprehend Scrolls, Cannibalize and the bomb macros
(`Engineering - Bomb Macros`, a quip box for bombs and one for target dummies)
each have one Shenanigans section with Quip every N clicks (the same on all) and
that aura's own quips (`comprehendLines`, `cannibalizeLines`, `bombLines`,
`dummyLines`: a multi-line box, one quip per line). Chat sent by code is refused
in a fight, so none of them speaks there. The pack's quips are the default value
of that box and are kept nowhere else, so a player can change or delete any of
them; `lib/quip-rhythm.lua` only reads the box and decides when to speak, and an
empty box never speaks.

The options screen draws a section inside a group at the same indent as the
group, so a nested section's name starts with `    - ` (four spaces, a dash):
`    - Items`. A test holds that.

**How the parent view merges them.** Selecting a group lists its children's
options merged by ForeverAuras' `mergeOptions` (WeakAuras `AuthorOptions.lua`):
two options are the same when type, name, key, groupType, limitType and size
match; each aura's options are walked in order with a cursor that only moves
forward (a match is merged into the existing entry, anything else is appended);
a matching section's options are merged the same way, so Shenanigans shows once
with all three settings while each quip aura alone shows only its own. The
consequence for the order: within an aura, options that an earlier aura
(children go in tree order, alphabetical) has already listed must come before
the new ones, or they are listed again. That is why the general sections come
first and a choice section last, and why Grace has the same name everywhere. A
test replays the merge at every depth and checks that nothing is listed twice,
and pins the order the sections come out in. With the whole pack selected the
top groups appear in the order their first aura introduces them (General, Mage,
Shenanigans, Undead, Engineering, Mining), not alphabetically.

An aura's `aura_env.config` has only its own, one level down per group
(`config.general.items.rate`); nothing is inherited through the hierarchy, and
the screen shows a group's children's options, not the group's own, so there is
nothing to set on a group.

A choice that two auras need sits on the one that owns it and the other reads it
with `group-config` (`require("group-config").read("Imbue").imbue`; cached two
seconds): the camp item (Camp Item) and the buff food stat (Buff Food).
`stock.read` and `group-config.flatten` read sections as if their values were at
the top.

## Click buttons

An icon you can click needs a secure button, and the game sets hard rules for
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
- Such an icon must sit at a fixed place. A dynamic group would slide it off its
  button in combat, so these auras live in the static group `Combat`
  (`tests/alerts.lua` enforces it).
- A button whose action is set by a trigger (the best potion you carry) keeps
  that action while the item is on cooldown. Clearing it would leave a dead
  button when the cooldown ends mid-fight.

**Clicks.** Every button answers both mouse buttons (`type` and `macrotext`,
never `type1`). Ctrl+Shift+click is reserved: it hides the aura (see "Daddy
Chill"). The button covers the icon, so it shows the item's or spell's tooltip
itself.

## Combat

`General - Combat Backdrop` is a rounded, half-transparent dark panel behind the
eight Combat places (two rows of four), with darker wells on them so they read
as one set; a test keeps every Combat icon inside it. The panel is drawn by
`lib/rounded-panel.lua` from seven textures: four corners cut from the round
mask the game ships for portraits, and plain bands between them.

Items, Buffs and CDs have no panel. Behind a dynamic group a panel is the box of
its whole grid, leaving an empty strip beside a short row, whether ForeverAuras'
own group border (which also came out square and bevelled) or one fitted to the
icons; both were tried in the client. Rounding the corner icons with the action
buttons' mask was tried too: that mask is smaller than its texture, so the icons
shrank, and their borders stayed square.

**Health, mana and cooldown numbers are hidden from addons** in this client
(secret values; comparing one throws). The Combat icons therefore layer three
things:

1. Trigger 1 is the game's own Health or Power trigger. The aura's alpha is 0.3,
   and a condition on that trigger sets it to 1 while the percent is low. The
   threshold lives in the aura's Conditions tab, because a condition cannot read
   Custom Options. The icon is dim rather than invisible because its button
   cannot be switched off by health or mana.
2. A custom trigger covers what the addon can know: the item is carried or worn,
   the spell is known, it is off cooldown. `lib/action-icon.lua` is the shared
   code. While something is on cooldown it sets a timer that fires
   `FA_REGEN_CHECK`, so the icon returns when the cooldown ends.
3. The last trigger is "not chilling", as on every aura.

An icon's alpha cannot be read back either (it is set from a secret value), so a
button cannot follow its icon's fade; the tooltip is suppressed only when an
alpha is readable and zero. A condition on a trigger's `Active` variable was
tried to keep these auras always active, and it evaluated false in the client.

## Cooldown icons

Most CDs auras are one native Cooldown Progress trigger with no code. The four
that share a cooldown between several spells or items (Fire Blast, Bomb, Potion,
Mana Gem) add a second trigger (`lib/cooldown-cause`) whose one state carries
the icon of whatever you last used among those; `iconSource = 2` takes the
aura's icon from it.

## Stock reminders

The Items auras ("low on X") all work the same way, through `lib/stock.lua`.

**Thresholds.** A reminder's Custom Options hold hours, not item counts. From
those the library derives three counts: `critical` (show anywhere at or below
it), `town` (in town, show below it) and `max` (in town, show in red above it).
Nothing else repeats a threshold, so nothing can drift.

**Hours, not counts.** The options are `rate` (uses per hour), `urgent` (hours
left that warn anywhere; 0 warns only when you have none, -1 turns it off) and
`supply` (hours to hold in town; same 0 and -1). Then critical = rate x urgent,
town = rate x supply, and the red maximum is the town stock rounded up to whole
stacks of the item. There is no red maximum while the in-town warning is off.

**One trigger.** A single custom trigger counts the items and keeps one state
with `stacks`, `over`, `icon`, `name` and `range`. A condition on `over` colours
the icon red, and `%range` in the aura's text shows `(town-max)` in town or
`(critical+1-max)` out of it. There is no custom text function, which would be
one more code field carrying the libraries.

**When it stays hidden.** A reminder hides rather than nags when you cannot use
the item: no tier of it is open at your level, you lack the profession (or
dropped it), or you have not learned the spell that needs it.

**Tiers.** Most consumables come in tiers that open at a level or a profession
rank. `lib/tiers.lua` is the engine: the best tier you can use counts, and so
does the previous one for a grace period that falls to nothing at level 60 (or
rank 300). The **Always count lower tiers** option counts every tier you can
use. Reminders with a **Tier to stock** setting (elixirs, scrolls, Campfire
Kits) ask for a tier below the best, one lower by default. A dropdown stores the
position of its choice, so lists only ever grow at the end.

The item lists live in small libraries, each with its provenance in its header,
all from WoW Forever 1.60.1.71139 item data:

- `potion-tiers`: Healing and mana potions.
- `foods`, `drinks`: Plain food and drinks, grouped around the item a vendor
  sells at each level (`tiers.around`); the reminder always shows that item.
- `food-tiers`: Buff food, by the stat chosen in a dropdown.
- `scroll-tiers`: Familiar scrolls; imbue scrolls by the effect chosen.
- `craft-tiers`: Bombs, target dummies, campfire kits and camp items, by
  profession rank (`lib/skills.lua`).
- `consumable-lines`: Elixirs, scrolls and flasks (see their own section).
- `conjured`: which rank of Conjure Water or Food to cast: the best one whose
  cast makes at least "Switch rank at" (a new rank makes 2, and 2 more a level).
  For a friendly player you target, the best one you know that they can use.
- `macro-item`: a hidden named button that uses one item, for a `/click` line of
  a macro the user made.
- `bandages`: bandages by the First Aid skill they need.
- `bar-macro`: gives a macro the user made the icon and tooltip of an item;
  keeps the list of the pack's macros (`TrapAurasMacros.list`) that the line in
  the README, the `Macros-Trap` macro and `General - Update Macros` work from.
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

## Elixirs, scrolls and flasks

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
once. They warn only in town by default, since these are optional. Each also has
**Tier to stock**: the reminder names and counts that tier, a better one you
carry counts too, and lower ones count by the usual grace. Lower tiers give most
of the bonus for far less gold, which is why the default is below the best.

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

## Imbues and oils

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
shield.

The Oil icon's click goes to the copy of the oil in your bags with the fewest
charges left (`player-state.fewestCharges`, read from each copy's tooltip line
"N Charges"; the button's `item` attribute is then a bag and slot), so a started
oil is used up before a full one is opened. Not verified in the client.

## Trinkets

`General - Use Trinket 1` and `2` (Combat) and `General - Trinket 1` and `2`
(CDs) are about whatever is worn in equipment slots 13 and 14, not about named
items. The cooldown is the game's own `Cooldown Progress (Equipment Slot)`
trigger (`itemSlot`; ready for the Combat icon, on cooldown for the CD icon),
which also supplies the CD icon's picture. The Combat icon's custom trigger asks
`player-state.onUse(slot)` for the worn item, which answers only for a trinket
with something to use (the third value of `GetInventoryItemCooldown`), and sets
the button's macro to use it; a trinket with no use, or an empty slot, shows
nothing. Like the other health icons they are dim until health is low (35
percent for slot 1 and 50 for slot 2; the threshold is in each aura's Conditions
tab).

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
**preferred trinkets**, named in the Custom Options of
`General - Swap Trinket 1` (the other three icons read them from there). A
preferred trinket lying in the bags ready to wear is offered first, into a slot
that holds something else, even when nothing is on cooldown, so the trinkets you
want to end up wearing come back on. Out of combat only (the auras load out of
combat and their buttons hide in combat); a timer fires `TRAP_TRINKETS` when a
cooldown crosses a line no game event announces.

## Cannibalize

The click's macro is the cast plus what the **Also consume** option says
(Undead > Cannibalize): water (the default), food, food then water, nothing, or
water then food. The macro uses them in the order named, since the first line to
start is what the game takes when they compete. `drinks.pick` and `foods.pick`
choose by item id: conjured water or food first (it is free), then the strongest
bought one you are high enough level to use; "well fed" buff food only with
**Include buff food**, and then only when you carry no other food. The macro is
rebuilt out of combat when your bags or level change.

## Cannibalize's DoT list

Any damage cancels Cannibalize, so trigger 3 of
`trap/combat/undead-use-cannibalize` is an aura trigger on the player that is
active only when none of a list of named harmful auras is present. The list
(about 500 names) comes from datamined tables on wago.tools for the `wowf` build
1.60.1.71139 (2026-11-25): every spell whose effect applies a periodic damage,
periodic leech or periodic damage-percent aura (`SpellEffect.EffectAura` 3, 53
or 89), named from `SpellName`, minus internal entries (dummy, visual, DNC, PT,
test and similar). The harmful-debuff filter means a helpful aura that shares a
name never matches. About 120 more names exist whose debuff periodically
triggers a damaging spell; they are not included. Aura matching is a hash lookup
per name, but the options window makes one row per name, so leave that section
collapsed in `/fa`. Combat Log triggers were tried first and did not work in the
author's client.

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

A mailbox, vendor or auction house window counts as being in town
(`stock.shopping`): a mailbox is often a few yards outside the resting area. A
watcher shared by the pack sends `TRAP_SHOPPING` when such a window opens or
closes, and every reminder listens for it, so the lists below see what you are
short of in town.

The auction window covers the reminders, so `General - Shopping List` (in
`Controls`) shows what they are short of beside it. Each reminder, while it is
showing and short, puts `{ id, need, least }` in the shared table
`TrapAurasShort` (in `stock.update`, keyed by its state table with a weak key,
and taken back when it hides): `need` is a full stock, `least` what makes the
reminder go away where you are. The aura's init code builds a plain frame,
`TrapAurasShoppingList`, docked to the right of the auction window while that is
open: one line per entry with the two amounts and what each costs at the auction
price, the two totals, and the gold you have. A click on an amount (or on the
name, for the smaller amount) searches for that item with that amount, and a
click on a total searches for every item at once with that column's amounts
(`restock-tip.searchAll`): through Auctionator if installed (which fills its
Quantity box with the amount; seen in the client), else the game's browse box by
name. The game's own buy screen is never driven from addon code: that was tried,
and the game then refuses the purchase as tainted. It listens for
`AUCTION_HOUSE_SHOW`, `AUCTION_HOUSE_CLOSED`, `BAG_UPDATE_DELAYED` and
`PLAYER_MONEY` and looks a moment later, after the reminders have recounted. The
aura's own icon is never visible (alpha 0). Reminders work without it, and it
shows nothing without them.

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
and how many you are short. It reads the inbox with `GetInboxNumItems`,
`GetInboxHeaderInfo` and `GetInboxItem`, and never counts or opens mail that
asks for payment. The mail window itself is blocked for aura code, so the panel
is placed beside `InboxFrame` and shows while that frame is visible; it listens
for `MAIL_SHOW`, `MAIL_CLOSED` and `MAIL_INBOX_UPDATE`, and a watcher frame of
its own looks twice a second, because closing the mailbox and switching between
its tabs were seen not to send an event that can be relied on. The list was seen
working in the client.

A click on a line takes that item out of the mail: one attachment (a whole
stack) per step with `TakeInboxItem`, from the last mail back, until the
shortfall is covered; "Take all of these" does every line. One more button
collects the gold of every "auction successful" mail: those are the mails with a
seller's invoice (`GetInboxInvoiceInfo`) that still hold money, taken one at a
time from the last (`TakeInboxMoney`). Both look again half a second after each
step, read what is left from the mail itself, and stop when there is nothing
more to take, the mailbox closes, or nothing moves after a few tries (full bags,
or the game refusing). Nothing is deleted. Taking and collecting are not
verified in the client.

## Surplus mail

`General - Surplus Mail` (in `Controls`) is for sending what you carry too much
of to a bank alt. Each reminder that is over its maximum (red, in town) puts
`{ id, extra, per }` in the shared table `TrapAurasSurplus` (in `stock.update`;
never what you make yourself): `extra` is how far over it is in its own count,
and `per` how many of that count one item is (a weapon oil's five charges, else
1). On the mailbox's Send Mail tab (while `SendMailFrame` is visible; a watcher
looks twice a second, since the tab has no event) a panel lists them, and one
button puts them into the mail being written, one thing per step:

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

## Daddy Chill

`General - Daddy Chill`, in the group `Controls`, is a switch that hides the
pack for a few minutes.

**Starting it.** Aura code cannot add a slash command (`SlashCmdList` is blocked
in the aura sandbox, see `AuraEnvironment.lua`). So the aura's init code makes a
named button that is never shown, and the switch is typed as
`/click DaddyChill 10`: the word after the name, normally a mouse button, is the
minutes (5 when left out, 0 stops). Clicking the switch's own icon also stops
it.

**How the others hide.** The click sends a `DADDYCHILL` event. The switch's
trigger sets the shared global `TrapAurasChillUntil` to the time the chill ends,
shows an icon with the time left, clears the flag when the time is up or combat
starts, and sends `TRAP_CHILL` at every change. Every other aura ends with the
same small trigger, `source("shared:not-chilling.lua", "function")`, which
listens for `TRAP_CHILL` and is false while the flag is in the future. All
triggers are required, so the aura hides. That trigger carries no library code.
With the Daddy Chill aura deleted the flag is never set and every aura works as
before, which keeps the auras independent.

**One aura at a time.** Ctrl+Shift+click on any icon of the pack sends that aura
away: its name goes into the global `TrapAurasAway`, the same trigger hides it
(in combat too), and the switch's icon shows how many are away and a clock. The
clock is the **Minutes** option of the switch (5 by default), and each aura sent
away starts it afresh; when it runs out they all return (after the fight, if you
are in one). Clicking the switch's icon, `/click DaddyChill 0` or a reload
brings them back at once. Ctrl+Shift+click on the switch's own icon hides the
whole pack for the same number of minutes, which is the way to start a chill
without typing anything: hide one icon, then the switch. Two paths take the
click on an ordinary icon:

- **An icon under a click button.** The button has `ctrl-shift-type*` set to a
  type the game does not know, so the secure click does nothing, and its
  `PostClick` records the aura.
- **Any other icon.** The "not chilling" trigger lists each aura's region in
  `TrapAurasIcons`. While Ctrl and Shift are held (the switch listens for
  `MODIFIER_STATE_CHANGED`) those regions take the mouse and the click; on
  release they are put back, so icons do not block clicks on the world the rest
  of the time.

**In combat.** Click buttons cannot be hidden or shown in a fight (see "Click
buttons"), so: nothing is sent away in combat; a chill cannot be started in
combat; and stopping the switch in combat ends the chill at once but brings the
sent-away auras back only when the fight is over. A click button sends its aura
away only while the switch exists (its init sets `TrapAurasSwitch`), so without
the Daddy Chill aura nothing can be hidden that could not be brought back.

**Into a dungeon or raid.** The switch also listens for `PLAYER_ENTERING_WORLD`
and `ZONE_CHANGED_NEW_AREA`; when `IsInInstance()` turns to a dungeon or raid, a
running chill ends. A chill started inside stays.

## Shared helpers

The small libraries most auras use:

- `single-state`: shows or hides a reminder's one state, and reports a change
  only when something did change.
- `item-info`: an item's name, icon and stack size, asking the game to load
  items it has not seen.
- `secure-attribute`: changes a click button's action outside combat. It is
  apart from `secure-button` so a trigger does not carry the code that builds
  the button.
- `player-state`: buffs, item cooldowns, weapon enchants, tooltip text.
- `skills`: a profession's rank (0 without the profession; an unreadable rank
  hides the profession reminders).
- `group-config`: flattens an aura's option groups, and reads another aura's
  options by name (cached, because `GetData` copies the whole aura).
- `panel`: the text line and frame look of the list panels.

Dropdown choices are stored by position, so lists only grow at the end. A
dropdown's text comes from its library (`campLabels`, `imbueLabels`,
`armorLabels`) and the tests check it against the aura.

[Tulkas22/ForeverAuras `83ab0205cc8725fc5f635f97e04d06dbc80ea181`]: https://github.com/Tulkas22/ForeverAuras/tree/83ab0205cc8725fc5f635f97e04d06dbc80ea181
[LibSerialize v1.0.0]: https://github.com/rossnichols/LibSerialize/tree/31948db085e95807abf4dde4725b14e971df1dcb
[LibDeflate 1.0.2]: https://github.com/SafeteeWoW/LibDeflate/tree/6831edcaa915154e7769d622e0de72ee5d25a882
