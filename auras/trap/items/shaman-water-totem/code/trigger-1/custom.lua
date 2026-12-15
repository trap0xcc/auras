-- One Water Totem, wherever you are (the spell that needs it is known: the aura's load): none is a
-- reminder, more than one shows red, as for a mining pick.
return function(allstates)
    local stock = require("stock")
    local th = stock.read({ enabled = require("aura-settings").config(aura_env.id).enabled, rate = 1, urgent = 0, supply = 0 })
    local count, name, icon, id = stock.items({ 5177 })

    return stock.update(allstates, th, count, true, name, icon, { itemId = id })
end
