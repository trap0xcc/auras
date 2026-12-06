return function(allstates)
    local stock, oils = require("stock"), require("oil-tiers")
    local th = stock.read(aura_env.config)
    local choice = require("group-config").flatten(aura_env.config).oil
    local count, name, icon, id, note = oils.count(choice, UnitLevel("player"), th.grace)

    -- Nothing to remind about until the first oil of the line opens.
    if not name then
        return stock.hide(allstates)
    end

    return stock.update(allstates, th, count, IsResting(), name, icon, { itemId = id, note = note, stack = oils.unit(choice) })
end
