return function(allstates)
    return require("stock").fixed(allstates, require("aura-settings").config(aura_env.id), { 6372 }, 10)
end
