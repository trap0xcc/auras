return function(allstates)
    local stock, potions = require("stock"), require("potion-tiers")
    local th = stock.read(require("settings").config(aura_env.id))
    local count, name, icon, id, note = potions.count("healing", UnitLevel("player"), th.grace)

    return stock.update(allstates, th, count, IsResting(), name, icon, { itemId = id, note = note })
end
