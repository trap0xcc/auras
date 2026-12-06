# Ideas

Speculative: nothing here is planned or started. An idea moves to [TODO.md] when
someone decides to do it.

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
- **Click buttons that follow their icon on events** instead of checking four
  times a second.
- **Data tables as short lists** in the remaining libraries (`food-tiers`,
  `potion-tiers`, `scroll-tiers`, `oil-tiers`, `craft-tiers`, `mage-spells`), as
  `consumable-lines` is. A few hundred characters of export each.
- **Split `tests/stock.lua`** (2,500 lines) by topic.
- **A script runner for bulk edits** ("run this function over these auras and
  write them back in canonical form").
- **Regenerating the older item tables.** `tools/gamedata/` holds the look-up
  script and the generator for the consumable lines; the potion, food, bomb and
  damage-over-time tables were derived by scripts that were not kept.

[TODO.md]: TODO.md
