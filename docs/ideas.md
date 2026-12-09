# Ideas

Speculative: nothing here is planned or started. An idea moves to [docs/todo.md]
when someone decides to do it.

## Next (high priority)

What the user has in mind next (2026-12-09), roughly in order. Each may be
started on a branch for review.

- **Trinkets on a bar of their own.** Take the two trinkets off the Combat bar
  and put them, with the Swap Trinket offers, on one bar beside it.
- **A Combat bar you can arrange.** Choose which combat aura goes in which
  place. The places stay fixed (their click buttons cannot move in a fight), so
  "arranging" means each aura reads its place from a setting; the backdrop and
  its wells follow the size.
- **More classes.** Priest or rogue next (a rogue bank alt is there to level):
  their reminders, buffs, combat actions and cooldowns.
- **Cooldowns on the Combat bar.** A Combat button shows its own cooldown (swipe
  and time), and the same cooldown stays in CDs only for what is not on the bar.
- **When a Combat button lights up.** Today buttons brighten on simple health or
  mana lines. Make it say when the action is worth most: Evocation when about
  90% of what it gives would go to use, or below 15% mana (Evocation is +1,500%
  mana regeneration for 8 seconds, so what it gives depends on spirit and level;
  today it lights at a fixed 40% (2026-12-09). The maximum mana,
  `GetManaRegen()` and spirit are readable, seen 2026-12-09, so a line per
  character can be worked out: 100 minus 85% of 16 × regeneration × 8 over the
  maximum. Current mana is secret, so the comparison must stay in a native
  trigger: ten Power triggers at 20% to 65%, and a custom trigger logic,
  `disjunctive = "custom"`, that requires the one for the character's line. To
  try first: custom trigger logic in ForeverAuras, and the build carrying its
  code); a potion when the heal would not be wasted. For trinkets, general rules
  rather than one per trinket: read what a trinket's use does (its spell: a
  heal, mana, a shield, a damage or stat burst) and light it on the matching
  condition (low health, low mana, in combat with a target), with a per-trinket
  exception only where a rule cannot tell.
- **Pictures and animations.** Short animated GIFs in the README of what the
  pack does (a reminder in town with its tooltip, a buff clicked up, the Combat
  bar lighting up, the settings window), and screenshots on the wago page. Today
  neither shows a single picture.

## Where to start

A suggested order for discussing these (2026-12-08), most value for the least
work first. Each is described in its section below.

1. **Say who it is for** and **a way to report a problem** (pictures are under
   Next): text and screenshots only, and they decide whether a visitor imports
   it.
2. **A short first-run note**: Ctrl+Shift+click is the main control and nothing
   tells a new player.
3. **The bank counts**: stops town reminders asking you to buy what is banked.
4. **Profession tools** and **a repair reminder**: small, on the existing stock
   pattern, and useful to every class.
5. **Reagents and ammunition for the other classes** (with more classes, under
   Next): the larger step that opens the pack to non-mages.

## For players

- **Offer a buff before it runs out.** Today a Buffs icon appears when the buff
  is gone. Showing it while the buff still has a little time left (a minute or
  two, as a setting) would let you refresh out of combat, so nothing drops
  mid-fight because it had two seconds on it. A safety feature in the spirit of
  the pack. To work out: which buffs can be refreshed early at all (a stronger
  elixir replaces, the same one may be refused), reading the time left where the
  game allows it, and how the icon should say "still up, about to end".
- **Swap a shopping-list item for a lower tier** (the user, 2026-12-08). When
  the best tier is not for sale (Brilliant Wizard Oil at 45), choose the tier
  below on the list itself. Every reminder with tiers now has "Tier to stock"
  and a right-click menu on its icon (2026-12-09); the same menu on a
  shopping-list line, changing the reminder's setting, is what is left.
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
- **Share a profile.** A button on the Profile tab that prints a profile as one
  string to copy, and a box that takes such a string: a guild hands its raid
  setup to every member, or a player moves their tuning to another account. Only
  setting names and values travel, so a string from a newer pack keeps what this
  one knows.
- **Search the settings.** About 170 settings across fifteen sections; a box
  above the sections that shows only the settings whose name or tooltip matches.
- **Switch profiles by place.** Already step 4 in [docs/settings.md]: Dungeoning
  inside a dungeon, Raiding in a raid, back to the character's own outside. With
  the shipped profiles in place this is a small step and the main payoff of
  having them.
- **Pick a playstyle on the first run.** The first time a character loads the
  pack, the settings window opens on a short page: "How do you play this
  character?" with the shipped profiles as buttons (Questing already chosen).
  One click tunes the whole pack, and a new player learns that profiles and the
  window exist.
- **Copy a character into a profile.** A button beside the Character tab that
  makes a profile from that character's own values, so a tuned main becomes a
  profile the alts can use.
- **The shopping list as an Auctionator list.** One click that turns what the
  reminders are short of into an Auctionator shopping list, so a player who
  already shops that way searches it in one go (Auctionator has an API for
  making lists; check it exists in the WoW Forever build first).
