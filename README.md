# TrapAuras

A pack of auras for [ForeverAuras], the WeakAuras-style addon for WoW Forever.
It looks after the small things so you can enjoy the game: it tells you what you
are running low on before you leave town, shows a buff you are missing with a
click to put it up, and keeps the things you reach for in a fight in one fixed
place on the screen.

It is for any character and any way of playing: levelling and questing,
dungeons, raids, farming, roleplay, or a hardcore run where a death is for good.
You pick a profile for how you play, and the pack adjusts. Every class and race
gets the general reminders; see [Supported classes, races and professions] for
which have been played so far.

## Getting started

Installing takes a few minutes, and nothing in it changes your other addons or
auras.

1. Install the [ForeverAuras] addon.
2. Optionally install [Auctionator]: the tooltips then show auction prices, and
   a click on the shopping list fills in Auctionator's search with the amount
   you need. TradeSkillMaster or Auctioneer also give prices.
3. Download [TrapAuras.txt] from the latest release, open it and copy all of it.
   In the game, type `/fa`, choose Import and paste. Or import it from wago.io,
   which has the same pack:

   <a href="https://wago.io/qCBANI8ij"><picture><source
   media="(prefers-color-scheme: dark)"
   srcset=".github/wago-button-dark.svg"><img alt="Import TrapAuras from
   wago.io" src=".github/wago-button-light.svg"></picture></a>
4. Optional, for the [bar macros]: open `/macro` and make a new macro named
   `Macros-Trap` with this as its text. An Update Macros icon then appears among
   the buff icons; click it to make the other macros, and drag the ones you want
   to your bars.

```
/run local i="INV_MISC_QUESTIONMARK" for n,b,x,d in TrapAurasMacros.sync() do if not b then DeleteMacro(x) elseif x<1 then CreateMacro(n,i,b) else EditMacro(x,n,i,b) end print("TrapAuras: "..d.." macro "..n) end
```

5. A Trap button appears on the minimap. Click it (or type
   `/click TrapAurasSettings`) to open the settings; right-click it to pick how
   you play (see [the profiles]):
   - Standard: the default; balances cost, bag space, & progress.
   - Hardcore: optimized for survival; the default on the Hardcore ruleset.
   - Farming: reduce costs while farming.
   - Roleplay: minimal interface for RP.

   Hover a profile in the menu to see what it is for.

   Shift+click it for a table of what you carry against each reminder's lines,
   in town and out. The first time, a short tour points out each bar; the Tour
   button in the settings shows it again.

To update later, import the latest [TrapAuras.txt] the same way.

## What to expect

The pack stays out of the way: apart from the combat icons, which keep their
place, an icon shows only when there is something to tell you or something to
click, so on a quiet moment in the open world you may see little else. Low-item
reminders sit to the left of your character, cooldowns to the right, missing
buffs near the top and the combat icons just below your character. The defaults
are worked out from your class, race, level and professions, so most characters
need no setup. When something does not suit you, change it in the settings
window rather than in `/fa`.

## What is in it

Everything sits in one group, `Trap`, in four main parts:

- **Items**: reminders that you are running low on a consumable (potions,
  bandages, food, reagents, elixirs, scrolls, bombs and so on). Amounts are
  counted in hours of play rather than item counts. Each reminder has an
  out-of-town minimum, an in-town minimum and a maximum: out of town it shows
  when you are below the out-of-town minimum; in town (or at a mailbox, vendor,
  auction house or bank) when you are below the in-town minimum, and it turns
  red when you carry more than the maximum (the surplus mail sends that away).
  The tooltip lists the tiers of the item (its better and weaker versions, which
  open as you level) and their auction price.
- **Buffs**: an icon for each buff you could have and do not (your class's own,
  such as armor, intellect, an aspect, a blessing or a weapon imbue; food,
  weapon oil or stone, elixirs, scrolls, a flask, a pet, a camp item, a sleeping
  bag). Click it to cast the spell or use the item. They show out of combat
  only.
- **Combat**: a small fixed grid of icons you click during a fight to stay alive
  and keep going: potions, a bandage, a mage's Evocation scroll, your race's own
  (Cannibalize, Blood Fury, Stoneform...), and your class's fight spells (Ice
  Block, Evasion, Shield Wall, Divine Shield, Innervate...), more of them to
  pick in the settings. Each is always in the same spot: grey while you cannot
  use it (none in your bags, not learned yet, or cooling down, with a sweep for
  the time left), faint when you can, and lit when your health or mana says it
  is time. Your trinkets sit on a small bar of their own to its left, one above
  the other, and work the same way.
