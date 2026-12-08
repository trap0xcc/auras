# Ideas

Speculative: nothing here is planned or started. An idea moves to [TODO.md] when
someone decides to do it.

## Where to start

A suggested order for discussing these (2026-12-08), most value for the least
work first. Each is described in its section below.

1. **Export order** (in [TODO.md]): about 14% off the import string with no
   change to any aura; needs one import checked in the client.
2. **Say who it is for**, **pictures** and **a way to report a problem**: text
   and screenshots only, and they decide whether a visitor imports it.
3. **A short first-run note**: Ctrl+Shift+click is the main control and nothing
   tells a new player.
4. **The bank counts**: stops town reminders asking you to buy what is banked.
5. **Profession tools** and **a repair reminder**: small, on the existing stock
   pattern, and useful to every class.
6. **Reagents and ammunition for the other classes** and **a Combat bar you can
   arrange**: the larger step that opens the pack to non-mages.

## For players

- **Offer a buff before it runs out.** Today a Buffs icon appears when the buff
  is gone. Showing it while the buff still has a little time left (a minute or
  two, as a setting) would let you refresh out of combat, so nothing drops
  mid-fight because it had two seconds on it. A safety feature in the spirit of
  the pack. To work out: which buffs can be refreshed early at all (a stronger
  elixir replaces, the same one may be refused), reading the time left where the
  game allows it, and how the icon should say "still up, about to end".
- **A Combat bar you can arrange.** The bar is fixed at two rows of four, and
  each place belongs to one aura, chosen for an undead mage. For other classes
  it should be possible to choose how many places there are and which action
  goes in each. To work out: the icons must stay at fixed places (their buttons
  cannot move in a fight), so "assigning" means each aura reading its place from
  a setting; the backdrop and its wells would follow the size; and the other
  classes need actions of their own to put there.
- **Swap a shopping-list item for a lower tier** (the user, 2026-12-08; to
  discuss). When the best tier is not for sale (Brilliant Wizard Oil at 45), a
  way on the list itself to choose the tier below instead. Several reminders
  already have a "Tier to stock" setting; this would make it reachable from the
  shopping list, where the problem shows. To decide: how it looks (a menu on the
  line, arrows beside the name), whether it changes the reminder's own setting
  or only the list, and how it is saved.
- **One "how much do I stock" setting** for the whole pack: a single factor on a
  Controls aura that every reminder reads, instead of three numbers on each of
  thirty reminders.
- **Quiet until you have carried it.** A reminder could stay silent until the
  item has been in your bags once, so a fresh character is not shown a dozen
  icons.
- **A healthstone or tuber icon.** The game has a second health and mana
  cooldown, shared by healthstones, mana gems, Whipper Root Tuber, Night
  Dragon's Breath and Tea with Sugar. Combat uses it only for the mage's gem.
- **More consumables:** Zanza, the Blasted Lands buffs, Rumsey Rum, Winterfall
  Firewater, elixirs that mix two stats. They fit the same table as the elixirs.
- **Hiding presets:** hide only the reminders, or only one group, and list what
  is hidden on the switch's tooltip.
- **Key bindings** for the click icons.
- **Other languages:** buffs matched by spell id and macros by item id, so the
  pack works on a client that is not English.
- **A self-check** that prints the pack version, the client build and every API
  the pack uses that the client lacks, for bug reports.

- **A pick-your-auras exporter on the website.** A page that lists the auras and
  lets a visitor tick the ones they want, then hands them one import string for
  just those. Each aura already works alone, so any subset is valid. The release
  would publish every aura already built (as data the page can read), and the
  page would only assemble the chosen ones under the `Trap` group and do the
  serialising and compression in the browser.

## For adoption

- **Pictures on the README and the wago page.** Neither shows a single
  screenshot today. One picture each of Items in town, the Buffs row, the Combat
  panel and a reminder's tooltip would explain the pack faster than the text.
- **A repair reminder.** Low durability is the other thing that ends a hardcore
  run in a dungeon. An icon in town when any worn item is below a setting (say
  50%), and out of town when one is close to breaking. Fits the Items group.
- **Reagents and ammunition for the other classes.** Items is mostly general
  plus mage. Arrows and bullets, soul shards, rogue poisons and their
  ingredients, priest candles, paladin symbols and Ankhs fit the same stock
  pattern and would make the pack worth importing for far more players.
- **A leaving-town summary.** When you walk out of a town with anything short,
  one line in chat (or one icon with a tooltip) listing everything you meant to
  buy, as a last chance before the road.
- **A readiness check at the dungeon door.** Entering a dungeon or raid is where
  a hardcore run is most often lost. On zoning in, one line (or a tooltip) with
  what the pack would want you to have: escape potions (Swiftness, Free Action,
  Limited Invulnerability), healing potions and bandages against their town
  stock, Hearthstone ready or not, and missing buffs. Reuses the reminders' own
  counts, so it adds no new rules.
- **The bank counts.** Nothing reads the bank today, so a reminder in town asks
  you to buy what is already sitting there. `GetItemCount(id, true)` includes
  the bank (as of your last visit, needs checking on this client). A reminder's
  tooltip could say "12 in the bank", the shopping list could leave those out,
  and a list beside the bank window, like the mail list, could take them out
  with a click.
