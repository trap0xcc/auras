-- Rebirth Seeds, once the spell that needs it is known (the aura's load).
return function(allstates)
    return require("stock").fixed(allstates, require("aura-settings").config(aura_env.id), { 17034, 17035, 17036, 17037, 17038 })
end
