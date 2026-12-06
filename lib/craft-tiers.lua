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
-- `camp` is the camping features you can choose between (a campfire is always put down first, so
-- it is `campfire`, not a choice). Its order is the Custom Options dropdown's and the saved choice
-- is its position, so only ever add to the end.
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

        M.camp = {
            { name = "Fish Bowl", skill = 356, tiers = { { level = 20, ids = { 279967 }, icon = 4777763 } } },
            { name = "Alchemy Laboratory", skill = 171, tiers = { { level = 300, ids = { 279990 }, icon = 4777830 } } },
            { name = "Anarchist's Workbench", skill = 202, tiers = { { level = 300, ids = { 279989 }, icon = 4624728 } } },
            { name = "Anvil", skill = 164, tiers = { { level = 140, ids = { 279988 }, icon = 1020356 } } },
            { name = "Arcane Forge", skill = 333, tiers = { { level = 300, ids = { 279987 }, icon = 3622205 } } },
            { name = "Arcane Salvager", skill = 333, tiers = { { level = 140, ids = { 279985 }, icon = 986482 } } },
            { name = "Camp Chair", skill = 393, tiers = { { level = 20, ids = { 279979 }, icon = 132761 } } },
            { name = "Camp Tent", skill = 165, tiers = { { level = 20, ids = { 279978 }, icon = 134250 } } },
            { name = "Cookie's Feast", skill = 185, tiers = { { level = 140, ids = { 279957 }, icon = 2066011 } } },
            { name = "Enchanted Lute", skill = 333, tiers = { { level = 20, ids = { 279976 }, icon = 4631367 } } },
            { name = "Faction Banner", skill = 197, tiers = { { level = 20, ids = { 279972, 279973 }, icon = 132484 } } },
            { name = "Fermenter", skill = 171, tiers = { { level = 140, ids = { 279970 }, icon = 3566827 } } },
            { name = "Field Guide", skill = 393, tiers = { { level = 140, ids = { 279969 }, icon = 133735 } } },
            { name = "First Aid Kit", skill = 129, tiers = { { level = 20, ids = { 279968 }, icon = 133681 } } },
            { name = "Fishing Hut", skill = 356, tiers = { { level = 300, ids = { 279966 }, icon = 132930 } } },
            { name = "Fishing Rack", skill = 356, tiers = { { level = 140, ids = { 279965 }, icon = 1053359 } } },
            { name = "Greenhouse", skill = 182, tiers = { { level = 140, ids = { 279964 }, icon = 134188 } } },
            { name = "Incense Candle", skill = 182, tiers = { { level = 20, ids = { 279962 }, icon = 133751 } } },
            { name = "Iron Oven", skill = 185, tiers = { { level = 300, ids = { 279982 }, icon = 629055 } } },
            { name = "Lodestone", skill = 186, tiers = { { level = 20, ids = { 279960 }, icon = 134419 } } },
            { name = "Loom", skill = 197, tiers = { { level = 300, ids = { 279959 }, icon = 2067081 } } },
            { name = "Mana Well", skill = 171, tiers = { { level = 20, ids = { 279956 }, icon = 135738 } } },
            { name = "Master Forge", skill = 164, tiers = { { level = 300, ids = { 279955 }, icon = 4374708 } } },
            { name = "Molten Foundry", skill = 186, tiers = { { level = 300, ids = { 279952 }, icon = 5931157 } } },
            { name = "Plague Doctor's Laboratory", skill = 129, tiers = { { level = 300, ids = { 279951 }, icon = 4626285 } } },
            { name = "Reagent Bot", skill = 202, tiers = { { level = 20, ids = { 279950 }, icon = 133871 } } },
            { name = "Repair Bot", skill = 202, tiers = { { level = 140, ids = { 279949 }, icon = 1336885 } } },
            { name = "Rock Garden", skill = 186, tiers = { { level = 140, ids = { 279948 }, icon = 134385 } } },
            { name = "Seed Hybridizer", skill = 182, tiers = { { level = 300, ids = { 279947 }, icon = 656440 } } },
            { name = "Sewing Machine", skill = 165, tiers = { { level = 300, ids = { 279945 }, icon = 3622223 } } },
            { name = "Sharpening Wheel", skill = 164, tiers = { { level = 20, ids = { 279944 }, icon = 135243 } } },
            { name = "Spinning Wheel", skill = 197, tiers = { { level = 140, ids = { 279943 }, icon = 4777839 } } },
            { name = "Tanning Rack", skill = 165, tiers = { { level = 125, ids = { 279941 }, icon = 4559256 } } },
            { name = "Toxin Study", skill = 129, tiers = { { level = 140, ids = { 279940 }, icon = 463860 } } },
            { name = "Trapper's Workbench", skill = 393, tiers = { { level = 300, ids = { 279938 }, icon = 5948139 } } },
        }

        -- The dropdown's labels, in order.
        function M.campNames()
            local names = {}

            for i, item in ipairs(M.camp) do
                names[i] = item.name
            end

            return names
        end

        -- What each camp item gives, for the dropdown's text only (so builds that do not format
        -- the dropdown leave it out).
        M.campInfo = {
            ["Fish Bowl"] = "+8% all stats",
            ["Alchemy Laboratory"] = "Mana regen + lab",
            ["Anarchist's Workbench"] = "Workbench",
            ["Anvil"] = "Strength + anvil",
            ["Arcane Forge"] = "Armor/stats + forge",
            ["Arcane Salvager"] = "Armor/stats + disenchant",
            ["Camp Chair"] = "+2% crit",
            ["Camp Tent"] = "Rested XP",
            ["Cookie's Feast"] = "Stamina food",
            ["Enchanted Lute"] = "+Armor, stats, resists",
            ["Faction Banner"] = "+Spirit",
            ["Fermenter"] = "Mana regen + reagents",
            ["Field Guide"] = "+2% crit + Track Beasts",
            ["First Aid Kit"] = "+Stamina",
            ["Fishing Hut"] = "+8% stats + rare fish",
            ["Fishing Rack"] = "+8% stats + fish",
            ["Greenhouse"] = "Intellect + herbs",
            ["Incense Candle"] = "+Intellect",
            ["Iron Oven"] = "Advanced cooking",
            ["Lodestone"] = "+melee AP",
            ["Loom"] = "Spirit + loom",
            ["Mana Well"] = "+mana regen",
            ["Master Forge"] = "Strength + forge",
            ["Molten Foundry"] = "Melee AP + foundry",
            ["Plague Doctor's Laboratory"] = "Stamina + pots",
            ["Reagent Bot"] = "Reagent vendor",
            ["Repair Bot"] = "Repair vendor",
            ["Rock Garden"] = "Melee AP + nodes",
            ["Seed Hybridizer"] = "Intellect + seeds",
            ["Sewing Machine"] = "Rested XP + sewing",
            ["Sharpening Wheel"] = "+Strength",
            ["Spinning Wheel"] = "Spirit + reagents",
            ["Tanning Rack"] = "Rested XP + reagents",
            ["Toxin Study"] = "Stamina + pots",
            ["Trapper's Workbench"] = "+2% crit + trap",
        }

        -- The dropdown's text, kept short so it fits: what the item gives, then the profession that
        -- makes it and the skill it needs, for example "Fish Bowl: +8% all stats (Fishing 20)".
        function M.campLabels()
            local labels = {}

            for i, item in ipairs(M.camp) do
                labels[i] = item.name .. ": " .. M.campInfo[item.name] .. " (" .. skills.names[item.skill] .. " "
                    .. item.tiers[1].level .. ")"
            end

            return labels
        end

        function M.campLine(choice)
            return M.camp[tonumber(choice) or 1] or M.camp[1]
        end

        -- The bombs to count by what you want most from them: how long they stun, how much damage they
        -- do, or how wide the blast is. A tier that is worse at that than an earlier one is left out (a
        -- tie keeps the later tier), so "the best bomb you can use" is the best at what you chose. The
        -- dropdown stores the position, so only ever add to the end.
        M.bombFocus = { "Longest stun", "Most damage", "Largest blast radius" }

        local measures = { "stun", "damage", "radius" }

        function M.bombs(choice)
            local line = M.lines.bombs
            local measure = measures[tonumber(choice) or 1] or measures[1]
            local kept, most = {}, 0

            for _, tier in ipairs(line.tiers) do
                if tier[measure] >= most then
                    kept[#kept + 1], most = tier, tier[measure]
                end
            end

            return { skill = line.skill, tiers = kept }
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
            for _, tier in ipairs(M.camp[1].tiers) do
                for _, item in ipairs(tier.ids) do
                    if item == id then
                        return true
                    end
                end
            end

            return false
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

            return stock.update(allstates, th, count, IsResting(), name, icon, { itemId = id, note = note })
        end

        return M
    end,
}
