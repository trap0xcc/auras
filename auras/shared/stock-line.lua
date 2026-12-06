return function(allstates)
    local stock, lines = require("stock"), require("consumable-lines")
    local th = stock.read(aura_env.config)
    local options = require("group-config").flatten(aura_env.config)
    local line = lines.chosen(options)
    local count, name, icon, id, note

    if line then
        count, name, icon, id, note = lines.count(line, UnitLevel("player"), th.grace, options.tier)
    end

    -- Nothing to remind about with no line chosen, or until its first item opens.
    if not count then
        return stock.hide(allstates)
    end

    return stock.update(allstates, th, count, IsResting(), name, icon, { itemId = id, note = note })
end
