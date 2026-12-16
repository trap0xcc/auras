# TrapKit

The code the Trap projects share, so a fix or a feature made for one reaches the
others: [TrapPort] and [TrapAuras] today. It is for the WoW Forever client (Lua
5.1, interface 16001).

Nothing here is installed on its own. Each project copies the kit in at a pinned
commit and ships it inside itself.

## What is in it

- `addon/shim.lua`: lets kit modules load as plain addon files (`ns.module`,
  `ns.require`).
- `rounded-panel`: a dark panel with round corners on any frame.
- `panel`: what the dark panels share: a line of text, text clipped to a width,
  the panel's look, and rows of icon and name (made once, sorted, extras
  hidden).
- `chat`: the project's chat lines (`say`, with its coloured name), in its own
  chat tab, a chat window named for it, while there is one.
- `chat-window`: that tab made (`make`, `update`, `show`).
- `log`: debug lines in that tab, in grey; optionally kept in a saved variable
  for reading outside the game.
- `events`: game events by name, one handler each (`events.on`), and all let go
  at once (`events.stop`).
- `settings`: layered settings (a profile, this character, every character, else
  a default worked out for the character), kept in the project's saved data;
  profiles to pick, make, delete and lend for a while. See [docs/settings.md].
- `settings-window`: the window that edits them, its minimap button, pick list,
  confirm box and time slider.
- `self-check`: a `/click <global>SelfCheck` line for bug reports: the versions,
  and the optional game functions this client lacks.
- `item-info`: an item's name, icon and kind, as the game knows them now.
- `player-state`: buffs (and whether one is running out), item cooldowns, weapon
  kinds and enchants, and whether the player is in town. A project sets
  `restless()` (called when a rest turns out to be a sleeping bag's), `early()`
  (the percent of a buff's time left that counts as running out) and `crossed()`
  (called when a timer finds a buff has reached it).
- `quip-rhythm`: when a click says something, and which line, dealt like a
  shuffled deck.
- `single-state`: one aura state, changed only when something differs.
- `tests/mock.lua`: a stand-in for the game client, for tests. A project copies
  it in with the kit and adds its own game state on top.

## Taking it into a project

Each module in `lib/` is a file that returns `{ name, dependencies, init }`. An
aura library loads them as they are. An addon lists `addon/shim.lua` first in
its TOC, and its build turns each module's first `return {` into
`local _, ns = ...` and `ns.module {`, so the file registers itself; then
`ns.require("name")` starts a module the first time it is asked for.

### What a project gives the kit

Kit modules learn about the project from modules the project registers itself:

- `brand`: a table with `global` (letters and digits, for frame names: the
  settings window is `<global>SettingsWindow`), `title` (what the player reads),
  `color` (`|cffRRGGBB`, before the title in chat), `icon` (the minimap button's
  texture), `version`, and optionally `releases` (where to read what is new) and
  `welcome` (a first-run chat line; a project that welcomes otherwise leaves it
  out and keeps the flag itself, `settings.welcomed`).

## Working on it

`make test` runs the tests, `make lint` runs luacheck, `make docs` formats the
Markdown. All of it runs in a Podman container without network (`make image`
builds it the first time). See `AGENTS.md` for how changes are made.

[TrapAuras]: https://github.com/trap0xcc/auras
[TrapPort]: https://github.com/trap0xcc/port
[docs/settings.md]: docs/settings.md
