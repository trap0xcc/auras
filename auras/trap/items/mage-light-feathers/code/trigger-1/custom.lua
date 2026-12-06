return function(allstates)
    -- Slow Fall, the spell that uses the feather, is learned at level 12.
    return require("stock").fixed(allstates, aura_env.config, { 17056 }, 12)
end
