-- Healing and mana potions by tier, so a "low potions" reminder counts the right ones for
-- your level: the best tier you can use, plus the previous tier for a few levels after the
-- next one opens (more levels of grace when low, fewer when high, none by level 60).
--
-- Data: WoW Forever build 1.60.1.71139 (wago.tools ItemSparse). A tier is every item with the
-- same name; its `level` is the highest RequiredLevel among them (an item you carry may be the stricter one). The level-1 variants
-- ("cannot be used in profession recipes or quest turn-ins") count toward their tier but do not
-- decide when it opens. Re-derive the tables from the game data if the potion set changes.
return {
    name = "potion-tiers",
    dependencies = { "tiers" },
    init = function(require)
        local tiers = require("tiers")
        local M = {}

        M.lines = {
            healing = {
                { name = "Minor Healing Potion",    level = 1,  ids = { 118, 287966 }, icon = 134829 },
                { name = "Lesser Healing Potion",   level = 3,  ids = { 858, 287967 }, icon = 134830 },
                { name = "Healing Potion",          level = 12, ids = { 929 }, icon = 134831 },
                { name = "Greater Healing Potion",  level = 21, ids = { 1710, 223914, 287977 }, icon = 134832 },
                { name = "Superior Healing Potion", level = 35, ids = { 3928, 288896 }, icon = 134833 },
                { name = "Major Healing Potion",    level = 45, ids = { 13446, 223913 }, icon = 134834 },
            },
            mana = {
                { name = "Minor Mana Potion",    level = 5,  ids = { 2455, 287968 }, icon = 134850 },
                { name = "Lesser Mana Potion",   level = 14, ids = { 3385, 287969 }, icon = 134851 },
                { name = "Mana Potion",          level = 22, ids = { 3827 }, icon = 134852 },
                { name = "Greater Mana Potion",  level = 31, ids = { 6149 }, icon = 134853 },
                { name = "Superior Mana Potion", level = 41, ids = { 13443, 288897 }, icon = 134854 },
                { name = "Major Mana Potion",    level = 49, ids = { 13444 }, icon = 134856 },
            },
        }

        -- Every potion the other reminders know, which all start the one potion cooldown: the healing
        -- and mana lines first (the best of each), then the fixed ones (Swiftness, Swim Speed, Free
        -- Action, Limited Invulnerability).
        function M.all()
            local ids = {}

            for _, line in ipairs({ M.lines.healing, M.lines.mana }) do
                for i = #line, 1, -1 do
                    for _, id in ipairs(line[i].ids) do
                        ids[#ids + 1] = id
                    end
                end
            end

            for _, id in ipairs({ 2459, 6372, 5634, 287976, 3387 }) do
                ids[#ids + 1] = id
            end

            return ids
        end

        -- Total potions of the tiers that count, and the best tier's name and icon (icon is nil if unknown).
        function M.count(line, playerLevel, maxGrace)
            return tiers.count(M.lines[line], playerLevel, maxGrace, 60)
        end

        return M
    end,
}
