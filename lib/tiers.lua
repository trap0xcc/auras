-- Which tiers of a consumable line count for you right now. A tier is a group of items that
-- open at the same value of a measure (your level, or a profession skill). The best tier you
-- can use counts, and so does the previous one for a while after the next opens (grace), so a
-- stack you still carry is not ignored the moment you outgrow it.
--
-- Grace is `maxGrace` when the next tier opens at 1 and falls in a straight line to nothing at
-- `top` (60 for levels, 300 for skills). A `maxGrace` of `true` (the "Always count lower tiers"
-- option) makes every tier you can use count, whatever the numbers say. A tier is { name = , level = , ids = { ... } }, sorted
-- by `level`; `level` is the measure value at which it opens.
return {
    name = "tiers",
    dependencies = { "item-info" },
    init = function(require)
        local items = require("item-info")
        local M = {}

        -- Rows of data written short ({ 1, { 118 }, 134829 }), named in place by `fields`
        -- ({ "level", "ids", "icon" }): the item tables are long, and names on every row would make
        -- the library much larger. Returns `rows`.
        function M.named(rows, fields)
            for i, row in ipairs(rows) do
                local t = {}

                for j, field in ipairs(fields) do
                    t[field] = row[j]
                end

                rows[i] = t
            end

            return rows
        end

        function M.grace(at, maxGrace, top)
            top = top or 60

            local grace = math.floor(maxGrace * (top - at) / (top - 1) + 0.5)

            return grace > 0 and grace or 0
        end

        -- The tiers that count when your measure is `value`, best tier last. Nothing counts
        -- (an empty list) when even the first tier has not opened yet.
        function M.active(tiers, value, maxGrace, top)
            local best = 0

            for i, tier in ipairs(tiers) do
                if tier.level <= value then
                    best = i
                end
            end

            local active = {}

            for i = 1, best do
                local after = tiers[i + 1]

                if i == best or maxGrace == true or value < after.level + M.grace(after.level, maxGrace, top) then
                    active[#active + 1] = tiers[i]
                end
            end

            return active
        end

        -- The best tier you can use (`value` reaches its level) that you carry any of, and the item
        -- of it you hold most of; nil when you carry none.
        function M.bestCarried(tiers, value)
            for i = #tiers, 1, -1 do
                if tiers[i].level <= value then
                    local best, most = nil, 0

                    for _, id in ipairs(tiers[i].ids) do
                        local n = C_Item.GetItemCount(id) or 0

                        if n > most then
                            best, most = id, n
                        end
                    end

                    if best then
                        return tiers[i], best
                    end
                end
            end

            return nil
        end

        -- Every tier of the line, for the tooltip, weakest first, so you can see which one is being
        -- asked for and what else there is:
        --     Tiers (> wanted, + also counts):
        --       Minor Healing Potion (level 1)
        --     + Superior Healing Potion (level 35)
        --     > Major Healing Potion (level 45)
        -- A tier that says what it gives (`bonus`, `minutes`) has that after the level, as in
        -- "> Arcane Elixir (level 37): +20 spell damage, 30 min". A tier you cannot use yet is grey. `chosen` is the tier the reminder names (the best one that
        -- counts when left out) and `counted` a set of the tiers that count (worked out from your
        -- level or skill and the grace when left out).
        -- A tier as the tooltip and the right-click menu write it: "Fish Bowl (skill 20): +8% all
        -- stats", and how long it lasts where the line says (elixirs, scrolls, flasks).
        function M.text(tier, top)
            local text = (tier.name or items.name(tier.ids[1]) or "?") .. " ("
                .. ((top or 60) > 60 and "skill " or "level ") .. tier.level .. ")"

            if tier.bonus and tier.bonus ~= "" then
                text = text .. ": " .. tier.bonus .. (tier.minutes and tier.minutes > 0 and (", " .. tier.minutes .. " min") or "")
            end

            return text
        end

        function M.describe(tiers, value, maxGrace, top, chosen, counted)
            if not counted then
                local active = M.active(tiers, value, maxGrace, top)

                counted, chosen = {}, chosen or active[#active]

                for _, tier in ipairs(active) do
                    counted[tier] = true
                end
            end

            local lines = { "Tiers (> wanted, + also counts):" }

            for _, tier in ipairs(tiers) do
                local mark = tier == chosen and "> " or counted[tier] and "+ " or "   "
                local text = mark .. M.text(tier, top)

                if tier.level > value then
                    text = "|cff808080" .. text .. "|r"
                end

                -- After a tab, the tier's item: the tooltip shows its auction price beside the line
                -- (see restock-tip), and the tab and id are not shown.
                lines[#lines + 1] = text .. "\t" .. tier.ids[1]
            end

            return table.concat(lines, "\n")
        end

        -- Total items of the tiers that count, then the best tier's name and icon. The item
        -- shown is the one you hold most of (the first if none).
        -- `uses` counts charges instead of items (an oil with 3 of its 5 charges left is 3). Then the
        -- tooltip note, unless `bare` (a caller that writes its own).
        function M.count(tiers, value, maxGrace, top, uses, bare)
            M.last = { tiers = tiers, value = value, top = top }

            local active = M.active(tiers, value, maxGrace, top)
            local total, best = 0, active[#active]
            local shown, most

            for _, tier in ipairs(active) do
                for _, id in ipairs(tier.ids) do
                    local n = C_Item.GetItemCount(id, false, uses) or 0

                    total = total + n

                    if tier == best and (not most or n > most) then
                        shown, most = id, n
                    end
                end
            end

            if not best then
                return 0
            end

            -- A tier may name the item to show whatever you carry (see `around`).
            shown = best.shown or shown

            local icon = items.icon(shown, best.icon)

            return total, best.name or items.name(shown), icon, shown, not bare and M.describe(tiers, value, maxGrace, top) or nil
        end

        -- Tiers built around staples, for things with many equal items (plain food, drinks). `staples`
        -- is a list of { level, id }, lowest first: the common vendor item that opens at that level,
        -- which is the one the reminder always shows (it is what you would buy). `list` is every item of the kind as
        -- { id, level }; each joins the tier of the highest staple level it reaches (so it counts
        -- there), and one below the first staple joins the first.
        function M.around(staples, list)
            local out = {}

            for i, staple in ipairs(staples) do
                out[i] = { level = staple[1], ids = { staple[2] }, shown = staple[2] }
            end

            for _, item in ipairs(list) do
                local at = 1

                for i, tier in ipairs(out) do
                    if tier.level <= item[2] then
                        at = i
                    end
                end

                if item[1] ~= out[at].ids[1] then
                    table.insert(out[at].ids, item[1])
                end
            end

            return out
        end

        -- How many tiers below the best each choice of a "Tier to stock" setting is ("Best I can use",
        -- "One tier lower", "Two tiers lower", "Three tiers lower", "Lowest").
        local steps = { 0, 1, 2, 3, math.huge }

        -- `count` for a reminder with a "Tier to stock" setting (`choice`; one tier lower when it is
        -- missing): the tier asked for is that many steps below the best you can use, never below the
        -- first, since the cheaper tiers are most of the benefit for a fraction of the price. Counted:
        -- that tier, any better one you carry (it will be used all the same), and lower ones by the
        -- usual grace. Returns the count, then the wanted tier's name, icon, item and tooltip note;
        -- nil while even the first tier is out of reach.
        function M.stocked(tiers, value, maxGrace, top, choice, uses)
            local usable = {}

            for i, tier in ipairs(tiers) do
                if tier.level <= value then
                    usable[#usable + 1] = i
                end
            end

            if #usable == 0 then
                M.last = { tiers = tiers, value = value, top = top }

                return nil
            end

            local at = math.max(1, #usable - (steps[tonumber(choice) or 2] or 1))
            local target = usable[at]
            local upTo, counted = {}, {}

            for i = 1, target do
                upTo[i] = tiers[i]
            end

            local count, name, icon, id = M.count(upTo, value, maxGrace, top, uses, true)

            for _, tier in ipairs(M.active(upTo, value, maxGrace, top)) do
                counted[tier] = true
            end

            for n = at + 1, #usable do
                local tier = tiers[usable[n]]

                counted[tier] = true

                for _, item in ipairs(tier.ids) do
                    count = count + (C_Item.GetItemCount(item, false, uses) or 0)
                end
            end

            M.last = { tiers = tiers, value = value, top = top }

            return count, name, icon, id, M.describe(tiers, value, maxGrace, top, tiers[target], counted)
        end

        -- `last`: the line, measure and top of the latest count, which the reminder that asked for
        -- it hands on to its state (stock.update), so its right-click menu can name each choice.

        -- The tier "Tier to stock" choice `choice` asks for (the same as `stocked`), with its icon,
        -- written as the tooltip writes it (M.text); nil while even the first tier is out of reach.
        -- The position in `tiers` of the tier "Tier to stock" `choice` stocks at `value` (nil when no
        -- tier is open yet): several choices can come to the same one while few tiers are open.
        function M.choiceTier(tiers, value, choice)
            local usable = {}

            for i, tier in ipairs(tiers) do
                if tier.level <= value then
                    usable[#usable + 1] = i
                end
            end

            return usable[math.max(1, #usable - (steps[tonumber(choice) or 2] or 1))]
        end

        function M.choiceText(tiers, value, top, choice)
            local tier = tiers[M.choiceTier(tiers, value, choice)]

            return tier and ("|T" .. items.icon(tier.ids[1], tier.icon) .. ":0|t " .. M.text(tier, top))
        end

        -- A reminder's count with its "Tier to stock" (`choice`; nil or 1, the best you can use, is a
        -- plain `count`). 0 while even the first tier is out of reach, as `count` gives.
        function M.counted(tiers, value, maxGrace, top, choice, uses)
            if not choice or choice == 1 then
                return M.count(tiers, value, maxGrace, top, uses)
            end

            local count, name, icon, id, note = M.stocked(tiers, value, maxGrace, top, choice, uses)

            return count or 0, name, icon, id, note
        end

        return M
    end,
}
