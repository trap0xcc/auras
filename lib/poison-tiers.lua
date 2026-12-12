-- A rogue's poisons by the character level that opens each rank. One vial puts a poison on a
-- weapon for 30 minutes (or until its charges are used up), and the vials stack, so a reminder
-- counts vials. A reminder counts the best rank you can use plus the previous one for a while (see
-- tiers).
--
-- Data: classic's item ids and required levels; not yet checked against WoW Forever's game data.
-- A rogue learns poisons at 20.
--
-- The choice between the lines is a dropdown, stored by position: only ever add to the end.
return {
    name = "poison-tiers",
    dependencies = { "tiers" },
    init = function(require)
        local tiers = require("tiers")
        local M = {}

        M.focus = { "Instant Poison (damage)", "Deadly Poison (damage over time)", "Crippling Poison (slows)",
                    "Mind-numbing Poison (slows casting)", "Wound Poison (less healing)" }

        M.lines = {
            {
                { name = "Instant Poison", level = 20, ids = { 6947 }, icon = 132273 },
                { name = "Instant Poison II", level = 28, ids = { 6949 }, icon = 132273 },
                { name = "Instant Poison III", level = 36, ids = { 6950 }, icon = 132273 },
                { name = "Instant Poison IV", level = 44, ids = { 8926 }, icon = 132273 },
                { name = "Instant Poison V", level = 52, ids = { 8927 }, icon = 132273 },
                { name = "Instant Poison VI", level = 60, ids = { 8928 }, icon = 132273 },
            },
            {
                { name = "Deadly Poison", level = 30, ids = { 2892 }, icon = 132290 },
                { name = "Deadly Poison II", level = 38, ids = { 2893 }, icon = 132290 },
                { name = "Deadly Poison III", level = 46, ids = { 8984 }, icon = 132290 },
                { name = "Deadly Poison IV", level = 54, ids = { 8985 }, icon = 132290 },
                { name = "Deadly Poison V", level = 60, ids = { 20844 }, icon = 132290 },
            },
            {
                { name = "Crippling Poison", level = 20, ids = { 3775 }, icon = 132274 },
                { name = "Crippling Poison II", level = 50, ids = { 3776 }, icon = 132274 },
            },
            {
                { name = "Mind-numbing Poison", level = 24, ids = { 5237 }, icon = 136066 },
                { name = "Mind-numbing Poison II", level = 38, ids = { 6951 }, icon = 136066 },
                { name = "Mind-numbing Poison III", level = 52, ids = { 9186 }, icon = 136066 },
            },
            {
                { name = "Wound Poison", level = 32, ids = { 10918 }, icon = 132274 },
                { name = "Wound Poison II", level = 40, ids = { 10920 }, icon = 132274 },
                { name = "Wound Poison III", level = 48, ids = { 10921 }, icon = 132274 },
                { name = "Wound Poison IV", level = 56, ids = { 10922 }, icon = 132274 },
            },
        }

        -- What the tooltip of a weapon says about a poison on it: "Instant Poison II (30 min)".
        M.tooltip = "Poison[ IVX]* %(%d"

        -- Poisons are a rogue's: the icons also check the class themselves, so no other class is ever
        -- reminded of one (a mage was, at level 45), whatever the load condition does.
        function M.suits()
            local _, class = UnitClass("player")

            return class == "ROGUE"
        end

        function M.line(choice)
            return M.lines[tonumber(choice) or 1] or M.lines[1]
        end

        -- Total vials of the tiers that count, then the best tier's name, icon, item and tooltip note.
        function M.count(choice, level, maxGrace, tier)
            return tiers.counted(M.line(choice), level, maxGrace, 60, tier)
        end

        -- The poison to put on a weapon: the best of the line you chose that you carry and can use,
        -- else the best of any other line you carry. Returns the tier, its item id, and whether it is
        -- the line you chose; nil when there is none.
        function M.pick(choice, level)
            local tier, id = tiers.bestCarried(M.line(choice), level)

            if tier then
                return tier, id, true
            end

            for _, line in ipairs(M.lines) do
                tier, id = tiers.bestCarried(line, level)

                if tier then
                    return tier, id, false
                end
            end

            return nil
        end

        return M
    end,
}
