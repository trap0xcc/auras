return function(allstates)
    local stock, tiers, drinks = require("stock"), require("tiers"), require("drinks")

    -- A mage who can conjure water has a reminder of their own (Mage - Conjured Water).
    if IsSpellKnown and IsSpellKnown(5504) then
        return stock.hide(allstates)
    end

    local th = stock.read(require("aura-settings").config(aura_env.id))
    local count, name, icon, id, note = tiers.counted(drinks.tiers(), UnitLevel("player"), th.grace, nil, th.tier)

    return stock.update(allstates, th, count, stock.inTown(), name, icon, { itemId = id, note = note })
end
