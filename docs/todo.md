# To do

What is still open. An item leaves this file when it is done and seen in the
client. Speculative ideas are in [docs/ideas.md].

## Check in the client

Changed or built without a look in the game. Each is one glance.

- **No Sleeping Bag** (2026-12-09): on a character that has carried the Cozy
  Sleeping Bag, put it in the bank: the reminder shows; take it out: it goes.
- **Hardcore ruleset** (2026-12-09, once it is out): a new character on it
  starts on the Hardcore profile (the minimap tooltip says so); a PvE one on
  Standard. `C_GameRules.IsHardcoreActive` has only been seen saying false.
- **Troll - Berserking** (2026-12-08): on a troll, after using Berserking, the
  icon shows in CDs with its cooldown counting down. It tracks spell 20554 (the
  mana version); a warrior's or rogue's Berserking has its own id but the same
  name, which the cooldown trigger goes by.
- **The rest of the settings window** (2026-12-08; the sections, a reminder
  following its numbers, the Profile tab and the library aura were seen working
  2026-12-09): a quip box keeps an edit; the flask, oil and imbue choices serve
  both the reminder and the buff; `make config` shows what you set.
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
- **Gem and potion buttons in a fight:** use a mana gem, conjure another, start
  a fight inside the two minutes, and press the gem when its icon comes back in
  colour.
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
- **Find Minerals** shows by "spell known": for a miner without the tracking
  buff, and for nobody else.
- **Find Herbs** likewise for a herbalist (not played): with Find Minerals on it
  stays hidden, and both show while neither tracking is on. Its icon (file id
  133939) is the one Find Herbs shows.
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
- **Cannibalize at half health** (2026-12-12): the icon should light fully at
  50% health or less and at 60% mana or less, in and out of combat, and be dim
  when both are above. If health does not light it, read the `curve-glow` line
  in the TrapAuras chat window (debug build) and see "Cannibalize" in
  [docs/architecture.md].

## To build

- **Buffs icons cover the error text** (2026-12-09, seen in play): the Buffs row
  sits where the game shows its red error messages (UIErrorsFrame, near the top
  centre), so a message such as the regen macro's "No drink in your bags" can
  land on top of the icons. Move the Buffs row, or move or offset the error
  frame (`UIErrorsFrame` is the game's; check it can be moved from aura code
  without taint).
- **Sleeping Bag reminder only once the quest is open** (2026-12-09): today
  General - No Sleeping Bag counts any character that has carried the bag. It
  should also need the quest chain that gives it to be open to the character
  (its level, say) or done, so a level 1 is never reminded. Needs the quest's id
  and level.
- **Tune the shipped profiles** (2026-12-08): what Standard, Hardcore, Roleplay
  and Farming are for is defined (2026-12-12, "Profiles" in [docs/settings.md]);
  tune their defaults to it. Today's values are a first guess (`PROFILES` in
  `lib/setting-list.lua`).

- **Auras around decursing** (2026-12-07): today Decursive does it. Ideas: an
  icon when you or a party member has a curse you can remove, with a click that
  casts Remove Lesser Curse on them, and a mouseover-first macro for it.
- **The global cooldown and wand shots count as cooldowns** (2026-12-12, seen in
  play): in the native Cooldown Progress (Spell) triggers ForeverAuras finds the
  global cooldown through spell 61304, which WoW Forever lacks, and ignores a
  wand's `Shoot` lockout only on classic. So while wanding every CDs icon shows
  and the Combat spell icons blink out with each shot (see "The global cooldown"
  in [docs/architecture.md]). Turning on Remaining Time on those triggers threw
  in combat, so it is out. Ideas, none verified, none comparing secret numbers:
  - A custom trigger that reads `C_Spell.GetSpellCooldown`'s `isOnGCD` or
    `activeCategory` (nil for a global cooldown or a shot, as other addons for
    this client report) out of combat only, and leaves the native trigger's
    state alone in combat.
  - ForeverAuras' own "ignore global cooldown" option, if the client finds spell
    61304 (it reads nil there).
  - Report it to ForeverAuras (core is not ours to patch).

## To decide

- **Flask icon** shows anywhere out of town when you carry a flask. Limit it to
  dungeons and raids?
- **English only.** Eleven click macros and six buff checks use English names,
  and so does Cannibalize's list of damage-over-time effects; nothing tells a
  player so. Converting the item macros to ids is the easy half.

[docs/architecture.md]: architecture.md
[docs/settings.md]: settings.md
[docs/ideas.md]: ideas.md
