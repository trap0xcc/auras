-- The picture behind a Combat item icon (a potion, the mana gem, a bandage): the item the icon itself
-- shows (the best tier of its kind you carry), so the two match around the icon's edges, and with
-- none carried the one its reminder shows (the potions' and the bandages' best tier you can use, or
-- the one they stock; the gem you have learned), so an empty place says what to buy. The cooldown
-- trigger names one item of the kind, so it cannot give the picture. Always shown: the placeholder is
-- there whenever its place is, and this trigger only supplies its picture (iconSource).
return function(allstates)
    local items, tiers, potions = require("item-info"), require("tiers"), require("potion-tiers")
    local fixed = aura_env.id:match("^.- %- Use (.+) Placeholder$")
    local id, icon

    if aura_env.id:find("Mana Gem", 1, true) then
        local spells = require("mage-spells")
        local best = spells.best(spells.gems)
        local last = best > 0 and best or 1

        -- As the icon picks: the best gem you carry, of the ranks you have learned.
        for rank = best, 1, -1 do
            if (C_Item.GetItemCount(spells.gems[rank].item) or 0) > 0 then
                last = rank

                break
            end
        end

        icon = items.icon(spells.gems[last].item, spells.gems[last].icon)
    elseif aura_env.id:find("Bandage", 1, true) then
        local bandages = require("bandages")
        local tier

        tier, id = tiers.bestCarried(bandages.tiers, bandages.skill())

        if id then
            icon = items.icon(id, tier.icon)
        else
            local th = require("stock").read(require("aura-settings").config("General - Bandages"))

            icon = select(3, tiers.counted(bandages.tiers, bandages.skill(), th.grace, 300, th.tier))
                or items.icon(bandages.tiers[1].ids[1], bandages.tiers[1].icon)
        end
    elseif potions.fixed[fixed] then
        -- A potion of one tier (Free Action, Limited Invulnerability, Swiftness, Thistle Tea):
        -- the item you carry, else the first of its items; in water as its icon decides (forPlace).
        local potion = potions.forPlace(fixed, aura_env)

        icon = items.icon(potions.carried(potion) or potions.fixed[potion].ids[1], potions.fixed[potion].icon)
    else
        local line = potions.classLines[fixed] or aura_env.id:find("Mana") and "mana" or "healing"
        local reminder = ({ healing = "General - Pots", mana = "General - Mana Pots", rage = "Warrior - Rage Potions" })[line]
        local tier

        tier, id = tiers.bestCarried(potions.lines[line], UnitLevel("player"))

        if id then
            icon = items.icon(id, tier.icon)
        else
            local th = require("stock").read(require("aura-settings").config(reminder))

            icon = select(3, potions.count(line, UnitLevel("player"), th.grace, th.tier))
                or items.icon(potions.lines[line][1].ids[1], potions.lines[line][1].icon)
        end
    end

    return require("single-state").show(allstates, { icon = icon, progressType = "static", autoHide = false })
end
