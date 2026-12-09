-- Familiar and imbue scrolls by the level that opens them, so a reminder counts the scrolls you
-- can use: the best tier for your level plus the previous one for a few levels (see tiers).
--
-- Data: WoW Forever build 1.60.1.71139 (wago.tools ItemSparse and ItemEffect/Spell
-- descriptions). `level` is the item's RequiredLevel. An imbue line is one effect; only one
-- imbue lasts on a weapon, so an aura tracks the line you choose. Re-derive from the game data
-- if the scrolls change.
--
-- The order of `imbues` is the order of its setting in lib/setting-list.lua (a test holds them the same):
-- the code reads that choice as its position in this list.
return {
    name = "scroll-tiers",
    dependencies = { "tiers" },
    init = function(require)
        local tiers = require("tiers")
        local M = {}

        M.familiar = {
            { name = "Scroll of Rat Familiar", level = 5, ids = { 275069 }, icon = 4549169, spell = 1296202 },
            { name = "Scroll of Frog Familiar", level = 16, ids = { 277483 }, icon = 4549169, spell = 1302285 },
            { name = "Scroll of Cat Familiar", level = 25, ids = { 277493 }, icon = 4549169, spell = 1302303 },
        }

        M.imbues = {
            { name = "Fire dmg (staff)", weapon = "staff", tiers = {
                { "Lesser Flame", 5, { 274947 }, 8700, 4549170 },
                { "Flame", 25, { 277497 }, 8713, 4549170 },
                { "Greater Flame", 46, { 277500 }, 8716, 4549170 },
            } },
            { name = "Frost dmg (staff)", weapon = "staff", tiers = {
                { "Frost", 16, { 277485 }, 8709, 4549168 },
                { "Greater Frost", 46, { 277501 }, 8717, 4549168 },
            } },
            { name = "Fire resistance (staff)", weapon = "staff", tiers = {
                { "Baleflame", 16, { 277487 }, 8706, 4549170 },
            } },
            { name = "Frost resistance (staff)", weapon = "staff", tiers = {
                { "Balefrost", 25, { 277496 }, 8714, 4549168 },
            } },
            { name = "Spell hit (staff)", weapon = "staff", tiers = {
                { "Accuracy", 25, { 277494 }, 8711, 4549172 },
            } },
            { name = "Spell crit (staff)", weapon = "staff", tiers = {
                { "Precision", 46, { 277502 }, 8718, 4549172 },
            } },
            { name = "Arcane Missiles (staff)", weapon = "staff", tiers = {
                { "Striking", 16, { 277486 }, 8708, 4549172 },
            } },
            { name = "Wand speed (staff)", weapon = "staff", tiers = {
                { "Quickening", 25, { 277495 }, 8712, 4549172 },
            } },
            { name = "Spellbreak (staff)", weapon = "staff", tiers = {
                { "Spellbreak", 46, { 277503 }, 8700, 4549170 },
            } },
            { name = "Chill and freeze (dagger)", weapon = "dagger", tiers = {
                { "Chillknife", 5, { 275067 }, 8698, 4549168 },
                { "Iceknife", 16, { 277488 }, 8710, 4549168 },
            } },
            { name = "Mana restore (dagger)", weapon = "dagger", tiers = {
                { "Manablade", 25, { 277498 }, 8715, 4549172 },
            } },
            { name = "Fire Blast reset (sword)", weapon = "sword", tiers = {
                { "Spark", 16, { 277489 }, 8707, 4549170 },
            } },
        }

        -- An imbue scroll is written { name, level, ids, enchant, icon } above, its name without
        -- "Scroll of Imbue " (see tiers.named).
        for _, line in ipairs(M.imbues) do
            for _, tier in ipairs(tiers.named(line.tiers, { "name", "level", "ids", "enchant", "icon" })) do
                tier.name = "Scroll of Imbue " .. tier.name
            end
        end

        -- The dropdown's labels, in order.
        function M.imbueNames()
            local names = {}

            for i, line in ipairs(M.imbues) do
                names[i] = line.name
            end

            return names
        end

        -- The dropdown's text: the effect and weapon, then each scroll with the level that opens it,
        -- for example "Spell crit (staff): Precision 46".
        function M.imbueLabels()
            local labels = {}

            for i, line in ipairs(M.imbues) do
                local scrolls = {}

                for n, tier in ipairs(line.tiers) do
                    scrolls[n] = tier.name:gsub("^Scroll of Imbue ", "") .. " " .. tier.level
                end

                labels[i] = line.name .. ": " .. table.concat(scrolls, ", ")
            end

            return labels
        end

        function M.imbueLine(choice)
            return M.imbues[tonumber(choice) or 1] or M.imbues[1]
        end

        -- The scroll to put on the weapon you hold (`kind`: "staff", "dagger" or "sword"; nil when it is
        -- not known). The imbue you prefer comes first if you carry it and it suits the weapon; otherwise
        -- any other imbue that suits the weapon and that you carry and can use. Returns the tier, its
        -- scroll's id, the line, and whether it is the one you prefer; nil when there is none.
        function M.pick(choice, level, kind)
            local preferred = M.imbueLine(choice)
            local order = { preferred }

            for _, line in ipairs(M.imbues) do
                if line ~= preferred then
                    order[#order + 1] = line
                end
            end

            for _, line in ipairs(order) do
                if kind == nil or line.weapon == kind then
                    local tier, id = tiers.bestCarried(line.tiers, level)

                    if tier then
                        return tier, id, line, line == preferred
                    end
                end
            end

            return nil
        end

        -- Whether your level opens the first tier of the list.
        function M.usable(list, level)
            return level >= list[1].level
        end

        -- The best tier of a list you can use and are carrying: the tier and its scroll's id, or nil.
        function M.bestInBags(list, level)
            return tiers.bestCarried(list, level)
        end

        -- Whether an enchant id is one that a tier of this imbue line puts on a weapon.
        function M.isImbue(line, enchantId)
            for _, tier in ipairs(line.tiers) do
                if tier.enchant == enchantId then
                    return true
                end
            end

            return false
        end

        function M.count(list, level, maxGrace, tier)
            return tiers.counted(list, level, maxGrace, 60, tier)
        end

        return M
    end,
}
