# TrapAuras

A pack of auras for [ForeverAuras], the WeakAuras-style addon for WoW Forever.
It looks after the small things so you can play: it tells you what you are low
on before you leave town, shows a buff that is missing with a click to put it
up, and keeps the things you reach for in a fight in one fixed place on the
screen. Questing, dungeons, raids, farming or a hardcore run: pick a profile for
how you play, and it adjusts.

## Getting started

1. Install [ForeverAuras].
2. Optionally install [Auctionator].
3. Download [TrapAuras.txt] from the latest release, open it and copy all of it,
   then in the game open `/fa`, choose Import and paste. Or import it from
   wago.io, which has the same pack:

   <a href="https://wago.io/qCBANI8ij"><picture><source
   media="(prefers-color-scheme: dark)"
   srcset=".github/wago-button-dark.svg"><img alt="Import TrapAuras from
   wago.io" src=".github/wago-button-light.svg"></picture></a>
4. Optional, for the [bar macros]: open `/macro` and make a new macro named
   `Macros-Trap` with this as its text. A question-mark icon then appears among
   the buff icons; click it to make the other macros, and drag the ones you want
   to your bars.

```
/run local i="INV_MISC_QUESTIONMARK" for n,b,x in TrapAurasMacros.changes() do if x<1 then CreateMacro(n,i,b) else EditMacro(x,n,i,b) end print("TrapAuras: "..(x<1 and "created" or "updated").." macro "..n) end
```

5. Click the Trap button on the minimap (or type `/click TrapAurasSettings`) to
   open the settings. Right-click it to pick how you play: Questing (the
   default), Hardcore, Dungeoning, Raiding, Roleplay or Farming.

## What is in it

Everything sits in one group, `Trap`, in four main parts:

- **Items**: reminders that you are running low on a consumable (potions,
  bandages, food, reagents, elixirs, scrolls, bombs and so on). Stock is counted
  in hours of play rather than item counts. Out of town a reminder shows when
  you are nearly out; in town (or at a mailbox, vendor or auction house) it
  shows when you are below a full stock, and turns red when you carry more than
  you need. The tooltip lists the tiers of the item and their auction price.
- **Buffs**: an icon for each buff you could have and do not (armor, intellect,
  food, weapon oil, elixirs, scrolls, a flask, a pet, a camp item, a sleeping
  bag). Click it to cast the spell or use the item. They show out of combat
  only.
- **Combat**: a small fixed grid of icons you click during a fight to stay alive
  and keep going: potions, mana gem, Evocation, Ice Block, trinkets,
  Cannibalize. Each is dim until it is needed and always in the same spot.
- **CDs**: an icon for each ability or item while it is on cooldown.

Two smaller groups sit beside them. **Trinkets** offers a trinket from your bags
when a worn one is on cooldown. **Controls** holds helpers that are not icons: a
shopping list beside the auction window, which at a vendor lists what that
vendor sells of it with a click to buy, and lists beside the mailbox and the
bank that take what you are short of. Ctrl+Shift+click on any icon hides it for
a few minutes; the Trap button on the minimap says what is hidden, and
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
- **Updating.** When a macro is missing or out of date, an icon appears among
  the buffs, click it to update your macros.

## Design goals

- **One pack, one library.** The shared code lives in a single hidden aura,
  `Trap - Library`, which the rest of the pack needs. Each library is loaded
  once rather than copied into every aura, which keeps the import string and
  memory small. Turning off or deleting the other auras you don't want is fine.
  If the library is missing or out of date, the pack stays quiet and says so
  once in chat. Nothing depends on the developer tooling.
- **Settings, not editing.** What you would want to change (how much to stock,
  which elixir, which armor) is a setting, in one window opened by the Trap
  button on the minimap: for every character or just one, with defaults that fit
  your class, race and professions, and profiles (Hardcore, Raiding, Farming...)
  you switch with a right-click. You should never have to edit a trigger or Lua
  to make the pack fit you.
- **Low overhead.** You should never notice the pack in your frame rate. It
  leans on ForeverAuras' built-in checks (your class, being in combat, low
  mana), which are nearly free. Its own code handles only what those cannot
  answer, such as which potion is in your bags, and runs when something changes
  rather than on every frame.
- **Reliable in a fight.** The game restricts what addons may do during combat.
  The icons you click mid-fight are built to keep working under those rules, and
  the pack works with the restrictions rather than around them.
- **Before, not after.** The pack warns you before you run out, not when you
  already have, and its default stock levels are generous. On a hardcore
  character, where a death is for good, the Hardcore profile goes further.

## Something wrong, or an idea?

Open an issue on [GitHub][issues]: there is a short form for a problem and one
for an idea. For a problem, the pack's version (top right of the Trap button's
tooltip) and any Lua error text help most.

## From source

To build the import string yourself, for instance from the latest source rather
than a release.

Dependencies:

1. GNU Make
2. Rootless Podman (Linux)

Run:

```sh
make image    # once: builds the tooling container
make export   # writes build/exports/trap-<id>.txt
```

Then import `build/exports/trap-<id>.txt` as in [Getting started].

## Working on it

The auras are plain Lua files under `auras/`, one directory per aura, with their
code in separate files. `make install` builds them and stages them for the game;
a small developer-only addon, AuraSync, applies them on the next `/reload`.
`make pull` goes the other way and brings changes you made in `/fa` back into
the files. People who only import the pack never need AuraSync.

```sh
cp .env.example .env.local   # set the two paths to your game folders
direnv allow                 # or export the two variables yourself
make install                 # then /reload twice: to apply, then to save
make pull                    # after editing in /fa and a /reload
make test && make validate && make lint   # before committing
```

| Path         | What it holds                                                 |
| ------------ | ------------------------------------------------------------- |
| `auras/`     | The auras. `auras/shared/` is code many of them include.      |
| `lib/`       | Library modules; a build puts them all in the library aura.   |
| `companion/` | The AuraSync addon.                                           |
| `tools/`     | The tooling behind the `make` commands (runs in a container). |
| `tests/`     | Tests against a mocked game.                                  |

More detail:

- [docs/developing.md]: setup, every command, the full workflow and how to test
  against a disposable client.
- [docs/architecture.md]: how the build, the libraries and AuraSync work, and
  what has been verified in the client.
- [docs/todo.md]: what is open, including what has only been tested against
  mocks.
- [docs/ideas.md]: ideas nobody has committed to.
- [docs/settings.md]: the settings window: how settings are kept and read.
- [AGENTS.md]: the rules for changing the code.

Licensed under the [MIT licence].

[ForeverAuras]: https://github.com/Tulkas22/ForeverAuras
[Auctionator]: https://www.curseforge.com/wow/addons/auctionator
[TrapAuras.txt]: https://github.com/trap0xcc/auras/releases/latest/download/TrapAuras.txt
[bar macros]: #bar-macros
[Getting started]: #getting-started
[docs/todo.md]: docs/todo.md
[docs/ideas.md]: docs/ideas.md
[docs/settings.md]: docs/settings.md
[docs/developing.md]: docs/developing.md
[docs/architecture.md]: docs/architecture.md
[AGENTS.md]: AGENTS.md
[MIT licence]: LICENSE
[issues]: https://github.com/trap0xcc/auras/issues
