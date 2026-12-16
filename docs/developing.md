# Developing TrapAuras

Welcome, and thank you for helping. This page takes you from a fresh checkout to
editing the pack and trying your change in the game. You do not need to know the
tooling's internals to start: [README.md] has the overview of the pack, and
[docs/architecture.md] explains how things work underneath, with a [glossary] of
the terms used here.

**What you need:** Linux with GNU Make and rootless Podman, and a WoW Forever
client with [ForeverAuras]. All the tooling runs in a container with no network,
so nothing else is installed on your machine.

**The short version:**

```sh
make image                    # once: build the tooling container
cp .env.example .env.local    # then set your two game paths (below)
make test                     # everything checks out
make install                  # stage the pack for the game
```

Then `/reload` twice in the game: the first applies the pack, the second saves
it. The rest of this page explains each step and what can go wrong.

**How it fits together.** The auras live as Lua files in this repository, and
git is where your work is kept. `make install` builds them and stages them for a
small developer-only addon, AuraSync (in `companion/`), which applies them in
the game on the next `/reload`. `make pull` goes the other way and writes edits
you made in `/fa` back into the files. Players who only import the pack never
need AuraSync.

**Compatibility:** reviewed against [ForeverAuras `83ab020`] (WoW Forever
interface `16001`, internal DB version `90`) and used daily on ForeverAuras
1.4.0 (`91`). Back up with `make backup`, and use the smoke test below in a
disposable client before trusting anything the other documents do not list as
verified.

**Use `make export` for distribution**, never the game's own `/fa` export of an
installed aura: that can carry the marker the tooling puts on managed auras
([why]).

## Setup and commands

Run `make image` once to build the pinned tooling image; normal runs use no
network. Set the following variables in your environment. The committed `.envrc`
loads them with [direnv] from a gitignored `.env.local`; Make and the tools only
read the environment:

```sh
cp .env.example .env.local   # then edit the paths
direnv allow
```

Without direnv, export the variables however you like.

- `WOW_SAVEDVARIABLES`: Absolute account directory at
  `WTF/Account/<account>/SavedVariables`, containing `ForeverAuras.lua`. The
  tooling only ever reads it (the container mounts it read-only).
- `WOW_ADDONS`: Absolute game `Interface/AddOns` directory. Only install uses
  it; it reads `ForeverAuras/` and writes to `AuraSync/`. Paths with spaces
  work, but Podman's comma-separated mount syntax does not support commas in
  these paths.

| Command                       | Behavior                                                                |
| ----------------------------- | ----------------------------------------------------------------------- |
| `make image`                  | Build the pinned tooling image.                                         |
| `make help`                   | List commands; no game or container needed.                             |
| `make backup`                 | Copy game SavedVariables to `backups/`.                                 |
| `make recover`                | Print commands to `make pull` from a backup.                            |
| `make logs`                   | Show AuraSync status and the saved debug log.                           |
| `make import`                 | Browse, preview, and enroll displays.                                   |
| `make pull`                   | Update source from persisted game data.                                 |
| `make validate`               | Check source, dependencies, and Lua 5.1 syntax.                         |
| `make lint`                   | luacheck over the built code (as wago.io reads it), `tools/`, `tests/`. |
| `make wago [TAG=v1.2.3]`      | Upload a GitHub release to the wago.io import.                          |
| `make release`                | Tag a commit and push the tag; GitHub builds the release.               |
| `make size`                   | Show the code each built aura carries, and the export size.             |
| `make install DRY_RUN=1`      | Preview a deployment without writing files.                             |
| `make install DEBUG=0`        | Stage a release build: no debug code at all.                            |
| `make install`                | Stage the complete desired set.                                         |
| `make install RESET_CONFIG=1` | Also reset every setting (and what auras remember).                     |
| `make install RELOAD=1`       | AuraSync asks to reload once changes are applied.                       |
| `make uninstall`              | Stage an empty set: the game deletes every managed aura and setting.    |
| `make config`                 | Write the settings the game saved to `build/config.lua`.                |
| `make export`                 | Export the whole pack (`AURA=` one, `PICK=1` choose).                   |
| `make test`                   | Run host and mocked addon tests with fixtures.                          |
| `make check`                  | Run `test`, `validate` and `lint` at once; fails if any does.           |
| `make clean`                  | Remove generated `build/` only.                                         |
| `make uids`                   | Give new auras their UID in the source; run before committing one.      |
| `make docs`                   | Reformat the Markdown files (see `AGENTS.md`).                          |
| `make gamedata`               | Look items up in game data tables (`GAMEDATA=<dir> Q=<ids>`).           |
| `make consumable-lines`       | Regenerate the elixir, scroll and flask table from game data.           |

