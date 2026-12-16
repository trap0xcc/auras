-- Fishing lures by the Fishing skill that opens each, and the fishing poles they go on. A lure is
-- put on the equipped pole (the main hand) and adds to your Fishing skill for a few minutes; the
-- pole takes one at a time. A reminder counts the best lure you can use plus the previous one for a
-- while (see tiers, measured in skill points up to 300).
--
-- Data: classic 1.12 items, from memory of the game (not looked up in WoW Forever's tables): the
-- skill each needs, the bonus and how long it lasts. Bright Baubles and the Flesh Eating Worm give
-- the same +75 and make one tier.
return {
    name = "lure-tiers",
    dependencies = { "skills", "tiers" },
    init = function(require)
        local skills, tiers = require("skills"), require("tiers")
        local M = {}

        M.skill = 356 -- the Fishing skill line

        M.tiers = {
            { name = "Shiny Bauble", level = 1, ids = { 6529 }, bonus = "+25 Fishing", minutes = 10 },
            { name = "Nightcrawlers", level = 50, ids = { 6530 }, bonus = "+50 Fishing", minutes = 10 },
            { name = "Bright Baubles", level = 100, ids = { 6532, 7307 }, bonus = "+75 Fishing", minutes = 10 },
            { name = "Aquadynamic Fish Attractor", level = 100, ids = { 6533 }, bonus = "+100 Fishing", minutes = 5 },
        }

        -- Every fishing pole, the plain one first (the same list as the Fishing Pole reminder's).
        M.poles = { 6256, 6365, 6366, 6367, 12225, 19022, 19970 }

        local isPole = {}

        for _, id in ipairs(M.poles) do
            isPole[id] = true
        end

        -- Your Fishing skill: 0 without it, nil when the game has no profession list.
        function M.rank()
            return skills.rank(M.skill)
        end

        -- Whether a fishing pole is in your main hand.
        function M.poleEquipped()
            return isPole[GetInventoryItemID("player", 16) or 0] == true
        end

        -- Whether you have a fishing pole with you, in your bags or in your hand: only then are lures
        -- worth carrying.
        function M.carriesPole()
            if M.poleEquipped() then
                return true
            end

            for _, id in ipairs(M.poles) do
                if (C_Item.GetItemCount(id) or 0) > 0 then
                    return true
                end
            end

            return false
        end

        -- The best lure your skill can use that you carry, and its item id; nil when there is none.
        function M.pick(rank)
            return tiers.bestCarried(M.tiers, rank or 0)
        end

        return M
    end,
}
