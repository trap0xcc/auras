return function(allstates, event, unit, _, spellId)
    return require("cooldown-cause").spell(allstates, aura_env, event, unit, spellId, 2136, { "Ice Lance" })
end
