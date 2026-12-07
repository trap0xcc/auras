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
--
-- The order of `water` is the order of a Custom Options dropdown, so only add to the end.
return {
    name = "mage-spells",
    dependencies = { "item-info" },
    init = function(require)
        local items = require("item-info")
        local M = {}

        M.food = {
            { name = "Conjured Muffin", spells = { 587, 8736 }, item = 5349, icon = 133952, level = 6, use = 1 },
            { name = "Conjured Bread", spells = { 597 }, item = 1113, icon = 133951, level = 12, use = 5 },
            { name = "Conjured Rye", spells = { 990 }, item = 1114, icon = 133968, level = 22, use = 15 },
            { name = "Conjured Pumpernickel", spells = { 6129 }, item = 1487, icon = 133950, level = 32, use = 25 },
            { name = "Conjured Sourdough", spells = { 10144 }, item = 8075, icon = 133964, level = 42, use = 35 },
            { name = "Conjured Sweet Roll", spells = { 10145 }, item = 8076, icon = 133989, level = 52, use = 45, per = 2.25 },
            { name = "Conjured Cinnamon Roll", spells = { 28612 }, item = 22895, icon = 134029, level = 60, use = 55, base = 10, top = 65 },
        }

        M.water = {
            { name = "Conjured Water", spells = { 5504 }, item = 5350, icon = 132793, level = 4, use = 1 },
            { name = "Conjured Fresh Water", spells = { 5505 }, item = 2288, icon = 132794, level = 10, use = 5 },
            { name = "Conjured Purified Water", spells = { 5506 }, item = 2136, icon = 132816, level = 20, use = 15 },
            { name = "Conjured Spring Water", spells = { 6127 }, item = 3772, icon = 132797, level = 30, use = 25 },
            { name = "Conjured Mineral Water", spells = { 10138 }, item = 8077, icon = 132796, level = 40, use = 35 },
            { name = "Conjured Sparkling Water", spells = { 10139 }, item = 8078, icon = 132798, level = 50, use = 45 },
            { name = "Conjured Crystal Water", spells = { 10140 }, item = 8079, icon = 132805, level = 60, use = 55, base = 10, top = 65 },
            { name = "Mountain Spring Water", spells = { 468766 }, item = 231778, icon = 132830, level = 60, use = 55, base = 20, top = 65 },
        }

        -- The armor spells, one entry per thing you might want up. Ranks run worst to best; Ice Armor
        -- replaces Frost Armor, so they are one choice. `name` is the spell's name, which is also its
        -- buff's name and what a macro casts (the macro casts your highest rank). The order is the
        -- order of a Custom Options dropdown, so only add to the end.
        M.armors = {
            { name = "Frost/Ice Armor", info = "+armor, slows attackers (Frost 1, Ice 30)", ranks = {
                { name = "Frost Armor", spells = { 168 } },
                { name = "Frost Armor", spells = { 7300 } },
                { name = "Frost Armor", spells = { 7301 } },
                { name = "Ice Armor", spells = { 7302 } },
                { name = "Ice Armor", spells = { 7320 } },
                { name = "Ice Armor", spells = { 10219 } },
                { name = "Ice Armor", spells = { 10220 } },
            } },
            { name = "Mage Armor", info = "+magic resist, regen while casting (level 34)", ranks = {
                { name = "Mage Armor", spells = { 6117 } },
                { name = "Mage Armor", spells = { 22782 } },
                { name = "Mage Armor", spells = { 22783 } },
            } },
            { name = "Molten Armor", info = "fire damage when hit, +spell crit (from a rune)", ranks = {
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

        -- The dropdown's text: the armor, what it does and what it takes.
        function M.armorLabels()
            local labels = {}

            for i, armor in ipairs(M.armors) do
                labels[i] = armor.name .. ": " .. armor.info
            end

            return labels
        end

        -- Mana gems, worst to best. `cast` is the spell's name for a macro.
        M.gems = {
            { name = "Mana Agate", spells = { 759 }, item = 5514, icon = 134104, cast = "Conjure Mana Agate" },
            { name = "Mana Jade", spells = { 3552 }, item = 5513, icon = 134105, cast = "Conjure Mana Jade" },
            { name = "Mana Citrine", spells = { 10053 }, item = 8007, icon = 134116, cast = "Conjure Mana Citrine" },
            { name = "Mana Ruby", spells = { 10054 }, item = 8008, icon = 134128, cast = "Conjure Mana Ruby" },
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

        -- Position of the best rank you know in `ranks`, or 0.
        function M.best(ranks)
            for i = #ranks, 1, -1 do
                if M.knowsAny(ranks[i].spells) then
                    return i
                end
            end

            return 0
        end

        -- The dropdown labels for a ranks list.
        function M.names(ranks)
            local names = {}

            for i, rank in ipairs(ranks) do
                names[i] = rank.name
            end

            return names
        end

        -- Your best rank's item: count, name, icon (the rank's own if the game has not loaded it) and the
        -- rank. Count is 0 and the rank 0 when you know none.
        function M.count(ranks)
            local best = M.best(ranks)

            if best == 0 then
                return 0, nil, nil, 0, nil
            end

            local item = ranks[best].item
            local icon = items.icon(item, ranks[best].icon)

            return C_Item.GetItemCount(item) or 0, ranks[best].name, icon, best, item
        end

        return M
    end,
}
