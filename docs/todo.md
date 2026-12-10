# To do

What is still open. An item leaves this file when it is done and seen in the
client. Speculative ideas are in [docs/ideas.md].

## Check in the client

Changed or built without a look in the game. Each is one glance.

- **Evocation at 40%** (2026-12-09): the Evocation button stays dim above 40%
  mana and lights at 40% and below. The line is fixed; one per character, from
  the regeneration and the maximum mana, is in [docs/ideas.md].
- **No Sleeping Bag** (2026-12-09): on a character that has carried the Cozy
  Sleeping Bag, put it in the bank: the reminder shows; take it out: it goes.
- **Hardcore ruleset** (2026-12-09, once it is out): a new character on it
  starts on the Hardcore profile (the minimap tooltip says so); a PvE one on
  Questing. `C_GameRules.IsHardcoreActive` has only been seen saying false.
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
- **Gem and potion buttons after a cooldown:** use a mana gem, conjure another,
  start a fight inside the two minutes, and press the gem when its icon returns.
- **Combat buttons at combat start:** start a fight above 40% mana, drop below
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
- **Tune the shipped profiles** (2026-12-08): define what each of Questing,
  Hardcore, Dungeoning, Raiding, Roleplay and Farming is for, and tune their
  defaults to it. Today's values are a first guess (see "The pack ships six
  profiles" in [docs/settings.md] and `PROFILES` in `lib/setting-list.lua`).

- **Auras around decursing** (2026-12-07): today Decursive does it. Ideas: an
  icon when you or a party member has a curse you can remove, with a click that
  casts Remove Lesser Curse on them, and a mouseover-first macro for it.
- **The global cooldown hides icons** (2026-12-07, seen in play): while the GCD
  runs, many icons disappear when they should stay and show the GCD swipe.
  Mostly seen while wanding, where the icons blink out with every shot. Likely
  cause, from the pinned ForeverAuras source (2026-12-09): its TOC says
  `X-Flavor: Mainline`, so it finds the GCD through spell 61304 (retail's GCD
  marker spell) rather than 29515 (classic's), and only on classic does it
  ignore the cooldown a wand `Shoot` puts on spells (`GenericTrigger.lua`,
  `CheckGCD` and the spell cooldown filter). If WoW Forever has no spell 61304,
  every GCD and every wand shot reads as a real cooldown, in the native Cooldown
  Progress triggers (CDs, and the Combat and Buffs icons shown "on ready"). One
  line in the client tells (cast a spell, then run it within a second):

  ```
  /run for _,id in ipairs({61304,29515,5019}) do local c=C_Spell.GetSpellCooldown(id) print(id, c and c.duration) end
  ```

  If 61304 prints nil or 0 while 29515 prints 1.5: report it to ForeverAuras
  (core is not ours to patch). Meanwhile the CDs triggers could require more
  than a few seconds remaining, and the "on ready" icons could show always and
  dim through a condition instead.

## To decide

- **Where `General - Use Bandage` goes.** The Combat bar icon for the best
  bandage exists but never loads until it has a spot on the bar.
- **Elixir and oil defaults by class.** The six elixir and scroll reminders
  default to lines that suit a caster, and Weapon Oils is on for everyone. A
  proposal waits on the branch `class-defaults`: a warrior's own stat
  (strength), a rogue's or hunter's (agility), health regeneration instead of
  mana for the two without mana, and the oil reminder off for warriors, rogues
  and hunters.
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
