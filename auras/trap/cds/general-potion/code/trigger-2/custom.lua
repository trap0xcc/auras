return function(allstates, event, unit, _, spellId)
    return require("cooldown-cause").item(allstates, aura_env, event, unit, spellId, require("potion-tiers").all(), true)
end
