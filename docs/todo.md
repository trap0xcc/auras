# To do

What is still open. An item leaves this file when it is done and seen in the
client. Speculative ideas are in [docs/ideas.md].

## Check in the client

Changed or built without a look in the game. Each is one glance.

- **No Sleeping Bag** (2026-12-09): on a character that has carried the Cozy
  Sleeping Bag, put it in the bank: the reminder shows; take it out: it goes.
- **Hardcore ruleset** (2026-12-09, once it is out): a new character on it
  starts on the Hardcore profile (the minimap tooltip says so); a PvE one on
  Questing. `C_GameRules.IsHardcoreActive` has only been seen saying false.
- **Troll - Berserking** (2026-12-08): on a troll, after using Berserking, the
  icon shows in CDs with its cooldown counting down. It tracks spell 20554 (the
  mana version); a warrior's or rogue's Berserking has its own id but the same
  name, which the cooldown trigger goes by.
- **Every setting in the window, and profiles** (2026-12-08, see
  [docs/settings.md]): every option has moved from the Custom Options tabs to
  the settings window, and nothing set in the old tabs carried over. After an
  install and two `/reload`s:
  - every section opens and reads well (headings, one setting a line, a number
    with its range, quips in a tall box), and hovering a label explains it;
  - a reminder still follows its numbers: change Uses per hour on one, and its
    icon and the shopping list follow at once;
  - the flask, oil, imbue and camp item choices serve both the reminder and the
    buff;
  - a quip box keeps an edit;
  - Profile tab: it shows the profile in use; picking another (or making one)
    puts it in use, and its values take effect; the minimap button's list shows
    the one in use in green;
  - `make config` shows what you set.
- **The library aura** (2026-12-08): every library now lives in `Trap - Library`
  (see "Runtime libraries" in [docs/architecture.md]). After an install and two
  `/reload`s, and again after a fresh login: no Lua errors, and one aura from
  each group works as before (a reminder with its tooltip, a Buffs icon and its
  click, a Combat icon, a cooldown icon, the shopping list at a vendor). Then
  set `Trap - Library` to load Never and `/reload`: the pack shows nothing, and
  after ten seconds one chat line says the library aura is missing. Set it back
  afterwards.
- **Conjure-Trap for a target** (2026-12-07): with a lower-level friendly player
  targeted, the macro conjures the best rank they can eat or drink (for example
  Purified Water for a level 22), and your own rank again with no target.
- **Arcane Intellect** (2026-12-07): the game does not lower a rank for a
  low-level target (seen), so `ArcaneInt-Trap` now picks it. Check: hover or
  target a low-level friend and press (their rank, on them); a warrior or rogue
  (nothing cast, an error line); nobody (your best, on you). The
  `Mage - Arcane Intellect` buff icon also acted oddly in play: note when it
  shows and what its click casts.
- **Spell, wand and bomb macros** (2026-12-06): `Mage - Spell Macros`,
  `General - Wand Macro` and `Engineering - Bomb Macros`. Check that a spell
  macro casts the best rank, that `Wand-Trap` pressed repeatedly keeps shooting,
  that Ice Armor replaces Frost Armor in its macro, and that the bomb and dummy
  macros use the right item.
- **Regen macro, icon and tooltip**: the two buttons work from a bar macro. Not
  seen: the macro with the question-mark icon and `#showtooltip` showing the
  drink, and the food while Shift is held (`SetMacroItem` from aura code). If it
  shows nothing, pick a fixed icon and drop that code.
- **Hiding on a clock** (2026-12-09: no switch on screen any more): Ctrl+Shift+
  click an icon and the minimap button's tooltip says how many are hidden and
  for how long (5 minutes, or Fiddly Bits' Minutes); hiding another restarts it;
  when it runs out the icons return. Ctrl+Shift+click on the minimap button
  brings them all back at once.
- **Preferred trinkets** (2026-12-06): name one or two in the settings window
  (Trinkets). With a preferred trinket in your bags and off cooldown, the swap
  row offers it even though what you wear is ready; after the click it is worn
  and the offer is gone.
- **Combat panel wells** (2026-12-06): crisp one-pixel dividers at your UI
  scale, no glow around dim icons.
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
  without; Ctrl+Shift+click on the minimap button brings it back.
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

- **Sleeping Bag reminder only once the quest is open** (2026-12-09): today
  General - No Sleeping Bag counts any character that has carried the bag. It
  should also need the quest chain that gives it to be open to the character
  (its level, say) or done, so a level 1 is never reminded. Needs the quest's id
  and level.
- **Tune the shipped profiles** (2026-12-08): define what each of Questing,
  Hardcore, Dungeoning, Raiding, Roleplay and Farming is for, and tune their
  defaults to it. Today's values are a first guess (see "The pack ships six
  profiles" in [docs/settings.md] and `PROFILES` in `lib/setting-list.lua`).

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
  options so a description fits. (Measured before the library aura, when each
  carried its libraries; measure again.)

[docs/architecture.md]: architecture.md
[docs/settings.md]: settings.md
[docs/ideas.md]: ideas.md
