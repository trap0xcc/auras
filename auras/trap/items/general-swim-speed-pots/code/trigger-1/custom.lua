return function(allstates)
    local potion = require("potion-tiers").fixed["Swim Speed Potion"]

    return require("stock").fixed(allstates, require("aura-settings").config(aura_env.id), potion.ids, potion.level)
end
