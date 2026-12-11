return function(allstates, event, unit, _, spellId)
    local spells = require("mage-spells")
    local ids = {}

    -- The gems you can conjure, best first (all of them if none yet): the best is the one used
    -- when nothing else says which.
    local best = spells.best(spells.gems)

    for i = best > 0 and best or #spells.gems, 1, -1 do
        ids[#ids + 1] = spells.gems[i].item
    end

    return require("cooldown-cause").item(allstates, aura_env, event, unit, spellId, ids)
end
