return function(allstates)
    local stock, tiers, foods = require("stock"), require("tiers"), require("foods")

    -- A mage who can conjure food has a reminder of their own (Mage - Conjured Food).
    if IsSpellKnown and (IsSpellKnown(587) or IsSpellKnown(8736)) then
        return stock.hide(allstates)
    end

    local th = stock.read(require("aura-settings").config(aura_env.id))
    local count, name, icon, id, note = tiers.counted(foods.tiers(), UnitLevel("player"), th.grace, nil, th.tier)

    return stock.update(allstates, th, count, stock.inTown(), name, icon, { itemId = id, note = note })
end
