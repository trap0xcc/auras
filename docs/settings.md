# Settings

Everything you can change about the pack is in one window. You do not need to
touch it: every setting starts with a default worked out for your character, so
a new character is close to right with nothing set. Open it when something does
not suit you.

## Using it

- **Opening it.** Click the Trap button on the minimap, or make a macro with
  `/click TrapAurasSettings`. Minimap button managers can collect the button.
- **The tour.** The first time the pack loads on an account, a short tour points
  out each bar and the Trap button. Closed before its end, it comes back at the
  next login on the step it was on. The Tour button at the top of the window
  shows it again.
- **Finding a setting.** The sections are on the left: General, then Bars,
  Items, Classes, Races, Professions and Odds & Ends. Hover a label to see what
  the setting does and where its value comes from.
- **For one character or for all.** The tabs at the top choose where a change is
  kept: "Every character", "Character" (this one) or "Profile". A value set for
  this character wins over one set for every character, and one set in the
  profile you use wins over both.
- **Profiles.** Right-click the Trap button to pick how you play: Standard (the
  default), Hardcore, Farming or Roleplay. Each adjusts the defaults for that
  kind of play (see [Profiles]), and anything you set yourself still wins. Hover
  a profile in the list to see what it is for. You can make profiles of your own
  in the window's Profile tab.
- **Lists from what you have.** Pickers list what the game says you own, for
  example every mount, each with a box to leave it out of the random mount.
- **Undoing a change.** Clear takes a value away from the level you set it at,
  and the default (or the level below) applies again. Reset, on the Every
  character tab, a character or a shipped profile, takes away everything set
  there at once (a character keeps the profile it uses). Reset, Delete and
  Forget ask first, and say what goes and what stays.

The window closes when a fight starts and comes back when it ends, since some
settings change buttons that cannot change in combat.

## Profiles

The pack ships four profiles, in this order:

- **Standard** is the default on every ruleset but Hardcore, and what most
  players want: a balance between what consumables cost, bag space and
  progression. It is the plain defaults.
- **Hardcore** is the default on the Hardcore ruleset, where a death is for
  good, and is made for survival: what keeps you alive (food, water, bandages,
  healing, mana and swiftness potions, Free Action and Limited Invulnerability)
  has an out-of-town minimum of 2 hours instead of 1, buff food is stamina for
  every class, and no reminder has grace, so the next tier is asked for as soon
  as you can use it.
- **Farming** is made for cost and bag space when you leave town to farm: no
  flask, elixir or emergency potion reminders, and none of the buffs a fight
  would want: the icons do not offer elixirs, scrolls, a flask, buff food, an
  oil, a stone, an imbue, a camp or a familiar scroll, and their reminders are
  off.
- **Roleplay** turns off everything that would get in the way of roleplay: none
  of the bars show (item reminders, buff icons, combat bar, cooldowns,
  trinkets), no chat line says what is short on leaving town or at a dungeon
  door, and there are no flask, elixir or emergency potion reminders.

What each changes is a default only: anything you set, in the profile or for a
character, still wins. [Layers] has how they work.

The rest of this page is the design, for contributors: how settings are layered,
named, kept and read. Steps 1 to 3 are built (2026-12-08); step 4 is design. The
decisions are dated.

## Layers

A setting's value is the first one found, top to bottom:

| Layer     | Holds                            | Shared by           |
| --------- | -------------------------------- | ------------------- |
| Profile   | What the active profile sets     | Characters using it |
| Character | What this character sets         | This character      |
| Account   | What you set for every character | All characters      |
| Default   | The pack's, for this character   | Everyone            |

Each layer holds only the settings it sets, so a profile that only turns off
reagent reminders leaves everything else as it was. The window shows where each
value comes from, and keeps a change for this character, for every character, or
in the active profile (chosen at the top of the window). Clear drops it from
that layer.

- **Profiles are account-wide and lie on top** (decided 2026-12-08): a "Raid
  Night" profile is made once, every character can use it, and what it sets
  beats that character's own settings. Which profile is active is kept per
  character; a character that has not picked one uses Standard, or Hardcore on
  the Hardcore ruleset.
- **A stock threshold is hours or items, one of them** (decided 2026-12-12):
  each reminder's out-of-town minimum, in-town minimum and maximum can be given
  in hours of play (worked out with "Uses per hour") or as a number of items
  (`...Quantity`, per reminder). Items unset (-1) means the hours count; items
  set means the hours are not used, and setting the hours unsets the items. The
  window shows the items worked out from the hours, dimmed. 0 items turns the
  out-of-town or in-town minimum off; "In-town minimum, times" does not scale
  items.
