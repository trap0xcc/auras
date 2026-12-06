# TrapAuras

A pack of auras for [ForeverAuras], the WeakAuras-style addon for WoW Forever.
It is built for hardcore characters, where running out of something or
forgetting a buff can end the run: it tells you what you are low on before you
leave town, shows a buff that is missing with a click to put it up, and keeps
the things that save your life in a fight in one fixed place on the screen.

It is pre-alpha and written for the character it grew up on: an undead mage with
mining and engineering (the best professions for hardcore). An aura's name
starts with who it is for. `General - ...` is for everyone. `Mage - ...` and
`Undead - ...` only load for that class and race. `Engineering - ...` and
`Mining - ...` are for anyone with that profession and stay hidden without it.
Other classes, races and professions get the general auras today and nothing of
their own yet.

## What is in it

Everything sits in one group, `Trap`, in four main parts:

- **Items**: reminders that you are running low on a consumable (potions,
  bandages, food, reagents, elixirs, scrolls, bombs and so on). Stock is counted
  in hours of play rather than item counts. Out of town a reminder shows when
  you are nearly out; in town it shows when you are below a full stock, and
  turns red when you carry more than you need. The tooltip lists the tiers of
  the item and their auction price.
- **Buffs**: an icon for each buff you could have and do not (armor, intellect,
  food, weapon oil, elixirs, scrolls, a flask, a pet, a camp item). Click it to
  cast the spell or use the item. They show out of combat only.
- **Combat**: a small fixed grid of icons you click during a fight to stay alive
  and keep going: potions, mana gem, Evocation, Ice Block, trinkets,
  Cannibalize. Each is dim until it is needed and always in the same spot.
- **CDs**: an icon for each ability or item while it is on cooldown.

Two smaller groups sit beside them. **Trinkets** offers a trinket from your bags
when a worn one is on cooldown. **Controls** holds helpers that are not icons: a
shopping list beside the auction window, which at a vendor lists what that
vendor sells of it with a click to buy, and lists beside the mailbox.
Ctrl+Shift+click on any icon hides it for a few minutes.

Controls also stands behind macros for your action bars: regen (eat and drink),
a healing potion, a mana potion, and for those who have them conjure,
Cannibalize and Comprehend Scroll. Setting them up is part of [installing].

## Design goals

- **Every aura works on its own.** Each one carries the library code it needs.
  Delete everything but one aura, or import a single aura, and it still works.
  Nothing depends on another aura or on the developer tooling.
- **Settings, not editing.** What you would want to change (how much to stock,
  which elixir, which armor) is in the aura's Custom Options tab. You should
  never have to edit a trigger or Lua to make the pack fit you.
- **Low overhead.** You should never notice the pack in your frame rate. It
  leans on ForeverAuras' built-in checks (your class, being in combat, low
  mana), which are nearly free. Its own code handles only what those cannot
  answer, such as which potion is in your bags, and runs when something changes
  rather than on every frame.
- **Reliable in a fight.** The game restricts what addons may do during combat.
  The icons you click mid-fight are built to keep working under those rules, and
  the pack works with the restrictions rather than around them.
- **Built for hardcore.** Death is permanent, so the pack errs on the side of
  caution: it warns you before you run out, not after, and its default stock
  levels are generous.

Known limits: it targets ForeverAuras 1.4.0 on the WoW Forever client and has
only been used on an English client (several macros and buff checks use English
names). Auctionator is optional: with it installed the tooltips gain auction
prices and the shopping list can search the auction house for you; without it
everything else works the same.

Key bindings are not a goal for now: the icons are made to be clicked. Binding
keys to them may be supported later.

## Installing

The pack lives at [github.com/trap0xcc/auras]. You need the ForeverAuras addon.

**1. Import the pack.** Each tagged release on the [releases page] comes with
the whole pack as one import string. Copy it, open `/fa` in the game, choose
Import and paste.

