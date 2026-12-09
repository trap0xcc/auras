return function(allstates)
    return require("stock").fixed(allstates, require("settings").config(aura_env.id), { 6372 }, 10)
end
