return function(allstates)
    local config = require("settings").config(aura_env.id)
    local crafts = require("craft-tiers")

    return crafts.remind(allstates, config, crafts.bombs(config.focus))
end
