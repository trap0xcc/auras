return function(allstates)
    local config = require("aura-settings").config(aura_env.id)
    local stock, scrolls = require("stock"), require("scroll-tiers")
    local th = stock.read(config)
    local level = UnitLevel("player")
    -- The imbue to keep stocked; the Imbue buff offers it first, and any other that suits your weapon.
    local list = scrolls.imbueLine(config.imbue).tiers

    if not scrolls.usable(list, level) then
        return stock.hide(allstates)
    end

    local count, name, icon, id, note = scrolls.count(list, level, th.grace, th.tier)

    return stock.update(allstates, th, count, stock.inTown(), name, icon, { itemId = id, note = note })
end
