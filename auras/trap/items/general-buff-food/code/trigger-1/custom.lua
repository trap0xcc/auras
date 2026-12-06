return function(allstates)
    local stock, foods = require("stock"), require("food-tiers")
    local th = stock.read(aura_env.config)
    local stat = require("group-config").flatten(aura_env.config).stat
    local count, name, icon, id, note = foods.count(stat, UnitLevel("player"), th.grace)

    -- Nothing to remind about until the first food of the stat opens (level 5 for most, 35 for some).
    if not name then
        return stock.hide(allstates)
    end

    return stock.update(allstates, th, count, IsResting(), name, icon, { itemId = id, note = note })
end
