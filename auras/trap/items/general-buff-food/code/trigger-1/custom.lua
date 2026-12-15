return function(allstates)
    local config = require("aura-settings").config(aura_env.id)
    local stock, foods = require("stock"), require("food-tiers")
    local th = stock.read(config)
    local stat = config.stat
    local count, name, icon, id, note = foods.count(stat, UnitLevel("player"), th.grace, th.tier)

    -- Nothing to remind about until the first food of the stat opens (level 5 for most, 35 for some).
    if not name then
        return stock.hide(allstates)
    end

    return stock.update(allstates, th, count, stock.inTown(), name, icon, { itemId = id, note = note })
end
