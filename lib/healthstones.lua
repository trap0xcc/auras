-- Healthstones, worst to best: the warlock's Create Healthstone spells and the stones they make.
-- Each rank lists its spell, the level it is learned at, its name for a cast and its items: the
-- plain stone, then the stones of the Improved Healthstone talent at one and two points, which have
-- items of their own and the plain one's name. Any class carries one a warlock hands out.
--
-- Data: Classic 1.12 (spells 6201, 6202, 5699, 11729, 11730; items 5512, 5511, 5509, 5510, 9421,
-- and 19004 to 19013 for the talent), not yet checked against WoW Forever's game data. A spell's
-- name has its rank in parentheses, so a cast ends in "()", an empty rank, as macros did in Classic
-- (not yet seen in the client).
return {
    name = "healthstones",
    dependencies = {},
    init = function()
        local M = {}

        M.icon = 135230

        M.ranks = {
            { name = "Minor Healthstone", spell = 6201, level = 10, items = { 5512, 19004, 19005 } },
            { name = "Lesser Healthstone", spell = 6202, level = 22, items = { 5511, 19006, 19007 } },
            { name = "Healthstone", spell = 5699, level = 34, items = { 5509, 19008, 19009 } },
            { name = "Greater Healthstone", spell = 11729, level = 46, items = { 5510, 19010, 19011 } },
            { name = "Major Healthstone", spell = 11730, level = 58, items = { 9421, 19012, 19013 } },
        }

        for _, rank in ipairs(M.ranks) do
            local kind = rank.name:match("^(%a+) Healthstone$")

            rank.cast = "Create Healthstone" .. (kind and " (" .. kind .. ")()" or "")
        end

        -- Position of the best rank you know, or 0.
        function M.best()
            for i = #M.ranks, 1, -1 do
                if IsSpellKnown(M.ranks[i].spell) then
                    return i
                end
            end

            return 0
        end

        -- The best healthstone you carry of rank `from` (1 when left out) or better, or nil.
        function M.carried(from)
            for i = #M.ranks, from or 1, -1 do
                for _, item in ipairs(M.ranks[i].items) do
                    if (C_Item.GetItemCount(item) or 0) > 0 then
                        return item, i
                    end
                end
            end
        end

        return M
    end,
}