- **The pack ships four profiles** (decided 2026-12-12, from six): Standard,
  Hardcore, Farming and Roleplay, as [Profiles] describes them. They set
  nothing; a setting's default is given the active profile (`who.profile`) and
  may answer for it. So a shipped profile changes only defaults: anything you
  set, in the profile or for a character, still wins. Their changes are in
  `lib/setting-list.lua`, beside `PROFILES`. The rule for them (2026-12-10): no
  profile has an in-town minimum above 4 hours of play, since anyone is back in
  a town within that time; a profile changes how early a reminder shows, how
  fast something is used, or whether it reminds at all. A test holds every
  profile to it. Each bar's Show, each buff's Offer and each reminder's Enabled
  are settings of their own, so a player can undo any one of these.

  A shipped profile cannot be deleted: its button says Reset, which empties it
  back to its defaults.
- **Profiles no longer shipped become Standard** (decided 2026-12-12). Questing
  was renamed Standard; Dungeoning and Raiding (healing and mana potions at 4 an
  hour; in Raiding, flasks and elixirs showed when you had none anywhere and the
  camp reminders were off) were dropped, and Standard keeps Questing's values.
  When the library attaches its saved data, after taking `config.local.lua`, a
  character using Questing, Dungeoning or Raiding (picked, lent, or the one to
  come back after a loan) uses Standard, and what was set in those profiles
  moves to Standard setting by setting, Questing first: a setting Standard (or
  one moved before it) already sets keeps its value, and the rest is dropped
  with the old profile. It runs at every attach and changes nothing once no old
  name is left. `make install` takes any profile name in `config.local.lua`, so
  one that still names an old profile is moved the same way in the game.

## The settings and their names

Every setting is in one list, `lib/setting-list.lua`, by a name that says what
it is, not which aura uses it (decided 2026-12-08): `pet.name`,
`trinkets.preference`, `mount.skip`. A dotted name is nested in the stored
tables and in `config.local.lua` (`trinkets = { preference = {...} }`). An entry
gives the window's section, label and line of help, and the kind of value:

- `toggle`, `text`;
- `choice`: one name picked from a list the game gives when the window opens
  (your pets, your mounts), or none;
- `list`: a few names, each picked like a `choice` (the preferred trinkets, from
  what you wear and carry);
- `choices`: any number of names ticked from such a list (the mounts to leave
  out).

Names are picked, never typed.

`profile` is not a setting name: in a character's table it is the active
profile.

## Defaults

A default is always a function of the character (decided 2026-12-08), which
returns the value and, optionally, why:

```lua
default = function(who)
  if who.level < 20 then return 1 end
  if who.class == "WARRIOR" then return 3 end
  if who.professions.Alchemy then return 4, "you make your own" end
  return 2
end
```

- `who` holds `class`, `race`, `level`, `faction` and `professions` (name to
  skill rank), read by the library. A default reads only `who` and calls no game
  function, so it gives the same answer in a test as in the game. A test runs
  every default for a spread of characters and checks the kind of value.
- The window shows the reason beside a default, so it is clear why two
  characters differ.
- The library works the defaults out again when the level or a profession's rank
  changes (not on every weapon skill point), then tells the pack.
- A Combat place's default follows the level where its action cannot be had yet
  (decided 2026-12-12): a mage's Evocation place holds the Evocation Scroll
  (Minor Evocation, read from level 1) before level 20, Evocation from then on
  once trained (until then the scroll stands in, like Mana Shield for Ice
  Barrier). Either can be put in any place in the window; the scroll stays on
  offer after Conjured Mineral Water, when its reminder stops.

## How it is kept and read

Everything is kept in `Trap - Library`'s `aura_env.saved`. ForeverAuras keeps
that across `/reload` (seen in the client), for the whole account, serialized,
compressed and encoded in the aura's `information.saved` (its
`AuraEnvironment.lua`). AuraSync keeps it on install; an export leaves it out.

```lua
{
  account = { pet = { name = "Mini Diablo" } },
  characters = { ["First Last"] = { profile = "Farming", mount = {...} } },
  profiles = { Farming = {...} },
  minimap = {...},   -- where the minimap button sits (LibDBIcon)
  window = {...},    -- the settings window's place, size and shut areas
  told = {...},      -- per character, what it was told is not yet played with
  tour = {...},      -- the tour's step last shown
  applied = "...",   -- the last install whose config.local.lua was taken
}
```