- **CDs**: an icon for each ability or item while it is on cooldown, except
  those already on the combat icons.

Two smaller groups sit beside them. **Trinkets**, left of the trinket bar,
offers a trinket from your bags when a worn one is on cooldown ("swap"), or when
a trinket slot is empty ("equip"). **Controls** holds helpers that are not
icons: a shopping list beside the auction window, which at a vendor lists what
that vendor sells of it with a click to buy, and lists beside the mailbox and
the bank that take what you are short of. **Hiding**: Ctrl+Shift+click on any
icon hides it for a while (a slider asks how long, 5 minutes to start with; not
in a fight); the Trap button on the minimap says what is hidden, and
Ctrl+Shift+click on it brings everything back.

### Bar macros

Macros for your action bars and keybinds that always use the best item in your
bags, so a bar is never left on an outgrown rank.

| Macro             | For                   | A press                                                                    |
| ----------------- | --------------------- | -------------------------------------------------------------------------- |
| `Regen-Trap`      | Mana classes          | Drinks; eats too with Shift or right click.                                |
| `Regen-Trap`      | Warrior, rogue        | Eats, on any click.                                                        |
| `HealthPot-Trap`  | Everyone              | Drinks the best healing potion you can use.                                |
| `ManaPot-Trap`    | Mana classes          | Drinks the best mana potion you can use.                                   |
| `Bandage-Trap`    | Everyone              | Best bandage you can use: the friend under the mouse, your target, or you. |
| `Conjure-Trap`    | Mages                 | Conjures water; food with Shift or right click (below).                    |
| `Comprehend-Trap` | Mages                 | One click comprehend scrolls in your bags.                                 |
| `Cannibal-Trap`   | Undead                | Cannibalize simultaneously with drinking and eating.                       |
| `WotF-Trap`       | Undead                | Will of the Forsaken, even mid-cast or mounted.                            |
| `Mount-Trap`      | Everyone              | A random mount you can use here; dismounts when mounted.                   |
| `Wand-Trap`       | Mage, priest, warlock | Keeps the wand shooting, however often you press.                          |
| `Bomb-Trap`       | Engineers             | Best bomb you can use, with a shout now and then.                          |
| `Dummy-Trap`      | Engineers             | Best target dummy you can use, with a quip now and then.                   |
| Spell macros      | Mages                 | The best rank you know of each spell (below).                              |

- **Spell macros**: `Frostbolt-Trap`, `Fireball-Trap`, `Scorch-Trap`,
  `ArcMissiles-Trap`, `Frostfire-Trap`, `Flamestrike-Trap`, `Blizzard-Trap`,
  `ArcExplode-Trap`, `FireBlast-Trap`, `FrostNova-Trap`, `ConeOfCold-Trap`,
  `IceBarrier-Trap`, `IceBlock-Trap`, `Blink-Trap`, `ColdSnap-Trap`,
  `IceLance-Trap`, `Counter-Trap`, `Poly-Trap`, `AmplifyMag-Trap`,
  `DampenMag-Trap`, `FrostWard-Trap`, `FireWard-Trap`, `ArcaneInt-Trap`,
  `MageArmor-Trap`, `FrostArmor-Trap`. The instants you press to react stop a
  cast in progress first; Polymorph and Counterspell go to the enemy under the
  mouse, else your target; Ice Block and Counterspell dismount you first, and
  Ice Block is a toggle, so a second press ends it early; Arcane Intellect goes
  to the friend under the mouse, else your target, else you (someone with no
  mana, or whose Arcane Intellect has over five minutes left, gets nothing;
  Shift casts anyway), at the rank they can take; Frost Nova is always rank 1;
  Frost Armor becomes Ice Armor once you know it.
- **Conjure-Trap** conjures the rank worth casting for you, or, with a friendly
  player under the mouse or targeted, the best rank you know that they can eat
  or drink at their level. A target picked in combat counts once combat ends.
- **You never edit them.** The pack keeps each macro's item, icon and tooltip
  current.
- **Updating.** When a macro is missing or out of date, the Update Macros icon
  (a note) appears among the buffs; its tooltip lists what a click will create,
  update or delete. Click it to update your macros; right-click it and pick
  "Manage macros..." to open the toggles below.
- **Turning one off.** Each macro has a toggle in the settings (General,
  Macros). Off, it is not made or updated for that character. Macros are shared
  by all your characters, so the update icon removes one only when it is off for
  every character (the Account tab): only one the pack made, by its name, never
  one of your own. The spell macros, `Comprehend-Trap` and `Dummy-Trap` start
  off, so no character starts with more than 10: turn them on to have them. A
  `Macros-Trap` made before these toggles can make macros but not remove them:
  copy the line above into it again.

