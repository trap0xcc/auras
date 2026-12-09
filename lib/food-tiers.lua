-- Buff ("well fed") foods by the stat they give, in tiers by the level that opens them, so a
-- "low buff food" reminder counts the food that is worth eating at your level for the stat you
-- picked: the best tier you can use plus the previous tier for a few levels (see tiers).
--
-- Data: WoW Forever build 1.60.1.71139 (wago.tools ItemSparse, Item, ItemEffect, SpellName and
-- Spell). A food is listed under the stat its "well fed" description names. A tier is every food
-- of one stat that opens at the same level; a level-1 variant of a food that has a higher-level
-- twin of the same name joins the twin's tier. Holiday foods and foods whose buff is not one of
-- the stats below are left out. Re-derive the table from the game data if the foods change.
--
-- The order of `categories` is the order of its setting in lib/setting-list.lua (a test holds them the same):
-- the code reads that choice as its position in this list.
return {
    name = "food-tiers",
    dependencies = { "tiers" },
    init = function(require)
        local tiers = require("tiers")
        local M = {
            categories = {
                { name = "Stamina", tiers = {
                    { 1, { 3663, 5472, 5474, 5525, 6888 }, 133748 }, -- Boiled Clams, Herb Baked Egg, Kaldorei Spider Kabob, Murloc Fin Soup, Roasted Kodo Meat
                    { 5, { 5479, 5526, 12213, 250080, 263509, 268912, 268913 }, 133973 }, -- Breakfast Omelette, Carrion Surprise, Clam Chowder, Crispy Lizard Tail, Expiring Crab Cake, Expiring Crocolisk Steak, Skywall Souffle
                    { 15, { 3665, 3666, 3729, 5527, 12214 }, 132835 }, -- Curiously Tasty Omelet, Goblin Deviled Clams, Gooey Spider Cake, Mystery Stew, Soothing Turtle Bisque
                    { 25, { 6038, 12215, 250078 }, 132386 }, -- Giant Clam Scorcho, Giant Scrambled Eggs, Heavy Kodo Stew
                    { 35, { 12218, 16766, 17222 }, 133948 }, -- Monster Omelet, Spider Sausage, Undermine Clam Chowder
                    { 45, { 250068, 250081 }, 651567 }, -- Clam Linguine, Savory Turtle Stew
                } },
                { name = "Intellect", tiers = {
                    { 1, { 2682, 5477, 12224, 250079 }, 133708 }, -- Cooked Crab Claw, Crispy Bat Wing, Strider Stew, Tasty Raptor Bites
                    { 5, { 1082, 2683, 250077, 263512 }, 133748 }, -- Crab Cake, Pincer Bites, Redridge Goulash, Twice-Spiced Raptor Slice
                    { 15, { 12210 }, 134006 }, -- Roast Raptor
                    { 25, { 4457, 12216, 250073 }, 133974 }, -- Barbecued Buzzard Wing, Raging Raptor Ribs, Spiced Chili Crab
                    { 35, { 18254, 250076 }, 134019 }, -- Raptor Rouladen, Runn Tum Tuber Surprise
                    { 45, { 250066, 250067, 250075 }, 350562 }, -- Bat Hachee, Prehistoric Pulled Raptor, Soaring Pamplona
                } },
                { name = "Spirit", tiers = {
                    { 1, { 249871 }, 132808 }, -- Venomous Smoothie
                    { 5, { 249872 }, 4621577 }, -- Slimy Smoothie
                    { 15, { 249873 }, 4621583 }, -- Mrrggl Smrrthle
                    { 25, { 249874 }, 4621575 }, -- Calcified Smoothie
                    { 35, { 249875 }, 4621586 }, -- Spicy Smoothie
                    { 45, { 249876 }, 4621578 }, -- Wicked Smoothie
                } },
                { name = "Spell Damage", tiers = {
                    { 5, { 5095 }, 133913 }, -- Rainbow Fin Albacore
                    { 10, { 21072 }, 133906 }, -- Smoked Sagefish
                    { 25, { 274971 }, 461131 }, -- Briny Seafood Stew
                    { 30, { 21217 }, 133907 }, -- Sagefish Delight
                    { 35, { 6887, 13931 }, 133887 }, -- Nightfin Soup, Spotted Yellowtail
                    { 45, { 13933, 13935 }, 132804 }, -- Baked Salmon, Lobster Stew
                } },
                { name = "Healing Power", tiers = {
                    { 1, { 249865 }, 132802 }, -- Peace Tea
                    { 5, { 249866 }, 132802 }, -- Royal Tea
                    { 15, { 249867 }, 132802 }, -- Root Tea
                    { 25, { 249868 }, 132802 }, -- Triage Tea
                    { 35, { 249869 }, 132802 }, -- Sunny Tea
                    { 45, { 249870 }, 132802 }, -- Sage's Tea
                } },
                { name = "Strength", tiers = {
                    { 1, { 2681, 2888, 6890 }, 133974 }, -- Beer Basted Boar Ribs, Roasted Boar Meat, Smoked Bear Meat
                    { 5, { 724, 2687, 3220, 3726 }, 133952 }, -- Big Bear Steak, Blood Sausage, Dry Pork Ribs, Goretusk Liver Pie
                    { 15, { 2685, 5480 }, 133972 }, -- Lean Venison, Succulent Pork Ribs
                    { 25, { 250074, 274976 }, 134003 }, -- Bear Brisket, Plain Ol' Paletusk
                    { 35, { 250065 }, 237335 }, -- Savory Stag Sliders
                    { 45, { 20452, 250070, 250071 }, 134020 }, -- Bear Bruscitti, Smoked Desert Dumplings, Steaming Stag Steak
                } },
                { name = "Agility", tiers = {
                    { 1, { 2680 }, 134021 }, -- Spiced Wolf Meat
                    { 5, { 2684, 3662 }, 134021 }, -- Coyote Steak, Crocolisk Steak
                    { 15, { 1017, 3664, 3727, 12209 }, 133972 }, -- Crocolisk Gumbo, Hot Lion Chops, Lean Wolf Steak, Seasoned Wolf Kabob
                    { 25, { 3728, 13851, 20074 }, 133970 }, -- Heavy Crocolisk Stew, Hot Wolf Ribs, Tasty Lion Steak
                    { 35, { 12212, 18045, 287973 }, 132804 }, -- Jungle Stew, Tender Wolf Steak
                    { 45, { 250069, 250072 }, 350563 }, -- Flank au Poivre, Swiftstrike Steak
                } },
                { name = "Attack Power", tiers = {
                    { 1, { 787, 6290 }, 133910 }, -- Brilliant Smallfish, Slitherskin Mackerel
                    { 5, { 4592 }, 133918 }, -- Longjaw Mud Snapper
                    { 25, { 8364 }, 133888 }, -- Mithril Head Trout
                    { 35, { 13927, 13932 }, 134301 }, -- Cooked Glossy Mightfish, Poached Sunscale Salmon
                    { 45, { 13934 }, 134003 }, -- Mightfish Steak
                } },
                { name = "Critical Strike", tiers = {
                    { 35, { 13928, 13929, 287974 }, 133899 }, -- Grilled Squid, Hot Smoked Bass
                } },
                { name = "Armor", tiers = {
                    { 35, { 286152 }, 133890 }, -- Plated Armorfish
                } },
                { name = "Fishing Skill", tiers = {
                    { 5, { 5476, 6316 }, 133891 }, -- Fillet of Frenzy, Loch Frenzy Delight
                    { 15, { 4593 }, 133916 }, -- Bristle Whisker Catfish
                    { 25, { 4594 }, 133890 }, -- Rockscale Cod
                    { 35, { 13930 }, 133892 }, -- Filet of Redgill
                    { 45, { 8957 }, 133908 }, -- Spinefin Halibut
                } },
            },
        }

        -- A tier is written { level, ids, icon } above (see tiers.named).
        for _, category in ipairs(M.categories) do
            tiers.named(category.tiers, { "level", "ids", "icon" })
        end

        -- The dropdown's labels, in order.
        function M.names()
            local names = {}

            for i, category in ipairs(M.categories) do
                names[i] = category.name
            end

            return names
        end

        local function line(choice)
            local category = M.categories[tonumber(choice) or 1] or M.categories[1]
            local list = {}

            for i, tier in ipairs(category.tiers) do
                list[i] = { name = nil, level = tier.level, ids = tier.ids, icon = tier.icon }
            end

            return list
        end

        -- Count the foods that count for `choice` (a dropdown position) at this level.
        function M.count(choice, playerLevel, maxGrace, tier)
            return tiers.counted(line(choice), playerLevel, maxGrace, 60, tier)
        end

        -- The food to eat now: the item you hold most of in the best tier you can use that you carry.
        function M.bestInBags(choice, playerLevel)
            local _, id = tiers.bestCarried(line(choice), playerLevel)

            return id
        end

        function M.active(choice, playerLevel, maxGrace)
            return tiers.active(line(choice), playerLevel, maxGrace, 60)
        end

        return M
    end,
}
