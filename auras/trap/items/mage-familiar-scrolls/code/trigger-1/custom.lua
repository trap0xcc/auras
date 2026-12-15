return function(allstates)
    local stock, scrolls = require("stock"), require("scroll-tiers")
    local th = stock.read(require("aura-settings").config(aura_env.id))
    local level = UnitLevel("player")
    local list = scrolls.familiar

    if not scrolls.usable(list, level) then
        return stock.hide(allstates)
    end

    local count, name, icon, id, note = scrolls.count(list, level, th.grace, th.tier)

    return stock.update(allstates, th, count, stock.inTown(), name, icon, { itemId = id, note = note })
end
