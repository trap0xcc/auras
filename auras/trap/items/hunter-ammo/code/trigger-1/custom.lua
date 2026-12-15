return function(allstates)
    local config = require("aura-settings").config(aura_env.id)
    local stock, ammo = require("stock"), require("ammo-tiers")
    local th = stock.read(config)
    local line = ammo.line()

    -- Nothing to remind about without a bow, crossbow or gun.
    if not line then
        return stock.hide(allstates)
    end

    local count, name, icon, id, note = ammo.count(line, UnitLevel("player"), th.grace, th.tier)

    return stock.update(allstates, th, count, stock.inTown(), name, icon, { itemId = id, note = note })
end
