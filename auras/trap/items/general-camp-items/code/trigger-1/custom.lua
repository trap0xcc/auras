return function(allstates)
    local crafts = require("craft-tiers")
    local line = crafts.campLine(require("aura-settings").config("General - Camp Item").camp)

    return crafts.remind(allstates, require("aura-settings").config(aura_env.id), line)
end
