-- Bandages, by the First Aid skill each needs to be used (ItemSparse RequiredSkillRank, build
-- 1.60.1.71139). The best one for you is the highest you carry that your skill can use.
--
-- Which skill line id the game reports for First Aid is not known: Classic's is 129, this build's
-- item data names 2942. Both are asked and the higher answer is used (works in the client,
-- 2026-12-06).
return {
    name = "bandages",
    dependencies = { "skills", "tiers" },
    init = function(require)
        local M = {}

        M.tiers = {
            { level = 1, ids = { 1251 } },    -- Linen
            { level = 20, ids = { 2581 } },   -- Heavy Linen
            { level = 50, ids = { 3530 } },   -- Wool
            { level = 75, ids = { 3531 } },   -- Heavy Wool
            { level = 100, ids = { 6450 } },  -- Silk
            { level = 125, ids = { 6451 } },  -- Heavy Silk
            { level = 150, ids = { 8544 } },  -- Mageweave
            { level = 175, ids = { 8545 } },  -- Heavy Mageweave
            { level = 200, ids = { 14529 } }, -- Runecloth
            { level = 225, ids = { 14530 } }, -- Heavy Runecloth
        }

        -- Your First Aid skill (0 without it, or when the game does not say).
        function M.skill()
            local skills = require("skills")

            return math.max(skills.rank(129) or 0, skills.rank(2942) or 0)
        end

        -- The best bandage you carry and can use, or nil.
        function M.pick()
            local _, id = require("tiers").bestCarried(M.tiers, M.skill())

            return id
        end

        return M
    end,
}
