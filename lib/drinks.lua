-- Every plain drink (water, juice, milk) by how much mana it gives, best first, so something can
-- use the best one you are carrying: conjured water first (`conjured`, what a mage makes), then bought.
--
-- Data: WoW Forever build 1.60.1.71139 (wago.tools ItemSparse, Item, ItemEffect, SpellEffect). A
-- drink here is a food-and-drink item whose spell is called "Drink" and only restores mana;
-- `mana` is that spell's amount per 5 seconds and `level` the item's RequiredLevel. Items that
-- also do something else (teas, stews) are left out. Re-derive from the game data if they change.
return {
    name = "drinks",
    dependencies = { "tiers" },
    init = function(require)
        local M = {}

        -- { item, level, mana per 5 seconds, conjured }
        M.list = {
            { 231778, 55, 850, true }, -- Mountain Spring Water
            { 8079, 55, 700, true }, -- Conjured Crystal Water
            { 18300, 55, 700 }, -- Hyjal Nectar
            { 8078, 45, 489, true }, -- Conjured Sparkling Water
            { 8766, 45, 489 }, -- Morning Glory Dew
            { 287964, 1, 489 }, -- Morning Glory Dew
            { 1645, 35, 332 }, -- Moonberry Juice
            { 8077, 35, 332, true }, -- Conjured Mineral Water
            { 19300, 35, 332 }, -- Bottled Winterspring Water
            { 1708, 25, 249 }, -- Sweet Nectar
            { 3772, 25, 249, true }, -- Conjured Spring Water
            { 4791, 25, 249 }, -- Enchanted Water
            { 1205, 15, 174 }, -- Melon Juice
            { 2136, 15, 174, true }, -- Conjured Purified Water
            { 9451, 15, 174 }, -- Bubbling Water
            { 19299, 15, 174 }, -- Fizzy Faire Drink
            { 1179, 5, 104 }, -- Ice Cold Milk
            { 2288, 5, 104, true }, -- Conjured Fresh Water
            { 17404, 5, 104 }, -- Blended Bean Brew
            { 252027, 5, 104 }, -- Gustberry Juice
            { 159, 1, 42 }, -- Refreshing Spring Water
            { 5350, 1, 42, true }, -- Conjured Water
            { 252031, 1, 42 }, -- Crisp Spring Water
        }

        -- For the "low on water" reminder: the drinks as tiers by the level that opens them, each
        -- around the drink a vendor sells at that level (see tiers.around). Everything of a level
        -- counts; the vendor's drink is the one the reminder shows.
        local vendor = { { 1, 159 }, { 5, 1179 }, { 15, 1205 }, { 25, 1708 }, { 35, 1645 }, { 45, 8766 } }
        local built

        function M.tiers()
            if not built then
                built = require("tiers").around(vendor, M.list)
            end

            return built
        end

        -- The drink to use: your best conjured water while you have any (it is free), then the drink
        -- that gives the most mana, of those in your bags that you are high enough level to use. Its
        -- item id, or nil.
        function M.pick(level)
            local best

            for _, drink in ipairs(M.list) do
                if drink[2] <= level and (C_Item.GetItemCount(drink[1]) or 0) > 0 then
                    -- Conjured beats bought; within each, more mana wins.
                    if not best or (drink[4] and not best[4])
                        or (drink[4] == best[4] and drink[3] > best[3]) then
                        best = drink
                    end
                end
            end

            return best and best[1] or nil
        end

        return M
    end,
}
