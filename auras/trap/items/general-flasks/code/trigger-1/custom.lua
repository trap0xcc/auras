return function(allstates)
    local config = require("aura-settings").config(aura_env.id)
    local stock, lines = require("stock"), require("consumable-lines")
    local th = stock.read(config)
    local line = lines.chosen(config)
    local count, name, icon, id, note

    if line then
        count, name, icon, id, note = lines.count(line, UnitLevel("player"), th.grace)
    end

    -- Nothing to remind about with no line chosen, or until its first item opens.
    if not count then
        return stock.hide(allstates)
    end

    return stock.update(allstates, th, count, stock.inTown(), name, icon, { itemId = id, note = note })
end
