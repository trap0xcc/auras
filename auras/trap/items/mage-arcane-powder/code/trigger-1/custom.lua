return function(allstates)
    local spells = require("mage-spells")

    -- Only worth carrying once you know the spell that uses it.
    if not spells.knowsAny(spells.brilliance) then
        return require("stock").hide(allstates)
    end

    return require("stock").fixed(allstates, require("aura-settings").config(aura_env.id), { 17020 })
end
