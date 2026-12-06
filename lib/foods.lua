-- Every food that restores health when you sit and eat it, so something can use the best one you are
-- carrying: conjured food first (it is free), then plain food by how much it restores, and "well fed"
-- buff food only when asked.
--
-- Data: WoW Forever build 1.60.1.71139 (wago.tools ItemSparse, ItemXItemEffect, ItemEffect, SpellName,
-- SpellEffect). `plain` is every item whose spell is called "Food" and only restores health; `buff` is
-- the foods of food-tiers (their spell also gives a "well fed" buff). `health` is the amount per tick of
-- the food spell (0 where the data does not say), `level` the item's RequiredLevel. Both lists run from
-- the strongest down. Re-derive from the game data if the foods change.
return {
    name = "foods",
    dependencies = { "tiers" },
    init = function(require)
        local M = {}

        -- { level, { items } }, strongest first; the comment is the health per tick.
        M.plain = {
            { 55, { 22895 } }, -- 530 health
            { 45, { 8076, 8932, 8948, 8950, 8952, 8953, 11415, 11444, 12763, 16171, 19225, 21031, 21033, 22324, 23160, 260627, 260628, 278122 } }, -- 358 health
            { 1, { 287963 } }, -- 358 health
            { 45, { 8959, 13888, 13889, 13893, 18255, 249796 } }, -- 232 health
            { 35, { 3927, 4418, 4599, 4601, 4602, 4608, 8075, 9681, 16168, 17408, 18635, 19306, 21030, 21552, 260624, 260625 } }, -- 232 health
            { 25, { 13546 } }, -- 232 health
            { 35, { 4603, 13754, 13755, 13756, 13758, 13759, 13760 } }, -- 162 health
            { 25, { 1487, 1707, 3771, 4539, 4544, 4607, 8543, 16169, 17407, 18632, 19224, 260623, 278118, 278120 } }, -- 162 health
            { 0, { 6807 } }, -- 162 health
            { 25, { 6362, 8365 } }, -- 115 health
            { 15, { 422, 1114, 3770, 4538, 4542, 4606, 5478, 5845, 7228, 16170, 19305, 248613, 278121 } }, -- 115 health
            { 0, { 1119 } }, -- 115 health
            { 15, { 6308 } }, -- 58 health
            { 5, { 414, 1113, 2287, 4537, 4541, 4605, 5066, 12238, 16167, 17119, 17406, 18633, 19304, 252026, 252029, 252030, 252032, 278117 } }, -- 58 health
            { 0, { 1321, 1326, 275893 } }, -- 58 health
            { 5, { 6289, 6317, 6361, 6458 } }, -- 17 health
            { 1, { 117, 761, 2070, 2679, 4536, 4540, 4604, 4656, 5057, 5349, 7097, 16166, 17344, 19223, 240945, 251917, 252022, 252023, 252028, 267474, 278119, 278569 } }, -- 17 health
            { 0, { 961 } }, -- 17 health
            { 1, { 6291, 6299, 6303, 8683, 11109, 278265 } }, -- 10 health
        }

        M.buff = {
            { 45, { 13933, 13934, 13935, 20452, 250066, 250067, 250068, 250069, 250070, 250071, 250072, 250075, 250081 } }, -- 358 health
            { 35, { 13928, 13929, 13932 } }, -- 358 health
            { 1, { 287974 } }, -- 358 health
            { 45, { 8957 } }, -- 232 health
            { 35, { 6887, 12212, 12218, 13927, 13930, 13931, 16766, 17222, 18045, 18254, 250065, 250076, 286152 } }, -- 232 health
            { 1, { 287973 } }, -- 232 health
            { 25, { 3728, 4457, 4594, 6038, 8364, 12215, 12216, 13851, 20074, 250073, 250074, 250078, 274971, 274976 } }, -- 162 health
            { 30, { 21217 } }, -- 115 health
            { 15, { 1017, 2685, 3664, 3665, 3666, 3727, 3729, 4593, 5480, 5527, 12209, 12210, 12214 } }, -- 115 health
            { 5, { 4592 } }, -- 115 health
            { 10, { 21072 } }, -- 58 health
            { 5, { 724, 1082, 2683, 2684, 2687, 3220, 3662, 3726, 5476, 5479, 5526, 12213, 250077, 250080, 268912, 268913 } }, -- 58 health
            { 1, { 787, 3663 } }, -- 58 health
            { 5, { 5095, 6316, 263509, 263512 } }, -- 17 health
            { 1, { 2680, 2681, 2682, 2888, 5472, 5474, 5477, 5525, 6290, 6888, 6890, 12224, 250079 } }, -- 17 health
            { 45, { 249870, 249876 } }, -- 0 health
            { 35, { 249869, 249875 } }, -- 0 health
            { 25, { 249868, 249874 } }, -- 0 health
            { 15, { 249867, 249873 } }, -- 0 health
            { 5, { 249866, 249872 } }, -- 0 health
            { 1, { 249865, 249871 } }, -- 0 health
        }

        -- What a mage conjures.
        M.conjured = { [5349] = true, [1113] = true, [1114] = true, [1487] = true, [8075] = true, [8076] = true, [22895] = true }

        -- For the "low on food" reminder: the plain foods as tiers by the level that opens them, each
        -- around the bread a vendor sells at that level (see tiers.around). Everything of a level
        -- counts; the bread is the one the reminder shows.
        local breads = { { 1, 4540 }, { 5, 4541 }, { 15, 4542 }, { 25, 4544 }, { 35, 4601 }, { 45, 8950 } }
        local built

        function M.tiers()
            if not built then
                local items = {}

                for _, group in ipairs(M.plain) do
                    for _, id in ipairs(group[2]) do
                        items[#items + 1] = { id, group[1] }
                    end
                end

                built = require("tiers").around(breads, items)
            end

            return built
        end

        -- The strongest carried item of a list that you are high enough level to use and that passes
        -- `wanted` (nil: any): its id, or nil.
        local function strongest(list, level, wanted)
            for _, group in ipairs(list) do
                if group[1] <= level then
                    for _, id in ipairs(group[2]) do
                        if (not wanted or wanted(id)) and (C_Item.GetItemCount(id) or 0) > 0 then
                            return id
                        end
                    end
                end
            end

            return nil
        end

        -- The food to eat: your best conjured food while you have any, then the strongest plain food,
        -- then (only with `includeBuff`) the strongest buff food. Its item id, or nil.
        function M.pick(level, includeBuff)
            return strongest(M.plain, level, function(id) return M.conjured[id] end)
                or strongest(M.plain, level)
                or (includeBuff and strongest(M.buff, level))
                or nil
        end

        return M
    end,
}
