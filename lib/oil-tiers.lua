-- Wizard Oils and Mana Oils by the character level that opens each. Each oil is its own item with 5
-- charges (a stack of 1), and each charge is one application that lasts 30 minutes, so a reminder counts
-- charges, not items, and the "stack" is the 5 charges of one oil (`unit`), and the weapon takes one oil at a time, beside any imbue. A reminder counts
-- the best oil you can use plus the previous one for a while (see tiers).
--
-- Data: WoW Forever build 1.60.1.71139 (wago.tools ItemSparse, ItemEffect). Blessed Wizard Oil (undead
-- enemies only) is the third choice, not the default. The Lesser Wizard Oil with required level 1 only differs in not being
-- usable in recipes; it counts toward its tier.
--
-- The choice between the two lines is a dropdown, stored by position: only ever add to the end.
return {
    name = "oil-tiers",
    dependencies = { "tiers" },
    init = function(require)
        local tiers = require("tiers")
        local M = {}

        M.focus = { "Wizard Oil (spell damage)", "Mana Oil (mana regen)", "Blessed Wizard Oil (vs undead)" }

        M.lines = {
            wizard = {
                { name = "Minor Wizard Oil", level = 5, ids = { 20744 }, icon = 134711 },
                { name = "Lesser Wizard Oil", level = 30, ids = { 20746, 287979 }, icon = 134725 },
                { name = "Wizard Oil", level = 40, ids = { 20750 }, icon = 134726 },
                { name = "Brilliant Wizard Oil", level = 45, ids = { 20749 }, icon = 134727 },
            },
            -- One tier: +60 spell damage against undead only, for an hour; single use, stacks to 20.
            blessed = {
                { name = "Blessed Wizard Oil", level = 50, ids = { 23123 }, icon = 134806 },
            },
            mana = {
                { name = "Minor Mana Oil", level = 20, ids = { 20745 }, icon = 134878 },
                { name = "Lesser Mana Oil", level = 40, ids = { 20747 }, icon = 134879 },
                { name = "Brilliant Mana Oil", level = 45, ids = { 20748 }, icon = 134722 },
            },
        }

        -- What the tooltip of a weapon says about an oil on it: "Minor Wizard Oil (30 min)".
        M.tooltip = "Oil %(%d"

        function M.line(choice)
            return choice == 2 and M.lines.mana or choice == 3 and M.lines.blessed or M.lines.wizard
        end

        -- Total charges of the oils of the tiers that count, then the best tier's name, icon, item and
        -- tooltip note.
        function M.count(choice, level, maxGrace, tier)
            return tiers.counted(M.line(choice), level, maxGrace, 60, tier, true)
        end

        -- The oil to put on the weapon: the best of the line you prefer that you carry and can use, else the
        -- best of the Wizard or Mana line (not the undead-only Blessed oil unless you chose it). Returns the
        -- tier, its item id, and whether it is the line you prefer; nil when there is none.
        function M.pick(choice, level)
            local tier, id = tiers.bestCarried(M.line(choice), level)

            if tier then
                return tier, id, true
            end

            for _, line in ipairs({ M.lines.wizard, M.lines.mana }) do
                tier, id = tiers.bestCarried(line, level)

                if tier then
                    return tier, id, false
                end
            end

            return nil
        end

        -- How many charges make one stack of the choice's oil (Blessed Wizard Oil is single use and
        -- stacks to 20 like any item: nil, the game's own stack size).
        function M.unit(choice)
            return choice ~= 3 and 5 or nil
        end

        -- How many uses one oil of this item id has: 5, except the single-use Blessed Wizard Oil.
        function M.charges(id)
            return id == 23123 and 1 or 5
        end

        return M
    end,
}
