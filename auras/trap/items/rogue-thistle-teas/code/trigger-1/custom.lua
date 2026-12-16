return function(allstates)
    local tea = require("potion-tiers").fixed["Thistle Tea"]

    return require("stock").fixed(allstates, require("aura-settings").config(aura_env.id), tea.ids, tea.level)
end
