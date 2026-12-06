-- Elixirs, stat scrolls and flasks, as "lines": the items of one line give the same kind of bonus, so
-- they replace each other, and you use the best one you can. Items of different lines can be up at the
-- same time. A reminder (the Elixirs and Scrolls auras, and Flasks) follows one line, chosen in its
-- Custom Options; a line has a kind (elixir, scroll or flask).
-- The Elixir and Scroll buff icons follow no line: they offer whatever you carry (`offers`).
--
-- From WoW Forever 1.60.1.71139 item data (ItemSparse, ItemEffect; the buff is the item's spell), written
-- by tools/gamedata/consumable-lines.lua, which holds the choice of what belongs to which line. The
-- game data has no Battle or Guardian classes, and it does not say what stacks: the lines follow the
-- original game's rule of one elixir per kind of bonus, which players report still holds, and one flask
-- at a time.
--
-- Seen in the client (2026-12-05, low-level items): elixirs of different lines stack (health with
-- armor, spirit with mana regeneration, arcane power with fire power); within a line the stronger
-- replaces the weaker and the weaker is refused; different scrolls stack with each other; and an
-- elixir and a scroll of the same stat do NOT stack (spirit, armor: the newer replaces the other), so
-- such lines share a `family`. The stamina scroll and the health elixir are different bonuses and
-- stack. The intellect elixirs do not add to a mage's Arcane Intellect, which the dropdown says. The
-- buff spell ids below were confirmed for the items tried. Left out: elixirs that mix two stats (Sages, Brute Force, Ferocity, Cunning, Phalanx,
-- Wicked Regeneration), the "Endless" ones, draughts, and anything that is not a lasting buff.
--
-- A tier is the tiers library's: { level (required level), ids } plus `spells` (the buffs its items
-- give) and, for the tooltip, `bonus` (what the buff does) and `minutes`; the table writes each as a
-- short list (level, ids, spells, amount or bonus, minutes, extra) that is named when the library loads; its name is the game's name of the item, written here only as a comment above it to keep
-- the built auras small. Tiers are weakest first; the order of the lines in `M.lines` is the
-- dropdowns' (elixirs and scrolls in one, flasks in another), and a saved choice is a position in it, so
-- an elixir or scroll line is only ever added after the last scroll line, and a flask after the last flask.
return {
    name = "consumable-lines",
    dependencies = { "player-state", "tiers" },
    init = function(require)
        local tiers, player = require("tiers"), require("player-state")
        local M = {}

        M.lines = {
            { kind = "elixir", gives = "spell damage", label = "Elixir: spell power (Arcane)", tiers = {
                -- Minor Arcane Elixir
                {1, {247754}, {1245244}, 5, 30},
                -- Lesser Arcane Elixir
                {25, {250342, 217398}, {1250971, 439959}, 15, 30},
                -- Arcane Elixir
                {37, {9155}, {11390}, 20, 30},
                -- Greater Arcane Elixir
                {47, {13454}, {17539}, 35, 60},
            } },
            { kind = "elixir", gives = "fire spell damage", label = "Elixir: fire power", tiers = {
                -- Elixir of Fire Power
                {18, {6373}, {7844}, 10, 30},
            } },
            { kind = "elixir", gives = "frost spell damage", label = "Elixir: frost power", tiers = {
                -- Elixir of Frost Power
                {28, {17708}, {21920}, 15, 30},
            } },
            { kind = "elixir", gives = "shadow spell damage", label = "Elixir: shadow power", tiers = {
                -- Elixir of Shadow Power
                {40, {9264}, {11474}, 40, 30},
            } },
            { kind = "elixir", gives = "holy spell damage", label = "Elixir: holy power", tiers = {
                -- Elixir of Holy Power
                {40, {21546}, {1310077}, 40, 30},
            } },
            { kind = "elixir", gives = "nature spell damage", label = "Elixir: nature power", tiers = {
                -- Elixir of Nature Power
                {55, {250343}, {1250972}, 40, 30},
            } },
            { kind = "elixir", gives = "healing", label = "Elixir: healing power (Cleric's)", tiers = {
                -- Minor Cleric's Elixir
                {5, {250330}, {1250922}, 10, 30},
                -- Lesser Cleric's Elixir
                {25, {250331}, {1250924}, 20, 30},
                -- Cleric's Elixir
                {45, {250332}, {1250925}, 30, 30},
                -- Greater Cleric's Elixir
                {55, {250333}, {1250926}, 40, 30},
            } },
            { kind = "elixir", family = "intellect", gives = "intellect", label = "Elixir: intellect (not with Scroll of Intellect or Arcane Intellect)", tiers = {
                -- Elixir of Wisdom
                {10, {3383}, {3166}, 3, 30},
                -- Elixir of Lesser Intellect
                {25, {250353}, {1250988}, 6, 30},
                -- Elixir of Intellect
                {45, {250354}, {1250989}, 10, 30},
                -- Elixir of Greater Intellect
                {37, {9179}, {11396}, 25, 60},
                -- Elixir of the Owl
                {55, {250337}, {1250940}, 25, 30, "+2% crit"},
            } },
            { kind = "elixir", family = "spirit", gives = "spirit", label = "Elixir: spirit (not with Scroll of Spirit)", tiers = {
                -- Elixir of Minor Spirit
                {5, {250344}, {1250974}, 3, 30},
                -- Elixir of Lesser Spirit
                {25, {250345}, {1250976}, 6, 30},
                -- Elixir of Spirit
                {45, {250346}, {1250978}, 10, 30},
                -- Elixir of Greater Spirit
                {55, {250347}, {1250979}, 18, 30},
                -- Elixir of the Whale
                {55, {250348, 250338}, {1250981, 1250941}, 25, 30, "+2% crit"},
            } },
            { kind = "elixir", gives = "mana per 5 sec", label = "Elixir: mana regeneration (Mageblood)", tiers = {
                -- Minor Mageblood Elixir
                {5, {250339}, {1250942}, 3, 30},
                -- Lesser Mageblood Elixir
                {25, {250340}, {1250944}, 6, 30},
                -- Mageblood Elixir
                {40, {20007}, {24363}, 12, 60},
                -- Greater Mageblood Elixir
                {55, {250341}, {1250948}, 20, 30},
            } },
            { kind = "elixir", gives = "health", label = "Elixir: health (Fortitude)", tiers = {
                -- Elixir of Minor Fortitude
                {2, {2458}, {2378}, 27, 60},
                -- Elixir of Lesser Fortitude
                {25, {3825}, {3593}, 120, 60},
                -- Elixir of Fortitude
                {45, {250334}, {1250928}, 200, 30},
                -- Elixir of Greater Fortitude
                {55, {250335}, {1250931}, 400, 30},
            } },
            { kind = "elixir", family = "armor", gives = "armor", label = "Elixir: armor (Defense; not with Scroll of Protection)", tiers = {
                -- Elixir of Minor Defense
                {1, {5997}, {673}, 50, 60},
                -- Elixir of Lesser Defense
                {16, {3389}, {3220}, 150, 60},
                -- Elixir of Defense
                {29, {8951}, {11349}, 250, 60},
                -- Elixir of Greater Defense
                {43, {13445}, {11348}, 450, 60},
            } },
            { kind = "elixir", gives = "health per 5 sec", label = "Elixir: health regeneration (Troll's Blood)", tiers = {
                -- Minor Troll's Blood Elixir
                {1, {3382}, {3219}, 2, 60},
                -- Lesser Troll's Blood Elixir
                {15, {3388}, {3222}, 6, 60},
                -- Troll's Blood Elixir
                {26, {3826}, {3223}, 12, 60},
                -- Major Troll's Blood Elixir
                {53, {20004}, {24361}, 20, 60},
            } },
            { kind = "elixir", family = "agility", gives = "agility", label = "Elixir: agility (not with Scroll of Agility)", tiers = {
                -- Elixir of Minor Agility
                {2, {2457}, {2374}, 4, 60},
                -- Elixir of Lesser Agility
                {18, {3390}, {3160}, 8, 60},
                -- Elixir of Agility
                {27, {8949}, {11328}, 15, 60},
                -- Elixir of Greater Agility
                {38, {9187}, {11334}, 25, 60},
                -- Elixir of the Mongoose
                {46, {13452}, {17538}, 25, 30, "+2% crit"},
            } },
            { kind = "elixir", family = "strength", gives = "strength", label = "Elixir: strength (not with Scroll of Strength)", tiers = {
                -- Elixir of Minor Strength
                {1, {2454}, {2367}, 4, 60},
                -- Elixir of Ogre Strength
                {20, {3391}, {3164}, 8, 60},
                -- Elixir of Strength
                {45, {250349}, {1250984}, 10, 30},
                -- Elixir of Greater Strength
                {48, {9206}, {11405}, 25, 60},
                -- Elixir of the Grizzly
                {55, {250351}, {1250986}, 25, 30, "+2% crit"},
            } },
            { kind = "scroll", family = "intellect", gives = "intellect", label = "Scroll of Intellect (not with intellect elixirs or Arcane Intellect)", tiers = {
                -- Scroll of Intellect
                {5, {955}, {8096}, 4, 30},
                -- Scroll of Intellect II
                {20, {2290}, {8097}, 8, 30},
                -- Scroll of Intellect III
                {35, {4419}, {8098}, 12, 30},
                -- Scroll of Intellect IV
                {50, {10308}, {12176}, 16, 30},
            } },
            { kind = "scroll", family = "stamina", gives = "stamina", label = "Scroll of Stamina", tiers = {
                -- Scroll of Stamina
                {5, {1180}, {8099}, 4, 30},
                -- Scroll of Stamina II
                {20, {1711}, {8100}, 8, 30},
                -- Scroll of Stamina III
                {35, {4422}, {8101}, 12, 30},
                -- Scroll of Stamina IV
                {50, {10307}, {12178}, 16, 30},
            } },
            { kind = "scroll", family = "spirit", gives = "spirit", label = "Scroll of Spirit (not with spirit elixirs)", tiers = {
                -- Scroll of Spirit
                {1, {1181}, {8112}, 3, 30},
                -- Scroll of Spirit II
                {15, {1712}, {8113}, 7, 30},
                -- Scroll of Spirit III
                {30, {4424}, {8114}, 11, 30},
                -- Scroll of Spirit IV
                {45, {10306}, {12177}, 15, 30},
            } },
            { kind = "scroll", family = "armor", gives = "armor", label = "Scroll of Protection (armor; not with Defense elixirs)", tiers = {
                -- Scroll of Protection
                {1, {3013}, {8091}, 60, 30},
                -- Scroll of Protection II
                {15, {1478}, {8094}, 120, 30},
                -- Scroll of Protection III
                {30, {4421}, {8095}, 180, 30},
                -- Scroll of Protection IV
                {45, {10305}, {12175}, 240, 30},
            } },
            { kind = "scroll", family = "agility", gives = "agility", label = "Scroll of Agility (not with agility elixirs)", tiers = {
                -- Scroll of Agility
                {10, {3012}, {8115}, 5, 30},
                -- Scroll of Agility II
                {25, {1477}, {8116}, 9, 30},
                -- Scroll of Agility III
                {40, {4425}, {8117}, 13, 30},
                -- Scroll of Agility IV
                {55, {10309}, {12174}, 17, 30},
            } },
            { kind = "scroll", family = "strength", gives = "strength", label = "Scroll of Strength (not with strength elixirs)", tiers = {
                -- Scroll of Strength
                {10, {954}, {8118}, 5, 30},
                -- Scroll of Strength II
                {25, {2289}, {8119}, 9, 30},
                -- Scroll of Strength III
                {40, {4426}, {8120}, 13, 30},
                -- Scroll of Strength IV
                {55, {10310}, {12179}, 17, 30},
            } },
            { kind = "flask", label = "Flask of Supreme Power (spell damage)", tiers = {
                -- Flask of Supreme Power
                {50, {13512}, {17628}, "+150 spell damage", 120},
            } },
            { kind = "flask", label = "Flask of Distilled Wisdom (mana)", tiers = {
                -- Flask of Distilled Wisdom
                {50, {13511}, {17627}, "+2000 mana", 120},
            } },
            { kind = "flask", label = "Flask of the Titans (health)", tiers = {
                -- Flask of the Titans
                {50, {13510}, {17626}, "+1200 health", 120},
            } },
            { kind = "flask", label = "Flask of Chromatic Resistance", tiers = {
                -- Flask of Chromatic Resistance
                {50, {13513}, {17629}, "+25 all resistances", 120},
            } },
            { kind = "flask", label = "Flask of Natural Accuracy", tiers = {
                -- Flask of Natural Accuracy
                {55, {274273}, {1293740}, "+30 stamina", 120},
            } },
            { kind = "flask", label = "Flask of Natural Aggression", tiers = {
                -- Flask of Natural Aggression
                {55, {274274}, {1293741}, "+30 stamina", 120},
            } },
            { kind = "flask", label = "Flask of Natural Precision", tiers = {
                -- Flask of Natural Precision
                {55, {274275}, {1293742}, "+30 stamina", 120},
            } },
            { kind = "flask", label = "Flask of Natural Swiftness", tiers = {
                -- Flask of Natural Swiftness
                {55, {274276}, {1293743}, "+30 stamina", 120},
            } },
        }

        -- The table above writes each tier as a short list, to keep the built auras small. Name the
        -- fields here: level, ids, spells, then what the buff gives (`bonus`, shown by tiers.describe
        -- with `minutes`): an amount of the line's `gives`, plus anything on top, or the whole text.
        for _, line in ipairs(M.lines) do
            for i, t in ipairs(line.tiers) do
                local bonus = t[4]

                if line.gives then
                    bonus = "+" .. t[4] .. " " .. line.gives .. (t[6] and (", " .. t[6]) or "")
                end

                line.tiers[i] = { level = t[1], ids = t[2], spells = t[3], bonus = bonus, minutes = t[5], amount = line.gives and t[4] or nil }
            end
        end

        M.kinds = { "elixir", "scroll", "flask" }

        -- The lines of one kind, in order. "either" is every elixir and scroll line (the reminders'
        -- dropdown: one pool of reminders serves both).
        local function of(kind)
            local out = {}

            for _, line in ipairs(M.lines) do
                if line.kind == kind or (kind == "either" and line.kind ~= "flask") then
                    out[#out + 1] = line
                end
            end

            return out
        end

        -- The dropdown of a kind: "None" first, then its lines.
        function M.labels(kind)
            local out = { "None" }

            for i, line in ipairs(of(kind)) do
                out[i + 1] = line.label
            end

            return out
        end

        -- The line of a dropdown choice of a kind (1 is "None": nil).
        function M.line(kind, choice)
            return of(kind)[(tonumber(choice) or 1) - 1]
        end

        -- The line a reminder follows, from its flattened options: `line` is a choice among the elixirs
        -- and scrolls, `flask` one among the flasks.
        function M.chosen(options)
            if options.line ~= nil then
                return M.line("either", options.line)
            end

            if options.flask ~= nil then
                return M.line("flask", options.flask)
            end

            return nil
        end

        -- What a reminder counts and names, with its "Tier to stock" setting (see tiers.stocked).
        -- Returns the count, then the stocked tier's name, icon, item and tooltip note; nil while
        -- your level is too low for the line's first tier.
        function M.count(line, level, maxGrace, choice)
            local count, name, icon, id, note = tiers.stocked(line.tiers, level, maxGrace, 60, choice)

            if not count then
                return nil
            end

            -- The game may not have the item's name yet; it is asked again when it arrives.
            return count, name or "", icon, id, note
        end

        -- Class buffs that give a family's bonus, so an item of that family would be wasted under them
        -- (it is refused, or it knocks the better buff off): Arcane Intellect and Arcane Brilliance;
        -- Power Word: Fortitude and Prayer of Fortitude; Divine Spirit and Prayer of Spirit. Intellect
        -- was seen in the client; stamina and spirit follow the same rule and are not yet seen. The
        -- lists hold every spell of those names in the game data that gives the stat, not only the
        -- ranks a player learns: Fortitude also comes from other sources (seen 2026-12-05 in a group
        -- with no priest, where the stamina scroll was still offered under it).
        M.also = {
            intellect = { 1459, 1460, 1461, 10156, 10157, 23028, 13326, 16876, 364161 },
            stamina = { 1243, 1244, 1245, 2791, 10937, 10938, 21562, 21564, 450086, 13864, 23947, 23948, 16873 },
            spirit = { 14752, 14818, 14819, 27841, 27681, 16875 },
        }

        -- A camp gives one buff, "Camp Benefits" (spell 1229741), whose tooltip lists what each camp
        -- item added ("First Aid Kit: Stamina increased by 34."). Per stat only the largest of camp,
        -- scroll and elixir applies and the game refuses the weaker (stamina was seen in play on
        -- 2026-12-05; players report the same test, and the simulators assume it for every stat). So
        -- an item of a family named here is only offered when it gives more than the camp does.
        M.campSays = { stamina = "Stamina", strength = "Strength", intellect = "Intellect", spirit = "Spirit" }

        -- How much of a family's stat the camp is giving you: nil with no camp, no such benefit, or a
        -- tooltip that cannot be read.
        function M.campGives(family)
            local word = family and M.campSays[family]
            local text = word and player.buffText(1229741)

            return text and tonumber(text:match(word .. " increased by (%d+)")) or nil
        end

        -- Whether the line's bonus is on you: a buff from any of its tiers, from a line of the same
        -- family (the elixir and the scroll of one stat replace each other, so one of them is enough),
        -- or a class buff that gives the same.
        function M.bonusUp(line)
            for _, spell in ipairs(line.family and M.also[line.family] or {}) do
                if player.hasSpell(spell) then
                    return true
                end
            end

            for _, other in ipairs(M.lines) do
                if other == line or (line.family and other.family == line.family) then
                    for _, tier in ipairs(other.tiers) do
                        for _, spell in ipairs(tier.spells) do
                            if player.hasSpell(spell) then
                                return true
                            end
                        end
                    end
                end
            end

            return false
        end

        -- The best item of the line that you carry and can use: its tier and item id, or nil.
        function M.pick(line, level)
            return tiers.bestCarried(line.tiers, level)
        end

        -- What the buff icons of a kind offer: for every line of the kind, in order, whose bonus is not
        -- on you, the best item of it that you carry and can use. So anything you pick up gets used,
        -- whatever the reminders are set to stock. The list is worked out once per moment for all the
        -- icons of the kind.
        local offered = {}

        function M.offers(kind, level)
            local now = GetTime()
            local cache = offered[kind]

            if not cache or cache.at ~= now then
                -- Every kind is worked out together: when you carry both the elixir and the scroll of
                -- one family, only the first is offered (elixirs come first), since using one makes
                -- the other pointless.
                local taken = {}

                for _, each in ipairs(M.kinds) do
                    local list = {}

                    for _, line in ipairs(of(each)) do
                        if not M.bonusUp(line) and not (line.family and taken[line.family]) then
                            local tier, id = M.pick(line, level)
                            local camp = tier and M.campGives(line.family)

                            -- Not what the camp already gives as much of, or more.
                            if tier and not (camp and camp >= (tier.amount or 0)) then
                                list[#list + 1] = id

                                if line.family then
                                    taken[line.family] = true
                                end
                            end
                        end
                    end

                    offered[each] = { at = now, list = list }
                end

                cache = offered[kind]
            end

            return cache.list
        end

        return M
    end,
}
