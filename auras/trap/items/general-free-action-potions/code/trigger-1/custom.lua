return function(allstates)
    local potion = require("potion-tiers").fixed["Free Action Potion"]

    return require("stock").fixed(allstates, require("aura-settings").config(aura_env.id), potion.ids, potion.level)
end