Validation checks definitions, hierarchy, and source paths. Validation and
export do not need a game client. Export writes to
`build/exports/<slug>-<uid>.txt` by default. Cleaning `build/` does not
uninstall AuraSync or remove a staged deployment.

### Selecting displays

Without selectors, `make export` writes the whole pack (each top-level group as
one string) and `make import` requires a terminal, as does `make export PICK=1`.
Import lets you browse by ancestry, filter, select multiple auras or groups, and
preview your choices. Selecting a group enrolls its descendants recursively.

Pass `AURA` for one UID, exact display name, or exact path. For multiple
selections, pass `SELECT` with one selector per line. Import paths use native
display names; export paths are relative to `auras/`:

```sh
make import AURA='Trap/Items/General - Pots'
make export AURA=trap/items/general-pots
```

If a selector is ambiguous, use the `uid:` prefix to match only the UID. To
print exactly one encoded string, add `STDOUT=1`:

```sh
make export AURA=trap/items/general-pots STDOUT=1
```

If using `make -C`, add `--no-print-directory` to keep Make's directory notices
out of redirected output.

## Workflow

Two things to keep in mind throughout. The tooling only ever sees what the game
has saved to disk, which happens on `/reload` or logout, never your live
session. And it never writes either addon's [SavedVariables]: the game applies a
staged [deployment] itself, through AuraSync.

### From files to the game

1. Edit `auras/` and `lib/`, then run `make validate`.
2. Optionally preview with `make install DRY_RUN=1`. It shows the whole
   deployment against the game's saved state, writes nothing and assigns no
   UIDs.
3. Run `make install`. It backs up first (and stops if that fails), validates
   the source, gives new auras their UIDs once, and stages the complete set.
4. `/reload` in the game. AuraSync applies the staged set, replacing any edits
   made in `/fa` to managed auras since the last pull.
5. `/reload` once more, or log out, to save the result: the first reload saved
   the state from before the deployment was applied. With
   `make install RELOAD=1` AuraSync asks with the game's own dialog once a
   change has applied (never when nothing changed or the apply failed): its
   Reload button does this reload; Later, its close button or Escape leaves it
   for later. The game blocks `ReloadUI` unless it comes from a click, so
   AuraSync cannot reload by itself.

`make install` ends by saying what the game needs:
`/reload to apply it, then /reload again to save` when auras change, or that
there is nothing to reload for. It compares with the game's last saved state, so
edits made in `/fa` since the last `/reload` are not counted.

A line in the top left corner of the game shows the commit that was installed
(`-dirty` with uncommitted changes) and where it stands:
`applied, /reload to save` after step 4, `saved` after step 5, `up to date` when
the deployment changed nothing, or `failed`. A newer `make install` shows only
after the next `/reload`, when the game reads addon files again.

The first install needs AuraSync enabled in the client's AddOns list, and a
client restart if it is not listed yet.

**An empty `auras/` is still a valid deployment: applying it deletes every aura
AuraSync manages on that client.** `make uninstall` stages exactly that on
purpose (`DRY_RUN=1` previews it), then `/reload` as after an install: useful
before importing an exported string to check it on its own. It resets the
settings too, as `RESET_CONFIG=1` does (`RESET_CONFIG=0` does not), and the
corner line then says `uninstalled` instead of a commit. Auras it does not
manage are never deleted; those inside a deleted group move to the nearest
surviving ancestor, or to the top level.

### From the game to files

After editing in `/fa`, `/reload` (or log out) and run `make pull`. It updates
every enrolled aura by [UID], including code, names and directory moves, and
reports UIDs it could not find without removing them. Review the result with
`git diff` and commit it yourself.

To bring in auras that are not in the repository yet, `/reload` and run
`make import`. It enrolls only what you select, adding references for ancestor
groups that stay unmanaged.

