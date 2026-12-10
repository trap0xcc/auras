-- A hunter's arrows and bullets from the vendors, by the character level that opens each (the
-- crafted Thorium ones last). Which line counts follows the ranged weapon: a bow or crossbow shoots
-- arrows, a gun bullets. A reminder counts the best ammo you can use plus the previous one for a
-- while (see tiers).
--
-- Data: classic's item ids and required levels; not yet checked against WoW Forever's game data.
return {
    name = "ammo-tiers",
    dependencies = { "tiers" },
    init = function(require)
        local tiers = require("tiers")
        local M = {}

        M.lines = {
            arrows = {
                { name = "Rough Arrow", level = 1, ids = { 2512 }, icon = 132382 },
                { name = "Sharp Arrow", level = 10, ids = { 2515 }, icon = 132382 },
                { name = "Razor Arrow", level = 25, ids = { 3030 }, icon = 132382 },
                { name = "Jagged Arrow", level = 40, ids = { 11285 }, icon = 132382 },
                { name = "Thorium Headed Arrow", level = 52, ids = { 18042 }, icon = 132382 },
            },
            bullets = {
                { name = "Light Shot", level = 1, ids = { 2516 }, icon = 132384 },
                { name = "Heavy Shot", level = 10, ids = { 2519 }, icon = 132384 },
                { name = "Solid Shot", level = 25, ids = { 3033 }, icon = 132384 },
                { name = "Accurate Slugs", level = 40, ids = { 11284 }, icon = 132384 },
                { name = "Thorium Shells", level = 52, ids = { 15997 }, icon = 132384 },
            },
        }

        -- The weapon subclasses (item class 2) that shoot each line.
        local shoots = { [2] = "arrows", [18] = "arrows", [3] = "bullets" }

        -- The line the ranged weapon (slot 18) shoots, or nil: none worn, or a thrown weapon or wand.
        -- NOT VERIFIED IN THE CLIENT: reads the item's class and subclass through GetItemInfoInstant.
        function M.line()
            local id = GetInventoryItemID and GetInventoryItemID("player", 18)
            local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant

            if not id or not instant then
                return nil
            end

            local _, _, _, _, _, class, subclass = instant(id)

            return class == 2 and M.lines[shoots[subclass]] or nil
        end

        -- Total ammo of the tiers that count, then the best tier's name, icon, item and tooltip note.
        function M.count(line, level, maxGrace, tier)
            return tiers.counted(line, level, maxGrace, 60, tier)
        end

        return M
    end,
}
