return function(allstates)
    local config = require("aura-settings").config(aura_env.id)
    local crafts = require("craft-tiers")

    return crafts.remind(allstates, config, crafts.bombs(config.focus))
end