### Backups and recovery

`make install` runs `make backup` first, which also works on its own. It copies
`ForeverAuras.lua`, `AuraSync.lua` and the game's `.bak` copies of each into a
new, gitignored `backups/<timestamp>/` (`BACKUP_DIR` changes the place). The
copy is the game's last saved state, so `/reload` first if recent edits should
be in it. A dry run makes no backup, and `make clean` never removes one.

- **To restore the game:** close it and copy the files back into
  `$WOW_SAVEDVARIABLES`.
- **To restore the repository from a backup:** `make recover` (the newest, or
  `make recover BACKUP=<timestamp>`) runs nothing; it prints two commands, an
  `export WOW_SAVEDVARIABLES=...` for the current shell and a one-off
  `WOW_SAVEDVARIABLES=... make pull`. Run one of them, not both, and review the
  result with `git diff`.

### When something goes wrong

- `/aurasync status` and `/aurasync list` show what was applied;
  `/aurasync help` lists the commands.
- After a failed apply: leave combat, close `/fa`, read `/aurasync errors`, fix
  the cause and run `/aurasync retry`. A deployment that succeeded is skipped on
  later reloads, and retry never applies it again.
- If the preview reports an invalid saved database or UID, log in with the
  compatible ForeverAuras version and `/reload` once after a clean session. Fix
  any remaining name or hierarchy conflicts in `/fa`.

### Accounts and repositories

Each game account keeps its own state, but the AddOns folder is shared by every
account of one installation, so any account there that enables AuraSync applies
the same staged deployment. Use separate installations for separate sets of
auras, and never stage from two repositories into one AddOns folder. To point
the tooling at another installation, change the two environment variables and
preview again.

### Branches after a landing

Work waits on branches off `rebase-target` (see [AGENTS.md]). When a push moves
`rebase-target`, the hook `hooks/post-receive` of the `dvm` repository (the tool
that lands branches) rebases every other branch onto it, deletes the branches it
now contains, and leaves a branch whose rebase conflicts, or that is checked
out, for a person. A branch checked out in a clean worktree under
`.claude/worktrees` (where the VM works) is rebased there instead, and once
landed the worktree goes with it. A detached, clean working copy is moved to
`rebase-target`. It prints what it did to the pusher and keeps `auto-rebase.log`
in the git directory. It is plain git on the host, as the tooling container has
no git, and it runs no tests. Turn it on in that repository with the absolute
path of the hooks directory of the `dvm` checkout (a relative path resolves from
`.git` when a push runs the hook):

```sh
git config core.hooksPath /path/to/dvm/hooks
```

On the host, `dvm use` runs the command in `DEVVM_USE_CMD` once it has switched
to a branch. The committed `.envrc` sets it to
`make install RESET_CONFIG=1 RELOAD=1`.

## Test speed

`make test` is quiet when it passes. To see where the time goes, ask for the
timing report; it lists each test file and each "tests passed" section with the
seconds it took, and the total:

```sh
TEST_TIMING=1 make test
```

The numbers are CPU time of each Lua process (`os.clock`), so another job
running on the machine does not disturb them much; the last line is the time on
the clock.

What keeps it fast:

- `tests/test.lua` runs each test file in a Lua process of its own, all at once
  inside the one container (`JOBS` at a time, one per processor by default), and
  the smoke test as eight shares of the auras (`TEST_SHARD=i/n`). It prints one
  line for each part, and the whole output of those that failed; it fails when
  any part does. A new `tests/*.lua` must be added to the list of parts there
  (the run says so when it is not). A test file must therefore stand alone: it
  may not rely on another having run, and it makes its scratch directories with
  `tests/temp.lua`, whose names are unique.
- `make lint` does the same with luacheck: one process for each file of `tests/`
  and `tools/` (they start first, while the auras are built), and the built code
  in as many folders as there are processors. luacheck reads each file by
  itself, so this finds what one run would; each run must report the number of
  files it was given, so none is dropped. Both go through `tools/jobs.lua`,
  which runs shell commands at once with their output kept. `tests/stock.lua`
  alone takes luacheck a second, which is the floor.
