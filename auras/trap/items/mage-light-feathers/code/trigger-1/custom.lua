return function(allstates)
    -- Slow Fall, the spell that uses the feather, is learned at level 12.
    return require("stock").fixed(allstates, require("aura-settings").config(aura_env.id), { 17056 }, 12)
end
