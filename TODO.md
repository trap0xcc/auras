# To do

What is still open. An item leaves this file when it is done and seen in the
client. Speculative ideas are in [IDEAS.md].

## Check in the client

Changed or built without a look in the game. Each is one glance.

- **Pruner ignores comments** (2026-12-07): members a comment named are now
  dropped too. After an install with `DEBUG=0`: a reminder's tooltip with
  prices, Shift-click on a reminder (link in chat), the shopping list's search
  at the auction house, and one Buffs and one Combat click.
- **Shared hidden macro button** (2026-12-07): Conjured Food, Conjured Water,
  Mana Gems, Stat Food and Mage Armor now make their button from
  `shared:macro-button-hidden.lua`, and Weapon Oil and Imbue from
  `shared:weapon-item-button.lua`. A click on each still conjures, makes the
  gem, eats, casts the armor, or puts the oil or imbue on the weapon.
- **List panel rows** (2026-12-07): the shopping list, mail list and surplus
  mail now build their rows through `panel.row`. Each still shows its icons,
  names and numbers, an item tooltip on hover, and a click on a shopping or mail
  line still searches or takes.
- **Combat's rounded panel** (2026-12-07): check its corners and that the wells
  sit inside it.
- **Conjure-Trap for a target** (2026-12-07): with a lower-level friendly player
  targeted, the macro conjures the best rank they can eat or drink (for example
  Purified Water for a level 22), and your own rank again with no target.
- **Arcane Intellect** (2026-12-07): the game does not lower a rank for a
  low-level target (seen), so `ArcaneInt-Trap` now picks it. Check: hover or
  target a low-level friend and press (their rank, on them); a warrior or rogue
  (nothing cast, an error line); nobody (your best, on you). The
  `Mage - Arcane Intellect` buff icon also acted oddly in play: note when it
  shows and what its click casts.
- **The luacheck clean-up of the build** (2026-12-06): the loader no longer
  hides `aura_env`, and pruning now also drops unused module locals. After an
  install with `DEBUG=0`, one aura from each group still works, and the
  Cannibalize, Comprehend and bomb quips still speak.
- **The pruner change** (2026-12-05): after an install, one aura from each group
  still works (a reminder with its tooltip, a Buffs icon and its click, a Combat
  icon, a cooldown icon). An error would read "attempt to call field 'x' (a nil
  value)".
- **Spell, wand and bomb macros** (2026-12-06): `Mage - Spell Macros`,
  `General - Wand Macro` and `Engineering - Bomb Macros`. Check that a spell
  macro casts the best rank, that `Wand-Trap` pressed repeatedly keeps shooting,
  that Ice Armor replaces Frost Armor in its macro, and that the bomb and dummy
  macros use the right item.
- **Regen macro, icon and tooltip**: the two buttons work from a bar macro. Not
  seen: the macro with the question-mark icon and `#showtooltip` showing the
  drink, and the food while Shift is held (`SetMacroItem` from aura code). If it
  shows nothing, pick a fixed icon and drop that code.
