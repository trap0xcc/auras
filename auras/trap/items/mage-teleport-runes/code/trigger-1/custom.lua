return function(allstates)
    local stock, spells = require("stock"), require("mage-spells")
    local th = stock.read(require("aura-settings").config(aura_env.id))

    -- Only worth carrying the rune once you know a spell that uses it.
    if not spells.knowsAny(spells.teleports) then
        return stock.hide(allstates)
    end

    local count, name, icon, id = stock.items({ 17031 })

    return stock.update(allstates, th, count, stock.inTown(), name, icon, { itemId = id })
end