The store and the window are TrapKit's `settings` and `settings-window` (shared
with TrapPort; see `vendor/trapkit/docs/settings.md`), the same code as before
with the pack's own parts handed to them:

- `lib/setting-list.lua` gives the kit what it asks a project for: the
  character's professions and whether it is Hardcore (`who`), when a default may
  have changed (`same`, `relearnOn`: a profession learned or ranked up), the
  first profile (`firstProfile`: Hardcore on the Hardcore ruleset, else
  Standard), this character's own class and race first (`mine`) and the areas in
  order (`areaOrder`).
- `lib/aura-settings.lua` is what only the pack has: each aura's bar and whether
  it shows (`bar`, `isIcon`, `shown`), the icons turned off one by one
  (`offKey`, and the "Never show" lists), each aura's settings as its code reads
  them (`config`) and what each character was told (`told`).
- `lib/settings-hooks.lua`, set up by `Trap - Library`, gives the window the
  minimap button's own clicks and tooltip lines (below), the Combat bar's
  places, size and position as the bar has them now (each entry's `effective`
  and `preview`), the click away from a pick list that opens another icon's
  menu, and sends `TRAP_LIBRARY` on every change.
- `lib/brand.lua` names the pack, its first-run line and where its releases are.

Auras read a setting with `require("settings").get("pet.name")`, which works
anywhere: triggers, frame scripts, timers. A change sends `TRAP_LIBRARY`, which
every trigger that uses the library already listens for; code that runs on game
events asks to hear of changes with `settings.watch(aura_env.id, fn)` (the Pet
icon, the mount macro and the list panels do).

