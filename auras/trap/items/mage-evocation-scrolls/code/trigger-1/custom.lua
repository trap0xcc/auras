return function(allstates)
    local stock, spells = require("stock"), require("mage-spells")
    local th = stock.read(require("aura-settings").config(aura_env.id))

    -- Conjured Mineral Water restores about as much as the scroll, so once you have it trained the scroll
    -- is not worth the effort.
    for rank, water in ipairs(spells.water) do
        if water.name == "Conjured Mineral Water" and spells.best(spells.water) >= rank then
            return stock.hide(allstates)
        end
    end

    local count, name, icon, id = stock.items({ 213564 })

    return stock.update(allstates, th, count, stock.inTown(), name, icon, { itemId = id })
end
