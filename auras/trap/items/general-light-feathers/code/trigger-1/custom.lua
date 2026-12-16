-- Light Feathers, for the mage's Slow Fall (learned at level 12) and the priest's Levitate (once it
-- is known: trained at 34), the only classes the aura loads for.
return function(allstates)
    local stock, config = require("stock"), require("aura-settings").config(aura_env.id)
    local _, class = UnitClass("player")

    if class == "PRIEST" then
        if not IsSpellKnown(1706) then
            return stock.hide(allstates)
        end

        return stock.fixed(allstates, config, { 17056 })
    end

    return stock.fixed(allstates, config, { 17056 }, 12)
end