## Supported classes, races and professions

The pack has auras for every class, race and profession, but only these have
been played with in the game so far:

- Class: Mage
- Race: Undead
- Professions: Engineering, Mining, Fishing, First Aid, Cooking

Anything else is in development: its auras may be wrong or missing, and the
first time such a character loads the pack, a notice says so. A report of what
you find helps (see "Something wrong, or an idea?" below).

## Design goals

- **One pack, one library.** The shared code lives in a single hidden aura,
  `Trap - Library`, which the rest of the pack needs. Each library is loaded
  once rather than copied into every aura, which keeps the import string and
  memory small. Turning off or deleting the other auras you don't want is fine.
  If the library is missing or out of date, the pack stays quiet and says so
  once in chat. Nothing depends on the developer tooling.
- **Settings, not editing.** What you would want to change (how much to carry,
  which elixir, which armor) is a setting, in one window opened by the Trap
  button on the minimap: for every character or just one, with defaults that fit
  your class, race and professions, and profiles (Standard, Hardcore, Farming,
  Roleplay) you switch with a right-click. You should never have to edit a
  trigger or Lua to make the pack fit you. [docs/settings.md] has the details.
- **Low overhead.** You should never notice the pack in your frame rate. It
  leans on ForeverAuras' built-in checks (your class, being in combat, low
  mana), which are nearly free. Its own code handles only what those cannot
  answer, such as which potion is in your bags, and runs when something changes
  rather than on every frame.
- **Reliable in a fight.** The game restricts what addons may do during combat.
  The icons you click mid-fight are built to keep working under those rules, and
  the pack works with the restrictions rather than around them.
- **Before, not after.** The pack shows you before you run out, not when you
  already have, and the minimums it starts with are generous. The Hardcore
  profile goes further, for a character where a death is for good.

## Something wrong, or an idea?

Open an issue on [GitHub][issues]: there is a short form for a problem and one
for an idea. For a problem, the pack's version (top right of the Trap button's
tooltip) and any Lua error text help most. Questions are welcome there too.

## From source

To build the import string yourself, for instance from the latest source rather
than a release, you need GNU Make and rootless Podman on Linux. Then:

```sh
make image    # once: builds the tooling container
make export   # writes build/exports/trap-<id>.txt
```

Import `build/exports/trap-<id>.txt` as in [Getting started].

## Working on it

Contributions are welcome. The auras are plain Lua files under `auras/`, one
directory per aura, with their code in separate files. The `make` commands turn
them into the pack and back: you can edit in the files or in `/fa`, and keep
both in step. [docs/developing.md] walks you through the setup and the daily
workflow.

| Path         | What it holds                                                 |
| ------------ | ------------------------------------------------------------- |
| `auras/`     | The auras. `auras/shared/` is code many of them include.      |
| `lib/`       | Library modules; a build puts them all in the library aura.   |
| `companion/` | AuraSync, a developer-only addon that applies an install.     |
| `tools/`     | The tooling behind the `make` commands (runs in a container). |
| `tests/`     | Tests against a mocked game.                                  |

More detail:

- [docs/developing.md]: setup, every command, the full workflow and how to test
  against a disposable client.
- [docs/settings.md]: the settings window: how settings are kept and read.
- [docs/architecture.md]: how the build, the libraries and AuraSync work, how
  each kind of aura works, what has been verified in the client, and a glossary
  of the terms the documents use.
- [docs/todo.md]: what is open, including what has only been tested against
  mocks.
- [docs/ideas.md]: ideas nobody has committed to.
- [AGENTS.md]: the rules for changing the code.

Licensed under the [MIT licence].

[ForeverAuras]: https://github.com/Tulkas22/ForeverAuras
[Auctionator]: https://www.curseforge.com/wow/addons/auctionator
[TrapAuras.txt]: https://github.com/trap0xcc/auras/releases/latest/download/TrapAuras.txt
[bar macros]: #bar-macros
[docs/settings.md]: docs/settings.md
[the profiles]: docs/settings.md#profiles
[issues]: https://github.com/trap0xcc/auras/issues
[Getting started]: #getting-started
[docs/developing.md]: docs/developing.md
[docs/architecture.md]: docs/architecture.md
[docs/todo.md]: docs/todo.md
[docs/ideas.md]: docs/ideas.md
[AGENTS.md]: AGENTS.md
[MIT licence]: LICENSE
[Supported classes, races and professions]: #supported-classes-races-and-professions