**2. Make the bar macros (optional).** An aura may not create a macro, but the
pack knows what its macros are, so one line pasted into chat makes them all.
Then open `/macro` and drag the ones you want to a bar. You paste it once: it
also makes a macro `Macros-Trap` that does the same, and when a macro is missing
or out of date (a new character, an update) an icon appears among the buffs;
click it, or press `Macros-Trap`. Each run says in chat which macros it made or
updated.

```
/run local i="INV_MISC_QUESTIONMARK" for n,b,x in TrapAurasMacros.changes() do if x<1 then CreateMacro(n,i,b) else EditMacro(x,n,i,b) end print("TrapAuras: "..(x<1 and "created" or "updated").." macro "..n) end
```

It makes the macros the character you are on can use (macros are shared by all
your characters):

| Macro             | For            | A press                                                |
| ----------------- | -------------- | ------------------------------------------------------ |
| `Regen-Trap`      | Mana classes   | Drinks; eats too with Shift or right click.            |
| `Regen-Trap`      | Warrior, rogue | Eats, on any click.                                    |
| `HealthPot-Trap`  | Everyone       | Drinks the best healing potion you can use.            |
| `ManaPot-Trap`    | Mana classes   | Drinks the best mana potion you can use.               |
| `Bandage-Trap`    | Everyone       | Best bandage you can use, on a friendly target or you. |
| `Conjure-Trap`    | Mages          | Conjures water; food with Shift or right click.        |
| `Comprehend-Trap` | Mages          | Comprehend Scroll on the next scroll in bags.          |
| `Cannibal-Trap`   | Undead         | Cannibalize, then the icon's "Also consume".           |

The pack keeps each macro's item, icon and tooltip current; you never edit them.
Their names all end in `-Trap`, to stay clear of macros of your own; the word
that tells them apart comes first because a bar button shows only the start.

### From source

Before the first release, or to try the latest source, build the import string
yourself. You need Linux with GNU Make and rootless Podman.

```sh
make image    # once: builds the tooling container
make export   # writes build/exports/trap-<id>.txt
```

## Working on it

The auras are plain Lua files under `auras/`, one directory per aura, with their
code in separate files. `make install` builds them and stages them for the game;
a small developer-only addon, AuraSync, applies them on the next `/reload`.
`make pull` goes the other way and brings changes you made in `/fa` back into
the files. People who only import the pack never need AuraSync.

```sh
cp .env.example .env.local   # set the two paths to your game folders
direnv allow                 # or export the two variables yourself
make install                 # then /reload in the game
make pull                    # after editing in /fa and a /reload
make test && make validate   # before committing
```

| Path         | What it holds                                                  |
| ------------ | -------------------------------------------------------------- |
| `auras/`     | The auras. `auras/shared/` is code many of them include.       |
| `lib/`       | Library modules; a build copies the ones an aura uses into it. |
| `companion/` | The AuraSync addon.                                            |
| `tools/`     | The tooling behind the `make` commands (runs in a container).  |
| `tests/`     | Tests against a mocked game.                                   |

More detail:

- [DEVELOPING.md]: setup, every command, the full workflow and how to test
  against a disposable client.
- [ARCHITECTURE.md]: how the build, the libraries and AuraSync work, and what
  has been verified in the client.
- [TODO.md]: what is open, including what has only been tested against mocks.
  [IDEAS.md] holds ideas nobody has committed to.
- [AGENTS.md]: the rules for changing the code.

Licensed under the [MIT licence].

[installing]: #installing
[github.com/trap0xcc/auras]: https://github.com/trap0xcc/auras
[releases page]: https://github.com/trap0xcc/auras/releases
[TODO.md]: TODO.md
[IDEAS.md]: IDEAS.md
[ForeverAuras]: https://github.com/Tulkas22/ForeverAuras
[DEVELOPING.md]: DEVELOPING.md
[ARCHITECTURE.md]: ARCHITECTURE.md
[AGENTS.md]: AGENTS.md
[MIT licence]: LICENSE
