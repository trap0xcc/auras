return function(allstates)
    local crafts = require("craft-tiers")

    return crafts.remind(allstates, aura_env.config, crafts.bombs(require("group-config").flatten(aura_env.config).focus))
end
