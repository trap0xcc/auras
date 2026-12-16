# Ideas

Speculative: nothing here is planned. An idea moves to [docs/todo.md] when
someone decides to do it, and leaves this file when it is built on a branch.

## Next (high priority)

What the user has in mind next (2026-12-09), roughly in order.

- **When a Combat button lights up.** Buttons brighten on a fixed health or mana
  line each (Evocation at 40%). Make the line say when the action is worth most:
  - Evocation (+1,500% mana regeneration for 8 seconds) when about 90% of what
    it gives would be used: 100 minus 85% of 16 × `GetManaRegen()` × 8 over the
    maximum mana, all readable (seen 2026-12-09). Current mana is a secret
    value, so the comparison stays native: Power triggers at 20% to 65% in 5%
    steps, and custom trigger logic (`disjunctive = "custom"`) that requires the
    one for the character's line. Try custom trigger logic in ForeverAuras
    first. Spiked (2026-12-12):
    `mage-spells.evocationLine(maxMana, regen, share)` works the line out and is
    tested, but nothing uses it yet. Decided: a share of 0.85, and a gain of 15
    times a second's regeneration (what Evocation adds to what would have come
    anyway). Unchecked in the client: that `GetManaRegen()` and the maximum mana
    read as numbers, and which regeneration it returns in combat. Left to do:
    ten Power triggers (20% to 65%) on the Combat action, with custom trigger
    logic that requires the one for the line.
  - A potion when its heal would not be wasted.
  - A trinket by what its use does (its spell: a heal, mana, a shield, a burst):
    low health, low mana, or in combat with a target. Today: below half health,
    or always for those named in a setting.

- **Pictures and animations.** Short GIFs in the README (a reminder in town with
  its tooltip, a buff clicked up, the Combat bar lighting up, the settings
  window) and screenshots on the wago page. Today neither shows a picture, and a
  picture is what makes a visitor import.

- **Edit the Combat bar's contents directly.** Today each place is a dropdown
  ("Place 1" to "Place 15") of every action, counted across the rows; the player
  has to picture the bar from the numbers. Ways to make it easy, simplest first:
  - Click a place, then pick: the window shows the bar as it is (the same icons,
    the same columns and rows, empty places as outlined squares). Clicking one
    highlights it and opens a picker of actions with their icons, grouped by
    class, race and general, those not yet known greyed. Reuses `choose()` and
    the icons combat-bar already has. Shift-click a place to empty it.
  - Drag to rearrange: the same preview, with a palette of actions beside it;
    drag from the palette to a place, between places to swap, off the bar to
    empty. Only the window takes the mouse, so nothing secure is involved.
  - Edit on the bar itself: an Edit button (out of combat) outlines every place
    on the real bar; dropping a spell from the spellbook or an item from the
    bags onto one (`GetCursorInfo`) puts it there, the way the game's own action
    bars work. Needs an action for any spell or item, not only the listed ones,
    so it is the largest change.
  - Start with the first; it fixes "which place is which" without new input
    handling.
  - Tried and dropped (2026-12-12): the bar as numbered lines of text under
    Place 1. It read as part of Place 1 and repeated the eight dropdowns below
    it. Only a picture with the icons helps, so skip text stand-ins.

## For adoption

The ones most likely to bring players in, best value first.

- **Move and size the bars from the settings.** The Combat and Trinket bars sit
  at fixed offsets from the centre, picked on one screen, and Items, Buffs and
  CDs where their groups were placed. A player whose unit frames or action bars
  already use those spots can only move them in `/fa`, which an update undoes.
  Sliders in the settings window (Bars: across, up, icon size), read by
  `combat-bar` for the two bars, would fix the commonest complaint a UI pack
  gets; the other groups could follow.
- **What changed, once.** After an update, one chat line the first time each
  character logs in: the version and the two or three changes a player would
  notice, with "more in the settings window". Today an update arrives silently,
  and a new icon can look like a bug.
- **A problem report to copy.** A button in the settings window that opens a box
  with the version, class, race, level, profile and the settings changed from
  their defaults, selected and ready to copy (the clipboard is closed to aura
  code). A bug report then starts with what is needed.
- **How faint a waiting icon is**, as a setting (today 0.2 grey and 0.5 in
  colour), for players who find the combat icons too faint or too loud. Not
  simple: the alpha is set by conditions, which cannot read settings, so it
  would have to be set from code without fighting the conditions.
