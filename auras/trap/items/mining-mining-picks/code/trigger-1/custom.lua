return function(allstates)
    local stock, skills = require("stock"), require("skills")
    local rank = skills.rank(186)

    -- Only miners can use a pick; for everyone else the aura never shows.
    if not rank or rank <= 0 then
        return stock.hide(allstates)
    end

    -- One pick, wherever you are: none is a reminder, more than one shows red. So it counts as in
    -- town everywhere, with a stock of one; the only setting is whether it is on.
    local th = stock.read({ enabled = require("aura-settings").config(aura_env.id).enabled, rate = 1, urgent = 0, supply = 0 })
    local count, name, icon, id = stock.items({ 2901 })

    local note = count == 0 and "Carry one out of town: you need it to mine." or "One is enough."

    return stock.update(allstates, th, count, true, name, icon, { itemId = id, note = note })
end
