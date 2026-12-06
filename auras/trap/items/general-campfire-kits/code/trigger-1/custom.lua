return function(allstates)
    local crafts = require("craft-tiers")

    return crafts.remind(allstates, aura_env.config, crafts.campfire)
end
