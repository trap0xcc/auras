# Project guidance

- Keep it simple: plain Lua tables, the Makefile only orchestrates Podman, and
  existing ForeverAuras APIs. Do not add a framework, package manager, public
  CLI, sync protocol or code for hypothetical edge cases. Do not invent game or
  ForeverAuras APIs; when one does not behave as needed, take the simplest safe
  alternative and document the deviation in `docs/architecture.md`.
- Git is the source of truth for the managed auras. Synchronization is
  explicitly directional (`pull`: the game wins; `install`: the repository
  wins); do not add manifests, baselines, hashes, three-way merging, conflict
  prompts or automatic commits. Never weaken these: unmanaged auras are never
  changed or deleted (only reparented when their managed group goes), a missing
  or invalid deployment is never read as an empty set, identity is the UID and
  never the name, and the host never writes game SavedVariables.
- Preserve native definitions losslessly: unknown fields, key types and string
  contents survive import, pull and install, serialization is deterministic, and
  nothing is silently dropped. Tooling never runs aura code; it only compiles it
  to check syntax. Code is included only where `source()` names it (no discovery
  of conventional file names), and generated loader blocks must strip cleanly on
  pull without accumulating.
- The tooling runs in rootless Podman without network; third-party Lua lives in
  `vendor/` with its licence, and the export uses the vendored LibSerialize and
  LibDeflate (never a compressor of our own). Make never loads or manages `.env`
  files; the environment is supplied from outside.
- Include source explicitly with `source()` at the field being authored.
  Libraries must declare dependencies explicitly. There is one version for
  everything and it is never typed in the source: a release build is given it
  (`VERSION=v1.2.3`, from the git tag) and any other build says `develop`.
  Modules take it, and a definition shows it with `version("%s")` (an aura
  checks the library by a hash of its code, so the number is bookkeeping); keep
  aura-specific state in `aura_env` and pass it explicitly to shared functions.
  Distributed auras must never depend on AuraSync. All library code, and the
  settings, live in one hidden aura, `Trap - Library`, which every other aura
  needs. An aura must not count on the library when its own init runs (the game
  decides the order, not the names): it waits through the small lookup it
  carries, and stays quiet with one chat line when the library is missing or
  built from other code. Respect secure-action and hardware-event requirements
  and secret/restricted values; do not assume unverified game API behavior.
- Work on branches named for what they change, started from `rebase-target`,
  never on one catch-all branch: one per proposal, and topic branches for small
  upkeep (`docs-upkeep`, `test-coverage`). A branch builds on another only when
  it needs that branch's work. Keep every branch ready for `git merge --ff-only`
  into `rebase-target`: rebased onto it, and its history rewritten into clean,
  logical commits (squash fixups and reorder freely; the reflog is the backup,
  so no backup branches). When `rebase-target` moves, rebase every branch onto
  it and delete the branches it now contains.
- Commits follow the Linux kernel's standards. Each is one logical change that
  passes `make test`, `make validate` and `make lint` on its own, with its docs
  in the same commit. The subject is `area: imperative summary`
  (`items: add a repair reminder`), about 60 characters at most, no full stop.
  The body, wrapped at 72 columns, says what was wrong or missing and why this
  fixes it, then what will still be unverified in the client when it lands: a
  branch is played before it is merged, so name only what that will not cover
  (another class, a party), never what the playtest checks.
- Run `make test`, `make validate` and `make lint`; extend temporary fixtures
  and mocks. Never run an install against live game data without explicit
  authorization, or write game SavedVariables externally at all. Distinguish
  source review and mocks from actual client verification.
- See `docs/architecture.md` for the pinned ForeverAuras reference and gaps. Use
  `IsLoginFinished()` for readiness and verified `Add`, `Rename`, `Delete`, and
  `Toggle` behavior. Native group links are name-based; only delete an empty
  owned group. Don't patch core ForeverAuras or assume native exports strip
  `_fa_sync`. Preserve unmanaged configuration.
- Aura code runs in a sandbox where `pcall`, `xpcall`, `setfenv`, `getfenv`,
  `loadstring` and `securecall` silently do nothing (see
  `docs/architecture.md`). Never use them in `lib/` modules or generated library
  code, and run module tests with `tests/sandbox.lua`. Mock-only tests do not
  prove client behavior: a pilot aura must be checked in the client after any
  change to bundling.
- Plain code that many auras carry unchanged goes in `auras/shared/` and is
  included with `source("shared:name.lua", mode)`; do not copy it into each
  aura.
- A field that calls `require()` must be written `source(path, "libs")` (or
  `"function+libs"`); only marked fields get the library lookup, and
  `Trap - Library`'s init is written `source(path, "library")`. Declare the
  modules in `dependencies.lua` as well. A trigger that uses the library lists
  `TRAP_LIBRARY` in its events (a test checks it).
- A new bar macro follows the rules in `docs/architecture.md` (Bar macros): only
  where a key press does what no icon can, a `macros.` toggle that removes it,
  and at most 10 per character by default (a test counts them).
- A setting a player can change lives in `lib/setting-list.lua`, named for what
  it is rather than for an aura (`trinkets.preference`), with a default that is
  a function of the character and calls no game function; code reads it with
  `require("settings").get(name)`. Do not add new Custom Options (see
  `docs/settings.md`).
- Never make a secure frame a child of an aura's region or anchor it to the
  region: ForeverAuras then cannot show, hide or move the aura in combat. Use
  `lib/secure-button.lua` (the button lives on `UIParent` and follows the region
  out of combat).
- Built code passes `make lint` (luacheck, as wago.io's code review): no unused
  locals or arguments in a release build, and shared globals written
  `_G.TrapAurasX`. A variable or argument used only by a debug log is declared
  inside the debug block, or left out. Wago ignores `-- luacheck:` comments, so
  do not add them; its remaining warnings (reading `_G`, and game or addon
  globals missing from its WoW Forever list) are accepted. A global the code
  reads must be listed in `tools/lint-globals.lua`: add a new game function,
  frame or addon global there on purpose, after checking it exists on WoW
  Forever.
- Debug-only code (logging, diagnostics) goes between `--@debug@` and
  `--@end-debug@` lines so a release build removes it; never call `log` outside
  such a block. Every click handler (`OnClick`, `PostClick`, `OnMouseUp`) logs
  the press at its top, in such a block; a test checks it.
- Markdown is kept readable as plain text: 80 columns, link targets as reference
  definitions at the bottom, code in fenced blocks, table columns padded so they
  line up. Keep table cells short; anything that needs a sentence is a list, not
  a table. After editing any `.md` file run `make docs` (`tools/mdfmt.lua`),
  which does the wrapping and the padding.
- A new aura or group is committed with its UID: run `make uids` after adding
  one (a test fails otherwise). Never leave it for `make install` to assign.
- Tooling is Lua run in the project's container, like the rest; do not add
  another language for a helper script. Anything a `make` target does that is
  not completely trivial runs in that container, with no network and only the
  mounts it needs (read-only where it only reads). The host does only what the
  container cannot: plain file copies, and git where your identity, credentials
  or the network are needed (`make release` decides in the container and tags
  and pushes on the host).