Each aura reads its settings with
`require("aura-settings").config(aura_env.id)`, a flat table by the names its
code knew them by as Custom Options (each setting's `leaf`): `rate`, `tier`,
`stat`... A choice from a fixed list (a tier, a flask, an elixir line, a camp
item) is stored by its name and reads as its number in the list, as the code
expects. A setting several auras read lists them all in its `auras`: one flask,
oil, imbue, camp item or quip gap serves both the reminder and the buff. An aura
can read another's by its name
(`aura-settings.config("General - Buff Food").stat`).

## The Custom Options tab

Decided 2026-12-08: each aura's Custom Options tab keeps only a card: the pack's
name as a large coloured title, a small grey line with the version and the
author (written `version("...%s...")`, so it shows the version the build was
given, or `develop`), a small grey line with the repository's address, and a
line saying how to open the settings: the Trap button on the minimap, or, should
that ever fail, a macro with `/click TrapAurasSettings`. The library makes a
named button for that; `/click` on a named button made by aura code works, seen
with the one the Hiding aura makes. The text is identical on every aura, so the
merged view shows it once. Nothing set in the old tab is carried over: everyone
starts again from the defaults.

## `config.local.lua`, `RESET_CONFIG` and `make config`

For development: `config.local.lua` (git ignores it) holds your own settings,
every layer in one file, shaped like the store (decided 2026-12-08; see
`config.local.example.lua`):

```lua
return {
  account = { pet = { name = "Mini Diablo" } },
  characters = { ["First Last"] = { profile = "Farming" } },
  profiles = { Farming = { pet = { plain = false } } },
}
```

- `make install` checks it against the settings (a wrong name or kind of value
  stops the install) and puts it in the deployment. AuraSync offers it to the
  library as the global `AuraSyncSettings`, and the library takes it once per
  install, over what is set in the game. Values the file does not name are left
  as they are. The pack never needs AuraSync: without it there is nothing to
  take.
- `minimap` and `window` in the same file say where the Trap button and the
  settings window sit (`minimapPos`, the button's angle; `x`, `y`, `w`, `h`), so
  a reset does not send them back to their defaults. `make config` writes them
  as the game saved them.
- `make install RESET_CONFIG=1` also empties every layer (account, every
  character, every profile) before the file is taken; without the file that is a
  clean start from the defaults, and the first-run note shows again.
- `make config` writes the settings the game has saved to `build/config.lua` in
  the same shape, so `diff config.local.lua build/config.lua` shows what was
  changed in the game since. The game writes them on `/reload` or logout.

## The window

Plain frames from the library, built like the shopping list panel (no Blizzard
option panels or dropdown menus, which [taint] easily from addon code).

A setting has a value at each level, so the window edits one level at a time
(decided 2026-12-08, after the first version showed only the value in effect,
which was confusing: a value set for every character then read as the
character's):

- **Tabs:** "Every character", "Character" and "Profile". Beside the Character
  tab, a dropdown picks any character that has settings (this one first); beside
  the Profile tab, the profile in use: picking another (or making a new one)
  puts it in use for this character, so its settings show on the auras at once
  (decided 2026-12-08). Delete (Reset for a shipped one) is beside it.
- **Each setting** shows the value it has at that level ("set for every
  character"), or says it is not set there and shows, dimmed, what it falls back
  to ("not set for Cuda: uses every character"). Changing it sets it at that
  level; Clear takes it away; Move sends it to another level (every character,
  this character, a profile) and takes it away here.
- The window opens on this character's level (decided 2026-12-08).
- **Camp item** lists first the professions you can put something down with,
  best first (the order of its default), then the rest.
- **The Combat bar's size is a grid** (decided 2026-12-10): columns and rows are
  one grid of the largest size, as a table picker; hover or drag to light a
  size, click or let go to take it. Clear and Move take both.
- **The bars' position is a small screen** (decided 2026-12-11): Combat Bar >
  Position is a field shaped like the screen, with the bars drawn on it to
  scale; drag them, or press anywhere to put their middle there, and the real
  bars follow as you drag (the setting is written up to twenty times a second,
  and cleared again if you end where you began). No number boxes: offsets are
  not typed. Clear and Move take both.
- **The Combat places are one set** (decided 2026-12-12, after places set one by
  one over the defaults kept moving as the defaults repacked): Combat Bar >
  Places shows a dropdown for each of the 15 places. Unset, they show, dimmed,
  what the defaults give the bar now, and follow the class, race and level. The
  first pick copies the whole set shown and changes that place, kept as one
  value at the level being edited; from then on nothing moves by itself. An
  action picked leaves the place it had (it becomes None). Reset (in place of
  Clear) goes back to the defaults; Move takes the whole set. To turn an action
  off wherever it would go, use "Never show" (right-click it on the bar).
- **A Place list in three parts** (decided 2026-12-16): what you know and can
  use now (spells trained, items, potions carried); a divider; the rest of your
  class's and race's (a spell not trained yet, a potion not carried); a divider;
  every other class's and race's. Only the first part is lit; the others can
  still be picked.
- **Search** (decided 2026-12-10): a box with Clear in the title row lists every
  setting whose name, description, group or section contains its text, under
  "Section - Group" headings, in place of a section. Opening a section, or
  Clear, ends the search.
- **Back and forward** (decided 2026-12-10): "<" and ">" above the sections step
  through the sections opened, by a section button or a link, as in a browser.
- **Areas open and shut** (decided 2026-12-10): a click on an area's heading
  (Bars, Items, Classes...) shows or hides its sections, kept with the window's
  place. At first every area is shut; opening a section opens its area. The list
  scrolls with the mouse wheel when it is taller than the window, so the window
  never has to be taller than the screen.
- **Left:** the sections (decided 2026-12-08, after a look in the client).
  General (pet, mount, a toggle for each bar macro) first; then, each kind under
  its heading (`areas` in `lib/setting-list.lua`): Bars (Item, Buff, Combat and
  Cooldown Bar: whether each shows; the Trinket Bar also has the trinket
  choices), Items (Camping, Regen, Potions, Flasks, Elixirs/Scrolls, Weapon Oil,
  Weapon Stone, Stock, Reagents), Classes (every class, this character's own
  first, so a setting for every mage can be made from any character; Mage has
  conjured food and water), Races (likewise), Professions (Blacksmithing,
  Enchanting, Engineering, Fishing, Herbalism, Mining, Skinning), and last Odds
  & Ends (Shenanigans, the quips; Fiddly Bits, how long hiding lasts). A section
  lists its settings under a heading for each reminder or thing, one setting a
  line: its label, then its control (a number with its range, a box, a
  dropdown); a list of names or of lines goes under the label. Hovering a label
  tells what the setting does and where its value comes from. Changing a setting
  keeps the page where it was. Names are in Title Case.
- The window can be dragged and resized (the grip in its corner), and keeps its
  place and size. Its close button keeps TrapKit's corner room (6 pixels), and a
  box of lines (the quips) is as tall as its lines wrap to, measured, plus one
  to type into.
- **Pickers** look like dropdowns (a dark box with an arrow) and list what the
  game says you have.
- Escape or the X closes it, and it closes when a fight starts: some settings
  change [secure buttons], which cannot change in combat; it comes back when the
  fight ends if it was open, as `/fa` does.

## The minimap button

- A `LibDBIcon-1.0` button, which is how minimap button managers collect
  buttons. ForeverAuras itself loads `LibStub`, `LibDataBroker-1.1` and
  `LibDBIcon-1.0` (its `embeds.xml`), and its sandbox does not block `LibStub`.
- A click opens or closes the window; a right-click opens the list of profiles,
  the one in use in green, to pick the one this character uses. Its tooltip
  names the profile in use. Ctrl+Shift+click on a profile uses it for a while (a
  time slider, from Fiddly Bits' 5 minutes), then the one before comes back,
  after a reload or a login too. They stack (decided 2026-12-09): one lent on
  top of another gives way to it when it ends, and the last to the profile from
  before them all; one lent for longer than those under it clears them, as they
  could never come back; picking a profile for good clears the lot. The tooltip
  lists each and when it gives way. Its picture is Trap Launcher
  (`Ability_Hunter_TrapLauncher`, picked in the client from about thirty).
- It cannot be hidden, and hiding (Ctrl+Shift+click, a chill) does not touch it
  (decided 2026-12-08): it is how you reach the settings, chilling included.
- **What is hidden** (decided 2026-12-09: the hiding switch under the Combat
  panel went): its tooltip says how many icons are hidden, or that everything
  is, and for how long; Ctrl+Shift+click on it brings them all back, or with
  nothing hidden hides the whole pack for Fiddly Bits' Minutes. How hiding works
  is in [Hiding].
- **Right-click on a reminder with tiers** (decided 2026-12-09) opens its "Tier
  to stock" choices, the one in use in green; the pick is kept where the value
  came from (the profile, the character or every character), or for this
  character while it was the default. The icon takes the mouse for this, so
  clicks no longer pass through it (a reminder is a button of sorts). Not in a
  fight (`lib/tier-menu.lua`). Each choice names the item it comes to, how many
  of it are in the bags (when any) and, when a price addon knows it, one's
  auction price (restock-tip's, as the shopping list shows it; the game has no
  price of its own); nothing without one.
- **Right-click turns any item reminder off** (decided 2026-12-10): "Turn this
  item reminder off" is the last line of the tier menu, or the only one on a
  reminder without tiers. It is kept like a tier pick; the reminder's Enabled
  setting in the window turns it back on. Every Items icon has an Enabled
  setting for this, the mana gem, the healthstone, Comprehend Scrolls and Flint
  and Tinder too (no stock to keep: Enabled is all they have, and the mana gem's
  tiers); off, the icon does not show whatever its code (`aura-settings` shown).
- **Right-click turns a Buffs, CDs or Combat icon off** (decided 2026-12-10; a
  Buffs, Combat or item reminder button casts on a left-click only): "Turn this
  cooldown off" (or "buff") adds it to a list that shows it first, for ticking
  it back: a General icon's is the Cooldown Bar's (or Buff Bar's) Turned Off
  (`cds.off`), a class's, race's or profession's is in that one's own section
  (`cds.off.mage`, `cds.off.troll`). Under the bar's list, a link to each of
  this character's, which scrolls to it. Names are shown without the owner they
  start with. Every icon's tooltip says which click it takes; a CDs icon has a
  tooltip of its own, its spell's or item's.
- **Turning a bar off from its menus** (decided 2026-12-16): the Combat bar and
  the Trinket Bar are turned off apart, by their own Show settings (Combat Bar >
  Show, `show.combat`; Trinket Bar > Show, `show.trinkets`, which the swap
  offers follow), and a right-click only sets one of them to off. A combat
  action's menu ends with "Turn the combat bar off", after "Turn this combat
  action off"; a trinket's or a swap offer's menu ends with "Turn the trinket
  bar off". The field behind each bar's places takes a right-click of its own
  (`tier-menu.attachField`, from `shared:bar-backdrop`): a menu of that bar's
  one line. The backdrop is a plain region, not a secure frame, and the icons
  and their buttons sit above it, so only a click on the bare field reaches it;
  it does take the mouse over the field, like the icons, so a left-click there
  no longer reaches the world. In a fight it opens nothing. The window's Show is
  where a bar is turned on again.
- **Hiding from the menu and the tooltips** (decided 2026-12-10): every
  right-click menu has "Hide for a while...", which does what Ctrl+Shift+click
  does, and every icon's tooltip names Ctrl+Shift+click.
- **Hide until a level** (decided 2026-12-12): every right-click menu has "Hide
  until level..." (below level 60), which opens a second menu of levels: the
  next, two and five on, ten on, and the next round ten, capped at 60 ("Level
  13", "Level 14", "Level 17", "Level 20", "Level 22" at level 12). A short list
  reads better than the time slider, whose steps are minutes. The icon stays
  hidden on this character until it reaches that level, then shows by itself
  (`PLAYER_LEVEL_UP`; the level it gives is taken should `UnitLevel` still
  answer the old one) and its entry goes. Kept in `hide.untilLevel` as "<aura
  id>@<level>", for this character while it is the default, like a tier pick;
  Fiddly Bits > Hidden Until a Level lists them ("Mage - Blink, until level
  13"), and unticking one has it back now. A Combat action hidden so is kept off
  like one with no place: no button over it in a fight.
- **Switch a buff from its menu** (decided 2026-12-10): a Buffs icon whose aura
  has a choice of which (the mage's armor) lists each other one first, "Use Mage
  Armor instead", and the one picked is kept as a tier pick is.
- **Choose a kind from the menu** (decided 2026-12-16): a reminder with a kind
  to stock (the buff food's stat, a flask, an elixir line, an oil, a poison, a
  mage's imbue, the bombs) has "Choose <kind>..." after its tiers, which opens a
  second menu of the kinds, the one in use in green, kept like a tier pick. It
  was Shift+right-click, which only a tooltip line told of; the tooltip's
  right-click line now names the choice.
- **Menu groups** (decided 2026-12-12): a right-click menu is in groups, a thin
  divider between each two that have lines: the choices (tiers, other armors,
  kinds), the hiding lines, and turning it off. A divider is a short gap with a
  rule that takes no mouse and is never picked (`RULE` in `settings-window`'s
  `choose`); the window's own dropdowns have none.

## Steps

Each step is installed and played before the next:

1. **The base** (built 2026-12-08). The `settings` module with its layers and
   storage, the minimap button, `/click TrapAurasSettings`, the window, and the
   first settings: the default pet and pets with no bonus, the preferred
   trinkets, and the mount (one to always use, and the mounts you own to leave
   out). `config.local.lua`, `RESET_CONFIG` and `make config` work with the new
   storage.
2. **Profiles** (built 2026-12-08). Made and deleted in the window's Profile
   tab, and picked for this character from the minimap button's right-click
   menu.
3. **Every setting** (built 2026-12-08). Every option moved to
   `lib/setting-list.lua` with its default, the auras read `settings.config`
   (now `aura-settings.config`), `group-config` went, and the Custom Options tab
   keeps only the card.
4. **New characters and automatic switching.** Optionally, a new character
   starts from a character you chose, and a profile per kind of place (dungeon,
   raid, battleground, the open world) switches by itself as you enter one.

## Seen in the client

- The `LibDBIcon-1.0` button registers from aura code and minimap button
  managers collect it; the window and its Blizzard templates
  (`UIPanelButtonTemplate`, `InputBoxTemplate`, `UICheckButtonTemplate`,
  `UIPanelScrollFrameTemplate`, `UIPanelCloseButton`) work (2026-12-08).
- `UnitName("player")` gives only a character's first name ("Cuda" for Cuda
  Kernel, Cuda Bank and Cuda Test), while the player frame shows the whole name.
  So a character is kept by the player frame's text (`PlayerName`), and by
  `UnitName` only while that is empty; it is noted when it enters the world, so
  the window lists every one played since, and Forget removes one.
- The library reads AuraSync's global from aura code, so `config.local.lua`
  reaches the game: the account's trinkets and the minimap button's place come
  back after every install (2026-12-09).

## Still to find out in the client

- That the player frame has its text by the time a character enters the world
  with an addon that replaces the player frame (with the game's own it does).
- How large `aura_env.saved` can grow before it slows a `/reload` (ForeverAuras
  shows a warning past a set size).

[Profiles]: #profiles
[Layers]: #layers
[taint]: architecture.md#glossary
[secure buttons]: architecture.md#glossary
[Hiding]: architecture.md#hiding
