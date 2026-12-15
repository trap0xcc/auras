return function(allstates)
    local crafts = require("craft-tiers")

    return crafts.remind(allstates, require("aura-settings").config(aura_env.id), crafts.lines.dummies)
end