- **A close-call report.** After a fight in which you fell low, one chat line:
  what you used (potion, bandage, Ice Block) and what was ready but unused.
  Hardcore players talk about their close calls, so this is something they would
  share. To work out: health is a hidden value in combat on this client, so
  "fell low" may only be readable afterwards, or from the game's own low-health
  trigger.
- **A way to report a problem.** The repository has no issue templates and the
  README names no place for questions. A bug template asking for the pack
  version, the client build and what the self-check prints (see above), and a
  line on the README and the wago page saying where to ask, would turn confused
  players into reports instead of uninstalls.
- **Profession tools.** Mining already has its pick reminder. A skinning knife,
  a fishing pole, a blacksmith hammer and a herbalist's or engineer's tools
  (where the profession needs one) are the same "you left it in the bank"
  mistake, and cheap to add on the stock pattern with a fixed count of one.
- **Say who it is for.** The README and the wago page read as if the pack suits
  every class, but Combat, most Buffs and the spell macros are for a mage (and
  an undead one at that). One honest line ("best on a mage; the item reminders,
  trinkets and panels work for anyone") sets expectations, so a warrior who
  imports it is not let down; the class sections then show what is coming.
- **What a new level brings.** On a level-up, one line: the spell ranks you can
  now train (the spell macros and Conjure already follow your best known rank,
  so the gain is only real once trained) and the consumable tiers that just
  opened (a new potion or food the reminders will start asking for). For a mage
  the rank data is already in `mage-spells`; other classes would need theirs. A
  trainer is a trip players forget, and an untrained rank is lost power in a
  fight.
- **Role presets.** A caster, melee or tank choice on one Controls aura that
  sets sensible elixir, oil and food defaults, instead of every class being
  nagged about caster lines (see the elixir and oil defaults in [TODO.md]).
- **A short first-run note.** The first time the pack loads, one chat line
  saying how to hide an icon (Ctrl+Shift+click) and where the settings are.
  Ctrl+Shift+click is the pack's main control and nothing tells a new user.
- **A sound for the last one.** No aura plays a sound today. Out of town, a
  short sound when a life-saving reminder (healing potions, bandages, a mana
  potion) drops to its warning level would reach a player who is not looking at
  the icons. An option on each reminder, off for the rest.
- **Party buffs.** Arcane Intellect already picks the rank for a friend you
  target. An icon (out of combat) when a party member with mana lacks it, with a
  click that casts it on them, would make the pack useful in groups, where
  hardcore players spend the dungeons.

## Build size

Measured 2026-12-08 (release build, `make size`): 1,106,901 characters of code
in 122 auras, 142,198 in the Trap export string (from 1,192,440 and 156,660 on
2026-12-07: the pruner ignores comments, unused options went, and more auras
share identical fields). Each aura carries its libraries, so a library's size
counts once per aura that uses it:

| Library            | Auras | Each  | Total   |
| ------------------ | ----- | ----- | ------- |
| `restock-tip`      | 34    | 5,742 | 195,260 |
| `secure-button`    | 38    | 4,507 | 171,270 |
| `consumable-lines` | 16    | 7,563 | 121,012 |
| `stock`            | 32    | 3,773 | 120,762 |
| `tiers`            | 41    | 1,463 | 60,008  |

These five are 60% of the built code, so trimming them pays 30 to 40 times over.
Ideas, none decided:

- **One aura with all the library code** (waiting on user feedback, 2026-12-08).
  This would reverse the rule that every aura works on its own, so it needs
  players' views first. Measured with the real encoder: every aura without its
  bundled libraries, plus one hidden aura holding all 29 of them whole (about
  87K):

  | Measure       | Now       | One library aura | Saving |
  | ------------- | --------- | ---------------- | ------ |
  | Built code    | 1,106,901 | ~206,000         | −81%   |
  | Export string | 142,198   | ~86,900          | −39%   |

  Login would also compile about 0.2M characters of Lua instead of 1.1M. The
  tooling would lose most of what only exists because every aura carries a copy:
  pruning (about 220 lines of `tools/bundle.lua`) and its rules, the per-field
  loader, code-hash instance keys and their tests, about 300 to 350 lines in
  all. What it costs:

  - One aura alone no longer works, and deleting or disabling the library aura
    breaks the pack. With `pcall` blocked, each aura needs a "no library yet"
    check so it stays quiet instead of erroring.
  - The "works on its own" promise (README, wago) and the pick-your-auras
    exporter go.
  - It cannot be the Trap group: groups have no init code (confirmed by the
    user). It would be a hidden child aura that always loads.
  - Load order across auras is unknown, so auras would look the library up when
    they run, not when they load; and an aura from a newer import could meet an
    older library aura, so it needs a version check.

  Before deciding: a client test with one hidden library aura and two auras that
  use it (load order, `/reload`, the library aura deleted). Reordering the
  export ([TODO.md]) keeps auras independent and gets about 14%.
- **`restock-tip` does a lot for a tooltip.** It supports three price addons
  (Auctioneer only from its documentation), four ways to start an auction
  search, and both rewriting a price addon's Vendor and Auction lines and adding
  its own. Keeping Auctionator plus the plain fallback, and only adding lines
  rather than rewriting them, would roughly halve it.
- **`secure-button`'s tooltip code** (`OnEnter`) builds item, spell and note
  tooltips for every button; most buttons need only one kind.
- **More identical fields.** A built field that is byte-identical in several
  auras is in the export string once (LibSerialize refers back to a repeated
  string; see "Shared source files" in [ARCHITECTURE.md]). Five button inits
  moved onto one shared file saved 7,500 characters. Candidates: the buff icons
  whose init differs only in a macro (`/cast Blink`, `/cast Find Minerals`,
  `/use Swim Speed Potion`), which could read the macro from the trigger like
  the others (they have no custom trigger yet); and triggers that differ only in
  one word, such as Conjured Food and Water (`"food"` or `"water"` could come
  from a custom option). Weapon Oil and Imbue now share
  `shared:weapon-item-button.lua`, which saved only 300 characters: compression
  had already caught most of a copy that sat close to the other.
- **A tighter minifier.** Release builds drop comments, blank lines and
  indentation. Dropping spaces around operators and after commas outside strings
  would save several percent more, but needs a Lua tokenizer in `tools/`, and
  the export string gains less since compression already handles repeated
  spaces.

## Clicking the wrong icon when a row reflows

Not decided; none of these was liked enough to build (2026-12-06).

The Buffs and Trinkets rows close up and spread out as icons come and go, and
their icons are clickable. Between deciding to click and the click landing, a
new icon can take the place of the one you were aiming at. There is also a gap
today: a click button follows its icon by checking four times a second, so for
up to a quarter of a second after a reflow the button under an icon can still be
its neighbour's. Combat is not affected: its icons never move. The game gives
the pack no way to know which icon you meant, so every idea is about holding the
screen still or making a moved button briefly inert.

- **Newcomers join at the end.** Order a row by when each icon appeared, so a
  new one never pushes the others sideways. The order of the row is then no
  longer always the same.
- **A short click guard after any move.** A button that has just appeared or
  moved ignores clicks for about half a second, with its icon dimmed meanwhile.
  Possible because these buttons only exist out of combat. A button you meant to
  click at once feels briefly dead.
- **Hold the layout still while the mouse is over the row.** New icons wait, or
  join at the end, until the cursor leaves. A reminder can be delayed while you
  hover, and the group's layout and the buttons have to freeze together.
- **Fixed places, like Combat.** Every clickable Buffs icon gets its own slot.
  No reflow at all, but about twenty slots that are mostly empty.
- **Keys instead of the mouse.** A key is bound to an action, not a place (see
  key bindings above).

## For the code

- **A test with hidden values everywhere:** run every custom trigger against a
  mock where each number the game can hide errors when compared or added.
- **Fewer wake-ups at login:** `GET_ITEM_INFO_RECEIVED` wakes about fifty
  triggers per item the game loads; a trigger could ignore items it does not
  list.
- **Tooltip notes only when a tooltip shows.** About sixty reminder triggers
  wake on every `BAG_UPDATE_DELAYED`, and each rebuilds its tooltip note (a line
  per tier, with names looked up) although nobody is hovering. The state could
  carry only what the note needs (the line and level) and `restock-tip` could
  write the lines when the tooltip opens. Needs care: the state must still
  change when the note would, or the tooltip goes stale.
- **Export string by the numbers** (2026-12-07, at 150,605 characters): of it
  about 31K is everything but code (custom options 77K raw, sub-regions 62K,
  triggers 57K before compression). The 1.1M of code compresses to about 120K,
  so code is still four fifths of what people paste; see export order in
  [TODO.md].
- **One way to write money.** The shopping list and the reminder tooltips show
  gold, silver and copper with the coin icons (`restock-tip`'s `coins`); the
  mail list writes "12g 34s 56c" with its own function. Moving `coins` into
  `panel` (which `restock-tip` would then use for that alone) gives every panel
  the same look with one copy of the code.
- **Click buttons that follow their icon on events** instead of checking four
  times a second.
- **Data tables as short lists** in the remaining libraries (`food-tiers`,
  `potion-tiers`, `scroll-tiers`, `oil-tiers`, `craft-tiers`, `mage-spells`), as
  `consumable-lines` is. A few hundred characters of export each.
- **Lint the tests too.** `make lint` checks the built auras and, since
  2026-12-08, `tools/`. Over `tests/` luacheck still reports about thirty
  warnings, mostly values overwritten before use in mocks and locals that shadow
  others; tidying them would let `tests/` join.
- **Split `tests/stock.lua`** (3,300 lines) by topic.
- **A script runner for bulk edits** ("run this function over these auras and
  write them back in canonical form").
- **Regenerating the older item tables.** `tools/gamedata/` holds the look-up
  script and the generator for the consumable lines; the potion, food, bomb and
  damage-over-time tables were derived by scripts that were not kept.

[TODO.md]: TODO.md
[ARCHITECTURE.md]: ARCHITECTURE.md
