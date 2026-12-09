return function(allstates)
    local crafts = require("craft-tiers")
    local line = crafts.campLine(require("settings").config("General - Camp Item").camp)

    return crafts.remind(allstates, require("settings").config(aura_env.id), line)
end
