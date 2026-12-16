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
                { "Minor Healing Potion", 1, { 118, 287966 }, 134829 },
                { "Lesser Healing Potion", 3, { 858, 287967 }, 134830 },
                { "Healing Potion", 12, { 929 }, 134831 },
                { "Greater Healing Potion", 21, { 1710, 223914, 287977 }, 134832 },
                { "Superior Healing Potion", 35, { 3928, 288896 }, 134833 },
                { "Major Healing Potion", 45, { 13446, 223913 }, 134834 },
            },
            mana = {
                { "Minor Mana Potion", 5, { 2455, 287968 }, 134850 },
                { "Lesser Mana Potion", 14, { 3385, 287969 }, 134851 },
                { "Mana Potion", 22, { 3827 }, 134852 },
                { "Greater Mana Potion", 31, { 6149 }, 134853 },
                { "Superior Mana Potion", 41, { 13443, 288897 }, 134854 },
                { "Major Mana Potion", 49, { 13444 }, 134856 },
            },
            -- A warrior's: classic's ids, levels and pictures, not yet checked against WoW Forever's
            -- game data.
            rage = {
                { "Rage Potion", 4, { 5631 }, 134735 },
                { "Great Rage Potion", 25, { 5633 }, 134732 },
                { "Mighty Rage Potion", 46, { 13442 }, 134752 },
            },
        }

        -- A potion is written { name, level, ids, icon } above (see tiers.named).
        for _, line in pairs(M.lines) do
            tiers.named(line, { "name", "level", "ids", "icon" })
        end

        -- The potions that come in one tier, by name: their item ids, the level their reminder
        -- starts at, and their picture. Their reminders and Combat actions read them here. The
        -- Swiftness Potion's Combat place drinks its `water` potion while you swim.
        -- Thistle Tea is no potion (its own cooldown, not the potion one) but is carried and drunk
        -- as one, so it is kept here too.
        M.fixed = {
            ["Swiftness Potion"] = { ids = { 2459 }, level = 5, icon = 134875, water = "Swim Speed Potion" },
            ["Swim Speed Potion"] = { ids = { 6372 }, level = 10, icon = 134754 },
            ["Free Action Potion"] = { ids = { 5634, 287976 }, level = 20, icon = 134715 },
            ["Limited Invulnerability Potion"] = { ids = { 3387 }, level = 45, icon = 134842 },
            ["Thistle Tea"] = { ids = { 7676 }, level = 25, icon = 132802 },
        }

        -- A class's own line (a warrior's rage potions) by the name of its Combat place, which like
        -- a fixed potion's is there only while one is carried.
        M.classLines = { ["Rage Potion"] = "rage" }

        -- The first of fixed potion `name`'s items you carry, or nil; for a class line's place, the
        -- best of the line you carry and can use.
        function M.carried(name)
            if M.classLines[name] then
                return select(2, tiers.bestCarried(M.lines[M.classLines[name]], UnitLevel("player")))
            end

            for _, id in ipairs(M.fixed[name].ids) do
                if (C_Item.GetItemCount(id) or 0) > 0 then
                    return id
                end
            end
        end

        -- The potion fixed potion `name`'s Combat place stands for: in water the Swiftness Potion's
        -- gives way to the Swim Speed Potion (IsSwimming, which the place's init watches). Decided
        -- out of combat only and kept in `env` (the aura's), as the click button cannot change in a
        -- fight: the icon keeps showing what a click does.
        function M.forPlace(name, env)
            local water = M.fixed[name].water

            if water and not InCombatLockdown() then
                env.inWater = IsSwimming() and true or false
            end

            return water and env.inWater and water or name
        end

        -- Every potion the other reminders know, which all start the one potion cooldown: the healing,
        -- mana and rage lines first (the best of each), then the fixed ones (Swiftness, Swim Speed,
        -- Free Action, Limited Invulnerability).
        function M.all()
            local ids = {}

            for _, line in ipairs({ M.lines.healing, M.lines.mana, M.lines.rage }) do
                for i = #line, 1, -1 do
                    for _, id in ipairs(line[i].ids) do
                        ids[#ids + 1] = id
                    end
                end
            end

            for _, name in ipairs({ "Swiftness Potion", "Swim Speed Potion", "Free Action Potion", "Limited Invulnerability Potion" }) do
                for _, id in ipairs(M.fixed[name].ids) do
                    ids[#ids + 1] = id
                end
            end

            -- Minor and Major Rejuvenation Potion (2456, 18253): classic's ids, not yet checked against
            -- WoW Forever's game data (seen in the client: a Minor Rejuvenation Potion went unnamed).
            for _, id in ipairs({ 2456, 18253 }) do
                ids[#ids + 1] = id
            end

            return ids
        end

        -- Total potions of the tiers that count, and the best tier's name and icon (icon is nil if unknown).
        function M.count(line, playerLevel, maxGrace, tier)
            return tiers.counted(M.lines[line], playerLevel, maxGrace, 60, tier)
        end

        return M
    end,
}
