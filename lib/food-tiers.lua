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
                    { level = 1, ids = { 3663, 5472, 5474, 5525, 6888 }, icon = 133748 }, -- Boiled Clams, Herb Baked Egg, Kaldorei Spider Kabob, Murloc Fin Soup, Roasted Kodo Meat
                    { level = 5, ids = { 5479, 5526, 12213, 250080, 263509, 268912, 268913 }, icon = 133973 }, -- Breakfast Omelette, Carrion Surprise, Clam Chowder, Crispy Lizard Tail, Expiring Crab Cake, Expiring Crocolisk Steak, Skywall Souffle
                    { level = 15, ids = { 3665, 3666, 3729, 5527, 12214 }, icon = 132835 }, -- Curiously Tasty Omelet, Goblin Deviled Clams, Gooey Spider Cake, Mystery Stew, Soothing Turtle Bisque
                    { level = 25, ids = { 6038, 12215, 250078 }, icon = 132386 }, -- Giant Clam Scorcho, Giant Scrambled Eggs, Heavy Kodo Stew
                    { level = 35, ids = { 12218, 16766, 17222 }, icon = 133948 }, -- Monster Omelet, Spider Sausage, Undermine Clam Chowder
                    { level = 45, ids = { 250068, 250081 }, icon = 651567 }, -- Clam Linguine, Savory Turtle Stew
                } },
                { name = "Intellect", tiers = {
                    { level = 1, ids = { 2682, 5477, 12224, 250079 }, icon = 133708 }, -- Cooked Crab Claw, Crispy Bat Wing, Strider Stew, Tasty Raptor Bites
                    { level = 5, ids = { 1082, 2683, 250077, 263512 }, icon = 133748 }, -- Crab Cake, Pincer Bites, Redridge Goulash, Twice-Spiced Raptor Slice
                    { level = 15, ids = { 12210 }, icon = 134006 }, -- Roast Raptor
                    { level = 25, ids = { 4457, 12216, 250073 }, icon = 133974 }, -- Barbecued Buzzard Wing, Raging Raptor Ribs, Spiced Chili Crab
                    { level = 35, ids = { 18254, 250076 }, icon = 134019 }, -- Raptor Rouladen, Runn Tum Tuber Surprise
                    { level = 45, ids = { 250066, 250067, 250075 }, icon = 350562 }, -- Bat Hachee, Prehistoric Pulled Raptor, Soaring Pamplona
                } },
                { name = "Spirit", tiers = {
                    { level = 1, ids = { 249871 }, icon = 132808 }, -- Venomous Smoothie
                    { level = 5, ids = { 249872 }, icon = 4621577 }, -- Slimy Smoothie
                    { level = 15, ids = { 249873 }, icon = 4621583 }, -- Mrrggl Smrrthle
                    { level = 25, ids = { 249874 }, icon = 4621575 }, -- Calcified Smoothie
                    { level = 35, ids = { 249875 }, icon = 4621586 }, -- Spicy Smoothie
                    { level = 45, ids = { 249876 }, icon = 4621578 }, -- Wicked Smoothie
                } },
                { name = "Spell Damage", tiers = {
                    { level = 5, ids = { 5095 }, icon = 133913 }, -- Rainbow Fin Albacore
                    { level = 10, ids = { 21072 }, icon = 133906 }, -- Smoked Sagefish
                    { level = 25, ids = { 274971 }, icon = 461131 }, -- Briny Seafood Stew
                    { level = 30, ids = { 21217 }, icon = 133907 }, -- Sagefish Delight
                    { level = 35, ids = { 6887, 13931 }, icon = 133887 }, -- Nightfin Soup, Spotted Yellowtail
                    { level = 45, ids = { 13933, 13935 }, icon = 132804 }, -- Baked Salmon, Lobster Stew
                } },
                { name = "Healing Power", tiers = {
                    { level = 1, ids = { 249865 }, icon = 132802 }, -- Peace Tea
                    { level = 5, ids = { 249866 }, icon = 132802 }, -- Royal Tea
                    { level = 15, ids = { 249867 }, icon = 132802 }, -- Root Tea
                    { level = 25, ids = { 249868 }, icon = 132802 }, -- Triage Tea
                    { level = 35, ids = { 249869 }, icon = 132802 }, -- Sunny Tea
                    { level = 45, ids = { 249870 }, icon = 132802 }, -- Sage's Tea
                } },
                { name = "Strength", tiers = {
                    { level = 1, ids = { 2681, 2888, 6890 }, icon = 133974 }, -- Beer Basted Boar Ribs, Roasted Boar Meat, Smoked Bear Meat
                    { level = 5, ids = { 724, 2687, 3220, 3726 }, icon = 133952 }, -- Big Bear Steak, Blood Sausage, Dry Pork Ribs, Goretusk Liver Pie
                    { level = 15, ids = { 2685, 5480 }, icon = 133972 }, -- Lean Venison, Succulent Pork Ribs
                    { level = 25, ids = { 250074, 274976 }, icon = 134003 }, -- Bear Brisket, Plain Ol' Paletusk
                    { level = 35, ids = { 250065 }, icon = 237335 }, -- Savory Stag Sliders
                    { level = 45, ids = { 20452, 250070, 250071 }, icon = 134020 }, -- Bear Bruscitti, Smoked Desert Dumplings, Steaming Stag Steak
                } },
                { name = "Agility", tiers = {
                    { level = 1, ids = { 2680 }, icon = 134021 }, -- Spiced Wolf Meat
                    { level = 5, ids = { 2684, 3662 }, icon = 134021 }, -- Coyote Steak, Crocolisk Steak
                    { level = 15, ids = { 1017, 3664, 3727, 12209 }, icon = 133972 }, -- Crocolisk Gumbo, Hot Lion Chops, Lean Wolf Steak, Seasoned Wolf Kabob
                    { level = 25, ids = { 3728, 13851, 20074 }, icon = 133970 }, -- Heavy Crocolisk Stew, Hot Wolf Ribs, Tasty Lion Steak
                    { level = 35, ids = { 12212, 18045, 287973 }, icon = 132804 }, -- Jungle Stew, Tender Wolf Steak
                    { level = 45, ids = { 250069, 250072 }, icon = 350563 }, -- Flank au Poivre, Swiftstrike Steak
                } },
                { name = "Attack Power", tiers = {
                    { level = 1, ids = { 787, 6290 }, icon = 133910 }, -- Brilliant Smallfish, Slitherskin Mackerel
                    { level = 5, ids = { 4592 }, icon = 133918 }, -- Longjaw Mud Snapper
                    { level = 25, ids = { 8364 }, icon = 133888 }, -- Mithril Head Trout
                    { level = 35, ids = { 13927, 13932 }, icon = 134301 }, -- Cooked Glossy Mightfish, Poached Sunscale Salmon
                    { level = 45, ids = { 13934 }, icon = 134003 }, -- Mightfish Steak
                } },
                { name = "Critical Strike", tiers = {
                    { level = 35, ids = { 13928, 13929, 287974 }, icon = 133899 }, -- Grilled Squid, Hot Smoked Bass
                } },
                { name = "Armor", tiers = {
                    { level = 35, ids = { 286152 }, icon = 133890 }, -- Plated Armorfish
                } },
                { name = "Fishing Skill", tiers = {
                    { level = 5, ids = { 5476, 6316 }, icon = 133891 }, -- Fillet of Frenzy, Loch Frenzy Delight
                    { level = 15, ids = { 4593 }, icon = 133916 }, -- Bristle Whisker Catfish
                    { level = 25, ids = { 4594 }, icon = 133890 }, -- Rockscale Cod
                    { level = 35, ids = { 13930 }, icon = 133892 }, -- Filet of Redgill
                    { level = 45, ids = { 8957 }, icon = 133908 }, -- Spinefin Halibut
                } },
            },
        }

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
        function M.count(choice, playerLevel, maxGrace)
            return tiers.count(line(choice), playerLevel, maxGrace, 60)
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
