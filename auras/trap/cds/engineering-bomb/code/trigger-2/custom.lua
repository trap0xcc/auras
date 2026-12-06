return function(allstates, event, unit, _, spellId)
    local crafts = require("craft-tiers")
    local ids = {}

    for _, tier in ipairs(crafts.lines.bombs.tiers) do
        ids[#ids + 1] = tier.ids[1]
    end

    return require("cooldown-cause").item(allstates, aura_env, event, unit, spellId, ids)
end