- **Hiding on a clock** (2026-12-06): Ctrl+Shift+click an icon and the switch
  shows a countdown (5 minutes, or the switch's Minutes option); hiding another
  restarts it; when it runs out the icons return. Ctrl+Shift+click the switch
  itself hides everything for the same time. A chill asked for twice restarts
  its swipe. The switch does not jump when a chill starts.
- **Preferred trinkets** (2026-12-06): name one or two on
  `General - Swap Trinket 1`. With a preferred trinket in your bags and off
  cooldown, the swap row offers it even though what you wear is ready; after the
  click it is worn and the offer is gone. Check also that the three other swap
  icons pick the setting up (they read it from the first).
- **Combat panel wells** (2026-12-06): crisp one-pixel dividers at your UI
  scale, no glow around dim icons; the switch sits under the panel and drops a
  row while spare trinkets show.
- **Food and Water** (new reminders): on a low-level character the food reminder
  names Tough Hunk of Bread and the water one Refreshing Spring Water, the
  tooltip lists the tiers, and any food or drink of your level counts. A mage
  sees them until Conjure Food and Conjure Water are learned, then only the
  conjured reminders. Water does not load for a warrior or rogue.
- **Gem and potion buttons after a cooldown:** use a mana gem, conjure another,
  start a fight inside the two minutes, and press the gem when its icon returns.
- **Combat buttons at combat start:** start a fight above 20% mana, drop below
  it, and press Evocation. A click on an empty Combat spot in combat runs that
  spot's action; decide whether that is acceptable.
- **Scrolls and elixirs under a camp:** with the First Aid Kit's benefit up the
  stamina scroll icon is gone; with a camp that gives no stamina it shows.
  Assumed the same for strength, intellect and spirit. Unknown: what a scroll
  stronger than the camp does to the camp's buff.
- **Camp Item** no longer offers a camp item or campfire kit of a profession you
  do not have, or above your skill (it assumed you could place anything you
  carry). If you can place one you were not offered, this is wrong.
- **Bandages:** hovering the craft button shows the reminder's tooltip.
- **Ctrl+Shift+click** hides one icon, on an icon with a click button and on one
  without; a click on the switch brings it back.
- **Walking into a dungeon or raid** ends a chill.
- **Ice Block and Find Minerals** show by "spell known": Find Minerals for a
  miner without the tracking buff, and for nobody else.
- **Surplus mail and the mail list:** the panels return when you switch between
  the Inbox and Send Mail tabs; taking items and collecting auction sales work.
- **Another screen:** Combat, Trinkets and the click buttons sit at fixed
  offsets chosen on one screen. One look at another resolution or UI scale.
- **APIs used but never seen working** (all guarded, so a missing one is a quiet
  feature, not an error). Each line prints what the client lacks:

  ```
  /run local m="" for n in ("C_Spell.GetSpellName C_Item.GetItemSpell C_Item.GetItemInfoInstant C_UnitAuras.GetPlayerAuraBySpellID"):gmatch("%S+") do local v=_G for p in n:gmatch("[^.]+") do v=v and v[p] end if not v then m=m.." "..n end end print("missing:"..m)
  /run local m="" for n in ("C_Item.GetItemInfo C_PetJournal.GetPetInfoByIndex C_PetJournal.GetNumPets TooltipDataProcessor.AddTooltipPostCall"):gmatch("%S+") do local v=_G for p in n:gmatch("[^.]+") do v=v and v[p] end if not v then m=m.." "..n end end print("missing:"..m)
  ```

## To build

- **Auras around decursing** (2026-12-07): today Decursive does it. Ideas: an
  icon when you or a party member has a curse you can remove, with a click that
  casts Remove Lesser Curse on them, and a mouseover-first macro for it.
- **The global cooldown hides icons** (2026-12-07, seen in play): while the GCD
  runs, many icons disappear when they should stay and show the GCD swipe.
  Mostly seen while wanding: each wand shot may start the GCD again, so the
  icons blink out over and over. Likely every check that reads a spell or item
  cooldown as "not ready" (the CDs icons, the Combat and Buffs icons that hide
  while their action cools down) counts the GCD as a cooldown. Find which icons
  do it and ignore a cooldown as short as the GCD (1.5 seconds or less, or the
  GCD spell's own).
- **A direct way to hide the whole pack for a while.** Today: Ctrl+Shift+click
  one icon, then Ctrl+Shift+click the switch that appears, and the whole pack
  hides for the switch's Minutes. (Typing `/click DaddyChill 10` also works, but
  nobody will find it; aura code cannot add a slash command.) Still wanted: a
  control that is there before anything is hidden.

## To decide

- **Where `General - Use Bandage` goes.** The Combat bar icon for the best
  bandage exists but never loads until it has a spot on the bar.
- **Elixir reminder defaults.** The six elixir and scroll reminders default to
  lines that suit a caster and nag everyone else. Default them to None?
- **Weapon Oils** defaults to Wizard Oil and nags melee classes. Default to
  None, or load only for classes with mana?
- **Flask icon** shows anywhere out of town when you carry a flask. Limit it to
  dungeons and raids?
- **English only.** Eleven click macros and six buff checks use English names,
  and so does Cannibalize's list of damage-over-time effects. The README says
  so. Converting the item macros to ids is the easy half.
- **Descriptions on the six elixir and scroll reminders.** Every other aura and
  group now has a description (the text on its Information tab). These six do
  not: giving them one, of any length, grows the import string from 129K to
  136K, because their definitions then stop lining up with each other in the
  compression window. Either accept the 7K, or find what to trim from their
  options so a description fits.
- **Export order.** Ordering the auras inside the import string so that
  neighbours share libraries would cut it 10 to 16% (gzip estimate). Measured
  with the real encoder (2026-12-07): sorting by which libraries an aura uses
  saves only 2%, because the copies differ after pruning; putting next to each
  other the auras that carry the same pruned library code (greedy, most shared
  characters first, groups first) takes it from 150,682 to about 129,800, 14%
  less. The pinned ForeverAuras source builds the tree from each aura's `parent`
  and the group's `controlledChildren`, so the order should not matter, but that
  is source review: it needs the clean import above first.

[IDEAS.md]: IDEAS.md
