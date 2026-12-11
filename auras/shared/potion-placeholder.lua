-- The picture behind a Combat potion's icon: the potion the icon itself shows (the best tier of its
-- line you carry), so the two match around the icon's edges, and with none carried the potion the
-- low-stock reminder (General - Pots, General - Mana Pots) shows (the best tier you can use, or the
-- one it stocks), so an empty place says what to buy. Always shown: the placeholder is there whenever
-- its place is, and this trigger only supplies its picture (iconSource).
return function(allstates)
    local mana = aura_env.id:find("Mana") ~= nil
    local potions = require("potion-tiers")
    local line = mana and "mana" or "healing"
    local tier, id = require("tiers").bestCarried(potions.lines[line], UnitLevel("player"))
    local icon

    if id then
        icon = require("item-info").icon(id, tier.icon)
    else
        local th = require("stock").read(require("settings").config(mana and "General - Mana Pots" or "General - Pots"))

        icon = select(3, potions.count(line, UnitLevel("player"), th.grace, th.tier))
            or require("item-info").icon(potions.lines[line][1].ids[1], potions.lines[line][1].icon)
    end

    return require("single-state").show(allstates, { icon = icon, progressType = "static", autoHide = false })
end
