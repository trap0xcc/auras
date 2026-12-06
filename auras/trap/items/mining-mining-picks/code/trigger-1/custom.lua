return function(allstates)
    local stock, skills = require("stock"), require("skills")
    local rank = skills.rank(186)

    -- Only miners can use a pick; for everyone else the aura never shows.
    if not rank or rank <= 0 then
        return stock.hide(allstates)
    end

    return stock.fixed(allstates, aura_env.config, { 2901 })
end
