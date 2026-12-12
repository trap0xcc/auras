return function(allstates, event, unit, _, spellId)
    local crafts = require("craft-tiers")
    local ids = {}

    for _, tier in ipairs(crafts.lines.bombs.tiers) do
        ids[#ids + 1] = tier.ids[1]
    end

    -- Dynamite shares the cooldown: what you threw may be one.
    for _, id in ipairs(crafts.lines.dynamite) do
        ids[#ids + 1] = id
    end

    return require("cooldown-cause").item(allstates, aura_env, event, unit, spellId, ids, true)
end