- `tests/shipped.lua` is the scan of `auras/` (every definition read and
  checked, 0.35 s); a test that only reads the shipped auras requires it, so a
  process scans once. `tests/stock.lua` compares it with a fresh scan at the
  end, so nothing may change it.
- `tests/test.lua` also builds each shipped aura once for each way of building
  it (`bundle.build` on an entry of `tests/shipped.lua`) and hands every later
  caller a copy. Entries of fixtures in temporary directories are built every
  time, as tests change them between builds.
- `tests/sandbox.lua` builds and compiles the Trap - Library init once and gives
  the compiled function to each environment (the smoke test makes thousands, and
  compiling 236 KB for each was most of its time). Do not compile it again in a
  test.

## Disposable-client smoke test

1. Use a separate compatible client and account. Create a static group with a
   future managed child and an unmanaged sibling. Create an unrelated top-level
   aura. Flush and import only the managed child. Preview, install, reload, and
   inspect status and the group. Verify that an external group with the same UID
   but a different name resolves correctly.
2. In `/fa`, duplicate the managed aura. The duplicate must not appear in
   `/aurasync list`. Edit the original's code, move it, and rename it. Reload
   without installing again. Check that edits survived and that `make pull`
   preserved the UID, explicit paths, and unrelated files.
3. Change a managed trigger or event in source and stage a new deployment. Make
   an intervening live edit before reloading. Verify that source wins, the new
   trigger fires, the old event is no longer registered for it, and unrelated
   auras still work. Check reload persistence, markers, and group ordering.
4. Enroll a group, then create or move some unenrolled auras into it in `/fa`.
   Remove the managed group from disposable source. Preview, stage, and reload.
   Check that unmanaged descendants survive at the nearest surviving parent.
   Also test a conflicting name: preflight should fail without mutation. For an
   apply failure, check that the successful ID did not advance and that explicit
   retry works once corrected.
5. Export a leaf and a nested managed group with `make export`. Import them into
   a disposable ForeverAuras client **without AuraSync**. Exercise bundled code,
   two auras sharing one library version, and a different version side by side.
   Verify marker-free metadata, hierarchy, triggers, animations, and group
   behavior.

## Debug logging and release builds

Debug-only code sits between `--@debug@` and `--@end-debug@` lines:

```lua
--@debug@
require("log").print("tag", "message", value)
--@end-debug@
```

- **`make install`** (the default) keeps those blocks, so the aura prints
  `[TrapAuras tag] message value` to chat. Every button press is logged as
  `[TrapAuras secure-button] click LeftButton down ...`.
- **`make install DEBUG=0` and every `make export`** remove the blocks, and the
  `log` module is left out of `Trap - Library`. Release builds also drop
  comments and needless spaces from library code (an export, from all code).

In a debug build each logged line goes to a chat window named `TrapAuras` (shown
or docked), in grey, so General stays clear. AuraSync makes that window at login
when there is none, sets its text to size 10, and lets it hold 5,000 lines.
Without the window (no AuraSync), one line in chat says so and the lines are
only kept. Each is also kept in `TrapAurasLog`, a saved variable AuraSync
declares (the last 500 lines). After a `/reload` or logout the game writes it to
disk, and `make logs` (`LINES=n`, default 100) prints AuraSync's last result and
error plus the newest lines, so nothing needs copying from chat. It reads the
file and never writes it. Without AuraSync nothing is stored.

AuraSync also turns on the game's Lua error window (`scriptErrors`) at every
login, so a playtest does not miss an error. The game keeps the setting.

`make pull` after a `DEBUG=0` install does not remove the debug blocks from your
files.

## Versions and releases

The source never states a version. A build shows the one it is given, and
anything else is `develop`:

```sh
make export                   # the auras say "develop"
make export VERSION=v1.2.3    # the auras say "v1.2.3"
```

The version appears on every aura's options card and in the import window.

A release is made by the workflow in `.github/workflows/release.yml`. It runs
the tests, builds the import string with the version from the tag, and attaches
it to a GitHub release as `TrapAuras.txt` (always that name, so the README can
link to `releases/latest/download/TrapAuras.txt`; a pre-release is never
"latest"). Start it either way:

- On GitHub: Actions, Release, Run workflow, and enter the version (`1.2.3`).
  The workflow creates the tag `v1.2.3` on the commit it runs from.
