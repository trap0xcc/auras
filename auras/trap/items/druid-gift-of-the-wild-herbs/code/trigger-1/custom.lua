-- Gift of the Wild Herbs, once the spell that needs it is known (the aura's load).
return function(allstates)
    return require("stock").fixed(allstates, require("settings").config(aura_env.id), { 17021, 17026 })
end
