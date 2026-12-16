-- What a mage has learned decides which supplies are worth tracking: the best conjured food and
-- water rank you know, and whether you know any teleport or portal spell (their runes).
--
-- Data: WoW Forever build 1.60.1.71139 (wago.tools SpellName, SpellEffect, SpellReagents,
-- ItemSparse, ItemEffect). Each rank lists the spells that learn it (some ranks have two spell ids)
-- and the item it conjures. Re-derive from the game data if the spells change.
--
-- Mana per second of the water (from its Drink spell): 8.4, 21, 35, 50, 66, 98, 140, 170. The
-- Minor Evocation scroll gives 75 a second, which is why a scroll stops being worth it at about
-- Conjured Mineral Water.
--
-- A food or water rank also says how many a cast makes (SpellEffect, SpellLevels): `base` (2 when
-- left out) at the `level` it is learned, `per` (2) more for each level after, up to the level `top`
-- (nine levels on). `use` is the level needed to eat or drink the item (ItemSparse RequiredLevel,
-- as in drinks and foods). See conjured.
return {
    name = "mage-spells",
    dependencies = {},
    init = function()
        local M = {}

        M.food = {
            { "Conjured Muffin", { 587, 8736 }, 5349, 133952, 6, 1 },
            { "Conjured Bread", { 597 }, 1113, 133951, 12, 5 },
            { "Conjured Rye", { 990 }, 1114, 133968, 22, 15 },
            { "Conjured Pumpernickel", { 6129 }, 1487, 133950, 32, 25 },
            { "Conjured Sourdough", { 10144 }, 8075, 133964, 42, 35 },
            { "Conjured Sweet Roll", { 10145 }, 8076, 133989, 52, 45, 2.25 },
            { "Conjured Cinnamon Roll", { 28612 }, 22895, 134029, 60, 55, nil, 10, 65 },
        }

        M.water = {
            { "Conjured Water", { 5504 }, 5350, 132793, 4, 1 },
            { "Conjured Fresh Water", { 5505 }, 2288, 132794, 10, 5 },
            { "Conjured Purified Water", { 5506 }, 2136, 132816, 20, 15 },
            { "Conjured Spring Water", { 6127 }, 3772, 132797, 30, 25 },
            { "Conjured Mineral Water", { 10138 }, 8077, 132796, 40, 35 },
            { "Conjured Sparkling Water", { 10139 }, 8078, 132798, 50, 45 },
            { "Conjured Crystal Water", { 10140 }, 8079, 132805, 60, 55, nil, 10, 65 },
            { "Mountain Spring Water", { 468766 }, 231778, 132830, 60, 55, nil, 20, 65 },
        }

        -- A rank is written { name, spells, item, icon, level, use, per, base, top } above, the last
        -- three only where they are not the usual; named here.
        for _, list in ipairs({ M.food, M.water }) do
            for i, row in ipairs(list) do
                list[i] = { name = row[1], spells = row[2], item = row[3], icon = row[4], level = row[5], use = row[6],
                            per = row[7], base = row[8], top = row[9] }
            end
        end

        -- The armor spells, one entry per thing you might want up. Ranks run worst to best; Ice Armor
        -- replaces Frost Armor, so they are one choice. `name` is the spell's name, which is also its
        -- buff's name and what a macro casts (the macro casts your highest rank). The order is the
        -- order of the setting armor.kind in setting-list (a test holds them the same).
        M.armors = {
            { name = "Frost/Ice Armor", ranks = {
                { name = "Frost Armor", spells = { 168 } },
                { name = "Frost Armor", spells = { 7300 } },
                { name = "Frost Armor", spells = { 7301 } },
                { name = "Ice Armor", spells = { 7302 } },
                { name = "Ice Armor", spells = { 7320 } },
                { name = "Ice Armor", spells = { 10219 } },
                { name = "Ice Armor", spells = { 10220 } },
            } },
            { name = "Mage Armor", ranks = {
                { name = "Mage Armor", spells = { 6117 } },
                { name = "Mage Armor", spells = { 22782 } },
                { name = "Mage Armor", spells = { 22783 } },
            } },
            { name = "Molten Armor", ranks = {
                { name = "Molten Armor", spells = { 428741 } },
            } },
        }

        -- Arcane Intellect, worst rank to best, with the level each is learned at (SpellLevels). A
        -- rank goes on a target no more than 10 levels below that; a higher rank is refused as too
        -- high (seen in the client, 2026-12-07: the game does not pick a lower rank by itself).
        M.intellect = {
            { name = "Arcane Intellect", spells = { 1459 }, level = 1 },
            { name = "Arcane Intellect", spells = { 1460 }, level = 14 },
            { name = "Arcane Intellect", spells = { 1461 }, level = 28 },
            { name = "Arcane Intellect", spells = { 10156 }, level = 42 },
            { name = "Arcane Intellect", spells = { 10157 }, level = 56 },
        }

        -- Position of the best rank of `ranks` you know that can go on someone of `level`, or 0.
        function M.bestFor(ranks, level)
            for i = #ranks, 1, -1 do
                if ranks[i].level - 10 <= level and M.knowsAny(ranks[i].spells) then
                    return i
                end
            end

            return 0
        end

        function M.armor(choice)
            return M.armors[tonumber(choice) or 1] or M.armors[1]
        end

        -- Mana gems, worst to best. `cast` is the spell's name for a macro; `level` the level its
        -- spell is learned at (the Classic trainer's; not yet checked against SpellLevels), which
        -- the "Tier to stock" menu shows.
        M.gems = {
            { name = "Mana Agate", spells = { 759 }, item = 5514, icon = 134104, cast = "Conjure Mana Agate", level = 28 },
            { name = "Mana Jade", spells = { 3552 }, item = 5513, icon = 134105, cast = "Conjure Mana Jade", level = 38 },
            { name = "Mana Citrine", spells = { 10053 }, item = 8007, icon = 134116, cast = "Conjure Mana Citrine", level = 48 },
            { name = "Mana Ruby", spells = { 10054 }, item = 8008, icon = 134128, cast = "Conjure Mana Ruby", level = 58 },
        }

        -- Rune of Teleportation (17031) and Rune of Portals (17032) spells.
        M.teleports = { 3561, 3562, 3563, 3565, 3566, 3567, 1297659 }
        -- Arcane Brilliance, which uses Arcane Powder (17020).
        M.brilliance = { 23028 }
        M.portals = { 10059, 11416, 11417, 11418, 11419, 11420 }

        local function known(spell)
            return IsSpellKnown(spell) and true or false
        end

        -- Whether you know any of these spells.
        function M.knowsAny(spells)
            for _, spell in ipairs(spells) do
                if known(spell) then
                    return true
                end
            end

            return false
        end

        -- The ranks of `ranks` you know, up to position `upTo` (every one when left out), worst first,
        -- as a line of tiers for a "Tier to stock" setting (see tiers.choiceTier): each { name, level,
        -- ids, icon } and `rank`, its position in `ranks`. The same table for the same ranks, so a
        -- reminder's state that holds it does not change on every update.
        local lines = {}

        function M.line(ranks, upTo)
            local at = {}

            for i = 1, upTo or #ranks do
                if M.knowsAny(ranks[i].spells) then
                    at[#at + 1] = i
                end
            end

            local key = table.concat(at, " ")

            lines[ranks] = lines[ranks] or {}

            if not lines[ranks][key] then
                local out = {}

                for n, i in ipairs(at) do
                    local rank = ranks[i]

                    out[n] = { name = rank.name, level = rank.level, ids = { rank.item }, icon = rank.icon, rank = i }
                end

                lines[ranks][key] = out
            end

            return lines[ranks][key]
        end

        -- Position of the best rank you know in `ranks`, or 0.
        function M.best(ranks)
            for i = #ranks, 1, -1 do
                if M.knowsAny(ranks[i].spells) then
                    return i
                end
            end

            return 0
        end

        -- Evocation gives +1,500% mana regeneration for 8 seconds: 15 times `regen` (a second's
        -- regeneration, GetManaRegen) over 8 seconds, on top of what would have come anyway. This
        -- is the mana percent at or below which `share` (0.85 if left out) of that would be used,
        -- not lost off the top of the bar, rounded down to the 5% steps of a Power trigger and kept
        -- between 20 and 65. 40, the line the action has had, when the maximum or the regeneration
        -- is unreadable.
        function M.evocationLine(maxMana, regen, share)
            if not maxMana or maxMana <= 0 or not regen then
                return 40
            end

            local gain = 15 * regen * 8 / maxMana * 100
            local line = math.floor((100 - (share or 0.85) * gain) / 5) * 5

            return math.max(20, math.min(65, line))
        end

        return M
    end,
}