- **A recipe you could learn.** Seen in play (2026-12-08): the bandage reminder
  follows the best recipe you know, so it says nothing while a better bandage is
  waiting at the trainer. A note on the reminder's tooltip ("Mageweave Bandage:
  train it at 210") would close the gap; the same holds for a new conjure rank
  or a camp item tier.
- **Show which icon a setting changes.** Hovering a setting in the window makes
  the aura it controls glow on screen (or shows it, for a moment, if it is
  hidden), so a player learns what is what without trying each one.
- **What changed, once.** After an update, one chat line the first time the pack
  loads: the new version and the two or three things a player will notice, with
  the rest on the wago page.

## For adoption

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
- **A way to report a problem** (waits on the branch `issue-templates`). The
  repository has no issue templates and the README names no place for questions.
  A bug template asking for the pack version, the client build and what the
  self-check prints (see above), and a line on the README and the wago page
  saying where to ask, would turn confused players into reports instead of
  uninstalls.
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
  nagged about caster lines (see the elixir and oil defaults in [docs/todo.md]).
- **A short first-run note** (waits on the branch `first-run-note`). The first
  time the pack loads, one chat line saying how to hide an icon
  (Ctrl+Shift+click) and where the settings are. Ctrl+Shift+click is the pack's
  main control and nothing tells a new user.
- **A sound for the last one.** No aura plays a sound today. Out of town, a
  short sound when a life-saving reminder (healing potions, bandages, a mana
  potion) drops to its warning level would reach a player who is not looking at
  the icons. An option on each reminder, off for the rest.
- **Party buffs.** Arcane Intellect already picks the rank for a friend you
  target. An icon (out of combat) when a party member with mana lacks it, with a
  click that casts it on them, would make the pack useful in groups, where
  hardcore players spend the dungeons.

## Build size

Measured 2026-12-08 (release build, `make size`), after moving every library
into `Trap - Library`: 258,039 characters of code in 124 auras (from 1,106,901),
91,730 in the Trap export string (from 142,198). The library aura is 87,596 of
that code, every module once, so trimming a library now saves its own size once
rather than once per aura that used it. Ideas, none decided:
- **The library is near its budget** (2026-12-09: 155,505 built characters of
  160,000, raised three times that day). Measured by module, release build:
  `setting-list` about 27,600 and `settings-window` about 25,700 of it, the next
  (`settings`) 10,400. In `setting-list` the explicit settings are only 38 and
  their tooltips about 5,000 characters, so neither shorter tooltips nor a
  helper for the repeated section/group fields would give back more than a few
  thousand. The real lever is the window: it is only needed while it is open, so
  it could live in an aura of its own (still in the export, but out of the
  library every aura waits for). The budgets are the project's own; the one
  players feel is the export string (106,900 of 110,000).
- **`restock-tip` does a lot for a tooltip.** It supports three price addons
  (Auctioneer only from its documentation), four ways to start an auction
  search, and both rewriting a price addon's Vendor and Auction lines and adding
  its own. Keeping Auctionator plus the plain fallback, and only adding lines
  rather than rewriting them, would roughly halve it.
- **`secure-button`'s tooltip code** (`OnEnter`) builds item, spell and note
  tooltips for every button; most buttons need only one kind.
- **More identical fields.** A built field that is byte-identical in several
  auras is in the export string once (LibSerialize refers back to a repeated
  string; see "Shared source files" in [docs/architecture.md]). Five button
  inits moved onto one shared file saved 7,500 characters. Candidates: the buff
  icons whose init differs only in a macro (`/cast Blink`,
  `/cast Find Minerals`, `/use Swim Speed Potion`), which could read the macro
  from the trigger like the others (they have no custom trigger yet); and
  triggers that differ only in one word, such as Conjured Food and Water
  (`"food"` or `"water"` could come from a custom option). Weapon Oil and Imbue
  now share `shared:weapon-item-button.lua`, which saved only 300 characters:
  compression had already caught most of a copy that sat close to the other.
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
- **Click buttons that follow their icon on events** instead of checking four
  times a second.
- **Data tables as short lists** (`tiers.named`) in the remaining libraries
  (`oil-tiers`, `craft-tiers`, `mage-spells`, the familiar scrolls), as
  `consumable-lines`, `food-tiers`, `potion-tiers` and the imbue scrolls are.
  Measured: it saves library code (food 900 characters, potions and imbues 850
  together) but next to nothing in the export, where compression already removes
  the repeated field names (food -230, potions and imbues +80). Worth it only
  while the library's character budget is tight.
- **Split `tests/stock.lua`** (3,300 lines) by topic.
- **A script runner for bulk edits** ("run this function over these auras and
  write them back in canonical form").
- **Regenerating the older item tables.** `tools/gamedata/` holds the look-up
  script and the generator for the consumable lines; the potion, food, bomb and
  damage-over-time tables were derived by scripts that were not kept.

[docs/todo.md]: todo.md
[docs/architecture.md]: architecture.md
[docs/settings.md]: settings.md
