return function(allstates)
    local config = require("aura-settings").config(aura_env.id)
    local stock, stones = require("stock"), require("stone-tiers")
    local th = stock.read(config)
    -- The main hand's line, else the off hand's (a shield or an off hand item takes none).
    local line = stones.line(16) or stones.line(17)

    -- Nothing to remind about without a weapon a stone goes on.
    if not line then
        return stock.hide(allstates)
    end

    local count, name, icon, id, note = stones.count(line, UnitLevel("player"), th.grace, th.tier)

    return stock.update(allstates, th, count, stock.inTown(), name, icon, { itemId = id, note = note })
end
