return function(allstates)
    local crafts = require("craft-tiers")
    local line = crafts.campLine(require("group-config").read("General - Camp Item").camp)

    return crafts.remind(allstates, aura_env.config, line)
end
