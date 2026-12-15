return function(allstates)
    local stock, potions = require("stock"), require("potion-tiers")
    local th = stock.read(require("aura-settings").config(aura_env.id))
    local count, name, icon, id, note = potions.count("healing", UnitLevel("player"), th.grace, th.tier)

    return stock.update(allstates, th, count, stock.inTown(), name, icon, { itemId = id, note = note })
end
