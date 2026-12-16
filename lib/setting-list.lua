-- Every setting of the pack, by a name that says what it is (not which aura uses it). The settings
-- window lists them, `settings.get` answers them, and `make install` checks config.local.lua against
-- them. See docs/settings.md.
--
-- An entry:
--   key      where the value lives, dotted: "trinkets.preference" is trinkets = { preference = ... }
--   section  the window's section it is listed under; group, the heading it is listed under there
--   name     its label; desc, what it does (the window shows it when the label is hovered)
--   type     "toggle"; "number" (from `min` to `max`); "text" (`lines` for one entry per line);
--            "choice" (one name: from the fixed `values`, or from `choices()`, "" for none); "list"
--            (up to `size` names from `choices()`); "choices" (any of the names of `choices()`)
--   choices  a function that reads the game when the window opens and returns the names to pick from
--   default  a function of the character (`who`: class, race, level, faction, professions, the last
--            a table of profession name -> skill rank) that returns the value, and optionally why.
--            It only reads `who`, so it answers the same in a test as in the game.
--   auras    the auras that read it with aura-settings.config(aura_env.id), under `leaf`: the name their
--            code knows it by (a choice from `values` reads as its number in the list there).
return {
    name = "setting-list",
    dependencies = { "skills" },
    -- The list is plain values and functions (make install reads it on the host, with no require);
    -- only `who` reads the game, through skills, when the settings ask.
    init = function(require)
        local function none()
            return {}
        end

        local function empty()
            return ""
        end

        -- Names in order, each once.
        local function sorted(add)
            local names, seen = {}, {}

            add(function(name)
                if name and name ~= "" and not seen[name] then
                    seen[name] = true
                    names[#names + 1] = name
                end
            end)
            table.sort(names)

            return names
        end

        -- The pets you own, by the name you gave them, else their kind's.
        local function pets()
            return sorted(function(keep)
                local journal = C_PetJournal

                for i = 1, journal and journal.GetNumPets and journal.GetNumPets() or 0 do
                    local _, _, owned, custom, _, _, _, species = journal.GetPetInfoByIndex(i)

                    if owned then
                        keep(custom or species)
                    end
                end
            end)
        end

        -- The mounts you have collected.
        local function mounts()
            return sorted(function(keep)
                for _, id in ipairs(C_MountJournal and C_MountJournal.GetMountIDs() or {}) do
                    local name, _, _, _, _, _, _, _, _, _, collected = C_MountJournal.GetMountInfoByID(id)

                    if collected then
                        keep(name)
                    end
                end
            end)
        end

        -- The trinkets you wear and carry.
        local function trinkets()
            return sorted(function(keep)
                local function add(id)
                    if id and select(4, C_Item.GetItemInfoInstant(id)) == "INVTYPE_TRINKET" then
                        keep(C_Item.GetItemNameByID(id))
                    end
                end

                add(GetInventoryItemID("player", 13))
                add(GetInventoryItemID("player", 14))

                for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or 4 do
                    for slot = 1, C_Container.GetContainerNumSlots(bag) do
                        local info = C_Container.GetContainerItemInfo(bag, slot)

                        add(info and info.itemID)
                    end
                end
            end)
        end

        local function const(value)
            return function()
                return value
            end
        end

        -- The profiles the pack ships. They set nothing themselves: a default sees the active one as
        -- `who.profile` and may answer for it (see `by`), so a player's own values in a profile
        -- still win, and a profile with nothing of its own is the plain defaults.
        -- The first, Standard, is the plain defaults, and the profile of a character that has not
        -- picked one (off the Hardcore ruleset).
        --   Standard: a balance between what consumables cost, bag space and progression.
        --   Hardcore: survival first (the default on the Hardcore ruleset).
        --   Farming: what costs least and takes least bag space out of town.
        --   Roleplay: nothing that would get in the way of roleplay.
        local PROFILES = { "Standard", "Hardcore", "Farming", "Roleplay" }
        -- Profiles the pack shipped once, and the one that took their place, in the order they are
        -- moved: settings.attach moves a character's choice of one, and what was set in it, there.
        local RENAMED = { { "Questing", "Standard" }, { "Dungeoning", "Standard" }, { "Raiding", "Standard" } }

        -- `base`, unless `by[profile][field]` says otherwise for the active profile.
        local function by(base, profiles, field)
            if not profiles then
                return base
            end

            return function(who)
                local mine = who.profile and profiles[who.profile]

                if mine and mine[field] ~= nil then
                    return mine[field], "the " .. who.profile .. " profile's default"
                end

                return base(who)
            end
        end

        -- What the shipped profiles change on a stock reminder, by kind of reminder (`d.profiles`
        -- in `reminder` below). A field is one of the reminder's settings (`enabled`, `rate`,
        -- `urgent`, `supply`: the out-of-town and in-town minimums).
        -- The rule (the user, 2026-12-10): no profile has an in-town minimum above 4 hours of play,
        -- since anyone is back in a town within that time to restock. A profile changes how early a
        -- reminder shows, how fast something is used, or whether it reminds at all; never a deeper
        -- in-town minimum.
        --   Hardcore: a death is for good, so what keeps you alive shows sooner (the out-of-town
        --     minimum is 2 hours' worth), with the same in-town minimum.
        --   Roleplay and Farming: no flasks, elixirs or emergency potions.
        local LIFE = { Hardcore = { urgent = 2 } }
        local DRINK = { Hardcore = { urgent = 2 } }
        local EMERGENCY = { Hardcore = { urgent = 2 }, Roleplay = { enabled = false }, Farming = { enabled = false } }
        local BUFF = { Roleplay = { enabled = false }, Farming = { enabled = false } }
        -- Roleplay: none of the bars (items, buffs, combat, cooldowns, trinkets), and no chat line
        -- on leaving town or at a dungeon door; the rest is untouched.
        local QUIET = { Roleplay = { show = false, say = false } }
        local CAMP = { Farming = { enabled = false } }
        -- Farming: none of the buffs a fight would want (elixirs, scrolls, buff food, oils, imbues,
        -- a camp, a familiar), neither offered nor reminded of.
        local FARM = { Farming = { offer = false, enabled = false } }
        -- Hardcore: no grace on any reminder, so the next tier is asked for as soon as it opens (a
        -- better potion or bandage the moment you can use it).
        local GRACE = { Hardcore = { grace = 0 } }

        local TIERS = {
            "Best I can use",
            "One tier lower",
            "Two tiers lower",
            "Three tiers lower",
            "Lowest",
        }

        -- One per profession, each with its camp items in the order its skill opens them (the order
        -- of craft-tiers' camp, a test holds them so).
        local CAMPS = {
            "Alchemy: Mana Well, Fermenter, Alchemy Laboratory",
            "Blacksmithing: Sharpening Wheel, Anvil, Master Forge",
            "Cooking: Cookie's Feast, Iron Oven",
            "Enchanting: Enchanted Lute, Arcane Salvager, Arcane Forge",
            "Engineering: Reagent Bot, Repair Bot, Anarchist's Workbench",
            "First Aid: First Aid Kit, Toxin Study, Plague Doctor's Laboratory",
            "Fishing: Fish Bowl, Fishing Rack, Fishing Hut",
            "Herbalism: Incense Candle, Greenhouse, Seed Hybridizer",
            "Leatherworking: Camp Tent, Tanning Rack, Sewing Machine",
            "Mining: Lodestone, Rock Garden, Molten Foundry",
            "Skinning: Camp Chair, Field Guide, Trapper's Workbench",
            "Tailoring: Faction Banner, Spinning Wheel, Loom",
        }

        local FLASKS = {
            "None",
            "Flask of Supreme Power (spell damage)",
            "Flask of Distilled Wisdom (mana)",
            "Flask of the Titans (health)",
            "Flask of Chromatic Resistance",
            "Flask of Natural Accuracy",
            "Flask of Natural Aggression",
            "Flask of Natural Precision",
            "Flask of Natural Swiftness",
        }

        local STATS = {
            "Stamina",
            "Intellect",
            "Spirit",
            "Spell Damage",
            "Healing Power",
            "Strength",
            "Agility",
            "Attack Power",
            "Critical Strike",
            "Armor",
            "Fishing Skill",
        }

        local LINES = {
            "None",
            "Elixir: spell power (Arcane)",
            "Elixir: fire power",
            "Elixir: frost power",
            "Elixir: shadow power",
            "Elixir: holy power",
            "Elixir: nature power",
            "Elixir: healing power (Cleric's)",
            "Elixir: intellect (not with Scroll of Intellect or Arcane Intellect)",
            "Elixir: spirit (not with Scroll of Spirit)",
            "Elixir: mana regeneration (Mageblood)",
            "Elixir: health (Fortitude)",
            "Elixir: armor (Defense; not with Scroll of Protection)",
            "Elixir: health regeneration (Troll's Blood)",
            "Elixir: agility (not with Scroll of Agility)",
            "Elixir: strength (not with Scroll of Strength)",
            "Scroll of Intellect (not with intellect elixirs or Arcane Intellect)",
            "Scroll of Stamina",
            "Scroll of Spirit (not with spirit elixirs)",
            "Scroll of Protection (armor; not with Defense elixirs)",
            "Scroll of Agility (not with agility elixirs)",
            "Scroll of Strength (not with strength elixirs)",
        }

        local OILS = {
            "Wizard Oil (spell damage)",
            "Mana Oil (mana regen)",
            "Blessed Wizard Oil (vs undead)",
        }

        local POISONS = {
            "Instant Poison (damage)",
            "Deadly Poison (damage over time)",
            "Crippling Poison (slows)",
            "Mind-numbing Poison (slows casting)",
            "Wound Poison (less healing)",
        }

        local ARMORS = {
            "Frost/Ice Armor: +armor, slows attackers (Frost 1, Ice 30)",
            "Mage Armor: +magic resist, regen while casting (level 34)",
            "Molten Armor: fire damage when hit, +spell crit (from a rune)",
        }

        local IMBUES = {
            "Fire dmg (staff): Lesser Flame 5, Flame 25, Greater Flame 46",
            "Frost dmg (staff): Frost 16, Greater Frost 46",
            "Fire resistance (staff): Baleflame 16",
            "Frost resistance (staff): Balefrost 25",
            "Spell hit (staff): Accuracy 25",
            "Spell crit (staff): Precision 46",
            "Arcane Missiles (staff): Striking 16",
            "Wand speed (staff): Quickening 25",
            "Spellbreak (staff): Spellbreak 46",
            "Chill and freeze (dagger): Chillknife 5, Iceknife 16",
            "Mana restore (dagger): Manablade 25",
            "Fire Blast reset (sword): Spark 16",
        }

        -- The class buffs with a choice of which, in the order of class-buffs (a test holds them
        -- the same), each with the level it is learned at, or "talent".
        local ASPECTS = {
            "Aspect of the Hawk: ranged attack power (level 10)",
            "Aspect of the Monkey: dodge (level 4)",
            "Aspect of the Cheetah: run speed, dazed when hit (level 20)",
            "Aspect of the Pack: run speed for the party (level 40)",
            "Aspect of the Beast: hard to track (level 30)",
            "Aspect of the Wild: nature resistance (level 46)",
        }

        local BLESSINGS = {
            "Blessing of Might: attack power (level 4)",
            "Blessing of Wisdom: mana regeneration (level 14)",
            "Blessing of Kings: every stat (talent)",
            "Blessing of Sanctuary: less damage taken (talent)",
            "Blessing of Light: more healing taken (level 40)",
            "Blessing of Salvation: less threat (level 26)",
        }

        local PALADIN_AURAS = {
            "Devotion Aura: armor (level 1)",
            "Retribution Aura: holy damage to attackers (level 16)",
            "Concentration Aura: casting not pushed back (level 22)",
            "Sanctity Aura: holy damage (talent)",
            "Shadow Resistance Aura: shadow resistance (level 28)",
            "Frost Resistance Aura: frost resistance (level 32)",
            "Fire Resistance Aura: fire resistance (level 36)",
        }

        local WEAPON_IMBUES = {
            "Rockbiter Weapon: attack power, threat (level 1)",
            "Flametongue Weapon: fire damage on hits (level 10)",
            "Frostbrand Weapon: frost damage and slow on hits (level 20)",
            "Windfury Weapon: chance of extra attacks (level 30)",
        }

        -- The first of `values` once you reach its level, else the second.
        local function fromLevel(values, level)
            return function(who)
                if (who.level or 60) >= level then
                    return values[1], "from level " .. level
                end

                return values[2], "before level " .. level
            end
        end

        local FOCUS = {
            "Longest stun",
            "Most damage",
            "Largest blast radius",
        }

        local ALSO = {
            "Water",
            "Food",
            "Food, then water",
            "Nothing",
            "Water, then food",
        }

        local BOMB_QUIPS = [[
Fire in the hole!
Bombs away!
Take cover!
Incoming!
Everybody down!
Heads up!
Clear the blast radius!
Throwing %s, take cover!
%s incoming!
Cover your ears!]]

        local DUMMY_QUIPS = [[
Hit this instead of me, please.
%s has volunteered as tribute.
Look, a distraction!
Made him myself. He has my eyes.
Everyone loves %s. Mobs especially.
Professional decoy, amateur conversationalist.]]

        local CANNIBALIZE_QUIPS = [[
Om nom nom.
Delicious flesh.
Mmm, still warm.
Don't mind me, just having a snack.
Waste not, want not.
You gonna finish that?
Needs salt.
The Forsaken don't do leftovers.
Brains are overrated anyway.
Fresh off the bone.
One corpse a day keeps the healer away.
This one's a bit gamey.
The Dark Lady would want me to eat well.
Mind if I take a bite? You weren't using it.
Nothing like a light snack between murders.
It's not cannibalism if I'm technically dead.
Chew with my mouth closed? I don't have lips.
Five second rule applies to corpses, right?
Second breakfast is served.
Free range, organic, locally sourced.
Bone appetit.
Tastes like chicken.]]

        local COMPREHEND_QUIPS = [[
I know some of these words.
Ah yes, %s. I comprehend every part of this and am not just staring at it.
Please hold while I read the terms and conditions of %s.
If I understand this scroll correctly, I understand nothing.
This scroll says 'do not read aloud'. Oops.
%s, now with 20 percent fewer words I recognise.
Just skimming %s. I'm sure there's no fine print.
Let me check this against my notes. Which I do not have.
Page one is the table of contents. This is going well.
I studied for this exam by not studying. Behold: %s.
%s is some arcane shit!
Aha! Words! I know some of those!
This handwriting is worse than a gnome's.
Reading is fundamental. Comprehending is optional.
Is it supposed to glow like that? Anyway, %s.
Seven pages of footnotes. Naturally.
I'm not sure I'm allowed to comprehend this much.
Is %s on the exam? It's always on the exam.
Chapter one of %s: abandon all hope of understanding.
I can't decipher this, I'll just give it to Claude.
This scrollslop was written by a clanker. I can tell.
Gotta scrollmax.
[Updog] %s? What's %s?]]

        -- The camp items a character is given by default: the best its professions can put down.
        -- Best by what they give, in this order: every stat; staying alive (stamina, armor); the
        -- character's own kind of stat (intellect, spirit and mana for a class that casts, strength
        -- and melee attack power for one that fights in melee, both for the hybrids); crit; rested XP;
        -- a crafting station or vendor; and last a kind of stat it does not use (melee attack power
        -- for a mage or a hunter, intellect for a warrior). Within one kind, the higher skill (it
        -- gives more). A profession counts from the skill its first camp item needs.
        local campKinds = {
            Fishing = { "all", 20 }, ["First Aid"] = { "alive", 20 }, Enchanting = { "alive", 20 },
            Cooking = { "alive", 140 }, Alchemy = { "caster", 20 }, Herbalism = { "caster", 20 },
            Tailoring = { "caster", 20 }, Blacksmithing = { "melee", 20 }, Mining = { "melee", 20 },
            Skinning = { "crit", 20 }, Leatherworking = { "rested", 20 }, Engineering = { "station", 20 },
        }
        local casters = { MAGE = true, PRIEST = true, WARLOCK = true, HUNTER = true, PALADIN = true, SHAMAN = true, DRUID = true }
        local melee = { WARRIOR = true, ROGUE = true, PALADIN = true, SHAMAN = true, DRUID = true }

        -- The camp choices in that order: first the professions you can put something down with,
        -- best first, then the rest as listed. (Without globals: a default runs in an empty
        -- environment in the tests.)
        local function campOrder(who)
            local order = { all = 1, alive = 2, crit = 4, rested = 5, station = 6,
                            caster = casters[who.class] and 3 or 7, melee = melee[who.class] and 3 or 7 }
            local usable, rest = {}, {}

            local function better(a, b)
                return a.order < b.order or (a.order == b.order and a.rank > b.rank)
            end

            for i = 1, #CAMPS do
                local label = CAMPS[i]
                local skill = label:match("^(.-):")
                local have = (who.professions or {})[skill]

                if have and have >= campKinds[skill][2] then
                    local c = { label = label, order = order[campKinds[skill][1]], rank = have }
                    local at = #usable + 1

                    while at > 1 and better(c, usable[at - 1]) do
                        usable[at] = usable[at - 1]
                        at = at - 1
                    end

                    usable[at] = c
                else
                    rest[#rest + 1] = label
                end
            end

            local out = {}

            for i = 1, #usable do
                out[i] = usable[i].label
            end

            for i = 1, #rest do
                out[#out + 1] = rest[i]
            end

            return out, #usable
        end

        local function bestCamp(who)
            local order, usable = campOrder(who)

            if usable == 0 then
                return CAMPS[7], "no camp item from your professions"
            end

            return order[1], "the best your " .. order[1]:match("^(.-):") .. " makes"
        end

        -- On by default only for a character that knows `skill` (a profession's reminders).
        -- What is bought (potions, buff food, elixirs, scrolls, flasks, oil) only from level 10: before
        -- that a character can neither afford it nor reach a town that sells it (seen in the client: a
        -- level 1 was asked for buff food and potions). `fn`, if given, decides from then on.
        local function bought(fn)
            return function(who)
                if (who.level or 60) < 10 then
                    return false, "from level 10, when you can buy them"
                end

                if fn then
                    return fn(who)
                end

                return true
            end
        end

        -- Water and mana potions only for a class with mana (seen in the client: a rogue was asked
        -- to stock Refreshing Spring Water).
        local function mana(who)
            if casters[who.class] then
                return true, "your class uses mana"
            end

            return false, "your class has no mana"
        end

        local function knows(skill)
            return function(who)
                local rank = who.professions[skill]

                if rank and rank > 0 then
                    return true, "you know " .. skill
                end

                return false, "you do not know " .. skill
            end
        end

        local list = { notes = {} }

        -- A race's name ("Night Elf") as the game's token for it (UnitRace's second value,
        -- "NightElf"), and back: Undead is Scourge, the rest are their names without spaces.
        function list.raceToken(name)
            return name == "Undead" and "Scourge" or (name:gsub(" ", ""))
        end

        function list.raceName(token)
            return token == "Scourge" and "Undead" or token == "NightElf" and "Night Elf" or token
        end

        local function add(entry)
            list[#list + 1] = entry
        end

        -- A stock reminder's settings, under `prefix`: how many you use in an hour of play, the
        -- out-of-town minimum, the in-town minimum and the maximum, and where the reminder has them, the grace of lower tiers, counting
        -- every lower tier, which tier to stock, and when a conjured rank is worth casting. `d` holds the
        -- defaults (`graceMax`, the largest grace).
        -- The reminders that keep a stock, for "In-town minimum, times" (added after them all).
        local stocked = {}

        local function reminder(section, group, prefix, aura, d)
            local auras = { aura }

            -- `note`: a word on when the reminder matters, shown under its heading in the window.
            if d.note then
                list.notes[group] = d.note
            end

            add({ key = prefix .. ".enabled", leaf = "enabled", auras = auras, section = section, group = group,
                  name = "Enabled", type = "toggle", default = by(d.enabled or const(true), d.profiles, "enabled"),
                  desc = "Off: this reminder never shows, and adds nothing to the shopping, mail and bank lists." })

            -- "Tier to stock": by the item's strength, or for a mage's conjured food, water or gem
            -- (`ranks`) by the rank of the spell, worst to best of those you know.
            local function tier()
                add({ key = prefix .. ".tier", leaf = "tier", auras = auras, section = section, group = group,
                      name = "Tier to stock", type = "choice", values = TIERS, default = const(TIERS[d.tier]),
                      desc = d.ranks and "Which rank to conjure and keep. The best is the rank \"Switch rank at\" picks (the gem: the best you know); a lower one is a rank you know below it. Anything better that you carry still counts."
                          or "Which strength to keep in stock. The best you can use costs the most; a tier or two lower is usually most of the bonus for far less. Anything better that you carry still counts, and the buff icons always use the best you have." })
            end

            -- A reminder whose numbers are fixed (one mining pick) has only that, and its tiers.
            if d.only then
                if d.tier then
                    tier()
                end

                return
            end

            stocked[#stocked + 1] = aura

            add({ key = prefix .. ".rate", leaf = "rate", auras = auras, section = section, group = group,
                  name = "Uses per hour", type = "number", min = 0.5, max = 1000, default = by(const(d.rate), d.profiles, "rate"),
                  desc = "How many you use in an hour of play. The minimums and the maximum are counted in hours of this." })
            -- Each threshold has its hours and, beside it, a number of items (`Quantity`). Unset (-1) the
            -- quantity is computed from the hours; set, it is used and the hours are not (see
            -- stock.read). The window shows the computed one and keeps the pair either/or.
            add({ key = prefix .. ".urgent", leaf = "urgent", auras = auras, section = section, group = group,
                  name = "Out-of-town minimum (hours)", type = "number", min = -1, max = 24, default = by(const(d.urgent), d.profiles, "urgent"),
                  pair = prefix .. ".urgentQuantity",
                  desc = "Out of town, show the icon when you have less than this many hours of supply. 0: only when you have none; -1: never. Setting the number of items below instead leaves these hours unused." })
            add({ key = prefix .. ".urgentQuantity", leaf = "urgentQuantity", auras = auras, section = section, group = group,
                  name = "Out-of-town minimum (items)", type = "number", min = -1, max = 100000, default = const(-1),
                  pair = prefix .. ".urgent", hours = prefix .. ".urgent",
                  desc = "Out of town, show the icon when you have fewer than this many. 0: never. Unset (-1) it is worked out from the hours above (shown dimmed); set, the hours are not used, and setting the hours unsets this." })
            add({ key = prefix .. ".supply", leaf = "supply", auras = auras, section = section, group = group,
                  name = "In-town minimum (hours)", type = "number", min = -1, max = 100, default = by(const(d.supply), d.profiles, "supply"),
                  pair = prefix .. ".supplyQuantity",
                  desc = "In town (resting, or at a mailbox, vendor, auction house or bank), show the icon when you have less than this many hours of supply. 0: only when you have none; -1: never. Setting the number of items below instead leaves these hours unused." })
            add({ key = prefix .. ".supplyQuantity", leaf = "supplyQuantity", auras = auras, section = section, group = group,
                  name = "In-town minimum (items)", type = "number", min = -1, max = 100000, default = const(-1),
                  pair = prefix .. ".supply", hours = prefix .. ".supply",
                  desc = "In town, show the icon when you have fewer than this many. 0: never. Unset (-1) it is worked out from the hours above, times \"In-town minimum, times\" (shown dimmed); set, the hours are not used and nothing scales it, and setting the hours unsets this." })
            -- Unset (-1) it follows the in-town minimum: the window shows that, dimmed (`follows`).
            add({ key = prefix .. ".maximum", leaf = "maximum", auras = auras, section = section, group = group,
                  name = "Maximum (hours)", type = "number", min = -1, max = 100, default = const(-1), follows = prefix .. ".supply",
                  pair = prefix .. ".maximumQuantity",
                  desc = "Above this many hours of supply, rounded up to whole stacks, the icon turns red in town and the extra goes to the surplus mail. Unset (-1) it follows the in-town minimum, which \"In-town minimum, times\" scales; one set here is not scaled, and never below the in-town minimum. Setting the number of items below instead leaves these hours unused." })
            add({ key = prefix .. ".maximumQuantity", leaf = "maximumQuantity", auras = auras, section = section, group = group,
                  name = "Maximum (items)", type = "number", min = -1, max = 100000, default = const(-1),
                  pair = prefix .. ".maximum", hours = prefix .. ".maximum",
                  desc = "Above this many the icon turns red in town and the extra goes to the surplus mail, not rounded to stacks and never below the in-town minimum. Unset (-1) it is worked out from the hours above (shown dimmed, before rounding to stacks); set, the hours are not used, and setting the hours unsets this." })

            if d.tier then
                tier()
            end

            if d.grace then
                add({ key = prefix .. ".grace", leaf = "grace", auras = auras, section = section, group = group,
                      name = "Grace", type = "number", min = 0, max = d.graceMax or 20, default = by(const(d.grace), GRACE, "grace"),
                      desc = "How long the previous tier still counts after a better one opens: levels for most items, skill points for the crafted ones. It shrinks as you near level 60 or skill 300." })
                add({ key = prefix .. ".allTiers", leaf = "allTiers", auras = auras, section = section, group = group,
                      name = "Always count lower tiers", type = "toggle", default = const(false),
                      desc = "Count every lower tier you can use, however long ago a better one opened. Grace is ignored while this is on." })
            end

            if d.least then
                add({ key = prefix .. ".least", leaf = "least", auras = auras, section = section, group = group,
                      name = "Switch rank at (made per cast)", type = "number", min = 1, max = 20, default = const(d.least),
                      desc = "A rank you have just trained makes only 2 a cast, and 2 more with each level. The rank before it is conjured until a cast of the new one makes at least this many. 1 always conjures the newest." })
            end
        end

        -- The window lists the sections in the order they first appear here, and within a section
        -- the headings (`group`) in the order they first appear.

        -- General
        add({ key = "pet.name", section = "General", group = "Pet", name = "Default pet", type = "choice", choices = pets, default = empty,
              desc = "The pet to summon when you carry no familiar scroll. None: a random pet." })
        add({ key = "pet.familiar", section = "General", group = "Pet", name = "Use familiar scrolls", type = "toggle",
              default = by(const(true), FARM, "offer"), desc = "Off: the Pet icon never offers a familiar scroll (the Rat, Frog or Cat that gives a stat bonus)." })
        add({ key = "pet.plain", section = "General", group = "Pet", name = "Summon pets with no bonus", type = "toggle", default = const(true),
              desc = "Off: with no familiar scroll, no pet is summoned (a pet from your journal gives no stat bonus) and the Pet icon stays hidden." })
        add({ key = "mount.only", section = "General", group = "Mount", name = "Mount", type = "choice", choices = mounts, default = empty,
              desc = "A mount to use whenever it can be used, instead of drawing a random one. None: random." })
        add({ key = "mount.skip", section = "General", group = "Mount", name = "Leave out of the random mount", type = "choices",
              choices = mounts, default = none, desc = "Mounts the random mount never draws." })
        -- The bar macros (bar-macro): one toggle each; off, the update icon removes the macro the pack
        -- made. Those marked false start off, for the cap of 10 (see docs/architecture.md).
        for _, m in ipairs({
            { "regen", "Regen-Trap", "eats and drinks" },
            { "healthPotion", "HealthPot-Trap", "drinks the best healing potion" },
            { "manaPotion", "ManaPot-Trap", "drinks the best mana potion" },
            { "bandage", "Bandage-Trap", "uses the best bandage" },
            { "mount", "Mount-Trap", "mounts and dismounts" },
            { "wand", "Wand-Trap", "keeps the wand shooting" },
            { "conjure", "Conjure-Trap", "conjures water or food (mage)" },
            { "comprehend", "Comprehend-Trap", "reads a comprehend scroll (mage)", false },
            { "mageSpells", "Spell macros", "casts the best rank of each mage spell (25 macros)", false },
            { "cannibalize", "Cannibal-Trap", "casts Cannibalize and eats and drinks (undead)" },
            { "willOfTheForsaken", "WotF-Trap", "casts Will of the Forsaken, even mid-cast (undead)" },
            { "bomb", "Bomb-Trap", "throws the best bomb (engineering)" },
            { "targetDummy", "Dummy-Trap", "puts down the best target dummy (engineering)", false },
        }) do
            add({ key = "macros." .. m[1], section = "General", group = "Macros", name = m[2], type = "toggle", default = const(m[4] ~= false),
                  desc = "The bar macro that " .. m[3] .. ". Off: not made or updated here. Off for every character (the Account tab): the update icon also removes it (only the one the pack made; macros are shared by all your characters)." })
        end

        -- Camping
        add({ key = "camp.item", leaf = "camp", auras = { "General - Camp Item" }, section = "Camping", group = "Camp Item",
              name = "Camp item", type = "choice", values = CAMPS, order = campOrder, default = bestCamp,
              desc = "Which profession's camp items to carry and put down: the best of them your skill can use, like any reminder's tiers. A campfire is put down first when none is nearby, then the item. Camp Items (the stock reminder) follows this choice. Only one camp feature can be down at a time." })
        add({ key = "camp.offer", section = "Camping", group = "Camp Item", name = "Offer a campfire and camp item", type = "toggle",
              default = by(const(true), FARM, "offer"), desc = "Off: the Camp Item icon never offers a campfire kit or a camp item to put down." })
        reminder("Camping", "Camp Item", "stock.campItems", "General - Camp Items", { profiles = CAMP, rate = 1, urgent = 1, supply = 4, grace = 40, graceMax = 100, tier = 1 })
        add({ key = "sleeping.campfire", section = "Camping", group = "Sleeping Bag", name = "Only by a campfire", type = "toggle",
              default = const(false), desc = "On: the Sleeping Bag icon shows only with a campfire nearby." })
        reminder("Camping", "Sleeping Bag", "stock.sleepingBag", "General - No Sleeping Bag", { only = true })
        reminder("Camping", "Campfire Kits", "stock.campfireKits", "General - Campfire Kits", { profiles = CAMP, rate = 2, urgent = 1, supply = 4, grace = 40, graceMax = 100, tier = 2 })
        reminder("Camping", "Flint and Tinder", "stock.flintAndTinder", "General - Flint and Tinder", { only = true })

        -- Regen: eating, drinking and bandages
        reminder("Regen", "Food", "stock.food", "General - Food", { profiles = LIFE, rate = 10, urgent = 1, supply = 4, grace = 6, tier = 1 })
        reminder("Regen", "Water", "stock.water", "General - Water", { enabled = mana, profiles = LIFE, rate = 10, urgent = 1, supply = 4, grace = 6, tier = 1 })
        -- Buff food: Stamina on Hardcore (the ruleset or the profile), where staying alive comes
        -- first, for every class; otherwise the class's own stat (spell damage for a caster).
        local function buffFood(who)
            if who.hardcore or who.profile == "Hardcore" then
                return "Stamina", "Hardcore: stamina keeps you alive"
            end

            if who.class == "WARRIOR" then
                return "Strength", "your class's own stat"
            elseif who.class == "ROGUE" or who.class == "HUNTER" then
                return "Agility", "your class's own stat"
            end

            return "Spell Damage", "your class casts"
        end

        add({ key = "food.stat", leaf = "stat", auras = { "General - Buff Food" }, section = "Regen", group = "Buff Food",
              name = "Buff food stat", type = "choice", values = STATS, default = buffFood,
              desc = "Which stat of buff food to keep stocked (Buff Food) and to eat (Stat Food)." })
        add({ key = "food.offer", section = "Regen", group = "Buff Food", name = "Offer buff food you carry", type = "toggle",
              default = by(const(true), FARM, "offer"), desc = "Off: the Stat Food icon never offers buff food to eat." })
        reminder("Regen", "Buff Food", "stock.buffFood", "General - Buff Food", { enabled = bought(), profiles = FARM, rate = 2, urgent = 1, supply = 4, grace = 6, tier = 1 })
        reminder("Regen", "Bandages", "stock.bandages", "General - Bandages", { profiles = LIFE, rate = 5, urgent = 1, supply = 4, grace = 40, graceMax = 100, tier = 1 })

        -- Potions
        reminder("Potions", "Healing", "stock.healingPotions", "General - Pots", { enabled = bought(), profiles = DRINK, rate = 2, urgent = 1, supply = 4, grace = 6, tier = 1 })
        reminder("Potions", "Mana", "stock.manaPotions", "General - Mana Pots", { enabled = bought(mana), profiles = DRINK, rate = 2, urgent = 1, supply = 4, grace = 6, tier = 1 })
        reminder("Potions", "Free Action", "stock.freeAction", "General - Free Action Potions", { enabled = bought(), profiles = EMERGENCY, rate = 1, urgent = 1, supply = 4 })
        reminder("Potions", "Limited Invulnerability", "stock.invulnerability", "General - Limited Invulnerability Potions", { enabled = bought(), profiles = EMERGENCY, rate = 0.5, urgent = 1, supply = 4 })
        reminder("Potions", "Swiftness", "stock.swiftness", "General - Swiftness Pots", { enabled = bought(), profiles = LIFE, rate = 1, urgent = 1, supply = 4 })
        reminder("Potions", "Swim Speed", "stock.swimSpeed", "General - Swim Speed Pots", { enabled = bought(), rate = 1, urgent = 1, supply = 4 })

        -- Flasks
        add({ key = "flask.kind", leaf = "flask", auras = { "General - Flask", "General - Flasks" }, section = "Flasks", group = "Flask",
              name = "Flask", type = "choice", values = FLASKS, default = const(FLASKS[2]),
              desc = "Which flask the reminder keeps in stock and the buff icon offers when its bonus is not on you. Only one flask can be on you at a time. None turns both off." })
        add({ key = "flask.offer", section = "Flasks", group = "Flask", name = "Offer the flask you carry", type = "toggle",
              default = by(const(true), FARM, "offer"), desc = "Off: the Flask icon never offers a flask to drink." })
        reminder("Flasks", "Flask", "stock.flasks", "General - Flasks", { enabled = bought(), profiles = BUFF, rate = 0.5, urgent = -1, supply = 2, grace = 6 })

        -- Elixirs and scrolls. The defaults are for a class that casts (`d[1]` below); where a line
        -- is no use to a class it gets its own stat instead: strength for a warrior, agility for a
        -- rogue or a hunter, and for the two without mana health regeneration for mana
        -- regeneration (the rest suit anyone: health, armor, stamina).
        local OWN = {
            WARRIOR = { [2] = 16, [11] = 14, [19] = 22 },
            ROGUE = { [2] = 15, [11] = 14, [19] = 21 },
            HUNTER = { [2] = 15 },
        }

        local function line(n)
            return function(who)
                local own = OWN[who.class] and OWN[who.class][n]

                if own then
                    return LINES[own], "your class's own stat"
                end

                return LINES[n]
            end
        end

        add({ key = "elixirs.offer", section = "Elixirs/Scrolls", group = "Buff Icons", name = "Offer elixirs and scrolls you carry", type = "toggle",
              default = by(const(true), FARM, "offer"), desc = "Off: the elixir and scroll icons (Elixir 1-4, Scroll 1-4) never offer one to use. The reminders below are separate." })

        for i, d in ipairs({ { 2, 1, 3 }, { 11, 1, 2 }, { 12, 1, 1 }, { 13, 1, 2 }, { 19, 2, 1 }, { 18, 2, 1 } }) do
            local prefix, group = "stock.elixirs" .. i, "Elixir or Scroll " .. i

            add({ key = prefix .. ".line", leaf = "line", auras = { "General - Elixirs and Scrolls " .. i }, section = "Elixirs/Scrolls", group = group,
                  name = "Elixir or scroll", type = "choice", values = LINES, default = line(d[1]),
                  desc = "Which elixir or scroll this reminder keeps in stock; None turns it off. An elixir and a scroll of the same stat do not stack." })
            reminder("Elixirs/Scrolls", group, prefix, "General - Elixirs and Scrolls " .. i, { enabled = bought(), profiles = BUFF, rate = d[2], urgent = -1, supply = 4, grace = 6, tier = d[3] })
        end

        -- Weapon oil: the choice, then the reminder
        add({ key = "oil.kind", leaf = "oil", auras = { "General - Oil", "General - Weapon Oils" }, section = "Weapon Oil", group = "Weapon Oil",
              name = "Preferred oil", type = "choice", values = OILS, default = const(OILS[1]),
              desc = "Your preferred oil. The Weapon Oils reminder keeps it stocked and the Oil buff offers it first; if you do not carry it, the buff offers any other Wizard or Mana oil, but only on a weapon with no oil." })
        add({ key = "oil.offer", section = "Weapon Oil", group = "Weapon Oil", name = "Offer an oil you carry", type = "toggle",
              default = by(const(true), FARM, "offer"), desc = "Off: the Oil icon never offers an oil to put on." })
        -- Wizard and Mana oils are for a class that casts: the reminder starts off for the rest.
        local function oils(who)
            if who.class == "WARRIOR" or who.class == "ROGUE" or who.class == "HUNTER" then
                return false, "the oils are for a class that casts"
            end

            return true
        end

        reminder("Weapon Oil", "Weapon Oil", "stock.oils", "General - Weapon Oils", { enabled = bought(oils), profiles = FARM, rate = 2, urgent = 1, supply = 4, grace = 6, tier = 1 })

        -- Sharpening stones and weightstones: the weapon in your hands picks the line
        add({ key = "stone.offer", section = "Weapon Stone", group = "Weapon Stone", name = "Offer a stone you carry", type = "toggle",
              default = by(const(true), FARM, "offer"), desc = "Off: the Stone icon never offers a sharpening stone or weightstone to put on." })
        -- A rogue's weapons take poisons and a shaman's imbues, which a stone would replace; the casters
        -- fight with spells: the reminder starts on for a warrior and a paladin.
        local function stones(who)
            if who.class == "WARRIOR" or who.class == "PALADIN" then
                return true
            end

            return false, "the stones are for a warrior or a paladin"
        end

        reminder("Weapon Stone", "Weapon Stone", "stock.stones", "General - Weapon Stones", { enabled = bought(stones), profiles = FARM, rate = 2, urgent = 1, supply = 4, grace = 6, tier = 1 })

        -- Rogue: a poison for each hand, the reminders that keep them stocked
        for _, hand in ipairs({ "Main Hand", "Off Hand" }) do
            local key = hand == "Main Hand" and "mainHand" or "offHand"

            add({ key = "poison." .. key, leaf = "poison", auras = { "Rogue - " .. hand .. " Poison", "Rogue - " .. hand .. " Poisons" },
                  section = "Rogue", group = hand .. " Poison", name = "Poison", type = "choice", values = POISONS, default = const(POISONS[1]),
                  desc = "The poison for your " .. hand:lower() .. " weapon. Its reminder keeps it stocked and its buff icon offers it first; if you do not carry it, the icon offers any other poison you carry." })
            reminder("Rogue", hand .. " Poison", "stock." .. key .. "Poisons", "Rogue - " .. hand .. " Poisons",
                     { profiles = FARM, rate = 3, urgent = 1, supply = 4, grace = 6, tier = 1 })
        end

        add({ key = "poison.offer", leaf = "offer", auras = { "Rogue - Main Hand Poison", "Rogue - Off Hand Poison" }, section = "Rogue",
              group = "Main Hand Poison", name = "Offer a poison you carry", type = "toggle", default = by(const(true), FARM, "offer"),
              desc = "Off: the poison icons never offer a poison to put on." })

        -- Warrior: rage potions, the warrior's own line (they share the potion cooldown)
        reminder("Warrior", "Rage Potions", "stock.ragePotions", "Warrior - Rage Potions", { enabled = bought(), rate = 2, urgent = 1, supply = 4, grace = 6, tier = 1 })

        -- Hunter: arrows or bullets, whichever the ranged weapon shoots
        reminder("Hunter", "Ammo", "stock.ammo", "Hunter - Ammo", { rate = 400, urgent = 0.5, supply = 3, grace = 6, tier = 1 })

        -- Reagents more than one class uses
        reminder("Reagents", "Light Feathers", "stock.lightFeathers", "General - Light Feathers", { rate = 3, urgent = 1, supply = 4 })

        -- Mage
        reminder("Mage", "Conjured Food", "stock.conjuredFood", "Mage - Conjured Food", { rate = 8, urgent = 1, supply = 4, least = 8, tier = 1, ranks = true })
        reminder("Mage", "Conjured Water", "stock.conjuredWater", "Mage - Conjured Water", { rate = 15, urgent = 1, supply = 4, least = 8, tier = 1, ranks = true })
        add({ key = "armor.kind", leaf = "armor", auras = { "Mage - Armor" }, section = "Mage", group = "Armor",
              name = "Armor", type = "choice", values = ARMORS, default = const(ARMORS[1]),
              desc = "Which armor spell to keep up and cast. It casts the highest rank you have learned." })
        add({ key = "imbue.kind", leaf = "imbue", auras = { "Mage - Imbue", "Mage - Imbue Scrolls" }, section = "Mage", group = "Imbue",
              name = "Preferred imbue", type = "choice", values = IMBUES, default = const(IMBUES[2]),
              desc = "Your preferred imbue scroll. The Imbue Scroll reminder keeps it stocked and the Imbue buff offers it first; if you do not carry it, the buff offers any other scroll that suits the weapon in your hands (staff, dagger or sword), but only on a weapon with no imbue." })
        add({ key = "imbue.offer", section = "Mage", group = "Imbue", name = "Offer an imbue you carry", type = "toggle",
              default = by(const(true), FARM, "offer"), desc = "Off: the Imbue icon never offers an imbue scroll to use." })
        reminder("Mage", "Imbue", "stock.imbueScrolls", "Mage - Imbue Scrolls", { profiles = FARM, rate = 1, urgent = 1, supply = 4, grace = 6, tier = 1 })
        reminder("Mage", "Evocation Scrolls", "stock.evocationScrolls", "Mage - Evocation Scrolls", { enabled = bought(), rate = 1, urgent = 1, supply = 4,
                   note = "Only until Conjured Mineral Water (level 40), which restores mana faster: then this reminder stops." })
        reminder("Mage", "Familiar Scrolls", "stock.familiarScrolls", "Mage - Familiar Scrolls", { profiles = FARM, rate = 1, urgent = 1, supply = 4, grace = 6, tier = 1 })
        reminder("Mage", "Portal Runes", "stock.portalRunes", "Mage - Portal Runes", { rate = 1, urgent = 1, supply = 4 })
        reminder("Mage", "Teleport Runes", "stock.teleportRunes", "Mage - Teleport Runes", { rate = 1, urgent = 1, supply = 4 })
        reminder("Mage", "Arcane Powder", "stock.arcanePowder", "Mage - Arcane Powder", { rate = 2, urgent = 1, supply = 4 })
        reminder("Mage", "Mana Gems", "stock.manaGems", "Mage - Mana Gems", { only = true, tier = 1, ranks = true })
        reminder("Mage", "Comprehend Scrolls", "stock.comprehendScrolls", "Mage - Comprehend Scrolls", { only = true })

        -- The other classes' reagents and tools: each reminder loads once the spell that needs it is known.
        reminder("Priest", "Candles", "stock.candles", "Priest - Candles", { rate = 2, urgent = 1, supply = 4 })
        reminder("Rogue", "Flash Powder", "stock.flashPowder", "Rogue - Flash Powder", { rate = 2, urgent = 1, supply = 4 })
        reminder("Rogue", "Blinding Powder", "stock.blindingPowder", "Rogue - Blinding Powder", { rate = 2, urgent = 1, supply = 4 })
        reminder("Rogue", "Thistle Tea", "stock.thistleTea", "Rogue - Thistle Teas", { rate = 1, urgent = 1, supply = 4 })
        reminder("Rogue", "Thieves' Tools", "stock.thievesTools", "Rogue - Thieves' Tools", { only = true })
        reminder("Warlock", "Soul Shards", "stock.soulShards", "Warlock - Soul Shards", { rate = 6, urgent = 1, supply = 4 })
        reminder("Warlock", "Healthstones", "stock.healthstones", "Warlock - Healthstones", { only = true })
        reminder("Warlock", "Infernal Stones", "stock.infernalStones", "Warlock - Infernal Stones", { rate = 1, urgent = 1, supply = 4 })
        reminder("Druid", "Rebirth Seeds", "stock.rebirthSeeds", "Druid - Rebirth Seeds", { rate = 1, urgent = 1, supply = 4 })
        reminder("Druid", "Gift of the Wild Herbs", "stock.giftOfTheWildHerbs", "Druid - Gift of the Wild Herbs", { rate = 2, urgent = 1, supply = 4 })
        reminder("Paladin", "Symbols of Divinity", "stock.symbolsOfDivinity", "Paladin - Symbols of Divinity", { rate = 1, urgent = 1, supply = 4 })
        reminder("Paladin", "Symbols of Kings", "stock.symbolsOfKings", "Paladin - Symbols of Kings", { rate = 4, urgent = 1, supply = 4 })
        reminder("Shaman", "Ankhs", "stock.ankhs", "Shaman - Ankhs", { rate = 1, urgent = 1, supply = 4 })
        reminder("Shaman", "Earth Totem", "stock.earthTotem", "Shaman - Earth Totem", { only = true })
        reminder("Shaman", "Fire Totem", "stock.fireTotem", "Shaman - Fire Totem", { only = true })
        reminder("Shaman", "Water Totem", "stock.waterTotem", "Shaman - Water Totem", { only = true })
        reminder("Shaman", "Air Totem", "stock.airTotem", "Shaman - Air Totem", { only = true })

        -- The class buffs with a choice of which: each casts the highest rank you have learned.
        add({ key = "aspect.kind", leaf = "choice", auras = { "Hunter - Aspect" }, section = "Hunter", group = "Aspect",
              name = "Aspect", type = "choice", values = ASPECTS, default = fromLevel({ ASPECTS[1], ASPECTS[2] }, 10),
              desc = "Which aspect the Aspect icon offers while you have none on." })
        add({ key = "blessing.kind", leaf = "choice", auras = { "Paladin - Blessing" }, section = "Paladin", group = "Blessing",
              name = "Blessing", type = "choice", values = BLESSINGS, default = const(BLESSINGS[1]),
              desc = "Which blessing to keep up on yourself. Another paladin's Greater Blessing of it counts." })
        add({ key = "paladinAura.kind", leaf = "choice", auras = { "Paladin - Aura" }, section = "Paladin", group = "Aura",
              name = "Aura", type = "choice", values = PALADIN_AURAS, default = const(PALADIN_AURAS[1]),
              desc = "Which aura the Aura icon offers while you have none on." })
        -- Off by default: nothing in the pack knows whether a paladin tanks (no game call in a default).
        add({ key = "righteousFury.offer", section = "Paladin", group = "Righteous Fury", name = "Offer Righteous Fury", type = "toggle",
              default = const(false), desc = "On, for a paladin who tanks: the Righteous Fury icon shows while it is off you or running out. Off: it never shows." })
        add({ key = "weaponImbue.kind", leaf = "choice", auras = { "Shaman - Weapon Imbue" }, section = "Shaman", group = "Weapon Imbue",
              name = "Weapon imbue", type = "choice", values = WEAPON_IMBUES, default = fromLevel({ WEAPON_IMBUES[4], WEAPON_IMBUES[1] }, 30),
              desc = "Which imbue the Weapon Imbue icon offers while your main hand has none." })

        -- Undead
        add({ key = "cannibalize.also", leaf = "also", auras = { "Undead - Use Cannibalize" }, section = "Undead", group = "Cannibalize",
              name = "Also consume", type = "choice", values = ALSO,
              -- water for a class with mana, food for one without (warriors and rogues)
              default = function(who)
                  if who.class == "WARRIOR" or who.class == "ROGUE" then
                      return ALSO[2], "your class has no mana"
                  end

                  return ALSO[1], "your class uses mana"
              end,
              desc = "What a click uses after the Cannibalize cast, in the order named. Conjured water and food are used first, then the strongest you carry." })
        add({ key = "cannibalize.buffFood", leaf = "buffFood", auras = { "Undead - Use Cannibalize" }, section = "Undead", group = "Cannibalize",
              name = "Include buff food", type = "toggle", default = const(false),
              desc = "Off: \"well fed\" buff food is never eaten with Cannibalize. On: it is eaten when you carry no other food." })

        -- Professions
        add({ key = "bombs.focus", leaf = "focus", auras = { "Engineering - Bombs" }, section = "Engineering", group = "Bombs",
              name = "Best bomb is the one with", short = "what makes a bomb best", type = "choice", values = FOCUS, default = const(FOCUS[1]),
              desc = "Which bomb counts as the best one you can make use of: the one that stuns longest, hits hardest, or has the widest blast. Bombs that are worse at that than a lower-skill bomb are not counted." })
        reminder("Engineering", "Bombs", "stock.bombs", "Engineering - Bombs", { enabled = knows("Engineering"), rate = 4, urgent = 1, supply = 4, grace = 40, graceMax = 100, tier = 1 })
        reminder("Engineering", "Target Dummies", "stock.targetDummies", "Engineering - Target Dummies", { enabled = knows("Engineering"), rate = 1, urgent = 1, supply = 4, grace = 40, graceMax = 100, tier = 1 })
        reminder("Mining", "Mining Picks", "stock.miningPicks", "Mining - Mining Picks", { only = true, enabled = knows("Mining") })
        reminder("Skinning", "Skinning Knife", "stock.skinningKnife", "Skinning - Skinning Knife", { only = true, enabled = knows("Skinning") })
        reminder("Blacksmithing", "Blacksmith Hammer", "stock.blacksmithHammer", "Blacksmithing - Blacksmith Hammer", { only = true, enabled = function(who)
            local on, why = knows("Blacksmithing")(who)

            if on then
                return on, why
            end

            return knows("Engineering")(who)
        end })
        reminder("Enchanting", "Runed Rod", "stock.runedRod", "Enchanting - Runed Rod", { only = true, enabled = knows("Enchanting") })
        reminder("Fishing", "Fishing Pole", "stock.fishingPole", "Fishing - Fishing Pole", { only = true, enabled = const(false) })
        -- Lures only show while you carry a fishing pole, so they can start on for everyone with Fishing.
        reminder("Fishing", "Lures", "stock.fishingLures", "Fishing - Lures", { enabled = knows("Fishing"), rate = 3, urgent = 0, supply = 4, grace = 40, graceMax = 100, tier = 1 })
        reminder("Engineering", "Arclight Spanner", "stock.arclightSpanner", "Engineering - Arclight Spanner", { only = true, enabled = knows("Engineering") })
        reminder("Engineering", "Gyromatic Micro-Adjustor", "stock.microAdjustor", "Engineering - Gyromatic Micro-Adjustor", { only = true, enabled = knows("Engineering") })

        -- Bars: each of the pack's rows of icons, shown or not (see aura-settings.shown)
        for _, bar in ipairs({ { "Item Bar", "items", "the item reminders (Items)" }, { "Buff Bar", "buffs", "the buff icons (Buffs)" },
                { "Cooldown Bar", "cds", "the cooldown icons (CDs)" }, { "Combat Bar", "combat", "the combat bar (Combat)" },
                { "Trinket Bar", "trinkets", "the trinkets to click (Trinket Bar) or the trinkets offered beside it" } }) do
            add({ key = "show." .. bar[2], section = bar[1], group = bar[1], name = "Show", type = "toggle",
                  default = by(const(true), QUIET, "show"), desc = "Off: none of " .. bar[3] .. " shows." })
        end

        add({ key = "buffs.early", section = "Buff Bar", group = "Buff Bar", name = "Remind early (% of the buff left)", type = "number",
              min = 0, max = 50, default = const(3),
              desc = "A buff icon also shows when its buff has only this share of its time left, so you can renew it before it drops. 0: only once it is gone." })

        -- Buffs and CDs icons turned off one by one (a right-click on the icon, see tier-menu), the
        -- ones turned off listed first (settings.offerIcons), each shown without the owner its name
        -- starts with. The bar's own section lists the General ones; a class's, a race's or a
        -- profession's are in that one's section, and under the bar's list a link leads to each of
        -- this character's (settings-window draws `footers`).
        --
        -- Every owner with icons on the bar, by the names the icons start with (a test holds it to
        -- the auras in auras/trap/buffs and auras/trap/cds).
        local OWNERS = {
            Buffs = { "Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Mining", "Fishing", "Herbalism" },
            CDs = { "Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior", "Dwarf", "Gnome",
                    "Human", "Night Elf", "Orc", "Tauren", "Troll", "Undead", "Engineering" },
        }

        list.owners = OWNERS

        -- "Night Elf" as part of a key: "nightElf".
        function list.slug(name)
            local slug = name:gsub(" (%a)", function(c) return c:upper() end):gsub("^%a", function(c) return c:lower() end)

            return slug
        end

        local function short(id)
            return id:match("^.- %- (.+)$") or id
        end

        -- Under the group's settings: a line (`text(section)`), then links to sections (`links(who)`,
        -- the ones the window lists), each to its group `target(section)`.
        local function kind(section)
            return section == "Buff Bar" and "Buffs" or "Cooldowns"
        end

        list.footers = { ["Turned Off"] = {
            text = function(section)
                return "Your class's, race's and professions' " .. kind(section):lower() .. " have lists of their own:"
            end,
            target = function(section)
                return kind(section) .. " Turned Off"
            end,
        } }
        list.footers["Turned Off"].links = function(who, section)
            local names = { who.class:sub(1, 1) .. who.class:sub(2):lower(), list.raceName(who.race) }

            for name in pairs(who.professions) do
                names[#names + 1] = name
            end

            -- Only those with a list of their own for this bar.
            local has, out = {}, {}

            for _, owner in ipairs(OWNERS[section == "Buff Bar" and "Buffs" or "CDs"]) do
                has[owner] = true
            end

            for _, name in ipairs(names) do
                if has[name] then
                    out[#out + 1] = name
                end
            end

            return out
        end

        for _, bar in ipairs({ { "Buff Bar", "buffs", "Buffs", "buff" }, { "Cooldown Bar", "cds", "CDs", "cooldown" } }) do
            add({ key = bar[2] .. ".off", section = bar[1], group = "Turned Off", name = "Never show", type = "choices",
                  choices = function()
                      return list.offerIcons and list.offerIcons(bar[3]) or {}
                  end, label = short, default = none,
                  desc = "These " .. bar[4] .. " icons never show. A right-click on one turns it off; untick it here to have it back." })

            for _, owner in ipairs(OWNERS[bar[3]]) do
                add({ key = bar[2] .. ".off." .. list.slug(owner), section = owner, group = (bar[3] == "CDs" and "Cooldowns" or "Buffs") .. " Turned Off",
                      name = "Never show", type = "choices", label = short, default = none,
                      choices = function()
                          return list.offerIcons and list.offerIcons(bar[3], owner) or {}
                      end,
                      desc = "These " .. owner .. " " .. bar[4] .. " icons never show. A right-click on one turns it off; untick it here to have it back." })
            end
        end

        -- The Combat bar: its size, and which action sits in each place (see combat-bar). The
        -- defaults follow the class and race: mana and what restores it across the top, health and
        -- the emergencies below; a place with nothing for the character is left empty.
        -- Each action that can take a place: its name in the dropdown, its aura (combat-bar), and
        -- for a spell its id, the one its aura loads on (a default place leaves it out until known).
        -- Spells of the same name in two classes say whose.
        local COMBAT = {
            { "Health Potion", "General - Use Health Potion" }, { "Mana Potion", "General - Use Mana Potion" },
            { "Free Action Potion", "General - Use Free Action Potion" },
            { "Limited Invulnerability Potion", "General - Use Limited Invulnerability Potion" },
            { "Swiftness Potion", "General - Use Swiftness Potion" },
            { "Healthstone", "General - Use Healthstone" },
            { "Bandage", "General - Use Bandage" }, { "Cannibalize", "Undead - Use Cannibalize", 20577 },
            { "Berserking", "Troll - Use Berserking", 20554 }, { "Rapid Regeneration", "Troll - Use Rapid Regeneration", 1260270 },
            { "Will of the Forsaken", "Undead - Use Will of the Forsaken", 7744 }, { "Blood Fury", "Orc - Use Blood Fury", 20572 },
            { "War Stomp", "Tauren - Use War Stomp", 20549 }, { "Stoneform", "Dwarf - Use Stoneform", 20594 },
            { "Escape Artist", "Gnome - Use Escape Artist", 20589 }, { "Shadowmeld", "Night Elf - Use Shadowmeld", 20580 },
            { "Perception", "Human - Use Perception", 20600 },
            { "Evocation", "Mage - Apply Evocate", 12051 }, { "Evocation Scroll", "Mage - Use Evocation Scroll" },
            { "Mana Gem", "Mage - Use Mana Gem", 759 }, { "Ice Block", "Mage - Use Ice Block", 11958 },
            { "Mana Shield", "Mage - Use Mana Shield", 1463 }, { "Ice Barrier", "Mage - Use Ice Barrier", 11426 },
            { "Blink", "Mage - Use Combat Blink", 1953 }, { "Frost Nova", "Mage - Use Frost Nova", 122 }, { "Counterspell", "Mage - Use Counterspell", 2139 },
            { "Cold Snap", "Mage - Use Cold Snap", 12472 }, { "Arcane Power", "Mage - Use Arcane Power", 12042 }, { "Combustion", "Mage - Use Combustion", 11129 },
            { "Power Word: Shield", "Priest - Use Power Word: Shield", 17 }, { "Desperate Prayer", "Priest - Use Desperate Prayer", 13908 },
            { "Fade", "Priest - Use Fade", 586 }, { "Psychic Scream", "Priest - Use Psychic Scream", 8122 }, { "Inner Focus", "Priest - Use Inner Focus", 14751 },
            { "Power Infusion", "Priest - Use Power Infusion", 10060 }, { "Silence", "Priest - Use Silence", 15487 },
            { "Evasion", "Rogue - Use Evasion", 5277 }, { "Vanish", "Rogue - Use Vanish", 1856 }, { "Sprint", "Rogue - Use Sprint", 2983 },
            { "Blind", "Rogue - Use Blind", 2094 }, { "Gouge", "Rogue - Use Gouge", 1776 },
            { "Kick", "Rogue - Use Kick", 1766 }, { "Kidney Shot", "Rogue - Use Kidney Shot", 408 }, { "Adrenaline Rush", "Rogue - Use Adrenaline Rush", 13750 },
            { "Blade Flurry", "Rogue - Use Blade Flurry", 13877 }, { "Cold Blood", "Rogue - Use Cold Blood", 14177 },
            { "Thistle Tea", "Rogue - Use Thistle Tea" },
            { "Shield Wall", "Warrior - Use Shield Wall", 871 }, { "Last Stand", "Warrior - Use Last Stand", 12975 },
            { "Intimidating Shout", "Warrior - Use Intimidating Shout", 5246 }, { "Retaliation", "Warrior - Use Retaliation", 20230 },
            { "Berserker Rage", "Warrior - Use Berserker Rage", 18499 },
            { "Bloodrage", "Warrior - Use Bloodrage", 2687 }, { "Death Wish", "Warrior - Use Death Wish", 12292 },
            { "Recklessness", "Warrior - Use Recklessness", 1719 }, { "Pummel", "Warrior - Use Pummel", 6552 },
            { "Shield Bash", "Warrior - Use Shield Bash", 72 }, { "Challenging Shout", "Warrior - Use Challenging Shout", 1161 },
            { "Rage Potion", "Warrior - Use Rage Potion" },
            { "Death Coil", "Warlock - Use Death Coil", 6789 }, { "Howl of Terror", "Warlock - Use Howl of Terror", 5484 },
            { "Shadow Ward", "Warlock - Use Shadow Ward", 6229 }, { "Life Tap", "Warlock - Use Life Tap", 1454 },
            { "Fel Domination", "Warlock - Use Fel Domination", 18708 }, { "Amplify Curse", "Warlock - Use Amplify Curse", 18288 },
            { "Feign Death", "Hunter - Use Feign Death", 5384 }, { "Deterrence", "Hunter - Use Deterrence", 19263 },
            { "Disengage", "Hunter - Use Disengage", 781 }, { "Rapid Fire", "Hunter - Use Rapid Fire", 3045 },
            { "Bestial Wrath", "Hunter - Use Bestial Wrath", 19574 }, { "Scatter Shot", "Hunter - Use Scatter Shot", 19503 },
            { "Intimidation", "Hunter - Use Intimidation", 19577 }, { "Freezing Trap", "Hunter - Use Freezing Trap", 1499 },
            { "Barkskin", "Druid - Use Barkskin", 22812 }, { "Frenzied Regeneration", "Druid - Use Frenzied Regeneration", 22842 },
            { "Innervate", "Druid - Use Innervate", 29166 }, { "Nature's Swiftness (Druid)", "Druid - Use Nature's Swiftness", 17116 },
            { "Dash", "Druid - Use Dash", 1850 },
            { "Bash", "Druid - Use Bash", 5211 }, { "Challenging Roar", "Druid - Use Challenging Roar", 5209 }, { "Rebirth", "Druid - Use Rebirth", 20484 },
            { "Nature's Grasp", "Druid - Use Nature's Grasp", 16689 },
            { "Divine Shield", "Paladin - Use Divine Shield", 642 }, { "Lay on Hands", "Paladin - Use Lay on Hands", 633 },
            { "Divine Protection", "Paladin - Use Divine Protection", 498 }, { "Hammer of Justice", "Paladin - Use Hammer of Justice", 853 },
            { "Blessing of Protection", "Paladin - Use Blessing of Protection", 1022 },
            { "Divine Favor", "Paladin - Use Divine Favor", 20216 }, { "Blessing of Freedom", "Paladin - Use Blessing of Freedom", 1044 },
            { "Repentance", "Paladin - Use Repentance", 20066 },
            { "Mana Tide Totem", "Shaman - Use Mana Tide Totem", 16190 }, { "Nature's Swiftness (Shaman)", "Shaman - Use Nature's Swiftness", 16188 },
            { "Stoneclaw Totem", "Shaman - Use Stoneclaw Totem", 5730 }, { "Grounding Totem", "Shaman - Use Grounding Totem", 8177 },
            { "Elemental Mastery", "Shaman - Use Elemental Mastery", 16166 }, { "Earth Shock", "Shaman - Use Earth Shock", 8042 },
        }
        local ACTIONS = { "None" }

        for _, action in ipairs(COMBAT) do
            ACTIONS[#ACTIONS + 1] = action[1]
        end

        -- The default places of a 4 by 2 bar, by class: mana and what restores it, or the class's
        -- own quick answers, across the top; health and the emergencies below. A race takes
        -- its own actions (RACIAL: Cannibalize, Berserking, Blood Fury...) in a place marked "race".
        local PLACES = {
            MAGE = { "Mana Potion", "Evocation", "race", "Mana Gem", "Health Potion", "Bandage", "Ice Block", "Ice Barrier" },
            PRIEST = { "Mana Potion", "Inner Focus", "race", "Fade", "Health Potion", "Power Word: Shield", "Psychic Scream", "Desperate Prayer" },
            ROGUE = { "Adrenaline Rush", "Blade Flurry", "Sprint", "race", "Health Potion", "Evasion", "Vanish", "Blind" },
            WARRIOR = { "Bloodrage", "Death Wish", "Recklessness", "race", "Health Potion", "Shield Wall", "Last Stand", "Bandage" },
            WARLOCK = { "Mana Potion", "Life Tap", "race", "Shadow Ward", "Health Potion", "Death Coil", "Howl of Terror", "Bandage" },
            HUNTER = { "Mana Potion", "Rapid Fire", "race", "Disengage", "Health Potion", "Feign Death", "Deterrence", "Bandage" },
            DRUID = { "Mana Potion", "Innervate", "Nature's Swiftness (Druid)", "Dash", "Health Potion", "Barkskin", "Frenzied Regeneration", "Bandage" },
            PALADIN = { "Mana Potion", "Hammer of Justice", "race", "Blessing of Protection", "Health Potion", "Divine Protection", "Divine Shield", "Lay on Hands" },
            SHAMAN = { "Mana Potion", "Mana Tide Totem", "Nature's Swiftness (Shaman)", "Grounding Totem", "Health Potion", "Stoneclaw Totem", "Bandage", "race" },
        }

        -- The actions in the order a Place list shows them: None and those this character can use
        -- (General ones, its class's, its race's, by the name their aura starts with) in their
        -- usual order, then the rest, dimmed in the window; and how many come first.
        local function combatOrder(who)
            local mine, rest = { "None" }, {}

            for _, action in ipairs(COMBAT) do
                local owner = action[2]:match("^(.-) %- ")
                local race = owner and list.raceToken(owner)
                local usable = owner == "General" or (owner and owner:upper() == who.class) or race == who.race

                local into = usable and mine or rest

                into[#into + 1] = action[1]
            end

            local count = #mine

            for _, name in ipairs(rest) do
                mine[#mine + 1] = name
            end

            return mine, count
        end

        -- Packed: a place left empty (by the class, or a race with no action) goes to the end, so
        -- the bar has no gap (seen in the client: an undead mage's place 7 stood empty).
        -- Each race's actions, the more useful in a fight first.
        local RACIAL = {
            Scourge = { "Cannibalize", "Will of the Forsaken" }, Troll = { "Berserking", "Rapid Regeneration" },
            Orc = { "Blood Fury" }, Tauren = { "War Stomp" }, Dwarf = { "Stoneform" }, Gnome = { "Escape Artist" },
            NightElf = { "Shadowmeld" }, Human = { "Perception" },
        }

        -- The class's two rows of default actions, the race's in the place marked for it and
        -- nothing for "None": the top row (mana and what restores it), the bottom (health and the
        -- emergencies). combat-bar lays them out as rows, the bottom starting the bar's second row.
        -- Before level 20, when Evocation cannot be known yet, its place has the Evocation Scroll
        -- (a mage reads it from level 1); after, until it is trained (combatFallback).
        -- Every class's bottom row ends with its own drink (CARRIED) and the potions for an
        -- emergency, which combat-bar leaves out while none is carried.
        local CARRIED = { ROGUE = "Thistle Tea", WARRIOR = "Rage Potion" }

        function list.combatRows(who)
            local mine, top, bottom = PLACES[who.class] or PLACES.MAGE, {}, {}

            for i = 1, #mine do
                local row = i <= 4 and top or bottom
                local name = mine[i]

                if name == "Evocation" and (who.level or 60) < 20 then
                    name = "Evocation Scroll"
                end

                for _, action in ipairs(name == "race" and (RACIAL[who.race] or {}) or { name }) do
                    if action ~= "None" then
                        row[#row + 1] = action
                    end
                end
            end

            bottom[#bottom + 1] = CARRIED[who.class]
            bottom[#bottom + 1] = "Free Action Potion"
            bottom[#bottom + 1] = "Limited Invulnerability Potion"
            bottom[#bottom + 1] = "Swiftness Potion"

            return top, bottom
        end

        -- The two rows one after the other: what each place shows as its default.
        local function places(who)
            local top, bottom = list.combatRows(who)

            for _, action in ipairs(bottom) do
                top[#top + 1] = action
            end

            return top
        end

        -- The size that fits `n` places: as wide as needed up to 5 across, two rows from 2 places on
        -- and three from 11 (1: 1 by 1, 2: 1 by 2, 3 and 4: 2 by 2, ... 13 to 15: 5 by 3).
        function list.combatSize(n)
            if n <= 1 then
                return 1, 1
            elseif n <= 10 then
                return (n + n % 2) / 2, 2
            elseif n <= 12 then
                return 4, 3
            end

            return 5, 3
        end

        -- Columns and rows are one grid in the window (`grid`: the other setting it sets; that one
        -- is `inGrid` and has no line of its own). Unset, they fit the places in use (combat-bar
        -- counts them; the defaults here count the default places).
        add({ key = "combat.columns", grid = "combat.rows", section = "Combat Bar", group = "Size", name = "Columns × rows", type = "number", min = 1, max = 5,
              default = function(who)
                  return (list.combatSize(#places(who))), "fits the places in use"
              end,
              desc = "How many places the Combat bar has: up to 5 across and 3 down. Not set, it fits the places in use, growing and shrinking with them. Hover the grid to see a size, click to take it; more rows grow the bar downward." })
        add({ key = "combat.rows", inGrid = true, section = "Combat Bar", group = "Size", name = "Rows", type = "number", min = 1, max = 3,
              default = function(who)
                  local _, rows = list.combatSize(#places(who))

                  return rows, "fits the places in use"
              end,
              desc = "How many rows of places (1 to 3). More rows grow the bar downward; the Trinket Bar moves down with it." })
        -- Across and up are one field in the window, a small screen to drag the bars on (`pad`: the
        -- other setting it sets; that one is `inGrid` and has no line of its own).
        add({ key = "combat.x", pad = "combat.y", section = "Combat Bar", group = "Position", name = "Position", type = "number", min = -2000, max = 2000,
              default = const(0),
              desc = "Where the Combat bar, the Trinket Bar and the swap offers are. The field is your screen, small: drag the bars on it, or click anywhere to put their middle there. They move when you let go, out of combat only, like any move." })
        add({ key = "combat.y", inGrid = true, section = "Combat Bar", group = "Position", name = "Up", type = "number", min = -1200, max = 1200,
              default = const(0),
              desc = "Moves them up (or down, below 0), in pixels from where they start, just below your character." })

        -- Every place's action, one list of 15 (None: empty), kept whole: not set, the bar follows
        -- the defaults (combat-bar packs them by what is known); the first change in the window
        -- copies the set the bar shows and changes that place, and from then on the set is the
        -- player's (combat-bar's put). Reset takes it away, back to the defaults.
        add({ key = "combat.places", section = "Combat Bar", group = "Places", name = "Places", type = "list", size = 15, places = "Place",
              choices = function()
                  return ACTIONS
              end, order = combatOrder, default = function(who)
                  local out = places(who)

                  for i = 1, 15 do
                      out[i] = out[i] or "None"
                  end

                  return out, "your class, race and level"
              end,
              desc = "What sits in each place, counting across each row from the top left. Not set, the places follow your class, race and level. Changing one keeps the whole set as it is then, so nothing moves by itself; an action picked leaves the place it had empty. Reset goes back to the defaults. Places past the bar's size are not used." })

        -- Combat actions turned off one by one, the same way, all in one list (the bar is small).
        add({ key = "combat.off", section = "Combat Bar", group = "Actions Turned Off", name = "Never show", type = "choices",
              choices = function()
                  return list.offerIcons and list.offerIcons("Combat") or {}
              end, label = short, default = none,
              desc = "These Combat bar actions never show. A right-click on one turns it off; untick it here to have it back." })

        -- Trinkets
        add({ key = "trinkets.preference", section = "Trinket Bar", group = "Trinkets", name = "Preferred trinkets", type = "list", size = 2,
              choices = trinkets, default = none,
              desc = "Trinkets to wear whenever they are ready, the first before the second; the Swap Trinket row offers them first. Picked from what you wear and carry." })
        add({ key = "trinkets.alwaysLit", section = "Trinket Bar", group = "Trinkets", name = "Always lit trinkets", type = "choices",
              choices = trinkets, default = none,
              desc = "These trinkets light up on the Trinket Bar whenever they are ready, not only when your health is low: ones worth using on cooldown. Picked from what you wear and carry." })

        -- Shenanigans: what the macros say
        add({ key = "quips.gap", leaf = "quipGap", auras = { "Undead - Use Cannibalize", "Engineering - Bomb Macros", "Mage - Comprehend Scrolls" },
              section = "Shenanigans", group = "Quips", name = "Quip every N uses", type = "number", min = 0, max = 10, default = const(3),
              desc = "Say a quip about once every this many uses, by click or by key (it varies a little). 1 is every use; 0 turns quips off." })
        add({ key = "quips.cannibalize", leaf = "cannibalizeLines", auras = { "Undead - Use Cannibalize" }, section = "Shenanigans", group = "Quips",
              name = "Cannibalize quips", type = "text", lines = true, default = const(CANNIBALIZE_QUIPS),
              desc = "What Cannibalize may say, one quip per line (up to 110 characters). Change, delete or add lines; with none it stays quiet." })
        add({ key = "quips.comprehend", leaf = "comprehendLines", auras = { "Mage - Comprehend Scrolls" }, section = "Shenanigans", group = "Quips",
              name = "Comprehend quips", type = "text", lines = true, default = const(COMPREHEND_QUIPS),
              desc = "What Comprehend Scroll may say, one quip per line (up to 110 characters). %s becomes the scroll's name. A line starting with [Name] is for a scroll with that name only, and is always the one said for it. Change, delete or add lines; with none it stays quiet." })
        add({ key = "quips.bombs", leaf = "bombLines", auras = { "Engineering - Bomb Macros" }, section = "Shenanigans", group = "Quips",
              name = "Bomb quips", type = "text", lines = true, default = const(BOMB_QUIPS),
              desc = "What the bomb macro may say, one quip per line (up to 110 characters). %s becomes the bomb's name. Change, delete or add lines; with none it stays quiet." })
        add({ key = "quips.dummies", leaf = "dummyLines", auras = { "Engineering - Bomb Macros" }, section = "Shenanigans", group = "Quips",
              name = "Target dummy quips", type = "text", lines = true, default = const(DUMMY_QUIPS),
              desc = "What the target dummy macro may say, one quip per line (up to 110 characters). %s becomes the dummy's name. Change, delete or add lines; with none it stays quiet." })

        -- Leaving town
        add({ key = "leaving.summary", section = "Fiddly Bits", group = "Leaving Town", name = "Say what is short", type = "toggle",
              default = by(const(true), QUIET, "say"), desc = "On: walking out of town, one chat line lists what you are below the out-of-town minimum of." })

        -- At the dungeon door
        add({ key = "readiness.summary", section = "Fiddly Bits", group = "Dungeon Door", name = "Say what is short", type = "toggle",
              default = by(const(true), QUIET, "say"), desc = "On: entering a dungeon or raid, one chat line says what is below its out-of-town minimum, and whether your Hearthstone is ready." })

        -- Fiddly bits
        add({ key = "temporary.minutes", section = "Fiddly Bits", group = "Profile for a While", name = "Minutes", type = "number",
              min = 0.1, max = 240, default = const(5),
              desc = "How long a profile picked with Ctrl+Shift+click in the minimap button's list stays in use before the one before it comes back." })
        add({ key = "chill.minutes", leaf = "minutes", auras = { "General - Hiding" }, section = "Fiddly Bits", group = "Hiding",
              name = "Minutes", type = "number", min = 0.1, max = 240, default = const(5),
              desc = "How long an icon stays hidden after Ctrl+Shift+click, and how long the whole pack does. Hiding another icon starts the time again." })
        -- Icons hidden until this character reaches a level (tier-menu's "Hide until level..."),
        -- each "<aura id>@<level>"; settings.shown keeps them off, and they go once reached.
        add({ key = "hide.untilLevel", section = "Fiddly Bits", group = "Hidden Until a Level", name = "Hidden", type = "choices",
              choices = function()
                  return list.hiddenUntil and list.hiddenUntil() or {}
              end, label = function(entry)
                  local id, level = entry:match("^(.*)@(%d+)$")

                  return id and (id .. ", until level " .. level) or entry
              end, default = none,
              desc = "These icons stay hidden on this character until it reaches the level named, then come back by themselves. A right-click on an icon hides it this way (Hide until level...); untick one here to have it back now." })

        -- The sections the window lists under a heading after General: the items you carry, those
        -- for one class, race or profession, and last the least important.
        -- Every reminder's in-town minimum at once, read by each as `scale` (see stock.read).
        add({ key = "stock.scale", leaf = "scale", auras = stocked, section = "Stock", group = "Every Reminder",
              name = "In-town minimum, times", type = "number", min = 0.25, max = 4, default = const(1),
              desc = "Scales every reminder's in-town minimum at once, and so a maximum that follows it: 2 keeps twice as much, 0.5 half. Each reminder's own hours stay as set; the out-of-town minimum and a maximum you set do not change." })

        -- A threshold's hours and its number of items are one number said two ways, of which one counts:
        -- setting the hours keeps the items at -1 (unset) in the same layer, so no number of items from
        -- a layer below counts; setting the items (0 or more) drops the hours from the layer (TrapKit's
        -- `with`).
        for _, s in ipairs(list) do
            if s.pair then
                local other = s.pair

                if s.hours then
                    s.with = function(value)
                        if tonumber(value) and tonumber(value) >= 0 then
                            return { { other } }
                        end
                    end
                else
                    s.with = function()
                        return { { other, -1 } }
                    end
                end
            end
        end

        list.profiles = PROFILES
        list.profileNotes = {
            Standard = "Balances cost, bag space, & progress",
            Hardcore = "Optimized for survival",
            Roleplay = "Minimal interface for RP",
            Farming = "Reduce costs while farming",
        }
        list.renamed = RENAMED
        list.combat = COMBAT

        -- The Combat places were once a setting each (combat.place1 to combat.place15), an action
        -- set in one leaving its default place empty. A layer that has any is folded, once, into
        -- the one list combat.places at that layer: this character's defaults with those places
        -- put in (an action they name taken from its default place), and the old ones removed. A
        -- layer that already has the list only loses the old ones. (TrapKit's migrate, at attach.)
        function list.migrate(t, settings)
            local combat = type(t) == "table" and t.combat

            if type(combat) ~= "table" then
                return
            end

            local hand, placed, any = {}, {}, false

            for i = 1, 15 do
                local name = combat["place" .. i]

                if type(name) == "string" then
                    hand[i], placed[name], any = name, true, true
                end

                combat["place" .. i] = nil
            end

            if not any or combat.places ~= nil then
                return
            end

            local default

            for _, s in ipairs(list) do
                if s.key == "combat.places" then
                    default = s.default
                end
            end

            local out = default(settings.who())

            for i = 1, 15 do
                if hand[i] then
                    out[i] = hand[i]
                elseif placed[out[i]] then
                    out[i] = "None"
                end
            end

            combat.places = out
        end
        -- A default place's stand-in while its own action is not known (combat-bar): a mage
        -- without the Ice Barrier talent gets Mana Shield there, and nothing without either; one
        -- from level 20 not yet trained in Evocation keeps the Evocation Scroll there.
        list.combatFallback = { ["Ice Barrier"] = "Mana Shield", Evocation = "Evocation Scroll" }
        -- The character as the defaults see it, beyond TrapKit's class, race, level and faction:
        -- every profession, by its English name (from its skill line, as the entries name them,
        -- whatever the client's language), with its rank; and whether this is the Hardcore
        -- ruleset. GetProfessions answers up to six list positions, some of them nil; all are kept
        -- (seen in the client: written `{ GetProfessions and GetProfessions() }`, only the first one
        -- was, so a miner with Fishing and Engineering was given the Mining camp item). A client
        -- without it has none. C_GameRules seen in the client 2026-12-09: there, and false on a PvE
        -- character; not yet seen true, the ruleset is not out.
        function list.who(w)
            local skills = require("skills")
            local professions, indexes = {}, {}

            if GetProfessions then
                indexes = { GetProfessions() }
            end

            for i = 1, 6 do
                if indexes[i] then
                    local name, _, rank, _, _, _, skill = GetProfessionInfo(indexes[i])

                    name = skills.names[skill] or name

                    if name then
                        professions[name] = rank or 0
                    end
                end
            end

            local rules = _G.C_GameRules

            w.professions = professions
            w.hardcore = rules and rules.IsHardcoreActive and rules.IsHardcoreActive() == true
        end

        -- The defaults change with a profession learned or ranked up (and the level, which TrapKit
        -- compares itself). SKILL_LINES_CHANGED also comes with every weapon skill point in a fight:
        -- only the professions' ranks count.
        list.relearnOn = { "SKILL_LINES_CHANGED" }

        function list.same(before, after)
            for name, rank in pairs(before.professions) do
                if after.professions[name] ~= rank then
                    return false
                end
            end

            for name in pairs(after.professions) do
                if before.professions[name] == nil then
                    return false
                end
            end

            return true
        end

        -- A character that has not picked a profile: Hardcore on the Hardcore ruleset, else Questing.
        function list.firstProfile(who)
            return who.hardcore and "Hardcore" or PROFILES[1]
        end

        -- This character's own class and race come first in their areas; the others follow, so a
        -- setting for every mage can be made from any character (asked for in a playtest: on a
        -- rogue the Mage and Undead sections were gone).
        function list.mine(name, area, who)
            if area == "Classes" then
                return name:upper() == who.class
            elseif area == "Races" then
                return list.raceToken(name) == who.race
            end

            return true
        end

        list.areaOrder = { "Bars", "Items", "Classes", "Races", "Professions", "Odds & Ends" }
        list.areas = { ["Item Bar"] = "Bars", ["Buff Bar"] = "Bars", ["Combat Bar"] = "Bars", ["Trinket Bar"] = "Bars", ["Cooldown Bar"] = "Bars",
                       Camping = "Items", Regen = "Items", Potions = "Items", Flasks = "Items",
                       ["Elixirs/Scrolls"] = "Items", ["Weapon Oil"] = "Items", ["Weapon Stone"] = "Items", Stock = "Items", Reagents = "Items",
                       Mage = "Classes", Priest = "Classes", Rogue = "Classes", Warlock = "Classes", Druid = "Classes",
                       Paladin = "Classes", Shaman = "Classes", Hunter = "Classes", Warrior = "Classes",
                       Undead = "Races", Troll = "Races", Tauren = "Races", Orc = "Races", Dwarf = "Races", Gnome = "Races",
                       Human = "Races", ["Night Elf"] = "Races", Skinning = "Professions", Blacksmithing = "Professions", Fishing = "Professions", Engineering = "Professions", Mining = "Professions", Herbalism = "Professions", Enchanting = "Professions",
                       Shenanigans = "Odds & Ends", ["Fiddly Bits"] = "Odds & Ends" }

        return list
    end,
}
