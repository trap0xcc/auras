-- Which rank of Conjure Water or Conjure Food to cast. A rank you have just trained makes only
-- two a cast and gains two with every level until it makes twenty, so for a few levels the rank
-- before it fills your bags much faster. The rank to conjure is therefore the best one you know
-- whose cast makes at least `least` (the "Switch rank at" setting, 8 when unset); while none does,
-- the one that makes the most. "Tier to stock" (the reminder's too) can ask for a rank below that:
-- one, two or three ranks you know lower, or the lowest you know.
--
-- What a cast makes comes from the game data (see mage-spells): `base` at the level the rank is
-- learned, `per` more for each level after it, up to the level `top`. Worked out from the tables,
-- Seen in the client (2026-12-06).
--
-- For the reminders, what counts is the rank you would conjure and anything better you carry that
-- you can eat or drink at your level (another mage's higher rank does not count until then).
return {
    name = "conjured",
    dependencies = { "aura-settings", "item-info", "mage-spells", "tiers" },
    init = function(require)
        local items, spells, tiers = require("item-info"), require("mage-spells"), require("tiers")
        local M = {}

        M.least = 8
        M.kinds = {
            water = { ranks = spells.water, spell = "Conjure Water", reminder = "Mage - Conjured Water" },
            food = { ranks = spells.food, spell = "Conjure Food", reminder = "Mage - Conjured Food" },
        }

        -- How many one cast of `rank` makes at your `level`.
        function M.makes(rank, level)
            local levels = math.min(level, rank.top or rank.level + 9) - rank.level

            return math.floor((rank.base or 2) + (rank.per or 2) * math.max(0, levels))
        end

        -- Position of the best rank you know whose food or water someone of `level` can use, or 0.
        function M.forLevel(ranks, level)
            for i = #ranks, 1, -1 do
                if ranks[i].use <= level and spells.knowsAny(ranks[i].spells) then
                    return i
                end
            end

            return 0
        end

        -- Position of the rank to conjure, or 0 when you know none.
        function M.rank(ranks, least, level)
            local most, at = 0, 0

            for i = #ranks, 1, -1 do
                if spells.knowsAny(ranks[i].spells) then
                    local n = M.makes(ranks[i], level)

                    if n >= least then
                        return i
                    end

                    if n > most then
                        most, at = n, i
                    end
                end
            end

            return at
        end

        -- The "Switch rank at" and "Tier to stock" settings for `kind`, which the conjure macro follows
        -- as its reminder does (the settings are the reminder's, Mage - Conjured Water or Food).
        function M.wanted(kind)
            local config = require("aura-settings").config(M.kinds[kind].reminder)

            return config.least, config.tier
        end

        -- What to conjure for `kind` ("water" or "food"): nil when you know no rank, else
        --   rank, item, name, icon   the rank to conjure
        --   spell                    its name for a cast, "Conjure Water(Rank 5)"
        --   makes                    how many a cast makes
        --   line                     the ranks a "Tier to stock" choice picks from (mage-spells.line)
        -- `choice` is that setting's (nil or 1: the rank "Switch rank at" picks; 2, one rank you know
        -- below it; and so on). With `target` (a level) it is for someone else: the best rank you
        -- know they can use, so neither setting counts; as for you when they can use none you know.
        function M.plan(kind, least, level, target, choice)
            local line = M.kinds[kind]
            local at = target and M.forLevel(line.ranks, target) or 0
            local known = {}

            if at == 0 then
                at = M.rank(line.ranks, tonumber(least) or M.least, level)
                known = spells.line(line.ranks, at)

                local pick = known[tiers.choiceTier(known, level, tonumber(choice) or 1) or 0]

                at = pick and pick.rank or at
            end

            local rank = line.ranks[at]

            return rank and {
                rank = at, item = rank.item, name = rank.name, icon = items.icon(rank.item, rank.icon),
                spell = line.spell .. "(Rank " .. at .. ")", makes = M.makes(rank, level), line = known,
            }
        end

        -- For a reminder: how many you carry of the plan's rank and of better ones, and the tiers for
        -- its tooltip. The plan's `line` is left for the reminder's state (tiers.last, see
        -- stock.update), so its right-click menu names the rank each choice comes to.
        function M.stock(kind, plan, level)
            local list, counted, count = {}, {}, 0

            for i, rank in ipairs(M.kinds[kind].ranks) do
                local known = spells.knowsAny(rank.spells)

                list[i] = {
                    name = rank.name, level = rank.level, ids = { rank.item },
                    bonus = known and ("a cast makes " .. M.makes(rank, level)) or rank.level <= level and "not trained" or nil,
                }

                if i >= plan.rank and rank.level <= level then
                    counted[list[i]] = true
                    count = count + (C_Item.GetItemCount(rank.item) or 0)
                end
            end

            tiers.last = { tiers = plan.line or {}, value = level, top = 60 }

            return count, tiers.describe(list, level, nil, 60, list[plan.rank], counted)
        end

        return M
    end,
}
