return function(allstates)
    local bandages = require("bandages")
    local skill, wanted = bandages.skill(), bandages.tiers[1].ids[1]

    -- None carried: greyed, the best bandage your First Aid skill can use (Linen without one).
    for _, tier in ipairs(bandages.tiers) do
        if tier.level <= skill then
            wanted = tier.ids[1]
        end
    end

    -- The bandage changes with your skill and bags. It goes to a friendly target, else to you (the
    -- game's Auto Self Cast).
    return require("action-icon").item(allstates, aura_env.button, bandages.pick(), true, wanted)
end
