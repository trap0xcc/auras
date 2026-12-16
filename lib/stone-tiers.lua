-- Sharpening stones (for a bladed weapon) and weightstones (for a blunt one), the melee twin of the
-- weapon oils, by the character level that opens each. One stone puts its bonus on a weapon for 30
-- minutes and the stones stack, so a reminder counts stones. Which line counts follows the weapon in
-- your hands. A reminder counts the best stone you can use plus the previous one for a while (see
-- tiers).
--
-- Data: classic's item ids and required levels; not yet checked against WoW Forever's game data.
-- Elemental Sharpening Stone (+2% critical strike) goes on any melee weapon, so it tops both lines.
return {
    name = "stone-tiers",
    dependencies = { "tiers" },
    init = function(require)
        local tiers = require("tiers")
        local M = {}

        local elemental = { name = "Elemental Sharpening Stone", level = 50, ids = { 18262 }, icon = 135228 }

        M.lines = {
            blade = {
                { name = "Rough Sharpening Stone", level = 1, ids = { 2862 }, icon = 135248 },
                { name = "Coarse Sharpening Stone", level = 5, ids = { 2863 }, icon = 135249 },
                { name = "Heavy Sharpening Stone", level = 15, ids = { 2871 }, icon = 135250 },
                { name = "Solid Sharpening Stone", level = 25, ids = { 7964 }, icon = 135251 },
                { name = "Dense Sharpening Stone", level = 35, ids = { 12404 }, icon = 135252 },
                elemental,
            },
            blunt = {
                { name = "Rough Weightstone", level = 1, ids = { 3239 }, icon = 135255 },
                { name = "Coarse Weightstone", level = 5, ids = { 3240 }, icon = 135256 },
                { name = "Heavy Weightstone", level = 15, ids = { 3241 }, icon = 135257 },
                { name = "Solid Weightstone", level = 25, ids = { 7965 }, icon = 135258 },
                { name = "Dense Weightstone", level = 35, ids = { 12643 }, icon = 135259 },
                elemental,
            },
        }

        -- What the tooltip of a weapon says about any temporary enchant on it, a stone's
        -- "Sharpened (+3 Damage) (30 min)" as much as a poison or an oil: a stone is never put over
        -- another.
        M.tooltip = "%(%d+ %a+%)$"

        -- The weapon subclasses (item class 2) each line goes on: axes, swords, polearms and daggers
        -- are bladed; maces and staves blunt. Fist weapons, fishing poles and ranged weapons take neither.
        local kinds = { [0] = "blade", [1] = "blade", [6] = "blade", [7] = "blade", [8] = "blade", [15] = "blade",
                        [4] = "blunt", [5] = "blunt", [10] = "blunt" }

        -- The line the weapon in an inventory slot (16: main hand, 17: off hand) takes, or nil: no
        -- weapon there, or one no stone goes on. NOT VERIFIED IN THE CLIENT: reads the item's class
        -- and subclass through GetItemInfoInstant.
        function M.line(slot)
            local id = GetInventoryItemID and GetInventoryItemID("player", slot)
            local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

            if not id or not instant then
                return nil
            end

            local _, _, _, _, _, class, subclass = instant(id)

            return class == 2 and M.lines[kinds[subclass]] or nil
        end

        -- Total stones of the tiers that count, then the best tier's name, icon, item and tooltip note.
        function M.count(line, level, maxGrace, tier)
            return tiers.counted(line, level, maxGrace, 60, tier)
        end

        return M
    end,
}
