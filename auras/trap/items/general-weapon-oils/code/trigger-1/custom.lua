return function(allstates)
    local config = require("aura-settings").config(aura_env.id)
    local stock, oils = require("stock"), require("oil-tiers")
    local th = stock.read(config)
    local choice = config.oil
    local count, name, icon, id, note = oils.count(choice, UnitLevel("player"), th.grace, th.tier)

    -- Nothing to remind about until the first oil of the line opens.
    if not name then
        return stock.hide(allstates)
    end

    return stock.update(allstates, th, count, stock.inTown(), name, icon, { itemId = id, note = note, stack = oils.unit(choice) })
end
