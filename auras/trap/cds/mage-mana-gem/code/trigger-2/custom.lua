return function(allstates, event, unit, _, spellId)
    local spells = require("mage-spells")
    local ids = {}

    for i = #spells.gems, 1, -1 do
        ids[#ids + 1] = spells.gems[i].item
    end

    return require("cooldown-cause").item(allstates, aura_env, event, unit, spellId, ids)
end