- From a checkout, `make release`: it asks which version (suggesting the next
  patch after the newest release), shows the commit and remote, asks once more,
  then tags and pushes. `SHA=` picks another commit than `HEAD`,
  `VERSION=v0.1.0` skips the question, and `REMOTE=` names the remote that is
  GitHub (`origin` by default). A pre-release such as `v0.1.1-rc3` or
  `v2.3.1-alpha1` is allowed, and GitHub marks it a pre-release. The choice is
  made in the container; git runs on the host, since tagging and pushing need
  your identity and credentials.

### Updating wago

Once GitHub has published a release, `make wago` puts its import string up on
[wago.io] as a new version of the import (`WAGO_ID`, the pack's by default):

```sh
make wago               # GitHub's latest release
make wago TAG=v1.2.3    # another release
make wago WAGO_DESCRIPTION_ONLY=1   # only the page's description
```

Everything comes from GitHub, never from your checkout: the release (`TAG`, or
GitHub's latest release), the exact commit GitHub has for its tag, and
`.github/wago.md` and the README as they are in that commit. Anything missing
stops it with a message; nothing falls back to something else. The changelog is
the link to the release page. It shows what it is about to send and asks. Wago
has no upload API, so it sends the two requests the wago website sends
(`import/scan`, then `import/update`) with your own login:

- The first time, and whenever the login has expired, it opens wago.io in your
  browser. Log in, then copy the value of the cookie `token` (developer tools:
  Storage or Application, Cookies, `https://wago.io`) and paste it at the
  prompt. It is kept in `~/.config/trapauras/wago-token`, readable only by you;
  delete that file to log out.
- It also sets the wago page's description from `.github/wago.md`, with the
  README's macro (the whole code block that names `TrapAurasMacros`, however
  many lines) in place of `@MACRO@`. Edit the description there, not on wago, or
  the next upload replaces it.
- Wago starts every import at 1.0.0 and only takes a higher version than the one
  it shows, so `make wago` refuses a release below `v1.0.0` or not above wago's
  current version, rather than let wago number it differently.
- Wago shows a version as `1.0.6-5`: the `-5` is its own count of uploads to the
  import, added to any version it did not number itself. It cannot be turned
  off.
- The string wago serves is not byte for byte the release's: wago decodes an
  upload and encodes it again, adding its own address and upload count to each
  aura (so the game can tell an import came from wago). The auras are the same.
- The description is sent before the new version: wago works on an import after
  an upload and was seen to put the old description back over one sent straight
  after it.
- It relies on how the wago website works today, which wago may change without
  notice. If it stops working, upload by hand: open the import on wago, choose
  to update it, paste `TrapAuras.txt` and the changelog.

The choice is made in the container (`tools/wago.lua`); curl and your token stay
on the host.

An export needs every aura to have its UID. `make uids` assigns one to any new
aura, and a test fails while one is missing, so a release never trips on it.

## Settings

Every setting and its default is in `lib/setting-list.lua` (see
[docs/settings.md]); no aura has options of its own any more. To change a
default, edit it there.

Your own values go in `config.local.lua` at the top of the repository, which git
ignores; copy `config.local.example.lua` to start. Every `make install` hands
them to the game, where they win over what was set there, and
`make install RESET_CONFIG=1` first empties every setting. `make config` writes
what the game saved to `build/config.lua`, to diff against your file. Its shape
and rules are in [settings: config.local.lua].

[settings: config.local.lua]: settings.md#configlocallua-reset_config-and-make-config
[glossary]: architecture.md#glossary
[ForeverAuras]: https://github.com/Tulkas22/ForeverAuras
[why]: architecture.md#exports-and-verification-limits
[SavedVariables]: architecture.md#glossary
[deployment]: architecture.md#glossary
[UID]: architecture.md#glossary
[docs/settings.md]: settings.md
[README.md]: ../README.md
[docs/architecture.md]: architecture.md
[ForeverAuras `83ab020`]: https://github.com/Tulkas22/ForeverAuras/tree/83ab0205cc8725fc5f635f97e04d06dbc80ea181
[direnv]: https://direnv.net/
[wago.io]: https://wago.io/qCBANI8ij
[AGENTS.md]: ../AGENTS.md
