-- Consumables you can only use with a profession rank, in tiers by the rank that opens them, so
-- a reminder counts what you can use now (the best tier plus the previous one for a while, see
-- tiers). Grace is in skill points here and falls to nothing at rank 300.
--
-- Data: WoW Forever build 1.60.1.71139 (wago.tools ItemSparse, Item, ItemEffect, Spell). `level`
-- is the item's RequiredSkillRank, `skill` its RequiredSkill. Bombs are the ones that stun (`stun` is
-- seconds, `damage` the average hit and `radius` yards, all from the bomb's own spell);
-- target dummies are the three dummies; the camp items are the campfire kits and every camping
-- feature that needs a campfire. Re-derive from the game data if the items change.
--
-- `camp` is the camping features you can choose between, one line per profession (a campfire is
-- always put down first, so it is `campfire`, not a choice).
return {
    name = "craft-tiers",
    dependencies = { "skills", "stock", "tiers" },
    init = function(require)
        local skills = require("skills")
        local tiers = require("tiers")
        local M = {}

        M.top = 300

        M.lines = {
            bombs = {
                skill = 202,
                tiers = {
                    { name = "Rough Copper Bomb", stun = 1, damage = 25, radius = 3, level = 30, ids = { 4360 }, icon = 133717 },
                    { name = "Large Copper Bomb", stun = 1, damage = 50, radius = 5, level = 105, ids = { 4370 }, icon = 133709 },
                    { name = "Small Bronze Bomb", stun = 2, damage = 85, radius = 3, level = 120, ids = { 4374 }, icon = 133717 },
                    { name = "Big Bronze Bomb", stun = 2, damage = 100, radius = 5, level = 140, ids = { 4380 }, icon = 133713 },
                    { name = "Iron Grenade", stun = 3, damage = 175, radius = 3, level = 175, ids = { 4390 }, icon = 133716 },
                    { name = "Big Iron Bomb", stun = 3, damage = 175, radius = 5, level = 190, ids = { 4394 }, icon = 133709 },
                    { name = "Mithril Frag Bomb", stun = 2, damage = 175, radius = 8, level = 205, ids = { 10514 }, icon = 133710 },
                    { name = "The Big One", stun = 5, damage = 400, radius = 10, level = 225, ids = { 10586 }, icon = 133712 },
                    { name = "Hi-Explosive Bomb", stun = 3, damage = 300, radius = 3, level = 235, ids = { 10562 }, icon = 133715 },
                    { name = "Thorium Grenade", stun = 3, damage = 400, radius = 3, level = 260, ids = { 15993 }, icon = 133716 },
                    { name = "Dark Iron Bomb", stun = 4, damage = 450, radius = 5, level = 285, ids = { 16005 }, icon = 133713 },
                },
            },
            dummies = {
                skill = 202,
                tiers = {
                    { name = "Target Dummy", level = 85, ids = { 4366 }, icon = 132766 },
                    { name = "Advanced Target Dummy", level = 185, ids = { 4392 }, icon = 132765 },
                    { name = "Masterwork Target Dummy", level = 275, ids = { 16023 }, icon = 132762 },
                },
            },
        }

        -- The campfire kits: always put down first, so not a choice in the dropdown below.
        M.campfire = { name = "Campfire", skill = 185, tiers = {
            { name = "Basic Campfire Kit", level = 1, ids = { 279981 }, icon = 7808148 },
            { name = "Journeyman Campfire Kit", level = 90, ids = { 279961 }, icon = 7808148 },
            { name = "Expert Campfire Kit", level = 220, ids = { 279974 }, icon = 7808148 },
        } }

        -- The camp items by the profession that makes them, in tiers by the skill that opens them
        -- (Fish Bowl, Fishing Rack, Fishing Hut), like any reminder's line: a better one you carry
        -- counts, and the tooltip lists them all with what each gives (`bonus`). In the order of
        -- the setting's values in lib/setting-list.lua (a test holds them the same), which the code
        -- reads as a position in this list.
        local function camp(name, skill, list)
            local line = { name = name, skill = skill, tiers = {} }

            for i = 1, #list, 5 do
                line.tiers[#line.tiers + 1] = { name = list[i], level = list[i + 1], ids = list[i + 2],
                                                icon = list[i + 3], bonus = list[i + 4] }
            end

            return line
        end

        M.camp = {
            camp("Alchemy", 171, {
                "Mana Well", 20, { 279956 }, 135738, "+mana regen",
                "Fermenter", 140, { 279970 }, 3566827, "Mana regen + reagents",
                "Alchemy Laboratory", 300, { 279990 }, 4777830, "Mana regen + lab" }),
            camp("Blacksmithing", 164, {
                "Sharpening Wheel", 20, { 279944 }, 135243, "+Strength",
                "Anvil", 140, { 279988 }, 1020356, "Strength + anvil",
                "Master Forge", 300, { 279955 }, 4374708, "Strength + forge" }),
            camp("Cooking", 185, {
                "Cookie's Feast", 140, { 279957 }, 2066011, "Stamina food",
                "Iron Oven", 300, { 279982 }, 629055, "Advanced cooking" }),
            camp("Enchanting", 333, {
                "Enchanted Lute", 20, { 279976 }, 4631367, "+Armor, stats, resists",
                "Arcane Salvager", 140, { 279985 }, 986482, "Armor/stats + disenchant",
                "Arcane Forge", 300, { 279987 }, 3622205, "Armor/stats + forge" }),
            camp("Engineering", 202, {
                "Reagent Bot", 20, { 279950 }, 133871, "Reagent vendor",
                "Repair Bot", 140, { 279949 }, 1336885, "Repair vendor",
                "Anarchist's Workbench", 300, { 279989 }, 4624728, "Workbench" }),
            camp("First Aid", 129, {
                "First Aid Kit", 20, { 279968 }, 133681, "+Stamina",
                "Toxin Study", 140, { 279940 }, 463860, "Stamina + pots",
                "Plague Doctor's Laboratory", 300, { 279951 }, 4626285, "Stamina + pots" }),
            camp("Fishing", 356, {
                "Fish Bowl", 20, { 279967 }, 4777763, "+8% all stats",
                "Fishing Rack", 140, { 279965 }, 1053359, "+8% stats + fish",
                "Fishing Hut", 300, { 279966 }, 132930, "+8% stats + rare fish" }),
            camp("Herbalism", 182, {
                "Incense Candle", 20, { 279962 }, 133751, "+Intellect",
                "Greenhouse", 140, { 279964 }, 134188, "Intellect + herbs",
                "Seed Hybridizer", 300, { 279947 }, 656440, "Intellect + seeds" }),
            camp("Leatherworking", 165, {
                "Camp Tent", 20, { 279978 }, 134250, "Rested XP",
                "Tanning Rack", 125, { 279941 }, 4559256, "Rested XP + reagents",
                "Sewing Machine", 300, { 279945 }, 3622223, "Rested XP + sewing" }),
            camp("Mining", 186, {
                "Lodestone", 20, { 279960 }, 134419, "+melee AP",
                "Rock Garden", 140, { 279948 }, 134385, "Melee AP + nodes",
                "Molten Foundry", 300, { 279952 }, 5931157, "Melee AP + foundry" }),
            camp("Skinning", 393, {
                "Camp Chair", 20, { 279979 }, 132761, "+2% crit",
                "Field Guide", 140, { 279969 }, 133735, "+2% crit + Track Beasts",
                "Trapper's Workbench", 300, { 279938 }, 5948139, "+2% crit + trap" }),
            camp("Tailoring", 197, {
                "Faction Banner", 20, { 279972, 279973 }, 132484, "+Spirit",
                "Spinning Wheel", 140, { 279943 }, 4777839, "Spirit + reagents",
                "Loom", 300, { 279959 }, 2067081, "Spirit + loom" }),
        }

        -- Fishing's: the camp item when the choice is unknown.
        local FISHING = 7

        -- The dropdown's labels, in order: the profession, then its camp items, for example
        -- "Fishing: Fish Bowl, Fishing Rack, Fishing Hut".
        function M.campLabels()
            local labels = {}

            for i, line in ipairs(M.camp) do
                local names = {}

                for j, tier in ipairs(line.tiers) do
                    names[j] = tier.name
                end

                labels[i] = line.name .. ": " .. table.concat(names, ", ")
            end

            return labels
        end

        -- The camp line chosen (by its position; Fishing's when unknown).
        function M.campLine(choice)
            return M.camp[tonumber(choice) or FISHING] or M.camp[FISHING]
        end

        -- The bombs to count by what you want most from them: how long they stun, how much damage they
        -- do, or how wide the blast is. A tier that is worse at that than an earlier one is left out (a
        -- tie keeps the later tier), so "the best bomb you can use" is the best at what you chose. The
        -- dropdown stores the position, so only ever add to the end.
        M.bombFocus = { "Longest stun", "Most damage", "Largest blast radius" }

        local measures = { "stun", "damage", "radius" }

        local kept = {}

        -- The same table for the same choice, so a reminder's state does not change every time.
        function M.bombs(choice)
            local line = M.lines.bombs
            local measure = measures[tonumber(choice) or 1] or measures[1]

            if kept[measure] then
                return kept[measure]
            end

            local list, most = {}, 0

            for _, tier in ipairs(line.tiers) do
                if tier[measure] >= most then
                    list[#list + 1], most = tier, tier[measure]
                end
            end

            kept[measure] = { skill = line.skill, tiers = list }

            return kept[measure]
        end

        -- Whether your rank is high enough for the line's first tier. An unknown rank (nil: no
        -- skill list to read) is not: a reminder would offer items you cannot use (see skills).
        function M.usable(line, rank)
            return rank ~= nil and rank >= line.tiers[1].level
        end

        -- The best item of the line you can use and are carrying: its id, or nil. Without `rank` it
        -- is your rank in the line's profession (none: nothing is usable), and the top rank only
        -- where the game has no profession list to ask.
        function M.bestInBags(line, rank)
            local _, id = tiers.bestCarried(line.tiers, rank or skills.rank(line.skill) or M.top)

            return id
        end

        -- Whether an item id is the Fish Bowl.
        function M.isFishBowl(id)
            return id == M.camp[FISHING].tiers[1].ids[1]
        end

        -- The camp items you carry: the item id of each camp line you hold something of.
        function M.carriedCamp()
            local ids = {}

            for _, line in ipairs(M.camp) do
                local id = M.bestInBags(line)

                if id then
                    ids[#ids + 1] = id
                end
            end

            return ids
        end

        -- Count the line's items that count at this rank: total, best tier's name, icon.
        function M.count(line, rank, maxGrace)
            return tiers.count(line.tiers, rank or M.top, maxGrace, M.top)
        end

        -- The reminder for a line (see stock): nothing while your rank is too low for its first
        -- tier, else what you carry of the tiers that count at your rank.
        function M.remind(allstates, config, line)
            local stock = require("stock")
            local th = stock.read(config)
            local rank = skills.rank(line.skill)

            if not M.usable(line, rank) then
                return stock.hide(allstates)
            end

            local count, name, icon, id, note

            -- A reminder with a "Tier to stock" setting asks for a cheaper tier than the best.
            if th.tier then
                count, name, icon, id, note = tiers.stocked(line.tiers, rank or M.top, th.grace, M.top, th.tier)
            else
                count, name, icon, id, note = M.count(line, rank, th.grace)
            end

            return stock.update(allstates, th, count, stock.inTown(), name, icon, { itemId = id, note = note })
        end

        return M
    end,
}
