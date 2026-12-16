-- Infernal Stones, once Inferno, the spell that uses one, is known (the aura's load).
return function(allstates)
    return require("stock").fixed(allstates, require("aura-settings").config(aura_env.id), { 5565 })
end