- **A warlock's demon, a hungry pet.** A warlock's demon not out (which demon is
  the player's choice), and a hunter's pet unhappy, with a click to feed it and
  its food counted on the stock pattern.
- **A pick-your-auras exporter on the website.** A page listing the auras, where
  a visitor ticks the ones they want and gets one import string for just those.
  Each aura already works alone, so any subset is valid. The release would
  publish every built aura as data, and the page would assemble, serialise and
  compress the chosen ones in the browser. A per-class import (only your class's
  auras) is the simplest preset.
- **What a new level brings.** On a level-up, one line: the spell ranks you can
  now train and the consumable tiers that just opened. A trainer trip is easy to
  forget, and an untrained rank is lost power.
- **A sound for the last one.** Out of town, a short sound when a life-saving
  reminder (healing potions, bandages, mana potions) goes below its out-of-town
  minimum. An option on each reminder, off elsewhere.
- **A close-call report.** After a fight in which you fell low, one chat line:
  what you used and what was ready but unused. Health is secret in combat, so
  "fell low" may only be readable from the game's own low-health trigger.

## For players

- **Offer any ready trinket with no preference set** (the user, 2026-12-10; the
  UX needs discussing first). Without preferred trinkets, a spare in the bags is
  offered only into a slot that is empty or whose trinket is on cooldown. Should
  a ready spare always be offered, and into which slot, without filling the
  column with swaps nobody wants?
- **Pick a playstyle on the first run.** The first time a character loads the
  pack, the settings window opens on "How do you play this character?" with the
  shipped profiles as buttons. A step beyond a one-line first-run note.
- **Switch profiles by place.** Step 4 in [docs/settings.md]: a profile of the
  player's own inside a dungeon or a raid, the character's own outside. Small,
  and the main payoff of having profiles.
- **Offer a buff before it runs out.** Show a Buffs icon while the buff has a
  minute or two left (a setting), so you refresh it out of combat instead of
  losing it mid-fight. To work out: which buffs can be refreshed early (a
  stronger elixir replaces, the same one may be refused) and how the icon says
  "still up, about to end".
- **Other tiers at the bank, the mailbox and the auction house** (the user,
  2026-12-10; needs careful thought, not for now). The bank, mail and shopping
  lists only move or buy the tier a reminder stocks. Often a lower tier (or a
  higher one) is what is in the bank, in the mail or for sale: take out the
  Lesser Mana Potions you have while waiting for the Greater ones, or buy the
  next tier down when the best is not on the auction house. To work out: which
  tiers each list offers and how (a line per tier, or a tier picker on the line
  like the right-click "Tier to stock" menu); how what is moved or bought counts
  toward the reminder, which counts only the tiers in reach (see `tiers`); and
  how not to fill bags with a tier that is about to be replaced.
- **Stock that respects bags and gold** (the user, 2026-12-10). Every reminder
  at its maximum can take many bag slots and much gold, especially with small
  bags. Three ways, simplest first:
  - Show the cost: a footer on the stock overview such as "At the maximums: 14
    of 64 bag slots, about 23g", from each maximum, stack sizes, the bags and
    auction prices; the player tunes with "In-town minimum, times".
  - A bag budget: "stock at most 25% of my bag slots", every in-town minimum and
    maximum shrinking in proportion when the whole would not fit.
  - Gold-aware stocking: less of expensive items. Auction prices come and go
    with the price addon, so the numbers would move on their own.
- **Quiet until you have carried it.** A reminder stays silent until the item
  has been in your bags once, so a fresh character is not shown a dozen icons.
- **A tuber icon.** The second health and mana cooldown (mana gems,
  healthstones, Whipper Root Tuber, Night Dragon's Breath, Tea with Sugar) is
  used on Combat only for the mage's gem and the Healthstone.
- **More consumables:** Zanza, the Blasted Lands buffs, Rumsey Rum, Winterfall
  Firewater, elixirs that mix two stats. They fit the elixir table.
- **Key bindings** for the click icons.
- **Other languages:** buffs matched by spell id and macros by item id, so the
  pack works on a client that is not English (see "English only" in
  [docs/todo.md]).
- **Share a profile.** Print a profile as one string to copy, and take one in: a
  guild hands its raid setup to every member. Only setting names and values
  travel, so a string from a newer pack keeps what this one knows.
- **The shopping list as an Auctionator list**, so a player who shops that way
  searches it in one go (check Auctionator's list API exists on WoW Forever).
- **A recipe you could learn.** The bandage reminder follows the best recipe you
  know, so it says nothing while a better one waits at the trainer. A tooltip
  note ("Mageweave Bandage: train it at 210"); the same for conjure ranks and
  camp items.
- **Show which icon a setting changes.** Hovering a setting makes its aura glow
  on screen (or shows it for a moment if hidden).

## Clicking the wrong icon when a row reflows

Not decided; none of these was liked enough to build (2026-12-06).

The Buffs and Trinkets rows close up and spread out as icons come and go, so a
new icon can take the place of the one you were about to click. A click button
also follows its icon only four times a second, so for up to a quarter second
after a reflow the button under an icon can be its neighbour's. Combat never
moves. The game cannot say which icon you meant, so each idea holds the screen
still or makes a moved button briefly inert:

- **Newcomers join at the end**: a row ordered by when each icon appeared.
- **A short click guard**: a button that has just appeared or moved ignores
  clicks for half a second, its icon dimmed (these buttons only exist out of
  combat).
- **Hold the layout while the mouse is over the row**: new icons wait until the
  cursor leaves.
- **Fixed places, like Combat**: no reflow, but about twenty mostly empty slots.
- **Keys instead of the mouse** (key bindings, above).

## Build size

Measured 2026-12-11, after release builds began minifying token by token
(`make size`): 523,613 characters of code in 321 auras (budget 550,000), 190,239
of them the library (budget 200,000); 142,797 in the export string, of a 150,000
budget. The export string is the size players feel. Of it, the library's modules
are about 71,000 (`setting-list` 17,800, `settings-window` 13,300, `settings`
4,200, every other module 3,100 or less), the auras' own code about 35,000, and
everything else in the definitions (regions, triggers, conditions) about 36,000.
An aura's code costs the export little unless it is code no other aura has: the
Use icons of the Combat bar add 10 to 20 characters each, the Shopping List
2,700. Ideas, none decided:

- **The settings window in its own aura.** `settings-window` and `setting-list`
  are half the library, and grow with each feature. The window is needed only
  while open, so it could live in an aura of its own: out of the library every
  aura waits for, but still in the export, which it would not shrink. With the
  library well under its budget it is not needed for size today. The user is
  fine either way (2026-12-09).
- **`restock-tip` does a lot for a tooltip**: three price addons, four ways to
  start an auction search, and both rewriting and adding price lines. Keeping
  Auctionator plus the plain fallback, and only adding lines, would about halve
  it, but the whole module is about 2,800 of the export: some 1,400 for features
  players lose.
- **`secure-button`'s tooltip code** builds item, spell and note tooltips for
  every button; the module is about 2,100 of the export, the tooltips a part.
- **More identical fields.** A field that is byte-identical in several auras is
  in the export once (see "Shared source files" in [docs/architecture.md]).
  Near-identical fields already compress against each other to a few characters
  each (the Use icons above), so little is left to gain here.

## For the code

- **One action in two places on the Combat bar** (the user, 2026-12-10; for
  research, leaning against: complexity). Today an action set in two places
  keeps the first. Two ways to allow it: a mirror icon (a copy that follows the
  original's icon, count, cooldown and glow, with a second secure button made
  before any fight), or fifteen "Place N" auras that each become the action set
  there (any action anywhere, duplicates free, but the Combat bar rewritten). A
  cheap step either way: mark an action already placed in the Place lists
  ("Evocation (place 2)").
- **A test with secret values everywhere:** run every custom trigger against a
  mock where each number the game can hide errors when compared or added.
- **Fewer wake-ups at login:** `GET_ITEM_INFO_RECEIVED` wakes about fifty
  triggers per item the game loads; a trigger could ignore items it does not
  list.
- **Tooltip notes only when a tooltip shows.** About sixty reminder triggers
  wake on every `BAG_UPDATE_DELAYED` and rebuild a tooltip note nobody is
  reading. The state could carry only what the note needs and `restock-tip`
  write the lines on hover, as long as the state still changes when the note
  would.
- **Click buttons that follow their icon on events** instead of four times a
  second (this also closes the reflow gap above).
- **Split `tests/stock.lua`** (over 3,300 lines) by topic.
- **Type checking with LuaLS: tried, not adopted** (2026-12-09). The Lua
  Language Server 3.19.2 in check mode (`lua-language-server --check`, Lua 5.1,
  undefined globals left to `make lint`) over the repository: 136 warnings, none
  a bug. 83 were "need-check-nil" and 42 "duplicate-set-field" in the tests'
  mocks; the rest were `_G.TrapAurasX` fields and plain tables it has no types
  for. It pays off only with type annotations (`---@param`, `---@class`) across
  `lib/` and stubs for the WoW Forever API (retail's stubs differ). Worth
  another look if a module grows complex enough to want annotations anyway.

[docs/todo.md]: todo.md
[docs/architecture.md]: architecture.md
[docs/settings.md]: settings.md
